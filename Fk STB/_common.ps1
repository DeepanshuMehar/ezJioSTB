# Shared ADB & permission helpers for jio-stb-my-fork

function Resolve-ForkAdbPath {
    param([string]$ForkRoot, [switch]$DryRun)
    $parentDir = Split-Path -Parent $ForkRoot
    $candidates = @(
        (Join-Path $ForkRoot "tools\platform-tools\adb.exe"),
        (Join-Path $parentDir "scrcpy\scrcpy-win64-v5.1\adb.exe")
    )
    foreach ($c in $candidates) {
        if (Test-Path $c) { return $c }
    }
    $cmd = Get-Command adb -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    if ($DryRun) { return "adb" }

    Write-Host "[*] ADB not found. Downloading official Google platform-tools..." -ForegroundColor Yellow
    $toolsDir = Join-Path $ForkRoot "tools"
    New-Item -ItemType Directory -Path $toolsDir -Force | Out-Null
    $zip = Join-Path $env:TEMP "platform-tools.zip"
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri "https://dl.google.com/android/repository/platform-tools-latest-windows.zip" -OutFile $zip
    Expand-Archive -Path $zip -DestinationPath $toolsDir -Force
    Remove-Item $zip -Force
    return (Join-Path $toolsDir "platform-tools\adb.exe")
}

function Get-LocalSubnetPrefix {
    try {
        $virtualPattern = "vEthernet|WSL|Hyper-V|VMware|VirtualBox|Loopback|Docker|Tailscale|ZeroTier|Bluetooth|Teredo|isatap"
        $ipObj = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
            Where-Object {
                $_.IPAddress -ne "127.0.0.1" -and
                $_.IPAddress -notlike "169.254.*" -and
                $_.AddressState -eq "Preferred" -and
                $_.InterfaceAlias -notmatch $virtualPattern
            } |
            Select-Object -First 1
        if ($ipObj -and $ipObj.IPAddress -match "^(\d+\.\d+\.\d+)\.\d+$") {
            return $matches[1]
        }
    } catch { }
    return ""
}

function New-RandomStbIp {
    param([string]$ForkRoot = "")
    $prefix = Get-LocalSubnetPrefix
    if ([string]::IsNullOrWhiteSpace($prefix)) {
        $oct3 = Get-Random -Minimum 1 -Maximum 255
        $prefix = "192.168.$oct3"
    }
    $hostOct = Get-Random -Minimum 101 -Maximum 251
    return "$prefix.$hostOct"
}

function Get-SuggestedStbIp {
    param([string]$AdbExe = "adb", [string]$ForkRoot = "")
    try {
        $devs = @(& $AdbExe devices 2>$null | ForEach-Object { if ($_ -match "^(\d+\.\d+\.\d+\.\d+):\d+\s+device$") { $matches[1] } })
        if ($devs.Count -gt 0) { return $devs[0] }
    } catch { }
    try {
        $arpEntry = (arp -a 2>$null | Select-String "\d+\.\d+\.\d+\.\d+" | Where-Object { $_ -match "f0-40-af|b0-2e-ba" } | Select-Object -First 1)
        if ($arpEntry -and $arpEntry.Line -match "(\d+\.\d+\.\d+\.\d+)") {
            return $matches[1]
        }
    } catch { }
    if ($ForkRoot) {
        $lastFile = Join-Path $ForkRoot "Fk STB\.last_stb_ip"
        if (Test-Path $lastFile) {
            $saved = (Get-Content $lastFile -ErrorAction SilentlyContinue | Select-Object -First 1).Trim()
            if ($saved -match "^\d+\.\d+\.\d+\.\d+$") { return $saved }
        }
    }
    $prefix = Get-LocalSubnetPrefix
    if ($prefix) { return "$prefix.176" }
    return "192.168.1.176"
}

function Show-RememberIpBanner {
    param([Parameter(Mandatory = $true)][string]$IpAddress)
    $cleanIp = ($IpAddress -replace ":\d+$", "").Trim()
    Write-Host ""
    Write-Host "===============================================================================" -ForegroundColor Magenta
    Write-Host "  ____  _____ __  __ _____ __  __ ____  _____ ____    _____ _   _ ___ ____  " -ForegroundColor Yellow
    Write-Host " |  _ \| ____|  \/  | ____|  \/  | __ )| ____|  _ \  |_   _| | | |_ _/ ___| " -ForegroundColor Yellow
    Write-Host " | |_) |  _| | |\/| |  _| | |\/| |  _ \|  _| | |_) |   | | | |_| || |\___ \ " -ForegroundColor Yellow
    Write-Host " |  _ <| |___| |  | | |___| |  | | |_) | |___|  _ <    | | |  _  || | ___) |" -ForegroundColor Yellow
    Write-Host " |_| \_\_____|_|  |_|_____|_|  |_|____/|_____|_| \_\   |_| |_| |_|___|____/ " -ForegroundColor Yellow
    Write-Host ""
    Write-Host ("               >>>   STB_IP :  {0,-22}  <<<" -f $cleanIp) -ForegroundColor Green
    Write-Host "===============================================================================" -ForegroundColor Magenta
    Write-Host "  [IMPORTANT] REMEMBER THIS IP FOR THIS SESSION / STB SETUP: $cleanIp" -ForegroundColor Cyan
    Write-Host ""
}

function Connect-ForkStb {
    param([string]$AdbExe, [string]$StbIp, [switch]$DryRun)
    if ($DryRun) {
        return $(if ($StbIp) { if ($StbIp -match ":") { $StbIp } else { "${StbIp}:5555" } } else { "192.168.1.176:5555" })
    }
    if ([string]::IsNullOrWhiteSpace($StbIp)) {
        $StbIp = (Read-Host "Enter Jio STB IP Address (leave blank if already connected)").Trim()
    }
    $serial = ""
    if (-not [string]::IsNullOrWhiteSpace($StbIp)) {
        $target = if ($StbIp -match ":") { $StbIp } else { "${StbIp}:5555" }
        & $AdbExe connect $target | Out-Host
        $serial = $target
    } else {
        $devs = @(& $AdbExe devices 2>$null | ForEach-Object { if ($_ -match "^([^\s]+)\s+device$") { $matches[1] } })
        if ($devs.Count -eq 0) { throw "No authorized ADB device found. Run UNLOCK_ADB.bat first or pass -StbIp <IP>." }
        $serial = $devs[0]
    }
    $state = (& $AdbExe -s $serial get-state 2>$null | Out-String).Trim()
    if ($state -ne "device") {
        throw "STB $serial is offline/unauthorized. Accept the TV prompt or re-run UNLOCK_ADB.bat."
    }
    try {
        $ipOnly = ($serial -replace ":\d+$", "").Trim()
        if ($ipOnly -match "^\d+\.\d+\.\d+\.\d+$") {
            Set-Content -Path (Join-Path $PSScriptRoot ".last_stb_ip") -Value $ipOnly -NoNewline -ErrorAction SilentlyContinue
        }
    } catch { }
    Write-Host "[+] Connected to STB: $serial" -ForegroundColor Green
    return $serial
}

function Invoke-ForkAdb {
    param([string]$AdbExe, [string]$Serial, [string[]]$ArgsList, [switch]$AllowFail, [switch]$DryRun)
    if ($DryRun) {
        $s = if ($Serial) { $Serial } else { "<STB_IP:5555>" }
        Write-Host ("[DRY-RUN] adb -s {0} {1}" -f $s, ($ArgsList -join " ")) -ForegroundColor DarkCyan
        return ""
    }
    $fullArgs = if ($Serial) { @("-s", $Serial) + $ArgsList } else { $ArgsList }
    $prev = $ErrorActionPreference
    if ($AllowFail) { $ErrorActionPreference = "Continue" }
    $out = & $AdbExe @fullArgs 2>&1
    $rc = $LASTEXITCODE
    $ErrorActionPreference = $prev
    if (-not $AllowFail -and $rc -ne 0) {
        throw "ADB failed (exit $rc): $($ArgsList -join ' ')`n$($out -join "`n")"
    }
    return ($out -join "`n")
}

function Install-SingleApk {
    param([string]$AdbExe, [string]$Serial, [string]$ApkPath, [string]$Pkg, [string]$Label, [switch]$DryRun)
    if (-not (Test-Path $ApkPath)) {
        Write-Host "[-] Missing APK, skipping: $ApkPath" -ForegroundColor DarkYellow
        return $false
    }
    Write-Host "[+] Installing $Label ($Pkg)..." -ForegroundColor Yellow
    if ($DryRun) {
        Write-Host "[DRY-RUN] adb install -r -g `"$ApkPath`"" -ForegroundColor DarkCyan
        return $true
    }
    $res = Invoke-ForkAdb -AdbExe $AdbExe -Serial $Serial -ArgsList @("install", "-r", "-g", $ApkPath) -AllowFail
    if ($res -notmatch "Success") {
        if ($res -match "INSTALL_FAILED_UPDATE_INCOMPATIBLE|INSTALL_FAILED_VERSION_DOWNGRADE") {
            Write-Host "    Signature/version conflict -> clean reinstalling $Pkg..." -ForegroundColor DarkYellow
            Invoke-ForkAdb -AdbExe $AdbExe -Serial $Serial -ArgsList @("uninstall", $Pkg) -AllowFail | Out-Null
            $res2 = Invoke-ForkAdb -AdbExe $AdbExe -Serial $Serial -ArgsList @("install", "-g", $ApkPath) -AllowFail
            if ($res2 -notmatch "Success") {
                Invoke-ForkAdb -AdbExe $AdbExe -Serial $Serial -ArgsList @("install", $ApkPath) | Out-Null
            }
        } else {
            $res3 = Invoke-ForkAdb -AdbExe $AdbExe -Serial $Serial -ArgsList @("install", "-r", $ApkPath) -AllowFail
            if ($res3 -notmatch "Success") {
                Write-Host "    [WARN] Failed to install $Label`: $res3" -ForegroundColor Red
                return $false
            }
        }
    }
    return $true
}

function Install-SplitApkDir {
    param([string]$AdbExe, [string]$Serial, [string]$SplitDir, [string]$Pkg, [string]$Label, [switch]$DryRun)
    if (-not (Test-Path $SplitDir)) {
        Write-Host "[-] Missing split APK folder, skipping: $SplitDir" -ForegroundColor DarkYellow
        return $false
    }
    $apks = @(Get-ChildItem $SplitDir -Filter "*.apk" | Sort-Object Name | ForEach-Object { $_.FullName })
    if ($apks.Count -eq 0) { return $false }
    Write-Host "[+] Installing split bundle $Label ($($apks.Count) APKs)..." -ForegroundColor Yellow
    if ($DryRun) {
        Write-Host "[DRY-RUN] adb install-multiple -r -g ($($apks.Count) splits in $SplitDir)" -ForegroundColor DarkCyan
        return $true
    }
    $res = Invoke-ForkAdb -AdbExe $AdbExe -Serial $Serial -ArgsList (@("install-multiple", "-r", "-g") + $apks) -AllowFail
    if ($res -notmatch "Success") {
        if ($res -match "INSTALL_FAILED_UPDATE_INCOMPATIBLE|INSTALL_FAILED_VERSION_DOWNGRADE") {
            Invoke-ForkAdb -AdbExe $AdbExe -Serial $Serial -ArgsList @("uninstall", $Pkg) -AllowFail | Out-Null
            $res = Invoke-ForkAdb -AdbExe $AdbExe -Serial $Serial -ArgsList (@("install-multiple", "-g") + $apks) -AllowFail
        }
        if ($res -notmatch "Success") {
            $res = Invoke-ForkAdb -AdbExe $AdbExe -Serial $Serial -ArgsList (@("install-multiple", "-r") + $apks) -AllowFail
        }
    }
    return ($res -match "Success")
}

function Grant-AppCapabilities {
    param(
        [string]$AdbExe,
        [string]$Serial,
        [string]$Pkg,
        [string[]]$RuntimePerms = @(),
        [string[]]$AppOps = @(),
        [switch]$Whitelist,
        [switch]$DryRun
    )
    $cmds = @(
        "pm unsuspend --user 0 $Pkg 2>/dev/null || true",
        "pm enable $Pkg 2>/dev/null || true"
    )
    foreach ($p in $RuntimePerms) {
        $cmds += "pm grant $Pkg $p 2>/dev/null || true"
    }
    foreach ($op in $AppOps) {
        $cmds += "appops set $Pkg $op allow 2>/dev/null || true"
    }
    if ($Whitelist) {
        $cmds += "dumpsys deviceidle whitelist +$Pkg 2>/dev/null || true"
        $cmds += "am set-standby-bucket $Pkg active 2>/dev/null || true"
    }
    Invoke-ForkAdb -AdbExe $AdbExe -Serial $Serial -ArgsList @("shell", ($cmds -join "; ")) -AllowFail -DryRun:$DryRun | Out-Null
}
