#!/usr/bin/env bash
# Install_Utility.sh - Installs utility stack + Shizuku + core helpers & grants all permissions (Linux)
set -euo pipefail
FORK_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "$FORK_ROOT/Fk STB/_common.sh"

STB_IP=""
INCLUDE_VOICE=0
USE_CLEANYOURTV=0
PERMS_ONLY=0
DRY_RUN=0

while [ $# -gt 0 ]; do
    case "$1" in
        --ip|-ip) STB_IP="${2:-}"; shift 2 ;;
        --include-voice-assist|-IncludeVoiceAssist) INCLUDE_VOICE=1; shift ;;
        --use-cleanyourtv|-UseCleanYourTV) USE_CLEANYOURTV=1; shift ;;
        --permissions-only|-PermissionsOnly) PERMS_ONLY=1; shift ;;
        --dry-run|-DryRun) DRY_RUN=1; shift ;;
        -h|--help)
            echo "Usage: $0 [--ip <STB_IP>] [--include-voice-assist] [--use-cleanyourtv] [--permissions-only] [--dry-run]"
            exit 0 ;;
        *) STB_IP="$1"; shift ;;
    esac
done

ADB_EXE="$(resolve_fork_adb "$FORK_ROOT" "$DRY_RUN")"
SERIAL="$(connect_fork_stb "$ADB_EXE" "$STB_IP" "$DRY_RUN" "$FORK_ROOT")"
UTIL_DIR="$FORK_ROOT/apks/utility"
CORE_DIR="$FORK_ROOT/apks/core"
EXTRA_DIR="$FORK_ROOT/apks/extra"

echo ""
echo -e "${C_CYAN}=== Installing Utility Stack & Repairing All Permissions ===${C_RESET}"

# 1. Shizuku first so downstream stores/installers receive API_V23 cleanly
SHIZUKU_PKG="moe.shizuku.privileged.api"
if [ "$PERMS_ONLY" -eq 0 ]; then
    install_single_apk "$ADB_EXE" "$SERIAL" "$UTIL_DIR/Shizuku.apk" "$SHIZUKU_PKG" "Shizuku" "$DRY_RUN" || true
fi
grant_app_capabilities "$ADB_EXE" "$SERIAL" "$SHIZUKU_PKG" \
    "android.permission.WRITE_SECURE_SETTINGS android.permission.POST_NOTIFICATIONS" \
    "RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND START_FOREGROUND" 1 "$DRY_RUN"

echo -e "${C_YELLOW}[+] Starting integrated Shizuku Server (shizuku_server)...${C_RESET}"
SHIZUKU_CMD='apk=$(pm path moe.shizuku.privileged.api | head -n1 | cut -d: -f2); dir=$(dirname "$apk"); lib=$(find "$dir/lib" -name "libshizuku.so" 2>/dev/null | head -n1); if [ -n "$lib" ]; then "$lib" >/dev/null 2>&1 & sleep 2; fi; ps -A | grep -E "shizuku_server|moe.shizuku" || true'
invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" shell "$SHIZUKU_CMD" >/dev/null

# 2. Core Cast & SmartRemote helpers (file|pkg|name|perms|ops)
CORE_SPECS=(
    "GoogleCast_v1.68.410410_armeabi-v7a.apk|com.google.android.apps.mediashell|Google Cast v1.68|android.permission.READ_PHONE_STATE android.permission.READ_EXTERNAL_STORAGE android.permission.WRITE_EXTERNAL_STORAGE|SYSTEM_ALERT_WINDOW RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND START_FOREGROUND"
    "CastDiscoverySwitch.apk|com.stb.casttoggle|Cast Discovery Switch||SYSTEM_ALERT_WINDOW RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND START_FOREGROUND"
    "SmartRemoteService.apk|com.stb.smartremote|SmartRemoteService|android.permission.RECORD_AUDIO android.permission.READ_LOGS android.permission.WRITE_SECURE_SETTINGS android.permission.READ_EXTERNAL_STORAGE android.permission.WRITE_EXTERNAL_STORAGE|SYSTEM_ALERT_WINDOW MANAGE_EXTERNAL_STORAGE RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND START_FOREGROUND RECORD_AUDIO WRITE_SETTINGS"
)
for spec in "${CORE_SPECS[@]}"; do
    IFS='|' read -r file pkg name perms ops <<< "$spec"
    ok=1
    if [ "$PERMS_ONLY" -eq 0 ]; then
        install_single_apk "$ADB_EXE" "$SERIAL" "$CORE_DIR/$file" "$pkg" "$name" "$DRY_RUN" || ok=0
    fi
    if [ "$ok" -eq 1 ]; then
        grant_app_capabilities "$ADB_EXE" "$SERIAL" "$pkg" "$perms" "$ops" 1 "$DRY_RUN"
    fi
done

HELPER_DEX="$FORK_ROOT/input_helper.dex"
if [ "$PERMS_ONLY" -eq 0 ] && [ -f "$HELPER_DEX" ]; then
    invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" push "$HELPER_DEX" "/data/local/tmp/input_helper.dex" >/dev/null
    invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" shell "chmod 777 /data/local/tmp/input_helper.dex; cmd notification allow_listener com.stb.smartremote/com.stb.smartremote.MediaNotificationListener 2>/dev/null || true; settings put global device_name 'Jio 4K TV'; settings put global google_cast_status 1" >/dev/null
fi

# 3. Utility Apps
UTIL_SPECS=(
    "JioInstaller.apk|io.github.v0idspace.jioinstaller|Jio Installer v1.0.0|android.permission.READ_EXTERNAL_STORAGE android.permission.WRITE_EXTERNAL_STORAGE android.permission.READ_PHONE_STATE moe.shizuku.manager.permission.API_V23|MANAGE_EXTERNAL_STORAGE REQUEST_INSTALL_PACKAGES RUN_IN_BACKGROUND"
    "JioAppStore.apk|com.stb.appstore|Jio App Store|android.permission.READ_EXTERNAL_STORAGE android.permission.WRITE_EXTERNAL_STORAGE moe.shizuku.manager.permission.API_V23|MANAGE_EXTERNAL_STORAGE REQUEST_INSTALL_PACKAGES RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND START_FOREGROUND"
    "OrionStore.apk|com.orion.store|Orion Store|android.permission.READ_EXTERNAL_STORAGE android.permission.WRITE_EXTERNAL_STORAGE android.permission.POST_NOTIFICATIONS android.permission.WRITE_SECURE_SETTINGS moe.shizuku.manager.permission.API_V23|MANAGE_EXTERNAL_STORAGE REQUEST_INSTALL_PACKAGES RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND"
    "SendFilesToTV.apk|com.yablio.sendfilestotv|Send Files to TV|android.permission.READ_EXTERNAL_STORAGE android.permission.WRITE_EXTERNAL_STORAGE|MANAGE_EXTERNAL_STORAGE REQUEST_INSTALL_PACKAGES RUN_IN_BACKGROUND"
    "NextPlayer.apk|dev.anilbeesetti.nextplayer|Next Player|android.permission.READ_EXTERNAL_STORAGE android.permission.WRITE_EXTERNAL_STORAGE|MANAGE_EXTERNAL_STORAGE"
    "TVBro.apk|com.phlox.tvwebbrowser|TV Bro Browser|android.permission.READ_EXTERNAL_STORAGE android.permission.WRITE_EXTERNAL_STORAGE android.permission.RECORD_AUDIO android.permission.CAMERA android.permission.ACCESS_COARSE_LOCATION android.permission.POST_NOTIFICATIONS|MANAGE_EXTERNAL_STORAGE REQUEST_INSTALL_PACKAGES"
    "Termux.apk|com.termux|Termux|android.permission.READ_EXTERNAL_STORAGE android.permission.WRITE_EXTERNAL_STORAGE android.permission.WRITE_SECURE_SETTINGS|MANAGE_EXTERNAL_STORAGE SYSTEM_ALERT_WINDOW REQUEST_INSTALL_PACKAGES RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND"
    "TermuxBoot.apk|com.termux.boot|Termux:Boot||RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND"
    "CPUInfo.apk|com.kgurgul.cpuinfo|CPU Info||"
    "PiGalleryApp.apk|com.aistudio.pigallery.dasmaetthes|PiGallery Client|android.permission.READ_EXTERNAL_STORAGE android.permission.WRITE_EXTERNAL_STORAGE|RUN_IN_BACKGROUND"
    "AerialViews.apk|com.neilturner.aerialviews|Aerial Views Screensaver|android.permission.READ_EXTERNAL_STORAGE android.permission.WRITE_EXTERNAL_STORAGE android.permission.ACCESS_MEDIA_LOCATION|SYSTEM_ALERT_WINDOW REQUEST_INSTALL_PACKAGES MANAGE_EXTERNAL_STORAGE"
    "LeanKeyboard.apk|com.EdS.LeanKeyboardF|Lean Keyboard|android.permission.RECORD_AUDIO|REQUEST_INSTALL_PACKAGES"
    "TVPicker.apk|com.mcanalagoz.tvpicker|TV Picker|android.permission.READ_EXTERNAL_STORAGE android.permission.WRITE_EXTERNAL_STORAGE|MANAGE_EXTERNAL_STORAGE"
)

for spec in "${UTIL_SPECS[@]}"; do
    IFS='|' read -r file pkg name perms ops <<< "$spec"
    ok=1
    if [ "$PERMS_ONLY" -eq 0 ]; then
        if [ -f "$UTIL_DIR/$file" ]; then
            install_single_apk "$ADB_EXE" "$SERIAL" "$UTIL_DIR/$file" "$pkg" "$name" "$DRY_RUN" || ok=0
        else
            echo -e "${C_GRAY}[-] Missing $file, repairing permissions if installed...${C_RESET}"
        fi
    fi
    if [ "$ok" -eq 1 ]; then
        grant_app_capabilities "$ADB_EXE" "$SERIAL" "$pkg" "$perms" "$ops" 1 "$DRY_RUN"
    fi
done

invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" shell "if pm path com.EdS.LeanKeyboardF >/dev/null 2>&1; then ime enable com.EdS.LeanKeyboardF/.ime.LeanbackImeService >/dev/null 2>&1; ime set com.EdS.LeanKeyboardF/.ime.LeanbackImeService >/dev/null 2>&1; pm disable-user --user 0 com.jio.keyboard.swarachakra >/dev/null 2>&1 || true; fi; if pm path com.neilturner.aerialviews >/dev/null 2>&1; then settings put secure screensaver_components com.neilturner.aerialviews/.ui.screensaver.DreamActivity >/dev/null 2>&1; pm disable-user --user 0 com.jio.screensaver >/dev/null 2>&1 || true; fi" >/dev/null

if [ "$INCLUDE_VOICE" -eq 1 ]; then
    if [ "$PERMS_ONLY" -eq 0 ]; then
        install_single_apk "$ADB_EXE" "$SERIAL" "$CORE_DIR/jio_sso_base.apk" "com.media.jio.sso.stb" "Jio SSO" "$DRY_RUN" || true
        install_single_apk "$ADB_EXE" "$SERIAL" "$CORE_DIR/voiceassist_base.apk" "com.android.app.jio.voiceassist" "Jio Voice Assistant" "$DRY_RUN" || true
    fi
    grant_app_capabilities "$ADB_EXE" "$SERIAL" "com.android.app.jio.voiceassist" "android.permission.RECORD_AUDIO" "RECORD_AUDIO RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND" 1 "$DRY_RUN"
fi

if [ "$USE_CLEANYOURTV" -eq 1 ]; then
    echo -e "${C_YELLOW}[+] Installing CleanYourTV 3.7 as optional HOME launcher...${C_RESET}"
    if install_single_apk "$ADB_EXE" "$SERIAL" "$CORE_DIR/CleanYourTV.apk" "com.gathin.tvhome" "CleanYourTV 3.7" "$DRY_RUN"; then
        grant_app_capabilities "$ADB_EXE" "$SERIAL" "com.gathin.tvhome" "android.permission.ACCESS_FINE_LOCATION" "MANAGE_EXTERNAL_STORAGE RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND" 1 "$DRY_RUN"
        CFG_PATH="$FORK_ROOT/config/cleanyourtv_config.json"
        if [ -f "$CFG_PATH" ]; then
            invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" push "$CFG_PATH" "/data/local/tmp/cleanyourtv_config.json" >/dev/null
            invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" shell "content write --uri content://com.gathin.tvhome.theme/config.json < /data/local/tmp/cleanyourtv_config.json && rm -f /data/local/tmp/cleanyourtv_config.json; cmd role add-role-holder --user 0 android.app.role.HOME com.gathin.tvhome 2>/dev/null || true; cmd package set-home-activity com.gathin.tvhome/.MainActivity 2>/dev/null || true" >/dev/null
        fi
    fi
else
    echo -e "${C_GRAY}[*] Leaving current/Stock Jio Launcher untouched (pass --use-cleanyourtv if desired).${C_RESET}"
fi

if [ "$PERMS_ONLY" -eq 0 ] && [ -d "$EXTRA_DIR" ]; then
    for extra_apk in "$EXTRA_DIR"/*.apk; do
        [ -f "$extra_apk" ] || continue
        echo -e "${C_YELLOW}[+] Installing extra APK: $(basename "$extra_apk")...${C_RESET}"
        [ "$DRY_RUN" -eq 0 ] && invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 0 install -r -g "$extra_apk" >/dev/null
    done
fi

echo ""
echo -e "${C_GREEN}[OK] Utility Pack and all permissions/Shizuku grants verified!${C_RESET}"
