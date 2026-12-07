# Launch Redmi Note 10 Pro Android Emulator and apply post-boot tweaks
[CmdletBinding()]
param(
    [switch]$ColdBoot,
    [switch]$NoSkin,
    [switch]$WipeData,
    [string]$GpuMode,
    [switch]$Headless,
    [switch]$WaitForBoot,
    [switch]$SetThaiLocale,
    [switch]$PostBootOnly
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')

$settings = Get-ProjectSettings
$sdkRoot = Resolve-SdkRoot -Settings $settings
$avdHome = Resolve-AvdHome -Settings $settings
$javaHome = Find-JavaHome
Ensure-AndroidEnvVars -SdkRoot $sdkRoot -AvdHome $avdHome -JavaHome $javaHome

$adbExe = Join-Path (Join-Path $sdkRoot 'platform-tools') 'adb.exe'
$emulatorExe = Join-Path (Join-Path $sdkRoot 'emulator') 'emulator.exe'
$avdName = [string]$settings.AvdName
$avdDir = Join-Path $avdHome "$avdName.avd"

function Invoke-PostBootConfiguration {
    param(
        [Parameter(Mandatory = $true)][string]$Adb,
        [Parameter(Mandatory = $true)][string]$RootSdk,
        [Parameter(Mandatory = $true)][psobject]$Cfg,
        [switch]$ForceThai
    )

    $deadline = (Get-Date).AddSeconds(210)
    $serial = $null
    while ((Get-Date) -lt $deadline) {
        $serial = Get-RunningEmulatorSerial -SdkRoot $RootSdk
        if (-not [string]::IsNullOrWhiteSpace($serial)) {
            $oldEap = $ErrorActionPreference
            try {
                $ErrorActionPreference = 'Continue'
                $bootState = (& $Adb -s $serial shell getprop sys.boot_completed 2>&1 | Out-String).Trim()
            } finally {
                $ErrorActionPreference = $oldEap
            }
            if ($bootState -eq '1') {
                break
            }
        }
        Start-Sleep -Seconds 2
    }

    if ([string]::IsNullOrWhiteSpace($serial)) {
        return $false
    }

    $oldEap2 = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        & $Adb -s $serial shell settings put global device_name "`"Redmi Note 10 Pro`"" 2>$null | Out-Null
        & $Adb -s $serial shell settings put global bluetooth_name "`"Redmi Note 10 Pro`"" 2>$null | Out-Null

        $imeVal = if ([bool]$Cfg.HideSoftKeyboardWithHardKeyboard) { '0' } else { '1' }
        & $Adb -s $serial shell settings put secure show_ime_with_hard_keyboard $imeVal 2>$null | Out-Null

        if (-not [string]::IsNullOrWhiteSpace([string]$Cfg.Timezone)) {
            & $Adb -s $serial shell service call alarm 3 s16 "$([string]$Cfg.Timezone)" 2>$null | Out-Null
        }

        if ($ForceThai) {
            & $Adb -s $serial shell settings put system system_locales 'th-TH' 2>$null | Out-Null
        }
    } finally {
        $ErrorActionPreference = $oldEap2
    }
    return $true
}

if ($PostBootOnly) {
    if (Test-Path $adbExe) {
        [void](Invoke-PostBootConfiguration -Adb $adbExe -RootSdk $sdkRoot -Cfg $settings -ForceThai:$SetThaiLocale)
    }
    exit 0
}

if (-not (Test-Path $emulatorExe)) {
    throw "ไม่พบ emulator.exe ที่ $emulatorExe กรุณารัน 1-Install-Setup.bat ก่อน"
}
if (-not (Test-Path $avdDir)) {
    throw "ไม่พบเครื่องเสมือน $avdName ที่ $avdDir กรุณารัน 1-Install-Setup.bat เพื่อสร้างเครื่องก่อน"
}

$existingSerial = Get-RunningEmulatorSerial -SdkRoot $sdkRoot
if (-not [string]::IsNullOrWhiteSpace($existingSerial) -and -not $WipeData -and -not $ColdBoot) {
    Write-Ok "Redmi Note 10 Pro กำลังทำงานอยู่แล้ว ($existingSerial)"
    if ($WaitForBoot) {
        [void](Invoke-PostBootConfiguration -Adb $adbExe -RootSdk $sdkRoot -Cfg $settings -ForceThai:$SetThaiLocale)
    }
    exit 0
}

$accel = Get-EmulatorAccelStatus -SdkRoot $sdkRoot
if (-not $accel.Available) {
    Write-Warn "ตรวจพบว่าตัวเร่งความเร็ว Hardware Acceleration ยังไม่พร้อมใช้งาน!"
    Write-Info ($accel.Output -replace "`n", "`n       ")
    Write-Warn "Android x86_64 อาจเปิดไม่ขึ้นหรือช้ามาก แนะนำให้เปิดผ่าน 4-Toolbox.bat -> [9] เปิดใช้ Hardware Acceleration"
    if (-not $Headless -and [Environment]::UserInteractive) {
        $choice = Read-Host "เลือก: [E] เปิดตัวเร่งความเร็วตอนนี้ (Admin) | [C] ลองเปิดต่อ | [Q] ยกเลิก"
        if ($choice -match '^(e|E)$') {
            & (Join-Path $PSScriptRoot 'enable-hypervisor.ps1') -Mode auto
            $accelAfter = Get-EmulatorAccelStatus -SdkRoot $sdkRoot
            if (-not $accelAfter.Available) {
                Write-Warn "กรุณารีสตาร์ทเครื่อง PC หากระบบแจ้งให้รีสตาร์ท แล้วค่อยลองเปิดใหม่"
                exit 1
            }
        } elseif ($choice -notmatch '^(c|C)$') {
            exit 1
        }
    }
}

$resolvedGpu = if (-not [string]::IsNullOrWhiteSpace($GpuMode)) { $GpuMode } else { [string]$settings.GpuMode }
$emuArgs = New-Object System.Collections.Generic.List[string]
$emuArgs.Add('-avd')
$emuArgs.Add($avdName)
$emuArgs.Add('-gpu')
$emuArgs.Add($resolvedGpu)
$emuArgs.Add('-netdelay')
$emuArgs.Add('none')
$emuArgs.Add('-netspeed')
$emuArgs.Add('full')
$emuArgs.Add('-dns-server')
$emuArgs.Add('8.8.8.8,1.1.1.1')

if ($ColdBoot) {
    $emuArgs.Add('-no-snapshot-load')
}
if ($WipeData) {
    $emuArgs.Add('-wipe-data')
}
if ($NoSkin) {
    $emuArgs.Add('-no-skin')
}
if ($Headless) {
    $emuArgs.Add('-no-window')
}

Write-Step "กำลังเปิดเครื่อง Xiaomi Redmi Note 10 Pro..."
Write-Info "AVD: $avdName | GPU: $resolvedGpu | Skin: $(if ($NoSkin) { 'ปิดกรอบ (Frameless)' } elseif ($settings.UseSkin) { 'เปิดกรอบตัวเครื่อง' } else { 'ปิดกรอบ' })"
$proc = Start-Process -FilePath $emulatorExe -ArgumentList $emuArgs.ToArray() -PassThru
Write-Ok "เริ่มกระบวนการ Emulator แล้ว (PID: $($proc.Id))"

if ($WaitForBoot) {
    Write-Info "กำลังรอให้ระบบ Android บูตจนพร้อมใช้งาน..."
    $bootOk = Invoke-PostBootConfiguration -Adb $adbExe -RootSdk $sdkRoot -Cfg $settings -ForceThai:$SetThaiLocale
    if ($bootOk) {
        Write-Ok "Redmi Note 10 Pro บูตพร้อมใช้งานแล้ว!"
    } else {
        Write-Warn "รอการบูตเกินเวลาที่กำหนด แต่หน้าต่าง Emulator ยังทำงานอยู่"
    }
} else {
    $helperArgs = @(
        '-NoProfile',
        '-ExecutionPolicy', 'Bypass',
        '-WindowStyle', 'Hidden',
        '-File', "`"$PSCommandPath`"",
        '-PostBootOnly'
    )
    if ($SetThaiLocale) {
        $helperArgs += '-SetThaiLocale'
    }
    Start-Process -FilePath 'powershell.exe' -ArgumentList $helperArgs -WindowStyle Hidden | Out-Null
    Write-Info "เปิดหน้าต่างมือถือเรียบร้อย (การตั้งค่าชื่ออุปกรณ์จะถูกปรับให้อัตโนมัติหลังบูตเสร็จ)"
}
