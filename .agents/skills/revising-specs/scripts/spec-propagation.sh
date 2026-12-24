#!/bin/bash
# spec-propagation.sh — Decide which documents to revise from the dependencies between documents and the settings. Find old text that remains.
#
# Usage:
#   spec-propagation.sh [--root <dir>] targets <document key> [--feature <feature_path>] [--app <apps[].id>]
#       Starting from the document the change belongs to, prints every document reachable along the dependencies, in revision order.
#       One document per line: "key<TAB>path<TAB>status". With --feature, paths are resolved and the status is "exists" or "missing".
#       The last lines are the tests and the implementation (revise them after the documents).
#   spec-propagation.sh [--root <dir>] order
#       Prints every document key in the settings, in revision order.
#   spec-propagation.sh [--root <dir>] search [--feature <feature_path>] [--also <path>]... [--expect-none] <term>...
#       Searches every Spec document in the settings (and files or directories added with --also) for the terms as fixed strings.
#       Pass both IDs and words from the text before the change. With --feature, only that feature is searched in the feature layer (common is always searched).
#       With --expect-none, exits 1 if anything is found (use it to check for leftovers after revising).
#
# Document keys are the keys of docs.layout in .stdd.config.yml (requirements / api_design / common_table_definition and so on).
# If docs.lineup is single, tech_design / test_plan are the technical specs of a feature; if layered, api_design / screen_design /
# api_test_design / screen_test_design / test_design are. The keys of the other lineup are ignored.
# Keys that are not in layout are left out of the dependencies (treated as a setup that does not use those documents).
#
# The source of truth for the dependencies is EDGES in this script. Their meaning is in packages/core/docs/spec-revision.md §3 and
# ../references/change-kinds.md. A dependency means "if a decision in the upper document changes, the lower document may change".
# The output is every document that may change. The skill procedure decides one by one whether to revise it (from the kind of change and the search results).
#
# Requires: bash 3.2 or later, awk, find, grep.

set -u

ROOT=""
CMD=""
ARGS=()
while [ $# -gt 0 ]; do
    case "$1" in
        --root) ROOT="${2:-}"; shift 2 ;;
        --help|-h) sed -n '2,24p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *)
            if [ -z "$CMD" ]; then CMD="$1"; else ARGS+=("$1"); fi
            shift ;;
    esac
done

die() { echo "spec-propagation NG: $*" >&2; exit 2; }

[ -n "$CMD" ] || die "specify a command (targets / order / search; see --help)"
[ -n "$ROOT" ] || ROOT=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
CONFIG="$ROOT/.stdd.config.yml"
[ -f "$CONFIG" ] || die ".stdd.config.yml not found ($CONFIG)"

# ---------------------------------------------------------------------------
# .stdd.config.yml (parser without external dependencies)
# ---------------------------------------------------------------------------
unquote() {
    local v="$1"
    case "$v" in
        \"*) v="${v#\"}"; v="${v%%\"*}" ;;
        \'*) v="${v#\'}"; v="${v%%\'*}" ;;
        *)   v=$(printf '%s' "$v" | sed 's/[[:space:]]#.*$//; s/[[:space:]]*$//') ;;
    esac
    printf '%s' "$v"
}
docs_value() {  # $1=key directly under docs
    unquote "$(awk -v k="$1:" '
        /^[^[:space:]#]/ { indocs = ($1 == "docs:"); next }
        indocs && /^  [^[:space:]#]/ && $1 == k { sub(/^[[:space:]]*[^:]*:[[:space:]]*/, ""); print; exit }
    ' "$CONFIG")"
}
layout_value() {  # $1=key in docs.layout
    unquote "$(awk -v k="$1:" '
        /^[^[:space:]#]/ { indocs = ($1 == "docs:"); inlayout = 0; next }
        indocs && /^  [^[:space:]#]/ { inlayout = ($1 == "layout:"); next }
        indocs && inlayout && $1 == k { sub(/^[[:space:]]*[^:]*:[[:space:]]*/, ""); print; exit }
    ' "$CONFIG")"
}
app_value() {  # $1=apps[].id $2=key (id / path)
    unquote "$(awk -v want="$1" -v k="$2:" '
        /^[^[:space:]#]/ { inapps = ($1 == "apps:"); next }
        !inapps { next }
        /^[[:space:]]*-[[:space:]]/ { sub(/^[[:space:]]*-[[:space:]]*/, "  "); cur = "" }
        $1 == "id:" { v = $0; sub(/^[[:space:]]*id:[[:space:]]*/, "", v); gsub(/["\047]/, "", v); sub(/[[:space:]]#.*$/, "", v); cur = v }
        $1 == k && cur == want { sub(/^[[:space:]]*[^:]*:[[:space:]]*/, ""); print; exit }
    ' "$CONFIG")"
}

LINEUP=$(docs_value lineup)
[ -n "$LINEUP" ] || LINEUP=single
case "$LINEUP" in single|layered) ;; *) die "invalid value for docs.lineup ($LINEUP)" ;; esac

# Revision order (from the top of the dependencies down). plan is not included because it is not a document to revise.
ALL_KEYS="common_requirements requirements common_architecture common_table_definition common_api_spec common_design wireframes tech_design api_design screen_design test_plan api_test_design screen_test_design test_design"

# Dependencies (upper document → lower document)
EDGES="
common_requirements requirements
requirements common_table_definition
requirements common_api_spec
requirements common_design
requirements wireframes
requirements tech_design
requirements api_design
requirements screen_design
requirements test_plan
requirements test_design
common_architecture tech_design
common_architecture api_design
common_architecture screen_design
common_table_definition tech_design
common_table_definition api_design
common_api_spec tech_design
common_api_spec api_design
common_api_spec screen_design
common_design wireframes
common_design tech_design
common_design screen_design
wireframes tech_design
wireframes screen_design
tech_design test_plan
api_design screen_design
api_design api_test_design
screen_design screen_test_design
api_test_design test_design
screen_test_design test_design
"

key_in_lineup() {
    case "$LINEUP:$1" in
        single:api_design|single:screen_design|single:api_test_design|single:screen_test_design|single:test_design) return 1 ;;
        layered:tech_design|layered:test_plan) return 1 ;;
    esac
    return 0
}
key_active() { key_in_lineup "$1" && [ -n "$(layout_value "$1")" ]; }

ACTIVE=""
for k in $ALL_KEYS; do key_active "$k" && ACTIVE="$ACTIVE $k"; done

is_active() { case " $ACTIVE " in *" $1 "*) return 0 ;; esac; return 1; }

# Keys reachable along the dependencies (including itself). A key not in layout is passed through (those below it are kept).
closure() {
    local seen=" $1 " frontier="$1" next k from to
    while [ -n "$frontier" ]; do
        next=""
        for k in $frontier; do
            while read -r from to; do
                [ "$from" = "$k" ] || continue
                case "$seen" in *" $to "*) continue ;; esac
                seen="$seen$to "
                next="$next $to"
            done <<EOF
$EDGES
EOF
        done
        frontier="$next"
    done
    printf '%s' "$seen"
}

FEATURE=""
APP_ID=""
resolve_path() {  # $1=path template
    local p="$1" app_path=""
    [ -n "$APP_ID" ] && app_path=$(app_value "$APP_ID" path)
    p="${p//\{\{feature_path\}\}/$FEATURE}"
    p="${p//\{\{app.id\}\}/$APP_ID}"
    p="${p//\{\{app.path\}\}/$app_path}"
    printf '%s' "$p"
}

cmd_order() {
    for k in $ACTIVE; do printf '%s\t%s\n' "$k" "$(layout_value "$k")"; done
}

cmd_targets() {
    local start="" k tpl p state reach
    while [ ${#ARGS[@]} -gt 0 ]; do
        case "${ARGS[0]}" in
            --feature) FEATURE="${ARGS[1]:-}"; ARGS=("${ARGS[@]:2}") ;;
            --app) APP_ID="${ARGS[1]:-}"; ARGS=("${ARGS[@]:2}") ;;
            *) [ -z "$start" ] || die "pass only one document key"; start="${ARGS[0]}"; ARGS=("${ARGS[@]:1}") ;;
        esac
    done
    [ -n "$start" ] || die "pass the key of the document the change belongs to (run order to list the keys)"
    case " $ALL_KEYS " in *" $start "*) ;; *) die "unknown document key ($start)" ;; esac
    key_in_lineup "$start" || die "$start is not part of the docs.lineup=$LINEUP lineup"
    is_active "$start" || die "$start is not in docs.layout"

    reach=$(closure "$start")
    echo "# docs.lineup=$LINEUP / start=$start (revise from top to bottom; for each document you leave as is, record why it does not change)"
    for k in $ACTIVE; do
        case "$reach" in *" $k "*) ;; *) continue ;; esac
        tpl=$(layout_value "$k")
        state="-"
        if [ -n "$FEATURE" ] || ! printf '%s' "$tpl" | grep -q '{{'; then
            p=$(resolve_path "$tpl")
            if printf '%s' "$p" | grep -q '{{'; then
                state="-"
            elif [ -e "$ROOT/$p" ]; then state="exists"; else state="missing"; fi
        else
            p="$tpl"
        fi
        printf '%s\t%s\t%s\n' "$k" "$p" "$state"
    done
    printf 'tests\t%s\t-\n' "tests for the test design (confirm Red before the implementation)"
    printf 'impl\t%s\t-\n' "implementation"
}

# List the files of the Spec documents in the settings (with --feature, only that feature in the feature level)
spec_files() {
    local k tpl pat
    for k in $ACTIVE; do
        tpl=$(layout_value "$k")
        if [ -n "$FEATURE" ]; then tpl=$(resolve_path "$tpl"); fi
        pat=$(printf '%s' "$tpl" | sed 's/{{[^}]*}}/*/g')
        case "$pat" in
            *.md|*.html|*.yml|*.yaml|*.json)
                find "$ROOT" -path "$ROOT/$pat" -type f 2>/dev/null ;;
            *)
                find "$ROOT" -path "$ROOT/${pat%/}/*" -type f 2>/dev/null ;;
        esac
    done | sort -u
}

# Files in the files and directories added with --also
extra_files() {
    local f
    for f in "$@"; do
        [ -n "$f" ] || continue
        if [ "${f#/}" = "$f" ]; then f="$ROOT/$f"; fi
        if [ -d "$f" ]; then
            find "$f" -type f -not -path '*/.git/*' -not -path '*/node_modules/*'
        elif [ -f "$f" ]; then
            echo "$f"
        fi
    done
}

cmd_search() {
    local expect_none=0 terms=() also=() f t hits total=0 files
    while [ ${#ARGS[@]} -gt 0 ]; do
        case "${ARGS[0]}" in
            --feature) FEATURE="${ARGS[1]:-}"; ARGS=("${ARGS[@]:2}") ;;
            --also) also+=("${ARGS[1]:-}"); ARGS=("${ARGS[@]:2}") ;;
            --expect-none) expect_none=1; ARGS=("${ARGS[@]:1}") ;;
            *) terms+=("${ARGS[0]}"); ARGS=("${ARGS[@]:1}") ;;
        esac
    done
    [ ${#terms[@]} -gt 0 ] || die "pass at least one term to search for (an ID or words from the text before the change)"

    files=$( { spec_files; extra_files "${also[@]+"${also[@]}"}"; } | sed '/^$/d' | sort -u)
    [ -n "$files" ] || { echo "spec-propagation: no documents to search (no file matches the paths in docs.layout)"; exit 0; }

    for t in "${terms[@]}"; do
        hits=$(printf '%s\n' "$files" | while IFS= read -r f; do grep -nF -- "$t" "$f" 2>/dev/null | sed "s|^|${f#"$ROOT"/}:|"; done)
        if [ -n "$hits" ]; then
            n=$(printf '%s\n' "$hits" | wc -l | tr -d ' ')
            total=$((total + n))
            echo "## $t (hits: $n)"
            printf '%s\n' "$hits"
        else
            echo "## $t (hits: 0)"
        fi
    done
    echo "spec-propagation: documents searched: $(printf '%s\n' "$files" | wc -l | tr -d ' ') / matching lines: $total"
    if [ "$expect_none" -eq 1 ] && [ "$total" -gt 0 ]; then
        echo "spec-propagation NG: old text remains (--expect-none)" >&2
        exit 1
    fi
    exit 0
}

case "$CMD" in
    order) cmd_order ;;
    targets) cmd_targets ;;
    search) cmd_search ;;
    *) die "unknown command ($CMD)" ;;
esac
