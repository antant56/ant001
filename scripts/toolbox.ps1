# Interactive Thai toolbox menu for Redmi Note 10 Pro Android Emulator
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')

$projectRoot = Get-ProjectRoot

function Show-Menu {
    $settings = Get-ProjectSettings
    $sdkRoot = Resolve-SdkRoot -Settings $settings
    $avdHome = Resolve-AvdHome -Settings $settings
    $ramDisplay = Get-RecommendedRamMB -Settings $settings
    $cpuDisplay = Get-RecommendedCpuCores -Settings $settings
    $serial = Get-RunningEmulatorSerial -SdkRoot $sdkRoot
    $statusText = if ([string]::IsNullOrWhiteSpace($serial)) { 'ปิดอยู่' } else { "กำลังทำงาน ($serial)" }

    Clear-Host
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host "   Redmi Note 10 Pro Emulator - เครื่องมือจัดการ (Toolbox)" -ForegroundColor Cyan
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host "  สถานะเครื่อง : $statusText"
    Write-Host "  สเปกปัจจุบัน : Android $($settings.ApiLevel) ($($settings.ImageVariant)) | จอ $($settings.ScreenWidth)x$($settings.ScreenHeight)"
    Write-Host "  ทรัพยากร    : RAM $ramDisplay MB | CPU $cpuDisplay Cores | Disk $($settings.StorageGB) GB | GPU $($settings.GpuMode)"
    Write-Host "  ตัวเครื่อง    : $(if ($settings.UseSkin) { 'แสดงกรอบ Onyx Gray' } else { 'โหมดไร้ขอบ (Frameless)' })"
    Write-Host "------------------------------------------------------------" -ForegroundColor DarkGray
    Write-Host "  [1] เปิดเครื่อง Redmi Note 10 Pro (Quick Boot)"
    Write-Host "  [2] เปิดเครื่องแบบเริ่มระบบใหม่ (Cold Boot)"
    Write-Host "  [3] เปิดโหมดเกม / ไร้ขอบตัวเครื่อง (Frameless)"
    Write-Host "  [4] ติดตั้งแอป / เกม (.apk / .apks / .xapk)"
    Write-Host "  [5] ถ่ายภาพหน้าจอมือถือ (บันทึกลง screenshots\)"
    Write-Host "  [6] ส่งไฟล์จาก PC เข้ามือถือ (/sdcard/Download/)"
    Write-Host "  [7] ปรับแต่งสเปกเครื่อง (RAM / CPU / Storage / GPU / Skin / Android API)"
    Write-Host "  [8] ตรวจสอบความพร้อมระบบและตัวเร่งความเร็ว"
    Write-Host "  [9] เปิดใช้งาน Hardware Acceleration (WHPX / AEHD - Admin)"
    Write-Host "  [10] รีเซ็ตเครื่องเป็นค่าโรงงาน (Factory Reset)"
    Write-Host "  [0] ออกจากโปรแกรม"
    Write-Host "============================================================" -ForegroundColor Cyan
}

function Invoke-EditSpecs {
    $settings = Get-ProjectSettings
    $sdkRoot = Resolve-SdkRoot -Settings $settings
    $avdHome = Resolve-AvdHome -Settings $settings

    Write-Step "ปรับแต่งสเปก Redmi Note 10 Pro (กด Enter เพื่อใช้ค่าเดิม)"
    $newRam = Read-Host "RAM (MB) หรือ 'auto' [ปัจจุบัน: $($settings.RamMB)]"
    if (-not [string]::IsNullOrWhiteSpace($newRam)) {
        if ($newRam -eq 'auto') {
            $settings.RamMB = 'auto'
        } else {
            $val = 0
            if ([int]::TryParse($newRam, [ref]$val) -and $val -ge 1024) {
                $settings.RamMB = $val
            } else {
                Write-Warn "ค่า RAM ไม่ถูกต้อง คงค่าเดิมไว้"
            }
        }
    }

    $newCpu = Read-Host "CPU Cores หรือ 'auto' [ปัจจุบัน: $($settings.CpuCores)]"
    if (-not [string]::IsNullOrWhiteSpace($newCpu)) {
        if ($newCpu -eq 'auto') {
            $settings.CpuCores = 'auto'
        } else {
            $val = 0
            if ([int]::TryParse($newCpu, [ref]$val) -and $val -ge 1) {
                $settings.CpuCores = $val
            } else {
                Write-Warn "ค่า CPU ไม่ถูกต้อง คงค่าเดิมไว้"
            }
        }
    }

    $newStorage = Read-Host "พื้นที่เก็บข้อมูล (GB) [ปัจจุบัน: $($settings.StorageGB)]"
    if (-not [string]::IsNullOrWhiteSpace($newStorage)) {
        $val = 0
        if ([int]::TryParse($newStorage, [ref]$val) -and $val -ge 8) {
            $settings.StorageGB = $val
        } else {
            Write-Warn "ค่าพื้นที่ไม่ถูกต้อง คงค่าเดิมไว้"
        }
    }

    $newGpu = Read-Host "โหมด GPU (auto / host / angle_indirect / swiftshader_indirect) [ปัจจุบัน: $($settings.GpuMode)]"
    if (-not [string]::IsNullOrWhiteSpace($newGpu)) {
        if ($newGpu -in @('auto', 'host', 'angle_indirect', 'swiftshader_indirect')) {
            $settings.GpuMode = $newGpu
        } else {
            Write-Warn "ค่า GPU ไม่ถูกต้อง คงค่าเดิมไว้"
        }
    }

    $newSkin = Read-Host "แสดงกรอบตัวเครื่อง Onyx Gray (yes / no) [ปัจจุบัน: $(if ($settings.UseSkin) { 'yes' } else { 'no' })]"
    if (-not [string]::IsNullOrWhiteSpace($newSkin)) {
        if ($newSkin -match '^(y|yes|true|1)$') {
            $settings.UseSkin = $true
        } elseif ($newSkin -match '^(n|no|false|0)$') {
            $settings.UseSkin = $false
        }
    }

    $newApi = Read-Host "Android API Level (เช่น 33 หรือ 34) [ปัจจุบัน: $($settings.ApiLevel)]"
    $apiChanged = $false
    if (-not [string]::IsNullOrWhiteSpace($newApi)) {
        $val = 0
        if ([int]::TryParse($newApi, [ref]$val) -and $val -ge 30 -and $val -ne [int]$settings.ApiLevel) {
            $settings.ApiLevel = $val
            $apiChanged = $true
        }
    }

    Save-ProjectSettings -Settings $settings
    Write-Ok "บันทึก config\settings.json แล้ว"

    if ($apiChanged) {
        $ans = Read-Host "มีการเปลี่ยน Android API เป็น $($settings.ApiLevel) ต้องการรัน Setup เพื่อดาวน์โหลด Image ใหม่หรือไม่? (Y/N)"
        if ($ans -match '^(y|yes)$') {
            & (Join-Path $PSScriptRoot 'setup.ps1') -ForceRecreate
            return
        }
    }

    $avdDir = Join-Path $avdHome "$($settings.AvdName).avd"
    if (Test-Path $avdDir) {
        & (Join-Path $PSScriptRoot 'configure-avd.ps1') -SdkRoot $sdkRoot -AvdHome $avdHome -AvdName $settings.AvdName
    } else {
        Write-Warn "ยังไม่พบ AVD จึงบันทึกค่าไว้ใน settings.json รอการติดตั้งใน 1-Install-Setup.bat"
    }
}

while ($true) {
    Show-Menu
    $choice = Read-Host "เลือกเมนู (0-10)"
    try {
        switch ($choice) {
            '1' {
                & (Join-Path $PSScriptRoot 'start-emulator.ps1')
            }
            '2' {
                & (Join-Path $PSScriptRoot 'start-emulator.ps1') -ColdBoot
            }
            '3' {
                & (Join-Path $PSScriptRoot 'start-emulator.ps1') -NoSkin
            }
            '4' {
                & (Join-Path $PSScriptRoot 'install-apk.ps1')
            }
            '5' {
                $settings = Get-ProjectSettings
                $sdkRoot = Resolve-SdkRoot -Settings $settings
                $serial = Get-RunningEmulatorSerial -SdkRoot $sdkRoot
                if ([string]::IsNullOrWhiteSpace($serial)) {
                    Write-Warn "กรุณาเปิดเครื่อง Redmi Note 10 Pro ก่อนถ่ายภาพหน้าจอ"
                } else {
                    $adbExe = Join-Path (Join-Path $sdkRoot 'platform-tools') 'adb.exe'
                    $ssDir = Join-Path $projectRoot 'screenshots'
                    New-Item -ItemType Directory -Path $ssDir -Force | Out-Null
                    $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
                    $localPng = Join-Path $ssDir "redmi_note_10_pro_$stamp.png"
                    $remoteTmp = "/sdcard/Download/screenshot_$stamp.png"
                    & $adbExe -s $serial shell screencap -p $remoteTmp
                    & $adbExe -s $serial pull $remoteTmp $localPng
                    & $adbExe -s $serial shell rm -f $remoteTmp
                    Write-Ok "บันทึกภาพหน้าจอแล้วที่: $localPng"
                }
            }
            '6' {
                $settings = Get-ProjectSettings
                $sdkRoot = Resolve-SdkRoot -Settings $settings
                $serial = Get-RunningEmulatorSerial -SdkRoot $sdkRoot
                if ([string]::IsNullOrWhiteSpace($serial)) {
                    Write-Warn "กรุณาเปิดเครื่อง Redmi Note 10 Pro ก่อนส่งไฟล์"
                } else {
                    $adbExe = Join-Path (Join-Path $sdkRoot 'platform-tools') 'adb.exe'
                    $selectedFiles = @()
                    if ([System.Threading.Thread]::CurrentThread.ApartmentState -eq [System.Threading.ApartmentState]::STA) {
                        Add-Type -AssemblyName System.Windows.Forms
                        $dlg = New-Object System.Windows.Forms.OpenFileDialog
                        $dlg.Title = 'เลือกไฟล์จาก PC เพื่อส่งเข้าโฟลเดอร์ Download ของมือถือ'
                        $dlg.Multiselect = $true
                        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
                            $selectedFiles = $dlg.FileNames
                        }
                    } else {
                        $inPath = Read-Host "กรุณาระบุพาธไฟล์ที่ต้องการส่ง"
                        if (-not [string]::IsNullOrWhiteSpace($inPath)) {
                            $selectedFiles = @($inPath.Trim('"'))
                        }
                    }
                    foreach ($sf in $selectedFiles) {
                        if (Test-Path $sf) {
                            $leaf = Split-Path -Leaf $sf
                            Write-Info "กำลังส่ง $leaf ..."
                            & $adbExe -s $serial push $sf "/sdcard/Download/$leaf"
                            Write-Ok "ส่ง $leaf ไปยัง /sdcard/Download/$leaf แล้ว"
                        }
                    }
                }
            }
            '7' {
                Invoke-EditSpecs
            }
            '8' {
                & (Join-Path $PSScriptRoot 'check-env.ps1')
            }
            '9' {
                & (Join-Path $PSScriptRoot 'enable-hypervisor.ps1') -Mode auto
            }
            '10' {
                Write-Warn "คำเตือน: การ Factory Reset จะลบแอปและข้อมูลทั้งหมดภายในมือถือจำลอง!"
                $confirm = Read-Host "พิมพ์ RESET เพื่อยืนยัน"
                if ($confirm -ceq 'RESET') {
                    & (Join-Path $PSScriptRoot 'start-emulator.ps1') -WipeData
                } else {
                    Write-Info "ยกเลิกการ Factory Reset"
                }
            }
            '0' {
                exit 0
            }
            default {
                Write-Warn "กรุณาเลือกหมายเลข 0 - 10"
            }
        }
    } catch {
        Write-Err $_.Exception.Message
    }

    Write-Host ""
    Read-Host "กด Enter เพื่อกลับสู่เมนูหลัก"
}
