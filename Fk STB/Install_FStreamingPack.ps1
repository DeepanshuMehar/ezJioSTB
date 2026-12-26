<#
.SYNOPSIS
Install_FStreamingPack - Installs CloudStream, VyseTV, SkyStream, VylaTV,
NetMirror, TizenTube Cobalt, JTV, and CastleTV with all runtime/storage/install permissions
and optional addon repository triggers.
#>
param(
    [Parameter(Mandatory = $false)]
    [string]$StbIp = "",

    [Parameter(Mandatory = $false)]
    [string[]]$RepoUrls = @(),

    [switch]$PermissionsOnly,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
$psDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$forkRoot = Split-Path -Parent $psDir
. (Join-Path $psDir "_common.ps1")

$adb = Resolve-ForkAdbPath -ForkRoot $forkRoot -DryRun:$DryRun
$serial = Connect-ForkStb -AdbExe $adb -StbIp $StbIp -DryRun:$DryRun
$streamDir = Join-Path $forkRoot "apks\streaming"

$apps = @(
    @{
        File = "CloudStream.apk"; Pkg = "com.lagradost.cloudstream3.prerelease"; Name = "CloudStream"
        Perms = @("android.permission.READ_EXTERNAL_STORAGE","android.permission.WRITE_EXTERNAL_STORAGE","android.permission.POST_NOTIFICATIONS")
        Ops   = @("MANAGE_EXTERNAL_STORAGE","REQUEST_INSTALL_PACKAGES","RUN_IN_BACKGROUND","RUN_ANY_IN_BACKGROUND")
    },
    @{
        File = "VyseTV.apk"; Pkg = "com.vyse.vyse_tv"; Name = "VyseTV"
        Perms = @("android.permission.RECORD_AUDIO","android.permission.CAMERA","android.permission.BLUETOOTH_CONNECT","android.permission.POST_NOTIFICATIONS")
        Ops   = @("REQUEST_INSTALL_PACKAGES","SYSTEM_ALERT_WINDOW","RUN_IN_BACKGROUND","RUN_ANY_IN_BACKGROUND")
    },
    @{
        File = "SkyStream.apk"; Pkg = "dev.akash.skystream"; Name = "SkyStream"
        Perms = @("android.permission.READ_EXTERNAL_STORAGE","android.permission.WRITE_EXTERNAL_STORAGE","android.permission.POST_NOTIFICATIONS")
        Ops   = @("MANAGE_EXTERNAL_STORAGE","REQUEST_INSTALL_PACKAGES","RUN_IN_BACKGROUND","RUN_ANY_IN_BACKGROUND")
    },
    @{
        File = "VylaTV.apk"; Pkg = "tv.vyla.app"; Name = "Vyla TV"
        Perms = @("android.permission.READ_EXTERNAL_STORAGE","android.permission.WRITE_EXTERNAL_STORAGE")
        Ops   = @("REQUEST_INSTALL_PACKAGES","RUN_IN_BACKGROUND")
    },
    @{
        File = "NetMirror.apk"; Pkg = "app.netmirror.newtv"; Name = "NetMirror"
        Perms = @()
        Ops   = @("RUN_IN_BACKGROUND")
    },
    @{
        File = "TizenTubeCobalt.apk"; Pkg = "io.gh.reisxd.tizentube.cobalt"; Name = "TizenTube Cobalt"
        Perms = @("android.permission.ACCESS_COARSE_LOCATION","android.permission.CAMERA","android.permission.RECORD_AUDIO","android.permission.WRITE_EXTERNAL_STORAGE")
        Ops   = @("REQUEST_INSTALL_PACKAGES","RUN_IN_BACKGROUND","RUN_ANY_IN_BACKGROUND")
    },
    @{
        File = "JTV.apk"; Pkg = "com.fenyx.jtv"; Name = "JTV"
        Perms = @("android.permission.WRITE_EXTERNAL_STORAGE","android.permission.READ_EXTERNAL_STORAGE")
        Ops   = @("REQUEST_INSTALL_PACKAGES","SYSTEM_ALERT_WINDOW","RUN_IN_BACKGROUND")
    },
    @{
        File = "CastleTV.apk"; Pkg = "com.gxnet.castle.indiatv"; Name = "Castle TV"
        Perms = @("android.permission.WRITE_EXTERNAL_STORAGE","android.permission.READ_EXTERNAL_STORAGE")
        Ops   = @("REQUEST_INSTALL_PACKAGES","RUN_IN_BACKGROUND")
    }
)

Write-Host "`n=== Installing Streaming Pack & Granting Permissions ===" -ForegroundColor Cyan
foreach ($a in $apps) {
    $apkPath = Join-Path $streamDir $a.File
    $ok = $true
    if (-not $PermissionsOnly) {
        if (Test-Path $apkPath) {
            $ok = Install-SingleApk -AdbExe $adb -Serial $serial -ApkPath $apkPath -Pkg $a.Pkg -Label $a.Name -DryRun:$DryRun
        } else {
            Write-Host "[-] Missing $($a.File), granting permissions if already installed..." -ForegroundColor DarkGray
        }
    }
    if ($ok) {
        Grant-AppCapabilities -AdbExe $adb -Serial $serial -Pkg $a.Pkg -RuntimePerms $a.Perms -AppOps $a.Ops -Whitelist -DryRun:$DryRun
    }
}

# Prepare storage directories used by SkyStream / CloudStream downloads
Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("shell", "mkdir -p /sdcard/Download /sdcard/Android/data/dev.akash.skystream/files/Download 2>/dev/null || true") -AllowFail -DryRun:$DryRun | Out-Null

# Optional extension repository integration from -RepoUrls or config\streaming_repos.txt
$repoFile = Join-Path $forkRoot "config\streaming_repos.txt"
$allRepos = @($RepoUrls)
if (Test-Path $repoFile) {
    $allRepos += @(Get-Content $repoFile | Where-Object { $_ -and ($_ -notmatch "^\s*#") -and ($_ -match "\S") } | ForEach-Object { $_.Trim() })
}

foreach ($rUrl in $allRepos) {
    $deep = if ($rUrl -match "^cloudstreamrepo://") { $rUrl } else { "cloudstreamrepo://$($rUrl -replace '^https?://','')" }
    Write-Host "[+] Sending CloudStream/SkyStream repo link: $deep" -ForegroundColor Yellow
    Invoke-ForkAdb -AdbExe $adb -Serial $serial -ArgsList @("shell", "am start -a android.intent.action.VIEW -d `"$deep`" -p com.lagradost.cloudstream3.prerelease >/dev/null 2>&1 || true") -AllowFail -DryRun:$DryRun | Out-Null
}

Write-Host "`n[OK] Streaming Pack installation and permissions complete!" -ForegroundColor Green
if ($allRepos.Count -eq 0) {
    Write-Host "    Tip: Add repo URLs to config\streaming_repos.txt or open Settings -> Extensions inside CloudStream / SkyStream." -ForegroundColor Gray
}
