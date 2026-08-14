#!/usr/bin/env bash

set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

command -v brew >/dev/null 2>&1 || {
  printf 'Homebrew is required. Run setup_web_vue.sh first.\n' >&2
  exit 1
}

printf '\n==> Updating Homebrew metadata and web development tools\n'
brew update
for formula in git git-lfs fnm pnpm jq ripgrep fd tree wget; do
  if brew list --formula "$formula" >/dev/null 2>&1; then
    brew upgrade "$formula" || true
  fi
done

command -v fnm >/dev/null 2>&1 || {
  printf 'fnm is required. Run setup_web_vue.sh first.\n' >&2
  exit 1
}

eval "$(fnm env --shell bash)"
fnm install --lts --use
NODE_VERSION="$(fnm current)"
fnm default "$NODE_VERSION"

if [[ -f package.json ]]; then
  printf '\n==> Reporting outdated project dependencies (no changes made)\n'
  pnpm outdated || true
fi

printf '\n==> Running environment doctor\n'
"$SCRIPT_DIR/doctor.sh"
