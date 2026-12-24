#!/bin/bash
# work-overlap.sh — Detect overlap with parallel work (no dependencies; gh is used only to check PRs)
#
# Before starting work, check whether the files you will touch (or have touched) overlap with other work.
#   1. Other worktrees: the diff from the primary branch (committed) and uncommitted changes (including untracked files)
#   2. Open PRs: the files changed in open PRs (except the PR of the current branch)
# The rules are in the STDD methodology document on parallel work (parallel-work.md).
#
# Usage:
#   work-overlap.sh                          Check the changes in the current worktree (diff + uncommitted)
#   work-overlap.sh --path <p> [--path <p>]  Check files and directories you plan to touch (before starting work)
#   Options: --base <ref> (base of the comparison; default origin/<project.primary_branch>) / --no-pr (do not check PRs)
#
# Exit codes: 0 = no overlap / 2 = overlap found / 1 = invalid arguments or a read failure
#   If any source cannot be read, it does not report "no overlap" (it exits 1 even if an overlap was found).
#
# Setting used (.stdd.config.yml): project.primary_branch (default main). It also works without the file.
# git commands run in other worktrees use --no-optional-locks so that they do not rewrite the index.

set -u
set -o pipefail

PATHS=()
BASE=""
CHECK_PR=1
PR_LIMIT=200

usage() { sed -n '2,19p' "$0" | sed 's/^# \{0,1\}//'; }
fail() { echo "work-overlap NG: $1" >&2; exit 1; }

while [ $# -gt 0 ]; do
    case "$1" in
        --path) [ $# -ge 2 ] && [ -n "$2" ] || fail "--path has no value"; PATHS+=("$2"); shift 2 ;;
        --base) [ $# -ge 2 ] && [ -n "$2" ] || fail "--base has no value"; BASE="$2"; shift 2 ;;
        --no-pr) CHECK_PR=0; shift ;;
        --help|-h) usage; exit 0 ;;
        *) fail "unknown argument: $1 (see --help)" ;;
    esac
done

TOP=$(git rev-parse --show-toplevel 2>/dev/null) || fail "run this inside a git worktree"
PREFIX=$(git rev-parse --show-prefix 2>/dev/null)
TOP_REAL=$(cd "$TOP" && pwd -P)

if [ -z "$BASE" ]; then
    BRANCH=""
    if [ -f "$TOP/.stdd.config.yml" ]; then
        BRANCH=$(awk '
            /^[^[:space:]]/ { insec = ($1 == "project:") }
            insec && $1 == "primary_branch:" { sub(/^[[:space:]]*primary_branch:[[:space:]]*/, ""); print; exit }
        ' "$TOP/.stdd.config.yml" | sed -e 's/[[:space:]]*#.*$//' -e 's/^["'\'']//' -e 's/["'\'']$//')
    else
        echo "work-overlap: .stdd.config.yml not found; assuming the primary branch is main" >&2
    fi
    BASE="origin/${BRANCH:-main}"
fi
git rev-parse --verify --quiet "$BASE^{commit}" >/dev/null || fail "base $BASE not found (run git fetch or specify it with --base)"

# --- Target paths (relative to the repository) -----------------------------------
TARGETS_FILE=$(mktemp "${TMPDIR:-/tmp}/work-overlap.XXXXXX")
FOUND_FILE=$(mktemp "${TMPDIR:-/tmp}/work-overlap.XXXXXX")
trap 'rm -f "$TARGETS_FILE" "$FOUND_FILE"' EXIT

normalize() {
    local p="$1"
    case "$p" in
        "$TOP") echo ""; return ;;
        "$TOP"/*) p="${p#"$TOP"/}" ;;
        /*) return 1 ;;
        *) p="$PREFIX$p" ;;
    esac
    while [ "${p#./}" != "$p" ]; do p="${p#./}"; done
    p="${p//\/.\//\/}"
    while [ "${p%/}" != "$p" ] || [ "${p%/.}" != "$p" ]; do p="${p%/}"; p="${p%/.}"; done
    [ "$p" = "." ] && p=""
    case "/$p/" in */../*) return 1 ;; esac
    printf '%s\n' "$p"
}

# Extract paths from the output of git status --porcelain -z (both old and new for a rename)
status_paths() {
    local rec code
    while IFS= read -r -d '' rec; do
        code="${rec:0:2}"
        printf '%s\n' "${rec:3}"
        case "$code" in
            R*|C*|?R|?C) IFS= read -r -d '' rec && printf '%s\n' "$rec" ;;
        esac
    done
}

# $1 = path of the worktree. Prints the paths in the diff from the primary branch and in uncommitted changes.
changed_paths() {
    local wt="$1" diff status
    diff=$(git -C "$wt" --no-optional-locks diff --name-only "$BASE...HEAD" 2>/dev/null) || return 1
    status=$(git -C "$wt" --no-optional-locks status --porcelain -z --untracked-files=all 2>/dev/null | status_paths) || return 1
    printf '%s\n%s\n' "$diff" "$status" | grep -v '^$' | sort -u || true
}

if [ ${#PATHS[@]} -gt 0 ]; then
    for raw in "${PATHS[@]}"; do
        n=$(normalize "$raw") || fail "--path points outside the repository: $raw"
        [ -n "$n" ] || fail "--path points to the whole repository (it overlaps with everything): $raw"
        printf '%s\n' "$n" >> "$TARGETS_FILE"
    done
else
    changed_paths "$TOP" > "$TARGETS_FILE" || fail "cannot read the changes in the current worktree"
fi
sort -u "$TARGETS_FILE" -o "$TARGETS_FILE"
TARGET_COUNT=$(grep -c . "$TARGETS_FILE")
if [ "$TARGET_COUNT" -eq 0 ]; then
    fail "no target files (before starting work, specify the files you plan to touch with --path)"
fi

# Paths overlap if they are the same, or if either is under the directory of the other
overlaps() {
    local a="$1" b="$2"
    [ "$a" = "$b" ] && return 0
    case "$b" in "$a"/*) return 0 ;; esac
    case "$a" in "$b"/*) return 0 ;; esac
    return 1
}

# $1 = description of the other work, standard input = its paths
match_against() {
    local who="$1" theirs mine
    while IFS= read -r theirs; do
        [ -n "$theirs" ] || continue
        while IFS= read -r mine; do
            if overlaps "$mine" "$theirs"; then
                printf '%s\t%s\t%s\n' "$mine" "$theirs" "$who" >> "$FOUND_FILE"
            fi
        done < "$TARGETS_FILE"
    done
}

FAILED=0

# --- 1. Other worktrees ---------------------------------------------------------
WT_COUNT=0
wt_path=""; wt_branch=""; wt_skip=0
flush_worktree() {
    if [ -n "$wt_path" ] && [ "$wt_skip" -eq 0 ] && [ "$wt_path" != "$TOP_REAL" ]; then
        local files
        if files=$(changed_paths "$wt_path"); then
            WT_COUNT=$((WT_COUNT + 1))
            printf '%s\n' "$files" | match_against "worktree $wt_path (branch ${wt_branch:-detached})"
        else
            echo "work-overlap: cannot read worktree: $wt_path" >&2
            FAILED=1
        fi
    fi
    wt_path=""; wt_branch=""; wt_skip=0
}
WT_LIST=$(git worktree list --porcelain 2>/dev/null) || fail "cannot read git worktree list"
while IFS= read -r line; do
    case "$line" in
        "worktree "*) flush_worktree; wt_path="${line#worktree }"
            # Use the real path so that paths can be compared (/tmp and /private/tmp, for example)
            [ -d "$wt_path" ] && wt_path=$(cd "$wt_path" && pwd -P) ;;
        "branch "*) wt_branch="${line#branch refs/heads/}" ;;
        bare|prunable*) wt_skip=1 ;;
        "") flush_worktree ;;
    esac
done <<EOF
$WT_LIST
EOF
flush_worktree

# --- 2. Open PRs -----------------------------------------------------------------
PR_COUNT=0
if [ "$CHECK_PR" -eq 1 ]; then
    if ! command -v gh >/dev/null 2>&1; then
        echo "work-overlap: gh not found, so open PRs cannot be checked (use --no-pr to skip the check)" >&2
        FAILED=1
    else
        CURRENT=$(git rev-parse --abbrev-ref HEAD 2>/dev/null)
        if PR_LINES=$(gh pr list --state open --limit "$PR_LIMIT" --json number,headRefName,files \
            --jq '.[] | "PR\t\(.number)\t\(.headRefName)", (.number as $n | .headRefName as $h | .files[]? | "F\t\($n)\t\($h)\t\(.path)")' 2>/dev/null); then
            PR_COUNT=$(printf '%s\n' "$PR_LINES" | grep -c '^PR	')
            if [ "$PR_COUNT" -ge "$PR_LIMIT" ]; then
                echo "work-overlap: the number of open PRs reached $PR_LIMIT (the list may be truncated)" >&2
                FAILED=1
            fi
            printf '%s\n' "$PR_LINES" | while IFS="$(printf '\t')" read -r kind num head file; do
                [ "$kind" = "F" ] || continue
                [ "$head" = "$CURRENT" ] && continue
                printf '%s\n' "$file" | match_against "PR #$num (branch $head)"
            done
        else
            echo "work-overlap: cannot read gh pr list (check gh auth status, or use --no-pr to skip the check)" >&2
            FAILED=1
        fi
    fi
fi

# --- Result ----------------------------------------------------------------------
FOUND=$(grep -c . "$FOUND_FILE")
if [ "$FOUND" -gt 0 ]; then
    echo "Overlaps found. Before you start, agree on how to split the work with the people doing the other work:"
    sort -u "$FOUND_FILE" | while IFS="$(printf '\t')" read -r mine theirs who; do
        if [ "$mine" = "$theirs" ]; then
            echo "  - $mine  ← $who"
        else
            echo "  - $mine (theirs: $theirs)  ← $who"
        fi
    done
fi
PR_NOTE="open PRs: ${PR_COUNT}"
[ "$CHECK_PR" -eq 1 ] || PR_NOTE="open PRs: not checked"
echo "work-overlap: targets: ${TARGET_COUNT}, other worktrees: ${WT_COUNT}, ${PR_NOTE}, overlaps: ${FOUND} (base $BASE)"

[ "$FAILED" -eq 1 ] && exit 1
[ "$FOUND" -gt 0 ] && exit 2
exit 0
