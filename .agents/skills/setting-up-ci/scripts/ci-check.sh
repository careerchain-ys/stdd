#!/bin/bash
# ci-check.sh — runs the checks that a change has to pass before a merge. Called from the CI of the project.
#
#   ci-check.sh [--root <dir>]
#
# What it runs (all of it, even when something fails; the failed checks are listed at the end):
#   - commands.typecheck / lint / test / build of .stdd.config.yml, in the directory of every apps[].path
#   - the traceability audit (hooks/trace-audit.sh), once. traceability.enforce decides whether gaps fail
#
# This is the last line of defense, so it fails when it cannot judge: no configuration file, apps[].path or
# commands.test that cannot be read, or a missing app directory. Optional commands that are not set are shown
# as "not performed". It does not depend on a CI service, and needs only bash, awk and git.
# The reasoning is in packages/core/docs/discipline-automation.md, section 3.4.
#
# Exit code: 0 = all checks passed, 1 = a check failed or could not be judged

set -u

ROOT=""
while [ $# -gt 0 ]; do
    case "$1" in
        --root) ROOT="${2:-}"; shift; [ $# -gt 0 ] && shift ;;
        --help|-h) sed -n '2,18p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "ci-check: unknown argument: $1" >&2; exit 1 ;;
    esac
done
[ -n "$ROOT" ] || ROOT=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
ROOT=$(cd "$ROOT" 2>/dev/null && pwd) || { echo "ci-check: the root directory does not exist" >&2; exit 1; }
CONFIG="$ROOT/.stdd.config.yml"

die() { echo "ci-check: $1" >&2; exit 1; }
[ -f "$CONFIG" ] || die ".stdd.config.yml not found in $ROOT"

# awk function: the value of a "key: value" line, without quotes and trailing comments
AWK_VALUE='
function value(s,  q) {
    sub(/^[[:space:]]*(-[[:space:]]+)?[^:]*:[[:space:]]*/, "", s)
    if (match(s, /^"([^"\\]|\\.)*"/)) {
        s = substr(s, 2, RLENGTH - 2); gsub(/\\"/, "\"", s); gsub(/\\\\/, "\\", s); return s
    }
    if (match(s, /^\047([^\047]|\047\047)*\047/)) {
        s = substr(s, 2, RLENGTH - 2); gsub(/\047\047/, "\047", s); return s
    }
    sub(/^#.*$/, "", s); sub(/[[:space:]]+#.*$/, "", s); sub(/[[:space:]]+$/, "", s)
    return s
}'

# Scalar directly under a section: $1 = section, $2 = key
scalar() {
    awk -v sec="$1:" -v k="$2:" "$AWK_VALUE"'
        /^[^[:space:]#]/ { insec = ($1 == sec); next }
        insec && $1 == k { print value($0); exit }
    ' "$CONFIG"
}

# apps[]: one line per path. An entry without a path is printed as "!"
app_paths() {
    awk "$AWK_VALUE"'
        function flush() { if (open) print (path == "" ? "!" : path); open = 0; path = "" }
        /^[^[:space:]#-]/ { flush(); inapps = ($1 == "apps:"); next }
        !inapps || $1 ~ /^#/ { next }
        $1 == "-" { flush(); open = 1 }
        $1 == "path:" || ($1 == "-" && $2 == "path:") { path = value($0) }
        END { flush() }
    ' "$CONFIG"
}

APPS=$(app_paths)
[ -n "$APPS" ] || die "no apps[] entry could be read from .stdd.config.yml"
printf '%s\n' "$APPS" | grep -qx '!' && die "an apps[] entry in .stdd.config.yml has no path"
[ -n "$(scalar commands test)" ] || die "commands.test is not set in .stdd.config.yml"

PASSED=0
FAILED=""
SKIPPED=""
pass() { PASSED=$((PASSED + 1)); echo "✓ $1"; }
fail() { FAILED="$FAILED  ✗ $1
"; echo "✗ $1"; }
skip() { SKIPPED="$SKIPPED  - $1
"; }

for kind in typecheck lint test build; do
    cmd=$(scalar commands "$kind")
    if [ -z "$cmd" ]; then
        skip "$kind: not performed (commands.$kind is not set)"
        continue
    fi
    while IFS= read -r app; do
        label="app $app: $kind"
        echo ""
        echo "▶ $label ($cmd)"
        if [ ! -d "$ROOT/$app" ]; then
            fail "$label (the directory $app does not exist)"
        elif (cd "$ROOT/$app" && bash -o pipefail -c "$cmd" </dev/null 2>&1); then
            pass "$label"
        else
            fail "$label"
        fi
    done <<EOF
$APPS
EOF
done

AUDIT=""
for f in "$ROOT/.claude/hooks/trace-audit.sh" "$ROOT/.codex/hooks/trace-audit.sh"; do
    [ -f "$f" ] && { AUDIT="$f"; break; }
done
echo ""
echo "▶ traceability audit"
if [ -n "$AUDIT" ]; then
    if bash "$AUDIT" --root "$ROOT" 2>&1; then pass "traceability audit"; else fail "traceability audit"; fi
elif [ "$(scalar traceability enforce)" = "block" ]; then
    fail "traceability audit (traceability.enforce is block, but hooks/trace-audit.sh is not installed)"
else
    skip "traceability audit: not performed (hooks/trace-audit.sh is not installed)"
fi

echo ""
echo "=========================================="
printf '%s' "$SKIPPED"
if [ -n "$FAILED" ]; then
    echo "ci-check: failed checks"
    printf '%s' "$FAILED"
    exit 1
fi
echo "ci-check: $PASSED checks passed"
