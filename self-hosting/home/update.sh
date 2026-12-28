#!/usr/bin/env bash
# Backs up, gets the newest version of this repository, downloads the newest images and restarts.
set -euo pipefail
cd "$(dirname "$0")"
./backup.sh
git pull --ff-only
# Adds settings that newer versions need, and keeps the address.
./setup.sh "$(sed -n 's/^BASE_URL=//p' .env)" > /dev/null
docker compose pull
docker compose up -d
# Docker doesn't notice changes in Caddyfile by itself.
docker compose up -d --no-deps --force-recreate gateway
docker image prune -f > /dev/null
docker compose ps
