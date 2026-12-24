#!/bin/bash
# PreToolUse Hook: checks the three conditions of the pre-PR review just before a PR is created.
# Registered for: Bash in both Claude and Codex (settings.json / .codex/hooks.json).
#
# Discipline (reviewing-changes skill, docs/review-process.md): create a PR only after it passes review. This is the only gate,
#   and it checks only the following three conditions. Tests and automated checks are left to CI; completing them locally is not a condition.
#   1. The content of the PR is reviewed (the reviewed commit is an ancestor of HEAD, and later commits are only fixes that fixed findings point to)
#   2. No finding that must be fixed remains (every finding with the disposition "fix" is fixed, and every "file" has an issue)
#   3. No finding is missing from the record (every finding ID at the end of the reviewer reports is in the ledger)
#   The decision itself is made by reviewing-changes/scripts/review-ledger.sh gate. This hook only calls it.
#
# Decision: acts only if the command contains `gh pr create`, which creates a PR (including `gh pr new`, `gh -R <repo> pr create`, and inside `bash -c '...'`).
# What passes:
#   - A run with STDD_REVIEW_GATE_SKIP_REASON="<reason>" in front of the command that creates the PR (an empty reason or $VAR does not pass)
#   - A branch in emergency mode (choosing-work-mode). Unmet conditions only cause a warning
# Strength: workflow.enforce_review_gate in .stdd.config.yml = off | warn (default) | block.
# On failure: passes if there is no config, no jq, or review-ledger.sh is not found (a broken hook does not stop work).
# Limitations: it cannot check PRs created by means other than `gh pr create` (the web UI, gh api, or a run from inside a script).
#   The gate checks the ledger of the current branch of the worktree where the command runs (it cannot check another branch given with --head).

command -v jq >/dev/null 2>&1 || exit 0
hook_input=$(cat)
jqr() { printf '%s' "$hook_input" | jq -r "$1 // empty" 2>/dev/null; }

[ "$(jqr '.tool_name')" = "Bash" ] || exit 0
CMD=$(jqr '.tool_input.command')
[ -n "$CMD" ] || exit 0

# Does the command create a PR? Split the command into segments at ; & | and newlines, remove quotes and parentheses, then
#   look for the sequence gh (possibly with a path before it or options such as -R) ... pr ... create|new (also inside bash -c '...')
# The skip prefix counts only as an environment variable assignment at the start of the segment that creates the PR, with a non-empty reason
#   (a string in the body or in an echo, or a $VAR value, does not count)
creates_pr() { # $1 = segment
    printf '%s' "$1" | tr "\"'()\`" '     ' \
        | grep -Eq '(^|[[:space:]/])gh([[:space:]]+[^[:space:]]+)*[[:space:]]+pr[[:space:]]+(create|new)([[:space:]]|$)'
}
has_skip_prefix() { # $1 = segment
    printf '%s' "$1" | grep -Eq "^[[:space:](]*([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*STDD_REVIEW_GATE_SKIP_REASON=(\"[^\"\$]+\"|'[^']+'|[^[:space:]\"'\$]+)[[:space:]]"
}
NEED_GATE=no
while IFS= read -r seg; do
    creates_pr "$seg" || continue
    has_skip_prefix "$seg" && continue
    NEED_GATE=yes
done <<EOF
$(printf '%s\n' "$CMD" | tr ';&|' '\n\n\n')
EOF
[ "$NEED_GATE" = yes ] || exit 0

INPUT_CWD=$(jqr '.cwd')
[ -n "$INPUT_CWD" ] && [ -d "$INPUT_CWD" ] || INPUT_CWD=$(pwd)
ROOT_DIR=$(git -C "$INPUT_CWD" rev-parse --show-toplevel 2>/dev/null) || exit 0
CONFIG="$ROOT_DIR/.stdd.config.yml"
[ -f "$CONFIG" ] || exit 0

MODE=$(awk '
    /^[^[:space:]#]/ { insec = ($1 == "workflow:"); next }
    insec && $1 == "enforce_review_gate:" { sub(/^[[:space:]]*[^:]*:[[:space:]]*/, ""); sub(/[[:space:]]+#.*$/, ""); print; exit }
' "$CONFIG" | tr -d "\"'")
case "$MODE" in
    off) exit 0 ;;
    block) ;;
    *) MODE=warn ;;
esac

find_skill_script() { # $1 = skill, $2 = script
    local d
    for d in .claude/skills .agents/skills; do
        [ -f "$ROOT_DIR/$d/$1/scripts/$2" ] && { printf '%s' "$ROOT_DIR/$d/$1/scripts/$2"; return 0; }
    done
    return 1
}
LEDGER=$(find_skill_script reviewing-changes review-ledger.sh) || exit 0

OUT=$(bash "$LEDGER" --root "$ROOT_DIR" gate 2>&1) && exit 0

WORK_MODE=$(find_skill_script choosing-work-mode work-mode.sh)
if [ -n "$WORK_MODE" ] && bash "$WORK_MODE" --root "$ROOT_DIR" active >/dev/null 2>&1; then
    MODE=warn
    SUFFIX=" (Not blocked because this branch is in emergency mode. Record it in the \"## Emergency mode\" section of the PR body, \"## 緊急モード\" in Japanese, as unreviewed scope.)"
else
    SUFFIX=" (Not blocked because enforce_review_gate=warn.)"
fi

REASON="STDD review-gate: the conditions for creating a PR are not met.
$OUT
Follow the reviewing-changes skill to correct the ledger or run a round, then create the PR.
For a PR that needs no review (such as a typo fix), prefix the command with a reason (example: STDD_REVIEW_GATE_SKIP_REASON=\"typo fix only\" gh pr create ...)."

if [ "$MODE" = "block" ]; then
    jq -n --arg r "$REASON" \
        '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:$r}}'
else
    jq -n --arg r "$REASON$SUFFIX" \
        '{hookSpecificOutput:{hookEventName:"PreToolUse",additionalContext:$r}}'
fi
exit 0
