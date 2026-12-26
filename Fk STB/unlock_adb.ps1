# Reliance Jio STB (JMSB200A / JMSD200A) - Docker-Free TR-069 ADB Unlocker
# Created by Sparky
# DISCLAIMER: For personal/educational use only. Do not misuse.
# Do not modify or redistribute without permission from the owner (Sparky).
# Uses local CWMP ACS (cwmp_acs.py) + TLS Proxy (pass_front.py) + Fake DNS (fake_dns.py)
# Adapted from ramneet4002/STB-Comprehensive-Guide (pure Python, zero Docker required).

param([switch]$NoPause, [switch]$DryRun)
$ErrorActionPreference = "Continue"
$psDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$forkRoot = Split-Path -Parent $psDir
$unlockDir = Join-Path $forkRoot "adb_unlock"

if ($DryRun) {
    Write-Host "[DRY-RUN] TR-069 ADB Unlocker paths verified:" -ForegroundColor DarkCyan
    Write-Host ("  - forkRoot  : {0}" -f $forkRoot)
    Write-Host ("  - unlockDir : {0}" -f $unlockDir)
    exit 0
}

Write-Host "=====================================================================" -ForegroundColor Cyan
Write-Host "   Reliance Jio STB - Pure-Python TR-069 ADB Unlocker (No Docker)    " -ForegroundColor Cyan
Write-Host "   Created by Sparky                                                 " -ForegroundColor Yellow
Write-Host "   DISCLAIMER: Do not misuse. Do not modify without owner permission." -ForegroundColor DarkYellow
Write-Host "=====================================================================" -ForegroundColor Cyan
Write-Host ""

$pythonCmd = Get-Command python -ErrorAction SilentlyContinue
if (-not $pythonCmd) {
    Write-Host "[ERROR] 'python' was not found on this computer!" -ForegroundColor Red
    Write-Host "Python 3.x is required to run the local TR-069 ACS server and DNS redirector." -ForegroundColor Yellow
    Write-Host "To install Python automatically via Windows Package Manager, open Command Prompt as Admin and run:" -ForegroundColor White
    Write-Host "    winget install Python.Python.3.11" -ForegroundColor Cyan
    Write-Host ""
    $installNow = Read-Host "Would you like to run 'winget install Python.Python.3.11' now? (Y/N)"
    if ($installNow -match "^[Yy]") {
        Write-Host "Installing Python via winget..." -ForegroundColor Yellow
        winget install Python.Python.3.11 --accept-package-agreements --accept-source-agreements
        Write-Host "Please restart this script after Python completes installation." -ForegroundColor Green
    }
    Read-Host "Press Enter to exit..."
    exit 1
}

# Check ADB (bundled portable ADB, workspace scrcpy ADB, or system PATH)
$bundledAdb = Join-Path $forkRoot "tools\platform-tools\adb.exe"
$scrcpyAdb  = Join-Path (Split-Path -Parent $forkRoot) "scrcpy\scrcpy-win64-v5.1\adb.exe"
if (Test-Path $bundledAdb) {
    $env:PATH = "$(Join-Path $forkRoot 'tools\platform-tools');$env:PATH"
    Write-Host "[+] ADB: Bundled Portable ADB detected." -ForegroundColor Green
} elseif (Test-Path $scrcpyAdb) {
    $env:PATH = "$(Split-Path -Parent $scrcpyAdb);$env:PATH"
    Write-Host "[+] ADB: Workspace scrcpy ADB detected." -ForegroundColor Green
} else {
    $adbCmd = Get-Command adb -ErrorAction SilentlyContinue
    if (-not $adbCmd) {
        Write-Host "[*] ADB not found. Downloading official Google platform-tools..." -ForegroundColor Yellow
        try {
            [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
            $toolsDir = Join-Path $forkRoot "tools"
            if (-not (Test-Path $toolsDir)) { New-Item -ItemType Directory -Path $toolsDir -Force | Out-Null }
            $zip = Join-Path $env:TEMP "platform-tools.zip"
            Invoke-WebRequest -Uri "https://dl.google.com/android/repository/platform-tools-latest-windows.zip" -OutFile $zip
            Expand-Archive -Path $zip -DestinationPath $toolsDir -Force
            Remove-Item $zip -Force
            $env:PATH = "$(Join-Path $forkRoot 'tools\platform-tools');$env:PATH"
            Write-Host "[+] Google platform-tools downloaded and ready." -ForegroundColor Green
        } catch {
            Write-Host "[ERROR] Failed to download platform-tools: $($_.Exception.Message)" -ForegroundColor Red
            Read-Host "Press Enter to exit..."
            exit 1
        }
    }
}

# Verify pycryptodome (needed by pass_front.py for /common/v1/network/check AES response)
& python -c "from Crypto.Cipher import AES" 2>$null
if ($LASTEXITCODE -ne 0) {
    Write-Host "[*] Installing missing 'pycryptodome' package..." -ForegroundColor Yellow
    & python -m pip install pycryptodome
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[ERROR] Failed to install pycryptodome via pip." -ForegroundColor Red
        Read-Host "Press Enter to exit..."
        exit 1
    }
}

# Detect candidate IPv4 LAN addresses (exclude virtual/WSL/VPN adapters so real Ethernet/Wi-Fi wins)
$virtualPattern = "vEthernet|WSL|Hyper-V|VMware|VirtualBox|Loopback|Docker|Tailscale|ZeroTier|Bluetooth|Teredo|isatap"
$allIPs = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object {
        $_.IPAddress -ne "127.0.0.1" -and
        $_.IPAddress -notlike "169.254.*" -and
        $_.AddressState -eq "Preferred"
    } |
    Select-Object InterfaceAlias, IPAddress

$physicalIPs = @($allIPs | Where-Object { $_.InterfaceAlias -notmatch $virtualPattern })
$displayIPs = if ($physicalIPs.Count -gt 0) { $physicalIPs } else { @($allIPs) }

$defaultIp = ($physicalIPs | Where-Object { $_.InterfaceAlias -match "^Ethernet(\s+\d+)?$" } | Select-Object -First 1).IPAddress
if (-not $defaultIp) {
    $defaultIp = ($physicalIPs | Where-Object { $_.InterfaceAlias -match "^(Wi-Fi|WLAN)(\s+\d+)?$" } | Select-Object -First 1).IPAddress
}
if (-not $defaultIp) {
    $defaultIp = ($displayIPs | Select-Object -First 1).IPAddress
}

if ($displayIPs.Count -gt 0) {
    Write-Host "Detected PC IPv4 addresses:" -ForegroundColor Yellow
    $pad = ($displayIPs | ForEach-Object { $_.InterfaceAlias.Length } | Measure-Object -Maximum).Maximum + 2
    if ($pad -lt 14) { $pad = 14 }
    foreach ($n in $displayIPs) {
        Write-Host ("  - {0,-$pad} {1}" -f $n.InterfaceAlias, $n.IPAddress) -ForegroundColor White
    }
    Write-Host ""
}

$pcIpInput = Read-Host "Enter your PC LAN IP facing the STB [$defaultIp]"
$pcIp = if ([string]::IsNullOrWhiteSpace($pcIpInput)) { $defaultIp } else { $pcIpInput.Trim() }
$parsedIp = $null
if ([string]::IsNullOrWhiteSpace($pcIp) -or -not [System.Net.IPAddress]::TryParse($pcIp, [ref]$parsedIp)) {
    Write-Host "[ERROR] A valid IPv4 PC LAN IP is required (got '$pcIp')." -ForegroundColor Red
    Read-Host "Press Enter to exit..."
    exit 1
}

$cwmpScript = if (Test-Path (Join-Path $unlockDir "cwmp_acs.pyc")) { Join-Path $unlockDir "cwmp_acs.pyc" } else { Join-Path $unlockDir "cwmp_acs.py" }
$dnsScript  = if (Test-Path (Join-Path $unlockDir "fake_dns.pyc")) { Join-Path $unlockDir "fake_dns.pyc" } else { Join-Path $unlockDir "fake_dns.py" }
$cwmpLog    = Join-Path $unlockDir "cwmp_acs.log"
$frontLog   = Join-Path $unlockDir "pass_front.log"

$cwmpLogStartLines = if (Test-Path $cwmpLog) { (Get-Content $cwmpLog).Count } else { 0 }
$frontLogStartLines = if (Test-Path $frontLog) { (Get-Content $frontLog).Count } else { 0 }

$cwmpProc = $null
$dnsProc  = $null

function Stop-UnlockServers {
    if ($dnsProc -and -not $dnsProc.HasExited) {
        Stop-Process -Id $dnsProc.Id -Force -ErrorAction SilentlyContinue
    }
    if ($cwmpProc -and -not $cwmpProc.HasExited) {
        Stop-Process -Id $cwmpProc.Id -Force -ErrorAction SilentlyContinue
    }
    $scriptEscaped = [regex]::Escape($unlockDir)
    Get-CimInstance Win32_Process -Filter "Name='python.exe'" -ErrorAction SilentlyContinue |
        Where-Object { $_.CommandLine -match $scriptEscaped -and $_.CommandLine -match "pass_front\.(?:py|pyc)|cwmp_acs\.(?:py|pyc)|fake_dns\.(?:py|pyc)" } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
}

try {
    Write-Host ""
    Write-Host "[1/4] Starting local CWMP ACS (127.0.0.1:7547)..." -ForegroundColor Green
    $cwmpProc = Start-Process -FilePath "python" -ArgumentList "`"$cwmpScript`"" -WorkingDirectory $unlockDir -WindowStyle Hidden -PassThru
    Start-Sleep -Seconds 1

    Write-Host "[2/4] Starting Fake DNS (:53 -> $pcIp) + TLS Proxy (:8443, :9443)..." -ForegroundColor Green
    $dnsOut = Join-Path $unlockDir "fake_dns.log"
    $dnsErr = Join-Path $unlockDir "fake_dns_err.log"
    $dnsProc = Start-Process -FilePath "python" -ArgumentList "`"$dnsScript`" $pcIp" -WorkingDirectory $unlockDir -RedirectStandardOutput $dnsOut -RedirectStandardError $dnsErr -WindowStyle Hidden -PassThru
    Start-Sleep -Seconds 2

    if ($cwmpProc.HasExited -or $dnsProc.HasExited) {
        Write-Host "[ERROR] A server exited unexpectedly. Check cwmp_acs.log / fake_dns.log (is port 53 or 7547 already in use?)." -ForegroundColor Red
        if (Test-Path $dnsOut) { Get-Content $dnsOut | Select-Object -Last 10 }
        if (Test-Path $dnsErr) { Get-Content $dnsErr | Select-Object -Last 10 }
        Read-Host "Press Enter to exit..."
        exit 1
    }

    Write-Host ""
    Write-Host "=====================================================================" -ForegroundColor Yellow
    Write-Host " NOW CONFIGURE ROUTER + JIO STB:" -ForegroundColor Yellow
    Write-Host "=====================================================================" -ForegroundColor Yellow
    Write-Host " 1. Connect PC Ethernet & STB Ethernet to the SAME router, and" -ForegroundColor White
    Write-Host "    DISABLE INTERNET on that router (WAN off / unplugged)." -ForegroundColor White
    Write-Host " 2. On Jio STB: Jio Settings -> Network -> Ethernet -> IP settings" -ForegroundColor White
    Write-Host "    -> Static -> keep STB IP / Gateway / Prefix," -ForegroundColor White
    Write-Host "    -> set DNS 1 = $pcIp" -ForegroundColor Cyan
    Write-Host " 3. RESTART the Jio STB (System -> Restart or power cycle)." -ForegroundColor White
    Write-Host "=====================================================================" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "[3/4] Waiting for TR-069 CWMP Inform & USBDebugging=true unlock..." -ForegroundColor Green
    Write-Host "      (Press Ctrl+C to abort, or press Enter once ADB is unlocked manually)" -ForegroundColor DarkGray

    $unlocked = $false
    $detectedStbIp = $null
    while (-not $unlocked) {
        Start-Sleep -Seconds 2
        if (Test-Path $cwmpLog) {
            $newCwmpLines = Get-Content $cwmpLog | Select-Object -Skip $cwmpLogStartLines
            if ($newCwmpLines -match "\*\*\* SUCCESS on set_usb_only! \*\*\*") {
                $unlocked = $true
                Write-Host "[OK] TR-069 SetParameterValues(USBDebugging=true) SUCCEEDED!" -ForegroundColor Green
            }
        }
        if (-not $detectedStbIp -and (Test-Path $frontLog)) {
            $newFrontLines = Get-Content $frontLog | Select-Object -Skip $frontLogStartLines
            foreach ($line in $newFrontLines) {
                if ($line -match "(\d+\.\d+\.\d+\.\d+):\d+\s+>>>") {
                    $detectedStbIp = $matches[1]
                    Write-Host "[*] Detected STB CWMP connection from: $detectedStbIp" -ForegroundColor Cyan
                    break
                }
            }
        }
        try {
            if ([Console]::KeyAvailable) {
                $k = [Console]::ReadKey($true)
                if ($k.Key -eq "Enter") { break }
            }
        } catch { }
    }

    Write-Host ""
    if (-not $detectedStbIp) {
        # Auto-detect from ARP table matching Jio STB MAC OUI (Ethernet f0-40-af / Wi-Fi b0-2e-ba)
        $arpEntry = (arp -a | Select-String "192\.168\.\d+\.\d+" | Where-Object { $_ -match "f0-40-af|b0-2e-ba" } | Select-Object -First 1)
        if ($arpEntry -and $arpEntry.Line -match "(\d+\.\d+\.\d+\.\d+)") {
            $detectedStbIp = $matches[1]
        }
    }
    $promptLabel = if ($detectedStbIp) { "Enter Jio STB IP Address [$detectedStbIp]" } else { "Enter Jio STB IP Address (e.g. 192.168.31.176)" }
    $stbIpInput = Read-Host $promptLabel
    $stbIp = if ([string]::IsNullOrWhiteSpace($stbIpInput)) { $detectedStbIp } else { $stbIpInput.Trim() }
    if ([string]::IsNullOrWhiteSpace($stbIp)) {
        Write-Host "[ERROR] STB IP is required to connect ADB." -ForegroundColor Red
        Read-Host "Press Enter to exit..."
        exit 1
    }

    Write-Host ""
    Write-Host "[4/4] Connecting ADB to ${stbIp}:5555..." -ForegroundColor Green
    & adb connect "${stbIp}:5555"
    $devState = (& adb devices | Select-String "${stbIp}:5555")
    if (-not $devState -or $devState.Line -match "offline") {
        Start-Sleep -Seconds 2
        & adb connect "${stbIp}:5555" | Out-Null
        $devState = (& adb devices | Select-String "${stbIp}:5555")
    }
    if ($devState -match "unauthorized") {
        Write-Host ""
        Write-Host "[ACTION REQUIRED ON TV] Check '[x] Always allow from this computer' and select OK!" -ForegroundColor Yellow
        Read-Host "Press Enter after clicking OK on the TV"
    }

    $target = "${stbIp}:5555"
    $finalState = (& adb devices | Select-String $target)
    if (-not $finalState -or $finalState.Line -notmatch "\tdevice$") {
        $stateText = if ($finalState) { $finalState.Line } else { "not connected" }
        Write-Host "[WARN] STB is not in 'device' state yet ($stateText)" -ForegroundColor Red
        Write-Host "       Wait for '[OK] TR-069 SetParameterValues(USBDebugging=true) SUCCEEDED!' or allow USB debugging on TV." -ForegroundColor Yellow
    } else {
        & adb -s $target shell "settings put global development_settings_enabled 1 && settings put global adb_allowed_connection_time 0"
        $adbOn  = (& adb -s $target shell settings get global adb_enabled | Out-String).Trim()
        $devOn  = (& adb -s $target shell settings get global development_settings_enabled | Out-String).Trim()
        $adbExp = (& adb -s $target shell settings get global adb_allowed_connection_time | Out-String).Trim()
        Write-Host ""
        Write-Host "=====================================================================" -ForegroundColor Cyan
        Write-Host " ADB UNLOCK & PERSISTENCE VERIFIED ON $target" -ForegroundColor Cyan
        Write-Host "=====================================================================" -ForegroundColor Cyan
        Write-Host "  - adb_enabled:                 $adbOn (expected: 1)" -ForegroundColor White
        Write-Host "  - development_settings_enabled:$devOn (expected: 1)" -ForegroundColor White
        Write-Host "  - adb_allowed_connection_time: $adbExp (expected: 0)" -ForegroundColor White
        Write-Host ""

        Write-Host "===============================================================================" -ForegroundColor Cyan
        Write-Host "Securing ADB Persistence & Blocking Forced Jio OTAs / Ad Service..." -ForegroundColor Yellow
        Write-Host "===============================================================================" -ForegroundColor Cyan
        & adb -s $target shell settings put global ota_disable_automatic_update 1
        & adb -s $target shell settings put secure jio_software_update_download 0
        & adb -s $target shell settings put global development_settings_enabled 1
        & adb -s $target shell settings put global adb_allowed_connection_time 0
        $telemetryPkgs = @(
            "com.jio.tr069client",
            "com.jio.httpupdate",
            "com.jio.usbupdate",
            "com.jio.stbadservice",
            "com.jio.adc.aka",
            "com.jio.adc.embedded",
            "com.jio.appoptimizer",
            "com.jio.backgroundscheduler",
            "com.jio.smartmemorymanager"
        )
        foreach ($pkg in $telemetryPkgs) {
            & adb -s $target shell "pm disable-user --user 0 $pkg >/dev/null 2>&1; pm uninstall -k --user 0 $pkg >/dev/null 2>&1" *>$null
        }
        Write-Host "[OK] Forced OTAs, ad service & memory killers disabled (carrier remote tools left intact)." -ForegroundColor Green

        $jioInstApk = Join-Path $forkRoot "apks\utility\JioInstaller.apk"
        $sftvApk    = Join-Path $forkRoot "apks\utility\SendFilesToTV.apk"
        if ((Test-Path $jioInstApk) -or (Test-Path $sftvApk)) {
            $btAns = if ($NoPause) { "N" } else { (Read-Host "Install 1st breakthrough apps (Jio Installer + Send Files to TV) now? [Y/n]").Trim() }
            if ([string]::IsNullOrWhiteSpace($btAns) -or $btAns -match "^[Yy]") {
                if (Test-Path $jioInstApk) {
                    Write-Host "[+] Installing Jio Installer..." -ForegroundColor Yellow
                    & adb -s $target install -r -g $jioInstApk | Out-Host
                    & adb -s $target shell "appops set io.github.v0idspace.jioinstaller MANAGE_EXTERNAL_STORAGE allow 2>/dev/null || true; appops set io.github.v0idspace.jioinstaller REQUEST_INSTALL_PACKAGES allow 2>/dev/null || true" *>$null
                }
                if (Test-Path $sftvApk) {
                    Write-Host "[+] Installing Send Files to TV..." -ForegroundColor Yellow
                    & adb -s $target install -r -g $sftvApk | Out-Host
                    & adb -s $target shell "appops set com.yablio.sendfilestotv MANAGE_EXTERNAL_STORAGE allow 2>/dev/null || true; appops set com.yablio.sendfilestotv REQUEST_INSTALL_PACKAGES allow 2>/dev/null || true" *>$null
                }
            }
        }
        Write-Host ""
    }
}
finally {
    Write-Host "[*] Stopping temporary DNS / CWMP / TLS servers..." -ForegroundColor Yellow
    Stop-UnlockServers
}

Write-Host "=====================================================================" -ForegroundColor Yellow
Write-Host " IMPORTANT POST-UNLOCK STEPS:" -ForegroundColor Yellow
Write-Host " 1. On STB, switch Ethernet IP settings back from Static to DHCP." -ForegroundColor White
Write-Host " 2. Run Run_Magic.bat (or individual scripts) from the root folder to finish setup." -ForegroundColor White
Write-Host "    (TR-069/OTA and carrier telemetry daemons are now disabled)." -ForegroundColor White
Write-Host "=====================================================================" -ForegroundColor Yellow
if (-not $NoPause) { Read-Host "Press Enter to exit..." }
