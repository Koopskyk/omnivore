#!/usr/bin/env bash
# Gives Omnivore an https address that only works on your home network, with a free DuckDNS name.
#   ./home-address.sh NAME      asks for the token, and turns it on
#   ./home-address.sh --update  tells DuckDNS this machine's current home address
set -euo pipefail
cd "$(dirname "$0")"

update() {
  local name token ip answer
  name="$(sed -n 's/^HOME_DOMAIN=\(.*\)\.duckdns\.org$/\1/p' home.env)"
  token="$(sed -n 's/^DUCKDNS_TOKEN=//p' home.env)"
  ip="$(ip -4 route get 1.1.1.1 | sed -n 's/.* src \([0-9.]*\).*/\1/p')"
  case "$ip" in
    10.*|192.168.*|172.1[6-9].*|172.2[0-9].*|172.3[01].*) ;;
    *) echo "'$ip' is not a home network address" >&2; return 1 ;;
  esac
  # Through stdin, so that the token doesn't show up in the list of running programs.
  answer="$(curl -fsS -m 30 -K - <<< "url = \"https://www.duckdns.org/update?domains=$name&token=$token&ip=$ip\"")"
  [[ "$answer" == OK ]] || { echo "DuckDNS refused the name or token" >&2; return 1; }
  echo "$name.duckdns.org points to $ip"
}

case "${1:-}" in
  --update) update; exit ;;
  ""|-*) echo "Usage: ./home-address.sh NAME   (the name you added on duckdns.org)" >&2; exit 1 ;;
esac
[[ -e .env ]] || { echo "Run ./setup.sh first" >&2; exit 1; }

name="${1#https://}"; name="${name%/}"; name="${name%.duckdns.org}"; name="${name,,}"
[[ "$name" =~ ^[a-z0-9-]+$ ]] || { echo "That is not a DuckDNS name" >&2; exit 1; }
# The token can also be piped in, without a newline at the end.
read -rsp "DuckDNS token (stays invisible): " token || [[ -n "$token" ]]; echo
[[ "$token" =~ ^[A-Za-z0-9-]+$ ]] || { echo "That is not a DuckDNS token" >&2; exit 1; }

old="$(cat home.env 2>/dev/null || true)"
(umask 077; printf 'HOME_DOMAIN=%s.duckdns.org\nDUCKDNS_TOKEN=%s\n' "$name" "$token" > home.env)
if ! update; then
  if [[ -n "$old" ]]; then printf '%s\n' "$old" > home.env; else rm -f home.env; fi
  exit 1
fi

# Makes every docker compose command here include the home address.
grep -q '^COMPOSE_FILE=' .env || echo 'COMPOSE_FILE=docker-compose.yml:docker-compose.home.yml' >> .env
./setup.sh "https://$name.duckdns.org"
# The router can give this machine another address, so repeat it every hour.
jobs="$(crontab -l 2>/dev/null | grep -vF 'home-address.sh' || true)"
printf '%s\n' "$jobs" "7 * * * * $PWD/home-address.sh --update >/dev/null" | sed '/^$/d' | crontab -
docker compose up -d
echo "Ready in a minute or two: https://$name.duckdns.org"
