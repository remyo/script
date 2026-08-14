#!/usr/bin/env bash

set -Eeuo pipefail

SCRIPT_NAME="${0##*/}"
INSTALL_APPS=1
INSTALL_DOCKER=0
UPGRADE_TOOLS=0

CORE_FORMULAE=(
  git
  git-lfs
  fnm
  pnpm
  jq
  ripgrep
  fd
  tree
  wget
)

usage() {
  cat <<EOF
Set up a macOS development environment for Vue and modern web projects.

Usage: $SCRIPT_NAME [options]

Options:
  --cli-only      Skip Visual Studio Code, Chrome, and SourceTree
  --with-docker   Also install Docker Desktop
  --upgrade       Upgrade the selected Homebrew tools before verification
  -h, --help      Show this help

The default setup installs:
  Homebrew, Git, Git LFS, fnm, Node.js LTS, npm, pnpm, jq, ripgrep,
  fd, tree, wget, Visual Studio Code, Google Chrome, SourceTree, and
  recommended VS Code extensions for Vue development.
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
    --cli-only)
      INSTALL_APPS=0
      ;;
    --with-docker)
      INSTALL_DOCKER=1
      ;;
    --upgrade)
      UPGRADE_TOOLS=1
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

[[ "$(uname -s)" == "Darwin" ]] || die "This script currently supports macOS only."

if ! xcode-select -p >/dev/null 2>&1; then
  log "Requesting Apple's Command Line Tools"
  xcode-select --install || true
  die "Finish the Command Line Tools installation, then run this script again."
fi

if ! command -v brew >/dev/null 2>&1; then
  log "Installing Homebrew"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

  if [[ -x /opt/homebrew/bin/brew ]]; then
    BREW_BIN=/opt/homebrew/bin/brew
  elif [[ -x /usr/local/bin/brew ]]; then
    BREW_BIN=/usr/local/bin/brew
  else
    die "Homebrew installation finished, but brew could not be found."
  fi
else
  BREW_BIN="$(command -v brew)"
fi

eval "$("$BREW_BIN" shellenv)"
BREW_PREFIX="$(brew --prefix)"
ZPROFILE_PATH="${ZDOTDIR:-$HOME}/.zprofile"
ZSHRC_PATH="${ZDOTDIR:-$HOME}/.zshrc"

ensure_line "eval \"\$($BREW_PREFIX/bin/brew shellenv)\"" "$ZPROFILE_PATH"

log "Installing command-line development tools"
for formula in "${CORE_FORMULAE[@]}"; do
  install_formula "$formula"
done

if ((UPGRADE_TOOLS)); then
  log "Updating Homebrew and selected command-line tools"
  brew update
  brew upgrade "${CORE_FORMULAE[@]}"
fi

log "Configuring fnm and installing the latest Node.js LTS"
ensure_line 'eval "$(fnm env --use-on-cd --shell zsh)"' "$ZSHRC_PATH"
eval "$(fnm env --shell bash)"
fnm install --lts --use
NODE_VERSION="$(fnm current)"
fnm default "$NODE_VERSION"

log "Enabling Git LFS"
git lfs install

if ((INSTALL_APPS)); then
  log "Installing web development applications"
  install_cask visual-studio-code "/Applications/Visual Studio Code.app"
  install_cask google-chrome "/Applications/Google Chrome.app"
  install_cask sourcetree "/Applications/Sourcetree.app"

  if command -v code >/dev/null 2>&1; then
    CODE_BIN="$(command -v code)"
  elif [[ -x "/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code" ]]; then
    CODE_BIN="/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
  else
    CODE_BIN=""
  fi

  if [[ -n "$CODE_BIN" ]]; then
    log "Installing recommended VS Code extensions"
    install_vscode_extension Vue.volar "$CODE_BIN"
    install_vscode_extension dbaeumer.vscode-eslint "$CODE_BIN"
    install_vscode_extension esbenp.prettier-vscode "$CODE_BIN"
    install_vscode_extension EditorConfig.EditorConfig "$CODE_BIN"
  else
    printf 'VS Code was installed, but its command-line tool was not found.\n'
  fi
fi

if ((INSTALL_DOCKER)); then
  log "Installing Docker Desktop"
  install_cask docker "/Applications/Docker.app"
fi

log "Installed versions"
brew --version | head -n 1
git --version
git lfs version
fnm --version
node --version
npm --version
pnpm --version

cat <<EOF

Web/Vue setup complete.

Open a new Terminal window, or run:
  source "$ZPROFILE_PATH"
  source "$ZSHRC_PATH"

Create a Vue project with the official Vite-based scaffolder:
  pnpm create vue@latest

Tip: commit a .node-version file in each project so fnm automatically uses
the correct Node.js version when you enter that project directory.
EOF
