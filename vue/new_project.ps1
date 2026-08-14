#requires -Version 5.1
<#
.SYNOPSIS
Creates a Vite-based Vue project with the official create-vue scaffolder.

.EXAMPLE
.\new_project.ps1 -Name customer-portal -ParentDirectory C:\src
#>
[CmdletBinding()]
param(
    [string]$Name,
    [string]$ParentDirectory = (Get-Location).Path,
    [switch]$NoInstall,
    [switch]$NoGit
)

$ErrorActionPreference = 'Stop'

if (-not $Name) {
    $Name = Read-Host 'Vue project name (lowercase, no spaces)'
}
if ($Name -notmatch '^[a-z0-9][a-z0-9._-]*$') {
    throw 'Project name must be lowercase, start with a letter or number, and contain only letters, numbers, dots, underscores, or hyphens.'
}

$parentPath = [IO.Path]::GetFullPath($ParentDirectory)
if (-not (Test-Path -LiteralPath $parentPath -PathType Container)) {
    throw "Parent directory does not exist: $parentPath"
}
$targetPath = Join-Path $parentPath $Name
if (Test-Path -LiteralPath $targetPath) {
    throw "Target already exists: $targetPath"
}

$pnpm = Get-Command pnpm -ErrorAction SilentlyContinue
if (-not $pnpm) {
    throw 'pnpm is required. Run setup_windows.ps1 first.'
}

Write-Host 'Starting the official create-vue prompts...' -ForegroundColor Cyan
Write-Host 'TypeScript, Router, Pinia, Vitest, E2E, ESLint, and Prettier can be selected per project.' -ForegroundColor Yellow

Push-Location $parentPath
try {
    & $pnpm.Source create 'vue@latest' $Name
    if ($LASTEXITCODE -ne 0) { throw 'create-vue failed.' }

    if (-not (Test-Path -LiteralPath $targetPath -PathType Container)) {
        throw "create-vue finished without creating $targetPath"
    }

    Push-Location $targetPath
    try {
        if (-not $NoInstall) {
            & $pnpm.Source install
            if ($LASTEXITCODE -ne 0) { throw 'pnpm install failed.' }
        }

        $node = Get-Command node -ErrorAction SilentlyContinue
        if ($node) {
            $nodeVersion = (& $node.Source --version | Out-String).Trim().TrimStart('v')
            Set-Content -LiteralPath (Join-Path $targetPath '.node-version') -Value $nodeVersion -Encoding ASCII
        }

        if (-not $NoGit -and -not (Test-Path -LiteralPath (Join-Path $targetPath '.git'))) {
            $git = Get-Command git -ErrorAction SilentlyContinue
            if ($git) {
                & $git.Source init
                if ($LASTEXITCODE -ne 0) { Write-Warning 'Git initialization failed.' }
            } else {
                Write-Warning 'Git is unavailable, so the repository was not initialized.'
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

Write-Host "`nCreated Vue project: $targetPath" -ForegroundColor Green
if ($NoInstall) {
    Write-Host "Run: cd `"$targetPath`"; pnpm install; pnpm dev"
} else {
    Write-Host "Run: cd `"$targetPath`"; pnpm dev"
}
