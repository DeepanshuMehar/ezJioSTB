#!/usr/bin/env bash
# Run_Magic.sh - Interactive All-In-One Jio STB Personal Setup Wizard (Linux)
set -euo pipefail
FORK_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=/dev/null
source "$FORK_ROOT/Fk STB/_common.sh"

STB_IP=""
AUTO_YES=0
SKIP_UNLOCK=0
DRY_RUN=0

while [ $# -gt 0 ]; do
    case "$1" in
        --ip|-ip) STB_IP="${2:-}"; shift 2 ;;
        --yes|--auto-yes|-AutoYes) AUTO_YES=1; shift ;;
        --skip-unlock|-SkipUnlock) SKIP_UNLOCK=1; shift ;;
        --dry-run|-DryRun) DRY_RUN=1; shift ;;
        -h|--help)
            echo "Usage: $0 [--ip <STB_IP>] [--yes] [--skip-unlock] [--dry-run]"
            exit 0 ;;
        *) STB_IP="$1"; shift ;;
    esac
done

ask_module() {
    local title="$1" tag="$2" est_time="$3" details="$4" default_yes="${5:-1}"
    echo ""
    echo -e "${C_CYAN}-------------------------------------------------------------------------------${C_RESET}"
    echo -e "${C_CYAN} ${title} [${tag}]  |  Est. Time: ${est_time}${C_RESET}"
    echo -e "${C_CYAN}-------------------------------------------------------------------------------${C_RESET}"
    echo -e "${C_GRAY}${details}${C_RESET}"
    if [ "$AUTO_YES" -eq 1 ]; then
        echo -e "${C_YELLOW}[AUTO] Proceeding with ${title}...${C_RESET}"
        return 0
    fi
    local hint="[Y/n]"
    [ "$default_yes" -eq 0 ] && hint="[y/N]"
    local ans=""
    read -r -p "Run this module now? $hint: " ans
    ans="$(echo "$ans" | tr -d '[:space:]')"
    if [ -z "$ans" ]; then
        [ "$default_yes" -eq 1 ]
        return $?
    fi
    [[ "$ans" =~ ^[Yy] ]]
}

if [ "$DRY_RUN" -eq 0 ]; then
    clear || true
fi
echo -e "${C_CYAN}===============================================================================${C_RESET}"
echo -e "${C_CYAN}               JIO STB - RUN_MAGIC ALL-IN-ONE SETUP WIZARD                     ${C_RESET}"
echo -e "${C_CYAN}===============================================================================${C_RESET}"
echo ""
echo -e "${C_YELLOW}[DISCLAIMER & RECOMMENDATION]${C_RESET}"
echo " - This wizard runs all modules safely over ADB without rooting your box."
echo -e "${C_RED} - However, IF ANY MIS-HAPPENING OCCURS, YOU ARE SOLELY RESPONSIBLE FOR YOUR DEVICE.${C_RESET}"
echo -e "${C_YELLOW} - Safer manual step-by-step order (recommended if unsure):${C_RESET}"
echo "     1) ./UNLOCK_ADB.sh"
echo "     2) ./APPLY_DEBLOAT_OPTIMIZATIONS.sh   (or ./Full_Debloat_&_optimize(Risky).sh)"
echo "     3) ./START_SHIZUKU.sh"
echo "     4) ./Install_Utility.sh / ./Install_FStreamingPack.sh / ./FGaming.sh"
echo ""
echo -e "${C_YELLOW}[TIME ESTIMATE ALERT]${C_RESET}"
echo " - Full run INCLUDING TR-069 ADB Unlock : ~5 to 9 minutes"
echo " - Full run if ADB is ALREADY unlocked  : ~2 to 4 minutes"
echo "   (Unlock 3-5m | Debloat ~20s | Shizuku ~15s | Utility/Stream/Game ~1-2m each)"
echo ""
echo -e "${C_YELLOW}[MODULES OVERVIEW]${C_RESET}"
echo -e "${C_GREEN} - NECESSARY (1-3): [1] ADB Unlock + 1st Breakthrough, [2] Debloat, [3] Shizuku${C_RESET}"
echo -e "${C_CYAN} - OPTIONAL  (4-6): [4] Utility Pack, [5] Streaming Pack, [6] Gaming Pack${C_RESET}"
echo ""

if [ "$AUTO_YES" -eq 0 ]; then
    read -r -p "Do you accept the disclaimer and want to continue with Run_Magic? [Y/n]: " GO
    GO="$(echo "$GO" | tr -d '[:space:]')"
    if [ -n "$GO" ] && [[ ! "$GO" =~ ^[Yy] ]]; then
        echo -e "${C_YELLOW}Exited safely. You can run each .sh module manually anytime.${C_RESET}"
        exit 0
    fi
fi

ADB_EXE="$(resolve_fork_adb "$FORK_ROOT" "$DRY_RUN")"
if [ -z "$STB_IP" ]; then
    STB_IP="$(new_random_stb_ip)"
fi
show_remember_ip_banner "$STB_IP"
if [ "$AUTO_YES" -eq 0 ] && [ "$DRY_RUN" -eq 0 ]; then
    read -r -p "Press Enter to use generated IP [$STB_IP] or type your live STB IP: " IP_OVR
    IP_OVR="$(echo "$IP_OVR" | tr -d '[:space:]')"
    if [ -n "$IP_OVR" ]; then
        STB_IP="$IP_OVR"
        show_remember_ip_banner "$STB_IP"
    fi
fi

# MODULE 1 [NECESSARY]: ADB Unlock + 1st Breakthrough
M1_DESC="  What this module does:
   - Unlocks ADB over Wi-Fi/Ethernet (:5555) via TR-069/CWMP (if locked), locks ADB
     persistence, and blocks OTA/ad updaters while your router internet is off.
   - Immediately installs your 1st breakthrough toolkit by default:
       * Jio Installer v1.0.0 (local APK sideloader)
       * Send Files to TV     (fast LAN APK/file drop from phone/PC)
   - Grants storage & install permissions so you can sideload anything immediately."

if [ "$SKIP_UNLOCK" -eq 0 ] && ask_module "MODULE 1: ADB Unlock + 1st Breakthrough Apps" "NECESSARY" "3-5 min (or ~15s if unlocked)" "$M1_DESC" 1; then
    if [ "$DRY_RUN" -eq 0 ]; then
        read -r -p "Is ADB ALREADY unlocked on your STB? [Y/n] (N = run TR-069 UNLOCK_ADB first): " NEED_UNLOCK
        if [[ "$NEED_UNLOCK" =~ ^[Nn] ]]; then
            echo -e "${C_YELLOW}[*] Launching TR-069 ADB Unlocker...${C_RESET}"
            bash "$FORK_ROOT/adb_unlock/unlock_adb.sh" --no-pause
        fi
    else
        echo -e "${C_CYAN}[DRY-RUN] Checking/running adb_unlock/unlock_adb.sh if STB ADB locked${C_RESET}"
    fi
    SERIAL="$(connect_fork_stb "$ADB_EXE" "$STB_IP" "$DRY_RUN" "$FORK_ROOT")"
    echo -e "${C_YELLOW}[+] Installing 1st breakthrough apps (Jio Installer & Send Files to TV)...${C_RESET}"
    UTIL_DIR="$FORK_ROOT/apks/utility"
    if install_single_apk "$ADB_EXE" "$SERIAL" "$UTIL_DIR/JioInstaller.apk" "io.github.v0idspace.jioinstaller" "Jio Installer v1.0.0" "$DRY_RUN"; then
        grant_app_capabilities "$ADB_EXE" "$SERIAL" "io.github.v0idspace.jioinstaller" \
            "android.permission.READ_EXTERNAL_STORAGE android.permission.WRITE_EXTERNAL_STORAGE android.permission.READ_PHONE_STATE" \
            "MANAGE_EXTERNAL_STORAGE REQUEST_INSTALL_PACKAGES RUN_IN_BACKGROUND" 1 "$DRY_RUN"
    fi
    if install_single_apk "$ADB_EXE" "$SERIAL" "$UTIL_DIR/SendFilesToTV.apk" "com.yablio.sendfilestotv" "Send Files to TV" "$DRY_RUN"; then
        grant_app_capabilities "$ADB_EXE" "$SERIAL" "com.yablio.sendfilestotv" \
            "android.permission.READ_EXTERNAL_STORAGE android.permission.WRITE_EXTERNAL_STORAGE" \
            "MANAGE_EXTERNAL_STORAGE REQUEST_INSTALL_PACKAGES RUN_IN_BACKGROUND" 1 "$DRY_RUN"
    fi
else
    SERIAL="$(connect_fork_stb "$ADB_EXE" "$STB_IP" "$DRY_RUN" "$FORK_ROOT")"
fi

# MODULE 2 [NECESSARY]: Debloat & Optimizations
M2_DESC="  What this module does (Standard Safe Mode by default):
   - Disables Jio Ads & Promos (stbadservice, adc.aka, adc.embedded, bioscopecontentservice).
   - Disables RAM/Background Killers (smartmemorymanager, appoptimizer, backgroundscheduler)
     so Shizuku and streaming apps are not killed in the background.
   - Removes unused Jio bloat (JioGames, JioSaavn, JioNews, JioPhotos, JioPC, JioSphere, JioChatbot).
   - Installs CleanYourTV 3.7 as default HOME and disables Stock Jio Launcher cleanly!
   - Replaces Jio Screensaver -> Aerial Views & Swarachakra -> Lean Keyboard (when installed).
   - KEEPS JioJoin, Explore My Remote, JioTV+, Netflix, Prime, Hotstar, Jio Home Remote & carrier helpers!"

if ask_module "MODULE 2: Debloat & System Optimizations" "NECESSARY" "~25 sec" "$M2_DESC" 1; then
    USE_RISKY=0
    if [ "$AUTO_YES" -eq 0 ]; then
        read -r -p "Use [1] Standard Safe Debloat (CleanYourTV default, Stock disabled) or [2] Risky Full Debloat? [1/2, default 1]: " RANS
        [ "$RANS" = "2" ] && USE_RISKY=1
    fi
    DRY_FLAG=()
    [ "$DRY_RUN" -eq 1 ] && DRY_FLAG+=(--dry-run)
    if [ "$USE_RISKY" -eq 1 ]; then
        bash "$FORK_ROOT/Full_Debloat_&_optimize(Risky).sh" --ip "$SERIAL" --force "${DRY_FLAG[@]}"
    else
        bash "$FORK_ROOT/APPLY_DEBLOAT_OPTIMIZATIONS.sh" --ip "$SERIAL" "${DRY_FLAG[@]}"
    fi
fi

# MODULE 3 [NECESSARY]: Shizuku Server
M3_DESC="  What this module does:
   - Installs Shizuku (moe.shizuku.privileged.api) and starts 'shizuku_server' (UID 2000 shell).
   - Runs AFTER Debloat so background/memory killers won't terminate Shizuku.
   - Grants elevated API_V23 permissions to Jio Installer, Jio App Store & Orion Store."

if ask_module "MODULE 3: Shizuku Server (Fake Root Bridge)" "NECESSARY" "~15 sec" "$M3_DESC" 1; then
    UTIL_DIR="$FORK_ROOT/apks/utility"
    install_single_apk "$ADB_EXE" "$SERIAL" "$UTIL_DIR/Shizuku.apk" "moe.shizuku.privileged.api" "Shizuku" "$DRY_RUN" || true
    grant_app_capabilities "$ADB_EXE" "$SERIAL" "moe.shizuku.privileged.api" \
        "android.permission.WRITE_SECURE_SETTINGS android.permission.POST_NOTIFICATIONS" \
        "RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND START_FOREGROUND" 1 "$DRY_RUN"
    SHIZUKU_CMD='apk=$(pm path moe.shizuku.privileged.api | head -n1 | cut -d: -f2); dir=$(dirname "$apk"); lib=$(find "$dir/lib" -name "libshizuku.so" 2>/dev/null | head -n1); if [ -n "$lib" ]; then "$lib" >/dev/null 2>&1 & sleep 2; fi; ps -A | grep -E "shizuku_server|moe.shizuku" || true'
    invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" shell "$SHIZUKU_CMD" >/dev/null
    invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 "$DRY_RUN" shell 'for c in io.github.v0idspace.jioinstaller com.stb.appstore com.orion.store; do pm path $c >/dev/null 2>&1 && pm grant $c moe.shizuku.manager.permission.API_V23 2>/dev/null || true; done' >/dev/null
fi

# MODULE 4 [OPTIONAL]: Utility Pack
M4_DESC="  Apps to be installed & granted permissions:
   - Stores & Sideloading : Jio App Store, Orion Store (Shizuku API_V23 granted)
   - Media, Web & Gallery : Next Player, TV Bro Browser, PiGallery Client, Aerial Views, TV Picker
   - System & Input       : Termux, Termux:Boot, CPU Info, Lean Keyboard
   - Casting & Remote     : Google Cast v1.68 + Cast Discovery Switch, SmartRemoteService (+ input_helper.dex)"

if ask_module "MODULE 4: Utility & Core Tools Pack" "OPTIONAL" "~45-90 sec" "$M4_DESC" 1; then
    UARGS=(--ip "$SERIAL")
    if [ "$AUTO_YES" -eq 0 ]; then
        read -r -p "Also install Jio Voice Assistant & Jio SSO? [y/N]: " VANS
        [[ "$VANS" =~ ^[Yy] ]] && UARGS+=(--include-voice-assist)
    fi
    [ "$DRY_RUN" -eq 1 ] && UARGS+=(--dry-run)
    bash "$FORK_ROOT/Install_Utility.sh" "${UARGS[@]}"
fi

# MODULE 5 [OPTIONAL]: Streaming Pack
M5_DESC="  Apps to be installed & granted permissions:
   - Movies / Shows / VOD : CloudStream, VyseTV, SkyStream, Vyla TV, NetMirror
   - YouTube & Live TV    : TizenTube Cobalt (Ad-free YouTube), JTV, Castle TV
   - Applies any repo links in config/streaming_repos.txt (cloudstreamrepo://)"

if ask_module "MODULE 5: Free Streaming Pack" "OPTIONAL" "~60-120 sec" "$M5_DESC" 1; then
    SARGS=(--ip "$SERIAL")
    [ "$DRY_RUN" -eq 1 ] && SARGS+=(--dry-run)
    bash "$FORK_ROOT/Install_FStreamingPack.sh" "${SARGS[@]}"
fi

# MODULE 6 [OPTIONAL]: Gaming Pack
M6_DESC="  Apps to be installed & granted permissions:
   - Native Android TV Game : Beach Buggy Racing (14-file Split APK bundle)
   - Emulators & Streaming  : PPSSPP Gold (PSP), Lemuroid (NES/Retro), GBA.emu, Moonlight (144fps PC)"

if ask_module "MODULE 6: Gaming & Emulation Pack" "OPTIONAL" "~60-120 sec" "$M6_DESC" 0; then
    GARGS=(--ip "$SERIAL")
    [ "$DRY_RUN" -eq 1 ] && GARGS+=(--dry-run)
    bash "$FORK_ROOT/FGaming.sh" "${GARGS[@]}"
fi

if [ "$DRY_RUN" -eq 0 ]; then
    echo ""
    echo -e "${C_GREEN}=== FINAL STB STATUS ===${C_RESET}"
    invoke_fork_adb "$ADB_EXE" "$SERIAL" 1 0 shell 'echo "HOME: $(cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.HOME | tail -n1)"; echo "DNS: $(settings get global private_dns_mode) -> $(settings get global private_dns_specifier)"; echo "SHIZUKU: $(ps -A | grep -c shizuku_server) server procs"'
fi
echo ""
echo -e "${C_GREEN}Run_Magic finished cleanly!${C_RESET}"
