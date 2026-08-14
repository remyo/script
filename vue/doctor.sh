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

printf 'Vue/web development environment doctor\n\n'

check_required git Git
check_required fnm fnm
check_required node Node.js
check_required npm npm
check_required pnpm pnpm
check_optional jq jq
check_optional rg ripgrep
check_optional fd fd

if command -v node >/dev/null 2>&1; then
  NODE_VERSION="$(node --version)"
  printf '\nNode.js: %s\n' "$NODE_VERSION"
  if node -e 'const [M,m]=process.versions.node.split(".").map(Number); process.exit((M===22&&m>=18)||(M===24&&m>=12)||M>24?0:1)'; then
    pass "Node.js meets the current create-vue requirement"
  else
    fail "Node.js is too old or unsupported for current create-vue"
  fi
fi

command -v npm >/dev/null 2>&1 && printf 'npm: %s\n' "$(npm --version)"
command -v pnpm >/dev/null 2>&1 && printf 'pnpm: %s\n' "$(pnpm --version)"

if [[ "$(uname -s)" == "Darwin" ]]; then
  [[ -d "/Applications/Visual Studio Code.app" ]] && pass "Visual Studio Code is installed" || warn "Visual Studio Code is not installed"
  [[ -d "/Applications/Google Chrome.app" ]] && pass "Google Chrome is installed" || warn "Google Chrome is not installed"
  [[ -d "/Applications/Sourcetree.app" ]] && pass "SourceTree is installed" || warn "SourceTree is not installed"
fi

if command -v code >/dev/null 2>&1; then
  EXTENSIONS="$(code --list-extensions 2>/dev/null || true)"
  grep -Fqix Vue.volar <<<"$EXTENSIONS" && pass "Vue - Official VS Code extension is installed" || warn "Vue - Official VS Code extension is missing"
  grep -Fqix dbaeumer.vscode-eslint <<<"$EXTENSIONS" && pass "ESLint VS Code extension is installed" || warn "ESLint VS Code extension is missing"
fi

printf '\nSummary: %d failure(s), %d warning(s)\n' "$FAILURES" "$WARNINGS"
((FAILURES == 0))
