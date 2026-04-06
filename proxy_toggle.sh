#!/bin/bash
# n3k00n3.github.io
# proxy_toggle.sh
# Uso: sudo ./proxy_toggle.sh [on|off|status]

PROXY_PORT=8889
BRIDGE_IF="bridge100"
BRIDGE_IP="192.168.2.1"
BRIDGE_NET="192.168.2.0/24"

GREEN='\033[0;32m'; RED='\033[0;31m'; YELLOW='\033[1;33m'; NC='\033[0m'

[ "$EUID" -ne 0 ] && { echo -e "${RED}[!] sudo necessario${NC}"; exit 1; }

detect_wifi() {
  local r
  r=$(networksetup -listallhardwareports 2>/dev/null | awk '/Wi-Fi/{getline; print $2}' | head -1)
  echo "${r:-en0}"
}

status() {
  echo ""
  echo "=== Status ==="
  echo "  pf:         $(pfctl -s info 2>/dev/null | awk '/^Status/{print $2}')"
  echo "  forwarding: $(sysctl -n net.inet.ip.forwarding 2>/dev/null)"
  echo "  bridge100:  $(ifconfig bridge100 2>/dev/null | awk '/inet /{print $2}' || echo 'sem IP')"
  WIFI=$(detect_wifi)
  echo "  wifi:       $WIFI ($(ipconfig getifaddr $WIFI 2>/dev/null))"
  echo "  nat rules:  $(sudo pfctl -s nat 2>/dev/null | grep -v anchor | grep -v ALTQ | grep -c rdr || echo 0) regras rdr ativas"
  echo ""
}

proxy_on() {
  echo ""
  echo "[+] Ativando proxy iPhone (bridge100)..."

  # Verificar bridge100
  if ! ifconfig "$BRIDGE_IF" &>/dev/null 2>&1; then
    echo -e "${RED}[!] $BRIDGE_IF nao encontrada.${NC}"
    echo "    Ative Internet Sharing via iPhone USB e reconecte o cabo."
    exit 1
  fi

  WIFI=$(detect_wifi)
  MAC_IP=$(ipconfig getifaddr "$WIFI" 2>/dev/null)

  echo "    bridge:  $BRIDGE_IF"
  echo "    wifi:    $WIFI ($MAC_IP)"
  echo "    rede:    $BRIDGE_NET"
  echo "    porta:   $PROXY_PORT"

  # Atribuir IP ao bridge100 se não tiver
  CURRENT_IP=$(ifconfig "$BRIDGE_IF" 2>/dev/null | awk '/inet /{print $2}')
  if [ -z "$CURRENT_IP" ]; then
    ifconfig "$BRIDGE_IF" "$BRIDGE_IP" netmask 255.255.255.0
    echo -e "    ${GREEN}ok${NC} IP $BRIDGE_IP atribuído ao $BRIDGE_IF"
  else
    echo -e "    ${GREEN}ok${NC} $BRIDGE_IF já tem IP: $CURRENT_IP"
    # Recalcular rede com IP atual
    BRIDGE_NET=$(echo "$CURRENT_IP" | awk -F. '{print $1"."$2"."$3".0/24"}')
  fi

  # IP forwarding
  sysctl -w net.inet.ip.forwarding=1 >/dev/null 2>&1
  echo -e "    ${GREEN}ok${NC} IP forwarding ativado"

  # Backup do pf.conf
  [ ! -f /etc/pf.conf.bak ] && cp /etc/pf.conf /etc/pf.conf.bak && echo "    backup: /etc/pf.conf.bak"

  # Escrever pf.conf limpo
  printf 'scrub-anchor "com.apple/*"\n'                                                         > /etc/pf.conf
  printf 'nat-anchor "com.apple/*"\n'                                                           >> /etc/pf.conf
  printf 'rdr-anchor "com.apple/*"\n'                                                           >> /etc/pf.conf
  printf 'nat on %s from %s to any -> (%s)\n' "$WIFI" "$BRIDGE_NET" "$WIFI"                    >> /etc/pf.conf
  printf 'rdr on %s inet proto tcp from any to any port 80  -> 127.0.0.1 port %s\n' \
    "$BRIDGE_IF" "$PROXY_PORT"                                                                  >> /etc/pf.conf
  printf 'rdr on %s inet proto tcp from any to any port 443 -> 127.0.0.1 port %s\n' \
    "$BRIDGE_IF" "$PROXY_PORT"                                                                  >> /etc/pf.conf
  printf 'dummynet-anchor "com.apple/*"\n'                                                      >> /etc/pf.conf
  printf 'anchor "com.apple/*"\n'                                                               >> /etc/pf.conf
  printf 'load anchor "com.apple" from "/etc/pf.anchors/com.apple"\n'                          >> /etc/pf.conf

  # Carregar pf
  pfctl -d 2>/dev/null

  ERR=$(pfctl -f /etc/pf.conf 2>&1)
  if echo "$ERR" | grep -qi "syntax error\|could not parse\|no IP"; then
    echo -e "    ${RED}Erro pf.conf:${NC}"
    echo "$ERR"
    echo ""
    echo "    pf.conf gerado:"
    cat /etc/pf.conf
    cp /etc/pf.conf.bak /etc/pf.conf
    exit 1
  fi

  pfctl -e 2>/dev/null
  echo -e "    ${GREEN}ok${NC} pf ativado"

  echo ""
  echo -e "${GREEN}[✓] Proxy ATIVO${NC}"
  echo ""
  echo "    Burp/Proxyman: escutar em 0.0.0.0:$PROXY_PORT (Invisible mode)"
  echo ""
  echo "    Verificar se iPhone está na rede:"
  echo "    arp -a | grep 192.168.2"
  echo ""
}

proxy_off() {
  echo ""
  echo "[-] Desativando..."

  if [ -f /etc/pf.conf.bak ]; then
    cp /etc/pf.conf.bak /etc/pf.conf
    echo -e "    ${GREEN}ok${NC} pf.conf restaurado"
  else
    printf 'scrub-anchor "com.apple/*"\n'   > /etc/pf.conf
    printf 'nat-anchor "com.apple/*"\n'     >> /etc/pf.conf
    printf 'rdr-anchor "com.apple/*"\n'     >> /etc/pf.conf
    printf 'dummynet-anchor "com.apple/*"\n' >> /etc/pf.conf
    printf 'anchor "com.apple/*"\n'         >> /etc/pf.conf
    printf 'load anchor "com.apple" from "/etc/pf.anchors/com.apple"\n' >> /etc/pf.conf
  fi

  sysctl -w net.inet.ip.forwarding=0 >/dev/null 2>&1
  pfctl -d 2>/dev/null
  pfctl -f /etc/pf.conf 2>/dev/null
  pfctl -e 2>/dev/null

  echo -e "    ${GREEN}ok${NC} desativado"
  echo ""
}

case "${1:-status}" in
  on|start)   proxy_on;  status ;;
  off|stop)   proxy_off; status ;;
  status)     status ;;
  *)
    echo "Uso: sudo $0 [on|off|status]"
    echo "  on     — ativa proxy transparente na porta $PROXY_PORT via $BRIDGE_IF"
    echo "  off    — desativa e restaura pf.conf original"
    echo "  status — mostra estado atual"
    ;;
esac
