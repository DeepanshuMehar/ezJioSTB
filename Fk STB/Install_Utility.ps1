<#
.SYNOPSIS
Install_Utility - Installs core & utility apps (Shizuku Server, Jio Installer, Jio App Store,
Orion Store, Send Files to TV, Next Player, TV Bro, Termux, CPU Info, Aerial Views, Lean Keyboard,
PiGallery App, Cast v1.68 + Switch, SmartRemoteService) and grants every required permission/AppOp.
Leaves Stock Jio Launcher intact by default; pass -UseCleanYourTV to install CleanYourTV 3.7 as HOME.
#>
param(
    [Parameter(Mandatory = $false)]
    [string]$StbIp = "",

    [switch]$IncludeVoiceAssist,
    [switch]$UseCleanYourTV,
    [switch]$PermissionsOnly,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
$psDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$forkRoot = Split-Path -Parent $psDir
. (Join-Path $psDir "_common.ps1")

$adb = Resolve-ForkAdbPath -ForkRoot $forkRoot -DryRun:$DryRun
$serial = Connect-ForkStb -AdbExe $adb -StbIp $StbIp -DryRun:$DryRun
$utilDir = Join-Path $forkRoot "apks\utility"
$coreDir = Join-Path $forkRoot "apks\core"
$extraDir = Join-Path $forkRoot "apks\extra"

Write-Host "`n=== Installing Utility Stack & Repairing All Permissions ===" -ForegroundColor Cyan

# 1. Shizuku first so downstream stores/installers receive API_V23 cleanly
$shizukuPkg = "moe.shizuku.privileged.api"
if (-not $PermissionsOnly) {
    Install-SingleApk -AdbExe $adb -Serial $serial -ApkPath (Join-Path $utilDir "Shizuku.apk") -Pkg $shizukuPkg -Label "Shizuku" -DryRun:$DryRun | Out-Null
}
Grant-AppCapabilities -AdbExe $adb -Serial $serial -Pkg $shizukuPkg `
    -RuntimePerms @("android.permission.WRITE_SECURE_SETTINGS","android.permission.POST_NOTIFICATIONS") `
    -AppOps @("RUN_IN_BACKGROUND","RUN_ANY_IN_BACKGROUND","START_FOREGROUND") -Whitelist -DryRun:$DryRun

Write-Host "[+] Starting integrated Shizuku Server (shizuku_server)..." -ForegroundColor Yellow
$shizukuCmd = 'apk=$(pm path moe.shizuku.privileged.api | head -n1 | cut -d: -f2); dir=$(dirname "$apk"); lib=$(find "$dir/lib" -name "libshizuku.so" 2>/dev/null | head -n1); if [ -n "$lib" ]; then "$lib" >/dev/null 2>&1 & sleep 2; fi; ps -A | grep -E "shizuku_server|moe.shizuku" || true'
Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("shell", $shizukuCmd) -AllowFail -DryRun:$DryRun | Out-Null

# 2. Core Cast & SmartRemote helpers
$coreApps = @(
    @{
        File = "GoogleCast_v1.68.410410_armeabi-v7a.apk"; Pkg = "com.google.android.apps.mediashell"; Name = "Google Cast v1.68"
        Perms = @("android.permission.READ_PHONE_STATE","android.permission.READ_EXTERNAL_STORAGE","android.permission.WRITE_EXTERNAL_STORAGE")
        Ops   = @("SYSTEM_ALERT_WINDOW","RUN_IN_BACKGROUND","RUN_ANY_IN_BACKGROUND","START_FOREGROUND")
    },
    @{
        File = "CastDiscoverySwitch.apk"; Pkg = "com.stb.casttoggle"; Name = "Cast Discovery Switch"
        Perms = @()
        Ops   = @("SYSTEM_ALERT_WINDOW","RUN_IN_BACKGROUND","RUN_ANY_IN_BACKGROUND","START_FOREGROUND")
    },
    @{
        File = "SmartRemoteService.apk"; Pkg = "com.stb.smartremote"; Name = "SmartRemoteService"
        Perms = @("android.permission.RECORD_AUDIO","android.permission.READ_LOGS","android.permission.WRITE_SECURE_SETTINGS","android.permission.READ_EXTERNAL_STORAGE","android.permission.WRITE_EXTERNAL_STORAGE")
        Ops   = @("SYSTEM_ALERT_WINDOW","MANAGE_EXTERNAL_STORAGE","RUN_IN_BACKGROUND","RUN_ANY_IN_BACKGROUND","START_FOREGROUND","RECORD_AUDIO","WRITE_SETTINGS")
    }
)
foreach ($c in $coreApps) {
    $ok = $true
    if (-not $PermissionsOnly) {
        $ok = Install-SingleApk -AdbExe $adb -Serial $serial -ApkPath (Join-Path $coreDir $c.File) -Pkg $c.Pkg -Label $c.Name -DryRun:$DryRun
    }
    if ($ok) {
        Grant-AppCapabilities -AdbExe $adb -Serial $serial -Pkg $c.Pkg -RuntimePerms $c.Perms -AppOps $c.Ops -Whitelist -DryRun:$DryRun
    }
}
$helperDex = Join-Path $forkRoot "input_helper.dex"
if (-not $PermissionsOnly -and (Test-Path $helperDex)) {
    Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("push", $helperDex, "/data/local/tmp/input_helper.dex") -AllowFail -DryRun:$DryRun | Out-Null
    Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("shell", "chmod 777 /data/local/tmp/input_helper.dex; cmd notification allow_listener com.stb.smartremote/com.stb.smartremote.MediaNotificationListener 2>/dev/null || true; settings put global device_name 'Jio 4K TV'; settings put global google_cast_status 1") -AllowFail -DryRun:$DryRun | Out-Null
}

# 3. Utility Apps
$utils = @(
    @{
        File = "JioInstaller.apk"; Pkg = "io.github.v0idspace.jioinstaller"; Name = "Jio Installer v1.0.0"
        Perms = @("android.permission.READ_EXTERNAL_STORAGE","android.permission.WRITE_EXTERNAL_STORAGE","android.permission.READ_PHONE_STATE","moe.shizuku.manager.permission.API_V23")
        Ops   = @("MANAGE_EXTERNAL_STORAGE","REQUEST_INSTALL_PACKAGES","RUN_IN_BACKGROUND")
    },
    @{
        File = "JioAppStore.apk"; Pkg = "com.stb.appstore"; Name = "Jio App Store"
        Perms = @("android.permission.READ_EXTERNAL_STORAGE","android.permission.WRITE_EXTERNAL_STORAGE","moe.shizuku.manager.permission.API_V23")
        Ops   = @("MANAGE_EXTERNAL_STORAGE","REQUEST_INSTALL_PACKAGES","RUN_IN_BACKGROUND","RUN_ANY_IN_BACKGROUND","START_FOREGROUND")
    },
    @{
        File = "OrionStore.apk"; Pkg = "com.orion.store"; Name = "Orion Store"
        Perms = @("android.permission.READ_EXTERNAL_STORAGE","android.permission.WRITE_EXTERNAL_STORAGE","android.permission.POST_NOTIFICATIONS","android.permission.WRITE_SECURE_SETTINGS","moe.shizuku.manager.permission.API_V23")
        Ops   = @("MANAGE_EXTERNAL_STORAGE","REQUEST_INSTALL_PACKAGES","RUN_IN_BACKGROUND","RUN_ANY_IN_BACKGROUND")
    },
    @{
        File = "SendFilesToTV.apk"; Pkg = "com.yablio.sendfilestotv"; Name = "Send Files to TV"
        Perms = @("android.permission.READ_EXTERNAL_STORAGE","android.permission.WRITE_EXTERNAL_STORAGE")
        Ops   = @("MANAGE_EXTERNAL_STORAGE","REQUEST_INSTALL_PACKAGES","RUN_IN_BACKGROUND")
    },
    @{
        File = "NextPlayer.apk"; Pkg = "dev.anilbeesetti.nextplayer"; Name = "Next Player"
        Perms = @("android.permission.READ_EXTERNAL_STORAGE","android.permission.WRITE_EXTERNAL_STORAGE")
        Ops   = @("MANAGE_EXTERNAL_STORAGE")
    },
    @{
        File = "TVBro.apk"; Pkg = "com.phlox.tvwebbrowser"; Name = "TV Bro Browser"
        Perms = @("android.permission.READ_EXTERNAL_STORAGE","android.permission.WRITE_EXTERNAL_STORAGE","android.permission.RECORD_AUDIO","android.permission.CAMERA","android.permission.ACCESS_COARSE_LOCATION","android.permission.POST_NOTIFICATIONS")
        Ops   = @("MANAGE_EXTERNAL_STORAGE","REQUEST_INSTALL_PACKAGES")
    },
    @{
        File = "Termux.apk"; Pkg = "com.termux"; Name = "Termux"
        Perms = @("android.permission.READ_EXTERNAL_STORAGE","android.permission.WRITE_EXTERNAL_STORAGE","android.permission.WRITE_SECURE_SETTINGS")
        Ops   = @("MANAGE_EXTERNAL_STORAGE","SYSTEM_ALERT_WINDOW","REQUEST_INSTALL_PACKAGES","RUN_IN_BACKGROUND","RUN_ANY_IN_BACKGROUND")
    },
    @{
        File = "TermuxBoot.apk"; Pkg = "com.termux.boot"; Name = "Termux:Boot"
        Perms = @()
        Ops   = @("RUN_IN_BACKGROUND","RUN_ANY_IN_BACKGROUND")
    },
    @{
        File = "CPUInfo.apk"; Pkg = "com.kgurgul.cpuinfo"; Name = "CPU Info"
        Perms = @()
        Ops   = @()
    },
    @{
        File = "PiGalleryApp.apk"; Pkg = "com.aistudio.pigallery.dasmaetthes"; Name = "PiGallery Client"
        Perms = @("android.permission.READ_EXTERNAL_STORAGE","android.permission.WRITE_EXTERNAL_STORAGE")
        Ops   = @("RUN_IN_BACKGROUND")
    },
    @{
        File = "AerialViews.apk"; Pkg = "com.neilturner.aerialviews"; Name = "Aerial Views Screensaver"
        Perms = @("android.permission.READ_EXTERNAL_STORAGE","android.permission.WRITE_EXTERNAL_STORAGE","android.permission.ACCESS_MEDIA_LOCATION")
        Ops   = @("SYSTEM_ALERT_WINDOW","REQUEST_INSTALL_PACKAGES","MANAGE_EXTERNAL_STORAGE")
    },
    @{
        File = "LeanKeyboard.apk"; Pkg = "com.EdS.LeanKeyboardF"; Name = "Lean Keyboard"
        Perms = @("android.permission.RECORD_AUDIO")
        Ops   = @("REQUEST_INSTALL_PACKAGES")
    },
    @{
        File = "TVPicker.apk"; Pkg = "com.mcanalagoz.tvpicker"; Name = "TV Picker"
        Perms = @("android.permission.READ_EXTERNAL_STORAGE","android.permission.WRITE_EXTERNAL_STORAGE")
        Ops   = @("MANAGE_EXTERNAL_STORAGE")
    }
)

foreach ($u in $utils) {
    $ok = $true
    if (-not $PermissionsOnly) {
        $apkPath = Join-Path $utilDir $u.File
        if (Test-Path $apkPath) {
            $ok = Install-SingleApk -AdbExe $adb -Serial $serial -ApkPath $apkPath -Pkg $u.Pkg -Label $u.Name -DryRun:$DryRun
        } else {
            Write-Host "[-] Missing $($u.File), repairing permissions if installed..." -ForegroundColor DarkGray
        }
    }
    if ($ok) {
        Grant-AppCapabilities -AdbExe $adb -Serial $serial -Pkg $u.Pkg -RuntimePerms $u.Perms -AppOps $u.Ops -Whitelist -DryRun:$DryRun
    }
}

# Activate Lean Keyboard + Aerial Views Dream component and disable replaced stock stubs cleanly
Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("shell", "if pm path com.EdS.LeanKeyboardF >/dev/null 2>&1; then ime enable com.EdS.LeanKeyboardF/.ime.LeanbackImeService >/dev/null 2>&1; ime set com.EdS.LeanKeyboardF/.ime.LeanbackImeService >/dev/null 2>&1; pm disable-user --user 0 com.jio.keyboard.swarachakra >/dev/null 2>&1 || true; fi; if pm path com.neilturner.aerialviews >/dev/null 2>&1; then settings put secure screensaver_components com.neilturner.aerialviews/.ui.screensaver.DreamActivity >/dev/null 2>&1; pm disable-user --user 0 com.jio.screensaver >/dev/null 2>&1 || true; fi") -AllowFail -DryRun:$DryRun | Out-Null

if ($IncludeVoiceAssist) {
    if (-not $PermissionsOnly) {
        Install-SingleApk -AdbExe $adb -Serial $serial -ApkPath (Join-Path $coreDir "jio_sso_base.apk") -Pkg "com.media.jio.sso.stb" -Label "Jio SSO" -DryRun:$DryRun | Out-Null
        Install-SingleApk -AdbExe $adb -Serial $serial -ApkPath (Join-Path $coreDir "voiceassist_base.apk") -Pkg "com.android.app.jio.voiceassist" -Label "Jio Voice Assistant" -DryRun:$DryRun | Out-Null
    }
    Grant-AppCapabilities -AdbExe $adb -Serial $serial -Pkg "com.android.app.jio.voiceassist" `
        -RuntimePerms @("android.permission.RECORD_AUDIO") `
        -AppOps @("RECORD_AUDIO","RUN_IN_BACKGROUND","RUN_ANY_IN_BACKGROUND") -Whitelist -DryRun:$DryRun
}

if ($UseCleanYourTV) {
    Write-Host "[+] Installing CleanYourTV 3.7 as optional HOME launcher..." -ForegroundColor Yellow
    if (Install-SingleApk -AdbExe $adb -Serial $serial -ApkPath (Join-Path $coreDir "CleanYourTV.apk") -Pkg "com.gathin.tvhome" -Label "CleanYourTV 3.7" -DryRun:$DryRun) {
        Grant-AppCapabilities -AdbExe $adb -Serial $serial -Pkg "com.gathin.tvhome" `
            -RuntimePerms @("android.permission.ACCESS_FINE_LOCATION") `
            -AppOps @("MANAGE_EXTERNAL_STORAGE","RUN_IN_BACKGROUND","RUN_ANY_IN_BACKGROUND") -Whitelist -DryRun:$DryRun
        $cfgPath = Join-Path $forkRoot "config\cleanyourtv_config.json"
        if (Test-Path $cfgPath) {
            Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("push", $cfgPath, "/data/local/tmp/cleanyourtv_config.json") -AllowFail -DryRun:$DryRun | Out-Null
            Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("shell", "content write --uri content://com.gathin.tvhome.theme/config.json < /data/local/tmp/cleanyourtv_config.json && rm -f /data/local/tmp/cleanyourtv_config.json; cmd role add-role-holder --user 0 android.app.role.HOME com.gathin.tvhome 2>/dev/null || true; cmd package set-home-activity com.gathin.tvhome/.MainActivity 2>/dev/null || true") -AllowFail -DryRun:$DryRun | Out-Null
        }
    }
} else {
    Write-Host "[*] Leaving current/Stock Jio Launcher untouched (pass -UseCleanYourTV if desired)." -ForegroundColor Gray
}

if (-not $PermissionsOnly -and (Test-Path $extraDir)) {
    Get-ChildItem $extraDir -Filter "*.apk" | ForEach-Object {
        Write-Host "[+] Installing extra APK: $($_.Name)..." -ForegroundColor Yellow
        if (-not $DryRun) { Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("install", "-r", "-g", $_.FullName) -AllowFail | Out-Null }
    }
}

Write-Host "`n[OK] Utility Pack and all permissions/Shizuku grants verified!" -ForegroundColor Green
