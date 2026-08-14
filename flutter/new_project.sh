#!/usr/bin/env bash

set -Eeuo pipefail

ORG="com.example"
PLATFORMS="android,ios,web"
BASE_DIR="."
INIT_GIT=1

usage() {
  cat <<EOF
Create a Flutter project pinned to the current stable SDK with FVM.

Usage: ${0##*/} [options] <project_name>

Options:
  --org <domain>          Reverse-domain organization (default: com.example)
  --platforms <list>     Comma-separated targets (default: android,ios,web)
  --directory <path>     Parent directory (default: current directory)
  --no-git               Do not initialize a Git repository
  -h, --help             Show this help
EOF
}

PROJECT_NAME=""
while (($# > 0)); do
  case "$1" in
    --org)
      [[ $# -ge 2 ]] || { usage >&2; exit 2; }
      ORG="$2"
      shift
      ;;
    --platforms)
      [[ $# -ge 2 ]] || { usage >&2; exit 2; }
      PLATFORMS="$2"
      shift
      ;;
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
[[ "$PROJECT_NAME" =~ ^[a-z][a-z0-9_]*$ ]] || {
  printf 'Project name must use lowercase letters, numbers, and underscores.\n' >&2
  exit 2
}
command -v fvm >/dev/null 2>&1 || {
  printf 'FVM is required. Run setup_flutter_fvm.sh first.\n' >&2
  exit 1
}

TARGET_DIR="${BASE_DIR%/}/$PROJECT_NAME"
[[ ! -e "$TARGET_DIR" ]] || {
  printf 'Target already exists: %s\n' "$TARGET_DIR" >&2
  exit 1
}

fvm install stable
fvm flutter create --org "$ORG" --platforms="$PLATFORMS" "$TARGET_DIR"

cd "$TARGET_DIR"
fvm use stable --pin

if ((INIT_GIT)) && [[ ! -d .git ]]; then
  git init -b main
  git add .
  git commit -m "Initial Flutter project" || true
fi

printf '\nCreated Flutter project: %s\n' "$(pwd)"
printf 'Run it with: fvm flutter run\n'
