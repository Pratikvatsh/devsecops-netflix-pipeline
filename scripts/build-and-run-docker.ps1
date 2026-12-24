$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")

if (-not (Select-String -LiteralPath ".env" -Pattern '^TMDB_READ_TOKEN=[A-Za-z0-9._-]+$' -Quiet)) {
    throw "Set TMDB_READ_TOKEN in .env first."
}

docker build -t netflix:latest .
if ($LASTEXITCODE -ne 0) { throw "docker build failed" }

docker rm -f netflix 2>$null | Out-Null
docker run -d --name netflix --env-file .env -p 8081:80 netflix:latest
if ($LASTEXITCODE -ne 0) { throw "docker run failed" }
Write-Host "Running at http://localhost:8081"
