# PowerShell script to build and run the Docker image
$apiKey = ""
if (Test-Path ".env") {
    Get-Content ".env" | ForEach-Object {
        if ($_ -match "^VITE_APP_TMDB_V3_API_KEY=(.*)$") {
            $apiKey = $matches[1]
        }
    }
}

if ([string]::IsNullOrWhiteSpace($apiKey) -or $apiKey -eq "XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX") {
    Write-Warning "TMDB API key is not configured in .env. Please set VITE_APP_TMDB_V3_API_KEY in .env"
}

Write-Host "Building Docker image: netflix:latest"
docker build --build-arg TMDB_V3_API_KEY="$apiKey" -t netflix:latest .

Write-Host "Stopping any existing container named netflix..."
docker rm -f netflix 2>$null

Write-Host "Running container on port 8081..."
docker run -d --name netflix -p 8081:80 netflix:latest

Write-Host "Netflix app is running at http://localhost:8081"
