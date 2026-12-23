#!/bin/bash
# worktree-lock.sh — Declare the one worktree this session works in.
#
# Usage:
#   worktree-lock.sh lock [--root <dir>] [--allow <dir>]... [--session <id>]
#   worktree-lock.sh status [--session <id>]
#   worktree-lock.sh unlock [--session <id>]
#
#   lock    Declare --root (default: the current worktree). --allow adds a directory outside the worktree
#           that may be written to (such as a temporary directory; repeatable). Declaring again replaces the declaration
#   status  Show the declaration. Warn if the current branch differs from the branch at declaration
#   unlock  Remove the declaration
#
# Once declared, the worktree-lock-guard.sh hook checks where subagents started from this session write and
# run commands against the declaration. The side that starts subagents (the main agent) declares it,
# not the subagents themselves. Sessions without a declaration are not affected.
#
# The session ID comes from --session, or else from the environment variables CLAUDE_CODE_SESSION_ID /
# CODEX_SESSION_ID / CODEX_THREAD_ID in this order (the same value as the session_id the hook receives).
# Stored in stdd-worktree-lock/<session ID> under the git common directory (outside the worktree; never committed).
# Format: one key=value per line (root / allow / branch / declared_at). If the literal root path and the real
# path (symbolic links resolved) differ, both are written.
# Requires: bash 3.2 or later, git.

set -u

CMD=""; ROOT=""; SESSION=""; ALLOWS=()
while [ $# -gt 0 ]; do
    case "$1" in
        --root) ROOT="${2:-}"; shift 2 ;;
        --allow) ALLOWS+=("${2:-}"); shift 2 ;;
        --session) SESSION="${2:-}"; shift 2 ;;
        --help|-h) sed -n '2,23p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        lock|status|unlock)
            [ -z "$CMD" ] || { echo "worktree-lock NG: specify only one command" >&2; exit 1; }
            CMD="$1"; shift ;;
        *) echo "worktree-lock NG: unknown argument: $1 (see --help)" >&2; exit 1 ;;
    esac
done

die() { echo "worktree-lock NG: $*" >&2; exit 1; }

[ -n "$CMD" ] || die "specify a command (lock / status / unlock)"

[ -n "$SESSION" ] || SESSION="${CLAUDE_CODE_SESSION_ID:-${CODEX_SESSION_ID:-${CODEX_THREAD_ID:-}}}"
[ -n "$SESSION" ] || die "cannot determine the session ID. Specify --session <id>"
case "$SESSION" in
    *..*|*[!A-Za-z0-9._-]*) die "the session ID contains characters that cannot be used in a file name: $SESSION" ;;
esac

BASE="${ROOT:-.}"
[ -d "$BASE" ] || die "directory not found: $BASE"
COMMON=$(git -C "$BASE" rev-parse --git-common-dir 2>/dev/null) || die "not a git repository: $BASE"
case "$COMMON" in
    /*) ;;
    *) COMMON="$(cd "$BASE" && cd "$COMMON" && pwd)" ;;
esac
LOCK_DIR="$COMMON/stdd-worktree-lock"
LOCK_FILE="$LOCK_DIR/$SESSION"

case "$CMD" in
    status)
        if [ ! -f "$LOCK_FILE" ]; then
            echo "worktree-lock: no declaration (session $SESSION)"
            exit 0
        fi
        cat "$LOCK_FILE"
        root=$(sed -n 's/^root=//p' "$LOCK_FILE" | head -n 1)
        branch=$(sed -n 's/^branch=//p' "$LOCK_FILE" | head -n 1)
        now=$(git -C "$root" rev-parse --abbrev-ref HEAD 2>/dev/null || true)
        if [ -n "$branch" ] && [ -n "$now" ] && [ "$branch" != "$now" ]; then
            echo "Warning: the branch at declaration ($branch) differs from the current branch ($now). Check where you are working" >&2
        fi
        exit 0 ;;
    unlock)
        rm -f "$LOCK_FILE"
        echo "worktree-lock: declaration removed (session $SESSION)"
        exit 0 ;;
esac

TOP=$(git -C "$BASE" rev-parse --show-toplevel 2>/dev/null) || die "cannot determine the worktree root: $BASE"
REAL=$(cd "$TOP" && pwd -P)
BRANCH=$(git -C "$TOP" rev-parse --abbrev-ref HEAD 2>/dev/null || true)

mkdir -p "$LOCK_DIR" || die "cannot create the lock directory: $LOCK_DIR"
{
    echo "root=$TOP"
    [ "$REAL" != "$TOP" ] && echo "root=$REAL"
    for a in ${ALLOWS[@]+"${ALLOWS[@]}"}; do
        [ -d "$a" ] || die "--allow directory not found: $a"
        a_abs=$(cd "$a" && pwd)
        a_real=$(cd "$a" && pwd -P)
        echo "allow=$a_abs"
        [ "$a_real" != "$a_abs" ] && echo "allow=$a_real"
    done
    echo "branch=$BRANCH"
    echo "declared_at=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
} > "$LOCK_FILE.tmp" && mv "$LOCK_FILE.tmp" "$LOCK_FILE" || die "cannot write the declaration: $LOCK_FILE"

MAIN_TOP=$(git -C "$COMMON/.." rev-parse --show-toplevel 2>/dev/null || true)
if [ -n "$MAIN_TOP" ] && [ "$MAIN_TOP" = "$TOP" ]; then
    echo "Warning: you declared the main worktree. For parallel work, create a separate worktree first and then declare it" >&2
fi
echo "worktree-lock: declared $TOP (branch $BRANCH / session $SESSION)"
