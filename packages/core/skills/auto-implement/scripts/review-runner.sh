#!/bin/bash
# review-runner.sh — Decide whether to start parallel reviews with agent teams or with subagents.
#
# Usage:
#   review-runner.sh [--root <dir>]
#
#   Prints teams or subagents on the first line of standard output, and the reason on the second line.
#
# Decision (packages/core/docs/skill-and-agent.md §2):
#   - A Codex session (the environment variable CODEX_SESSION_ID / CODEX_THREAD_ID is set) uses subagents.
#   - In Claude Code, the value of CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS decides: 1 means teams, anything else subagents.
#     The env in settings takes precedence: the first value found in .claude/settings.local.json →
#     .claude/settings.json → ~/.claude/settings.json is used. If there is none, the environment variable is used.
#
# Limitation: in non-interactive runs (such as -p), no team is created even if the result is teams, and named subagents
#   run as ordinary subagents. The side that starts them writes which one actually ran in the completion report and the PR body.
# Requires: bash 3.2 or later. Settings files are read as plain text (jq is not used).

set -u
ROOT=""
while [ $# -gt 0 ]; do
    case "$1" in
        --root) ROOT="${2:-}"; shift 2 ;;
        --help|-h) sed -n '2,17p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "review-runner NG: unknown argument: $1 (see --help)" >&2; exit 1 ;;
    esac
done
[ -n "$ROOT" ] || ROOT=$(git rev-parse --show-toplevel 2>/dev/null || pwd)

if [ -n "${CODEX_SESSION_ID:-}${CODEX_THREAD_ID:-}" ]; then
    echo "subagents"
    echo "Codex session (agent teams are not available)"
    exit 0
fi

KEY=CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS

# Extract a value in the env of a settings file (both "KEY": "1" and "KEY": 1)
settings_value() {
    [ -f "$1" ] || return 1
    local v
    v=$(tr -d '\n' < "$1" | grep -o "\"$KEY\"[[:space:]]*:[[:space:]]*\"\{0,1\}[^\",}]*" | head -1 \
        | sed -E "s/^\"$KEY\"[[:space:]]*:[[:space:]]*\"?//; s/[[:space:]]+$//")
    [ -n "$v" ] || return 1
    printf '%s' "$v"
}

VALUE=""
SOURCE=""
for f in "$ROOT/.claude/settings.local.json" "$ROOT/.claude/settings.json" "${HOME:-}/.claude/settings.json"; do
    if v=$(settings_value "$f"); then VALUE="$v"; SOURCE="$f"; break; fi
done
if [ -z "$SOURCE" ] && [ -n "${CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS+x}" ]; then
    VALUE="$CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS"; SOURCE="environment variable"
fi

if [ "$VALUE" = "1" ]; then
    echo "teams"
    echo "$KEY=1 ($SOURCE)"
else
    echo "subagents"
    if [ -n "$SOURCE" ]; then echo "$KEY=$VALUE ($SOURCE)"; else echo "$KEY is not set"; fi
fi
