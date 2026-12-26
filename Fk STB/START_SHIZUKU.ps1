param(
    [Parameter(Mandatory = $false)]
    [string]$StbIp = "",

    [switch]$RandomIp,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
$psDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$forkRoot = Split-Path -Parent $psDir
. (Join-Path $psDir "_common.ps1")

$adb = Resolve-ForkAdbPath -ForkRoot $forkRoot -DryRun:$DryRun

if ([string]::IsNullOrWhiteSpace($StbIp)) {
    $suggested = Get-SuggestedStbIp -AdbExe $adb -ForkRoot $forkRoot
    $randomCandidate = New-RandomStbIp -ForkRoot $forkRoot
    if ($RandomIp -or $DryRun) {
        $StbIp = $randomCandidate
    } else {
        Write-Host ""
        Write-Host "=====================================================================" -ForegroundColor Cyan
        Write-Host "  SHIZUKU LAUNCHER - STB IP SELECTION                                " -ForegroundColor Cyan
        Write-Host "=====================================================================" -ForegroundColor Cyan
        Write-Host "  [S] Suggested STB IP : $suggested" -ForegroundColor Green
        Write-Host "  [R] Random IP        : $randomCandidate (press R again to re-roll)" -ForegroundColor Yellow
        Write-Host "  Or type your Jio STB IP directly." -ForegroundColor White
        $choice = (Read-Host "Choose [S] Suggested / [R] Random / or enter IP [S]").Trim()
        if ($choice -match "^[Rr]$") {
            $StbIp = New-RandomStbIp -ForkRoot $forkRoot
        } elseif ([string]::IsNullOrWhiteSpace($choice) -or $choice -match "^[Ss]$") {
            $StbIp = $suggested
        } else {
            $StbIp = $choice
        }
    }
}

Show-RememberIpBanner -IpAddress $StbIp

$target = Connect-ForkStb -AdbExe $adb -StbIp $StbIp -DryRun:$DryRun
$shizukuCmd = 'pm enable moe.shizuku.privileged.api >/dev/null 2>&1; dumpsys deviceidle whitelist +moe.shizuku.privileged.api >/dev/null 2>&1; apk=$(pm path moe.shizuku.privileged.api | head -n1 | cut -d: -f2); dir=$(dirname "$apk"); lib=$(find "$dir/lib" -name "libshizuku.so" 2>/dev/null | head -n1); if [ -z "$lib" ]; then echo "Shizuku binary not found"; exit 1; fi; "$lib" >/dev/null 2>&1 & sleep 2; ps -A | grep -E "shizuku_server|moe.shizuku"'
Invoke-ForkAdb -AdbExe $adb -Serial $target -ArgsList @("shell", $shizukuCmd) -AllowFail -DryRun:$DryRun | Out-Host
Write-Host "[OK] Shizuku Server launch sequence completed for $target." -ForegroundColor Green
