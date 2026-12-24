#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

if ! grep -Eq '^TMDB_READ_TOKEN=[A-Za-z0-9._-]+[[:space:]]*$' .env; then
  echo "Set TMDB_READ_TOKEN in .env first." >&2
  exit 1
fi

docker build -t netflix:latest .
docker rm -f netflix 2>/dev/null || true
docker run -d --name netflix --env-file .env -p 8081:80 netflix:latest
echo "Running at http://localhost:8081"
