#requires -Version 5.1
<#
.SYNOPSIS
Updates workstation-level Vue/front-end tools.

.DESCRIPTION
Existing project dependencies and lockfiles are not changed. If run inside a
pnpm project, the script only reports outdated project packages.
#>
[CmdletBinding()]
param(
    [switch]$SkipApps,
    [switch]$SkipExtensions,
    [switch]$SkipDoctor
)

$ErrorActionPreference = 'Stop'

function Update-WingetPackage {
    param([Parameter(Mandatory = $true)][string]$Id)

    & winget list --id $Id --exact | Out-Null
    if ($LASTEXITCODE -ne 0) { return }
    & winget upgrade --id $Id --exact --accept-package-agreements --accept-source-agreements --silent
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "winget did not update $Id (it may already be current; exit code $LASTEXITCODE)."
    }
}

if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    throw 'winget is required. Install Microsoft App Installer first.'
}

if (-not $SkipApps) {
    Write-Host 'Updating front-end workstation applications...' -ForegroundColor Cyan
    @(
        'Git.Git',
        'GitHub.GitLFS',
        'Schniz.fnm',
        'jqlang.jq',
        'BurntSushi.ripgrep.MSVC',
        'sharkdp.fd',
        'Microsoft.VisualStudioCode',
        'Google.Chrome',
        'Atlassian.Sourcetree'
    ) | ForEach-Object { Update-WingetPackage -Id $_ }
}

$fnm = Get-Command fnm -ErrorAction SilentlyContinue
if (-not $fnm) { throw 'fnm is not available. Run setup_windows.ps1 first.' }
$environmentScript = & $fnm.Source env --use-on-cd --shell powershell | Out-String
if ($LASTEXITCODE -ne 0) { throw 'fnm could not initialize the current shell.' }
Invoke-Expression $environmentScript

Write-Host "`nUpdating Node.js LTS and pnpm..." -ForegroundColor Cyan
& $fnm.Source install --lts --use
if ($LASTEXITCODE -ne 0) { throw 'fnm could not install Node.js LTS.' }
$nodeVersion = (& $fnm.Source current | Out-String).Trim()
if (($LASTEXITCODE -ne 0) -or (-not $nodeVersion)) { throw 'fnm could not determine the selected Node.js version.' }
& $fnm.Source default $nodeVersion
if ($LASTEXITCODE -ne 0) { throw 'fnm could not set the default Node.js version.' }

$npm = Get-Command npm -ErrorAction Stop
& $npm.Source install --global 'pnpm@latest'
if ($LASTEXITCODE -ne 0) { throw 'npm could not update pnpm.' }

if (-not $SkipExtensions) {
    $code = Get-Command code -ErrorAction SilentlyContinue
    if ($code) {
        @(
            'Vue.volar',
            'dbaeumer.vscode-eslint',
            'esbenp.prettier-vscode',
            'EditorConfig.EditorConfig'
        ) | ForEach-Object {
            & $code.Source --install-extension $_ --force
            if ($LASTEXITCODE -ne 0) { Write-Warning "VS Code could not update extension $_." }
        }
    }
}

$packagePath = Join-Path (Get-Location).Path 'package.json'
$lockPath = Join-Path (Get-Location).Path 'pnpm-lock.yaml'
$pnpm = Get-Command pnpm -ErrorAction SilentlyContinue
if ($pnpm -and (Test-Path -LiteralPath $packagePath -PathType Leaf) -and
    (Test-Path -LiteralPath $lockPath -PathType Leaf)) {
    Write-Host "`nOutdated packages in the current project (report only):" -ForegroundColor Cyan
    & $pnpm.Source outdated
    Write-Host 'Review updates manually; package.json and pnpm-lock.yaml were not changed.' -ForegroundColor Yellow
}

if (-not $SkipDoctor) {
    & (Join-Path $PSScriptRoot 'doctor.ps1')
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

Write-Host "`nFront-end workstation tools are up to date." -ForegroundColor Green
