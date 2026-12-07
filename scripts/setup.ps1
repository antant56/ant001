# One-click setup script for Redmi Note 10 Pro Android Emulator on Windows 10/11
[CmdletBinding()]
param(
    [string]$SdkRoot,
    [string]$AvdHome,
    [int]$ApiLevel = 0,
    [string]$ImageVariant,
    [int]$RamMB = 0,
    [int]$CpuCores = 0,
    [int]$StorageGB = 0,
    [switch]$ForceRecreate,
    [switch]$SkipHypervisorCheck
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')

Add-Type -AssemblyName System.IO.Compression.FileSystem

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "  ติดตั้งชุดจำลอง Xiaomi Redmi Note 10 Pro (Android Emulator)" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan

# Step 1: OS, Disk space, and Settings
Write-Step "1/8 ตรวจสอบระบบและค่าคอนฟิก..."
if (-not [Environment]::Is64BitOperatingSystem) {
    throw "ระบบปฏิบัติการต้องเป็น Windows 10/11 64-bit เท่านั้น"
}

$settings = Get-ProjectSettings
if (-not [string]::IsNullOrWhiteSpace($SdkRoot)) { $settings.SdkRoot = $SdkRoot }
if (-not [string]::IsNullOrWhiteSpace($AvdHome)) { $settings.AvdHome = $AvdHome }
if ($ApiLevel -gt 0) { $settings.ApiLevel = $ApiLevel }
if (-not [string]::IsNullOrWhiteSpace($ImageVariant)) { $settings.ImageVariant = $ImageVariant }
if ($RamMB -gt 0) { $settings.RamMB = $RamMB }
if ($CpuCores -gt 0) { $settings.CpuCores = $CpuCores }
if ($StorageGB -gt 0) { $settings.StorageGB = $StorageGB }

$resolvedSdkRoot = Resolve-SdkRoot -Settings $settings
$resolvedAvdHome = Resolve-AvdHome -Settings $settings
$settings.SdkRoot = $resolvedSdkRoot
$settings.AvdHome = $resolvedAvdHome
Save-ProjectSettings -Settings $settings

if (-not (Test-IsAsciiPath $resolvedSdkRoot) -or -not (Test-IsAsciiPath $resolvedAvdHome)) {
    throw "SdkRoot ($resolvedSdkRoot) และ AvdHome ($resolvedAvdHome) ต้องเป็น path ภาษาอังกฤษเท่านั้น"
}

try {
    $driveLetter = ($resolvedSdkRoot -split ':')[0]
    $psDrive = Get-PSDrive -Name $driveLetter -ErrorAction Stop
    $freeGB = [math]::Round($psDrive.Free / 1GB, 1)
    Write-Info "ไดรฟ์ ${driveLetter}: มีพื้นที่ว่าง $freeGB GB (SDK: $resolvedSdkRoot)"
    if ($freeGB -lt 12) {
        Write-Warn "พื้นที่ว่างเหลือน้อย ($freeGB GB) แนะนำให้มีอย่างน้อย 15 GB"
    }
} catch {
}

New-Item -ItemType Directory -Path $resolvedSdkRoot -Force | Out-Null
New-Item -ItemType Directory -Path $resolvedAvdHome -Force | Out-Null

# Step 2: Check / Install JDK 17+
Write-Step "2/8 ตรวจสอบ Java Development Kit (JDK 17+)..."
$javaHome = Find-JavaHome
if ($null -eq $javaHome) {
    Write-Info "ยังไม่พบ JDK 17+ กำลังติดตั้งให้โดยอัตโนมัติ..."
    $wingetCmd = Get-Command 'winget.exe' -ErrorAction SilentlyContinue
    if ($null -ne $wingetCmd) {
        foreach ($pkgId in @('Microsoft.OpenJDK.17', 'EclipseAdoptium.Temurin.17.JDK')) {
            Write-Info "ลองติดตั้ง $pkgId ผ่าน winget..."
            $oldEap = $ErrorActionPreference
            try {
                $ErrorActionPreference = 'Continue'
                & $wingetCmd.Source install --exact --id $pkgId --source winget --accept-source-agreements --accept-package-agreements
            } catch {
            } finally {
                $ErrorActionPreference = $oldEap
            }
            $javaHome = Find-JavaHome
            if ($null -ne $javaHome) { break }
        }
    }

    if ($null -eq $javaHome) {
        Write-Info "กำลังดาวน์โหลด Portable Eclipse Temurin JDK 17 (ไม่ต้องใช้สิทธิ์ Admin)..."
        $jdkParent = Split-Path -Parent $resolvedSdkRoot
        if ([string]::IsNullOrWhiteSpace($jdkParent)) { $jdkParent = 'C:\Android' }
        $jdkTarget = Join-Path $jdkParent 'jdk-17'
        $jdkZip = Join-Path $env:TEMP 'temurin-jdk17-win-x64.zip'
        $jdkExtract = Join-Path $env:TEMP ("jdk17_extract_" + [guid]::NewGuid().ToString('N'))
        $jdkUrl = 'https://api.adoptium.net/v3/binary/latest/17/ga/windows/x64/jdk/hotspot/normal/eclipse?project=jdk'
        try {
            Invoke-WebRequest -Uri $jdkUrl -OutFile $jdkZip -UseBasicParsing -TimeoutSec 300
            New-Item -ItemType Directory -Path $jdkExtract -Force | Out-Null
            [System.IO.Compression.ZipFile]::ExtractToDirectory($jdkZip, $jdkExtract)
            $innerDir = Get-ChildItem -Path $jdkExtract -Directory | Select-Object -First 1
            if ($null -eq $innerDir) {
                throw "ไฟล์ ZIP ของ JDK 17 ไม่สมบูรณ์"
            }
            if (Test-Path $jdkTarget) {
                Remove-Item -Path $jdkTarget -Recurse -Force
            }
            New-Item -ItemType Directory -Path $jdkParent -Force | Out-Null
            Move-Item -Path $innerDir.FullName -Destination $jdkTarget -Force
            $javaHome = $jdkTarget
        } finally {
            Remove-Item -Path $jdkZip -Force -ErrorAction SilentlyContinue
            Remove-Item -Path $jdkExtract -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

if ($null -eq $javaHome) {
    throw "ไม่สามารถติดตั้ง JDK 17 ได้ กรุณาติดตั้ง Microsoft OpenJDK 17 หรือ Eclipse Temurin 17 แล้วลองใหม่อีกครั้ง"
}
Write-Ok "พร้อมใช้งาน JDK ที่ $javaHome"

# Step 3: Download & Install Android Command-Line Tools
Write-Step "3/8 ตรวจสอบ Android Command-Line Tools..."
$cmdlineLatestDir = Join-Path (Join-Path $resolvedSdkRoot 'cmdline-tools') 'latest'
$sdkManagerBat = Join-Path (Join-Path $cmdlineLatestDir 'bin') 'sdkmanager.bat'
if (-not (Test-Path $sdkManagerBat)) {
    $urls = Resolve-CmdlineToolsUrls
    $zipPath = Join-Path $env:TEMP 'android-commandlinetools-win.zip'
    $extractTemp = Join-Path $env:TEMP ("cmdline_extract_" + [guid]::NewGuid().ToString('N'))
    $downloaded = $false
    try {
        foreach ($u in $urls) {
            Write-Info "กำลังดาวน์โหลด Command-Line Tools จาก $u ..."
            try {
                Invoke-WebRequest -Uri $u -OutFile $zipPath -UseBasicParsing -TimeoutSec 300
                if ((Test-Path $zipPath) -and ((Get-Item $zipPath).Length -gt 10MB)) {
                    $downloaded = $true
                    break
                }
            } catch {
                Write-Warn "ดาวน์โหลดจาก $u ไม่สำเร็จ กำลังลองลิงก์สำรอง..."
            }
        }
        if (-not $downloaded) {
            throw "ไม่สามารถดาวน์โหลด Android Command-Line Tools ได้ กรุณาตรวจสอบการเชื่อมต่ออินเทอร์เน็ต"
        }

        New-Item -ItemType Directory -Path $extractTemp -Force | Out-Null
        [System.IO.Compression.ZipFile]::ExtractToDirectory($zipPath, $extractTemp)

        $sourceToolsDir = Join-Path $extractTemp 'cmdline-tools'
        if (-not (Test-Path $sourceToolsDir)) {
            $sourceToolsDir = $extractTemp
        }
        $cmdlineParent = Join-Path $resolvedSdkRoot 'cmdline-tools'
        New-Item -ItemType Directory -Path $cmdlineParent -Force | Out-Null
        if (Test-Path $cmdlineLatestDir) {
            Remove-Item -Path $cmdlineLatestDir -Recurse -Force
        }
        New-Item -ItemType Directory -Path $cmdlineLatestDir -Force | Out-Null
        Copy-Item -Path (Join-Path $sourceToolsDir '*') -Destination $cmdlineLatestDir -Recurse -Force
    } finally {
        Remove-Item -Path $zipPath -Force -ErrorAction SilentlyContinue
        Remove-Item -Path $extractTemp -Recurse -Force -ErrorAction SilentlyContinue
    }
}
if (-not (Test-Path $sdkManagerBat)) {
    throw "ติดตั้ง Command-Line Tools ไม่สำเร็จ (ไม่พบ $sdkManagerBat)"
}
Write-Ok "Command-Line Tools พร้อมใช้งาน"

# Step 4: Set Environment Variables
Write-Step "4/8 ตั้งค่า Environment Variables (ANDROID_HOME, ANDROID_AVD_HOME, PATH)..."
Ensure-AndroidEnvVars -SdkRoot $resolvedSdkRoot -AvdHome $resolvedAvdHome -JavaHome $javaHome -PersistUserEnv
Write-Ok "ตั้งค่า Environment Variables เรียบร้อย"

# Step 5: Install SDK packages + System Image
$apiLevelVal = [int]$settings.ApiLevel
$variantVal = [string]$settings.ImageVariant
$abiVal = [string]$settings.Abi
$platformPkg = "platforms;android-$apiLevelVal"
$sysImagePkg = "system-images;android-$apiLevelVal;$variantVal;$abiVal"

Write-Step "5/8 ดาวน์โหลด Android SDK, Emulator และระบบ Android $apiLevelVal ($variantVal)..."
Write-Info "ขั้นตอนนี้ดาวน์โหลดไฟล์ประมาณ 2-3 GB ในครั้งแรก กรุณารอสักครู่..."
Invoke-SdkManagerWithLicenses -SdkRoot $resolvedSdkRoot -Packages @(
    'platform-tools',
    'emulator',
    $platformPkg,
    $sysImagePkg
)
Write-Ok "ติดตั้ง Android SDK และ System Image เรียบร้อย"

# Step 6: Prepare AVD Manager and work around missing optional devices.xml in some system images
Write-Step "6/8 ตรวจสอบความพร้อมก่อนสร้างเครื่อง Redmi Note 10 Pro..."
$avdManagerBat = Join-Path (Join-Path $cmdlineLatestDir 'bin') 'avdmanager.bat'
if (-not (Test-Path $avdManagerBat)) {
    throw "ไม่พบ avdmanager.bat ที่ $avdManagerBat"
}

$sysImageDevicesXml = Join-Path (Join-Path (Join-Path (Join-Path $resolvedSdkRoot 'system-images') "android-$apiLevelVal") $variantVal) (Join-Path $abiVal 'devices.xml')
$avdName = [string]$settings.AvdName
$avdDir = Join-Path $resolvedAvdHome "$avdName.avd"

function New-RedmiAvd {
    param([string]$AvdMgr, [string]$Name, [string]$Pkg)

    $deviceFlag = $null
    $oldEap = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $devList = & $AvdMgr list device -c 2>&1 | ForEach-Object { $_.ToString().Trim() }
        foreach ($preferred in @('pixel_6', 'pixel_5', 'pixel_7', 'medium_phone', 'pixel_4')) {
            if ($devList -contains $preferred) {
                $deviceFlag = $preferred
                break
            }
        }
    } catch {
    } finally {
        $ErrorActionPreference = $oldEap
    }

    $noFile = Join-Path $env:TEMP ("avd_no_" + [guid]::NewGuid().ToString('N') + ".txt")
    $outFile = Join-Path $env:TEMP ("avd_out_" + [guid]::NewGuid().ToString('N') + ".txt")
    $errFile = Join-Path $env:TEMP ("avd_err_" + [guid]::NewGuid().ToString('N') + ".txt")
    try {
        Write-Utf8NoBomFile -Path $noFile -Content ("no`r`nno`r`n") -UseCrLf
        $extraDev = if (-not [string]::IsNullOrWhiteSpace($deviceFlag)) { "--device `"$deviceFlag`"" } else { "" }
        $cmdLine = "/d /s /c `"`"$AvdMgr`" create avd --force --name `"$Name`" --package `"$Pkg`" $extraDev`""
        $proc = Start-Process -FilePath 'cmd.exe' -ArgumentList $cmdLine -RedirectStandardInput $noFile -RedirectStandardOutput $outFile -RedirectStandardError $errFile -NoNewWindow -Wait -PassThru
        $outText = if (Test-Path $outFile) { [System.IO.File]::ReadAllText($outFile, [System.Text.Encoding]::UTF8) } else { '' }
        $errText = if (Test-Path $errFile) { [System.IO.File]::ReadAllText($errFile, [System.Text.Encoding]::UTF8) } else { '' }
        return [PSCustomObject]@{
            ExitCode = $proc.ExitCode
            Output   = ($outText + "`n" + $errText).Trim()
        }
    } finally {
        Remove-Item -Path $noFile -Force -ErrorAction SilentlyContinue
        Remove-Item -Path $outFile -Force -ErrorAction SilentlyContinue
        Remove-Item -Path $errFile -Force -ErrorAction SilentlyContinue
    }
}

# Step 7: Create AVD and apply Redmi Note 10 Pro profile + skin
Write-Step "7/8 สร้างเครื่องจำลอง $avdName และตั้งค่าสเปก Redmi Note 10 Pro..."
if ($ForceRecreate -or -not (Test-Path $avdDir)) {
    $res = New-RedmiAvd -AvdMgr $avdManagerBat -Name $avdName -Pkg $sysImagePkg
    if ($res.ExitCode -ne 0 -and $res.Output -match 'Could not load devices') {
        Write-Warn "พบปัญหาไฟล์ devices.xml ว่างใน System Image กำลังสร้างไฟล์ stub และลองใหม่..."
        $stubXml = @"
<?xml version="1.0" encoding="UTF-8"?>
<d:devices xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:d="http://schemas.android.com/sdk/devices/7"/>
"@
        Write-Utf8NoBomFile -Path $sysImageDevicesXml -Content ($stubXml + "`n")
        $res = New-RedmiAvd -AvdMgr $avdManagerBat -Name $avdName -Pkg $sysImagePkg
    }
    if ($res.ExitCode -ne 0) {
        throw "สร้าง AVD ไม่สำเร็จ (รหัส $($res.ExitCode)): $($res.Output)"
    }
} else {
    Write-Info "พบ AVD '$avdName' อยู่แล้ว กำลังอัปเดตสเปกและ Skin ล่าสุด..."
}

& (Join-Path $PSScriptRoot 'configure-avd.ps1') -SdkRoot $resolvedSdkRoot -AvdHome $resolvedAvdHome -AvdName $avdName

# Step 8: Check Hardware Acceleration
Write-Step "8/8 ตรวจสอบตัวเร่งความเร็ว Hardware Acceleration..."
if (-not $SkipHypervisorCheck) {
    $accel = Get-EmulatorAccelStatus -SdkRoot $resolvedSdkRoot
    if ($accel.Available) {
        Write-Ok "Hardware Acceleration พร้อมใช้งาน:"
        Write-Info ($accel.Output -replace "`n", "`n       ")
    } else {
        Write-Warn "Hardware Acceleration ยังไม่เปิดใช้งาน:"
        Write-Info ($accel.Output -replace "`n", "`n       ")
        Write-Host ""
        $ans = Read-Host "ต้องการเปิดใช้งานตัวเร่งความเร็ว Hardware Acceleration ตอนนี้เลยหรือไม่? (Y/N)"
        if ($ans -match '^(y|yes)$') {
            & (Join-Path $PSScriptRoot 'enable-hypervisor.ps1') -Mode auto
        } else {
            Write-Warn "คุณสามารถเปิดภายหลังได้จาก 4-Toolbox.bat -> [9] เปิดใช้ Hardware Acceleration"
        }
    }
}

Write-Host ""
Write-Host "============================================================" -ForegroundColor Green
Write-Host "  ติดตั้ง Redmi Note 10 Pro Emulator เสร็จสมบูรณ์แล้ว!" -ForegroundColor Green
Write-Host "  ดับเบิลคลิก 2-Start-RedmiNote10Pro.bat เพื่อเปิดเครื่องได้เลย" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Green
