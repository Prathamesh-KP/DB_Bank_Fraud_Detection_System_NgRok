# Start DB Bank locally and expose it through a free Cloudflare Quick Tunnel.
# Keep this PowerShell window open while demonstrating the website or mobile app.

$project_root = Split-Path -Parent $MyInvocation.MyCommand.Path
$tool_folder = Join-Path $env:LOCALAPPDATA 'DBBankTools'
$cloudflared = Join-Path $tool_folder 'cloudflared.exe'
# Each run gets its own log, so a previous tunnel cannot lock this file.
$run_time = Get-Date -Format 'yyyyMMdd_HHmmss'
$log_file = Join-Path $tool_folder "cloudflared_$run_time.log"

New-Item -ItemType Directory -Force -Path $tool_folder | Out-Null

# Prefer the official Windows package when Cloudflare Tunnel is already installed.
$installed_cloudflared = Get-Command cloudflared -ErrorAction SilentlyContinue
if ($installed_cloudflared) {
    $cloudflared = $installed_cloudflared.Source
}

# The Windows installer places the executable here even before PATH refreshes.
$package_cloudflared = 'C:\Program Files (x86)\cloudflared\cloudflared.exe'
if (Test-Path $package_cloudflared) {
    $cloudflared = $package_cloudflared
}

# Download the official Cloudflare tunnel program once, if it is not installed.
if (-not (Test-Path $cloudflared)) {
    Write-Host 'Downloading Cloudflare Tunnel...'
    $download_file = "$cloudflared.download"
    Remove-Item -LiteralPath $download_file -Force -ErrorAction SilentlyContinue
    curl.exe -L --fail --retry 3 'https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-windows-amd64.exe' -o $download_file
    Move-Item -LiteralPath $download_file -Destination $cloudflared -Force
}

# Start Flask only when it is not already listening on port 5000.
if (-not (Get-NetTCPConnection -LocalPort 5000 -State Listen -ErrorAction SilentlyContinue)) {
    Write-Host 'Starting the DB Bank Flask server...'
    Start-Process python -ArgumentList 'app.py' -WorkingDirectory $project_root -WindowStyle Hidden
    Start-Sleep -Seconds 3
}

# A Quick Tunnel does not need a Cloudflare account, but its public URL changes
# whenever this script is stopped and started again.
Write-Host 'Creating a public HTTPS address. Keep this window open.'
& $cloudflared tunnel --url http://127.0.0.1:5000 2>&1 | Tee-Object -FilePath $log_file
