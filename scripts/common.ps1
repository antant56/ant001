# Common helper functions for Redmi Note 10 Pro Android Emulator (Windows PowerShell 5.1 compatible)

try {
    [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
    [Console]::InputEncoding = [System.Text.Encoding]::UTF8
} catch {
}

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
} catch {
}

$ProgressPreference = 'SilentlyContinue'

function Write-Step {
    param([string]$Message)
    Write-Host ""
    Write-Host "==> $Message" -ForegroundColor Cyan
}

function Write-Ok {
    param([string]$Message)
    Write-Host "  [OK] $Message" -ForegroundColor Green
}

function Write-Info {
    param([string]$Message)
    Write-Host "  [..] $Message" -ForegroundColor Gray
}

function Write-Warn {
    param([string]$Message)
    Write-Host "  [!]  $Message" -ForegroundColor Yellow
}

function Write-Err {
    param([string]$Message)
    Write-Host "  [X]  $Message" -ForegroundColor Red
}

function Get-ProjectRoot {
    return (Split-Path -Parent $PSScriptRoot)
}

function Get-SettingsPath {
    $root = Get-ProjectRoot
    return (Join-Path (Join-Path $root 'config') 'settings.json')
}

function Write-Utf8NoBomFile {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Content,
        [switch]$UseCrLf
    )
    $parent = Split-Path -Parent $Path
    if (-not [string]::IsNullOrWhiteSpace($parent) -and -not (Test-Path $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    $text = $Content -replace "`r`n", "`n"
    if ($UseCrLf) {
        $text = $text -replace "`n", "`r`n"
    }
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $text, $utf8NoBom)
}

function Get-DefaultSettingsObject {
    return [PSCustomObject]@{
        AvdName                          = 'Redmi_Note_10_Pro'
        DisplayName                      = 'Redmi Note 10 Pro'
        SdkRoot                          = 'C:\Android\Sdk'
        AvdHome                          = 'C:\Android\avd'
        ApiLevel                         = 33
        ImageVariant                     = 'google_apis_playstore'
        Abi                              = 'x86_64'
        RamMB                            = 'auto'
        CpuCores                         = 'auto'
        StorageGB                        = 16
        SdCardMB                         = 4096
        GpuMode                          = 'auto'
        UseSkin                          = $true
        ScreenWidth                      = 1080
        ScreenHeight                     = 2400
        ScreenDensity                    = 440
        VmHeapMB                         = 512
        Timezone                         = 'Asia/Bangkok'
        HideSoftKeyboardWithHardKeyboard = $false
    }
}

function Get-ProjectSettings {
    $defaults = Get-DefaultSettingsObject
    $settingsPath = Get-SettingsPath
    if (-not (Test-Path $settingsPath)) {
        return $defaults
    }
    try {
        $raw = [System.IO.File]::ReadAllText($settingsPath, [System.Text.Encoding]::UTF8)
        $loaded = $raw | ConvertFrom-Json
        foreach ($prop in $defaults.PSObject.Properties) {
            if ($null -eq $loaded.PSObject.Properties[$prop.Name]) {
                $loaded | Add-Member -NotePropertyName $prop.Name -NotePropertyValue $prop.Value
            }
        }
        return $loaded
    } catch {
        Write-Warn "ไม่สามารถอ่าน config\settings.json ได้ ใช้ค่าเริ่มต้นแทน: $($_.Exception.Message)"
        return $defaults
    }
}

function Save-ProjectSettings {
    param([Parameter(Mandatory = $true)][psobject]$Settings)
    $settingsPath = Get-SettingsPath
    $json = ($Settings | ConvertTo-Json -Depth 5) + "`n"
    Write-Utf8NoBomFile -Path $settingsPath -Content $json
}

function Test-IsAsciiPath {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) {
        return $false
    }
    return ($Path -match '^[\x00-\x7F]+$')
}

function Resolve-SdkRoot {
    param([psobject]$Settings)
    if ($null -eq $Settings) {
        $Settings = Get-ProjectSettings
    }

    $configured = [string]$Settings.SdkRoot
    if (-not [string]::IsNullOrWhiteSpace($configured) -and (Test-IsAsciiPath $configured)) {
        $hasTools = (Test-Path (Join-Path $configured 'cmdline-tools\latest\bin\sdkmanager.bat')) -or
                    (Test-Path (Join-Path $configured 'emulator\emulator.exe'))
        if ($hasTools) {
            return $configured
        }
    }

    if (-not [string]::IsNullOrWhiteSpace($env:ANDROID_HOME) -and (Test-IsAsciiPath $env:ANDROID_HOME)) {
        if (Test-Path (Join-Path $env:ANDROID_HOME 'platform-tools')) {
            return $env:ANDROID_HOME
        }
    }

    if (-not [string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
        $studioSdk = Join-Path (Join-Path $env:LOCALAPPDATA 'Android') 'Sdk'
        if ((Test-IsAsciiPath $studioSdk) -and (Test-Path (Join-Path $studioSdk 'platform-tools'))) {
            return $studioSdk
        }
    }

    if (-not [string]::IsNullOrWhiteSpace($configured) -and (Test-IsAsciiPath $configured)) {
        return $configured
    }
    return 'C:\Android\Sdk'
}

function Resolve-AvdHome {
    param([psobject]$Settings)
    if ($null -eq $Settings) {
        $Settings = Get-ProjectSettings
    }
    $configured = [string]$Settings.AvdHome
    if (-not [string]::IsNullOrWhiteSpace($configured) -and (Test-IsAsciiPath $configured)) {
        return $configured
    }
    return 'C:\Android\avd'
}

function Get-JavaMajorVersion {
    param([string]$JavaExe)
    if ([string]::IsNullOrWhiteSpace($JavaExe) -or -not (Test-Path $JavaExe)) {
        return 0
    }
    $oldEap = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $out = & $JavaExe -version 2>&1
        $joined = ($out | ForEach-Object { $_.ToString() }) -join "`n"
        if ($joined -match 'version\s+"(\d+)(?:\.(\d+))?') {
            $first = [int]$Matches[1]
            if ($first -eq 1 -and $Matches[2]) {
                return [int]$Matches[2]
            }
            return $first
        }
    } catch {
    } finally {
        $ErrorActionPreference = $oldEap
    }
    return 0
}

function Find-JavaHome {
    $candidates = New-Object System.Collections.Generic.List[string]

    if (-not [string]::IsNullOrWhiteSpace($env:JAVA_HOME)) {
        $candidates.Add($env:JAVA_HOME)
    }

    $cmdJava = Get-Command 'java.exe' -ErrorAction SilentlyContinue
    if ($null -ne $cmdJava -and -not [string]::IsNullOrWhiteSpace($cmdJava.Source)) {
        $binDir = Split-Path -Parent $cmdJava.Source
        $parentDir = Split-Path -Parent $binDir
        if (-not [string]::IsNullOrWhiteSpace($parentDir)) {
            $candidates.Add($parentDir)
        }
    }

    $searchGlobs = @(
        'C:\Android\jdk*',
        'C:\Program Files\Android\Android Studio\jbr',
        'C:\Program Files\Android\Android Studio\jre',
        'C:\Program Files\Microsoft\jdk-*',
        'C:\Program Files\Eclipse Adoptium\jdk-*',
        'C:\Program Files\Java\jdk-*'
    )

    if (-not [string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
        $searchGlobs += (Join-Path $env:LOCALAPPDATA 'Programs\Eclipse Adoptium\jdk-*')
    }

    foreach ($glob in $searchGlobs) {
        $matched = Get-Item -Path $glob -ErrorAction SilentlyContinue | Sort-Object Name -Descending
        foreach ($item in $matched) {
            if ($item.PSIsContainer) {
                $candidates.Add($item.FullName)
            }
        }
    }

    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($dir in $candidates) {
        if ([string]::IsNullOrWhiteSpace($dir)) { continue }
        $norm = $dir.TrimEnd('\')
        if (-not $seen.Add($norm)) { continue }
        $javaExe = Join-Path (Join-Path $norm 'bin') 'java.exe'
        if (Test-Path $javaExe) {
            $ver = Get-JavaMajorVersion -JavaExe $javaExe
            if ($ver -ge 17) {
                return $norm
            }
        }
    }
    return $null
}

function Ensure-AndroidEnvVars {
    param(
        [Parameter(Mandatory = $true)][string]$SdkRoot,
        [Parameter(Mandatory = $true)][string]$AvdHome,
        [string]$JavaHome,
        [switch]$PersistUserEnv
    )

    $env:ANDROID_HOME = $SdkRoot
    $env:ANDROID_SDK_ROOT = $SdkRoot
    $env:ANDROID_AVD_HOME = $AvdHome
    if (-not [string]::IsNullOrWhiteSpace($JavaHome)) {
        $env:JAVA_HOME = $JavaHome
    }

    $sdkBins = @(
        (Join-Path $SdkRoot 'emulator'),
        (Join-Path $SdkRoot 'platform-tools'),
        (Join-Path (Join-Path (Join-Path $SdkRoot 'cmdline-tools') 'latest') 'bin')
    )
    if (-not [string]::IsNullOrWhiteSpace($JavaHome)) {
        $sdkBins += (Join-Path $JavaHome 'bin')
    }

    $currentParts = @()
    if (-not [string]::IsNullOrWhiteSpace($env:PATH)) {
        $currentParts = $env:PATH -split ';' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    }

    $newParts = New-Object System.Collections.Generic.List[string]
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($p in $sdkBins) {
        $trim = $p.TrimEnd('\')
        if ($seen.Add($trim)) {
            $newParts.Add($trim)
        }
    }
    foreach ($p in $currentParts) {
        $trim = $p.TrimEnd('\')
        if ($seen.Add($trim)) {
            $newParts.Add($p)
        }
    }
    $env:PATH = ($newParts -join ';')

    if ($PersistUserEnv) {
        [Environment]::SetEnvironmentVariable('ANDROID_HOME', $SdkRoot, 'User')
        [Environment]::SetEnvironmentVariable('ANDROID_AVD_HOME', $AvdHome, 'User')

        if (-not [string]::IsNullOrWhiteSpace($JavaHome)) {
            $existingUserJava = [Environment]::GetEnvironmentVariable('JAVA_HOME', 'User')
            $needSetJava = $true
            if (-not [string]::IsNullOrWhiteSpace($existingUserJava)) {
                $existingExe = Join-Path (Join-Path $existingUserJava 'bin') 'java.exe'
                if ((Get-JavaMajorVersion -JavaExe $existingExe) -ge 17) {
                    $needSetJava = $false
                }
            }
            if ($needSetJava) {
                [Environment]::SetEnvironmentVariable('JAVA_HOME', $JavaHome, 'User')
            }
        }

        $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
        $userParts = New-Object System.Collections.Generic.List[string]
        $userSeen = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
        if (-not [string]::IsNullOrWhiteSpace($userPath)) {
            foreach ($entry in ($userPath -split ';')) {
                if (-not [string]::IsNullOrWhiteSpace($entry)) {
                    $trim = $entry.TrimEnd('\')
                    if ($userSeen.Add($trim)) {
                        $userParts.Add($entry)
                    }
                }
            }
        }
        foreach ($p in $sdkBins) {
            $trim = $p.TrimEnd('\')
            if ($userSeen.Add($trim)) {
                $userParts.Add($trim)
            }
        }
        [Environment]::SetEnvironmentVariable('Path', ($userParts -join ';'), 'User')
    }
}

function Get-HostRamMB {
    try {
        $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
        return [int][math]::Floor($cs.TotalPhysicalMemory / 1MB)
    } catch {
        return 8192
    }
}

function Get-RecommendedRamMB {
    param([psobject]$Settings)
    if ($null -ne $Settings -and ($Settings.RamMB -ne 'auto')) {
        $parsed = 0
        if ([int]::TryParse([string]$Settings.RamMB, [ref]$parsed) -and $parsed -ge 1024) {
            return $parsed
        }
    }
    $hostMB = Get-HostRamMB
    if ($hostMB -ge 15800) {
        return 6144
    }
    if ($hostMB -ge 11500) {
        return 4096
    }
    return 3072
}

function Get-RecommendedCpuCores {
    param([psobject]$Settings)
    if ($null -ne $Settings -and ($Settings.CpuCores -ne 'auto')) {
        $parsed = 0
        if ([int]::TryParse([string]$Settings.CpuCores, [ref]$parsed) -and $parsed -ge 1) {
            return $parsed
        }
    }
    $threads = 4
    if (-not [string]::IsNullOrWhiteSpace($env:NUMBER_OF_PROCESSORS)) {
        [void][int]::TryParse($env:NUMBER_OF_PROCESSORS, [ref]$threads)
    }
    $cores = [int][math]::Floor($threads / 2)
    if ($cores -lt 2) { $cores = 2 }
    if ($cores -gt 6) { $cores = 6 }
    return $cores
}

function Resolve-CmdlineToolsUrls {
    $candidates = New-Object System.Collections.Generic.List[string]
    try {
        $resp = Invoke-WebRequest -Uri 'https://dl.google.com/android/repository/repository2-3.xml' -UseBasicParsing -TimeoutSec 20
        [xml]$xml = $resp.Content
        $packages = $xml.SelectNodes("//*[local-name()='remotePackage' and @path='cmdline-tools;latest']")
        if ($null -eq $packages -or $packages.Count -eq 0) {
            $packages = $xml.SelectNodes("//*[local-name()='remotePackage' and starts-with(@path, 'cmdline-tools;')]")
        }
        foreach ($pkg in $packages) {
            $archives = $pkg.SelectNodes(".//*[local-name()='archive']")
            foreach ($arch in $archives) {
                $hostOsNode = $arch.SelectSingleNode("*[local-name()='host-os']")
                if ($null -ne $hostOsNode -and $hostOsNode.InnerText -eq 'windows') {
                    $urlNode = $arch.SelectSingleNode(".//*[local-name()='complete']/*[local-name()='url']")
                    if ($null -ne $urlNode -and -not [string]::IsNullOrWhiteSpace($urlNode.InnerText)) {
                        $urlText = $urlNode.InnerText.Trim()
                        if ($urlText -notmatch '^https?://') {
                            $urlText = "https://dl.google.com/android/repository/$urlText"
                        }
                        if (-not $candidates.Contains($urlText)) {
                            $candidates.Add($urlText)
                        }
                    }
                }
            }
        }
    } catch {
    }

    $fallbacks = @(
        'https://dl.google.com/android/repository/commandlinetools-win-15859902_latest.zip',
        'https://dl.google.com/android/repository/commandlinetools-win-13114758_latest.zip',
        'https://dl.google.com/android/repository/commandlinetools-win-11076708_latest.zip'
    )
    foreach ($fb in $fallbacks) {
        if (-not $candidates.Contains($fb)) {
            $candidates.Add($fb)
        }
    }
    return $candidates.ToArray()
}

function Invoke-SdkManagerWithLicenses {
    param(
        [Parameter(Mandatory = $true)][string]$SdkRoot,
        [Parameter(Mandatory = $true)][string[]]$Packages
    )
    $sdkManager = Join-Path (Join-Path (Join-Path (Join-Path $SdkRoot 'cmdline-tools') 'latest') 'bin') 'sdkmanager.bat'
    if (-not (Test-Path $sdkManager)) {
        throw "ไม่พบ sdkmanager.bat ที่ $sdkManager"
    }

    $yesFile = Join-Path $env:TEMP ("sdk_yes_" + [guid]::NewGuid().ToString('N') + ".txt")
    $nullOut = Join-Path $env:TEMP ("sdk_null_" + [guid]::NewGuid().ToString('N') + ".txt")
    try {
        $yesLines = 1..150 | ForEach-Object { 'y' }
        Write-Utf8NoBomFile -Path $yesFile -Content ($yesLines -join "`r`n") -UseCrLf

        $licArgs = "/d /s /c `"`"$sdkManager`" `"--sdk_root=$SdkRoot`" --licenses`""
        $nullProc = Start-Process -FilePath 'cmd.exe' -ArgumentList $licArgs -RedirectStandardInput $yesFile -RedirectStandardOutput $nullOut -RedirectStandardError $nullOut -NoNewWindow -Wait -PassThru
        [void]$nullProc

        $pkgArgs = ($Packages | ForEach-Object { "`"$_`"" }) -join ' '
        $instArgs = "/d /s /c `"`"$sdkManager`" `"--sdk_root=$SdkRoot`" --install $pkgArgs`""
        $instProc = Start-Process -FilePath 'cmd.exe' -ArgumentList $instArgs -RedirectStandardInput $yesFile -NoNewWindow -Wait -PassThru
        if ($instProc.ExitCode -ne 0) {
            throw "sdkmanager ออกจากระบบด้วยรหัส $($instProc.ExitCode)"
        }
    } finally {
        Remove-Item -Path $yesFile -Force -ErrorAction SilentlyContinue
        Remove-Item -Path $nullOut -Force -ErrorAction SilentlyContinue
    }
}

function Test-IsAdmin {
    try {
        $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
        $principal = New-Object Security.Principal.WindowsPrincipal($identity)
        return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch {
        return $false
    }
}

function Get-EmulatorAccelStatus {
    param([Parameter(Mandatory = $true)][string]$SdkRoot)
    $checkExe = Join-Path (Join-Path $SdkRoot 'emulator') 'emulator-check.exe'
    if (-not (Test-Path $checkExe)) {
        return [PSCustomObject]@{
            Installed = $false
            Available = $false
            ExitCode  = -1
            Output    = 'ยังไม่พบ emulator-check.exe'
        }
    }
    $oldEap = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $out = & $checkExe accel 2>&1
        $code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $oldEap
    }
    $text = (($out | ForEach-Object { $_.ToString() }) -join "`n").Trim()
    $available = ($code -eq 0) -or ($text -match '(is installed and usable|WHPX.*is installed|AEHD.*is installed|HAXM.*is installed)')
    return [PSCustomObject]@{
        Installed = $true
        Available = $available
        ExitCode  = $code
        Output    = $text
    }
}

function Get-RunningEmulatorSerial {
    param([Parameter(Mandatory = $true)][string]$SdkRoot)
    $adb = Join-Path (Join-Path $SdkRoot 'platform-tools') 'adb.exe'
    if (-not (Test-Path $adb)) {
        return $null
    }
    $oldEap = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $lines = & $adb devices 2>&1
    } finally {
        $ErrorActionPreference = $oldEap
    }
    foreach ($line in $lines) {
        $s = $line.ToString()
        if ($s -match '^(emulator-\d+)\s+device\b') {
            return $Matches[1]
        }
    }
    return $null
}
