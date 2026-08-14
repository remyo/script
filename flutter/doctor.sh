#!/usr/bin/env bash

set -u

FAILURES=0
WARNINGS=0

pass() {
  printf '[OK]   %s\n' "$1"
}

fail() {
  printf '[FAIL] %s\n' "$1"
  FAILURES=$((FAILURES + 1))
}

warn() {
  printf '[WARN] %s\n' "$1"
  WARNINGS=$((WARNINGS + 1))
}

check_required() {
  local command_name="$1"
  local label="$2"

  if command -v "$command_name" >/dev/null 2>&1; then
    pass "$label: $(command -v "$command_name")"
  else
    fail "$label is not installed or is not on PATH"
  fi
}

check_optional() {
  local command_name="$1"
  local label="$2"

  if command -v "$command_name" >/dev/null 2>&1; then
    pass "$label: $(command -v "$command_name")"
  else
    warn "$label was not found"
  fi
}

printf 'Flutter development environment doctor\n\n'

check_required git Git
check_required fvm FVM

if command -v fvm >/dev/null 2>&1; then
  printf '\nVersions\n'
  fvm --version || fail "FVM could not report its version"
  fvm flutter --version || fail "Flutter could not run through FVM"
  fvm dart --version || fail "Dart could not run through FVM"
else
  check_required flutter Flutter
  check_required dart Dart
fi

printf '\nPlatform tooling\n'
if [[ "$(uname -s)" == "Darwin" ]]; then
  if xcode-select -p >/dev/null 2>&1; then
    pass "Xcode Command Line Tools: $(xcode-select -p)"
  else
    warn "Xcode Command Line Tools are missing"
  fi

  [[ -d "/Applications/Xcode.app" ]] && pass "Xcode is installed" || warn "Full Xcode is not installed"
  [[ -d "/Applications/Android Studio.app" ]] && pass "Android Studio is installed" || warn "Android Studio is not installed"
fi

check_optional pod CocoaPods
check_optional adb "Android Debug Bridge"
check_optional java Java

printf '\nFlutter doctor\n'
if command -v fvm >/dev/null 2>&1; then
  fvm flutter doctor -v || fail "Flutter doctor reported an execution failure"
elif command -v flutter >/dev/null 2>&1; then
  flutter doctor -v || fail "Flutter doctor reported an execution failure"
fi

printf '\nSummary: %d failure(s), %d warning(s)\n' "$FAILURES" "$WARNINGS"
((FAILURES == 0))
