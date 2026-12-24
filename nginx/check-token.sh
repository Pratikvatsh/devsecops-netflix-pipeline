#!/bin/sh
set -eu
case "${TMDB_READ_TOKEN:-}" in
  ''|*[!A-Za-z0-9._-]*) echo "Set a valid TMDB_READ_TOKEN at runtime" >&2; exit 1 ;;
esac
