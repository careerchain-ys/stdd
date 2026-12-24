#!/bin/bash
# work-mode.sh — declare, check, and clear the work mode (normal / emergency).
#
# Usage:
#   work-mode.sh [--root <dir>] <command> [args]
#
#   declare --reason <reason>  Declare emergency mode on the current branch. Does nothing unless a record of the
#                              user's request (left by the hook work-mode-prompt.sh) exists and has not expired.
#                              The request record is removed once used (one request allows one declaration)
#   active                     Exit 0 if emergency mode is active on the current branch, otherwise exit 1 (prints nothing)
#   status                     Show the work mode of the current branch
#   clear                      Remove the declaration for the current branch (back to normal mode)
#
# ../SKILL.md defines what emergency mode relaxes and what it keeps. This script only handles the declaration record.
#
# A declaration applies to one branch only. It lives outside the worktree (stdd-work-mode/<branch with / replaced by __>
# under the git common directory), so it is never part of a commit or a diff.
# The format is one key=value per line (mode / branch / reason / declared_at / requested_at / request).
#
# It is not tamper-proof. Anyone can write to that location, so the record only notes what the user chose.
# The skill and the rules forbid agents to write the request or declaration files directly.
#
# Settings: emergency_mode in .stdd.config.yml
#   enabled              false makes declare refuse and active always report inactive (default true)
#   request_ttl_minutes  How long a request record stays valid (minutes, default 120)
# Requires: bash 3.2 or later, git.

set -u

ROOT=""
CMD=""
ARGS=()
while [ $# -gt 0 ]; do
    case "$1" in
        --root) ROOT="${2:-}"; shift 2 ;;
        --help|-h) sed -n '2,26p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *)
            if [ -z "$CMD" ]; then CMD="$1"; else ARGS+=("$1"); fi
            shift ;;
    esac
done

die() { echo "work-mode NG: $*" >&2; exit 1; }

[ -n "$CMD" ] || die "specify a command (declare / active / status / clear; see --help)"

if [ -z "$ROOT" ]; then
    ROOT=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
fi
CONFIG="$ROOT/.stdd.config.yml"

# ---------------------------------------------------------------------------
# .stdd.config.yml (parser without external dependencies)
# ---------------------------------------------------------------------------
config_block() {
    [ -f "$CONFIG" ] || return 0
    awk -v blk="$1:" '
        /^[^[:space:]#]/ { inblk = ($1 == blk) ; next }
        inblk { print }
    ' "$CONFIG"
}
EM_BLOCK="$(config_block emergency_mode)"
cfg() {
    local v
    v=$(printf '%s\n' "$EM_BLOCK" | awk -v k="$1:" '
        $1 == k { sub(/^[[:space:]]*[^:]*:[[:space:]]*/, ""); print; exit }
    ')
    case "$v" in
        \"*) v="${v#\"}"; v="${v%%\"*}" ;;
        \'*) v="${v#\'}"; v="${v%%\'*}" ;;
        *)   v=$(printf '%s' "$v" | sed 's/[[:space:]]#.*$//; s/[[:space:]]*$//') ;;
    esac
    printf '%s' "${v:-$2}"
}
primary_branch() {
    [ -f "$CONFIG" ] || { echo main; return; }
    local v
    v=$(awk '
        /^[^[:space:]#]/ { insec = ($1 == "project:"); next }
        insec && $1 == "primary_branch:" { sub(/^[[:space:]]*[^:]*:[[:space:]]*/, ""); print; exit }
    ' "$CONFIG" | tr -d "\"'" | sed 's/[[:space:]]#.*$//; s/[[:space:]]*$//')
    printf '%s' "${v:-main}"
}

ENABLED=$(cfg enabled true)
TTL_MIN=$(cfg request_ttl_minutes 120)
case "$TTL_MIN" in ''|*[!0-9]*) TTL_MIN=120 ;; esac

now_epoch() { printf '%s' "${STDD_NOW:-$(date +%s)}"; }
current_branch() { git -C "$ROOT" branch --show-current 2>/dev/null; }

state_dir() {
    local common
    common=$(cd "$ROOT" 2>/dev/null && cd "$(git rev-parse --git-common-dir 2>/dev/null)" 2>/dev/null && pwd) || return 1
    printf '%s/stdd-work-mode' "$common"
}
declaration_file() {
    local d
    d=$(state_dir) || return 1
    printf '%s/%s' "$d" "$(printf '%s' "$1" | sed 's|/|__|g')"
}

# Read the value of key=value: $1 = file, $2 = key
field() { sed -n "s/^$2=//p" "$1" 2>/dev/null | head -1; }

# Is the declaration active on the current branch? One that cannot be read, lacks a field, or names another branch is treated as inactive
#   Replacing / with __ in branch names is not one-to-one, so the branch field inside is compared, not the file name
is_active() {
    local branch="$1" f
    [ "$ENABLED" = "false" ] && return 1
    [ -n "$branch" ] || return 1
    f=$(declaration_file "$branch") || return 1
    [ -f "$f" ] || return 1
    [ "$(field "$f" mode)" = "emergency" ] || return 1
    [ "$(field "$f" branch)" = "$branch" ] || return 1
    [ -n "$(field "$f" reason)" ] || return 1
    case "$(field "$f" declared_at)" in ''|*[!0-9]*) return 1 ;; esac
    return 0
}

fmt_time() { date -u -r "$1" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d "@$1" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || printf '%s' "$1"; }

cmd_active() {
    is_active "$(current_branch)" && exit 0
    exit 1
}

cmd_status() {
    local branch f
    branch=$(current_branch)
    [ -n "$branch" ] || die "cannot resolve the branch (not a git worktree, or detached HEAD: $ROOT)"
    if is_active "$branch"; then
        f=$(declaration_file "$branch")
        echo "Work mode: emergency mode (branch $branch, declared $(fmt_time "$(field "$f" declared_at)"), reason: $(field "$f" reason))"
        echo "  User request: $(field "$f" request)"
    else
        echo "Work mode: normal mode (branch $branch)"
    fi
}

cmd_clear() {
    local branch f
    branch=$(current_branch)
    [ -n "$branch" ] || die "cannot resolve the branch (not a git worktree, or detached HEAD: $ROOT)"
    f=$(declaration_file "$branch") || die "cannot determine where declarations live"
    if [ -f "$f" ]; then
        rm -f "$f" || die "cannot remove the declaration: $f"
        echo "work-mode OK: removed the emergency mode declaration (branch $branch). The branch is back in normal mode"
    else
        echo "work-mode OK: there is no declaration (branch $branch is in normal mode)"
    fi
}

cmd_declare() {
    local reason=""
    while [ $# -gt 0 ]; do
        case "$1" in
            --reason) reason="${2:-}"; shift 2 ;;
            *) die "declare: unknown argument: $1" ;;
        esac
    done
    [ "$ENABLED" = "false" ] && die "emergency mode is not available in this project because emergency_mode.enabled is false"
    reason=$(printf '%s' "$reason" | tr '\r\n\t' '   ' | sed 's/  */ /g; s/^ //; s/ $//')
    [ -n "$reason" ] || die "--reason is empty (write the reason the user gave, in one line)"

    local branch
    branch=$(current_branch)
    [ -n "$branch" ] || die "cannot resolve the branch (no declaration on a detached HEAD: $ROOT)"
    [ "$branch" = "$(primary_branch)" ] && die "emergency mode is not declared on the primary branch ($branch). Create a working branch first"

    local dir req requested_at request now age
    dir=$(state_dir) || die "cannot determine where declarations live (not a git worktree: $ROOT)"
    req="$dir/request"
    if [ ! -f "$req" ]; then
        echo "work-mode NG: there is no record of a request from the user" >&2
        echo "  Emergency mode can be declared only after the user explicitly says \"emergency mode\" or \"緊急モード\" in a message (recorded by the hook work-mode-prompt.sh)" >&2
        echo "  The agent does not declare it on its own judgment. If needed, ask the user which work mode to use" >&2
        exit 1
    fi
    requested_at=$(field "$req" requested_at)
    request=$(field "$req" request)
    case "$requested_at" in ''|*[!0-9]*) die "cannot read the request record: $req" ;; esac
    now=$(now_epoch)
    age=$(( (now - requested_at) / 60 ))
    if [ "$age" -gt "$TTL_MIN" ]; then
        echo "work-mode NG: the record of the user request is too old (${age} minutes ago; valid for ${TTL_MIN} minutes)" >&2
        echo "  Ask the user again whether to proceed in emergency mode" >&2
        exit 1
    fi

    local f
    f=$(declaration_file "$branch") || die "cannot determine where declarations live"
    mkdir -p "$dir" || die "cannot create the declaration directory: $dir"
    {
        printf 'mode=emergency\n'
        printf 'branch=%s\n' "$branch"
        printf 'reason=%s\n' "$reason"
        printf 'declared_at=%s\n' "$now"
        printf 'requested_at=%s\n' "$requested_at"
        printf 'request=%s\n' "$request"
    } > "$f" || die "cannot write the declaration: $f"
    rm -f "$req"
    echo "work-mode OK: declared emergency mode (branch $branch)"
    echo "  Put a \"## Emergency mode\" section (\"## 緊急モード\" in Japanese) at the top of the PR body, and post process telemetry with --exempt emergency"
}

case "$CMD" in
    declare) cmd_declare ${ARGS[@]+"${ARGS[@]}"} ;;
    active) cmd_active ;;
    status) cmd_status ;;
    clear) cmd_clear ;;
    *) die "unknown command: $CMD (declare / active / status / clear)" ;;
esac
