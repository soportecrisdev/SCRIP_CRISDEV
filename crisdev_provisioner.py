#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
CRISDEV UNIFIED PROVISIONER & CLUSTER CERTIFIER
===============================================
Motor interno único y seguro (sin puertos abiertos ni shell=True) para:
1. Provisionar usuarios SSH/Multi-Protocolo y Tokens (aToken TK-XXXX) de forma
   atómica en:
   - SQLite WAL (/etc/crisdev/crisdev_servers.db -> CheckUser :5000, aToken :8888, Limiter)
   - Sistema Linux PAM (useradd, chpasswd, chage, usermod -L/-U, userdel)
   - /etc/crisdev/data/users.json + Hysteria v1/v2 + ZIVPN
2. Certificar nodos mediante /etc/crisdev/httpconexion.lic (HMAC-SHA256).
3. Exportar / aplicar lotes idempotentes de usuarios entre VPS maestra y nodos.

Uso seguro por SSH (sin exponer secretos en argumentos de línea de comandos):
  echo '{"username":"..."}' | python3 crisdev_provisioner.py --stdin upsert-user
"""

import argparse
import base64
import hashlib
import hmac
import json
import os
import re
import shutil
import sqlite3
import subprocess
import sys
import time
from datetime import datetime, timedelta

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

try:
    import crisdev_db
except ImportError:
    crisdev_db = None

DB_PATH = os.environ.get("CRISDEV_DB_PATH", "/etc/crisdev/crisdev_servers.db")
USERS_JSON_PATH = os.environ.get("CRISDEV_USERS_JSON", "/etc/crisdev/data/users.json")
LICENSE_PATH = os.environ.get("CRISDEV_LICENSE_FILE", "/etc/crisdev/httpconexion.lic")
HYSTERIA_YAML = "/etc/hysteria/config.yaml"
HYSTERIA_JSON = "/etc/hysteria/config.json"
ZIVPN_JSON = "/etc/zivpn/config.json"
CERT_DIR = "/etc/crisdev/certs"

_HC_LICENSE_SEED = b"HTTP_CONEXION::CRISDEV::ATOKEN::MASTER_CERT_V1"
_HC_CERT_ENC_KEY = hashlib.sha256(b"CRISDEV::CERT_WRAPPER::HTTP_CONEXION::2026").digest()
_HC_CERT_MAC_KEY = hashlib.sha256(b"CRISDEV::CERT_HMAC::HTTP_CONEXION::2026").digest()

USERNAME_RE = re.compile(r"^[a-zA-Z0-9_.-]{3,32}$")
TOKEN_RE = re.compile(r"^[A-Z0-9]{8,32}$")
RESERVED_LINUX_USERS = {
    "root", "daemon", "bin", "sys", "sync", "games", "man", "lp", "mail",
    "news", "uucp", "proxy", "www-data", "backup", "list", "irc", "gnats",
    "_apt", "sshd", "nobody", "systemd-network", "systemd-resolve", "syslog",
    "messagebus", "mysql", "postgres", "redis", "mongodb",
}


class ProvisionError(ValueError):
    """Error controlado de validación o ejecución."""


def validate_username(raw: str) -> str:
    username = (raw or "").strip()
    if not USERNAME_RE.match(username) or username.lower() in RESERVED_LINUX_USERS:
        raise ProvisionError(
            "Nombre de usuario inválido. Usa 3-32 caracteres (a-z, 0-9, ., _, -)."
        )
    return username


def normalize_token(raw: str) -> str:
    clean = (
        (raw or "")
        .replace("TK-", "")
        .replace("tk-", "")
        .replace("-", "")
        .replace(" ", "")
        .strip()
        .upper()
    )
    if not TOKEN_RE.match(clean):
        raise ProvisionError(
            "Token inválido. Debe tener entre 8 y 32 caracteres alfanuméricos."
        )
    return clean


def _official_license_password() -> str:
    digest = hashlib.sha256(_HC_LICENSE_SEED).hexdigest()
    return "HC" + digest[:22]


def _xor_keystream(data_bytes: bytes, salt_bytes: bytes) -> bytes:
    out = bytearray(len(data_bytes))
    counter = 0
    pos = 0
    while pos < len(data_bytes):
        block = hashlib.sha256(
            _HC_CERT_ENC_KEY + salt_bytes + counter.to_bytes(4, "big")
        ).digest()
        for b in block:
            if pos >= len(data_bytes):
                break
            out[pos] = data_bytes[pos] ^ b
            pos += 1
        counter += 1
    return bytes(out)


def _read_cert_payload(lic_file: str = LICENSE_PATH):
    if not os.path.exists(lic_file):
        return None
    try:
        with open(lic_file, "r", encoding="utf-8") as f:
            raw = f.read()
        b64 = "".join(
            line.strip()
            for line in raw.splitlines()
            if line.strip() and not line.strip().startswith("-----")
        )
        blob = base64.b64decode(b64)
        if len(blob) < 49:
            return None
        salt, mac, cipher = blob[:16], blob[16:48], blob[48:]
        expected = hmac.new(_HC_CERT_MAC_KEY, salt + cipher, hashlib.sha256).digest()
        if not hmac.compare_digest(mac, expected):
            return None
        plain = _xor_keystream(cipher, salt)
        return json.loads(plain.decode("utf-8"))
    except Exception:
        return None


def _build_cert_pem(password: str = None, mode: str = None):
    pwd = (password or "").strip() or _official_license_password()
    cert_mode = mode or (
        "OFFICIAL" if pwd == _official_license_password() else "CUSTOM"
    )
    fp = hashlib.sha256(pwd.encode("utf-8")).hexdigest()[:16].upper()
    payload = json.dumps(
        {
            "v": 1,
            "app": "HTTP_CONEXION",
            "mode": cert_mode,
            "pwd": pwd,
            "fp": fp,
            "created_at": int(time.time()),
        },
        separators=(",", ":"),
    ).encode("utf-8")
    salt = os.urandom(16)
    cipher = _xor_keystream(payload, salt)
    mac = hmac.new(_HC_CERT_MAC_KEY, salt + cipher, hashlib.sha256).digest()
    blob = base64.b64encode(salt + mac + cipher).decode("ascii")
    lines = [blob[i : i + 64] for i in range(0, len(blob), 64)]
    pem = (
        "-----BEGIN HTTP CONEXION TOKEN LICENSE-----\n"
        + "\n".join(lines)
        + "\n-----END HTTP CONEXION TOKEN LICENSE-----\n"
    )
    return pem, {"mode": cert_mode, "fingerprint": fp, "password": pwd}


def ensure_cert(lic_file: str = LICENSE_PATH):
    data = _read_cert_payload(lic_file)
    if data and data.get("pwd"):
        return {
            "exists": True,
            "mode": data.get("mode", "OFFICIAL"),
            "fingerprint": data.get("fp", ""),
            "path": lic_file,
        }
    pem, info = _build_cert_pem()
    os.makedirs(os.path.dirname(lic_file), exist_ok=True)
    with open(lic_file, "w", encoding="utf-8") as f:
        f.write(pem)
    try:
        os.chmod(lic_file, 0o600)
    except Exception:
        pass
    return {
        "exists": True,
        "mode": info["mode"],
        "fingerprint": info["fingerprint"],
        "path": lic_file,
    }


def get_cert_pem_and_status(lic_file: str = LICENSE_PATH):
    status = ensure_cert(lic_file)
    with open(lic_file, "r", encoding="utf-8") as f:
        pem = f.read()
    status["pem_b64"] = base64.b64encode(pem.encode("utf-8")).decode("ascii")
    return status


def install_cert(pem_b64: str = "", password: str = "", lic_file: str = LICENSE_PATH):
    if pem_b64.strip():
        try:
            pem = base64.b64decode(pem_b64.strip()).decode("utf-8")
        except Exception as exc:
            raise ProvisionError(f"Certificado Base64 inválido: {exc}") from exc
        os.makedirs(os.path.dirname(lic_file), exist_ok=True)
        with open(lic_file, "w", encoding="utf-8") as f:
            f.write(pem)
        parsed = _read_cert_payload(lic_file)
        if not parsed or not parsed.get("pwd"):
            raise ProvisionError("El certificado no tiene firma HMAC válida.")
        try:
            os.chmod(lic_file, 0o600)
        except Exception:
            pass
        return {
            "success": True,
            "mode": parsed.get("mode", "OFFICIAL"),
            "fingerprint": parsed.get("fp", ""),
            "path": lic_file,
        }

    pem, info = _build_cert_pem(password=password)
    os.makedirs(os.path.dirname(lic_file), exist_ok=True)
    with open(lic_file, "w", encoding="utf-8") as f:
        f.write(pem)
    try:
        os.chmod(lic_file, 0o600)
    except Exception:
        pass
    return {
        "success": True,
        "mode": info["mode"],
        "fingerprint": info["fingerprint"],
        "path": lic_file,
    }


def _get_license_password(lic_file: str = LICENSE_PATH) -> str:
    ensure_cert(lic_file)
    data = _read_cert_payload(lic_file)
    return (data or {}).get("pwd") or _official_license_password()


def _ensure_sqlite_schema(db_file: str = DB_PATH):
    if crisdev_db is not None:
        crisdev_db.init_db(db_file)
        return
    os.makedirs(os.path.dirname(db_file) or ".", exist_ok=True)
    conn = sqlite3.connect(db_file, timeout=15.0)
    conn.execute("PRAGMA journal_mode=WAL;")
    conn.execute(
        """
        CREATE TABLE IF NOT EXISTS users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            username TEXT NOT NULL UNIQUE,
            password_plain TEXT NOT NULL,
            password_hash TEXT,
            user_type TEXT NOT NULL DEFAULT 'SSH',
            hwid TEXT,
            device_model TEXT,
            limit_connections INTEGER DEFAULT 1,
            expiration_date TEXT NOT NULL,
            expires_at INTEGER NOT NULL,
            status TEXT DEFAULT 'active',
            notes TEXT,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            updated_at DATETIME DEFAULT CURRENT_TIMESTAMP
        );
        """
    )
    conn.execute(
        """
        CREATE TABLE IF NOT EXISTS device_tokens (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            token TEXT NOT NULL UNIQUE,
            hwid_full TEXT,
            user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
            username TEXT NOT NULL,
            expiration_date TEXT NOT NULL,
            expires_at INTEGER NOT NULL,
            limit_connections INTEGER DEFAULT 1,
            status TEXT DEFAULT 'active',
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP
        );
        """
    )
    conn.execute(
        """
        CREATE TABLE IF NOT EXISTS sessions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            username TEXT NOT NULL,
            protocol TEXT NOT NULL,
            client_ip TEXT,
            pid INTEGER,
            started_at DATETIME DEFAULT CURRENT_TIMESTAMP,
            last_seen DATETIME DEFAULT CURRENT_TIMESTAMP,
            bytes_up INTEGER DEFAULT 0,
            bytes_down INTEGER DEFAULT 0
        );
        """
    )
    conn.execute(
        """
        CREATE TABLE IF NOT EXISTS nodes (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            node_code TEXT NOT NULL UNIQUE,
            node_name TEXT NOT NULL,
            country_code TEXT NOT NULL,
            public_ip TEXT NOT NULL,
            api_port INTEGER DEFAULT 8088,
            auth_token TEXT,
            is_master INTEGER DEFAULT 0,
            status TEXT DEFAULT 'online',
            last_heartbeat DATETIME,
            online_users INTEGER DEFAULT 0,
            cpu_load REAL DEFAULT 0.0,
            ram_used_mb INTEGER DEFAULT 0,
            total_ram_mb INTEGER DEFAULT 0,
            created_at DATETIME DEFAULT CURRENT_TIMESTAMP
        );
        """
    )
    conn.commit()
    conn.close()


def _db_conn(db_file: str = DB_PATH):
    _ensure_sqlite_schema(db_file)
    conn = sqlite3.connect(db_file, timeout=15.0)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA journal_mode=WAL;")
    return conn


def _run_cmd(args, input_text=None):
    """Ejecuta comandos Linux sin shell=True (inmune a inyección de shell)."""
    try:
        res = subprocess.run(
            args,
            input=input_text,
            text=True,
            capture_output=True,
            timeout=12,
            shell=False,
        )
        return res.returncode == 0, (res.stdout or res.stderr or "").strip()
    except Exception as exc:
        return False, str(exc)


def _is_linux_system() -> bool:
    return os.name == "posix" and shutil.which("useradd") is not None


def _provision_linux_user(username: str, password: str, expires_at_ms: int, status: str):
    if not _is_linux_system():
        return {"skipped": True, "reason": "non-linux-host"}

    ok_id, _ = _run_cmd(["id", "-u", username])
    if not ok_id:
        ok_add, msg = _run_cmd(["useradd", "-M", "-s", "/bin/false", username])
        if not ok_add:
            # Fallback si -M falla en alguna distro
            _run_cmd(["useradd", "-m", "-s", "/bin/false", username])
    else:
        _run_cmd(["usermod", "-s", "/bin/false", username])

    if password:
        _run_cmd(["chpasswd"], input_text=f"{username}:{password}\n")

    exp_dt = datetime.fromtimestamp(expires_at_ms / 1000.0)
    exp_str = exp_dt.strftime("%Y-%m-%d")
    _run_cmd(["chage", "-E", exp_str, username])

    if status in ("locked", "expired"):
        _run_cmd(["usermod", "-L", username])
        _run_cmd(["pkill", "-9", "-u", username])
    else:
        _run_cmd(["usermod", "-U", username])
    return {"skipped": False, "linux_user": username, "expire_date": exp_str}


def _remove_linux_user(username: str):
    if not _is_linux_system():
        return {"skipped": True}
    _run_cmd(["pkill", "-9", "-u", username])
    _run_cmd(["userdel", "-f", username])
    return {"skipped": False, "deleted": username}


def _sync_menu_json_and_udp(db_file: str = DB_PATH, users_json_path: str = USERS_JSON_PATH, restart_services: bool = True):
    """Mantiene sincronizado /etc/crisdev/data/users.json + Hysteria v1/v2 + ZIVPN."""
    conn = _db_conn(db_file)
    rows = conn.execute("SELECT * FROM users ORDER BY id ASC").fetchall()
    conn.close()

    now_ms = int(time.time() * 1000)
    json_users = []
    active_map = {}
    for r in rows:
        item = dict(r)
        is_exp = item["expires_at"] <= now_ms
        st = "expired" if is_exp else item["status"]
        exp_iso = datetime.fromtimestamp(item["expires_at"] / 1000.0).strftime("%Y-%m-%d %H:%M:%S")
        json_users.append(
            {
                "username": item["username"],
                "password": item["password_plain"],
                "status": "suspended" if st == "locked" else st,
                "created_at": item.get("created_at") or datetime.now().isoformat(),
                "expires_at": exp_iso,
                "max_connections": item["limit_connections"],
                "user_type": item["user_type"],
                "notes": item.get("notes") or "",
            }
        )
        if st == "active" and item["password_plain"]:
            active_map[item["username"]] = item["password_plain"]

    os.makedirs(os.path.dirname(users_json_path) or ".", exist_ok=True)
    with open(users_json_path, "w", encoding="utf-8") as f:
        json.dump(json_users, f, indent=2, ensure_ascii=False)

    if not _is_linux_system():
        return {"users_json_synced": len(json_users), "udp_reloaded": False}

    # Actualizar Hysteria / ZIVPN solo si están instalados
    if os.path.isdir("/etc/hysteria") or os.path.isdir("/etc/zivpn"):
        obfs = "crisdev"
        if os.path.isfile(HYSTERIA_JSON):
            try:
                with open(HYSTERIA_JSON, "r", encoding="utf-8") as f:
                    old = json.load(f)
                obfs = old.get("obfs") or obfs
            except Exception:
                pass

        cert_path = f"{CERT_DIR}/server.crt" if os.path.exists(f"{CERT_DIR}/server.crt") else "/etc/hysteria/hysteria.server.crt"
        key_path = f"{CERT_DIR}/server.key" if os.path.exists(f"{CERT_DIR}/server.key") else "/etc/hysteria/hysteria.server.key"

        lines = [
            "listen: ':443'",
            "tls:",
            f"  cert: {cert_path}",
            f"  key: {key_path}",
            "auth:",
            "  type: userpass",
        ]
        if active_map:
            lines.append("  users:")
            for u, p in active_map.items():
                lines.append(f"    {u}: {p}")
        else:
            lines.append("  users: {}")
        lines += [
            "obfs:",
            "  type: salamander",
            "  salamander:",
            f"    password: {obfs}",
            "masquerade:",
            "  type: proxy",
            "  proxy:",
            "    url: https://bing.com",
            "    rewriteHost: true",
        ]

        os.makedirs("/etc/hysteria", exist_ok=True)
        with open(HYSTERIA_YAML, "w", encoding="utf-8") as f:
            f.write("\n".join(lines) + "\n")

        pass_list = []
        for u, p in active_map.items():
            combo = f"{u}:{p}"
            if combo not in pass_list:
                pass_list.append(combo)
            if p not in pass_list:
                pass_list.append(p)
        if not pass_list:
            pass_list = ["crisdevapp"]

        v1_cfg = {
            "listen": ":443",
            "protocol": "udp",
            "cert": cert_path,
            "key": key_path,
            "up": "100 Mbps",
            "up_mbps": 100,
            "down": "100 Mbps",
            "down_mbps": 100,
            "disable_udp": False,
            "obfs": obfs,
            "recv_window_conn": 15728640,
            "recv_window": 67108864,
            "max_conn_client": 0,
            "idle_timeout": 60,
            "auth": {"mode": "passwords", "config": pass_list},
        }
        with open(HYSTERIA_JSON, "w", encoding="utf-8") as f:
            json.dump(v1_cfg, f, indent=2)
        os.makedirs("/etc/zivpn", exist_ok=True)
        with open(ZIVPN_JSON, "w", encoding="utf-8") as f:
            json.dump(v1_cfg, f, indent=2)

        if restart_services:
            for svc in ("hysteria-server", "hysteria", "zivpn"):
                _run_cmd(["systemctl", "try-reload-or-restart", svc])

    return {"users_json_synced": len(json_users), "udp_reloaded": restart_services}


def _calc_expiration_from_days(days: int):
    now = datetime.now()
    exp = now + timedelta(days=max(1, int(days)))
    return exp.strftime("%d/%m/%Y"), int(exp.timestamp() * 1000)


def _calc_days_remaining(expires_at_ms: int) -> int:
    diff_ms = int(expires_at_ms) - int(time.time() * 1000)
    if diff_ms <= 0:
        return 0
    return int((diff_ms + (1000 * 3600 * 12)) // (1000 * 3600 * 24))


def upsert_user(payload: dict, db_file: str = DB_PATH, lic_file: str = LICENSE_PATH, users_json_path: str = USERS_JSON_PATH, restart_services: bool = True):
    user_type = str(payload.get("user_type") or "SSH").strip().upper()
    if user_type not in ("SSH", "TOKEN", "HWID_LOCK", "DEMO"):
        raise ProvisionError("user_type debe ser SSH, TOKEN, HWID_LOCK o DEMO.")

    days = int(payload.get("days") or 30)
    limit = max(1, int(payload.get("limit") or 1))
    notes = (payload.get("notes") or "").strip() or None
    hwid = (payload.get("hwid") or "").strip() or None
    expires_at_override = payload.get("expires_at")

    if user_type == "TOKEN":
        token_clean = normalize_token(payload.get("token") or payload.get("username") or "")
        username = token_clean
        password = _get_license_password(lic_file)
        hwid = token_clean
    else:
        username = validate_username(payload.get("username") or "")
        password = str(payload.get("password") or "").strip()
        if not password:
            raise ProvisionError("La contraseña no puede estar vacía para usuarios SSH.")

    if expires_at_override and int(expires_at_override) > 0:
        expires_at_ms = int(expires_at_override)
        exp_date = datetime.fromtimestamp(expires_at_ms / 1000.0).strftime("%d/%m/%Y")
    else:
        exp_date, expires_at_ms = _calc_expiration_from_days(days)

    status = str(payload.get("status") or "active").strip().lower()
    if status not in ("active", "locked", "expired"):
        status = "active"

    conn = _db_conn(db_file)
    conn.execute(
        """
        INSERT INTO users (username, password_plain, user_type, hwid, limit_connections, expiration_date, expires_at, status, notes)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(username) DO UPDATE SET
            password_plain=excluded.password_plain,
            user_type=excluded.user_type,
            hwid=COALESCE(excluded.hwid, users.hwid),
            limit_connections=excluded.limit_connections,
            expiration_date=excluded.expiration_date,
            expires_at=excluded.expires_at,
            status=excluded.status,
            notes=COALESCE(excluded.notes, users.notes),
            updated_at=CURRENT_TIMESTAMP;
        """,
        (username, password, user_type, hwid, limit, exp_date, expires_at_ms, status, notes),
    )

    if user_type == "TOKEN":
        conn.execute(
            """
            INSERT INTO device_tokens (token, username, expiration_date, expires_at, limit_connections, status)
            VALUES (?, ?, ?, ?, ?, ?)
            ON CONFLICT(token) DO UPDATE SET
                username=excluded.username,
                expiration_date=excluded.expiration_date,
                expires_at=excluded.expires_at,
                limit_connections=excluded.limit_connections,
                status=excluded.status;
            """,
            (username, username, exp_date, expires_at_ms, limit, status),
        )
    conn.commit()
    conn.close()

    linux_res = _provision_linux_user(username, password, expires_at_ms, status)
    sync_res = _sync_menu_json_and_udp(db_file, users_json_path, restart_services=restart_services)
    cert_info = ensure_cert(lic_file)

    return {
        "success": True,
        "username": username,
        "formatted_token": (
            f"TK-{username[:4]}-{username[4:8]}-{username[8:12]}-{username[12:16]}"
            if user_type == "TOKEN" and len(username) == 16
            else (f"TK-{username}" if user_type == "TOKEN" else "")
        ),
        "user_type": user_type,
        "limit": limit,
        "days_remaining": _calc_days_remaining(expires_at_ms),
        "expiration_date": exp_date,
        "expires_at": expires_at_ms,
        "status": status,
        "cert_fingerprint": cert_info["fingerprint"],
        "linux": linux_res,
        "sync": sync_res,
    }


def user_action(payload: dict, db_file: str = DB_PATH, lic_file: str = LICENSE_PATH, users_json_path: str = USERS_JSON_PATH):
    action = str(payload.get("action") or "").strip().lower()
    raw_user = str(payload.get("username") or "").strip()
    if raw_user.upper().startswith("TK-"):
        username = normalize_token(raw_user)
    else:
        username = validate_username(raw_user)

    conn = _db_conn(db_file)
    row = conn.execute("SELECT * FROM users WHERE username = ?", (username,)).fetchone()
    if not row:
        conn.close()
        raise ProvisionError(f"Usuario '{username}' no encontrado.")
    user = dict(row)

    if action == "delete":
        conn.execute("DELETE FROM users WHERE username = ?", (username,))
        conn.execute("DELETE FROM device_tokens WHERE username = ?", (username,))
        conn.execute("DELETE FROM sessions WHERE username = ?", (username,))
        conn.commit()
        conn.close()
        _remove_linux_user(username)
        _sync_menu_json_and_udp(db_file, users_json_path)
        return {"success": True, "action": "delete", "username": username}

    if action == "renew":
        days = int(payload.get("days") or 30)
        now_ms = int(time.time() * 1000)
        base_ms = user["expires_at"] if user["expires_at"] > now_ms else now_ms
        new_exp_ms = base_ms + (max(1, days) * 86400 * 1000)
        new_date = datetime.fromtimestamp(new_exp_ms / 1000.0).strftime("%d/%m/%Y")
        conn.execute(
            "UPDATE users SET expiration_date=?, expires_at=?, status='active', updated_at=CURRENT_TIMESTAMP WHERE username=?",
            (new_date, new_exp_ms, username),
        )
        conn.execute(
            "UPDATE device_tokens SET expiration_date=?, expires_at=?, status='active' WHERE username=?",
            (new_date, new_exp_ms, username),
        )
        conn.commit()
        conn.close()
        _provision_linux_user(username, user["password_plain"], new_exp_ms, "active")
        _sync_menu_json_and_udp(db_file, users_json_path)
        return {
            "success": True,
            "action": "renew",
            "username": username,
            "expiration_date": new_date,
            "expires_at": new_exp_ms,
            "days_remaining": _calc_days_remaining(new_exp_ms),
        }

    if action in ("lock", "suspend", "unlock", "activate"):
        new_status = "locked" if action in ("lock", "suspend") else "active"
        conn.execute(
            "UPDATE users SET status=?, updated_at=CURRENT_TIMESTAMP WHERE username=?",
            (new_status, username),
        )
        conn.execute(
            "UPDATE device_tokens SET status=? WHERE username=?",
            (new_status, username),
        )
        conn.commit()
        conn.close()
        _provision_linux_user(username, user["password_plain"], user["expires_at"], new_status)
        _sync_menu_json_and_udp(db_file, users_json_path)
        return {"success": True, "action": action, "username": username, "status": new_status}

    if action == "reset_hwid":
        conn.execute(
            "UPDATE users SET hwid=NULL, device_model=NULL, updated_at=CURRENT_TIMESTAMP WHERE username=?",
            (username,),
        )
        conn.commit()
        conn.close()
        return {"success": True, "action": "reset_hwid", "username": username}

    if action == "change_limit":
        new_limit = max(1, int(payload.get("limit") or 1))
        conn.execute(
            "UPDATE users SET limit_connections=?, updated_at=CURRENT_TIMESTAMP WHERE username=?",
            (new_limit, username),
        )
        conn.execute(
            "UPDATE device_tokens SET limit_connections=? WHERE username=?",
            (new_limit, username),
        )
        conn.commit()
        conn.close()
        return {"success": True, "action": "change_limit", "username": username, "limit": new_limit}

    if action == "change_password":
        new_pwd = str(payload.get("password") or "").strip()
        if not new_pwd:
            conn.close()
            raise ProvisionError("Nueva contraseña vacía.")
        conn.execute(
            "UPDATE users SET password_plain=?, updated_at=CURRENT_TIMESTAMP WHERE username=?",
            (new_pwd, username),
        )
        conn.commit()
        conn.close()
        _provision_linux_user(username, new_pwd, user["expires_at"], user["status"])
        _sync_menu_json_and_udp(db_file, users_json_path)
        return {"success": True, "action": "change_password", "username": username}

    conn.close()
    raise ProvisionError(f"Acción no soportada: {action}")


def list_users_summary(search: str = "", status_filter: str = "", db_file: str = DB_PATH):
    conn = _db_conn(db_file)
    sql = """
        SELECT u.*, (SELECT COUNT(*) FROM sessions s WHERE s.username = u.username) AS active_sessions
        FROM users u WHERE 1=1
    """
    params = []
    if status_filter:
        sql += " AND u.status = ?"
        params.append(status_filter)
    if search:
        term = f"%{search}%"
        sql += " AND (u.username LIKE ? OR u.hwid LIKE ? OR u.notes LIKE ?)"
        params.extend([term, term, term])
    sql += " ORDER BY u.expires_at ASC LIMIT 2000"
    rows = conn.execute(sql, params).fetchall()
    conn.close()

    now_ms = int(time.time() * 1000)
    result = []
    for r in rows:
        item = dict(r)
        rem = _calc_days_remaining(item["expires_at"])
        is_exp = item["expires_at"] <= now_ms or item["status"] == "expired"
        st = "expired" if is_exp and item["status"] == "active" else item["status"]
        result.append(
            {
                "username": item["username"],
                "password": item["password_plain"],
                "user_type": item["user_type"],
                "hwid": item.get("hwid") or "",
                "limit_connections": item["limit_connections"],
                "expiration_date": item["expiration_date"],
                "expires_at": item["expires_at"],
                "days_remaining": rem,
                "status": st,
                "is_expired": is_exp,
                "active_sessions": item.get("active_sessions", 0),
                "notes": item.get("notes") or "",
            }
        )
    return result


def export_sync_bundle(db_file: str = DB_PATH, lic_file: str = LICENSE_PATH):
    cert = get_cert_pem_and_status(lic_file)
    users = list_users_summary(db_file=db_file)
    return {
        "success": True,
        "cert": cert,
        "users": users,
        "count": len(users),
    }


def apply_sync_bundle(bundle: dict, db_file: str = DB_PATH, lic_file: str = LICENSE_PATH, users_json_path: str = USERS_JSON_PATH):
    cert_info = None
    cert_obj = bundle.get("cert")
    if isinstance(cert_obj, dict) and cert_obj.get("pem_b64"):
        cert_info = install_cert(pem_b64=cert_obj["pem_b64"], lic_file=lic_file)
    else:
        cert_info = ensure_cert(lic_file)

    users = bundle.get("users") or []
    if not isinstance(users, list):
        raise ProvisionError("El campo 'users' debe ser una lista.")

    applied = 0
    errors = []
    for u in users:
        try:
            upsert_user(
                {
                    "username": u.get("username"),
                    "token": u.get("username") if u.get("user_type") == "TOKEN" else None,
                    "password": u.get("password"),
                    "user_type": u.get("user_type") or "SSH",
                    "limit": u.get("limit_connections") or u.get("limit") or 1,
                    "expires_at": u.get("expires_at"),
                    "status": u.get("status") or "active",
                    "notes": u.get("notes"),
                    "hwid": u.get("hwid"),
                },
                db_file=db_file,
                lic_file=lic_file,
                users_json_path=users_json_path,
                restart_services=False,
            )
            applied += 1
        except Exception as exc:
            errors.append({"username": u.get("username"), "error": str(exc)})

    _sync_menu_json_and_udp(db_file, users_json_path, restart_services=True)
    return {
        "success": True,
        "applied": applied,
        "errors": errors,
        "cert_fingerprint": cert_info.get("fingerprint", ""),
    }


def get_node_status(db_file: str = DB_PATH, lic_file: str = LICENSE_PATH):
    if crisdev_db is not None:
        try:
            crisdev_db.sync_from_system(db_file=db_file)
        except Exception:
            pass
    cert = ensure_cert(lic_file)
    users = list_users_summary(db_file=db_file)
    active_count = sum(1 for u in users if u["status"] == "active" and not u["is_expired"])
    token_count = sum(1 for u in users if u["user_type"] == "TOKEN")
    online_count = sum(int(u.get("active_sessions") or 0) for u in users)

    services = {}
    if _is_linux_system():
        for svc in ("sshd", "ssh", "stunnel4", "crisdev-checkuser", "hysteria-server", "hysteria", "zivpn", "xray"):
            ok, out = _run_cmd(["systemctl", "is-active", svc])
            services[svc] = ok and out == "active"

    return {
        "success": True,
        "hostname": os.uname().nodename if hasattr(os, "uname") else "windows-dev",
        "cert": cert,
        "stats": {
            "total": len(users),
            "active": active_count,
            "tokens": token_count,
            "online": online_count,
        },
        "services": services,
    }


def _dispatch_cli(command: str, payload: dict):
    if command == "status":
        return get_node_status()
    if command == "cert-status":
        return get_cert_pem_and_status()
    if command == "cert-install":
        return install_cert(
            pem_b64=str(payload.get("pem_b64") or ""),
            password=str(payload.get("password") or ""),
        )
    if command == "list-users":
        users = list_users_summary(
            search=str(payload.get("search") or ""),
            status_filter=str(payload.get("status") or ""),
        )
        return {"success": True, "users": users, "count": len(users)}
    if command in ("upsert-user", "upsert-token"):
        if command == "upsert-token":
            payload["user_type"] = "TOKEN"
        return upsert_user(payload)
    if command == "user-action":
        return user_action(payload)
    if command == "export-bundle":
        return export_sync_bundle()
    if command == "apply-bundle":
        return apply_sync_bundle(payload)
    raise ProvisionError(f"Comando desconocido: {command}")


def main():
    parser = argparse.ArgumentParser(description="CRISDEV Provisioner CLI")
    parser.add_argument("command", help="Acción a ejecutar")
    parser.add_argument("--stdin", action="store_true", help="Leer JSON de entrada por stdin")
    args = parser.parse_args()

    payload = {}
    if args.stdin:
        raw = sys.stdin.read().strip()
        if raw:
            payload = json.loads(raw)

    try:
        result = _dispatch_cli(args.command, payload)
        print(json.dumps(result, ensure_ascii=False))
    except ProvisionError as exc:
        print(json.dumps({"success": False, "error": str(exc)}, ensure_ascii=False))
        sys.exit(2)
    except Exception as exc:
        print(json.dumps({"success": False, "error": str(exc)}, ensure_ascii=False))
        sys.exit(1)


if __name__ == "__main__":
    main()
