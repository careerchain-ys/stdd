#!/bin/bash
# ci-check.sh（setting-up-ci skill）と、CI の合否を左右する設定の読み取りの振る舞いテスト。
# 一時ディレクトリに導入先を模した構成を作り、通す例・落とす例の両方を確かめる。
#
#   bash test/ci-check.test.sh

set -u

REPO_ROOT=$(cd "$(dirname "$0")/.." && pwd)
SKILL="$REPO_ROOT/packages/core/skills/setting-up-ci"
CHECK="$SKILL/scripts/ci-check.sh"
AUDIT="$REPO_ROOT/packages/core/hooks/trace-audit.sh"
TMP_ROOT=$(mktemp -d "${TMPDIR:-/tmp}/stdd-ci-check.XXXXXX")
trap 'rm -rf "$TMP_ROOT"' EXIT

PASS=0; FAIL=0; OUT=""; RC=0; N=0
ok() { PASS=$((PASS+1)); echo "  PASS: $1"; }
ng() { FAIL=$((FAIL+1)); echo "  FAIL: $1 (rc=$RC)"; echo "----- OUT -----"; printf '%s\n' "$OUT"; echo "---------------"; }
assert_contains()     { printf '%s' "$OUT" | grep -qF -- "$2" && ok "$1" || ng "$1"; }
assert_not_contains() { printf '%s' "$OUT" | grep -qF -- "$2" && ng "$1" || ok "$1"; }
assert_rc()           { [ "$RC" -eq "$2" ] && ok "$1" || ng "$1 (want rc=$2)"; }
run() { OUT=$(bash "$CHECK" --root "$D" 2>&1); RC=$?; }

# $1 = commands: の下の行、$2 = apps: の下の行（既定はルートの 1 アプリ）、$3 = 末尾に足す行
new_case() {
    N=$((N+1)); D="$TMP_ROOT/case$N"; mkdir -p "$D"
    local apps="${2:-  - id: app
    path: \".\"}"
    printf 'version: 1\nproject:\n  name: "t"\napps:\n%s\ncommands:\n%s\n%s\n' "$apps" "$1" "${3:-}" > "$D/.stdd.config.yml"
}
with_audit() { mkdir -p "$D/$1/hooks"; cp "$AUDIT" "$D/$1/hooks/"; }

echo "ci-check.sh tests"

# 1. すべて通る
new_case '  typecheck: "echo ran-type"
  lint: "echo ran-lint"
  test: "echo ran-test"
  build: "echo ran-build"'
run
assert_rc "all pass" 0
for c in type lint test build; do assert_contains "runs $c" "ran-$c"; done
assert_contains "shows the number of checks" "4 checks passed"

# 2. 失敗しても残りを実行し、失敗した検査を並べて落とす
new_case '  typecheck: "true"
  test: "exit 3"
  build: "echo ran-build"'
run
assert_rc "failing test" 1
assert_contains "the rest still runs" "ran-build"
assert_contains "lists the failed check" "✗ app .: test"
assert_not_contains "does not say passed" "checks passed"

# 3. 判定できないときは落とす
D="$TMP_ROOT/empty"; mkdir -p "$D"; run
assert_rc "no config" 1
new_case '  typecheck: "true"'; run
assert_rc "no commands.test" 1
assert_contains "no commands.test: message" "commands.test"
new_case '  typecheck: "true"
  test: ""   # 後で決める'; run
assert_rc "empty commands.test" 1
new_case '  test: "true"' '  - id: web
    path: "apps/web"'; run
assert_rc "app directory missing" 1
assert_contains "app directory missing: message" "apps/web"
new_case '  test: "true"' '  - id: web'; run
assert_rc "no apps[].path" 1
new_case '  test: "true"' '  - id: web
    path: "."
  - id: admin'; run
assert_rc "one app without path" 1

# 4. 任意のコマンドが未設定なら、実施していないと表示して通す
new_case '  typecheck: ""
  test: "true"'
run
assert_rc "optional commands not set" 0
assert_contains "typecheck not performed" "typecheck: not performed"
assert_contains "lint not performed" "lint: not performed"

# 5. 行末コメント・引用符・# を含むコマンド
new_case "  typecheck: 'echo \"single # kept\"'   # comment
  lint: echo plain-value   # comment
  test: \"echo \\\"double # kept\\\"\"   # comment"
run
assert_rc "comments and quotes" 0
assert_contains "single-quoted value" "single # kept"
assert_contains "double-quoted value" "double # kept"
assert_contains "plain value" "plain-value"
assert_not_contains "comment is not run" "# comment"

# 6. パイプの途中の失敗を見逃さない
new_case '  test: "false | cat"'; run
assert_rc "failure inside a pipe" 1

# 7. 複数アプリ: 各ディレクトリで実行し、片方の失敗で落とす（path が先頭のキーでも読む）
new_case '  test: "test -f ok && pwd"' '  - path: "apps/web"
    id: web
  - id: admin
    path: apps/admin'
mkdir -p "$D/apps/web" "$D/apps/admin"; touch "$D/apps/web/ok"; run
assert_rc "second app fails" 1
assert_contains "first app ran" "case$N/apps/web"
assert_contains "names the failed app" "✗ app apps/admin: test"
touch "$D/apps/admin/ok"; run
assert_rc "both apps pass" 0

# 8. トレーサビリティ監査: block なら落とし、warn なら表示だけ
trace_case() {
    new_case '  test: "true"' "" "docs:
  layout:
    requirements: \"docs/{{feature_path}}/REQUIREMENTS.md\"
traceability:
  enabled: true
  enforce: $1"
    mkdir -p "$D/docs/f"; printf '#### 注文 [UC-orders-01]\n' > "$D/docs/f/REQUIREMENTS.md"
}
trace_case '"block"'; with_audit .claude; run
assert_rc "gaps with block" 1
assert_contains "gaps with block: listed" "✗ traceability audit"
trace_case '"block"            # off | warn | block'; with_audit .claude; run
assert_rc "gaps with block and a trailing comment" 1
trace_case 'block # c'; with_audit .codex; run
assert_rc "Codex-only installation" 1
trace_case '"warn"  # c'; with_audit .claude; run
assert_rc "gaps with warn" 0
assert_contains "gaps with warn: shown" "Gaps:"

# 9. 監査のスクリプトが無い: block なら落とし、それ以外は実施していないと表示する
trace_case '"block"'; run
assert_rc "audit script missing with block" 1
trace_case '"warn"'; run
assert_rc "audit script missing with warn" 0
assert_contains "audit script missing: shown" "traceability audit: not performed"

# 10. pre-push のフックも同じ値を読む
new_case '  test: "echo hook-ran # kept"   # comment'
(cd "$D" && git init -q -b main && git config user.email t@e.com && git config user.name t \
    && git add -A && git commit -qm init && git update-ref refs/remotes/origin/main HEAD \
    && touch a && git add -A && git commit -qm a)
if command -v jq >/dev/null 2>&1; then
    OUT=$(cd "$D" && echo '{"tool_input":{"command":"git push"}}' | bash "$REPO_ROOT/packages/core/hooks/pre-push-check.sh" 2>&1); RC=$?
    assert_rc "pre-push with a trailing comment" 0
    assert_contains "pre-push ran the command" "hook-ran"
else
    RC=1; OUT="jq not found"; ng "pre-push (jq が要る)"
fi

# 11. 配布物: 両ビューに置かれ、テンプレートが指すパスが実在する
RC=0; OUT=""
for f in .claude/skills/setting-up-ci/scripts/ci-check.sh .agents/skills/setting-up-ci/scripts/ci-check.sh \
         .claude/hooks/trace-audit.sh .codex/hooks/trace-audit.sh; do
    [ -f "$REPO_ROOT/$f" ] && ok "distributed: $f" || ng "distributed: $f"
done
for t in ci-workflow.yml ci-workflow.en.yml; do
    p=$(sed -n 's/.*run: bash \([^ ]*ci-check\.sh\).*/\1/p' "$SKILL/templates/$t" 2>/dev/null)
    [ -n "$p" ] && [ -f "$REPO_ROOT/$p" ] && ok "$t: path exists" || ng "$t: path exists ($p)"
done

echo ""
echo "Total: $((PASS+FAIL))  Pass: $PASS  Fail: $FAIL"
[ "$FAIL" -eq 0 ]
