#!/bin/bash
# PreToolUse Hook: stops full test runs that do not narrow the target.
# Registered for: Bash in both Claude and Codex (settings.json / .codex/hooks.json).
#
# Discipline (auto-implement references/implementation.md): to check Red / Green, run only the target tests.
#   Full runs belong to the QA phase (qa-engineer), the pre-push hook, and CI.
#   Repeating full runs adds up waiting time and buries the results of the tests you want to check.
#
# Decision: for each segment of the command split at && / || / ; / | / &, if what remains after removing the leading environment
#   variable assignments is commands.test in .stdd.config.yml itself, with no target (an argument not starting with -) after it, it is a full run.
#   Examples (commands.test is "npm test"): `npm test`, `cd app && npm test`, and `npm test -- --watch=false` are full runs;
#   `npm test -- src/foo.test.ts` and `npm test -- -t "can save"` pass as narrowed runs.
#   Redirects (> log, 2>&1) do not count as arguments.
#   Forms that narrow the target only with an option (such as --grep=foo) are also judged as full runs. In that case, pass the target as an argument or use the prefix below.
#
# What passes:
#   - The qa-engineer subagent (full runs are the role of its phase)
#   - A run prefixed with STDD_FULL_TEST_REASON="<reason>" (an empty reason does not pass)
#   - Runs that happen outside the hook (child processes started from the pre-push hook or an npm script)
#
# Strength: workflow.enforce_test_scope in .stdd.config.yml = off | warn (default) | block.
# On failure: passes if there is no config, no commands.test, or no jq.

command -v jq >/dev/null 2>&1 || exit 0
hook_input=$(cat)

jqr() { printf '%s' "$hook_input" | jq -r "$1 // empty" 2>/dev/null; }

[ "$(jqr '.tool_name')" = "Bash" ] || exit 0
[ "$(jqr '.agent_type')" = "qa-engineer" ] && exit 0
CMD=$(jqr '.tool_input.command')
[ -z "$CMD" ] && exit 0

INPUT_CWD=$(jqr '.cwd')
[ -n "$INPUT_CWD" ] && [ -d "$INPUT_CWD" ] || INPUT_CWD=$(pwd)
ROOT_DIR=$(git -C "$INPUT_CWD" rev-parse --show-toplevel 2>/dev/null) || exit 0
CONFIG="$ROOT_DIR/.stdd.config.yml"
[ -f "$CONFIG" ] || exit 0

yaml_scalar() {
    awk -v sec="$1:" -v k="$2:" '
        /^[^[:space:]]/ { insec = ($1 == sec) }
        insec && $1 == k {
            sub(/^[[:space:]]*[^:]*:[[:space:]]*/, "", $0)
            sub(/[[:space:]]+#.*$/, "", $0)
            print $0
            exit
        }
    ' "$CONFIG"
}

strip_quotes() {
    local v="$1"
    v="${v%\"}"; v="${v#\"}"
    v="${v%\'}"; v="${v#\'}"
    printf '%s' "$v"
}

MODE=$(strip_quotes "$(yaml_scalar workflow enforce_test_scope)")
case "$MODE" in
    off) exit 0 ;;
    block) ;;
    *) MODE=warn ;;
esac

squeeze() { printf '%s' "$1" | tr -s ' \t' '  ' | sed -E 's/^ //; s/ $//'; }

TEST_CMD=$(squeeze "$(strip_quotes "$(yaml_scalar commands test)")")
[ -z "$TEST_CMD" ] && exit 0

# Put each segment on its own line (split at &&, ||, ;, |, & and newlines). Redirects such as 2>&1 are removed first.
SEGMENTS=$(printf '%s\n' "$CMD" \
    | sed -E 's/[0-9]*>&[0-9]+//g; s/[0-9]*>>?[[:space:]]*[^[:space:];&|]+//g; s/<[[:space:]]*[^[:space:];&|]+//g' \
    | sed -E 's/\&\&|\|\||;|\||&/\
/g')

is_full_run() { # $1=segment. Returns 0 for a full run
    local seg rest w
    seg=$(squeeze "$1")
    # Remove the leading environment variable assignments (the reason prefix is handled separately)
    while :; do
        case "$seg" in
            STDD_FULL_TEST_REASON=*) return 1 ;;
            [A-Za-z_]*=*)
                case "${seg%% *}" in
                    *=*) [ "${seg#* }" = "$seg" ] && return 1; seg="${seg#* }" ;;
                    *) break ;;
                esac ;;
            *) break ;;
        esac
    done
    case "$seg" in
        "$TEST_CMD") return 0 ;;
        "$TEST_CMD "*) rest="${seg#"$TEST_CMD" }" ;;
        *) return 1 ;;
    esac
    set -f
    for w in $rest; do
        case "$w" in
            --|-*) ;;
            *) set +f; return 1 ;;
        esac
    done
    set +f
    return 0
}

# Reason prefix: an empty reason (STDD_FULL_TEST_REASON= / ="" / '') does not count as a prefix
has_empty_reason() {
    printf '%s' "$1" | grep -Eq "STDD_FULL_TEST_REASON=(\"\"|''|[[:space:]]|$)"
}

FOUND=""
while IFS= read -r s; do
    [ -z "$s" ] && continue
    if has_empty_reason "$s"; then
        s=$(printf '%s' "$s" | sed -E "s/STDD_FULL_TEST_REASON=(\"\"|'')?//")
    fi
    if is_full_run "$s"; then FOUND=$(squeeze "$s"); break; fi
done <<EOF
$SEGMENTS
EOF
[ -z "$FOUND" ] && exit 0

REASON="STDD test-scope: you are about to start a full test run ($FOUND). \
To check Red / Green, pass the target test file or test name as an argument (example: $TEST_CMD <test file>). \
Full test runs belong to the QA phase, pre-push, and CI. If you do need a full test run, put the reason in front of the command \
(example: STDD_FULL_TEST_REASON=\"changed a shared component\" $TEST_CMD)."

if [ "$MODE" = "block" ]; then
    jq -n --arg r "$REASON" \
        '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:$r}}'
else
    jq -n --arg r "$REASON (The run was not stopped because enforce_test_scope=warn.)" \
        '{hookSpecificOutput:{hookEventName:"PreToolUse",additionalContext:$r}}'
fi
exit 0
