#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

ENV_FILE="${ENV_FILE:-.env.docker}"
if [[ ! -f "$ENV_FILE" ]]; then
  echo "Missing $ENV_FILE — copy .env.docker.example to $ENV_FILE and edit credentials (DB*, BAHMNI*, etc.)."
  exit 1
fi

# SKIP_BUILD=1: pull pre-built Hub images (sjcoders/*) instead of building locally
if [[ "${SKIP_BUILD:-0}" == "1" ]] || [[ "${SKIP_BUILD:-0}" == "true" ]]; then
  docker compose --env-file "$ENV_FILE" pull backend frontend
  docker compose --env-file "$ENV_FILE" up -d "$@"
else
  docker compose --env-file "$ENV_FILE" up --build -d "$@"
fi

echo ""
echo "Stack is up."
echo "  Web UI:   http://localhost:<FRONTEND_PUBLISH_PORT from $ENV_FILE, default 8080>  (host → container :80)"
echo "  API:      same UI origin /api/...  or  http://localhost:<BACKEND_PUBLISH_PORT, default 8000>/api/..."
echo "  Postgres: localhost:<POSTGRES_PUBLISH_PORT from $ENV_FILE, default 55432>"
