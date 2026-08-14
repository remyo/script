#requires -Version 5.1
<#
.SYNOPSIS
Safely removes generated files from a validated Vue project.

.DESCRIPTION
Preserves source files, package.json, and lockfiles. By default, reinstalls
dependencies with pnpm after removing node_modules and build/test output.

.EXAMPLE
.\clean.ps1 -ProjectPath C:\src\customer-portal

.EXAMPLE
.\clean.ps1 -Force -NoInstall
#>
[CmdletBinding()]
param(
    [string]$ProjectPath = (Get-Location).Path,
    [switch]$Force,
    [switch]$NoInstall
)

$ErrorActionPreference = 'Stop'

$resolvedProject = (Resolve-Path -LiteralPath $ProjectPath -ErrorAction Stop).Path.TrimEnd('\')
$projectRoot = [IO.Path]::GetPathRoot($resolvedProject).TrimEnd('\')
$userRoot = [IO.Path]::GetFullPath($env:USERPROFILE).TrimEnd('\')
if (($resolvedProject -ieq $projectRoot) -or ($resolvedProject -ieq $userRoot)) {
    throw 'Refusing to clean a drive root or the user profile directory.'
}

$packagePath = Join-Path $resolvedProject 'package.json'
if (-not (Test-Path -LiteralPath $packagePath -PathType Leaf)) {
    throw "Not a JavaScript project: package.json is missing from $resolvedProject"
}

try {
    $package = Get-Content -LiteralPath $packagePath -Raw | ConvertFrom-Json
}
catch {
    throw "package.json is invalid JSON: $($_.Exception.Message)"
}

$vueVersion = $null
if ($package.dependencies -and $package.dependencies.vue) { $vueVersion = $package.dependencies.vue }
if (-not $vueVersion -and $package.devDependencies -and $package.devDependencies.vue) {
    $vueVersion = $package.devDependencies.vue
}
if (-not $vueVersion) {
    throw 'package.json does not declare Vue. Nothing was removed.'
}

$relativeTargets = @('node_modules', 'dist', 'coverage', '.vite')
$existingTargets = @()
foreach ($relativeTarget in $relativeTargets) {
    $candidate = [IO.Path]::GetFullPath((Join-Path $resolvedProject $relativeTarget))
    $requiredPrefix = $resolvedProject + [IO.Path]::DirectorySeparatorChar
    if (-not $candidate.StartsWith($requiredPrefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Unsafe cleanup target rejected: $candidate"
    }
    if (Test-Path -LiteralPath $candidate) { $existingTargets += $candidate }
}

Write-Host "Vue project: $resolvedProject (vue $vueVersion)" -ForegroundColor Cyan
if ($existingTargets.Count -eq 0) {
    Write-Host 'No generated directories are currently present.'
} else {
    Write-Host 'Directories to remove:' -ForegroundColor Yellow
    $existingTargets | ForEach-Object { Write-Host "  $_" }
}
Write-Host 'package.json and all lockfiles will be preserved.' -ForegroundColor Green

if (-not $Force) {
    $answer = Read-Host 'Continue? [y/N]'
    if ($answer -notmatch '^(y|yes)$') {
        Write-Host 'Cancelled. No files were changed.'
        exit 0
    }
}

foreach ($target in $existingTargets) {
    Remove-Item -LiteralPath $target -Recurse -Force
}

if (-not $NoInstall) {
    $pnpm = Get-Command pnpm -ErrorAction SilentlyContinue
    if (-not $pnpm) {
        throw 'Generated directories were removed, but pnpm is unavailable. Run pnpm install after fixing PATH.'
    }
    Push-Location $resolvedProject
    try {
        & $pnpm.Source install
        if ($LASTEXITCODE -ne 0) { throw 'pnpm install failed.' }
    }
    finally {
        Pop-Location
    }
}

Write-Host 'Vue project cleanup completed.' -ForegroundColor Green
