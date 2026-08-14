#!/usr/bin/env bash

set -Eeuo pipefail

ASSUME_YES=0
RUN_GET=1

usage() {
  cat <<EOF
Safely clean the Flutter project in the current directory.

Usage: ${0##*/} [--yes] [--no-get]

Options:
  --yes       Skip the confirmation prompt
  --no-get    Do not restore packages after cleaning
  -h, --help  Show this help
EOF
}

while (($# > 0)); do
  case "$1" in
    --yes)
      ASSUME_YES=1
      ;;
    --no-get)
      RUN_GET=0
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

PROJECT_DIR="$(pwd -P)"
[[ "$PROJECT_DIR" != "/" && "$PROJECT_DIR" != "$HOME" ]] || {
  printf 'Refusing to clean a broad directory: %s\n' "$PROJECT_DIR" >&2
  exit 1
}
[[ -f pubspec.yaml ]] || {
  printf 'No pubspec.yaml found in %s\n' "$PROJECT_DIR" >&2
  exit 1
}
grep -Eq 'sdk:[[:space:]]*flutter' pubspec.yaml || {
  printf 'This does not appear to be a Flutter project.\n' >&2
  exit 1
}

if ((ASSUME_YES == 0)); then
  printf 'Clean Flutter-generated files in %s? [y/N] ' "$PROJECT_DIR"
  read -r answer
  [[ "$answer" =~ ^[Yy]$ ]] || {
    printf 'Cancelled.\n'
    exit 0
  }
fi

if command -v fvm >/dev/null 2>&1 && [[ -f .fvmrc ]]; then
  FLUTTER_COMMAND=(fvm flutter)
elif command -v flutter >/dev/null 2>&1; then
  FLUTTER_COMMAND=(flutter)
else
  printf 'Flutter is not available on PATH.\n' >&2
  exit 1
fi

"${FLUTTER_COMMAND[@]}" clean
if ((RUN_GET)); then
  "${FLUTTER_COMMAND[@]}" pub get
fi

printf 'Flutter project cleaned successfully.\n'
