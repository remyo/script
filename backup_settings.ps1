[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string]$Destination
)

$ErrorActionPreference = 'Stop'

if (-not $Destination) {
    $timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $Destination = Join-Path (Get-Location) "dev-settings-backup-$timestamp"
}

if (Test-Path -LiteralPath $Destination) {
    throw "Destination already exists: $Destination"
}

$sshDestination = Join-Path $Destination 'ssh-public'
New-Item -ItemType Directory -Path $sshDestination -Force | Out-Null

$environmentLines = @(
    "Created: $([DateTime]::UtcNow.ToString('o'))"
    "Computer: $env:COMPUTERNAME"
    "PowerShell: $($PSVersionTable.PSVersion)"
    ''
    'Tool locations and versions'
)

foreach ($commandName in @('winget', 'git', 'fvm', 'flutter', 'dart', 'fnm', 'node', 'npm', 'pnpm', 'code')) {
    $command = Get-Command $commandName -ErrorAction SilentlyContinue
    if ($command) {
        $environmentLines += "$commandName`: $($command.Source)"
        try {
            $environmentLines += (& $commandName --version 2>&1 | Select-Object -First 3 | Out-String).Trim()
        }
        catch {
            $environmentLines += "Version unavailable: $($_.Exception.Message)"
        }
    }
}

$environmentLines | Set-Content -LiteralPath (Join-Path $Destination 'environment.txt') -Encoding UTF8

if (Get-Command winget -ErrorAction SilentlyContinue) {
    winget export --output (Join-Path $Destination 'winget-packages.json') --accept-source-agreements | Out-Null
}

if (Get-Command code -ErrorAction SilentlyContinue) {
    code --list-extensions | Sort-Object | Set-Content -LiteralPath (Join-Path $Destination 'vscode-extensions.txt') -Encoding UTF8
}

if (Get-Command fvm -ErrorAction SilentlyContinue) {
    fvm list 2>&1 | Set-Content -LiteralPath (Join-Path $Destination 'fvm-versions.txt') -Encoding UTF8
}

if (Get-Command fnm -ErrorAction SilentlyContinue) {
    fnm list 2>&1 | Set-Content -LiteralPath (Join-Path $Destination 'node-versions.txt') -Encoding UTF8
}

if (Get-Command git -ErrorAction SilentlyContinue) {
    @(
        "user.name=$(git config --global --get user.name 2>$null)"
        "user.email=$(git config --global --get user.email 2>$null)"
        "init.defaultBranch=$(git config --global --get init.defaultBranch 2>$null)"
    ) | Set-Content -LiteralPath (Join-Path $Destination 'git-settings.txt') -Encoding UTF8
}

$sshSource = Join-Path $HOME '.ssh'
if (Test-Path -LiteralPath $sshSource) {
    $sshConfig = Join-Path $sshSource 'config'
    if (Test-Path -LiteralPath $sshConfig) {
        Copy-Item -LiteralPath $sshConfig -Destination $sshDestination
    }
    Get-ChildItem -LiteralPath $sshSource -Filter '*.pub' -File -ErrorAction SilentlyContinue |
        Copy-Item -Destination $sshDestination
}

@'
This backup intentionally excludes SSH private keys, credentials, PowerShell
profiles, environment variables, and tokens. Review every file before sharing
or committing the backup.
'@ | Set-Content -LiteralPath (Join-Path $Destination 'README.txt') -Encoding UTF8

Write-Host "Development settings backup created at: $Destination" -ForegroundColor Green
