#!/usr/bin/env bash
# Install_FStreamingPack.sh - Installs streaming apps, grants permissions & applies extension repos (Linux)
set -euo pipefail
FORK_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "$FORK_ROOT/Fk STB/_common.sh"

STB_IP=""
REPO_URLS=()
PERMS_ONLY=0
DRY_RUN=0

while [ $# -gt 0 ]; do
    case "$1" in
        --ip|-ip) STB_IP="${2:-}"; shift 2 ;;
        --repo) REPO_URLS+=("${2:-}"); shift 2 ;;
        --permissions-only|-PermissionsOnly) PERMS_ONLY=1; shift ;;
        --dry-run|-DryRun) DRY_RUN=1; shift ;;
        -h|--help)
            echo "Usage: $0 [--ip <STB_IP>] [--repo <url>] [--permissions-only] [--dry-run]"
            exit 0 ;;
        *) STB_IP="$1"; shift ;;
    esac
done

ADB_EXE="$(resolve_fork_adb "$FORK_ROOT" "$DRY_RUN")"
SERIAL="$(connect_fork_stb "$ADB_EXE" "$STB_IP" "$DRY_RUN" "$FORK_ROOT")"
STREAM_DIR="$FORK_ROOT/apks/streaming"

STREAM_SPECS=(
    "CloudStream.apk|com.lagradost.cloudstream3.prerelease|CloudStream|android.permission.READ_EXTERNAL_STORAGE android.permission.WRITE_EXTERNAL_STORAGE android.permission.POST_NOTIFICATIONS|MANAGE_EXTERNAL_STORAGE REQUEST_INSTALL_PACKAGES RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND"
    "VyseTV.apk|com.vyse.vyse_tv|VyseTV|android.permission.RECORD_AUDIO android.permission.CAMERA android.permission.BLUETOOTH_CONNECT android.permission.POST_NOTIFICATIONS|REQUEST_INSTALL_PACKAGES SYSTEM_ALERT_WINDOW RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND"
    "SkyStream.apk|dev.akash.skystream|SkyStream|android.permission.READ_EXTERNAL_STORAGE android.permission.WRITE_EXTERNAL_STORAGE android.permission.POST_NOTIFICATIONS|MANAGE_EXTERNAL_STORAGE REQUEST_INSTALL_PACKAGES RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND"
    "VylaTV.apk|tv.vyla.app|Vyla TV|android.permission.READ_EXTERNAL_STORAGE android.permission.WRITE_EXTERNAL_STORAGE|REQUEST_INSTALL_PACKAGES RUN_IN_BACKGROUND"
    "NetMirror.apk|app.netmirror.newtv|NetMirror||RUN_IN_BACKGROUND"
    "TizenTubeCobalt.apk|io.gh.reisxd.tizentube.cobalt|TizenTube Cobalt|android.permission.ACCESS_COARSE_LOCATION android.permission.CAMERA android.permission.RECORD_AUDIO android.permission.WRITE_EXTERNAL_STORAGE|REQUEST_INSTALL_PACKAGES RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND"
    "JTV.apk|com.fenyx.jtv|JTV|android.permission.WRITE_EXTERNAL_STORAGE android.permission.READ_EXTERNAL_STORAGE|REQUEST_INSTALL_PACKAGES SYSTEM_ALERT_WINDOW RUN_IN_BACKGROUND"
    "CastleTV.apk|com.gxnet.castle.indiatv|Castle TV|android.permission.WRITE_EXTERNAL_STORAGE android.permission.READ_EXTERNAL_STORAGE|REQUEST_INSTALL_PACKAGES RUN_IN_BACKGROUND"
)

echo ""
echo -e "${C_CYAN}=== Installing Streaming Pack & Granting Permissions ===${C_RESET}"
for spec in "${STREAM_SPECS[@]}"; do
    IFS='|' read -r file pkg name perms ops <<< "$spec"
    ok=1
    if [ "$PERMS_ONLY" -eq 0 ]; then
        if [ -f "$STREAM_DIR/$file" ]; then
            install_single_apk "$ADB_EXE" "$SERIAL" "$STREAM_DIR/$file" "$pkg" "$name" "$DRY_RUN" || ok=0
        else
            echo -e "${C_GRAY}[-] Missing $file, granting permissions if already installed...${C_RESET}"
        fi
    fi
    if [ "$ok" -eq 1 ]; then
        grant_app_capabilities "$ADB_EXE" "$SERIAL" "$pkg" "$perms" "$ops" 1 "$DRY_RUN"
    fi
done

invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" shell "mkdir -p /sdcard/Download /sdcard/Android/data/dev.akash.skystream/files/Download 2>/dev/null || true" >/dev/null

REPO_FILE="$FORK_ROOT/config/streaming_repos.txt"
if [ -f "$REPO_FILE" ]; then
    while IFS= read -r line; do
        line="$(echo "$line" | tr -d '\r' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
        [ -z "$line" ] && continue
        [[ "$line" == \#* ]] && continue
        REPO_URLS+=("$line")
    done < "$REPO_FILE"
fi

for rurl in "${REPO_URLS[@]}"; do
    if [[ "$rurl" == cloudstreamrepo://* ]]; then
        deep="$rurl"
    else
        stripped="${rurl#http://}"
        stripped="${stripped#https://}"
        deep="cloudstreamrepo://${stripped}"
    fi
    echo -e "${C_YELLOW}[+] Sending CloudStream/SkyStream repo link: $deep${C_RESET}"
    invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" shell "am start -a android.intent.action.VIEW -d \"$deep\" -p com.lagradost.cloudstream3.prerelease >/dev/null 2>&1 || true" >/dev/null
done

echo ""
echo -e "${C_GREEN}[OK] Streaming Pack installation and permissions complete!${C_RESET}"
if [ "${#REPO_URLS[@]}" -eq 0 ]; then
    echo -e "${C_GRAY}    Tip: Add repo URLs to config/streaming_repos.txt or open Settings -> Extensions inside CloudStream / SkyStream.${C_RESET}"
fi
