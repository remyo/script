#!/bin/bash
set -euo pipefail

echo "Setting up Flutter with FVM..."

USER_NAME="rem"

if [ "$(id -un)" != "$USER_NAME" ]; then
  echo "This script should run as the $USER_NAME user."
  exit 1
fi

echo
echo "Fixing Homebrew directory ownership. macOS may ask for your password."
sudo chown -R "$USER_NAME" \
  "/Users/$USER_NAME/Library/Caches/Homebrew" \
  "/Users/$USER_NAME/Library/Logs/Homebrew" \
  /opt/homebrew

chmod -R u+w \
  "/Users/$USER_NAME/Library/Caches/Homebrew" \
  "/Users/$USER_NAME/Library/Logs/Homebrew" \
  /opt/homebrew

eval "$(/opt/homebrew/bin/brew shellenv zsh)"

echo
echo "Installing FVM..."
brew install fvm

echo
echo "Installing Flutter stable through FVM..."
fvm install stable
fvm global stable

ZPROFILE="/Users/$USER_NAME/.zprofile"
touch "$ZPROFILE"

if ! grep -Fq 'eval "$(/opt/homebrew/bin/brew shellenv zsh)"' "$ZPROFILE"; then
  printf '\n%s\n' 'eval "$(/opt/homebrew/bin/brew shellenv zsh)"' >> "$ZPROFILE"
fi

if ! grep -Fq 'export PATH="$HOME/.fvm/default/bin:$PATH"' "$ZPROFILE"; then
  printf '%s\n' 'export PATH="$HOME/.fvm/default/bin:$PATH"' >> "$ZPROFILE"
fi

if ! grep -Fq 'export PATH="$HOME/.pub-cache/bin:$PATH"' "$ZPROFILE"; then
  printf '%s\n' 'export PATH="$HOME/.pub-cache/bin:$PATH"' >> "$ZPROFILE"
fi

export PATH="$HOME/.fvm/default/bin:$HOME/.pub-cache/bin:$PATH"

echo
echo "Versions:"
brew --version
fvm --version
fvm flutter --version
flutter --version
dart --version

echo
echo "Running Flutter doctor..."
flutter doctor

echo
echo "Flutter/FVM setup complete. You can close this Terminal window."
