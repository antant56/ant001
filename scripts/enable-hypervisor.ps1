# Enable Windows hardware acceleration (WHPX or AEHD) for Android Emulator
[CmdletBinding()]
param(
    [ValidateSet('auto', 'whpx', 'aehd')][string]$Mode = 'auto',
    [switch]$NoElevate,
    [switch]$PauseOnExit
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')

if (-not (Test-IsAdmin)) {
    if ($NoElevate) {
        Write-Err "สคริปต์นี้ต้องรันด้วยสิทธิ์ Administrator (คลิกขวา -> Run as Administrator)"
        exit 1
    }
    Write-Step "กำลังขอสิทธิ์ Administrator (UAC) เพื่อเปิดใช้ตัวเร่งความเร็ว Emulator..."
    $argList = @(
        '-NoProfile',
        '-ExecutionPolicy', 'Bypass',
        '-File', "`"$PSCommandPath`"",
        '-Mode', $Mode,
        '-NoElevate',
        '-PauseOnExit'
    )
    $proc = Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argList -Wait -PassThru
    exit $proc.ExitCode
}

$settings = Get-ProjectSettings
$sdkRoot = Resolve-SdkRoot -Settings $settings
$avdHome = Resolve-AvdHome -Settings $settings
$javaHome = Find-JavaHome
Ensure-AndroidEnvVars -SdkRoot $sdkRoot -AvdHome $avdHome -JavaHome $javaHome

$rebootNeeded = $false
$hypervisorPresent = $false
try {
    $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
    $hypervisorPresent = [bool]$cs.HypervisorPresent
} catch {
}

function Enable-WhpxFeature {
    Write-Step "กำลังเปิดใช้งาน Windows Hypervisor Platform (WHPX)..."
    $oldEap = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        & dism.exe /online /enable-feature /featurename:HypervisorPlatform /all /norestart
        $code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $oldEap
    }
    if ($code -eq 3010) {
        Write-Ok "เปิดใช้ Windows Hypervisor Platform สำเร็จ (ต้องรีสตาร์ทเครื่อง Windows)"
        return $true
    } elseif ($code -eq 0) {
        Write-Ok "Windows Hypervisor Platform เปิดใช้งานแล้ว"
        return $false
    } else {
        throw "DISM ล้มเหลว (รหัส $code) กรุณาตรวจสอบว่า Windows รองรับ Hypervisor Platform และเปิด Virtualization ใน BIOS แล้ว"
    }
}

function Install-AehdDriver {
    param([string]$SdkPath)
    $aehdDir = Join-Path (Join-Path (Join-Path $SdkPath 'extras') 'google') 'Android_Emulator_Hypervisor_Driver'
    $silentBat = Join-Path $aehdDir 'silent_install.bat'
    if (-not (Test-Path $silentBat)) {
        $sdkManager = Join-Path (Join-Path (Join-Path (Join-Path $SdkPath 'cmdline-tools') 'latest') 'bin') 'sdkmanager.bat'
        if (-not (Test-Path $sdkManager)) {
            Write-Warn "ยังไม่พบ Android SDK Command-Line Tools ที่ $SdkPath จึงไม่สามารถดาวน์โหลด AEHD ได้"
            return $false
        }
        Write-Step "กำลังดาวน์โหลด Android Emulator Hypervisor Driver (AEHD)..."
        Invoke-SdkManagerWithLicenses -SdkRoot $SdkPath -Packages @('extras;google;Android_Emulator_Hypervisor_Driver')
    }

    if (-not (Test-Path $silentBat)) {
        Write-Warn "ไม่พบไฟล์ $silentBat"
        return $false
    }

    Write-Step "กำลังติดตั้งไดรเวอร์ AEHD..."
    $proc = Start-Process -FilePath 'cmd.exe' -ArgumentList "/d /s /c `"`"$silentBat`"`"" -WorkingDirectory $aehdDir -NoNewWindow -Wait -PassThru
    if ($proc.ExitCode -eq 0) {
        Write-Ok "ติดตั้งไดรเวอร์ AEHD สำเร็จ"
        return $true
    }
    Write-Warn "การติดตั้ง AEHD ออกด้วยรหัส $($proc.ExitCode) (มักเกิดเมื่อมี Hyper-V / WSL2 / Core Isolation เปิดอยู่)"
    return $false
}

try {
    if ($Mode -eq 'whpx') {
        $rebootNeeded = Enable-WhpxFeature
    } elseif ($Mode -eq 'aehd') {
        $okAehd = Install-AehdDriver -SdkPath $sdkRoot
        if (-not $okAehd) {
            Write-Warn "ไม่สามารถติดตั้ง AEHD ได้ กรุณาปิด Hyper-V/WSL2/Core Isolation หรือใช้โหมด -Mode whpx แทน"
        }
    } else {
        if ($hypervisorPresent) {
            Write-Info "ตรวจพบว่าเครื่องเปิดใช้ Hypervisor ของ Windows อยู่แล้ว (Hyper-V / WSL2 / Virtualization-based Security)"
            $rebootNeeded = Enable-WhpxFeature
        } else {
            $okAehd = Install-AehdDriver -SdkPath $sdkRoot
            if (-not $okAehd) {
                Write-Info "สลับไปเปิดใช้งาน Windows Hypervisor Platform (WHPX) แทน..."
                $rebootNeeded = Enable-WhpxFeature
            }
        }
    }

    Write-Step "ตรวจสอบผลลัพธ์ด้วย emulator-check.exe accel"
    $accel = Get-EmulatorAccelStatus -SdkRoot $sdkRoot
    if ($accel.Installed) {
        Write-Info ($accel.Output -replace "`n", "`n       ")
        if ($accel.Available) {
            Write-Ok "ตัวเร่งความเร็ว Hardware Acceleration พร้อมใช้งานแล้ว!"
        } elseif ($rebootNeeded) {
            Write-Warn "กรุณารีสตาร์ทคอมพิวเตอร์ (Restart PC) 1 ครั้ง แล้วตรวจสอบอีกครั้ง"
        } else {
            Write-Warn "หากยังขึ้นไม่พร้อมใช้งาน กรุณาตรวจสอบว่าเปิด Intel VT-x / AMD SVM ใน BIOS แล้ว และลองรีสตาร์ทเครื่อง 1 ครั้ง"
        }
    } elseif ($rebootNeeded) {
        Write-Warn "กรุณารีสตาร์ทคอมพิวเตอร์ (Restart PC) 1 ครั้ง แล้วรัน 1-Install-Setup.bat ต่อ"
    }
} finally {
    if ($PauseOnExit) {
        Write-Host ""
        Read-Host "กด Enter เพื่อปิดหน้าต่างนี้"
    }
}
