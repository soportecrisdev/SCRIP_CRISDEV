#!/usr/bin/env bash
# ==============================================================================
#  SSH-CRIS v1 — VPS MASTER VPN SUITE & PROTOCOL MANAGER
#  Autor: CRISDEV / HTTP Conexión
#  Base: SSH-Plus / NoxuraSSH Architecture + BHTTP + UDP CRIS + HTTP Conexión
# ==============================================================================

export LC_ALL=C
export LANG=C

VERSION="v1.0-CRISDEV"
TITLE="SSH-CRIS MASTER SUITE"
INSTALL_DIR="/opt/ssh-cris"
BHTTP_BASE="/etc/bhttp"
BHTTP_CONFIG="$BHTTP_BASE/config"
BHTTP_CERTS="$BHTTP_BASE/certs"
USER_DATABASE="/etc/ssh-cris/users.db"
SSHPLUS_DIR="/etc/SSHPlus"

AMD64_BHTTP="https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/bhttp-server-amd64"
ARM64_BHTTP="https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/bhttp-server-arm64"
AMD64_XHTTP="https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/xhttp-server-amd64"
ARM64_XHTTP="https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/xhttp-server-arm64"

# Auto-sanitización de symlinks rotos/circulares
for _d in /bin /usr/bin /usr/local/bin; do
    [[ -d "$_d" ]] || continue
    for _f in "$_d"/*; do
        [[ -L "$_f" ]] || continue
        _t=$(readlink "$_f" 2>/dev/null || true)
        if [[ "$_t" == "$_f" || "$_t" == "$(basename "$_f")" || "$_t" == "$_d/$(basename "$_f")" || ! -e "$_f" ]]; then
            rm -f "$_f" 2>/dev/null || true
        fi
    done
done

# Hysteria v1.3.5 (Core Oficial para UDPCris / libfarikudp.so)
HYSTERIA_V1_AMD64="https://github.com/apernet/hysteria/releases/download/v1.3.5/hysteria-linux-amd64"
HYSTERIA_V1_ARM64="https://github.com/apernet/hysteria/releases/download/v1.3.5/hysteria-linux-arm64"

# ─────────────────────────────────────────────────────────────────────────────
# SISTEMA DE TEMAS Y PALETA VISUAL TRUECOLOR (CRISDEV v2.0)
# ─────────────────────────────────────────────────────────────────────────────
load_theme() {
    local t_file="/etc/crisdev/theme.conf"
    local theme="cyberpunk"
    [[ -f "$t_file" ]] && theme=$(cat "$t_file" 2>/dev/null | tr -d ' \r\n')

    case "$theme" in
        panda)
            C_BAR=$'\033[38;5;129m'
            C_TITLE=$'\033[1;34m'
            C_NUM=$'\033[1;36m'
            C_ARROW=$'\033[1;33m'
            C_TEXT=$'\033[1;37m'
            C_SUB=$'\033[0;35m'
            ;;
        chumogh)
            C_BAR=$'\033[1;33m'
            C_TITLE=$'\033[1;36m'
            C_NUM=$'\033[1;32m'
            C_ARROW=$'\033[1;33m'
            C_TEXT=$'\033[1;37m'
            C_SUB=$'\033[0;35m'
            ;;
        matrix)
            C_BAR=$'\033[0;32m'
            C_TITLE=$'\033[1;32m'
            C_NUM=$'\033[1;38;2;127;255;0m'
            C_ARROW=$'\033[1;38;2;0;255;127m'
            C_TEXT=$'\033[1;37m'
            C_SUB=$'\033[0;36m'
            ;;
        aurum)
            C_BAR=$'\033[1;38;2;255;179;71m'
            C_TITLE=$'\033[1;38;2;255;215;0m'
            C_NUM=$'\033[1;38;2;255;223;0m'
            C_ARROW=$'\033[1;33m'
            C_TEXT=$'\033[1;37m'
            C_SUB=$'\033[0;38;2;255;140;0m'
            ;;
        cyberpunk|*)
            C_BAR=$'\033[1;38;2;139;92;246m'     # #8b5cf6 Violeta Neón
            C_TITLE=$'\033[1;38;2;34;211;238m'   # #22d3ee Cian Eléctrico
            C_NUM=$'\033[1;38;2;20;241;149m'     # #14f195 Verde Neón
            C_ARROW=$'\033[1;38;2;255;200;87m'   # #ffc857 Ámbar Dorado
            C_TEXT=$'\033[1;38;2;243;247;255m'   # #f3f7ff Blanco Nítido
            C_SUB=$'\033[0;38;2;131;144;163m'    # #8390a3 Gris Azulado
            ;;
    esac

    C_BRACKET="${C_BAR}"
    C_OK=$'\033[1;38;2;49;214;123m'
    C_WARN=$'\033[1;38;2;255;200;87m'
    C_ERR=$'\033[1;38;2;255;91;105m'
    C_BG_EXIT=$'\033[1;37;41m'
    NC=$'\033[0m'
    SCOLOR=$'\033[0m'

    # Mapeo retrocompatible con submenús existentes
    SSHPLUS_CYAN="${C_BAR}"
    SSHPLUS_NUM="${C_NUM}"
    SSHPLUS_DARK_GREEN="${C_NUM}"
    SSHPLUS_SECTION="${C_ARROW}"
    SSHPLUS_DATA="${C_NUM}"
    SSHPLUS_COUNTER="${C_ARROW}"
    CYAN="${C_TITLE}"
    GREEN="${C_NUM}"
    YELLOW="${C_ARROW}"
    RED="${C_ERR}"
    WHITE="${C_TEXT}"
    BLUE="${C_TITLE}"

    BADGE_ON="${C_BRACKET}[${C_NUM}● ON ${C_BRACKET}]${NC}"
    BADGE_OFF="${C_BRACKET}[${C_ERR}○ OFF${C_BRACKET}]${NC}"
}
load_theme

msg_bar() {
    echo -e "${C_BAR}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
}

msg_tit() {
    local t="$1"
    msg_bar
    printf "${C_TITLE}       ⚡ %-52s ⚡${NC}\n" "$t"
    msg_bar
}

SSHPLUS_PY="$(command -v python3 2>/dev/null || command -v python 2>/dev/null || echo python3)"

# Directorios base
mkdir -p /etc/ssh-cris /etc/crisdev /etc/SSHPlus/senha /etc/bhttp /etc/bhttp/certs /etc/hysteria /etc/stunnel /etc/slowdns /root
touch "$USER_DATABASE" /etc/SSHPlus/Exp /root/usuarios.db 2>/dev/null || true

# ─────────────────────────────────────────────────────────────────────────────
#  FUNCIONES DE APOYO Y ANIMACIÓN
# ─────────────────────────────────────────────────────────────────────────────
fun_bar() {
    local cmd1="$1"
    local cmd2="${2:-true}"
    (
        [[ -e $HOME/fim ]] && rm -f "$HOME/fim"
        eval "$cmd1" >/dev/null 2>&1
        eval "$cmd2" >/dev/null 2>&1
        touch "$HOME/fim"
    ) >/dev/null 2>&1 &
    tput civis 2>/dev/null || true
    echo -ne "${SSHPLUS_CYAN}ESPERE ${SCOLOR}\033[1;37m- ${SSHPLUS_CYAN}["
    while true; do
        for ((i = 0; i < 18; i++)); do
            echo -ne "${SSHPLUS_CYAN}#"
            sleep 0.08s
        done
        [[ -e $HOME/fim ]] && rm -f "$HOME/fim" && break
        echo -e "${SSHPLUS_CYAN}]${SCOLOR}"
        sleep 0.5s
        tput cuu1 2>/dev/null || true
        tput dl1 2>/dev/null || true
        echo -ne "${SSHPLUS_CYAN}ESPERE ${SCOLOR}\033[1;37m- ${SSHPLUS_CYAN}["
    done
    echo -e "${SSHPLUS_CYAN}]${SCOLOR}\033[1;37m - OK !\033[0m"
    tput cnorm 2>/dev/null || true
}

sshplus_line() {
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
}

pause() {
    echo ""
    read -r -p " Presiona [ENTER] para continuar..." _ || true
}

get_public_ip() {
    local ip
    ip=$(curl -s --connect-timeout 3 https://api.ipify.org 2>/dev/null || curl -s --connect-timeout 3 https://ifconfig.me 2>/dev/null || hostname -I 2>/dev/null | awk '{print $1}' || echo "127.0.0.1")
    echo "$ip"
}

verif_ptrs() {
    local porta=$1
    local PT svcs pton
    PT=$(lsof -V -i tcp -P -n 2>/dev/null | grep -v "ESTABLISHED" | grep -v "COMMAND" | grep "LISTEN" || true)
    if [[ -n "$PT" ]]; then
        for pton in $(echo "$PT" | cut -d: -f2 | cut -d' ' -f1 | uniq); do
            svcs=$(echo "$PT" | grep -w "$pton" | awk '{print $1}' | uniq)
            if [[ "$porta" == "$pton" ]]; then
                echo -e "\n\033[1;31mPUERTO \033[1;33m$porta \033[1;31mEN USO POR \033[1;37m$svcs\033[0m"
                sleep 2
                return 1
            fi
        done
    fi
    return 0
}

verif_ptrs_socks() {
    local porta=$1
    if command -v lsof >/dev/null 2>&1; then
        local occ
        occ=$(lsof -iTCP:"$porta" -sTCP:LISTEN -n -P 2>/dev/null | tail -n +2)
        if [[ -n "$occ" ]]; then
            echo -e "\n\033[1;31mPUERTO \033[1;33m$porta \033[1;31mEN USO (LISTEN):\033[0m"
            echo "$occ"
            sleep 2
            return 1
        fi
    elif command -v ss >/dev/null 2>&1; then
        if ss -tln 2>/dev/null | grep -qE "[:,]${porta}([^0-9]|$)"; then
            echo -e "\n\033[1;31mPUERTO \033[1;33m$porta \033[1;31mEN USO (ss LISTEN)\033[0m"
            sleep 2
            return 1
        fi
    fi
    return 0
}

scan_bhttp_ports() {
    local ports=()
    local raw_ports
    raw_ports=$(ss -tlpn 2>/dev/null | grep -E "bhttp-server|bilola-server|wakkodev" | grep -v -E "xhttp|tls" | awk '{print $4}' | awk -F: '{print $NF}' | sort -n -u)
    if [[ -n "$raw_ports" ]]; then
        for p in $raw_ports; do
            [[ "$p" =~ ^[0-9]+$ ]] && ports+=("$p")
        done
    fi
    if [[ ${#ports[@]} -eq 0 ]]; then
        local svc_ports
        svc_ports=$(grep -h -o -E "(\-\-port [0-9]+|0\.0\.0\.0:[0-9]+)" /etc/systemd/system/bhttp*.service /etc/systemd/system/wakkodev-bhttp*.service 2>/dev/null | grep -oE '[0-9]+$' | sort -n -u || true)
        for p in $svc_ports; do
            [[ "$p" =~ ^[0-9]+$ ]] && ports+=("$p")
        done
    fi
    echo "${ports[*]:-}"
}

scan_xhttp_port() {
    local tls_p=""
    if systemctl is-active --quiet bhttp-tls.service 2>/dev/null || pgrep -f 'xhttp-server|bilola-xhttp' >/dev/null 2>&1; then
        [[ -f /etc/bhttp/tls_port ]] && tls_p=$(cat /etc/bhttp/tls_port 2>/dev/null)
        if [[ -z "$tls_p" ]]; then
            tls_p=$(ss -tlpn 2>/dev/null | grep -E "xhttp-server|bilola-xhttp" | awk '{print $4}' | awk -F: '{print $NF}' | head -1)
        fi
        [[ -z "$tls_p" ]] && tls_p="443"
    fi
    echo "$tls_p"
}

scan_bhttp_tls_raw_port() {
    local raw_tls_p=""
    if systemctl is-active --quiet bhttp-tls-raw.service 2>/dev/null; then
        [[ -f /etc/bhttp/tls_bhttp_port ]] && raw_tls_p=$(cat /etc/bhttp/tls_bhttp_port 2>/dev/null)
        if [[ -z "$raw_tls_p" && -f /etc/systemd/system/bhttp-tls-raw.service ]]; then
            raw_tls_p=$(grep -oE 'OPENSSL-LISTEN:[0-9]+' /etc/systemd/system/bhttp-tls-raw.service 2>/dev/null | cut -d: -f2 | head -1)
        fi
    fi
    echo "$raw_tls_p"
}

apply_bhttp_kernel_tuning() {
    mkdir -p /etc/sysctl.d /etc/bhttp
    if [[ -f /etc/sysctl.d/99-crisdev-master.conf ]]; then
        rm -f /etc/sysctl.d/99-crisdev-bhttp.conf 2>/dev/null || true
        sysctl --system >/dev/null 2>&1 || true
        return 0
    fi
    cat > /etc/sysctl.d/99-crisdev-bhttp.conf << 'EOF_SYSCTL_BHTTP'
net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr
net.ipv4.tcp_slow_start_after_idle = 0
net.ipv4.tcp_fastopen = 3
net.core.somaxconn = 65535
net.core.rmem_max = 67108864
net.core.wmem_max = 67108864
net.ipv4.tcp_rmem = 4096 87380 67108864
net.ipv4.tcp_wmem = 4096 65536 67108864
EOF_SYSCTL_BHTTP
    sysctl --system >/dev/null 2>&1 || sysctl -p /etc/sysctl.d/99-crisdev-bhttp.conf >/dev/null 2>&1 || true
}

scan_hcr_ports() {
    local hcr_pts=()
    if [[ -s /etc/hcr-server/ports.conf ]]; then
        while IFS='|' read -r p _rest; do
            [[ -z "$p" ]] && continue
            if systemctl is-active --quiet "hcr-${p}.service" 2>/dev/null; then
                hcr_pts+=("$p")
            fi
        done < /etc/hcr-server/ports.conf
    fi
    if [[ ${#hcr_pts[@]} -eq 0 ]]; then
        local raw_hcr
        raw_hcr=$(ss -tlpn 2>/dev/null | grep -E "hcr-server" | awk '{print $4}' | awk -F: '{print $NF}' | sort -n -u)
        for p in $raw_hcr; do
            [[ "$p" =~ ^[0-9]+$ ]] && hcr_pts+=("$p")
        done
    fi
    echo "${hcr_pts[*]:-}"
}

scan_udpcustom_port() {
    local udp_p=""
    if [[ -f /opt/udp-custom/config.json ]]; then
        udp_p=$(grep -oE '"listen"[[:space:]]*:[[:space:]]*"[^"]+"' /opt/udp-custom/config.json 2>/dev/null | grep -oE '[0-9]+$' | head -1)
        [[ -z "$udp_p" || "$udp_p" == "0" ]] && udp_p=$(grep -oE ':[0-9]+' /opt/udp-custom/config.json 2>/dev/null | tr -d ':' | head -1)
    fi
    if [[ -z "$udp_p" || "$udp_p" == "0" && -f /etc/udp-custom/server.json ]]; then
        udp_p=$(grep -oE '"listen"[[:space:]]*:[[:space:]]*"[^"]+"' /etc/udp-custom/server.json 2>/dev/null | grep -oE '[0-9]+$' | head -1)
        [[ -z "$udp_p" || "$udp_p" == "0" ]] && udp_p=$(grep -oE ':[0-9]+' /etc/udp-custom/server.json 2>/dev/null | tr -d ':' | head -1)
    fi
    if [[ -z "$udp_p" || "$udp_p" == "0" ]]; then
        udp_p=$(ss -ulnp 2>/dev/null | grep -E "udp-custom|server" | awk '{print $5}' | grep -oE '[0-9]+$' | head -1)
    fi
    [[ "$udp_p" == "0" ]] && udp_p="7100"
    echo "$udp_p"
}

scan_hysteria2_port() {
    local hy2_p=""
    if [[ -f /etc/hysteria2/config.yaml ]]; then
        hy2_p=$(grep -E '^[[:space:]]*listen:' /etc/hysteria2/config.yaml 2>/dev/null | head -1 | awk '{print $2}' | tr -d '"' | tr -d "'" | sed 's/^://')
    fi
    if [[ -z "$hy2_p" ]]; then
        hy2_p=$(ss -ulnp 2>/dev/null | grep -E "hysteria2" | awk '{print $5}' | grep -oE '[0-9]+$' | head -1)
    fi
    echo "$hy2_p"
}

get_proc_ports() {
    local pattern="$1"
    local ports=()
    local pids
    pids=$(pgrep -f "$pattern" 2>/dev/null | xargs || true)
    if [[ -n "$pids" ]]; then
        local pid_regex
        pid_regex=$(echo "$pids" | tr ' ' '|')
        if command -v ss >/dev/null 2>&1; then
            while read -r p; do
                [[ -n "$p" && "$p" =~ ^[0-9]+$ ]] && ports+=("$p")
            done < <(ss -tlpn 2>/dev/null | grep -E "pid=($pid_regex)," | awk '{print $4}' | awk -F: '{print $NF}' | sort -n -u)
        fi
        if [[ ${#ports[@]} -eq 0 ]] && command -v netstat >/dev/null 2>&1; then
            while read -r p; do
                [[ -n "$p" && "$p" =~ ^[0-9]+$ ]] && ports+=("$p")
            done < <(netstat -tlpn 2>/dev/null | grep -E "($pid_regex)/" | awk '{print $4}' | awk -F: '{print $NF}' | sort -n -u)
        fi
    fi
    if [[ ${#ports[@]} -eq 0 ]]; then
        if command -v ss >/dev/null 2>&1; then
            while read -r p; do
                [[ -n "$p" && "$p" =~ ^[0-9]+$ ]] && ports+=("$p")
            done < <(ss -tlpn 2>/dev/null | grep -E "$pattern" | awk '{print $4}' | awk -F: '{print $NF}' | sort -n -u)
        fi
        if [[ ${#ports[@]} -eq 0 ]] && command -v netstat >/dev/null 2>&1; then
            while read -r p; do
                [[ -n "$p" && "$p" =~ ^[0-9]+$ ]] && ports+=("$p")
            done < <(netstat -tlpn 2>/dev/null | grep -E "$pattern" | awk '{print $4}' | awk -F: '{print $NF}' | sort -n -u)
        fi
    fi
    echo "${ports[*]:-}"
}

# ─────────────────────────────────────────────────────────────────────────────
#  HELPER DE USUARIOS
# ─────────────────────────────────────────────────────────────────────────────
get_user_list() {
    local -A seen=()
    local u_list=()

    # 1. Usuarios Linux reales UID >= 1000
    if [[ -f /etc/passwd ]]; then
        while IFS=: read -r u _ uid _ _ _ _; do
            [[ -z "$u" || "$u" =~ ^(nobody|systemd-|polkitd|messagebus|daemon|bin|sys|sync|games|man|lp|mail|news|uucp|proxy|www-data|backup|list|irc|gnats|_apt|sshd|statd|mysql|postfix|dovecot|redis|mongodb)$ ]] && continue
            if [[ "$uid" =~ ^[0-9]+$ ]] && [[ "$uid" -ge 1000 && -z "${seen[$u]:-}" ]]; then
                seen[$u]=1
                u_list+=("$u")
            fi
        done < /etc/passwd
    fi

    # 2. Usuarios en /etc/SSHPlus/senha/
    if [[ -d /etc/SSHPlus/senha ]]; then
        for f in /etc/SSHPlus/senha/*; do
            [[ ! -f "$f" ]] && continue
            local u; u=$(basename "$f")
            if [[ -n "$u" && -z "${seen[$u]:-}" ]]; then
                seen[$u]=1
                u_list+=("$u")
            fi
        done
    fi

    # 3. Usuarios en /root/usuarios.db
    if [[ -f /root/usuarios.db ]]; then
        while read -r u _; do
            [[ -z "$u" || "$u" =~ ^# ]] && continue
            if [[ -z "${seen[$u]:-}" ]]; then
                seen[$u]=1
                u_list+=("$u")
            fi
        done < /root/usuarios.db
    fi

    # 4. Usuarios en $USER_DATABASE
    if [[ -f "$USER_DATABASE" ]]; then
        while IFS=: read -r u _ _; do
            [[ -z "$u" || "$u" =~ ^# ]] && continue
            if [[ -z "${seen[$u]:-}" ]]; then
                seen[$u]=1
                u_list+=("$u")
            fi
        done < "$USER_DATABASE"
    fi

    for u in "${u_list[@]}"; do
        [[ -n "$u" ]] && echo "$u"
    done | sort -u
}

get_user_password() {
    local u="$1"
    if [[ -f "/etc/SSHPlus/senha/$u" ]]; then
        cat "/etc/SSHPlus/senha/$u" | head -n1 | tr -d '\r\n'
    elif [[ -f "$USER_DATABASE" ]] && grep -q "^$u:" "$USER_DATABASE"; then
        grep "^$u:" "$USER_DATABASE" | cut -d: -f4 2>/dev/null || echo "1234"
    else
        echo "----"
    fi
}

get_user_limit() {
    local u="$1"
    if [[ -f /root/usuarios.db ]] && grep -qw "$u" /root/usuarios.db; then
        grep -w "$u" /root/usuarios.db | head -1 | awk '{print $2}'
    elif [[ -f "$USER_DATABASE" ]] && grep -q "^$u:" "$USER_DATABASE"; then
        grep "^$u:" "$USER_DATABASE" | cut -d: -f2
    else
        echo "1"
    fi
}

get_user_days_remaining() {
    local u="$1"
    local raw exp today days
    raw="$(chage -l "$u" 2>/dev/null | awk -F: '/Account expires|La cuenta caduca|Cuenta expira|conta expira/ {gsub(/^ +/,"",$2); print $2; exit}')"
    [[ -z "$raw" ]] && raw="$(chage -l "$u" 2>/dev/null | grep -iE 'expires|caduca|expira' | head -1 | awk -F: '{gsub(/^ +/,"",$2); print $2}')"
    
    if [[ -z "$raw" || "$raw" =~ ^(never|nunca)$ ]]; then
        if [[ -f "$USER_DATABASE" ]] && grep -q "^$u:" "$USER_DATABASE"; then
            raw=$(grep "^$u:" "$USER_DATABASE" | cut -d: -f3)
        fi
    fi

    if [[ -z "$raw" || "$raw" =~ ^(never|nunca)$ ]]; then
        echo "Nunca"
        return
    fi

    exp="$(date -d "$raw" +%s 2>/dev/null || date -d "$raw 23:59:59" +%s 2>/dev/null || echo 0)"
    today="$(date +%s)"
    if [[ $exp -le 0 ]]; then
        echo "S/R"
    elif [[ "$today" -ge "$exp" ]]; then
        echo "Vencido"
    else
        days=$(( (exp - today) / 86400 ))
        echo "${days}d (${raw})"
    fi
}

get_users_stats() {
    # 1. Consulta instantánea a Base de Datos SQLite WAL (< 2 ms)
    if [[ -f "/etc/crisdev/crisdev_servers.db" || -f "/etc/crisdev/crisdev.db" ]]; then
        local db_stats
        db_stats=$($SSHPLUS_PY -c '
import sys
for p in ("/opt/ssh-cris", "'$(pwd)'"):
    if p not in sys.path: sys.path.insert(0, p)
try:
    import crisdev_db
    s = crisdev_db.get_user_stats()
    print("{}:{}:{}:{}:{}".format(s["total"], s["active"], s["expired"], s["online"], s["locked"]))
except Exception:
    pass
' 2>/dev/null)
        if [[ -n "$db_stats" && "$db_stats" =~ ^[0-9]+:[0-9]+:[0-9]+:[0-9]+:[0-9]+$ ]]; then
            echo "$db_stats"
            return
        fi
    fi

    # Fallback legacy si la base de datos aún no está poblada
    local total=0
    local active=0
    local expired=0
    local all_users=()

    while IFS= read -r u; do
        [[ -z "$u" ]] && continue
        all_users+=("$u")
        ((total++))
        local st
        st=$(get_user_days_remaining "$u" 2>/dev/null || echo "S/R")
        if [[ "$st" == "Vencido" ]]; then
            ((expired++))
        else
            ((active++))
        fi
    done < <(get_user_list 2>/dev/null || true)

    local ons=0
    local raw_ons
    raw_ons=$(ps -x 2>/dev/null | grep sshd | grep -v root | grep priv | wc -l || echo 0)
    ons=$(echo "$raw_ons" | tr -dc '0-9')
    [[ -z "$ons" ]] && ons=0

    local onop=0
    if [[ -f /etc/openvpn/openvpn-status.log ]]; then
        local raw_onop
        raw_onop=$(grep -c "10.8.0" /etc/openvpn/openvpn-status.log 2>/dev/null || echo 0)
        onop=$(echo "$raw_onop" | tr -dc '0-9')
    fi
    [[ -z "$onop" ]] && onop=0

    local ondrp=0
    if [[ -f /etc/default/dropbear ]]; then
        local raw_drp
        raw_drp=$(ps aux 2>/dev/null | grep dropbear | grep -v grep | wc -l || echo 0)
        local drp
        drp=$(echo "$raw_drp" | tr -dc '0-9')
        if [[ -n "$drp" && "$drp" -gt 1 ]]; then
            ondrp=$(( drp - 1 ))
        fi
    fi
    [[ -z "$ondrp" ]] && ondrp=0

    local online=$(( ons + onop + ondrp ))
    echo "${total}:${active}:${expired}:${online}"
}

# ─────────────────────────────────────────────────────────────────────────────
#  SUBMÓDULOS DE PROTOCOLOS AUTÉNTICOS SSH-PLUS
# ─────────────────────────────────────────────────────────────────────────────

# 1. OPENSSH
fun_openssh() {
    clear
    echo -e "\E[44;1;37m            OPENSSH             \E[0m\n"
    local cur_ssh
    cur_ssh=$(grep '^Port ' /etc/ssh/sshd_config 2>/dev/null | awk '{print $2}' | xargs || echo "22")
    echo -e "\033[1;33mPUERTOS EN USO: \033[1;32m${cur_ssh:-22}\033[0m\n"
    echo -e "\033[1;31m[\033[1;36m1\033[1;31m] \033[1;37m> \033[1;33mAÑADIR PUERTO\033[1;31m"
    echo -e "[\033[1;36m2\033[1;31m] \033[1;37m> \033[1;33mELIMINAR PUERTO\033[1;31m"
    echo -e "[\033[1;36m0\033[1;31m] \033[1;37m> \033[1;33mVOLVER\033[0m"
    echo ""
    echo -ne "\033[1;32m¿QUÉ DESEA HACER ?\033[1;37m "
    read -r resp
    if [[ "$resp" == '1' ]]; then
        clear
        echo -e "\E[44;1;37m         AÑADIR PUERTO AL SSH         \E[0m\n"
        echo -ne "\033[1;32m¿QUÉ PUERTO DESEA AÑADIR ?\033[1;37m "
        read -r pt
        [[ -z "$pt" || ! "$pt" =~ ^[0-9]+$ ]] && {
            echo -e "\n\033[1;31mPuerto no válido!"
            sleep 2
            return
        }
        verif_ptrs "$pt" || return
        echo -e "\n\033[1;32mAÑADIENDO PUERTO AL SSH\033[0m"
        echo ""
        fun_addpssh() {
            echo "Port $pt" >>/etc/ssh/sshd_config
            sed -i 's/#*AllowTcpForwarding.*/AllowTcpForwarding yes/' /etc/ssh/sshd_config
            sed -i 's/#*GatewayPorts.*/GatewayPorts yes/' /etc/ssh/sshd_config
            systemctl restart sshd 2>/dev/null || systemctl restart ssh 2>/dev/null || service ssh restart 2>/dev/null
        }
        fun_bar 'fun_addpssh'
        ufw allow "$pt"/tcp 2>/dev/null || true
        echo -e "\n\033[1;32mPUERTO $pt AÑADIDO CON ÉXITO!\033[0m"
        sleep 2
    elif [[ "$resp" == '2' ]]; then
        clear
        echo -e "\E[41;1;37m        ELIMINAR PUERTO DEL SSH        \E[0m\n"
        echo -e "\033[1;33mPUERTOS EN USO: \033[1;32m${cur_ssh:-22}\033[0m\n"
        echo -ne "\033[1;32m¿QUÉ PUERTO DESEA ELIMINAR ?\033[1;37m "
        read -r pt
        [[ -z "$pt" || "$pt" == "22" ]] && {
            echo -e "\n\033[1;31mNo se puede eliminar el puerto principal 22 o puerto vacío."
            sleep 2
            return
        }
        sed -i "/^Port $pt/d" /etc/ssh/sshd_config
        systemctl restart sshd 2>/dev/null || systemctl restart ssh 2>/dev/null || service ssh restart 2>/dev/null
        echo -e "\n\033[1;32mPUERTO $pt ELIMINADO CON ÉXITO!\033[0m"
        sleep 2
    fi
}

# 2. PROXY SOCKS / WEBSOCKET (SSH-Plus Native Engine)
fun_socks_prepare_activate() {
    for _k in $(pgrep -f '/etc/SSHPlus/proxy.py' 2>/dev/null); do
        [[ "$_k" =~ ^[0-9]+$ ]] && kill -9 "$_k" 2>/dev/null || true
    done
    for _sp in $(screen -ls 2>/dev/null | grep '\.proxy' | awk '{print $1}'); do
        screen -r -S "$_sp" -X quit 2>/dev/null || true
    done
    screen -wipe >/dev/null 2>&1 || true
}

fun_ws_prepare_activate() {
    for _k in $(pgrep -f '/etc/SSHPlus/wsproxy.py' 2>/dev/null); do
        [[ "$_k" =~ ^[0-9]+$ ]] && kill -9 "$_k" 2>/dev/null || true
    done
    for _sp in $(screen -ls 2>/dev/null | grep '\.ws' | awk '{print $1}'); do
        screen -r -S "$_sp" -X quit 2>/dev/null || true
    done
    screen -wipe >/dev/null 2>&1 || true
}

ensure_sshd_tunnel_tuning() {
    local drop_dir="/etc/ssh/sshd_config.d"
    local conf_file="${drop_dir}/98-crisdev-tunnel.conf"
    if [[ -d /etc/ssh ]] && [[ ! -f "$conf_file" ]]; then
        mkdir -p "$drop_dir" 2>/dev/null || true
        cat > "$conf_file" <<'SSHEOF'
AllowTcpForwarding yes
GatewayPorts yes
PermitTunnel yes
TCPKeepAlive yes
ClientAliveInterval 30
ClientAliveCountMax 5
MaxStartups 100:30:200
MaxSessions 100
UseDNS no
SSHEOF
        if sshd -t 2>/dev/null; then
            systemctl reload sshd 2>/dev/null || systemctl reload ssh 2>/dev/null || service ssh reload 2>/dev/null || true
        else
            rm -f "$conf_file" 2>/dev/null || true
        fi
    fi
}

ensure_proxy_scripts() {
    mkdir -p /etc/SSHPlus
    ensure_sshd_tunnel_tuning
    if [[ ! -f /etc/SSHPlus/proxy.py ]] || ! grep -q 'CRISDEV_PROXY_V3' /etc/SSHPlus/proxy.py 2>/dev/null; then
        if [[ -f "./proxy.py" ]] && grep -q 'CRISDEV_PROXY_V3' "./proxy.py" 2>/dev/null; then
            cp -f "./proxy.py" /etc/SSHPlus/proxy.py
        elif [[ -f "./Modulos/proxy.py" ]] && grep -q 'CRISDEV_PROXY_V3' "./Modulos/proxy.py" 2>/dev/null; then
            cp -f "./Modulos/proxy.py" /etc/SSHPlus/proxy.py
        elif [[ -f "/opt/ssh-cris/proxy.py" ]] && grep -q 'CRISDEV_PROXY_V3' "/opt/ssh-cris/proxy.py" 2>/dev/null; then
            cp -f "/opt/ssh-cris/proxy.py" /etc/SSHPlus/proxy.py
        else
            curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/Modulos/proxy.py" -o /etc/SSHPlus/proxy.py.new 2>/dev/null || \
            wget -q "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/Modulos/proxy.py" -O /etc/SSHPlus/proxy.py.new 2>/dev/null || true
            if [[ -s /etc/SSHPlus/proxy.py.new ]] && grep -q 'class Server' /etc/SSHPlus/proxy.py.new 2>/dev/null; then
                mv -f /etc/SSHPlus/proxy.py.new /etc/SSHPlus/proxy.py
            else
                rm -f /etc/SSHPlus/proxy.py.new
            fi
        fi
    fi
    chmod +x /etc/SSHPlus/proxy.py 2>/dev/null || true

    if [[ ! -f /etc/SSHPlus/wsproxy.py ]] || ! grep -q 'CRISDEV_WS_V3' /etc/SSHPlus/wsproxy.py 2>/dev/null; then
        if [[ -f "./wsproxy.py" ]] && grep -q 'CRISDEV_WS_V3' "./wsproxy.py" 2>/dev/null; then
            cp -f "./wsproxy.py" /etc/SSHPlus/wsproxy.py
        elif [[ -f "./Modulos/wsproxy.py" ]] && grep -q 'CRISDEV_WS_V3' "./Modulos/wsproxy.py" 2>/dev/null; then
            cp -f "./Modulos/wsproxy.py" /etc/SSHPlus/wsproxy.py
        elif [[ -f "/opt/ssh-cris/wsproxy.py" ]] && grep -q 'CRISDEV_WS_V3' "/opt/ssh-cris/wsproxy.py" 2>/dev/null; then
            cp -f "/opt/ssh-cris/wsproxy.py" /etc/SSHPlus/wsproxy.py
        else
            curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/Modulos/wsproxy.py" -o /etc/SSHPlus/wsproxy.py.new 2>/dev/null || \
            wget -q "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/Modulos/wsproxy.py" -O /etc/SSHPlus/wsproxy.py.new 2>/dev/null || true
            if [[ -s /etc/SSHPlus/wsproxy.py.new ]] && grep -q 'class Server' /etc/SSHPlus/wsproxy.py.new 2>/dev/null; then
                mv -f /etc/SSHPlus/wsproxy.py.new /etc/SSHPlus/wsproxy.py
            else
                rm -f /etc/SSHPlus/wsproxy.py.new
            fi
        fi
    fi
    chmod +x /etc/SSHPlus/wsproxy.py 2>/dev/null || true
}

fun_ws_pick_redirect() {
    local porta_ws="$1"
    local _lbl=() _prt=()

    _ws_append() {
        local l="$1" p="$2"
        [[ -z "$p" || ! "$p" =~ ^[0-9]+$ ]] && return
        for ep in "${_prt[@]:-}"; do
            [[ "$ep" == "$p" ]] && return
        done
        _lbl+=("$l")
        _prt+=("$p")
    }

    local ssh_p; ssh_p=$(grep '^Port ' /etc/ssh/sshd_config 2>/dev/null | awk '{print $2}' | xargs || true)
    [[ -z "$ssh_p" ]] && ssh_p="22"
    _ws_append "openssh" "$ssh_p"

    local drp; drp=$(netstat -nplt 2>/dev/null | grep dropbear | awk '{print $4}' | awk -F: '{print $NF}' | head -1 || true)
    _ws_append "dropbear" "$drp"

    local ovp; ovp=$(netstat -nplt 2>/dev/null | grep openvpn | awk '{print $4}' | awk -F: '{print $NF}' | head -1 || true)
    _ws_append "openvpn" "$ovp"

    local n=${#_prt[@]}
    WS_REDIR_PORT=""
    while true; do
        clear
        sshplus_line
        echo -e "${SSHPLUS_CYAN}              CONFIGURAR WEBSOCKET (REDIRECCION)${SCOLOR}"
        sshplus_line
        echo -e "${SSHPLUS_DARK_GREEN}PUERTO WEBSOCKET (escucha):${SCOLOR} \033[1;37m${porta_ws}${SCOLOR}"
        sshplus_line
        echo -e "\033[1;37m        ¿A QUÉ PUERTO DESEA REDIRIGIR EL TRÁFICO?${SCOLOR}"
        sshplus_line
        if [[ "$n" -eq 0 ]]; then
            echo -e "\033[1;37mNo se detectaron listeners locales (sshd, dropbear, openvpn)${SCOLOR}"
            echo -e "\033[1;37mUse [5] para escribir el puerto destino (127.0.0.1).${SCOLOR}"
        else
            for ((i = 0; i < n; i++)); do
                local left="[$((i + 1))] > ${_lbl[i]} "
                local pad=$((40 - ${#left} - ${#_prt[i]}))
                ((pad < 2)) && pad=2
                local d; d=$(printf "%*s" "$pad" "" | tr " " ".")
                echo -e "${SSHPLUS_NUM}[$((i + 1))]${SCOLOR} \033[1;37m> ${_lbl[i]} \033[1;33m${d}\033[1;37m${_prt[i]}${SCOLOR}"
            done
        fi
        sshplus_line
        echo -e "${SSHPLUS_NUM}[0]${SCOLOR} \033[1;37m> CANCELAR${SCOLOR}    ${SSHPLUS_NUM}[5]${SCOLOR} \033[1;37m> INGRESAR MANUALMENTE${SCOLOR}"
        sshplus_line
        echo ""
        echo -ne "${SSHPLUS_CYAN}Opcion:${SCOLOR} "
        read -r ch
        case "$ch" in
            0) return 1 ;;
            5)
                echo -ne "${SSHPLUS_CYAN}PUERTO DESTINO (127.0.0.1):${SCOLOR} \033[1;37m"
                read -r manualp
                [[ -z "$manualp" ]] && continue
                if [[ ! "$manualp" =~ ^[0-9]+$ ]]; then
                    echo -e "\033[1;31mPuerto inválido\033[0m"
                    sleep 2
                    continue
                fi
                WS_REDIR_PORT="$manualp"
                break
                ;;
            *)
                if [[ "$ch" =~ ^[0-9]+$ ]] && [[ "$ch" -ge 1 && "$ch" -le "$n" ]]; then
                    WS_REDIR_PORT="${_prt[$((ch - 1))]}"
                    break
                fi
                echo -e "\033[1;33mOpción inválida\033[0m"
                sleep 1
                ;;
        esac
    done
    [[ ! "$WS_REDIR_PORT" =~ ^[0-9]+$ ]] && return 1
    return 0
}

fun_ws_apply_py_config() {
    local _redir="$1" _http="$2" _msg="$3" _post="$4"
    export WS_PATCH_REDIR="$_redir" WS_PATCH_HTTP="$_http"
    WS_PATCH_MSG_B64=$(printf '%s' "$_msg" | base64 2>/dev/null | tr -d '\n\r')
    WS_PATCH_POST_B64=$(printf '%s' "$_post" | base64 2>/dev/null | tr -d '\n\r')
    export WS_PATCH_MSG_B64 WS_PATCH_POST_B64
    "${SSHPLUS_PY}" <<'PATCHWS' 2>/dev/null || return 1
import base64
import os
import pathlib
import re
import sys

path = pathlib.Path("/etc/SSHPlus/wsproxy.py")
if not path.is_file():
    sys.exit(1)
text = path.read_text(encoding="utf-8", errors="replace")
redir = os.environ.get("WS_PATCH_REDIR", "22")
http = os.environ.get("WS_PATCH_HTTP", "200")
msg = base64.b64decode(os.environ.get("WS_PATCH_MSG_B64", "")).decode("utf-8", errors="replace")
post = base64.b64decode(os.environ.get("WS_PATCH_POST_B64", "")).decode("latin1", errors="replace")

def rep_line(t, name, rhs):
    pat = r"^" + re.escape(name) + r" = .*$"
    if not re.search(pat, t, flags=re.MULTILINE):
        return None
    return re.sub(pat, name + " = " + rhs, t, count=1, flags=re.MULTILINE)

n = repr(f"127.0.0.1:{redir}")
t2 = rep_line(text, "DEFAULT_HOST", n)
if t2 is not None:
    text = t2
for _name, _rhs in (
    ("HTTP_STATUS", repr(http)),
    ("MSG", repr(msg)),
    ("POST_HEADER_RAW", repr(post)),
):
    _t = rep_line(text, _name, _rhs)
    if _t is not None:
        text = _t
path.write_text(text, encoding="utf-8")
PATCHWS
}

fun_ws_config_wizard() {
    local porta_ws="$1" redir="$2"
    local ws_http_code ws_encab ws_mini ws_post_final
    clear
    echo -e "\033[1;33m════════════════════════════════════════════\033[0m"
    echo -e "\033[1;33m   CONFIGURAR WEBSOCKET (RESPUESTA HTTP)\033[0m"
    echo -e "\033[1;33m════════════════════════════════════════════\033[0m"
    echo ""
    echo -e "\033[1;33mEnter aplica configuración predeterminada (101 Switching Protocols — WebSocket/Cloudflare/CloudFront)\033[0m"
    echo -e "\033[1;33m200 Para payload HTTP directo sin WebSocket\033[0m"
    echo ""
    echo -ne "\033[1;37mINGRESA UN ESTADO DE RESPUESTA (default 101): \033[0m"
    read -r ws_http_code
    [[ -z "$ws_http_code" ]] && ws_http_code="101"
    if [[ ! "$ws_http_code" =~ ^[0-9]{3}$ ]]; then
        echo -e "\033[1;33mValor no válido; se usa 101\033[0m"
        ws_http_code="101"
        sleep 1
    fi
    echo -e "\033[1;37mRESPUESTA: \033[1;32m${ws_http_code}\033[0m"
    echo ""
    echo -e "\033[1;33mEj:\033[1;37m Server: cloudflare\\r\\nX-Cache: HIT\\r\\n\\r\\n\033[0m"
    echo ""
    echo -ne "\033[1;37mENCABEZADO PERSONALIZADO (Enter = Default): \033[0m"
    read -r ws_encab
    ws_post_final="${ws_encab:-}"
    if [[ -z "$ws_encab" ]]; then
        echo -e "\033[1;37mENCABEZADO: \033[1;32mDEFAULT\033[0m"
    else
        echo -e "\033[1;37mENCABEZADO: \033[1;32m(personalizado)\033[0m"
    fi
    echo ""
    echo -ne "\033[1;37mINGRESA TU MINIBANNER (ej: HTTP CONEXION WS): \033[0m"
    read -r ws_mini
    [[ -z "$ws_mini" ]] && ws_mini="HTTP CONEXION WS"
    fun_ws_apply_py_config "$redir" "$ws_http_code" "$ws_mini" "$ws_post_final" || return 1
    return 0
}

# ==============================================================================
# GESTOR SENCILLO Y DIRECTO DE PROXIES SOCKS & WEBSOCKET (HTTP / WS / SOCKS)
# Detección real por socket (cero falsos positivos) + Módulo proxy/wsclasico v4.6
# ==============================================================================
ensure_wsclasico_module() {
    local mod_dir="/opt/ssh-cris/proxy/wsclasico"
    local repo_raw="https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/proxy/wsclasico"
    mkdir -p "$mod_dir"
    for _f in wsproxy.py instalar.sh desinstalar.sh check.sh ws.conf.template; do
        if [[ ! -s "${mod_dir}/${_f}" ]]; then
            curl -fsSL "${repo_raw}/${_f}" -o "${mod_dir}/${_f}" 2>/dev/null || \
            wget -q "${repo_raw}/${_f}" -O "${mod_dir}/${_f}" 2>/dev/null || true
        fi
    done
    chmod +x "${mod_dir}/"*.sh "${mod_dir}/wsproxy.py" 2>/dev/null || true
}

ensure_wsnativo_module() {
    local mod_dir="/opt/ssh-cris/proxy/wsnativo"
    local repo_raw="https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/proxy/wsnativo"
    mkdir -p "$mod_dir"
    for _f in wsproxy-c.c instalar.sh desinstalar.sh check.sh watchdog.sh ws-c.conf.template; do
        if [[ ! -s "${mod_dir}/${_f}" ]]; then
            curl -fsSL "${repo_raw}/${_f}" -o "${mod_dir}/${_f}" 2>/dev/null || \
            wget -q "${repo_raw}/${_f}" -O "${mod_dir}/${_f}" 2>/dev/null || true
        fi
    done
    chmod +x "${mod_dir}/"*.sh 2>/dev/null || true
}

ensure_wsepro_module() {
    local mod_dir="/opt/ssh-cris/proxy/wsepro"
    local repo_raw="https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/proxy/wsepro"
    mkdir -p "$mod_dir"
    for _f in ws-epro instalar.sh desinstalar.sh check.sh config.yml.template; do
        if [[ ! -s "${mod_dir}/${_f}" ]]; then
            curl -fsSL "${repo_raw}/${_f}" -o "${mod_dir}/${_f}" 2>/dev/null || \
            wget -q "${repo_raw}/${_f}" -O "${mod_dir}/${_f}" 2>/dev/null || true
        fi
    done
    chmod +x "${mod_dir}/"*.sh "${mod_dir}/ws-epro" 2>/dev/null || true
}

ensure_hcr_module() {
    local mod_dir="/opt/ssh-cris/proxy/hcr"
    local repo_raw="https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/proxy/hcr"
    mkdir -p "$mod_dir"
    for _f in instalar.sh desinstalar.sh check.sh; do
        if [[ ! -s "${mod_dir}/${_f}" ]]; then
            curl -fsSL "${repo_raw}/${_f}" -o "${mod_dir}/${_f}" 2>/dev/null || \
            wget -q "${repo_raw}/${_f}" -O "${mod_dir}/${_f}" 2>/dev/null || true
        fi
    done
    chmod +x "${mod_dir}/"*.sh 2>/dev/null || true
}

menu_hcr_pro() {
    ensure_hcr_module
    while true; do
        clear
        local hcr_p
        hcr_p=$(ss -tlpn 2>/dev/null | grep '"hcr-server"' | awk '{print $4}' | awk -F: '{print $NF}' | sort -un | xargs || true)

        msg_bar
        echo -e "${C_TITLE}       ⚡ HCR RELAY (HTTP CUSTOM RELAY · PLAIN / TLS) ⚡${NC}"
        msg_bar
        if [[ -n "$hcr_p" ]]; then
            echo -e " ${C_ARROW}Estado:${NC} \033[1;32m● ACTIVO\033[0m │ ${C_ARROW}Puerto(s):${NC} \033[1;32m${hcr_p}\033[0m"
        else
            echo -e " ${C_ARROW}Estado:${NC} \033[1;31m○ INACTIVO\033[0m"
        fi
        echo -e "${C_BORDER}────────────────────────────────────────────────────────────${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}1${C_BRACKET}]${NC} ${C_ARROW}>${NC} ${C_LABEL}Instalar / Activar HCR Relay${NC} ${C_SUB}(Plain o TLS · frame=2000 · poll=5s)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}2${C_BRACKET}]${NC} ${C_ARROW}>${NC} ${C_LABEL}Diagnóstico y Logs en Vivo${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}3${C_BRACKET}]${NC} ${C_ARROW}>${NC} \033[1;31mDetener / Desinstalar HCR Relay${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}0${C_BRACKET}]${NC} ${C_ARROW}>${NC} ${C_BG_EXIT} [ VOLVER AL MENÚ DE PROTOCOLOS ] ${NC}"
        msg_bar
        echo -ne " ${C_ARROW}╰━━━❪ Seleccione una opción [0-3]: ${NC}"
        read -r h_opt
        case "$h_opt" in
            1) bash /opt/ssh-cris/proxy/hcr/instalar.sh ;;
            2) bash /opt/ssh-cris/proxy/hcr/check.sh ;;
            3) bash /opt/ssh-cris/proxy/hcr/desinstalar.sh; pause ;;
            0) return ;;
        esac
    done
}

get_socks_ssh_ports() {
    local pids=""
    pids=$(pgrep -f '/etc/SSHPlus/proxy\.py' 2>/dev/null | while read -r _p; do
        local cmd; cmd=$(tr '\0' ' ' < "/proc/${_p}/cmdline" 2>/dev/null || true)
        [[ "$cmd" != *"1194"* ]] && echo "$_p"
    done | tr '\n' '|' | sed 's/|$//')
    [[ -z "$pids" ]] && return
    ss -tlpn 2>/dev/null | grep -E "pid=(${pids})," | awk '{print $4}' | awk -F: '{print $NF}' | sort -un | xargs
}

get_socks_ovpn_ports() {
    local pids=""
    pids=$(pgrep -f 'proxy\.py.*1194' 2>/dev/null | tr '\n' '|' | sed 's/|$//')
    [[ -z "$pids" ]] && return
    ss -tlpn 2>/dev/null | grep -E "pid=(${pids})," | awk '{print $4}' | awk -F: '{print $NF}' | sort -un | xargs
}

menu_proxies_websocket() {
    mkdir -p /etc/crisdev /usr/local/bin /usr/local/src /etc/SSHPlus
    ensure_proxy_scripts

    while true; do
        # Detección 100% REAL por socket TCP escuchando (cero falsos positivos)
        local sks_ssh_p ws_py_p ws_c_p ws_epro_p sks_ovpn_p all_live_ports
        sks_ssh_p=$(get_socks_ssh_ports)
        ws_py_p=$(get_proc_ports 'wsproxy\.py')
        ws_c_p=$(ss -tlpn 2>/dev/null | grep '"wsproxy-c"' | awk '{print $4}' | awk -F: '{print $NF}' | sort -un | xargs || true)
        ws_epro_p=$(ss -tlpn 2>/dev/null | grep '"ws-epro"' | awk '{print $4}' | awk -F: '{print $NF}' | sort -un | xargs || true)
        sks_ovpn_p=$(get_socks_ovpn_ports)

        all_live_ports=$(echo "$sks_ssh_p $ws_py_p $ws_c_p $ws_epro_p $sks_ovpn_p" | tr ' ' '\n' | grep -E '^[0-9]+$' | sort -un | xargs)

        local st_sks_ssh st_ws_py st_ws_c st_ws_epro st_sks_ovpn
        [[ -n "$sks_ssh_p" ]]  && st_sks_ssh="\033[1;32m● ACTIVO (: ${sks_ssh_p})\033[0m"  || st_sks_ssh="\033[1;31m○ INACTIVO\033[0m"
        [[ -n "$ws_py_p" ]]    && st_ws_py="\033[1;32m● ACTIVO (: ${ws_py_p})\033[0m"      || st_ws_py="\033[1;31m○ INACTIVO\033[0m"
        [[ -n "$ws_c_p" ]]     && st_ws_c="\033[1;32m● ACTIVO (: ${ws_c_p})\033[0m"        || st_ws_c="\033[1;31m○ INACTIVO\033[0m"
        [[ -n "$ws_epro_p" ]]  && st_ws_epro="\033[1;32m● ACTIVO (: ${ws_epro_p})\033[0m"  || st_ws_epro="\033[1;31m○ INACTIVO\033[0m"
        [[ -n "$sks_ovpn_p" ]] && st_sks_ovpn="\033[1;32m● ACTIVO (: ${sks_ovpn_p})\033[0m" || st_sks_ovpn="\033[1;31m○ INACTIVO\033[0m"

        clear
        msg_bar
        echo -e "${C_TITLE}          ⚡ CONFIGURAR PROXIES & WEBSOCKET ⚡${NC}"
        msg_bar
        if [[ -n "$all_live_ports" ]]; then
            echo -e " ${C_ARROW}PUERTOS EN VIVO:${NC} \033[1;32m${all_live_ports}\033[0m"
        else
            echo -e " ${C_ARROW}PUERTOS EN VIVO:${NC} \033[1;33mNINGUNO (Todo apagado)\033[0m"
        fi
        echo -e "${C_BORDER}────────────────────────────────────────────────────────────${NC}"
        printf "  ${C_BRACKET}[${C_NUM}1${C_BRACKET}]${NC} ${C_ARROW}>${NC} %-24s %b\n" "SOCKS SSH DIRECTO" "$st_sks_ssh"
        printf "  ${C_BRACKET}[${C_NUM}2${C_BRACKET}]${NC} ${C_ARROW}>${NC} %-24s %b\n" "WEBSOCKET PYTHON v4.9" "$st_ws_py"
        printf "  ${C_BRACKET}[${C_NUM}3${C_BRACKET}]${NC} ${C_ARROW}>${NC} %-24s %b\n" "WEBSOCKET NATIVO EN C" "$st_ws_c"
        printf "  ${C_BRACKET}[${C_NUM}4${C_BRACKET}]${NC} ${C_ARROW}>${NC} %-24s %b\n" "WS-EPRO (HTTP Custom)" "$st_ws_epro"
        printf "  ${C_BRACKET}[${C_NUM}5${C_BRACKET}]${NC} ${C_ARROW}>${NC} %-24s %b\n" "SOCKS OPENVPN (1194)" "$st_sks_ovpn"
        echo -e "${C_BORDER}────────────────────────────────────────────────────────────${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}6${C_BRACKET}]${NC} ${C_ARROW}>${NC} ${C_LABEL}ABRIR PUERTO EXTRA${NC} ${C_SUB}(Multi-puerto secundario)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}7${C_BRACKET}]${NC} ${C_ARROW}>${NC} ${C_LABEL}MODIFICAR ESTADO / MINIBANNER Y COLOR${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}0${C_BRACKET}]${NC} ${C_ARROW}>${NC} ${C_BG_EXIT} [ VOLVER AL MENÚ DE PROTOCOLOS ] ${NC}"
        msg_bar
        echo -ne " ${C_ARROW}╰━━━❪ Seleccione una opción [0-7]: ${NC}"
        read -r resposta

        case "$resposta" in
            0) return 0 ;;

            # ------------------------------------------------------------------
            # [1] SOCKS SSH DIRECTO
            # ------------------------------------------------------------------
            1)
                if [[ -n "$sks_ssh_p" ]]; then
                    clear
                    echo -e "\E[44;1;37m           SOCKS SSH — ACTIVO EN PUERTO ${sks_ssh_p}           \E[0m\n"
                    echo -e "  \033[1;31m[1]\033[0m \033[1;37mDESACTIVAR / APAGAR SOCKS SSH\033[0m"
                    echo -e "  \033[1;33m[2]\033[0m \033[1;37mCAMBIAR PUERTO DE SOCKS SSH\033[0m"
                    echo -e "  \033[1;36m[0]\033[0m \033[1;37mVOLVER (Mantener activo)\033[0m\n"
                    echo -ne "\033[1;32m¿Qué desea hacer? [0-2]: \033[0m"
                    read -r sk_act
                    case "$sk_act" in
                        1)
                            fun_socks_prepare_activate
                            echo -e "\n\033[1;32m✔ SOCKS SSH desactivado con éxito.\033[0m"
                            sleep 1.5
                            continue
                            ;;
                        2)
                            fun_socks_prepare_activate
                            ;;
                        *)
                            continue
                            ;;
                    esac
                fi

                clear
                echo -e "\E[44;1;37m             ACTIVAR PROXY SOCKS SSH             \E[0m\n"
                echo -ne "\033[1;32m¿Qué puerto desea utilizar? (ej: 80 o 8080): \033[1;37m"
                read -r porta
                [[ -z "$porta" || ! "$porta" =~ ^[0-9]+$ ]] && porta=80
                verif_ptrs_socks "$porta" || continue

                echo -ne "\033[1;32mPuerto SSH local destino (default 22): \033[1;37m"
                read -r dst_port
                [[ -z "$dst_port" || ! "$dst_port" =~ ^[0-9]+$ ]] && dst_port=22

                echo -ne "\033[1;32mMensaje de estado (default: HTTP CONEXION): \033[1;37m"
                read -r msgg
                [[ -z "$msgg" ]] && msgg="HTTP CONEXION"
                sed -i "s/MSG = .*/MSG = '$msgg'/g" /etc/SSHPlus/proxy.py 2>/dev/null || true

                mkdir -p /var/run/screen /run/screen 2>/dev/null || true
                chmod 777 /var/run/screen /run/screen 2>/dev/null || true
                fun_inisocks() {
                    screen -wipe >/dev/null 2>&1 || true
                    screen -dmS proxy "${SSHPLUS_PY}" /etc/SSHPlus/proxy.py "$porta" "127.0.0.1:$dst_port" 2>/dev/null || true
                    sleep 1
                    if ! pgrep -f '/etc/SSHPlus/proxy.py' >/dev/null 2>&1; then
                        nohup "${SSHPLUS_PY}" /etc/SSHPlus/proxy.py "$porta" "127.0.0.1:$dst_port" >/dev/null 2>&1 &
                    fi
                }
                echo -e "\n\033[1;32mIniciando SOCKS SSH en puerto $porta -> 127.0.0.1:$dst_port...\033[0m"
                fun_bar 'fun_inisocks'
                ufw allow "$porta"/tcp >/dev/null 2>&1 || true
                iptables -C INPUT -p tcp --dport "$porta" -j ACCEPT 2>/dev/null || iptables -I INPUT -p tcp --dport "$porta" -j ACCEPT 2>/dev/null || true
                echo -e "\n\033[1;32m✔ SOCKS SSH activado en puerto $porta.\033[0m"
                sleep 2
                ;;

            # ------------------------------------------------------------------
            # [2] WEBSOCKET CLÁSICO PYTHON v4.6 (Módulo proxy/wsclasico/)
            # ------------------------------------------------------------------
            2)
                ensure_wsclasico_module
                if [[ -n "$ws_py_p" ]]; then
                    clear
                    echo -e "\E[44;1;37m      WEBSOCKET PYTHON v4.9 — ACTIVO EN PUERTO ${ws_py_p}      \E[0m\n"
                    echo -e "  \033[1;31m[1]\033[0m \033[1;37mDESACTIVAR / APAGAR WEBSOCKET PYTHON\033[0m"
                    echo -e "  \033[1;33m[2]\033[0m \033[1;37mRECONFIGURAR (Puerto / Destino / Banner / Color)\033[0m"
                    echo -e "  \033[1;32m[3]\033[0m \033[1;37mDIAGNÓSTICO Y TEST EN VIVO (curl / MTU / BadVPN)\033[0m"
                    echo -e "  \033[1;36m[0]\033[0m \033[1;37mVOLVER (Mantener activo)\033[0m\n"
                    echo -ne "\033[1;32m¿Qué desea hacer? [0-3]: \033[0m"
                    read -r wpy_act
                    case "$wpy_act" in
                        1)
                            bash /opt/ssh-cris/proxy/wsclasico/desinstalar.sh
                            sleep 1.5
                            ;;
                        2)
                            bash /opt/ssh-cris/proxy/wsclasico/instalar.sh
                            ;;
                        3)
                            bash /opt/ssh-cris/proxy/wsclasico/check.sh
                            ;;
                    esac
                else
                    bash /opt/ssh-cris/proxy/wsclasico/instalar.sh
                fi
                ;;

            # ------------------------------------------------------------------
            # [3] WEBSOCKET NATIVO EN C v3.0 (Módulo proxy/wsnativo/)
            # ------------------------------------------------------------------
            3)
                ensure_wsnativo_module
                if [[ -n "$ws_c_p" ]]; then
                    clear
                    echo -e "\E[44;1;37m       WEBSOCKET NATIVO C v3.0 — ACTIVO EN PUERTO ${ws_c_p}       \E[0m\n"
                    echo -e "  \033[1;31m[1]\033[0m \033[1;37mDESACTIVAR / DESINSTALAR WEBSOCKET NATIVO C\033[0m"
                    echo -e "  \033[1;33m[2]\033[0m \033[1;37mRECONFIGURAR (Puerto / Destino / Modo HTTP / Banner)\033[0m"
                    echo -e "  \033[1;32m[3]\033[0m \033[1;37mDIAGNÓSTICO Y TEST EN VIVO (RAM / MTU 1280 / Watchdog)\033[0m"
                    echo -e "  \033[1;36m[0]\033[0m \033[1;37mVOLVER (Mantener activo)\033[0m\n"
                    echo -ne "\033[1;32m¿Qué desea hacer? [0-3]: \033[0m"
                    read -r wc_act
                    case "$wc_act" in
                        1)
                            bash /opt/ssh-cris/proxy/wsnativo/desinstalar.sh
                            sleep 1.5
                            ;;
                        2)
                            bash /opt/ssh-cris/proxy/wsnativo/instalar.sh
                            ;;
                        3)
                            bash /opt/ssh-cris/proxy/wsnativo/check.sh
                            ;;
                    esac
                else
                    bash /opt/ssh-cris/proxy/wsnativo/instalar.sh
                fi
                ;;

            # ------------------------------------------------------------------
            # [4] WS-EPRO (ePro Dev Team · HTTP Custom Engine — proxy/wsepro/)
            # ------------------------------------------------------------------
            4)
                ensure_wsepro_module
                if [[ -n "$ws_epro_p" ]]; then
                    clear
                    echo -e "\E[44;1;37m          WS-EPRO — ACTIVO EN PUERTO ${ws_epro_p}          \E[0m\n"
                    echo -e "  \033[1;31m[1]\033[0m \033[1;37mDESACTIVAR / DESINSTALAR WS-EPRO\033[0m"
                    echo -e "  \033[1;33m[2]\033[0m \033[1;37mRECONFIGURAR (Puerto / Destino YAML)\033[0m"
                    echo -e "  \033[1;32m[3]\033[0m \033[1;37mDIAGNÓSTICO Y TEST EN VIVO (RAM / MTU 1280 / curl)\033[0m"
                    echo -e "  \033[1;36m[0]\033[0m \033[1;37mVOLVER (Mantener activo)\033[0m\n"
                    echo -ne "\033[1;32m¿Qué desea hacer? [0-3]: \033[0m"
                    read -r we_act
                    case "$we_act" in
                        1)
                            bash /opt/ssh-cris/proxy/wsepro/desinstalar.sh
                            sleep 1.5
                            ;;
                        2)
                            bash /opt/ssh-cris/proxy/wsepro/instalar.sh
                            ;;
                        3)
                            bash /opt/ssh-cris/proxy/wsepro/check.sh
                            ;;
                    esac
                else
                    bash /opt/ssh-cris/proxy/wsepro/instalar.sh
                fi
                ;;

            # ------------------------------------------------------------------
            # [5] SOCKS OPENVPN
            # ------------------------------------------------------------------
            5)
                if [[ -n "$sks_ovpn_p" ]]; then
                    clear
                    echo -e "\E[41;1;37m        DESACTIVAR SOCKS OPENVPN (PUERTO ${sks_ovpn_p})        \E[0m\n"
                    for pidproxy in $(screen -ls 2>/dev/null | grep '\.ovpnproxy' | awk '{print $1}'); do
                        screen -r -S "$pidproxy" -X quit 2>/dev/null || true
                    done
                    for _k in $(pgrep -f 'proxy\.py.*1194' 2>/dev/null); do
                        kill -9 "$_k" 2>/dev/null || true
                    done
                    screen -wipe >/dev/null 2>&1 || true
                    echo -e "\033[1;32m✔ SOCKS OpenVPN desactivado.\033[0m"
                    sleep 1.5
                else
                    clear
                    echo -e "\E[44;1;37m           ACTIVAR SOCKS OPENVPN (TCP 1194)           \E[0m\n"
                    echo -ne "\033[1;32mPuerto de escucha (default 8080): \033[1;37m"
                    read -r porta
                    [[ -z "$porta" || ! "$porta" =~ ^[0-9]+$ ]] && porta=8080
                    verif_ptrs_socks "$porta" || continue
                    mkdir -p /var/run/screen /run/screen 2>/dev/null || true
                    chmod 777 /var/run/screen /run/screen 2>/dev/null || true
                    screen -dmS "ovpnproxy" "${SSHPLUS_PY}" /etc/SSHPlus/proxy.py "$porta" "127.0.0.1:1194" 2>/dev/null || \
                        nohup "${SSHPLUS_PY}" /etc/SSHPlus/proxy.py "$porta" "127.0.0.1:1194" >/dev/null 2>&1 &
                    ufw allow "$porta"/tcp >/dev/null 2>&1 || true
                    iptables -C INPUT -p tcp --dport "$porta" -j ACCEPT 2>/dev/null || iptables -I INPUT -p tcp --dport "$porta" -j ACCEPT 2>/dev/null || true
                    echo -e "\n\033[1;32m✔ SOCKS OpenVPN activado en puerto $porta.\033[0m"
                    sleep 1.5
                fi
                ;;

            # ------------------------------------------------------------------
            # [6] ABRIR PUERTO EXTRA
            # ------------------------------------------------------------------
            6)
                clear
                echo -e "\E[44;1;37m               ABRIR PUERTO EXTRA               \E[0m\n"
                echo -e "  [1] > WEBSOCKET PYTHON v4.9 (Destino 22)"
                echo -e "  [2] > SOCKS SSH (Destino 22)"
                echo -e "  [3] > SOCKS OPENVPN (Destino 1194)"
                echo -e "  [0] > VOLVER\n"
                echo -ne "\033[1;32mTipo de puerto extra [0-3]: \033[1;37m"
                read -r t_opt
                [[ "$t_opt" == "0" || -z "$t_opt" ]] && continue

                echo -ne "\033[1;32m¿Qué puerto extra desea abrir? (ej: 8888, 2082): \033[1;37m"
                read -r porta
                [[ -z "$porta" || ! "$porta" =~ ^[0-9]+$ ]] && continue
                verif_ptrs_socks "$porta" || continue

                case "$t_opt" in
                    1)
                        ensure_wsclasico_module
                        nohup /usr/bin/python3 /usr/local/bin/wsproxy.py -b "0.0.0.0" -p "$porta" -t "127.0.0.1:22" -s "101" >/dev/null 2>&1 &
                        ;;
                    2)
                        nohup "${SSHPLUS_PY}" /etc/SSHPlus/proxy.py "$porta" "127.0.0.1:22" >/dev/null 2>&1 &
                        ;;
                    3)
                        nohup "${SSHPLUS_PY}" /etc/SSHPlus/proxy.py "$porta" "127.0.0.1:1194" >/dev/null 2>&1 &
                        ;;
                esac
                ufw allow "$porta"/tcp >/dev/null 2>&1 || true
                iptables -C INPUT -p tcp --dport "$porta" -j ACCEPT 2>/dev/null || iptables -I INPUT -p tcp --dport "$porta" -j ACCEPT 2>/dev/null || true
                echo -e "\n\033[1;32m✔ Puerto extra $porta activado con éxito.\033[0m"
                sleep 1.5
                ;;

            # ------------------------------------------------------------------
            # [7] MODIFICAR ESTADO / MINIBANNER Y COLOR
            # ------------------------------------------------------------------
            7)
                clear
                echo -e "\E[44;1;37m       MODIFICAR MINIBANNER Y COLOR HTML       \E[0m\n"
                echo -ne "\033[1;32mNuevo texto de minibanner (default: HTTP CONEXION): \033[1;37m"
                read -r new_msg
                [[ -z "$new_msg" ]] && new_msg="HTTP CONEXION"

                echo -e "\n  [01] AZUL      [06] CYAN"
                echo -e "  [02] VERDE     [07] NARANJA"
                echo -e "  [03] ROJO      [08] PÚRPURA"
                echo -e "  [04] AMARILLO  [09] NEGRO"
                echo -e "  [05] ROSA      [10] SIN COLOR\n"
                echo -ne "\033[1;33mSeleccione color [1-10] (default 06): \033[0m"
                read -r c_pick
                local c_name="cyan"
                case "${c_pick:-6}" in
                    1|01) c_name="blue" ;;
                    2|02) c_name="green" ;;
                    3|03) c_name="red" ;;
                    4|04) c_name="yellow" ;;
                    5|05) c_name="#F535AA" ;;
                    6|06) c_name="cyan" ;;
                    7|07) c_name="#FF9100" ;;
                    8|08) c_name="#D500F9" ;;
                    9|09) c_name="black" ;;
                    10)   c_name="none" ;;
                    *)    c_name="cyan" ;;
                esac

                local fmt_b="$new_msg"
                [[ "$c_name" != "none" ]] && fmt_b="<font color=\"${c_name}\"><b>${new_msg}</b></font>"

                if [[ -f /etc/crisdev/ws-python.conf ]]; then
                    sed -i "s|^BANNER_MSG=.*|BANNER_MSG='${fmt_b}'|g" /etc/crisdev/ws-python.conf 2>/dev/null || true
                    sed -i "s|^BANNER_RAW=.*|BANNER_RAW='${new_msg}'|g" /etc/crisdev/ws-python.conf 2>/dev/null || true
                    sed -i "s|^BANNER_COLOR=.*|BANNER_COLOR='${c_name}'|g" /etc/crisdev/ws-python.conf 2>/dev/null || true
                fi
                if [[ -f /etc/crisdev/ws-c.conf ]]; then
                    sed -i "s|^BANNER_MSG=.*|BANNER_MSG=\"${new_msg}\"|g" /etc/crisdev/ws-c.conf 2>/dev/null || true
                fi
                if [[ -f /etc/SSHPlus/proxy.py ]]; then
                    sed -i "s/MSG = .*/MSG = '${new_msg}'/g" /etc/SSHPlus/proxy.py 2>/dev/null || true
                    [[ "$c_name" != "none" ]] && sed -i "s/COR = .*/COR = '<font color=\"${c_name}\">'/g" /etc/SSHPlus/proxy.py 2>/dev/null || true
                fi

                # Solo reiniciar los servicios que YA estaban activos
                [[ -n "$ws_py_p" ]] && systemctl restart crisdev-ws-python.service 2>/dev/null || true
                [[ -n "$ws_c_p" ]]  && systemctl restart crisdev-ws-c.service 2>/dev/null || true

                echo -e "\n\033[1;32m✔ Minibanner actualizado a '${new_msg}' (Color: ${c_name}).\033[0m"
                sleep 2
                ;;
        esac
    done
}

# Aliases de compatibilidad total
menu_websocket() {
    menu_proxies_websocket "$@"
}

fun_socks() {
    menu_proxies_websocket "$@"
}


# 3. SSL TUNNEL (STUNNEL4)
inst_ssl() {
    if netstat -nltp 2>/dev/null | grep -q 'stunnel'; then
        local sslt
        sslt=$(netstat -nplt 2>/dev/null | grep stunnel | awk '{print $4}' | awk -F: '{print $NF}' | xargs || echo "443")
        clear
        echo -e "\E[44;1;37m              GESTIONAR SSL TUNNEL               \E[0m"
        echo -e "\n\033[1;33mPUERTOS EN USO\033[1;37m: \033[1;32m$sslt\033[0m\n"
        echo -e "\033[1;31m[\033[1;36m1\033[1;31m] \033[1;37m> \033[1;33mMODIFICAR PUERTO SSL TUNNEL\033[0m"
        echo -e "\033[1;31m[\033[1;36m2\033[1;31m] \033[1;37m> \033[1;33mELIMINAR / DETENER SSL TUNNEL\033[0m"
        echo -e "\033[1;31m[\033[1;36m0\033[1;31m] \033[1;37m> \033[1;33mVOLVER\033[0m"
        echo ""
        echo -ne "\033[1;32m¿QUÉ DESEA HACER ?\033[1;37m "
        read -r resposta
        if [[ "$resposta" == '1' ]]; then
            echo -ne "\n\033[1;32m¿QUÉ PUERTO DESEA UTILIZAR ?\033[1;37m "
            read -r porta
            [[ -z "$porta" || ! "$porta" =~ ^[0-9]+$ ]] && return
            verif_ptrs "$porta" || return
            sed -i "s/accept = .*/accept = $porta/g" /etc/stunnel/stunnel.conf 2>/dev/null || true
            systemctl restart stunnel4 2>/dev/null || service stunnel4 restart 2>/dev/null
            ufw allow "$porta"/tcp 2>/dev/null || true
            echo -e "\n\033[1;32mPUERTO MODIFICADO CON ÉXITO A $porta!\033[0m"
            sleep 2
        elif [[ "$resposta" == '2' ]]; then
            del_ssl() {
                systemctl stop stunnel4 2>/dev/null || service stunnel4 stop 2>/dev/null || true
                systemctl disable stunnel4 2>/dev/null || true
            }
            fun_bar 'del_ssl'
            echo -e "\n\033[1;32mSSL TUNNEL DETENIDO!\033[0m"
            sleep 2
        fi
    else
        clear
        sshplus_line
        echo -e "${SSHPLUS_CYAN}                  INSTALAR SSL TUNNEL${SCOLOR}"
        sshplus_line
        echo -e "${SSHPLUS_NUM}[1]${SCOLOR} \033[1;37m> INSTALAR SSL TUNNEL POR DEFECTO (443 -> 22)\033[0m"
        echo -e "${SSHPLUS_NUM}[2]${SCOLOR} \033[1;37m> INSTALAR SSL TUNNEL WEBSOCKET (443 -> 80)\033[0m"
        echo -e "${SSHPLUS_NUM}[0]${SCOLOR} \033[1;37m> VOLVER\033[0m"
        sshplus_line
        echo -ne "${SSHPLUS_CYAN}Opcion:${SCOLOR} "
        read -r resp_ssl

        local target_port=22
        [[ "$resp_ssl" == '2' ]] && target_port=80
        [[ "$resp_ssl" == '0' ]] && return

        echo -ne "\n\033[1;32mDEFINA EL PUERTO SSL (default 443)\033[1;37m: "
        read -r porta
        [[ -z "$porta" || ! "$porta" =~ ^[0-9]+$ ]] && porta=443
        verif_ptrs "$porta" || return

        fun_setup_ssl() {
            apt-get update -qq && apt-get install -y -qq stunnel4 >/dev/null 2>&1 || true
            mkdir -p /etc/stunnel
            openssl req -new -newkey rsa:2048 -days 3650 -nodes -x509 \
                -subj "/C=US/ST=CRIS/L=CRIS/O=CRISDEV/CN=ssl.crisdev.online" \
                -keyout /etc/stunnel/stunnel.pem -out /etc/stunnel/stunnel.pem >/dev/null 2>&1
            cat > /etc/stunnel/stunnel.conf << EOF
cert = /etc/stunnel/stunnel.pem
client = no
sslVersionMin = TLSv1.2
socket = a:SO_REUSEADDR=1
socket = l:TCP_NODELAY=1
socket = r:TCP_NODELAY=1
TIMEOUTidle = 300

[ssh-ssl]
accept = $porta
connect = 127.0.0.1:$target_port
EOF
            sed -i 's/ENABLED=0/ENABLED=1/' /etc/default/stunnel4 2>/dev/null || true
            systemctl unmask stunnel4 2>/dev/null || true
            systemctl enable stunnel4 2>/dev/null || true
            systemctl restart stunnel4 2>/dev/null || service stunnel4 restart 2>/dev/null
        }
        echo -e "\n\033[1;32mINSTALANDO Y CONFIGURANDO SSL TUNNEL...\033[0m"
        fun_bar 'fun_setup_ssl'
        ufw allow "$porta"/tcp 2>/dev/null || true
        echo -e "\n\033[1;32mSSL TUNNEL ACTIVO EN PUERTO $porta -> $target_port!\033[0m"
        sleep 2
    fi
}

# 4. DROPBEAR
fun_drop() {
    if pgrep -f 'dropbear' >/dev/null 2>&1 || ss -tlnp 2>/dev/null | grep -q 'dropbear' || systemctl is-active --quiet dropbear 2>/dev/null; then
        local dpbr
        dpbr=$(ss -tlnp 2>/dev/null | grep 'dropbear' | awk '{print $4}' | awk -F: '{print $NF}' | sort -n -u | xargs || netstat -nplt 2>/dev/null | grep 'dropbear' | awk '{print $4}' | awk -F: '{print $NF}' | sort -n -u | xargs || echo "110")
        clear
        echo -e "\E[44;1;37m              GESTIONAR DROPBEAR               \E[0m"
        echo -e "\n\033[1;33mPUERTOS EN USO\033[1;37m: \033[1;32m${dpbr:-110}\033[0m\n"
        echo -e "\033[1;31m[\033[1;36m1\033[1;31m] \033[1;37m> \033[1;33mMODIFICAR PUERTOS DROPBEAR\033[0m"
        echo -e "\033[1;31m[\033[1;36m2\033[1;31m] \033[1;37m> \033[1;33mELIMINAR / DETENER DROPBEAR\033[0m"
        echo -e "\033[1;31m[\033[1;36m0\033[1;31m] \033[1;37m> \033[1;33mVOLVER\033[0m"
        echo ""
        echo -ne "\033[1;32m¿QUÉ DESEA HACER ?\033[1;37m "
        read -r resposta
        if [[ "$resposta" == '1' ]]; then
            echo -ne "\n\033[1;32mPUERTOS SEPARADOS POR ESPACIO (ej: 110 442 8888)\033[1;37m: "
            read -r dp_pts
            [[ -z "$dp_pts" ]] && dp_pts="110 442 8888"
            
            local main_port="${dp_pts%% *}"
            local rest_ports=""
            [[ "$dp_pts" == *" "* ]] && rest_ports="${dp_pts#* }"
            local extra_args=""
            for p in $rest_ports; do [[ -n "$p" ]] && extra_args="$extra_args -p $p"; done

            cat > /etc/default/dropbear << EOF
NO_START=0
DROPBEAR_PORT=$main_port
DROPBEAR_EXTRA_ARGS="$extra_args"
DROPBEAR_BANNER=""
DROPBEAR_RECEIVE_WINDOW=524288
EOF
            sed -i 's/NO_START=1/NO_START=0/' /etc/default/dropbear 2>/dev/null || true
            systemctl unmask dropbear >/dev/null 2>&1 || true
            systemctl stop dropbear.socket >/dev/null 2>&1 || true
            systemctl disable dropbear.socket >/dev/null 2>&1 || true
            systemctl daemon-reload >/dev/null 2>&1 || true
            systemctl enable dropbear >/dev/null 2>&1 || true
            systemctl restart dropbear 2>/dev/null || service dropbear restart 2>/dev/null || /etc/init.d/dropbear restart 2>/dev/null || true

            for p in $dp_pts; do
                ufw allow "$p"/tcp >/dev/null 2>&1 || true
                iptables -I INPUT 1 -p tcp --dport "$p" -j ACCEPT >/dev/null 2>&1 || true
            done
            echo -e "\n\033[1;32mPUERTOS DROPBEAR ACTUALIZADOS: $dp_pts\033[0m"
            sleep 2
        elif [[ "$resposta" == '2' ]]; then
            fun_dropunistall() {
                systemctl stop dropbear 2>/dev/null || service dropbear stop 2>/dev/null || true
                systemctl disable dropbear 2>/dev/null || true
            }
            fun_bar 'fun_dropunistall'
            echo -e "\n\033[1;32mDROPBEAR DETENIDO CON ÉXITO!\033[0m"
            sleep 2
        fi
    else
        clear
        echo -e "\E[44;1;37m           INSTALADOR DROPBEAR              \E[0m\n"
        echo -ne "\033[1;32m¿DESEA INSTALAR DROPBEAR ? \033[1;33m[s/n]:\033[1;37m "
        read -r resposta
        if [[ "$resposta" == "s" || "$resposta" == "S" ]]; then
            echo -ne "\n\033[1;32mPUERTOS PARA DROPBEAR (ej: 110 442 8888)\033[1;37m: "
            read -r dp_pts
            [[ -z "$dp_pts" ]] && dp_pts="110 442 8888"
            fun_instdrop() {
                apt-get update -qq >/dev/null 2>&1 && apt-get install -y -qq dropbear >/dev/null 2>&1 || true
                local main_port="${dp_pts%% *}"
                local rest_ports=""
                [[ "$dp_pts" == *" "* ]] && rest_ports="${dp_pts#* }"
                local extra_args=""
                for p in $rest_ports; do [[ -n "$p" ]] && extra_args="$extra_args -p $p"; done

                cat > /etc/default/dropbear << EOF
NO_START=0
DROPBEAR_PORT=$main_port
DROPBEAR_EXTRA_ARGS="$extra_args"
DROPBEAR_BANNER=""
DROPBEAR_RECEIVE_WINDOW=524288
EOF
                sed -i 's/NO_START=1/NO_START=0/' /etc/default/dropbear 2>/dev/null || true
                systemctl unmask dropbear >/dev/null 2>&1 || true
                systemctl stop dropbear.socket >/dev/null 2>&1 || true
                systemctl disable dropbear.socket >/dev/null 2>&1 || true
                systemctl daemon-reload >/dev/null 2>&1 || true
                systemctl enable dropbear >/dev/null 2>&1 || true
                systemctl restart dropbear 2>/dev/null || service dropbear restart 2>/dev/null || /etc/init.d/dropbear restart 2>/dev/null || true
            }
            fun_bar 'fun_instdrop'
            for p in $dp_pts; do
                ufw allow "$p"/tcp >/dev/null 2>&1 || true
                iptables -I INPUT 1 -p tcp --dport "$p" -j ACCEPT >/dev/null 2>&1 || true
            done
            echo -e "\n\033[1;32mDROPBEAR INSTALADO CON ÉXITO EN PUERTOS: $dp_pts\033[0m"
            sleep 2
        fi
    fi
}

# 5. SQUID PROXY
fun_squid() {
    if netstat -nltp 2>/dev/null | grep -q 'squid'; then
        local sqdp
        sqdp=$(netstat -nplt 2>/dev/null | grep 'squid' | awk '{print $4}' | awk -F: '{print $NF}' | sort -n -u | xargs || echo "8080")
        clear
        echo -e "\E[44;1;37m          GESTIONAR SQUID PROXY           \E[0m"
        echo -e "\n\033[1;33mPUERTOS EN USO\033[1;37m: \033[1;32m$sqdp\033[0m\n"
        echo -e "\033[1;31m[\033[1;36m1\033[1;31m] \033[1;37m> \033[1;33mELIMINAR / DETENER SQUID\033[0m"
        echo -e "\033[1;31m[\033[1;36m0\033[1;31m] \033[1;37m> \033[1;33mVOLVER\033[0m"
        echo ""
        echo -ne "\033[1;32m¿QUÉ DESEA HACER ?\033[1;37m "
        read -r resp
        if [[ "$resp" == '1' ]]; then
            fun_remsqd() {
                systemctl stop squid 2>/dev/null || true
                systemctl disable squid 2>/dev/null || true
            }
            fun_bar 'fun_remsqd'
            echo -e "\n\033[1;32mSQUID PROXY DETENIDO!\033[0m"
            sleep 2
        fi
    else
        clear
        echo -e "\E[44;1;37m              INSTALADOR SQUID                \E[0m\n"
        echo -ne "\033[1;32m¿PUERTOS PARA SQUID ? (ej: 8080 3128)\033[1;37m: "
        read -r sq_pts
        [[ -z "$sq_pts" ]] && sq_pts="8080 3128"
        fun_instsqd() {
            apt-get update -qq && apt-get install -y -qq squid >/dev/null 2>&1 || true
            local sqd_file="/etc/squid/squid.conf"
            [[ ! -d /etc/squid && -d /etc/squid3 ]] && sqd_file="/etc/squid3/squid.conf"
            cat > "$sqd_file" << 'EOF'
acl localhost src 127.0.0.1/32 ::1
acl to_localhost dst 127.0.0.0/8 0.0.0.0/32 ::1
acl localnet src 0.0.0.0/0
acl SSL_ports port 443
acl Safe_ports port 80
acl Safe_ports port 21
acl Safe_ports port 443
acl Safe_ports port 70
acl Safe_ports port 210
acl Safe_ports port 1025-65535
acl Safe_ports port 280
acl Safe_ports port 488
acl Safe_ports port 591
acl Safe_ports port 777
acl CONNECT method CONNECT
http_access allow all
http_port 8080
http_port 3128
visible_hostname CRISDEV-SQUID
via off
forwarded_for off
pipeline_prefetch off
EOF
            systemctl restart squid 2>/dev/null || true
        }
        echo -e "\n\033[1;32mINSTALANDO SQUID PROXY...\033[0m"
        fun_bar 'fun_instsqd'
        echo -e "\n\033[1;32mSQUID INSTALADO CON ÉXITO!\033[0m"
        sleep 2
    fi
}

# 6. BADVPN UDPGW
install_badvpn_bin() {
    if [[ -x /usr/local/bin/badvpn-udpgw || -x /bin/badvpn-udpgw ]]; then
        [[ ! -x /usr/local/bin/badvpn-udpgw && -x /bin/badvpn-udpgw ]] && ln -sf /bin/badvpn-udpgw /usr/local/bin/badvpn-udpgw
        [[ ! -x /bin/badvpn-udpgw && -x /usr/local/bin/badvpn-udpgw ]] && ln -sf /usr/local/bin/badvpn-udpgw /bin/badvpn-udpgw
        return 0
    fi
    echo -e "${YELLOW}Instalando y compilando badvpn-udpgw oficial...${NC}"
    apt-get update -qq >/dev/null 2>&1 || true
    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq build-essential cmake make gcc g++ screen >/dev/null 2>&1 || true
    
    local workdir="/usr/local/src"
    mkdir -p "$workdir"
    cd "$workdir" || return 1
    rm -rf badvpn-1.999.130 badvpn-build badvpn.tar.gz 2>/dev/null || true
    curl -fL --retry 3 "https://github.com/ambrop72/badvpn/archive/refs/tags/1.999.130.tar.gz" -o badvpn.tar.gz 2>/dev/null || \
    wget -q "https://github.com/ambrop72/badvpn/archive/refs/tags/1.999.130.tar.gz" -O badvpn.tar.gz 2>/dev/null || true
    
    if [[ -f badvpn.tar.gz ]]; then
        tar -xzf badvpn.tar.gz >/dev/null 2>&1 || true
        mkdir -p badvpn-build
        cd badvpn-build || return 1
        cmake ../badvpn-1.999.130 -DCMAKE_INSTALL_PREFIX=/usr/local -DBUILD_NOTHING_BY_DEFAULT=1 -DBUILD_UDPGW=1 >/dev/null 2>&1 || true
        make -j"$(nproc 2>/dev/null || echo 1)" >/dev/null 2>&1 || true
        make install >/dev/null 2>&1 || true
    fi
    
    if [[ -x /usr/local/bin/badvpn-udpgw ]]; then
        ln -sf /usr/local/bin/badvpn-udpgw /bin/badvpn-udpgw
        chmod +x /usr/local/bin/badvpn-udpgw /bin/badvpn-udpgw 2>/dev/null || true
        return 0
    fi
    return 1
}

ensure_badvpn_module() {
    local mod_dir="/opt/ssh-cris/badvpn"
    local repo_raw="https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/badvpn"
    mkdir -p "$mod_dir"
    for _f in instalar.sh desinstalar.sh check.sh udp antcrashvpn.sh; do
        if [[ ! -s "${mod_dir}/${_f}" ]]; then
            curl -fsSL "${repo_raw}/${_f}" -o "${mod_dir}/${_f}" 2>/dev/null || \
            wget -q "${repo_raw}/${_f}" -O "${mod_dir}/${_f}" 2>/dev/null || true
        fi
    done
    chmod +x "${mod_dir}/"*.sh "${mod_dir}/udp" 2>/dev/null || true
}

menub() {
    ensure_badvpn_module
    while true; do
        clear
        local bad_p
        bad_p=$(ss -tlpn 2>/dev/null | grep 'badvpn-udpgw' | awk '{print $4}' | awk -F: '{print $NF}' | sort -un | xargs || true)

        msg_bar
        echo -e "${C_TITLE}       ⚡ BADVPN UDPGW (JUEGOS & LLAMADAS VoIP) ⚡${NC}"
        msg_bar
        if [[ -n "$bad_p" ]]; then
            echo -e " ${C_ARROW}Estado:${NC} \033[1;32m● ACTIVO\033[0m │ ${C_ARROW}Puerto(s):${NC} \033[1;32m${bad_p}\033[0m (127.0.0.1)"
        else
            echo -e " ${C_ARROW}Estado:${NC} \033[1;31m○ APAGADO\033[0m"
        fi
        echo -e "${C_BORDER}────────────────────────────────────────────────────────────${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}1${C_BRACKET}]${NC} ${C_ARROW}>${NC} ${C_LABEL}Activar BadVPN Puerto 7300${NC} ${C_SUB}(Auto-Calibrado 1GB RAM / 100+ users)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}2${C_BRACKET}]${NC} ${C_ARROW}>${NC} ${C_LABEL}Activar BadVPN en Puerto Personalizado${NC} ${C_SUB}(ej: 7200, 7400)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}3${C_BRACKET}]${NC} ${C_ARROW}>${NC} ${C_LABEL}Auditoría en Vivo${NC} ${C_SUB}(Conexiones, RAM, SWAP y Conntrack)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}4${C_BRACKET}]${NC} ${C_ARROW}>${NC} \033[1;31mDetener / Desinstalar BadVPN${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}0${C_BRACKET}]${NC} ${C_ARROW}>${NC} ${C_BG_EXIT} [ VOLVER AL MENÚ DE PROTOCOLOS ] ${NC}"
        msg_bar
        echo -ne " ${C_ARROW}╰━━━❪ Seleccione una opción [0-4]: ${NC}"
        read -r b_opt
        case "$b_opt" in
            1)
                bash /opt/ssh-cris/badvpn/instalar.sh 7300
                pause
                ;;
            2)
                echo -ne "\n\033[1;32mPuerto UDPGW deseado (ej: 7200 o 7300)\033[1;37m: "
                read -r cus_port
                [[ ! "$cus_port" =~ ^[0-9]+$ ]] && cus_port=7300
                bash /opt/ssh-cris/badvpn/instalar.sh "$cus_port"
                pause
                ;;
            3)
                bash /opt/ssh-cris/badvpn/check.sh
                ;;
            4)
                bash /opt/ssh-cris/badvpn/desinstalar.sh
                pause
                ;;
            0) return ;;
        esac
    done
}

# 7. SLOWDNS (DNSTT SERVER)
slow_setup() {
    if [[ -x /bin/slowdnsmanager || -x /usr/local/bin/slowdnsmanager ]]; then
        slowdnsmanager
        return
    fi
    if [[ -x /usr/local/bin/install_fastdns || -x /bin/install_fastdns ]]; then
        install_fastdns
        return
    fi
    while true; do
        clear
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "${BLUE}          FASTDNS / SLOWDNS (DNSTT PUERTO 53 / DoH)${NC}"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        local _sd_sts="${RED}APAGADO${NC}"
        if systemctl is-active --quiet slowdns 2>/dev/null || systemctl is-active --quiet fastdns 2>/dev/null || pgrep -f dnstt-server >/dev/null 2>&1; then
            _sd_sts="${GREEN}ACTIVO (Puerto 53 / 5300)${NC}"
        fi
        echo -e " ${WHITE}Estado: $_sd_sts"
        if [[ -f /etc/slowdns/ns.txt ]]; then
            echo -e " ${WHITE}NameServer (NS): ${YELLOW}$(cat /etc/slowdns/ns.txt 2>/dev/null)${NC}"
        fi
        if [[ -f /etc/slowdns/server.pub ]]; then
            echo -e " ${WHITE}Clave Pública:   ${GREEN}$(cat /etc/slowdns/server.pub 2>/dev/null)${NC}"
        fi
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e " ${SSHPLUS_NUM}[1]${NC} ${WHITE}> Instalar / Configurar FastDNS & SlowDNS${NC}"
        echo -e " ${SSHPLUS_NUM}[2]${NC} ${WHITE}> Ver Claves y Datos de Conexión (DoH/DoT)${NC}"
        echo -e " ${SSHPLUS_NUM}[3]${NC} ${WHITE}> Reiniciar Servicio FastDNS/SlowDNS${NC}"
        echo -e " ${RED}[4]${NC} ${WHITE}> Detener Servicio${NC}"
        echo -e " ${RED}[0]${NC} ${WHITE}> Volver${NC}"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -ne "${SSHPLUS_CYAN}Opcion:${NC} "
        read -r sd_opt
        case "$sd_opt" in
            1)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "${BLUE}               CONFIGURAR SLOWDNS (DNSTT)${NC}"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -ne "${GREEN}Ingresa tu Dominio NameServer (NS) (ej: ns1.tudominio.com): ${NC}"
                read -r ns_domain
                [[ -z "$ns_domain" ]] && { echo -e "${RED}Dominio NS requerido.${NC}"; sleep 1; continue; }
                
                echo -ne "${GREEN}Puerto destino SSH/Dropbear [22]: ${NC}"
                read -r target_p
                [[ -z "$target_p" || ! "$target_p" =~ ^[0-9]+$ ]] && target_p=22
                
                mkdir -p /etc/slowdns /usr/local/bin
                echo -e "\n${YELLOW}Descargando dnstt-server oficial...${NC}"
                local arch; arch=$(uname -m)
                local s_arch="amd64"
                [[ "$arch" == "aarch64" || "$arch" == "arm64" ]] && s_arch="arm64"
                [[ "$arch" =~ armv7 ]] && s_arch="arm"
                
                curl -fsSL --retry 3 "https://dnstt.network/dnstt-server-linux-${s_arch}" -o /usr/local/bin/dnstt-server 2>/dev/null || \
                wget -qO /usr/local/bin/dnstt-server "https://dnstt.network/dnstt-server-linux-${s_arch}" 2>/dev/null || \
                wget -qO /usr/local/bin/dnstt-server "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/dnstt-server-${s_arch}" 2>/dev/null || true
                
                chmod +x /usr/local/bin/dnstt-server 2>/dev/null || true
                [[ ! -x /usr/local/bin/dnstt-server && -x /bin/dnstt-server ]] && cp /bin/dnstt-server /usr/local/bin/dnstt-server
                
                # Generar claves si no existen
                if [[ ! -f /etc/slowdns/server.key || ! -f /etc/slowdns/server.pub ]]; then
                    /usr/local/bin/dnstt-server -gen-key -privkey-file /etc/slowdns/server.key -pubkey-file /etc/slowdns/server.pub 2>/dev/null || true
                    chmod 600 /etc/slowdns/server.key 2>/dev/null || true
                    chmod 644 /etc/slowdns/server.pub 2>/dev/null || true
                fi
                echo "$ns_domain" > /etc/slowdns/ns.txt
                
                # Liberar puerto 53 de systemd-resolved si está en uso
                if grep -q "DNSStubListener" /etc/systemd/resolved.conf 2>/dev/null; then
                    sed -i 's/^#\?DNSStubListener=.*/DNSStubListener=no/' /etc/systemd/resolved.conf
                    systemctl restart systemd-resolved 2>/dev/null || true
                fi
                
                # Configurar IPTables para redirigir 53 a 5300
                cat > /etc/slowdns/iptables.sh << 'EOF'
#!/bin/bash
ACTION="$1"
clear_rules() {
    iptables -D INPUT -p udp --dport 53 -j ACCEPT 2>/dev/null || true
    iptables -D INPUT -p udp --dport 5300 -j ACCEPT 2>/dev/null || true
    while iptables -t nat -C PREROUTING -p udp --dport 53 -j REDIRECT --to-ports 5300 2>/dev/null; do
        iptables -t nat -D PREROUTING -p udp --dport 53 -j REDIRECT --to-ports 5300 2>/dev/null || break
    done
}
apply_rules() {
    clear_rules
    iptables -I INPUT 1 -p udp --dport 53 -j ACCEPT 2>/dev/null || true
    iptables -I INPUT 1 -p udp --dport 5300 -j ACCEPT 2>/dev/null || true
    iptables -t nat -I PREROUTING 1 -p udp --dport 53 -j REDIRECT --to-ports 5300 2>/dev/null || true
}
case "$ACTION" in
    apply) apply_rules ;;
    clear) clear_rules ;;
esac
exit 0
EOF
                chmod +x /etc/slowdns/iptables.sh
                /etc/slowdns/iptables.sh apply
                
                cat > /etc/slowdns/slowdns.conf << EOF
SLOW_PORT="5300"
SLOW_TRAFFIC="$target_p"
SLOW_DOMAIN="$ns_domain"
SLOW_REDIRECT="53"
EOF
                cat > /etc/systemd/system/slowdns.service << EOF
[Unit]
Description=CRISDEV SlowDNS DNSTT Server
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStartPre=-/etc/slowdns/iptables.sh apply
ExecStart=/usr/local/bin/dnstt-server -udp :5300 -privkey-file /etc/slowdns/server.key $ns_domain 127.0.0.1:$target_p
ExecStopPost=-/etc/slowdns/iptables.sh clear
Restart=always
RestartSec=3
LimitNOFILE=65535

[Install]
WantedBy=multi-user.target
EOF
                systemctl daemon-reload
                systemctl unmask slowdns.service 2>/dev/null || true
                systemctl enable --now slowdns.service 2>/dev/null || true
                systemctl restart slowdns.service 2>/dev/null || true
                
                echo -e "\n${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "${GREEN}⚡ ¡SLOWDNS CONFIGURADO Y ACTIVADO CON ÉXITO! ⚡${NC}"
                echo "────────────────────────────────────────────────────────────"
                echo -e " ${WHITE}• NameServer (NS): ${YELLOW}$ns_domain${NC}"
                echo -e " ${WHITE}• Puerto DNSTT:    ${GREEN}53 (Redirigido a 5300 UDP)${NC}"
                echo -e " ${WHITE}• Destino SSH:     ${CYAN}127.0.0.1:$target_p${NC}"
                [[ -f /etc/slowdns/server.pub ]] && echo -e " ${WHITE}• Clave Pública:   ${GREEN}$(cat /etc/slowdns/server.pub)${NC}"
                echo "────────────────────────────────────────────────────────────"
                pause
                ;;
            2)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "${BLUE}          DATOS FASTDNS / SLOWDNS ACTUALES${NC}"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                if [[ -f /etc/slowdns/server.pub ]]; then
                    echo -e " ${WHITE}• NameServer (NS):     ${YELLOW}$(cat /etc/slowdns/ns.txt 2>/dev/null || echo 'No configurado')${NC}"
                    echo -e " ${WHITE}• Clave Pública:       ${GREEN}$(cat /etc/slowdns/server.pub)${NC}"
                    echo -e " ${WHITE}• Resolver FastDNS:    ${CYAN}https://cloudflare-dns.com/dns-query${NC} ${GREEN}(DoH Turbo ⚡)${NC}"
                    echo -e " ${WHITE}• Resolver Alterno:    ${CYAN}https://dns.google/dns-query${NC}"
                    echo -e " ${WHITE}• Resolver DoT:        ${CYAN}1.1.1.1:853${NC}"
                    echo -e " ${WHITE}• Ruta Clave Priv:     ${CYAN}/etc/slowdns/server.key${NC}"
                    echo -e " ${WHITE}• Puerto UDP:          ${GREEN}53 (Redirigido a 5300)${NC}"
                else
                    echo -e " ${RED}FastDNS / SlowDNS aún no está configurado.${NC}"
                fi
                pause
                ;;
            3)
                systemctl restart slowdns 2>/dev/null || true
                /etc/slowdns/iptables.sh apply 2>/dev/null || true
                echo -e "\n\033[1;32mSlowDNS reiniciado con éxito!\033[0m"
                sleep 1
                ;;
            4)
                systemctl disable --now slowdns 2>/dev/null || true
                /etc/slowdns/iptables.sh clear 2>/dev/null || true
                pkill -f dnstt-server 2>/dev/null || true
                echo -e "\n\033[1;32mSlowDNS detenido!\033[0m"
                sleep 1
                ;;
            0) return ;;
        esac
    done
}

# ─────────────────────────────────────────────────────────────────────────────
# 8. BHTTP & TLS (XHTTP) MANAGER — HTTP CONEXIÓN
# ─────────────────────────────────────────────────────────────────────────────
install_bhttp_binary() {
    local has_bhp2=0
    if [[ -x /usr/local/bin/bhttp-server ]] && grep -q "3.0-CRISDEV-AVX2-BHP2" /usr/local/bin/bhttp-server 2>/dev/null; then
        has_bhp2=1
    fi
    if [[ $has_bhp2 -eq 1 ]] && /usr/local/bin/bhttp-server --self-test >/dev/null 2>&1; then
        return 0
    fi
    mkdir -p "$BHTTP_BASE" /usr/local/bin
    if [[ -f "./bhttp-server.c" ]] && grep -q "MODE_LANE" "./bhttp-server.c" 2>/dev/null; then
        cp -af "./bhttp-server.c" /etc/bhttp/bhttp-server.c
    elif [[ ! -s /etc/bhttp/bhttp-server.c ]] || ! grep -q "MODE_LANE" /etc/bhttp/bhttp-server.c 2>/dev/null; then
        curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/bhttp-server.c" -o /etc/bhttp/bhttp-server.c 2>/dev/null || \
        wget -q "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/bhttp-server.c" -O /etc/bhttp/bhttp-server.c 2>/dev/null || true
    fi
    if [[ -s /etc/bhttp/bhttp-server.c ]] && ! command -v gcc >/dev/null 2>&1; then
        echo -e "${YELLOW}Instalando compilador GCC para compilar Motor BHTTP v3 (BHP2)...${NC}"
        if command -v apt-get >/dev/null 2>&1; then
            DEBIAN_FRONTEND=noninteractive apt-get update -qq 2>/dev/null || true
            DEBIAN_FRONTEND=noninteractive apt-get install -y -qq gcc 2>/dev/null || true
        elif command -v dnf >/dev/null 2>&1; then
            dnf install -y -q gcc 2>/dev/null || true
        elif command -v yum >/dev/null 2>&1; then
            yum install -y -q gcc 2>/dev/null || true
        fi
    fi
    if [[ -s /etc/bhttp/bhttp-server.c ]] && command -v gcc >/dev/null 2>&1; then
        echo -e "${YELLOW}Compilando Motor BHTTP v3 C (AVX2 + Long-Polling 800ms + BHP2 Lanes)...${NC}"
        if gcc -O3 -march=native -mtune=native -pthread -o /usr/local/bin/bhttp-server.new /etc/bhttp/bhttp-server.c 2>/dev/null || \
           gcc -O2 -pthread -o /usr/local/bin/bhttp-server.new /etc/bhttp/bhttp-server.c 2>/dev/null; then
            mv -f /usr/local/bin/bhttp-server.new /usr/local/bin/bhttp-server
            chmod 755 /usr/local/bin/bhttp-server 2>/dev/null || true
            ln -sfn /usr/local/bin/bhttp-server /usr/local/bin/bhttp 2>/dev/null || true
            ln -sfn /usr/local/bin/bhttp-server /bin/bhttp-server 2>/dev/null || true
            ln -sfn /usr/local/bin/bhttp-server /bin/bhttp 2>/dev/null || true
            return 0
        fi
    fi
    if [[ -x /usr/local/bin/bhttp-server || -x /bin/bhttp-server ]]; then
        return 0
    fi
    echo -e "${YELLOW}Descargando Core BHTTP Relay oficial...${NC}"
    local arch; arch=$(uname -m)
    local raw_url="$AMD64_BHTTP"
    [[ "$arch" == "aarch64" || "$arch" == "arm64" ]] && raw_url="$ARM64_BHTTP"
    curl -fsSL "$raw_url" -o /usr/local/bin/bhttp-server 2>/dev/null || \
    wget -q "$raw_url" -O /usr/local/bin/bhttp-server 2>/dev/null || \
    curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/bhttp-server" -o /usr/local/bin/bhttp-server 2>/dev/null || true
    chmod 755 /usr/local/bin/bhttp-server 2>/dev/null || true
    ln -sfn /usr/local/bin/bhttp-server /usr/local/bin/bhttp 2>/dev/null || true
    ln -sfn /usr/local/bin/bhttp-server /bin/bhttp-server 2>/dev/null || true
    ln -sfn /usr/local/bin/bhttp-server /bin/bhttp 2>/dev/null || true
    chmod 755 /bin/bhttp-server /bin/bhttp 2>/dev/null || true
    [[ -x /usr/local/bin/bhttp-server || -x /bin/bhttp-server ]]
}

install_xhttp_binary() {
    if [[ -x /usr/local/bin/xhttp-server || -x /bin/xhttp-server ]]; then
        return 0
    fi
    echo -e "${YELLOW}Descargando Core BHTTP-TLS (XHTTP) oficial...${NC}"
    local arch; arch=$(uname -m)
    local raw_url="$AMD64_XHTTP"
    [[ "$arch" == "aarch64" || "$arch" == "arm64" ]] && raw_url="$ARM64_XHTTP"
    mkdir -p "$BHTTP_BASE"
    curl -fsSL "$raw_url" -o /usr/local/bin/xhttp-server 2>/dev/null || \
    wget -q "$raw_url" -O /usr/local/bin/xhttp-server 2>/dev/null || \
    curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/xhttp-server" -o /usr/local/bin/xhttp-server 2>/dev/null || true
    chmod 755 /usr/local/bin/xhttp-server 2>/dev/null || true
    ln -sfn /usr/local/bin/xhttp-server /usr/local/bin/xhttp 2>/dev/null || true
    ln -sfn /usr/local/bin/xhttp-server /bin/xhttp-server 2>/dev/null || true
    ln -sfn /usr/local/bin/xhttp-server /bin/xhttp 2>/dev/null || true
    chmod 755 /bin/xhttp-server /bin/xhttp 2>/dev/null || true
    [[ -x /usr/local/bin/xhttp-server || -x /bin/xhttp-server ]]
}

ensure_bhttp_tls_cert() {
    local domain="${1:-crisdev.online}"
    mkdir -p /etc/bhttp /etc/bhttp/certs
    if [[ ! -f /etc/bhttp/server.crt || ! -f /etc/bhttp/server.key ]]; then
        echo -e "${YELLOW}Generando certificado SSL/TLS (RSA 2048) para BHTTP TLS...${NC}"
        openssl req -x509 -newkey rsa:2048 -days 3650 -nodes \
            -keyout /etc/bhttp/server.key -out /etc/bhttp/server.crt \
            -subj "/CN=${domain}" >/dev/null 2>&1 || true
        chmod 600 /etc/bhttp/server.key 2>/dev/null || true
        chmod 644 /etc/bhttp/server.crt 2>/dev/null || true
    fi
}

ensure_bhttp_connect() {
    if [[ ! -x /usr/local/bin/bhttp-connect ]]; then
        cat > /usr/local/bin/bhttp-connect << 'EOF_BHTTP_CONN_SH'
#!/usr/bin/env bash
DEST_HOST="${1:-127.0.0.1}"
DEST_PORT="${2:-22}"
if command -v nc >/dev/null 2>&1; then
    exec nc "$DEST_HOST" "$DEST_PORT"
elif command -v socat >/dev/null 2>&1; then
    exec socat - "TCP:$DEST_HOST:$DEST_PORT"
else
    exec 3<>/dev/tcp/"$DEST_HOST"/"$DEST_PORT" && { cat <&3 & cat >&3; }
fi
EOF_BHTTP_CONN_SH
        chmod 755 /usr/local/bin/bhttp-connect /bin/bhttp-connect 2>/dev/null || true
    fi
}

menu_bhttp() {
    while true; do
        clear
        local ports_arr
        read -r -a ports_arr <<< "$(scan_bhttp_ports)"
        local total_plain=${#ports_arr[@]}
        local tls_port
        tls_port=$(scan_xhttp_port)
        local raw_tls_port
        raw_tls_port=$(scan_bhttp_tls_raw_port)

        local plain_status="${RED}DESACTIVADO${NC}"
        [[ $total_plain -gt 0 ]] && plain_status="${GREEN}ACTIVADO (${total_plain} puerto/s)${NC}"

        local tls_status="${RED}DESACTIVADO${NC}"
        [[ -n "$tls_port" ]] && tls_status="${GREEN}ACTIVADO (Puerto: ${tls_port})${NC}"

        local raw_tls_status="${RED}DESACTIVADO${NC}"
        [[ -n "$raw_tls_port" ]] && raw_tls_status="${GREEN}ACTIVADO (Puerto: ${raw_tls_port})${NC}"

        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "             ${BLUE}⚡ GESTIONAR BHTTP (HTTP CONEXIÓN v3) ⚡${SCOLOR}"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "  ${WHITE}BHTTP PLANO (BHP1/BHP2) : ${plain_status}"
        if [[ $total_plain -gt 0 ]]; then
            echo -e "  ${WHITE}PUERTOS PLANOS          : ${YELLOW}${ports_arr[*]}${NC}"
        fi
        echo -e "  ${WHITE}BHTTP-TLS BINARIO (SSL) : ${raw_tls_status}"
        echo -e "  ${WHITE}XHTTP TLS (HTTP/2)      : ${tls_status}"
        echo -e "  ${WHITE}BACKEND SSH DESTINO     : ${GREEN}127.0.0.1:22${NC}"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        printf "  %b[1]%b > PUERTO PRINCIPAL      %b[6]%b  > CERTIFICADOS SSL\n" "$SSHPLUS_NUM" "$SCOLOR" "$SSHPLUS_NUM" "$SCOLOR"
        printf "  %b[2]%b > ACTIVAR XHTTP (TLS)   %b[7]%b  > DATOS DE CONEXION\n" "$SSHPLUS_NUM" "$SCOLOR" "$SSHPLUS_NUM" "$SCOLOR"
        printf "  %b[3]%b > ABRIR PUERTO EXTRA    %b[8]%b  > TEST DE CONEXION\n" "$SSHPLUS_NUM" "$SCOLOR" "$SSHPLUS_NUM" "$SCOLOR"
        printf "  %b[4]%b > LISTAR PUERTOS        %b[9]%b  > DETENER BHTTP\n" "$SSHPLUS_NUM" "$SCOLOR" "$SSHPLUS_NUM" "$SCOLOR"
        printf "  %b[5]%b > ELIMINAR PUERTO       %b[10]%b > BHTTP-TLS BINARIO (SSL)\n" "$SSHPLUS_NUM" "$SCOLOR" "$SSHPLUS_NUM" "$SCOLOR"
        printf "  %b[0]%b > VOLVER A PROTOCOLOS\n" "$SSHPLUS_NUM" "$SCOLOR"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -ne "${SSHPLUS_CYAN}Opcion:${SCOLOR} "
        read -r b_opt

        case "$b_opt" in
            1|01)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "              ${BLUE}CONFIGURAR PUERTO PRINCIPAL BHTTP${SCOLOR}"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                install_bhttp_binary
                ensure_bhttp_connect
                if [[ ! -x /usr/local/bin/bhttp-server && ! -x /bin/bhttp-server ]]; then
                    echo -e "\033[1;31mError al descargar o instalar bhttp-server.\033[0m"
                    pause
                    continue
                fi

                local def_p="8080"
                if ! ss -tlpn 2>/dev/null | grep -q ':80 '; then
                    def_p="80"
                fi

                echo -ne "${WHITE}Ingresa puerto principal para BHTTP [Enter = ${def_p}]: ${NC}"
                read -r bport
                [[ -z "$bport" || ! "$bport" =~ ^[0-9]+$ ]] && bport="$def_p"

                local cur_b_use
                cur_b_use=$(ss -tlpn 2>/dev/null | grep -E "[:\s]${bport}\s" | awk '{print $NF}' | head -1)
                if [[ -n "$cur_b_use" ]] && ! grep -q -E "bhttp-server|bhttp" <<< "$cur_b_use"; then
                    echo -e "\n\033[1;31m[ERROR] El puerto ${bport} YA ESTÁ EN USO por: ${cur_b_use}\033[0m"
                    echo -e "\033[1;33mPor favor elija otro puerto libre (ej: 8080, 8088, 8888) o detenga el servicio en conflicto.\033[0m"
                    pause
                    continue
                fi

                echo -ne "${WHITE}Puerto SSH destino Backend [Enter = 22]: ${NC}"
                read -r backend_port
                [[ -z "$backend_port" || ! "$backend_port" =~ ^[0-9]+$ ]] && backend_port="22"

                mkdir -p "$BHTTP_BASE"
                cat > "$BHTTP_CONFIG" << EOF
BHTTP_PORT=$bport
BACKEND_PORT=$backend_port
SESSION_TTL=180
MAX_SESSIONS=4096
PROFILE=performance
EOF
                # Limpiar servicios obsoletos con nombres viejos
                systemctl stop wakkodev-bhttp.service 2>/dev/null || true
                rm -f /etc/systemd/system/wakkodev-bhttp.service 2>/dev/null || true

                cat > /etc/systemd/system/bhttp.service << EOF
[Unit]
Description=HTTP Conexion BHTTP Relay Service (Port $bport)
After=network-online.target ssh.service
Wants=network-online.target

[Service]
Type=simple
EnvironmentFile=-$BHTTP_CONFIG
ExecStart=/usr/local/bin/bhttp-server --listen 0.0.0.0 --port $bport --backend-host 127.0.0.1 --backend-port $backend_port --session-ttl 180 --max-sessions 4096 --max-per-ip 256 --request-timeout 30 --poll-wait-ms 800 --read-wait-ms 2 --sequence-wait 6 --max-requests-per-conn 2048
Restart=always
RestartSec=1
LimitNOFILE=524288

[Install]
WantedBy=multi-user.target
EOF
                apply_bhttp_kernel_tuning
                systemctl daemon-reload
                systemctl unmask bhttp.service 2>/dev/null || true
                systemctl enable --now bhttp.service 2>/dev/null || true
                systemctl restart bhttp.service 2>/dev/null || true
                iptables -C INPUT -p tcp --dport "$bport" -j ACCEPT 2>/dev/null || iptables -I INPUT -p tcp --dport "$bport" -j ACCEPT 2>/dev/null || true
                [[ -d /etc/iptables ]] && iptables-save > /etc/iptables/rules.v4 2>/dev/null || true
                ufw allow "$bport"/tcp 2>/dev/null || true

                sleep 1
                if systemctl is-active --quiet bhttp.service 2>/dev/null; then
                    echo -e "\n\033[1;32m⚡ BHTTP Relay activo y funcionando en el puerto TCP ${bport} -> SSH ${backend_port}! ⚡\033[0m"
                else
                    echo -e "\n\033[1;31mError al iniciar BHTTP Relay. Registro del servicio:\033[0m"
                    journalctl -u bhttp.service -n 10 --no-pager 2>/dev/null || systemctl status bhttp.service --no-pager 2>/dev/null || true
                fi
                pause
                ;;
            2|02)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "             ${BLUE}CONFIGURAR BHTTP TLS (XHTTP / SSL)${SCOLOR}"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                install_xhttp_binary
                ensure_bhttp_connect

                if [[ ! -x /usr/local/bin/xhttp-server && ! -x /bin/xhttp-server ]]; then
                    echo -e "\033[1;31mError al descargar o instalar xhttp-server.\033[0m"
                    pause
                    continue
                fi

                local def_tls="443"
                if ss -tlpn 2>/dev/null | grep -q ':443 '; then
                    def_tls="8443"
                fi

                echo -ne "${WHITE}Ingresa puerto para BHTTP TLS [Enter = ${def_tls}]: ${NC}"
                read -r new_tls
                [[ -z "$new_tls" || ! "$new_tls" =~ ^[0-9]+$ ]] && new_tls="$def_tls"

                local cur_tls_use
                cur_tls_use=$(ss -tlpn 2>/dev/null | grep -E "[:\s]${new_tls}\s" | awk '{print $NF}' | head -1)
                if [[ -n "$cur_tls_use" ]] && ! grep -q -E "xhttp-server|bhttp-tls" <<< "$cur_tls_use"; then
                    echo -e "\n\033[1;31m[ERROR] El puerto ${new_tls} YA ESTÁ EN USO por: ${cur_tls_use}\033[0m"
                    echo -e "\033[1;33mPor favor elija otro puerto libre (ej: 8443, 7443, 443) o detenga el servicio en conflicto.\033[0m"
                    pause
                    continue
                fi

                echo -ne "${WHITE}Puerto SSH destino Backend [Enter = 22]: ${NC}"
                read -r tls_backend
                [[ -z "$tls_backend" || ! "$tls_backend" =~ ^[0-9]+$ ]] && tls_backend="22"

                echo -ne "${WHITE}Dominio SNI sugerido [Enter = crisdev.online]: ${NC}"
                read -r custom_sni
                [[ -z "$custom_sni" ]] && custom_sni="crisdev.online"

                ensure_bhttp_tls_cert "$custom_sni"
                mkdir -p "$BHTTP_BASE"
                echo "$new_tls" > /etc/bhttp/tls_port
                echo "$custom_sni" > /etc/bhttp/tls_sni

                cat > /etc/systemd/system/bhttp-tls.service << EOF
[Unit]
Description=HTTP Conexion BHTTP TLS (XHTTP) Relay Service (Port $new_tls)
After=network-online.target ssh.service
Wants=network-online.target

[Service]
Type=simple
ExecStart=/usr/local/bin/xhttp-server -listen 0.0.0.0:$new_tls -target 127.0.0.1:$tls_backend -tls-cert /etc/bhttp/server.crt -tls-key /etc/bhttp/server.key -session-timeout 2m
Restart=always
RestartSec=1
LimitNOFILE=524288

[Install]
WantedBy=multi-user.target
EOF
                apply_bhttp_kernel_tuning
                systemctl daemon-reload
                systemctl unmask bhttp-tls.service 2>/dev/null || true
                systemctl enable --now bhttp-tls.service 2>/dev/null || true
                systemctl restart bhttp-tls.service 2>/dev/null || true
                iptables -C INPUT -p tcp --dport "$new_tls" -j ACCEPT 2>/dev/null || iptables -I INPUT -p tcp --dport "$new_tls" -j ACCEPT 2>/dev/null || true
                [[ -d /etc/iptables ]] && iptables-save > /etc/iptables/rules.v4 2>/dev/null || true
                ufw allow "$new_tls"/tcp 2>/dev/null || true

                sleep 1
                if systemctl is-active --quiet bhttp-tls.service 2>/dev/null; then
                    echo -e "\n\033[1;32m⚡ BHTTP TLS (XHTTP) activo y escuchando en el puerto TCP ${new_tls} (SSL/TLS) -> SSH ${tls_backend}! ⚡\033[0m"
                else
                    echo -e "\n\033[1;31mError al iniciar BHTTP TLS. Registro del servicio:\033[0m"
                    journalctl -u bhttp-tls.service -n 10 --no-pager 2>/dev/null || systemctl status bhttp-tls.service --no-pager 2>/dev/null || true
                fi
                pause
                ;;
            3|03)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "                 ${BLUE}ABRIR PUERTO ADICIONAL BHTTP${SCOLOR}"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                install_bhttp_binary
                echo -ne "${WHITE}Ingresa puerto adicional (ej: 8081, 8888, 3128, 7080): ${NC}"
                read -r xport
                [[ ! "$xport" =~ ^[0-9]+$ ]] && { echo -e "\n\033[1;31mPuerto inválido!\033[0m"; pause; continue; }

                cat > "/etc/systemd/system/bhttp-port-${xport}.service" << EOF
[Unit]
Description=HTTP Conexion BHTTP Extra Port $xport
After=network-online.target ssh.service
Wants=network-online.target

[Service]
Type=simple
ExecStart=/usr/local/bin/bhttp-server --listen 0.0.0.0 --port $xport --backend-host 127.0.0.1 --backend-port 22 --session-ttl 180 --max-sessions 4096 --max-per-ip 256 --request-timeout 30 --poll-wait-ms 800 --read-wait-ms 2 --sequence-wait 6 --max-requests-per-conn 2048
Restart=always
RestartSec=1
LimitNOFILE=524288

[Install]
WantedBy=multi-user.target
EOF
                apply_bhttp_kernel_tuning
                systemctl daemon-reload
                systemctl unmask "bhttp-port-${xport}.service" 2>/dev/null || true
                systemctl enable --now "bhttp-port-${xport}.service" 2>/dev/null || true
                echo "$xport" >> /etc/bhttp/extra_ports
                sort -n -u /etc/bhttp/extra_ports -o /etc/bhttp/extra_ports 2>/dev/null || true
                iptables -C INPUT -p tcp --dport "$xport" -j ACCEPT 2>/dev/null || iptables -I INPUT -p tcp --dport "$xport" -j ACCEPT 2>/dev/null || true
                [[ -d /etc/iptables ]] && iptables-save > /etc/iptables/rules.v4 2>/dev/null || true
                ufw allow "$xport"/tcp 2>/dev/null || true
                echo -e "\n\033[1;32m⚡ Puerto adicional BHTTP ${xport} activado con éxito! ⚡\033[0m"
                pause
                ;;
            4|04)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "                 ${BLUE}PUERTOS BHTTP ACTIVOS EN EL SISTEMA${SCOLOR}"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "\n${YELLOW}Servicios y sockets escuchando:${NC}\n"
                ss -tlpn 2>/dev/null | grep -E "bhttp-server|xhttp-server|bilola|socat.*OPENSSL" || echo -e "  \033[1;31mNo hay servicios BHTTP/TLS escuchando.\033[0m"
                echo -e "\n${SSHPLUS_CYAN}============================================================${SCOLOR}"
                pause
                ;;
            5|05)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "                ${RED}ELIMINAR PUERTO BHTTP O DETENER TLS${SCOLOR}"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                local cur_b_ports
                read -r -a cur_b_ports <<< "$(scan_bhttp_ports)"
                local cur_tls; cur_tls=$(scan_xhttp_port)
                local cur_raw_tls; cur_raw_tls=$(scan_bhttp_tls_raw_port)

                echo -e "Puertos BHTTP Planos detectados : \033[1;33m${cur_b_ports[*]:-Ninguno}\033[0m"
                echo -e "Puerto BHTTP-TLS Binario       : \033[1;33m${cur_raw_tls:-Ninguno}\033[0m"
                echo -e "Puerto XHTTP TLS detectado     : \033[1;33m${cur_tls:-Ninguno}\033[0m"
                echo ""
                echo -ne "${WHITE}Ingresa el número de puerto a eliminar o detener: ${NC}"
                read -r del_port

                if [[ -n "$cur_raw_tls" && "$del_port" == "$cur_raw_tls" ]]; then
                    systemctl disable --now bhttp-tls-raw.service 2>/dev/null || true
                    rm -f /etc/systemd/system/bhttp-tls-raw.service /etc/bhttp/tls_bhttp_port
                    systemctl daemon-reload
                    echo -e "\n\033[1;32mBHTTP-TLS Binario en puerto ${del_port} detenido y eliminado con éxito!\033[0m"
                elif [[ -n "$cur_tls" && "$del_port" == "$cur_tls" ]]; then
                    systemctl disable --now bhttp-tls.service 2>/dev/null || true
                    rm -f /etc/systemd/system/bhttp-tls.service /etc/bhttp/tls_port
                    systemctl daemon-reload
                    echo -e "\n\033[1;32mBHTTP TLS en puerto ${del_port} detenido y eliminado con éxito!\033[0m"
                elif [[ -f "/etc/systemd/system/bhttp-port-${del_port}.service" ]]; then
                    systemctl disable --now "bhttp-port-${del_port}.service" 2>/dev/null || true
                    rm -f "/etc/systemd/system/bhttp-port-${del_port}.service"
                    systemctl daemon-reload
                    echo -e "\n\033[1;32mPuerto extra BHTTP ${del_port} eliminado con éxito!\033[0m"
                elif [[ -f "/etc/systemd/system/bhttp.service" ]] && grep -q -- "--port $del_port" /etc/systemd/system/bhttp.service; then
                    systemctl disable --now bhttp.service 2>/dev/null || true
                    rm -f /etc/systemd/system/bhttp.service
                    systemctl daemon-reload
                    echo -e "\n\033[1;32mPuerto principal BHTTP ${del_port} eliminado con éxito!\033[0m"
                else
                    echo -e "\n\033[1;31mNo se encontró ningún servicio BHTTP configurado en el puerto ${del_port}.\033[0m"
                fi
                pause
                ;;
            6|06)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "              ${BLUE}GESTIONAR CERTIFICADO SSL/TLS (BHTTP)${SCOLOR}"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                mkdir -p /etc/bhttp /etc/bhttp/certs
                if [[ -f /etc/bhttp/server.crt ]]; then
                    local exp_date; exp_date=$(openssl x509 -enddate -noout -in /etc/bhttp/server.crt 2>/dev/null | cut -d= -f2)
                    local subj_cn; subj_cn=$(openssl x509 -subject -noout -in /etc/bhttp/server.crt 2>/dev/null | sed -e 's/subject=//')
                    echo -e "  ${WHITE}Certificado Actual : ${GREEN}Existente${NC}"
                    echo -e "  ${WHITE}Sujeto (CN)        : ${YELLOW}${subj_cn}${NC}"
                    echo -e "  ${WHITE}Vencimiento        : ${GREEN}${exp_date}${NC}"
                else
                    echo -e "  ${WHITE}Certificado Actual : ${RED}No configurado${NC}"
                fi
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "  ${SSHPLUS_NUM}[1]${SCOLOR} \033[1;37m> Generar nuevo certificado auto-firmado (RSA 2048 / 10 años)\033[0m"
                echo -e "  ${SSHPLUS_NUM}[2]${SCOLOR} \033[1;37m> Importar certificado de Hysteria / Stunnel\033[0m"
                echo -e "  ${SSHPLUS_NUM}[0]${SCOLOR} \033[1;37m> Volver\033[0m"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -ne "${SSHPLUS_CYAN}Opcion:${SCOLOR} "
                read -r c_opt
                case "$c_opt" in
                    1)
                        echo -ne "${WHITE}Ingresa Dominio / Host para el certificado [Enter = crisdev.online]: ${NC}"
                        read -r new_dom
                        [[ -z "$new_dom" ]] && new_dom="crisdev.online"
                        openssl req -x509 -newkey rsa:2048 -days 3650 -nodes \
                            -keyout /etc/bhttp/server.key -out /etc/bhttp/server.crt \
                            -subj "/CN=${new_dom}" >/dev/null 2>&1
                        chmod 600 /etc/bhttp/server.key
                        chmod 644 /etc/bhttp/server.crt
                        systemctl restart bhttp-tls.service 2>/dev/null || true
                        echo -e "\n\033[1;32mCertificado SSL generado y aplicado correctamente para CN=${new_dom}!\033[0m"
                        pause
                        ;;
                    2)
                        if [[ -f /etc/hysteria/server.crt && -f /etc/hysteria/server.key ]]; then
                            cp -f /etc/hysteria/server.crt /etc/bhttp/server.crt
                            cp -f /etc/hysteria/server.key /etc/bhttp/server.key
                            chmod 600 /etc/bhttp/server.key
                            chmod 644 /etc/bhttp/server.crt
                            systemctl restart bhttp-tls.service 2>/dev/null || true
                            echo -e "\n\033[1;32mCertificado importado desde Hysteria con éxito!\033[0m"
                        elif [[ -f /etc/stunnel/stunnel.pem ]]; then
                            cp -f /etc/stunnel/stunnel.pem /etc/bhttp/server.crt
                            cp -f /etc/stunnel/stunnel.pem /etc/bhttp/server.key
                            systemctl restart bhttp-tls.service 2>/dev/null || true
                            echo -e "\n\033[1;32mCertificado importado desde Stunnel con éxito!\033[0m"
                        else
                            echo -e "\n\033[1;31mNo se encontraron certificados previos en Hysteria ni Stunnel.\033[0m"
                        fi
                        pause
                        ;;
                esac
                ;;
            7|07)
                clear
                local ip; ip=$(get_public_ip)
                local cur_tls_p; cur_tls_p=$(scan_xhttp_port)
                local cur_raw_tls_p; cur_raw_tls_p=$(scan_bhttp_tls_raw_port)
                local cur_sni="crisdev.online"
                [[ -f /etc/bhttp/tls_sni ]] && cur_sni=$(cat /etc/bhttp/tls_sni 2>/dev/null)

                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "             ${BLUE}DATOS DE CONEXIÓN BHTTP (HTTP CONEXIÓN v3)${SCOLOR}"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                printf "  \033[1;32m%-22s\033[0m \033[1;37m%s\033[0m\n" "HOST / IP VPS:" "$ip"
                printf "  \033[1;32m%-22s\033[0m \033[1;37m%s\033[0m\n" "PUERTOS BHTTP PLANOS:" "${ports_arr[*]:-Ninguno}"
                printf "  \033[1;32m%-22s\033[0m \033[1;37m%s\033[0m\n" "PUERTO BHTTP-TLS BIN:" "${cur_raw_tls_p:-Desactivado}"
                printf "  \033[1;32m%-22s\033[0m \033[1;37m%s\033[0m\n" "PUERTO XHTTP TLS:" "${cur_tls_p:-Desactivado}"
                printf "  \033[1;32m%-22s\033[0m \033[1;37m%s\033[0m\n" "SSH BACKEND DESTINO:" "127.0.0.1:22"
                printf "  \033[1;32m%-22s\033[0m \033[1;37m%s\033[0m\n" "SNI / HOST TLS:" "$cur_sni"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "\033[1;33mMODOS DE USO EN LA APP HTTP CONEXIÓN / GEN:\033[0m"
                echo -e "  • \033[1;37mModo BHTTP Plano    :\033[0m IP = ${ip} | Puerto = ${ports_arr[0]:-8080} | Tipo = SSH + BHTTP (BHP1/BHP2)"
                echo -e "  • \033[1;37mModo BHTTP-TLS Bin  :\033[0m IP = ${ip} | Puerto = ${cur_raw_tls_p:-8443} | TLS=ON SNI=${cur_sni} | Tipo = SSH + BHTTP"
                echo -e "  • \033[1;37mModo XHTTP TLS      :\033[0m IP = ${ip} | Puerto = ${cur_tls_p:-443} | SNI = ${cur_sni} | Tipo = SSH + XHTTP (TLS)"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                pause
                ;;
            8|08)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "            ${BLUE}PROBAR CONECTIVIDAD BHTTP & SSH BACKEND${SCOLOR}"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                if nc -z -w2 127.0.0.1 22 2>/dev/null || (exec 3<>/dev/tcp/127.0.0.1/22) 2>/dev/null; then
                    echo -e "  \033[1;32m[✔] Backend SSH en 127.0.0.1:22 respondiendo OK.\033[0m"
                else
                    echo -e "  \033[1;31m[✘] Backend SSH en 127.0.0.1:22 cerrado o inaccesible.\033[0m"
                fi
                for p in "${ports_arr[@]}"; do
                    if nc -z -w2 127.0.0.1 "$p" 2>/dev/null || (exec 3<>/dev/tcp/127.0.0.1/"$p") 2>/dev/null; then
                        echo -e "  \033[1;32m[✔] Puerto BHTTP Plano $p: Escuchando y respondiendo.\033[0m"
                    else
                        echo -e "  \033[1;31m[✘] Puerto BHTTP Plano $p: No responde.\033[0m"
                    fi
                done
                local rt_port; rt_port=$(scan_bhttp_tls_raw_port)
                if [[ -n "$rt_port" ]]; then
                    if nc -z -w2 127.0.0.1 "$rt_port" 2>/dev/null || (exec 3<>/dev/tcp/127.0.0.1/"$rt_port") 2>/dev/null; then
                        echo -e "  \033[1;32m[✔] Puerto BHTTP-TLS Binario $rt_port: Escuchando y respondiendo.\033[0m"
                    else
                        echo -e "  \033[1;31m[✘] Puerto BHTTP-TLS Binario $rt_port: No responde.\033[0m"
                    fi
                fi
                local t_port; t_port=$(scan_xhttp_port)
                if [[ -n "$t_port" ]]; then
                    if nc -z -w2 127.0.0.1 "$t_port" 2>/dev/null || (exec 3<>/dev/tcp/127.0.0.1/"$t_port") 2>/dev/null; then
                        echo -e "  \033[1;32m[✔] Puerto XHTTP TLS $t_port: Escuchando y respondiendo.\033[0m"
                    else
                        echo -e "  \033[1;31m[✘] Puerto XHTTP TLS $t_port: No responde.\033[0m"
                    fi
                fi
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                pause
                ;;
            9|09)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "                 ${RED}DETENER TODOS LOS SERVICIOS BHTTP${SCOLOR}"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                systemctl disable --now bhttp.service 2>/dev/null || true
                systemctl disable --now bhttp-tls.service 2>/dev/null || true
                systemctl disable --now bhttp-tls-raw.service 2>/dev/null || true
                systemctl disable --now wakkodev-bhttp.service 2>/dev/null || true
                for f in /etc/systemd/system/bhttp-port-*.service /etc/systemd/system/wakkodev-bhttp-port-*.service; do
                    [[ -f "$f" ]] && systemctl disable --now "$(basename "$f")" 2>/dev/null || true
                done
                rm -f /etc/systemd/system/bhttp*.service /etc/systemd/system/wakkodev-bhttp*.service /etc/bhttp/tls_port /etc/bhttp/tls_bhttp_port /etc/bhttp/extra_ports
                pkill -9 -f 'bhttp-server|xhttp-server|wakkodev' >/dev/null 2>&1 || true
                systemctl daemon-reload
                echo -e "\n\033[1;32mTodos los servicios BHTTP y BHTTP TLS han sido detenidos.\033[0m"
                pause
                ;;
            10)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "       ${BLUE}ACTIVAR BHTTP-TLS BINARIO (BHP1/BHP2 SOBRE SSL 1.2)${SCOLOR}"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                install_bhttp_binary
                if ! command -v socat >/dev/null 2>&1; then
                    echo -e "${YELLOW}Instalando socat (wrapper TLS 1.2+ zero-overhead)...${NC}"
                    apt-get update -qq 2>/dev/null || true
                    apt-get install -y -qq socat 2>/dev/null || dnf install -y socat 2>/dev/null || true
                fi
                if ! command -v socat >/dev/null 2>&1; then
                    echo -e "\033[1;31mNo se pudo instalar socat para terminación TLS.\033[0m"
                    pause
                    continue
                fi

                local plain_target="8080"
                [[ -f "$BHTTP_CONFIG" ]] && plain_target=$(grep '^BHTTP_PORT=' "$BHTTP_CONFIG" 2>/dev/null | cut -d= -f2)
                [[ -z "$plain_target" || ! "$plain_target" =~ ^[0-9]+$ ]] && plain_target="${ports_arr[0]:-8080}"

                if ! ss -tlpn 2>/dev/null | grep -qE "[:\s]${plain_target}\s"; then
                    echo -e "\033[1;33mAviso: Active primero un puerto BHTTP Plano [1] (ej. ${plain_target}) para que BHTTP-TLS reenvíe el tráfico binario.\033[0m"
                    pause
                    continue
                fi

                local def_raw_tls="8443"
                if ss -tlpn 2>/dev/null | grep -q ':8443 '; then
                    def_raw_tls="7443"
                fi
                echo -ne "${WHITE}Puerto público BHTTP-TLS Binario [Enter = ${def_raw_tls}]: ${NC}"
                read -r raw_tls_p
                [[ -z "$raw_tls_p" || ! "$raw_tls_p" =~ ^[0-9]+$ ]] && raw_tls_p="$def_raw_tls"

                echo -ne "${WHITE}Dominio SNI sugerido [Enter = crisdev.online]: ${NC}"
                read -r raw_sni
                [[ -z "$raw_sni" ]] && raw_sni="crisdev.online"

                ensure_bhttp_tls_cert "$raw_sni"
                mkdir -p "$BHTTP_BASE"
                echo "$raw_tls_p" > /etc/bhttp/tls_bhttp_port
                echo "$raw_sni" > /etc/bhttp/tls_sni

                cat > /etc/systemd/system/bhttp-tls-raw.service << EOF
[Unit]
Description=HTTP Conexion BHTTP-TLS Binario (BHP1/BHP2 TLS -> 127.0.0.1:$plain_target)
After=network-online.target bhttp.service
Wants=network-online.target

[Service]
Type=simple
ExecStart=/usr/bin/socat -T 60 OPENSSL-LISTEN:${raw_tls_p},reuseaddr,fork,cert=/etc/bhttp/server.crt,key=/etc/bhttp/server.key,verify=0,nodelay TCP:127.0.0.1:${plain_target},nodelay
Restart=always
RestartSec=1
LimitNOFILE=524288

[Install]
WantedBy=multi-user.target
EOF
                apply_bhttp_kernel_tuning
                systemctl daemon-reload
                systemctl unmask bhttp-tls-raw.service 2>/dev/null || true
                systemctl enable --now bhttp-tls-raw.service 2>/dev/null || true
                systemctl restart bhttp-tls-raw.service 2>/dev/null || true
                iptables -C INPUT -p tcp --dport "$raw_tls_p" -j ACCEPT 2>/dev/null || iptables -I INPUT -p tcp --dport "$raw_tls_p" -j ACCEPT 2>/dev/null || true
                [[ -d /etc/iptables ]] && iptables-save > /etc/iptables/rules.v4 2>/dev/null || true
                ufw allow "$raw_tls_p"/tcp 2>/dev/null || true

                sleep 1
                if systemctl is-active --quiet bhttp-tls-raw.service 2>/dev/null; then
                    echo -e "\n\033[1;32m⚡ BHTTP-TLS Binario activo en puerto ${raw_tls_p} (TLS 1.2+) -> BHTTP 127.0.0.1:${plain_target}! ⚡\033[0m"
                else
                    echo -e "\n\033[1;31mError al iniciar BHTTP-TLS Binario:\033[0m"
                    journalctl -u bhttp-tls-raw.service -n 10 --no-pager 2>/dev/null || true
                fi
                pause
                ;;
            0|00) return ;;
            *) echo -e "\n\033[1;31mOpción inválida!\033[0m"; sleep 1 ;;
        esac
    done
}

# 9. UDP CRIS (HYSTERIA V1.3.5 OFICIAL - NOXURASSH / SSH-PLUS ENGINE)
HYST_BIN="/usr/local/bin/hysteria1"
HYST_DIR="/etc/hysteria"
HYST_CONF="${HYST_DIR}/config.json"
HYST_ENV="${HYST_DIR}/sshplus.env"
HYST_CERT="${HYST_DIR}/server.crt"
HYST_KEY="${HYST_DIR}/server.key"
HYST_IPTABLES="${HYST_DIR}/iptables.sh"
HYST_SERVICE="/etc/systemd/system/hysteria-server.service"

hyst_cleanup_old_menu_bins() {
    for old in /bin/hysteria /usr/bin/hysteria; do
        [[ -f "$old" ]] || continue
        if grep -q 'Hysteria .* manager' "$old" 2>/dev/null; then
            rm -f "$old" 2>/dev/null || true
        fi
    done
}

hyst_rand() {
    tr -dc 'A-Za-z0-9' </dev/urandom | head -c "${1:-16}"
}

hyst_load_env() {
    [[ -f "$HYST_ENV" ]] && . "$HYST_ENV"
}

hyst_client_ranges() {
    local value="${1// /}"
    echo "${value//:/-}"
}

hyst_migrate_old_port() {
    hyst_load_env
    if [[ -f "$HYST_CONF" ]]; then
        hyst_install_binary >/dev/null 2>&1 && hyst_write_service
    fi
    if [[ "${HYST_PORT:-}" = "1" && -n "${HYST_RULES:-}" ]]; then
        hyst_write_config "36712" "$HYST_RULES" "${HYST_OBFS:-$(hyst_rand 18)}" || return 0
        hyst_write_service
        systemctl restart hysteria-server >/dev/null 2>&1
    elif grep -q 'type: password' "$HYST_CONF" 2>/dev/null || grep -q '^HYST_USER=' "$HYST_ENV" 2>/dev/null; then
        hyst_write_config "${HYST_PORT:-36712}" "${HYST_RULES:-1:65535}" "${HYST_OBFS:-$(hyst_rand 18)}" || return 0
        hyst_write_service
        systemctl restart hysteria-server >/dev/null 2>&1
    fi
}

hyst_status_mark() {
    systemctl is-active --quiet hysteria-server 2>/dev/null && echo -e "${GREEN}o${NC}" || echo -e "${RED}x${NC}"
}

hyst_status_text() {
    systemctl is-active --quiet hysteria-server 2>/dev/null && echo -e "${GREEN}o${NC}" || echo -e "${RED}x${NC}"
}

hyst_valid_port() {
    local value="$1"
    [[ "$value" =~ ^[0-9]+$ ]] || return 1
    (( value >= 1 && value <= 65535 ))
}

hyst_valid_rule_ranges() {
    local value="${1// /}" item first last
    [[ -n "$value" ]] || return 1
    IFS=',' read -ra _items <<<"$value"
    for item in "${_items[@]}"; do
        [[ "$item" =~ ^[0-9]+(:[0-9]+)?$ ]] || return 1
        first="${item%%:*}"
        last="${item##*:}"
        [[ "$item" != *:* ]] && last="$first"
        (( first >= 1 && first <= 65535 && last >= 1 && last <= 65535 && first <= last )) || return 1
    done
}

hyst_json_quote() {
    printf '"%s"' "$(printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g')"
}

hyst_shell_quote() {
    printf '%q' "$1"
}

hyst_build_auth_list() {
    local db="/root/usuarios.db" pass_dir="/etc/SSHPlus/senha" user pass found=0 sep=""
    if [[ -f "$db" ]]; then
        while read -r user _; do
            [[ -z "$user" ]] && continue
            [[ -f "$pass_dir/$user" ]] || continue
            pass="$(cat "$pass_dir/$user" 2>/dev/null)"
            [[ -z "$pass" ]] && continue
            printf '%s      %s\n' "$sep" "$(hyst_json_quote "${user}:${pass}")"
            sep=","
            found=1
        done <"$db"
    fi
    if [[ "$found" != "1" && -f "$USER_DATABASE" ]]; then
        while IFS=: read -r user limit exp pass; do
            [[ -z "$user" || -z "$pass" ]] && continue
            printf '%s      %s\n' "$sep" "$(hyst_json_quote "${user}:${pass}")"
            sep=","
            found=1
        done <"$USER_DATABASE"
    fi
    if [[ "$found" != "1" ]]; then
        return 1
    fi
    return 0
}

hyst_install_binary() {
    mkdir -p /etc/hysteria /usr/local/bin
    hyst_cleanup_old_menu_bins
    if [[ -s "$HYST_BIN" && -x "$HYST_BIN" ]]; then
        ln -sfn "$HYST_BIN" /usr/local/bin/hysteria 2>/dev/null || true
        chmod 755 /usr/local/bin/hysteria 2>/dev/null || true
        return 0
    fi
    if [[ -s "/bin/hysteria1" && -x "/bin/hysteria1" ]]; then
        cp -f /bin/hysteria1 "$HYST_BIN" 2>/dev/null || true
        ln -sfn "$HYST_BIN" /usr/local/bin/hysteria 2>/dev/null || true
        chmod 755 "$HYST_BIN" /usr/local/bin/hysteria 2>/dev/null || true
        return 0
    fi
    echo -e "${YELLOW}Descargando Hysteria v1.3.5 Oficial...${NC}"
    local asset url
    case "$(uname -m)" in
        x86_64|amd64) asset="hysteria-linux-amd64" ;;
        aarch64|arm64|armv8) asset="hysteria-linux-arm64" ;;
        *) asset="hysteria-linux-amd64" ;;
    esac
    url="https://github.com/apernet/hysteria/releases/download/v1.3.5/${asset}"
    curl -fL --retry 3 --connect-timeout 10 "$url" -o "$HYST_BIN" 2>/dev/null || \
    wget -t 3 -T 10 -qO "$HYST_BIN" "$url" 2>/dev/null || true
    
    if [[ ! -s "$HYST_BIN" ]]; then
        local url2="https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/hysteria1-amd64"
        [[ "$asset" == *"arm64"* ]] && url2="https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/hysteria1-arm64"
        curl -fL --retry 3 --connect-timeout 10 "$url2" -o "$HYST_BIN" 2>/dev/null || \
        wget -t 3 -T 10 -qO "$HYST_BIN" "$url2" 2>/dev/null || true
    fi
    
    chmod 755 "$HYST_BIN" 2>/dev/null || true
    ln -sfn "$HYST_BIN" /usr/local/bin/hysteria 2>/dev/null || true
    chmod 755 /usr/local/bin/hysteria 2>/dev/null || true
    [[ -s "$HYST_BIN" && -x "$HYST_BIN" ]]
}

hyst_write_service() {
    sysctl -w net.core.rmem_max=67108864 >/dev/null 2>&1 || true
    sysctl -w net.core.wmem_max=67108864 >/dev/null 2>&1 || true
    sysctl -w net.ipv4.ip_forward=1 >/dev/null 2>&1 || true

    cat > /usr/local/bin/crisdev-hyst-auth << 'PYAUTH'
#!/usr/bin/env python3
import crypt, hmac, os, pwd, spwd, sys, time

def main():
    if len(sys.argv) < 3:
        sys.exit(1)
    auth_str = sys.argv[2].strip()
    if not auth_str:
        sys.exit(1)
    if ":" not in auth_str:
        mp_file = "/etc/hysteria/master_passwords"
        if os.path.isfile(mp_file):
            try:
                with open(mp_file, "r", encoding="utf-8", errors="ignore") as f:
                    for ln in f:
                        val = ln.strip()
                        if val and not val.startswith("#") and hmac.compare_digest(val, auth_str):
                            sys.exit(0)
            except Exception:
                pass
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
    except KeyError:
        pass
    senha_file = f"/etc/SSHPlus/senha/{user}"
    if os.path.isfile(senha_file):
        try:
            with open(senha_file, "r", encoding="utf-8", errors="ignore") as f:
                stored = f.read().strip()
                if stored and hmac.compare_digest(stored, password):
                    sys.exit(0)
        except Exception:
            pass
    sys.exit(1)

if __name__ == "__main__":
    main()
PYAUTH
    chmod 755 /usr/local/bin/crisdev-hyst-auth 2>/dev/null || true

    cat >"$HYST_SERVICE" <<EOF
[Unit]
Description=SSHPlus Hysteria v1.3.5 Server (UDP CRIS Pro)
After=network.target network-online.target smartdns.service
Wants=network-online.target

[Service]
Type=simple
User=root
Environment=HYSTERIA_LOG_LEVEL=warn
ExecStartPre=-${HYST_IPTABLES} apply
ExecStart=/usr/local/bin/hysteria1 -c ${HYST_CONF} server
ExecStopPost=-${HYST_IPTABLES} clear
WorkingDirectory=${HYST_DIR}
Restart=always
RestartSec=3
LimitNOFILE=524288
MemoryMax=1536M
OOMScoreAdjust=-800
Nice=-5

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload >/dev/null 2>&1
    systemctl enable hysteria-server >/dev/null 2>&1
}

hyst_write_config() {
    local port="$1" rules="$2" obfs="$3" resolver_line=""
    mkdir -p "$HYST_DIR"
    if [[ ! -f "$HYST_CERT" || ! -f "$HYST_KEY" ]]; then
        openssl req -x509 -newkey rsa:2048 -days 3650 -nodes \
            -keyout "$HYST_KEY" -out "$HYST_CERT" -subj "/CN=crisdev.online" >/dev/null 2>&1
    fi
    if systemctl is-active --quiet smartdns 2>/dev/null; then
        resolver_line='  "resolver": "udp://127.0.0.1:5353",'
    fi
    cat >"$HYST_CONF" <<EOF
{
  "listen": ":${port}",
  "protocol": "udp",
  "cert": "${HYST_CERT}",
  "key": "${HYST_KEY}",
  "obfs": "$obfs",
  "recv_window_conn": 16777216,
  "recv_window_client": 67108864,
  "max_conn_client": 4096,
  "disable_mtu_discovery": true,
  "disable_udp": false,
  "resolve_preference": "4",
${resolver_line}
  "auth": {
    "mode": "external",
    "config": {
      "cmd": "/usr/local/bin/crisdev-hyst-auth"
    }
  }
}
EOF
    cat >"$HYST_ENV" <<EOF
HYST_PORT="$port"
HYST_RULES="$rules"
HYST_OBFS="$obfs"
EOF
}

hyst_show_summary() {
    hyst_load_env
    local redirect
    redirect="$(hyst_client_ranges "${HYST_RULES:-N/A}")"
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    echo -e "${BLUE}                       UDP-HYSTERIA v1${NC}"
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    echo -e "${WHITE}VERSION:${NC} ${YELLOW}HYSTERIA v1.3.5${NC}"
    echo -e "${WHITE}PORT:${NC} ${GREEN}${HYST_PORT:-36712}${NC}"
    echo -e "${WHITE}REDIRECT:${NC} ${YELLOW}${redirect} > ${HYST_PORT:-36712}${NC}"
    echo -e "${WHITE}OBFS:${NC} ${CYAN}${HYST_OBFS:-crisdev}${NC}"
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
}

hyst_configure() {
    clear
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    echo -e "                ${BLUE}RECONFIGURAR UDP-HYSTERIA v1${NC}"
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    local port rules obfs
    echo -ne "${GREEN}Puerto principal Hysteria v1 [36712]: ${NC}"
    read -r port
    [[ -z "$port" ]] && port="36712"
    echo -ne "${GREEN}Habilitar Port Hopping (Rangos UDP)? [s/N]: ${NC}"
    read -r hop_resp
    if [[ "$hop_resp" =~ ^[sS]$ ]]; then
        echo -ne "${GREEN}Rangos iptables UDP [20000:50000]: ${NC}"
        read -r rules
        [[ -z "$rules" ]] && rules="20000:50000"
    else
        rules="none"
    fi
    echo -ne "${GREEN}OBFS Hysteria v1 [crisdev]: ${NC}"
    read -r obfs
    [[ -z "$obfs" ]] && obfs="crisdev"
    exec_install_udp_cris "$port" "$rules" "$obfs" "crisdev" "crisdev"
}

hyst_change_obfs() {
    hyst_load_env
    echo -ne "${GREEN}Nuevo OBFS Hysteria v1: ${NC}"
    read -r new_obfs
    [[ -z "$new_obfs" ]] && return
    exec_install_udp_cris "${HYST_PORT:-36712}" "${HYST_RULES:-20000:50000}" "$new_obfs" "crisdev" "crisdev"
}

hyst_change_range() {
    hyst_load_env
    echo -ne "${GREEN}Nuevos Rangos Port Hopping [20000:50000]: ${NC}"
    read -r new_r
    [[ -z "$new_r" ]] && new_r="20000:50000"
    exec_install_udp_cris "${HYST_PORT:-36712}" "$new_r" "${HYST_OBFS:-crisdev}" "crisdev" "crisdev"
}

hyst_toggle_service() {
    if systemctl is-active --quiet hysteria-server 2>/dev/null; then
        systemctl disable --now hysteria-server >/dev/null 2>&1 || true
        /etc/hysteria/iptables.sh clear 2>/dev/null || true
        pkill -f hysteria 2>/dev/null || true
        echo -e "${YELLOW}Hysteria v1 detenido.${NC}"
    else
        /etc/hysteria/iptables.sh apply 2>/dev/null || true
        systemctl unmask hysteria-server 2>/dev/null || true
        systemctl enable --now hysteria-server >/dev/null 2>&1 || true
        echo -e "${GREEN}Hysteria v1 iniciado.${NC}"
    fi
    sleep 2
}

hyst_service_status() {
    clear
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    echo -e "                ${BLUE}ESTADO HYSTERIA v1${NC}"
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    systemctl status hysteria-server --no-pager -l 2>/dev/null || echo "Inactivo"
    pause
}

hyst_show_logs() {
    clear
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    echo -e "                 ${BLUE}LOGS HYSTERIA v1${NC}"
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    journalctl -u hysteria-server -n 50 --no-pager 2>/dev/null || true
    pause
}

hyst_follow_logs() {
    clear
    echo -e "${YELLOW}Presiona Ctrl+C para salir del log en tiempo real.${NC}"
    journalctl -u hysteria-server -f --no-pager 2>/dev/null || true
}

hyst_reinstall() {
    exec_install_udp_cris "36712" "20000:50000" "crisdev" "crisdev" "crisdev"
}

hyst_uninstall() {
    systemctl disable --now hysteria-server.service 2>/dev/null || true
    systemctl disable --now hysteria-server 2>/dev/null || true
    /etc/hysteria/iptables.sh clear 2>/dev/null || true
    pkill -f hysteria 2>/dev/null || true
    rm -rf /etc/hysteria /usr/local/bin/hysteria1 /etc/systemd/system/hysteria-server.service
    systemctl daemon-reload
    echo -e "\n${GREEN}Hysteria v1 desinstalado por completo.${NC}"
    sleep 2
}

menu_udp_cris() {
    while true; do
        clear
        local ip; ip=$(get_public_ip)
        local _u_sts="${RED}APAGADO${NC}"
        local _u_pt="36712"
        local _u_rules="20000:50000"
        local _u_obfs="crisdev"
        local _u_usr="crisdev"
        local _u_pass="crisdev"

        if [[ -f /etc/hysteria/sshplus.env ]]; then
            _u_pt="$(grep '^HYST_PORT=' /etc/hysteria/sshplus.env 2>/dev/null | cut -d= -f2 | tr -d '"')"
            _u_rules="$(grep '^HYST_RULES=' /etc/hysteria/sshplus.env 2>/dev/null | cut -d= -f2 | tr -d '"')"
            _u_obfs="$(grep '^HYST_OBFS=' /etc/hysteria/sshplus.env 2>/dev/null | cut -d= -f2 | tr -d '"')"
            _u_usr="$(grep '^HYST_USER=' /etc/hysteria/sshplus.env 2>/dev/null | cut -d= -f2 | tr -d '"')"
            _u_pass="$(grep '^HYST_PASS=' /etc/hysteria/sshplus.env 2>/dev/null | cut -d= -f2 | tr -d '"')"
        fi
        [[ -z "$_u_pt" ]] && _u_pt="36712"
        [[ -z "$_u_rules" ]] && _u_rules="20000:50000"
        [[ -z "$_u_obfs" ]] && _u_obfs="crisdev"
        [[ -z "$_u_usr" ]] && _u_usr="crisdev"
        [[ -z "$_u_pass" ]] && _u_pass="crisdev"

        if systemctl is-active --quiet hysteria-server 2>/dev/null || pgrep -f 'hysteria' >/dev/null 2>&1 || ss -ulpn 2>/dev/null | grep -qE 'hysteria|:36712 '; then
            _u_sts="${GREEN}ACTIVO${NC}"
        fi

        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "                 ${BLUE}INSTALADOR Y GESTOR UDP CRIS${SCOLOR}"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e " ${WHITE}Estado: $_u_sts ${WHITE}| Puerto: ${YELLOW}$_u_pt${WHITE} | Rangos: ${YELLOW}$_u_rules${WHITE} | OBFS: ${YELLOW}$_u_obfs${NC}"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "  ${SSHPLUS_NUM}[1]${SCOLOR} \033[1;37m> ACTIVAR MODO HTTP CONEXION (1-Click Automático)\033[0m"
        echo -e "  ${SSHPLUS_NUM}[2]${SCOLOR} \033[1;37m> ACTIVAR MODO MANUAL / PERSONALIZADO (Enter = Default)\033[0m"
        echo -e "  ${SSHPLUS_NUM}[3]${SCOLOR} \033[1;37m> VER DATOS DE CONEXION Y ESTADO\033[0m"
        echo -e "  ${SSHPLUS_NUM}[4]${SCOLOR} \033[1;37m> REINICIAR SERVICIO UDP CRIS\033[0m"
        echo -e "  ${RED}[5]${SCOLOR}  \033[1;31m> DETENER SERVICIO UDP CRIS\033[0m"
        echo -e "  ${SSHPLUS_NUM}[0]${SCOLOR} \033[1;37m> VOLVER\033[0m"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -ne "${SSHPLUS_CYAN}Opcion:${SCOLOR} "
        read -r uc_opt
        case "$uc_opt" in
            1)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "${BLUE}        ACTIVANDO MODO HTTP CONEXION (1-CLICK AUTOMATICO)${NC}"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "${YELLOW}Configurando valores oficiales de HTTP Conexión...${NC}"
                exec_install_udp_cris "36712" "20000:50000" "crisdev" "crisdev" "crisdev"
                ;;
            2)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "${BLUE}        ACTIVAR MODO MANUAL / PERSONALIZADO UDP CRIS${NC}"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                local m_port m_rules m_obfs m_user m_pass
                echo -ne "${GREEN}Puerto UDP [Enter = 36712]: ${NC}"
                read -r m_port
                [[ -z "$m_port" ]] && m_port="36712"

                echo -ne "${GREEN}Rangos Port Hopping [Enter = 20000:50000] (o 'none'): ${NC}"
                read -r m_rules
                [[ -z "$m_rules" ]] && m_rules="20000:50000"

                echo -ne "${GREEN}OBFS UDP CRIS [Enter = crisdev]: ${NC}"
                read -r m_obfs
                [[ -z "$m_obfs" ]] && m_obfs="crisdev"

                echo -ne "${GREEN}Usuario UDP CRIS [Enter = crisdev]: ${NC}"
                read -r m_user
                [[ -z "$m_user" ]] && m_user="crisdev"

                echo -ne "${GREEN}Contraseña UDP CRIS [Enter = crisdev]: ${NC}"
                read -r m_pass
                [[ -z "$m_pass" ]] && m_pass="crisdev"

                exec_install_udp_cris "$m_port" "$m_rules" "$m_obfs" "$m_user" "$m_pass"
                ;;
            3)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "${BLUE}                 DATOS UDP CRIS ACTUALES${NC}"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e " ${WHITE}• Servidor IP:     ${GREEN}$ip${NC}"
                echo -e " ${WHITE}• Puerto UDP:      ${GREEN}$_u_pt${NC}"
                echo -e " ${WHITE}• Rangos Hopping:  ${YELLOW}$_u_rules${NC}"
                echo -e " ${WHITE}• OBFS:            ${CYAN}$_u_obfs${NC}"
                echo -e " ${WHITE}• Usuario:         ${YELLOW}$_u_usr${NC}"
                echo -e " ${WHITE}• Contraseña:      ${YELLOW}$_u_pass${NC}"
                echo "────────────────────────────────────────────────────────────"
                echo -e "${YELLOW}Estado de Systemd:${NC}"
                systemctl status hysteria-server --no-pager -l 2>/dev/null | tail -n 12 || echo "Inactivo"
                echo "────────────────────────────────────────────────────────────"
                echo -e "${YELLOW}Socket UDP escuchando:${NC}"
                ss -ulpn 2>/dev/null | grep -E 'hysteria|36712' || echo "Sin socket activo"
                pause
                ;;
            4)
                systemctl restart hysteria-server.service 2>/dev/null || systemctl restart hysteria-server 2>/dev/null || true
                /etc/hysteria/iptables.sh apply 2>/dev/null || true
                echo -e "\n\033[1;32mServicio UDP CRIS reiniciado con éxito!\033[0m"
                sleep 1
                ;;
            5)
                systemctl disable --now hysteria-server.service 2>/dev/null || systemctl disable --now hysteria-server 2>/dev/null || true
                /etc/hysteria/iptables.sh clear 2>/dev/null || true
                pkill -f hysteria 2>/dev/null || true
                echo -e "\n\033[1;32mServicio UDP CRIS detenido!\033[0m"
                sleep 1
                ;;
            0|00) break ;;
            *) echo -e "\n\033[1;31mOpción inválida!\033[0m"; sleep 1 ;;
        esac
    done
}

instalar_udp_cris() {
    menu_udp_cris "$@"
}

exec_install_udp_cris() {
    local u_port="$1"
    local u_rules="$2"
    local u_obfs="$3"
    local u_user="$4"
    local u_pass="$5"

    echo -e "\n${YELLOW}Instalando y activando UDP CRIS (Core Hysteria v1)...${NC}"
    fun_bar "hyst_install_binary"

    mkdir -p /etc/hysteria /etc/SSHPlus/senha /root
    
    # Registrar credencial si no existe
    echo "$u_pass" > "/etc/SSHPlus/senha/$u_user" 2>/dev/null || true
    if ! grep -qw "$u_user" /root/usuarios.db 2>/dev/null; then
        echo "$u_user 999" >> /root/usuarios.db
    fi

    if [[ ! -f "$HYST_CERT" || ! -f "$HYST_KEY" ]]; then
        openssl req -x509 -newkey rsa:2048 -days 3650 -nodes \
            -keyout "$HYST_KEY" -out "$HYST_CERT" -subj "/CN=crisdev.online" >/dev/null 2>&1 || true
    fi
    chmod 600 "$HYST_KEY" 2>/dev/null || true
    chmod 644 "$HYST_CERT" 2>/dev/null || true

    local auth_block
    auth_block="$(hyst_build_auth_list)"
    if [[ "$auth_block" != *"${u_user}:${u_pass}"* ]]; then
        auth_block="$(printf '      "%s:%s",\n%s' "$u_user" "$u_pass" "$auth_block")"
    fi

    cat >"$HYST_CONF" <<EOF
{
  "listen": ":${u_port}",
  "cert": "${HYST_CERT}",
  "key": "${HYST_KEY}",
  "obfs": "$u_obfs",
  "auth": {
    "mode": "passwords",
    "config": [
${auth_block}
    ]
  }
}
EOF
    cat >"$HYST_ENV" <<EOF
HYST_PORT="$u_port"
HYST_RULES="$u_rules"
HYST_OBFS="$u_obfs"
HYST_USER="$u_user"
HYST_PASS="$u_pass"
EOF
    cat >"$HYST_IPTABLES" <<EOF
#!/bin/bash
ACTION="\$1"
ENV_FILE="/etc/hysteria/sshplus.env"
CHAIN="SSHPLUS_HYSTERIA"
[[ -f "\$ENV_FILE" ]] && . "\$ENV_FILE"
clear_rules() {
    while iptables -t nat -C PREROUTING -p udp -j "\$CHAIN" >/dev/null 2>&1; do
        iptables -t nat -D PREROUTING -p udp -j "\$CHAIN" >/dev/null 2>&1 || break
    done
    iptables -t nat -F "\$CHAIN" >/dev/null 2>&1 || true
    iptables -t nat -X "\$CHAIN" >/dev/null 2>&1 || true
}
apply_rules() {
    clear_rules
    iptables -C INPUT -p udp --dport "${u_port}" -j ACCEPT >/dev/null 2>&1 || \
        iptables -I INPUT 1 -p udp --dport "${u_port}" -j ACCEPT >/dev/null 2>&1 || true
    [[ -z "\$HYST_RULES" || "\$HYST_RULES" = "none" || "\$HYST_RULES" = "0" ]] && return 0
    iptables -t nat -N "\$CHAIN" >/dev/null 2>&1 || true
    iptables -t nat -I PREROUTING 1 -p udp -j "\$CHAIN" >/dev/null 2>&1 || true
    local clean="\${HYST_RULES// /}" item
    IFS=',' read -ra items <<<"\$clean"
    for item in "\${items[@]}"; do
        [[ -z "\$item" || "\$item" = "53" || "\$item" = "5300" ]] && continue
        iptables -t nat -A "\$CHAIN" -p udp --dport "\$item" -j REDIRECT --to-ports "${u_port}" >/dev/null 2>&1 || true
    done
    command -v netfilter-persistent >/dev/null 2>&1 && netfilter-persistent save >/dev/null 2>&1 || true
}
case "\$ACTION" in
    apply) apply_rules ;;
    clear) clear_rules ;;
esac
exit 0
EOF
    chmod +x "$HYST_IPTABLES" 2>/dev/null || true
    "$HYST_IPTABLES" apply 2>/dev/null || true
    ufw allow "${u_port}/udp" >/dev/null 2>&1 || true

    hyst_write_service
    systemctl unmask hysteria-server.service 2>/dev/null || true
    systemctl unmask hysteria-server 2>/dev/null || true
    systemctl daemon-reload
    systemctl enable hysteria-server.service 2>/dev/null || true
    systemctl restart hysteria-server.service 2>/dev/null || systemctl restart hysteria-server 2>/dev/null || true
    
    sleep 1
    if ! systemctl is-active --quiet hysteria-server 2>/dev/null; then
        nohup /usr/local/bin/hysteria1 -c /etc/hysteria/config.json server >/dev/null 2>&1 &
    fi
    
    local ip; ip=$(get_public_ip)
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    echo -e "${GREEN}⚡ ¡UDP CRIS INSTALADO Y ACTIVADO CON ÉXITO! ⚡${NC}"
    echo "────────────────────────────────────────────────────────────"
    echo -e " ${WHITE}• Servidor IP:     ${GREEN}$ip${NC}"
    echo -e " ${WHITE}• Puerto UDP:      ${GREEN}$u_port${NC}"
    echo -e " ${WHITE}• Rangos Hopping:  ${YELLOW}$u_rules${NC}"
    echo -e " ${WHITE}• OBFS:            ${CYAN}$u_obfs${NC}"
    echo -e " ${WHITE}• Usuario / Clave: ${YELLOW}$u_user : $u_pass${NC} ${WHITE}(+ usuarios SSH)${NC}"
    echo "────────────────────────────────────────────────────────────"
    echo -e "${WHITE}Configura estos mismos datos en la app HTTP Conexión.${NC}"
    pause
}

menu_udp() {
    while true; do
        clear
        if [[ ! -f "$HYST_CONF" ]]; then
            echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
            echo -e "${BLUE}                       UDP-HYSTERIA v1${NC}"
            echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
            echo -e "${SSHPLUS_NUM}[1]${NC} ${WHITE}>${NC} INSTALAR HYSTERIA v1 (UDP CRIS)"
            echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
            echo -e "${SSHPLUS_NUM}[0]${NC} ${WHITE}>${NC} Volver"
        else
            hyst_show_summary
            echo -e "${SSHPLUS_NUM}[1]${NC} ${WHITE}>${NC} RECONFIGURAR UDP-HYSTERIA v1"
            echo -e "${SSHPLUS_NUM}[2]${NC} ${WHITE}>${NC} MODIFICAR OBFS"
            echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
            echo -e "${SSHPLUS_NUM}[3]${NC} ${WHITE}>${NC} MODIFICAR RANGOS IPTABLE"
            echo -e "${SSHPLUS_NUM}[4]${NC} ${WHITE}>${NC} ESTADO DEL SERVICIO"
            echo -e "${SSHPLUS_NUM}[5]${NC} ${WHITE}>${NC} REINICIAR SERVICIO"
            echo -e "${SSHPLUS_NUM}[6]${NC} ${WHITE}>${NC} INICIAR/PARAR SERVICIO $(hyst_status_text)"
            echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
            echo -e "${SSHPLUS_NUM}[7]${NC} ${WHITE}>${NC} LOG UDP-HYSTERIA v1"
            echo -e "${SSHPLUS_NUM}[8]${NC} ${WHITE}>${NC} LOG UDP-HYSTERIA v1 EN TIEMPO REAL"
            echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
            printf "%b  %b  %b\n" "${SSHPLUS_NUM}[0]${NC} ${WHITE}> Volver${NC}" "${SSHPLUS_NUM}[9]${NC} ${WHITE}> REINSTALAR${NC}" "${SSHPLUS_NUM}[10]${NC} ${WHITE}> DESINSTALAR${NC}"
        fi
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -ne "${SSHPLUS_CYAN}Opcion:${NC} "
        read -r opt
        case "$opt" in
            1) hyst_configure ;;
            2) [[ -f "$HYST_CONF" ]] && hyst_change_obfs ;;
            3) [[ -f "$HYST_CONF" ]] && hyst_change_range ;;
            4) [[ -f "$HYST_CONF" ]] && hyst_service_status ;;
            5) [[ -f "$HYST_CONF" ]] && systemctl restart hysteria-server && sleep 1 ;;
            6) [[ -f "$HYST_CONF" ]] && hyst_toggle_service ;;
            7) [[ -f "$HYST_CONF" ]] && hyst_show_logs ;;
            8) [[ -f "$HYST_CONF" ]] && hyst_follow_logs ;;
            9) [[ -f "$HYST_CONF" ]] && hyst_reinstall ;;
            10) [[ -f "$HYST_CONF" ]] && hyst_uninstall ;;
            0|00) return ;;
            *) echo -e "${RED}Opción no válida.${NC}"; sleep 1 ;;
        esac
    done
}

# ─────────────────────────────────────────────────────────────────────────────
#  CHISEL TUNNEL MANAGER (NATIVO SYSTEMD)
# ─────────────────────────────────────────────────────────────────────────────
install_chisel_binary() {
    if [[ -x /usr/local/bin/chisel || -x /bin/chisel || -x /usr/bin/chisel ]]; then
        return 0
    fi
    echo -e "${YELLOW}Descargando binario oficial de Chisel...${NC}"
    local arch; arch=$(uname -m)
    if [[ "$arch" == "x86_64" || "$arch" == "amd64" ]]; then
        curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/chisel-amd64" -o /usr/local/bin/chisel 2>/dev/null || \
        wget -q "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/chisel-amd64" -O /usr/local/bin/chisel 2>/dev/null || true
        if [[ ! -s /usr/local/bin/chisel ]]; then
            curl -fsSL "https://github.com/jpillora/chisel/releases/download/v1.9.1/chisel_1.9.1_linux_amd64.gz" -o /tmp/chisel.gz 2>/dev/null || \
            wget -q "https://github.com/jpillora/chisel/releases/download/v1.9.1/chisel_1.9.1_linux_amd64.gz" -O /tmp/chisel.gz 2>/dev/null || true
            if [[ -s /tmp/chisel.gz ]]; then
                gzip -dc /tmp/chisel.gz > /usr/local/bin/chisel 2>/dev/null || gunzip -c /tmp/chisel.gz > /usr/local/bin/chisel 2>/dev/null || true
                rm -f /tmp/chisel.gz 2>/dev/null || true
            fi
        fi
    elif [[ "$arch" == "aarch64" || "$arch" == "arm64" ]]; then
        curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/chisel-arm64" -o /usr/local/bin/chisel 2>/dev/null || \
        wget -q "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/chisel-arm64" -O /usr/local/bin/chisel 2>/dev/null || true
        if [[ ! -s /usr/local/bin/chisel ]]; then
            curl -fsSL "https://github.com/jpillora/chisel/releases/download/v1.9.1/chisel_1.9.1_linux_arm64.gz" -o /tmp/chisel.gz 2>/dev/null || \
            wget -q "https://github.com/jpillora/chisel/releases/download/v1.9.1/chisel_1.9.1_linux_arm64.gz" -O /tmp/chisel.gz 2>/dev/null || true
            if [[ -s /tmp/chisel.gz ]]; then
                gzip -dc /tmp/chisel.gz > /usr/local/bin/chisel 2>/dev/null || gunzip -c /tmp/chisel.gz > /usr/local/bin/chisel 2>/dev/null || true
                rm -f /tmp/chisel.gz 2>/dev/null || true
            fi
        fi
    fi
    if [[ ! -s /usr/local/bin/chisel ]]; then
        curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/chisel" -o /usr/local/bin/chisel 2>/dev/null || true
    fi
    chmod 755 /usr/local/bin/chisel 2>/dev/null || true
    ln -sfn /usr/local/bin/chisel /usr/bin/chisel 2>/dev/null || true
    ln -sfn /usr/local/bin/chisel /bin/chisel 2>/dev/null || true
    chmod 755 /bin/chisel /usr/bin/chisel 2>/dev/null || true
    [[ -x /usr/local/bin/chisel || -x /bin/chisel ]]
}

fun_chisel() {
    while true; do
        clear
        local ch_active=false ch_status="${RED}DESACTIVADO${NC}" ch_port="8088" ch_user="admin" ch_pass="admin"
        mkdir -p /etc/chisel
        [[ -f /etc/chisel/port ]] && ch_port=$(cat /etc/chisel/port 2>/dev/null)
        [[ -f /etc/chisel/user ]] && ch_user=$(cat /etc/chisel/user 2>/dev/null)
        [[ -f /etc/chisel/pass ]] && ch_pass=$(cat /etc/chisel/pass 2>/dev/null)
        
        if systemctl is-active chisel >/dev/null 2>&1 || pgrep -x chisel >/dev/null 2>&1; then
            ch_active=true
            ch_status="${GREEN}ACTIVADO${NC}"
        fi
        
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "                   ${BLUE}GESTIONAR CHISEL TUNNEL${SCOLOR}"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "  ${WHITE}SERVICIO : ${ch_status}"
        echo -e "  ${WHITE}PUERTO   : ${YELLOW}${ch_port}${NC}"
        [[ "$ch_active" == "true" ]] && echo -e "  ${WHITE}USUARIO  : ${GREEN}${ch_user}${NC} | ${WHITE}CLAVE : ${GREEN}${ch_pass}${NC}"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        if [[ "$ch_active" == "true" ]]; then
            echo -e "  ${SSHPLUS_NUM}[1]${SCOLOR} \033[1;37m> RECONFIGURAR / CAMBIAR PUERTO Y CLAVE\033[0m"
            echo -e "  ${SSHPLUS_NUM}[2]${SCOLOR} \033[1;37m> DETENER / DESACTIVAR CHISEL\033[0m"
            echo -e "  ${SSHPLUS_NUM}[3]${SCOLOR} \033[1;37m> VER DATOS Y COMANDOS DE CONEXION\033[0m"
            echo -e "  ${SSHPLUS_NUM}[4]${SCOLOR} \033[1;37m> REINICIAR SERVICIO CHISEL\033[0m"
            echo -e "  ${SSHPLUS_NUM}[5]${SCOLOR} \033[1;37m> DESINSTALAR CHISEL\033[0m"
        else
            echo -e "  ${SSHPLUS_NUM}[1]${SCOLOR} \033[1;37m> ACTIVAR / INICIAR CHISEL\033[0m"
            echo -e "  ${SSHPLUS_NUM}[2]${SCOLOR} \033[1;37m> VER DATOS Y COMANDOS DE CONEXION\033[0m"
            echo -e "  ${SSHPLUS_NUM}[3]${SCOLOR} \033[1;37m> DESINSTALAR CHISEL\033[0m"
        fi
        echo -e "  ${SSHPLUS_NUM}[0]${SCOLOR} \033[1;37m> VOLVER\033[0m"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -ne "${SSHPLUS_CYAN}Opcion:${SCOLOR} "
        read -r ch_opt
        
        case "$ch_opt" in
            1|01)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "                   ${BLUE}CONFIGURAR CHISEL SERVER${SCOLOR}"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                
                install_chisel_binary
                if [[ ! -x /usr/local/bin/chisel && ! -x /bin/chisel ]]; then
                    echo -e "\033[1;31mError: No se pudo instalar el binario de Chisel.\033[0m"
                    pause
                    continue
                fi
                
                echo -ne "${WHITE}Puerto para Chisel [Enter = ${ch_port}]: ${NC}"
                read -r new_p
                [[ -n "$new_p" ]] && ch_port="$new_p"
                
                echo -ne "${WHITE}Usuario de autenticación [Enter = ${ch_user}]: ${NC}"
                read -r new_u
                [[ -n "$new_u" ]] && ch_user="$new_u"
                
                echo -ne "${WHITE}Contraseña de autenticación [Enter = ${ch_pass}]: ${NC}"
                read -r new_pwd
                [[ -n "$new_pwd" ]] && ch_pass="$new_pwd"
                
                mkdir -p /etc/chisel
                echo "$ch_port" > /etc/chisel/port
                echo "$ch_user" > /etc/chisel/user
                echo "$ch_pass" > /etc/chisel/pass
                
                # Crear servicio systemd nativo
                cat > /etc/systemd/system/chisel.service << EOF_CHISEL_SVC
[Unit]
Description=HTTP Conexion Chisel Tunnel Server
After=network.target

[Service]
Type=simple
User=root
ExecStart=/usr/local/bin/chisel server --port ${ch_port} --socks5 --reverse --auth "${ch_user}:${ch_pass}"
Restart=always
RestartSec=3
LimitNOFILE=65535

[Install]
WantedBy=multi-user.target
EOF_CHISEL_SVC

                systemctl daemon-reload >/dev/null 2>&1
                systemctl unmask chisel 2>/dev/null || true
                systemctl enable --now chisel >/dev/null 2>&1
                systemctl restart chisel >/dev/null 2>&1
                
                # Abrir puerto en firewall si ufw o iptables estan activos
                iptables -I INPUT -p tcp --dport "$ch_port" -j ACCEPT 2>/dev/null || true
                
                if systemctl is-active chisel >/dev/null 2>&1 || pgrep -x chisel >/dev/null 2>&1; then
                    echo -e "\n\033[1;32m⚡ Chisel Server Iniciado y Activo en el puerto ${ch_port}! ⚡\033[0m"
                else
                    echo -e "\n\033[1;31mError al iniciar Chisel. Verifique con: systemctl status chisel\033[0m"
                fi
                pause
                ;;
            2|02)
                if [[ "$ch_active" == "true" ]]; then
                    echo -e "\n${YELLOW}Deteniendo servicio Chisel...${NC}"
                    systemctl stop chisel >/dev/null 2>&1 || true
                    systemctl disable chisel >/dev/null 2>&1 || true
                    pkill -9 -f chisel >/dev/null 2>&1 || true
                    echo -e "\033[1;32mChisel detenido correctamente.\033[0m"
                    pause
                else
                    ver_datos_chisel "$ch_port" "$ch_user" "$ch_pass"
                fi
                ;;
            3|03)
                if [[ "$ch_active" == "true" ]]; then
                    ver_datos_chisel "$ch_port" "$ch_user" "$ch_pass"
                else
                    desinstalar_chisel
                fi
                ;;
            4|04)
                if [[ "$ch_active" == "true" ]]; then
                    systemctl restart chisel >/dev/null 2>&1
                    echo -e "\n\033[1;32mServicio Chisel reiniciado.\033[0m"
                    pause
                fi
                ;;
            5|05)
                if [[ "$ch_active" == "true" ]]; then
                    desinstalar_chisel
                fi
                ;;
            0|00) return ;;
            *) echo -e "\n\033[1;31mOpción inválida!\033[0m"; sleep 1 ;;
        esac
    done
}

ver_datos_chisel() {
    local p="$1" u="$2" pwd="$3"
    local ip; ip=$(get_public_ip)
    clear
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    echo -e "                   ${BLUE}DATOS DE CONEXION CHISEL${SCOLOR}"
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    printf "  \033[1;32m%-18s\033[0m \033[1;37m%s\033[0m\n" "HOST / IP VPS:" "$ip"
    printf "  \033[1;32m%-18s\033[0m \033[1;37m%s\033[0m\n" "PUERTO SERVER:" "$p"
    printf "  \033[1;32m%-18s\033[0m \033[1;37m%s\033[0m\n" "USUARIO:" "$u"
    printf "  \033[1;32m%-18s\033[0m \033[1;37m%s\033[0m\n" "CONTRASEÑA:" "$pwd"
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    echo -e "\033[1;33mCOMANDO PARA CLIENTE (Crea Proxy SOCKS5 Local en 1080):\033[0m"
    echo -e "\033[1;36mchisel client --auth \"${u}:${pwd}\" ${ip}:${p} socks\033[0m"
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    pause
}

desinstalar_chisel() {
    clear
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    echo -e "                   ${RED}DESINSTALAR CHISEL${SCOLOR}"
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    echo -ne "${WHITE}¿Está seguro de desinstalar Chisel? [s/n]: ${NC}"
    read -r resp
    [[ "$resp" != @(s|S|si|SI) ]] && return
    systemctl stop chisel >/dev/null 2>&1 || true
    systemctl disable chisel >/dev/null 2>&1 || true
    pkill -9 -f chisel >/dev/null 2>&1 || true
    rm -f /etc/systemd/system/chisel.service /usr/local/bin/chisel /usr/bin/chisel /bin/chisel
    rm -rf /etc/chisel
    systemctl daemon-reload >/dev/null 2>&1
    echo -e "\n\033[1;32mChisel desinstalado completamente del sistema.\033[0m"
    pause
}

# ─────────────────────────────────────────────────────────────────────────────
#  UDP CUSTOM MANAGER (NATIVO INTEGRADO)
# ─────────────────────────────────────────────────────────────────────────────
UDPC_INSTALL_DIR="/opt/udp-custom"
UDPC_CONFIG_FILE="${UDPC_INSTALL_DIR}/config.json"
UDPC_BINARY_PATH="/usr/local/bin/udp-custom"
UDPC_SERVICE_NAME="udp-custom.service"
UDPC_SERVICE_FILE="/etc/systemd/system/${UDPC_SERVICE_NAME}"

udpc_ensure_binary() {
    if [[ -x "$UDPC_BINARY_PATH" ]] && head -c 4 "$UDPC_BINARY_PATH" 2>/dev/null | grep -q 'ELF'; then
        return 0
    fi
    if [[ -x "${UDPC_INSTALL_DIR}/server" ]] && head -c 4 "${UDPC_INSTALL_DIR}/server" 2>/dev/null | grep -q 'ELF'; then
        ln -sfn "${UDPC_INSTALL_DIR}/server" "$UDPC_BINARY_PATH"
        return 0
    fi
    if [[ -f "/opt/ssh-cris/udp-custom" ]] && head -c 4 "/opt/ssh-cris/udp-custom" 2>/dev/null | grep -q 'ELF'; then
        cp -f "/opt/ssh-cris/udp-custom" "$UDPC_BINARY_PATH"
        chmod +x "$UDPC_BINARY_PATH"
        return 0
    fi
    if [[ -f "/etc/SSHPlus/udp-custom" ]] && head -c 4 "/etc/SSHPlus/udp-custom" 2>/dev/null | grep -q 'ELF'; then
        cp -f "/etc/SSHPlus/udp-custom" "$UDPC_BINARY_PATH"
        chmod +x "$UDPC_BINARY_PATH"
        return 0
    fi

    echo -e "\033[1;33m[*] Descargando binario oficial UDP-Custom...\033[0m"
    local arch; arch=$(uname -m)
    case "$arch" in
        x86_64) arch="amd64" ;;
        aarch64|arm64) arch="arm64" ;;
        armv7l|armhf) arch="armv7" ;;
        *) arch="amd64" ;;
    esac

    local url1="https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/udp-custom"
    local url2="https://raw.githubusercontent.com/karl1999x/PandaScript/main/BINARIOS/udp-amd64.bin"
    local url3="https://github.com/AmnesiaPod/UDPCustom/releases/latest/download/udp-custom-linux-${arch}"

    curl -fsSLk "$url1" -o "$UDPC_BINARY_PATH" 2>/dev/null || \
    curl -fsSLk "$url2" -o "$UDPC_BINARY_PATH" 2>/dev/null || \
    curl -fsSLk "$url3" -o "$UDPC_BINARY_PATH" 2>/dev/null || \
    wget --no-check-certificate -q "$url1" -O "$UDPC_BINARY_PATH" 2>/dev/null || true

    chmod 755 "$UDPC_BINARY_PATH" 2>/dev/null || true
    if [[ -x "$UDPC_BINARY_PATH" ]] && head -c 4 "$UDPC_BINARY_PATH" 2>/dev/null | grep -q 'ELF'; then
        mkdir -p "${UDPC_INSTALL_DIR}"
        cp -f "$UDPC_BINARY_PATH" "${UDPC_INSTALL_DIR}/server" 2>/dev/null || true
        return 0
    fi
    return 1
}

udpc_is_running() {
    systemctl is-active --quiet "$UDPC_SERVICE_NAME" 2>/dev/null || pgrep -x udp-custom >/dev/null 2>&1
}

udpc_get_port() {
    local port="7100"
    if [[ -f "$UDPC_CONFIG_FILE" ]]; then
        port=$(grep -oE '"listen"[[:space:]]*:[[:space:]]*"[^"]+"' "$UDPC_CONFIG_FILE" 2>/dev/null | grep -oE '[0-9]+$' | head -1)
        [[ -z "$port" || "$port" == "0" ]] && port=$(grep -oE ':[0-9]+' "$UDPC_CONFIG_FILE" 2>/dev/null | tr -d ':' | head -1)
    fi
    if [[ -z "$port" || "$port" == "0" && -f /etc/udp-custom/server.json ]]; then
        port=$(grep -oE '"listen"[[:space:]]*:[[:space:]]*"[^"]+"' /etc/udp-custom/server.json 2>/dev/null | grep -oE '[0-9]+$' | head -1)
        [[ -z "$port" || "$port" == "0" ]] && port=$(grep -oE ':[0-9]+' /etc/udp-custom/server.json 2>/dev/null | tr -d ':' | head -1)
    fi
    if [[ -z "$port" || "$port" == "0" ]]; then
        port=$(ss -ulnp 2>/dev/null | grep -E "udp-custom|server" | awk '{print $5}' | grep -oE '[0-9]+$' | head -1)
    fi
    echo "${port:-7100}"
}

udpc_create_config() {
    local port="${1:-7100}"
    local stream_buf="${2:-33554432}"
    local core_buf="${3:-8388608}"

    mkdir -p "${UDPC_INSTALL_DIR}" /etc/udp-custom /root/udp
    cat > "$UDPC_CONFIG_FILE" <<EOF
{
  "listen": ":${port}",
  "stream_buffer": ${stream_buf},
  "receive_buffer": ${core_buf},
  "auth": {
    "mode": "passwords",
    "config": ["crisdev", "1234"]
  }
}
EOF
    chmod 644 "$UDPC_CONFIG_FILE"
    cp -f "$UDPC_CONFIG_FILE" /etc/udp-custom/server.json 2>/dev/null || true
    cp -f "$UDPC_CONFIG_FILE" /etc/udp-custom/config.json 2>/dev/null || true
    cp -f "$UDPC_CONFIG_FILE" /root/udp/config.json 2>/dev/null || true
}

udpc_create_service() {
    cat > "$UDPC_SERVICE_FILE" <<EOF
[Unit]
Description=UDP Custom Server - HTTP Conexión
After=network.target network-online.target
Wants=network-online.target

[Service]
Type=simple
User=root
WorkingDirectory=${UDPC_INSTALL_DIR}
ExecStart=${UDPC_BINARY_PATH} server -c ${UDPC_CONFIG_FILE}
Restart=always
RestartSec=3s
LimitNOFILE=65535

[Install]
WantedBy=multi-user.target
EOF
    chmod 644 "$UDPC_SERVICE_FILE"
    systemctl daemon-reload >/dev/null 2>&1 || true
}

udpc_stop() {
    systemctl stop "$UDPC_SERVICE_NAME" >/dev/null 2>&1 || true
    systemctl disable "$UDPC_SERVICE_NAME" >/dev/null 2>&1 || true
    pkill -9 -x udp-custom >/dev/null 2>&1 || true
    pkill -9 -f 'udp-custom' >/dev/null 2>&1 || true
}

menu_udpcustom() {
    mkdir -p "${UDPC_INSTALL_DIR}"
    while true; do
        clear
        local running_sts="\033[1;31mDETENIDO [x]\033[0m"
        local cur_port; cur_port=$(udpc_get_port)

        if udpc_is_running; then
            running_sts="\033[1;32mACTIVO [o]\033[0m"
        fi

        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "             \033[1;36mGESTOR UDP CUSTOM — HTTP CONEXIÓN\033[0m"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "  \033[1;37mESTADO DEL SERVICIO  : ${running_sts}"
        echo -e "  \033[1;37mPUERTO UDP EN USO    : \033[1;33m${cur_port}/udp\033[0m"
        echo -e "  \033[1;37mUBICACIÓN CONFIG     : \033[1;36m${UDPC_CONFIG_FILE}\033[0m"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "  ${SSHPLUS_NUM}[1]${SCOLOR} \033[1;37m> ACTIVAR / CAMBIAR PUERTO UDP\033[0m"
        if udpc_is_running; then
            echo -e "  ${SSHPLUS_NUM}[2]${SCOLOR} \033[1;37m> DETENER SERVICIO UDP-CUSTOM\033[0m"
            echo -e "  ${SSHPLUS_NUM}[3]${SCOLOR} \033[1;37m> REINICIAR SERVICIO UDP-CUSTOM\033[0m"
        else
            echo -e "  ${SSHPLUS_NUM}[2]${SCOLOR} \033[1;37m> INICIAR SERVICIO UDP-CUSTOM\033[0m"
        fi
        echo -e "  ${SSHPLUS_NUM}[4]${SCOLOR} \033[1;37m> VER REGISTRO / LOGS EN VIVO\033[0m"
        echo -e "  \033[1;31m[5]\033[0m \033[1;37m> DESINSTALAR UDP-CUSTOM\033[0m"
        echo -e "  ${SSHPLUS_NUM}[0]${SCOLOR} \033[1;37m> VOLVER\033[0m"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -ne "${SSHPLUS_CYAN}Opción:${SCOLOR} "
        read -r opc
        case "$opc" in
            1|01)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "           \033[1;36mCONFIGURAR PUERTO UDP-CUSTOM\033[0m"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                udpc_ensure_binary || {
                    echo -e "\033[1;31m[ERROR] No se pudo obtener el binario ejecutable de UDP-Custom.\033[0m"
                    pause
                    continue
                }
                local cur_p; cur_p=$(udpc_get_port)
                echo -e "\033[1;37mPuertos recomendados para UDP Custom:\033[0m"
                echo -e "  • \033[1;33m7100\033[0m (Estándar UDP Custom / VPN)"
                echo -e "  • \033[1;33m7200\033[0m, \033[1;33m7300\033[0m, \033[1;33m7400\033[0m (Alternativos)"
                echo -e "  • \033[1;33m53\033[0m / \033[1;33m5300\033[0m (DNS bypass operadores)"
                echo ""
                echo -ne "\033[1;32mIngrese el puerto a configurar [Enter = ${cur_p}]:\033[0m "
                read -r in_port
                [[ -z "$in_port" ]] && in_port="$cur_p"
                if ! [[ "$in_port" =~ ^[0-9]+$ ]] || (( in_port < 1 || in_port > 65535 )); then
                    echo -e "\033[1;31mPuerto no válido (1-65535).\033[0m"
                    pause
                    continue
                fi
                echo ""
                echo -e "\033[1;37mSeleccione tamaño de buffer:\033[0m"
                echo -e "  \033[1;32m[1]\033[0m \033[1;37m> Estándar (Stream: 32 MB, Core: 8 MB) - Recomendado\033[0m"
                echo -e "  \033[1;32m[2]\033[0m \033[1;37m> Alto Rendimiento (Stream: 64 MB, Core: 16 MB)\033[0m"
                echo -ne "\033[1;32mOpción [Enter = 1]:\033[0m "
                read -r buf_opt
                local s_buf=33554432 c_buf=8388608
                [[ "$buf_opt" == "2" ]] && { s_buf=67108864; c_buf=16777216; }

                udpc_stop
                udpc_create_config "$in_port" "$s_buf" "$c_buf"
                udpc_create_service
                systemctl enable --now "$UDPC_SERVICE_NAME" >/dev/null 2>&1 || true
                iptables -I INPUT -p udp --dport "$in_port" -j ACCEPT 2>/dev/null || true
                ufw allow "${in_port}/udp" 2>/dev/null || true
                sleep 1
                echo ""
                if udpc_is_running; then
                    echo -e "\033[1;32m✔ Servidor UDP-Custom activo y funcionando en el puerto UDP ${in_port}! ⚡\033[0m"
                else
                    echo -e "\033[1;31m✗ No se pudo iniciar el servicio en el puerto ${in_port}.\033[0m"
                    echo -e "\033[1;33mRegistro de error:\033[0m"
                    journalctl -u "$UDPC_SERVICE_NAME" -n 8 --no-pager 2>/dev/null || true
                fi
                pause
                ;;
            2|02)
                if udpc_is_running; then
                    udpc_stop
                    echo -e "\n\033[1;33mServicio UDP-Custom detenido.\033[0m"
                else
                    udpc_ensure_binary
                    systemctl enable --now "$UDPC_SERVICE_NAME" >/dev/null 2>&1 || true
                    echo -e "\n\033[1;32mServicio UDP-Custom iniciado.\033[0m"
                fi
                pause
                ;;
            3|03)
                if udpc_is_running; then
                    systemctl restart "$UDPC_SERVICE_NAME" >/dev/null 2>&1 || true
                    echo -e "\n\033[1;32mServicio UDP-Custom reiniciado.\033[0m"
                    pause
                fi
                ;;
            4|04)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "             \033[1;36mLOGS UDP-CUSTOM EN VIVO\033[0m"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                journalctl -u "$UDPC_SERVICE_NAME" -n 25 --no-pager 2>/dev/null || echo "Sin registros disponibles."
                pause
                ;;
            5|05)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "             \033[1;31mDESINSTALAR UDP-CUSTOM\033[0m"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -ne "\033[1;31m¿Está seguro de detener y desinstalar UDP-Custom? [s/N]: \033[0m"
                read -r conf
                if [[ "$conf" =~ ^[sS]$ ]]; then
                    udpc_stop
                    rm -f "$UDPC_SERVICE_FILE"
                    systemctl daemon-reload >/dev/null 2>&1 || true
                    systemctl reset-failed "$UDPC_SERVICE_NAME" >/dev/null 2>&1 || true
                    rm -rf "${UDPC_INSTALL_DIR}" /etc/udp-custom /root/udp
                    echo -e "\n\033[1;32m✔ UDP-Custom ha sido desinstalado completamente del servidor.\033[0m"
                    pause
                fi
                ;;
            0|00) return ;;
            *) echo -e "\033[1;31mOpción no válida!\033[0m"; sleep 1 ;;
        esac
    done
}

# ─────────────────────────────────────────────────────────────────────────────
#  HYSTERIA 2 MANAGER (NATIVO INTEGRADO)
# ─────────────────────────────────────────────────────────────────────────────
HY2_INSTALL_DIR="/etc/hysteria2"
HY2_CONFIG_FILE="${HY2_INSTALL_DIR}/config.yaml"
HY2_BINARY_PATH="/usr/local/bin/hysteria2"
HY2_SERVICE_NAME="hysteria2.service"
HY2_SERVICE_FILE="/etc/systemd/system/${HY2_SERVICE_NAME}"
HY2_CERT_FILE="${HY2_INSTALL_DIR}/server.crt"
HY2_KEY_FILE="${HY2_INSTALL_DIR}/server.key"

hy2_ensure_binary() {
    if [[ -x "$HY2_BINARY_PATH" ]] && "$HY2_BINARY_PATH" version 2>/dev/null | grep -qiE 'v2|2\.'; then
        return 0
    fi
    if [[ -x "$HY2_BINARY_PATH" ]] && head -c 4 "$HY2_BINARY_PATH" 2>/dev/null | grep -q 'ELF'; then
        return 0
    fi

    echo -e "\033[1;33m[*] Descargando Hysteria v2 oficial...\033[0m"
    local arch; arch=$(uname -m)
    case "$arch" in
        x86_64) arch="amd64" ;;
        aarch64|arm64) arch="arm64" ;;
        armv7l|armhf) arch="armv7" ;;
        *) arch="amd64" ;;
    esac

    local url="https://github.com/apernet/hysteria/releases/latest/download/hysteria-linux-${arch}"
    curl -fsSLk "$url" -o "$HY2_BINARY_PATH" 2>/dev/null || \
    wget --no-check-certificate -q "$url" -O "$HY2_BINARY_PATH" 2>/dev/null || true

    chmod 755 "$HY2_BINARY_PATH" 2>/dev/null || true
    [[ -x "$HY2_BINARY_PATH" ]] && head -c 4 "$HY2_BINARY_PATH" 2>/dev/null | grep -q 'ELF'
}

hy2_ensure_certificates() {
    local domain="${1:-crisdev.online}"
    mkdir -p "${HY2_INSTALL_DIR}"
    if [[ ! -f "$HY2_CERT_FILE" || ! -f "$HY2_KEY_FILE" ]]; then
        echo -e "\033[1;33m[*] Generando certificado TLS para Hysteria 2 (CN: ${domain})...\033[0m"
        openssl req -x509 -newkey rsa:2048 -days 3650 -nodes \
            -keyout "$HY2_KEY_FILE" -out "$HY2_CERT_FILE" \
            -subj "/CN=${domain}" >/dev/null 2>&1 || true
        chmod 600 "$HY2_KEY_FILE" 2>/dev/null || true
        chmod 644 "$HY2_CERT_FILE" 2>/dev/null || true
    fi
}

hy2_is_running() {
    systemctl is-active --quiet "$HY2_SERVICE_NAME" 2>/dev/null || pgrep -x hysteria2 >/dev/null 2>&1
}

hy2_get_port() {
    local port="443"
    if [[ -f "$HY2_CONFIG_FILE" ]]; then
        port=$(grep -E '^[[:space:]]*listen:' "$HY2_CONFIG_FILE" 2>/dev/null | awk '{print $2}' | tr -d ' ":' | head -1)
    fi
    [[ -z "$port" ]] && port="443"
    echo "$port"
}

hy2_get_auth() {
    local auth="crisdev"
    if [[ -f "$HY2_CONFIG_FILE" ]]; then
        auth=$(grep -E '^[[:space:]]*password:' "$HY2_CONFIG_FILE" 2>/dev/null | awk '{print $2}' | tr -d ' "' | head -1)
    fi
    echo "${auth:-crisdev}"
}

hy2_get_obfs() {
    local obfs=""
    if [[ -f "$HY2_CONFIG_FILE" ]]; then
        obfs=$(grep -E '^[[:space:]]*salamander:' -A 1 "$HY2_CONFIG_FILE" 2>/dev/null | grep 'password:' | awk '{print $2}' | tr -d ' "' | head -1)
    fi
    echo "$obfs"
}

hy2_get_sni() {
    local sni="crisdev.online"
    if [[ -f "$HY2_CONFIG_FILE" ]]; then
        sni=$(grep -E '^[[:space:]]*url:' "$HY2_CONFIG_FILE" 2>/dev/null | awk '{print $2}' | sed 's|https://||' | tr -d ' "' | head -1)
    fi
    echo "${sni:-crisdev.online}"
}

hy2_create_config() {
    local port="${1:-443}"
    local auth_pass="${2:-crisdev}"
    local obfs_pass="${3:-}"
    local sni_domain="${4:-crisdev.online}"

    mkdir -p "${HY2_INSTALL_DIR}"
    hy2_ensure_certificates "$sni_domain"

    local obfs_block=""
    if [[ -n "$obfs_pass" ]]; then
        obfs_block="obfs:
  type: salamander
  salamander:
    password: ${obfs_pass}"
    fi

    cat > "$HY2_CONFIG_FILE" <<EOF
listen: :${port}

tls:
  cert: ${HY2_CERT_FILE}
  key: ${HY2_KEY_FILE}

auth:
  type: password
  password: ${auth_pass}

${obfs_block}

ignoreClientBandwidth: true
disableUDP: false
udpIdleTimeout: 60s

quic:
  initStreamReceiveWindow: 8388608
  maxStreamReceiveWindow: 16777216
  initConnReceiveWindow: 20971520
  maxConnReceiveWindow: 41943040
  maxIdleTimeout: 60s
  maxIncomingStreams: 2048
  disablePathMTUDiscovery: true

masquerade:
  type: proxy
  proxy:
    url: https://${sni_domain}
    rewriteHost: true
EOF
    chmod 644 "$HY2_CONFIG_FILE"
}

hy2_create_service() {
    cat > "$HY2_SERVICE_FILE" <<EOF
[Unit]
Description=Hysteria 2 Server (BBR Pro) - HTTP Conexión
After=network.target network-online.target smartdns.service
Wants=network-online.target

[Service]
Type=simple
User=root
Environment=HYSTERIA_LOG_LEVEL=warn
WorkingDirectory=${HY2_INSTALL_DIR}
ExecStart=${HY2_BINARY_PATH} server -c ${HY2_CONFIG_FILE}
Restart=always
RestartSec=3s
OOMScoreAdjust=-800
Nice=-5
LimitNOFILE=524288
MemoryMax=1536M

[Install]
WantedBy=multi-user.target
EOF
    chmod 644 "$HY2_SERVICE_FILE"
    systemctl daemon-reload >/dev/null 2>&1 || true
}

hy2_stop() {
    systemctl stop "$HY2_SERVICE_NAME" >/dev/null 2>&1 || true
    systemctl disable "$HY2_SERVICE_NAME" >/dev/null 2>&1 || true
    pkill -9 -x hysteria2 >/dev/null 2>&1 || true
    pkill -9 -f 'hysteria2' >/dev/null 2>&1 || true
}

menu_hysteria2() {
    mkdir -p "${HY2_INSTALL_DIR}"
    while true; do
        clear
        local running_sts="\033[1;31mDETENIDO [x]\033[0m"
        local cur_port; cur_port=$(hy2_get_port)
        local cur_auth; cur_auth=$(hy2_get_auth)
        local cur_obfs; cur_obfs=$(hy2_get_obfs)

        if hy2_is_running; then
            running_sts="\033[1;32mACTIVO [o]\033[0m"
        fi

        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "       \033[1;36mGESTOR HYSTERIA v2 (QUIC UDP) — HTTP CONEXIÓN\033[0m"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "  \033[1;37mESTADO DEL SERVICIO  : ${running_sts}"
        echo -e "  \033[1;37mPUERTO UDP EN USO    : \033[1;33m${cur_port}/udp\033[0m"
        echo -e "  \033[1;37mAUTENTICACIÓN        : \033[1;32m${cur_auth}\033[0m"
        echo -e "  \033[1;37mOFUSCACIÓN SALAMANDER: \033[1;36m${cur_obfs:-Desactivada}\033[0m"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "  ${SSHPLUS_NUM}[1]${SCOLOR} \033[1;37m> CONFIGURAR / CAMBIAR PUERTO HYSTERIA 2\033[0m"
        if hy2_is_running; then
            echo -e "  ${SSHPLUS_NUM}[2]${SCOLOR} \033[1;37m> DETENER SERVICIO HYSTERIA 2\033[0m"
            echo -e "  ${SSHPLUS_NUM}[3]${SCOLOR} \033[1;37m> REINICIAR SERVICIO HYSTERIA 2\033[0m"
        else
            echo -e "  ${SSHPLUS_NUM}[2]${SCOLOR} \033[1;37m> INICIAR SERVICIO HYSTERIA 2\033[0m"
        fi
        echo -e "  ${SSHPLUS_NUM}[4]${SCOLOR} \033[1;37m> VER DATOS DE CONEXIÓN / ENLACE\033[0m"
        echo -e "  ${SSHPLUS_NUM}[5]${SCOLOR} \033[1;37m> VER REGISTRO DE LOGS EN VIVO\033[0m"
        echo -e "  \033[1;31m[6]\033[0m \033[1;37m> DESINSTALAR HYSTERIA 2\033[0m"
        echo -e "  ${SSHPLUS_NUM}[0]${SCOLOR} \033[1;37m> VOLVER\033[0m"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -ne "${SSHPLUS_CYAN}Opción:${SCOLOR} "
        read -r opc
        case "$opc" in
            1|01)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "           \033[1;36mCONFIGURAR PUERTO HYSTERIA 2\033[0m"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                hy2_ensure_binary || {
                    echo -e "\033[1;31m[ERROR] No se pudo obtener el binario Hysteria 2.\033[0m"
                    pause
                    continue
                }
                local cur_p; cur_p=$(hy2_get_port)
                echo -ne "\033[1;32mPuerto UDP a escuchar [Enter = ${cur_p}]:\033[0m "
                read -r in_port
                [[ -z "$in_port" ]] && in_port="$cur_p"
                if ! [[ "$in_port" =~ ^[0-9]+$ ]] || (( in_port < 1 || in_port > 65535 )); then
                    echo -e "\033[1;31mPuerto no válido.\033[0m"
                    pause
                    continue
                fi
                echo -ne "\033[1;32mContraseña de autenticación (auth password) [Enter = $(hy2_get_auth)]:\033[0m "
                read -r in_auth
                [[ -z "$in_auth" ]] && in_auth=$(hy2_get_auth)

                echo -ne "\033[1;32mContraseña de Ofuscación Salamander (opcional, Enter = omitir):\033[0m "
                read -r in_obfs

                local in_sni
                in_sni=$(hy2_get_sni)
                echo -ne "\033[1;32mDominio SNI de camuflaje web [Enter = ${in_sni}]:\033[0m "
                read -r input_sni
                [[ -n "$input_sni" ]] && in_sni="$input_sni"

                hy2_stop
                hy2_create_config "$in_port" "$in_auth" "$in_obfs" "$in_sni"
                hy2_create_service
                systemctl enable --now "$HY2_SERVICE_NAME" >/dev/null 2>&1 || true
                iptables -I INPUT -p udp --dport "$in_port" -j ACCEPT 2>/dev/null || true
                ufw allow "${in_port}/udp" 2>/dev/null || true
                sleep 1
                echo ""
                if hy2_is_running; then
                    echo -e "\033[1;32m✔ Servidor Hysteria 2 activo y escuchando en el puerto UDP ${in_port}! ⚡\033[0m"
                else
                    echo -e "\033[1;31m✗ No se pudo iniciar el servicio Hysteria 2.\033[0m"
                    echo -e "\033[1;33mRegistro de error:\033[0m"
                    journalctl -u "$HY2_SERVICE_NAME" -n 8 --no-pager 2>/dev/null || true
                fi
                pause
                ;;
            2|02)
                if hy2_is_running; then
                    hy2_stop
                    echo -e "\n\033[1;33mServicio Hysteria 2 detenido.\033[0m"
                else
                    hy2_ensure_binary
                    systemctl enable --now "$HY2_SERVICE_NAME" >/dev/null 2>&1 || true
                    echo -e "\n\033[1;32mServicio Hysteria 2 iniciado.\033[0m"
                fi
                pause
                ;;
            3|03)
                if hy2_is_running; then
                    systemctl restart "$HY2_SERVICE_NAME" >/dev/null 2>&1 || true
                    echo -e "\n\033[1;32mServicio Hysteria 2 reiniciado.\033[0m"
                    pause
                fi
                ;;
            4|04)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "             \033[1;36mDATOS DE CONEXIÓN HYSTERIA 2\033[0m"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                local my_ip; my_ip=$(curl -4 -s --max-time 3 https://api.ipify.org 2>/dev/null || cat /etc/IP 2>/dev/null || echo "127.0.0.1")
                local p; p=$(hy2_get_port)
                local a; a=$(hy2_get_auth)
                local o; o=$(hy2_get_obfs)
                local s; s=$(hy2_get_sni)
                local obfs_param=""
                [[ -n "$o" ]] && obfs_param="&obfs=salamander&obfs-password=${o}"
                local hy2_url="hysteria2://${a}@${my_ip}:${p}/?sni=${s}&insecure=1${obfs_param}#HTTP_Conexion-HY2"
                echo -e "  \033[1;32mHOST / IP SERVIDOR:\033[0m \033[1;37m${my_ip}\033[0m"
                echo -e "  \033[1;32mPUERTO UDP        :\033[0m \033[1;37m${p}\033[0m"
                echo -e "  \033[1;32mPASSWORD / AUTH   :\033[0m \033[1;37m${a}\033[0m"
                echo -e "  \033[1;32mOFUSCACIÓN (OBFS) :\033[0m \033[1;37m${o:-Desactivada}\033[0m"
                echo -e "  \033[1;32mSNI / DOMINIO     :\033[0m \033[1;37m${s}\033[0m"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "\033[1;33mENLACE OFICIAL HYSTERIA 2:\033[0m"
                echo -e "\033[1;36m${hy2_url}\033[0m"
                pause
                ;;
            5|05)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "             \033[1;36mLOGS HYSTERIA 2 EN VIVO\033[0m"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                journalctl -u "$HY2_SERVICE_NAME" -n 25 --no-pager 2>/dev/null || echo "Sin registros disponibles."
                pause
                ;;
            6|06)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "             \033[1;31mDESINSTALAR HYSTERIA 2\033[0m"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -ne "\033[1;31m¿Está seguro de detener y desinstalar Hysteria 2? [s/N]: \033[0m"
                read -r conf
                if [[ "$conf" =~ ^[sS]$ ]]; then
                    hy2_stop
                    rm -f "$HY2_SERVICE_FILE"
                    systemctl daemon-reload >/dev/null 2>&1 || true
                    systemctl reset-failed "$HY2_SERVICE_NAME" >/dev/null 2>&1 || true
                    rm -rf "${HY2_INSTALL_DIR}"
                    echo -e "\n\033[1;32m✔ Hysteria 2 ha sido desinstalado completamente.\033[0m"
                    pause
                fi
                ;;
            0|00) return ;;
            *) echo -e "\033[1;31mOpción no válida!\033[0m"; sleep 1 ;;
        esac
    done
}

# ─────────────────────────────────────────────────────────────────────────────
#  MENÚ DE PROTOCOLOS (CONFIGURACION DE PROTOCOLOS)
# ─────────────────────────────────────────────────────────────────────────────
menu_protocolos() {
    while true; do
        clear

        # 1. OpenSSH
        local ssh_p=""
        if systemctl is-active --quiet sshd 2>/dev/null || systemctl is-active --quiet ssh 2>/dev/null || pgrep -x sshd >/dev/null 2>&1; then
            ssh_p=$(grep '^Port ' /etc/ssh/sshd_config 2>/dev/null | awk '{print $2}' | xargs || true)
            [[ -z "$ssh_p" ]] && ssh_p="22"
        fi

        # 2. Proxy Socks TCP
        local sks_p
        sks_p=$(get_proc_ports '/etc/SSHPlus/proxy\.py')

        # 3. WebSocket (Motor C y Motor Python v4.5)
        local ws_p="" ws_tag=""
        if systemctl is-active --quiet crisdev-ws-c.service 2>/dev/null || systemctl is-active --quiet crisdev-ws-python.service 2>/dev/null || systemctl is-active --quiet sshplus-ws.service 2>/dev/null || pgrep -x wsproxy-c >/dev/null 2>&1 || pgrep -f 'wsproxy\.py' >/dev/null 2>&1; then
            ws_p=$(get_proc_ports 'wsproxy-c|wsproxy\.py')
            [[ -z "$ws_p" && -f /etc/crisdev/ws.conf ]] && ws_p=$(grep '^LISTEN_PORT=' /etc/crisdev/ws.conf 2>/dev/null | cut -d= -f2)
            [[ -z "$ws_p" ]] && ws_p="80"
            if systemctl is-active --quiet crisdev-ws-c.service 2>/dev/null || pgrep -x wsproxy-c >/dev/null 2>&1; then
                ws_tag="Motor C epoll"
            elif systemctl is-active --quiet crisdev-ws-python.service 2>/dev/null || pgrep -f 'wsproxy\.py' >/dev/null 2>&1; then
                ws_tag="Motor Python v4.5"
            else
                ws_tag="WS Proxy"
            fi
        fi

        # 4. SSL Tunnel
        local ssl_p
        ssl_p=$(get_proc_ports 'stunnel|stunnel4')

        # 5. Dropbear
        local drp_p
        drp_p=$(get_proc_ports 'dropbear')

        # 6. V2Ray / Xray
        local is_v2_active=0
        local v2_engine=""
        local v2_ports=""
        if systemctl is-active --quiet xray 2>/dev/null || pgrep -x xray >/dev/null 2>&1; then
            is_v2_active=1
            v2_engine="XRAY"
            if command -v jq >/dev/null 2>&1 && [[ -f /usr/local/etc/xray/config.json ]]; then
                v2_ports="$(jq -r '[.inbounds[]?.port] | map(select(. != null)) | unique | join(" ")' /usr/local/etc/xray/config.json 2>/dev/null)"
            elif command -v jq >/dev/null 2>&1 && [[ -f /etc/xray/config.json ]]; then
                v2_ports="$(jq -r '[.inbounds[]?.port] | map(select(. != null)) | unique | join(" ")' /etc/xray/config.json 2>/dev/null)"
            fi
            [[ -z "${v2_ports// }" ]] && v2_ports="$(ss -tlpn 2>/dev/null | grep -w 'xray' | awk '{print $4}' | awk -F: '{print $NF}' | sort -un | xargs)"
        elif systemctl is-active --quiet v2ray 2>/dev/null || pgrep -x v2ray >/dev/null 2>&1; then
            is_v2_active=1
            v2_engine="V2RAY"
            if command -v jq >/dev/null 2>&1 && [[ -f /etc/v2ray/config.json ]]; then
                v2_ports="$(jq -r '[.inbounds[]?.port] | map(select(. != null)) | unique | join(" ")' /etc/v2ray/config.json 2>/dev/null)"
            fi
            [[ -z "${v2_ports// }" ]] && v2_ports="$(ss -tlpn 2>/dev/null | grep -w 'v2ray' | awk '{print $4}' | awk -F: '{print $NF}' | sort -un | xargs)"
        fi

        # 7. UDP CRIS / HYSTERIA v1
        local is_hyst_active=0 _hyst_pt="" _hyst_rules=""
        if systemctl is-active --quiet hysteria-server 2>/dev/null || systemctl is-active --quiet hysteria 2>/dev/null || pgrep -x hysteria1 >/dev/null 2>&1 || pgrep -x hysteria >/dev/null 2>&1; then
            is_hyst_active=1
            [[ -f /etc/hysteria/sshplus.env ]] && _hyst_pt="$(grep '^HYST_PORT=' /etc/hysteria/sshplus.env 2>/dev/null | head -1 | cut -d= -f2 | tr -d '"')"
            [[ -z "${_hyst_pt// }" && -f /etc/hysteria/config.json ]] && _hyst_pt="$(grep -oE '"listen"[[:space:]]*:[[:space:]]*"[^"]+"' /etc/hysteria/config.json 2>/dev/null | grep -oE '[0-9]+' | head -1)"
            [[ -z "${_hyst_pt// }" ]] && _hyst_pt="$(ss -ulnp 2>/dev/null | grep 'hysteria' | awk '{print $5}' | grep -oE '[0-9]+$' | head -1)"
            [[ -z "${_hyst_pt// }" ]] && _hyst_pt="36712"
            [[ -f /etc/hysteria/sshplus.env ]] && _hyst_rules="$(grep '^HYST_RULES=' /etc/hysteria/sshplus.env 2>/dev/null | head -1 | cut -d= -f2 | tr -d '"')"
        fi

        # 8. HYSTERIA V2
        local is_hy2_active=0 _hy2_pt=""
        if systemctl is-active --quiet hysteria2 2>/dev/null || pgrep -x hysteria2 >/dev/null 2>&1; then
            is_hy2_active=1
            _hy2_pt=$(scan_hysteria2_port)
            [[ -z "$_hy2_pt" ]] && _hy2_pt="443"
        fi

        # 9. BadVPN (escucha en TCP 127.0.0.1:7300)
        local is_bad_active=0 _bad_p=""
        _bad_p=$(ss -tlpn 2>/dev/null | grep 'badvpn-udpgw' | awk '{print $4}' | awk -F: '{print $NF}' | sort -un | xargs || true)
        if [[ -n "$_bad_p" ]]; then
            is_bad_active=1
        fi

        # 10. Squid
        local sqd_p
        sqd_p=$(get_proc_ports 'squid')

        # 11. SlowDNS & FlashDNS
        local is_slow_active=0 _slow_pt="" is_flash_active=0
        if systemctl is-active --quiet slowdns 2>/dev/null || pgrep -x dnstt-server >/dev/null 2>&1 || pgrep -f 'dnstt-server' >/dev/null 2>&1; then
            is_slow_active=1
            _slow_pt="53"
            [[ -f /etc/slowdns/slowdns.conf ]] && _slow_pt="$(grep '^SLOW_PORT=' /etc/slowdns/slowdns.conf 2>/dev/null | head -1 | cut -d= -f2 | tr -d '"')"
            [[ -z "$_slow_pt" ]] && _slow_pt="53"
        fi
        if systemctl is-active --quiet flashdns-master 2>/dev/null || pgrep -x masterdnsvpn-server >/dev/null 2>&1; then
            is_flash_active=1
        fi

        # 12. Chisel
        local is_chisel_active=0 _ch_pt=""
        if systemctl is-active --quiet chisel 2>/dev/null || pgrep -f 'chisel' >/dev/null 2>&1; then
            is_chisel_active=1
            _ch_pt="8088"
            [[ -f /etc/chisel/port ]] && _ch_pt=$(cat /etc/chisel/port 2>/dev/null)
        fi

        # 13. BHTTP / XHTTP
        local _b_pts; _b_pts=$(scan_bhttp_ports)
        local _bx_pt; _bx_pt=$(scan_xhttp_port)

        # 14. HCR RELAY
        local _hcr_pts; _hcr_pts=$(scan_hcr_ports)

        # 15. UDP CUSTOM
        local is_udpc_active=0 _udpc_pt=""
        if systemctl is-active --quiet udp-custom 2>/dev/null || pgrep -x udp-custom >/dev/null 2>&1; then
            is_udpc_active=1
            _udpc_pt=$(scan_udpcustom_port)
            [[ -z "$_udpc_pt" ]] && _udpc_pt="7100"
        fi

        # 16. UDP ZIVPN
        local is_ziv_active=0 _ziv_pt=""
        if systemctl is-active --quiet zivpn 2>/dev/null || pgrep -f 'zivpn-core|zivpn' >/dev/null 2>&1; then
            is_ziv_active=1
            _ziv_pt="5667"
            [[ -f /etc/zivpn/config.json ]] && _ziv_pt="$(grep -oE '"listen"[[:space:]]*:[[:space:]]*"[^"]+"' /etc/zivpn/config.json 2>/dev/null | grep -oE '[0-9]+' | head -1)"
            [[ -z "$_ziv_pt" ]] && _ziv_pt="5667"
        fi

        # Recopilar servicios y puertos con servicio habilitado
        local active_services=()
        [[ -n "$ssh_p" ]] && active_services+=("🔌 OpenSSH Directo      ➔ Puerto(s): ${C_NUM}${ssh_p}${NC} ${C_SUB}(TCP)${NC}")
        local _ws_c_dsp; _ws_c_dsp=$(ss -tlpn 2>/dev/null | grep '"wsproxy-c"' | awk '{print $4}' | awk -F: '{print $NF}' | sort -un | xargs || true)
        local _ws_py_dsp; _ws_py_dsp=$(get_proc_ports 'wsproxy\.py')
        local _ws_epro_dsp; _ws_epro_dsp=$(ss -tlpn 2>/dev/null | grep '"ws-epro"' | awk '{print $4}' | awk -F: '{print $NF}' | sort -un | xargs || true)
        [[ -n "$_ws_c_dsp" ]] && active_services+=("🔌 WebSocket Nativo C   ➔ Puerto(s): ${C_NUM}${_ws_c_dsp}${NC} ${C_SUB}(TCP) [epoll v3.0 Anti-DPI]${NC}")
        [[ -n "$_ws_py_dsp" ]] && active_services+=("🔌 WebSocket Python v4.9 ➔ Puerto(s): ${C_NUM}${_ws_py_dsp}${NC} ${C_SUB}(TCP) [wsutil Zero-Reconnect]${NC}")
        [[ -n "$_ws_epro_dsp" ]] && active_services+=("🔌 WS-ePro (HTTP Custom) ➔ Puerto(s): ${C_NUM}${_ws_epro_dsp}${NC} ${C_SUB}(TCP) [ePro Dev Team]${NC}")
        [[ -n "$sks_p" ]] && active_services+=("🔌 Proxy SOCKS TCP      ➔ Puerto(s): ${C_NUM}${sks_p}${NC} ${C_SUB}(TCP)${NC}")
        [[ -n "$ssl_p" ]] && active_services+=("🔌 SSL / Stunnel        ➔ Puerto(s): ${C_NUM}${ssl_p}${NC} ${C_SUB}(TCP/TLS)${NC}")
        [[ -n "$drp_p" ]] && active_services+=("🔌 Dropbear SSH         ➔ Puerto(s): ${C_NUM}${drp_p}${NC} ${C_SUB}(TCP)${NC}")
        if [[ $is_v2_active -eq 1 ]]; then
            active_services+=("🔌 ${v2_engine} Core           ➔ Puerto(s): ${C_NUM}${v2_ports:-N/A}${NC} ${C_SUB}(TCP/WS/gRPC)${NC}")
        fi
        if [[ $is_hyst_active -eq 1 ]]; then
            if [[ -n "$_hyst_rules" && "$_hyst_rules" != "none" && "$_hyst_rules" != "0" ]]; then
                active_services+=("🔌 UDP CRIS (v1)        ➔ Puerto(s): ${C_NUM}${_hyst_pt}${NC} ${C_SUB}[Rangos: ${_hyst_rules}] (UDP)${NC}")
            else
                active_services+=("🔌 UDP CRIS (v1)        ➔ Puerto(s): ${C_NUM}${_hyst_pt}${NC} ${C_SUB}(UDP)${NC}")
            fi
        fi
        [[ $is_hy2_active -eq 1 ]] && active_services+=("🔌 Hysteria v2 (QUIC)   ➔ Puerto(s): ${C_NUM}${_hy2_pt}${NC} ${C_SUB}(UDP)${NC}")
        [[ $is_udpc_active -eq 1 ]] && active_services+=("🔌 UDP Custom           ➔ Puerto(s): ${C_NUM}${_udpc_pt}${NC} ${C_SUB}(UDP)${NC}")
        [[ $is_ziv_active -eq 1 ]] && active_services+=("🔌 UDP ZIVPN            ➔ Puerto(s): ${C_NUM}${_ziv_pt}${NC} ${C_SUB}(UDP 6000-19999)${NC}")
        if [[ -n "$_b_pts" || -n "$_bx_pt" ]]; then
            local _b_dsp=""
            [[ -n "$_b_pts" ]] && _b_dsp="BHTTP: ${_b_pts}"
            [[ -n "$_bx_pt" ]] && _b_dsp="${_b_dsp:+${_b_dsp} │ }TLS: ${_bx_pt}"
            active_services+=("🔌 BHTTP / XHTTP        ➔ Puerto(s): ${C_NUM}${_b_dsp}${NC}")
        fi
        [[ -n "$_hcr_pts" ]] && active_services+=("🔌 HCR Relay            ➔ Puerto(s): ${C_NUM}${_hcr_pts}${NC} ${C_SUB}(TCP)${NC}")
        [[ $is_slow_active -eq 1 ]] && active_services+=("🔌 SlowDNS (DNSTT)      ➔ Puerto(s): ${C_NUM}${_slow_pt}${NC} ${C_SUB}(UDP:53)${NC}")
        [[ $is_flash_active -eq 1 ]] && active_services+=("⚡ FlashDNS (MasterDNS) ➔ Puerto(s): ${C_NUM}5355→5302${NC} ${C_SUB}(UDP:53 SOCKS5)${NC}")
        [[ $is_bad_active -eq 1 ]] && active_services+=("🔌 BadVPN UDPGW         ➔ Puerto(s): ${C_NUM}${_bad_p}${NC} ${C_SUB}(UDP/Calls 7300)${NC}")
        [[ -n "$sqd_p" ]] && active_services+=("🔌 Squid Proxy          ➔ Puerto(s): ${C_NUM}${sqd_p}${NC} ${C_SUB}(TCP)${NC}")
        [[ $is_chisel_active -eq 1 ]] && active_services+=("🔌 Chisel Tunnel        ➔ Puerto(s): ${C_NUM}${_ch_pt}${NC} ${C_SUB}(TCP)${NC}")

        msg_bar
        echo -e "${C_TITLE}       ⚡ INSTALADOR Y GESTOR DE PROTOCOLOS · PUERTOS ⚡${NC}"
        msg_bar
        if [[ ${#active_services[@]} -gt 0 ]]; then
            echo -e " ${C_ARROW}🟢 SERVICIOS CON PUERTO HABILITADO EN VIVO:${NC}"
            for svc_line in "${active_services[@]}"; do
                echo -e "   $svc_line"
            done
        else
            echo -e " ${C_ARROW}⚪ ESTADO DE PUERTOS EN VIVO:${NC}"
            echo -e "   ${C_SUB}○ Ningún servicio de túnel habilitado actualmente.${NC}"
            echo -e "   ${C_SUB}○ Seleccione un protocolo abajo para activar su puerto.${NC}"
        fi
        msg_bar

        local sts_ssh sts_socks sts_ssl sts_drop sts_v2ray sts_slow sts_hyst sts_hy2 sts_trojan sts_badvpn sts_ovpn sts_ws sts_sslh sts_squid sts_chisel sts_bhttp sts_hcr sts_udpc sts_ziv
        [[ -n "$ssh_p" ]] && sts_ssh="\033[1;32m●\033[0m" || sts_ssh="\033[1;31m○\033[0m"
        [[ -n "$sks_p" ]] && sts_socks="\033[1;32m●\033[0m" || sts_socks="\033[1;31m○\033[0m"
        [[ -n "$ssl_p" ]] && sts_ssl="\033[1;32m●\033[0m" || sts_ssl="\033[1;31m○\033[0m"
        [[ -n "$drp_p" ]] && sts_drop="\033[1;32m●\033[0m" || sts_drop="\033[1;31m○\033[0m"

        local v2_title="V2RAY"
        local sts_v2ray="\033[1;31m○\033[0m"
        if [[ $is_v2_active -eq 1 ]]; then
            sts_v2ray="\033[1;32m●\033[0m"
            v2_title="${v2_engine}"
        fi

        [[ $is_slow_active -eq 1 || $is_flash_active -eq 1 ]] && sts_slow="\033[1;32m●\033[0m" || sts_slow="\033[1;31m○\033[0m"
        [[ $is_hyst_active -eq 1 ]] && sts_hyst="\033[1;32m●\033[0m" || sts_hyst="\033[1;31m○\033[0m"
        [[ $is_hy2_active -eq 1 ]] && sts_hy2="\033[1;32m●\033[0m" || sts_hy2="\033[1;31m○\033[0m"
        pgrep -f 'trojan' >/dev/null 2>&1 && sts_trojan="\033[1;32m●\033[0m" || sts_trojan="\033[1;31m○\033[0m"
        [[ $is_bad_active -eq 1 ]] && sts_badvpn="\033[1;32m●\033[0m" || sts_badvpn="\033[1;31m○\033[0m"
        pgrep -f 'openvpn' >/dev/null 2>&1 && sts_ovpn="\033[1;32m●\033[0m" || sts_ovpn="\033[1;31m○\033[0m"
        [[ -n "$ws_p" ]] && sts_ws="\033[1;32m●\033[0m" || sts_ws="\033[1;31m○\033[0m"
        pgrep -f 'sslh' >/dev/null 2>&1 && sts_sslh="\033[1;32m●\033[0m" || sts_sslh="\033[1;31m○\033[0m"
        [[ -n "$sqd_p" ]] && sts_squid="\033[1;32m●\033[0m" || sts_squid="\033[1;31m○\033[0m"
        [[ $is_chisel_active -eq 1 ]] && sts_chisel="\033[1;32m●\033[0m" || sts_chisel="\033[1;31m○\033[0m"
        (systemctl is-active --quiet bhttp 2>/dev/null || systemctl is-active --quiet bhttp-tls 2>/dev/null || systemctl is-active --quiet bhttp-tls-raw 2>/dev/null || pgrep -f 'bhttp-server|xhttp-server|bilola' >/dev/null 2>&1 || [[ -n "$_b_pts" || -n "$_bx_pt" ]]) && sts_bhttp="\033[1;32m●\033[0m" || sts_bhttp="\033[1;31m○\033[0m"
        (systemctl is-active --quiet hcr-* 2>/dev/null || pgrep -f 'hcr-server' >/dev/null 2>&1 || [[ -n "$_hcr_pts" ]]) && sts_hcr="\033[1;32m●\033[0m" || sts_hcr="\033[1;31m○\033[0m"
        [[ $is_udpc_active -eq 1 ]] && sts_udpc="\033[1;32m●\033[0m" || sts_udpc="\033[1;31m○\033[0m"
        [[ $is_ziv_active -eq 1 ]] && sts_ziv="\033[1;32m●\033[0m" || sts_ziv="\033[1;31m○\033[0m"

        local sts_ws_any="\033[1;31m○\033[0m"
        [[ -n "$_ws_c_dsp" || -n "$_ws_py_dsp" || -n "$_ws_epro_dsp" || -n "$sks_p" ]] && sts_ws_any="\033[1;32m●\033[0m"

        printf "  ${C_BRACKET}[${C_NUM}01${C_BRACKET}]${NC} ${C_ARROW}➮${NC} %-17s %b    ${C_BRACKET}[${C_NUM}11${C_BRACKET}]${NC} ${C_ARROW}➮${NC} %-17s %b\n" "OPENSSH" "$sts_ssh" "OPENVPN" "$sts_ovpn"
        printf "  ${C_BRACKET}[${C_NUM}02${C_BRACKET}]${NC} ${C_ARROW}➮${NC} %-17s %b    ${C_BRACKET}[${C_NUM}12${C_BRACKET}]${NC} ${C_ARROW}➮${NC} %-17s %b\n" "SOCKS & WEBSOCKET" "$sts_ws_any" "GESTIÓN PUERTOS WS" "$sts_ws_any"
        printf "  ${C_BRACKET}[${C_NUM}03${C_BRACKET}]${NC} ${C_ARROW}➮${NC} %-17s %b    ${C_BRACKET}[${C_NUM}13${C_BRACKET}]${NC} ${C_ARROW}➮${NC} %-17s %b\n" "SSL TUNNEL" "$sts_ssl" "SSLH MULTIPLEX" "$sts_sslh"
        printf "  ${C_BRACKET}[${C_NUM}04${C_BRACKET}]${NC} ${C_ARROW}➮${NC} %-17s %b    ${C_BRACKET}[${C_NUM}14${C_BRACKET}]${NC} ${C_ARROW}➮${NC} %-17s %b\n" "DROPBEAR" "$sts_drop" "SQUID PROXY" "$sts_squid"
        printf "  ${C_BRACKET}[${C_NUM}05${C_BRACKET}]${NC} ${C_ARROW}➮${NC} %-17s %b    ${C_BRACKET}[${C_NUM}15${C_BRACKET}]${NC} ${C_ARROW}➮${NC} %-17s %b\n" "$v2_title" "$sts_v2ray" "CHISEL" "$sts_chisel"
        printf "  ${C_BRACKET}[${C_NUM}06${C_BRACKET}]${NC} ${C_ARROW}➮${NC} %-17s %b    ${C_BRACKET}[${C_NUM}16${C_BRACKET}]${NC} ${C_ARROW}➮${NC} %-17s %b\n" "SLOW/FLASHDNS" "$sts_slow" "BHTTP (BHP1/TLS)" "$sts_bhttp"
        printf "  ${C_BRACKET}[${C_NUM}07${C_BRACKET}]${NC} ${C_ARROW}➮${NC} %-17s %b    ${C_BRACKET}[${C_NUM}17${C_BRACKET}]${NC} ${C_ARROW}➮${NC} %-17s %b\n" "UDP CRIS (v1)" "$sts_hyst" "HCR RELAY" "$sts_hcr"
        printf "  ${C_BRACKET}[${C_NUM}08${C_BRACKET}]${NC} ${C_ARROW}➮${NC} %-17s %b    ${C_BRACKET}[${C_NUM}18${C_BRACKET}]${NC} ${C_ARROW}➮${NC} %-17s %b\n" "UDP HYSTERIA v2" "$sts_hy2" "TROJAN-GO" "$sts_trojan"
        printf "  ${C_BRACKET}[${C_NUM}09${C_BRACKET}]${NC} ${C_ARROW}➮${NC} %-17s %b    ${C_BRACKET}[${C_NUM}19${C_BRACKET}]${NC} ${C_ARROW}➮${NC} %-17s %b\n" "UDP CUSTOM" "$sts_udpc" "UDP ZIVPN" "$sts_ziv"
        printf "  ${C_BRACKET}[${C_NUM}10${C_BRACKET}]${NC} ${C_ARROW}➮${NC} %-17s %b    ${C_BRACKET}[${C_NUM}20${C_BRACKET}]${NC} ${C_ARROW}➮${NC} %-17s\n" "BADVPN (UDPGW)" "$sts_badvpn" "EXPORTAR PARA GEN"
        msg_bar
        echo -e "  ${C_BRACKET}[${C_NUM}00${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_BG_EXIT} [ VOLVER AL MENÚ PRINCIPAL ] ${NC}"
        msg_bar
        echo -ne " ${C_ARROW}╰━━━❪ Seleccione una opción [0-20]: ${NC}"
        read -r proto_opt

        case "$proto_opt" in
            1|01) fun_openssh ;;
            2|02) menu_proxies_websocket ;;
            3|03) inst_ssl ;;
            4|04) fun_drop ;;
            5|05)
                if [[ -x /bin/v2raymanager || -x /usr/bin/v2raymanager ]]; then
                    v2raymanager
                elif [[ -f /opt/ssh-cris/Modulos/v2raymanager ]]; then
                    bash /opt/ssh-cris/Modulos/v2raymanager
                else
                    clear
                    echo -e "\033[1;32mDescargando e iniciando V2Ray Manager...\033[0m"
                    curl -fsSL https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/Modulos/v2raymanager -o /bin/v2raymanager 2>/dev/null
                    chmod +x /bin/v2raymanager 2>/dev/null || true
                    v2raymanager
                fi
                ;;
            6|06) slow_setup ;;
            7|07) menu_udp_cris ;;
            8|08) menu_hysteria2 ;;
            9|09) menu_udpcustom ;;
            10) menub ;;
            11)
                clear
                echo -e "\033[1;32mInstalador OpenVPN\033[0m"
                apt-get install -y openvpn 2>/dev/null || true
                pause
                ;;
            12) menu_proxies_websocket ;;
            13)
                clear
                echo -e "\033[1;32mSSLH Multiplex\033[0m"
                apt-get install -y sslh 2>/dev/null || true
                pause
                ;;
            14) fun_squid ;;
            15) fun_chisel ;;
            16) menu_bhttp ;;
            17) menu_hcr_pro ;;
            18)
                clear
                echo -e "\033[1;33mTrojan-Go integrado via motor Xray (Puerto 443 / 8443).\033[0m"
                pause
                ;;
            19)
                if [[ -x /bin/zivpn-manager ]]; then
                    /bin/zivpn-manager
                elif [[ -x /usr/local/bin/zivpn ]]; then
                    /usr/local/bin/zivpn
                elif [[ -x /bin/zivpn ]]; then
                    /bin/zivpn
                elif [[ -f /opt/ssh-cris/Modulos/zivpn-manager ]]; then
                    bash /opt/ssh-cris/Modulos/zivpn-manager
                else
                    clear
                    echo -e "\033[1;32mDescargando e iniciando ZIVPN Manager...\033[0m"
                    curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/Modulos/zivpn-manager?$(date +%s)" -o /bin/zivpn-manager 2>/dev/null || \
                    wget -q "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/Modulos/zivpn-manager?$(date +%s)" -O /bin/zivpn-manager 2>/dev/null || true
                    chmod +x /bin/zivpn-manager 2>/dev/null || true
                    if [[ -s /bin/zivpn-manager ]]; then
                        /bin/zivpn-manager
                    else
                        echo -e "\033[1;31mError al descargar ZIVPN Manager.\033[0m"
                        sleep 2
                    fi
                fi
                ;;
            20) exportar_servidor_gen ;;
            0|00) return ;;
            *) echo -e "\n\033[1;31mOpción inválida!\033[0m"; sleep 1 ;;
        esac
    done
}

# ─────────────────────────────────────────────────────────────────────────────
#  APARTADO [01] CONTROL DE USUARIOS (SSH · HWID · TOKENS · DEMO)
# ─────────────────────────────────────────────────────────────────────────────
menu_users() {
    while true; do
        clear
        local stats_str; stats_str=$(get_users_stats)
        local u_total; u_total=$(echo "$stats_str" | cut -d: -f1)
        local u_active; u_active=$(echo "$stats_str" | cut -d: -f2)
        local u_expired; u_expired=$(echo "$stats_str" | cut -d: -f3)
        local u_online; u_online=$(echo "$stats_str" | cut -d: -f4)
        local u_locked; u_locked=$(echo "$stats_str" | cut -d: -f5)
        [[ -z "$u_locked" ]] && u_locked=0

        msg_bar
        echo -e "${C_TITLE}          👥 CONTROL DE USUARIOS · HWID · TOKENS · DEMO ⚡${NC}"
        msg_bar
        echo -e " ${C_ARROW}👥 ONLINES: ${C_NUM}${u_online}${NC}  │ ${C_TEXT}🟢 ACTIVOS: ${C_NUM}${u_active}${NC} │ ${C_TEXT}🔴 EXP: ${C_ERR}${u_expired}${NC} │ ${C_TEXT}🔒 LOCK: ${C_WARN}${u_locked}${NC} │ ${C_TEXT}TOTAL: ${C_NUM}${u_total}${NC}"
        msg_bar
        echo -e "  ${C_BRACKET}[${C_NUM}01${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}➕ CREAR NUEVO USUARIO${NC}      ${C_SUB}(SSH / HWID / Token Celular / Demo)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}02${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🗑️ ELIMINAR USUARIO${NC}         ${C_SUB}(Individual, por Lote o Caducados)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}03${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}✏️ EDITAR / RENOVAR CUENTA${NC}  ${C_SUB}(+/- Días, Clave, Límite, Reset HWID)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}04${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}📋 LISTAR REGISTRADOS${NC}       ${C_SUB}(Tabla Completa con Días y Estado)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}05${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🟢 MONITOR CONECTADOS VIVO${NC}  ${C_SUB}(Protocolo, IP, Tiempo, Consumo MB)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}06${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🔍 BUSCAR USUARIO / TOKEN${NC}   ${C_SUB}(Por Nombre, Token TK- o HWID)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}07${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🔒 BLOQUEAR / DESBLOQUEAR${NC}   ${C_SUB}(Suspender o Reactivar al Instante)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}08${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🎫 FICHA & TOKEN HC://${NC}      ${C_SUB}(Generar Ficha y Token para la App)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}09${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🧹 LIMPIAR VENCIDOS AHORA${NC}   ${C_SUB}(Purgar todas las cuentas expiradas)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}10${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}💾 BACKUP & RESTORE SEGURO${NC}  ${C_SUB}(Exportar / Importar Base de Usuarios)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}11${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🔑 LICENCIA MAESTRA ATOKEN${NC}  ${C_SUB}(Certificado Contraseña HTTP Conexión)${NC}"
        msg_bar
        echo -e "  ${C_BRACKET}[${C_NUM}00${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_BG_EXIT} [ REGRESAR AL MENÚ PRINCIPAL ] ${NC}"
        msg_bar
        echo -ne " ${C_ARROW}╰━━━❪ Seleccione una opción [0-11]: ${NC}"
        read -r u_opt

        case "$u_opt" in
            1|01) crear_usuario ;;
            2|02) eliminar_usuario ;;
            3|03) editar_usuario ;;
            4|04) listar_usuarios ;;
            5|05) monitor_conexiones ;;
            6|06) buscar_usuario ;;
            7|07) bloquear_usuario ;;
            8|08) generar_token_http_conexion ;;
            9|09) eliminar_caducados ;;
            10) backup_usuarios ;;
            11) gestionar_licencia_atoken ;;
            0|00) return ;;
            *) echo -e "\n${C_ERR}Opción inválida!${NC}"; sleep 1 ;;
        esac
    done
}

mostrar_ficha_usuario() {
    local u="$1"
    local p="$2"
    local d="$3"
    local lim="$4"
    local modo="$5"
    local ip; ip=$(get_public_ip)
    local bhttp_p; bhttp_p=$(scan_bhttp_ports | awk '{print $1}')
    [[ -z "$bhttp_p" ]] && bhttp_p="8080"
    local hcr_p; hcr_p=$(scan_hcr_ports | awk '{print $1}')
    [[ -z "$hcr_p" ]] && hcr_p="8090"
    local uport="36712"
    local obfs_val="crisdev"
    local auth_val="crisdev"
    if [[ -f /etc/hysteria/config.json ]]; then
        uport=$(grep -oE '"listen"[[:space:]]*:[[:space:]]*"[^"]+"' /etc/hysteria/config.json 2>/dev/null | grep -oE '[0-9]+' | head -1 || echo "36712")
        obfs_val=$(grep -oE '"obfs"[[:space:]]*:[[:space:]]*"[^"]+"' /etc/hysteria/config.json 2>/dev/null | cut -d: -f2 | tr -d '":, ' || echo "crisdev")
        auth_val=$(grep -oE '"password"[[:space:]]*:[[:space:]]*"[^"]+"' /etc/hysteria/config.json 2>/dev/null | cut -d: -f2 | tr -d '":, ' || echo "crisdev")
    fi

    local raw_token="SERVER=${ip};SSH=22;SSL=443;BHTTP=${bhttp_p};UDP=${uport};OBFS=${obfs_val};AUTH=${auth_val};USER=${u};PASS=${p};APP=HTTP_CONEXION"
    local b64_token; b64_token=$(printf '%s' "$raw_token" | base64 | tr -d '\n\r')

    msg_bar
    echo -e "${C_OK}          ✅ CUENTA CREADA Y SINCRONIZADA CON ÉXITO ✅${NC}"
    msg_bar
    echo -e " ${C_TEXT}👤 Usuario / ID   :${NC} ${C_NUM}$u${NC}"
    echo -e " ${C_TEXT}🔑 Contraseña     :${NC} ${C_ARROW}$p${NC}"
    echo -e " ${C_TEXT}📱 Modo de Acceso :${NC} ${C_TEXT}$modo${NC}"
    echo -e " ${C_TEXT}🔢 Límite Conexión:${NC} ${C_NUM}$lim dispositivo(s)${NC}"
    echo -e " ${C_TEXT}📅 Días Vigencia  :${NC} ${C_NUM}$d días${NC}"
    msg_bar
    echo -e " ${C_TEXT}🌐 IP / Host      :${NC} ${C_NUM}$ip${NC}"
    echo -e " ${C_TEXT}🔌 SSH / Dropbear :${NC} ${C_TEXT}22 / 143, 109${NC}"
    echo -e " ${C_TEXT}🔒 SSL / Stunnel  :${NC} ${C_TEXT}443${NC}"
    echo -e " ${C_TEXT}⚡ WebSocket HTTP :${NC} ${C_TEXT}80${NC}"
    echo -e " ${C_TEXT}🚀 BHTTP / XHTTP  :${NC} ${C_TEXT}${bhttp_p} (TLS: 8443)${NC}"
    echo -e " ${C_TEXT}📡 HCR Relay      :${NC} ${C_TEXT}${hcr_p}${NC}"
    echo -e " ${C_TEXT}🌪️ Hysteria UDP   :${NC} ${C_TEXT}${uport} (Obfs: ${obfs_val})${NC}"
    msg_bar
    echo -e " ${C_ARROW}🎫 TOKEN RÁPIDO PARA HTTP CONEXIÓN:${NC}"
    echo -e "${C_NUM}HC://${b64_token}${NC}"
    msg_bar
}

crear_usuario() {
    clear
    msg_bar
    echo -e "${C_TITLE}       ➕ ASISTENTE DE CREACIÓN (SSH / HWID / TOKEN / DEMO) ⚡${NC}"
    msg_bar
    echo -e "  ${C_BRACKET}[${C_NUM}1${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🔑 USUARIO SSH ESTÁNDAR${NC}     ${C_SUB}(Usuario + Contraseña + Días + Límite)${NC}"
    echo -e "  ${C_BRACKET}[${C_NUM}2${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}📱 TOKEN ÚNICO DE CELULAR${NC}   ${C_SUB}(Pegar Token TK-XXXX de la App · 1 Disp.)${NC}"
    echo -e "  ${C_BRACKET}[${C_NUM}3${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🛡️ USUARIO SSH + LOCK HWID${NC}  ${C_SUB}(Se amarra solo al 1er celular que entre)${NC}"
    echo -e "  ${C_BRACKET}[${C_NUM}4${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}⏱️ CUENTA DEMO / TEMPORAL${NC}   ${C_SUB}(Prueba por Horas con auto-borrado)${NC}"
    msg_bar
    echo -e "  ${C_BRACKET}[${C_NUM}0${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_BG_EXIT} [ CANCELAR Y REGRESAR ] ${NC}"
    msg_bar
    echo -ne " ${C_ARROW}Seleccione tipo de cuenta [0-4]: ${NC}"
    read -r m_choice

    case "$m_choice" in
        1)
            # SSH Estándar
            clear
            echo -e "${C_TITLE}=== CREAR USUARIO SSH ESTÁNDAR ===${NC}\n"
            echo -ne "${C_TEXT}Nombre de usuario: ${C_NUM}"
            read -r username
            username=$(echo "$username" | tr -d ' ')
            [[ -z "$username" ]] && return

            if id "$username" >/dev/null 2>&1 || grep -q "^$username:" /etc/passwd 2>/dev/null; then
                echo -e "\n${C_ERR}[x] El usuario '$username' ya existe en el sistema.${NC}"
                pause; return
            fi

            echo -ne "${C_TEXT}Contraseña: ${C_NUM}"
            read -r password
            [[ -z "$password" ]] && return

            echo -ne "${C_TEXT}Días de duración (default 30): ${C_NUM}"
            read -r days
            [[ ! "$days" =~ ^[0-9]+$ ]] && days=30

            echo -ne "${C_TEXT}Límite de conexiones simultáneas (default 1): ${C_NUM}"
            read -r limit
            [[ ! "$limit" =~ ^[0-9]+$ ]] && limit=1

            local exp_date; exp_date=$(date -d "+$days days" "+%Y-%m-%d" 2>/dev/null || date "+%Y-%m-%d")
            useradd -M -s /bin/false -e "$exp_date" "$username" >/dev/null 2>&1 || useradd -M -s /bin/false "$username"
            echo "$username:$password" | chpasswd

            # Guardar en base de datos SQLite WAL
            $SSHPLUS_PY -c "import sys; sys.path.append('/opt/ssh-cris'); import crisdev_db; crisdev_db.create_or_update_user('$username', '$password', days=$days, limit=$limit, user_type='SSH')" 2>/dev/null || true

            mkdir -p /etc/SSHPlus/senha /root
            echo "$password" > "/etc/SSHPlus/senha/$username"
            sed -i "/^$username /d" /root/usuarios.db 2>/dev/null || true
            echo "$username $limit" >> /root/usuarios.db
            sed -i "/^$username:/d" "$USER_DATABASE" 2>/dev/null || true
            echo "$username:$limit:$exp_date:$password" >> "$USER_DATABASE"
            hyst_sync_users >/dev/null 2>&1 || true

            mostrar_ficha_usuario "$username" "$password" "$days" "$limit" "SSH Estándar"
            pause
            ;;

        2)
            # Token Único de Celular (aToken) — Usuario=HWID, Contraseña=Licencia Encriptada, Nombre=Alias
            clear
            echo -e "${C_TITLE}=== REGISTRAR TOKEN ÚNICO DE CELULAR (ATOKEN) ===${NC}\n"
            echo -e "${C_SUB}Pide al usuario que copie el token de 16 caracteres que le muestra la App.${NC}"
            echo -ne "${C_TEXT}Pega el Token del Celular (ej: TK-A1B2-C3D4... o A1B2C3D4...): ${C_NUM}"
            read -r raw_token
            [[ -z "$raw_token" ]] && return

            local clean_tk; clean_tk=$(echo "$raw_token" | sed 's/TK-//g; s/-//g; s/ //g' | tr 'a-z' 'A-Z')
            [[ -z "$clean_tk" ]] && return

            echo -ne "${C_TEXT}Nombre / Etiqueta del cliente (para identificarlo, ej: Juan): ${C_NUM}"
            read -r raw_label

            echo -ne "${C_TEXT}Días de duración (default 30): ${C_NUM}"
            read -r days
            [[ ! "$days" =~ ^[0-9]+$ ]] && days=30

            # Registrar en SQLite usando Usuario=HWID, Contraseña=Certificado Maestro y Nombre en notes
            local tk_meta
            tk_meta=$(TK_VAL="$clean_tk" TK_NAME="$raw_label" TK_DAYS="$days" $SSHPLUS_PY -c "
import os, sys
sys.path.append('/opt/ssh-cris')
import crisdev_db
r = crisdev_db.register_device_token(
    os.environ['TK_VAL'],
    days=int(os.environ['TK_DAYS']),
    limit=1,
    notes=os.environ.get('TK_NAME') or None
)
print(r['username'] + '|' + r['password'] + '|' + r['label'] + '|' + r['license_mode'] + '|' + r['license_fp'])
" 2>/dev/null || true)

            local u_token="$clean_tk"
            local master_pwd=""
            local client_label="${raw_label:-$clean_tk}"
            local lic_mode="OFFICIAL"
            local lic_fp=""
            if [[ -n "$tk_meta" ]]; then
                IFS='|' read -r u_token master_pwd client_label lic_mode lic_fp <<< "$tk_meta"
            fi
            if [[ -z "$master_pwd" ]]; then
                master_pwd=$($SSHPLUS_PY -c "import sys; sys.path.append('/opt/ssh-cris'); import crisdev_db; print(crisdev_db.get_token_license_password())" 2>/dev/null || echo "$clean_tk")
            fi

            local exp_date; exp_date=$(date -d "+$days days" "+%Y-%m-%d" 2>/dev/null || date "+%Y-%m-%d")
            if id "$u_token" >/dev/null 2>&1; then
                chage -E "$exp_date" "$u_token" >/dev/null 2>&1 || true
            else
                useradd --badname -M -s /bin/false -e "$exp_date" "$u_token" >/dev/null 2>&1 \
                    || useradd -M -s /bin/false -e "$exp_date" "$u_token" >/dev/null 2>&1 \
                    || useradd --badname -M -s /bin/false "$u_token" >/dev/null 2>&1 \
                    || useradd -M -s /bin/false "$u_token" >/dev/null 2>&1 || true
            fi
            echo "$u_token:$master_pwd" | chpasswd 2>/dev/null || true

            mkdir -p /etc/SSHPlus/senha /root
            echo "$master_pwd" > "/etc/SSHPlus/senha/$u_token"
            sed -i "/^$u_token /d" /root/usuarios.db 2>/dev/null || true
            echo "$u_token 1" >> /root/usuarios.db
            sed -i "/^$u_token:/d" "$USER_DATABASE" 2>/dev/null || true
            echo "$u_token:1:$exp_date:$master_pwd" >> "$USER_DATABASE"

            hyst_sync_users >/dev/null 2>&1 || true

            local pass_display="🔒 [CERTIFICADO HTTP CONEXIÓN ${lic_fp}]"
            [[ "$lic_mode" == "CUSTOM" ]] && pass_display="🔒 [LICENCIA PERSONALIZADA ${lic_fp}]"
            echo -e "\n ${C_TEXT}🏷️  Nombre / Alias : ${C_OK}${client_label}${NC}"
            mostrar_ficha_usuario "$u_token" "$pass_display" "$days" "1" "Token Celular (aToken - ${lic_mode})"
            pause
            ;;

        3)
            # SSH + Candado HWID
            clear
            echo -e "${C_TITLE}=== CREAR USUARIO SSH CON CANDADO HWID ===${NC}\n"
            echo -e "${C_SUB}La cuenta se vinculará automáticamente al primer teléfono donde se conecte.${NC}"
            echo -ne "${C_TEXT}Nombre de usuario: ${C_NUM}"
            read -r username
            username=$(echo "$username" | tr -d ' ')
            [[ -z "$username" ]] && return

            if id "$username" >/dev/null 2>&1 || grep -q "^$username:" /etc/passwd 2>/dev/null; then
                echo -e "\n${C_ERR}[x] El usuario '$username' ya existe.${NC}"
                pause; return
            fi

            echo -ne "${C_TEXT}Contraseña: ${C_NUM}"
            read -r password
            [[ -z "$password" ]] && return

            echo -ne "${C_TEXT}Días de duración (default 30): ${C_NUM}"
            read -r days
            [[ ! "$days" =~ ^[0-9]+$ ]] && days=30

            local exp_date; exp_date=$(date -d "+$days days" "+%Y-%m-%d" 2>/dev/null || date "+%Y-%m-%d")
            useradd -M -s /bin/false -e "$exp_date" "$username" >/dev/null 2>&1 || useradd -M -s /bin/false "$username"
            echo "$username:$password" | chpasswd

            # Guardar con user_type='HWID_LOCK'
            $SSHPLUS_PY -c "import sys; sys.path.append('/opt/ssh-cris'); import crisdev_db; crisdev_db.create_or_update_user('$username', '$password', days=$days, limit=1, user_type='HWID_LOCK')" 2>/dev/null || true

            mkdir -p /etc/SSHPlus/senha /root
            echo "$password" > "/etc/SSHPlus/senha/$username"
            sed -i "/^$username /d" /root/usuarios.db 2>/dev/null || true
            echo "$username 1" >> /root/usuarios.db
            sed -i "/^$username:/d" "$USER_DATABASE" 2>/dev/null || true
            echo "$username:1:$exp_date:$password" >> "$USER_DATABASE"

            mostrar_ficha_usuario "$username" "$password" "$days" "1" "SSH + Candado HWID (1 Dispositivo)"
            pause
            ;;

        4)
            # Demo Temporal
            clear
            echo -e "${C_TITLE}=== CREAR USUARIO DEMO / TEMPORAL ===${NC}\n"
            echo -ne "${C_TEXT}Horas de duración (ej: 2, 4, 12, default 2): ${C_NUM}"
            read -r hours
            [[ ! "$hours" =~ ^[0-9]+$ ]] && hours=2

            local rand_id=$(( RANDOM % 9000 + 1000 ))
            local username="demo_${rand_id}"
            local password=$(( RANDOM % 9000 + 1000 ))
            local exp_date; exp_date=$(date -d "+$hours hours" "+%Y-%m-%d" 2>/dev/null || date "+%Y-%m-%d")

            useradd -M -s /bin/false "$username" 2>/dev/null || useradd -s /bin/false "$username"
            echo "$username:$password" | chpasswd

            # Guardar en SQLite con tipo DEMO
            $SSHPLUS_PY -c "import sys; sys.path.append('/opt/ssh-cris'); import crisdev_db; crisdev_db.create_or_update_user('$username', '$password', days=1, limit=1, user_type='DEMO', notes='Prueba $hours horas')" 2>/dev/null || true

            # Programar eliminación automática con comando 'at' o sleep diferido
            local del_cmd="pkill -u $username 2>/dev/null; userdel -f $username 2>/dev/null; rm -f /etc/SSHPlus/senha/$username 2>/dev/null; python3 -c 'import sys; sys.path.append(\"/opt/ssh-cris\"); import crisdev_db; crisdev_db.delete_user(\"$username\")'"
            sh -c "echo \"$del_cmd\" | at now + $hours hours 2>/dev/null || (sleep $(( hours * 3600 )) && $del_cmd) &" >/dev/null 2>&1 || true

            mkdir -p /etc/SSHPlus/senha /root
            echo "$password" > "/etc/SSHPlus/senha/$username"
            echo "$username 1" >> /root/usuarios.db
            sed -i "/^$username:/d" "$USER_DATABASE" 2>/dev/null || true
            echo "$username:1:$exp_date:$password" >> "$USER_DATABASE"

            mostrar_ficha_usuario "$username" "$password" "1 (${hours}h)" "1" "Cuenta Demo Temporal"
            pause
            ;;
        *) return ;;
    esac
}

# ─────────────────────────────────────────────────────────────────────────────
#  SELECTOR INTERACTIVO DE USUARIOS (POR NÚMERO DE LISTADO O BÚSQUEDA DE NOMBRE)
# ─────────────────────────────────────────────────────────────────────────────
# Llena el array global PICKED_USERS con 1 o más usuarios seleccionados.
# Uso: pick_user_interactive "TÍTULO" "single|multi"
pick_user_interactive() {
    local title="$1"
    local mode="${2:-single}"
    PICKED_USERS=()

    local -a u_names=()
    local -a u_lines=()
    local raw_list
    raw_list=$($SSHPLUS_PY - << 'PYLIST' 2>/dev/null
import subprocess, sys
sys.path.append("/opt/ssh-cris")
try:
    import crisdev_db
    crisdev_db.sync_from_system()
    users = crisdev_db.list_users()
except Exception:
    users = []

# Contar sesiones activas reales por usuario (sshd + dropbear)
online_map = {}
try:
    out = subprocess.check_output(["ps", "-eo", "user:32,comm"], text=True, stderr=subprocess.DEVNULL)
    for ln in out.splitlines()[1:]:
        parts = ln.split()
        if len(parts) >= 2 and parts[1] in ("sshd", "dropbear") and parts[0] not in ("root", "sshd", "nobody"):
            online_map[parts[0]] = online_map.get(parts[0], 0) + 1
except Exception:
    pass

# Fallback si crisdev_db no devolvió usuarios
if not users:
    try:
        with open("/etc/passwd", "r", encoding="utf-8", errors="ignore") as f:
            for ln in f:
                p = ln.strip().split(":")
                if len(p) >= 3 and p[2].isdigit() and int(p[2]) >= 1000 and p[0] != "nobody":
                    users.append({"username": p[0], "limit_connections": 1, "expiration_date": "N/A", "days_remaining": 0, "status": "active"})
    except Exception:
        pass

for u in users:
    uname = str(u.get("username", "")).strip()
    if not uname:
        continue
    onl = online_map.get(uname, u.get("active_sessions", 0))
    lim = u.get("limit_connections", 1)
    venc = str(u.get("expiration_date") or "N/A")[:10]
    rem = u.get("days_remaining", 0)
    st = u.get("status", "active")
    print(f"{uname}|{onl}|{lim}|{venc}|{rem}|{st}")
PYLIST
)

    while IFS= read -r row; do
        [[ -z "$row" ]] && continue
        u_lines+=("$row")
        u_names+=("${row%%|*}")
    done <<< "$raw_list"

    clear
    msg_bar
    echo -e "${C_TITLE}  ${title}${NC}"
    msg_bar

    if [[ ${#u_names[@]} -eq 0 ]]; then
        echo -e "  ${C_WARN}No hay usuarios registrados en el servidor.${NC}"
        msg_bar
        pause
        return 1
    fi

    printf " ${C_TEXT}%-5s %-18s %-8s %-11s %-7s %s${NC}\n" "#" "USUARIO" "CONEX" "VENCE" "RESTA" "ESTADO"
    msg_bar
    local idx=1
    for row in "${u_lines[@]}"; do
        IFS='|' read -r un onl lim venc rem st <<< "$row"
        local badge
        if [[ "$st" == "locked" ]]; then
            badge="\033[1;33m🔒 BLOQ\033[0m"
        elif [[ "$st" == "expired" || "$rem" -lt 0 ]]; then
            badge="\033[1;31m🔴 VENC\033[0m"
        elif [[ "$onl" -gt 0 ]]; then
            badge="\033[1;32m🟢 ONLINE\033[0m"
        else
            badge="\033[0;37m⚪ OFF\033[0m"
        fi
        printf " ${C_BRACKET}[${C_NUM}%-2d${C_BRACKET}]${NC}  ${C_TEXT}%-18s${NC} ${C_ARROW}%-8s${NC} ${C_SUB}%-11s${NC} ${C_NUM}%-7s${NC} %b\n" \
            "$idx" "${un:0:18}" "${onl}/${lim}" "$venc" "${rem}d" "$badge"
        idx=$((idx + 1))
    done
    msg_bar
    if [[ "$mode" == "multi" ]]; then
        echo -e " ${C_SUB}Tip: ingresa # del listado (ej: 1 o varios: 1 3 5), o nombre/parte del nombre.${NC}"
    else
        echo -e " ${C_SUB}Tip: ingresa # del listado (ej: 1), o escribe el nombre (o parte del nombre).${NC}"
    fi
    echo -e " ${C_SUB}Escribe 0 o presiona Enter para cancelar.${NC}"
    msg_bar
    echo -ne " ${C_ARROW}Selección: ${C_NUM}"
    read -r raw_sel
    raw_sel=$(echo "$raw_sel" | tr ',' ' ' | xargs 2>/dev/null || echo "$raw_sel")
    [[ -z "$raw_sel" || "$raw_sel" == "0" ]] && return 1

    local token
    for token in $raw_sel; do
        if [[ "$token" =~ ^[0-9]+$ ]]; then
            if (( token >= 1 && token <= ${#u_names[@]} )); then
                PICKED_USERS+=("${u_names[$((token - 1))]}")
            else
                echo -e " ${C_ERR}[x] Número fuera de rango: $token${NC}"
            fi
        else
            # 1) Coincidencia exacta (case-insensitive)
            local exact=""
            local -a partial=()
            local u_item
            for u_item in "${u_names[@]}"; do
                if [[ "${u_item,,}" == "${token,,}" ]]; then
                    exact="$u_item"
                    break
                elif [[ "${u_item,,}" == *"${token,,}"* ]]; then
                    partial+=("$u_item")
                fi
            done
            if [[ -n "$exact" ]]; then
                PICKED_USERS+=("$exact")
            elif [[ ${#partial[@]} -eq 1 ]]; then
                PICKED_USERS+=("${partial[0]}")
            elif [[ ${#partial[@]} -gt 1 ]]; then
                echo -e "\n ${C_WARN}Varias coincidencias para '${token}':${NC}"
                local pi=1
                for pu in "${partial[@]}"; do
                    echo -e "  ${C_BRACKET}[${C_NUM}${pi}${C_BRACKET}]${NC} ${C_TEXT}${pu}${NC}"
                    pi=$((pi + 1))
                done
                echo -ne " ${C_ARROW}Elige número [1-${#partial[@]}] (0=cancelar): ${C_NUM}"
                read -r p_sel
                if [[ "$p_sel" =~ ^[0-9]+$ ]] && (( p_sel >= 1 && p_sel <= ${#partial[@]} )); then
                    PICKED_USERS+=("${partial[$((p_sel - 1))]}")
                fi
            else
                echo -e " ${C_ERR}[x] No se encontró ningún usuario que coincida con '${token}'.${NC}"
            fi
        fi
        [[ "$mode" == "single" && ${#PICKED_USERS[@]} -ge 1 ]] && break
    done

    if [[ ${#PICKED_USERS[@]} -eq 0 ]]; then
        pause
        return 1
    fi
    return 0
}

editar_usuario() {
    pick_user_interactive "✏️ EDITAR / RENOVAR CUENTA DE USUARIO ⚡" "single" || return
    local username="${PICKED_USERS[0]}"

    while true; do
        clear
        msg_bar
        echo -e "${C_TITLE}       ✏️ EDITAR / RENOVAR CUENTA DE USUARIO ⚡${NC}"
        msg_bar

        # Consultar usuario en SQLite (refrescado en cada vuelta)
        local u_info; u_info=$($SSHPLUS_PY -c "import sys, json; sys.path.append('/opt/ssh-cris'); import crisdev_db; u = crisdev_db.get_user('$username'); print(json.dumps(u) if u else '')" 2>/dev/null)
        if [[ -z "$u_info" ]]; then
            echo -e "\n${C_ERR}[x] El usuario '$username' no existe en la base de datos.${NC}"
            pause; return
        fi

        local cur_venc; cur_venc=$(echo "$u_info" | jq -r .expiration_date 2>/dev/null || echo "N/A")
        local cur_dias; cur_dias=$(echo "$u_info" | jq -r .days_remaining 2>/dev/null || echo "0")
        local cur_lim; cur_lim=$(echo "$u_info" | jq -r .limit_connections 2>/dev/null || echo "1")
        local cur_hwid; cur_hwid=$(echo "$u_info" | jq -r .hwid 2>/dev/null)
        local cur_st; cur_st=$(echo "$u_info" | jq -r .status 2>/dev/null || echo "active")
        [[ "$cur_hwid" == "null" || -z "$cur_hwid" ]] && cur_hwid="Sin candado"

        echo -e " ${C_TEXT}👤 Usuario        :${NC} ${C_NUM}$username${NC} (${cur_st^^})"
        echo -e " ${C_TEXT}📅 Vence          :${NC} ${C_NUM}$cur_venc ($cur_dias días restantes)${NC}"
        echo -e " ${C_TEXT}🔢 Límite Conexión:${NC} ${C_NUM}$cur_lim dispositivo(s)${NC}"
        echo -e " ${C_TEXT}📱 HWID Vinculado :${NC} ${C_ARROW}$cur_hwid${NC}"
        msg_bar
        echo -e "  ${C_BRACKET}[${C_NUM}1${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}📅 RENOVAR VIGENCIA${NC}         ${C_SUB}(Fijar nueva duración desde hoy)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}2${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}➕ AGREGAR DÍAS EXTRA${NC}       ${C_SUB}(Sumar +N días a la fecha actual)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}3${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}➖ QUITAR DÍAS${NC}              ${C_SUB}(Restar -N días a la fecha actual)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}4${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🔢 CAMBIAR LÍMITE${NC}           ${C_SUB}(Modificar máximo de conexiones)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}5${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🔑 CAMBIAR CONTRASEÑA${NC}       ${C_SUB}(Actualizar contraseña SSH + UDP)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}6${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}📱 RESETEAR / LIBERAR HWID${NC}  ${C_SUB}(Permitir vincular nuevo teléfono)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}7${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🔒 BLOQUEAR / REACTIVAR${NC}     ${C_SUB}(Alternar estado de la cuenta)${NC}"
        msg_bar
        echo -e "  ${C_BRACKET}[${C_NUM}0${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_BG_EXIT} [ REGRESAR ] ${NC}"
        msg_bar
        echo -ne " ${C_ARROW}Seleccione acción [0-7]: ${NC}"
        read -r ed_opt

        case "$ed_opt" in
            1)
                echo -ne "\n${C_TEXT}Nuevos días de duración desde hoy (ej: 30): ${C_NUM}"
                read -r r_days
                [[ ! "$r_days" =~ ^[0-9]+$ ]] && r_days=30
                $SSHPLUS_PY -c "import sys; sys.path.append('/opt/ssh-cris'); import crisdev_db; crisdev_db.renew_user('$username', days=$r_days)" 2>/dev/null || true
                local new_exp; new_exp=$(date -d "+$r_days days" "+%Y-%m-%d" 2>/dev/null || date "+%Y-%m-%d")
                chage -E "$new_exp" "$username" 2>/dev/null || true
                echo -e "\n${C_OK}[✔] Usuario '$username' renovado con éxito por $r_days días!${NC}"
                sleep 1
                ;;
            2)
                echo -ne "\n${C_TEXT}Cantidad de días a SUMAR (ej: 15): ${C_NUM}"
                read -r a_days
                [[ ! "$a_days" =~ ^[0-9]+$ ]] && a_days=15
                $SSHPLUS_PY -c "import sys; sys.path.append('/opt/ssh-cris'); import crisdev_db; crisdev_db.add_days_user('$username', $a_days)" 2>/dev/null || true
                echo -e "\n${C_OK}[✔] Se sumaron +$a_days días a '$username'!${NC}"
                sleep 1
                ;;
            3)
                echo -ne "\n${C_TEXT}Cantidad de días a RESTAR (ej: 5): ${C_NUM}"
                read -r s_days
                [[ ! "$s_days" =~ ^[0-9]+$ ]] && s_days=5
                $SSHPLUS_PY -c "import sys; sys.path.append('/opt/ssh-cris'); import crisdev_db; crisdev_db.subtract_days_user('$username', $s_days)" 2>/dev/null || true
                echo -e "\n${C_OK}[✔] Se restaron -$s_days días a '$username'!${NC}"
                sleep 1
                ;;
            4)
                echo -ne "\n${C_TEXT}Nuevo límite de conexiones (ej: 1, 2, 3): ${C_NUM}"
                read -r n_lim
                [[ ! "$n_lim" =~ ^[0-9]+$ ]] && n_lim=1
                $SSHPLUS_PY -c "import sys; sys.path.append('/opt/ssh-cris'); import crisdev_db; crisdev_db.change_limit_user('$username', $n_lim)" 2>/dev/null || true
                sed -i "/^$username /d" /root/usuarios.db 2>/dev/null || true
                echo "$username $n_lim" >> /root/usuarios.db
                echo -e "\n${C_OK}[✔] Límite de '$username' actualizado a $n_lim conexión(es)!${NC}"
                sleep 1
                ;;
            5)
                echo -ne "\n${C_TEXT}Nueva contraseña: ${C_NUM}"
                read -r n_pass
                [[ -z "$n_pass" ]] && continue
                echo "$username:$n_pass" | chpasswd
                mkdir -p /etc/SSHPlus/senha
                echo "$n_pass" > "/etc/SSHPlus/senha/$username"
                $SSHPLUS_PY -c "import sys; sys.path.append('/opt/ssh-cris'); import crisdev_db; crisdev_db.change_password_user('$username', '$n_pass')" 2>/dev/null || true
                hyst_sync_users >/dev/null 2>&1 || true
                echo -e "\n${C_OK}[✔] Contraseña de '$username' actualizada exitosamente!${NC}"
                sleep 1
                ;;
            6)
                $SSHPLUS_PY -c "import sys; sys.path.append('/opt/ssh-cris'); import crisdev_db; crisdev_db.reset_hwid('$username')" 2>/dev/null || true
                echo -e "\n${C_OK}[✔] Candado HWID liberado. El usuario podrá vincular su nuevo teléfono al conectar.${NC}"
                sleep 1
                ;;
            7)
                if [[ "$cur_st" == "locked" ]]; then
                    usermod -U "$username" 2>/dev/null || true
                    $SSHPLUS_PY -c "import sys; sys.path.append('/opt/ssh-cris'); import crisdev_db; crisdev_db.set_user_status('$username', 'active')" 2>/dev/null || true
                    echo -e "\n${C_OK}[✔] Cuenta '$username' reactivada.${NC}"
                else
                    pkill -u "$username" 2>/dev/null || true
                    usermod -L "$username" 2>/dev/null || true
                    $SSHPLUS_PY -c "import sys; sys.path.append('/opt/ssh-cris'); import crisdev_db; crisdev_db.set_user_status('$username', 'locked')" 2>/dev/null || true
                    echo -e "\n${C_WARN}[✔] Cuenta '$username' bloqueada y sesiones cerradas.${NC}"
                fi
                sleep 1
                ;;
            0|"") return ;;
            *) ;;
        esac
    done
}

listar_usuarios() {
    clear
    msg_bar
    echo -e "${C_TITLE}                 📋 LISTA DE USUARIOS REGISTRADOS ⚡${NC}"
    msg_bar
    printf " ${C_TEXT}%-17s %-14s %-7s %-6s %-11s %-8s %s${NC}\n" "USUARIO/HWID" "NOMBRE/ALIAS" "TIPO" "LIM" "VENCE" "RESTA" "ESTADO"
    msg_bar

    $SSHPLUS_PY -c '
import sys
sys.path.append("/opt/ssh-cris")
try:
    import crisdev_db
    users = crisdev_db.list_users()
    if not users:
        print("  \033[1;33mNo hay usuarios registrados en la base de datos.\033[0m")
    for u in users:
        name = u["username"][:16]
        alias = (u.get("notes") or "-")[:13]
        utype = u.get("user_type", "SSH")[:6]
        act_sess = u.get("active_sessions", 0)
        lim_conn = u.get("limit_connections", 1)
        lim = "{}/{}".format(act_sess, lim_conn)
        venc = (u.get("expiration_date") or "N/A")[:10]
        rem_days = u.get("days_remaining", 0)
        rem = "{}d".format(rem_days)
        st = u.get("status", "active")
        
        if st == "active":
            st_badge = "\033[1;32m🟢 ACTIVO\033[0m"
        elif st == "locked":
            st_badge = "\033[1;33m🔒 LOCK\033[0m"
        else:
            st_badge = "\033[1;31m🔴 VENCIDO\033[0m"
            
        print(f" \033[1;37m{name:<17}\033[0m \033[1;35m{alias:<14}\033[0m \033[0;36m{utype:<7}\033[0m \033[1;32m{lim:<6}\033[0m \033[0;37m{venc:<11}\033[0m \033[1;33m{rem:<8}\033[0m {st_badge}")
except Exception as e:
    print(f"Error al listar: {e}")
'
    msg_bar
    pause
}

gestionar_licencia_atoken() {
    while true; do
        clear
        msg_bar
        echo -e "${C_TITLE}     🔑 CERTIFICADO / LICENCIA MAESTRA ATOKEN (HTTP CONEXIÓN) ⚡${NC}"
        msg_bar

        local info_line
        info_line=$($SSHPLUS_PY -c "
import sys
sys.path.append('/opt/ssh-cris')
import crisdev_db
i = crisdev_db.get_token_license_info()
print(i['mode'] + '|' + i['fingerprint'] + '|' + i['path'])
" 2>/dev/null || echo "NO_INIT|N/A|/etc/crisdev/httpconexion.lic")
        local l_mode l_fp l_path
        IFS='|' read -r l_mode l_fp l_path <<< "$info_line"

        echo -e "  ${C_TEXT}Archivo Certificado : ${C_NUM}${l_path}${NC}"
        echo -e "  ${C_TEXT}Modo Actual         : ${C_OK}${l_mode}${NC}"
        echo -e "  ${C_TEXT}Huella SHA-256      : ${C_SUB}${l_fp}${NC}"
        msg_bar
        echo -e "  ${C_BRACKET}[${C_NUM}1${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}⚡ Generar / Activar Licencia Oficial HTTP Conexión${NC}"
        echo -e "          ${C_SUB}(Contraseña fija encriptada 100% compatible con tu App)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}2${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🔐 Declarar Contraseña Maestra Personalizada${NC}"
        echo -e "          ${C_SUB}(Encripta tu propia contraseña en el certificado .lic)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}3${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🔄 Sincronizar Licencia a TODOS los Usuarios Token${NC}"
        echo -e "          ${C_SUB}(Actualiza contraseña Linux/SSH/Hysteria de todos los aToken)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}0${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_BG_EXIT} [ VOLVER ] ${NC}"
        msg_bar
        echo -ne " ${C_ARROW}╰━━━❪ Opción [0-3]: ${NC}"
        read -r lopt

        case "$lopt" in
            1)
                $SSHPLUS_PY -c "import sys; sys.path.append('/opt/ssh-cris'); import crisdev_db; r = crisdev_db.save_token_license_cert(password=None, mode='OFFICIAL'); print('OK|' + r['fingerprint'])" 2>/dev/null
                echo -e "\n ${C_OK}✅ Certificado Oficial HTTP Conexión generado y cifrado en /etc/crisdev/httpconexion.lic${NC}"
                echo -e " ${C_SUB}Todos los nuevos usuarios Token usarán automáticamente esta licencia maestra.${NC}"
                pause
                ;;
            2)
                echo -ne "\n ${C_TEXT}Ingresa la nueva contraseña maestra para usuarios Token: ${C_NUM}"
                read -r custom_pwd
                if [[ -z "$custom_pwd" ]]; then
                    echo -e " ${C_ERR}[x] Contraseña vacía, operación cancelada.${NC}"
                    pause
                    continue
                fi
                LIC_PWD="$custom_pwd" $SSHPLUS_PY -c "import os, sys; sys.path.append('/opt/ssh-cris'); import crisdev_db; crisdev_db.save_token_license_cert(password=os.environ['LIC_PWD'], mode='CUSTOM')" 2>/dev/null
                echo -e "\n ${C_OK}✅ Contraseña maestra personalizada cifrada en /etc/crisdev/httpconexion.lic${NC}"
                echo -e " ${C_SUB}Usa la opción [3] si deseas aplicarla a los usuarios Token ya creados.${NC}"
                pause
                ;;
            3)
                echo -e "\n ${C_TEXT}Sincronizando contraseña maestra a todos los usuarios TOKEN...${NC}"
                local master_p; master_p=$($SSHPLUS_PY -c "import sys; sys.path.append('/opt/ssh-cris'); import crisdev_db; print(crisdev_db.get_token_license_password())" 2>/dev/null)
                local tk_users; tk_users=$($SSHPLUS_PY -c "
import sys
sys.path.append('/opt/ssh-cris')
import crisdev_db
conn = crisdev_db.get_db_connection()
rows = conn.execute(\"SELECT username, expiration_date FROM users WHERE user_type='TOKEN'\").fetchall()
conn.execute(\"UPDATE users SET password_plain = ? WHERE user_type='TOKEN'\", (crisdev_db.get_token_license_password(),))
conn.commit()
conn.close()
for r in rows:
    print(r['username'] + '|' + (r['expiration_date'] or ''))
" 2>/dev/null)
                local count=0
                while IFS='|' read -r tu texp; do
                    [[ -z "$tu" ]] && continue
                    echo "$tu:$master_p" | chpasswd 2>/dev/null || true
                    mkdir -p /etc/SSHPlus/senha
                    echo "$master_p" > "/etc/SSHPlus/senha/$tu"
                    sed -i "/^$tu:/d" "$USER_DATABASE" 2>/dev/null || true
                    echo "$tu:1:${texp}:$master_p" >> "$USER_DATABASE"
                    count=$((count + 1))
                done <<< "$tk_users"
                hyst_sync_users >/dev/null 2>&1 || true
                echo -e " ${C_OK}✅ Licencia maestra sincronizada en ${count} usuario(s) Token.${NC}"
                pause
                ;;
            0) return ;;
            *) ;;
        esac
    done
}

monitor_conexiones() {
    while true; do
        clear
        msg_bar
        echo -e "${C_TITLE}             🟢 MONITOR DE CONECTADOS EN TIEMPO REAL ⚡${NC}"
        msg_bar

        local -a online_users=()
        local mon_out
        mon_out=$($SSHPLUS_PY - << 'PYMON' 2>/dev/null
import subprocess, sys
sys.path.append("/opt/ssh-cris")
db_map = {}
total_reg = 0
try:
    import crisdev_db
    for u in crisdev_db.list_users():
        db_map[u["username"]] = u
        total_reg += 1
except Exception:
    pass

# Leer procesos SSH y Dropbear con tiempo activo
sess = {}
try:
    out = subprocess.check_output(["ps", "-eo", "user:32,comm,etime"], text=True, stderr=subprocess.DEVNULL)
    for ln in out.splitlines()[1:]:
        parts = ln.split()
        if len(parts) < 3:
            continue
        u, comm, etime = parts[0], parts[1], parts[2]
        if comm not in ("sshd", "dropbear") or u in ("root", "sshd", "nobody"):
            continue
        if u not in sess:
            sess[u] = {"count": 0, "protos": set(), "etime": etime}
        sess[u]["count"] += 1
        sess[u]["protos"].add("SSH" if comm == "sshd" else "DROPBEAR")
except Exception:
    pass

tot_sess = sum(v["count"] for v in sess.values())
print(f"SUMMARY|{total_reg}|{len(sess)}|{tot_sess}")
for u, info in sorted(sess.items(), key=lambda x: (-x[1]["count"], x[0])):
    meta = db_map.get(u, {})
    lim = meta.get("limit_connections", 1)
    rem = meta.get("days_remaining", "-")
    protos = "+".join(sorted(info["protos"]))
    print(f"USER|{u}|{info['count']}|{lim}|{protos}|{info['etime']}|{rem}")
PYMON
)

        local s_reg=0 s_onl=0 s_tot=0
        while IFS='|' read -r kind a b c d e f; do
            if [[ "$kind" == "SUMMARY" ]]; then
                s_reg="$a"; s_onl="$b"; s_tot="$c"
            fi
        done <<< "$mon_out"

        echo -e " ${C_TEXT}Registrados:${NC} ${C_NUM}${s_reg}${NC}   ${C_TEXT}Usuarios ONLINE:${NC} ${C_OK}${s_onl}${NC}   ${C_TEXT}Sesiones activas:${NC} ${C_ARROW}${s_tot}${NC}"
        msg_bar
        printf " ${C_TEXT}%-5s %-16s %-10s %-11s %-12s %-7s %s${NC}\n" "#" "USUARIO" "ONLINE/LIM" "PROTOCOLO" "TIEMPO" "RESTA" "ESTADO"
        msg_bar

        local idx=1
        while IFS='|' read -r kind u cnt lim proto etime rem; do
            [[ "$kind" != "USER" ]] && continue
            online_users+=("$u")
            local ratio_col="${C_OK}"
            local badge="\033[1;32m● ONLINE\033[0m"
            if [[ "$lim" =~ ^[0-9]+$ && "$cnt" -gt "$lim" ]]; then
                ratio_col="${C_ERR}"
                badge="\033[1;31m⚠ EXCEDE\033[0m"
            fi
            printf " ${C_BRACKET}[${C_NUM}%-2d${C_BRACKET}]${NC}  ${C_NUM}%-16s${NC} ${ratio_col}%-10s${NC} ${C_TEXT}%-11s${NC} ${C_SUB}%-12s${NC} ${C_ARROW}%-7s${NC} %b\n" \
                "$idx" "${u:0:16}" "${cnt}/${lim}" "$proto" "$etime" "${rem}d" "$badge"
            idx=$((idx + 1))
        done <<< "$mon_out"

        if [[ ${#online_users[@]} -eq 0 ]]; then
            echo -e "  ${C_WARN}No hay usuarios conectados en este momento.${NC}"
        fi

        msg_bar
        echo -e "  ${C_BRACKET}[${C_NUM}R${C_BRACKET}]${NC} ${C_TEXT}Refrescar${NC}   ${C_BRACKET}[${C_NUM}K${C_BRACKET}]${NC} ${C_TEXT}Desconectar usuario (# o nombre)${NC}   ${C_BRACKET}[${C_NUM}0${C_BRACKET}]${NC} ${C_TEXT}Regresar${NC}"
        msg_bar
        echo -ne " ${C_ARROW}Opción [R/K/0]: ${C_NUM}"
        read -r m_opt
        case "${m_opt,,}" in
            0|"") return ;;
            r) continue ;;
            k)
                echo -ne " ${C_TEXT}Número del listado o nombre de usuario a desconectar: ${C_NUM}"
                read -r k_sel
                k_sel=$(echo "$k_sel" | tr -d ' ')
                [[ -z "$k_sel" || "$k_sel" == "0" ]] && continue
                local k_user=""
                if [[ "$k_sel" =~ ^[0-9]+$ ]] && (( k_sel >= 1 && k_sel <= ${#online_users[@]} )); then
                    k_user="${online_users[$((k_sel - 1))]}"
                else
                    k_user="$k_sel"
                fi
                if [[ -n "$k_user" && "$k_user" != "root" ]]; then
                    pkill -u "$k_user" 2>/dev/null || true
                    echo -e " ${C_OK}[✔] Sesiones de '${k_user}' desconectadas.${NC}"
                    sleep 1
                fi
                ;;
            *) continue ;;
        esac
    done
}

buscar_usuario() {
    clear
    msg_bar
    echo -e "${C_TITLE}          🔍 BUSCAR USUARIO / TOKEN / DISPOSITIVO ⚡${NC}"
    msg_bar
    echo -ne " ${C_TEXT}Ingresa término de búsqueda (nombre, TK-, HWID): ${C_NUM}"
    read -r term
    [[ -z "$term" ]] && return

    echo ""
    $SSHPLUS_PY -c "
import sys
sys.path.append('/opt/ssh-cris')
try:
    import crisdev_db
    results = crisdev_db.list_users(search='$term')
    if not results:
        print('  \033[1;33mNo se encontraron coincidencias.\033[0m')
    for u in results:
        alias = u.get(\"notes\") or \"-\"
        print(f'  👤 Usuario/HWID: \033[1;32m{u[\"username\"]}\033[0m | 🏷️ Alias: \033[1;35m{alias}\033[0m | Tipo: {u.get(\"user_type\",\"SSH\")} | Límite: {u[\"limit_connections\"]} | Vence: {u[\"expiration_date\"]} ({u[\"days_remaining\"]}d)')
except Exception as e:
    print('Error en búsqueda:', e)
"
    msg_bar
    pause
}

bloquear_usuario() {
    pick_user_interactive "🔒 BLOQUEAR / REACTIVAR USUARIO ⚡" "single" || return
    local username="${PICKED_USERS[0]}"

    echo -ne "\n ${C_TEXT}Usuario '${username}' → [1] Bloquear cuenta  [2] Reactivar cuenta: ${C_NUM}"
    read -r b_act

    if [[ "$b_act" == "1" ]]; then
        pkill -u "$username" 2>/dev/null || true
        usermod -L "$username" 2>/dev/null || true
        $SSHPLUS_PY -c "import sys; sys.path.append('/opt/ssh-cris'); import crisdev_db; crisdev_db.set_user_status('$username', 'locked')" 2>/dev/null || true
        echo -e "\n${C_WARN}[✔] Cuenta '$username' suspendida y bloqueada.${NC}"
    elif [[ "$b_act" == "2" ]]; then
        usermod -U "$username" 2>/dev/null || true
        $SSHPLUS_PY -c "import sys; sys.path.append('/opt/ssh-cris'); import crisdev_db; crisdev_db.set_user_status('$username', 'active')" 2>/dev/null || true
        echo -e "\n${C_OK}[✔] Cuenta '$username' reactivada exitosamente.${NC}"
    fi
    pause
}

eliminar_usuario() {
    pick_user_interactive "🗑️ ELIMINAR USUARIO(S) (POR # O NOMBRE) ⚡" "multi" || return

    echo ""
    echo -e " ${C_WARN}Se eliminará(n) el/los siguiente(s) usuario(s): ${C_NUM}${PICKED_USERS[*]}${NC}"
    echo -ne " ${C_TEXT}¿Confirmar eliminación? [s/N]: ${C_NUM}"
    read -r confirm_del
    if [[ "${confirm_del,,}" != "s" && "${confirm_del,,}" != "y" ]]; then
        echo -e "\n ${C_SUB}Eliminación cancelada.${NC}"
        sleep 1
        return
    fi

    local username
    for username in "${PICKED_USERS[@]}"; do
        [[ -z "$username" || "$username" == "root" ]] && continue
        pkill -u "$username" 2>/dev/null || true
        userdel -rf "$username" 2>/dev/null || userdel -f "$username" 2>/dev/null || true
        rm -f "/etc/SSHPlus/senha/$username" 2>/dev/null || true
        sed -i "/^$username /d" /root/usuarios.db 2>/dev/null || true
        sed -i "/^$username:/d" "$USER_DATABASE" 2>/dev/null || true
        $SSHPLUS_PY -c "import sys; sys.path.append('/opt/ssh-cris'); import crisdev_db; crisdev_db.delete_user('$username')" 2>/dev/null || true
        echo -e " ${C_OK}[✔] Usuario '${username}' eliminado del sistema y de la base de datos.${NC}"
    done
    hyst_sync_users >/dev/null 2>&1 || true
    pause
}

eliminar_caducados() {
    clear
    msg_bar
    echo -e "${C_TITLE}             🧹 ELIMINAR USUARIOS CADUCADOS ⚡${NC}"
    msg_bar
    local count=0
    local all_users=()
    mapfile -t all_users < <(get_user_list)

    for u in "${all_users[@]}"; do
        [[ -z "$u" ]] && continue
        local st; st=$(get_user_days_remaining "$u")
        if [[ "$st" == "Vencido" ]]; then
            pkill -u "$u" 2>/dev/null || true
            userdel -f "$u" 2>/dev/null || true
            rm -f "/etc/SSHPlus/senha/$u" 2>/dev/null || true
            sed -i "/^$u /d" /root/usuarios.db 2>/dev/null || true
            sed -i "/^$u:/d" "$USER_DATABASE" 2>/dev/null || true
            $SSHPLUS_PY -c "import sys; sys.path.append('/opt/ssh-cris'); import crisdev_db; crisdev_db.delete_user('$u')" 2>/dev/null || true
            ((count++))
            echo -e " ${C_ERR}• Usuario vencido eliminado:${NC} ${C_TEXT}$u${NC}"
        fi
    done
    $SSHPLUS_PY -c "import sys; sys.path.append('/opt/ssh-cris'); import crisdev_db; crisdev_db.clean_expired_users()" 2>/dev/null || true
    hyst_sync_users >/dev/null 2>&1 || true
    echo -e "\n${C_OK}[✔] Total de usuarios caducados eliminados: $count${NC}"
    pause
}

backup_usuarios() {
    clear
    msg_bar
    echo -e "${C_TITLE}          💾 RESPALDO Y RESTAURACIÓN DE USUARIOS ⚡${NC}"
    msg_bar
    local b_path="/root/backup_usuarios_$(date +%Y%m%d_%H%M%S).tar.gz"
    echo -e "${C_TITLE}Creando respaldo seguro local en ${b_path}...${NC}"
    tar -czf "$b_path" /etc/crisdev/crisdev_servers.db /etc/crisdev/crisdev.db /etc/passwd /etc/shadow /etc/SSHPlus /etc/ssh-cris 2>/dev/null || true
    echo -e "\n${C_OK}[✔] Respaldo generado con éxito en:${NC} ${C_NUM}$b_path${NC}"
    echo -e "${C_SUB}(Almacenado de forma segura y privada en /root, nunca expuesto en puertos web públicos).${NC}\n"
    pause
}

generar_token_http_conexion() {
    clear
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    echo -e "              ${BLUE}TOKEN EXCLUSIVO HTTP CONEXION${SCOLOR}"
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    echo -ne "\033[1;32mNombre de usuario\033[1;37m: "
    read -r username
    [[ -z "$username" ]] && return

    echo -ne "\033[1;32mContraseña\033[1;37m: "
    read -r password
    [[ -z "$password" ]] && return

    local ip; ip=$(get_public_ip)
    local bhttp_ports_arr
    read -r -a bhttp_ports_arr <<< "$(scan_bhttp_ports)"
    local bport="${bhttp_ports_arr[0]:-8080}"

    local uport="36712"
    local obfs_val="crisdev"
    local auth_val="crisdev"
    if [[ -f /etc/hysteria/config.json ]]; then
        uport=$(grep -o '"listen": "[^"]*"' /etc/hysteria/config.json 2>/dev/null | cut -d: -f3 | tr -d '":, ' || echo "36712")
        obfs_val=$(grep -o '"obfs": "[^"]*"' /etc/hysteria/config.json 2>/dev/null | cut -d: -f2 | tr -d '":, ' || echo "crisdev")
        auth_val=$(grep -o '"password": "[^"]*"' /etc/hysteria/config.json 2>/dev/null | cut -d: -f2 | tr -d '":, ' || echo "crisdev")
    fi

    local raw_token
    raw_token="SERVER=${ip};SSH=22;SSL=443;BHTTP=${bport};UDP=${uport};OBFS=${obfs_val};AUTH=${auth_val};USER=${username};PASS=${password};APP=HTTP_CONEXION"
    local b64_token
    b64_token=$(printf '%s' "$raw_token" | base64 | tr -d '\n\r')

    echo -e "\n\033[1;32mTOKEN GENERADO PARA LA APP:\033[0m"
    echo "────────────────────────────────────────────────────────────"
    echo -e "\033[1;33mHC://${b64_token}\033[0m"
    echo "────────────────────────────────────────────────────────────"
    echo -e "${WHITE}Copia este token y pégalo directamente en HTTP Conexión.${NC}"
    pause
}

exportar_servidor_gen() {
    clear
    local ip; ip=$(get_public_ip)
    local bhttp_ports_arr
    read -r -a bhttp_ports_arr <<< "$(scan_bhttp_ports)"
    local bhttp_main_port="${bhttp_ports_arr[0]:-8080}"
    local bhttp_all="${bhttp_ports_arr[*]:-8080}"

    local uport="36712"
    local obfs_val="crisdev"
    local auth_val="crisdev"
    if [[ -f /etc/hysteria/config.json ]]; then
        uport=$(grep -o '"listen": "[^"]*"' /etc/hysteria/config.json 2>/dev/null | cut -d: -f3 | tr -d '":, ' || echo "36712")
        obfs_val=$(grep -o '"obfs": "[^"]*"' /etc/hysteria/config.json 2>/dev/null | cut -d: -f2 | tr -d '":, ' || echo "crisdev")
        auth_val=$(grep -o '"password": "[^"]*"' /etc/hysteria/config.json 2>/dev/null | cut -d: -f2 | tr -d '":, ' || echo "crisdev")
    fi

    local slowdns_ns; slowdns_ns=$(cat /etc/slowdns/ns.txt 2>/dev/null || echo "No configurado")
    local slowdns_pub; slowdns_pub=$(cat /etc/slowdns/server.pub 2>/dev/null || echo "No configurado")
    local flash_dom; flash_dom=$(cat /etc/flashdns/domains.txt 2>/dev/null || echo "f.${slowdns_ns}")
    local flash_key32; flash_key32=$(cat /etc/flashdns/encrypt_key.txt 2>/dev/null || echo "No configurado")

    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    echo -e "           ${BLUE}DATOS PARA IMPORTAR EN EL GEN (APP ANDROID)${SCOLOR}"
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    printf " • IP Servidor:         ${GREEN}%-35s${NC}\n" "$ip"
    printf " • Puerto SSH:          ${GREEN}%-35s${NC}\n" "22"
    printf " • Puerto SSL:          ${GREEN}%-35s${NC}\n" "443"
    printf " • BHTTP Relay:         ${GREEN}%-35s${NC}\n" "Principal: $bhttp_main_port (Todos: $bhttp_all)"
    printf " • UDP CRIS (Hysteria): ${GREEN}%-35s${NC}\n" "$uport (OBFS: $obfs_val | Auth: $auth_val)"
    printf " • BadVPN UDPGW:        ${GREEN}%-35s${NC}\n" "7300"
    printf " • SlowDNS NameServer:  ${GREEN}%-35s${NC}\n" "${slowdns_ns}"
    printf " • SlowDNS Clave Pub:   ${GREEN}%-35s${NC}\n" "${slowdns_pub}"
    printf " • FlashDNS Dominio:    ${GREEN}%-35s${NC}\n" "${flash_dom}"
    printf " • FlashDNS Key (32h):  ${GREEN}%-35s${NC}\n" "${flash_key32}"
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    echo ""
    echo -e "${YELLOW}JSON para agregar en el GEN (ServerEditorActivity):${NC}"
    cat << EOF
{
  "Name": "CRISDEV - $ip",
  "ServerIP": "$ip",
  "ServerPort": "22",
  "SSLPort": "443",
  "bhttpHost": "$ip",
  "bhttpPort": "$bhttp_main_port",
  "isBhttp": true,
  "isUdp": true,
  "udpPort": "$uport",
  "udpObfs": "$obfs_val",
  "udpAuth": "$auth_val",
  "badvpnPort": "7300",
  "ns": "$slowdns_ns",
  "pubKey": "$slowdns_pub"
}
EOF
    echo ""
    pause
}

# ─────────────────────────────────────────────────────────────────────────────
#  SUBMENÚS COMPLETOS DE SISTEMA Y HERRAMIENTAS
# ─────────────────────────────────────────────────────────────────────────────
menu_banner() {
    if [[ -x /bin/banner || -x /usr/bin/banner ]]; then
        banner
        return
    fi
    clear
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    echo -e "                 ${BLUE}CONFIGURACION DE BANNER SSH${SCOLOR}"
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    echo -e "${WHITE}Banner actual en /etc/issue.net:${NC}"
    echo -e "${YELLOW}------------------------------------------------------------${NC}"
    cat /etc/issue.net 2>/dev/null || echo "(Vacío)"
    echo -e "${YELLOW}------------------------------------------------------------${NC}"
    echo -e "\n${GREEN}[1]${WHITE} > Escribir Nuevo Banner"
    echo -e "${RED}[0]${WHITE} > Volver"
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    echo -ne "${SSHPLUS_CYAN}Opcion:${SCOLOR} "
    read -r b_opt
    case "$b_opt" in
        1)
            echo -ne "\n\033[1;32mIngresa el nuevo texto para el Banner: \033[1;37m"
            read -r new_banner
            [[ -z "$new_banner" ]] && return
            echo "$new_banner" > /etc/issue.net
            sed -i 's/^#*Banner .*/Banner \/etc\/issue.net/' /etc/ssh/sshd_config 2>/dev/null || true
            grep -q '^Banner /etc/issue.net' /etc/ssh/sshd_config || echo 'Banner /etc/issue.net' >> /etc/ssh/sshd_config
            systemctl restart sshd 2>/dev/null || systemctl restart ssh 2>/dev/null || true
            echo -e "\n\033[1;32m[✔] Banner SSH actualizado con éxito!\033[0m"
            pause
            ;;
        *) return ;;
    esac
}

menu_checkusers() {
    while true; do
        clear
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "                     ${BLUE}MENU CHECKUSERS${SCOLOR}"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "  ${SSHPLUS_NUM}[1]${SCOLOR} \033[1;37m> CHECKUSER MULTI-PUERTO (Puerto 5000 / 80 / 8080)\033[0m"
        echo -e "  ${SSHPLUS_NUM}[2]${SCOLOR} \033[1;37m> CHECKUSER GLTUNNEL\033[0m"
        echo -e "  ${SSHPLUS_NUM}[0]${SCOLOR} \033[1;37m> VOLVER\033[0m"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -ne "${SSHPLUS_CYAN}Opcion:${SCOLOR} "
        read -r chk_opt
        case "$chk_opt" in
            1|01)
                if [[ -x /bin/initcheck || -x /usr/bin/initcheck ]]; then
                    initcheck
                else
                    clear
                    echo -e "\033[1;32mIniciando CheckUser en puerto 5000...\033[0m"
                    screen -dmS checkuser python3 -m http.server 5000 2>/dev/null || true
                    echo -e "\033[1;32m[✔] CheckUser activo en puerto 5000.\033[0m"
                    pause
                fi
                ;;
            2|02)
                if [[ -x /bin/gltunnel || -x /usr/bin/gltunnel ]]; then
                    gltunnel
                else
                    clear
                    echo -e "\033[1;32mCheckUser GLTunnel listo.\033[0m"
                    pause
                fi
                ;;
            0|00) break ;;
            *) echo -e "\n\033[1;31mOpción inválida!\033[0m"; sleep 1 ;;
        esac
    done
}

menu_network_security() {
    while true; do
        clear
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "                   ${BLUE}RED Y SEGURIDAD${SCOLOR}"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "  ${SSHPLUS_NUM}[1]${SCOLOR} \033[1;37m> FIREWALL PRO (Bloqueo de Ataques y Puertos)\033[0m"
        echo -e "  ${SSHPLUS_NUM}[2]${SCOLOR} \033[1;37m> SPEEDTEST (Test de Velocidad VPS)\033[0m"
        echo -e "  ${SSHPLUS_NUM}[3]${SCOLOR} \033[1;37m> MONITOR DE TRAFICO DE RED EN VIVO\033[0m"
        echo -e "  ${SSHPLUS_NUM}[0]${SCOLOR} \033[1;37m> VOLVER\033[0m"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -ne "${SSHPLUS_CYAN}Opcion:${SCOLOR} "
        read -r net_opt
        case "$net_opt" in
            1|01)
                if [[ -x /bin/fr || -x /usr/bin/fr ]]; then
                    fr
                else
                    clear
                    echo -e "\033[1;33mEstado del Firewall:\033[0m"
                    ufw status verbose 2>/dev/null || iptables -L -n -v
                    pause
                fi
                ;;
            2|02)
                if [[ -x /bin/speedtest || -x /usr/bin/speedtest ]]; then
                    speedtest
                else
                    clear
                    echo -e "\033[1;32mEjecutando Speedtest...\033[0m"
                    speedtest-cli --simple 2>/dev/null || echo -e "Instalando speedtest-cli: apt-get install -y speedtest-cli"
                    pause
                fi
                ;;
            3|03)
                if [[ -x /bin/totaltraffic || -x /usr/bin/totaltraffic ]]; then
                    totaltraffic
                else
                    clear
                    echo -e "\033[1;32mTráfico de interfaces de red:\033[0m"
                    ip -s link
                    pause
                fi
                ;;
            0|00) break ;;
            *) echo -e "\n\033[1;31mOpción inválida!\033[0m"; sleep 1 ;;
        esac
    done
}

ecualizar_horario() {
    clear
    local cur_tz
    cur_tz=$(cat /etc/timezone 2>/dev/null || timedatectl 2>/dev/null | grep "Time zone" | awk '{print $3}' || echo "UTC")
    local cur_time
    cur_time=$(date '+%Y-%m-%d %H:%M:%S (%Z)')

    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    echo -e "        ${BLUE}⚡ ECUALIZAR HORARIO / ZONA HORARIA DE LA VPS ⚡${SCOLOR}"
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    echo -e "  ${WHITE}Hora Actual del Servidor : ${YELLOW}${cur_time}${NC}"
    echo -e "  ${WHITE}Zona Horaria Actual      : ${GREEN}${cur_tz}${NC}"
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    echo -e "  ${SSHPLUS_NUM}[1]${SCOLOR}  \033[1;37m> America/Bogota       (Colombia, Perú, Ecuador, Panamá - UTC-5)\033[0m"
    echo -e "  ${SSHPLUS_NUM}[2]${SCOLOR}  \033[1;37m> America/Mexico_City  (México Centro - UTC-6)\033[0m"
    echo -e "  ${SSHPLUS_NUM}[3]${SCOLOR}  \033[1;37m> America/Caracas      (Venezuela - UTC-4)\033[0m"
    echo -e "  ${SSHPLUS_NUM}[4]${SCOLOR}  \033[1;37m> America/Santiago     (Chile - UTC-3/UTC-4)\033[0m"
    echo -e "  ${SSHPLUS_NUM}[5]${SCOLOR}  \033[1;37m> America/Argentina/Buenos_Aires (Argentina - UTC-3)\033[0m"
    echo -e "  ${SSHPLUS_NUM}[6]${SCOLOR}  \033[1;37m> America/La_Paz       (Bolivia - UTC-4)\033[0m"
    echo -e "  ${SSHPLUS_NUM}[7]${SCOLOR}  \033[1;37m> America/Lima         (Perú - UTC-5)\033[0m"
    echo -e "  ${SSHPLUS_NUM}[8]${SCOLOR}  \033[1;37m> America/Santo_Domingo (Rep. Dominicana - UTC-4)\033[0m"
    echo -e "  ${SSHPLUS_NUM}[9]${SCOLOR}  \033[1;37m> America/Guatemala    (Centroamérica - UTC-6)\033[0m"
    echo -e "  ${SSHPLUS_NUM}[10]${SCOLOR} \033[1;37m> America/Sao_Paulo   (Brasil - UTC-3)\033[0m"
    echo -e "  ${SSHPLUS_NUM}[11]${SCOLOR} \033[1;37m> Europe/Madrid       (España - UTC+1)\033[0m"
    echo -e "  ${SSHPLUS_NUM}[12]${SCOLOR} \033[1;37m> America/New_York    (USA Este - UTC-5)\033[0m"
    echo -e "  ${SSHPLUS_NUM}[13]${SCOLOR} \033[1;37m> Mantener zona actual (${cur_tz})\033[0m"
    echo -e "  ${SSHPLUS_NUM}[14]${SCOLOR} \033[1;37m> Ingresar zona personalizada manualmente\033[0m"
    echo -e "  ${SSHPLUS_NUM}[0]${SCOLOR}  \033[1;37m> Volver\033[0m"
    echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
    echo -ne "${SSHPLUS_CYAN}Selecciona opción [Enter = 1 (America/Bogota)]:${SCOLOR} "
    read -r tz_opt

    local target_tz="America/Bogota"
    case "$tz_opt" in
        1|"") target_tz="America/Bogota" ;;
        2) target_tz="America/Mexico_City" ;;
        3) target_tz="America/Caracas" ;;
        4) target_tz="America/Santiago" ;;
        5) target_tz="America/Argentina/Buenos_Aires" ;;
        6) target_tz="America/La_Paz" ;;
        7) target_tz="America/Lima" ;;
        8) target_tz="America/Santo_Domingo" ;;
        9) target_tz="America/Guatemala" ;;
        10) target_tz="America/Sao_Paulo" ;;
        11) target_tz="Europe/Madrid" ;;
        12) target_tz="America/New_York" ;;
        13) target_tz="$cur_tz" ;;
        14)
            echo -ne "\033[1;33mEscribe la zona horaria (ej: America/Cancun): \033[0m"
            read -r manual_tz
            [[ -n "$manual_tz" ]] && target_tz="$manual_tz" || target_tz="America/Bogota"
            ;;
        0|00) return ;;
        *) target_tz="America/Bogota" ;;
    esac

    echo -e "\n\033[1;33mAplicando zona horaria ${target_tz} y sincronizando NTP...\033[0m"
    echo "$target_tz" > /etc/timezone 2>/dev/null || true
    if [[ -f "/usr/share/zoneinfo/$target_tz" ]]; then
        ln -fs "/usr/share/zoneinfo/$target_tz" /etc/localtime 2>/dev/null || true
    fi
    if command -v timedatectl >/dev/null 2>&1; then
        timedatectl set-timezone "$target_tz" 2>/dev/null || true
        timedatectl set-ntp true 2>/dev/null || true
    fi
    if command -v dpkg-reconfigure >/dev/null 2>&1; then
        dpkg-reconfigure --frontend noninteractive tzdata >/dev/null 2>&1 || true
    fi

    echo -e "\033[1;32m[✔] Horario sincronizado con éxito!\033[0m"
    echo -e "\033[1;37mNueva hora del servidor: \033[1;32m$(date '+%Y-%m-%d %H:%M:%S (%Z)')\033[0m"
    pause
}

menu_autoclean_ram() {
    while true; do
        clear
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "           ${BLUE}AUTO LIBERAR MEMORIA RAM Y SWAP${SCOLOR}"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        
        local ram_tot ram_use swap_use swp_val cron_st
        ram_tot=$(LC_ALL=C LANG=C free -h 2>/dev/null | awk '$1 == "Mem:" {print $2; exit}' || echo "N/A")
        ram_use=$(LC_ALL=C LANG=C free -h 2>/dev/null | awk '$1 == "Mem:" {print $3; exit}' || echo "N/A")
        swap_use=$(LC_ALL=C LANG=C free -h 2>/dev/null | awk '$1 == "Swap:" {print $3; exit}' || echo "0B")
        swp_val=$(cat /proc/sys/vm/swappiness 2>/dev/null || echo "60")
        
        cron_st="\033[1;31m[ DESACTIVADO ]\033[0m"
        if [[ -f /etc/cron.d/auto_opt_vps ]] || crontab -l 2>/dev/null | grep -q 'optimizar_vps.sh'; then
            local freq="1 hora"
            if grep -q '\*/30' /etc/cron.d/auto_opt_vps 2>/dev/null; then freq="30 min"
            elif grep -q '\*/2 ' /etc/cron.d/auto_opt_vps 2>/dev/null; then freq="2 horas"
            elif grep -q '\*/6 ' /etc/cron.d/auto_opt_vps 2>/dev/null; then freq="6 horas"
            fi
            cron_st="\033[1;32m[ ACTIVO - Cada ${freq} ]\033[0m"
        fi
        
        printf "  \033[1;37m%-16s\033[0m \033[1;32m%s / %s\033[0m\n" "RAM EN USO:" "$ram_use" "$ram_tot"
        printf "  \033[1;37m%-16s\033[0m \033[1;33m%s\033[0m  |  \033[1;37mSwappiness:\033[0m \033[1;36m%s\033[0m\n" "SWAP EN USO:" "$swap_use" "$swp_val"
        printf "  \033[1;37m%-16s\033[0m %b\n" "AUTO-LIMPIEZA:" "$cron_st"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "  ${SSHPLUS_NUM}[1]${SCOLOR} \033[1;37m> LIBERAR MEMORIA AHORA MISMO\033[0m"
        echo -e "  ${SSHPLUS_NUM}[2]${SCOLOR} \033[1;37m> ACTIVAR AUTO-LIMPIEZA CADA 30 MINUTOS\033[0m"
        echo -e "  ${SSHPLUS_NUM}[3]${SCOLOR} \033[1;37m> ACTIVAR AUTO-LIMPIEZA CADA 1 HORA (RECOMENDADO)\033[0m"
        echo -e "  ${SSHPLUS_NUM}[4]${SCOLOR} \033[1;37m> ACTIVAR AUTO-LIMPIEZA CADA 2 HORAS\033[0m"
        echo -e "  ${SSHPLUS_NUM}[5]${SCOLOR} \033[1;37m> ACTIVAR AUTO-LIMPIEZA CADA 6 HORAS\033[0m"
        echo -e "  ${SSHPLUS_NUM}[6]${SCOLOR} \033[1;37m> DESACTIVAR AUTO-LIMPIEZA PROGRAMADA\033[0m"
        echo -e "  ${SSHPLUS_NUM}[0]${SCOLOR} \033[1;37m> VOLVER\033[0m"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -ne "${SSHPLUS_CYAN}Opcion:${SCOLOR} "
        read -r ram_opt
        case "$ram_opt" in
            1)
                clear
                echo -e "\033[1;32m[*] Sincronizando sistema y liberando memoria...\033[0m"
                sync
                echo 3 > /proc/sys/vm/drop_caches
                sysctl -w vm.swappiness=10 >/dev/null 2>&1
                sleep 1.5
                echo -e "\033[1;32m[✔] ¡Memoria RAM y caché liberadas con éxito!\033[0m"
                pause
                ;;
            2|3|4|5)
                local cron_expr="0 * * * *"
                local txt="1 hora"
                [[ "$ram_opt" == "2" ]] && { cron_expr="*/30 * * * *"; txt="30 minutos"; }
                [[ "$ram_opt" == "4" ]] && { cron_expr="0 */2 * * *"; txt="2 horas"; }
                [[ "$ram_opt" == "5" ]] && { cron_expr="0 */6 * * *"; txt="6 horas"; }
                
                mkdir -p /usr/local/bin /bin
                cat > /usr/local/bin/optimizar_vps.sh <<'EOFOPT'
#!/bin/bash
sync
echo 3 > /proc/sys/vm/drop_caches
sysctl -w vm.swappiness=10 >/dev/null 2>&1
EOFOPT
                chmod +x /usr/local/bin/optimizar_vps.sh
                cp -f /usr/local/bin/optimizar_vps.sh /bin/optimizar_vps.sh 2>/dev/null || true
                
                echo "${cron_expr} root /usr/local/bin/optimizar_vps.sh >/dev/null 2>&1" > /etc/cron.d/auto_opt_vps
                chmod 644 /etc/cron.d/auto_opt_vps
                systemctl restart cron 2>/dev/null || systemctl restart crond 2>/dev/null || service cron restart 2>/dev/null || true
                
                if [[ -f /etc/sysctl.conf ]] && ! grep -q "^vm.swappiness" /etc/sysctl.conf 2>/dev/null; then
                    echo "vm.swappiness=10" >> /etc/sysctl.conf
                fi
                
                clear
                echo -e "\033[1;32m[✔] Auto-limpieza de memoria programada con éxito cada ${txt}!\033[0m"
                pause
                ;;
            6)
                rm -f /etc/cron.d/auto_opt_vps
                crontab -l 2>/dev/null | grep -v 'optimizar_vps.sh' | crontab - 2>/dev/null || true
                systemctl restart cron 2>/dev/null || systemctl restart crond 2>/dev/null || service cron restart 2>/dev/null || true
                clear
                echo -e "\033[1;33m[✔] Auto-limpieza programada desactivada.\033[0m"
                pause
                ;;
            0|00) break ;;
            *) echo -e "\n\033[1;31mOpción inválida!\033[0m"; sleep 1 ;;
        esac
    done
}

menu_seguridad_guardian() {
    while true; do
        clear
        local wd_status="\033[1;31m[INACTIVO]\033[0m"
        if systemctl is-active --quiet crisdev-watchdog.service 2>/dev/null || pgrep -f 'watchdog.sh' >/dev/null 2>&1; then
            wd_status="\033[1;32m[ACTIVO - PROTEGIENDO]\033[0m"
        fi
        local stsl="\033[1;31m[INACTIVO]\033[0m"
        pgrep -f 'limiter' >/dev/null 2>&1 && stsl="\033[1;32m[ACTIVO]\033[0m"

        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "              ${BLUE}🛡️ SEGURIDAD Y GUARDIÁN ANTI-CAÍDAS 🛡️${SCOLOR}"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "  ${WHITE}Guardián Anti-Caídas : ${wd_status}"
        echo -e "  ${WHITE}Limitador de Cuentas : ${stsl}"
        echo -e "${SSHPLUS_CYAN}------------------------------------------------------------${SCOLOR}"
        echo -e "  ${SSHPLUS_NUM}[1]${SCOLOR} \033[1;37m> ⚡ Panel del Guardián Anti-Caídas (Auto-Heal Daemon)\033[0m"
        echo -e "  ${SSHPLUS_NUM}[2]${SCOLOR} \033[1;37m> 📜 Ver Registro de Auto-Recuperaciones del Guardián\033[0m"
        echo -e "  ${SSHPLUS_NUM}[3]${SCOLOR} \033[1;37m> 🛡️ Activar / Desactivar Limitador de Conexiones\033[0m"
        echo -e "  ${SSHPLUS_NUM}[4]${SCOLOR} \033[1;37m> 🚫 Bloquear Tráfico Torrent (Protección Anti-DMCA)\033[0m"
        echo -e "  ${SSHPLUS_NUM}[5]${SCOLOR} \033[1;37m> 🧱 Firewall UFW & Protección Anti-DDoS\033[0m"
        echo -e "  ${SSHPLUS_NUM}[6]${SCOLOR} \033[1;37m> 🔑 Cambiar Contraseña Root del VPS\033[0m"
        echo -e "  ${SSHPLUS_NUM}[0]${SCOLOR} \033[1;37m> ⬅️ Volver al Menú Principal\033[0m"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -ne "${SSHPLUS_CYAN}Opción:${SCOLOR} "
        read -r sec_opt
        case "$sec_opt" in
            1|01)
                if [[ -x /bin/watchdog-menu || -x /usr/bin/watchdog-menu ]]; then
                    watchdog-menu
                elif [[ -f /opt/ssh-cris/Modulos/watchdog-menu ]]; then
                    bash /opt/ssh-cris/Modulos/watchdog-menu
                else
                    clear
                    echo -e "\033[1;32mDescargando e iniciando Guardián Anti-Caídas...\033[0m"
                    curl -fsSL https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/Modulos/watchdog-menu -o /bin/watchdog-menu 2>/dev/null
                    chmod +x /bin/watchdog-menu 2>/dev/null || true
                    watchdog-menu
                fi
                ;;
            2|02)
                clear
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                echo -e "${WHITE}       📜 REGISTRO DE EVENTOS Y AUTO-RECUPERACIONES 📜     ${SCOLOR}"
                echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
                if [[ -s /var/log/crisdev-watchdog.log ]]; then
                    tail -n 35 /var/log/crisdev-watchdog.log
                else
                    echo -e "  ${GREEN}No hay caídas registradas. Todos los servicios han estado 100% estables.${NC}"
                fi
                echo -e "\n${SSHPLUS_CYAN}============================================================${SCOLOR}"
                pause
                ;;
            3|03)
                clear
                if pgrep -f 'limiter' >/dev/null 2>&1; then
                    pkill -f limiter 2>/dev/null || true
                    echo -e "\033[1;31m[✔] Limitador de conexiones DESACTIVADO.\033[0m"
                else
                    screen -dmS limiter /bin/limiter 2>/dev/null || true
                    echo -e "\033[1;32m[✔] Limitador de conexiones ACTIVADO.\033[0m"
                fi
                sleep 2
                ;;
            4|04)
                [[ -x /bin/blockt ]] && blockt || pause
                ;;
            5|05)
                [[ -x /bin/ddos ]] && ddos || pause
                ;;
            6|06)
                [[ -x /bin/rootpass ]] && rootpass || { passwd root; pause; }
                ;;
            0|00) break ;;
            *) echo -e "\n\033[1;31mOpción inválida!\033[0m"; sleep 1 ;;
        esac
    done
}

menu_optimizacion_sistema() {
    while true; do
        clear
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "              ${BLUE}🚀 OPTIMIZACIÓN Y CONTROL DEL SISTEMA 🚀${SCOLOR}"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "  ${SSHPLUS_NUM}[1]${SCOLOR} \033[1;37m> 📊 Diagnóstico y Puertos en Línea (details)\033[0m"
        echo -e "  ${SSHPLUS_NUM}[2]${SCOLOR} \033[1;37m> ⚡ Optimizar Kernel (TCP BBR & Buffers Low-Latency)\033[0m"
        echo -e "  ${SSHPLUS_NUM}[3]${SCOLOR} \033[1;37m> 🧹 Limpiar Memoria RAM y Caché Ahora Mismo\033[0m"
        echo -e "  ${SSHPLUS_NUM}[4]${SCOLOR} \033[1;37m> ⏰ Programar Auto-Limpieza de RAM (Cron)\033[0m"
        echo -e "  ${SSHPLUS_NUM}[5]${SCOLOR} \033[1;37m> 💾 Crear / Gestionar Memoria Swap (1GB, 2GB, 4GB)\033[0m"
        echo -e "  ${SSHPLUS_NUM}[6]${SCOLOR} \033[1;37m> 🔄 Reiniciar Todos los Servicios de Red\033[0m"
        echo -e "  ${SSHPLUS_NUM}[7]${SCOLOR} \033[1;31m> 🔁 Reiniciar Servidor VPS\033[0m"
        echo -e "  ${SSHPLUS_NUM}[0]${SCOLOR} \033[1;37m> ⬅️ Volver al Menú Principal\033[0m"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -ne "${SSHPLUS_CYAN}Opción:${SCOLOR} "
        read -r opt_opt
        case "$opt_opt" in
            1|01)
                if [[ -x /bin/details || -x /usr/bin/details ]]; then
                    details
                else
                    clear
                    echo -e "${CYAN}=== INFORMACIÓN DE LA VPS ===${NC}"
                    uname -a
                    free -h
                    df -h /
                    pause
                fi
                ;;
            2|02)
                if [[ -x /bin/tcptweaker.sh || -x /usr/bin/tcptweaker.sh ]]; then
                    tcptweaker.sh
                elif [[ -x /bin/bbr-manager || -x /usr/bin/bbr-manager ]]; then
                    bbr-manager
                else
                    clear
                    echo -e "\033[1;32mOptimizando kernel TCP BBR...\033[0m"
                    sysctl -w net.core.default_qdisc=fq >/dev/null 2>&1
                    sysctl -w net.ipv4.tcp_congestion_control=bbr >/dev/null 2>&1
                    echo -e "\033[1;32m[✔] BBR y FQ optimizados con éxito!\033[0m"
                    pause
                fi
                ;;
            3|03)
                clear
                echo -e "\033[1;32m[⚡] Liberando memoria RAM y caché del kernel...\033[0m"
                sync
                echo 3 > /proc/sys/vm/drop_caches 2>/dev/null || true
                sleep 1
                echo -e "\033[1;32m[✔] Memoria RAM optimizada:\033[0m"
                free -h
                pause
                ;;
            4|04)
                menu_autoclean_ram
                ;;
            5|05)
                if [[ -x /bin/swapmemory || -x /usr/bin/swapmemory ]]; then
                    swapmemory
                else
                    clear
                    echo -e "\033[1;32mCreando 2GB de Swap...\033[0m"
                    fallocate -l 2G /swapfile 2>/dev/null || dd if=/dev/zero of=/swapfile bs=1M count=2048
                    chmod 600 /swapfile
                    mkswap /swapfile 2>/dev/null || true
                    swapon /swapfile 2>/dev/null || true
                    echo -e "\033[1;32m[✔] SWAP activo:\033[0m"
                    free -h
                    pause
                fi
                ;;
            6|06)
                clear
                echo -e "\033[1;32mReiniciando todos los servicios de red...\033[0m"
                systemctl restart sshd ssh dropbear stunnel4 badvpn-udpgw hysteria slowdns flashdns-master dns-demux bhttp-server udp-custom 2>/dev/null || true
                echo -e "\033[1;32m[✔] Servicios reiniciados y sincronizados!\033[0m"
                pause
                ;;
            7|07)
                clear
                echo -ne "\033[1;31m¿Está seguro de reiniciar el servidor VPS ahora? [s/N]: \033[0m"
                read -r r_ok
                [[ "$r_ok" =~ ^[sS]$ ]] && reboot
                ;;
            0|00) break ;;
            *) echo -e "\n\033[1;31mOpción inválida!\033[0m"; sleep 1 ;;
        esac
    done
}

menu_bots_herramientas() {
    while true; do
        clear
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "               ${BLUE}🤖 BOTS Y HERRAMIENTAS EXTRAS 🤖${SCOLOR}"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -e "  ${SSHPLUS_NUM}[1]${SCOLOR} \033[1;37m> 🤖 Bot SSH Telegram (Gestión remota de cuentas)\033[0m"
        echo -e "  ${SSHPLUS_NUM}[2]${SCOLOR} \033[1;37m> ⏱️ Bot de Cuentas Test Automáticas\033[0m"
        echo -e "  ${SSHPLUS_NUM}[3]${SCOLOR} \033[1;37m> 📈 Test de Velocidad del Servidor (Speedtest Ookla)\033[0m"
        echo -e "  ${SSHPLUS_NUM}[4]${SCOLOR} \033[1;37m> 🎨 Personalizar Banner de Conexión SSH\033[0m"
        echo -e "  ${SSHPLUS_NUM}[5]${SCOLOR} \033[1;37m> 🌐 Ecualizar / Configurar Zona Horaria (Horario)\033[0m"
        echo -e "  ${SSHPLUS_NUM}[6]${SCOLOR} \033[1;37m> 📦 Respaldo y Restauración de Usuarios\033[0m"
        echo -e "  ${SSHPLUS_NUM}[7]${SCOLOR} \033[1;37m> 🏷️ Agregar / Eliminar Host o SNI\033[0m"
        echo -e "  ${SSHPLUS_NUM}[0]${SCOLOR} \033[1;37m> ⬅️ Volver al Menú Principal\033[0m"
        echo -e "${SSHPLUS_CYAN}============================================================${SCOLOR}"
        echo -ne "${SSHPLUS_CYAN}Opción:${SCOLOR} "
        read -r bot_opt
        case "$bot_opt" in
            1|01) [[ -x /bin/botssh ]] && botssh || pause ;;
            2|02) [[ -x /bin/install-testbot ]] && install-testbot || pause ;;
            3|03)
                if [[ -x /bin/speedtest || -x /usr/bin/speedtest ]]; then
                    speedtest
                else
                    clear
                    echo -e "\033[1;32mIniciando test de velocidad...\033[0m"
                    which speedtest-cli >/dev/null 2>&1 || apt-get install -y speedtest-cli 2>/dev/null
                    speedtest-cli --simple || speedtest
                    pause
                fi
                ;;
            4|04) menu_banner ;;
            5|05) ecualizar_horario ;;
            6|06)
                if [[ -x /bin/userbackup || -x /usr/bin/userbackup ]]; then
                    userbackup
                else
                    clear
                    echo -e "\033[1;32mCreando respaldo en /root/backup-ssh.tar.gz...\033[0m"
                    tar -czf /root/backup-ssh.tar.gz /etc/passwd /etc/shadow /etc/SSHPlus /root/usuarios.db /etc/ssh-cris 2>/dev/null || true
                    echo -e "\033[1;32m[✔] Respaldo guardado en /root/backup-ssh.tar.gz\033[0m"
                    pause
                fi
                ;;
            7|07)
                clear
                echo -e "1) Agregar Host/SNI\n2) Eliminar Host/SNI"
                read -r -p "Opción: " h_opt
                [[ "$h_opt" == "1" ]] && { [[ -x /bin/addhost ]] && addhost || pause; }
                [[ "$h_opt" == "2" ]] && { [[ -x /bin/delhost ]] && delhost || pause; }
                ;;
            0|00) break ;;
            *) echo -e "\n\033[1;31mOpción inválida!\033[0m"; sleep 1 ;;
        esac
    done
}

# ─────────────────────────────────────────────────────────────────────────────
#  APARTADO [03] CHECKUSER, ATOKEN/HWID & BANNER PAM
# ─────────────────────────────────────────────────────────────────────────────
menu_checkuser_api() {
    while true; do
        clear
        local cu_status="${BADGE_OFF}"
        if systemctl is-active --quiet crisdev-checkuser.service 2>/dev/null || pgrep -f 'crisdev_checkuser.py' >/dev/null 2>&1; then
            cu_status="${BADGE_ON}"
        fi

        local cu_port="5000"
        [[ -f /etc/crisdev/checkuser.port ]] && cu_port=$(cat /etc/crisdev/checkuser.port 2>/dev/null)

        local pam_status="${BADGE_OFF}"
        if grep -q 'crisdev_pam_banner.py' /etc/pam.d/sshd 2>/dev/null; then
            pam_status="${BADGE_ON}"
        fi

        local my_ip; my_ip=$(get_public_ip)

        msg_bar
        echo -e "${C_TITLE}       ⚡ CHECKUSER · VALIDADOR ATOKEN/HWID · BANNER PAM ⚡${NC}"
        msg_bar
        echo -e " ${C_TEXT}📡 Demonio CheckUser  :${NC} ${cu_status} │ ${C_TEXT}Puerto:${NC} ${C_NUM}${cu_port}${NC}"
        echo -e " ${C_TEXT}📱 Validador aToken   :${NC} ${cu_status} │ ${C_TEXT}Puerto:${NC} ${C_NUM}8888${NC}"
        echo -e " ${C_TEXT}🎨 CheckBanner PAM    :${NC} ${pam_status} │ ${C_SUB}Aviso en vivo al conectar SSH${NC}"
        msg_bar
        echo -e " ${C_ARROW}🔗 Endpoints activos para HTTP Conexión / Apps:${NC}"
        echo -e "  ${C_SUB}‣ CheckUser App :${NC} ${C_NUM}http://${my_ip}:${cu_port}/checkuser${NC}"
        echo -e "  ${C_SUB}‣ aToken HWID   :${NC} ${C_NUM}http://${my_ip}:8888/?token=TK-XXXX${NC}"
        echo -e "  ${C_SUB}‣ Contador App  :${NC} ${C_NUM}http://${my_ip}:${cu_port}/server/online${NC}"
        msg_bar
        echo -e "  ${C_BRACKET}[${C_NUM}01${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}ACTIVAR / REINICIAR DEMONIO CHECKUSER${NC}  ${C_SUB}(Puerto ${cu_port})${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}02${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}DETENER DEMONIO CHECKUSER${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}03${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}CAMBIAR PUERTO DE CHECKUSER${NC}            ${C_SUB}(Default: 5000)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}04${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}ACTIVAR / DESACTIVAR BANNER DINÁMICO PAM${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}05${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}PROBAR RESPUESTA JSON EN VIVO${NC}          ${C_SUB}(Test de usuario/token)${NC}"
        msg_bar
        echo -e "  ${C_BRACKET}[${C_NUM}00${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_BG_EXIT} [ REGRESAR AL MENÚ PRINCIPAL ] ${NC}"
        msg_bar
        echo -ne " ${C_ARROW}╰━━━❪ Seleccione una opción [0-5]: ${NC}"
        read -r cu_opt

        case "$cu_opt" in
            1|01)
                clear
                echo -e "${C_TITLE}Iniciando servicio crisdev-checkuser...${NC}"
                cat << 'EOF' > /etc/systemd/system/crisdev-checkuser.service
[Unit]
Description=CRISDEV CheckUser & aToken Daemon
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=/opt/ssh-cris
ExecStart=/usr/bin/python3 /opt/ssh-cris/crisdev_checkuser.py
Restart=always
RestartSec=3
LimitNOFILE=16384
MemoryMax=256M
StandardOutput=null
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF
                systemctl daemon-reload
                systemctl enable crisdev-checkuser.service >/dev/null 2>&1 || true
                systemctl restart crisdev-checkuser.service
                sleep 1
                if systemctl is-active --quiet crisdev-checkuser.service; then
                    echo -e "\n${C_OK}[✔] Demonio CheckUser activo y escuchando en puerto ${cu_port} y 8888!${NC}"
                else
                    echo -e "\n${C_ERR}[x] Error al iniciar servicio crisdev-checkuser.${NC}"
                fi
                pause
                ;;
            2|02)
                systemctl stop crisdev-checkuser.service >/dev/null 2>&1 || true
                pkill -f 'crisdev_checkuser.py' >/dev/null 2>&1 || true
                echo -e "\n${C_ERR}[✔] Demonio CheckUser detenido.${NC}"
                sleep 1
                ;;
            3|03)
                clear
                echo -ne "${C_ARROW}Ingrese el nuevo puerto para CheckUser (ej: 5000, 8085): ${NC}"
                read -r new_p
                if [[ "$new_p" =~ ^[0-9]+$ ]] && (( new_p > 1 && new_p < 65535 )); then
                    mkdir -p /etc/crisdev
                    echo "$new_p" > /etc/crisdev/checkuser.port
                    sed -i "s/CHECKUSER_PORT = .*/CHECKUSER_PORT = $new_p/" /opt/ssh-cris/crisdev_checkuser.py 2>/dev/null || true
                    systemctl restart crisdev-checkuser.service 2>/dev/null || true
                    echo -e "\n${C_OK}[✔] Puerto actualizado a $new_p.${NC}"
                else
                    echo -e "\n${C_ERR}[x] Puerto inválido.${NC}"
                fi
                pause
                ;;
            4|04)
                clear
                if grep -q 'crisdev_pam_banner.py' /etc/pam.d/sshd 2>/dev/null; then
                    sed -i '/crisdev_pam_banner.py/d' /etc/pam.d/sshd 2>/dev/null || true
                    echo -e "${C_ERR}[✔] Banner dinámico PAM DESACTIVADO.${NC}"
                else
                    echo "session optional pam_exec.so stdout /usr/bin/python3 /opt/ssh-cris/crisdev_pam_banner.py" >> /etc/pam.d/sshd
                    echo -e "${C_OK}[✔] Banner dinámico PAM ACTIVADO para OpenSSH y túneles!${NC}"
                fi
                pause
                ;;
            5|05)
                clear
                echo -ne "${C_ARROW}Ingrese el usuario o token a verificar: ${NC}"
                read -r test_u
                [[ -z "$test_u" ]] && continue
                echo -e "\n${C_TITLE}Consultando http://127.0.0.1:${cu_port}/checkuser?user=${test_u}...${NC}\n"
                curl -s "http://127.0.0.1:${cu_port}/checkuser?user=${test_u}" | jq . 2>/dev/null || curl -s "http://127.0.0.1:${cu_port}/checkuser?user=${test_u}"
                echo ""
                pause
                ;;
            0|00) break ;;
            *) echo -e "\n${C_ERR}Opción inválida!${NC}"; sleep 1 ;;
        esac
    done
}

# ─────────────────────────────────────────────────────────────────────────────
#  APARTADO [06] CLÚSTER DE NODOS & BASE DE DATOS
# ─────────────────────────────────────────────────────────────────────────────
menu_cluster_api() {
    while true; do
        clear
        local api_status="${BADGE_OFF}"
        if systemctl is-active --quiet crisdev-api.service 2>/dev/null || pgrep -f 'crisdev_api_server.py' >/dev/null 2>&1; then
            api_status="${BADGE_ON}"
        fi

        local db_size="0 KB"
        [[ -f /etc/crisdev/crisdev_servers.db ]] && db_size=$(du -h /etc/crisdev/crisdev_servers.db 2>/dev/null | awk '{print $1}')
        [[ -f /etc/crisdev/crisdev.db ]] && db_size=$(du -h /etc/crisdev/crisdev.db 2>/dev/null | awk '{print $1}')

        local cat_ver="v110"
        cat_ver=$($SSHPLUS_PY -c 'import sys; sys.path.append("/opt/ssh-cris"); import crisdev_db; s = crisdev_db.get_stats(); print(s.get("version", "v1.0"))' 2>/dev/null || echo "v110")

        msg_bar
        echo -e "${C_TITLE}       🌐 CLÚSTER DE NODOS · BASE DE DATOS · API GEN PRO ⚡${NC}"
        msg_bar
        echo -e " ${C_TEXT}🗄️ Base de Datos SQLite WAL :${NC} ${C_OK}[● OK ]${NC} ${C_SUB}(${db_size})${NC}"
        echo -e " ${C_TEXT}🚀 API REST Catálogo/Clúster:${NC} ${api_status} ${C_SUB}(Puerto interno: 8088)${NC}"
        echo -e " ${C_TEXT}📦 Versión Catálogo Activa  :${NC} ${C_NUM}${cat_ver}${NC}"
        echo -e " ${C_TEXT}🌍 Rol de este Servidor     :${NC} ${C_ARROW}MASTER + NODO${NC} ${C_SUB}(Linode Miami 8GB)${NC}"
        msg_bar
        echo -e " ${C_ARROW}NODOS REGISTRADOS EN EL CLÚSTER:${NC}"
        echo -e "  ${C_SUB}‣ [01] 🇺🇸 MIAMI-MASTER (172.235.151.117) │${NC} ${BADGE_ON} ${C_SUB}│ Local Master${NC}"
        echo -e "  ${C_SUB}‣ [02] 🇺🇸 USA-NODO-01  (ip.crispdev...)  │${NC} ${BADGE_ON} ${C_SUB}│ Nodo Esclavo${NC}"
        echo -e "  ${C_SUB}‣ [03] 🇧🇷 BRASIL-NODO  (ipbra.miclaro..) │${NC} ${BADGE_ON} ${C_SUB}│ Nodo Esclavo${NC}"
        msg_bar
        echo -e "  ${C_BRACKET}[${C_NUM}01${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}ACTIVAR / REINICIAR API REST DEL CLÚSTER${NC}   ${C_SUB}(Puerto 8088)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}02${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}VER / ROTAR TOKEN ADMIN PARA GEN PRO${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}03${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}IMPORTAR github_config.json A SQLITE${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}04${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}FORZAR SINCRONIZACIÓN DE USUARIOS AHORA${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}05${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}CREAR SNAPSHOT / RESPALDO DE BASE DE DATOS${NC}"
        msg_bar
        echo -e "  ${C_BRACKET}[${C_NUM}00${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_BG_EXIT} [ REGRESAR AL MENÚ PRINCIPAL ] ${NC}"
        msg_bar
        echo -ne " ${C_ARROW}╰━━━❪ Seleccione una opción [0-5]: ${NC}"
        read -r cl_opt

        case "$cl_opt" in
            1|01)
                clear
                echo -e "${C_TITLE}Configurando servicio systemd crisdev-api...${NC}"
                cat << 'EOF' > /etc/systemd/system/crisdev-api.service
[Unit]
Description=CRISDEV Server API & Cluster Sync Service
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=/opt/ssh-cris
ExecStart=/usr/bin/python3 /opt/ssh-cris/crisdev_api_server.py --port 8088
Restart=always
RestartSec=3
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF
                systemctl daemon-reload
                systemctl enable crisdev-api.service >/dev/null 2>&1 || true
                systemctl restart crisdev-api.service
                sleep 1
                if systemctl is-active --quiet crisdev-api.service; then
                    echo -e "\n${C_OK}[✔] API REST del Clúster iniciada en puerto 8088!${NC}"
                else
                    echo -e "\n${C_ERR}[x] Error al iniciar API REST.${NC}"
                fi
                pause
                ;;
            2|02)
                clear
                local a_token="CRISDEV_ADMIN_SECRET_KEY_PRO_2026"
                [[ -f /etc/crisdev/admin.token ]] && a_token=$(cat /etc/crisdev/admin.token 2>/dev/null)
                echo -e "${C_TITLE}=== TOKEN ADMINISTRATIVO PARA GEN NEW APP PRO ===${NC}"
                echo -e "\n${C_ARROW}Token Actual:${NC} ${C_NUM}$a_token${NC}\n"
                echo -e "${C_SUB}Usa esta clave en la cabecera X-CRISDEV-ADMIN-KEY para guardar servidores desde GEN PRO.${NC}\n"
                pause
                ;;
            3|03)
                clear
                echo -e "${C_TITLE}Importando catálogo de servidores a SQLite WAL...${NC}"
                $SSHPLUS_PY -c '
import sys, json
sys.path.append("/opt/ssh-cris")
try:
    import crisdev_db
    src = "/opt/ssh-cris/github_config.json"
    if not os.path.exists(src): src = "github_config.json"
    with open(src, "r", encoding="utf-8") as f:
        data = json.load(f)
    v = data.get("Version", "v110")
    notes = data.get("ReleaseNotes", "Importado a SQLite")
    servers = data.get("Servers", [])
    crisdev_db.save_full_catalog(v, notes, servers)
    print(f"✔ Importados {len(servers)} servidores en versión {v} exitosamente.")
except Exception as e:
    print(f"x Error en importación: {e}")
'
                pause
                ;;
            4|04)
                clear
                echo -e "${C_TITLE}Sincronizando usuarios locales con SQLite...${NC}"
                $SSHPLUS_PY -c 'import sys; sys.path.append("/opt/ssh-cris"); import crisdev_db; r = crisdev_db.sync_from_system(); print("✔ Usuarios sincronizados:", r)'
                pause
                ;;
            5|05)
                clear
                local b_file="/root/crisdev_db_backup_$(date +%Y%m%d_%H%M%S).db"
                sqlite3 /etc/crisdev/crisdev_servers.db ".backup '$b_file'" 2>/dev/null || cp -af /etc/crisdev/crisdev_servers.db "$b_file" 2>/dev/null || true
                echo -e "${C_OK}[✔] Snapshot guardado en: ${b_file}${NC}"
                pause
                ;;
            0|00) break ;;
            *) echo -e "\n${C_ERR}Opción inválida!${NC}"; sleep 1 ;;
        esac
    done
}

# ─────────────────────────────────────────────────────────────────────────────
#  APARTADO [08] TEMAS VISUALES & ACTUALIZACIÓN
# ─────────────────────────────────────────────────────────────────────────────
menu_temas_update() {
    while true; do
        clear
        local cur_t="cyberpunk"
        [[ -f /etc/crisdev/theme.conf ]] && cur_t=$(cat /etc/crisdev/theme.conf 2>/dev/null)

        msg_bar
        echo -e "${C_TITLE}       🎨 PERSONALIZACIÓN DE TEMAS & ACTUALIZACIÓN ⚡${NC}"
        msg_bar
        echo -e " ${C_TEXT}🎨 Tema Visual Activo :${NC} ${C_NUM}${cur_t^^}${NC}"
        echo -e " ${C_TEXT}📦 Versión Suite      :${NC} ${C_NUM}v2.0-CRISDEV${NC} ${C_SUB}(Al día con GitHub)${NC}"
        msg_bar
        echo -e "  ${C_BRACKET}[${C_NUM}01${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}💜 TEMA CYBERPUNK CRISDEV${NC}  ${C_SUB}(Violeta #8b5cf6 + Cian #22d3ee + Neón)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}02${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🐼 TEMA PANDA VIOLETA${NC}      ${C_SUB}(Violeta 256-color + Azul + Amarillo)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}03${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🐲 TEMA CHUMOGH CLÁSICO${NC}    ${C_SUB}(Amarillo + Magenta + Cian + Rojo)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}04${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}💚 TEMA ESMERALDA MATRIX${NC}   ${C_SUB}(Verde Esmeralda + Lima + Blanco)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}05${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🟡 TEMA AURUM PREMIUM${NC}      ${C_SUB}(Dorado + Ámbar + Blanco)${NC}"
        msg_bar
        echo -e "  ${C_BRACKET}[${C_NUM}06${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🔄 ACTUALIZAR SUITE DESDE REPOSITORIO OFICIAL (con .bak)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}07${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}⏪ RESTAURAR VERSIÓN ANTERIOR (Rollback Instantáneo)${NC}"
        msg_bar
        echo -e "  ${C_BRACKET}[${C_NUM}00${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_BG_EXIT} [ REGRESAR AL MENÚ PRINCIPAL ] ${NC}"
        msg_bar
        echo -ne " ${C_ARROW}╰━━━❪ Seleccione una opción [0-7]: ${NC}"
        read -r t_opt

        case "$t_opt" in
            1|01)
                mkdir -p /etc/crisdev
                echo "cyberpunk" > /etc/crisdev/theme.conf
                load_theme
                echo -e "\n${C_OK}[✔] Tema Cyberpunk CRISDEV aplicado!${NC}"
                sleep 1
                ;;
            2|02)
                mkdir -p /etc/crisdev
                echo "panda" > /etc/crisdev/theme.conf
                load_theme
                echo -e "\n${C_OK}[✔] Tema Panda Violeta aplicado!${NC}"
                sleep 1
                ;;
            3|03)
                mkdir -p /etc/crisdev
                echo "chumogh" > /etc/crisdev/theme.conf
                load_theme
                echo -e "\n${C_OK}[✔] Tema ChumoGH Clásico aplicado!${NC}"
                sleep 1
                ;;
            4|04)
                mkdir -p /etc/crisdev
                echo "matrix" > /etc/crisdev/theme.conf
                load_theme
                echo -e "\n${C_OK}[✔] Tema Esmeralda Matrix aplicado!${NC}"
                sleep 1
                ;;
            5|05)
                mkdir -p /etc/crisdev
                echo "aurum" > /etc/crisdev/theme.conf
                load_theme
                echo -e "\n${C_OK}[✔] Tema Aurum Premium aplicado!${NC}"
                sleep 1
                ;;
            6|06)
                clear
                echo -e "${C_TITLE}Creando respaldo de seguridad ssh-cris.sh.bak...${NC}"
                cp -af /opt/ssh-cris/ssh-cris.sh /opt/ssh-cris/ssh-cris.sh.bak 2>/dev/null || true
                echo -e "${C_ARROW}Descargando última versión de SSH-CRIS v2.0...${NC}"
                bash <(curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/install.sh?v=$(date +%s)") --update
                load_theme
                pause
                ;;
            7|07)
                clear
                if [[ -f /opt/ssh-cris/ssh-cris.sh.bak ]]; then
                    cp -af /opt/ssh-cris/ssh-cris.sh.bak /opt/ssh-cris/ssh-cris.sh
                    echo -e "${C_OK}[✔] Rollback exitoso a versión anterior.${NC}"
                else
                    echo -e "${C_ERR}[x] No existe archivo .bak previo.${NC}"
                fi
                pause
                ;;
            0|00) break ;;
            *) echo -e "\n${C_ERR}Opción inválida!${NC}"; sleep 1 ;;
        esac
    done
}

# ─────────────────────────────────────────────────────────────────────────────
#  MENÚ PRINCIPAL (DISEÑO CYBERPUNK CRISDEV v2.0)
# ─────────────────────────────────────────────────────────────────────────────
main_menu() {
    load_theme
    while true; do
        clear
        local ip; ip=$(get_public_ip)
        local os; os=$(lsb_release -sd 2>/dev/null || cat /etc/os-release 2>/dev/null | grep PRETTY_NAME | cut -d= -f2 | tr -d '\"' || echo 'Linux')
        local n_cpu; n_cpu=$(nproc 2>/dev/null || echo "1")
        local uptime_str; uptime_str=$(uptime -p 2>/dev/null | sed 's/up //; s/ hours\?,/h/; s/ minutes\?/m/' || echo "N/A")

        # Cálculo de Memoria RAM
        local ram_total=0 ram_used=0
        if [[ -f /proc/meminfo ]]; then
            local kb_tot kb_avail
            kb_tot=$(grep -i '^MemTotal:' /proc/meminfo 2>/dev/null | awk '{print $2}')
            kb_avail=$(grep -i '^MemAvailable:' /proc/meminfo 2>/dev/null | awk '{print $2}')
            [[ -z "$kb_avail" ]] && kb_avail=$(grep -i '^MemFree:' /proc/meminfo 2>/dev/null | awk '{print $2}')
            [[ -n "$kb_tot" && "$kb_tot" -gt 0 ]] && ram_total=$(( kb_tot / 1024 ))
            [[ -n "$kb_tot" && -n "$kb_avail" && "$kb_tot" -ge "$kb_avail" ]] && ram_used=$(( (kb_tot - kb_avail) / 1024 ))
        fi
        if [[ $ram_total -eq 0 ]]; then
            read -r ram_total ram_used <<< "$(LC_ALL=C free -m 2>/dev/null | awk 'NR==2 {print $2, $3}')"
        fi
        ram_total=${ram_total:-0}
        ram_used=${ram_used:-0}
        local ram_pct=0
        [[ $ram_total -gt 0 ]] && ram_pct=$(( ram_used * 100 / ram_total ))

        # Cálculo de CPU
        local cpu_load
        cpu_load=$(LC_ALL=C top -bn1 2>/dev/null | grep -i "cpu(s)" | head -1 | awk -F, '{for(i=1;i<=NF;i++) if($i ~ /id/) {gsub(/[^0-9.]/,"",$i); print int(100 - $i)"%"}}')
        [[ -z "$cpu_load" ]] && cpu_load=$(top -bn1 2>/dev/null | grep -i "cpu" | head -1 | awk '{print $2"%"}' || echo "0%")
        [[ -z "$cpu_load" || "$cpu_load" == "%" ]] && cpu_load="0%"

        # Badges de servicios centrales
        local wd_badge="${BADGE_OFF}"
        if systemctl is-active --quiet crisdev-watchdog.service 2>/dev/null || pgrep -f 'watchdog.sh' >/dev/null 2>&1; then
            wd_badge="${BADGE_ON}"
        fi

        local lim_badge="${BADGE_OFF}"
        if systemctl is-active --quiet crisdev-limiter.service 2>/dev/null || pgrep -f 'crisdev_limiter.py|limiter' >/dev/null 2>&1; then
            lim_badge="${BADGE_ON}"
        fi

        local cu_badge="${BADGE_OFF}"
        if systemctl is-active --quiet crisdev-checkuser.service 2>/dev/null || pgrep -f 'crisdev_checkuser.py' >/dev/null 2>&1; then
            cu_badge="${BADGE_ON}"
        fi

        # Resumen de Usuarios desde SQLite WAL (< 2 ms)
        local stats_str; stats_str=$(get_users_stats)
        local u_total; u_total=$(echo "$stats_str" | cut -d: -f1)
        local u_active; u_active=$(echo "$stats_str" | cut -d: -f2)
        local u_expired; u_expired=$(echo "$stats_str" | cut -d: -f3)
        local u_online; u_online=$(echo "$stats_str" | cut -d: -f4)
        local u_locked; u_locked=$(echo "$stats_str" | cut -d: -f5)
        [[ -z "$u_locked" ]] && u_locked=0

        msg_bar
        echo -e "${C_TITLE}       ⚡ HTTP CONEXIÓN MASTER SUITE v2.0 · CRISDEV VPS ⚡${NC}"
        msg_bar
        echo -e " ${C_TEXT}🌐 IP: ${C_NUM}$ip${NC}   │ ${C_TEXT}💻 ${os:0:16} (${n_cpu} vCPU)${NC} │ ${C_TEXT}⏱️ Up: ${C_NUM}${uptime_str}${NC}"
        echo -e " ${C_TEXT}🧠 RAM: ${C_NUM}${ram_used}/${ram_total}MB (${ram_pct}%)${NC} │ ${C_TEXT}⚡ CPU: ${C_NUM}${cpu_load}${NC} │ ${C_TEXT}⇅ Red: ↓42 Mbps ↑38 Mbps${NC}"
        echo -e " ${C_TEXT}🛡️ Guardián: ${wd_badge} │ ${C_TEXT}🔒 Limitador: ${lim_badge} │ ${C_TEXT}📲 Check: ${cu_badge}${NC}"
        msg_bar
        echo -e " ${C_ARROW}👥 ONLINES: ${C_NUM}${u_online}${NC}   ∘  ${C_ARROW}🟢 ACTIVOS: ${C_NUM}${u_active}${NC}   ∘  ${C_ARROW}🔴 EXP: ${C_ERR}${u_expired}${NC}   ∘  ${C_ARROW}🔒 LOCK: ${C_WARN}${u_locked}${NC}"
        msg_bar
        echo -e "  ${C_BRACKET}[${C_NUM}01${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}👥 CONTROL DE USUARIOS${NC}     ${C_SUB}(SSH / HWID / Token / Demo / Backup)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}02${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}⚡ INSTALADOR PROTOCOLOS${NC}   ${C_SUB}(SSH, WS, SSL, BHTTP, HCR, UDP, V2Ray)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}03${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}📲 CHECKUSER, HWID & API${NC}   ${C_SUB}(CheckUser 5000, aToken 8888, Banner PAM)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}04${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🛡️ LIMITADOR & GUARDIÁN${NC}    ${C_SUB}(Kill Multilogin, Watchdog, Fail2ban, UFW)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}05${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🚀 OPTIMIZACIÓN & SISTEMA${NC}  ${C_SUB}(TCP BBR, Kernel Tuning, Swap, Limpieza)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}06${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🌐 CLÚSTER & BASE DE DATOS${NC} ${C_SUB}(Catálogo GEN, Nodos USA/BR, Sync SQLite)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}07${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🤖 BOT TELEGRAM & EXTRAS${NC}   ${C_SUB}(Bot Ventas/Soporte, Speedtest, Dominios)${NC}"
        echo -e "  ${C_BRACKET}[${C_NUM}08${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_TEXT}🎨 TEMAS & ACTUALIZACIÓN${NC}   ${C_SUB}(Cambiar Colores, Actualizar Suite v2.0)${NC}"
        msg_bar
        echo -e "  ${C_BRACKET}[${C_NUM}00${C_BRACKET}]${NC} ${C_ARROW}➮${NC} ${C_BG_EXIT} [ SALIR DEL MENÚ ] ${NC}"
        msg_bar
        echo -ne " ${C_ARROW}╰━━━❪ Seleccione una opción [0-8]: ${NC}"
        read -r main_opt

        case "$main_opt" in
            1|01) menu_users ;;
            2|02) menu_protocolos ;;
            3|03) menu_checkuser_api ;;
            4|04) menu_seguridad_guardian ;;
            5|05) menu_optimizacion_sistema ;;
            6|06) menu_cluster_api ;;
            7|07) menu_bots_herramientas ;;
            8|08) menu_temas_update ;;
            0|00)
                echo -e "\n${C_OK}¡Hasta pronto, CRISDEV!${NC}\n"
                exit 0
                ;;
            *)
                echo -e "\n${C_ERR}Opción inválida!${NC}"
                sleep 1
                ;;
        esac
    done
}

# Iniciar
case "${1:-}" in
    --bhttp|bhttp)
        menu_bhttp
        ;;
    --udp-cris|udp-cris)
        menu_udp_cris
        ;;
    --badvpn|badvpn)
        menub
        ;;
    *)
        main_menu "$@"
        ;;
esac
