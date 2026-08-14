#requires -Version 5.1
<#
.SYNOPSIS
Creates a new Flutter project and pins its SDK with FVM.

.EXAMPLE
.\new_project.ps1 -Name my_app -Organization com.example
#>
[CmdletBinding()]
param(
    [string]$Name,
    [string]$Organization = 'com.example',
    [string]$ParentDirectory = (Get-Location).Path,
    [string]$FlutterVersion = 'stable',
    [switch]$NoGit
)

$ErrorActionPreference = 'Stop'

if (-not $Name) {
    $Name = Read-Host 'Flutter project name (lowercase_with_underscores)'
}
if ($Name -notmatch '^[a-z][a-z0-9_]*$') {
    throw 'Project name must start with a lowercase letter and contain only lowercase letters, numbers, and underscores.'
}
if ($Organization -notmatch '^[A-Za-z][A-Za-z0-9]*(\.[A-Za-z][A-Za-z0-9]*)+$') {
    throw 'Organization must be a reverse-domain identifier such as com.example.'
}

$parentPath = [IO.Path]::GetFullPath($ParentDirectory)
if (-not (Test-Path -LiteralPath $parentPath -PathType Container)) {
    throw "Parent directory does not exist: $parentPath"
}
$targetPath = Join-Path $parentPath $Name
if (Test-Path -LiteralPath $targetPath) {
    throw "Target already exists: $targetPath"
}

$fvm = Get-Command fvm -ErrorAction SilentlyContinue
if (-not $fvm) {
    throw 'FVM is required. Run setup_windows.ps1 first.'
}

Write-Host "Installing Flutter $FlutterVersion with FVM..." -ForegroundColor Cyan
& $fvm.Source install $FlutterVersion
if ($LASTEXITCODE -ne 0) { throw 'FVM could not install the requested Flutter version.' }

& $fvm.Source global $FlutterVersion
if ($LASTEXITCODE -ne 0) {
    throw 'FVM could not select the requested global SDK. Enable Windows Developer Mode and try again.'
}

Push-Location $parentPath
try {
    & $fvm.Source flutter create --org $Organization $Name
    if ($LASTEXITCODE -ne 0) { throw 'flutter create failed.' }

    Push-Location $targetPath
    try {
        if ($FlutterVersion -eq 'stable') {
            & $fvm.Source use stable --pin
        } else {
            & $fvm.Source use $FlutterVersion
        }
        if ($LASTEXITCODE -ne 0) { throw 'FVM could not pin the project SDK.' }

        & $fvm.Source flutter pub get
        if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed.' }

        if (-not $NoGit -and -not (Test-Path -LiteralPath (Join-Path $targetPath '.git'))) {
            $git = Get-Command git -ErrorAction SilentlyContinue
            if ($git) {
                & $git.Source init
                if ($LASTEXITCODE -ne 0) { Write-Warning 'Git initialization failed.' }
            } else {
                Write-Warning 'Git is not available, so the repository was not initialized.'
            }
        }
    }
    finally {
        Pop-Location
    }
}
finally {
    Pop-Location
}

Write-Host "`nCreated Flutter project: $targetPath" -ForegroundColor Green
Write-Host "Run: cd `"$targetPath`"; fvm flutter run"
