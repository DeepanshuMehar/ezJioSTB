#!/usr/bin/env bash
# Full_Debloat_&_optimize(Risky) - 100% Aggressive Debloat & Optimization (Linux)
set -euo pipefail
FORK_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "$FORK_ROOT/Fk STB/_common.sh"

STB_IP=""
DNS_HOST="dns.adguard-dns.com"
FORCE=0
DRY_RUN=0

while [ $# -gt 0 ]; do
    case "$1" in
        --ip|-ip) STB_IP="${2:-}"; shift 2 ;;
        --dns) DNS_HOST="${2:-dns.adguard-dns.com}"; shift 2 ;;
        --force|-Force) FORCE=1; shift ;;
        --dry-run|-DryRun) DRY_RUN=1; shift ;;
        -h|--help)
            echo "Usage: $0 [--ip <STB_IP>] [--dns <host>] [--force] [--dry-run]"
            exit 0 ;;
        *) STB_IP="$1"; shift ;;
    esac
done

echo -e "${C_RED}===============================================================================${C_RESET}"
echo -e "${C_RED}            [RISKY] 100% AGGRESSIVE JIO STB DEBLOAT & OPTIMIZE                 ${C_RESET}"
echo -e "${C_RED}===============================================================================${C_RESET}"
echo -e "${C_YELLOW} - Removes ALL carrier telemetry, TR-069, TeamViewer, RCU updater, CATV, TIF,${C_RESET}"
echo -e "${C_YELLOW}   Control Centre, Jio Store, Jio DialServer, Gamepad & Stock Jio Launcher.${C_RESET}"
echo -e "${C_CYAN} - Auto-installs CleanYourTV 3.7 as safe HOME so you never lose a launcher.${C_RESET}"
echo -e "${C_GREEN} - Keeps JioTV+, Netflix, Prime Video, Hotstar, ZEE5, SonyLIV & Jio Home Remote${C_RESET}"
echo ""

if [ "$FORCE" -eq 0 ] && [ "$DRY_RUN" -eq 0 ]; then
    read -r -p "Type YES to confirm aggressive Full Debloat (or press Enter to cancel): " ACK
    if [ "$ACK" != "YES" ]; then
        echo -e "${C_YELLOW}Cancelled safely. Run ./APPLY_DEBLOAT_OPTIMIZATIONS.sh for safe debloat.${C_RESET}"
        exit 0
    fi
fi

ADB_EXE="$(resolve_fork_adb "$FORK_ROOT" "$DRY_RUN")"
SERIAL="$(connect_fork_stb "$ADB_EXE" "$STB_IP" "$DRY_RUN" "$FORK_ROOT")"

# 1. Run Safe Standard Debloat + DNS + Wi-Fi + Screensaver/Keyboard Swap first
ARGS=(--ip "$SERIAL" --dns "$DNS_HOST" --skip-cleanyourtv)
[ "$DRY_RUN" -eq 1 ] && ARGS+=(--dry-run)
bash "$FORK_ROOT/APPLY_DEBLOAT_OPTIMIZATIONS.sh" "${ARGS[@]}"

# 2. Ensure CleanYourTV 3.7 is installed & set as HOME before removing stock Jio launcher
CLEAN_APK="$FORK_ROOT/apks/core/CleanYourTV.apk"
if install_single_apk "$ADB_EXE" "$SERIAL" "$CLEAN_APK" "com.gathin.tvhome" "CleanYourTV 3.7 (Fallback-Safe HOME)" "$DRY_RUN"; then
    grant_app_capabilities "$ADB_EXE" "$SERIAL" "com.gathin.tvhome" \
        "android.permission.ACCESS_FINE_LOCATION" \
        "MANAGE_EXTERNAL_STORAGE RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND" 1 "$DRY_RUN"
    CFG_PATH="$FORK_ROOT/config/cleanyourtv_config.json"
    if [ -f "$CFG_PATH" ]; then
        invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" push "$CFG_PATH" "/data/local/tmp/cleanyourtv_config.json" >/dev/null
        invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" shell "content write --uri content://com.gathin.tvhome.theme/config.json < /data/local/tmp/cleanyourtv_config.json && rm -f /data/local/tmp/cleanyourtv_config.json" >/dev/null
    fi
fi

echo ""
echo -e "${C_RED}[RISKY] Disabling Carrier Control, Telemetry, RCU/CATV, Stock Launcher & System Stubs...${C_RESET}"
RISKY_PKGS="com.jio.tr069client com.rjil.jio.stb.commandreceiver com.teamviewer.quicksupport.addon.jio_stb com.teamviewer.quicksupport.addon.jio com.bluebank.resetservice com.rjil.podlogservice com.jio.systemstats com.jiostb.inactivitytimer com.jio.stb.remotediagnose com.jio.profileutility com.rjil.jiostbsetting com.jiostb.fti com.jio.universalsetup com.jio.stb.rcuupdate com.jio.stb.tifextn com.jio.stb.catv com.aksys.jiogamepad com.jio.controlcentre com.jio.dialserver com.jio.store com.jio.stbwidget com.jio.jiocall com.jiochat.jiochatapp com.jio.product.exploremyremote com.jio.screensaver com.jio.keyboard.swarachakra com.iwedia.ui.rjio.launcher.reliance com.netflix.partnertoken com.android.gallery3d com.android.camera2 com.android.dreams.basic com.svox.pico"
RISKY_CMD="settings put global stb_launcher_mode custom; for p in $RISKY_PKGS; do pm path \$p >/dev/null 2>&1 && { pm disable-user --user 0 \$p >/dev/null 2>&1; pm suspend --user 0 \$p >/dev/null 2>&1; pm uninstall -k --user 0 \$p >/dev/null 2>&1; }; done; cmd role clear-role-holders --user 0 android.app.role.HOME 2>/dev/null || true; cmd role add-role-holder --user 0 android.app.role.HOME com.gathin.tvhome 2>/dev/null || true; cmd package set-home-activity --user 0 com.gathin.tvhome/.MainActivity 2>/dev/null || cmd package set-home-activity com.gathin.tvhome/.MainActivity 2>/dev/null || true; settings put global window_animation_scale 0.25; settings put global transition_animation_scale 0.25; settings put global animator_duration_scale 0.25; pm trim-caches 512M 2>/dev/null || true; am start -a android.intent.action.MAIN -c android.intent.category.HOME >/dev/null 2>&1 || true"
invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" shell "$RISKY_CMD" >/dev/null

echo ""
echo -e "${C_GREEN}[OK] Full Risky Debloat & 0.25x Speed Optimization applied! CleanYourTV 3.7 set as HOME.${C_RESET}"
