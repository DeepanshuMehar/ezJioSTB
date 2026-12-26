#!/usr/bin/env bash
# Standard Safe Debloat & Optimizations (Linux)
set -euo pipefail
FORK_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "$FORK_ROOT/Fk STB/_common.sh"

STB_IP=""
DNS_HOST="dns.adguard-dns.com"
SKIP_CLEANYOURTV=0
DRY_RUN=0

while [ $# -gt 0 ]; do
    case "$1" in
        --ip|-ip) STB_IP="${2:-}"; shift 2 ;;
        --dns) DNS_HOST="${2:-dns.adguard-dns.com}"; shift 2 ;;
        --skip-cleanyourtv) SKIP_CLEANYOURTV=1; shift ;;
        --dry-run|-DryRun) DRY_RUN=1; shift ;;
        -h|--help)
            echo "Usage: $0 [--ip <STB_IP>] [--dns <host>] [--skip-cleanyourtv] [--dry-run]"
            exit 0 ;;
        *) STB_IP="$1"; shift ;;
    esac
done

ADB_EXE="$(resolve_fork_adb "$FORK_ROOT" "$DRY_RUN")"
SERIAL="$(connect_fork_stb "$ADB_EXE" "$STB_IP" "$DRY_RUN" "$FORK_ROOT")"

echo ""
echo -e "${C_CYAN}[1/6] Disabling Jio Ads/Promos, RAM Killers & Forced OTA Updaters...${C_RESET}"
ADS_KILLERS="com.jio.stbadservice com.jio.adc.aka com.jio.adc.embedded com.jio.bioscopecontentservice com.jio.stb.hotellauncher com.jio.smartmemorymanager com.jio.appoptimizer com.jio.backgroundscheduler com.jio.httpupdate com.jio.usbupdate"
CMD1="settings put global ota_disable_automatic_update 1; settings put secure jio_software_update_download 0; settings put global development_settings_enabled 1; settings put global adb_enabled 1; settings put global adb_allowed_connection_time 0; for p in $ADS_KILLERS; do pm path \$p >/dev/null 2>&1 && { pm disable-user --user 0 \$p >/dev/null 2>&1; pm suspend --user 0 \$p >/dev/null 2>&1; pm uninstall -k --user 0 \$p >/dev/null 2>&1; }; done"
invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" shell "$CMD1" >/dev/null

echo -e "${C_CYAN}[2/6] Removing Unused Consumer Bloat (Leaving JioJoin, Explore My Remote & OTT Intact)...${C_RESET}"
BLOAT="com.jiostb.jiogames com.jio.media.jiobeats com.jio.media.jionewsstb com.jio.myhome.mediasharedmp com.jio.jiocloudpc com.jio.web com.jio.stb.bot com.jio.yt"
CMD2="for p in $BLOAT; do pm path \$p >/dev/null 2>&1 && { pm disable-user --user 0 \$p >/dev/null 2>&1; pm suspend --user 0 \$p >/dev/null 2>&1; pm uninstall -k --user 0 \$p >/dev/null 2>&1; }; done; pm enable com.android.packageinstaller >/dev/null 2>&1 || true"
invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" shell "$CMD2" >/dev/null

echo -e "${C_CYAN}[3/6] Installing CleanYourTV 3.7 as Default HOME & Disabling Stock Launcher...${C_RESET}"
if [ "$SKIP_CLEANYOURTV" -eq 0 ]; then
    CLEAN_APK="$FORK_ROOT/apks/core/CleanYourTV.apk"
    if install_single_apk "$ADB_EXE" "$SERIAL" "$CLEAN_APK" "com.gathin.tvhome" "CleanYourTV 3.7" "$DRY_RUN"; then
        grant_app_capabilities "$ADB_EXE" "$SERIAL" "com.gathin.tvhome" \
            "android.permission.ACCESS_FINE_LOCATION" \
            "MANAGE_EXTERNAL_STORAGE RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND" 1 "$DRY_RUN"
        CFG_PATH="$FORK_ROOT/config/cleanyourtv_config.json"
        if [ -f "$CFG_PATH" ]; then
            invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" push "$CFG_PATH" "/data/local/tmp/cleanyourtv_config.json" >/dev/null
            invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" shell "content write --uri content://com.gathin.tvhome.theme/config.json < /data/local/tmp/cleanyourtv_config.json && rm -f /data/local/tmp/cleanyourtv_config.json" >/dev/null
        fi
        invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" shell "settings put global stb_launcher_mode custom; cmd role clear-role-holders --user 0 android.app.role.HOME 2>/dev/null || true; cmd role add-role-holder --user 0 android.app.role.HOME com.gathin.tvhome 2>/dev/null || true; cmd package set-home-activity --user 0 com.gathin.tvhome/.MainActivity 2>/dev/null || cmd package set-home-activity com.gathin.tvhome/.MainActivity 2>/dev/null || true; pm disable-user --user 0 com.iwedia.ui.rjio.launcher.reliance >/dev/null 2>&1 || true; pm suspend --user 0 com.iwedia.ui.rjio.launcher.reliance >/dev/null 2>&1 || true; pm uninstall -k --user 0 com.iwedia.ui.rjio.launcher.reliance >/dev/null 2>&1 || true; am start -a android.intent.action.MAIN -c android.intent.category.HOME >/dev/null 2>&1 || true" >/dev/null
    fi
else
    echo -e "${C_GRAY}    [*] Skipped CleanYourTV install (--skip-cleanyourtv).${C_RESET}"
fi

echo -e "${C_CYAN}[4/6] Replacing Screensaver -> Aerial Views & Swarachakra -> Lean Keyboard (when installed)...${C_RESET}"
SWAP_CMD='if pm path com.neilturner.aerialviews >/dev/null 2>&1; then settings put secure screensaver_components com.neilturner.aerialviews/.ui.screensaver.DreamActivity >/dev/null 2>&1; pm disable-user --user 0 com.jio.screensaver >/dev/null 2>&1 || true; else echo "    (Aerial Views not installed yet - keeping stock screensaver)"; fi; if pm path com.EdS.LeanKeyboardF >/dev/null 2>&1; then ime enable com.EdS.LeanKeyboardF/.ime.LeanbackImeService >/dev/null 2>&1; ime set com.EdS.LeanKeyboardF/.ime.LeanbackImeService >/dev/null 2>&1; pm disable-user --user 0 com.jio.keyboard.swarachakra >/dev/null 2>&1 || true; else echo "    (Lean Keyboard not installed yet - keeping Swarachakra)"; fi'
invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" shell "$SWAP_CMD" >/dev/null

echo -e "${C_CYAN}[5/6] Applying Native AdGuard Private DNS (${DNS_HOST})...${C_RESET}"
invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" shell "settings put global private_dns_mode hostname; settings put global private_dns_specifier $DNS_HOST" >/dev/null

echo -e "${C_CYAN}[6/6] Disabling Accessibility Volume Lag & Tuning 0.5x UI / Wi-Fi...${C_RESET}"
invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" shell "settings put secure accessibility_enabled 0; settings delete secure enabled_accessibility_services; settings put global window_animation_scale 0.5; settings put global transition_animation_scale 0.5; settings put global animator_duration_scale 0.5; settings delete secure jio_key_block; settings delete secure jio_block_activity; settings put global stay_on_while_plugged_in 1; settings put global hdmi_control_enabled 1; settings put global hdmi_control_one_touch_play_enabled 1; settings put global wifi_scan_always_enabled 1; settings put global wifi_scan_throttle_enabled 0; settings put global wifi_wakeup_enabled 1; settings put global wifi_sleep_policy 2; settings put global wifi_on 1; settings put global network_avoid_bad_wifi 0; pm trim-caches 512M 2>/dev/null || true" >/dev/null

echo ""
echo -e "${C_GREEN}[OK] Safe Standard Debloat & Optimizations complete (CleanYourTV default, Stock Launcher disabled)!${C_RESET}"
