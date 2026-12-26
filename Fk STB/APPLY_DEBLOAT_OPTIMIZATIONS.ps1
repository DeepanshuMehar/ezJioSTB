<#
.SYNOPSIS
Standard Safe Debloat & Optimizations:
- Disables Jio Ad/Promo pushers, RAM/background killers & forced OTAs.
- Removes unused consumer bloat (JioGames, JioSaavn, JioNews, JioPhotos, JioPC, JioSphere, JioChatbot, Jio YT).
- Preserves JioJoin, Explore My Remote, JioTV+, Netflix, Prime, Hotstar, ZEE5, SonyLIV & Jio Home Remote.
- Installs CleanYourTV 3.7, sets it as default HOME, and disables Stock Jio Launcher (prevents Home-key bounce-back).
- Replaces Jio Screensaver -> Aerial Views & Swarachakra -> Lean Keyboard (when installed).
#>
param(
    [Parameter(Mandatory = $false)]
    [string]$StbIp = "",

    [Parameter(Mandatory = $false)]
    [string]$PrivateDnsHost = "dns.adguard-dns.com",

    [switch]$SkipCleanYourTV,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
$psDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$forkRoot = Split-Path -Parent $psDir
. (Join-Path $psDir "_common.ps1")

$adb = Resolve-ForkAdbPath -ForkRoot $forkRoot -DryRun:$DryRun
$serial = Connect-ForkStb -AdbExe $adb -StbIp $StbIp -DryRun:$DryRun

Write-Host "`n[1/6] Disabling Jio Ads/Promos, RAM Killers & Forced OTA Updaters..." -ForegroundColor Cyan
$adsAndKillers = @(
    "com.jio.stbadservice",
    "com.jio.adc.aka",
    "com.jio.adc.embedded",
    "com.jio.bioscopecontentservice",
    "com.jio.stb.hotellauncher",
    "com.jio.smartmemorymanager",
    "com.jio.appoptimizer",
    "com.jio.backgroundscheduler",
    "com.jio.httpupdate",
    "com.jio.usbupdate"
)
$cmd1 = "settings put global ota_disable_automatic_update 1; settings put secure jio_software_update_download 0; settings put global development_settings_enabled 1; settings put global adb_enabled 1; settings put global adb_allowed_connection_time 0; for p in $($adsAndKillers -join ' '); do pm path `$p >/dev/null 2>&1 && { pm disable-user --user 0 `$p >/dev/null 2>&1; pm suspend --user 0 `$p >/dev/null 2>&1; pm uninstall -k --user 0 `$p >/dev/null 2>&1; }; done"
Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("shell", $cmd1) -AllowFail -DryRun:$DryRun | Out-Null

Write-Host "[2/6] Removing Unused Consumer Bloat (Leaving JioJoin, Explore My Remote, Stock Launcher & OTT Intact)..." -ForegroundColor Cyan
$consumerBloat = @(
    "com.jiostb.jiogames",
    "com.jio.media.jiobeats",
    "com.jio.media.jionewsstb",
    "com.jio.myhome.mediasharedmp",
    "com.jio.jiocloudpc",
    "com.jio.web",
    "com.jio.stb.bot",
    "com.jio.yt"
)
$cmd2 = "for p in $($consumerBloat -join ' '); do pm path `$p >/dev/null 2>&1 && { pm disable-user --user 0 `$p >/dev/null 2>&1; pm suspend --user 0 `$p >/dev/null 2>&1; pm uninstall -k --user 0 `$p >/dev/null 2>&1; }; done; pm enable com.android.packageinstaller >/dev/null 2>&1 || true"
Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("shell", $cmd2) -AllowFail -DryRun:$DryRun | Out-Null

Write-Host "[3/6] Installing CleanYourTV 3.7 as Default HOME & Disabling Stock Launcher..." -ForegroundColor Cyan
if (-not $SkipCleanYourTV) {
    $cleanApk = Join-Path $forkRoot "apks\core\CleanYourTV.apk"
    if (Install-SingleApk -AdbExe $adb -Serial $serial -ApkPath $cleanApk -Pkg "com.gathin.tvhome" -Label "CleanYourTV 3.7" -DryRun:$DryRun) {
        Grant-AppCapabilities -AdbExe $adb -Serial $serial -Pkg "com.gathin.tvhome" `
            -RuntimePerms @("android.permission.ACCESS_FINE_LOCATION") `
            -AppOps @("MANAGE_EXTERNAL_STORAGE","RUN_IN_BACKGROUND","RUN_ANY_IN_BACKGROUND") -Whitelist -DryRun:$DryRun
        $cfgPath = Join-Path $forkRoot "config\cleanyourtv_config.json"
        if (Test-Path $cfgPath) {
            Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("push", $cfgPath, "/data/local/tmp/cleanyourtv_config.json") -AllowFail -DryRun:$DryRun | Out-Null
            Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("shell", "content write --uri content://com.gathin.tvhome.theme/config.json < /data/local/tmp/cleanyourtv_config.json && rm -f /data/local/tmp/cleanyourtv_config.json") -AllowFail -DryRun:$DryRun | Out-Null
        }
        # Set CleanYourTV as default HOME and disable Stock Jio Launcher so Home key never bounces back
        Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("shell", "settings put global stb_launcher_mode custom; cmd role clear-role-holders --user 0 android.app.role.HOME 2>/dev/null || true; cmd role add-role-holder --user 0 android.app.role.HOME com.gathin.tvhome 2>/dev/null || true; cmd package set-home-activity --user 0 com.gathin.tvhome/.MainActivity 2>/dev/null || cmd package set-home-activity com.gathin.tvhome/.MainActivity 2>/dev/null || true; pm disable-user --user 0 com.iwedia.ui.rjio.launcher.reliance >/dev/null 2>&1 || true; pm suspend --user 0 com.iwedia.ui.rjio.launcher.reliance >/dev/null 2>&1 || true; pm uninstall -k --user 0 com.iwedia.ui.rjio.launcher.reliance >/dev/null 2>&1 || true; am start -a android.intent.action.MAIN -c android.intent.category.HOME >/dev/null 2>&1 || true") -AllowFail -DryRun:$DryRun | Out-Null
    }
} else {
    Write-Host "    [*] Skipped CleanYourTV install (-SkipCleanYourTV)." -ForegroundColor Gray
}

Write-Host "[4/6] Replacing Screensaver -> Aerial Views & Swarachakra -> Lean Keyboard (when installed)..." -ForegroundColor Cyan
$swapCmd = @(
    'if pm path com.neilturner.aerialviews >/dev/null 2>&1; then settings put secure screensaver_components com.neilturner.aerialviews/.ui.screensaver.DreamActivity >/dev/null 2>&1; pm disable-user --user 0 com.jio.screensaver >/dev/null 2>&1 || true; else echo "    (Aerial Views not installed yet - keeping stock screensaver)"; fi',
    'if pm path com.EdS.LeanKeyboardF >/dev/null 2>&1; then ime enable com.EdS.LeanKeyboardF/.ime.LeanbackImeService >/dev/null 2>&1; ime set com.EdS.LeanKeyboardF/.ime.LeanbackImeService >/dev/null 2>&1; pm disable-user --user 0 com.jio.keyboard.swarachakra >/dev/null 2>&1 || true; else echo "    (Lean Keyboard not installed yet - keeping Swarachakra)"; fi'
) -join "; "
Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("shell", $swapCmd) -AllowFail -DryRun:$DryRun | Out-Null

Write-Host "[5/6] Applying Native AdGuard Private DNS ($PrivateDnsHost)..." -ForegroundColor Cyan
Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("shell", "settings put global private_dns_mode hostname; settings put global private_dns_specifier $PrivateDnsHost") -AllowFail -DryRun:$DryRun | Out-Null

Write-Host "[6/6] Disabling Accessibility Volume Lag & Tuning 0.5x UI / Wi-Fi..." -ForegroundColor Cyan
Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("shell", "settings put secure accessibility_enabled 0; settings delete secure enabled_accessibility_services; settings put global window_animation_scale 0.5; settings put global transition_animation_scale 0.5; settings put global animator_duration_scale 0.5; settings delete secure jio_key_block; settings delete secure jio_block_activity; settings put global stay_on_while_plugged_in 1; settings put global hdmi_control_enabled 1; settings put global hdmi_control_one_touch_play_enabled 1; settings put global wifi_scan_always_enabled 1; settings put global wifi_scan_throttle_enabled 0; settings put global wifi_wakeup_enabled 1; settings put global wifi_sleep_policy 2; settings put global wifi_on 1; settings put global network_avoid_bad_wifi 0; pm trim-caches 512M 2>/dev/null || true") -AllowFail -DryRun:$DryRun | Out-Null

Write-Host "`n[OK] Safe Standard Debloat & Optimizations complete (CleanYourTV default, Stock Launcher disabled)!" -ForegroundColor Green
