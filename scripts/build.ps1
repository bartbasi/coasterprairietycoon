# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
#
# Builds the game into build\ (git ignores it).
#   scripts\build.ps1 android    build\coasterprairietycoon-debug.apk
#   scripts\build.ps1 windows    build\windows\CoasterPrairieTycoon.exe (one exe, pck embedded)
#   scripts\build.ps1 all        both (the default)
# Options: -Release (Windows only, release template), -RequireClean (fail on uncommitted changes).
#
# Run from any folder:
#   powershell -ExecutionPolicy Bypass -File scripts\build.ps1 all
#
# Godot 4.7.2 must be on PATH as "godot", or set the GODOT environment variable to the full
# path of its exe. The Android SDK, the JDK and the debug keystore come from Godot's Editor
# Settings, never from this repo. Any failure exits 1.

param(
    [ValidateSet('android', 'windows', 'all')][string]$Target = 'all',
    [switch]$Release,
    [switch]$RequireClean
)

$ErrorActionPreference = 'Stop'

$Root = Split-Path -Parent $PSScriptRoot
$Godot = if ($env:GODOT) { $env:GODOT } else { 'godot' }
$ClassCache = Join-Path $Root '.godot\global_script_class_cache.cfg'
$WantVersion = '4.7.2.stable'
$Attempts = 3

function Stop-Build([string]$Message) {
    Write-Host "BUILD FAILED: $Message"
    exit 1
}

# Runs Godot in this console, waits up to $Seconds, and returns its exit code. A run that
# goes over the time is ended by its own process id, and returns -1.
function Invoke-Godot([int]$Seconds, [string[]]$GodotArgs) {
    $Quoted = $GodotArgs | ForEach-Object { '"' + $_ + '"' }
    $Proc = Start-Process -FilePath $Godot -ArgumentList $Quoted -NoNewWindow -PassThru
    $null = $Proc.Handle   # keeps the handle open so ExitCode is readable
    if (-not $Proc.WaitForExit($Seconds * 1000)) {
        Stop-Process -Id $Proc.Id -Force
        return -1
    }
    $Proc.WaitForExit()
    return $Proc.ExitCode
}

if (-not (Get-Command $Godot -ErrorAction SilentlyContinue)) {
    Stop-Build "Godot was not found as '$Godot'. Install Godot $WantVersion or set GODOT to the full path of its exe."
}
$Version = (& $Godot --version | Out-String).Trim()
if (-not $Version.StartsWith($WantVersion)) {
    Stop-Build "This project needs Godot $WantVersion, but '$Godot' is version '$Version'."
}
Write-Host "Godot $Version"

if (Test-Path (Join-Path $Root '.git')) {
    $Changes = @(& git -C $Root status --porcelain 2>$null)
    $Commit = (& git -C $Root rev-parse --short HEAD 2>$null | Out-String).Trim()
    Write-Host "Commit: $Commit, $($Changes.Count) uncommitted change(s)."
    if ($Changes.Count -gt 0) {
        if ($RequireClean) { Stop-Build 'the working tree is not clean (-RequireClean).' }
        Write-Host 'WARNING: this build includes uncommitted changes. Do not publish it.'
    }
}

Write-Host 'Importing the project...'
$Imported = $false
for ($n = 1; $n -le $Attempts; $n++) {
    if (Test-Path $ClassCache) { Remove-Item -Force $ClassCache }
    $Code = Invoke-Godot 300 @('--headless', '--path', $Root, '--import')
    if ($Code -eq 0 -and (Test-Path $ClassCache) -and (Get-Item $ClassCache).Length -gt 0) {
        $Imported = $true
        break
    }
    Write-Host "Import attempt $n of $Attempts did not finish (exit code $Code)."
}
if (-not $Imported) {
    Stop-Build "the import did not finish after $Attempts attempts. Read the Godot output above."
}

# A private temp folder keeps two Godot exports that start in the same second from
# overwriting each other's temporary files.
$BuildDir = Join-Path $Root 'build'
New-Item -ItemType Directory -Force -Path $BuildDir | Out-Null
$ExportTmp = Join-Path $BuildDir ('tmp.' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Force -Path $ExportTmp | Out-Null
$OldTemp = $env:TEMP
$OldTmp = $env:TMP

function Export-One([string]$Preset, [string]$Out, [string]$Mode, [long]$MinBytes) {
    $Started = (Get-Date).ToUniversalTime().AddSeconds(-2)
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Out) | Out-Null
    Write-Host "Exporting $Preset ($Mode)..."
    for ($n = 1; $n -le $Attempts; $n++) {
        Remove-Item -Force -ErrorAction SilentlyContinue $Out, "$Out.idsig"
        $Code = Invoke-Godot 900 @('--headless', '--path', $Root, $Mode, $Preset, $Out)
        if ($Code -eq 0 -and (Test-Path $Out)) {
            $Item = Get-Item $Out
            if ($Item.LastWriteTimeUtc -ge $Started -and $Item.Length -gt $MinBytes) {
                Write-Host ("Built $Out ({0} MB)" -f [math]::Round($Item.Length / 1MB, 1))
                return
            }
        }
        Write-Host "Export attempt $n of $Attempts failed (exit code $Code)."
        Remove-Item -Force -ErrorAction SilentlyContinue $Out
    }
    Stop-Build "the $Preset export did not produce a good file after $Attempts attempts. Read the Godot output above."
}

try {
    $env:TEMP = $ExportTmp
    $env:TMP = $ExportTmp
    $WinMode = if ($Release) { '--export-release' } else { '--export-debug' }
    if ($Target -eq 'android' -or $Target -eq 'all') {
        Export-One 'Android' (Join-Path $BuildDir 'coasterprairietycoon-debug.apk') '--export-debug' 1MB
    }
    if ($Target -eq 'windows' -or $Target -eq 'all') {
        Export-One 'Windows Desktop' (Join-Path $BuildDir 'windows\CoasterPrairieTycoon.exe') $WinMode 20MB
    }
} finally {
    $env:TEMP = $OldTemp
    $env:TMP = $OldTmp
    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $ExportTmp
}
Write-Host 'Check the APK with: scripts/check_apk.sh (in Git Bash)'
Write-Host 'Install it with: powershell -ExecutionPolicy Bypass -File scripts\install.ps1'
exit 0
