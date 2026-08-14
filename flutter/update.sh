#!/usr/bin/env bash

set -Eeuo pipefail

PRECACHE_ALL=0
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

usage() {
  cat <<EOF
Update the shared Flutter/FVM development tools on macOS.

Usage: ${0##*/} [--precache-all]

Options:
  --precache-all   Download Flutter artifacts for every supported platform
  -h, --help       Show this help

Project dependencies are reported but are never upgraded automatically.
EOF
}

while (($# > 0)); do
  case "$1" in
    --precache-all)
      PRECACHE_ALL=1
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      usage >&2
      exit 2
      ;;
  esac
  shift
done

command -v brew >/dev/null 2>&1 || {
  printf 'Homebrew is required. Run setup_flutter_fvm.sh first.\n' >&2
  exit 1
}

printf '\n==> Updating Homebrew metadata and installed Flutter tools\n'
brew update
for formula in git fvm cocoapods; do
  if brew list --formula "$formula" >/dev/null 2>&1; then
    brew upgrade "$formula" || true
  fi
done

command -v fvm >/dev/null 2>&1 || {
  printf 'FVM is required. Run setup_flutter_fvm.sh first.\n' >&2
  exit 1
}

printf '\n==> Updating the global Flutter stable SDK\n'
fvm install stable
fvm global stable
export PATH="$HOME/fvm/default/bin:$HOME/.pub-cache/bin:$PATH"

if ((PRECACHE_ALL)); then
  fvm flutter precache
fi

if [[ -f pubspec.yaml ]]; then
  printf '\n==> Reporting outdated project dependencies (no changes made)\n'
  fvm flutter pub outdated || true
fi

printf '\n==> Running environment doctor\n'
"$SCRIPT_DIR/doctor.sh"
