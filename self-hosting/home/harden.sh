#!/usr/bin/env bash
# Stops the Omnivore containers from reaching the rest of your home network.
# Omnivore opens web pages for you with a real browser. If a malicious page ever
# took that browser over, it should not be able to reach your other machines.
#   sudo ./harden.sh          turn on, also after every reboot
#   sudo ./harden.sh --check  show whether the rules are active
#   sudo ./harden.sh --off    remove again
set -euo pipefail

unit=/etc/systemd/system/omnivore-firewall.service
script=/usr/local/sbin/omnivore-firewall
[[ $EUID -eq 0 ]] || { echo "Run this with sudo." >&2; exit 1; }

case "${1:-}" in
  --check)
    iptables -S OMNIVORE-LAN 2>/dev/null && iptables -C DOCKER-USER -i omnivore0 -j OMNIVORE-LAN \
      && iptables -C INPUT -i omnivore0 -j OMNIVORE-HOST && echo "Active." && exit 0
    echo "Not active." >&2; exit 1 ;;
  --off)
    [[ -x $script ]] && "$script" off
    systemctl disable omnivore-firewall.service 2>/dev/null || true
    rm -f "$unit" "$script"; systemctl daemon-reload
    echo "Removed."; exit 0 ;;
  "") ;;
  *) echo "Usage: sudo ./harden.sh [--check|--off]" >&2; exit 1 ;;
esac

cat > "$script" <<'EOF'
#!/usr/bin/env bash
# Written by Omnivore's harden.sh.
set -euo pipefail
drop() { while iptables -D "$@" 2>/dev/null; do :; done; }
drop DOCKER-USER -i omnivore0 -j OMNIVORE-LAN
drop INPUT -i omnivore0 -j OMNIVORE-HOST
for c in OMNIVORE-LAN OMNIVORE-HOST; do iptables -F $c 2>/dev/null || true; iptables -X $c 2>/dev/null || true; done
[[ "${1:-}" == off ]] && exit 0

# Containers to other machines: DNS and the internet only, no private addresses.
iptables -N OMNIVORE-LAN
iptables -A OMNIVORE-LAN -o omnivore0 -j RETURN
iptables -A OMNIVORE-LAN -m conntrack --ctstate ESTABLISHED,RELATED -j RETURN
iptables -A OMNIVORE-LAN -p udp --dport 53 -j RETURN
iptables -A OMNIVORE-LAN -p tcp --dport 53 -j RETURN
for net in 10.0.0.0/8 172.16.0.0/12 192.168.0.0/16 100.64.0.0/10 169.254.0.0/16; do
  iptables -A OMNIVORE-LAN -d $net -j REJECT
done
iptables -I DOCKER-USER -i omnivore0 -j OMNIVORE-LAN

# Containers to this machine itself: DNS only.
iptables -N OMNIVORE-HOST
iptables -A OMNIVORE-HOST -m conntrack --ctstate ESTABLISHED,RELATED -j RETURN
iptables -A OMNIVORE-HOST -p udp --dport 53 -j RETURN
iptables -A OMNIVORE-HOST -p tcp --dport 53 -j RETURN
iptables -A OMNIVORE-HOST -j REJECT
iptables -I INPUT -i omnivore0 -j OMNIVORE-HOST
EOF
chmod 755 "$script"

cat > "$unit" <<EOF
[Unit]
Description=Keep Omnivore's containers off the home network
After=docker.service
Requires=docker.service
PartOf=docker.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=$script

[Install]
WantedBy=multi-user.target docker.service
EOF
systemctl daemon-reload
systemctl enable omnivore-firewall.service
systemctl restart omnivore-firewall.service
echo "Active. Omnivore can reach the internet, but not your home network."
