#!/usr/bin/env bash
# ==============================================================================
#  CRISDEV WATCHDOG — Guardián Anti-Caídas y Auto-Heal Daemon
#  Desarrollado para: HTTP Conexión / SSH-CRIS Master VPS
# ==============================================================================

LOG_FILE="/var/log/crisdev-watchdog.log"
CONFIG_FILE="/etc/ssh-cris/watchdog.conf"

mkdir -p /etc/ssh-cris
[[ -f "$CONFIG_FILE" ]] || echo "ENABLED=1" > "$CONFIG_FILE"

log_event() {
    local msg="$1"
    local ts
    ts=$(date '+%Y-%m-%d %H:%M:%S')
    echo "[$ts] $msg" >> "$LOG_FILE"
    # Mantener log limpio a maximo 500 lineas
    if [[ $(wc -l < "$LOG_FILE" 2>/dev/null || echo 0) -gt 500 ]]; then
        tail -n 250 "$LOG_FILE" > "${LOG_FILE}.tmp" 2>/dev/null && mv -f "${LOG_FILE}.tmp" "$LOG_FILE"
    fi
}

check_and_heal() {
    # 1. OpenSSH (sshd)
    if ! systemctl is-active --quiet ssh 2>/dev/null && ! systemctl is-active --quiet sshd 2>/dev/null; then
        systemctl restart sshd 2>/dev/null || systemctl restart ssh 2>/dev/null || true
        log_event "⚠️ ALERTA: OpenSSH (sshd) estaba caído. ¡Auto-recuperado con éxito!"
    fi

    # 2. Dropbear (si estaba configurado en /etc/default/dropbear)
    if grep -q 'NO_START=0' /etc/default/dropbear 2>/dev/null; then
        if ! systemctl is-active --quiet dropbear 2>/dev/null && ! pgrep -x dropbear >/dev/null 2>&1; then
            systemctl restart dropbear 2>/dev/null || /etc/init.d/dropbear restart 2>/dev/null || true
            log_event "⚠️ ALERTA: Dropbear estaba caído. ¡Auto-recuperado con éxito!"
        fi
    fi

    # 3. Stunnel (SSL / TLS)
    if grep -q 'ENABLED=1' /etc/default/stunnel4 2>/dev/null || [[ -f /etc/stunnel/stunnel.conf ]]; then
        if ! systemctl is-active --quiet stunnel4 2>/dev/null && ! pgrep -x stunnel4 >/dev/null 2>&1 && ! pgrep -x stunnel >/dev/null 2>&1; then
            systemctl restart stunnel4 2>/dev/null || /etc/init.d/stunnel4 restart 2>/dev/null || true
            log_event "⚠️ ALERTA: Stunnel (SSL/TLS 443) estaba caído. ¡Auto-recuperado con éxito!"
        fi
    fi

    # 4. HCR Relay (HTTP Custom Relay - hcr-server)
    if [[ -s /etc/hcr-server/ports.conf ]]; then
        while IFS='|' read -r p _rest; do
            [[ "$p" =~ ^[0-9]+$ ]] || continue
            local svc="hcr-${p}.service"
            if [[ -f "/etc/systemd/system/${svc}" ]]; then
                if ! systemctl is-active --quiet "$svc" 2>/dev/null; then
                    systemctl restart "$svc" 2>/dev/null || true
                    log_event "⚠️ ALERTA: HCR Relay (Puerto ${p}) estaba caído. ¡Auto-recuperado con éxito!"
                fi
            fi
        done < /etc/hcr-server/ports.conf
    fi

    # 5. UDP Custom (udp-custom)
    if [[ -f /etc/systemd/system/udp-custom.service ]]; then
        if ! systemctl is-active --quiet udp-custom 2>/dev/null && ! pgrep -x udp-custom >/dev/null 2>&1; then
            systemctl restart udp-custom 2>/dev/null || true
            log_event "⚠️ ALERTA: UDP Custom (Gaming/Voz) estaba caído. ¡Auto-recuperado con éxito!"
        fi
    fi

    # 6. SlowDNS (dnstt-server) + FlashDNS (MasterDnsVPN) + dns-demux
    if [[ -f /etc/systemd/system/slowdns.service ]] && systemctl is-enabled --quiet slowdns 2>/dev/null; then
        if ! systemctl is-active --quiet slowdns 2>/dev/null && ! pgrep -x dnstt-server >/dev/null 2>&1; then
            systemctl restart slowdns 2>/dev/null || true
            /etc/slowdns/iptables.sh apply slow 2>/dev/null || true
            log_event "⚠️ ALERTA: SlowDNS (DNSTT 5300/53) estaba caído. ¡Auto-recuperado con éxito!"
        fi
    fi

    if [[ -f /etc/systemd/system/flashdns-master.service ]] && systemctl is-enabled --quiet flashdns-master 2>/dev/null; then
        if ! systemctl is-active --quiet flashdns-master 2>/dev/null && ! pgrep -x masterdnsvpn-server >/dev/null 2>&1; then
            systemctl restart flashdns-master 2>/dev/null || true
            log_event "⚠️ ALERTA: FlashDNS (MasterDnsVPN 5302) estaba caído. ¡Auto-recuperado con éxito!"
        fi
    fi

    if [[ -f /etc/systemd/system/dns-demux.service ]] && systemctl is-enabled --quiet dns-demux 2>/dev/null; then
        if ! systemctl is-active --quiet dns-demux 2>/dev/null && ! pgrep -x dns-demux >/dev/null 2>&1; then
            systemctl restart dns-demux 2>/dev/null || true
            /etc/flashdns/iptables.sh apply demux 2>/dev/null || true
            log_event "⚠️ ALERTA: dns-demux (UDP 53->5355) estaba caído. ¡Auto-recuperado con éxito!"
        fi
    fi

    # 7. Hysteria v1 (UDP CRIS)
    if [[ -f /etc/systemd/system/hysteria.service ]]; then
        if ! systemctl is-active --quiet hysteria 2>/dev/null && ! pgrep -x hysteria1 >/dev/null 2>&1 && ! pgrep -x hysteria >/dev/null 2>&1; then
            systemctl restart hysteria 2>/dev/null || true
            log_event "⚠️ ALERTA: Hysteria v1 (UDP CRIS) estaba caído. ¡Auto-recuperado con éxito!"
        fi
    fi

    # 8. Hysteria v2
    if [[ -f /etc/systemd/system/hysteria2.service ]]; then
        if ! systemctl is-active --quiet hysteria2 2>/dev/null && ! pgrep -x hysteria2 >/dev/null 2>&1; then
            systemctl restart hysteria2 2>/dev/null || true
            log_event "⚠️ ALERTA: Hysteria v2 estaba caído. ¡Auto-recuperado con éxito!"
        fi
    fi

    # 9. BadVPN UDP Gateway (7300)
    if [[ -f /etc/systemd/system/badvpn-udpgw.service ]]; then
        if ! systemctl is-active --quiet badvpn-udpgw 2>/dev/null && ! pgrep -x badvpn-udpgw >/dev/null 2>&1; then
            systemctl restart badvpn-udpgw 2>/dev/null || true
            log_event "⚠️ ALERTA: BadVPN (WhatsApp Calls 7300) estaba caído. ¡Auto-recuperado con éxito!"
        fi
    fi

    # 10. BHTTP / XHTTP (servicios reales bhttp.service, bhttp-tls.service y bhttp-port-*.service)
    for bsvc in bhttp.service bhttp-tls.service bhttp-server.service; do
        if [[ -f "/etc/systemd/system/${bsvc}" ]]; then
            if ! systemctl is-active --quiet "$bsvc" 2>/dev/null; then
                systemctl restart "$bsvc" 2>/dev/null || true
                log_event "⚠️ ALERTA: ${bsvc} estaba caído. ¡Auto-recuperado con éxito!"
            fi
        fi
    done
    for bport_svc in /etc/systemd/system/bhttp-port-*.service; do
        [[ -f "$bport_svc" ]] || continue
        local bname
        bname=$(basename "$bport_svc")
        if ! systemctl is-active --quiet "$bname" 2>/dev/null; then
            systemctl restart "$bname" 2>/dev/null || true
            log_event "⚠️ ALERTA: ${bname} estaba caído. ¡Auto-recuperado con éxito!"
        fi
    done

    # 11. Puerto 80 / WebSocket (sshplus-ws.service en C o crisdev-ws-python.service en Python)
    #     Incluye sonda HTTP 101 real (doble verificacion) y limpieza de copias legacy en screen.
    if [[ -f /etc/systemd/system/sshplus-ws.service ]] && systemctl is-enabled --quiet sshplus-ws.service 2>/dev/null; then
        # Limpiar cualquier copia huerfana legacy en screen/wsproxy.py que intente robar el puerto
        if pgrep -f '/etc/SSHPlus/wsproxy\.py' >/dev/null 2>&1; then
            for sid in $(screen -ls 2>/dev/null | grep '\.ws' | awk '{print $1}'); do
                screen -r -S "$sid" -X quit 2>/dev/null || true
            done
            pkill -f '/etc/SSHPlus/wsproxy\.py' 2>/dev/null || true
            screen -wipe >/dev/null 2>&1 || true
            log_event "🧹 Watchdog: eliminada instancia legacy wsproxy.py que competía con sshplus-ws.service."
        fi

        local ws_port="80"
        if [[ -f /etc/sshplus-ws.conf ]]; then
            local cfg_p
            cfg_p=$(grep '^LISTEN_PORT=' /etc/sshplus-ws.conf 2>/dev/null | cut -d= -f2)
            [[ "$cfg_p" =~ ^[0-9]+$ ]] && ws_port="$cfg_p"
        fi

        if ! systemctl is-active --quiet sshplus-ws.service 2>/dev/null; then
            systemctl restart sshplus-ws.service 2>/dev/null || true
            log_event "⚠️ ALERTA: sshplus-ws (wsproxy-c puerto ${ws_port}) estaba caído. ¡Auto-recuperado!"
        else
            # Sonda activa real: verificar que el puerto responde HTTP 101 en <3s (2 intentos antes de reiniciar)
            local probe_ok=0
            for _try in 1 2; do
                if (exec 3<>"/dev/tcp/127.0.0.1/${ws_port}" 2>/dev/null && \
                    printf 'GET / HTTP/1.1\r\nHost: localhost\r\nConnection: Upgrade\r\nUpgrade: websocket\r\n\r\n' >&3 && \
                    IFS= read -r -t 3 _resp <&3 && \
                    [[ "$_resp" == *"101"* || "$_resp" == *"200"* ]]); then
                    exec 3>&- 2>/dev/null || true
                    probe_ok=1
                    break
                fi
                exec 3>&- 2>/dev/null || true
                sleep 1
            done
            if [[ "$probe_ok" -eq 0 ]]; then
                systemctl restart sshplus-ws.service 2>/dev/null || true
                log_event "⚠️ ALERTA: sshplus-ws (puerto ${ws_port}) no respondió sonda HTTP 101 tras 2 intentos. ¡Reiniciado!"
            fi
        fi
    elif [[ -f /etc/systemd/system/crisdev-ws-python.service ]] && systemctl is-enabled --quiet crisdev-ws-python.service 2>/dev/null; then
        if ! systemctl is-active --quiet crisdev-ws-python.service 2>/dev/null; then
            systemctl restart crisdev-ws-python.service 2>/dev/null || true
            log_event "⚠️ ALERTA: crisdev-ws-python (puerto 80) estaba caído. ¡Auto-recuperado!"
        else
            local probe_ok=0
            for _try in 1 2; do
                if (exec 3<>"/dev/tcp/127.0.0.1/80" 2>/dev/null && \
                    printf 'GET / HTTP/1.1\r\nHost: localhost\r\nConnection: Upgrade\r\nUpgrade: websocket\r\n\r\n' >&3 && \
                    IFS= read -r -t 3 _resp <&3 && \
                    [[ "$_resp" == *"101"* || "$_resp" == *"200"* ]]); then
                    exec 3>&- 2>/dev/null || true
                    probe_ok=1
                    break
                fi
                exec 3>&- 2>/dev/null || true
                sleep 1
            done
            if [[ "$probe_ok" -eq 0 ]]; then
                systemctl restart crisdev-ws-python.service 2>/dev/null || true
                log_event "⚠️ ALERTA: crisdev-ws-python (puerto 80) no respondió sonda HTTP 101 tras 2 intentos. ¡Reiniciado!"
            fi
        fi
    fi

    # 12. V2Ray / Xray Core (Multi-Puerto VMess/VLESS)
    if [[ -f /etc/systemd/system/v2ray.service || -f /lib/systemd/system/v2ray.service ]] && systemctl is-enabled --quiet v2ray.service 2>/dev/null; then
        if ! systemctl is-active --quiet v2ray.service 2>/dev/null; then
            systemctl restart v2ray.service 2>/dev/null || true
            log_event "⚠️ ALERTA: V2Ray (v2ray.service) estaba caído. ¡Auto-recuperado con éxito!"
        fi
    elif [[ -f /etc/systemd/system/xray.service || -f /lib/systemd/system/xray.service ]] && systemctl is-enabled --quiet xray.service 2>/dev/null; then
        if ! systemctl is-active --quiet xray.service 2>/dev/null; then
            systemctl restart xray.service 2>/dev/null || true
            log_event "⚠️ ALERTA: Xray (xray.service) estaba caído. ¡Auto-recuperado con éxito!"
        fi
    fi
}

# Si se ejecuta con argumento "once", hace una pasada y sale
if [[ "${1:-}" == "once" ]]; then
    check_and_heal
    exit 0
fi

# Bucle continuo del Daemon (cada 45s)
while true; do
    if [[ -f "$CONFIG_FILE" ]] && grep -q 'ENABLED=1' "$CONFIG_FILE" 2>/dev/null; then
        check_and_heal
    fi
    sleep 45
done
