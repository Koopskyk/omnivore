#!/usr/bin/env bash
# Replaces everything in Omnivore with a backup. Usage: ./restore.sh backups/FILE.dump
set -euo pipefail
cd "$(dirname "$0")"
file="${1:-}"
[[ -s "$file" ]] || { echo "Usage: ./restore.sh backups/FILE.dump" >&2; ls -1t backups/*.dump 2>/dev/null >&2 || true; exit 1; }
[[ -e .env ]] || { echo "No .env here. Put back the .env that belongs to this backup first." >&2; exit 1; }

read -r -p "This replaces all current articles with $file. Type yes to continue: " answer
[[ "$answer" == yes ]] || { echo "Nothing changed."; exit 1; }

docker compose up -d --wait postgres
docker compose exec -T postgres pg_restore --list < "$file" > /dev/null \
  || { echo "$file is not a readable backup. Nothing changed." >&2; exit 1; }
docker compose stop gateway web api
# Creates the database and its users first, so this also works on a new machine.
docker compose up migrate
docker compose exec -T postgres psql -q -U postgres -d postgres \
  -c 'DROP DATABASE omnivore WITH (FORCE)' -c 'CREATE DATABASE omnivore'
docker compose exec -T postgres pg_restore -U postgres -d omnivore --exit-on-error < "$file"
docker compose up -d
echo "Restored $file"
