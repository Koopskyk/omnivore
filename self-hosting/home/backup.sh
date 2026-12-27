#!/usr/bin/env bash
# Dumps the database to backups/ and keeps the newest 14.
set -euo pipefail
cd "$(dirname "$0")"
umask 077
mkdir -p backups
file="backups/omnivore-$(date +%Y%m%d-%H%M%S).dump"
trap 'rm -f "$file.part"' EXIT
docker compose exec -T postgres pg_dump -U postgres -Fc omnivore > "$file.part"
[[ -s "$file.part" ]] || { echo "Backup is empty" >&2; exit 1; }
mv "$file.part" "$file"
ls -1t backups/omnivore-*.dump | tail -n +15 | xargs -r rm --
echo "Saved $file"
