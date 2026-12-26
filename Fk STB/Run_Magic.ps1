<#
.SYNOPSIS
Run_Magic - Interactive All-In-One Jio STB Personal Setup Wizard.
Recommended Flow:
  [NECESSARY] Module 1: ADB Unlock + 1st Breakthrough (Jio Installer & Send Files to TV)
  [NECESSARY] Module 2: Safe Debloat & Optimizations (or optional Full_Debloat_&_optimize(Risky))
  [NECESSARY] Module 3: Shizuku Server ("Fake Root" Elevated Bridge)
  [OPTIONAL]  Module 4: Utility Pack | Module 5: Streaming Pack | Module 6: Gaming Pack
#>
param(
    [Parameter(Mandatory = $false)]
    [string]$StbIp = "",

    [switch]$AutoYes,
    [switch]$SkipUnlock,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
$psDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$forkRoot = Split-Path -Parent $psDir
. (Join-Path $psDir "_common.ps1")

function Ask-Module {
    param(
        [string]$Title,
        [string]$Tag,
        [string]$EstTime,
        [string]$Details,
        [bool]$DefaultYes = $true
    )
    Write-Host ""
    Write-Host "-------------------------------------------------------------------------------" -ForegroundColor DarkCyan
    Write-Host (" {0} [{1}]  |  Est. Time: {2}" -f $Title, $Tag, $EstTime) -ForegroundColor Cyan
    Write-Host "-------------------------------------------------------------------------------" -ForegroundColor DarkCyan
    Write-Host $Details -ForegroundColor Gray
    if ($AutoYes) {
        Write-Host "[AUTO] Proceeding with $Title..." -ForegroundColor Yellow
        return $true
    }
    $hint = if ($DefaultYes) { "[Y/n]" } else { "[y/N]" }
    $ans = (Read-Host "Run this module now? $hint").Trim()
    if ([string]::IsNullOrWhiteSpace($ans)) { return $DefaultYes }
    return ($ans -match "^[Yy]")
}

Clear-Host
Write-Host "===============================================================================" -ForegroundColor Cyan
Write-Host "               JIO STB - RUN_MAGIC ALL-IN-ONE SETUP WIZARD                     " -ForegroundColor Cyan
Write-Host "===============================================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "[DISCLAIMER & RECOMMENDATION]" -ForegroundColor Yellow
Write-Host " - This wizard runs all modules safely over ADB without rooting your box." -ForegroundColor White
Write-Host " - However, IF ANY MIS-HAPPENING OCCURS, YOU ARE SOLELY RESPONSIBLE FOR YOUR DEVICE." -ForegroundColor Red
Write-Host " - Safer manual step-by-step order (recommended if unsure):" -ForegroundColor Yellow
Write-Host "     1) UNLOCK_ADB.bat" -ForegroundColor White
Write-Host "     2) APPLY_DEBLOAT_OPTIMIZATIONS.bat   (or Full_Debloat_&_optimize(Risky).bat)" -ForegroundColor White
Write-Host "     3) START_SHIZUKU.bat" -ForegroundColor White
Write-Host "     4) Install_Utility.bat / Install_FStreamingPack.bat / FGaming.bat" -ForegroundColor White
Write-Host ""
Write-Host "[TIME ESTIMATE ALERT]" -ForegroundColor Yellow
Write-Host " - Full run INCLUDING TR-069 ADB Unlock : ~5 to 9 minutes" -ForegroundColor White
Write-Host " - Full run if ADB is ALREADY unlocked  : ~2 to 4 minutes" -ForegroundColor White
Write-Host "   (Unlock 3-5m | Debloat ~20s | Shizuku ~15s | Utility/Stream/Game ~1-2m each)" -ForegroundColor DarkGray
Write-Host ""
Write-Host "[MODULES OVERVIEW]" -ForegroundColor Yellow
Write-Host " - NECESSARY (1-3): [1] ADB Unlock + 1st Breakthrough, [2] Debloat, [3] Shizuku" -ForegroundColor Green
Write-Host " - OPTIONAL  (4-6): [4] Utility Pack, [5] Streaming Pack, [6] Gaming Pack" -ForegroundColor Cyan
Write-Host ""

if (-not $AutoYes) {
    $go = (Read-Host "Do you accept the disclaimer and want to continue with Run_Magic? [Y/n]").Trim()
    if ($go -and ($go -notmatch "^[Yy]")) {
        Write-Host "Exited safely. You can run each .bat module manually anytime." -ForegroundColor Yellow
        exit 0
    }
}

$adb = Resolve-ForkAdbPath -ForkRoot $forkRoot -DryRun:$DryRun
if ([string]::IsNullOrWhiteSpace($StbIp)) {
    $StbIp = New-RandomStbIp -ForkRoot $forkRoot
}
Show-RememberIpBanner -IpAddress $StbIp
if (-not $AutoYes -and -not $DryRun) {
    $ipOverride = (Read-Host "Press Enter to use generated IP [$StbIp] or type your live STB IP").Trim()
    if (-not [string]::IsNullOrWhiteSpace($ipOverride)) {
        $StbIp = $ipOverride
        Show-RememberIpBanner -IpAddress $StbIp
    }
}

# ==============================================================================
# MODULE 1 [NECESSARY]: ADB Unlock + 1st Breakthrough (Jio Installer & SendFiles)
# ==============================================================================
$m1Desc = @"
  What this module does:
   - Unlocks ADB over Wi-Fi/Ethernet (:5555) via TR-069/CWMP (if locked), locks ADB
     persistence, and blocks OTA/ad updaters while your router internet is off.
   - Immediately installs your 1st breakthrough toolkit by default:
       * Jio Installer v1.0.0 (local APK sideloader)
       * Send Files to TV     (fast LAN APK/file drop from phone/PC)
   - Grants storage & install permissions so you can sideload anything immediately.
"@
if (-not $SkipUnlock -and (Ask-Module -Title "MODULE 1: ADB Unlock + 1st Breakthrough Apps" -Tag "NECESSARY" -EstTime "3-5 min (or ~15s if unlocked)" -Details $m1Desc -DefaultYes $true)) {
    if (-not $DryRun) {
        $needUnlock = (Read-Host "Is ADB ALREADY unlocked on your STB? [Y/n] (N = run TR-069 UNLOCK_ADB first)").Trim()
        if ($needUnlock -match "^[Nn]") {
            Write-Host "[*] Launching TR-069 ADB Unlocker..." -ForegroundColor Yellow
            & (Join-Path $psDir "unlock_adb.ps1") -NoPause
        }
    } else {
        Write-Host "[DRY-RUN] Checking/running Fk STB\unlock_adb.ps1 if STB ADB locked" -ForegroundColor DarkCyan
    }
    $serial = Connect-ForkStb -AdbExe $adb -StbIp $StbIp -DryRun:$DryRun
    Write-Host "[+] Installing 1st breakthrough apps (Jio Installer & Send Files to TV)..." -ForegroundColor Yellow
    $utilDir = Join-Path $forkRoot "apks\utility"
    if (Install-SingleApk -AdbExe $adb -Serial $serial -ApkPath (Join-Path $utilDir "JioInstaller.apk") -Pkg "io.github.v0idspace.jioinstaller" -Label "Jio Installer v1.0.0" -DryRun:$DryRun) {
        Grant-AppCapabilities -AdbExe $adb -Serial $serial -Pkg "io.github.v0idspace.jioinstaller" `
            -RuntimePerms @("android.permission.READ_EXTERNAL_STORAGE","android.permission.WRITE_EXTERNAL_STORAGE","android.permission.READ_PHONE_STATE") `
            -AppOps @("MANAGE_EXTERNAL_STORAGE","REQUEST_INSTALL_PACKAGES","RUN_IN_BACKGROUND") -Whitelist -DryRun:$DryRun
    }
    if (Install-SingleApk -AdbExe $adb -Serial $serial -ApkPath (Join-Path $utilDir "SendFilesToTV.apk") -Pkg "com.yablio.sendfilestotv" -Label "Send Files to TV" -DryRun:$DryRun) {
        Grant-AppCapabilities -AdbExe $adb -Serial $serial -Pkg "com.yablio.sendfilestotv" `
            -RuntimePerms @("android.permission.READ_EXTERNAL_STORAGE","android.permission.WRITE_EXTERNAL_STORAGE") `
            -AppOps @("MANAGE_EXTERNAL_STORAGE","REQUEST_INSTALL_PACKAGES","RUN_IN_BACKGROUND") -Whitelist -DryRun:$DryRun
    }
} else {
    $serial = Connect-ForkStb -AdbExe $adb -StbIp $StbIp -DryRun:$DryRun
}

# ==============================================================================
# MODULE 2 [NECESSARY]: Debloat & Optimizations (Runs BEFORE Shizuku so RAM killers stop)
# ==============================================================================
$m2Desc = @"
  What this module does (Standard Safe Mode by default):
   - Disables Jio Ads & Promos (stbadservice, adc.aka, adc.embedded, bioscopecontentservice).
   - Disables RAM/Background Killers (smartmemorymanager, appoptimizer, backgroundscheduler)
     so Shizuku and streaming apps are not killed in the background.
   - Removes unused Jio bloat (JioGames, JioSaavn, JioNews, JioPhotos, JioPC, JioSphere, JioChatbot).
   - Installs CleanYourTV 3.7 as default HOME and disables Stock Jio Launcher cleanly!
   - Replaces Jio Screensaver -> Aerial Views & Swarachakra -> Lean Keyboard (when installed).
   - KEEPS JioJoin, Explore My Remote, JioTV+, Netflix, Prime, Hotstar, Jio Home Remote & carrier helpers!
   - Applies AdGuard Private DNS (dns.adguard-dns.com), 0.5x animations & fixes volume ramp lag.
   (Optional: you can choose Full_Debloat_&_optimize(Risky) here instead.)
"@
if (Ask-Module -Title "MODULE 2: Debloat & System Optimizations" -Tag "NECESSARY" -EstTime "~25 sec" -Details $m2Desc -DefaultYes $true) {
    $useRisky = $false
    if (-not $AutoYes) {
        $rAns = (Read-Host "Use [1] Standard Safe Debloat (CleanYourTV default, Stock disabled) or [2] Risky Full Debloat (removes carrier tools too)? [1/2, default 1]").Trim()
        if ($rAns -eq "2") { $useRisky = $true }
    }
    if ($useRisky) {
        & (Join-Path $psDir "Full_Debloat_&_optimize(Risky).ps1") -StbIp $serial -Force -DryRun:$DryRun
    } else {
        & (Join-Path $psDir "APPLY_DEBLOAT_OPTIMIZATIONS.ps1") -StbIp $serial -DryRun:$DryRun
    }
}

# ==============================================================================
# MODULE 3 [NECESSARY]: Shizuku Server ("Fake Root" Elevated Bridge)
# ==============================================================================
$m3Desc = @"
  What this module does:
   - Installs Shizuku (moe.shizuku.privileged.api) and starts 'shizuku_server' (UID 2000 shell).
   - Runs AFTER Debloat so background/memory killers won't terminate Shizuku.
   - Grants elevated API_V23 permissions to Jio Installer, Jio App Store & Orion Store.
"@
if (Ask-Module -Title "MODULE 3: Shizuku Server (Fake Root Bridge)" -Tag "NECESSARY" -EstTime "~15 sec" -Details $m3Desc -DefaultYes $true) {
    $utilDir = Join-Path $forkRoot "apks\utility"
    Install-SingleApk -AdbExe $adb -Serial $serial -ApkPath (Join-Path $utilDir "Shizuku.apk") -Pkg "moe.shizuku.privileged.api" -Label "Shizuku" -DryRun:$DryRun | Out-Null
    Grant-AppCapabilities -AdbExe $adb -Serial $serial -Pkg "moe.shizuku.privileged.api" `
        -RuntimePerms @("android.permission.WRITE_SECURE_SETTINGS","android.permission.POST_NOTIFICATIONS") `
        -AppOps @("RUN_IN_BACKGROUND","RUN_ANY_IN_BACKGROUND","START_FOREGROUND") -Whitelist -DryRun:$DryRun
    $shizukuCmd = 'apk=$(pm path moe.shizuku.privileged.api | head -n1 | cut -d: -f2); dir=$(dirname "$apk"); lib=$(find "$dir/lib" -name "libshizuku.so" 2>/dev/null | head -n1); if [ -n "$lib" ]; then "$lib" >/dev/null 2>&1 & sleep 2; fi; ps -A | grep -E "shizuku_server|moe.shizuku" || true'
    Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("shell", $shizukuCmd) -AllowFail -DryRun:$DryRun | Out-Null
    Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("shell", "for c in io.github.v0idspace.jioinstaller com.stb.appstore com.orion.store; do pm path `$c >/dev/null 2>&1 && pm grant `$c moe.shizuku.manager.permission.API_V23 2>/dev/null || true; done") -AllowFail -DryRun:$DryRun | Out-Null
}

# ==============================================================================
# MODULE 4 [OPTIONAL]: Utility Pack
# ==============================================================================
$m4Desc = @"
  Apps to be installed & granted permissions:
   - Stores & Sideloading : Jio App Store, Orion Store (Shizuku API_V23 granted)
   - Media, Web & Gallery : Next Player, TV Bro Browser, PiGallery Client, Aerial Views, TV Picker
   - System & Input       : Termux, Termux:Boot, CPU Info, Lean Keyboard
   - Casting & Remote     : Google Cast v1.68 + Cast Discovery Switch, SmartRemoteService (+ input_helper.dex)
   - Note: Also repairs permissions on Jio Installer, Send Files to TV & Shizuku.
"@
if (Ask-Module -Title "MODULE 4: Utility & Core Tools Pack" -Tag "OPTIONAL" -EstTime "~45-90 sec" -Details $m4Desc -DefaultYes $true) {
    $voiceOpt = $false
    if (-not $AutoYes) {
        $vAns = (Read-Host "Also install Jio Voice Assistant & Jio SSO? [y/N]").Trim()
        if ($vAns -match "^[Yy]") { $voiceOpt = $true }
    }
    & (Join-Path $psDir "Install_Utility.ps1") -StbIp $serial -IncludeVoiceAssist:$voiceOpt -DryRun:$DryRun
}

# ==============================================================================
# MODULE 5 [OPTIONAL]: Streaming Pack
# ==============================================================================
$m5Desc = @"
  Apps to be installed & granted permissions:
   - Movies / Shows / VOD : CloudStream, VyseTV, SkyStream, Vyla TV, NetMirror
   - YouTube & Live TV    : TizenTube Cobalt (Ad-free YouTube), JTV, Castle TV
   - Grants storage/install/audio/overlay permissions + SkyStream Download folder
   - Applies any repo links in config\streaming_repos.txt (cloudstreamrepo://)
"@
if (Ask-Module -Title "MODULE 5: Free Streaming Pack" -Tag "OPTIONAL" -EstTime "~60-120 sec" -Details $m5Desc -DefaultYes $true) {
    & (Join-Path $psDir "Install_FStreamingPack.ps1") -StbIp $serial -DryRun:$DryRun
}

# ==============================================================================
# MODULE 6 [OPTIONAL]: Gaming Pack
# ==============================================================================
$m6Desc = @"
  Apps to be installed & granted permissions:
   - Native Android TV Game : Beach Buggy Racing (14-file Split APK bundle)
   - Emulators & Streaming  : PPSSPP Gold (PSP), Lemuroid (NES/Retro), GBA.emu, Moonlight (144fps PC)
   - Grants storage/Bluetooth/audio permissions & creates /sdcard/PSP and /sdcard/ROMs folders
"@
if (Ask-Module -Title "MODULE 6: Gaming & Emulation Pack" -Tag "OPTIONAL" -EstTime "~60-120 sec" -Details $m6Desc -DefaultYes $false) {
    & (Join-Path $psDir "FGaming.ps1") -StbIp $serial -DryRun:$DryRun
}

if (-not $DryRun) {
    Write-Host "`n=== FINAL STB STATUS ===" -ForegroundColor Green
    $verify = Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("shell", 'echo "HOME: $(cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME | tail -n1)"; echo "DNS: $(settings get global private_dns_mode) -> $(settings get global private_dns_specifier)"; echo "SHIZUKU: $(ps -A | grep -c shizuku_server) server procs"') -AllowFail
    Write-Host $verify
}
Write-Host "`nRun_Magic finished cleanly!" -ForegroundColor Green
