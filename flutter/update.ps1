#requires -Version 5.1
<#
.SYNOPSIS
Updates workstation-level Flutter tools, then runs the Flutter doctor.

.DESCRIPTION
This script does not change dependencies in existing projects. Project package
updates should be reviewed and committed separately.
#>
[CmdletBinding()]
param(
    [switch]$SkipApps,
    [switch]$SkipDoctor
)

$ErrorActionPreference = 'Stop'

function Update-WingetPackage {
    param([Parameter(Mandatory = $true)][string]$Id)

    & winget list --id $Id --exact | Out-Null
    if ($LASTEXITCODE -ne 0) { return }

    & winget upgrade --id $Id --exact --accept-package-agreements --accept-source-agreements --silent
    if (($LASTEXITCODE -ne 0) -and ($LASTEXITCODE -ne -1978335189)) {
        Write-Warning "winget could not update $Id (exit code $LASTEXITCODE)."
    }
}

if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    throw 'winget is required. Install Microsoft App Installer first.'
}

if (-not $SkipApps) {
    Write-Host 'Updating Flutter workstation applications...' -ForegroundColor Cyan
    @(
        'Git.Git',
        'Microsoft.VisualStudioCode',
        'Google.Chrome',
        'Google.AndroidStudio',
        'Atlassian.Sourcetree'
    ) | ForEach-Object { Update-WingetPackage -Id $_ }
}

$setupScript = Join-Path $PSScriptRoot 'setup_windows.ps1'
if (-not (Test-Path -LiteralPath $setupScript -PathType Leaf)) {
    throw "Required script not found: $setupScript"
}

# setup_windows.ps1 safely refreshes a standalone FVM install and then resolves
# the current stable Flutter channel. It skips application installs here because
# those were handled above.
& $setupScript -SkipApps -UpdateFvm -SkipDoctor

if (-not $SkipDoctor) {
    $doctorScript = Join-Path $PSScriptRoot 'doctor.ps1'
    & $doctorScript
    if ($LASTEXITCODE -ne 0) {
        exit $LASTEXITCODE
    }
}

Write-Host "`nFlutter workstation tools are up to date." -ForegroundColor Green
Write-Host 'Existing project dependencies were not changed.' -ForegroundColor Yellow
