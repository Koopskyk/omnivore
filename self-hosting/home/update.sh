#!/usr/bin/env bash
# Backs up, gets the newest version of this repository, rebuilds and restarts.
set -euo pipefail
cd "$(dirname "$0")"
./backup.sh
git pull --ff-only
docker compose pull --ignore-buildable
docker compose build --pull
docker compose up -d
docker image prune -f > /dev/null
docker builder prune -af --filter until=168h > /dev/null
docker compose ps
