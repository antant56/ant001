# Configure Redmi Note 10 Pro hardware profile, custom skin, and AVD config.ini
[CmdletBinding()]
param(
    [string]$SdkRoot,
    [string]$AvdHome,
    [string]$AvdName,
    [int]$RamMB = 0,
    [int]$CpuCores = 0,
    [int]$StorageGB = 0,
    [string]$GpuMode,
    [Nullable[bool]]$UseSkin = $null
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')

$projectRoot = Get-ProjectRoot
$settings = Get-ProjectSettings

if ([string]::IsNullOrWhiteSpace($SdkRoot)) { $SdkRoot = Resolve-SdkRoot -Settings $settings }
if ([string]::IsNullOrWhiteSpace($AvdHome)) { $AvdHome = Resolve-AvdHome -Settings $settings }
if ([string]::IsNullOrWhiteSpace($AvdName)) { $AvdName = [string]$settings.AvdName }
if ($RamMB -le 0) { $RamMB = Get-RecommendedRamMB -Settings $settings }
if ($CpuCores -le 0) { $CpuCores = Get-RecommendedCpuCores -Settings $settings }
if ($StorageGB -le 0) { $StorageGB = [int]$settings.StorageGB }
if ([string]::IsNullOrWhiteSpace($GpuMode)) { $GpuMode = [string]$settings.GpuMode }
$resolvedUseSkin = if ($null -ne $UseSkin) { [bool]$UseSkin } else { [bool]$settings.UseSkin }

$skinSource = Join-Path (Join-Path $projectRoot 'skins') 'redmi_note_10_pro'
$skinDest = Join-Path (Join-Path $SdkRoot 'skins') 'redmi_note_10_pro'

Write-Step "ติดตั้ง Skin ตัวเครื่อง Redmi Note 10 Pro..."
if (Test-Path $skinSource) {
    if (-not (Test-Path $skinDest)) {
        New-Item -ItemType Directory -Path $skinDest -Force | Out-Null
    }
    Copy-Item -Path (Join-Path $skinSource '*') -Destination $skinDest -Recurse -Force
    Write-Ok "คัดลอก Skin ไปยัง $skinDest แล้ว"
} else {
    Write-Warn "ไม่พบโฟลเดอร์ Skin ที่ $skinSource"
}

Write-Step "อัปเดต Hardware Profile (devices.xml)..."
$profileXmlPath = Join-Path (Join-Path $projectRoot 'profiles') 'redmi_note_10_pro_devices.xml'
$userAndroidDir = Join-Path $env:USERPROFILE '.android'
$userDevicesXmlPath = Join-Path $userAndroidDir 'devices.xml'
if (Test-Path $profileXmlPath) {
    if (-not (Test-Path $userAndroidDir)) {
        New-Item -ItemType Directory -Path $userAndroidDir -Force | Out-Null
    }
    $sourceRaw = [System.IO.File]::ReadAllText($profileXmlPath, [System.Text.Encoding]::UTF8)
    if (-not (Test-Path $userDevicesXmlPath)) {
        Write-Utf8NoBomFile -Path $userDevicesXmlPath -Content $sourceRaw
        Write-Ok "สร้าง $userDevicesXmlPath แล้ว"
    } else {
        try {
            [xml]$srcDoc = $sourceRaw
            $dstRaw = [System.IO.File]::ReadAllText($userDevicesXmlPath, [System.Text.Encoding]::UTF8)
            [xml]$dstDoc = $dstRaw

            $nsMgr = New-Object System.Xml.XmlNamespaceManager($dstDoc.NameTable)
            $nsUri = $dstDoc.DocumentElement.NamespaceURI
            if ([string]::IsNullOrWhiteSpace($nsUri)) {
                $nsUri = 'http://schemas.android.com/sdk/devices/3'
            }
            $nsMgr.AddNamespace('d', $nsUri)

            $existingNodes = $dstDoc.SelectNodes("//*[local-name()='device'][*[local-name()='name']='Redmi Note 10 Pro' or *[local-name()='id']='redmi_note_10_pro']")
            foreach ($node in $existingNodes) {
                [void]$node.ParentNode.RemoveChild($node)
            }

            $srcDevice = $srcDoc.SelectSingleNode("//*[local-name()='device']")
            if ($null -ne $srcDevice) {
                $imported = $dstDoc.ImportNode($srcDevice, $true)
                [void]$dstDoc.DocumentElement.AppendChild($imported)
            }

            $sw = New-Object System.IO.StringWriter
            $xws = New-Object System.Xml.XmlWriterSettings
            $xws.Indent = $true
            $xws.IndentChars = '  '
            $xws.OmitXmlDeclaration = $false
            $xws.Encoding = New-Object System.Text.UTF8Encoding($false)
            $xw = [System.Xml.XmlWriter]::Create($sw, $xws)
            $dstDoc.Save($xw)
            $xw.Close()
            Write-Utf8NoBomFile -Path $userDevicesXmlPath -Content ($sw.ToString() + "`n")
            Write-Ok "ผสานโปรไฟล์ Redmi Note 10 Pro ลงใน $userDevicesXmlPath แล้ว"
        } catch {
            $backupPath = "$userDevicesXmlPath.bak"
            Copy-Item -Path $userDevicesXmlPath -Destination $backupPath -Force
            Write-Utf8NoBomFile -Path $userDevicesXmlPath -Content $sourceRaw
            Write-Warn "ไฟล์ devices.xml เดิมอ่านไม่ได้ (สำรองไว้ที่ $backupPath) จึงสร้างใหม่เรียบร้อย"
        }
    }
}

$avdDir = Join-Path $AvdHome "$AvdName.avd"
$avdIni = Join-Path $AvdHome "$AvdName.ini"
$configIni = Join-Path $avdDir 'config.ini'

if (-not (Test-Path $avdDir)) {
    throw "ไม่พบโฟลเดอร์ AVD ที่ $avdDir กรุณารัน 1-Install-Setup.bat เพื่อสร้าง AVD ก่อน"
}

Write-Step "ปรับแต่งค่า config.ini ให้ตรงสเปก Redmi Note 10 Pro..."
$props = [ordered]@{}
if (Test-Path $configIni) {
    $existingLines = [System.IO.File]::ReadAllLines($configIni, [System.Text.Encoding]::UTF8)
    foreach ($line in $existingLines) {
        if ([string]::IsNullOrWhiteSpace($line) -or $line.TrimStart().StartsWith('#')) {
            continue
        }
        $idx = $line.IndexOf('=')
        if ($idx -gt 0) {
            $k = $line.Substring(0, $idx).Trim()
            $v = $line.Substring($idx + 1).Trim()
            $props[$k] = $v
        }
    }
}

$playStoreEnabled = if ([string]$settings.ImageVariant -eq 'google_apis_playstore') { 'true' } else { 'false' }
$skinPathForward = $skinDest -replace '\\', '/'

$overrides = [ordered]@{
    'AvdId'                       = $AvdName
    'avd.ini.displayname'         = [string]$settings.DisplayName
    'hw.device.name'              = 'Redmi Note 10 Pro'
    'hw.device.manufacturer'      = 'Xiaomi'
    'hw.lcd.width'                = [string]$settings.ScreenWidth
    'hw.lcd.height'               = [string]$settings.ScreenHeight
    'hw.lcd.density'              = [string]$settings.ScreenDensity
    'hw.ramSize'                  = [string]$RamMB
    'vm.heapSize'                 = [string]$settings.VmHeapMB
    'hw.cpu.ncore'                = [string]$CpuCores
    'disk.dataPartition.size'     = "${StorageGB}G"
    'sdcard.size'                 = "$([int]$settings.SdCardMB)M"
    'hw.sdCard'                   = 'yes'
    'hw.gpu.enabled'              = 'yes'
    'hw.gpu.mode'                 = $GpuMode
    'hw.keyboard'                 = 'yes'
    'hw.mainKeys'                 = 'no'
    'hw.dPad'                     = 'no'
    'hw.trackBall'                = 'no'
    'hw.audioInput'               = 'yes'
    'hw.audioOutput'              = 'yes'
    'hw.battery'                  = 'yes'
    'hw.gps'                      = 'yes'
    'hw.accelerometer'            = 'yes'
    'hw.sensors.orientation'      = 'yes'
    'hw.sensors.proximity'        = 'yes'
    'hw.camera.back'              = 'virtualscene'
    'hw.camera.front'             = 'emulated'
    'PlayStore.enabled'           = $playStoreEnabled
    'showDeviceFrame'             = $(if ($resolvedUseSkin) { 'yes' } else { 'no' })
    'skin.dynamic'                = 'yes'
    'skin.name'                   = $(if ($resolvedUseSkin) { 'redmi_note_10_pro' } else { "$($settings.ScreenWidth)x$($settings.ScreenHeight)" })
    'skin.path'                   = $(if ($resolvedUseSkin) { $skinPathForward } else { '_no_skin' })
    'fastboot.forceColdBoot'      = 'no'
    'fastboot.forceFastBoot'      = 'yes'
}

foreach ($key in $overrides.Keys) {
    $props[$key] = $overrides[$key]
}

$outLines = New-Object System.Collections.Generic.List[string]
foreach ($key in $props.Keys) {
    $outLines.Add("$key=$($props[$key])")
}
Write-Utf8NoBomFile -Path $configIni -Content (($outLines -join "`n") + "`n")

$avdIniContent = @(
    "avd.ini.encoding=UTF-8",
    "path=$avdDir",
    "path.rel=avd/$AvdName.avd",
    "target=android-$($settings.ApiLevel)"
) -join "`n"
Write-Utf8NoBomFile -Path $avdIni -Content ($avdIniContent + "`n")

Write-Ok "ตั้งค่า AVD สำเร็จ: จอ $($settings.ScreenWidth)x$($settings.ScreenHeight) @ $($settings.ScreenDensity) dpi | RAM ${RamMB}MB | CPU ${CpuCores} Cores | พื้นที่ ${StorageGB}GB | Play Store: $playStoreEnabled"
