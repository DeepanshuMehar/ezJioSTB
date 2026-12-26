#!/usr/bin/env bash
# START_SHIZUKU.sh - Suggests or generates a random STB IP, shows big REMEMBER THIS banner, and starts Shizuku Server
set -euo pipefail
FORK_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "$FORK_ROOT/Fk STB/_common.sh"

STB_IP=""
RANDOM_IP=0
DRY_RUN=0

while [ $# -gt 0 ]; do
    case "$1" in
        --ip|-ip) STB_IP="${2:-}"; shift 2 ;;
        --random-ip|-RandomIp) RANDOM_IP=1; shift ;;
        --dry-run|-DryRun) DRY_RUN=1; shift ;;
        -h|--help)
            echo "Usage: $0 [--ip <STB_IP>] [--random-ip] [--dry-run]"
            exit 0 ;;
        *) STB_IP="$1"; shift ;;
    esac
done

ADB_EXE="$(resolve_fork_adb "$FORK_ROOT" "$DRY_RUN")"

if [ -z "$STB_IP" ]; then
    SUGGESTED="$(get_suggested_stb_ip "$ADB_EXE" "$FORK_ROOT")"
    RAND_CAND="$(new_random_stb_ip)"
    if [ "$RANDOM_IP" -eq 1 ] || [ "$DRY_RUN" -eq 1 ]; then
        STB_IP="$RAND_CAND"
    else
        echo ""
        echo -e "${C_CYAN}=====================================================================${C_RESET}"
        echo -e "${C_CYAN}  SHIZUKU LAUNCHER - STB IP SELECTION                                ${C_RESET}"
        echo -e "${C_CYAN}=====================================================================${C_RESET}"
        echo -e "  ${C_GREEN}[S] Suggested STB IP : ${SUGGESTED}${C_RESET}"
        echo -e "  ${C_YELLOW}[R] Random IP        : ${RAND_CAND} (choose R to generate a fresh random IP)${C_RESET}"
        echo "  Or type your Jio STB IP directly."
        read -r -p "Choose [S] Suggested / [R] Random / or enter IP [S]: " CHOICE
        CHOICE="$(echo "${CHOICE:-S}" | tr -d '[:space:]')"
        case "$CHOICE" in
            r|R) STB_IP="$(new_random_stb_ip)" ;;
            s|S|"") STB_IP="$SUGGESTED" ;;
            *) STB_IP="$CHOICE" ;;
        esac
    fi
fi

show_remember_ip_banner "$STB_IP"

TARGET="$(connect_fork_stb "$ADB_EXE" "$STB_IP" "$DRY_RUN" "$FORK_ROOT")"
SHIZUKU_CMD='pm enable moe.shizuku.privileged.api >/dev/null 2>&1; dumpsys deviceidle whitelist +moe.shizuku.privileged.api >/dev/null 2>&1; apk=$(pm path moe.shizuku.privileged.api | head -n1 | cut -d: -f2); dir=$(dirname "$apk"); lib=$(find "$dir/lib" -name "libshizuku.so" 2>/dev/null | head -n1); if [ -z "$lib" ]; then echo "Shizuku binary not found"; exit 1; fi; "$lib" >/dev/null 2>&1 & sleep 2; ps -A | grep -E "shizuku_server|moe.shizuku"'
invoke_fork_adb "$ADB_EXE" "$TARGET" 1 "$DRY_RUN" shell "$SHIZUKU_CMD"
echo -e "${C_GREEN}[OK] Shizuku Server launch sequence completed for ${TARGET}.${C_RESET}"
