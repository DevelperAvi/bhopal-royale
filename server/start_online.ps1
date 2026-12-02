# Bhopal Royale — bring the online server up on this PC.
#   Double-click server\start_online.bat (or run this script).
#
# 1. Starts Docker Desktop (if needed) and the Nakama + Postgres containers.
# 2. Starts a free Cloudflare quick tunnel to Nakama (new address each time).
# 3. Publishes that address to the GitHub branch "server-url" (server.json),
#    where every copy of the game looks it up at launch.
# Keep the PC on while friends play. Run again after a reboot.

$ErrorActionPreference = "Stop"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$repo = Split-Path -Parent $here
$cloudflared = Join-Path $here "bin\cloudflared.exe"
$tunnelLog = Join-Path $here "bin\cloudflared.log"

function Say($msg) { Write-Host "[online] $msg" }

function Test-Url($url) {
    try {
        $r = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 8
        return $r.StatusCode -eq 200
    } catch { return $false }
}

# ---- 1. Docker + Nakama ----
$dockerUp = $false
try { docker info *> $null; $dockerUp = ($LASTEXITCODE -eq 0) } catch {}
if (-not $dockerUp) {
    Say "Starting Docker Desktop..."
    Start-Process "C:\Program Files\Docker\Docker\Docker Desktop.exe"
    for ($i = 0; $i -lt 60 -and -not $dockerUp; $i++) {
        Start-Sleep -Seconds 3
        try { docker info *> $null; $dockerUp = ($LASTEXITCODE -eq 0) } catch {}
    }
    if (-not $dockerUp) { throw "Docker did not start. Open Docker Desktop and run this again." }
}
Say "Starting Nakama..."
docker compose -f (Join-Path $here "docker-compose.yml") up -d
$ok = $false
for ($i = 0; $i -lt 40 -and -not $ok; $i++) {
    $ok = Test-Url "http://127.0.0.1:7350/healthcheck"
    if (-not $ok) { Start-Sleep -Seconds 3 }
}
if (-not $ok) { throw "Nakama did not become healthy (docker logs bhopal_nakama)." }
Say "Nakama is up."

# ---- 2. Cloudflare quick tunnel ----
if (-not (Test-Path $cloudflared)) {
    Say "Downloading cloudflared..."
    New-Item -ItemType Directory -Force (Split-Path $cloudflared) | Out-Null
    Invoke-WebRequest -UseBasicParsing -OutFile $cloudflared `
        -Uri "https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-windows-amd64.exe"
}
function Get-TunnelHost {
    if (-not (Test-Path $tunnelLog)) { return "" }
    $m = Select-String -Path $tunnelLog -Pattern "https://([a-z0-9-]+\.trycloudflare\.com)" | Select-Object -First 1
    if ($m) { return $m.Matches[0].Groups[1].Value }
    return ""
}

# Reuse a tunnel that is already running and working (new ones are rate-limited).
$tunnelHost = ""
if (Get-Process cloudflared -ErrorAction SilentlyContinue) {
    $old = Get-TunnelHost
    if ($old -ne "" -and (Test-Url "https://$old/healthcheck")) {
        $tunnelHost = $old
        Say "Tunnel already running: $tunnelHost"
    }
}

for ($attempt = 1; $attempt -le 5 -and $tunnelHost -eq ""; $attempt++) {
    Get-Process cloudflared -ErrorAction SilentlyContinue | Stop-Process -Force
    Start-Sleep -Seconds 1
    if (Test-Path $tunnelLog) { Remove-Item $tunnelLog -Force }
    Say "Starting Cloudflare tunnel (try $attempt)..."
    Start-Process -FilePath $cloudflared -WindowStyle Hidden `
        -ArgumentList @("tunnel", "--url", "http://127.0.0.1:7350", "--no-autoupdate") `
        -RedirectStandardError $tunnelLog
    $newHost = ""
    $limited = $false
    for ($i = 0; $i -lt 60 -and $newHost -eq "" -and -not $limited; $i++) {
        Start-Sleep -Seconds 1
        $newHost = Get-TunnelHost
        if (Test-Path $tunnelLog) { $limited = Select-String -Path $tunnelLog -Pattern "status 429" -Quiet }
    }
    if ($newHost -eq "") {
        if ($limited) { Say "Cloudflare says 'too many tunnels' - waiting 2 minutes..." } else { Say "No address yet - retrying..." }
        Start-Sleep -Seconds 120
        continue
    }
    Say "Tunnel: $newHost (waiting for it to come online...)"
    # Don't query the name before the tunnel registers: Windows would cache the
    # "not found" answer for minutes. Flush that cache between tries anyway.
    for ($i = 0; $i -lt 60; $i++) {
        if (Select-String -Path $tunnelLog -Pattern "Registered tunnel connection" -Quiet) { break }
        Start-Sleep -Seconds 1
    }
    Start-Sleep -Seconds 5
    $ok = $false
    for ($i = 0; $i -lt 36 -and -not $ok; $i++) {
        try { Clear-DnsClientCache } catch {}
        $ok = Test-Url "https://$newHost/healthcheck"
        if (-not $ok) { Start-Sleep -Seconds 5 }
    }
    if ($ok) { $tunnelHost = $newHost }
}
if ($tunnelHost -eq "") { throw "Could not get a working tunnel (see $tunnelLog). Try again in a few minutes." }
Say "Tunnel reaches Nakama."

# ---- 3. Publish the address for the game ----
# A one-file commit on its own branch, built without touching your checkout.
$tmp = Join-Path $env:TEMP "bhopal_server.json"
$json = '{"host":"' + $tunnelHost + '","updated":"' + (Get-Date).ToUniversalTime().ToString("o") + '"}'
[IO.File]::WriteAllText($tmp, $json)
$blob = (git -C $repo hash-object -w $tmp).Trim()
$idx = Join-Path $env:TEMP "bhopal_server.index"
if (Test-Path $idx) { Remove-Item $idx -Force }
$env:GIT_INDEX_FILE = $idx   # scratch index: your real staging area is untouched
git -C $repo update-index --add --cacheinfo "100644,$blob,server.json"
$tree = (git -C $repo write-tree).Trim()
Remove-Item Env:\GIT_INDEX_FILE
Remove-Item $idx -Force
$commit = (git -C $repo commit-tree $tree -m "Server address $tunnelHost").Trim()
git -C $repo push -f origin "${commit}:refs/heads/server-url"
if ($LASTEXITCODE -ne 0) { throw "Could not publish the address to GitHub (git push failed)." }
Say "Published. Games will find the server at $tunnelHost"
Say "Done - leave this PC on while friends play."
