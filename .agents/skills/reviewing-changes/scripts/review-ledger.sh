#!/bin/bash
# review-ledger.sh — ledger for pre-PR reviews: role selection, disposition derivation, and the gate before PR creation.
#
# Usage:
#   review-ledger.sh [--root <dir>] [--base <ref>] <command> [args]
#
#   plan                       Show which roles to launch or skip for this diff, with reasons (records nothing)
#   round start [--independent yes|no] [--add <role>]... [--skip <role>=<reason>]... [--beyond-limit <reason>]
#                              Start a round. Records HEAD as the reviewed commit, and the role selection.
#                              A round beyond the limit (review.max_rounds, default 3) does not start without
#                              --beyond-limit carrying the user's approval as the reason
#   round end                  End the round (warns if commits were made during it)
#   report --role <role> (--ids "<ID>,<ID>" | --file <report file>)
#                              Record the finding IDs listed at the end of a reviewer report (--ids none if there are none)
#   add --id <ID> --role <role> --trigger <condition> --frequency always|conditional|rare --impact critical|major|minor
#       --target <what is affected> --evidence 1-5
#                              Put a finding in the ledger and show the derived disposition. The security role omits --frequency
#   raise --id <ID> [--frequency <value>] [--impact <value>] [--evidence <1-5>]
#                              Raise the assessment or the confidence level (they cannot be lowered)
#   fixed --id <ID> --commit <SHA> | filed --id <ID> --issue <number> | defer --id <ID> --reason <reason>
#                              Record the state of a finding. defer works only when the disposition is may-defer
#   derive --role <role> [--frequency <value>] --impact <value> --target <what is affected> [--evidence <1-5>]
#                              Only derive the disposition (records nothing). Used by the Phase 1a / 1b / 2.5 reviews
#   gate                       Check the three conditions before creating a PR (exit 1 if not met)
#   summary [--json]           Show ledger totals (--json is for process telemetry)
#   table                      Show the likelihood table and the disposition table
#
# The likelihood and disposition tables live only in likelihood() and disposition() of this script. Do not copy them into documents.
#
# Dispositions: fix (must be fixed) / file (file an issue) / may-defer / unconfirmed.
# Roles (one launch each): cross / consistency / requirements / tech-specs / test /
#   code-quality / code-performance (performance and error handling) / security
#   Roles that verify by running: test / code-quality / code-performance / security. For these, a finding whose disposition
#   would be fix becomes unconfirmed unless the confidence level is 4 or higher (verified by running).
#   Unconfirmed findings do not count toward the exit conditions
#
# Values written in Japanese by earlier versions (such as "常時" / "致命" / "直す") are accepted, and converted when read.
#
# Location: outside the worktree (stdd-review/<branch with / replaced by __>.tsv under the git common directory).
#   It is never part of a commit or a diff. One tab-separated record per line, append-only (the last line for an ID wins).
#
# Settings (review in .stdd.config.yml; all optional):
#   harness_paths  Regex for harness files. If every file in the diff matches, the kind of findings is harness
#   global_paths   Regex for paths that make the scope global when the target contains them
#   global_words   Regex for words that make the scope global when the target contains them
#   max_rounds     Maximum number of rounds (default 3). Going beyond it needs round start --beyond-limit <reason>
#   triggers.<cross|consistency|requirements|tech_specs|test|code|security>
#                  Regex for diff paths that launch the role. always launches it every time, never disables it
# Requires: bash 3.2 or later, git, awk.

set -u

ROOT=""
BASE=""
CMD=""
ARGS=()
while [ $# -gt 0 ]; do
    case "$1" in
        --root) ROOT="${2:-}"; shift 2 ;;
        --base) BASE="${2:-}"; shift 2 ;;
        --help|-h) sed -n '2,49p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *)
            if [ -z "$CMD" ]; then CMD="$1"; else ARGS+=("$1"); fi
            shift ;;
    esac
done

die()  { echo "review-ledger NG: $*" >&2; exit 1; }
warn() { echo "review-ledger warning: $*" >&2; }
TAB=$(printf '\t')

[ -n "$CMD" ] || die "specify a command (--help lists them)"
[ -n "$ROOT" ] || ROOT=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
CONFIG="$ROOT/.stdd.config.yml"

# ---------------------------------------------------------------------------
# Settings (parser without external dependencies)
# ---------------------------------------------------------------------------
unquote() {
    local v="$1"
    case "$v" in
        \"*) v="${v#\"}"; v="${v%\"*}" ;;
        \'*) v="${v#\'}"; v="${v%\'*}" ;;
        *)   v=$(printf '%s' "$v" | sed 's/[[:space:]]#.*$//; s/[[:space:]]*$//') ;;
    esac
    printf '%s' "$v"
}
# $1 = top-level block, $2 = key (second level), $3 = key (third level, optional)
cfg() {
    [ -f "$CONFIG" ] || return 0
    local v
    v=$(awk -v blk="$1:" -v k2="$2:" -v k3="${3:-}" '
        /^[^[:space:]#]/ { inblk = ($1 == blk); insub = 0; next }
        !inblk { next }
        k3 == "" && /^  [^[:space:]#]/ && $1 == k2 { sub(/^[[:space:]]*[^:]*:[[:space:]]*/, ""); print; exit }
        k3 != "" && /^  [^[:space:]#]/ { insub = ($1 == k2); next }
        k3 != "" && insub && $1 == k3 ":" { sub(/^[[:space:]]*[^:]*:[[:space:]]*/, ""); print; exit }
    ' "$CONFIG")
    unquote "$v"
}

PRIMARY=$(cfg project primary_branch); PRIMARY=${PRIMARY:-main}
HARNESS_RE=$(cfg review harness_paths)
HARNESS_RE=${HARNESS_RE:-'^(\.claude|\.agents|\.codex|\.stdd)/|^(AGENTS|CLAUDE)\.md$|^\.stdd\.config\.yml$'}
GLOBAL_PATHS_RE=$(cfg review global_paths)
GLOBAL_PATHS_RE=${GLOBAL_PATHS_RE:-'(^|[[:space:]/])(AGENTS|CLAUDE)\.md|(^|/)\.claude/rules/|(^|/)docs/common/|(^|/)(shared|common)/'}
GLOBAL_WORDS_RE=$(cfg review global_words)
# English words count only when not next to alphanumerics or path characters (so that a path such as src/session.ts does not make the scope global)
GLOBAL_WORDS_RE=${GLOBAL_WORDS_RE:-'認証|認可|権限|テナント|セッション|全画面|全 API|すべての|(^|[^[:alnum:]/_.-])([Aa]uthentication|[Aa]uthorization|[Pp]ermissions?|[Tt]enants?|[Ss]essions?|([Aa]ll|[Ee]very) (screens?|pages?|APIs?|users?))([^[:alnum:]/_.-]|$)'}
MAX_ROUNDS=$(cfg review max_rounds)
case "$MAX_ROUNDS" in ''|*[!0-9]*|0) MAX_ROUNDS=3 ;; esac

ROLES="cross consistency requirements tech-specs test code-quality code-performance security"
PROOF_ROLES="test code-quality code-performance security"

role_agent() {
    case "$1" in
        cross|consistency) echo qa-engineer ;;
        requirements) echo requirements-reviewer ;;
        tech-specs) echo tech-specs-reviewer ;;
        test) echo test-reviewer ;;
        code-quality|code-performance|security) echo code-reviewer ;;
    esac
}
role_label() {
    case "$1" in
        cross) echo "cross-cutting" ;; consistency) echo "consistency" ;; requirements) echo "requirements" ;;
        tech-specs) echo "technical design" ;; test) echo "tests" ;; code-quality) echo "conventions and quality" ;;
        code-performance) echo "performance and error handling" ;; security) echo "security" ;;
    esac
}
RE_REQ='(^|/)REQUIREMENTS\.md$'
RE_TECH='(^|/)(TECH_DESIGN|TEST_PLAN|ARCHITECTURE|TABLE_DEFINITION|API_SPEC|DESIGN)\.md$'
RE_TEST='(^|/)(tests?|__tests__|e2e)/|[._-](test|spec)\.[A-Za-z0-9]+$'
RE_CODE='\.(ts|tsx|js|jsx|mjs|cjs|py|rb|go|rs|java|kt|kts|swift|php|cs|scala|sh|bash|sql|vue|svelte)$'
role_trigger() {
    local key def v
    case "$1" in
        cross) key=cross; def=always ;;
        consistency) key=consistency; def="$RE_REQ|$RE_TECH|$RE_TEST|$RE_CODE" ;;
        requirements) key=requirements; def="$RE_REQ" ;;
        tech-specs) key=tech_specs; def="$RE_TECH" ;;
        test) key=test; def="$RE_TEST" ;;
        code-quality|code-performance) key=code; def="$RE_CODE" ;;
        security) key=security; v=$(cfg review triggers security); [ -n "$v" ] || v=$(cfg review triggers code); def="$RE_CODE"
            printf '%s' "${v:-$def}"; return ;;
    esac
    v=$(cfg review triggers "$key")
    printf '%s' "${v:-$def}"
}
in_list()  { case " $2 " in *" $1 "*) return 0 ;; esac; return 1; }
is_role()  { in_list "$1" "$ROLES"; }
is_proof() { in_list "$1" "$PROOF_ROLES"; }

# ---------------------------------------------------------------------------
# git
# ---------------------------------------------------------------------------
base_ref() {
    if [ -n "$BASE" ]; then printf '%s' "$BASE"; return; fi
    if git -C "$ROOT" rev-parse -q --verify "origin/$PRIMARY" >/dev/null 2>&1; then printf 'origin/%s' "$PRIMARY"
    elif git -C "$ROOT" rev-parse -q --verify "$PRIMARY" >/dev/null 2>&1; then printf '%s' "$PRIMARY"
    fi
}
changed_files() {
    local b
    b=$(base_ref)
    [ -n "$b" ] || return 0
    git -C "$ROOT" diff --name-only "$b...HEAD" 2>/dev/null
}
head_sha() { git -C "$ROOT" rev-parse HEAD 2>/dev/null; }

ledger_file() {
    local common branch
    common=$(cd "$ROOT" 2>/dev/null && cd "$(git rev-parse --git-common-dir 2>/dev/null)" 2>/dev/null && pwd) || return 1
    branch=$(git -C "$ROOT" branch --show-current 2>/dev/null)
    [ -n "$branch" ] || return 1
    printf '%s/stdd-review/%s.tsv' "$common" "$(printf '%s' "$branch" | sed 's|/|__|g')"
}
LEDGER=$(ledger_file) || LEDGER=""
LEDGER_HINT="cannot determine where the ledger lives (outside a git worktree, or detached HEAD). Switch to the PR branch and run again"
record() {
    [ -n "$LEDGER" ] || die "$LEDGER_HINT"
    mkdir -p "$(dirname "$LEDGER")" || die "cannot create the ledger directory: $(dirname "$LEDGER")"
    local IFS="$TAB"
    printf '%s\n' "$*" | tr -d '\r' >> "$LEDGER"
}
clean() { printf '%s' "$1" | tr '\t\n' '  '; }   # Remove tabs and newlines from a value that goes into a field
# Convert Japanese values written by earlier versions to English ($1 = value). Unknown values are returned as is
canon_value() {
    case "$1" in
        常時) echo always ;; 条件付き) echo conditional ;; 稀) echo rare ;;
        致命) echo critical ;; 支障) echo major ;; 軽微) echo minor ;;
        *) printf '%s' "$1" ;;
    esac
}
# Print the ledger with Japanese values converted to English. Only value fields change; free-text fields (trigger, target, reason) do not
read_ledger() {
    [ -n "$LEDGER" ] && [ -f "$LEDGER" ] || return 0
    awk '
        BEGIN {
            FS = OFS = "\t"
            F["常時"] = "always"; F["条件付き"] = "conditional"; F["稀"] = "rare"
            F["致命"] = "critical"; F["支障"] = "major"; F["軽微"] = "minor"
            F["プロダクト"] = "product"; F["ハーネス"] = "harness"
            F["全体"] = "global"; F["複数"] = "multiple"; F["単一"] = "single"
            F["高"] = "high"; F["中"] = "medium"; F["低"] = "low"
            F["直す"] = "fix"; F["起票"] = "file"; F["見送り可"] = "may-defer"; F["未確認"] = "unconfirmed"
            S["修正済み"] = "fixed"; S["起票済み"] = "filed"; S["見送り"] = "deferred"
        }
        $1 == "finding" { for (i = 5; i <= 10; i++) if ($i in F) $i = F[$i] }
        $1 == "state" && ($3 in S) { $3 = S[$3] }
        { print }
    ' "$LEDGER"
}
lines() { read_ledger | awk -F'\t' -v t="$1" '$1 == t'; }
current_round() { lines round | awk -F'\t' 'END { print ($2 == "" ? 0 : $2) }'; }

# ---------------------------------------------------------------------------
# Deriving the disposition (the tables live only here)
# ---------------------------------------------------------------------------
# Likelihood: $1 = frequency, $2 = scope
likelihood() {
    case "$1/$2" in
        always/global|always/multiple|conditional/global) echo high ;;
        always/single|conditional/multiple|rare/global) echo medium ;;
        conditional/single|rare/multiple|rare/single) echo low ;;
    esac
}
# Disposition: $1 = kind, $2 = likelihood, $3 = impact
disposition() {
    case "$1/$2/$3" in
        */*/critical) echo fix ;;
        product/high/major|product/medium/major) echo fix ;;
        product/low/major|product/high/minor) echo file ;;
        product/medium/minor|product/low/minor) echo may-defer ;;
        harness/high/major) echo fix ;;
        harness/medium/major|harness/low/major|harness/*/minor) echo may-defer ;;
    esac
}
# Security role: frequency is not assessed and impact alone decides (even minor is filed)
security_disposition() {
    case "$1" in critical|major) echo fix ;; minor) echo file ;; esac
}

kind_of_diff() {
    local files
    files=$(changed_files)
    if [ -n "$files" ] && ! printf '%s\n' "$files" | grep -Evq -- "$HARNESS_RE"; then echo harness; else echo product; fi
}
scope_of() {
    local t="$1" n
    if printf '%s' "$t" | grep -Eq -- "$GLOBAL_WORDS_RE" || printf '%s' "$t" | grep -Eq -- "$GLOBAL_PATHS_RE"; then
        echo global; return
    fi
    n=$(printf '%s' "$t" | sed 's/、/,/g' | tr ',' '\n' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | grep -c .)
    if [ "$n" -gt 1 ]; then echo multiple; else echo single; fi
}
valid_freq()   { case "$1" in always|conditional|rare) return 0 ;; esac; return 1; }
valid_impact() { case "$1" in critical|major|minor) return 0 ;; esac; return 1; }
rank_freq()   { case "$1" in rare) echo 1 ;; conditional) echo 2 ;; always) echo 3 ;; *) echo 0 ;; esac; }
rank_impact() { case "$1" in minor) echo 1 ;; major) echo 2 ;; critical) echo 3 ;; *) echo 0 ;; esac; }

# Output: kind<TAB>scope<TAB>likelihood<TAB>disposition
# $5 = confidence level (not checked if empty)
derive() {
    local role="$1" freq="$2" impact="$3" target="$4" ev="${5:-}" kind scope lk act
    kind=$(kind_of_diff); scope=$(scope_of "$target")
    if [ "$role" = security ]; then
        lk="-"; act=$(security_disposition "$impact")
    else
        lk=$(likelihood "$freq" "$scope"); act=$(disposition "$kind" "$lk" "$impact")
    fi
    # For roles that verify by running, fix requires confidence level 4 or higher
    if [ "$act" = fix ] && is_proof "$role" && [ -n "$ev" ] && [ "$ev" -lt 4 ]; then act=unconfirmed; fi
    printf '%s\t%s\t%s\t%s\n' "$kind" "$scope" "$lk" "$act"
}
disposition_note() { # $1 = disposition
    [ "$1" = unconfirmed ] && printf ' (would be fix, but not verified by running; once verified, raise --evidence 4)'
    return 0
}

# Latest row of each finding (a later row for the same ID wins): output = finding rows
latest_findings() {
    read_ledger | awk -F'\t' '$1 == "finding" { if (!($2 in row)) order[++n] = $2; row[$2] = $0 }
        END { for (i = 1; i <= n; i++) print row[order[i]] }'
}
finding_field() { latest_findings | awk -F'\t' -v id="$1" -v c="$2" '$2 == id { print $c }'; }
latest_state() {
    lines state | awk -F'\t' -v id="$1" '$2 == id { s = $3 "\t" $4 } END { if (s != "") print s }'
}

# ---------------------------------------------------------------------------
# Role selection
# ---------------------------------------------------------------------------
# Output: launch<TAB>role<TAB>agent<TAB>reason / skip<TAB>role<TAB>-<TAB>reason
plan_roles() {
    local files role trig hit
    files=$(changed_files)
    for role in $ROLES; do
        trig=$(role_trigger "$role")
        case "$trig" in
            always) printf 'launch\t%s\t%s\talways launched\n' "$role" "$(role_agent "$role")"; continue ;;
            never)  printf 'skip\t%s\t-\tdisabled by configuration (review.triggers)\n' "$role"; continue ;;
        esac
        hit=$(printf '%s\n' "$files" | grep -E -- "$trig" | head -1)
        if [ -n "$hit" ]; then
            printf 'launch\t%s\t%s\tthe diff contains %s\n' "$role" "$(role_agent "$role")" "$hit"
        else
            printf 'skip\t%s\t-\tno matching file in the diff\n' "$role"
        fi
    done
}
print_plan() {
    printf '%s\n' "$1" | while IFS="$TAB" read -r kind role agent reason; do
        [ -n "$kind" ] || continue
        if [ "$kind" = launch ]; then
            printf '  launch %-17s %-22s (%s) %s\n' "$role" "$agent" "$(role_label "$role")" "$reason"
        else
            printf '  skip   %-17s %s\n' "$role" "$reason"
        fi
    done
}

require_base() {
    local b; b=$(base_ref)
    [ -n "$b" ] || die "cannot determine the diff base (neither origin/$PRIMARY nor $PRIMARY exists). Set project.primary_branch in .stdd.config.yml, or pass --base <ref>"
    git -C "$ROOT" merge-base "$b" HEAD >/dev/null 2>&1 || die "the diff base $b and HEAD have no common ancestor (for a shallow clone, run git fetch --unshallow). You can also pass --base <ref>"
}

cmd_plan() {
    require_base
    echo "Diff base: $(base_ref)"
    print_plan "$(plan_roles)"
}

cmd_round() {
    local sub="${1:-}"; shift || true
    case "$sub" in
        start)
            local indep=no adds="" skips="" a beyond="" beyond_set=no
            while [ $# -gt 0 ]; do
                case "$1" in
                    --independent) indep="${2:-}"; shift 2 ;;
                    --add) is_role "${2:-}" || die "unknown role: ${2:-} ($ROLES)"; adds="$adds ${2}"; shift 2 ;;
                    --skip)
                        a="${2:-}"; is_role "${a%%=*}" || die "unknown role: ${a%%=*} ($ROLES)"
                        [ -n "${a#*=}" ] && [ "${a#*=}" != "$a" ] || die "pass --skip as <role>=<reason>"
                        skips="$skips$a"$'\n'; shift 2 ;;
                    --beyond-limit) beyond="${2:-}"; beyond_set=yes; shift 2 ;;
                    *) die "round start: unknown argument: $1" ;;
                esac
            done
            case "$indep" in yes|no) ;; *) die "--independent is yes or no" ;; esac
            require_base
            local h n p
            h=$(head_sha) || die "cannot resolve HEAD"
            [ -z "$(git -C "$ROOT" status --porcelain 2>/dev/null)" ] || warn "there are uncommitted changes. Reviews run against commits, so commit them first"
            n=$(( $(current_round) + 1 ))
            if [ "$beyond_set" = yes ] && [ -z "$(printf '%s' "$beyond" | tr -d '[:space:]')" ]; then
                die "give --beyond-limit a reason (what the user decided)"
            fi
            if [ "$n" -gt "$MAX_ROUNDS" ] && [ "$beyond_set" = no ]; then
                die "the round limit ($MAX_ROUNDS) is reached. Show the remaining findings and the recurring points, and ask the user to decide. To continue: round start --beyond-limit \"<what the user decided>\""
            fi
            p=$(plan_roles | while IFS="$TAB" read -r kind role agent reason; do
                s=$(printf '%s' "$skips" | awk -F= -v r="$role" '$1 == r { sub(/^[^=]*=/, ""); print; exit }')
                if [ -n "$s" ]; then printf 'skip\t%s\t-\t%s\n' "$role" "$s"
                elif [ "$kind" = skip ] && in_list "$role" "$adds"; then
                    printf 'launch\t%s\t%s\tlaunched on request\n' "$role" "$(role_agent "$role")"
                else printf '%s\t%s\t%s\t%s\n' "$kind" "$role" "$agent" "$reason"
                fi
            done)
            record round "$n" "$h" "$indep" "${STDD_NOW:-$(date +%s)}"
            printf '%s\n' "$p" | while IFS="$TAB" read -r kind role agent reason; do
                [ -n "$kind" ] && record "$kind" "$n" "$role" "$(clean "$reason")"
            done
            echo "Started round $n (reviewed commit: ${h:0:12}, independent: $indep)"
            if [ "$n" -gt "$MAX_ROUNDS" ]; then
                record beyond-limit "$n" "$(clean "$beyond")"
                echo "Reason for going beyond the limit: $(clean "$beyond")"
            fi
            print_plan "$p"
            ;;
        end)
            local n h start
            n=$(current_round); [ "$n" -gt 0 ] || die "no round has been started (round start)"
            start=$(lines round | awk -F'\t' -v n="$n" '$2 == n { print $3 }')
            h=$(head_sha)
            [ "$h" = "$start" ] || warn "commits were made during round $n (${start:0:12} → ${h:0:12}). Commit fixes after the round ends"
            record round-end "$n" "$h" "${STDD_NOW:-$(date +%s)}"
            echo "Ended round $n"
            ;;
        *) die "specify start or end after round" ;;
    esac
}

# Parse arguments: put --key value into OPT_<key>
parse_opts() {
    OPT_id=""; OPT_role=""; OPT_trigger=""; OPT_frequency=""; OPT_impact=""; OPT_target=""; OPT_evidence=""
    OPT_reason=""; OPT_commit=""; OPT_issue=""; OPT_ids=""; OPT_file=""; OPT_json=no
    while [ $# -gt 0 ]; do
        case "$1" in
            --id|--role|--trigger|--frequency|--impact|--target|--evidence|--reason|--commit|--issue|--ids|--file)
                [ $# -ge 2 ] || die "pass a value to $1"
                eval "OPT_${1#--}=\$2"; shift 2 ;;
            --json) OPT_json=yes; shift ;;
            *) die "unknown argument: $1" ;;
        esac
    done
    OPT_frequency=$(canon_value "$OPT_frequency"); OPT_impact=$(canon_value "$OPT_impact")
}

cmd_add() {
    parse_opts "$@"
    [ -n "$OPT_id" ] || die "pass --id"
    is_role "$OPT_role" || die "--role is one of: $ROLES"
    [ -n "$OPT_trigger" ] || die "pass --trigger (when it happens)"
    [ -n "$OPT_target" ] || die "pass --target (what is affected)"
    valid_impact "$OPT_impact" || die "--impact is one of: critical / major / minor"
    if [ "$OPT_role" = security ]; then
        [ -z "$OPT_frequency" ] || die "the security role does not assess frequency (remove --frequency)"
        OPT_frequency="-"
    else
        valid_freq "$OPT_frequency" || die "--frequency is one of: always / conditional / rare"
    fi
    case "$OPT_evidence" in [1-5]) ;; *) die "--evidence is the confidence level (1-5, see assessing-change-impact §1)" ;; esac
    [ -z "$(finding_field "$OPT_id" 2)" ] || die "ID $OPT_id is already in the ledger (use raise to raise its assessment)"
    local n d
    n=$(current_round); [ "$n" -gt 0 ] || die "no round has been started (round start)"
    d=$(derive "$OPT_role" "$OPT_frequency" "$OPT_impact" "$OPT_target" "$OPT_evidence")
    IFS="$TAB" read -r kind scope lk act <<EOF
$d
EOF
    record finding "$OPT_id" "$n" "$OPT_role" "$OPT_frequency" "$OPT_impact" "$kind" "$scope" "$lk" "$act" \
        "$OPT_evidence" "$(clean "$OPT_trigger")" "$(clean "$OPT_target")"
    echo "$OPT_id: kind $kind / scope $scope / likelihood $lk / impact $OPT_impact → disposition: $act$(disposition_note "$act")"
}

cmd_raise() {
    parse_opts "$@"
    local row role freq impact target evidence trigger n
    row=$(latest_findings | awk -F'\t' -v id="$OPT_id" '$2 == id')
    [ -n "$row" ] || die "ID $OPT_id is not in the ledger"
    IFS="$TAB" read -r _ _ n role freq impact _ _ _ _ evidence trigger target <<EOF
$row
EOF
    if [ -n "$OPT_frequency" ]; then
        [ "$role" != security ] || die "the security role does not assess frequency"
        valid_freq "$OPT_frequency" || die "--frequency is one of: always / conditional / rare"
        [ "$(rank_freq "$OPT_frequency")" -ge "$(rank_freq "$freq")" ] || die "the assessment cannot be lowered (frequency $freq → $OPT_frequency)"
        freq="$OPT_frequency"
    fi
    if [ -n "$OPT_impact" ]; then
        valid_impact "$OPT_impact" || die "--impact is one of: critical / major / minor"
        [ "$(rank_impact "$OPT_impact")" -ge "$(rank_impact "$impact")" ] || die "the assessment cannot be lowered (impact $impact → $OPT_impact)"
        impact="$OPT_impact"
    fi
    if [ -n "$OPT_evidence" ]; then
        case "$OPT_evidence" in [1-5]) ;; *) die "--evidence is the confidence level (1-5)" ;; esac
        [ "$OPT_evidence" -ge "$evidence" ] || die "the confidence level cannot be lowered ($evidence → $OPT_evidence)"
        evidence="$OPT_evidence"
    fi
    local d kind scope lk act
    d=$(derive "$role" "$freq" "$impact" "$target" "$evidence")
    IFS="$TAB" read -r kind scope lk act <<EOF
$d
EOF
    record finding "$OPT_id" "$n" "$role" "$freq" "$impact" "$kind" "$scope" "$lk" "$act" "$evidence" "$trigger" "$target"
    echo "$OPT_id: kind $kind / scope $scope / likelihood $lk / impact $impact → disposition: $act$(disposition_note "$act")"
}

# Is it valid as a fix commit? $1 = commit, $2 = the commit reviewed in the round of the finding. Returns 0 if valid
valid_fix_commit() {
    git -C "$ROOT" merge-base --is-ancestor "$1" HEAD 2>/dev/null || return 1
    git -C "$ROOT" merge-base --is-ancestor "$1" "$2" 2>/dev/null && return 1
    return 0
}
round_sha() { lines round | awk -F'\t' -v n="$1" '$2 == n { print $3 }'; }

cmd_state() {
    local kind="$1"; shift
    parse_opts "$@"
    local act; act=$(finding_field "$OPT_id" 10)
    [ -n "$act" ] || die "ID $OPT_id is not in the ledger"
    case "$kind" in
        fixed)
            local sha rv; sha=$(git -C "$ROOT" rev-parse -q --verify "${OPT_commit}^{commit}" 2>/dev/null) || die "pass a commit to --commit: ${OPT_commit}"
            rv=$(round_sha "$(finding_field "$OPT_id" 3)")
            valid_fix_commit "$sha" "$rv" || die "${sha:0:12} cannot be a fix commit. Pass a commit made after the reviewed commit (${rv:0:12}) and contained in HEAD"
            record state "$OPT_id" fixed "$sha"; echo "$OPT_id: fixed (${sha:0:12})" ;;
        filed)
            local num="${OPT_issue#\#}"
            case "$num" in ''|*[!0-9]*) die "pass an issue number to --issue: ${OPT_issue}" ;; esac
            record state "$OPT_id" filed "$num"; echo "$OPT_id: filed (#$num)" ;;
        defer)
            [ "$act" = may-defer ] || die "the disposition for $OPT_id is $act. Only findings whose disposition is may-defer can be deferred"
            [ -n "$OPT_reason" ] || die "pass --reason"
            record state "$OPT_id" deferred "$(clean "$OPT_reason")"; echo "$OPT_id: deferred" ;;
    esac
}

cmd_report() {
    parse_opts "$@"
    is_role "$OPT_role" || die "--role is one of: $ROLES"
    local ids
    if [ -n "$OPT_file" ]; then
        [ -f "$OPT_file" ] || die "report file not found: $OPT_file"
        ids=$(grep -E '^[[:space:]]*(指摘 ?ID|[Ff]inding IDs?)[[:space:]]*(:|：)' "$OPT_file" | tail -1 | sed -E 's/^[^:：]*(:|：)[[:space:]]*//')
        [ -n "$ids" ] || die "the report does not end with a line \"Finding IDs: <ID>, <ID>\" (\"Finding IDs: none\" if there are none; in Japanese, \"指摘 ID: ...\" / \"指摘 ID: なし\")"
    else
        ids="$OPT_ids"
    fi
    ids=$(printf '%s' "$ids" | sed 's/、/,/g; s/[[:space:]]//g')
    case "$ids" in none|None|なし) ids="" ;; '') die "pass --ids or --file (--ids none if there are no findings)" ;; esac
    local n; n=$(current_round); [ "$n" -gt 0 ] || die "no round has been started (round start)"
    record report "$n" "$OPT_role" "$ids"
    echo "Recorded the report from $OPT_role in round $n (finding IDs: ${ids:-none})"
}

cmd_derive() {
    parse_opts "$@"
    is_role "$OPT_role" || die "--role is one of: $ROLES"
    valid_impact "$OPT_impact" || die "--impact is one of: critical / major / minor"
    [ "$OPT_role" = security ] || valid_freq "$OPT_frequency" || die "--frequency is one of: always / conditional / rare"
    case "$OPT_evidence" in ''|[1-5]) ;; *) die "--evidence is the confidence level (1-5)" ;; esac
    if is_proof "$OPT_role" && [ -z "$OPT_evidence" ]; then die "role $OPT_role verifies by running, so pass --evidence (the confidence level)"; fi
    local d; d=$(derive "$OPT_role" "${OPT_frequency:--}" "$OPT_impact" "$OPT_target" "$OPT_evidence")
    IFS="$TAB" read -r kind scope lk act <<EOF
$d
EOF
    echo "kind $kind / scope $scope / likelihood $lk / disposition: $act$(disposition_note "$act")"
}

# For merge commit $1, returns 0 if every file changed from the first parent is the same as the version in one of the other parents
merge_takes_base_only() {
    local c="$1" parents="$2" f p same first
    first=$(git -C "$ROOT" rev-parse "$c^1")
    while IFS= read -r -d '' f; do
        same=no
        for p in $parents; do git -C "$ROOT" diff --quiet "$p" "$c" -- "$f" 2>/dev/null && same=yes; done
        [ "$same" = yes ] || return 1
    done < <(git -C "$ROOT" diff -z --name-only "$first" "$c")
    return 0
}

# ---------------------------------------------------------------------------
# Gate (three conditions before creating a PR)
# ---------------------------------------------------------------------------
cmd_gate() {
    local problems="" n reviewed h b fixes c parents p ok
    add_problem() { problems="${problems}  - $1"$'\n'; }
    n=$(current_round)
    h=$(head_sha)
    b=$(base_ref)

    [ -n "$LEDGER" ] || { echo "review-ledger gate NG: $LEDGER_HINT"; return 1; }

    # Condition 1: the content of the PR is reviewed
    if [ "$n" -eq 0 ]; then
        add_problem "Condition 1: there is no review record. Run a round following reviewing-changes"
    else
        reviewed=$(lines round | awk -F'\t' -v n="$n" '$2 == n { print $3 }')
        if ! git -C "$ROOT" merge-base --is-ancestor "$reviewed" "$h" 2>/dev/null; then
            add_problem "Condition 1: the reviewed commit (${reviewed:0:12}) is not an ancestor of HEAD (history was rewritten, for example by a rebase). Run another round"
        else
            fixes=$(lines state | awk -F'\t' '$3 == "fixed" { print $4 }')
            for c in $(git -C "$ROOT" rev-list "$reviewed..$h" ${b:+--not "$b"} 2>/dev/null); do
                if printf '%s\n' "$fixes" | grep -qx "$c"; then continue; fi
                parents=$(git -C "$ROOT" rev-list --parents -n 1 "$c" | cut -d' ' -f3-)
                if [ -n "$parents" ] && [ -n "$b" ]; then
                    ok=yes
                    for p in $parents; do git -C "$ROOT" merge-base --is-ancestor "$p" "$b" 2>/dev/null || ok=no; done
                    # Merging in the primary branch passes only if every file changed by the merge is the same as the primary branch version
                    # (conflict resolution and changes added to the merge are treated as unreviewed changes)
                    if [ "$ok" = yes ] && merge_takes_base_only "$c" "$parents"; then continue; fi
                    if [ "$ok" = yes ]; then
                        add_problem "Condition 1: merge commit ${c:0:12} has files that differ from the primary branch version (conflict resolution or changes added to the merge). Run another round"
                        continue
                    fi
                fi
                add_problem "Condition 1: commit ${c:0:12} ($(git -C "$ROOT" log -1 --format=%s "$c")), made after the review, is not a fix that a fixed finding points to. Link it with fixed, or run another round"
            done
        fi
        [ -n "$(lines round-end | awk -F'\t' -v n="$n" '$2 == n')" ] || warn "round $n has not ended (round end)"
    fi

    # Condition 2: no finding that must be fixed remains
    local id act st
    while IFS="$TAB" read -r _ id _ _ _ _ _ _ _ act _; do
        [ -n "$id" ] || continue
        st=$(latest_state "$id" | cut -f1)
        case "$act" in
            fix)
                if [ "$st" != fixed ]; then
                    add_problem "Condition 2: the disposition for $id is fix, but it is not fixed (state: ${st:-open})"
                elif ! valid_fix_commit "$(latest_state "$id" | cut -f2)" "$(round_sha "$(finding_field "$id" 3)")"; then
                    add_problem "Condition 2: the fix commit for $id is not a commit made after the reviewed commit and contained in HEAD"
                fi ;;
            file) case "$st" in filed|fixed) ;; *) add_problem "Condition 2: the disposition for $id is file, but there is no issue (filed --issue <number>)" ;; esac ;;
        esac
    done <<EOF
$(latest_findings)
EOF

    # Condition 3: no finding is missing from the record
    local known r role ids i
    known=$(latest_findings | cut -f2 | sort -u)
    while IFS="$TAB" read -r _ r role _; do
        [ -n "$r" ] || continue
        [ -n "$(lines report | awk -F'\t' -v r="$r" -v role="$role" '$2 == r && $3 == role')" ] \
            || add_problem "Condition 3: no report recorded for $role, launched in round $r (report --role $role)"
    done <<EOF
$(lines launch)
EOF
    while IFS="$TAB" read -r _ r role ids; do
        [ -n "$r" ] || continue
        for i in $(printf '%s' "$ids" | tr ',' ' '); do
            printf '%s\n' "$known" | grep -qxF -- "$i" \
                || add_problem "Condition 3: the report from $role in round $r lists $i, which is not in the ledger (record it with add)"
        done
    done <<EOF
$(lines report)
EOF

    if [ -n "$problems" ]; then
        echo "review-ledger gate NG: the conditions for creating a PR are not met"
        printf '%s' "$problems"
        return 1
    fi
    echo "review-ledger gate OK (round $n, reviewed commit ${reviewed:0:12})"
}

# ---------------------------------------------------------------------------
# Totals
# ---------------------------------------------------------------------------
cmd_summary() {
    parse_opts "$@"
    if [ -z "$LEDGER" ] || [ ! -f "$LEDGER" ]; then
        [ "$OPT_json" = yes ] && echo null || echo "There is no ledger"
        return 0
    fi
    { lines state; lines round; latest_findings; } | awk -F'\t' -v json="$OPT_json" '
        $1 == "state" { st[$2] = $3; next }
        $1 == "round" { rounds++; ind[$4]++; next }
        { act[$10]++; total++; s = ($2 in st) ? st[$2] : "open"; stc[s]++; if ($10 == "unconfirmed") { up[$4]++; ups++ } }
        END {
            indep = (rounds == 0) ? "null" : (ind["yes"] == rounds ? "true" : (ind["no"] == rounds ? "false" : "\"mixed\""))
            if (json == "yes") {
                u = ""; for (k in up) u = u (u == "" ? "" : ",") "\"" k "\":" up[k]
                printf "{\"rounds\":%d,\"independent\":%s,\"findings\":{\"total\":%d,\"fix\":%d,\"file\":%d,\"may_defer\":%d,\"unconfirmed\":%d},\"states\":{\"fixed\":%d,\"filed\":%d,\"deferred\":%d,\"open\":%d},\"unconfirmed\":{%s}}\n", \
                    rounds, indep, total, act["fix"], act["file"], act["may-defer"], act["unconfirmed"], stc["fixed"], stc["filed"], stc["deferred"], stc["open"], u
            } else {
                printf "Rounds: %d (independent: %s)\n", rounds, indep
                printf "Findings: %d (fix %d / file %d / may-defer %d / unconfirmed %d)\n", total, act["fix"], act["file"], act["may-defer"], act["unconfirmed"]
                printf "States: fixed %d / filed %d / deferred %d / open %d\n", stc["fixed"], stc["filed"], stc["deferred"], stc["open"]
                printf "Unconfirmed (would be fix, but not verified by running; not counted toward the exit conditions): %d", ups
                if (ups > 0) { printf " ("; sep = ""; for (k in up) { printf "%s%s %d", sep, k, up[k]; sep = " / " } printf ")" }
                printf "\n"
            }
        }'
}

cmd_table() {
    local f s i k l
    echo "Likelihood (frequency x scope)"
    for f in always conditional rare; do
        printf '  %-12s' "$f"; for s in global multiple single; do printf ' %s:%s' "$s" "$(likelihood "$f" "$s")"; done; echo
    done
    echo "Disposition (kind x likelihood x impact)"
    for k in product harness; do for l in high medium low; do
        printf '  %s %s' "$k" "$l"; for i in critical major minor; do printf ' %s:%s' "$i" "$(disposition "$k" "$l" "$i")"; done; echo
    done; done
    printf '  security (frequency is not assessed)'; for i in critical major minor; do printf ' %s:%s' "$i" "$(security_disposition "$i")"; done; echo
}

case "$CMD" in
    plan) cmd_plan ;;
    round) cmd_round ${ARGS[@]+"${ARGS[@]}"} ;;
    report) cmd_report ${ARGS[@]+"${ARGS[@]}"} ;;
    add) cmd_add ${ARGS[@]+"${ARGS[@]}"} ;;
    raise) cmd_raise ${ARGS[@]+"${ARGS[@]}"} ;;
    fixed|filed|defer) cmd_state "$CMD" ${ARGS[@]+"${ARGS[@]}"} ;;
    derive) cmd_derive ${ARGS[@]+"${ARGS[@]}"} ;;
    gate) cmd_gate ;;
    summary) cmd_summary ${ARGS[@]+"${ARGS[@]}"} ;;
    table) cmd_table ;;
    *) die "unknown command: $CMD (--help lists them)" ;;
esac
