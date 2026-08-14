#requires -Version 5.1
<#
.SYNOPSIS
Checks a Windows Flutter/FVM development environment without changing it.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Continue'
$script:Failures = 0
$script:Warnings = 0

function Write-Result {
    param(
        [Parameter(Mandatory = $true)][ValidateSet('OK', 'WARN', 'FAIL')][string]$State,
        [Parameter(Mandatory = $true)][string]$Message
    )
    $color = switch ($State) {
        'OK' { 'Green' }
        'WARN' { 'Yellow' }
        'FAIL' { 'Red' }
    }
    Write-Host ("[{0,-4}] {1}" -f $State, $Message) -ForegroundColor $color
    if ($State -eq 'FAIL') { $script:Failures++ }
    if ($State -eq 'WARN') { $script:Warnings++ }
}

function Test-Command {
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Label,
        [switch]$Required
    )
    $command = Get-Command $Name -ErrorAction SilentlyContinue
    if ($command) {
        Write-Result OK "${Label}: $($command.Source)"
        return $command
    }
    if ($Required) {
        Write-Result FAIL "$Label is not available on PATH."
    } else {
        Write-Result WARN "$Label is not available on PATH."
    }
    return $null
}

Write-Host "Flutter development environment doctor`n" -ForegroundColor Cyan
Write-Host "Windows: $([Environment]::OSVersion.VersionString)"
Write-Host "PowerShell: $($PSVersionTable.PSVersion)"

$git = Test-Command -Name 'git' -Label 'Git' -Required
if ($git) { & $git.Source --version }

$fvm = Test-Command -Name 'fvm' -Label 'FVM' -Required
if ($fvm) {
    & $fvm.Source --version
    if ($LASTEXITCODE -ne 0) { Write-Result FAIL 'FVM could not report its version.' }

    & $fvm.Source doctor
    if ($LASTEXITCODE -ne 0) { Write-Result WARN 'FVM doctor reported a problem.' }

    & $fvm.Source flutter --version
    if ($LASTEXITCODE -ne 0) {
        Write-Result FAIL 'FVM cannot run Flutter. Try: fvm install stable; fvm global stable'
    } else {
        Write-Result OK 'FVM can run Flutter.'
    }
}

$flutter = Test-Command -Name 'flutter' -Label 'Global Flutter command'
if ($flutter) { & $flutter.Source --version }

$dart = Test-Command -Name 'dart' -Label 'Global Dart command'
if ($dart) { & $dart.Source --version }

$androidSdk = $env:ANDROID_SDK_ROOT
if (-not $androidSdk) { $androidSdk = $env:ANDROID_HOME }
if (-not $androidSdk) { $androidSdk = Join-Path $env:LOCALAPPDATA 'Android\Sdk' }
if (Test-Path -LiteralPath $androidSdk -PathType Container) {
    Write-Result OK "Android SDK: $androidSdk"
} else {
    Write-Result WARN "Android SDK was not found at $androidSdk. Complete Android Studio's Setup Wizard."
}

$adb = Test-Command -Name 'adb' -Label 'Android Debug Bridge'
if ($adb) { & $adb.Source version }

$java = Test-Command -Name 'java' -Label 'Java'
if ($java) { & $java.Source -version }

Test-Command -Name 'code' -Label 'Visual Studio Code command' | Out-Null

if ($fvm) {
    Write-Host "`nDetailed Flutter doctor:" -ForegroundColor Cyan
    & $fvm.Source flutter doctor -v
    if ($LASTEXITCODE -ne 0) {
        Write-Result FAIL 'flutter doctor reported unresolved requirements.'
    }
}

Write-Host "`nSummary: $script:Failures failure(s), $script:Warnings warning(s)."
if ($script:Failures -gt 0) { exit 1 }
exit 0
