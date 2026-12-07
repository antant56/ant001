# System and environment check for Redmi Note 10 Pro Android Emulator
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')

$settings = Get-ProjectSettings
$sdkRoot = Resolve-SdkRoot -Settings $settings
$avdHome = Resolve-AvdHome -Settings $settings
$javaHome = Find-JavaHome
Ensure-AndroidEnvVars -SdkRoot $sdkRoot -AvdHome $avdHome -JavaHome $javaHome

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "  ตรวจสอบความพร้อมของเครื่อง - Redmi Note 10 Pro Emulator" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan

# 1. OS Check
Write-Step "1. ระบบปฏิบัติการ (Windows)"
try {
    $os = Get-CimInstance -ClassName Win32_OperatingSystem
    $is64 = [Environment]::Is64BitOperatingSystem
    if ($is64) {
        Write-Ok "$($os.Caption) (Build $($os.BuildNumber), 64-bit)"
    } else {
        Write-Err "$($os.Caption) เป็น 32-bit (Android Emulator ต้องการ Windows 64-bit)"
    }
} catch {
    Write-Warn "ไม่สามารถตรวจสอบข้อมูล OS ได้: $($_.Exception.Message)"
}

# 2. CPU & Virtualization
Write-Step "2. ซีพียู และ Virtualization (VT-x / AMD-V)"
$hypervisorPresent = $false
try {
    $cpu = Get-CimInstance -ClassName Win32_Processor | Select-Object -First 1
    $cs = Get-CimInstance -ClassName Win32_ComputerSystem
    $hypervisorPresent = [bool]$cs.HypervisorPresent
    Write-Info "CPU: $($cpu.Name.Trim()) (Logical Threads: $($env:NUMBER_OF_PROCESSORS))"
    if ($hypervisorPresent) {
        Write-Ok "ตรวจพบ Hypervisor ทำงานอยู่ในระบบ (Hyper-V / WSL2 / WHPX)"
    } elseif ($cpu.VirtualizationFirmwareEnabled -eq $true) {
        Write-Ok "เปิดใช้งาน Virtualization ใน BIOS แล้ว (พร้อมติดตั้ง AEHD หรือ WHPX)"
    } elseif ($cpu.VirtualizationFirmwareEnabled -eq $false) {
        Write-Err "Virtualization (Intel VT-x / AMD SVM) ปิดอยู่ใน BIOS กรุณาเปิดใน BIOS ก่อน"
    } else {
        Write-Warn "ไม่สามารถยืนยันสถานะ Virtualization จาก BIOS ได้"
    }
} catch {
    Write-Warn "ไม่สามารถอ่านข้อมูล CPU ได้: $($_.Exception.Message)"
}

# 3. RAM & Disk Space
Write-Step "3. หน่วยความจำ (RAM) และพื้นที่ดิสก์"
$hostRamMB = Get-HostRamMB
$recRamMB = Get-RecommendedRamMB -Settings $settings
$recCores = Get-RecommendedCpuCores -Settings $settings
if ($hostRamMB -ge 8000) {
    Write-Ok "RAM เครื่อง: $([math]::Round($hostRamMB / 1024, 1)) GB (แนะนำให้ Emulator: $recRamMB MB, $recCores CPU Cores)"
} else {
    Write-Warn "RAM เครื่องค่อนข้างน้อย ($([math]::Round($hostRamMB / 1024, 1)) GB) แนะนำขั้นต่ำ 8 GB ขึ้นไป"
}

try {
    $driveLetter = ($sdkRoot -split ':')[0]
    $psDrive = Get-PSDrive -Name $driveLetter -ErrorAction Stop
    $freeGB = [math]::Round($psDrive.Free / 1GB, 1)
    if ($freeGB -ge 15) {
        Write-Ok "พื้นที่ว่างไดรฟ์ ${driveLetter}: $freeGB GB (เพียงพอ)"
    } else {
        Write-Warn "พื้นที่ว่างไดรฟ์ ${driveLetter}: เหลือ $freeGB GB (แนะนำอย่างน้อย 15-20 GB)"
    }
} catch {
    Write-Warn "ไม่สามารถตรวจสอบพื้นที่ดิสก์ได้"
}

# 4. Path ASCII check
Write-Step "4. เส้นทางติดตั้ง (SDK / AVD)"
Write-Info "SdkRoot: $sdkRoot"
Write-Info "AvdHome: $avdHome"
if ((Test-IsAsciiPath $sdkRoot) -and (Test-IsAsciiPath $avdHome)) {
    Write-Ok "โฟลเดอร์ SDK และ AVD เป็นตัวอักษรภาษาอังกฤษ (ASCII) ปลอดภัยจากปัญหา path ภาษาไทย"
} else {
    Write-Err "พบอักขระที่ไม่ใช่ภาษาอังกฤษในเส้นทาง SDK หรือ AVD"
}

# 5. Java JDK
Write-Step "5. Java Development Kit (JDK 17+)"
if (-not [string]::IsNullOrWhiteSpace($javaHome)) {
    $javaExe = Join-Path (Join-Path $javaHome 'bin') 'java.exe'
    $jver = Get-JavaMajorVersion -JavaExe $javaExe
    Write-Ok "พบ JDK $jver ที่ $javaHome"
} else {
    Write-Warn "ยังไม่พบ JDK 17+ (1-Install-Setup.bat จะติดตั้งให้อัตโนมัติ)"
}

# 6. Android SDK & System Image
Write-Step "6. Android SDK และไฟล์ระบบ Android $($settings.ApiLevel)"
$sdkManagerBat = Join-Path (Join-Path (Join-Path (Join-Path $sdkRoot 'cmdline-tools') 'latest') 'bin') 'sdkmanager.bat'
$adbExe = Join-Path (Join-Path $sdkRoot 'platform-tools') 'adb.exe'
$emuExe = Join-Path (Join-Path $sdkRoot 'emulator') 'emulator.exe'
$sysImgDir = Join-Path (Join-Path (Join-Path (Join-Path $sdkRoot 'system-images') "android-$($settings.ApiLevel)") $settings.ImageVariant) $settings.Abi

if (Test-Path $sdkManagerBat) { Write-Ok "cmdline-tools: พร้อมใช้งาน" } else { Write-Warn "cmdline-tools: ยังไม่ติดตั้ง" }
if (Test-Path $adbExe) { Write-Ok "platform-tools (adb): พร้อมใช้งาน" } else { Write-Warn "platform-tools (adb): ยังไม่ติดตั้ง" }
if (Test-Path $emuExe) { Write-Ok "emulator.exe: พร้อมใช้งาน" } else { Write-Warn "emulator.exe: ยังไม่ติดตั้ง" }
if (Test-Path $sysImgDir) {
    Write-Ok "System Image (android-$($settings.ApiLevel) / $($settings.ImageVariant) / $($settings.Abi)): พร้อมใช้งาน"
} else {
    Write-Warn "System Image (android-$($settings.ApiLevel) / $($settings.ImageVariant)): ยังไม่ติดตั้ง"
}

# 7. Hardware Acceleration
Write-Step "7. ตัวเร่งความเร็ว Hardware Acceleration"
$accel = Get-EmulatorAccelStatus -SdkRoot $sdkRoot
if (-not $accel.Installed) {
    Write-Info "ยังไม่ได้ติดตั้ง emulator-check.exe (จะตรวจสอบอีกครั้งหลังติดตั้ง SDK)"
} elseif ($accel.Available) {
    Write-Ok "Hardware Acceleration พร้อมใช้งาน:"
    Write-Info ($accel.Output -replace "`n", "`n       ")
} else {
    Write-Warn "Hardware Acceleration ยังไม่พร้อมใช้งาน:"
    Write-Info ($accel.Output -replace "`n", "`n       ")
    Write-Warn "แนะนำให้รัน '4-Toolbox.bat' -> เปิดใช้ Hardware Acceleration (หรือ scripts\enable-hypervisor.ps1 แบบ Admin)"
}

# 8. AVD Config
Write-Step "8. โปรไฟล์มือถือเสมือน ($($settings.AvdName))"
$avdIni = Join-Path $avdHome "$($settings.AvdName).ini"
$avdDir = Join-Path $avdHome "$($settings.AvdName).avd"
$configIni = Join-Path $avdDir 'config.ini'
if ((Test-Path $avdIni) -and (Test-Path $configIni)) {
    Write-Ok "พบ AVD '$($settings.AvdName)' ที่ $avdDir"
    $wantedKeys = @('hw.device.name', 'hw.lcd.width', 'hw.lcd.height', 'hw.lcd.density', 'hw.ramSize', 'hw.cpu.ncore', 'disk.dataPartition.size', 'PlayStore.enabled', 'skin.name')
    $lines = Get-Content -Path $configIni -Encoding UTF8
    foreach ($line in $lines) {
        if ($line -match '^([^=]+)=(.*)$') {
            $k = $Matches[1].Trim()
            if ($wantedKeys -contains $k) {
                Write-Info "$k = $($Matches[2].Trim())"
            }
        }
    }
} else {
    Write-Warn "ยังไม่ได้สร้าง AVD '$($settings.AvdName)' กรุณารัน 1-Install-Setup.bat"
}

Write-Host ""
Write-Host "เสร็จสิ้นการตรวจสอบระบบ" -ForegroundColor Cyan
