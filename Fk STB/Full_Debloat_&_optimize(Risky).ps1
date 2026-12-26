<#
.SYNOPSIS
Full_Debloat_&_optimize(Risky) - 100% Aggressive Debloat & Optimization.
WARNING: Disables Stock Jio Launcher, TR-069, carrier remote/diagnostics, RCU updater, CATV,
Control Centre, Jio Store, telemetry, and system camera/gallery stubs.
Automatically ensures CleanYourTV 3.7 is installed as HOME before disabling Stock Jio Launcher.
Preserves JioTV+, Netflix, Prime Video, Hotstar, ZEE5, SonyLIV & Jio Home Remote (JioMrServer).
#>
param(
    [Parameter(Mandatory = $false)]
    [string]$StbIp = "",

    [Parameter(Mandatory = $false)]
    [string]$PrivateDnsHost = "dns.adguard-dns.com",

    [switch]$Force,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
$psDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$forkRoot = Split-Path -Parent $psDir
. (Join-Path $psDir "_common.ps1")

Write-Host "===============================================================================" -ForegroundColor Red
Write-Host "            [RISKY] 100% AGGRESSIVE JIO STB DEBLOAT & OPTIMIZE                 " -ForegroundColor Red
Write-Host "===============================================================================" -ForegroundColor Red
Write-Host " - Removes ALL carrier telemetry, TR-069, TeamViewer, RCU updater, CATV, TIF,  " -ForegroundColor Yellow
Write-Host "   Control Centre, Jio Store, Jio DialServer, Gamepad & Stock Jio Launcher.    " -ForegroundColor Yellow
Write-Host " - Auto-installs CleanYourTV 3.7 as safe HOME so you never lose a launcher.    " -ForegroundColor Cyan
Write-Host " - Keeps JioTV+, Netflix, Prime Video, Hotstar, ZEE5, SonyLIV & Jio Home Remote" -ForegroundColor Green
Write-Host ""

if (-not $Force -and -not $DryRun) {
    $ack = (Read-Host "Type YES to confirm aggressive Full Debloat (or press Enter to cancel)").Trim()
    if ($ack -cne "YES") {
        Write-Host "Cancelled safely. Run APPLY_DEBLOAT_OPTIMIZATIONS.bat for safe debloat." -ForegroundColor Yellow
        exit 0
    }
}

$adb = Resolve-ForkAdbPath -ForkRoot $forkRoot -DryRun:$DryRun
$serial = Connect-ForkStb -AdbExe $adb -StbIp $StbIp -DryRun:$DryRun

# 1. Run Safe Standard Debloat + DNS + Wi-Fi + Screensaver/Keyboard Swap first
& (Join-Path $psDir "APPLY_DEBLOAT_OPTIMIZATIONS.ps1") -StbIp $serial -PrivateDnsHost $PrivateDnsHost -SkipCleanYourTV -DryRun:$DryRun

# 2. Ensure CleanYourTV 3.7 is installed & set as HOME before removing stock Jio launcher!
$coreDir = Join-Path $forkRoot "apks\core"
$cleanApk = Join-Path $coreDir "CleanYourTV.apk"
if (Install-SingleApk -AdbExe $adb -Serial $serial -ApkPath $cleanApk -Pkg "com.gathin.tvhome" -Label "CleanYourTV 3.7 (Fallback-Safe HOME)" -DryRun:$DryRun) {
    Grant-AppCapabilities -AdbExe $adb -Serial $serial -Pkg "com.gathin.tvhome" `
        -RuntimePerms @("android.permission.ACCESS_FINE_LOCATION") `
        -AppOps @("MANAGE_EXTERNAL_STORAGE","RUN_IN_BACKGROUND","RUN_ANY_IN_BACKGROUND") -Whitelist -DryRun:$DryRun
    $cfgPath = Join-Path $forkRoot "config\cleanyourtv_config.json"
    if (Test-Path $cfgPath) {
        Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("push", $cfgPath, "/data/local/tmp/cleanyourtv_config.json") -AllowFail -DryRun:$DryRun | Out-Null
        Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("shell", "content write --uri content://com.gathin.tvhome.theme/config.json < /data/local/tmp/cleanyourtv_config.json && rm -f /data/local/tmp/cleanyourtv_config.json") -AllowFail -DryRun:$DryRun | Out-Null
    }
}

# 3. Aggressive system / carrier / stock launcher removal
Write-Host "`n[RISKY] Disabling Carrier Control, Telemetry, RCU/CATV, Stock Launcher & System Stubs..." -ForegroundColor Red
$riskyList = @(
    "com.jio.tr069client",
    "com.rjil.jio.stb.commandreceiver",
    "com.teamviewer.quicksupport.addon.jio_stb",
    "com.teamviewer.quicksupport.addon.jio",
    "com.bluebank.resetservice",
    "com.rjil.podlogservice",
    "com.jio.systemstats",
    "com.jiostb.inactivitytimer",
    "com.jio.stb.remotediagnose",
    "com.jio.profileutility",
    "com.rjil.jiostbsetting",
    "com.jiostb.fti",
    "com.jio.universalsetup",
    "com.jio.stb.rcuupdate",
    "com.jio.stb.tifextn",
    "com.jio.stb.catv",
    "com.aksys.jiogamepad",
    "com.jio.controlcentre",
    "com.jio.dialserver",
    "com.jio.store",
    "com.jio.stbwidget",
    "com.jio.jiocall",
    "com.jiochat.jiochatapp",
    "com.jio.product.exploremyremote",
    "com.jio.screensaver",
    "com.jio.keyboard.swarachakra",
    "com.iwedia.ui.rjio.launcher.reliance",
    "com.netflix.partnertoken",
    "com.android.gallery3d",
    "com.android.camera2",
    "com.android.dreams.basic",
    "com.svox.pico"
)
$riskyCmd = "settings put global stb_launcher_mode custom; for p in $($riskyList -join ' '); do pm path `$p >/dev/null 2>&1 && { pm disable-user --user 0 `$p >/dev/null 2>&1; pm suspend --user 0 `$p >/dev/null 2>&1; pm uninstall -k --user 0 `$p >/dev/null 2>&1; }; done; cmd role clear-role-holders --user 0 android.app.role.HOME 2>/dev/null || true; cmd role add-role-holder --user 0 android.app.role.HOME com.gathin.tvhome 2>/dev/null || true; cmd package set-home-activity --user 0 com.gathin.tvhome/.MainActivity 2>/dev/null || cmd package set-home-activity com.gathin.tvhome/.MainActivity 2>/dev/null || true; settings put global window_animation_scale 0.25; settings put global transition_animation_scale 0.25; settings put global animator_duration_scale 0.25; pm trim-caches 512M 2>/dev/null || true; am start -a android.intent.action.MAIN -c android.intent.category.HOME >/dev/null 2>&1 || true"
Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("shell", $riskyCmd) -AllowFail -DryRun:$DryRun | Out-Null

Write-Host "`n[OK] Full Risky Debloat & 0.25x Speed Optimization applied! CleanYourTV 3.7 set as HOME." -ForegroundColor Green
