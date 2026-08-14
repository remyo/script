#requires -Version 5.1
<#
.SYNOPSIS
Checks a Windows Vue/front-end development environment without changing it.
#>
[CmdletBinding()]
param(
    [string]$ProjectPath = (Get-Location).Path
)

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
    if ($Required) { Write-Result FAIL "$Label is not available on PATH." }
    else { Write-Result WARN "$Label is not available on PATH." }
    return $null
}

function Test-VueNodeVersion {
    param([Parameter(Mandatory = $true)][string]$RawVersion)

    $clean = $RawVersion.Trim().TrimStart('v')
    try { $version = [Version]$clean }
    catch {
        Write-Result WARN "Could not parse Node.js version: $RawVersion"
        return
    }

    # Current create-vue requirement: Node ^22.18.0 or >=24.12.0.
    $supported = (($version.Major -eq 22) -and ($version -ge [Version]'22.18.0')) -or
                 ($version -ge [Version]'24.12.0')
    if ($supported) {
        Write-Result OK "Node.js $version satisfies the current Vue toolchain requirement."
    } else {
        Write-Result FAIL "Node.js $version is too old for current create-vue. Run update.ps1."
    }
}

Write-Host "Vue/front-end development environment doctor`n" -ForegroundColor Cyan
Write-Host "Windows: $([Environment]::OSVersion.VersionString)"
Write-Host "PowerShell: $($PSVersionTable.PSVersion)"

$git = Test-Command -Name 'git' -Label 'Git' -Required
if ($git) { & $git.Source --version }

$gitLfs = Test-Command -Name 'git-lfs' -Label 'Git LFS'
if ($gitLfs) { & $gitLfs.Source version }

$fnm = Test-Command -Name 'fnm' -Label 'fnm' -Required
if ($fnm) { & $fnm.Source --version }

$node = Test-Command -Name 'node' -Label 'Node.js' -Required
if ($node) {
    $nodeVersion = (& $node.Source --version | Out-String).Trim()
    Test-VueNodeVersion -RawVersion $nodeVersion
}

$npm = Test-Command -Name 'npm' -Label 'npm' -Required
if ($npm) { & $npm.Source --version }

$pnpm = Test-Command -Name 'pnpm' -Label 'pnpm' -Required
if ($pnpm) { & $pnpm.Source --version }

Test-Command -Name 'code' -Label 'Visual Studio Code command' | Out-Null
Test-Command -Name 'rg' -Label 'ripgrep' | Out-Null
Test-Command -Name 'jq' -Label 'jq' | Out-Null

$resolvedProject = $null
try { $resolvedProject = (Resolve-Path -LiteralPath $ProjectPath -ErrorAction Stop).Path }
catch { Write-Result WARN "Project path does not exist: $ProjectPath" }

if ($resolvedProject) {
    $packagePath = Join-Path $resolvedProject 'package.json'
    if (Test-Path -LiteralPath $packagePath -PathType Leaf) {
        try {
            $package = Get-Content -LiteralPath $packagePath -Raw | ConvertFrom-Json
            $vueVersion = $null
            if ($package.dependencies -and $package.dependencies.vue) { $vueVersion = $package.dependencies.vue }
            if (-not $vueVersion -and $package.devDependencies -and $package.devDependencies.vue) {
                $vueVersion = $package.devDependencies.vue
            }

            if ($vueVersion) {
                Write-Result OK "Vue project detected at $resolvedProject (vue $vueVersion)."
                $lockPath = Join-Path $resolvedProject 'pnpm-lock.yaml'
                if (Test-Path -LiteralPath $lockPath -PathType Leaf) {
                    Write-Result OK 'pnpm-lock.yaml is present.'
                } else {
                    Write-Result WARN 'pnpm-lock.yaml is missing; dependency installs may not be reproducible.'
                }

                if (-not (Test-Path -LiteralPath (Join-Path $resolvedProject 'node_modules') -PathType Container)) {
                    Write-Result WARN 'node_modules is missing. Run: pnpm install'
                }
            } else {
                Write-Result WARN "package.json exists, but it does not declare Vue: $resolvedProject"
            }
        }
        catch {
            Write-Result FAIL "package.json is invalid JSON: $($_.Exception.Message)"
        }
    } else {
        Write-Host "[INFO] No package.json in $resolvedProject; only workstation tools were checked."
    }
}

Write-Host "`nSummary: $script:Failures failure(s), $script:Warnings warning(s)."
if ($script:Failures -gt 0) { exit 1 }
exit 0
