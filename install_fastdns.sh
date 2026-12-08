#!/usr/bin/env bash
# ==============================================================================
# HTTP CONEXIÓN - FlashDNS (MasterDnsVPN) + SlowDNS (DNSTT) + dns-demux Manager
# ==============================================================================
set -Euo pipefail

VERSION="3.0.0-flash"
TITLE="HTTP CONEXIÓN - FlashDNS & SlowDNS Manager"

REPO_RAW="https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main"
MASTERDNS_TAG="v2026.11.18.210322-7198b45"

SLOW_DIR="/etc/slowdns"
SLOW_CONF="${SLOW_DIR}/slowdns.conf"
SLOW_KEY="${SLOW_DIR}/server.key"
SLOW_PUB="${SLOW_DIR}/server.pub"
SLOW_NS_FILE="${SLOW_DIR}/ns.txt"
SLOW_BIN="/usr/local/bin/dnstt-server"
SLOW_SERVICE="/etc/systemd/system/slowdns.service"
SLOW_IPTABLES="${SLOW_DIR}/iptables.sh"
SLOW_LOG="/var/log/slowdns.log"

FLASH_DIR="/etc/flashdns"
FLASH_CONF="${FLASH_DIR}/flashdns.conf"
FLASH_TOML="${FLASH_DIR}/server_config.toml"
FLASH_KEY_FILE="${FLASH_DIR}/encrypt_key.txt"
FLASH_DOMAINS_FILE="${FLASH_DIR}/domains.txt"
FLASH_BIN="/usr/local/bin/masterdnsvpn-server"
FLASH_SERVICE="/etc/systemd/system/flashdns-master.service"
FLASH_IPTABLES="${FLASH_DIR}/iptables.sh"
FLASH_LOG="/var/log/flashdns-master.log"

DEMUX_DIR="/opt/dns-demux"
DEMUX_BIN="/usr/local/bin/dns-demux"
DEMUX_SERVICE="/etc/systemd/system/dns-demux.service"
DEMUX_LOG="/var/log/dns-demux.log"

SYSCTL_CONF="/etc/sysctl.d/99-flashdns.conf"

DEFAULT_SLOW_PORT="5300"
DEFAULT_FLASH_PORT="5302"
DEFAULT_DEMUX_PORT="5355"
DEFAULT_SSH_PORT="22"

red='\033[1;31m'
green='\033[1;32m'
cyan='\033[1;36m'
yellow='\033[1;33m'
blue='\033[1;34m'
neon='\033[1;38;2;0;255;127m'
white='\033[1;37m'
dim='\033[2m'
reset='\033[0m'

ok()   { printf '%b✔%b %s\n' "$green" "$reset" "$*"; }
info() { printf '%bℹ%b %s\n' "$cyan" "$reset" "$*"; }
warn() { printf '%b⚠%b %s\n' "$yellow" "$reset" "$*"; }
fail() { printf '%b✘%b %s\n' "$red" "$reset" "$*" >&2; }

need_root() {
    if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
        fail "Este script debe ejecutarse como root o con sudo."
        exit 1
    fi
}

line() {
    printf '%b%s%b\n' "$cyan" "==================================================================" "$reset"
}

banner() {
    clear
    line
    printf '%b  ⚡  %s (v%s)  ⚡%b\n' "$neon" "$TITLE" "$VERSION" "$reset"
    printf '%b     FlashDNS (MasterDnsVPN SOCKS5) + SlowDNS (DNSTT) + dns-demux%b\n' "$dim" "$reset"
    line
}

pause() {
    echo
    printf '%b* Presiona ENTER para continuar...%b' "$yellow" "$reset"
    read -r _ || true
}

detect_arch() {
    case "$(uname -m)" in
        x86_64|amd64) echo "amd64" ;;
        aarch64|arm64) echo "arm64" ;;
        armv7l|armhf) echo "arm" ;;
        *) return 1 ;;
    esac
}

get_public_ip() {
    local ip
    ip=$(curl -4 -sSL --connect-timeout 3 https://api.ipify.org 2>/dev/null || \
         curl -4 -sSL --connect-timeout 3 https://icanhazip.com 2>/dev/null || \
         curl -4 -sSL --connect-timeout 3 https://ifconfig.me 2>/dev/null || \
         hostname -I 2>/dev/null | awk '{print $1}')
    echo "${ip:-127.0.0.1}" | tr -d ' \n\r'
}

normalize_base_domain() {
    local d="${1,,}"
    d="${d// /}"
    while [[ "$d" == *. ]]; do d="${d%.}"; done
    if [[ "$d" == f.* ]]; then
        d="${d#f.}"
    fi
    echo "$d"
}

format_flash_domain() {
    local d="${1,,}"
    d="${d// /}"
    while [[ "$d" == *. ]]; do d="${d%.}"; done
    if [[ "$d" == f.* ]]; then
        echo "$d"
    else
        echo "f.${d}"
    fi
}

build_flash_domains_csv() {
    local raw="$1"
    local out="" token clean fdom
    IFS=',;' read -ra tokens <<< "$raw"
    for token in "${tokens[@]}"; do
        clean="${token// /}"
        [[ -z "$clean" ]] && continue
        fdom="$(format_flash_domain "$clean")"
        if [[ -z "$out" ]]; then
            out="$fdom"
        elif [[ ",$out," != *",$fdom,"* ]]; then
            out="${out},${fdom}"
        fi
    done
    echo "$out"
}

install_dependencies() {
    info "Verificando dependencias del sistema..."
    if command -v apt-get >/dev/null 2>&1; then
        DEBIAN_FRONTEND=noninteractive apt-get update -qq >/dev/null 2>&1 || true
        DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
            curl wget iptables net-tools ca-certificates dnsutils lsof tar openssl >/dev/null 2>&1 || true
    elif command -v dnf >/dev/null 2>&1; then
        dnf install -y -q curl wget iptables net-tools ca-certificates bind-utils lsof tar openssl >/dev/null 2>&1 || true
    elif command -v yum >/dev/null 2>&1; then
        yum install -y -q curl wget iptables net-tools ca-certificates bind-utils lsof tar openssl >/dev/null 2>&1 || true
    fi
    ok "Dependencias base verificadas."
}

ensure_go_toolchain() {
    if command -v go >/dev/null 2>&1; then
        return 0
    fi
    info "Instalando compilador Go para compilar dns-demux..."
    if command -v apt-get >/dev/null 2>&1; then
        DEBIAN_FRONTEND=noninteractive apt-get update -qq >/dev/null 2>&1 || true
        DEBIAN_FRONTEND=noninteractive apt-get install -y -qq golang-go >/dev/null 2>&1 || \
        DEBIAN_FRONTEND=noninteractive apt-get install -y -qq golang >/dev/null 2>&1 || true
    elif command -v dnf >/dev/null 2>&1; then
        dnf install -y -q golang >/dev/null 2>&1 || true
    elif command -v yum >/dev/null 2>&1; then
        yum install -y -q golang >/dev/null 2>&1 || true
    fi
    if command -v go >/dev/null 2>&1; then
        return 0
    fi
    local arch go_arch go_ver="1.22.5" tmp_tgz="/tmp/go.tar.gz"
    arch="$(detect_arch)" || return 1
    case "$arch" in
        amd64) go_arch="amd64" ;;
        arm64) go_arch="arm64" ;;
        arm)   go_arch="armv6l" ;;
    esac
    curl -fsSL --retry 3 --connect-timeout 10 "https://go.dev/dl/go${go_ver}.linux-${go_arch}.tar.gz" -o "$tmp_tgz" 2>/dev/null || return 1
    rm -rf /usr/local/go
    tar -C /usr/local -xzf "$tmp_tgz" 2>/dev/null || { rm -f "$tmp_tgz"; return 1; }
    rm -f "$tmp_tgz"
    ln -sfn /usr/local/go/bin/go /usr/local/bin/go 2>/dev/null || true
    export PATH="/usr/local/go/bin:$PATH"
    command -v go >/dev/null 2>&1
}

install_dnstt_binary() {
    local arch script_dir
    arch="$(detect_arch)" || {
        fail "Arquitectura no soportada: $(uname -m)"
        return 1
    }
    if [[ -x "$SLOW_BIN" ]] && head -c 4 "$SLOW_BIN" 2>/dev/null | grep -q 'ELF'; then
        ok "Binario dnstt-server existente en $SLOW_BIN."
        return 0
    fi
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
    if [[ -f "${script_dir}/dnstt-server-${arch}" ]]; then
        cp -f "${script_dir}/dnstt-server-${arch}" "$SLOW_BIN"
    elif [[ -f "${script_dir}/dnstt-server" ]]; then
        cp -f "${script_dir}/dnstt-server" "$SLOW_BIN"
    elif [[ -x "/bin/dnstt-server" ]]; then
        cp -f "/bin/dnstt-server" "$SLOW_BIN"
    else
        info "Descargando dnstt-server (${arch})..."
        local downloaded=0 u
        local urls=(
            "${REPO_RAW}/dnstt-server-${arch}"
            "https://dnstt.network/dnstt-server-linux-${arch}"
        )
        for u in "${urls[@]}"; do
            if curl -fsSL --retry 3 --connect-timeout 8 "$u" -o "$SLOW_BIN" 2>/dev/null || \
               wget -q -T 8 "$u" -O "$SLOW_BIN" 2>/dev/null; then
                if head -c 4 "$SLOW_BIN" 2>/dev/null | grep -q 'ELF'; then
                    downloaded=1
                    break
                fi
            fi
        done
        if [[ $downloaded -eq 0 ]]; then
            fail "No se pudo descargar dnstt-server."
            return 1
        fi
    fi
    chmod 755 "$SLOW_BIN"
    ln -sfn "$SLOW_BIN" /bin/dnstt-server 2>/dev/null || true
    ok "Binario dnstt-server instalado."
}

test_binary_exec() {
    local bin="$1"
    [[ -x "$bin" ]] || return 1
    head -c 4 "$bin" 2>/dev/null | grep -q 'ELF' || return 1
    local rc=0
    if command -v timeout >/dev/null 2>&1; then
        timeout 2 "$bin" -h >/dev/null 2>&1 || rc=$?
    else
        "$bin" -h >/dev/null 2>&1 || rc=$?
    fi
    # rc 132 = SIGILL (ej. binario AVX2 en CPU antigua); 126/127 = no ejecutable
    [[ $rc -ne 126 && $rc -ne 127 && $rc -ne 132 ]]
}

install_masterdns_binary() {
    if test_binary_exec "$FLASH_BIN"; then
        ok "Binario masterdnsvpn-server existente en $FLASH_BIN."
        return 0
    fi

    local arch asset_list=()
    arch="$(detect_arch)" || {
        fail "Arquitectura no soportada: $(uname -m)"
        return 1
    }
    case "$arch" in
        amd64)
            asset_list=("MasterDnsVPN_Server_Linux_AMD64.tar.gz" "MasterDnsVPN_Server_Linux-Legacy_AMD64.tar.gz")
            ;;
        arm64)
            asset_list=("MasterDnsVPN_Server_Linux_ARM64.tar.gz" "MasterDnsVPN_Server_Linux-Legacy_ARM64.tar.gz")
            ;;
        arm)
            asset_list=("MasterDnsVPN_Server_Linux_ARMV7.tar.gz" "MasterDnsVPN_Server_Linux_ARMV6.tar.gz")
            ;;
    esac

    local tmp_dir="/tmp/flashdns_dl_$$"
    mkdir -p "$tmp_dir" /usr/local/bin
    local installed=0 asset url candidate
    for asset in "${asset_list[@]}"; do
        for url in \
            "https://github.com/masterking32/MasterDnsVPN/releases/download/${MASTERDNS_TAG}/${asset}" \
            "https://github.com/masterking32/MasterDnsVPN/releases/latest/download/${asset}"; do
            info "Descargando ${asset}..."
            rm -rf "${tmp_dir:?}/"*
            if curl -fsSL --retry 3 --connect-timeout 12 "$url" -o "${tmp_dir}/pkg.tar.gz" 2>/dev/null || \
               wget -q -T 12 "$url" -O "${tmp_dir}/pkg.tar.gz" 2>/dev/null; then
                tar -xzf "${tmp_dir}/pkg.tar.gz" -C "$tmp_dir" 2>/dev/null || continue
                candidate=$(find "$tmp_dir" -maxdepth 3 -type f ! -name "*.tar.gz" ! -name "*.toml*" ! -name "*.txt" ! -name "*.md" | head -n 1)
                if [[ -n "$candidate" && -f "$candidate" ]]; then
                    chmod 755 "$candidate"
                    if test_binary_exec "$candidate"; then
                        mv -f "$candidate" "$FLASH_BIN"
                        chmod 755 "$FLASH_BIN"
                        installed=1
                        break 2
                    fi
                fi
            fi
        done
    done
    rm -rf "$tmp_dir"

    if [[ $installed -eq 1 ]]; then
        ok "Binario masterdnsvpn-server instalado en $FLASH_BIN."
        return 0
    fi
    fail "No se pudo descargar/validar masterdnsvpn-server."
    return 1
}

install_dns_demux() {
    local script_dir force_rebuild="${1:-0}"
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"

    mkdir -p "$DEMUX_DIR" /usr/local/bin
    if [[ -f "${script_dir}/dns-demux/main.go" ]]; then
        cp -f "${script_dir}/dns-demux/main.go" "${DEMUX_DIR}/main.go"
        [[ -f "${script_dir}/dns-demux/go.mod" ]] && cp -f "${script_dir}/dns-demux/go.mod" "${DEMUX_DIR}/go.mod"
    elif [[ ! -s "${DEMUX_DIR}/main.go" ]] || [[ "$force_rebuild" == "1" ]]; then
        info "Descargando código fuente de dns-demux..."
        curl -fsSL --retry 3 --connect-timeout 10 "${REPO_RAW}/dns-demux/main.go" -o "${DEMUX_DIR}/main.go" 2>/dev/null || \
        wget -q -T 10 "${REPO_RAW}/dns-demux/main.go" -O "${DEMUX_DIR}/main.go" 2>/dev/null || true
        curl -fsSL --retry 3 --connect-timeout 10 "${REPO_RAW}/dns-demux/go.mod" -o "${DEMUX_DIR}/go.mod" 2>/dev/null || true
    fi

    if [[ ! -s "${DEMUX_DIR}/go.mod" ]]; then
        cat > "${DEMUX_DIR}/go.mod" <<'EOF'
module crisdev/dns-demux

go 1.18
EOF
    fi

    if [[ ! -s "${DEMUX_DIR}/main.go" ]]; then
        fail "No se encontró ${DEMUX_DIR}/main.go ni pudo descargarse."
        return 1
    fi

    if [[ -x "$DEMUX_BIN" && "$force_rebuild" != "1" ]] && [[ "${DEMUX_BIN}" -nt "${DEMUX_DIR}/main.go" ]]; then
        ok "Binario dns-demux actualizado en $DEMUX_BIN."
        return 0
    fi

    ensure_go_toolchain || {
        fail "No se pudo instalar Go para compilar dns-demux."
        return 1
    }

    info "Compilando dns-demux (pool UDP + strip/append EDNS0 + compresión RFC 1035)..."
    local tmp_bin="${DEMUX_BIN}.new"
    if (cd "$DEMUX_DIR" && CGO_ENABLED=0 go build -ldflags="-s -w" -o "$tmp_bin" ./main.go); then
        chmod 755 "$tmp_bin"
        mv -f "$tmp_bin" "$DEMUX_BIN"
        ok "dns-demux compilado e instalado en $DEMUX_BIN."
        return 0
    fi
    rm -f "$tmp_bin"
    fail "Error compilando dns-demux."
    return 1
}

free_port_53() {
    info "Liberando puerto 53 UDP..."
    local resolved_conf="/etc/systemd/resolved.conf"
    if [[ -f "$resolved_conf" ]]; then
        if grep -q "DNSStubListener" "$resolved_conf" 2>/dev/null; then
            sed -i 's/^#\?DNSStubListener=.*/DNSStubListener=no/' "$resolved_conf"
        else
            echo "DNSStubListener=no" >> "$resolved_conf"
        fi
        if grep -q "127.0.0.53" /etc/resolv.conf 2>/dev/null; then
            rm -f /etc/resolv.conf
            cat > /etc/resolv.conf <<'EOF'
nameserver 1.1.1.1
nameserver 8.8.8.8
nameserver 1.0.0.1
EOF
        fi
        systemctl restart systemd-resolved 2>/dev/null || true
    fi
    # Detener legacy fastdns.service si existiera de versiones anteriores
    if [[ -f /etc/systemd/system/fastdns.service ]]; then
        systemctl stop fastdns.service 2>/dev/null || true
        systemctl disable fastdns.service 2>/dev/null || true
        rm -f /etc/systemd/system/fastdns.service
        systemctl daemon-reload 2>/dev/null || true
    fi
    if command -v fuser >/dev/null 2>&1; then
        fuser -k 53/udp 2>/dev/null || true
    fi
    ok "Puerto 53 UDP verificado."
}

tune_system() {
    info "Aplicando tuning de kernel para tráfico DNS UDP..."
    mkdir -p /etc/sysctl.d
    cat > "$SYSCTL_CONF" <<'EOF'
# FlashDNS + SlowDNS High Performance UDP Tuning
net.core.rmem_max=26214400
net.core.rmem_default=26214400
net.core.wmem_max=26214400
net.core.wmem_default=26214400
net.core.netdev_max_backlog=10000
net.ipv4.udp_rmem_min=16384
net.ipv4.udp_wmem_min=16384
net.ipv4.ip_forward=1
net.netfilter.nf_conntrack_udp_timeout=120
net.netfilter.nf_conntrack_udp_timeout_stream=300
EOF
    sysctl --system >/dev/null 2>&1 || sysctl -p "$SYSCTL_CONF" >/dev/null 2>&1 || true

    if [[ -f /etc/ssh/sshd_config ]]; then
        sed -i '/^#\?MaxStartups/d;/^#\?MaxSessions/d;/^#\?ClientAliveInterval/d;/^#\?ClientAliveCountMax/d' /etc/ssh/sshd_config
        {
            echo "MaxStartups 100:30:500"
            echo "MaxSessions 100"
            echo "ClientAliveInterval 10"
            echo "ClientAliveCountMax 6"
        } >> /etc/ssh/sshd_config
        systemctl restart ssh >/dev/null 2>&1 || systemctl restart sshd >/dev/null 2>&1 || true
    fi
    ok "Kernel optimizado."
}

ensure_keys() {
    mkdir -p "$SLOW_DIR" "$FLASH_DIR"
    if [[ ! -s "$SLOW_KEY" || ! -s "$SLOW_PUB" ]]; then
        if [[ -x "$SLOW_BIN" ]]; then
            info "Generando par de claves Curve25519 (server.key / server.pub)..."
            "$SLOW_BIN" -gen-key -privkey-file "$SLOW_KEY" -pubkey-file "$SLOW_PUB" >/dev/null 2>&1 || true
        fi
        if [[ ! -s "$SLOW_PUB" ]]; then
            openssl rand -hex 32 > "$SLOW_PUB"
        fi
        [[ -f "$SLOW_KEY" ]] && chmod 600 "$SLOW_KEY"
        chmod 644 "$SLOW_PUB"
    fi
    # FlashDNS usa los primeros 32 caracteres de server.pub (coincide con FlashDnsOptions.normalizeEncryptionKey)
    local pub_hex key32
    pub_hex="$(tr -d ' \n\r' < "$SLOW_PUB")"
    key32="${pub_hex:0:32}"
    printf '%s' "$key32" > "$FLASH_KEY_FILE"
    chmod 600 "$FLASH_KEY_FILE"
    ok "Claves sincronizadas (server.pub -> encrypt_key.txt [32 chars])."
}

write_iptables_scripts() {
    mkdir -p "$SLOW_DIR" "$FLASH_DIR"
    local script_body='#!/bin/bash
ACTION="${1:-apply}"
CALLER="${2:-auto}"

clear_all_dns_redirects() {
    local p
    for p in 5300 5302 5355; do
        while iptables -t nat -C PREROUTING -p udp -m udp --dport 53 -j REDIRECT --to-ports "$p" >/dev/null 2>&1; do
            iptables -t nat -D PREROUTING -p udp -m udp --dport 53 -j REDIRECT --to-ports "$p" >/dev/null 2>&1 || break
        done
        while iptables -t nat -C PREROUTING -p udp --dport 53 -j REDIRECT --to-ports "$p" >/dev/null 2>&1; do
            iptables -t nat -D PREROUTING -p udp --dport 53 -j REDIRECT --to-ports "$p" >/dev/null 2>&1 || break
        done
    done
}

apply_rules() {
    local target_port="5300"
    if [[ "$CALLER" == "demux" ]] || systemctl is-active --quiet dns-demux 2>/dev/null || systemctl is-enabled --quiet dns-demux 2>/dev/null; then
        target_port="5355"
    fi
    clear_all_dns_redirects
    iptables -C INPUT -p udp --dport 53 -j ACCEPT >/dev/null 2>&1 || iptables -I INPUT 1 -p udp --dport 53 -j ACCEPT >/dev/null 2>&1 || true
    iptables -C INPUT -p udp --dport "$target_port" -j ACCEPT >/dev/null 2>&1 || iptables -I INPUT 1 -p udp --dport "$target_port" -j ACCEPT >/dev/null 2>&1 || true
    iptables -t nat -I PREROUTING 1 -p udp --dport 53 -j REDIRECT --to-ports "$target_port" >/dev/null 2>&1 || true
    if command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -qi "active"; then
        ufw allow 53/udp >/dev/null 2>&1 || true
        ufw allow "${target_port}/udp" >/dev/null 2>&1 || true
    fi
}

clear_rules() {
    if [[ "$CALLER" == "slow" ]] && (systemctl is-active --quiet dns-demux 2>/dev/null || systemctl is-enabled --quiet dns-demux 2>/dev/null); then
        # No borrar 53 -> 5355 cuando dns-demux sigue activo
        return 0
    fi
    clear_all_dns_redirects
    if [[ "$CALLER" == "demux" ]] && (systemctl is-active --quiet slowdns 2>/dev/null || systemctl is-enabled --quiet slowdns 2>/dev/null); then
        iptables -t nat -I PREROUTING 1 -p udp --dport 53 -j REDIRECT --to-ports 5300 >/dev/null 2>&1 || true
    fi
}

case "$ACTION" in
    apply) apply_rules ;;
    clear) clear_rules ;;
esac
exit 0
'
    printf '%s' "$script_body" > "$SLOW_IPTABLES"
    printf '%s' "$script_body" > "$FLASH_IPTABLES"
    chmod +x "$SLOW_IPTABLES" "$FLASH_IPTABLES"
}

setup_slowdns_service() {
    local base_domain="$1"
    local ssh_port="$2"
    mkdir -p "$SLOW_DIR"
    echo "$base_domain" > "$SLOW_NS_FILE"
    cat > "$SLOW_CONF" <<EOF
SLOW_PORT="${DEFAULT_SLOW_PORT}"
SLOW_TRAFFIC="${ssh_port}"
SLOW_DOMAIN="${base_domain}"
SLOW_REDIRECT="53"
EOF
    write_iptables_scripts
    cat > "$SLOW_SERVICE" <<EOF
[Unit]
Description=CRISDEV SlowDNS DNSTT Server
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
Environment="GOMEMLIMIT=256MiB"
Environment="GOGC=250"
ExecStartPre=-${SLOW_IPTABLES} apply slow
ExecStart=${SLOW_BIN} -udp :${DEFAULT_SLOW_PORT} -privkey-file ${SLOW_KEY} ${base_domain} 127.0.0.1:${ssh_port}
ExecStopPost=-${SLOW_IPTABLES} clear slow
Restart=always
RestartSec=2
LimitNOFILE=65535
StandardOutput=append:${SLOW_LOG}
StandardError=append:${SLOW_LOG}

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload
    systemctl unmask slowdns.service 2>/dev/null || true
    systemctl enable slowdns.service >/dev/null 2>&1 || true
    systemctl restart slowdns.service
}

write_flash_server_toml() {
    local flash_domains_csv="$1"
    local proto_mode="${2:-SOCKS5}"
    local ssh_port="${3:-22}"

    local toml_domains="["
    local first=1 d
    IFS=',' read -ra doms <<< "$flash_domains_csv"
    for d in "${doms[@]}"; do
        [[ -z "$d" ]] && continue
        if [[ $first -eq 1 ]]; then
            toml_domains+="\"${d}\""
            first=0
        else
            toml_domains+=", \"${d}\""
        fi
    done
    toml_domains+="]"

    local fwd_ip="" fwd_port="0"
    if [[ "${proto_mode^^}" == "TCP" ]]; then
        proto_mode="TCP"
        fwd_ip="127.0.0.1"
        fwd_port="${ssh_port}"
    else
        proto_mode="SOCKS5"
    fi

    cat > "$FLASH_TOML" <<EOF
DOMAIN = ${toml_domains}
PROTOCOL_TYPE = "${proto_mode}"

SUPPORTED_UPLOAD_COMPRESSION_TYPES = [0, 1, 2, 3]
SUPPORTED_DOWNLOAD_COMPRESSION_TYPES = [0, 1, 2, 3]

UDP_HOST = "127.0.0.1"
UDP_PORT = ${DEFAULT_FLASH_PORT}

UDP_READERS = 6
DNS_REQUEST_WORKERS = 10
MAX_CONCURRENT_REQUESTS = 32768
SOCKET_BUFFER_SIZE = 8388608
MAX_PACKET_SIZE = 65535
DROP_LOG_INTERVAL_SECONDS = 2.0

DEFERRED_SESSION_WORKERS = 6
DEFERRED_SESSION_QUEUE_LIMIT = 8192

INVALID_COOKIE_WINDOW_SECONDS = 2.0
INVALID_COOKIE_ERROR_THRESHOLD = 10
SESSION_TIMEOUT_SECONDS = 300.0
SESSION_CLEANUP_INTERVAL_SECONDS = 30.0
CLOSED_SESSION_RETENTION_SECONDS = 600.0
SESSION_INIT_REUSE_TTL_SECONDS = 600.0
RECENTLY_CLOSED_STREAM_TTL_SECONDS = 600.0
RECENTLY_CLOSED_STREAM_CAP = 2000
TERMINAL_STREAM_RETENTION_SECONDS = 45.0

DNS_UPSTREAM_SERVERS = ["1.1.1.1:53", "1.0.0.1:53", "8.8.8.8:53"]
DNS_UPSTREAM_TIMEOUT = 4.0
DNS_INFLIGHT_WAIT_TIMEOUT_SECONDS = 15.0
DNS_FRAGMENT_ASSEMBLY_TIMEOUT = 300.0
DNS_CACHE_MAX_RECORDS = 50000
DNS_CACHE_TTL_SECONDS = 300.0

SOCKS_CONNECT_TIMEOUT = 60.0
USE_EXTERNAL_SOCKS5 = false
SOCKS5_AUTH = false
SOCKS5_USER = ""
SOCKS5_PASS = ""
FORWARD_IP = "${fwd_ip}"
FORWARD_PORT = ${fwd_port}

DATA_ENCRYPTION_METHOD = 2
ENCRYPTION_KEY_FILE = "${FLASH_KEY_FILE}"

MAX_PACKETS_PER_BATCH = 10
PACKET_BLOCK_CONTROL_DUPLICATION = 1
STREAM_SETUP_ACK_TTL_SECONDS = 400.0
STREAM_RESULT_PACKET_TTL_SECONDS = 300.0
STREAM_FAILURE_PACKET_TTL_SECONDS = 120.0

ARQ_WINDOW_SIZE = 1000
ARQ_INITIAL_RTO_SECONDS = 0.5
ARQ_MAX_RTO_SECONDS = 3.0
ARQ_CONTROL_INITIAL_RTO_SECONDS = 0.5
ARQ_CONTROL_MAX_RTO_SECONDS = 2.0
ARQ_MAX_CONTROL_RETRIES = 126
ARQ_INACTIVITY_TIMEOUT_SECONDS = 1800.0
ARQ_DATA_PACKET_TTL_SECONDS = 2400.0
ARQ_CONTROL_PACKET_TTL_SECONDS = 1200.0
ARQ_MAX_DATA_RETRIES = 126
ARQ_DATA_NACK_MAX_GAP = 32
ARQ_DATA_NACK_INITIAL_DELAY_SECONDS = 0.3
ARQ_DATA_NACK_REPEAT_SECONDS = 0.8
ARQ_TERMINAL_DRAIN_TIMEOUT_SECONDS = 120.0
ARQ_TERMINAL_ACK_WAIT_TIMEOUT_SECONDS = 90.0

MAX_ALLOWED_CLIENT_ACTIVE_SESSION = 255
MAX_ALLOWED_CLIENT_ACTIVE_STREAMS_PER_SESSION = 2000
MAX_ALLOWED_CLIENT_PACKET_DUPLICATION_COUNT = 5
MAX_ALLOWED_CLIENT_SETUP_PACKET_DUPLICATION_COUNT = 6
MAX_ALLOWED_CLIENT_UPLOAD_MTU = 150
MAX_ALLOWED_CLIENT_DOWNLOAD_MTU = 4096
MAX_ALLOWED_CLIENT_RX_TX_WORKERS = 255
MIN_ALLOWED_CLIENT_PING_AGGRESSIVE_INTERVAL_SECONDS = 0.05
MAX_ALLOWED_CLIENT_PACKETS_PER_BATCH = 20
MAX_ALLOWED_CLIENT_ARQ_WINDOW_SIZE = 8000
MAX_ALLOWED_CLIENT_ARQ_DATA_NACK_MAX_GAP = 255
MIN_ALLOWED_CLIENT_COMPRESSION_MIN_SIZE = 120
MIN_ALLOWED_CLIENT_ARQ_INITIAL_RTO_SECONDS = 0.05

LOG_LEVEL = "INFO"
CONFIG_VERSION = "12"
EOF
    chmod 600 "$FLASH_TOML"
}

setup_flashdns_and_demux() {
    local raw_ns="$1"
    local ssh_port="$2"
    local proto_mode="${3:-SOCKS5}"

    local base_domain flash_domains_csv
    base_domain="$(normalize_base_domain "${raw_ns%%,*}")"
    flash_domains_csv="$(build_flash_domains_csv "$raw_ns")"

    mkdir -p "$FLASH_DIR" "$SLOW_DIR"
    echo "$base_domain" > "$SLOW_NS_FILE"
    echo "$flash_domains_csv" > "$FLASH_DOMAINS_FILE"

    cat > "$FLASH_CONF" <<EOF
FLASH_PORT="${DEFAULT_FLASH_PORT}"
DEMUX_PORT="${DEFAULT_DEMUX_PORT}"
FLASH_DOMAINS="${flash_domains_csv}"
FLASH_BASE_DOMAIN="${base_domain}"
FLASH_PROTOCOL="${proto_mode}"
FLASH_SSH_PORT="${ssh_port}"
EOF
    chmod 644 "$FLASH_CONF"

    write_flash_server_toml "$flash_domains_csv" "$proto_mode" "$ssh_port"
    write_iptables_scripts

    cat > "$FLASH_SERVICE" <<EOF
[Unit]
Description=CRISDEV FlashDNS Server (MasterDnsVPN)
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
WorkingDirectory=${FLASH_DIR}
Environment="GOMEMLIMIT=384MiB"
Environment="GOGC=250"
ExecStart=${FLASH_BIN} -config ${FLASH_TOML}
Restart=always
RestartSec=2
LimitNOFILE=65535
StandardOutput=append:${FLASH_LOG}
StandardError=append:${FLASH_LOG}

[Install]
WantedBy=multi-user.target
EOF

    cat > "$DEMUX_SERVICE" <<EOF
[Unit]
Description=CRISDEV DNS Demux (SlowDNS :5300 + FlashDNS :5302 + EDNS0 Fix)
After=network-online.target flashdns-master.service
Wants=network-online.target

[Service]
Type=simple
Environment="GOMEMLIMIT=192MiB"
Environment="GOGC=250"
ExecStartPre=-${FLASH_IPTABLES} apply demux
ExecStart=${DEMUX_BIN} -listen :${DEFAULT_DEMUX_PORT} -slow 127.0.0.1:${DEFAULT_SLOW_PORT} -flash 127.0.0.1:${DEFAULT_FLASH_PORT} -flash-domains ${flash_domains_csv} -pool 32
ExecStopPost=-${FLASH_IPTABLES} clear demux
Restart=always
RestartSec=2
LimitNOFILE=65535
StandardOutput=append:${DEMUX_LOG}
StandardError=append:${DEMUX_LOG}

[Install]
WantedBy=multi-user.target
EOF

    systemctl daemon-reload
    systemctl unmask flashdns-master.service dns-demux.service 2>/dev/null || true
    systemctl enable flashdns-master.service dns-demux.service >/dev/null 2>&1 || true
    systemctl restart flashdns-master.service
    systemctl restart dns-demux.service
    "$FLASH_IPTABLES" apply demux

    if command -v netfilter-persistent >/dev/null 2>&1; then
        netfilter-persistent save >/dev/null 2>&1 || true
    fi
}

install_mode() {
    local mode="$1"      # dual | flash | slow
    local raw_ns="$2"
    local ssh_port="${3:-22}"
    local proto_mode="${4:-SOCKS5}"
    local base_domain
    base_domain="$(normalize_base_domain "${raw_ns%%,*}")"

    install_dependencies
    free_port_53
    tune_system

    if [[ "$mode" == "dual" || "$mode" == "slow" ]]; then
        install_dnstt_binary || return 1
    fi
    ensure_keys

    if [[ "$mode" == "dual" || "$mode" == "flash" ]]; then
        install_masterdns_binary || return 1
        install_dns_demux || return 1
        setup_flashdns_and_demux "$raw_ns" "$ssh_port" "$proto_mode"
    fi

    if [[ "$mode" == "dual" || "$mode" == "slow" ]]; then
        setup_slowdns_service "$base_domain" "$ssh_port"
    fi

    if [[ "$mode" == "slow" ]]; then
        systemctl stop dns-demux.service flashdns-master.service 2>/dev/null || true
        systemctl disable dns-demux.service flashdns-master.service 2>/dev/null || true
        "$SLOW_IPTABLES" apply slow
    fi

    if [[ "$mode" == "flash" ]]; then
        systemctl stop slowdns.service 2>/dev/null || true
        systemctl disable slowdns.service 2>/dev/null || true
        "$FLASH_IPTABLES" apply demux
    fi

    sleep 1
}

show_connection_data() {
    banner
    local vps_ip ns_domain pub_key key32 flash_domains proto_mode
    vps_ip="$(get_public_ip)"
    ns_domain="$(cat "$SLOW_NS_FILE" 2>/dev/null || echo "dns.tudominio.com")"
    pub_key="$(cat "$SLOW_PUB" 2>/dev/null || echo "No generada")"
    key32="$(cat "$FLASH_KEY_FILE" 2>/dev/null || echo "${pub_key:0:32}")"
    flash_domains="$(cat "$FLASH_DOMAINS_FILE" 2>/dev/null || echo "f.${ns_domain}")"
    proto_mode="SOCKS5"
    [[ -f "$FLASH_CONF" ]] && proto_mode="$(grep '^FLASH_PROTOCOL=' "$FLASH_CONF" 2>/dev/null | cut -d'"' -f2 || echo "SOCKS5")"

    local parent_dom="${ns_domain#*.}"
    [[ "$parent_dom" == "$ns_domain" ]] && parent_dom="tudominio.com"

    printf '%b%s%b\n' "$yellow" "1. DELEGACIÓN DNS OBLIGATORIA (Cloudflare — NUBE GRIS / SOLO DNS)" "$reset"
    printf '   %b[Registro A]%b   ip.%s  ->  %b%s%b (DNS Only)\n' "$cyan" "$reset" "$parent_dom" "$green" "$vps_ip" "$reset"
    printf '   %b[Registro NS]%b  %s  ->  %bip.%s%b (DNS Only)\n\n' "$cyan" "$reset" "$ns_domain" "$green" "$parent_dom" "$reset"
    printf '   %bNota:%b Con ese único registro NS (%s -> ip.%s), tanto SlowDNS (%s)\n' "$dim" "$reset" "$ns_domain" "$parent_dom" "$ns_domain"
    printf '   %bcomo FlashDNS (%s) quedan delegados automáticamente.%b\n\n' "$dim" "$flash_domains" "$reset"

    line
    printf '%b%s%b\n' "$neon" "2. DATOS PARA HTTP CONEXIÓN / GEN SERVIDORES" "$reset"
    line
    printf ' • %bNameserver (NS):%b     %b%s%b (la app antepone f. en FlashDNS)\n' "$white" "$reset" "$yellow" "$ns_domain" "$reset"
    printf ' • %bDominio FlashDNS:%b    %b%s%b\n' "$white" "$reset" "$cyan" "$flash_domains" "$reset"
    printf ' • %bClave Pública (GEN):%b %b%s%b\n' "$white" "$reset" "$green" "$pub_key" "$reset"
    printf ' • %bKey Flash (32 hex):%b  %b%s%b\n' "$white" "$reset" "$green" "$key32" "$reset"
    printf ' • %bModo FlashDNS VPS:%b   %b%s%b (Puerto 53 -> dns-demux :5355 -> :5302)\n' "$white" "$reset" "$neon" "$proto_mode" "$reset"
    printf ' • %bResolvers FlashDNS:%b  %bAuto (DHCP operador + 1.1.1.1 / 1.0.0.1)%b\n' "$white" "$reset" "$cyan" "$reset"
    line
    pause
}

check_service_status() {
    banner
    printf '%bDIAGNÓSTICO COMPLETO DE FLASHDNS & SLOWDNS:%b\n' "$cyan" "$reset"
    line

    local svc st
    for svc in dns-demux flashdns-master slowdns; do
        if systemctl is-active --quiet "$svc" 2>/dev/null; then
            st="${green}● ACTIVO${reset}"
        elif [[ -f "/etc/systemd/system/${svc}.service" ]]; then
            st="${red}○ DETENIDO${reset}"
        else
            st="${dim}- NO INSTALADO${reset}"
        fi
        printf ' • %-20s %b\n' "${svc}:" "$st"
    done

    echo
    printf '%bSockets UDP en escucha (53 / 5355 / 5300 / 5302):%b\n' "$yellow" "$reset"
    ss -ulpn 2>/dev/null | grep -E ':(53|5355|5300|5302)\b' || netstat -ulnp 2>/dev/null | grep -E ':(53|5355|5300|5302)\b' || echo "Sin sockets visibles."

    echo
    printf '%bReglas NAT PREROUTING (UDP 53):%b\n' "$yellow" "$reset"
    iptables -t nat -S PREROUTING 2>/dev/null | grep -E '53|5300|5302|5355' || echo "Sin reglas NAT activas."

    if command -v dig >/dev/null 2>&1 && [[ -f "$SLOW_NS_FILE" ]]; then
        local ns pub_ip resolved_ns resolved_a
        ns="$(cat "$SLOW_NS_FILE" 2>/dev/null)"
        pub_ip="$(get_public_ip)"
        echo
        printf '%bValidación DNS Pública (@1.1.1.1):%b\n' "$yellow" "$reset"
        resolved_ns="$(dig +short +time=2 +tries=1 NS "$ns" @1.1.1.1 2>/dev/null | xargs || true)"
        if [[ -n "$resolved_ns" ]]; then
            resolved_a="$(dig +short +time=2 +tries=1 A "${resolved_ns%% *}" @1.1.1.1 2>/dev/null | xargs || true)"
            printf ' • NS %s -> %b%s%b (IP: %b%s%b)\n' "$ns" "$green" "$resolved_ns" "$reset" "$cyan" "${resolved_a:-N/A}" "$reset"
            if [[ -n "$resolved_a" && "$resolved_a" != *"$pub_ip"* ]]; then
                warn "La IP resuelta (${resolved_a}) no coincide con la IP de este VPS (${pub_ip}). Revisa que Cloudflare esté en Nube Gris (Solo DNS)."
            fi
        else
            warn "El dominio NS (${ns}) aún no resuelve en 1.1.1.1 (revisa registro A y NS en Cloudflare con Nube Gris)."
        fi
    fi
    line
    pause
}

view_logs() {
    banner
    printf '%bÚLTIMOS LOGS (dns-demux / flashdns-master / slowdns):%b\n' "$cyan" "$reset"
    line
    printf '%b[dns-demux]%b\n' "$yellow" "$reset"
    journalctl -u dns-demux -n 20 --no-pager 2>/dev/null || tail -n 20 "$DEMUX_LOG" 2>/dev/null || echo "Sin logs."
    echo
    printf '%b[flashdns-master]%b\n' "$yellow" "$reset"
    journalctl -u flashdns-master -n 20 --no-pager 2>/dev/null || tail -n 20 "$FLASH_LOG" 2>/dev/null || echo "Sin logs."
    echo
    printf '%b[slowdns]%b\n' "$yellow" "$reset"
    journalctl -u slowdns -n 15 --no-pager 2>/dev/null || tail -n 15 "$SLOW_LOG" 2>/dev/null || echo "Sin logs."
    line
    pause
}

restart_services() {
    info "Reiniciando servicios DNS habilitados..."
    local svc
    for svc in flashdns-master dns-demux slowdns; do
        if systemctl is-enabled --quiet "${svc}.service" 2>/dev/null || systemctl is-active --quiet "${svc}.service" 2>/dev/null; then
            systemctl restart "${svc}.service" 2>/dev/null || true
        fi
    done
    [[ -x "$FLASH_IPTABLES" ]] && "$FLASH_IPTABLES" apply auto 2>/dev/null || true
    ok "Servicios reiniciados."
    sleep 1
}

stop_services() {
    info "Deteniendo servicios DNS..."
    systemctl stop dns-demux.service flashdns-master.service slowdns.service 2>/dev/null || true
    [[ -x "$FLASH_IPTABLES" ]] && "$FLASH_IPTABLES" clear demux 2>/dev/null || true
    [[ -x "$SLOW_IPTABLES" ]] && "$SLOW_IPTABLES" clear slow 2>/dev/null || true
    ok "Servicios detenidos y redirección limpiada."
    pause
}

run_wizard() {
    local mode="${1:-dual}"
    banner
    printf '%bINSTALACIÓN Y CONFIGURACIÓN (%s)%b\n' "$yellow" "${mode^^}" "$reset"
    line

    local current_ns=""
    [[ -f "$SLOW_NS_FILE" ]] && current_ns="$(cat "$SLOW_NS_FILE" 2>/dev/null)"

    printf '%bIngresa tu dominio Nameserver delegado (NS):%b\n' "$white" "$reset"
    printf '%bEjemplo: dns.crispdev.online (para FlashDNS se habilitará f.dns.crispdev.online automáticamente)%b\n' "$dim" "$reset"
    [[ -n "$current_ns" ]] && printf 'Actual: %b%s%b\n' "$green" "$current_ns" "$reset"
    printf '%bDominio NS:%b ' "$cyan" "$reset"
    read -r user_ns
    user_ns="${user_ns:-$current_ns}"
    if [[ -z "$user_ns" ]]; then
        fail "Debes especificar un dominio NS válido."
        pause
        return 1
    fi

    printf '\n%bPuerto SSH destino para SlowDNS [22]:%b ' "$cyan" "$reset"
    read -r user_ssh
    user_ssh="${user_ssh:-$DEFAULT_SSH_PORT}"
    [[ ! "$user_ssh" =~ ^[0-9]+$ ]] && user_ssh="$DEFAULT_SSH_PORT"

    local proto_mode="SOCKS5"
    if [[ "$mode" == "dual" || "$mode" == "flash" ]]; then
        printf '\n%bModo de servidor FlashDNS (MasterDnsVPN):%b\n' "$white" "$reset"
        printf '  %b[1]%b SOCKS5 Directo (Recomendado — HTTP Conexión FlashDnsVpnService)\n' "$neon" "$reset"
        printf '  %b[2]%b TCP Forward -> SSH 127.0.0.1:%s (Legacy)\n' "$yellow" "$reset" "$user_ssh"
        printf '%bOpción [1]:%b ' "$cyan" "$reset"
        read -r pm_opt
        [[ "$pm_opt" == "2" ]] && proto_mode="TCP" || proto_mode="SOCKS5"
    fi

    line
    if install_mode "$mode" "$user_ns" "$user_ssh" "$proto_mode"; then
        ok "¡Instalación completada con éxito!"
        sleep 1
        show_connection_data
    else
        fail "Ocurrió un error durante la instalación."
        pause
    fi
}

handle_cli_args() {
    local ns="" port="$DEFAULT_SSH_PORT" mode="dual" proto="SOCKS5"
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --ns) ns="${2:-}"; shift 2 ;;
            --ssh-port) port="${2:-22}"; shift 2 ;;
            --mode) mode="${2:-dual}"; shift 2 ;;
            --proto) proto="${2:-SOCKS5}"; shift 2 ;;
            --auto)
                need_root
                if [[ -z "$ns" && -f "$SLOW_NS_FILE" ]]; then
                    ns="$(cat "$SLOW_NS_FILE")"
                fi
                if [[ -z "$ns" ]]; then
                    fail "Usa --ns <dominio_ns> con --auto"
                    exit 1
                fi
                install_mode "$mode" "$ns" "$port" "$proto"
                show_connection_data </dev/null || true
                exit 0
                ;;
            --status)
                check_service_status
                exit 0
                ;;
            --stop)
                need_root
                stop_services
                exit 0
                ;;
            --help|-h)
                echo "Uso: $0 [--ns <dominio>] [--mode dual|flash|slow] [--proto SOCKS5|TCP] [--ssh-port 22] [--auto]"
                exit 0
                ;;
            *) shift ;;
        esac
    done
}

main_menu() {
    need_root
    while true; do
        banner
        local demux_st="${red}OFF${reset}" flash_st="${red}OFF${reset}" slow_st="${red}OFF${reset}"
        systemctl is-active --quiet dns-demux 2>/dev/null && demux_st="${green}ON (:5355)${reset}"
        systemctl is-active --quiet flashdns-master 2>/dev/null && flash_st="${green}ON (:5302)${reset}"
        systemctl is-active --quiet slowdns 2>/dev/null && slow_st="${green}ON (:5300)${reset}"

        printf ' • dns-demux (53->5355): %b  |  FlashDNS: %b  |  SlowDNS: %b\n' "$demux_st" "$flash_st" "$slow_st"
        [[ -f "$SLOW_NS_FILE" ]] && printf ' • Nameserver NS: %b%s%b\n' "$yellow" "$(cat "$SLOW_NS_FILE" 2>/dev/null)" "$reset"
        [[ -f "$FLASH_DOMAINS_FILE" ]] && printf ' • Dominio Flash: %b%s%b\n' "$cyan" "$(cat "$FLASH_DOMAINS_FILE" 2>/dev/null)" "$reset"
        [[ -f "$SLOW_PUB" ]] && printf ' • Clave Pública: %b%s%b\n' "$neon" "$(cat "$SLOW_PUB" 2>/dev/null)" "$reset"
        line
        printf ' %b[1]%b %bInstalar FlashDNS + SlowDNS Dual (Recomendado)%b\n' "$neon" "$reset" "$white" "$reset"
        printf ' %b[2]%b %bInstalar Solo FlashDNS (MasterDnsVPN + dns-demux)%b\n' "$neon" "$reset" "$white" "$reset"
        printf ' %b[3]%b %bInstalar Solo SlowDNS (DNSTT clásico)%b\n' "$neon" "$reset" "$white" "$reset"
        printf ' %b[4]%b %bVer Datos para App HTTP Conexión & Cloudflare%b\n' "$neon" "$reset" "$white" "$reset"
        printf ' %b[5]%b %bDiagnóstico Completo (Servicios, Puertos, NAT y dig)%b\n' "$neon" "$reset" "$white" "$reset"
        printf ' %b[6]%b %bVer Logs (dns-demux / flashdns-master / slowdns)%b\n' "$neon" "$reset" "$white" "$reset"
        printf ' %b[7]%b %bReiniciar Servicios DNS%b\n' "$neon" "$reset" "$white" "$reset"
        printf ' %b[8]%b %bDetener Servicios DNS%b\n' "$red" "$reset" "$white" "$reset"
        printf ' %b[0]%b %bSalir%b\n' "$red" "$reset" "$white" "$reset"
        line
        printf '%bOpción:%b ' "$cyan" "$reset"
        read -r choice
        case "$choice" in
            1) run_wizard "dual" ;;
            2) run_wizard "flash" ;;
            3) run_wizard "slow" ;;
            4) show_connection_data ;;
            5) check_service_status ;;
            6) view_logs ;;
            7) restart_services ;;
            8) stop_services ;;
            0) clear; exit 0 ;;
            *) warn "Opción no válida."; sleep 1 ;;
        esac
    done
}

if [[ $# -gt 0 ]]; then
    handle_cli_args "$@"
else
    main_menu
fi
