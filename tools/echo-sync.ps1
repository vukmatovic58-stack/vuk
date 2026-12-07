# Echo Sculptor - live sync helper (Windows)
#
# Pulls this repo every few seconds so Roblox Studio's Script Sync (pointed at
# the sync\ folder) picks up every change with no copy-paste.
#
#   1. clone this repo once:   git clone <repo-url> C:\EchoSculptor
#   2. in Studio: File > Beta Features > Script Sync > Save, restart Studio
#   3. right-click ServerScriptService     > Sync to... > C:\EchoSculptor\sync
#      right-click StarterPlayerScripts    > Sync to... > C:\EchoSculptor\sync
#   4. double-click tools\echo-sync.cmd (or run this file) and leave it open
#
# Ctrl+C stops it. Nothing here touches your place; Studio does the writing.

$ErrorActionPreference = "SilentlyContinue"
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root

if (-not (Test-Path (Join-Path $root ".git"))) {
    Write-Host "This is not a git clone. Clone the repo first:" -ForegroundColor Red
    Write-Host "  git clone <repo-url> C:\EchoSculptor"
    exit 1
}

Write-Host ""
Write-Host "  ECHO SCULPTOR - live sync" -ForegroundColor Cyan
Write-Host "  repo:   $root"
Write-Host "  folder: $root\sync  (point Script Sync at this)"
Write-Host "  watching for new commits every 4s. Ctrl+C to stop." -ForegroundColor DarkGray
Write-Host ""

$last = (git rev-parse HEAD 2>$null)
if (-not $last) { $last = "none" }
Write-Host ("  on " + $last.Substring(0, [Math]::Min(7, $last.Length))) -ForegroundColor DarkGray

while ($true) {
    git pull --rebase --autostash --quiet 2>$null | Out-Null
    $now = (git rev-parse HEAD 2>$null)
    if ($now -and $now -ne $last) {
        $short = $now.Substring(0, 7)
        $subject = (git log -1 --pretty=%s 2>$null)
        Write-Host ("[" + (Get-Date -Format "HH:mm:ss") + "] synced " + $short + "  " + $subject) -ForegroundColor Green
        $last = $now
    }
    Start-Sleep -Seconds 4
}
