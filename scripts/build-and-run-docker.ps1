# Builds the image and runs it on http://localhost:8081.
# The TMDB key comes from VITE_APP_TMDB_V3_API_KEY in .env, or from -ApiKey.
param([string]$ApiKey = "")
$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")

if ([string]::IsNullOrWhiteSpace($ApiKey) -and (Test-Path ".env")) {
    foreach ($line in Get-Content ".env") {
        if ($line -match "^VITE_APP_TMDB_V3_API_KEY=(.*)$") { $ApiKey = $matches[1].Trim() }
    }
}

if ([string]::IsNullOrWhiteSpace($ApiKey) -or $ApiKey -match "^[Xx]+$") {
    Write-Warning "No TMDB API key set. Copy .env.example to .env and fill in VITE_APP_TMDB_V3_API_KEY, or pass -ApiKey. The app will build but show no movies."
}

Write-Host "Building image netflix:latest..."
docker build --build-arg "TMDB_V3_API_KEY=$ApiKey" -t netflix:latest .
if ($LASTEXITCODE -ne 0) { throw "docker build failed" }

Write-Host "Replacing any existing container named netflix..."
docker rm -f netflix 2>$null | Out-Null
docker run -d --name netflix -p 8081:80 netflix:latest
if ($LASTEXITCODE -ne 0) { throw "docker run failed" }

Write-Host "Running at http://localhost:8081"
