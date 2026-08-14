#!/usr/bin/env bash

set -Eeuo pipefail

SCRIPT_NAME="${0##*/}"
INSTALL_APPS=0

usage() {
  cat <<EOF
Set up Flutter stable with FVM on macOS.

Usage: $SCRIPT_NAME [--with-apps]

Options:
  --with-apps   Also install Android Studio, VS Code, and Flutter extensions
  -h, --help    Show this help
EOF
}

log() {
  printf '\n==> %s\n' "$*"
}

die() {
  printf '\nError: %s\n' "$*" >&2
  exit 1
}

ensure_line() {
  local line="$1"
  local file="$2"

  touch "$file"
  if ! grep -Fqx "$line" "$file"; then
    printf '\n%s\n' "$line" >>"$file"
  fi
}

install_formula() {
  local formula="$1"

  if brew list --formula "$formula" >/dev/null 2>&1; then
    printf 'Already installed: %s\n' "$formula"
  else
    brew install "$formula"
  fi
}

install_cask() {
  local cask="$1"
  local app_path="$2"

  if brew list --cask "$cask" >/dev/null 2>&1 || [[ -d "$app_path" ]]; then
    printf 'Already installed: %s\n' "$cask"
  else
    brew install --cask "$cask"
  fi
}

install_vscode_extension() {
  local extension="$1"
  local code_bin="$2"

  if "$code_bin" --list-extensions 2>/dev/null | grep -Fqix "$extension"; then
    printf 'Already installed: VS Code extension %s\n' "$extension"
  else
    "$code_bin" --install-extension "$extension"
  fi
}

while (($# > 0)); do
  case "$1" in
    --with-apps)
      INSTALL_APPS=1
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      usage >&2
      die "Unknown option: $1"
      ;;
  esac
  shift
done

[[ "$(uname -s)" == "Darwin" ]] || die "This script supports macOS only."

if ! xcode-select -p >/dev/null 2>&1; then
  log "Requesting Apple's Command Line Tools"
  xcode-select --install || true
  die "Finish installing the Command Line Tools, then run this script again."
fi

if ! command -v brew >/dev/null 2>&1; then
  log "Installing Homebrew"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

  if [[ -x /opt/homebrew/bin/brew ]]; then
    BREW_BIN=/opt/homebrew/bin/brew
  elif [[ -x /usr/local/bin/brew ]]; then
    BREW_BIN=/usr/local/bin/brew
  else
    die "Homebrew installation completed, but brew could not be found."
  fi
else
  BREW_BIN="$(command -v brew)"
fi

eval "$("$BREW_BIN" shellenv)"
BREW_PREFIX="$(brew --prefix)"
ZPROFILE_PATH="${ZDOTDIR:-$HOME}/.zprofile"

ensure_line "eval \"\$($BREW_PREFIX/bin/brew shellenv)\"" "$ZPROFILE_PATH"

log "Installing Flutter command-line prerequisites"
install_formula git
install_formula fvm
install_formula cocoapods

log "Installing Flutter stable through FVM"
fvm install stable
fvm global stable

ensure_line 'export PATH="$HOME/fvm/default/bin:$HOME/.pub-cache/bin:$PATH"' "$ZPROFILE_PATH"
export PATH="$HOME/fvm/default/bin:$HOME/.pub-cache/bin:$PATH"

if ((INSTALL_APPS)); then
  log "Installing Flutter development applications"
  install_cask android-studio "/Applications/Android Studio.app"
  install_cask visual-studio-code "/Applications/Visual Studio Code.app"

  if command -v code >/dev/null 2>&1; then
    CODE_BIN="$(command -v code)"
  elif [[ -x "/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code" ]]; then
    CODE_BIN="/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
  else
    CODE_BIN=""
  fi

  if [[ -n "$CODE_BIN" ]]; then
    install_vscode_extension Dart-Code.dart-code "$CODE_BIN"
    install_vscode_extension Dart-Code.flutter "$CODE_BIN"
  fi
fi

log "Installed versions"
brew --version
git --version
fvm --version
fvm flutter --version
fvm dart --version
pod --version

log "Running Flutter doctor"
fvm flutter doctor -v || true

cat <<EOF

Flutter/FVM setup complete.

Open a new Terminal window, or run:
  source "$ZPROFILE_PATH"

For team projects, pin the SDK inside the project:
  fvm use stable --pin
EOF
