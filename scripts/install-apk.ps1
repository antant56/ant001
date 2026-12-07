# Install .apk, .apks, and .xapk packages (including OBB files) into Redmi Note 10 Pro Emulator
[CmdletBinding()]
param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$ApkPaths
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'common.ps1')

Add-Type -AssemblyName System.IO.Compression.FileSystem

$projectRoot = Get-ProjectRoot
$settings = Get-ProjectSettings
$sdkRoot = Resolve-SdkRoot -Settings $settings
$avdHome = Resolve-AvdHome -Settings $settings
$javaHome = Find-JavaHome
Ensure-AndroidEnvVars -SdkRoot $sdkRoot -AvdHome $avdHome -JavaHome $javaHome

$adbExe = Join-Path (Join-Path $sdkRoot 'platform-tools') 'adb.exe'
if (-not (Test-Path $adbExe)) {
    throw "ไม่พบ adb.exe ที่ $adbExe กรุณารัน 1-Install-Setup.bat ก่อน"
}

function Select-PackagesInteractively {
    $apksDir = Join-Path $projectRoot 'apks'
    $found = @()
    if (Test-Path $apksDir) {
        $found = Get-ChildItem -Path $apksDir -File | Where-Object { $_.Extension -match '^\.(apk|apks|xapk)$' } | Sort-Object Name
    }

    if ($found.Count -gt 0) {
        Write-Host ""
        Write-Host "พบไฟล์ติดตั้งในโฟลเดอร์ apks\:" -ForegroundColor Cyan
        for ($i = 0; $i -lt $found.Count; $i++) {
            $sizeMB = [math]::Round($found[$i].Length / 1MB, 1)
            Write-Host "  [$($i + 1)] $($found[$i].Name) ($sizeMB MB)"
        }
        Write-Host "  [A] ติดตั้งทุกไฟล์ข้างต้น"
        Write-Host "  [B] เลือกไฟล์จากโฟลเดอร์อื่น (Browse...)"
        Write-Host "  [Q] ยกเลิก"
        $sel = Read-Host "กรุณาเลือกหมายเลข หรือตัวอักษร"
        if ($sel -match '^(q|Q)$') {
            return @()
        }
        if ($sel -match '^(a|A)$') {
            return ($found | ForEach-Object { $_.FullName })
        }
        $idx = 0
        if ([int]::TryParse($sel, [ref]$idx) -and $idx -ge 1 -and $idx -le $found.Count) {
            return @($found[$idx - 1].FullName)
        }
        if ($sel -notmatch '^(b|B)$') {
            Write-Warn "ตัวเลือกไม่ถูกต้อง เปิดหน้าต่างเลือกไฟล์แทน..."
        }
    }

    if ([System.Threading.Thread]::CurrentThread.ApartmentState -eq [System.Threading.ApartmentState]::STA) {
        Add-Type -AssemblyName System.Windows.Forms
        $dlg = New-Object System.Windows.Forms.OpenFileDialog
        $dlg.Title = 'เลือกไฟล์ .apk / .apks / .xapk สำหรับติดตั้งลง Redmi Note 10 Pro'
        $dlg.Filter = 'Android Packages (*.apk;*.apks;*.xapk)|*.apk;*.apks;*.xapk|All files (*.*)|*.*'
        $dlg.Multiselect = $true
        $res = $dlg.ShowDialog()
        if ($res -eq [System.Windows.Forms.DialogResult]::OK) {
            return $dlg.FileNames
        }
        return @()
    } else {
        $manual = Read-Host "กรุณาวางพาธไฟล์ .apk / .apks / .xapk (หรือกด Enter เพื่อยกเลิก)"
        if ([string]::IsNullOrWhiteSpace($manual)) { return @() }
        return @($manual.Trim('"'))
    }
}

$targetFiles = New-Object System.Collections.Generic.List[string]
if ($null -eq $ApkPaths -or $ApkPaths.Count -eq 0) {
    $picked = Select-PackagesInteractively
    foreach ($p in $picked) {
        if (-not [string]::IsNullOrWhiteSpace($p)) {
            $targetFiles.Add($p)
        }
    }
} else {
    foreach ($p in $ApkPaths) {
        if (-not [string]::IsNullOrWhiteSpace($p)) {
            $targetFiles.Add($p.Trim('"'))
        }
    }
}

if ($targetFiles.Count -eq 0) {
    Write-Info "ไม่มีไฟล์ที่เลือก ยกเลิกการติดตั้ง"
    exit 0
}

foreach ($f in $targetFiles) {
    if (-not (Test-Path $f)) {
        throw "ไม่พบไฟล์: $f"
    }
}

$serial = Get-RunningEmulatorSerial -SdkRoot $sdkRoot
if ([string]::IsNullOrWhiteSpace($serial)) {
    Write-Warn "ยังไม่พบเครื่อง Redmi Note 10 Pro เปิดอยู่"
    $ans = Read-Host "ต้องการเปิดเครื่อง Redmi Note 10 Pro แล้วติดตั้งอัตโนมัติเลยหรือไม่? (Y/N)"
    if ($ans -notmatch '^(y|yes)$') {
        exit 1
    }
    & (Join-Path $PSScriptRoot 'start-emulator.ps1') -WaitForBoot
    $serial = Get-RunningEmulatorSerial -SdkRoot $sdkRoot
    if ([string]::IsNullOrWhiteSpace($serial)) {
        throw "ไม่สามารถเชื่อมต่อ Emulator ได้หลังจากบูต กรุณาลองใหม่"
    }
}

function Select-CompatibleSplitApks {
    param([string[]]$AllApkFiles)
    $abiMatches = @{}
    $nonAbi = New-Object System.Collections.Generic.List[string]
    foreach ($apk in $AllApkFiles) {
        $leaf = Split-Path -Leaf $apk
        if ($leaf -match '(?:config\.|split_config\.)(arm64_v8a|armeabi_v7a|armeabi|x86_64|x86)\.apk$') {
            $abiName = $Matches[1]
            if (-not $abiMatches.ContainsKey($abiName)) {
                $abiMatches[$abiName] = New-Object System.Collections.Generic.List[string]
            }
            $abiMatches[$abiName].Add($apk)
        } else {
            $nonAbi.Add($apk)
        }
    }
    if ($abiMatches.Count -le 1) {
        return $AllApkFiles
    }
    $chosenAbi = $null
    foreach ($pref in @('x86_64', 'x86', 'arm64_v8a', 'armeabi_v7a', 'armeabi')) {
        if ($abiMatches.ContainsKey($pref)) {
            $chosenAbi = $pref
            break
        }
    }
    $result = New-Object System.Collections.Generic.List[string]
    foreach ($p in $nonAbi) { $result.Add($p) }
    if ($null -ne $chosenAbi) {
        foreach ($p in $abiMatches[$chosenAbi]) { $result.Add($p) }
    }
    return $result.ToArray()
}

foreach ($pkgPath in $targetFiles) {
    $resolvedPkg = (Resolve-Path $pkgPath).Path
    $ext = [System.IO.Path]::GetExtension($resolvedPkg).ToLowerInvariant()
    $fileName = Split-Path -Leaf $resolvedPkg

    Write-Step "กำลังติดตั้ง: $fileName ลงใน $serial..."

    if ($ext -eq '.apk') {
        $oldEap = $ErrorActionPreference
        try {
            $ErrorActionPreference = 'Continue'
            & $adbExe -s $serial install -r -d -g $resolvedPkg
            $code = $LASTEXITCODE
            if ($code -ne 0) {
                Write-Info "ลองติดตั้งแบบปกติ (ไม่ Auto-grant permission)..."
                & $adbExe -s $serial install -r -d $resolvedPkg
                $code = $LASTEXITCODE
            }
            if ($code -ne 0) {
                & $adbExe -s $serial install -r $resolvedPkg
                $code = $LASTEXITCODE
            }
        } finally {
            $ErrorActionPreference = $oldEap
        }
        if ($code -ne 0) {
            throw "ติดตั้ง $fileName ไม่สำเร็จ (รหัส $code)"
        }
        Write-Ok "ติดตั้ง $fileName สำเร็จ!"
    } elseif ($ext -eq '.apks' -or $ext -eq '.xapk') {
        $tempExtract = Join-Path $env:TEMP ("apk_bundle_" + [guid]::NewGuid().ToString('N'))
        try {
            New-Item -ItemType Directory -Path $tempExtract -Force | Out-Null
            [System.IO.Compression.ZipFile]::ExtractToDirectory($resolvedPkg, $tempExtract)

            $apkList = New-Object System.Collections.Generic.List[string]
            $manifestPath = Join-Path $tempExtract 'manifest.json'
            $manifestObj = $null
            if (Test-Path $manifestPath) {
                try {
                    $manifestRaw = [System.IO.File]::ReadAllText($manifestPath, [System.Text.Encoding]::UTF8)
                    $manifestObj = $manifestRaw | ConvertFrom-Json
                } catch {
                }
            }

            if ($null -ne $manifestObj -and $null -ne $manifestObj.split_apks) {
                foreach ($sp in $manifestObj.split_apks) {
                    $rel = [string]$sp.file
                    if (-not [string]::IsNullOrWhiteSpace($rel)) {
                        $cand = Join-Path $tempExtract ($rel -replace '/', '\')
                        if (Test-Path $cand) {
                            $apkList.Add($cand)
                        }
                    }
                }
            }

            if ($apkList.Count -eq 0) {
                $allApks = Get-ChildItem -Path $tempExtract -Filter '*.apk' -Recurse -File | ForEach-Object { $_.FullName }
                foreach ($a in $allApks) {
                    $apkList.Add($a)
                }
            }

            if ($apkList.Count -eq 0) {
                throw "ไม่พบไฟล์ .apk ภายใน $fileName"
            }

            $selectedApks = Select-CompatibleSplitApks -AllApkFiles $apkList.ToArray()
            Write-Info "พบไฟล์ APK จำนวน $($selectedApks.Count) ไฟล์ กำลังติดตั้ง..."

            $oldEap2 = $ErrorActionPreference
            try {
                $ErrorActionPreference = 'Continue'
                if ($selectedApks.Count -eq 1) {
                    & $adbExe -s $serial install -r -d $selectedApks[0]
                    $code = $LASTEXITCODE
                    if ($code -ne 0) {
                        & $adbExe -s $serial install -r $selectedApks[0]
                        $code = $LASTEXITCODE
                    }
                } else {
                    & $adbExe -s $serial install-multiple -r -d @selectedApks
                    $code = $LASTEXITCODE
                    if ($code -ne 0) {
                        & $adbExe -s $serial install-multiple -r @selectedApks
                        $code = $LASTEXITCODE
                    }
                }
            } finally {
                $ErrorActionPreference = $oldEap2
            }

            if ($code -ne 0) {
                throw "ติดตั้งชุดแพ็กเกจ $fileName ไม่สำเร็จ (รหัส $code)"
            }

            # Push OBB files if present
            $obbRoot = Join-Path (Join-Path $tempExtract 'Android') 'obb'
            if (Test-Path $obbRoot) {
                $pkgObbDirs = Get-ChildItem -Path $obbRoot -Directory
                foreach ($pkgObb in $pkgObbDirs) {
                    $obbFiles = Get-ChildItem -Path $pkgObb.FullName -Filter '*.obb' -File
                    if ($obbFiles.Count -gt 0) {
                        $remoteDir = "/sdcard/Android/obb/$($pkgObb.Name)"
                        Write-Info "กำลังคัดลอกไฟล์ OBB สำหรับ $($pkgObb.Name)..."
                        & $adbExe -s $serial shell mkdir -p $remoteDir | Out-Null
                        foreach ($obb in $obbFiles) {
                            & $adbExe -s $serial push $obb.FullName "$remoteDir/$($obb.Name)"
                        }
                    }
                }
            } elseif ($null -ne $manifestObj -and $null -ne $manifestObj.expansions) {
                foreach ($exp in $manifestObj.expansions) {
                    $srcRel = [string]$exp.file
                    $dstPath = [string]$exp.install_path
                    if (-not [string]::IsNullOrWhiteSpace($srcRel) -and -not [string]::IsNullOrWhiteSpace($dstPath)) {
                        $srcFull = Join-Path $tempExtract ($srcRel -replace '/', '\')
                        if (Test-Path $srcFull) {
                            $remoteFull = "/sdcard/" + ($dstPath.TrimStart('/'))
                            $remoteParent = ($remoteFull -replace '/[^/]+$', '')
                            Write-Info "กำลังคัดลอกไฟล์ OBB ไปยัง $remoteFull..."
                            & $adbExe -s $serial shell mkdir -p $remoteParent | Out-Null
                            & $adbExe -s $serial push $srcFull $remoteFull
                        }
                    }
                }
            }

            Write-Ok "ติดตั้ง $fileName สำเร็จ!"
        } finally {
            Remove-Item -Path $tempExtract -Recurse -Force -ErrorAction SilentlyContinue
        }
    } else {
        Write-Warn "ไม่รองรับนามสกุลไฟล์ $ext ($fileName)"
    }
}
