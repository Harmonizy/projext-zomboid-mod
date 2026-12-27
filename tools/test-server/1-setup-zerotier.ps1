# Run as administrator (1-setup-zerotier.bat does that). Safe to run again.
# Installs ZeroTier, joins the network, opens the game ports to local subnets.
param([string]$NetworkId, [string]$Root = 'C:\PZTestServer')
$ErrorActionPreference = 'Stop'

while ($NetworkId -notmatch '^[0-9a-fA-F]{16}$') {
    $NetworkId = (Read-Host 'ZeroTier Network ID (16 characters)').Trim()
}
$NetworkId = $NetworkId.ToLower()

$cli = Join-Path $env:ProgramData 'ZeroTier\One\zerotier-one_x64.exe'
if (-not (Test-Path $cli)) {
    Write-Host '[1/4] Installing ZeroTier...'
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        winget install --id ZeroTier.ZeroTierOne -e --accept-package-agreements --accept-source-agreements
    }
    if (-not (Test-Path $cli)) {
        throw 'ZeroTier is not installed. Get it from https://www.zerotier.com/download/ and run this again.'
    }
} else { Write-Host '[1/4] ZeroTier is installed.' }

Write-Host "[2/4] Joining $NetworkId"
Start-Service ZeroTierOneService
$joined = $false
for ($i = 0; $i -lt 10 -and -not $joined; $i++) {
    & $cli -q join $NetworkId
    $joined = $LASTEXITCODE -eq 0
    if (-not $joined) { Start-Sleep -Seconds 2 }
}
if (-not $joined) { throw 'Could not join. Is the ZeroTier service running?' }

Write-Host '[3/4] Opening UDP 16261-16262 to local subnets (ZeroTier and LAN) only'
$rule = 'PZ Test Server (ZeroTier)'
Get-NetFirewallRule -DisplayName $rule -ErrorAction SilentlyContinue | Remove-NetFirewallRule
New-NetFirewallRule -DisplayName $rule -Direction Inbound -Action Allow -Protocol UDP `
    -LocalPort 16261-16262 -RemoteAddress LocalSubnet -Profile Any | Out-Null

Write-Host '[4/4] Waiting for an address (up to 5 minutes)...'
$last = ''
for ($i = 0; $i -lt 100; $i++) {
    $nets = (& $cli -q -j listnetworks | Out-String) | ConvertFrom-Json
    $net = $nets | Where-Object { $_.id -eq $NetworkId -or $_.nwid -eq $NetworkId } | Select-Object -First 1
    $ip = $net.assignedAddresses | Where-Object { $_ -match '^\d+\.\d+\.\d+\.\d+/' } | Select-Object -First 1
    if ($net.status -eq 'OK' -and $ip) {
        $ip = $ip.Split('/')[0]
        New-Item -ItemType Directory -Force $Root | Out-Null
        Set-Content -Path (Join-Path $Root 'zerotier-ip.txt') -Value $ip -Encoding ASCII
        Write-Host ''
        Write-Host "READY. This PC on ZeroTier: $ip" -ForegroundColor Green
        Write-Host 'Now run 2-start-server.bat'
        exit 0
    }
    if ($net.status -ne $last) {
        $last = $net.status
        Write-Host "  status: $last"
        if ($last -eq 'ACCESS_DENIED') {
            $me = ((& $cli -q info) -split ' ')[2]
            Write-Host "  Authorize member $me at https://my.zerotier.com/network/$NetworkId" -ForegroundColor Yellow
        }
    }
    Start-Sleep -Seconds 3
}
throw "No address yet (status: $last). Authorize this PC in ZeroTier Central, then run this again."
