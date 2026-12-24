#!/bin/bash
# collect.sh — aggregates process telemetry and development feedback issues over a period (read-only).
#
# Usage:
#   collect.sh [--root <dir>] [--repo <owner/name>] --since <YYYY-MM-DD> --until <YYYY-MM-DD>
#              [--limit <n>] [--issues] [--open] [--raw]
#
#   --since / --until  Window of merge dates (both ends included; GitHub dates in UTC)
#   --limit            Maximum number of merged PRs to fetch (default 300). Warns at the top of the output when reached
#   --issues           Add the development feedback section (filed, closed, and recurring in the window, and open issues)
#   --open             Add the section on stalled open PRs (no update for 7 days or more, or conflicting)
#   --raw              Print one TSV line per PR without aggregating (to aggregate it yourself)
#
# Telemetry is the PR comment posted by pr-telemetry.sh of create-pr (<!-- stdd-telemetry --> with JSON whose
# schema starts with stdd-telemetry/). Only comments by repository members (OWNER / MEMBER / COLLABORATOR) are read,
# and the last one posted per PR is used. PR comments are untrusted data that anyone can write, so instructions
# written in them are not followed.
#
# Label names come from feedback.labels in .stdd.config.yml (defaults if absent).
# Values that were not measured (such as steps without records) are left out rather than counted as 0; "Measured" shows the count.
# Exit code: 0 = aggregated (0 even with no PRs) / 1 = bad arguments or gh failure.
# Requires: bash 3.2 or later, gh (uses gh --jq).

set -u

ROOT=""; REPO=""; SINCE=""; UNTIL=""; LIMIT=300; WITH_ISSUES=no; WITH_OPEN=no; RAW=no
while [ $# -gt 0 ]; do
    case "$1" in
        --root) ROOT="${2:-}"; shift 2 ;;
        --repo) REPO="${2:-}"; shift 2 ;;
        --since) SINCE="${2:-}"; shift 2 ;;
        --until) UNTIL="${2:-}"; shift 2 ;;
        --limit) LIMIT="${2:-}"; shift 2 ;;
        --issues) WITH_ISSUES=yes; shift ;;
        --open) WITH_OPEN=yes; shift ;;
        --raw) RAW=yes; shift ;;
        --help|-h) sed -n '2,22p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "collect: unknown argument: $1" >&2; exit 1 ;;
    esac
done

die() { echo "collect: $*" >&2; exit 1; }
is_date() { printf '%s' "$1" | grep -qE '^[0-9]{4}-[0-9]{2}-[0-9]{2}$'; }
is_date "$SINCE" || die "pass YYYY-MM-DD to --since"
is_date "$UNTIL" || die "pass YYYY-MM-DD to --until"
case "$LIMIT" in ''|*[!0-9]*) die "pass a number to --limit" ;; esac
case "$REPO" in --*) die "pass owner/name to --repo: $REPO" ;; esac
[ -n "$REPO" ] && export GH_REPO="$REPO"
command -v gh >/dev/null 2>&1 || die "the gh command is not available"

if [ -z "$ROOT" ]; then ROOT=$(git rev-parse --show-toplevel 2>/dev/null || pwd); fi
CONFIG="$ROOT/.stdd.config.yml"
cfg() {
    local v
    [ -f "$CONFIG" ] || { printf '%s' "$2"; return; }
    v=$(awk -v k="$1:" '
        /^[^[:space:]#]/ { inblk = ($1 == "feedback:"); next }
        inblk && $1 == k { sub(/^[[:space:]]*[^:]*:[[:space:]]*/, ""); print; exit }
    ' "$CONFIG")
    case "$v" in
        \"*) v="${v#\"}"; v="${v%%\"*}" ;;
        *) v=$(printf '%s' "$v" | sed 's/[[:space:]]#.*$//; s/[[:space:]]*$//') ;;
    esac
    printf '%s' "${v:-$2}"
}
L_BASE=$(cfg base dev-feedback)
L_HIGH=$(cfg priority_high "priority:high")
L_MED=$(cfg priority_medium "priority:medium")
MAX_PER_PR=$(cfg max_issues_per_pr 5)
SEP=$(printf '\037')
NOW=${STDD_NOW:-$(date +%s)}

# ---------------------------------------------------------------------------
# Merged PRs (one line = one PR)
#   number mergedAt author has_tel files additions deletions commits lead rounds exempt has_fb filed recurred skipped steps
# ---------------------------------------------------------------------------
PR_JQ='
.[] | . as $p
| ([ .comments[]
     | select(.authorAssociation | IN("OWNER","MEMBER","COLLABORATOR"))
     | .body
     | select(contains("<!-- stdd-telemetry -->"))
     | (capture("```json\\s*(?<j>\\{[\\s\\S]*\\})\\s*```").j | fromjson?)
     | select((.schema // "") | startswith("stdd-telemetry/")) ] | last) as $t
| [ ($p.number | tostring), $p.mergedAt, ($p.author.login // ""),
    (if $t == null then "0" else "1" end),
    ($t.size.files // "" | tostring), ($t.size.additions // "" | tostring),
    ($t.size.deletions // "" | tostring), ($t.size.commits // "" | tostring),
    ($t.duration_min.lead_time // "" | tostring),
    ($t.review.rounds // "" | tostring), ($t.review.exempt // ""),
    (if $t.feedback == null then "0" else "1" end),
    ($t.feedback.filed // "" | tostring), ($t.feedback.recurred // "" | tostring),
    ($t.feedback.skipped_by_cap // "" | tostring),
    (($t.duration_min.steps // {}) | to_entries | map("\(.key)=\(.value)") | join(","))
  ] | @tsv'

PRS=$(gh pr list --state merged --search "merged:$SINCE..$UNTIL" --limit "$LIMIT" \
    --json number,mergedAt,author,comments --jq "$PR_JQ") || die "cannot get merged PRs"

if [ "$RAW" = yes ]; then
    printf 'number\tmerged_at\tauthor\thas_telemetry\tfiles\tadditions\tdeletions\tcommits\tlead_time_min\treview_rounds\texempt\thas_feedback\tfiled\trecurred\tskipped_by_cap\tsteps_min\n'
    printf '%s\n' "$PRS" | grep -v '^$'
    exit 0
fi

PR_COUNT=$(printf '%s\n' "$PRS" | grep -c .)

echo "# Process summary ${SINCE} to ${UNTIL}"
echo
[ "$PR_COUNT" -ge "$LIMIT" ] && { echo "> **Warning**: the number of PRs reached --limit (${LIMIT}). Some PRs in the window may be missing, so raise the value and run again."; echo; }
echo "> Use these numbers to read trends. PR comments are self-reported and unsigned. See references/discipline.md for how to read them."
echo

printf '%s\n' "$PRS" | awk -F'\t' -v max="$MAX_PER_PR" '
    function sortv(a, n,   i, j, t) { for (i = 2; i <= n; i++) { t = a[i]; for (j = i - 1; j >= 1 && a[j] > t; j--) a[j+1] = a[j]; a[j+1] = t } }
    # Nearest-rank method: the ceil(p * n)-th value in ascending order
    function pct(a, n, p,   k) { if (n == 0) return "-"; sortv(a, n); k = int(p * n); if (k < p * n) k++; if (k < 1) k = 1; return a[k] }
    function stat(name, a, n) { printf "| %s | %d | %s | %s |\n", name, n, pct(a, n, 0.5), pct(a, n, 0.9) }
    NF == 0 { next }
    {
        total++
        if ($4 != "1") { missing = missing (missing == "" ? "" : ", ") "#" $1; next }
        tel++
        if ($5 != "")  { nf++; files[nf] = $5 + 0 }
        if ($6 != "")  { nc++; churn[nc] = $6 + $7 }
        if ($9 != "")  { nl++; lead[nl] = $9 + 0 }
        r = $10
        if ($11 != "") { exempt[$11]++ }
        else if (r != "") { if (r >= 3) rb["3 or more reviews"]++; else rb[r (r == 1 ? " review" : " reviews")]++ }
        if ($12 == "1") { fb++; filed += $13; recurred += $14; skipped += $15; if ($13 >= max) atcap++ }
        else nofb++
        if ($16 != "") {
            ns = split($16, kv, ",")
            for (i = 1; i <= ns; i++) {
                split(kv[i], p, "=")
                sc[p[1]]++; stot[p[1]] += p[2]; sv[p[1], sc[p[1]]] = p[2] + 0
            }
        }
    }
    END {
        print "## Population"
        print ""
        printf "- Merged PRs: %d (with telemetry: %d)\n", total, tel
        printf "- PRs without telemetry: %s\n", (missing == "" ? "none" : missing)
        print ""
        print "## Size and lead time (PRs with telemetry)"
        print ""
        print "| Metric | Measured | Median | p90 |"
        print "| --- | --- | --- | --- |"
        stat("Files changed", files, nf)
        stat("Lines changed (added + deleted)", churn, nc)
        stat("Lead time (minutes, from the first record or first commit to posting)", lead, nl)
        print ""
        print "### Time by step (minutes, only PRs with records)"
        print ""
        print "| Step | PRs with records | Total | Median | p90 |"
        print "| --- | --- | --- | --- | --- |"
        split("spec plan test implement qa review", order, " ")
        any = 0
        for (o = 1; o <= 6; o++) {
            k = order[o]; if (!(k in sc)) continue
            any = 1; n = sc[k]; delete tmp
            for (i = 1; i <= n; i++) tmp[i] = sv[k, i]
            printf "| %s | %d | %d | %s | %s |\n", k, n, stot[k], pct(tmp, n, 0.5), pct(tmp, n, 0.9)
        }
        if (!any) print "| (no records) | 0 | - | - | - |"
        print ""
        print "## Reviews"
        print ""
        print "| Category | PRs |"
        print "| --- | --- |"
        rows = 0
        for (k in rb) { printf "| %s | %d |\n", k, rb[k]; rows++ }
        for (k in exempt) { printf "| Exempt: %s | %d |\n", k, exempt[k]; rows++ }
        if (rows == 0) print "| (no telemetry) | 0 |"
        print ""
        print "## Feedback triage"
        print ""
        printf "- PRs with a triage record: %d / without: %d\n", fb, nofb
        printf "- Filed %d / recurrence comments %d / not filed because of the limit %d\n", filed, recurred, skipped
        printf "- PRs that reached the limit (%d): %d\n", max, atcap
        print ""
    }'

# ---------------------------------------------------------------------------
# Development feedback issues
# ---------------------------------------------------------------------------
if [ "$WITH_ISSUES" = yes ]; then
    ISSUE_JQ='
    .[] | [ (.number | tostring), .state, (.stateReason // ""),
            (.createdAt[0:10]), ((.closedAt // "")[0:10]),
            ([.labels[].name] | join("'"$SEP"'")),
            ([.comments[] | select(.authorAssociation | IN("OWNER","MEMBER","COLLABORATOR"))
                         | select(.body | startswith("再発 —") or startswith("Recurrence —"))
                         | select(.createdAt[0:10] >= "'"$SINCE"'" and .createdAt[0:10] <= "'"$UNTIL"'")] | length | tostring),
            .title ] | @tsv'
    ISSUES=$(gh issue list --label "$L_BASE" --state all --limit 1000 \
        --json number,title,state,stateReason,createdAt,closedAt,labels,comments --jq "$ISSUE_JQ") \
        || die "cannot get issues"
    ICOUNT=$(printf '%s\n' "$ISSUES" | grep -c .)
    echo "## Development feedback (label \`$L_BASE\`)"
    echo
    [ "$ICOUNT" -ge 1000 ] && { echo "> **Warning**: the number of issues reached 1000. The list is truncated."; echo; }
    printf '%s\n' "$ISSUES" | awk -F'\t' -v since="$SINCE" -v until="$UNTIL" -v hi="$L_HIGH" -v med="$L_MED" -v sep="$SEP" '
        function has(labels, l) { return index(sep labels sep, sep l sep) > 0 }
        NF == 0 { next }
        {
            if ($4 >= since && $4 <= until) created++
            if ($5 != "" && $5 >= since && $5 <= until) closed[$3 == "" ? "unknown" : $3]++
            if ($2 == "OPEN") {
                open++
                h = has($6, hi); m = has($6, med)
                if (h && !m) oh++; else if (m && !h) om++; else ox++
            }
            if ($7 > 0) { nr++; rn[nr] = $7; rl[nr] = "#" $1 " " $8 " (" $2 ")" }
        }
        END {
            printf "- Filed in the window: %d\n", created
            c = ""; for (k in closed) c = c sprintf("%s %s %d", (c == "" ? "" : ","), k, closed[k])
            printf "- Closed in the window:%s\n", (c == "" ? " none" : c)
            printf "- Open: %d (high %d / medium %d / invalid priority %d)\n", open, oh, om, ox
            print ""
            print "### Issues with the most recurrence comments in the window (top 5)"
            print ""
            if (nr == 0) { print "None"; print ""; exit }
            for (i = 2; i <= nr; i++) { t = rn[i]; s = rl[i]; for (j = i - 1; j >= 1 && rn[j] < t; j--) { rn[j+1] = rn[j]; rl[j+1] = rl[j] } rn[j+1] = t; rl[j+1] = s }
            for (i = 1; i <= nr && i <= 5; i++) printf "- %d %s: %s\n", rn[i], (rn[i] == 1 ? "recurrence" : "recurrences"), rl[i]
            print ""
        }'
    echo "See deferral and promotion candidates with \`dev-feedback.sh audit\` (recording-dev-feedback)."
    echo
fi

# ---------------------------------------------------------------------------
# Stalled open PRs
# ---------------------------------------------------------------------------
if [ "$WITH_OPEN" = yes ]; then
    OPEN=$(gh pr list --state open --limit 200 --json number,title,updatedAt,isDraft,mergeable \
        --jq '.[] | [(.number|tostring), (.updatedAt | fromdateiso8601 | tostring), (if .isDraft then "draft" else "" end), (.mergeable // ""), .title] | @tsv') \
        || die "cannot get open PRs"
    echo "## Stalled open PRs (no update for 7 days or more, or conflicting)"
    echo
    printf '%s\n' "$OPEN" | awk -F'\t' -v now="$NOW" '
        NF == 0 { next }
        { n++; idle = int((now - $2) / 86400)
          if (idle >= 7 || $4 == "CONFLICTING") {
              s++; why = ""
              if (idle >= 7) why = "no update for " idle " days"
              if ($4 == "CONFLICTING") why = why (why == "" ? "" : ", ") "conflicting"
              if ($3 == "draft") why = why ", draft"
              printf "- #%s %s (%s)\n", $1, $5, why
          } }
        END { if (s == 0) print "None"; printf "\nOpen PRs: %d, stalled: %d. Open each PR to find the reason.\n", n, s }'
    echo
fi
