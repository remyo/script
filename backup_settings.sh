#!/usr/bin/env bash

set -Eeuo pipefail

usage() {
  cat <<EOF
Create a safe, portable inventory of macOS development settings.

Usage: ${0##*/} [destination]

The backup includes package lists, tool versions, editor extensions, selected
Git identity settings, SSH public keys, and SSH host configuration. It never
copies SSH private keys, credentials, environment secrets, or tokens.
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi
[[ $# -le 1 ]] || { usage >&2; exit 2; }

TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
DESTINATION="${1:-$PWD/dev-settings-backup-$TIMESTAMP}"
[[ ! -e "$DESTINATION" ]] || {
  printf 'Destination already exists: %s\n' "$DESTINATION" >&2
  exit 1
}

mkdir -p "$DESTINATION/ssh-public"

{
  printf 'Created: %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  printf 'Computer: %s\n' "$(scutil --get ComputerName 2>/dev/null || hostname)"
  printf 'Architecture: %s\n' "$(uname -m)"
  sw_vers 2>/dev/null || true
  printf '\nTool versions\n'
  for command_name in brew git fvm flutter dart node npm pnpm pod; do
    if command -v "$command_name" >/dev/null 2>&1; then
      printf '%-10s %s\n' "$command_name" "$(command -v "$command_name")"
      "$command_name" --version 2>&1 | head -n 3 || true
    fi
  done
} >"$DESTINATION/environment.txt"

if command -v brew >/dev/null 2>&1; then
  brew bundle dump --file "$DESTINATION/Brewfile" --force
fi

if command -v fvm >/dev/null 2>&1; then
  fvm list >"$DESTINATION/fvm-versions.txt" 2>&1 || true
fi

if command -v fnm >/dev/null 2>&1; then
  fnm list >"$DESTINATION/node-versions.txt" 2>&1 || true
fi

if command -v code >/dev/null 2>&1; then
  code --list-extensions | sort >"$DESTINATION/vscode-extensions.txt"
elif [[ -x "/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code" ]]; then
  "/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code" --list-extensions | sort >"$DESTINATION/vscode-extensions.txt"
fi

{
  printf 'user.name=%s\n' "$(git config --global --get user.name 2>/dev/null || true)"
  printf 'user.email=%s\n' "$(git config --global --get user.email 2>/dev/null || true)"
  printf 'init.defaultBranch=%s\n' "$(git config --global --get init.defaultBranch 2>/dev/null || true)"
} >"$DESTINATION/git-settings.txt"

if [[ -f "$HOME/.ssh/config" ]]; then
  cp "$HOME/.ssh/config" "$DESTINATION/ssh-public/config"
fi
if [[ -d "$HOME/.ssh" ]]; then
  find "$HOME/.ssh" -maxdepth 1 -type f -name '*.pub' -exec cp {} "$DESTINATION/ssh-public/" \;
fi

cat >"$DESTINATION/README.txt" <<'EOF'
This backup intentionally excludes SSH private keys, credentials, shell
profiles, environment variables, and tokens. Review every file before sharing
or committing the backup.
EOF

printf 'Development settings backup created at: %s\n' "$DESTINATION"
