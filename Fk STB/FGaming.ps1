<#
.SYNOPSIS
FGaming - Installs Beach Buggy Racing (14-file split APK), Lemuroid, GBA.emu,
PPSSPP Gold, and Moonlight with storage, Bluetooth, audio, and ROM directories configured.
#>
param(
    [Parameter(Mandatory = $false)]
    [string]$StbIp = "",

    [switch]$PermissionsOnly,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
$psDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$forkRoot = Split-Path -Parent $psDir
. (Join-Path $psDir "_common.ps1")

$adb = Resolve-ForkAdbPath -ForkRoot $forkRoot -DryRun:$DryRun
$serial = Connect-ForkStb -AdbExe $adb -StbIp $StbIp -DryRun:$DryRun
$gameDir = Join-Path $forkRoot "apks\gaming"

Write-Host "`n=== Installing Gaming Pack & Granting Permissions ===" -ForegroundColor Cyan

# 1. Beach Buggy Racing (Split APK bundle)
$bbPkg = "com.vectorunit.purple.googleplay"
$bbOk = $true
if (-not $PermissionsOnly) {
    $bbDir = Join-Path $gameDir "BeachBuggyRacing"
    $bbBase = Join-Path $bbDir "base.apk"
    $bbBaseGz = Join-Path $bbDir "base.apk.gz"
    if (-not (Test-Path $bbBase) -and (Test-Path $bbBaseGz)) {
        Write-Host "[*] Extracting BeachBuggyRacing\base.apk.gz..." -ForegroundColor Cyan
        $inStream = [System.IO.File]::OpenRead($bbBaseGz)
        $outStream = [System.IO.File]::Create($bbBase)
        $gzStream = New-Object System.IO.Compression.GZipStream($inStream, [System.IO.Compression.CompressionMode]::Decompress)
        try { $gzStream.CopyTo($outStream) } finally { $gzStream.Dispose(); $outStream.Dispose(); $inStream.Dispose() }
    }
    $bbOk = Install-SplitApkDir -AdbExe $adb -Serial $serial -SplitDir $bbDir -Pkg $bbPkg -Label "Beach Buggy Racing" -DryRun:$DryRun
}
if ($bbOk) {
    Grant-AppCapabilities -AdbExe $adb -Serial $serial -Pkg $bbPkg `
        -RuntimePerms @("android.permission.BLUETOOTH_CONNECT","android.permission.READ_PHONE_STATE") `
        -AppOps @("RUN_IN_BACKGROUND") -Whitelist -DryRun:$DryRun
}

# 2. Single-APK Games & Emulators
$games = @(
    @{
        File = "Lemuroid.apk"; Pkg = "com.swordfish.lemuroid"; Name = "Lemuroid"
        Perms = @("android.permission.READ_EXTERNAL_STORAGE","android.permission.WRITE_EXTERNAL_STORAGE","android.permission.POST_NOTIFICATIONS","android.permission.RECORD_AUDIO")
        Ops   = @("MANAGE_EXTERNAL_STORAGE","RUN_IN_BACKGROUND")
    },
    @{
        File = "GBAemu.apk"; Pkg = "com.explusalpha.GbaEmu"; Name = "GBA.emu"
        Perms = @("android.permission.READ_EXTERNAL_STORAGE","android.permission.WRITE_EXTERNAL_STORAGE")
        Ops   = @("MANAGE_EXTERNAL_STORAGE","RUN_IN_BACKGROUND")
    },
    @{
        File = "PPSSPPGold.apk"; Pkg = "org.ppsspp.ppssppgold"; Name = "PPSSPP Gold"
        Perms = @("android.permission.READ_EXTERNAL_STORAGE","android.permission.WRITE_EXTERNAL_STORAGE")
        Ops   = @("MANAGE_EXTERNAL_STORAGE","RUN_IN_BACKGROUND")
    },
    @{
        File = "Moonlight.apk"; Pkg = "com.limelight"; Name = "Moonlight (PC Game Streaming)"
        Perms = @("android.permission.BLUETOOTH_CONNECT")
        Ops   = @("RUN_IN_BACKGROUND","RUN_ANY_IN_BACKGROUND")
    }
)

foreach ($g in $games) {
    $ok = $true
    if (-not $PermissionsOnly) {
        $ok = Install-SingleApk -AdbExe $adb -Serial $serial -ApkPath (Join-Path $gameDir $g.File) -Pkg $g.Pkg -Label $g.Name -DryRun:$DryRun
    }
    if ($ok) {
        Grant-AppCapabilities -AdbExe $adb -Serial $serial -Pkg $g.Pkg -RuntimePerms $g.Perms -AppOps $g.Ops -Whitelist -DryRun:$DryRun
    }
}

# Ensure standard emulator ROM/save directories exist cleanly on internal storage
Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("shell", "mkdir -p /sdcard/PSP/GAME /sdcard/PSP/ISO /sdcard/ROMs/NES /sdcard/ROMs/GBA 2>/dev/null || true") -AllowFail -DryRun:$DryRun | Out-Null

Write-Host "`n[OK] Gaming Pack installation and permissions complete!" -ForegroundColor Green
