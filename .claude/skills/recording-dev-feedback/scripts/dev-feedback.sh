#!/bin/bash
# dev-feedback.sh — handles the GitHub issues for development feedback (process problems).
#
# ../references/feedback-rules.md is the source of truth for the rules. This script runs the parts a machine can check
# (labels, the limit, the recurrence comment format, promotion, deferral conditions). It does not judge what to file.
#
# Usage:
#   dev-feedback.sh [--root <dir>] [--repo <owner/name>] <command> [args]
#
#   setup                    Create or update the labels (idempotent)
#   check                    Check the prerequisites (gh, authentication, labels). Exit 1 if anything is missing
#   file --title <t> --priority high|medium --category <k>[,<k>...] --body-file <f> [--target <path>]
#                            File an issue. Puts a table with the source and date at the top. Exit 2 if the limit is reached
#   recur <number> --note <one line>
#                            Add a recurrence comment. Reopens if needed, and raises to priority:high at the threshold
#   triage --skipped <n>     Record that triage is done and how many were not filed because of the limit (read by telemetry)
#   audit                    List label problems, promotion candidates, and deferral candidates of open issues (read-only)
#   close-stale <number>...  Re-check the deferral conditions and close those that meet them as not planned
#   promote <number>...      Replace priority:medium with priority:high
#
# Text left on GitHub follows project.language (ja / en, default ja). When reading, both languages are recognized.
# Settings: feedback in .stdd.config.yml (defaults if absent). If feedback.enabled is false, does nothing and exits 0.
# Requires: bash 3.2 or later, git, gh (uses gh --jq; standalone jq is not needed).
#
# Process telemetry: file / recur / triage append records outside the worktree (stdd-telemetry/<branch>.tsv under
# the git common directory). pr-telemetry.sh of create-pr reads them.

set -u

ROOT=""
REPO=""
CMD=""
ARGS=()
while [ $# -gt 0 ]; do
    case "$1" in
        --root) ROOT="${2:-}"; shift 2 ;;
        --repo) REPO="${2:-}"; shift 2 ;;
        --help|-h) sed -n '2,26p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *)
            if [ -z "$CMD" ]; then CMD="$1"; else ARGS+=("$1"); fi
            shift ;;
    esac
done

die()  { echo "dev-feedback: $*" >&2; exit 1; }
warn() { echo "dev-feedback: $*" >&2; }

[ -n "$CMD" ] || die "specify a command (--help lists them)"
case "$REPO" in --*) die "pass owner/name to --repo: $REPO" ;; esac
# gh uses GH_REPO to resolve the repository in every subcommand (including {owner}/{repo} in gh api)
[ -n "$REPO" ] && export GH_REPO="$REPO"

if [ -z "$ROOT" ]; then
    ROOT=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
fi
CONFIG="$ROOT/.stdd.config.yml"

# ---------------------------------------------------------------------------
# feedback block of .stdd.config.yml (parser without external dependencies)
# ---------------------------------------------------------------------------
config_block() {
    [ -f "$CONFIG" ] || return 0
    awk -v blk="$1:" '
        /^[^[:space:]#]/ { inblk = ($1 == blk) ; next }
        inblk { print }
    ' "$CONFIG"
}
FB_BLOCK="$(config_block feedback)"

# Value of a leaf key in the block. Removes quotes, and removes the trailing comment of an unquoted value.
cfg() {
    local v
    v=$(printf '%s\n' "$FB_BLOCK" | awk -v k="$1:" '
        $1 == k { sub(/^[[:space:]]*[^:]*:[[:space:]]*/, ""); print; exit }
    ')
    case "$v" in
        \"*) v="${v#\"}"; v="${v%%\"*}" ;;
        \'*) v="${v#\'}"; v="${v%%\'*}" ;;
        *)   v=$(printf '%s' "$v" | sed 's/[[:space:]]#.*$//; s/[[:space:]]*$//') ;;
    esac
    printf '%s' "${v:-$2}"
}

ENABLED=$(cfg enabled true)
L_BASE=$(cfg base dev-feedback)
L_HIGH=$(cfg priority_high "priority:high")
L_MED=$(cfg priority_medium "priority:medium")
L_CAT=$(cfg category_prefix "category:")
MAX_PER_PR=$(cfg max_issues_per_pr 5)
STALE_DAYS=$(cfg stale_days 14)
RECUR_HIGH=$(cfg recurrence_to_high 2)

CATEGORY_KEYS="spec-format skill agent automation flow coding-rules other"
TRUSTED='"OWNER","MEMBER","COLLABORATOR"'
# Language of the text left on GitHub (project.language). When reading, both Japanese and English are accepted so that nothing is missed after the language is switched
DOC_LANG=$(FB_BLOCK=$(config_block project) cfg language ja)
RECUR_JA="再発 —"; RECUR_EN="Recurrence —"
STALE_JA="見送り —"; STALE_EN="Deferred —"
HEADINGS_JA="## 現象|## なぜ問題か|## 提案"
HEADINGS_EN="## What happened|## Why it matters|## Proposal"
if [ "$DOC_LANG" = en ]; then
    RECUR_PREFIX="$RECUR_EN"; STALE_PREFIX="$STALE_EN"
else
    RECUR_PREFIX="$RECUR_JA"; STALE_PREFIX="$STALE_JA"
fi
# Choose the Japanese or the English text according to project.language
t() { if [ "$DOC_LANG" = en ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }
SEP=$(printf '\037')
# Separator within a line. Tab is not used, because it is treated as whitespace and empty fields would collapse
FS1=$(printf '\036')

if [ ! -f "$CONFIG" ]; then
    warn ".stdd.config.yml not found, so defaults are used ($ROOT)"
fi
if [ "$ENABLED" = "false" ]; then
    echo "dev-feedback: feedback.enabled is false, so nothing is done"
    exit 0
fi

now_epoch() { printf '%s' "${STDD_NOW:-$(date +%s)}"; }
today() { date -u +%F; }
current_branch() { git -C "$ROOT" branch --show-current 2>/dev/null; }

require_gh() {
    command -v gh >/dev/null 2>&1 || die "the gh command is not available (https://cli.github.com/)"
}

# ---------------------------------------------------------------------------
# Process telemetry records (same location and format as pr-telemetry.sh)
#   <epoch>\t<kind>\t<arg>
# ---------------------------------------------------------------------------
events_file() {
    local common branch
    common=$(cd "$ROOT" 2>/dev/null && cd "$(git rev-parse --git-common-dir 2>/dev/null)" 2>/dev/null && pwd) || return 1
    branch=$(current_branch)
    [ -n "$branch" ] || return 1
    mkdir -p "$common/stdd-telemetry" || return 1
    printf '%s/stdd-telemetry/%s.tsv' "$common" "$(printf '%s' "$branch" | sed 's|/|__|g')"
}
record_event() {
    local f
    f=$(events_file) || { warn "cannot determine where to record telemetry, so nothing is recorded (outside a git worktree, or detached HEAD)"; return 0; }
    printf '%s\t%s\t%s\n' "$(now_epoch)" "$1" "${2:-}" >> "$f"
}

# ---------------------------------------------------------------------------
# Labels
# ---------------------------------------------------------------------------
category_desc() {
    case "$1" in
        spec-format)  t "反映先: Spec のテンプレート・ドキュメント規約" "Target: Spec templates and document conventions" ;;
        skill)        t "反映先: skill の手順・コード例" "Target: skill procedures and code examples" ;;
        agent)        t "反映先: agent の定義" "Target: agent definitions" ;;
        automation)   t "反映先: フック・検査スクリプト・CI" "Target: hooks, check scripts, CI" ;;
        flow)         t "反映先: 開発フロー" "Target: development flow" ;;
        coding-rules) t "反映先: コーディング規約・共通の技術設計" "Target: coding rules and common technical design" ;;
        other)        t "起票時に反映先が決まらないもの" "Target not known when filed" ;;
    esac
}

# name<TAB>color<TAB>description (GitHub limits descriptions to 100 characters)
label_defs() {
    printf '%s\t%s\t%s\n' "$L_BASE" "5319e7" "$(t "開発フィードバック（プロセス上の課題）。open は未反映を表す" "Development feedback (process problem). Open means not yet addressed")"
    printf '%s\t%s\t%s\n' "$L_HIGH" "b60205" "$(t "次の作業単位に入る前に。後から直すコストが跳ね上がるもの" "Before the next unit of work. Fixing it later costs far more")"
    printf '%s\t%s\t%s\n' "$L_MED"  "fbca04" "$(t "機能が増える前に。損失が機能の数に比例して増えるもの" "Before more features are added. The loss grows with the number of features")"
    local k
    for k in $CATEGORY_KEYS; do
        printf '%s\t%s\t%s\n' "$L_CAT$k" "c5def5" "$(category_desc "$k")"
    done
}

existing_labels() {
    gh label list --limit 1000 --json name --jq '.[].name'
}

cmd_setup() {
    require_gh
    local existing name color desc created=0 updated=0
    existing=$(existing_labels) || die "cannot list labels (check gh auth status and the repository)"
    if [ "$(printf '%s\n' "$existing" | grep -c .)" -ge 1000 ]; then
        die "there are 1000 or more labels, so the list may be truncated"
    fi
    # stdin is the heredoc, so gh in the loop gets </dev/null
    while IFS="$(printf '\t')" read -r name color desc; do
        [ -n "$name" ] || continue
        if printf '%s\n' "$existing" | grep -qxF "$name"; then
            gh label edit "$name" --color "$color" --description "$desc" >/dev/null </dev/null \
                || die "cannot update the label: $name"
            updated=$((updated + 1)); echo "  updated  $name"
        else
            gh label create "$name" --color "$color" --description "$desc" >/dev/null </dev/null \
                || die "cannot create the label: $name"
            created=$((created + 1)); echo "  created  $name"
        fi
    done <<EOF
$(label_defs)
EOF
    echo "dev-feedback setup OK: created ${created} / updated ${updated}"
}

cmd_check() {
    require_gh
    gh auth status >/dev/null 2>&1 || die "gh is not authenticated (gh auth login)"
    local existing missing="" name
    existing=$(existing_labels) || die "cannot list labels (check access to the repository)"
    while IFS="$(printf '\t')" read -r name _; do
        [ -n "$name" ] || continue
        printf '%s\n' "$existing" | grep -qxF "$name" || missing="$missing $name"
    done <<EOF
$(label_defs)
EOF
    if [ -n "$missing" ]; then
        echo "dev-feedback check NG: missing labels:$missing" >&2
        echo "  To fix: run bash $0 setup" >&2
        exit 1
    fi
    echo "dev-feedback check OK (labels: $L_BASE / $L_HIGH / $L_MED / ${L_CAT}*, limit ${MAX_PER_PR} per PR)"
}

# ---------------------------------------------------------------------------
# Filing
# ---------------------------------------------------------------------------

# Numbers of the issues filed from this branch (union of the source in the issue bodies on GitHub and the local records)
filed_numbers() {
    local branch="$1" f
    {
        gh issue list --label "$L_BASE" --state all --limit 200 --search "\"$branch\" in:body" \
            --json number,body \
            --jq '.[] | [(.number|tostring), ((.body // "") | split("\n") | map(select(startswith("| 発生源") or startswith("| Source |"))) | (.[0] // ""))] | @tsv' \
            2>/dev/null | while IFS="$(printf '\t')" read -r num src; do
                case "$src" in *"\`$branch\`"*) echo "$num" ;; esac
            done
        f=$(events_file 2>/dev/null) && [ -f "$f" ] && awk -F'\t' '$2 == "feedback-filed" { print $3 }' "$f"
    } | grep -E '^[0-9]+$' | sort -u
}

# List the headings missing from the body: $1 = body file, $2 = headings separated by |
missing_headings() {
    local h out="" IFS='|'
    for h in $2; do grep -qxF -- "$h" "$1" || out="$out${out:+, }$h"; done
    printf '%s' "$out"
}

cmd_file() {
    require_gh
    local title="" priority="" categories="" body_file="" target="$(t "未定" "TBD")"
    while [ $# -gt 0 ]; do
        case "$1" in
            --title) title="${2:-}"; shift 2 ;;
            --priority) priority="${2:-}"; shift 2 ;;
            --category) categories="${2:-}"; shift 2 ;;
            --body-file) body_file="${2:-}"; shift 2 ;;
            --target) target="${2:-}"; shift 2 ;;
            *) die "file: unknown argument: $1" ;;
        esac
    done
    [ -n "$title" ] || die "file: --title is required"
    local plabel
    case "$priority" in
        high) plabel="$L_HIGH" ;;
        medium) plabel="$L_MED" ;;
        low) die "file: items of low priority are not filed (feedback-rules.md §3). Fix it on the spot, or do nothing" ;;
        *) die "file: --priority is high or medium" ;;
    esac
    [ -n "$categories" ] || die "file: give at least one --category ($CATEGORY_KEYS)"
    local label_args=(--label "$L_BASE" --label "$plabel") k
    for k in $(printf '%s' "$categories" | tr ',' ' '); do
        case " $CATEGORY_KEYS " in
            *" $k "*) label_args+=(--label "$L_CAT$k") ;;
            *) die "file: category '$k' is not defined ($CATEGORY_KEYS)" ;;
        esac
    done
    [ -f "$body_file" ] || die "file: --body-file not found: $body_file"
    if [ -n "$(missing_headings "$body_file" "$HEADINGS_JA")" ] && [ -n "$(missing_headings "$body_file" "$HEADINGS_EN")" ]; then
        die "file: the body lacks these headings: $(missing_headings "$body_file" "$(t "$HEADINGS_JA" "$HEADINGS_EN")") (follow templates/issue-body.md)"
    fi

    local branch count pr src
    branch=$(current_branch)
    [ -n "$branch" ] || die "file: cannot determine the branch (detached HEAD)"
    count=$(filed_numbers "$branch" | grep -c .)
    if [ "$count" -ge "$MAX_PER_PR" ]; then
        echo "dev-feedback file NG: this branch ($branch) has already filed ${count} issues (limit ${MAX_PER_PR})" >&2
        echo "  Do not file the rest; include them in the count for triage --skipped (feedback-rules.md §5)" >&2
        exit 2
    fi

    pr=$(gh pr view --json number --jq .number 2>/dev/null || true)
    src="$(t "ブランチ" "Branch") \`$branch\`"
    [ -n "$pr" ] && src="$src $(t "／" "/") PR #$pr"
    local tmp url num
    tmp=$(mktemp "${TMPDIR:-/tmp}/dev-feedback.XXXXXX")
    {
        t "| 項目 | 内容 |" "| Item | Details |"; echo
        echo "| --- | --- |"
        echo "| $(t "記録日" "Recorded") | $(today) |"
        echo "| $(t "発生源" "Source") | $src |"
        echo "| $(t "反映先候補" "Candidate target") | $target |"
        echo
        cat "$body_file"
    } > "$tmp"
    url=$(gh issue create --title "$title" "${label_args[@]}" --body-file "$tmp") || { rm -f "$tmp"; die "file: cannot create the issue"; }
    rm -f "$tmp"
    num="${url##*/}"
    record_event feedback-filed "$num"
    echo "dev-feedback file OK: #$num $title ($((count + 1))/${MAX_PER_PR})"
    echo "$url"
}

# ---------------------------------------------------------------------------
# Recurrence
# ---------------------------------------------------------------------------

# Issue summary: state<TAB>stateReason<TAB>labels (separated by SEP)<TAB>recurrences<TAB>epoch of the last deferral comment
issue_summary() {
    gh issue view "$1" --json state,stateReason,labels,comments --jq "
        [ .state, (.stateReason // \"\"),
          ([.labels[].name] | join(\"$SEP\")),
          ([.comments[] | select(.authorAssociation | IN($TRUSTED)) | select(.body | startswith(\"$RECUR_JA\") or startswith(\"$RECUR_EN\"))] | length | tostring),
          ([.comments[] | select(.authorAssociation | IN($TRUSTED)) | select(.body | startswith(\"$STALE_JA\") or startswith(\"$STALE_EN\")) | .createdAt | fromdateiso8601] | max // 0 | tostring)
        ] | join(\"\\u001e\")"
}

last_reopen_epoch() {
    gh api "repos/{owner}/{repo}/issues/$1/timeline" --paginate \
        --jq '.[] | select(.event == "reopened") | .created_at | fromdateiso8601' 2>/dev/null | sort -n | tail -1
}

has_label() { case "$SEP$1$SEP" in *"$SEP$2$SEP"*) return 0 ;; esac; return 1; }

# medium → high (add first, then remove, so that a failure midway does not leave the issue without a priority)
do_promote() {
    local n="$1"
    gh issue edit "$n" --add-label "$L_HIGH" >/dev/null || { warn "#$n: cannot add $L_HIGH"; return 1; }
    gh issue edit "$n" --remove-label "$L_MED" >/dev/null || { warn "#$n: cannot remove $L_MED (the issue now has two priorities)"; return 1; }
    echo "  promoted #$n: $L_MED → $L_HIGH"
}

cmd_recur() {
    require_gh
    local n="" note=""
    while [ $# -gt 0 ]; do
        case "$1" in
            --note) note="${2:-}"; shift 2 ;;
            *) [ -z "$n" ] && n="$1" || die "recur: unknown argument: $1"; shift ;;
        esac
    done
    case "$n" in ''|*[!0-9]*) die "recur: give an issue number" ;; esac
    [ -n "$note" ] || die "recur: write one line in --note"

    local s state reason labels recur stale_at
    s=$(issue_summary "$n") || die "recur: cannot get #$n"
    IFS="$FS1" read -r state reason labels recur stale_at <<EOF
$s
EOF
    has_label "$labels" "$L_BASE" || die "recur: #$n does not have the $L_BASE label"

    local branch pr src
    branch=$(current_branch)
    pr=$(gh pr view --json number --jq .number 2>/dev/null || true)
    src="${branch:-$(t "ブランチ不明" "unknown branch")}"
    [ -n "$pr" ] && src="$src $(t "／" "/") PR #$pr"
    src="$(t "（$src）" " ($src)")"
    printf '%s %s%s: %s\n' "$RECUR_PREFIX" "$(today)" "$src" "$note" | gh issue comment "$n" --body-file - >/dev/null \
        || die "recur: cannot comment on #$n"
    record_event feedback-recur "$n"
    echo "dev-feedback recur OK: added a recurrence comment to #$n"

    if [ "$state" = "CLOSED" ]; then
        local reopen=no why=""
        case "$reason" in
            COMPLETED) reopen=yes; why="it was closed as addressed, but the fix was not enough" ;;
            NOT_PLANNED)
                local last_reopen
                last_reopen=$(last_reopen_epoch "$n"); last_reopen=${last_reopen:-0}
                if [ "${stale_at:-0}" -gt "$last_reopen" ]; then
                    reopen=yes; why="it was closed by deferral"
                else
                    why="not reopened, because a person closed it as not planned"
                fi ;;
            *) why="not reopened, because it was closed as ${reason:-unknown reason}" ;;
        esac
        if [ "$reopen" = yes ]; then
            gh issue reopen "$n" >/dev/null || die "recur: cannot reopen #$n"
            echo "  reopened #$n ($why)"
        else
            echo "  #$n: $why"
        fi
    fi

    # Count again after posting (GitHub decides whether your own comment counts as one from a trusted author)
    s=$(issue_summary "$n") || { warn "cannot get #$n again, so the promotion check is skipped"; return 0; }
    IFS="$FS1" read -r state reason labels recur stale_at <<EOF
$s
EOF
    echo "  recurrence comments: ${recur} (threshold for raising to priority:high: ${RECUR_HIGH})"
    if [ "$recur" -ge "$RECUR_HIGH" ] && has_label "$labels" "$L_MED" && ! has_label "$labels" "$L_HIGH"; then
        do_promote "$n"
    fi
}

cmd_triage() {
    local skipped=""
    while [ $# -gt 0 ]; do
        case "$1" in
            --skipped) skipped="${2:-}"; shift 2 ;;
            *) die "triage: unknown argument: $1" ;;
        esac
    done
    case "$skipped" in ''|*[!0-9]*) die "triage: pass --skipped the number not filed because of the limit (0 if none)" ;; esac
    record_event feedback-triage "$skipped"
    local f filed recurred
    f=$(events_file) || exit 0
    filed=$(awk -F'\t' '$2 == "feedback-filed" { printf " #%s", $3 }' "$f")
    recurred=$(awk -F'\t' '$2 == "feedback-recur" { printf " #%s", $3 }' "$f")
    echo "dev-feedback triage OK"
    echo "Line for the notes section of the PR body:"
    t "開発フィードバック: 起票${filed:- なし} ／ 再発${recurred:- なし} ／ 上限で起票しなかったもの ${skipped} 件（反映は別 PR）" \
      "Development feedback: filed${filed:- none} / recurred${recurred:- none} / not filed because of the limit ${skipped} (to be addressed in separate PRs)"
    echo
}

# ---------------------------------------------------------------------------
# Audit, deferral, promotion
# ---------------------------------------------------------------------------

# Reason why the issue must not be deferred (references, assignees). If empty, it may be deferred.
stale_blocker() {
    local n="$1" assignees="$2" refs
    [ "$assignees" -gt 0 ] && { echo "has an assignee"; return; }
    refs=$(gh api "repos/{owner}/{repo}/issues/$n/timeline" --paginate \
        --jq '.[] | select(.event == "cross-referenced") | select(.source.issue.pull_request != null) | select(.source.issue.state == "open") | .source.issue.number' </dev/null 2>/dev/null) \
        || { echo "cannot get the references"; return; }
    [ -n "$refs" ] && { echo "referenced from an open PR (#$(printf '%s' "$refs" | head -1))"; return; }
    if git -C "$ROOT" grep -qE "(#${n}([^0-9]|\$)|/issues/${n}([^0-9]|\$))" -- . 2>/dev/null; then
        echo "referenced from a file in the repository"; return
    fi
}

# List of open issues: number<TAB>title<TAB>labels<TAB>assignees<TAB>updatedAt (epoch)<TAB>recurrences
open_issues() {
    gh issue list --label "$L_BASE" --state open --limit 1000 \
        --json number,title,labels,assignees,updatedAt,comments --jq "
        .[] | [ (.number|tostring), .title,
                ([.labels[].name] | join(\"$SEP\")),
                (.assignees | length | tostring),
                (.updatedAt | fromdateiso8601 | tostring),
                ([.comments[] | select(.authorAssociation | IN($TRUSTED)) | select(.body | startswith(\"$RECUR_JA\") or startswith(\"$RECUR_EN\"))] | length | tostring)
              ] | join(\"\\u001e\")"
}

priority_of() {
    local labels="$1" c=0 p=""
    has_label "$labels" "$L_HIGH" && { c=$((c + 1)); p=high; }
    has_label "$labels" "$L_MED" && { c=$((c + 1)); p=medium; }
    [ "$c" -eq 1 ] && echo "$p" || echo "count:$c"
}
category_count() {
    local labels="$1" c=0 k
    for k in $CATEGORY_KEYS; do has_label "$labels" "$L_CAT$k" && c=$((c + 1)); done
    echo "$c"
}

cmd_audit() {
    require_gh
    local rows now n title labels assignees updated recur total=0 pr cats idle
    rows=$(open_issues) || die "audit: cannot get the issues"
    now=$(now_epoch)
    local out_label="" out_promote="" out_stale="" out_keep=""
    while IFS="$FS1" read -r n title labels assignees updated recur; do
        [ -n "$n" ] || continue
        total=$((total + 1))
        pr=$(priority_of "$labels")
        cats=$(category_count "$labels")
        case "$pr" in count:*) out_label="$out_label#$n	${pr#count:} priority labels	$title
" ;; esac
        [ "$cats" -eq 0 ] && out_label="$out_label#$n	no category label	$title
"
        [ "$pr" = medium ] || continue
        if [ "$recur" -ge "$RECUR_HIGH" ]; then
            out_promote="$out_promote#$n	${recur} recurrences	$title
"
            continue
        fi
        idle=$(( (now - updated) / 86400 ))
        [ "$idle" -ge "$STALE_DAYS" ] || continue
        local why
        why=$(stale_blocker "$n" "$assignees")
        if [ -n "$why" ]; then
            out_keep="$out_keep#$n	${idle} days	$why	$title
"
        else
            out_stale="$out_stale#$n	${idle} days	$title
"
        fi
    done <<EOF
$rows
EOF
    [ "$total" -ge 1000 ] && warn "there are 1000 open issues, so the list may be truncated"
    echo "# Development feedback audit (open: ${total})"
    echo
    echo "## Label problems (exactly one priority, at least one category)"
    printf '%s' "${out_label:-none
}"
    echo
    echo "## Promotion candidates ($L_MED with ${RECUR_HIGH} or more recurrence comments → promote)"
    printf '%s' "${out_promote:-none
}"
    echo
    echo "## Deferral candidates ($L_MED with no activity for ${STALE_DAYS} days or more → close-stale)"
    printf '%s' "${out_stale:-none
}"
    echo
    echo "## Inactive but not to be deferred"
    printf '%s' "${out_keep:-none
}"
}

cmd_close_stale() {
    require_gh
    [ $# -gt 0 ] || die "close-stale: give issue numbers"
    local n s now closed=0 skipped=0
    now=$(now_epoch)
    for n in "$@"; do
        case "$n" in *[!0-9]*) warn "#$n: skipped, not a number"; skipped=$((skipped + 1)); continue ;; esac
        s=$(gh issue view "$n" --json state,labels,assignees,updatedAt --jq "
            [ .state, ([.labels[].name] | join(\"$SEP\")), (.assignees | length | tostring), (.updatedAt | fromdateiso8601 | tostring) ] | join(\"\\u001e\")") \
            || { warn "#$n: not closed, cannot get it"; skipped=$((skipped + 1)); continue; }
        local state labels assignees updated idle why
        IFS="$FS1" read -r state labels assignees updated <<EOF
$s
EOF
        why=""
        [ "$state" = OPEN ] || why="not open"
        [ -z "$why" ] && { has_label "$labels" "$L_BASE" || why="no $L_BASE label"; }
        [ -z "$why" ] && { [ "$(priority_of "$labels")" = medium ] || why="the priority is not only $L_MED"; }
        idle=$(( (now - updated) / 86400 ))
        [ -z "$why" ] && { [ "$idle" -ge "$STALE_DAYS" ] || why="idle for ${idle} days (threshold ${STALE_DAYS} days)"; }
        [ -z "$why" ] && why=$(stale_blocker "$n" "$assignees")
        if [ -n "$why" ]; then
            echo "  skip   #$n: $why"; skipped=$((skipped + 1)); continue
        fi
        {
            echo "$STALE_PREFIX $(today)"
            echo
            t "- 基準: $L_MED で ${STALE_DAYS} 日以上動きがなく、参照元・担当者もない（${idle} 日）" \
              "- Criteria: $L_MED, no activity for ${STALE_DAYS} days or more, no references and no assignee (${idle} days)"; echo
            t "- 再発したら: 新しい issue を立てず、この issue に「$RECUR_PREFIX」で始まるコメントを追加して reopen する" \
              "- If it recurs: do not open a new issue. Add a comment that starts with \"$RECUR_PREFIX\" to this issue and reopen it"; echo
        } | gh issue comment "$n" --body-file - >/dev/null || { warn "#$n: not closed, cannot comment"; skipped=$((skipped + 1)); continue; }
        gh issue close "$n" --reason "not planned" >/dev/null || { warn "#$n: cannot close"; skipped=$((skipped + 1)); continue; }
        echo "  closed #$n"
        closed=$((closed + 1))
    done
    echo "dev-feedback close-stale: closed ${closed} / not closed ${skipped}"
}

cmd_promote() {
    require_gh
    [ $# -gt 0 ] || die "promote: give issue numbers"
    local n labels
    for n in "$@"; do
        labels=$(gh issue view "$n" --json labels --jq "[.labels[].name] | join(\"$SEP\")") || { warn "#$n: cannot get it"; continue; }
        if has_label "$labels" "$L_HIGH"; then echo "  skip   #$n: already $L_HIGH"; continue; fi
        has_label "$labels" "$L_MED" || { echo "  skip   #$n: not $L_MED"; continue; }
        do_promote "$n"
    done
}

case "$CMD" in
    setup) cmd_setup ;;
    check) cmd_check ;;
    file) cmd_file ${ARGS[@]+"${ARGS[@]}"} ;;
    recur) cmd_recur ${ARGS[@]+"${ARGS[@]}"} ;;
    triage) cmd_triage ${ARGS[@]+"${ARGS[@]}"} ;;
    audit) cmd_audit ;;
    close-stale) cmd_close_stale ${ARGS[@]+"${ARGS[@]}"} ;;
    promote) cmd_promote ${ARGS[@]+"${ARGS[@]}"} ;;
    *) die "unknown command: $CMD (--help lists them)" ;;
esac
