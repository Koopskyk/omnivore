#!/usr/bin/env bash
# Creates .env with fresh random secrets, or only changes the address if .env exists.
# Usage: ./setup.sh https://omnivore.example.com
set -euo pipefail
cd "$(dirname "$0")"

url="${1:-}"; url="${url%/}"
if [[ ! "$url" =~ ^https?://[A-Za-z0-9.-]+(:[0-9]+)?$ ]]; then
  echo "Usage: ./setup.sh <address you will open Omnivore on>, e.g. https://omnivore.example.com" >&2
  exit 1
fi
secret() { openssl rand -hex 32; }
(umask 077; mkdir -p files/omnivore)
if [[ -e .env ]]; then
  # Only change the address. The database depends on the passwords in .env.
  sed -i -E "s#^(BASE_URL|SERVER_BASE_URL|CLIENT_URL|HIGHLIGHTS_BASE_URL)=.*#\1=$url#; s#^LOCAL_MINIO_URL=.*#LOCAL_MINIO_URL=$url/bucket#" .env
  # Older installs had no file storage yet.
  if grep -q '^AWS_SECRET_ACCESS_KEY=unused$' .env; then
    sed -i "s/^AWS_ACCESS_KEY_ID=.*/AWS_ACCESS_KEY_ID=omnivore/; s/^AWS_SECRET_ACCESS_KEY=.*/AWS_SECRET_ACCESS_KEY=$(secret)/" .env
    echo 'AWS_S3_ENDPOINT_URL=http://files:7070' >> .env
  fi
  echo "Changed the address to $url. Next: docker compose up -d"
  exit 0
fi

db_admin="$(secret)"; db_app="$(secret)"

umask 077
cat > .env <<EOF
# --- Address ---
GATEWAY_PORT=3000
BASE_URL=$url
SERVER_BASE_URL=$url
CLIENT_URL=$url
HIGHLIGHTS_BASE_URL=$url

# --- Accounts: set to false after creating yours, then: docker compose up -d ---
ENABLE_EMAIL_SIGNUP=true
AUTO_VERIFY=true
NO_DEMO_USER=true

# --- Database ---
POSTGRES_USER=postgres
POSTGRES_PASSWORD=$db_admin
PGPASSWORD=$db_admin
POSTGRES_DB=omnivore
POSTGRES_MQ_URL=postgres://postgres:$db_admin@postgres:5432/omnivore
PG_HOST=postgres
PG_PORT=5432
PG_DB=omnivore
PG_USER=app_user
PG_PASSWORD=$db_app
PG_POOL_MAX=20
PG_REPLICATION=false

# --- Secrets ---
JWT_SECRET=$(secret)
SSO_JWT_SECRET=$(secret)
IMAGE_PROXY_SECRET=$(secret)
VERIFICATION_TOKEN=$(secret)
WATCHER_API_KEY=$(secret)

# --- App ---
API_ENV=local
APP_ENV=prod
SLIM_MODE=true
RUN_QUEUE_AS_WORKER=true
RUN_DISCOVER_AS_WORKER=true
RUN_CONTENT_FETCH_AS_WORKER=true
CONTENT_FETCH_QUEUE_ENABLED=true
SKIP_UPLOAD_ORIGINAL=true
GATEWAY_URL=http://api:8080/api
REST_BACKEND_ENDPOINT=http://api:8080/api
CONTENT_FETCH_URL=http://content-fetch:8080/
EXPORT_QUEUE_NAME=omnivore-backend-queue
GCS_USE_LOCAL_HOST=true
GCS_UPLOAD_BUCKET=omnivore
AWS_REGION=us-east-1
# File storage: the address for browsers and phones, and the one inside Docker.
LOCAL_MINIO_URL=$url/bucket
AWS_S3_ENDPOINT_URL=http://files:7070
AWS_ACCESS_KEY_ID=omnivore
AWS_SECRET_ACCESS_KEY=$(secret)
EOF
echo "Created .env for $url. Next: docker compose up -d"
