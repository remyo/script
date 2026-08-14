#!/usr/bin/env bash

set -Eeuo pipefail

BASE_DIR="."
INIT_GIT=1

usage() {
  cat <<EOF
Create a Vue project with the official create-vue scaffolder.

Usage: ${0##*/} [options] <project-name>

Options:
  --directory <path>  Parent directory (default: current directory)
  --no-git            Do not initialize a Git repository
  -h, --help          Show this help

create-vue will ask which features to include, such as TypeScript, Router,
Pinia, Vitest, end-to-end testing, ESLint, and Prettier.
EOF
}

PROJECT_NAME=""
while (($# > 0)); do
  case "$1" in
    --directory)
      [[ $# -ge 2 ]] || { usage >&2; exit 2; }
      BASE_DIR="$2"
      shift
      ;;
    --no-git)
      INIT_GIT=0
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    -* )
      usage >&2
      exit 2
      ;;
    *)
      [[ -z "$PROJECT_NAME" ]] || { usage >&2; exit 2; }
      PROJECT_NAME="$1"
      ;;
  esac
  shift
done

[[ -n "$PROJECT_NAME" ]] || { usage >&2; exit 2; }
[[ "$PROJECT_NAME" =~ ^[a-z0-9][a-z0-9._-]*$ ]] || {
  printf 'Project name must use lowercase letters, numbers, dots, dashes, or underscores.\n' >&2
  exit 2
}
command -v pnpm >/dev/null 2>&1 || {
  printf 'pnpm is required. Run setup_web_vue.sh first.\n' >&2
  exit 1
}

TARGET_DIR="${BASE_DIR%/}/$PROJECT_NAME"
[[ ! -e "$TARGET_DIR" ]] || {
  printf 'Target already exists: %s\n' "$TARGET_DIR" >&2
  exit 1
}

mkdir -p "$BASE_DIR"
cd "$BASE_DIR"
pnpm create vue@latest "$PROJECT_NAME"
cd "$PROJECT_NAME"
pnpm install
node --version | sed 's/^v//' >.node-version

if ((INIT_GIT)) && [[ ! -d .git ]]; then
  git init -b main
  git add .
  git commit -m "Initial Vue project" || true
fi

printf '\nCreated Vue project: %s\n' "$(pwd)"
printf 'Start it with: pnpm dev\n'
