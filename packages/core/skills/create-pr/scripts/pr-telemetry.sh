#!/bin/bash
# pr-telemetry.sh — records process telemetry for each PR and posts it as a PR comment.
#
# Usage:
#   pr-telemetry.sh [--root <dir>] [--repo <owner/name>] <command> [args]
#
#   mark <step> start|end    Record the start or end of a step. step is spec / plan / test / implement / qa / review
#   post [--exempt <kind>] [--review-rounds <n>] [--dry-run]
#                            Build the payload, post it to the PR of the current branch, and read it back to confirm
#                            --dry-run prints the body without posting
#   verify                   Check that the PR has a payload matching the head SHA (exit 1 if not)
#
# Exemption kinds (why there was no review; --exempt):
#   typo_format_only   Only typo or formatting changes
#   link_fix_only      Only link fixes
#   regenerate_only    Only regenerated output
#   user_waived        The user said that no review is needed
#   emergency          A PR made in emergency mode (used even if it was reviewed; the number of rounds is recorded as is)
#
# Emergency mode: choosing-work-mode/scripts/work-mode.sh from the same skill set tells whether the current branch is in
# emergency mode. On such a branch --exempt emergency is required, and elsewhere it is refused.
# With --exempt emergency, the PR body also needs an "Emergency mode" heading ("緊急モード" in Japanese).
#
# Fields: size, time, review rounds and exemption, feedback triage counts. Schema 2 added totals from the pre-PR review
# ledger (reviewing-changes/scripts/review-ledger.sh): findings by disposition, independence, and findings that could not be
# verified by running, by role. A field that could not be measured is null (distinct from 0).
#
# Records live outside the worktree (stdd-telemetry/<branch>.tsv under the git common directory), so they are never part
# of a commit or a diff. Each line is <epoch>\t<kind>\t<arg> (dev-feedback.sh of recording-dev-feedback writes
# feedback-filed / feedback-recur / feedback-triage to the same place).
#
# Settings: if telemetry.enabled in .stdd.config.yml is false, does nothing and exits 0. The text of the comment follows
# project.language (ja / en, default ja).
# Requires: bash 3.2 or later, git, gh (uses gh --jq).

set -u

ROOT=""
REPO=""
CMD=""
ARGS=()
while [ $# -gt 0 ]; do
    case "$1" in
        --root) ROOT="${2:-}"; shift 2 ;;
        --repo) REPO="${2:-}"; shift 2 ;;
        --help|-h) sed -n '2,34p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *)
            if [ -z "$CMD" ]; then CMD="$1"; else ARGS+=("$1"); fi
            shift ;;
    esac
done

die()  { echo "pr-telemetry: $*" >&2; exit 1; }
warn() { echo "pr-telemetry: $*" >&2; }

[ -n "$CMD" ] || die "specify a command (--help lists them)"
case "$REPO" in --*) die "pass owner/name to --repo: $REPO" ;; esac
[ -n "$REPO" ] && export GH_REPO="$REPO"

if [ -z "$ROOT" ]; then
    ROOT=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
fi
CONFIG="$ROOT/.stdd.config.yml"

# Value of a leaf key in a top-level block (parser without external dependencies)
cfg() {
    local v
    [ -f "$CONFIG" ] || { printf '%s' "$3"; return; }
    v=$(awk -v blk="$1:" -v k="$2:" '
        /^[^[:space:]#]/ { inblk = ($1 == blk); next }
        inblk && $1 == k { sub(/^[[:space:]]*[^:]*:[[:space:]]*/, ""); print; exit }
    ' "$CONFIG")
    v=$(printf '%s' "$v" | sed 's/[[:space:]]#.*$//; s/[[:space:]]*$//; s/^"//; s/"$//')
    printf '%s' "${v:-$3}"
}

ENABLED=$(cfg telemetry enabled true)
FEEDBACK_ENABLED=$(cfg feedback enabled true)
if [ "$ENABLED" = "false" ]; then
    echo "pr-telemetry: telemetry.enabled is false, so nothing is done"
    exit 0
fi

STEPS="spec plan test implement qa review"
EXEMPT_KINDS="typo_format_only link_fix_only regenerate_only user_waived emergency"
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
WORK_MODE="$SCRIPT_DIR/../../choosing-work-mode/scripts/work-mode.sh"
REVIEW_LEDGER="$SCRIPT_DIR/../../reviewing-changes/scripts/review-ledger.sh"
MARKER="<!-- stdd-telemetry -->"
SCHEMA="stdd-telemetry/2"

now_epoch() { printf '%s' "${STDD_NOW:-$(date +%s)}"; }

events_file() {
    local common branch
    common=$(cd "$ROOT" 2>/dev/null && cd "$(git rev-parse --git-common-dir 2>/dev/null)" 2>/dev/null && pwd) || return 1
    branch=$(git -C "$ROOT" branch --show-current 2>/dev/null)
    [ -n "$branch" ] || return 1
    mkdir -p "$common/stdd-telemetry" || return 1
    printf '%s/stdd-telemetry/%s.tsv' "$common" "$(printf '%s' "$branch" | sed 's|/|__|g')"
}

require_gh() {
    command -v gh >/dev/null 2>&1 || die "the gh command is not available (https://cli.github.com/)"
}

# ---------------------------------------------------------------------------
cmd_mark() {
    local step="${1:-}" edge="${2:-}" f
    case " $STEPS " in *" $step "*) ;; *) die "mark: step is one of $STEPS: '$step'" ;; esac
    case "$edge" in start|end) ;; *) die "mark: specify start or end" ;; esac
    # Failing to record does not stop the work
    f=$(events_file) || { warn "cannot determine where to record, so nothing is recorded (outside a git worktree, or detached HEAD)"; exit 0; }
    printf '%s\t%s\t%s\n' "$(now_epoch)" "$edge" "$step" >> "$f"
}

json_str() { printf '"%s"' "$(printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g')"; }

# From the records, print minutes by step (sum of completed start/end pairs) and the number of reviews (completed review pairs)
#   Output: steps_json<TAB>review_rounds<TAB>first_epoch<TAB>feedback_json
summarize_events() {
    local f="$1"
    awk -F'\t' -v steps="$STEPS" '
        BEGIN { n = split(steps, order, " ") }
        NR == 1 || $1 < first { first = $1 }
        $2 == "start" { open[$3] = $1; next }
        $2 == "end" && ($3 in open) {
            total[$3] += $1 - open[$3]; done[$3] = 1
            if ($3 == "review") rounds++
            delete open[$3]; next
        }
        $2 == "feedback-filed" { filed++ }
        $2 == "feedback-recur" { recurred++ }
        $2 == "feedback-triage" { triaged = 1; skipped = $3 }
        END {
            s = ""
            for (i = 1; i <= n; i++) {
                k = order[i]
                if (k in done) s = s (s == "" ? "" : ",") "\"" k "\":" int((total[k] + 30) / 60)
            }
            steps_json = (s == "") ? "null" : "{" s "}"
            fb = triaged ? sprintf("{\"filed\":%d,\"recurred\":%d,\"skipped_by_cap\":%d}", filed, recurred, skipped) : "null"
            printf "%s\t%d\t%s\t%s\n", steps_json, rounds, (first == "" ? 0 : first), fb
        }
    ' "$f"
}

build_payload() {
    local exempt="$1" rounds_override="$2"
    local pr head base add del files commits local_head
    local info
    info=$(gh pr view --json number,headRefOid,baseRefName,additions,deletions,changedFiles,commits \
        --jq '[(.number|tostring), .headRefOid, .baseRefName, (.additions|tostring), (.deletions|tostring), (.changedFiles|tostring), (.commits|length|tostring)] | @tsv' 2>/dev/null) \
        || die "cannot get the PR of the current branch (create the PR first)"
    IFS="$(printf '\t')" read -r pr head base add del files commits <<EOF
$info
EOF
    local_head=$(git -C "$ROOT" rev-parse HEAD 2>/dev/null)
    [ "$local_head" = "$head" ] || die "the local HEAD (${local_head:0:12}) does not match the PR head (${head:0:12}). Push first, then run again"

    local steps="null" rounds=0 first=0 fb="null" f
    if f=$(events_file) && [ -f "$f" ]; then
        IFS="$(printf '\t')" read -r steps rounds first fb <<EOF
$(summarize_events "$f")
EOF
    fi
    # Totals from the pre-PR review ledger (reviewing-changes). The number of rounds is the larger of the step records and the ledger
    local ledger="null" lr
    if [ -f "$REVIEW_LEDGER" ]; then
        ledger=$(bash "$REVIEW_LEDGER" --root "$ROOT" summary --json 2>/dev/null) || ledger="null"
        [ -n "$ledger" ] || ledger="null"
        lr=$(printf '%s' "$ledger" | sed -n 's/^{"rounds":\([0-9]*\).*/\1/p')
        [ -n "$lr" ] && [ "$lr" -gt "$rounds" ] && rounds="$lr"
    fi
    [ -n "$rounds_override" ] && rounds="$rounds_override"

    local emergency=no
    if [ -f "$WORK_MODE" ] && bash "$WORK_MODE" --root "$ROOT" active >/dev/null 2>&1; then emergency=yes; fi
    if [ "$emergency" = yes ] && [ "$exempt" != "emergency" ]; then
        die "this branch is in emergency mode. Post with --exempt emergency (the number of review rounds is recorded as is)"
    fi
    if [ "$exempt" = "emergency" ]; then
        [ "$emergency" = yes ] || die "--exempt emergency is used only on a branch declared to be in emergency mode (choosing-work-mode)"
        gh pr view --json body --jq '.body // ""' 2>/dev/null | grep -qiE '^#{1,6}[[:space:]]*(緊急モード|emergency mode)[[:space:]]*$' \
            || die "the PR body has no \"## Emergency mode\" section (\"## 緊急モード\" in Japanese). Write the reason for the declaration, the skipped steps, the checks left failing, and what needs follow-up, then post"
    elif [ -n "$exempt" ]; then
        case " $EXEMPT_KINDS " in *" $exempt "*) ;; *) die "--exempt is one of $EXEMPT_KINDS: '$exempt'" ;; esac
        [ "$rounds" -eq 0 ] || die "--exempt is only for PRs without a review (recorded review rounds: ${rounds})"
    elif [ "$rounds" -eq 0 ]; then
        echo "pr-telemetry NG: there is neither a review record nor an exemption" >&2
        echo "  If it was reviewed, pass --review-rounds <n>; if not, pass --exempt <kind> ($EXEMPT_KINDS)" >&2
        exit 1
    fi

    # Start of the lead time: the earlier of the first record and the first commit of the branch
    local start="$first" c mb
    mb=$(git -C "$ROOT" merge-base HEAD "origin/$base" 2>/dev/null || true)
    if [ -n "$mb" ]; then
        c=$(git -C "$ROOT" log --reverse --format=%ct "$mb..HEAD" 2>/dev/null | head -1)
        if [ -n "$c" ] && { [ "$start" -eq 0 ] || [ "$c" -lt "$start" ]; }; then start="$c"; fi
    fi
    local lead="null"
    [ "$start" -gt 0 ] && lead=$(( ($(now_epoch) - start + 30) / 60 ))

    local exempt_json="null"
    [ -n "$exempt" ] && exempt_json=$(json_str "$exempt")

    # Without a ledger, findings / independent / unconfirmed are null (distinct from 0)
    local findings="null" independent="null" unconfirmed="null"
    if [ "$ledger" != "null" ]; then
        findings=$(printf '%s' "$ledger" | sed -n 's/.*"findings":\({[^}]*}\).*/\1/p')
        independent=$(printf '%s' "$ledger" | sed -n 's/.*"independent":\([^,]*\),.*/\1/p')
        unconfirmed=$(printf '%s' "$ledger" | sed -n 's/.*"unconfirmed":\({[^}]*}\).*/\1/p')
    fi

    printf '{"schema":"%s","pr":%s,"head_sha":"%s","base":%s,"size":{"files":%s,"additions":%s,"deletions":%s,"commits":%s},"duration_min":{"lead_time":%s,"steps":%s},"review":{"rounds":%s,"exempt":%s,"findings":%s,"independent":%s,"unconfirmed":%s},"feedback":%s}\n' \
        "$SCHEMA" "$pr" "$head" "$(json_str "$base")" "$files" "$add" "$del" "$commits" "$lead" "$steps" "$rounds" "$exempt_json" \
        "${findings:-null}" "${independent:-null}" "${unconfirmed:-null}" "$fb"
}

comment_body() {
    echo "$MARKER"
    if [ "$(cfg project language ja | tr -d "'")" = en ]; then
        echo "**Process telemetry** (a record posted by create-pr for aggregation. Please do not edit it)"
    else
        echo "**工程テレメトリ**（create-pr が投稿する集計用の記録です。編集しないでください）"
    fi
    echo
    echo '```json'
    printf '%s\n' "$1"
    echo '```'
}

# Number of payloads matching the head SHA, and how many of them have feedback (emergency mode PRs skip the triage, so they are counted too)
#   Output: matched<TAB>with_feedback
count_payloads() {
    gh pr view --json headRefOid,comments --jq '
        .headRefOid as $h
        | [ .comments[]
            | select(.authorAssociation | IN("OWNER","MEMBER","COLLABORATOR"))
            | .body
            | select(contains("<!-- stdd-telemetry -->"))
            | (capture("```json\\s*(?<j>\\{[\\s\\S]*\\})\\s*```").j | fromjson?)
            | select((.schema // "") | startswith("stdd-telemetry/"))
            | select(.head_sha == $h) ]
        | [ length, (map(select(.feedback != null or .review.exempt == "emergency")) | length) ] | map(tostring) | @tsv'
}

cmd_verify() {
    require_gh
    local r matched withfb
    r=$(count_payloads) || die "verify: cannot get the PR"
    IFS="$(printf '\t')" read -r matched withfb <<EOF
$r
EOF
    if [ "${matched:-0}" -eq 0 ]; then
        echo "pr-telemetry verify NG: no telemetry for the PR head can be read from the PR" >&2
        echo "  Posting may have failed, or commits were added after posting. Run post again" >&2
        exit 1
    fi
    if [ "$FEEDBACK_ENABLED" != "false" ] && [ "${withfb:-0}" -eq 0 ]; then
        warn "warning: there is no feedback triage record (triage of recording-dev-feedback was not run)"
    fi
    echo "pr-telemetry verify OK"
}

cmd_post() {
    require_gh
    local exempt="" rounds="" dry=no
    while [ $# -gt 0 ]; do
        case "$1" in
            --exempt) exempt="${2:-}"; shift 2 ;;
            --review-rounds)
                rounds="${2:-}"
                case "$rounds" in ''|*[!0-9]*) die "pass a number to --review-rounds" ;; esac
                shift 2 ;;
            --dry-run) dry=yes; shift ;;
            *) die "post: unknown argument: $1" ;;
        esac
    done
    local payload tmp
    payload=$(build_payload "$exempt" "$rounds") || exit 1
    if [ "$dry" = yes ]; then comment_body "$payload"; exit 0; fi
    tmp=$(mktemp "${TMPDIR:-/tmp}/pr-telemetry.XXXXXX")
    comment_body "$payload" > "$tmp"
    gh pr comment --body-file "$tmp" >/dev/null || { rm -f "$tmp"; die "cannot post the comment to the PR"; }
    rm -f "$tmp"
    echo "pr-telemetry post: posted"
    cmd_verify
}

case "$CMD" in
    mark) cmd_mark ${ARGS[@]+"${ARGS[@]}"} ;;
    post) cmd_post ${ARGS[@]+"${ARGS[@]}"} ;;
    verify) cmd_verify ;;
    *) die "unknown command: $CMD (--help lists them)" ;;
esac
