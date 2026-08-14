#!/usr/bin/env bash

set -Eeuo pipefail

ASSUME_YES=0
RUN_INSTALL=1

usage() {
  cat <<EOF
Safely clean generated files in the Vue project in the current directory.

Usage: ${0##*/} [--yes] [--no-install]

Options:
  --yes         Skip the confirmation prompt
  --no-install  Do not restore dependencies after cleaning
  -h, --help    Show this help
EOF
}

while (($# > 0)); do
  case "$1" in
    --yes)
      ASSUME_YES=1
      ;;
    --no-install)
      RUN_INSTALL=0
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
[[ -f package.json ]] || {
  printf 'No package.json found in %s\n' "$PROJECT_DIR" >&2
  exit 1
}
node -e 'const p=require("./package.json"); process.exit((p.dependencies&&p.dependencies.vue)||(p.devDependencies&&p.devDependencies.vue)?0:1)' || {
  printf 'This does not appear to be a Vue project.\n' >&2
  exit 1
}

if ((ASSUME_YES == 0)); then
  printf 'Remove node_modules and generated Vue/Vite output in %s? [y/N] ' "$PROJECT_DIR"
  read -r answer
  [[ "$answer" =~ ^[Yy]$ ]] || {
    printf 'Cancelled.\n'
    exit 0
  }
fi

for target in node_modules dist coverage .vite; do
  if [[ -e "$PROJECT_DIR/$target" ]]; then
    rm -rf -- "$PROJECT_DIR/$target"
    printf 'Removed %s\n' "$target"
  fi
done

if ((RUN_INSTALL)); then
  command -v pnpm >/dev/null 2>&1 || {
    printf 'pnpm is required to restore dependencies.\n' >&2
    exit 1
  }
  pnpm install --frozen-lockfile
fi

printf 'Vue project cleaned successfully.\n'
