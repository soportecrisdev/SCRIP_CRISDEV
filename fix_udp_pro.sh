#!/usr/bin/env bash
# ==============================================================================
#  ACTIVADOR Y OPTIMIZADOR UDP PRO 24/7 — ESTÁNDAR CRIS UDP (Hysteria v1.3.5)
#  Funciona en VPS limpias, con SSH-CRIS o con ADMcgh (Ubuntu / Debian)
#  Uso: bash fix_udp_pro.sh [--obfs crisdev] [--mbps 300] [--tz America/Bogota] [--include-53]
# ==============================================================================
set -uo pipefail

TZ_TARGET="America/Bogota"
BANDWIDTH_MBPS="300"
TARGET_OBFS=""
INCLUDE_53=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --tz) TZ_TARGET="${2:-America/Bogota}"; shift 2 ;;
        --mbps) BANDWIDTH_MBPS="${2:-300}"; shift 2 ;;
        --obfs) TARGET_OBFS="${2:-}"; shift 2 ;;
        --include-53) INCLUDE_53=1; shift ;;
        *) shift ;;
    esac
done

GREEN='\033[1;32m'
YELLOW='\033[1;33m'
CYAN='\033[1;36m'
RED='\033[1;31m'
WHITE='\033[1;37m'
NC='\033[0m'

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
    echo -e "${RED}[ERROR] Ejecuta este script como root.${NC}"
    exit 1
fi

echo -e "${CYAN}============================================================${NC}"
echo -e "${WHITE}   ⚡ ACTIVADOR UDP PRO 24/7 — ESTÁNDAR CRIS UDP ⚡${NC}"
echo -e "${CYAN}============================================================${NC}"

PUB_IF=$(ip -4 route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i=="dev") {print $(i+1); exit}}')
[[ -z "$PUB_IF" ]] && PUB_IF="eth0"

# 1. Detectar stack existente o instalar Hysteria v1.3.5 desde cero (modo activador)
HYST_SVC=""
HYST_CONF=""
HYST_BIN=""
HYST_CERT=""
HYST_KEY=""

if [[ -f /etc/adm-lite/HYSTERIA/config.json && -f /etc/systemd/system/hysteria.service ]]; then
    HYST_SVC="hysteria.service"
    HYST_CONF="/etc/adm-lite/HYSTERIA/config.json"
    HYST_BIN="/bin/hysteria"
    HYST_CERT="/etc/adm-lite/HYSTERIA/udp.server.crt"
    HYST_KEY="/etc/adm-lite/HYSTERIA/udp.server.key"
elif [[ -f /etc/hysteria/config.json && -f /etc/systemd/system/hysteria-server.service ]]; then
    HYST_SVC="hysteria-server.service"
    HYST_CONF="/etc/hysteria/config.json"
    HYST_BIN="/usr/local/bin/hysteria1"
    HYST_CERT="/etc/hysteria/server.crt"
    HYST_KEY="/etc/hysteria/server.key"
else
    echo -e "${YELLOW}[*]${NC} Instalando Hysteria v1.3.5 oficial desde cero..."
    HYST_SVC="hysteria-server.service"
    HYST_CONF="/etc/hysteria/config.json"
    HYST_BIN="/usr/local/bin/hysteria1"
    HYST_CERT="/etc/hysteria/server.crt"
    HYST_KEY="/etc/hysteria/server.key"
    mkdir -p /etc/hysteria
    ARCH=$(uname -m)
    if [[ "$ARCH" == "aarch64" || "$ARCH" == "arm64" ]]; then
        HY_URL="https://github.com/apernet/hysteria/releases/download/v1.3.5/hysteria-linux-arm64"
    else
        HY_URL="https://github.com/apernet/hysteria/releases/download/v1.3.5/hysteria-linux-amd64"
    fi
    curl -fsSL "$HY_URL" -o "$HYST_BIN" || wget -qO "$HYST_BIN" "$HY_URL"
    chmod 755 "$HYST_BIN"
    ln -sfn "$HYST_BIN" /usr/local/bin/hysteria
    openssl req -x509 -newkey rsa:2048 -days 3650 -nodes \
        -keyout "$HYST_KEY" -out "$HYST_CERT" -subj "/CN=crisdev.online" >/dev/null 2>&1
    cat > "/etc/systemd/system/${HYST_SVC}" << EOF_UNIT
[Unit]
Description=CRIS UDP Hysteria v1.3.5 Server
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=root
WorkingDirectory=/etc/hysteria
ExecStart=${HYST_BIN} -c ${HYST_CONF} server
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF_UNIT
    local_init_obfs="${TARGET_OBFS:-crisdev}"
    cat > "$HYST_CONF" << EOF_INIT
{
  "listen": ":36712",
  "cert": "${HYST_CERT}",
  "key": "${HYST_KEY}",
  "obfs": "${local_init_obfs}",
  "auth": {
    "mode": "external",
    "config": {
      "cmd": "/usr/local/bin/crisdev-hyst-auth"
    }
  }
}
EOF_INIT
fi

echo -e "${GREEN}[✔]${NC} Servicio : ${WHITE}${HYST_SVC}${NC} | Config: ${WHITE}${HYST_CONF}${NC}"
echo -e "${GREEN}[✔]${NC} Interfaz : ${WHITE}${PUB_IF}${NC} | OBFS: ${WHITE}${TARGET_OBFS:-preservar actual}${NC}"

# 2. Respaldo de seguridad previo
BK_FILE="/root/backup-udp-$(date +%F-%H%M).tgz"
tar czf "$BK_FILE" "$HYST_CONF" "/etc/systemd/system/${HYST_SVC}" /etc/sysctl.d 2>/dev/null || true
echo -e "${GREEN}[✔]${NC} Respaldo : ${WHITE}${BK_FILE}${NC}"

# 3. Swap de 1 GB si la VPS no tiene swap (evita OOM Killer)
SWAP_TOTAL=$(free -m | awk '/^Swap:/ {print $2}')
if [[ "${SWAP_TOTAL:-0}" -eq 0 ]]; then
    echo -e "${YELLOW}[*]${NC} Creando Swap de 1 GB (/swapfile)..."
    if fallocate -l 1G /swapfile 2>/dev/null || dd if=/dev/zero of=/swapfile bs=1M count=1024 status=none; then
        chmod 600 /swapfile
        mkswap /swapfile >/dev/null 2>&1
        swapon /swapfile >/dev/null 2>&1 || true
        grep -q '^/swapfile ' /etc/fstab 2>/dev/null || echo '/swapfile none swap sw 0 0' >> /etc/fstab
        echo -e "${GREEN}[✔]${NC} Swap de 1 GB activo y persistente."
    fi
fi

# 4. Tuning Kernel UDP + BBR escalado según RAM
RAM_MB=$(free -m | awk '/^Mem:/ {print $2}')
if [[ "${RAM_MB:-2048}" -ge 6000 ]]; then
    UDP_BUF=67108864   # 64 MB
else
    UDP_BUF=33554432   # 32 MB
fi

modprobe tcp_bbr 2>/dev/null || true
mkdir -p /etc/sysctl.d
cat > /etc/sysctl.d/99-udp-pro-tuning.conf << EOF_SYSCTL
# UDP PRO — Kernel Buffers, BBR & Anti-Drop Tuning (Estándar CRIS UDP)
vm.swappiness = 10
vm.vfs_cache_pressure = 50

net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr
net.ipv4.ip_forward = 1
net.ipv4.conf.all.rp_filter = 0
net.ipv4.conf.${PUB_IF}.rp_filter = 0

net.core.rmem_max = ${UDP_BUF}
net.core.wmem_max = ${UDP_BUF}
net.core.rmem_default = 262144
net.core.wmem_default = 262144
net.core.optmem_max = 2097152
net.ipv4.udp_rmem_min = 65536
net.ipv4.udp_wmem_min = 65536
net.ipv4.udp_mem = 65536 131072 262144

net.core.netdev_max_backlog = 65535
net.core.netdev_budget = 600
net.core.netdev_budget_usecs = 8000
net.core.somaxconn = 65535
net.ipv4.tcp_max_syn_backlog = 65535
net.netfilter.nf_conntrack_max = 262144
net.netfilter.nf_conntrack_udp_timeout = 30
net.netfilter.nf_conntrack_udp_timeout_stream = 60
fs.file-max = 2097152
EOF_SYSCTL
sysctl --system >/dev/null 2>&1 || sysctl -p /etc/sysctl.d/99-udp-pro-tuning.conf >/dev/null 2>&1 || true
echo -e "${GREEN}[✔]${NC} Kernel UDP optimizado (rmem/wmem=$((UDP_BUF / 1048576)) MB, BBR + fq, budget=600)."

# 5. Autenticador dinámico SSH en tiempo real (soporta yescrypt/SHA-512, sin reiniciar Hysteria)
AUTH_HELPER="/usr/local/bin/crisdev-hyst-auth"
cat > "$AUTH_HELPER" << 'PYAUTH'
#!/usr/bin/env python3
import crypt, hmac, os, pwd, spwd, sys, time

def main():
    if len(sys.argv) < 3:
        sys.exit(1)
    auth_str = sys.argv[2].strip()
    if ":" not in auth_str:
        sys.exit(1)
    user, password = auth_str.split(":", 1)
    user = user.strip()
    if not user or user == "root":
        sys.exit(1)
    try:
        pw = pwd.getpwnam(user)
        if pw.pw_uid < 1000:
            sys.exit(1)
        sp = spwd.getspnam(user)
    except KeyError:
        sys.exit(1)
    h = sp.sp_pwdp or ""
    if not h or h.startswith("!") or h.startswith("*"):
        sys.exit(1)
    if sp.sp_expire and sp.sp_expire > 0 and int(time.time() // 86400) > sp.sp_expire:
        sys.exit(1)
    try:
        calc = crypt.crypt(password, h)
        if calc and hmac.compare_digest(calc, h):
            sys.exit(0)
    except Exception:
        pass
    udir = f"/etc/adm-lite/userDIR/{user}"
    if os.path.isfile(udir):
        try:
            with open(udir, "r", encoding="utf-8", errors="ignore") as f:
                for ln in f:
                    if ln.lower().startswith("senha:"):
                        stored = ln.split(":", 1)[1].strip()
                        if stored and hmac.compare_digest(stored, password):
                            sys.exit(0)
        except Exception:
            pass
    sys.exit(1)

if __name__ == "__main__":
    main()
PYAUTH
chmod 755 "$AUTH_HELPER"

# 6. Estandarizar config.json (mismo OBFS, ventanas QUIC, MTU 1280 y auth dinámico)
python3 - "$HYST_CONF" "$BANDWIDTH_MBPS" "$TARGET_OBFS" "$AUTH_HELPER" << 'PYEOF'
import json, os, re, sys

conf_path, mbps, target_obfs, auth_helper = sys.argv[1], int(sys.argv[2]), sys.argv[3].strip(), sys.argv[4]
with open(conf_path, "r", encoding="utf-8") as f:
    raw = f.read()

cleaned = re.sub(r'(?m)^\s*//.*$', '', raw)
data = json.loads(cleaned)

data["listen"] = data.get("listen") or ":36712"
data["protocol"] = "udp"
if target_obfs:
    data["obfs"] = target_obfs
elif not data.get("obfs"):
    data["obfs"] = "crisdev"
data["up"] = f"{mbps} Mbps"
data["up_mbps"] = mbps
data["down"] = f"{mbps} Mbps"
data["down_mbps"] = mbps
data["disable_udp"] = False
data["recv_window_conn"] = 16777216      # 16 MB por conexión
data["recv_window_client"] = 67108864    # 64 MB por cliente
data["max_conn_client"] = 2048
data["disable_mtu_discovery"] = True     # Paridad exacta con UDPHelper.java (1280B 4G/LTE)
data["auth"] = {"mode": "external", "config": {"cmd": auth_helper}}

with open(conf_path + ".tmp", "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2, ensure_ascii=False)
    f.write("\n")
with open(conf_path + ".tmp", "r", encoding="utf-8") as f:
    json.load(f)
os.replace(conf_path + ".tmp", conf_path)
print(f"OK listen={data['listen']} obfs={data['obfs']} bw={mbps}Mbps auth=crisdev-hyst-auth")
PYEOF
echo -e "${GREEN}[✔]${NC} config.json estandarizado al perfil CRIS UDP (obfs=${TARGET_OBFS}, MTU 1280, auth dinámico SSH)."

# 7. Hardening Systemd: Restart=always, OOMScoreAdjust=-800, LimitNOFILE=524288
DROP_DIR="/etc/systemd/system/${HYST_SVC}.d"
mkdir -p "$DROP_DIR"
cat > "${DROP_DIR}/99-udp-pro.conf" << 'EOF_DROP'
[Unit]
StartLimitIntervalSec=0

[Service]
Restart=always
RestartSec=3
OOMScoreAdjust=-800
LimitNOFILE=524288
MemoryMax=1G
Environment=HYSTERIA_LOG_LEVEL=warn
EOF_DROP

# 8. Cuota journald + Zona horaria
mkdir -p /etc/systemd/journald.conf.d
cat > /etc/systemd/journald.conf.d/99-udp-limits.conf << 'EOF_JRN'
[Journal]
SystemMaxUse=150M
RuntimeMaxUse=48M
MaxRetentionSec=7day
Compress=yes
EOF_JRN
systemctl restart systemd-journald >/dev/null 2>&1 || true
journalctl --vacuum-size=150M >/dev/null 2>&1 || true

if [[ -n "$TZ_TARGET" && -f "/usr/share/zoneinfo/${TZ_TARGET}" ]]; then
    timedatectl set-timezone "$TZ_TARGET" >/dev/null 2>&1 || ln -fs "/usr/share/zoneinfo/${TZ_TARGET}" /etc/localtime
fi

# 9. Reglas iptables NAT (REDIRECT igual a SSH-CRIS: 10000:65000 + 443 + opcional 53) y MANGLE (MSS 1360)
HYST_PORT=$(python3 -c "import json; d=json.load(open('$HYST_CONF')); print(str(d.get('listen',':36712')).split(':')[-1])" 2>/dev/null)
[[ -z "$HYST_PORT" || ! "$HYST_PORT" =~ ^[0-9]+$ ]] && HYST_PORT="36712"

apply_cris_udp_iptables() {
    # Cadena dedicada limpia (mismo patrón REDIRECT que tus VPS)
    iptables -t nat -N CRIS_UDP_HOP 2>/dev/null || true
    iptables -t nat -F CRIS_UDP_HOP 2>/dev/null || true
    iptables -t nat -A CRIS_UDP_HOP -p udp --dport "$HYST_PORT" -j ACCEPT
    iptables -t nat -A CRIS_UDP_HOP -p udp --dport 10000:65000 -j REDIRECT --to-ports "$HYST_PORT"
    iptables -t nat -A CRIS_UDP_HOP -p udp --dport 443 -j REDIRECT --to-ports "$HYST_PORT"
    if [[ "$INCLUDE_53" -eq 1 ]]; then
        iptables -t nat -A CRIS_UDP_HOP -p udp --dport 53 -j REDIRECT --to-ports "$HYST_PORT"
    fi
    iptables -t nat -C PREROUTING -p udp -j CRIS_UDP_HOP 2>/dev/null || \
        iptables -t nat -I PREROUTING 1 -p udp -j CRIS_UDP_HOP

    # Abrir puertos UDP en INPUT sin duplicados
    for _p in "$HYST_PORT" 443; do
        iptables -C INPUT -p udp --dport "$_p" -j ACCEPT 2>/dev/null || \
            iptables -I INPUT 1 -p udp --dport "$_p" -j ACCEPT 2>/dev/null || true
    done

    # Mangle TCPMSS 1360 + PMTU (idéntico a tus VPS para evitar congelamiento en 4G/LTE)
    iptables -t mangle -C PREROUTING -p tcp --tcp-flags SYN,RST SYN -m tcpmss --mss 1361:65535 -j TCPMSS --set-mss 1360 2>/dev/null || \
        iptables -t mangle -A PREROUTING -p tcp --tcp-flags SYN,RST SYN -m tcpmss --mss 1361:65535 -j TCPMSS --set-mss 1360 2>/dev/null || true
    iptables -t mangle -C POSTROUTING -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --clamp-mss-to-pmtu 2>/dev/null || \
        iptables -t mangle -A POSTROUTING -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --clamp-mss-to-pmtu 2>/dev/null || true
    iptables -t mangle -C POSTROUTING -p tcp --tcp-flags SYN,RST SYN -m tcpmss --mss 1361:65535 -j TCPMSS --set-mss 1360 2>/dev/null || \
        iptables -t mangle -A POSTROUTING -p tcp --tcp-flags SYN,RST SYN -m tcpmss --mss 1361:65535 -j TCPMSS --set-mss 1360 2>/dev/null || true
}

systemctl daemon-reload
systemctl enable "$HYST_SVC" >/dev/null 2>&1 || true
systemctl restart "$HYST_SVC"
sleep 1
apply_cris_udp_iptables

# Persistir iptables si netfilter-persistent existe
command -v netfilter-persistent >/dev/null 2>&1 && netfilter-persistent save >/dev/null 2>&1 || true

# 10. Watchdog 24/7 cada 2 minutos
cat > /usr/local/bin/udp-pro-watchdog.sh << EOF_WD
#!/usr/bin/env bash
SVC="${HYST_SVC}"
PORT="${HYST_PORT}"
INC53="${INCLUDE_53}"

if ! systemctl is-active --quiet "\$SVC" 2>/dev/null || ! ss -uln 2>/dev/null | grep -qE "[:.]\${PORT}[[:space:]]"; then
    systemctl restart "\$SVC" >/dev/null 2>&1 || true
fi

if ! iptables -t nat -C PREROUTING -p udp -j CRIS_UDP_HOP 2>/dev/null; then
    iptables -t nat -N CRIS_UDP_HOP 2>/dev/null || true
    iptables -t nat -F CRIS_UDP_HOP 2>/dev/null || true
    iptables -t nat -A CRIS_UDP_HOP -p udp --dport "\$PORT" -j ACCEPT
    iptables -t nat -A CRIS_UDP_HOP -p udp --dport 10000:65000 -j REDIRECT --to-ports "\$PORT"
    iptables -t nat -A CRIS_UDP_HOP -p udp --dport 443 -j REDIRECT --to-ports "\$PORT"
    [[ "\$INC53" -eq 1 ]] && iptables -t nat -A CRIS_UDP_HOP -p udp --dport 53 -j REDIRECT --to-ports "\$PORT"
    iptables -t nat -I PREROUTING 1 -p udp -j CRIS_UDP_HOP 2>/dev/null || true
fi
EOF_WD
chmod 755 /usr/local/bin/udp-pro-watchdog.sh
cat > /etc/cron.d/udp-pro-watchdog << 'EOF_CRON'
*/2 * * * * root /usr/local/bin/udp-pro-watchdog.sh >/dev/null 2>&1
EOF_CRON
chmod 644 /etc/cron.d/udp-pro-watchdog

echo ""
echo -e "${CYAN}============================================================${NC}"
if systemctl is-active --quiet "$HYST_SVC"; then
    echo -e "${GREEN}  ✔ CRIS UDP PRO ACTIVO Y BLINDADO 24/7 (${HYST_SVC})${NC}"
else
    echo -e "${RED}  ✘ Error al iniciar ${HYST_SVC}${NC}"
    exit 1
fi
ACTUAL_OBFS=$(python3 -c "import json; print(json.load(open('$HYST_CONF')).get('obfs',''))" 2>/dev/null)
echo -e "${WHITE}  • Puerto interno : UDP :${HYST_PORT}${NC}"
echo -e "${WHITE}  • REDIRECT NAT   : UDP 10000:65000 + UDP 443 -> :${HYST_PORT}${NC}"
echo -e "${WHITE}  • OBFS (actual)  : ${ACTUAL_OBFS}${NC}"
echo -e "${WHITE}  • Auth           : Dinámico (cualquier usuario SSH)${NC}"
echo -e "${WHITE}  • MSS Clamping   : 1360 + PMTU | Kernel: $((UDP_BUF / 1048576)) MB + BBR${NC}"
echo -e "${CYAN}============================================================${NC}"
