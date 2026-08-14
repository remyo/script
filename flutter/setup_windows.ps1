#requires -Version 5.1
<#
.SYNOPSIS
Sets up a Windows workstation for Flutter development with FVM.

.DESCRIPTION
Installs desktop tools with winget, installs the latest standalone FVM release,
installs Flutter stable through FVM, and configures user-level SDK environment
variables. Run this script from a normal PowerShell window; winget installers can
request elevation when a package needs it.
#>
[CmdletBinding()]
param(
    [switch]$SkipApps,
    [switch]$UpdateFvm,
    [switch]$SkipDoctor
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol =
    [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

function Write-Step {
    param([Parameter(Mandatory = $true)][string]$Message)
    Write-Host "`n==> $Message" -ForegroundColor Cyan
}

function Add-UserPath {
    param([Parameter(Mandatory = $true)][string]$Directory)

    $fullPath = [IO.Path]::GetFullPath($Directory).TrimEnd('\')
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    $userParts = @()
    if ($userPath) {
        $userParts = @($userPath -split ';' | Where-Object { $_ })
    }

    if (-not ($userParts | Where-Object { $_.TrimEnd('\') -ieq $fullPath })) {
        $newUserPath = (($userParts + $fullPath) -join ';').Trim(';')
        [Environment]::SetEnvironmentVariable('Path', $newUserPath, 'User')
        Write-Host "Added to the user PATH: $fullPath"
    }

    $processParts = @($env:Path -split ';' | Where-Object { $_ })
    if (-not ($processParts | Where-Object { $_.TrimEnd('\') -ieq $fullPath })) {
        $env:Path = "$fullPath;$env:Path"
    }
}

function Install-WingetPackage {
    param(
        [Parameter(Mandatory = $true)][string]$Id,
        [Parameter(Mandatory = $true)][string]$Name
    )

    & winget list --id $Id --exact | Out-Null
    if ($LASTEXITCODE -eq 0) {
        Write-Host "$Name is already installed."
        return
    }

    Write-Step "Installing $Name"
    & winget install --id $Id --exact --accept-package-agreements --accept-source-agreements --silent
    if ($LASTEXITCODE -ne 0) {
        throw "winget could not install $Name ($Id). Exit code: $LASTEXITCODE"
    }
}

function Get-FvmReleaseAsset {
    $headers = @{ 'User-Agent' = 'rem-dev-setup-script' }
    $release = Invoke-RestMethod -Uri 'https://api.github.com/repos/conceptadev/fvm/releases/latest' -Headers $headers

    $architecture = $env:PROCESSOR_ARCHITEW6432
    if (-not $architecture) {
        $architecture = $env:PROCESSOR_ARCHITECTURE
    }
    $assetSuffix = if ($architecture -match 'ARM64') { 'windows-arm64.zip' } else { 'windows-x64.zip' }
    $asset = @($release.assets | Where-Object { $_.name -like "*-$assetSuffix" }) | Select-Object -First 1
    if (-not $asset) {
        throw "The latest FVM release does not contain a $assetSuffix archive."
    }
    return $asset
}

function Install-FvmStandalone {
    param([switch]$ForceUpdate)

    $existing = Get-Command fvm -ErrorAction SilentlyContinue
    if ($existing -and -not $ForceUpdate) {
        Write-Host "FVM is already installed at $($existing.Source)."
        return
    }

    $installDirectory = Join-Path $env:LOCALAPPDATA 'Programs\fvm'
    if ($existing -and ($existing.Source -notlike "$installDirectory*")) {
        Write-Warning "FVM is managed outside $installDirectory. It will not be overwritten."
        Write-Warning 'Update it using the package manager that originally installed it.'
        return
    }

    Write-Step 'Installing the latest standalone FVM release'
    $asset = Get-FvmReleaseAsset
    $temporaryDirectory = Join-Path ([IO.Path]::GetTempPath()) ("rem-fvm-" + [Guid]::NewGuid().ToString('N'))
    $archivePath = Join-Path $temporaryDirectory $asset.name
    $extractDirectory = Join-Path $temporaryDirectory 'extract'

    New-Item -ItemType Directory -Path $extractDirectory -Force | Out-Null
    try {
        Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $archivePath -UseBasicParsing

        if ($asset.digest -and ($asset.digest -match '^sha256:')) {
            $expectedHash = ($asset.digest -split ':', 2)[1]
            $actualHash = (Get-FileHash -Path $archivePath -Algorithm SHA256).Hash
            if ($actualHash -ine $expectedHash) {
                throw 'The downloaded FVM archive failed its SHA-256 integrity check.'
            }
        }

        Expand-Archive -Path $archivePath -DestinationPath $extractDirectory -Force
        $extractedExecutable = Get-ChildItem -Path $extractDirectory -Filter 'fvm.exe' -File -Recurse | Select-Object -First 1
        if (-not $extractedExecutable) {
            throw 'The FVM archive did not contain fvm.exe.'
        }

        New-Item -ItemType Directory -Path $installDirectory -Force | Out-Null
        Copy-Item -Path $extractedExecutable.FullName -Destination (Join-Path $installDirectory 'fvm.exe') -Force
    }
    finally {
        if (Test-Path -LiteralPath $temporaryDirectory) {
            Remove-Item -LiteralPath $temporaryDirectory -Recurse -Force
        }
    }

    Add-UserPath -Directory $installDirectory
}

if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    throw 'winget is required. Install Microsoft App Installer from the Microsoft Store, then run this script again.'
}

if (-not $SkipApps) {
    $packages = @(
        @{ Id = 'Git.Git'; Name = 'Git' },
        @{ Id = 'Microsoft.VisualStudioCode'; Name = 'Visual Studio Code' },
        @{ Id = 'Google.Chrome'; Name = 'Google Chrome' },
        @{ Id = 'Google.AndroidStudio'; Name = 'Android Studio' },
        @{ Id = 'Atlassian.Sourcetree'; Name = 'SourceTree' }
    )
    foreach ($package in $packages) {
        Install-WingetPackage -Id $package.Id -Name $package.Name
    }
} elseif (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    # FVM uses Git to download Flutter SDKs, so Git remains a hard requirement
    # even when optional desktop application installs are skipped.
    Install-WingetPackage -Id 'Git.Git' -Name 'Git'
}

# winget links newly installed command-line applications here.
$wingetLinks = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links'
if (Test-Path -LiteralPath $wingetLinks) {
    Add-UserPath -Directory $wingetLinks
}
$gitCommandDirectory = Join-Path $env:ProgramFiles 'Git\cmd'
if (Test-Path -LiteralPath $gitCommandDirectory -PathType Container) {
    Add-UserPath -Directory $gitCommandDirectory
}

Install-FvmStandalone -ForceUpdate:$UpdateFvm

$fvm = Get-Command fvm -ErrorAction SilentlyContinue
if (-not $fvm) {
    throw 'FVM was installed but is not available in this PowerShell session. Open a new PowerShell window and run the script again.'
}

Write-Step 'Installing Flutter stable through FVM'
& $fvm.Source install stable
if ($LASTEXITCODE -ne 0) {
    throw "FVM could not install Flutter stable. Exit code: $LASTEXITCODE"
}

& $fvm.Source global stable
if ($LASTEXITCODE -ne 0) {
    Write-Warning 'FVM could not make stable global. Enable Windows Developer Mode or rerun PowerShell as Administrator, then run: fvm global stable'
}

$fvmFlutterBin = Join-Path $env:USERPROFILE 'fvm\default\bin'
try {
    $contextOutput = & $fvm.Source api context --compress | Out-String
    if ($LASTEXITCODE -eq 0) {
        $fvmContext = $contextOutput | ConvertFrom-Json
        if ($fvmContext.context.globalCacheBinPath) {
            $fvmFlutterBin = $fvmContext.context.globalCacheBinPath
        }
    }
}
catch {
    Write-Warning 'Could not read FVM context; using the standard global SDK path.'
}
Add-UserPath -Directory $fvmFlutterBin

$androidSdk = Join-Path $env:LOCALAPPDATA 'Android\Sdk'
if (Test-Path -LiteralPath $androidSdk) {
    [Environment]::SetEnvironmentVariable('ANDROID_HOME', $androidSdk, 'User')
    [Environment]::SetEnvironmentVariable('ANDROID_SDK_ROOT', $androidSdk, 'User')
    $env:ANDROID_HOME = $androidSdk
    $env:ANDROID_SDK_ROOT = $androidSdk
    Add-UserPath -Directory (Join-Path $androidSdk 'platform-tools')
} else {
    Write-Warning 'Open Android Studio once and complete its Setup Wizard to install the Android SDK.'
}

$codeCommand = Get-Command code -ErrorAction SilentlyContinue
$codePath = if ($codeCommand) { $codeCommand.Source } else { $null }
if (-not $codePath) {
    $codeCandidate = Join-Path $env:LOCALAPPDATA 'Programs\Microsoft VS Code\bin\code.cmd'
    if (Test-Path -LiteralPath $codeCandidate) {
        $codePath = $codeCandidate
    }
}
if ($codePath) {
    Write-Step 'Installing the Flutter extension for Visual Studio Code'
    & $codePath --install-extension 'Dart-Code.flutter' --force
} else {
    Write-Warning 'Open a new PowerShell window, then install the VS Code extension Dart-Code.flutter.'
}

Write-Host "`nAndroid Studio: install the Flutter plugin from Settings > Plugins on first launch." -ForegroundColor Yellow
Write-Host "Then use this SDK folder in IDE settings: $(Split-Path -Parent $fvmFlutterBin)" -ForegroundColor Yellow

if (-not $SkipDoctor) {
    Write-Step 'Running Flutter doctor'
    & $fvm.Source flutter doctor -v
}

Write-Host "`nFlutter/FVM setup is complete. Open a new terminal before normal use." -ForegroundColor Green
