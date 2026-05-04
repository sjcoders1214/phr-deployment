#!/usr/bin/env bash
# Build and push PHR images to Docker Hub (sjcoders/*).
# Prerequisites: docker login (once), write access to sjcoders/phr-* repos.
#
# Usage:
#   ./docker-push.sh           # tag: latest
#   ./docker-push.sh v1.0.0    # tag: v1.0.0
#
# Optional: ENV_FILE=/path/.env.docker ./docker-push.sh v1.0.0

set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

TAG="${1:-latest}"
export PHR_IMAGE_TAG="$TAG"
ENV_FILE="${ENV_FILE:-.env.docker}"

if [[ ! -f "$ENV_FILE" ]]; then
  echo "Note: $ENV_FILE not found; using PHR_IMAGE_TAG=$TAG from environment only for compose."
fi

echo "Building sjcoders/phr-backend-python:$TAG and sjcoders/phr-frontend-react:$TAG ..."
if [[ -f "$ENV_FILE" ]]; then
  docker compose --env-file "$ENV_FILE" build backend frontend
  docker compose --env-file "$ENV_FILE" push backend frontend
else
  docker compose build backend frontend
  docker compose push backend frontend
fi

echo ""
echo "Done. Pull on any host with:"
echo "  export PHR_IMAGE_TAG=$TAG   # or set in .env.docker"
echo "  docker compose --env-file .env.docker pull backend frontend"
echo "  SKIP_BUILD=1 ./deploy.sh"
