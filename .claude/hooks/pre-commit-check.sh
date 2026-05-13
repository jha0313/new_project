#!/bin/bash
# Claude Code PreToolUse hook.
# Bash 도구로 `git commit`을 실행하기 전에 lint / build / test를 자동 실행한다.
# 하나라도 실패하면 exit 2로 커밋을 차단한다.
# --no-verify가 포함된 명령은 통과시킨다 (사용자가 의식적으로 우회).

input=$(cat)

extract() {
  printf '%s' "$input" | python3 -c "
import sys, json
try:
    d = json.load(sys.stdin)
except Exception:
    sys.exit(0)
print(d.get('$1', {}).get('$2', '') if '$2' else d.get('$1', ''))
" 2>/dev/null
}

cmd=$(extract tool_input command)
cwd=$(extract cwd "")
tool=$(extract tool_name "")

# Bash 도구가 아니거나 git commit 호출이 아니면 통과
if [ "$tool" != "Bash" ]; then exit 0; fi
case "$cmd" in
  *"git commit"*) ;;
  *) exit 0 ;;
esac

# 사용자가 명시적으로 --no-verify를 쓰면 통과
case "$cmd" in
  *"--no-verify"*) exit 0 ;;
esac

[ -n "$cwd" ] && cd "$cwd" 2>/dev/null

echo "" >&2
echo "🔍 Pre-commit 검증 시작 ($(pwd))" >&2

fail() {
  echo "" >&2
  echo "❌ $1 실패 — 커밋 차단" >&2
  echo "   수정 후 다시 시도하세요. 우회하려면: git commit --no-verify" >&2
  exit 2
}

has_npm_script() {
  python3 -c "
import json, sys
try:
    d = json.load(open('package.json'))
except Exception:
    sys.exit(1)
sys.exit(0 if '$1' in d.get('scripts', {}) else 1)
" 2>/dev/null
}

ran_any=0

# Node.js 프로젝트
if [ -f package.json ]; then
  if has_npm_script lint; then
    echo "  ▸ npm run lint" >&2
    npm run lint --silent >&2 || fail "Lint"
    ran_any=1
  fi
  if has_npm_script build; then
    echo "  ▸ npm run build" >&2
    npm run build --silent >&2 || fail "Build"
    ran_any=1
  fi
  if has_npm_script test; then
    echo "  ▸ npm test" >&2
    CI=true npm test --silent >&2 || fail "Test"
    ran_any=1
  fi
fi

# Python 프로젝트
if [ -f pyproject.toml ] || [ -f setup.py ] || [ -f requirements.txt ]; then
  if command -v ruff >/dev/null 2>&1; then
    echo "  ▸ ruff check ." >&2
    ruff check . >&2 || fail "Lint (ruff)"
    ran_any=1
  fi
  if command -v pytest >/dev/null 2>&1 && { [ -d tests ] || [ -d test ]; }; then
    echo "  ▸ pytest -q" >&2
    pytest -q >&2 || fail "Test (pytest)"
    ran_any=1
  fi
fi

if [ "$ran_any" -eq 0 ]; then
  echo "  ℹ️  실행할 lint/build/test 스크립트를 찾지 못함 — 통과" >&2
else
  echo "✅ Pre-commit 검증 통과" >&2
fi

exit 0
