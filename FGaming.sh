#!/usr/bin/env bash
# FGaming.sh - Installs Beach Buggy Racing (14 splits), Lemuroid, GBA.emu, PPSSPP Gold & Moonlight (Linux)
set -euo pipefail
FORK_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "$FORK_ROOT/Fk STB/_common.sh"

STB_IP=""
PERMS_ONLY=0
DRY_RUN=0

while [ $# -gt 0 ]; do
    case "$1" in
        --ip|-ip) STB_IP="${2:-}"; shift 2 ;;
        --permissions-only|-PermissionsOnly) PERMS_ONLY=1; shift ;;
        --dry-run|-DryRun) DRY_RUN=1; shift ;;
        -h|--help)
            echo "Usage: $0 [--ip <STB_IP>] [--permissions-only] [--dry-run]"
            exit 0 ;;
        *) STB_IP="$1"; shift ;;
    esac
done

ADB_EXE="$(resolve_fork_adb "$FORK_ROOT" "$DRY_RUN")"
SERIAL="$(connect_fork_stb "$ADB_EXE" "$STB_IP" "$DRY_RUN" "$FORK_ROOT")"
GAME_DIR="$FORK_ROOT/apks/gaming"

echo ""
echo -e "${C_CYAN}=== Installing Gaming Pack & Granting Permissions ===${C_RESET}"

BB_PKG="com.vectorunit.purple.googleplay"
BB_OK=1
if [ "$PERMS_ONLY" -eq 0 ]; then
    if [ ! -f "$GAME_DIR/BeachBuggyRacing/base.apk" ] && [ -f "$GAME_DIR/BeachBuggyRacing/base.apk.gz" ]; then
        echo -e "${C_CYAN}[*] Extracting BeachBuggyRacing/base.apk.gz...${C_RESET}"
        gunzip -k "$GAME_DIR/BeachBuggyRacing/base.apk.gz"
    fi
    install_split_apk_dir "$ADB_EXE" "$SERIAL" "$GAME_DIR/BeachBuggyRacing" "$BB_PKG" "Beach Buggy Racing" "$DRY_RUN" || BB_OK=0
fi
if [ "$BB_OK" -eq 1 ]; then
    grant_app_capabilities "$ADB_EXE" "$SERIAL" "$BB_PKG" "android.permission.BLUETOOTH_CONNECT android.permission.READ_PHONE_STATE" "RUN_IN_BACKGROUND" 1 "$DRY_RUN"
fi

GAME_SPECS=(
    "Lemuroid.apk|com.swordfish.lemuroid|Lemuroid|android.permission.READ_EXTERNAL_STORAGE android.permission.WRITE_EXTERNAL_STORAGE android.permission.POST_NOTIFICATIONS android.permission.RECORD_AUDIO|MANAGE_EXTERNAL_STORAGE RUN_IN_BACKGROUND"
    "GBAemu.apk|com.explusalpha.GbaEmu|GBA.emu|android.permission.READ_EXTERNAL_STORAGE android.permission.WRITE_EXTERNAL_STORAGE|MANAGE_EXTERNAL_STORAGE RUN_IN_BACKGROUND"
    "PPSSPPGold.apk|org.ppsspp.ppssppgold|PPSSPP Gold|android.permission.READ_EXTERNAL_STORAGE android.permission.WRITE_EXTERNAL_STORAGE|MANAGE_EXTERNAL_STORAGE RUN_IN_BACKGROUND"
    "Moonlight.apk|com.limelight|Moonlight (PC Game Streaming)|android.permission.BLUETOOTH_CONNECT|RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND"
)

for spec in "${GAME_SPECS[@]}"; do
    IFS='|' read -r file pkg name perms ops <<< "$spec"
    ok=1
    if [ "$PERMS_ONLY" -eq 0 ]; then
        install_single_apk "$ADB_EXE" "$SERIAL" "$GAME_DIR/$file" "$pkg" "$name" "$DRY_RUN" || ok=0
    fi
    if [ "$ok" -eq 1 ]; then
        grant_app_capabilities "$ADB_EXE" "$SERIAL" "$pkg" "$perms" "$ops" 1 "$DRY_RUN"
    fi
done

invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" shell "mkdir -p /sdcard/PSP/GAME /sdcard/PSP/ISO /sdcard/ROMs/NES /sdcard/ROMs/GBA 2>/dev/null || true" >/dev/null

echo ""
echo -e "${C_GREEN}[OK] Gaming Pack installation and permissions complete!${C_RESET}"
