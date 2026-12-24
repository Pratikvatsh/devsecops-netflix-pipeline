#!/usr/bin/env bash
# Use an isolated mock for the catalogue. No TMDB credentials or live calls.
set -euo pipefail
image=${1:?Supply the local image tag}
temp=$(mktemp -d)
name="catalogue-test-$$"
cleanup() {
  docker rm -f "$name" >/dev/null 2>&1 || true
  rm -f "$temp/default.conf.template" "$temp/mock.conf"
  rmdir "$temp"
}
trap cleanup EXIT

if docker run --rm "$image" nginx -t; then
  echo "Expected the image to reject a missing runtime token" >&2
  exit 1
fi

# Validate the shipped TLS configuration as well as the loopback test variant.
docker run --rm -e TMDB_READ_TOKEN=demo.token.only "$image" nginx -t
sed 's|proxy_pass https://api.themoviedb.org;|proxy_pass http://127.0.0.1:8181;|' \
  nginx/default.conf > "$temp/default.conf.template"
cat > "$temp/mock.conf" <<'EOF'
server {
    listen 127.0.0.1:8181;
    location / {
        if ($http_authorization != "Bearer demo.token.only") { return 401; }
        if ($http_cookie != "") { return 400; }
        return 200 "$uri?$args";
    }
}
EOF

docker run -d --name "$name" -p 127.0.0.1::80 \
  -e TMDB_READ_TOKEN=demo.token.only \
  -v "$temp/default.conf.template:/etc/nginx/templates/default.conf.template:ro" \
  -v "$temp/mock.conf:/etc/nginx/conf.d/mock.conf:ro" "$image"
origin="http://$(docker port "$name" 80/tcp)"
curl --retry 6 --retry-connrefused --retry-delay 1 -fsS "$origin/" | grep -q 'id="root"'
curl -fsS "$origin/browse" | grep -q 'id="root"'
for path in configuration genre/tv/list 'discover/movie?with_genres=18&page=2' \
            'movie/popular?page=1' 'tv/42?append_to_response=videos' movie/1/similar; do
  result=$(curl -fsS -H 'Cookie: test=example' -H 'Authorization: ignored' "$origin/tmdb/$path")
  [[ "$result" == "/3/$path" || "$result" == "/3/$path?" ]]
done
[[ $(curl -sS -o /dev/null -w '%{http_code}' "$origin/tmdb/account") == 404 ]]
[[ $(curl -sS -X POST -o /dev/null -w '%{http_code}' "$origin/tmdb/configuration") == 405 ]]
docker exec "$name" sh -ec '
  cd /usr/share/nginx/html
  test -f index.html
  if grep -rqE "demo[.]token[.]only|api_key=|TMDB_READ_TOKEN" .; then exit 1; fi
'
echo "Container routes and runtime token checks passed"
