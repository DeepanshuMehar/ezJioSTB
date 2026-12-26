#!/usr/bin/env bash
# Shared ADB, IP banner & permission helpers for jio-stb-my-fork (Linux)

if [ -t 1 ]; then
    C_RESET='\033[0m'
    C_RED='\033[0;31m'
    C_GREEN='\033[0;32m'
    C_YELLOW='\033[1;33m'
    C_CYAN='\033[0;36m'
    C_MAGENTA='\033[0;35m'
    C_GRAY='\033[0;37m'
else
    C_RESET='' C_RED='' C_GREEN='' C_YELLOW='' C_CYAN='' C_MAGENTA='' C_GRAY=''
fi

resolve_fork_adb() {
    local fork_root="$1"
    local dry_run="${2:-0}"
    if [ -x "$fork_root/tools/platform-tools/adb" ]; then
        echo "$fork_root/tools/platform-tools/adb"
        return 0
    fi
    if command -v adb >/dev/null 2>&1; then
        command -v adb
        return 0
    fi
    if [ "$dry_run" -eq 1 ]; then
        echo "adb"
        return 0
    fi
    echo -e "${C_YELLOW}[*] ADB not found. Installing or downloading official Google platform-tools...${C_RESET}" >&2
    local tools_dir="$fork_root/tools"
    mkdir -p "$tools_dir"
    local zip_path="/tmp/platform-tools-linux.zip"
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL "https://dl.google.com/android/repository/platform-tools-latest-linux.zip" -o "$zip_path"
    elif command -v wget >/dev/null 2>&1; then
        wget -q "https://dl.google.com/android/repository/platform-tools-latest-linux.zip" -O "$zip_path"
    else
        echo -e "${C_RED}[ERROR] Please install android-tools / adb (or curl/wget + unzip).${C_RESET}" >&2
        return 1
    fi
    unzip -q -o "$zip_path" -d "$tools_dir"
    rm -f "$zip_path"
    chmod +x "$tools_dir/platform-tools/adb"
    echo "$tools_dir/platform-tools/adb"
}

get_local_subnet_prefix() {
    local ip=""
    if command -v ip >/dev/null 2>&1; then
        ip=$(ip -4 -o addr show scope global 2>/dev/null | awk '!/lo|docker|veth|br-|virbr|tun|tap|wg|tailscale|zt/ {split($4,a,"/"); print a[1]; exit}')
    elif command -v hostname >/dev/null 2>&1; then
        ip=$(hostname -I 2>/dev/null | awk '{print $1}')
    fi
    if [[ "$ip" =~ ^([0-9]+\.[0-9]+\.[0-9]+)\.[0-9]+$ ]]; then
        echo "${BASH_REMATCH[1]}"
    fi
}

new_random_stb_ip() {
    local prefix
    prefix="$(get_local_subnet_prefix)"
    if [ -z "$prefix" ]; then
        local oct3=$(( (RANDOM % 254) + 1 ))
        prefix="192.168.${oct3}"
    fi
    local host_oct=$(( (RANDOM % 150) + 101 ))
    echo "${prefix}.${host_oct}"
}

get_suggested_stb_ip() {
    local adb_exe="${1:-adb}"
    local fork_root="${2:-}"
    local found=""
    found=$("$adb_exe" devices 2>/dev/null | awk '/^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+:[0-9]+[[:space:]]+device$/ {split($1,a,":"); print a[1]; exit}' || true)
    if [ -n "$found" ]; then
        echo "$found"
        return 0
    fi
    if command -v ip >/dev/null 2>&1; then
        found=$(ip neigh show 2>/dev/null | grep -iE "f0:40:af|b0:2e:ba" | awk '{print $1; exit}' || true)
        if [ -n "$found" ]; then
            echo "$found"
            return 0
        fi
    fi
    if [ -n "$fork_root" ] && [ -f "$fork_root/Fk STB/.last_stb_ip" ]; then
        found=$(head -n1 "$fork_root/Fk STB/.last_stb_ip" | tr -d '\r\n ')
        if [[ "$found" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
            echo "$found"
            return 0
        fi
    fi
    local prefix
    prefix="$(get_local_subnet_prefix)"
    if [ -n "$prefix" ]; then
        echo "${prefix}.176"
    else
        echo "192.168.1.176"
    fi
}

show_remember_ip_banner() {
    local raw_ip="$1"
    local clean_ip="${raw_ip%%:*}"
    echo ""
    echo -e "${C_MAGENTA}===============================================================================${C_RESET}"
    echo -e "${C_YELLOW}  ____  _____ __  __ _____ __  __ ____  _____ ____    _____ _   _ ___ ____  ${C_RESET}"
    echo -e "${C_YELLOW} |  _ \| ____|  \/  | ____|  \/  | __ )| ____|  _ \  |_   _| | | |_ _/ ___| ${C_RESET}"
    echo -e "${C_YELLOW} | |_) |  _| | |\/| |  _| | |\/| |  _ \|  _| | |_) |   | | | |_| || |\___ \ ${C_RESET}"
    echo -e "${C_YELLOW} |  _ <| |___| |  | | |___| |  | | |_) | |___|  _ <    | | |  _  || | ___) |${C_RESET}"
    echo -e "${C_YELLOW} |_| \_\_____|_|  |_|_____|_|  |_|____/|_____|_| \_\   |_| |_| |_|___|____/ ${C_RESET}"
    echo ""
    printf "${C_GREEN}               >>>   STB_IP :  %-22s  <<<${C_RESET}\n" "$clean_ip"
    echo -e "${C_MAGENTA}===============================================================================${C_RESET}"
    echo -e "${C_CYAN}  [IMPORTANT] REMEMBER THIS IP FOR THIS SESSION / STB SETUP: ${clean_ip}${C_RESET}"
    echo ""
}

connect_fork_stb() {
    local adb_exe="$1"
    local stb_ip="${2:-}"
    local dry_run="${3:-0}"
    local fork_root="${4:-}"
    if [ "$dry_run" -eq 1 ]; then
        if [ -n "$stb_ip" ]; then
            [[ "$stb_ip" == *:* ]] && echo "$stb_ip" || echo "${stb_ip}:5555"
        else
            echo "192.168.1.176:5555"
        fi
        return 0
    fi
    if [ -z "$stb_ip" ]; then
        read -r -p "Enter Jio STB IP Address (leave blank if already connected): " stb_ip
        stb_ip="$(echo "$stb_ip" | tr -d '[:space:]')"
    fi
    local serial=""
    if [ -n "$stb_ip" ]; then
        local target
        [[ "$stb_ip" == *:* ]] && target="$stb_ip" || target="${stb_ip}:5555"
        "$adb_exe" connect "$target" >&2
        serial="$target"
    else
        serial=$("$adb_exe" devices 2>/dev/null | awk '$2=="device" {print $1; exit}')
        if [ -z "$serial" ]; then
            echo -e "${C_RED}[ERROR] No authorized ADB device found. Run ./UNLOCK_ADB.sh first or pass --ip <IP>.${C_RESET}" >&2
            return 1
        fi
    fi
    local state
    state=$("$adb_exe" -s "$serial" get-state 2>/dev/null | tr -d '\r\n ' || true)
    if [ "$state" != "device" ]; then
        echo -e "${C_RED}[ERROR] STB $serial is offline/unauthorized. Accept TV prompt or re-run ./UNLOCK_ADB.sh.${C_RESET}" >&2
        return 1
    fi
    if [ -n "$fork_root" ]; then
        local ip_only="${serial%%:*}"
        if [[ "$ip_only" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
            printf "%s" "$ip_only" > "$fork_root/Fk STB/.last_stb_ip" 2>/dev/null || true
        fi
    fi
    echo -e "${C_GREEN}[+] Connected to STB: $serial${C_RESET}" >&2
    echo "$serial"
}

invoke_fork_adb() {
    local adb_exe="$1"
    local serial="$2"
    local allow_fail="$3"
    local dry_run="$4"
    shift 4
    if [ "$dry_run" -eq 1 ]; then
        echo -e "${C_CYAN}[DRY-RUN] adb -s ${serial:-<STB_IP:5555>} $*${C_RESET}"
        return 0
    fi
    if [ "$allow_fail" -eq 1 ]; then
        "$adb_exe" -s "$serial" "$@" || true
    else
        "$adb_exe" -s "$serial" "$@"
    fi
}

install_single_apk() {
    local adb_exe="$1" serial="$2" apk_path="$3" pkg="$4" label="$5" dry_run="${6:-0}"
    if [ ! -f "$apk_path" ]; then
        echo -e "${C_YELLOW}[-] Missing APK, skipping: $apk_path${C_RESET}"
        return 1
    fi
    echo -e "${C_YELLOW}[+] Installing $label ($pkg)...${C_RESET}"
    if [ "$dry_run" -eq 1 ]; then
        echo -e "${C_CYAN}[DRY-RUN] adb -s $serial install -r -g \"$apk_path\"${C_RESET}"
        return 0
    fi
    local res=""
    res=$("$adb_exe" -s "$serial" install -r -g "$apk_path" 2>&1 || true)
    if [[ "$res" != *"Success"* ]]; then
        if [[ "$res" == *"INSTALL_FAILED_UPDATE_INCOMPATIBLE"* || "$res" == *"INSTALL_FAILED_VERSION_DOWNGRADE"* ]]; then
            echo -e "${C_YELLOW}    Signature/version conflict -> clean reinstalling $pkg...${C_RESET}"
            "$adb_exe" -s "$serial" uninstall "$pkg" >/dev/null 2>&1 || true
            res=$("$adb_exe" -s "$serial" install -g "$apk_path" 2>&1 || true)
            if [[ "$res" != *"Success"* ]]; then
                "$adb_exe" -s "$serial" install "$apk_path" >/dev/null 2>&1 || return 1
            fi
        else
            res=$("$adb_exe" -s "$serial" install -r "$apk_path" 2>&1 || true)
            if [[ "$res" != *"Success"* ]]; then
                echo -e "${C_RED}    [WARN] Failed to install $label: $res${C_RESET}"
                return 1
            fi
        fi
    fi
    return 0
}

install_split_apk_dir() {
    local adb_exe="$1" serial="$2" split_dir="$3" pkg="$4" label="$5" dry_run="${6:-0}"
    if [ ! -d "$split_dir" ]; then
        echo -e "${C_YELLOW}[-] Missing split APK folder, skipping: $split_dir${C_RESET}"
        return 1
    fi
    local apks=()
    while IFS= read -r -d '' f; do
        apks+=("$f")
    done < <(find "$split_dir" -maxdepth 1 -name "*.apk" -print0 | sort -z)
    if [ "${#apks[@]}" -eq 0 ]; then
        return 1
    fi
    echo -e "${C_YELLOW}[+] Installing split bundle $label (${#apks[@]} APKs)...${C_RESET}"
    if [ "$dry_run" -eq 1 ]; then
        echo -e "${C_CYAN}[DRY-RUN] adb -s $serial install-multiple -r -g (${#apks[@]} splits in $split_dir)${C_RESET}"
        return 0
    fi
    local res=""
    res=$("$adb_exe" -s "$serial" install-multiple -r -g "${apks[@]}" 2>&1 || true)
    if [[ "$res" != *"Success"* ]]; then
        if [[ "$res" == *"INSTALL_FAILED_UPDATE_INCOMPATIBLE"* || "$res" == *"INSTALL_FAILED_VERSION_DOWNGRADE"* ]]; then
            "$adb_exe" -s "$serial" uninstall "$pkg" >/dev/null 2>&1 || true
            res=$("$adb_exe" -s "$serial" install-multiple -g "${apks[@]}" 2>&1 || true)
        fi
        if [[ "$res" != *"Success"* ]]; then
            res=$("$adb_exe" -s "$serial" install-multiple -r "${apks[@]}" 2>&1 || true)
        fi
    fi
    [[ "$res" == *"Success"* ]]
}

grant_app_capabilities() {
    # Usage: grant_app_capabilities <adb> <serial> <pkg> "<perm1 perm2>" "<op1 op2>" <whitelist:0|1> <dry_run:0|1>
    local adb_exe="$1" serial="$2" pkg="$3" perms_str="${4:-}" ops_str="${5:-}" whitelist="${6:-1}" dry_run="${7:-0}"
    local cmd="pm unsuspend --user 0 $pkg 2>/dev/null || true; pm enable $pkg 2>/dev/null || true"
    local p op
    for p in $perms_str; do
        cmd="$cmd; pm grant $pkg $p 2>/dev/null || true"
    done
    for op in $ops_str; do
        cmd="$cmd; appops set $pkg $op allow 2>/dev/null || true"
    done
    if [ "$whitelist" -eq 1 ]; then
        cmd="$cmd; dumpsys deviceidle whitelist +$pkg 2>/dev/null || true; am set-standby-bucket $pkg active 2>/dev/null || true"
    fi
    invoke_fork_adb "$adb_exe" "$serial" 1 "$dry_run" shell "$cmd" >/dev/null
}
