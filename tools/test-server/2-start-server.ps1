# Run as a NORMAL user. Installs / updates the dedicated server, writes its
# settings from mods.txt, and starts it. Type "quit" in its window to save and stop.
param(
    [string]$Root = 'C:\PZTestServer',
    [string]$Name = 'harmonietest',
    [int]$MemoryGB = 4,
    [int]$MaxPlayers = 8,
    [string]$Branch,          # Steam branch; empty = the one your game uses
    [switch]$SkipUpdate,
    [switch]$PrepareOnly      # write the files, do not start the server
)
$ErrorActionPreference = 'Stop'
$server = Join-Path $Root 'server'
$data = Join-Path $Root 'data'      # own data folder: not mixed with %USERPROFILE%\Zomboid

# --- the branch the game itself is on: server and players need the same version
function Get-GameBranch {
    $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
    if (-not $steam) { return $null }
    $libs = @($steam)
    $vdf = Join-Path $steam 'steamapps/libraryfolders.vdf'
    if (Test-Path $vdf) {
        $libs += [regex]::Matches((Get-Content $vdf -Raw), '"path"\s+"([^"]+)"') |
            ForEach-Object { $_.Groups[1].Value -replace '\\\\', '\' }
    }
    foreach ($lib in $libs) {
        $acf = "$lib/steamapps/appmanifest_108600.acf"
        if (Test-Path -LiteralPath $acf) {
            $m = [regex]::Match((Get-Content -LiteralPath $acf -Raw), '(?i)"BetaKey"\s+"([^"]*)"')
            if ($m.Success -and $m.Groups[1].Value) { return $m.Groups[1].Value }
            return 'public'
        }
    }
    return $null
}

# --- mods.txt
$mods = @(); $items = @()
foreach ($line in Get-Content (Join-Path $PSScriptRoot 'mods.txt')) {
    $line = $line.Trim()
    if (-not $line -or $line.StartsWith('#')) { continue }
    if ($line -notmatch '^(.+?)\s*=\s*(\d+)$') { throw "mods.txt: cannot read '$line'" }
    $mods += $Matches[1]; $items += $Matches[2]
}
foreach ($id in $mods) {
    $info = Join-Path $PSScriptRoot "../../mods/$id/42/mod.info"
    if (-not (Test-Path $info)) { continue }
    $req = Get-Content $info | Where-Object { $_ -match '^require=' } | Select-Object -First 1
    if (-not $req) { continue }
    foreach ($need in $req.Substring(8).Split(',')) {
        $need = $need.Trim().TrimStart('\')
        if ($need -and $mods -notcontains $need) { throw "mods.txt: $id needs $need, which is not in the list" }
    }
}
Write-Host "[1/3] $($mods.Count) mods"

# --- server files
New-Item -ItemType Directory -Force $server, (Join-Path $data 'Server') | Out-Null
if ($SkipUpdate) { Write-Host '[2/3] Update skipped' }
else {
    if (-not $Branch) { $Branch = Get-GameBranch }
    if (-not $Branch) { $Branch = 'public'; Write-Warning 'Game not found in Steam: using the default branch.' }
    Write-Host "[2/3] Installing / updating the server (branch: $Branch)"
    $steamcmd = Join-Path $Root 'steamcmd\steamcmd.exe'
    if (-not (Test-Path $steamcmd)) {
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        $zip = Join-Path $Root 'steamcmd.zip'
        Invoke-WebRequest 'https://steamcdn-a.akamaihd.net/client/installer/steamcmd.zip' -OutFile $zip -UseBasicParsing
        Expand-Archive $zip (Split-Path $steamcmd) -Force
        Remove-Item $zip
    }
    # SteamCMD's first run updates itself and can end with an error: try again
    for ($try = 1; $try -le 3; $try++) {
        & $steamcmd +force_install_dir $server +login anonymous +app_update 380870 -beta $Branch validate +quit
        if ($LASTEXITCODE -eq 0) { break }
    }
    if ($LASTEXITCODE -ne 0) { throw "SteamCMD failed (code $LASTEXITCODE)" }
}

# --- settings: only these keys are touched, the server fills in the rest
$ini = Join-Path $data "Server/$Name.ini"
$lines = @(); if (Test-Path $ini) { $lines = @(Get-Content $ini -Encoding UTF8) }
$old = $lines | Where-Object { $_ -match '^Password=.+' } | Select-Object -First 1
if ($old) { $password = $old.Substring(9) }
else { $password = -join ((1..10) | ForEach-Object { Get-Random -InputObject 'abcdefghjkmnpqrstuvwxyz23456789'.ToCharArray() }) }
$set = [ordered]@{
    Public = 'false'; Open = 'true'; Password = $password; MaxPlayers = $MaxPlayers
    DefaultPort = 16261; UDPPort = 16262; UPnP = 'false'; PauseEmpty = 'true'
    Mods = ($mods | ForEach-Object { "\$_" }) -join ';'     # Build 42 wants the "\"
    WorkshopItems = ($items | Select-Object -Unique) -join ';'
}
foreach ($key in $set.Keys) {
    $lines = @($lines | Where-Object { -not $_.StartsWith("$key=") }) + "$key=$($set[$key])"
}
[IO.File]::WriteAllLines($ini, [string[]]$lines)      # UTF-8 without BOM

# --- our own copy of the game's start file: less memory, own data folder
$src = Join-Path $server 'StartServer64.bat'
if (-not (Test-Path $src)) { throw "$src is missing. Run again without -SkipUpdate." }
$text = Get-Content $src -Raw
if ($text -notmatch 'zombie\.network\.GameServer' -or $text -notmatch '-Xmx\d+[mMgG]') {
    throw 'StartServer64.bat has changed its layout; this script needs an update.'
}
$text = $text -replace '-Xms\d+[mMgG]', '-Xms2g' -replace '-Xmx\d+[mMgG]', "-Xmx${MemoryGB}g"
$text = [regex]::Replace($text, 'zombie\.network\.GameServer[^\r\n]*',
    { "zombie.network.GameServer -statistic 0 -cachedir=`"$data`" -servername $Name" })
$bat = Join-Path $server 'StartServer_test.bat'
[IO.File]::WriteAllText($bat, $text)

# --- what to send to the testers
$ip = '(run 1-setup-zerotier.bat first)'
$ipFile = Join-Path $Root 'zerotier-ip.txt'
if (Test-Path $ipFile) { $ip = (Get-Content $ipFile -Raw).Trim() }
Write-Host '[3/3] Ready. Send this to the testers:' -ForegroundColor Green
Write-Host "  IP: $ip   Port: 16261   Server password: $password"
if ($PrepareOnly) { exit 0 }
Write-Host 'First start: it asks for a new ADMIN password (keep it to yourself) and downloads the mods.'
Write-Host 'Wait for "SERVER STARTED". Type quit to save and stop.'
& cmd.exe /c "`"$bat`""
