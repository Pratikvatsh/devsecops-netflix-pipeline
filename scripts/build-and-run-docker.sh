#!/usr/bin/env bash
set -e

# Load TMDB_V3_API_KEY from .env if present
if [ -f .env ]; then
  export $(grep -v '^#' .env | xargs)
fi

API_KEY="${VITE_APP_TMDB_V3_API_KEY:-}"

if [ -z "$API_KEY" ] || [ "$API_KEY" = "XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX" ]; then
  echo "WARNING: TMDB API key is not configured in .env."
  echo "Please set VITE_APP_TMDB_V3_API_KEY in .env or pass it as an argument."
fi

echo "Building Netflix Clone Docker image..."
docker build --build-arg TMDB_V3_API_KEY="$API_KEY" -t netflix:latest .

echo "Stopping any existing container named netflix..."
docker rm -f netflix 2>/dev/null || true

echo "Running Netflix Clone container on port 8081..."
docker run -d --name netflix -p 8081:80 netflix:latest

echo "Netflix app is running at http://localhost:8081"
