#!/usr/bin/env bash
# Backs up, gets the newest version of this repository, downloads the newest images and restarts.
set -euo pipefail
cd "$(dirname "$0")"
./backup.sh
git pull --ff-only
docker compose pull
docker compose up -d
docker image prune -f > /dev/null
docker compose ps
