#!/usr/bin/env bash
# Build + push PHR images to Docker Hub (sjcoders/*).
#
# This is a wrapper for the repo-root script `../push-images.sh` so pushing does
# not depend on docker-compose/deployment configuration.
#
# Usage:
#   ./docker-push.sh           # pushes :latest
#   ./docker-push.sh v1.0.0    # pushes :v1.0.0
#
# Prerequisites:
#   - docker login
#   - push permissions for sjcoders/*

set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT"

TAG="${1:-latest}"

if [[ ! -x ../push-images.sh ]]; then
  echo "Missing ../push-images.sh. Run from the full repo checkout (not deployment-only clone)."
  exit 1
fi

../push-images.sh "$TAG"
