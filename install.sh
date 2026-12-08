#!/usr/bin/env bash
# ==============================================================================
#  SSH-CRIS v1 — Instalador Remoto Oficial
#  Ejecución en VPS (Debian / Ubuntu):
#    bash <(curl -fsSL https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/install.sh)
# ==============================================================================

REPO_RAW="https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main"
INSTALL_DIR="/opt/ssh-cris"
BIN_NAME="ssh-cris.sh"

RED='\033[1;31m'
GREEN='\033[1;32m'
YELLOW='\033[1;33m'
CYAN='\033[1;36m'
WHITE='\033[1;37m'
NC='\033[0m'

clear
echo -e "${CYAN}╔════════════════════════════════════════════════════════════╗${NC}"
echo -e "${CYAN}║${WHITE}             ⚡ INSTALADOR SSH-CRIS MASTER v1 ⚡             ${CYAN}║${NC}"
echo -e "${CYAN}║${WHITE}                 CRISDEV / HTTP Conexión                    ${CYAN}║${NC}"
echo -e "${CYAN}╚════════════════════════════════════════════════════════════╝${NC}"
echo ""

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
    echo -e "${RED}[ERROR]${NC} Ejecuta este instalador como root: sudo bash $0"
    exit 1
fi

mkdir -p /etc/SSHPlus /etc/ssh-cris /opt/ssh-cris

IS_UPDATE=0
if [[ "$1" == "--update" || "$1" == "-u" || "$1" == "update" ]]; then
    IS_UPDATE=1
elif [[ -f "/opt/ssh-cris/ssh-cris.sh" || -f "/etc/ssh-cris/lang" || -f "/etc/SSHPlus/lang" ]]; then
    IS_UPDATE=1
fi

# ── 1. SELECCIÓN DE IDIOMA ──
choose_language() {
    if [[ $IS_UPDATE -eq 1 ]]; then
        local prev_lang="es"
        [[ -f /etc/ssh-cris/lang ]] && prev_lang=$(cat /etc/ssh-cris/lang 2>/dev/null)
        [[ -f /etc/SSHPlus/lang && -z "$prev_lang" ]] && prev_lang=$(cat /etc/SSHPlus/lang 2>/dev/null)
        [[ -z "$prev_lang" ]] && prev_lang="es"
        echo "$prev_lang" > /etc/SSHPlus/lang
        echo "$prev_lang" > /etc/ssh-cris/lang
        return 0
    fi
    [[ -t 0 ]] || return 0
    echo -e "${CYAN}============================================================${NC}"
    echo -e "${WHITE}             SELECCIONAR IDIOMA / SELECT LANGUAGE          ${NC}"
    echo -e "${CYAN}============================================================${NC}"
    echo -e "${GREEN}[1]${NC} \033[1;37m> Español (Spanish)${NC}"
    echo -e "${GREEN}[2]${NC} \033[1;37m> English${NC}"
    echo -e "${CYAN}============================================================${NC}"
    echo -ne "\033[1;32mOpción / Option [Enter = 1]: ${NC}"
    read -r lang_opt
    local l_choice="es"
    case "$lang_opt" in
        2) l_choice="en" ;;
        *) l_choice="es" ;;
    esac
    echo "$l_choice" > /etc/SSHPlus/lang
    echo "$l_choice" > /etc/ssh-cris/lang
}

# ── 2. ECUALIZACIÓN / CONFIGURACIÓN DE ZONA HORARIA ──
choose_timezone() {
    if [[ $IS_UPDATE -eq 1 ]]; then
        return 0
    fi
    [[ -t 0 ]] || return 0
    local cur_tz
    cur_tz=$(cat /etc/timezone 2>/dev/null || timedatectl 2>/dev/null | grep "Time zone" | awk '{print $3}' || echo "UTC")
    local cur_time
    cur_time=$(date '+%Y-%m-%d %H:%M:%S (%Z)')

    echo ""
    echo -e "${CYAN}============================================================${NC}"
    echo -e "${WHITE}        ⚡ ECUALIZAR HORARIO / CONFIGURAR ZONA HORARIA ⚡    ${NC}"
    echo -e "${CYAN}============================================================${NC}"
    echo -e "  ${WHITE}Hora Actual del Servidor : ${YELLOW}${cur_time}${NC}"
    echo -e "  ${WHITE}Zona Horaria Actual      : ${GREEN}${cur_tz}${NC}"
    echo -e "${CYAN}============================================================${NC}"
    echo -e "  ${GREEN}[1]${NC}  \033[1;37m> America/Bogota       (Colombia, Perú, Ecuador, Panamá - UTC-5)${NC}"
    echo -e "  ${GREEN}[2]${NC}  \033[1;37m> America/Mexico_City  (México Centro - UTC-6)${NC}"
    echo -e "  ${GREEN}[3]${NC}  \033[1;37m> America/Caracas      (Venezuela - UTC-4)${NC}"
    echo -e "  ${GREEN}[4]${NC}  \033[1;37m> America/Santiago     (Chile - UTC-3/UTC-4)${NC}"
    echo -e "  ${GREEN}[5]${NC}  \033[1;37m> America/Argentina/Buenos_Aires (Argentina - UTC-3)${NC}"
    echo -e "  ${GREEN}[6]${NC}  \033[1;37m> America/La_Paz       (Bolivia - UTC-4)${NC}"
    echo -e "  ${GREEN}[7]${NC}  \033[1;37m> America/Lima         (Perú - UTC-5)${NC}"
    echo -e "  ${GREEN}[8]${NC}  \033[1;37m> America/Santo_Domingo (Rep. Dominicana - UTC-4)${NC}"
    echo -e "  ${GREEN}[9]${NC}  \033[1;37m> America/Guatemala    (Centroamérica - UTC-6)${NC}"
    echo -e "  ${GREEN}[10]${NC} \033[1;37m> America/Sao_Paulo   (Brasil - UTC-3)${NC}"
    echo -e "  ${GREEN}[11]${NC} \033[1;37m> Europe/Madrid       (España - UTC+1)${NC}"
    echo -e "  ${GREEN}[12]${NC} \033[1;37m> America/New_York    (USA Este - UTC-5)${NC}"
    echo -e "  ${GREEN}[13]${NC} \033[1;37m> Mantener zona actual del servidor (${cur_tz})${NC}"
    echo -e "  ${GREEN}[14]${NC} \033[1;37m> Ingresar zona horaria personalizada${NC}"
    echo -e "${CYAN}============================================================${NC}"
    echo -ne "\033[1;32mSelecciona Zona Horaria [Enter = 1 (America/Bogota)]: ${NC}"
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
        *) target_tz="America/Bogota" ;;
    esac

    echo -e "\n\033[1;33mAplicando zona horaria: ${target_tz}...\033[0m"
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
    echo -e "\033[1;37mNueva hora del servidor: \033[1;32m$(date '+%Y-%m-%d %H:%M:%S (%Z)')\033[0m\n"
    sleep 1
}

# ── 3. MANTENIBILIDAD, TRÁFICO Y HARDENING BASE (INSTALACIÓN Y ACTUALIZACIÓN) ──
apply_vps_maintainability_and_traffic() {
    echo -e "${YELLOW}[*]${NC} Aplicando hardening de tráfico, persistencia y mantenibilidad..."

    local ssh_port
    ssh_port=$(grep -E '^Port ' /etc/ssh/sshd_config 2>/dev/null | awk '{print $2}' | head -n1)
    [[ -z "$ssh_port" || ! "$ssh_port" =~ ^[0-9]+$ ]] && ssh_port=22

    # 1) Paquetes de observabilidad, DNS acelerado, protección SSH y persistencia de firewall (no interactivo)
    if command -v apt-get >/dev/null 2>&1; then
        local need_pkgs=()
        command -v vnstat >/dev/null 2>&1 || need_pkgs+=("vnstat")
        command -v fail2ban-client >/dev/null 2>&1 || need_pkgs+=("fail2ban")
        command -v netfilter-persistent >/dev/null 2>&1 || need_pkgs+=("iptables-persistent")
        command -v smartdns >/dev/null 2>&1 || need_pkgs+=("smartdns")
        if [[ ${#need_pkgs[@]} -gt 0 ]]; then
            echo iptables-persistent iptables-persistent/autosave_v4 boolean true | debconf-set-selections 2>/dev/null || true
            echo iptables-persistent iptables-persistent/autosave_v6 boolean true | debconf-set-selections 2>/dev/null || true
            DEBIAN_FRONTEND=noninteractive apt-get update -qq >/dev/null 2>&1 || true
            DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${need_pkgs[@]}" >/dev/null 2>&1 || true
        fi
    fi

    # 2) Habilitar vnStat (histórico persistente de tráfico diario/mensual)
    if command -v vnstat >/dev/null 2>&1; then
        systemctl enable --now vnstat >/dev/null 2>&1 || true
    fi

    # 3) Configurar Fail2Ban para SSH (anti fuerza bruta sin bloquear túneles válidos)
    if command -v fail2ban-client >/dev/null 2>&1; then
        mkdir -p /etc/fail2ban/jail.d
        cat > /etc/fail2ban/jail.d/crisdev-sshd.conf << EOF_F2B
[DEFAULT]
ignoreip = 127.0.0.1/8 ::1
bantime.increment = true
bantime.factor = 2
bantime.maxtime = 24h

[sshd]
enabled = true
port = ${ssh_port}
filter = sshd
maxretry = 6
findtime = 10m
bantime = 1h
EOF_F2B
        if fail2ban-client -t >/dev/null 2>&1; then
            systemctl enable fail2ban >/dev/null 2>&1 || true
            systemctl restart fail2ban >/dev/null 2>&1 || true
        fi
    fi

    # 4) Cuota estricta de logs en systemd-journald (evita crecimiento sin límite en disco/RAM)
    mkdir -p /etc/systemd/journald.conf.d
    cat > /etc/systemd/journald.conf.d/99-crisdev-limits.conf << 'EOF_JOURNAL'
[Journal]
SystemMaxUse=200M
RuntimeMaxUse=64M
MaxRetentionSec=7day
Compress=yes
EOF_JOURNAL
    systemctl restart systemd-journald >/dev/null 2>&1 || true
    journalctl --vacuum-size=200M >/dev/null 2>&1 || true

    # 5) Eliminar cron contraproducente de drop_caches cada hora
    if [[ -f /etc/cron.d/auto_opt_vps ]]; then
        rm -f /etc/cron.d/auto_opt_vps 2>/dev/null || true
    fi

    # 6) Consolidar sysctl.d en un único archivo maestro (elimina solapamientos)
    modprobe tcp_bbr 2>/dev/null || true
    mkdir -p /etc/sysctl.d
    rm -f \
        /etc/sysctl.d/97-crisdev-badvpn-tuning.conf \
        /etc/sysctl.d/98-crisdev-ws-gaming.conf \
        /etc/sysctl.d/99-bbr-crisdev.conf \
        /etc/sysctl.d/99-crisdev-bhttp.conf \
        /etc/sysctl.d/99-crisdev-cdn-tuning.conf \
        /etc/sysctl.d/99-crisdev-v2ray-bbr.conf 2>/dev/null || true

    cat > /etc/sysctl.d/99-crisdev-master.conf << 'EOF_SYSCTL_MASTER'
# ==============================================================================
#  SSH-CRIS / HTTP CONEXIÓN — MASTER KERNEL TUNING (BBR + UDP + ANTI-CGNAT)
# ==============================================================================
vm.swappiness = 10
vm.vfs_cache_pressure = 50

net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr
net.ipv4.ip_forward = 1
net.ipv6.conf.all.forwarding = 1

# Buffers TCP/UDP de alta velocidad (64 MB max para Hysteria/UDP y alta concurrencia)
net.core.rmem_max = 67108864
net.core.wmem_max = 67108864
net.core.rmem_default = 262144
net.core.wmem_default = 262144
net.core.optmem_max = 2048576
net.ipv4.tcp_rmem = 4096 87380 67108864
net.ipv4.tcp_wmem = 4096 65536 67108864
net.ipv4.udp_rmem_min = 65536
net.ipv4.udp_wmem_min = 65536
net.ipv4.udp_mem = 65536 131072 262144
net.ipv4.conf.all.rp_filter = 0
net.ipv4.conf.default.rp_filter = 0

# Latencia, MTU probing y Keepalive agresivo Anti-CGNAT (Tigo/Claro/Movistar)
net.ipv4.tcp_window_scaling = 1
net.ipv4.tcp_timestamps = 1
net.ipv4.tcp_sack = 1
net.ipv4.tcp_dsack = 1
net.ipv4.tcp_mtu_probing = 1
net.ipv4.tcp_fastopen = 3
net.ipv4.tcp_slow_start_after_idle = 0
net.ipv4.tcp_notsent_lowat = 16384
net.ipv4.tcp_no_metrics_save = 1
net.ipv4.tcp_tw_reuse = 1
net.ipv4.tcp_fin_timeout = 15
net.ipv4.tcp_keepalive_time = 30
net.ipv4.tcp_keepalive_intvl = 5
net.ipv4.tcp_keepalive_probes = 3
net.ipv4.ip_local_port_range = 10240 65535

# Concurrencia y colas (consistente con wsproxy-c 16384+ y hcr-server 8192+)
net.core.netdev_max_backlog = 100000
net.core.netdev_budget = 600
net.core.netdev_budget_usecs = 8000
net.core.somaxconn = 65535
net.ipv4.tcp_max_syn_backlog = 65535
net.ipv4.tcp_max_tw_buckets = 2000000
net.netfilter.nf_conntrack_max = 262144
net.netfilter.nf_conntrack_udp_timeout = 30
net.netfilter.nf_conntrack_udp_timeout_stream = 120
fs.file-max = 2097152
EOF_SYSCTL_MASTER
    sysctl --system >/dev/null 2>&1 || sysctl -p /etc/sysctl.d/99-crisdev-master.conf >/dev/null 2>&1 || true

    # 7) Deshabilitar servicios de escritorio/hardware innecesarios en VPS cloud
    for _bloat in fwupd.service fwupd-refresh.timer udisks2.service upower.service packagekit.service; do
        systemctl disable --now "$_bloat" >/dev/null 2>&1 || true
    done

    # 8) Drop-ins de LimitNOFILE=65535 + OOMScoreAdjust para servicios críticos
    local _need_reload=0
    local _svc_entry _svc_name _svc_oom _drop_dir _drop_file
    for _svc_entry in "ssh:-800" "stunnel4:-700" "dropbear:-700" "crisdev-hcr:-800" "badvpn-udpgw:-500"; do
        _svc_name="${_svc_entry%%:*}"
        _svc_oom="${_svc_entry##*:}"
        _drop_dir="/etc/systemd/system/${_svc_name}.service.d"
        _drop_file="${_drop_dir}/99-crisdev.conf"
        mkdir -p "$_drop_dir"
        cat > "$_drop_file" << EOF_DROPIN
[Service]
LimitNOFILE=65535
OOMScoreAdjust=${_svc_oom}
EOF_DROPIN
        _need_reload=1
    done

    # 9) Tuning específico por protocolo (sshd, stunnel4, dropbear, ws-c, hysteria, checkuser)
    # 9a) OpenSSH: MaxStartups 150:30:600 y MaxSessions 200 (con validación sshd -t)
    if [[ -f /etc/ssh/sshd_config ]]; then
        cp -af /etc/ssh/sshd_config /etc/ssh/sshd_config.crisdev.bak 2>/dev/null || true
        grep -q "^MaxStartups" /etc/ssh/sshd_config 2>/dev/null && \
            sed -i 's/^MaxStartups.*/MaxStartups 150:30:600/' /etc/ssh/sshd_config || \
            echo "MaxStartups 150:30:600" >> /etc/ssh/sshd_config
        grep -q "^MaxSessions" /etc/ssh/sshd_config 2>/dev/null && \
            sed -i 's/^MaxSessions.*/MaxSessions 200/' /etc/ssh/sshd_config || \
            echo "MaxSessions 200" >> /etc/ssh/sshd_config
        if ! sshd -t >/dev/null 2>&1; then
            cp -af /etc/ssh/sshd_config.crisdev.bak /etc/ssh/sshd_config 2>/dev/null || true
        fi
    fi

    # 9b) Stunnel4: TIMEOUTidle = 300 y sslVersionMin = TLSv1.2
    local _stunnel_changed=0
    if [[ -f /etc/stunnel/stunnel.conf ]]; then
        if grep -qE '^TIMEOUTidle\s*=\s*43200' /etc/stunnel/stunnel.conf 2>/dev/null; then
            sed -i 's/^TIMEOUTidle\s*=\s*43200/TIMEOUTidle = 300/' /etc/stunnel/stunnel.conf 2>/dev/null || true
            _stunnel_changed=1
        elif ! grep -qE '^TIMEOUTidle\s*=' /etc/stunnel/stunnel.conf 2>/dev/null; then
            sed -i '/^client\s*=/a TIMEOUTidle = 300' /etc/stunnel/stunnel.conf 2>/dev/null || true
            _stunnel_changed=1
        fi
        if ! grep -qE '^sslVersionMin\s*=' /etc/stunnel/stunnel.conf 2>/dev/null; then
            sed -i '/^client\s*=/a sslVersionMin = TLSv1.2' /etc/stunnel/stunnel.conf 2>/dev/null || true
            _stunnel_changed=1
        fi
    fi

    # 9c) Dropbear: ventana de recepción 512 KB (mejor rendimiento en 4G/LTE)
    local _dropbear_changed=0
    if [[ -f /etc/default/dropbear ]] && grep -q '^DROPBEAR_RECEIVE_WINDOW=65536' /etc/default/dropbear 2>/dev/null; then
        sed -i 's/^DROPBEAR_RECEIVE_WINDOW=65536/DROPBEAR_RECEIVE_WINDOW=524288/' /etc/default/dropbear 2>/dev/null || true
        _dropbear_changed=1
    fi

    # 9d) WebSocket C: IDLE_TIMEOUT=300 (evita acumulación de sockets zombis)
    local _wsc_changed=0
    if [[ -f /etc/crisdev/ws-c.conf ]] && grep -q '^IDLE_TIMEOUT=0$' /etc/crisdev/ws-c.conf 2>/dev/null; then
        sed -i 's/^IDLE_TIMEOUT=0$/IDLE_TIMEOUT=300/' /etc/crisdev/ws-c.conf 2>/dev/null || true
        _wsc_changed=1
    fi

    # 9e) Hysteria y CheckUser: nivel de log warn y límites de memoria/FDs
    if [[ -f /etc/systemd/system/hysteria-server.service ]]; then
        if grep -q 'HYSTERIA_LOG_LEVEL=debug' /etc/systemd/system/hysteria-server.service 2>/dev/null; then
            sed -i 's/HYSTERIA_LOG_LEVEL=debug/HYSTERIA_LOG_LEVEL=warn/' /etc/systemd/system/hysteria-server.service 2>/dev/null || true
            _need_reload=1
        fi
        if ! grep -q '^MemoryMax=' /etc/systemd/system/hysteria-server.service 2>/dev/null; then
            sed -i '/^LimitNOFILE=/a MemoryMax=1536M' /etc/systemd/system/hysteria-server.service 2>/dev/null || true
            _need_reload=1
        fi
    fi
    if [[ -f /etc/systemd/system/crisdev-checkuser.service ]]; then
        if ! grep -q '^LimitNOFILE=' /etc/systemd/system/crisdev-checkuser.service 2>/dev/null; then
            sed -i '/^RestartSec=/a LimitNOFILE=16384\nMemoryMax=256M' /etc/systemd/system/crisdev-checkuser.service 2>/dev/null || true
            _need_reload=1
        fi
    fi

    if [[ "$_need_reload" -eq 1 ]]; then
        systemctl daemon-reload >/dev/null 2>&1 || true
        systemctl is-active --quiet ssh 2>/dev/null && sshd -t >/dev/null 2>&1 && systemctl restart ssh >/dev/null 2>&1 || true
        systemctl is-active --quiet stunnel4 2>/dev/null && systemctl restart stunnel4 >/dev/null 2>&1 || true
        systemctl is-active --quiet dropbear 2>/dev/null && systemctl restart dropbear >/dev/null 2>&1 || true
        systemctl is-active --quiet crisdev-hcr 2>/dev/null && systemctl restart crisdev-hcr >/dev/null 2>&1 || true
        systemctl is-active --quiet badvpn-udpgw 2>/dev/null && systemctl restart badvpn-udpgw >/dev/null 2>&1 || true
        systemctl is-active --quiet hysteria-server 2>/dev/null && systemctl restart hysteria-server >/dev/null 2>&1 || true
        systemctl is-active --quiet crisdev-checkuser.service 2>/dev/null && systemctl restart crisdev-checkuser.service >/dev/null 2>&1 || true
    fi
    if [[ "$_wsc_changed" -eq 1 ]] && systemctl is-active --quiet crisdev-ws-c 2>/dev/null; then
        systemctl restart crisdev-ws-c >/dev/null 2>&1 || true
    fi
    if [[ "$_stunnel_changed" -eq 1 && "$_need_reload" -eq 0 ]] && systemctl is-active --quiet stunnel4 2>/dev/null; then
        systemctl restart stunnel4 >/dev/null 2>&1 || true
    fi
    if [[ "$_dropbear_changed" -eq 1 && "$_need_reload" -eq 0 ]] && systemctl is-active --quiet dropbear 2>/dev/null; then
        systemctl restart dropbear >/dev/null 2>&1 || true
    fi

    # 10) SmartDNS local acelerado (127.0.0.1:5353, caché 100k, serve-expired)
    if command -v smartdns >/dev/null 2>&1; then
        mkdir -p /etc/smartdns /etc/systemd/system/smartdns.service.d
        cat > /etc/smartdns/smartdns.conf << 'EOF_SMARTDNS'
server-name smartdns-vps
bind 127.0.0.1:5353
server 1.1.1.1:53 -group global -blacklist-ip -check-edns
server 1.0.0.1:53 -group global -blacklist-ip -check-edns
server 8.8.8.8:53 -group global -blacklist-ip
server 8.8.4.4:53 -group global -blacklist-ip
speed-check-mode ping,tcp:80,tcp:443
cache-size 100000
cache-persist no
prefetch-domain yes
serve-expired yes
serve-expired-ttl 86400
serve-expired-reply-ttl 3
rr-ttl-min 300
rr-ttl-max 86400
log-level error
EOF_SMARTDNS
        cat > /etc/systemd/system/smartdns.service.d/99-crisdev.conf << 'EOF_SD_DROP'
[Service]
Restart=always
RestartSec=2
LimitNOFILE=65535
MemoryMax=128M
EOF_SD_DROP
        systemctl daemon-reload >/dev/null 2>&1 || true
        systemctl enable --now smartdns >/dev/null 2>&1 || true
        systemctl restart smartdns >/dev/null 2>&1 || true
        sleep 1
        if ss -uln 2>/dev/null | grep -q '127\.0\.0\.1:5353'; then
            mkdir -p /etc/systemd/resolved.conf.d
            cat > /etc/systemd/resolved.conf.d/99-crisdev-smartdns.conf << 'EOF_RESOLVED'
[Resolve]
DNS=127.0.0.1:5353
FallbackDNS=1.1.1.1 8.8.8.8
DNSStubListener=yes
Cache=yes
EOF_RESOLVED
            systemctl restart systemd-resolved >/dev/null 2>&1 || true
        fi
    fi

    # 11) Reglas mangle MSS Clamping anti-fragmentación 4G/LTE (1360 global + 1220 en 80/8090) y deduplicación INPUT
    if command -v iptables >/dev/null 2>&1; then
        iptables -t mangle -C PREROUTING -p tcp --tcp-flags SYN,RST SYN -m tcpmss --mss 1361:65535 -j TCPMSS --set-mss 1360 2>/dev/null || \
            iptables -t mangle -A PREROUTING -p tcp --tcp-flags SYN,RST SYN -m tcpmss --mss 1361:65535 -j TCPMSS --set-mss 1360 2>/dev/null || true
        iptables -t mangle -C POSTROUTING -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --clamp-mss-to-pmtu 2>/dev/null || \
            iptables -t mangle -A POSTROUTING -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --clamp-mss-to-pmtu 2>/dev/null || true
        iptables -t mangle -C POSTROUTING -p tcp --tcp-flags SYN,RST SYN -m tcpmss --mss 1361:65535 -j TCPMSS --set-mss 1360 2>/dev/null || \
            iptables -t mangle -A POSTROUTING -p tcp --tcp-flags SYN,RST SYN -m tcpmss --mss 1361:65535 -j TCPMSS --set-mss 1360 2>/dev/null || true
        iptables -t mangle -C OUTPUT -p tcp --sport 80 --tcp-flags SYN,RST SYN -j TCPMSS --set-mss 1220 2>/dev/null || \
            iptables -t mangle -A OUTPUT -p tcp --sport 80 --tcp-flags SYN,RST SYN -j TCPMSS --set-mss 1220 2>/dev/null || true
        iptables -t mangle -C OUTPUT -p tcp --sport 8090 --tcp-flags SYN,RST SYN -j TCPMSS --set-mss 1220 2>/dev/null || \
            iptables -t mangle -A OUTPUT -p tcp --sport 8090 --tcp-flags SYN,RST SYN -j TCPMSS --set-mss 1220 2>/dev/null || true

        # Deduplicar reglas repetidas de udp dport 36712 en INPUT si existen
        local _dup_cnt
        _dup_cnt=$(iptables -S INPUT 2>/dev/null | grep -c -- '-p udp -m udp --dport 36712 -j ACCEPT' || echo 0)
        while [[ "$_dup_cnt" -gt 1 ]]; do
            iptables -D INPUT -p udp --dport 36712 -j ACCEPT 2>/dev/null || break
            _dup_cnt=$((_dup_cnt - 1))
        done
    fi

    # 12) Persistir reglas iptables actuales (NAT port-hopping UDP + MSS clamping)
    if command -v netfilter-persistent >/dev/null 2>&1; then
        netfilter-persistent save >/dev/null 2>&1 || true
    elif [[ -d /etc/iptables ]]; then
        iptables-save > /etc/iptables/rules.v4 2>/dev/null || true
    fi

    echo -e "${GREEN}[✔]${NC} Hardening de tráfico, SmartDNS, vnStat, Fail2Ban, LimitNOFILE, MSS y sysctl maestro aplicados."
}

if [[ "$IS_UPDATE" -eq 1 && ( "${1:-}" == "--update" || "${1:-}" == "-u" || "${1:-}" == "update" ) ]]; then
    echo -e "${CYAN}============================================================${NC}"
    echo -e "${WHITE}   ⚡ ACTUALIZACIÓN LIMPIA — HTTP CONEXIÓN (SOLO SCRIPT) ⚡${NC}"
    echo -e "${CYAN}============================================================${NC}"
    mkdir -p "$INSTALL_DIR" "$INSTALL_DIR/proxy/wsclasico" "$INSTALL_DIR/proxy/wsnativo" "$INSTALL_DIR/proxy/wsepro" "$INSTALL_DIR/proxy/hcr" "$INSTALL_DIR/badvpn" /usr/local/bin /usr/local/src /etc/SSHPlus

    echo -e "${YELLOW}[1/3]${NC} Descargando menú actualizado (ssh-cris.sh)..."
    curl -fsSL "$REPO_RAW/ssh-cris.sh" -o "$INSTALL_DIR/$BIN_NAME" 2>/dev/null || \
        wget -q "$REPO_RAW/ssh-cris.sh" -O "$INSTALL_DIR/$BIN_NAME"
    chmod +x "$INSTALL_DIR/$BIN_NAME"
    ln -sfn "$INSTALL_DIR/$BIN_NAME" /usr/local/bin/menu
    ln -sfn "$INSTALL_DIR/$BIN_NAME" /usr/bin/menu

    echo -e "${YELLOW}[2/3]${NC} Descargando módulos proxy (wsclasico, wsnativo, wsepro, hcr) y badvpn..."
    for _pf in wsproxy.py instalar.sh desinstalar.sh check.sh ws.conf.template; do
        curl -fsSL "$REPO_RAW/proxy/wsclasico/$_pf" -o "$INSTALL_DIR/proxy/wsclasico/$_pf" 2>/dev/null || \
            wget -q "$REPO_RAW/proxy/wsclasico/$_pf" -O "$INSTALL_DIR/proxy/wsclasico/$_pf" 2>/dev/null || true
    done
    chmod +x "$INSTALL_DIR/proxy/wsclasico/"*.sh "$INSTALL_DIR/proxy/wsclasico/wsproxy.py" 2>/dev/null || true
    cp -af "$INSTALL_DIR/proxy/wsclasico/wsproxy.py" /usr/local/bin/wsproxy.py 2>/dev/null || true
    cp -af "$INSTALL_DIR/proxy/wsclasico/wsproxy.py" /etc/SSHPlus/wsproxy.py 2>/dev/null || true
    chmod 755 /usr/local/bin/wsproxy.py /etc/SSHPlus/wsproxy.py 2>/dev/null || true

    for _nf in wsproxy-c.c instalar.sh desinstalar.sh check.sh watchdog.sh ws-c.conf.template; do
        curl -fsSL "$REPO_RAW/proxy/wsnativo/$_nf" -o "$INSTALL_DIR/proxy/wsnativo/$_nf" 2>/dev/null || \
            wget -q "$REPO_RAW/proxy/wsnativo/$_nf" -O "$INSTALL_DIR/proxy/wsnativo/$_nf" 2>/dev/null || true
    done
    chmod +x "$INSTALL_DIR/proxy/wsnativo/"*.sh 2>/dev/null || true
    cp -af "$INSTALL_DIR/proxy/wsnativo/wsproxy-c.c" /usr/local/src/wsproxy-c.c 2>/dev/null || true
    if [[ -s /usr/local/src/wsproxy-c.c ]] && command -v gcc >/dev/null 2>&1; then
        gcc -O2 -Wall -Wextra -o /usr/local/bin/wsproxy-c.tmp /usr/local/src/wsproxy-c.c 2>/dev/null && \
            mv -f /usr/local/bin/wsproxy-c.tmp /usr/local/bin/wsproxy-c && chmod 755 /usr/local/bin/wsproxy-c || \
            rm -f /usr/local/bin/wsproxy-c.tmp
    fi

    echo -e "${YELLOW}[2.5/3]${NC} Sincronizando Modulo V2Ray Pro, v2raymanager y watchdog..."
    mkdir -p /bin/v2ray "$INSTALL_DIR/Modulos/v2ray"
    for _vf in menu_v2ray.sh instalar.sh v2ray_core.py cert_manager.sh; do
        curl -fsSL "$REPO_RAW/Modulos/v2ray/$_vf" -o "/bin/v2ray/$_vf" 2>/dev/null || \
            wget -q "$REPO_RAW/Modulos/v2ray/$_vf" -O "/bin/v2ray/$_vf" 2>/dev/null || true
        cp -af "/bin/v2ray/$_vf" "$INSTALL_DIR/Modulos/v2ray/$_vf" 2>/dev/null || true
        chmod +x "/bin/v2ray/$_vf" "$INSTALL_DIR/Modulos/v2ray/$_vf" 2>/dev/null || true
    done
    for _um in v2raymanager watchdog.sh; do
        curl -fsSL "$REPO_RAW/Modulos/$_um" -o "/bin/$_um" 2>/dev/null || \
            wget -q "$REPO_RAW/Modulos/$_um" -O "/bin/$_um" 2>/dev/null || true
        chmod +x "/bin/$_um" 2>/dev/null || true
    done

    for _ef in ws-epro instalar.sh desinstalar.sh check.sh config.yml.template; do
        curl -fsSL "$REPO_RAW/proxy/wsepro/$_ef" -o "$INSTALL_DIR/proxy/wsepro/$_ef" 2>/dev/null || \
            wget -q "$REPO_RAW/proxy/wsepro/$_ef" -O "$INSTALL_DIR/proxy/wsepro/$_ef" 2>/dev/null || true
    done
    chmod +x "$INSTALL_DIR/proxy/wsepro/"*.sh "$INSTALL_DIR/proxy/wsepro/ws-epro" 2>/dev/null || true

    for _hf in instalar.sh desinstalar.sh check.sh; do
        curl -fsSL "$REPO_RAW/proxy/hcr/$_hf" -o "$INSTALL_DIR/proxy/hcr/$_hf" 2>/dev/null || \
            wget -q "$REPO_RAW/proxy/hcr/$_hf" -O "$INSTALL_DIR/proxy/hcr/$_hf" 2>/dev/null || true
    done
    chmod +x "$INSTALL_DIR/proxy/hcr/"*.sh 2>/dev/null || true

    for _bf in instalar.sh desinstalar.sh check.sh udp antcrashvpn.sh; do
        curl -fsSL "$REPO_RAW/badvpn/$_bf" -o "$INSTALL_DIR/badvpn/$_bf" 2>/dev/null || \
            wget -q "$REPO_RAW/badvpn/$_bf" -O "$INSTALL_DIR/badvpn/$_bf" 2>/dev/null || true
    done
    chmod +x "$INSTALL_DIR/badvpn/"*.sh "$INSTALL_DIR/badvpn/udp" 2>/dev/null || true

    echo -e "${YELLOW}[3/3]${NC} Sincronizando módulos base sin activar ningún puerto ni servicio..."
    for _py_mod in crisdev_db.py crisdev_checkuser.py crisdev_limiter.py crisdev_pam_banner.py crisdev_api_server.py; do
        curl -fsSL "$REPO_RAW/$_py_mod" -o "$INSTALL_DIR/$_py_mod" 2>/dev/null || true
        chmod +x "$INSTALL_DIR/$_py_mod" 2>/dev/null || true
    done
    systemctl is-active --quiet crisdev-checkuser.service 2>/dev/null && systemctl restart crisdev-checkuser.service >/dev/null 2>&1 || true

    apply_vps_maintainability_and_traffic

    echo ""
    echo -e "${GREEN}✔ ACTUALIZACIÓN LIMPIA COMPLETADA.${NC}"
    echo -e "${WHITE}  • No se activó ningún puerto ni protocolo adicional.${NC}"
    echo -e "${WHITE}  • Hardening de tráfico, Fail2Ban, vnStat, journald y sysctl maestro sincronizados.${NC}"
    echo -e "${WHITE}  • Ejecuta ${GREEN}menu${WHITE} para administrar tus protocolos.${NC}\n"
    exit 0
fi

if [[ "$IS_UPDATE" -eq 0 && "${1:-}" != "--update" && "${1:-}" != "-u" ]]; then
    choose_language
    choose_timezone
fi

echo -e "${YELLOW}[1/4]${NC} Actualizando repositorios e instalando paquetes base..."
if command -v apt-get >/dev/null 2>&1; then
    echo iptables-persistent iptables-persistent/autosave_v4 boolean true | debconf-set-selections 2>/dev/null || true
    echo iptables-persistent iptables-persistent/autosave_v6 boolean true | debconf-set-selections 2>/dev/null || true
    DEBIAN_FRONTEND=noninteractive apt-get update -y -qq >/dev/null 2>&1 || true
    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq curl wget git jq openssl stunnel4 ufw fail2ban vnstat smartdns \
        socat netcat-openbsd python3 libssl-dev screen nano unzip iproute2 procps net-tools \
        build-essential cmake make gcc g++ iptables iptables-persistent >/dev/null 2>&1 || true
elif command -v yum >/dev/null 2>&1; then
    yum install -y -q curl wget git jq openssl stunnel ufw fail2ban vnstat socat python3 screen nano unzip iproute procps-ng net-tools gcc gcc-c++ make cmake iptables >/dev/null 2>&1 || true
fi
echo -e "${GREEN}[✔]${NC} Dependencias listas."

echo -e "${YELLOW}[2/4]${NC} Creando estructura y descargando suite completa de módulos..."
mkdir -p "$INSTALL_DIR" /etc/SSHPlus /etc/SSHPlus/v2ray /etc/SSHPlus/senha /etc/SSHPlus/.tmp /etc/SSHPlus/userteste \
    /etc/bot /etc/bot/info-users /etc/bot/arquivos /etc/bot/revenda /etc/bot/suspensos /etc/rec \
    /etc/ssh-cris /etc/bhttp /etc/hysteria /etc/stunnel /etc/slowdns /usr/lib /bin

# Licencia y datos base
echo 'By J DAVID AG' > /usr/lib/sshplus
cp -f /usr/lib/sshplus /usr/lib/licence 2>/dev/null || true
echo 'By J DAVID AG' > /etc/rec/licence 2>/dev/null || true
touch /etc/SSHPlus/Exp /etc/bot/lista_ativos /etc/bot/lista_suspensos /root/usuarios.db 2>/dev/null || true

# Obtener IP del VPS
IP=$(curl -s4 icanhazip.com || curl -s4 ifconfig.me || wget -qO- ipv4.icanhazip.com || echo "127.0.0.1")
echo "$IP" > /etc/IP

# Lista de modulos completos
_mdls=(
    "ShellBot.sh" "ackclear" "acksyshttpack" "addhost" "apache2menu" "attscript"
    "badpro" "badpro1" "badvpn" "badvpn2" "badvpn3" "banner" "bashtop" "blocksite"
    "blockt" "blockuser" "bot" "botpro" "botssh" "changedate" "changelimit" "changepass"
    "check" "checkbot" "checkupdate" "chuser" "connection" "createtest" "createuser"
    "ddos" "delhost" "delscript" "details" "droplimiter" "expcleaner" "fr" "gltunnel"
    "h" "haveged" "help" "hysteria-menu" "infousers" "initbot" "initcheck" "install-testbot"
    "instsqd" "licence" "limit" "limiter" "menu" "menub" "mtuning" "multi" "multi2"
    "open.py" "optimize" "pkill.sh" "proxy.py" "removeuser" "restartservices" "restartsystem"
    "rootpass" "rps_cpu" "slowdnsmanager" "speedtest" "sshmonitor" "sshplus_lang" "swapmemory"
    "tcptweaker.sh" "testbot" "testbot.sh" "totaltraffic" "trojan-go" "tuning" "tweaker"
    "uexpired" "uncompress" "userbackup" "utili" "v2raymanager" "v2raypanel" "version"
    "vnc_inst" "webmin.sh" "websocket.sh" "wsproxy.py" "sshplus_stats"
    "udp-custom-manager" "hysteria2-manager" "hcr-manager" "optimizar_vps.sh"
    "watchdog.sh" "watchdog-menu" "crisdev_bot.py" "zivpn-manager"
)

# Copiar o descargar modulos a /bin
mkdir -p /bin/v2ray "$INSTALL_DIR/Modulos/v2ray"
if [[ -d "./Modulos" ]]; then
    cp -rf ./Modulos/* /bin/ 2>/dev/null || true
    cp -rf ./Modulos/v2ray/* "$INSTALL_DIR/Modulos/v2ray/" 2>/dev/null || true
else
    for _m in "${_mdls[@]}"; do
        curl -fsSL "$REPO_RAW/Modulos/$_m" -o "/bin/$_m" 2>/dev/null || \
        wget -q "$REPO_RAW/Modulos/$_m" -O "/bin/$_m" 2>/dev/null || true
        chmod +x "/bin/$_m" 2>/dev/null || true
    done
    # Descargar modulo V2Ray Pro (Multi-Puerto / Puerto Unico / Certificados / Generador JSON)
    for _vf in menu_v2ray.sh instalar.sh v2ray_core.py cert_manager.sh; do
        curl -fsSL "$REPO_RAW/Modulos/v2ray/$_vf" -o "/bin/v2ray/$_vf" 2>/dev/null || \
        wget -q "$REPO_RAW/Modulos/v2ray/$_vf" -O "/bin/v2ray/$_vf" 2>/dev/null || true
        cp -af "/bin/v2ray/$_vf" "$INSTALL_DIR/Modulos/v2ray/$_vf" 2>/dev/null || true
        chmod +x "/bin/v2ray/$_vf" "$INSTALL_DIR/Modulos/v2ray/$_vf" 2>/dev/null || true
    done
fi
chmod +x /bin/* /bin/v2ray/* "$INSTALL_DIR/Modulos/v2ray/"* 2>/dev/null || true

# Instalar gestor FlashDNS + codigo fuente dns-demux
mkdir -p /opt/dns-demux /usr/local/bin
if [[ -f "./install_fastdns.sh" ]]; then
    cp -af ./install_fastdns.sh /usr/local/bin/install_fastdns 2>/dev/null || true
else
    curl -fsSL "$REPO_RAW/install_fastdns.sh" -o /usr/local/bin/install_fastdns 2>/dev/null || \
    wget -q "$REPO_RAW/install_fastdns.sh" -O /usr/local/bin/install_fastdns 2>/dev/null || true
fi
chmod +x /usr/local/bin/install_fastdns 2>/dev/null || true
ln -sfn /usr/local/bin/install_fastdns /bin/install_fastdns 2>/dev/null || true

if [[ -f "./dns-demux/main.go" ]]; then
    cp -af ./dns-demux/main.go /opt/dns-demux/main.go 2>/dev/null || true
    [[ -f "./dns-demux/go.mod" ]] && cp -af ./dns-demux/go.mod /opt/dns-demux/go.mod 2>/dev/null || true
else
    curl -fsSL "$REPO_RAW/dns-demux/main.go" -o /opt/dns-demux/main.go 2>/dev/null || true
    curl -fsSL "$REPO_RAW/dns-demux/go.mod" -o /opt/dns-demux/go.mod 2>/dev/null || true
fi

# Copiar optimizador manual de RAM sin programar drop_caches cada hora
if [[ -f "/bin/optimizar_vps.sh" ]]; then
    cp -af "/bin/optimizar_vps.sh" /usr/local/bin/optimizar_vps.sh 2>/dev/null || true
    chmod +x /usr/local/bin/optimizar_vps.sh /bin/optimizar_vps.sh
fi
rm -f /etc/cron.d/auto_opt_vps 2>/dev/null || true

# Copiar o descargar herramientas de Install/
_inst_files=(
    "EasyRSA-3.0.1.tgz" "ShellBot.sh" "botssh" "cert" "instsqd" "key" "list"
    "resolved.conf" "slowdns" "squid3" "sshd_config" "stunnel" "stunnel.pem"
    "tcptweaker.sh" "udp" "version"
)
if [[ -d "./Install" ]]; then
    cp -rf ./Install/* /etc/SSHPlus/ 2>/dev/null || true
    cp -af ./Install/udp /bin/udp 2>/dev/null || true
    cp -af ./Install/instsqd /bin/instsqd 2>/dev/null || true
    cp -af ./Install/slowdns /bin/slowdns 2>/dev/null || true
else
    for _if in "${_inst_files[@]}"; do
        curl -fsSL "$REPO_RAW/Install/$_if" -o "/etc/SSHPlus/$_if" 2>/dev/null || \
        wget -q "$REPO_RAW/Install/$_if" -O "/etc/SSHPlus/$_if" 2>/dev/null || true
    done
    cp -af /etc/SSHPlus/udp /bin/udp 2>/dev/null || true
    cp -af /etc/SSHPlus/instsqd /bin/instsqd 2>/dev/null || true
    cp -af /etc/SSHPlus/slowdns /bin/slowdns 2>/dev/null || true
fi
chmod +x /bin/udp /bin/instsqd /bin/slowdns 2>/dev/null || true

# Colocar scripts python y bots en /etc/SSHPlus/
for _f in cabecalho bot open.py proxy.py wsproxy.py ShellBot.sh botssh crisdev_bot.py activar_bot.sh; do
    if [[ -f "/bin/$_f" ]]; then
        cp -af "/bin/$_f" /etc/SSHPlus/ 2>/dev/null || true
    fi
done
chmod +x /etc/SSHPlus/* 2>/dev/null || true

# Configurar servicio systemd para crisdev-bot si no existe
if [[ ! -f /etc/systemd/system/crisdev-bot.service ]]; then
    cat << 'EOF' > /etc/systemd/system/crisdev-bot.service
[Unit]
Description=CRISDEV Telegram Bot Service
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=/bin
ExecStart=/usr/bin/python3 /bin/crisdev_bot.py
Restart=always
RestartSec=5
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload >/dev/null 2>&1 || true
fi

# Descargar script maestro SSH-CRIS
if [[ -f "./ssh-cris.sh" ]]; then
    cp -af "./ssh-cris.sh" "$INSTALL_DIR/$BIN_NAME"
else
    curl -fsSL "$REPO_RAW/ssh-cris.sh" -o "$INSTALL_DIR/$BIN_NAME" 2>/dev/null || \
    wget -q "$REPO_RAW/ssh-cris.sh" -O "$INSTALL_DIR/$BIN_NAME"
fi
chmod +x "$INSTALL_DIR/$BIN_NAME"

# Desplegar carpeta modular proxy/wsclasico y proxy/wsnativo (sin activar puertos automáticamente)
mkdir -p "$INSTALL_DIR/proxy/wsclasico" "$INSTALL_DIR/proxy/wsnativo" "$INSTALL_DIR/badvpn"
for _pf in wsproxy.py instalar.sh desinstalar.sh check.sh ws.conf.template; do
    if [[ -f "./proxy/wsclasico/$_pf" ]]; then
        cp -af "./proxy/wsclasico/$_pf" "$INSTALL_DIR/proxy/wsclasico/$_pf"
    else
        curl -fsSL "$REPO_RAW/proxy/wsclasico/$_pf" -o "$INSTALL_DIR/proxy/wsclasico/$_pf" 2>/dev/null || \
        wget -q "$REPO_RAW/proxy/wsclasico/$_pf" -O "$INSTALL_DIR/proxy/wsclasico/$_pf" 2>/dev/null || true
    fi
done
chmod +x "$INSTALL_DIR/proxy/wsclasico/"*.sh "$INSTALL_DIR/proxy/wsclasico/wsproxy.py" 2>/dev/null || true

for _nf in wsproxy-c.c instalar.sh desinstalar.sh check.sh watchdog.sh ws-c.conf.template; do
    if [[ -f "./proxy/wsnativo/$_nf" ]]; then
        cp -af "./proxy/wsnativo/$_nf" "$INSTALL_DIR/proxy/wsnativo/$_nf"
    else
        curl -fsSL "$REPO_RAW/proxy/wsnativo/$_nf" -o "$INSTALL_DIR/proxy/wsnativo/$_nf" 2>/dev/null || \
        wget -q "$REPO_RAW/proxy/wsnativo/$_nf" -O "$INSTALL_DIR/proxy/wsnativo/$_nf" 2>/dev/null || true
    fi
done
chmod +x "$INSTALL_DIR/proxy/wsnativo/"*.sh 2>/dev/null || true

# Desplegar carpeta modular badvpn (sin activar puertos automáticamente)
for _bf in instalar.sh desinstalar.sh check.sh udp antcrashvpn.sh; do
    if [[ -f "./badvpn/$_bf" ]]; then
        cp -af "./badvpn/$_bf" "$INSTALL_DIR/badvpn/$_bf"
    else
        curl -fsSL "$REPO_RAW/badvpn/$_bf" -o "$INSTALL_DIR/badvpn/$_bf" 2>/dev/null || \
        wget -q "$REPO_RAW/badvpn/$_bf" -O "$INSTALL_DIR/badvpn/$_bf" 2>/dev/null || true
    fi
done
chmod +x "$INSTALL_DIR/badvpn/"*.sh "$INSTALL_DIR/badvpn/udp" 2>/dev/null || true

# Desplegar componentes backend Python CRISDEV v2.0
echo -e "${YELLOW}[*]${NC} Desplegando motor de base de datos SQLite WAL y demonios CRISDEV..."
mkdir -p "$INSTALL_DIR" /etc/crisdev /var/log/crisdev

for _py_mod in crisdev_db.py crisdev_checkuser.py crisdev_limiter.py crisdev_pam_banner.py crisdev_api_server.py; do
    if [[ -f "./$_py_mod" ]]; then
        cp -af "./$_py_mod" "$INSTALL_DIR/$_py_mod"
    else
        curl -fsSL "$REPO_RAW/$_py_mod" -o "$INSTALL_DIR/$_py_mod" 2>/dev/null || \
        wget -q "$REPO_RAW/$_py_mod" -O "$INSTALL_DIR/$_py_mod" 2>/dev/null || true
    fi
    chmod +x "$INSTALL_DIR/$_py_mod" 2>/dev/null || true
    ln -sfn "$INSTALL_DIR/$_py_mod" "/usr/local/bin/$_py_mod" 2>/dev/null || true
done

# Inicializar Base de Datos SQLite WAL y sincronizar usuarios existentes
python3 -c "import sys; sys.path.append('$INSTALL_DIR'); import crisdev_db; crisdev_db.init_db(); crisdev_db.sync_from_system()" >/dev/null 2>&1 || true

# Configurar servicio systemd: CheckUser & aToken (Puertos 5000 y 8888)
cat > /etc/systemd/system/crisdev-checkuser.service << 'EOF'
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

# Configurar servicio systemd: Limitador Multilogin Multi-Protocolo
cat > /etc/systemd/system/crisdev-limiter.service << 'EOF'
[Unit]
Description=CRISDEV Multi-Protocol Limiter Daemon
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=/opt/ssh-cris
ExecStart=/usr/bin/python3 /opt/ssh-cris/crisdev_limiter.py
Restart=always
RestartSec=5
StandardOutput=null
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

# Configurar servicio systemd: API REST Catálogo y Clúster (Puerto 8088)
cat > /etc/systemd/system/crisdev-api.service << 'EOF'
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
StandardOutput=null
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload >/dev/null 2>&1 || true
# Instalación limpia: NO arrancar puertos ni servicios automáticamente
# Solo reiniciar si el servicio ya estaba previamente activo antes de actualizar
systemctl is-active --quiet crisdev-checkuser.service 2>/dev/null && systemctl restart crisdev-checkuser.service >/dev/null 2>&1 || true
systemctl is-active --quiet crisdev-limiter.service 2>/dev/null && systemctl restart crisdev-limiter.service >/dev/null 2>&1 || true
systemctl is-active --quiet crisdev-api.service 2>/dev/null && systemctl restart crisdev-api.service >/dev/null 2>&1 || true

# Configurar banner dinámico PAM en OpenSSH
if ! grep -q 'crisdev_pam_banner.py' /etc/pam.d/sshd 2>/dev/null; then
    echo "session optional pam_exec.so stdout /usr/bin/python3 /opt/ssh-cris/crisdev_pam_banner.py" >> /etc/pam.d/sshd
fi

# Instalar BadVPN (badvpn-udpgw) binario y compilar si es necesario
echo -e "${YELLOW}[*]${NC} Compilando e instalando BadVPN udpgw..."
if [[ ! -x /usr/local/bin/badvpn-udpgw && ! -x /bin/badvpn-udpgw ]]; then
    mkdir -p /usr/local/src
    (
        cd /usr/local/src
        curl -fsSL "https://github.com/ambrop72/badvpn/archive/refs/tags/1.999.130.tar.gz" -o badvpn-1.999.130.tar.gz 2>/dev/null || wget -q "https://github.com/ambrop72/badvpn/archive/refs/tags/1.999.130.tar.gz" -O badvpn-1.999.130.tar.gz
        tar -xzf badvpn-1.999.130.tar.gz 2>/dev/null || true
        mkdir -p badvpn-build && cd badvpn-build
        cmake ../badvpn-1.999.130 -DCMAKE_INSTALL_PREFIX=/usr/local -DBUILD_NOTHING_BY_DEFAULT=1 -DBUILD_UDPGW=1 >/dev/null 2>&1 || true
        make -j$(nproc 2>/dev/null || echo 1) >/dev/null 2>&1 || true
        make install >/dev/null 2>&1 || true
    )
fi
chmod +x /usr/local/bin/badvpn-udpgw /bin/badvpn-udpgw 2>/dev/null || true
ln -sfn /usr/local/bin/badvpn-udpgw /bin/badvpn-udpgw 2>/dev/null || true

# Configurar servicio systemd para BadVPN (puerto 7300 por defecto)
cat > /etc/systemd/system/badvpn-udpgw.service << 'EOF'
[Unit]
Description=BadVPN UDP Gateway (Port 7300)
After=network.target

[Service]
Type=simple
ExecStart=/usr/local/bin/badvpn-udpgw --listen-addr 127.0.0.1:7300 --max-clients 1024 --max-connections-for-client 64 --client-socket-sndbuf 262144
Restart=always
RestartSec=2
LimitNOFILE=65535
MemoryHigh=384M
MemoryMax=512M

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload >/dev/null 2>&1 || true
# BadVPN service installed (will start only when activated from menu)

# ==============================================================================
# Instalar Motor Nativo C epoll WebSocket/HTTP Proxy (wsproxy-c) en Puerto 80
# ==============================================================================
echo -e "${YELLOW}[*]${NC} Compilando e instalando Motor Nativo wsproxy-c (epoll - Puerto 80)..."
mkdir -p /usr/local/src /usr/local/bin
WS_ARCH="$(uname -m)"
# Preferir fuente canonica en proxy/wsnativo/wsproxy-c.c
if [[ -f "./proxy/wsnativo/wsproxy-c.c" ]]; then
    cp -af "./proxy/wsnativo/wsproxy-c.c" /usr/local/src/wsproxy-c.c
elif [[ -f "$INSTALL_DIR/proxy/wsnativo/wsproxy-c.c" ]]; then
    cp -af "$INSTALL_DIR/proxy/wsnativo/wsproxy-c.c" /usr/local/src/wsproxy-c.c
elif [[ -f "./wsproxy-c.c" ]]; then
    cp -af "./wsproxy-c.c" /usr/local/src/wsproxy-c.c
else
    curl -fsSL "${REPO_RAW}/proxy/wsnativo/wsproxy-c.c" -o /usr/local/src/wsproxy-c.c 2>/dev/null || \
    curl -fsSL "${REPO_RAW}/wsproxy-c.c" -o /usr/local/src/wsproxy-c.c 2>/dev/null || \
    wget -qO /usr/local/src/wsproxy-c.c "${REPO_RAW}/proxy/wsnativo/wsproxy-c.c" 2>/dev/null || true
fi
if [[ -s /usr/local/src/wsproxy-c.c ]] && command -v gcc >/dev/null 2>&1; then
    gcc -O2 -Wall -Wextra -o /usr/local/bin/wsproxy-c.tmp /usr/local/src/wsproxy-c.c 2>/dev/null && \
        mv -f /usr/local/bin/wsproxy-c.tmp /usr/local/bin/wsproxy-c || rm -f /usr/local/bin/wsproxy-c.tmp
fi
if [[ ! -x /usr/local/bin/wsproxy-c ]]; then
    if [[ "$WS_ARCH" == "x86_64" || "$WS_ARCH" == "amd64" ]]; then
        [[ -f "./wsproxy-c-amd64" ]] && cp -af "./wsproxy-c-amd64" /usr/local/bin/wsproxy-c || \
        curl -fsSL "${REPO_RAW}/wsproxy-c-amd64" -o /usr/local/bin/wsproxy-c 2>/dev/null || \
        wget -qO /usr/local/bin/wsproxy-c "${REPO_RAW}/wsproxy-c-amd64" 2>/dev/null || true
    elif [[ "$WS_ARCH" == "aarch64" || "$WS_ARCH" == "arm64" ]]; then
        [[ -f "./wsproxy-c-arm64" ]] && cp -af "./wsproxy-c-arm64" /usr/local/bin/wsproxy-c || \
        curl -fsSL "${REPO_RAW}/wsproxy-c-arm64" -o /usr/local/bin/wsproxy-c 2>/dev/null || \
        wget -qO /usr/local/bin/wsproxy-c "${REPO_RAW}/wsproxy-c-arm64" 2>/dev/null || true
    fi
fi
chmod 755 /usr/local/bin/wsproxy-c 2>/dev/null || true

# ==============================================================================
# Configurar e Instalar Motor Dual WebSocket (Nativo en C + Clásico Python v4.5)
# Zero-Reconnections Edition (Anti-CGNAT, Keepalive 20s/5s, Sin Timeouts Mutilados)
# ==============================================================================
mkdir -p /etc/crisdev /etc/SSHPlus

# 1. Copiar Motor Python v4.5 Zero-Reconnect
# Preferir fuente canonica en proxy/wsclasico/wsproxy.py
if [[ -f "./proxy/wsclasico/wsproxy.py" ]]; then
    cp -af "./proxy/wsclasico/wsproxy.py" /usr/local/bin/wsproxy.py
    cp -af "./proxy/wsclasico/wsproxy.py" /etc/SSHPlus/wsproxy.py
elif [[ -f "$INSTALL_DIR/proxy/wsclasico/wsproxy.py" ]]; then
    cp -af "$INSTALL_DIR/proxy/wsclasico/wsproxy.py" /usr/local/bin/wsproxy.py
    cp -af "$INSTALL_DIR/proxy/wsclasico/wsproxy.py" /etc/SSHPlus/wsproxy.py
elif [[ -f "./wsproxy.py" ]]; then
    cp -af "./wsproxy.py" /usr/local/bin/wsproxy.py
    cp -af "./wsproxy.py" /etc/SSHPlus/wsproxy.py
else
    curl -fsSL "${REPO_RAW}/proxy/wsclasico/wsproxy.py" -o /usr/local/bin/wsproxy.py 2>/dev/null || \
    curl -fsSL "${REPO_RAW}/wsproxy.py" -o /usr/local/bin/wsproxy.py 2>/dev/null || \
    wget -qO /usr/local/bin/wsproxy.py "${REPO_RAW}/proxy/wsclasico/wsproxy.py" 2>/dev/null || true
    cp -af /usr/local/bin/wsproxy.py /etc/SSHPlus/wsproxy.py 2>/dev/null || true
fi
chmod 755 /usr/local/bin/wsproxy.py /etc/SSHPlus/wsproxy.py 2>/dev/null || true
ln -sfn /usr/local/bin/wsproxy.py /usr/bin/wsproxy.py 2>/dev/null || true

# 2. Configuración Central WebSocket
if [[ ! -f /etc/crisdev/ws.conf ]]; then
    cat > /etc/crisdev/ws.conf << 'EOF'
WS_ACTIVE_ENGINE=c
LISTEN_ADDR=0.0.0.0
LISTEN_PORT=80
TARGET_HOST=127.0.0.1
TARGET_PORT=22
HTTP_STATUS=101
BANNER_MSG=HTTP CONEXION WS
IDLE_TIMEOUT=300
MAX_CONNS=16384
WS_C_PORT=80
WS_PY_PORT=8080
EOF
    chmod 644 /etc/crisdev/ws.conf
fi
cp -af /etc/crisdev/ws.conf /etc/sshplus-ws.conf 2>/dev/null || true

# 3. Servicio Systemd: Motor Nativo en C (crisdev-ws-c.service)
cat > /etc/systemd/system/crisdev-ws-c.service << 'EOF'
[Unit]
Description=CRISDEV Native epoll WebSocket/HTTP Proxy (Port 80 C Core)
After=network-online.target ssh.service
Wants=network-online.target ssh.service
StartLimitIntervalSec=0

[Service]
Type=simple
User=root
EnvironmentFile=-/etc/crisdev/ws.conf
EnvironmentFile=-/etc/crisdev/ws-c.conf
ExecStart=/bin/sh -c 'exec /usr/local/bin/wsproxy-c --bind "${LISTEN_ADDR:-0.0.0.0}" --port "${LISTEN_PORT:-80}" --target "${TARGET_HOST:-127.0.0.1}:${TARGET_PORT:-22}" --status "${HTTP_STATUS:-auto}" --idle "${IDLE_TIMEOUT:-300}" --max-conns "${MAX_CONNS:-16384}" ${BANNER_MSG:+--msg "$BANNER_MSG"}'
Restart=always
RestartSec=1
OOMScoreAdjust=-900
LimitNOFILE=65535
MemoryMax=256M
TasksMax=64
NoNewPrivileges=yes
ProtectSystem=full
PrivateTmp=yes
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

# 4. Servicio Systemd: Motor Clásico Python v4.5 epoll (crisdev-ws-python.service)
cat > /etc/systemd/system/crisdev-ws-python.service << 'EOF'
[Unit]
Description=CRISDEV Ultra-Stable WebSocket/HTTP Proxy (Python v4.5 Zero-Reconnect)
After=network-online.target ssh.service
Wants=network-online.target ssh.service
StartLimitIntervalSec=0

[Service]
Type=simple
User=root
EnvironmentFile=-/etc/crisdev/ws.conf
EnvironmentFile=-/etc/crisdev/ws-python.conf
ExecStart=/bin/sh -c 'exec /usr/bin/python3 /usr/local/bin/wsproxy.py -b "${LISTEN_ADDR:-0.0.0.0}" -p "${LISTEN_PORT:-80}" -t "${TARGET_HOST:-127.0.0.1}:${TARGET_PORT:-22}" -s "${HTTP_STATUS:-auto}" ${BANNER_MSG:+-m "$BANNER_MSG"}'
Restart=always
RestartSec=1
OOMScoreAdjust=-900
LimitNOFILE=65535
MemoryMax=512M
TasksMax=128
NoNewPrivileges=yes
ProtectSystem=full
PrivateTmp=yes
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

# Alias de compatibilidad hacia el servicio activo
ln -sfn /etc/systemd/system/crisdev-ws-c.service /etc/systemd/system/sshplus-ws.service 2>/dev/null || true

# Eliminar arranques legacy de wsproxy.py en /etc/autostart y liberar sockets colgados
[[ -f /etc/autostart ]] && sed -i '/wsproxy\.py/d' /etc/autostart 2>/dev/null || true
pkill -9 -f 'wsproxy.py' 2>/dev/null || true
screen -wipe >/dev/null 2>&1 || true
systemctl daemon-reload >/dev/null 2>&1 || true

# Instalación limpia: NO arrancar puertos ni servicios WS automáticamente
# Solo reiniciar si el motor ya estaba previamente activo antes de actualizar
systemctl daemon-reload >/dev/null 2>&1 || true
if systemctl is-active --quiet crisdev-ws-c.service 2>/dev/null; then
    systemctl restart crisdev-ws-c.service >/dev/null 2>&1 || true
elif systemctl is-active --quiet crisdev-ws-python.service 2>/dev/null; then
    systemctl restart crisdev-ws-python.service >/dev/null 2>&1 || true
fi

# Instalar Core UDP CRIS (Hysteria v1.3.5)
echo -e "${YELLOW}[*]${NC} Descargando Core UDP CRIS (Hysteria v1.3.5)..."
ARCH=$(uname -m)
if [[ "$ARCH" == "x86_64" || "$ARCH" == "amd64" ]]; then
    curl -fsSL "https://github.com/apernet/hysteria/releases/download/v1.3.5/hysteria-linux-amd64" -o /usr/local/bin/hysteria1 2>/dev/null || \
    wget -q "https://github.com/apernet/hysteria/releases/download/v1.3.5/hysteria-linux-amd64" -O /usr/local/bin/hysteria1 2>/dev/null || \
    curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/hysteria1-amd64" -o /usr/local/bin/hysteria1 2>/dev/null || \
    wget -q "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/hysteria1-amd64" -O /usr/local/bin/hysteria1 2>/dev/null || true
elif [[ "$ARCH" == "aarch64" || "$ARCH" == "arm64" ]]; then
    curl -fsSL "https://github.com/apernet/hysteria/releases/download/v1.3.5/hysteria-linux-arm64" -o /usr/local/bin/hysteria1 2>/dev/null || \
    wget -q "https://github.com/apernet/hysteria/releases/download/v1.3.5/hysteria-linux-arm64" -O /usr/local/bin/hysteria1 2>/dev/null || \
    curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/hysteria1-arm64" -o /usr/local/bin/hysteria1 2>/dev/null || \
    wget -q "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/hysteria1-arm64" -O /usr/local/bin/hysteria1 2>/dev/null || true
fi
chmod 755 /usr/local/bin/hysteria1 2>/dev/null || true
ln -sfn /usr/local/bin/hysteria1 /usr/local/bin/hysteria 2>/dev/null || true
ln -sfn /usr/local/bin/hysteria1 /bin/hysteria1 2>/dev/null || true
ln -sfn /usr/local/bin/hysteria1 /bin/hysteria 2>/dev/null || true
chmod 755 /usr/local/bin/hysteria /bin/hysteria1 /bin/hysteria 2>/dev/null || true

# Instalar Core SlowDNS (dnstt-server)
echo -e "${YELLOW}[*]${NC} Descargando Core SlowDNS (dnstt-server)..."
if [[ "$ARCH" == "x86_64" || "$ARCH" == "amd64" ]]; then
    curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/dnstt-server-amd64" -o /usr/local/bin/dnstt-server 2>/dev/null || \
    wget -q "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/dnstt-server-amd64" -O /usr/local/bin/dnstt-server 2>/dev/null || \
    curl -fsSL "https://dnstt.network/dnstt-server-linux-amd64" -o /usr/local/bin/dnstt-server 2>/dev/null || true
elif [[ "$ARCH" == "aarch64" || "$ARCH" == "arm64" ]]; then
    curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/dnstt-server-arm64" -o /usr/local/bin/dnstt-server 2>/dev/null || \
    wget -q "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/dnstt-server-arm64" -O /usr/local/bin/dnstt-server 2>/dev/null || \
    curl -fsSL "https://dnstt.network/dnstt-server-linux-arm64" -o /usr/local/bin/dnstt-server 2>/dev/null || true
fi
chmod 755 /usr/local/bin/dnstt-server 2>/dev/null || true
ln -sfn /usr/local/bin/dnstt-server /bin/dnstt-server 2>/dev/null || true
chmod 755 /bin/dnstt-server 2>/dev/null || true

# Instalar Core Chisel Tunnel (jpillora/chisel)
echo -e "${YELLOW}[*]${NC} Descargando Core Chisel Tunnel..."
if [[ ! -x /usr/local/bin/chisel && ! -x /bin/chisel ]]; then
    if [[ "$ARCH" == "x86_64" || "$ARCH" == "amd64" ]]; then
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
    elif [[ "$ARCH" == "aarch64" || "$ARCH" == "arm64" ]]; then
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
fi
chmod 755 /usr/local/bin/chisel 2>/dev/null || true
ln -sfn /usr/local/bin/chisel /usr/bin/chisel 2>/dev/null || true
ln -sfn /usr/local/bin/chisel /bin/chisel 2>/dev/null || true
chmod 755 /bin/chisel /usr/bin/chisel 2>/dev/null || true

# Instalar Core BHTTP (Motor C AVX2 + Long-Polling 800ms + BHP2 Lanes) y XHTTP (TLS/HTTP2)
echo -e "${YELLOW}[*]${NC} Instalando Cores BHTTP v3 (Motor C AVX2/BHP2) & BHTTP-TLS (XHTTP)..."
mkdir -p /etc/bhttp /etc/bhttp/certs /etc/sysctl.d
if [[ -f "./bhttp-server.c" ]]; then
    cp -af "./bhttp-server.c" /etc/bhttp/bhttp-server.c
else
    curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/bhttp-server.c" -o /etc/bhttp/bhttp-server.c 2>/dev/null || \
    wget -q "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/bhttp-server.c" -O /etc/bhttp/bhttp-server.c 2>/dev/null || true
fi

if [[ -s /etc/bhttp/bhttp-server.c ]] && ! command -v gcc >/dev/null 2>&1; then
    if command -v apt-get >/dev/null 2>&1; then
        DEBIAN_FRONTEND=noninteractive apt-get update -qq 2>/dev/null || true
        DEBIAN_FRONTEND=noninteractive apt-get install -y -qq gcc 2>/dev/null || true
    fi
fi

BHTTP_C_BUILT=0
if [[ -s /etc/bhttp/bhttp-server.c ]] && command -v gcc >/dev/null 2>&1; then
    if gcc -O3 -march=native -mtune=native -pthread -o /usr/local/bin/bhttp-server /etc/bhttp/bhttp-server.c 2>/dev/null || \
       gcc -O2 -pthread -o /usr/local/bin/bhttp-server /etc/bhttp/bhttp-server.c 2>/dev/null; then
        BHTTP_C_BUILT=1
    fi
fi

if [[ "$ARCH" == "x86_64" || "$ARCH" == "amd64" ]]; then
    if [[ "$BHTTP_C_BUILT" -eq 0 ]]; then
        curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/bhttp-server-amd64" -o /usr/local/bin/bhttp-server 2>/dev/null || \
        wget -q "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/bhttp-server-amd64" -O /usr/local/bin/bhttp-server 2>/dev/null || true
    fi
    curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/xhttp-server-amd64" -o /usr/local/bin/xhttp-server 2>/dev/null || \
    wget -q "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/xhttp-server-amd64" -O /usr/local/bin/xhttp-server 2>/dev/null || true
elif [[ "$ARCH" == "aarch64" || "$ARCH" == "arm64" ]]; then
    if [[ "$BHTTP_C_BUILT" -eq 0 ]]; then
        curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/bhttp-server-arm64" -o /usr/local/bin/bhttp-server 2>/dev/null || \
        wget -q "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/bhttp-server-arm64" -O /usr/local/bin/bhttp-server 2>/dev/null || true
    fi
    curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/xhttp-server-arm64" -o /usr/local/bin/xhttp-server 2>/dev/null || \
    wget -q "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/xhttp-server-arm64" -O /usr/local/bin/xhttp-server 2>/dev/null || true
fi
chmod 755 /usr/local/bin/bhttp-server /usr/local/bin/xhttp-server 2>/dev/null || true
ln -sfn /usr/local/bin/bhttp-server /usr/local/bin/bhttp 2>/dev/null || true
ln -sfn /usr/local/bin/bhttp-server /bin/bhttp-server 2>/dev/null || true
ln -sfn /usr/local/bin/bhttp-server /bin/bhttp 2>/dev/null || true
ln -sfn /usr/local/bin/xhttp-server /usr/local/bin/xhttp 2>/dev/null || true
ln -sfn /usr/local/bin/xhttp-server /bin/xhttp-server 2>/dev/null || true
ln -sfn /usr/local/bin/xhttp-server /bin/xhttp 2>/dev/null || true

# Generar certificado TLS ECDSA centralizado (/etc/ssl/crisdev/) para Stunnel, V2Ray, BHTTP-TLS y Hysteria2
if [[ ! -f /etc/ssl/crisdev/fullchain.crt || ! -f /etc/ssl/crisdev/private.key ]]; then
    if [[ -x /bin/v2ray/cert_manager.sh ]]; then
        bash /bin/v2ray/cert_manager.sh selfsigned "ip.crispdev.online" >/dev/null 2>&1 || true
    else
        mkdir -p /etc/ssl/crisdev /etc/bhttp
        openssl ecparam -name prime256v1 -genkey -noout -out /etc/ssl/crisdev/private.key >/dev/null 2>&1 || true
        openssl req -new -x509 -key /etc/ssl/crisdev/private.key -out /etc/ssl/crisdev/fullchain.crt -days 3650 \
            -subj "/CN=ip.crispdev.online" >/dev/null 2>&1 || true
        chmod 600 /etc/ssl/crisdev/private.key 2>/dev/null || true
        chmod 644 /etc/ssl/crisdev/fullchain.crt 2>/dev/null || true
        cp -f /etc/ssl/crisdev/fullchain.crt /etc/bhttp/server.crt 2>/dev/null || true
        cp -f /etc/ssl/crisdev/private.key /etc/bhttp/server.key 2>/dev/null || true
    fi
fi

# Instalar helper bhttp-connect para canal SSH sesión
cat > /usr/local/bin/bhttp-connect << 'EOF_BHTTP_CONN'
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
EOF_BHTTP_CONN
chmod 755 /usr/local/bin/bhttp-connect /bin/bhttp-connect 2>/dev/null || true

# Preparar directorio base para Hysteria (se configurará y activará desde el menú)
mkdir -p /etc/hysteria
systemctl daemon-reload >/dev/null 2>&1 || true

# Preparar estructura de BHTTP y BHTTP-TLS
mkdir -p /etc/bhttp /etc/bhttp/certs
touch /etc/bhttp/config 2>/dev/null || true

# Instalar Core HCR Relay (HTTP Custom Relay)
echo -e "${YELLOW}[*]${NC} Descargando Core HCR Relay (hcr-server)..."
mkdir -p /etc/hcr-server
touch /etc/hcr-server/ports.conf 2>/dev/null || true
chmod 600 /etc/hcr-server/ports.conf 2>/dev/null || true
if [[ ! -x /usr/local/bin/hcr-server && ! -x /bin/hcr-server ]]; then
    curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/hcr-server" -o /usr/local/bin/hcr-server 2>/dev/null || \
    wget -q "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/hcr-server" -O /usr/local/bin/hcr-server 2>/dev/null || \
    curl -fsSL "https://www.dropbox.com/scl/fi/o8q0zs14a7xy03sk08a8j/hcr-server?rlkey=no7u3nggl0tw7i08rnadrao61&st=mb5b2zrg&dl=1" -o /usr/local/bin/hcr-server 2>/dev/null || \
    wget -q "https://www.dropbox.com/scl/fi/o8q0zs14a7xy03sk08a8j/hcr-server?rlkey=no7u3nggl0tw7i08rnadrao61&st=mb5b2zrg&dl=1" -O /usr/local/bin/hcr-server 2>/dev/null || true
fi
chmod 755 /usr/local/bin/hcr-server 2>/dev/null || true
ln -sfn /usr/local/bin/hcr-server /usr/bin/hcr-server 2>/dev/null || true
ln -sfn /usr/local/bin/hcr-server /bin/hcr-server 2>/dev/null || true
# Instalar Core UDP-Custom
echo -e "${YELLOW}[*]${NC} Descargando Core UDP-Custom (udp-custom)..."
mkdir -p /opt/udp-custom
if [[ ! -x /usr/local/bin/udp-custom && ! -x /bin/udp-custom ]]; then
    curl -fsSL "https://raw.githubusercontent.com/karl1999x/PandaScript/main/BINARIOS/udp-amd64.bin" -o /usr/local/bin/udp-custom 2>/dev/null || \
    curl -fsSL "https://github.com/AmnesiaPod/UDPCustom/releases/latest/download/udp-custom-linux-amd64" -o /usr/local/bin/udp-custom 2>/dev/null || \
    curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/udp-custom" -o /usr/local/bin/udp-custom 2>/dev/null || true
fi
chmod 755 /usr/local/bin/udp-custom 2>/dev/null || true
ln -sfn /usr/local/bin/udp-custom /usr/bin/udp-custom 2>/dev/null || true
ln -sfn /usr/local/bin/udp-custom /bin/udp-custom 2>/dev/null || true
ln -sfn /usr/local/bin/udp-custom /opt/udp-custom/server 2>/dev/null || true
chmod 755 /bin/udp-custom 2>/dev/null || true

# Instalar Core Hysteria v2 (apernet/hysteria v2)
echo -e "${YELLOW}[*]${NC} Descargando Core Hysteria v2..."
mkdir -p /etc/hysteria2 /etc/hysteria2/certs
if [[ ! -x /usr/local/bin/hysteria2 && ! -x /bin/hysteria2 ]]; then
    if [[ "$ARCH" == "x86_64" || "$ARCH" == "amd64" ]]; then
        curl -fsSL "https://github.com/apernet/hysteria/releases/latest/download/hysteria-linux-amd64" -o /usr/local/bin/hysteria2 2>/dev/null || \
        curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/hysteria2-amd64" -o /usr/local/bin/hysteria2 2>/dev/null || true
    elif [[ "$ARCH" == "aarch64" || "$ARCH" == "arm64" ]]; then
        curl -fsSL "https://github.com/apernet/hysteria/releases/latest/download/hysteria-linux-arm64" -o /usr/local/bin/hysteria2 2>/dev/null || \
        curl -fsSL "https://raw.githubusercontent.com/soportecrisdev/SCRIP_CRISDEV/main/hysteria2-arm64" -o /usr/local/bin/hysteria2 2>/dev/null || true
    fi
fi
chmod 755 /usr/local/bin/hysteria2 2>/dev/null || true
ln -sfn /usr/local/bin/hysteria2 /usr/bin/hysteria2 2>/dev/null || true
ln -sfn /usr/local/bin/hysteria2 /bin/hysteria2 2>/dev/null || true
chmod 755 /bin/hysteria2 2>/dev/null || true

echo -e "${GREEN}[✔]${NC} Módulos y servicios instalados correctamente."

# Auto-detectar usrmerge (/bin == /usr/bin) y sanitizar symlinks previos
IS_USR_MERGE=0
if [[ "$(realpath /bin 2>/dev/null)" == "$(realpath /usr/bin 2>/dev/null)" ]] || [[ "$(readlink -f /bin 2>/dev/null)" == "/usr/bin" ]]; then
    IS_USR_MERGE=1
fi

sanitize_broken_symlinks() {
    local dir f target
    for dir in /bin /usr/bin /usr/local/bin; do
        [[ -d "$dir" ]] || continue
        for f in "$dir"/*; do
            [[ -L "$f" ]] || continue
            target=$(readlink "$f" 2>/dev/null || true)
            # Detectar enlaces circulares (hcr-manager -> hcr-manager o /bin/hcr -> /bin/hcr) o rotos
            if [[ "$target" == "$f" || "$target" == "$(basename "$f")" || "$target" == "$dir/$(basename "$f")" || ! -e "$f" ]]; then
                rm -f "$f" 2>/dev/null || true
            fi
        done
    done
}
sanitize_broken_symlinks

echo -e "${YELLOW}[3/4]${NC} Creando acceso canónico 'menu' y enlaces globales..."
# Garantizar que 'menu' sea la ÚNICA palabra oficial para abrir la suite
rm -f /bin/menu /usr/bin/menu /usr/local/bin/menu 2>/dev/null || true
ln -sfn "$INSTALL_DIR/$BIN_NAME" /usr/local/bin/menu
ln -sfn "$INSTALL_DIR/$BIN_NAME" /usr/bin/menu
ln -sfn "$INSTALL_DIR/$BIN_NAME" /bin/menu
chmod +x "$INSTALL_DIR/$BIN_NAME" /usr/local/bin/menu /usr/bin/menu /bin/menu 2>/dev/null || true

# Accesos secundarios silenciosos
ln -sfn "$INSTALL_DIR/$BIN_NAME" /usr/local/bin/ssh-cris
ln -sfn "$INSTALL_DIR/$BIN_NAME" /usr/local/bin/cris
ln -sfn "$INSTALL_DIR/$BIN_NAME" /usr/bin/ssh-cris 2>/dev/null || true
ln -sfn "$INSTALL_DIR/$BIN_NAME" /usr/bin/cris 2>/dev/null || true

# Garantizar que 'connection' y 'conexao' ejecuten el gestor de protocolos (/bin/connection)
if [[ -f "/bin/connection" ]]; then
    ln -sfn /bin/connection /usr/local/bin/connection 2>/dev/null || true
    ln -sfn /bin/connection /usr/bin/connection 2>/dev/null || true
    ln -sfn /bin/connection /usr/local/bin/conexao 2>/dev/null || true
    ln -sfn /bin/connection /usr/bin/conexao 2>/dev/null || true
    chmod +x /bin/connection /usr/local/bin/connection /usr/bin/connection 2>/dev/null || true
fi

sshplus_compat_alias() {
    local old="$1" new="$2"
    [[ "$old" == "$new" ]] && return 0
    [[ -e "/bin/$new" || -e "/usr/bin/$new" ]] || return 0
    rm -f "/bin/$old" "/usr/bin/$old" 2>/dev/null || true
    if [[ "$IS_USR_MERGE" -eq 1 ]]; then
        ln -sfn "/usr/bin/$new" "/usr/bin/$old" 2>/dev/null || cp -af "/usr/bin/$new" "/usr/bin/$old" 2>/dev/null || true
        chmod +x "/usr/bin/$old" 2>/dev/null || true
    else
        ln -sfn "/bin/$new" "/bin/$old" 2>/dev/null || cp -af "/bin/$new" "/bin/$old" 2>/dev/null || true
        chmod +x "/bin/$old" 2>/dev/null || true
    fi
}
sshplus_compat_alias conexao connection
sshplus_compat_alias bbr bbr-manager
sshplus_compat_alias tcptweaker tcptweaker.sh
sshplus_compat_alias udpcustom udp-custom-manager
sshplus_compat_alias udp-custom udp-custom-manager
sshplus_compat_alias hy2 hysteria2-manager
sshplus_compat_alias hysteria2 hysteria2-manager
sshplus_compat_alias zivpn zivpn-manager
sshplus_compat_alias udp-zivpn zivpn-manager
sshplus_compat_alias udpzivpn zivpn-manager
sshplus_compat_alias hcr hcr-manager
sshplus_compat_alias crearusuario createuser
sshplus_compat_alias criarteste createtest
sshplus_compat_alias remover removeuser
sshplus_compat_alias mudardata changedate
sshplus_compat_alias alterarsenha changepass
sshplus_compat_alias alterarlimite changelimit
sshplus_compat_alias ayuda help
sshplus_compat_alias detalhes details
sshplus_compat_alias otimizar optimize
sshplus_compat_alias painelv2ray v2raypanel
sshplus_compat_alias reiniciarservicos restartservices
sshplus_compat_alias reiniciarsistema restartsystem
sshplus_compat_alias senharoot rootpass
sshplus_compat_alias trafegototal totaltraffic
sshplus_compat_alias versao version
sshplus_compat_alias verifatt checkupdate
sshplus_compat_alias verifbot checkbot
sshplus_compat_alias botteste testbot
sshplus_compat_alias botteste.sh testbot.sh
sshplus_compat_alias inst-botteste install-testbot
sshplus_compat_alias watchdog watchdog-menu
sshplus_compat_alias guardian watchdog-menu

# Configurar e Iniciar Guardián Anti-Caídas (Watchdog Daemon)
cat > /etc/systemd/system/crisdev-watchdog.service << 'EOF_WD'
[Unit]
Description=CRISDEV Watchdog Auto-Heal Daemon
After=network.target network-online.target
Wants=network-online.target

[Service]
Type=simple
User=root
ExecStart=/bin/bash /bin/watchdog.sh
Restart=always
RestartSec=3s
LimitNOFILE=65535

[Install]
WantedBy=multi-user.target
EOF_WD
systemctl daemon-reload >/dev/null 2>&1 || true
systemctl is-active --quiet crisdev-watchdog.service 2>/dev/null && systemctl restart crisdev-watchdog.service >/dev/null 2>&1 || true
sanitize_broken_symlinks

# Configurar Banner Exclusivo de Login para HTTP Conexión / CRISDEV
sed -i '/HTTP_CONEXION_BANNER_START/,/HTTP_CONEXION_BANNER_END/d' /root/.bashrc 2>/dev/null || true
sed -i '/NOXURASSH_BANNER_START/,/NOXURASSH_BANNER_END/d' /root/.bashrc 2>/dev/null || true
sed -i '/SSHPLUS_BANNER_START/,/SSHPLUS_BANNER_END/d' /root/.bashrc 2>/dev/null || true
grep -v -E 'NoxuraSSH|by J DAVID AG|ALFAINTERNET|JDAVIDAG1' /root/.bashrc > /tmp/.bashrc.clean 2>/dev/null && mv -f /tmp/.bashrc.clean /root/.bashrc

cat <<'BASHRC_BANNER' >>/root/.bashrc
# HTTP_CONEXION_BANNER_START
CYAN=$'\033[1;38;2;76;228;255m'
NEON=$'\033[1;38;2;0;255;127m'
GOLD=$'\033[1;38;2;255;179;71m'
WHITE=$'\033[1;37m'
GREEN=$'\033[0;32m'
RESET=$'\033[0m'

echo "clear" >/dev/null 2>&1
echo -e "${CYAN}============================================================${RESET}"
echo -e "${CYAN}                      ⚡ HTTP CONEXIÓN ⚡${RESET}"
echo -e "${NEON}                     Master VPS by CRISDEV${RESET}"
echo -e "${CYAN}============================================================${RESET}"
echo -e "${GREEN}NOMBRE DEL SERVIDOR:${RESET} ${WHITE}$HOSTNAME${RESET}"
echo -e "${GREEN}SERVIDOR EN MARCHA:${RESET}  ${WHITE}$(uptime -p 2>/dev/null || uptime | awk '{print $3,$4}' | tr -d ',')${RESET}"
echo -e "${GREEN}FECHA:${RESET}               ${WHITE}$(date +'%d-%m-%Y')${RESET}"
echo -e "${GREEN}HORA:${RESET}                ${WHITE}$(date +'%T')${RESET}"
echo -e "${CYAN}============================================================${RESET}"
echo -e "${NEON}ESCRIBA:${RESET} ${WHITE}menu${RESET}  ${CYAN}o${RESET}  ${WHITE}ssh-cris${RESET}"
echo -e ""
# HTTP_CONEXION_BANNER_END
BASHRC_BANNER

echo -e "${GREEN}[✔]${NC} Banner exclusivo de bienvenida HTTP Conexión configurado."

echo -e "${YELLOW}[4/4]${NC} Optimizando Kernel TCP BBR, puertos SSH base, Fail2Ban, vnStat y persistencia..."

sed -i 's/#*AllowTcpForwarding.*/AllowTcpForwarding yes/' /etc/ssh/sshd_config 2>/dev/null || true
sed -i 's/#*GatewayPorts.*/GatewayPorts yes/' /etc/ssh/sshd_config 2>/dev/null || true
sed -i 's/#*PasswordAuthentication.*/PasswordAuthentication yes/' /etc/ssh/sshd_config 2>/dev/null || true
sed -i 's/#*TCPKeepAlive.*/TCPKeepAlive yes/' /etc/ssh/sshd_config 2>/dev/null || true
grep -q "^ClientAliveInterval" /etc/ssh/sshd_config 2>/dev/null && sed -i 's/^#*ClientAliveInterval.*/ClientAliveInterval 25/' /etc/ssh/sshd_config || echo "ClientAliveInterval 25" >> /etc/ssh/sshd_config
grep -q "^ClientAliveCountMax" /etc/ssh/sshd_config 2>/dev/null && sed -i 's/^#*ClientAliveCountMax.*/ClientAliveCountMax 4/' /etc/ssh/sshd_config || echo "ClientAliveCountMax 4" >> /etc/ssh/sshd_config
grep -q "^MaxSessions" /etc/ssh/sshd_config 2>/dev/null && sed -i 's/^#*MaxSessions.*/MaxSessions 100/' /etc/ssh/sshd_config || echo "MaxSessions 100" >> /etc/ssh/sshd_config
grep -q "^MaxStartups" /etc/ssh/sshd_config 2>/dev/null && sed -i 's/^#*MaxStartups.*/MaxStartups 100:30:200/' /etc/ssh/sshd_config || echo "MaxStartups 100:30:200" >> /etc/ssh/sshd_config
grep -q "^UseDNS" /etc/ssh/sshd_config 2>/dev/null && sed -i 's/^#*UseDNS.*/UseDNS no/' /etc/ssh/sshd_config || echo "UseDNS no" >> /etc/ssh/sshd_config
systemctl restart sshd 2>/dev/null || systemctl restart ssh 2>/dev/null || true

# Instalación limpia: Solo garantizar puerto SSH para administración remota
SSH_CUR_PORT=$(grep -E '^Port ' /etc/ssh/sshd_config 2>/dev/null | awk '{print $2}' | head -n1)
[[ -z "$SSH_CUR_PORT" || ! "$SSH_CUR_PORT" =~ ^[0-9]+$ ]] && SSH_CUR_PORT=22
iptables -C INPUT -p tcp --dport "$SSH_CUR_PORT" -j ACCEPT 2>/dev/null || iptables -I INPUT -p tcp --dport "$SSH_CUR_PORT" -j ACCEPT 2>/dev/null || true
ufw allow "$SSH_CUR_PORT"/tcp >/dev/null 2>&1 || true

apply_vps_maintainability_and_traffic

echo ""
echo -e "${GREEN}════════════════════════════════════════════════════════════${NC}"
echo -e "${WHITE}  ⚡ ¡SUITE HTTP CONEXIÓN (CRISDEV) INSTALADA CON ÉXITO! ⚡${NC}"
echo -e "${GREEN}════════════════════════════════════════════════════════════${NC}"
echo -e "${WHITE}  👉 Para administrar tu servidor ejecuta únicamente: ${GREEN}menu${NC}"
echo -e "${GREEN}════════════════════════════════════════════════════════════${NC}"
echo ""

# Iniciar menú
exec "$INSTALL_DIR/$BIN_NAME"
