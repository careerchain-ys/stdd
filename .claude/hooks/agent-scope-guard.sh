#!/bin/bash
# PreToolUse Hook: checks that a reviewing subagent does not modify the worktree under review.
# Registered for: Claude: Edit / Write / MultiEdit / NotebookEdit and Bash (settings.json);
#       Codex: apply_patch|Edit|Write and Bash (.codex/hooks.json).
#
# Discipline (agents/*-reviewer.md):
#   - A reviewer (requirements-reviewer / tech-specs-reviewer / test-reviewer / code-reviewer) does not modify the worktree
#     under review. Its role is to look with different eyes from the author, so it returns findings as its result and leaves the fixes to the caller.
#   - code-reviewer / test-reviewer may run tests and reproduction scripts in their own worktree (isolation: worktree).
#   The tools setting alone cannot prevent writes through Bash, so they are checked here (policy: docs/discipline-automation.md §3.1).
#
# Decision:
#   - Only subagent calls are checked (input with agent_id). The main agent passes.
#     A call passes unless agent_type is one of the four above, or one of those names followed by "-" and more (such as
#     code-reviewer-security, given to agent teams members). qa-engineer and others are out of scope.
#   - "Isolated" means that the git toplevel of the subagent cwd (.cwd in the input) differs from the worktree under review
#     (the toplevel of CLAUDE_PROJECT_DIR).
#   - When isolated:
#       Bash passes.
#       A write is a violation only if the git toplevel of its target is the worktree under review.
#       For a file that does not exist yet, the nearest existing parent directory decides. Claude creates worktrees under
#       .claude/worktrees/, inside the path of the worktree under review, so a path prefix match is not used.
#   - When not isolated, or when CLAUDE_PROJECT_DIR is not set (Codex and others), only reading is allowed:
#       A write is a violation wherever it goes.
#       Bash may run only one command per call. Chaining, pipes, redirects, substitutions, or newlines are a violation.
#       The one remaining command is a violation if it does not match the read-only allowlist (is_read_only_command below).
#       A prefix match would let chaining and write options through, so the whole command is checked.
#
# Strength: workflow.enforce_agent_scope in .stdd.config.yml = off | warn (default) | block.
#   warn only reports the violation in the context and does not stop the operation. block denies it.
#   The setting is read from the worktree under review (or from the worktree of cwd if there is none).
# On failure: passes if there is no config, no jq, or the input cannot be read (a broken hook does not stop work).
#
# Limitations:
#   - It cannot prevent an isolated shell from modifying the worktree under review through an absolute path (command text is not interpreted).
#     At integration, the main session detects this by checking that git status --porcelain and HEAD have not changed
#     (auto-implement phases.md "How to use reviewers").
#   - For a subagent started with a name, or an agent teams member, agent_type may contain the given name.
#     When you name a reviewer, start the name with the agent name (auto-implement phases.md "How to launch").
#   - Symbolic links are not followed (the read-only decision uses the literal text).

command -v jq >/dev/null 2>&1 || exit 0
hook_input=$(cat)

jqr() { printf '%s' "$hook_input" | jq -r "$1 // empty" 2>/dev/null; }

AGENT_ID=$(jqr '.agent_id')
[ -z "$AGENT_ID" ] && exit 0
AGENT_TYPE=$(jqr '.agent_type')
case "$AGENT_TYPE" in
    requirements-reviewer|tech-specs-reviewer|test-reviewer|code-reviewer) ;;
    requirements-reviewer-*|tech-specs-reviewer-*|test-reviewer-*|code-reviewer-*) ;;
    *) exit 0 ;;
esac

TOOL=$(jqr '.tool_name')
INPUT_CWD=$(jqr '.cwd')
[ -n "$INPUT_CWD" ] && [ -d "$INPUT_CWD" ] || INPUT_CWD=$(pwd)

toplevel_of() { git -C "$1" rev-parse --show-toplevel 2>/dev/null; }

CWD_TOP=$(toplevel_of "$INPUT_CWD") || exit 0
PROJECT_TOP=""
if [ -n "${CLAUDE_PROJECT_DIR:-}" ] && [ -d "$CLAUDE_PROJECT_DIR" ]; then
    PROJECT_TOP=$(toplevel_of "$CLAUDE_PROJECT_DIR") || PROJECT_TOP=""
fi
ISOLATED=0
[ -n "$PROJECT_TOP" ] && [ "$PROJECT_TOP" != "$CWD_TOP" ] && ISOLATED=1

CONFIG=""
[ -n "$PROJECT_TOP" ] && [ -f "$PROJECT_TOP/.stdd.config.yml" ] && CONFIG="$PROJECT_TOP/.stdd.config.yml"
[ -z "$CONFIG" ] && [ -f "$CWD_TOP/.stdd.config.yml" ] && CONFIG="$CWD_TOP/.stdd.config.yml"
[ -n "$CONFIG" ] || exit 0

# --- .stdd.config.yml parser (no external dependencies; same approach as spec-first-check.sh) ---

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

MODE=$(strip_quotes "$(yaml_scalar workflow enforce_agent_scope)")
case "$MODE" in
    off) exit 0 ;;
    block) ;;
    *) MODE=warn ;;
esac

# --- Path handling ---

# Normalize literally (collapse . and ..; symbolic links are not followed)
normalize_abs() {
    local p="$1" out="" seg
    local IFS='/'
    for seg in $p; do
        case "$seg" in
            ''|.) ;;
            ..) out="${out%/*}" ;;
            *) out="$out/$seg" ;;
        esac
    done
    printf '%s' "${out:-/}"
}

# --- Reporting violations ---

violation() {
    local reason="STDD agent-scope: $1"
    if [ "$MODE" = "block" ]; then
        jq -n --arg r "$reason" \
            '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:$r}}'
    else
        jq -n --arg r "$reason (The operation was not stopped because enforce_agent_scope=warn.)" \
            '{hookSpecificOutput:{hookEventName:"PreToolUse",additionalContext:$r}}'
    fi
    exit 0
}

# --- Checking writes ---

check_write_target() {
    local p="$1" abs
    case "$p" in
        /*) abs="$p" ;;
        *) abs="$INPUT_CWD/$p" ;;
    esac
    abs=$(normalize_abs "$abs")
    if [ "$ISOLATED" = 1 ]; then
        # For a file that does not exist yet, the nearest existing parent directory decides
        local d="$abs" top
        [ -d "$d" ] || d=$(dirname "$d")
        while [ ! -d "$d" ] && [ "$d" != "/" ]; do d=$(dirname "$d"); done
        top=$(toplevel_of "$d") || return 0
        [ "$top" = "$PROJECT_TOP" ] || return 0
        violation "$AGENT_TYPE is a role that does not modify the worktree under review ($PROJECT_TOP), but it is trying to edit $abs. Put reproduction files in your own worktree ($CWD_TOP), and return findings in your review result."
    fi
    violation "$AGENT_TYPE is a role that does not modify files, but it is trying to edit $abs. Return findings in your review result."
}

case "$TOOL" in
    Edit|Write|MultiEdit|NotebookEdit)
        P=$(jqr '.tool_input.file_path')
        [ -z "$P" ] && P=$(jqr '.tool_input.notebook_path')
        [ -z "$P" ] && exit 0
        check_write_target "$P"
        exit 0
        ;;
    apply_patch)
        CMD=$(jqr '.tool_input.command')
        FILES=$(printf '%s\n' "$CMD" | sed -n -E 's/^\*\*\* (Add|Update|Delete) File: (.+)$/\2/p; s/^\*\*\* Move to: (.+)$/\1/p')
        while IFS= read -r f; do
            [ -z "$f" ] && continue
            check_write_target "$f"
        done <<EOF
$FILES
EOF
        exit 0
        ;;
    Bash) ;;
    *) exit 0 ;;
esac

# --- Checking Bash ---

# If isolated, pass (tests and reproductions run in its own worktree; see the limitations in the header comment)
[ "$ISOLATED" = 1 ] && exit 0

CMD=$(jqr '.tool_input.command')
[ -z "$CMD" ] && exit 0

READ_ONLY_HINT="You are not in a separate worktree, so you can run only one read-only command per call (ls / cat / head / tail / wc / grep / rg / find / pwd, git log / show / diff / status / blame / ls-files / rev-parse / grep, bash .claude/hooks/trace-audit.sh). Edit files with Edit / Write."

# Shell control characters (chaining, pipes, redirects, substitutions, groups, line continuation, newlines)
# ($ is denied only in forms that lead to an expansion. A $ at the end of a regular expression passes)
case "$CMD" in
    *';'*|*'&'*|*'|'*|*'>'*|*'<'*|*'`'*|*'$('*|*'${'*|*'$'[A-Za-z_0-9@*#?!-]*|*'('*|*')'*|*'{'*|*'}'*|*'\'*)
        violation "The shell command from $AGENT_TYPE contains chaining, a pipe, a redirect, or a substitution ($CMD). $READ_ONLY_HINT" ;;
esac
NL='
'
case "$CMD" in
    *"$NL"*) violation "The shell command from $AGENT_TYPE has multiple lines. $READ_ONLY_HINT" ;;
esac

# Read-only allowlist. The first word (and the subcommand for git) decides, and options that lead to writing or to
# starting an external command are denied individually.
is_read_only_command() {
    # shellcheck disable=SC2086
    set -- $1
    local head="$1" a
    shift
    case "$head" in
        ls|cat|head|tail|wc|grep|pwd) return 0 ;;
        rg)
            for a in "$@"; do
                case "$a" in --pre|--pre=*|--pre-glob*) return 1 ;; esac
            done
            return 0 ;;
        find)
            for a in "$@"; do
                case "$a" in -exec|-execdir|-ok|-okdir|-delete|-fprint|-fprint0|-fprintf|-fls) return 1 ;; esac
            done
            return 0 ;;
        git)
            case "$1" in
                log|show|diff|status|blame|ls-files|rev-parse|grep) ;;
                *) return 1 ;;
            esac
            shift
            for a in "$@"; do
                case "$a" in
                    --output|--output=*|-O*|--open-files-in-pager*|--ext-diff|-c|--exec-path*) return 1 ;;
                esac
            done
            return 0 ;;
        bash|sh)
            case "$1" in
                .claude/hooks/trace-audit.sh|./.claude/hooks/trace-audit.sh) return 0 ;;
            esac
            return 1 ;;
    esac
    return 1
}

is_read_only_command "$CMD" && exit 0
violation "$AGENT_TYPE is trying to run a command that is not on the read-only allowlist ($CMD). $READ_ONLY_HINT"
