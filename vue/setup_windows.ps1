#requires -Version 5.1
<#
.SYNOPSIS
Sets up a Windows workstation for modern Vue front-end development.

.DESCRIPTION
Installs workstation applications with winget, configures fnm with the current
Node.js LTS release, installs pnpm, and installs editor extensions. Vue, Vite,
TypeScript, ESLint, and test tools remain project-local through create-vue.
#>
[CmdletBinding()]
param(
    [switch]$SkipApps,
    [switch]$SkipExtensions,
    [switch]$SkipDoctor
)

$ErrorActionPreference = 'Stop'

function Write-Step {
    param([Parameter(Mandatory = $true)][string]$Message)
    Write-Host "`n==> $Message" -ForegroundColor Cyan
}

function Add-UserPath {
    param([Parameter(Mandatory = $true)][string]$Directory)

    $fullPath = [IO.Path]::GetFullPath($Directory).TrimEnd('\')
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    $userParts = @()
    if ($userPath) { $userParts = @($userPath -split ';' | Where-Object { $_ }) }
    if (-not ($userParts | Where-Object { $_.TrimEnd('\') -ieq $fullPath })) {
        [Environment]::SetEnvironmentVariable('Path', (($userParts + $fullPath) -join ';').Trim(';'), 'User')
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

function Initialize-Fnm {
    $fnm = Get-Command fnm -ErrorAction SilentlyContinue
    if (-not $fnm) {
        throw 'fnm is installed but is not available. Open a new PowerShell window and run this script again.'
    }

    $environmentScript = & $fnm.Source env --use-on-cd --shell powershell | Out-String
    if ($LASTEXITCODE -ne 0) { throw 'fnm could not initialize the current shell.' }
    Invoke-Expression $environmentScript
    return $fnm
}

function Add-FnmProfileBlock {
    $profilePath = $PROFILE.CurrentUserCurrentHost
    $profileDirectory = Split-Path -Parent $profilePath
    if (-not (Test-Path -LiteralPath $profileDirectory)) {
        New-Item -ItemType Directory -Path $profileDirectory -Force | Out-Null
    }
    if (-not (Test-Path -LiteralPath $profilePath)) {
        New-Item -ItemType File -Path $profilePath -Force | Out-Null
    }

    $startMarker = '# >>> rem-dev fnm setup >>>'
    $endMarker = '# <<< rem-dev fnm setup <<<'
    $profileText = Get-Content -LiteralPath $profilePath -Raw
    if ($profileText -notmatch [Regex]::Escape($startMarker)) {
        $block = @"

$startMarker
fnm env --use-on-cd --shell powershell | Out-String | Invoke-Expression
$endMarker
"@
        Add-Content -LiteralPath $profilePath -Value $block -Encoding UTF8
        Write-Host "Configured fnm in $profilePath"
    } else {
        Write-Host 'The fnm PowerShell profile block already exists.'
    }
}

function Find-CodeCommand {
    $code = Get-Command code -ErrorAction SilentlyContinue
    if ($code) { return $code.Source }

    $candidate = Join-Path $env:LOCALAPPDATA 'Programs\Microsoft VS Code\bin\code.cmd'
    if (Test-Path -LiteralPath $candidate) { return $candidate }
    return $null
}

if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    throw 'winget is required. Install Microsoft App Installer from the Microsoft Store, then run this script again.'
}

if (-not $SkipApps) {
    $packages = @(
        @{ Id = 'Git.Git'; Name = 'Git' },
        @{ Id = 'GitHub.GitLFS'; Name = 'Git LFS' },
        @{ Id = 'Schniz.fnm'; Name = 'Fast Node Manager (fnm)' },
        @{ Id = 'jqlang.jq'; Name = 'jq' },
        @{ Id = 'BurntSushi.ripgrep.MSVC'; Name = 'ripgrep' },
        @{ Id = 'sharkdp.fd'; Name = 'fd' },
        @{ Id = 'Microsoft.VisualStudioCode'; Name = 'Visual Studio Code' },
        @{ Id = 'Google.Chrome'; Name = 'Google Chrome' },
        @{ Id = 'Atlassian.Sourcetree'; Name = 'SourceTree' }
    )
    foreach ($package in $packages) {
        Install-WingetPackage -Id $package.Id -Name $package.Name
    }
}

$wingetLinks = Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links'
if (Test-Path -LiteralPath $wingetLinks) {
    Add-UserPath -Directory $wingetLinks
}

Add-FnmProfileBlock
$fnm = Initialize-Fnm

Write-Step 'Installing and selecting the current Node.js LTS release'
& $fnm.Source install --lts --use
if ($LASTEXITCODE -ne 0) { throw 'fnm could not install Node.js LTS.' }
$nodeVersion = (& $fnm.Source current | Out-String).Trim()
if (($LASTEXITCODE -ne 0) -or (-not $nodeVersion)) { throw 'fnm could not determine the selected Node.js version.' }
& $fnm.Source default $nodeVersion
if ($LASTEXITCODE -ne 0) { throw 'fnm could not set the default Node.js version.' }

$npm = Get-Command npm -ErrorAction SilentlyContinue
if (-not $npm) { throw 'npm is unavailable after installing Node.js.' }
Write-Step 'Installing the pnpm package manager'
& $npm.Source install --global 'pnpm@latest'
if ($LASTEXITCODE -ne 0) { throw 'npm could not install pnpm.' }

if (-not $SkipExtensions) {
    $codePath = Find-CodeCommand
    if ($codePath) {
        Write-Step 'Installing Visual Studio Code front-end extensions'
        @(
            'Vue.volar',
            'dbaeumer.vscode-eslint',
            'esbenp.prettier-vscode',
            'EditorConfig.EditorConfig'
        ) | ForEach-Object {
            & $codePath --install-extension $_ --force
            if ($LASTEXITCODE -ne 0) { Write-Warning "VS Code could not install extension $_." }
        }
    } else {
        Write-Warning 'Open a new PowerShell window and rerun this script to install the VS Code extensions.'
    }
}

if (-not $SkipDoctor) {
    $doctorScript = Join-Path $PSScriptRoot 'doctor.ps1'
    if (Test-Path -LiteralPath $doctorScript -PathType Leaf) {
        & $doctorScript
    }
}

Write-Host "`nVue front-end setup is complete. Open a new terminal before normal use." -ForegroundColor Green
Write-Host 'Create projects with new_project.ps1; Vue and Vite are intentionally not installed globally.' -ForegroundColor Yellow
