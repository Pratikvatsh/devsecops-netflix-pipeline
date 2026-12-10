#!/usr/bin/env bash
# Builds the image and runs it on http://localhost:8081.
# The TMDB key comes from VITE_APP_TMDB_V3_API_KEY in .env, or from the first argument.
set -euo pipefail
cd "$(dirname "$0")/.."

API_KEY="${1:-}"
if [ -z "$API_KEY" ] && [ -f .env ]; then
  # read only the key line and drop Windows line endings
  API_KEY="$(grep -E '^VITE_APP_TMDB_V3_API_KEY=' .env | head -n1 | cut -d= -f2- | tr -d '\r')"
fi

if [ -z "$API_KEY" ] || [[ "$API_KEY" =~ ^[Xx]+$ ]]; then
  echo "WARNING: no TMDB API key set. Copy .env.example to .env and fill in VITE_APP_TMDB_V3_API_KEY,"
  echo "or run: $0 <your-tmdb-key>. The app will build but show no movies."
fi

echo "Building image netflix:latest..."
docker build --build-arg TMDB_V3_API_KEY="$API_KEY" -t netflix:latest .

echo "Replacing any existing container named netflix..."
docker rm -f netflix 2>/dev/null || true
docker run -d --name netflix -p 8081:80 netflix:latest

echo "Running at http://localhost:8081"
