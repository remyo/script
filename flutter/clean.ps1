#requires -Version 5.1
<#
.SYNOPSIS
Safely cleans a validated Flutter project.

.EXAMPLE
.\clean.ps1

.EXAMPLE
.\clean.ps1 -ProjectPath C:\src\my_app -Force -NoPubGet
#>
[CmdletBinding()]
param(
    [string]$ProjectPath = (Get-Location).Path,
    [switch]$Force,
    [switch]$NoPubGet
)

$ErrorActionPreference = 'Stop'

$resolvedProject = (Resolve-Path -LiteralPath $ProjectPath -ErrorAction Stop).Path.TrimEnd('\')
$projectRoot = [IO.Path]::GetPathRoot($resolvedProject).TrimEnd('\')
$userRoot = [IO.Path]::GetFullPath($env:USERPROFILE).TrimEnd('\')
if (($resolvedProject -ieq $projectRoot) -or ($resolvedProject -ieq $userRoot)) {
    throw 'Refusing to clean a drive root or the user profile directory.'
}

$pubspecPath = Join-Path $resolvedProject 'pubspec.yaml'
$libPath = Join-Path $resolvedProject 'lib'
if (-not (Test-Path -LiteralPath $pubspecPath -PathType Leaf)) {
    throw "Not a Flutter project: pubspec.yaml is missing from $resolvedProject"
}
if (-not (Test-Path -LiteralPath $libPath -PathType Container)) {
    throw "Not a Flutter application: lib is missing from $resolvedProject"
}
$pubspec = Get-Content -LiteralPath $pubspecPath -Raw
if ($pubspec -notmatch '(?m)^[ \t]*flutter:[ \t]*(?:#.*)?\r?\n[ \t]+sdk:[ \t]*flutter[ \t]*(?:#.*)?$') {
    throw 'The pubspec does not declare the Flutter SDK. Nothing was cleaned.'
}

Write-Host "Flutter project: $resolvedProject" -ForegroundColor Cyan
Write-Host 'This runs flutter clean and removes generated build output.' -ForegroundColor Yellow
if (-not $Force) {
    $answer = Read-Host 'Continue? [y/N]'
    if ($answer -notmatch '^(y|yes)$') {
        Write-Host 'Cancelled. No files were changed.'
        exit 0
    }
}

$fvm = Get-Command fvm -ErrorAction SilentlyContinue
$flutter = Get-Command flutter -ErrorAction SilentlyContinue
if (-not $fvm -and -not $flutter) {
    throw 'Neither FVM nor Flutter is available on PATH.'
}

Push-Location $resolvedProject
try {
    if ($fvm) {
        & $fvm.Source flutter clean
    } else {
        & $flutter.Source clean
    }
    if ($LASTEXITCODE -ne 0) { throw 'flutter clean failed.' }

    if (-not $NoPubGet) {
        if ($fvm) {
            & $fvm.Source flutter pub get
        } else {
            & $flutter.Source pub get
        }
        if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed.' }
    }
}
finally {
    Pop-Location
}

Write-Host 'Flutter project cleanup completed.' -ForegroundColor Green
