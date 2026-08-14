#!/usr/bin/env bash

set -Eeuo pipefail

ACCEPT_ANDROID_LICENSES=0

usage() {
  cat <<EOF
Install and check the macOS platform tooling used by Flutter.

Usage: ${0##*/} [--accept-android-licenses]

Options:
  --accept-android-licenses  Start Flutter's interactive Android license flow
  -h, --help                 Show this help
EOF
}

while (($# > 0)); do
  case "$1" in
    --accept-android-licenses)
      ACCEPT_ANDROID_LICENSES=1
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

[[ "$(uname -s)" == "Darwin" ]] || {
  printf 'This script supports macOS only.\n' >&2
  exit 1
}
command -v brew >/dev/null 2>&1 || {
  printf 'Homebrew is required. Run setup_flutter_fvm.sh first.\n' >&2
  exit 1
}

if ! xcode-select -p >/dev/null 2>&1; then
  xcode-select --install || true
  printf 'Finish installing Apple Command Line Tools, then rerun this script.\n'
  exit 1
fi

if ! brew list --formula cocoapods >/dev/null 2>&1; then
  brew install cocoapods
fi

if ! brew list --cask android-studio >/dev/null 2>&1 && [[ ! -d "/Applications/Android Studio.app" ]]; then
  brew install --cask android-studio
fi

if [[ ! -d "/Applications/Xcode.app" ]]; then
  printf '\nXcode is not installed. Install full Xcode from the Mac App Store for iOS builds.\n'
fi

if command -v fvm >/dev/null 2>&1; then
  FLUTTER_COMMAND=(fvm flutter)
elif command -v flutter >/dev/null 2>&1; then
  FLUTTER_COMMAND=(flutter)
else
  printf 'Flutter is not installed. Run setup_flutter_fvm.sh first.\n' >&2
  exit 1
fi

if ((ACCEPT_ANDROID_LICENSES)); then
  "${FLUTTER_COMMAND[@]}" doctor --android-licenses
else
  printf '\nTo accept Android licenses later, run:\n'
  printf '  %s --accept-android-licenses\n' "${0##*/}"
fi

printf '\nOpen Android Studio once and install its recommended Android SDK components.\n'
"${FLUTTER_COMMAND[@]}" doctor -v || true
