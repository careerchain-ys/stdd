#!/bin/bash
# trace-audit.sh — ID-based traceability audit (dependency-free scanner)
#
# Follows the stable IDs given to requirements (use cases) through technical design, tests, and implementation:
#   requirements → technical design → tests → implementation
# and detects missing links and gaps mechanically. This is the single scanner shared by the
# verifying-consistency skill and the pre-push hook (so the logic is not implemented twice).
#
# Usage:
#   trace-audit.sh [--root <dir>]                 forward audit (traceability matrix and gaps)
#   trace-audit.sh --impact <ID> [<ID>...]        reverse: impact of the given IDs (all linked locations)
#   trace-audit.sh --changed <file> [<file>...]   reverse: impact of the changed files, and untraceable changes
#
# This hook hardcodes no project-specific values. It reads .stdd.config.yml at the repository root
# at run time (config-driven). Settings it reads:
#   traceability.enabled                 : turns the audit on (default true)
#   traceability.enforce                 : off | warn | block (default warn). Decides the exit code
#   traceability.id_prefixes.{use_case,flow,acceptance} : ID prefixes (default UC / FL / AC)
#   traceability.patterns.{test_tag,impl_annotation}    : regular expressions for test tags and implementation annotations
#   traceability.scan.{tests,impl}       : globs of tests and implementation to scan
#   traceability.require_impl_annotation : whether a missing implementation annotation is a gap (default false)
#   traceability.contract.{declaration,marker,globs} : how contract code is declared (default: the @stdd-contract annotation).
#                                        Contract code is counted as its own "contract" layer, apart from implementation
#   docs.layout.*                        : Spec file names (used to tell requirements, design, and test plan apart; default names if a key is absent)
#   docs.lineup / docs.structure / project.language : chapter names, column names, and row IDs for the table cross-check (layered)
#   response_codes.{feature_code_pattern,common_codes} : response code format and common codes
#
# With the layered lineup, it also cross-checks the tables of the design documents (requirements ⇄ API design ⇄
# screen design ⇄ test design, response codes). Chapter and column names come from documenting-tech-specs/references/doc-structure.json
# (needs jq; without it the cross-check is shown as "not performed"). The list of checks is in packages/core/docs/id-chain.md.
#
# If the file named by a `**SSoT**: \`<path>\`` line in a design document (*.md; the line may start with the quote mark `> `)
# does not exist, it is reported as a gap. A path that contains `[` or `<` is a template placeholder and is not read.
#
# If there is no config file or no traceability section, the audit is skipped (exit 0).
# See docs/config-driven-authoring.md for the detailed conventions.

set -u

# ---------------------------------------------------------------------------
# Arguments
# ---------------------------------------------------------------------------
MODE="audit"      # audit | impact | changed
ROOT=""
ARGS=()

while [ $# -gt 0 ]; do
    case "$1" in
        --impact)  MODE="impact"; shift ;;
        --changed) MODE="changed"; shift ;;
        --root)    ROOT="$2"; shift 2 ;;
        --help|-h)
            sed -n '2,36p' "$0" | sed 's/^# \{0,1\}//'
            exit 0 ;;
        *) ARGS+=("$1"); shift ;;
    esac
done

if [ -z "$ROOT" ]; then
    ROOT=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
fi
CONFIG="$ROOT/.stdd.config.yml"

if [ ! -f "$CONFIG" ]; then
    echo "trace-audit: .stdd.config.yml not found; skipped"
    exit 0
fi

# ---------------------------------------------------------------------------
# .stdd.config.yml parser (no external dependencies; specific to the traceability block)
# ---------------------------------------------------------------------------

# Extract only the block (indented lines) directly under traceability:
config_block() {
    awk '
        /^[^[:space:]]/ { inblk = ($1 == "traceability:") }
        inblk && $0 !~ /^traceability:/ { print }
    ' "$CONFIG"
}
BLOCK="$(config_block)"

strip_quotes() {
    local v="$1"
    v="${v%\"}"; v="${v#\"}"
    v="${v%\'}"; v="${v#\'}"
    printf '%s' "$v"
}

# Drop the trailing comment of a value (one per line). A # inside quotes is part of the value
drop_comment() {
    awk '{
        if (match($0, /^"([^"\\]|\\.)*"/) || match($0, /^\047([^\047]|\047\047)*\047/)) $0 = substr($0, 1, RLENGTH)
        else { sub(/^#.*$/, ""); sub(/[[:space:]]+#.*$/, "") }
        print
    }'
}

# Scalar value of a leaf key in the block (assumes key names are unique in the block)
block_scalar() {
    printf '%s\n' "$BLOCK" | awk -v k="$1:" '
        $1 == k { sub(/^[[:space:]]*[^:]*:[[:space:]]*/, ""); print; exit }
    ' | drop_comment
}

# Items of a list key in the block ("- item" form)
block_list() {
    printf '%s\n' "$BLOCK" | awk -v k="$1:" '
        $1 == k { inlist = 1; next }
        inlist && $1 == "-" { print $2; next }
        inlist && $1 != "-" { inlist = 0 }
    '
}

ENABLED=$(strip_quotes "$(block_scalar enabled)")
ENFORCE=$(strip_quotes "$(block_scalar enforce)")
REQ_IMPL=$(strip_quotes "$(block_scalar require_impl_annotation)")
UCP=$(strip_quotes "$(block_scalar use_case)");   UCP=${UCP:-UC}
FLP=$(strip_quotes "$(block_scalar flow)");        FLP=${FLP:-FL}
ACP=$(strip_quotes "$(block_scalar acceptance)");  ACP=${ACP:-AC}
TEST_RE=$(strip_quotes "$(block_scalar test_tag)")
IMPL_RE=$(strip_quotes "$(block_scalar impl_annotation)")

ENABLED=${ENABLED:-true}
ENFORCE=${ENFORCE:-warn}
REQ_IMPL=${REQ_IMPL:-false}

if [ "$ENABLED" = "false" ]; then
    echo "trace-audit: traceability.enabled=false; skipped"
    exit 0
fi

# ID token (for extraction): prefix + -<feature>-NN (AC may end with -k)
ID_TOKEN="($UCP|$FLP|$ACP)-[a-z0-9]+-[0-9]+(-[0-9]+)?"

# Default patterns for test tags and implementation annotations (settings override them)
: "${TEST_RE:=\\[(($UCP|$FLP)-[a-z0-9]+-[0-9]+)\\]}"
: "${IMPL_RE:=@stdd[[:space:]]+(($UCP|$FLP)-[a-z0-9]+-[0-9]+)}"

# Scan globs (settings override them)
TEST_GLOBS=$(block_list tests)
IMPL_GLOBS=$(block_list impl)
[ -z "$TEST_GLOBS" ] && TEST_GLOBS=$'**/*.test.ts\n**/*.test.tsx\n**/*.spec.ts\ne2e/**/*.spec.ts'
[ -z "$IMPL_GLOBS" ] && IMPL_GLOBS=$'app/**\ncomponents/**\nlib/**\nactions/**\ndomain/**'

# How contract code is declared (annotation | glob | both)
CONTRACT_DECL=$(strip_quotes "$(block_scalar declaration)"); CONTRACT_DECL=${CONTRACT_DECL:-annotation}
CONTRACT_MARK=$(strip_quotes "$(block_scalar marker)");      CONTRACT_MARK=${CONTRACT_MARK:-@stdd-contract}
CONTRACT_GLOBS=$(block_list globs)

# ---------------------------------------------------------------------------
# Collecting files
# ---------------------------------------------------------------------------
shopt -s nullglob 2>/dev/null

# All files under the root (relative to ROOT). Dot directories and node_modules are excluded.
ALL_FILES=$(cd "$ROOT" && find . -type f \
    -not -path '*/node_modules/*' -not -path '*/.*' 2>/dev/null | sed 's#^\./##')

# glob → regular expression. `**/` is zero or more directories, `**` is anything, `*` does not cross /.
# It does not depend on bash globstar (4.0+), because bash 3.2, the macOS default, does not support it.
glob_to_regex() {
    local g="$1" out="" n=${#g} i=0 c
    while [ "$i" -lt "$n" ]; do
        c=${g:$i:1}
        case "$c" in
            '*')
                if [ "${g:$i:3}" = "**/" ]; then out="$out(.*/)?"; i=$((i+3)); continue; fi
                if [ "${g:$i:2}" = "**" ];  then out="$out.*";     i=$((i+2)); continue; fi
                out="$out[^/]*" ;;
            '?') out="$out[^/]" ;;
            '.'|'+'|'^'|'$'|'('|')'|'['|']'|'{'|'}'|'|'|'\\') out="$out\\$c" ;;
            *) out="$out$c" ;;
        esac
        i=$((i+1))
    done
    printf '%s' "$out"
}

# globs → list of files relative to the repository root (duplicates removed)
expand_globs() {
    local globs="$1" g re pats=""
    while IFS= read -r g; do
        [ -z "$g" ] && continue
        g=$(strip_quotes "$g")
        re=$(glob_to_regex "$g")
        pats="$pats${pats:+|}^$re\$"
    done <<< "$globs"
    [ -z "$pats" ] && return 0
    printf '%s\n' "$ALL_FILES" | grep -E "$pats" | LC_ALL=C sort -u
}

TEST_FILES=$(expand_globs "$TEST_GLOBS")
IMPL_FILES=$(expand_globs "$IMPL_GLOBS")

# Contract code: collected by annotation (a marker in the file; *.md is excluded), by glob, or by both.
# Contract code is removed from the implementation layer.
contract_candidates() {
    if [ "$CONTRACT_DECL" = "annotation" ] || [ "$CONTRACT_DECL" = "both" ]; then
        printf '%s\n' "$ALL_FILES" | grep -v -e '\.md$' -e '^$' | while IFS= read -r f; do
            grep -qF -- "$CONTRACT_MARK" "$ROOT/$f" 2>/dev/null && printf '%s\n' "$f"
        done
    fi
    if [ "$CONTRACT_DECL" = "glob" ] || [ "$CONTRACT_DECL" = "both" ]; then
        expand_globs "$CONTRACT_GLOBS"
    fi
}
CONTRACT_FILES=$(contract_candidates | LC_ALL=C sort -u)
if [ -n "$CONTRACT_FILES" ]; then
    IMPL_FILES=$(printf '%s\n' "$IMPL_FILES" | grep -vxF -f <(printf '%s\n' "$CONTRACT_FILES"))
fi

# Read the Spec file names from docs.layout (default file names if a key is absent).
#   requirements: requirements
#   design      : tech_design (single) / api_design, screen_design (layered)
#   test plan   : test_plan (single) / test_design, api_test_design, screen_test_design (layered)
layout_basename() {  # $1=key in docs.layout $2=default file name
    local v
    v=$(awk -v k="$1:" '
        /^[^[:space:]]/ { indocs = ($1 == "docs:"); inlayout = 0; next }
        indocs && $1 == "layout:" { inlayout = 1; next }
        indocs && inlayout && $1 == k { sub(/^[[:space:]]*[^:]*:[[:space:]]*/, ""); print; exit }
    ' "$CONFIG")
    v=$(strip_quotes "$v")
    v=${v##*/}
    printf '%s\n' "${v:-$2}"
}
REQ_NAMES=$(layout_basename requirements REQUIREMENTS.md)
DESIGN_NAMES=$(layout_basename tech_design TECH_DESIGN.md; layout_basename api_design API_DESIGN.md; layout_basename screen_design SCREEN_DESIGN.md)
PLAN_NAMES=$(layout_basename test_plan TEST_PLAN.md; layout_basename test_design TEST_DESIGN.md
    layout_basename api_test_design API_TEST_DESIGN.md; layout_basename screen_test_design SCREEN_TEST_DESIGN.md)
spec_layer() {  # $1=file name → req | design | plan (empty if none applies)
    if   printf '%s\n' "$REQ_NAMES"    | grep -qxF "$1"; then echo req
    elif printf '%s\n' "$DESIGN_NAMES" | grep -qxF "$1"; then echo design
    elif printf '%s\n' "$PLAN_NAMES"   | grep -qxF "$1"; then echo plan
    fi
}
NAME_ARGS=()
while IFS= read -r n; do
    [ -z "$n" ] && continue
    [ "${#NAME_ARGS[@]}" -gt 0 ] && NAME_ARGS+=(-o)
    NAME_ARGS+=(-name "$n")
done <<< "$(printf '%s\n%s\n%s\n' "$REQ_NAMES" "$DESIGN_NAMES" "$PLAN_NAMES" | LC_ALL=C sort -u)"
SPEC_FILES=$(cd "$ROOT" && find . -type f \( "${NAME_ARGS[@]}" \) \
    -not -path '*/node_modules/*' -not -path '*/.git/*' 2>/dev/null | sed 's#^\./##')

# ---------------------------------------------------------------------------
# Building records: ID<TAB>layer<TAB>file:line
#   layer = req | design | plan | test | impl
# ---------------------------------------------------------------------------
RECORDS=$(mktemp)
trap 'rm -f "$RECORDS"' EXIT

emit_from_file() {  # $1=relfile $2=layer $3=match-regex (if empty, every ID_TOKEN)
    local rel="$1" layer="$2" re="$3" abs="$ROOT/$1"
    [ -f "$abs" ] || return 0
    local line rest id
    if [ -z "$re" ]; then
        grep -noE "$ID_TOKEN" "$abs" 2>/dev/null | while IFS= read -r m; do
            line=${m%%:*}; id=${m#*:}
            printf '%s\t%s\t%s:%s\n' "$id" "$layer" "$rel" "$line"
        done
    else
        # Take the ID token out of each match of the pattern
        grep -noE "$re" "$abs" 2>/dev/null | while IFS= read -r m; do
            line=${m%%:*}; rest=${m#*:}
            id=$(printf '%s' "$rest" | grep -oE "$ID_TOKEN" | head -1)
            [ -n "$id" ] && printf '%s\t%s\t%s:%s\n' "$id" "$layer" "$rel" "$line"
        done
    fi
}

while IFS= read -r f; do
    [ -z "$f" ] && continue
    layer=$(spec_layer "${f##*/}")
    [ -n "$layer" ] && emit_from_file "$f" "$layer" ""
done <<< "$SPEC_FILES" >> "$RECORDS"

while IFS= read -r f; do
    [ -z "$f" ] && continue
    emit_from_file "$f" test "$TEST_RE"
done <<< "$TEST_FILES" >> "$RECORDS"

while IFS= read -r f; do
    [ -z "$f" ] && continue
    emit_from_file "$f" impl "$IMPL_RE"
done <<< "$IMPL_FILES" >> "$RECORDS"

while IFS= read -r f; do
    [ -z "$f" ] && continue
    emit_from_file "$f" contract "$IMPL_RE"
done <<< "$CONTRACT_FILES" >> "$RECORDS"

# ---------------------------------------------------------------------------
# Cross-check between the design document tables (layered lineup)
#   Checks requirements → API design → screen design → test design against each other by table row IDs and response codes.
#   Chapter names, column names, and row ID prefixes are read from documenting-tech-specs/references/doc-structure.json
#   (language: project.language), and overrides in docs.structure take precedence. The script holds no Japanese chapter or column names.
#   jq is needed to read doc-structure.json. Without jq the cross-check is shown as "not performed" (not as a pass).
# ---------------------------------------------------------------------------
TABLE_FACTS=$(mktemp)
TABLE_NAMES=$(mktemp)
trap 'rm -f "$RECORDS" "$TABLE_FACTS" "$TABLE_NAMES"' EXIT
TABLES_STATUS=""   # empty: performed / otherwise: why it was not performed

# Flatten the whole config into "dot-separated key<TAB>value". Reads only maps, not list items.
config_flat() {
    awk '
        /^[[:space:]]*#/ || /^[[:space:]]*$/ { next }
        {
            line = $0; sub(/[[:space:]]+#.*$/, "", line)
            match(line, /^ */); ind = RLENGTH; s = substr(line, ind + 1)
            if (s ~ /^-/) next
            if (s !~ /^[A-Za-z0-9_.-]+:/) next
            k = s; sub(/:.*/, "", k)
            v = s; sub(/^[^:]*:[[:space:]]*/, "", v)
            while (n > 0 && ind <= ind_[n]) n--
            n++; key_[n] = k; ind_[n] = ind
            if (v != "") {
                gsub(/^["\047]|["\047]$/, "", v)
                p = key_[1]; for (i = 2; i <= n; i++) p = p "." key_[i]
                print p "\t" v
            }
        }
    ' "$CONFIG"
}
CONFIG_FLAT=$(config_flat)
cfg() { printf '%s\n' "$CONFIG_FLAT" | awk -F'\t' -v k="$1" '$1 == k { v = $2 } END { print v }'; }

LINEUP=$(cfg docs.lineup); LINEUP=${LINEUP:-single}
DOC_LANG=$(cfg project.language); DOC_LANG=${DOC_LANG:-ja}

# Feature code part of response codes (embedded without ^ and $), and the list of common codes (NAME<TAB>band + serial)
FEATURE_CODE_RE=$(cfg response_codes.feature_code_pattern)
FEATURE_CODE_RE=${FEATURE_CODE_RE:-'^[A-Z]{3,4}$'}
FEATURE_CODE_RE=${FEATURE_CODE_RE#^}; FEATURE_CODE_RE=${FEATURE_CODE_RE%\$}
COMMON_CODES=$(awk '
    function flush() { if (nm != "" && cd != "") print nm "\t" cd; nm = ""; cd = "" }
    /^[^[:space:]#]/ { flush(); inrc = ($1 == "response_codes:"); incc = 0; next }
    inrc && $1 == "common_codes:" { incc = 1; match($0, /^ */); ccind = RLENGTH; next }
    inrc && incc {
        if ($0 ~ /^[[:space:]]*(#.*)?$/) next
        match($0, /^ */)
        if (RLENGTH <= ccind && $0 !~ /^[[:space:]]*-/) { flush(); incc = 0; next }
        s = $0
        if (s ~ /^[[:space:]]*-/) { flush(); sub(/^[[:space:]]*-[[:space:]]*/, "", s) }
        gsub(/[{}]/, "", s)
        np = split(s, parts, ",")
        for (i = 1; i <= np; i++) {
            k = parts[i]; v = parts[i]
            sub(/:.*/, "", k); gsub(/[[:space:]]/, "", k)
            if (v !~ /:/) continue
            sub(/^[^:]*:[[:space:]]*/, "", v); gsub(/["\047]|[[:space:]]+$/, "", v)
            if (k == "name") nm = v
            if (k == "code") cd = v
        }
    }
    END { flush() }
' "$CONFIG")
# The default list is the same as documenting-tech-specs/guides/response-codes.md §4 (test/trace-audit.test.sh checks that they match)
[ -z "$COMMON_CODES" ] && COMMON_CODES=$'VALIDATION_ERROR\t1800\nAUTH_REQUIRED\t9800\nNOT_FOUND\t9820\nINTERNAL_ERROR\t9900'

# Location of the structure definition: skills as seen from hooks (Claude view, source) → Codex view
SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
STRUCT_JSON=""
for c in "$SCRIPT_DIR/../skills/documenting-tech-specs/references/doc-structure.json" \
         "$ROOT/.claude/skills/documenting-tech-specs/references/doc-structure.json" \
         "$ROOT/.agents/skills/documenting-tech-specs/references/doc-structure.json" \
         "$ROOT/packages/core/skills/documenting-tech-specs/references/doc-structure.json"; do
    [ -f "$c" ] && { STRUCT_JSON="$c"; break; }
done

# Documents to cross-check (layered documents and requirements): kind<TAB>dir<TAB>file
TABLE_DOCS=""
add_table_docs() {  # $1=kind $2=key in docs.layout $3=default file name
    local name f
    name=$(layout_basename "$2" "$3")
    while IFS= read -r f; do
        [ -z "$f" ] && continue
        [ "${f##*/}" = "$name" ] || continue
        TABLE_DOCS="$TABLE_DOCS$1	$(dirname "$f")	$f
"
    done <<< "$SPEC_FILES"
}
add_table_docs requirements       requirements       REQUIREMENTS.md
add_table_docs api_design         api_design         API_DESIGN.md
add_table_docs api_test_design    api_test_design    API_TEST_DESIGN.md
add_table_docs screen_design      screen_design      SCREEN_DESIGN.md
add_table_docs screen_test_design screen_test_design SCREEN_TEST_DESIGN.md
add_table_docs test_design        test_design        TEST_DESIGN.md
N_LAYERED=$(printf '%s' "$TABLE_DOCS" | awk -F'\t' '$1 != "requirements"' | grep -c . )

if [ "$LINEUP" != "layered" ] && [ "$N_LAYERED" -eq 0 ]; then
    TABLES_STATUS="single"
elif ! command -v jq >/dev/null 2>&1; then
    TABLES_STATUS="jq not found, so the design document tables were not cross-checked"
elif [ -z "$STRUCT_JSON" ]; then
    TABLES_STATUS="doc-structure.json not found, so the design document tables were not cross-checked"
fi

if [ -z "$TABLES_STATUS" ]; then
    # Name table: <doc>.<sections|ids|tables.<t>.columns>.<key><TAB>name (defaults, then config overrides; the later value wins)
    {
        jq -r --arg l "$DOC_LANG" '
            .documents | to_entries[] | .key as $d | .value as $v |
            ( ($v.sections // {}) | to_entries[] | "\($d).sections.\(.key)\t\(.value[$l] // .value.ja)" ),
            ( ($v.ids // {}) | to_entries[] | "\($d).ids.\(.key)\t\(.value)" ),
            ( ($v.tables // {}) | to_entries[] | .key as $t |
                ((.value.columns // {}) | to_entries[] | "\($d).tables.\($t).columns.\(.key)\t\(.value[$l] // .value.ja)") )
        ' "$STRUCT_JSON"
        printf '%s\n' "$CONFIG_FLAT" | awk -F'\t' '$1 ~ /^docs\.structure\./ { sub(/^docs\.structure\./, "", $1); print $1 "\t" $2 }'
    } > "$TABLE_NAMES"
fi

# Extract facts from one document. Output is one fact per line, tab-separated. The first word is the kind:
#   chap <doc> <dir> <chapter> <loc>            a chapter that was found
#   unreadable <loc> <description>               the chapter exists but its table cannot be read (such as a column name mismatch)
#   op <dir> <op> <loc> / optable <dir> <op>     an operation in the API design / the response code table of that operation
#   code <dir> <op> <code> <commonCode> <loc>    a row of a code table in the API design
#   badcode <loc> <cell content>                 a code table row has no code
#   def <dir> <file> <scope> <kind> <id> <loc>   definition of a row ID (kind: TR AT ST; for screens: item option button validation event response)
#   brdesign / fldesign <dir> <id> <loc>         a feature rule section / other process flow in the API design
#   tgt <dir> <testdoc> <kind> <key> <rowid> <loc>  the target of a test design row (for kind code, the key is op|code)
#   evop <dir> <ev> <op> <loc> / rsop <dir> <op> <loc>  an operation the screen calls / the section of an operation in response handling
#   rscode / rsband / rscommon <dir> <op> <value> <loc>  a code / band / common code name that response handling receives
#   rsev <dir> <ev> <loc>                        the event of a response handling row
#   requc / reqbr <dir> <id> <loc> / reqac <dir> <uc> <count>  a use case / business rule / number of acceptance criteria in the requirements
#   tduc <dir> <uc> <loc> / tdac <dir> <uc> <k> <loc>    a use case row / acceptance criterion row in the overall test design
#   tdcov <dir> <AT|ST> <rowid> <loc> / nocov <loc>      a row ID that covers an acceptance criterion / what covers it cannot be read
#   tref <loc> <path>                            the path in a test reference (file path::test name)
extract_facts() {  # $1=kind $2=dir $3=file
    awk -v doc="$1" -v dir="$2" -v file="$3" -v names="$TABLE_NAMES" \
        -v ucp="$UCP" -v flp="$FLP" -v acp="$ACP" '
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    function norm(h) { sub(/^#+[ \t]*/, "", h); sub(/^[0-9]+(\.[0-9]+)*\.?[ \t]+/, "", h); return trim(h) }
    function nm(k) { return (k in NM) ? NM[k] : "\001" }
    function loc() { return file ":" NR }
    function emit(s) { print s }
    function ticks(s, arr,   n) { n = 0
        while (match(s, /`[^`]+`/)) { arr[++n] = substr(s, RSTART + 1, RLENGTH - 2); s = substr(s, RSTART + RLENGTH) }
        return n }
    function tokens(s, re, arr,   n) { n = 0
        while (match(s, re)) { arr[++n] = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH) }
        return n }
    function cells(line, arr,   n, i) { sub(/^[ \t]*\|/, "", line); sub(/\|[ \t]*$/, "", line)
        n = split(line, arr, "|"); for (i = 1; i <= n; i++) arr[i] = trim(arr[i]); return n }
    function col(name,   i) { for (i = 1; i <= hn; i++) if (H[i] == name) return i; return 0 }
    function ischap(key) { return norm(htext) == nm(doc ".sections." key) }
    function rowid(prefix, s,   a) { return (tokens(s, "(^|[^A-Za-z])" prefix "-[0-9]+", a) > 0) ? strip(a[1]) : "" }
    function strip(s) { sub(/^[^A-Za-z]/, "", s); return s }
    function unreadable(what) { emit("unreadable\t" loc() "\t" what) }
    function trefs(s,   n, a, i, p) {
        n = tokens(s, "[A-Za-z0-9_./@+-]+::", a)
        for (i = 1; i <= n; i++) { p = a[i]; sub(/::$/, "", p); emit("tref\t" loc() "\t" p) } }
    function codecell(s, op, mode,   n, a, i, t, found) { found = 0
        n = ticks(s, a)
        if (n == 0 && mode == "design") n = tokens(s, "[A-Z][A-Z0-9]*-[0-9]+", a)
        for (i = 1; i <= n; i++) { t = a[i]
            if (t ~ /^[A-Z][A-Z0-9]*-[0-9]+$/) { found++
                if (mode == "rs") emit("rscode\t" dir "\t" op "\t" t "\t" loc()); else CODES[++nc] = t }
            else if (mode == "rs" && t ~ /^[019]$/) emit("rsband\t" dir "\t" op "\t" t "\t" loc())
            else if (mode == "rs" && t ~ /^[A-Z][A-Z0-9_]+$/) emit("rscommon\t" dir "\t" op "\t" t "\t" loc())
        }
        return found }
    BEGIN {
        while ((getline l < names) > 0) { split(l, kv, "\t"); NM[kv[1]] = kv[2] }
        P_TR = nm("api_design.ids.transition"); P_AT = nm("api_test_design.ids.row"); P_ST = nm("screen_test_design.ids.row")
        P_BR = nm("requirements.ids.rule")
        split("screen item option button validation event response", sk, " ")
        P_SCR = ""
        for (i = 2; i <= 7; i++) { SP[i] = nm("screen_design.ids." sk[i]); P_SCR = P_SCR (P_SCR ? "|" : "") SP[i]; KIND[SP[i]] = sk[i] }
        P_UI = nm("screen_design.ids.screen")
        P_VA = SP[5]; P_EV = SP[6]; P_RS = SP[7]
        ID_UC = ucp "-[a-z0-9]+-[0-9]+"; ID_FL = flp "-[a-z0-9]+-[0-9]+"; ID_BR = P_BR "-[a-z0-9]+-[0-9]+"
        ch = ""; sub3 = ""; op = ""; screen = ""; tbl = 0; mode = ""; nrows = 0; cur_uc = ""
    }
    /^[ \t]*(```|~~~)/ { infence = !infence; tbl = 0; next }
    infence {
        if (doc == "requirements" && cur_uc != "" && $0 ~ /^[ \t]*\[[^]]+\]/) AC[cur_uc]++
        next
    }
    /^#+[ \t]/ {
        tbl = 0; mode = ""; inresp = 0; htext = $0; match($0, /^#+/); lv = RLENGTH
        if (doc == "requirements") { cur_uc = ""; next }
        if (lv == 1) { screen = (tokens($0, P_UI "-[a-z0-9]+-[0-9]+", a) > 0) ? a[1] : norm($0); ch = ""; sub3 = "" }
        if (lv == 2) { ch = ""; sub3 = ""; op = ""; inh3 = 0
            n = split("operations state_transitions rules flows items ui_logic catalog use_cases", cand, " ")
            for (i = 1; i <= n; i++) if (ischap(cand[i])) ch = cand[i]
            if (ch != "") emit("chap\t" doc "\t" dir "\t" ch "\t" loc()) }
        if (lv == 3) { sub3 = ""; op = ""; inh3 = 1
            n = split("validations events responses acceptance", cand, " ")
            for (i = 1; i <= n; i++) if (ischap(cand[i])) sub3 = cand[i]
            if (sub3 != "") emit("chap\t" doc "\t" dir "\t" sub3 "\t" loc())
            if (ch == "operations") { op = (ticks($0, a) > 0) ? a[1] : norm($0)
                if (doc == "api_design") emit("op\t" dir "\t" op "\t" loc()) }
            if (doc == "api_design" && ch == "rules" && tokens($0, ID_BR, a) > 0) emit("brdesign\t" dir "\t" a[1] "\t" loc()) }
        if (lv == 4) {
            inresp = (doc == "api_design" && ch == "operations" && norm($0) == nm("api_design.sections.response_codes"))
            if (doc == "screen_design" && sub3 == "responses") { op = (ticks($0, a) > 0) ? a[1] : norm($0); emit("rsop\t" dir "\t" op "\t" loc()) } }
        next
    }
    /^[ \t]*\|/ {
        # Decision table in the requirements: a row with an acceptance criterion ID in the first column counts as one acceptance criterion
        if (doc == "requirements" && cur_uc != "" && $0 ~ ("^[ \t]*\\|[ \t]*" acp "-[a-z0-9]+-[0-9]+-[0-9]+[ \t]*\\|")) AC[cur_uc]++
        if (tbl == 0) { hn = cells($0, H); tbl = 1; mode = ""; header() ; next }
        if (tbl == 1) { tbl = 2; next }
        rn = cells($0, R); row(); next
    }
    { tbl = 0
      if (doc == "requirements" && $0 ~ /\*\*ID\*\*/) {
          if (tokens($0, ID_UC, a) > 0) { cur_uc = a[1]; emit("requc\t" dir "\t" a[1] "\t" loc()) }
          if (tokens($0, ID_BR, a) > 0) { cur_uc = ""; emit("reqbr\t" dir "\t" a[1] "\t" loc()) } }
      if (doc == "api_design" && ch == "flows" && tokens($0, ID_FL, a) > 0) emit("fldesign\t" dir "\t" a[1] "\t" loc())
    }
    function header() {
        if (doc == "api_design") {
            if (inresp) { ci = col(nm("api_design.tables.response_codes.columns.code")); cc = col(nm("api_design.tables.response_codes.columns.common_code"))
                if (ci == 0) unreadable("the response code table has no \"" nm("api_design.tables.response_codes.columns.code") "\" column")
                else { mode = "resp"; emit("optable\t" dir "\t" op) }
                inresp = 0 }
            else if (ch == "state_transitions") { ti = col(nm("api_design.tables.transitions.columns.id"))
                if (ti == 0) unreadable("the state transition table has no \"" nm("api_design.tables.transitions.columns.id") "\" column"); else mode = "tr" }
        } else if (doc == "api_test_design" || doc == "screen_test_design") {
            ii = col(nm(doc ".tables.test_rows.columns.id")); ti = col(nm(doc ".tables.test_rows.columns.target")); ri = col(nm(doc ".tables.test_rows.columns.test_ref"))
            if (ii == 0 || ti == 0) unreadable("the test design table lacks the \"" nm(doc ".tables.test_rows.columns.id") "\" or \"" nm(doc ".tables.test_rows.columns.target") "\" column")
            else mode = "rows"
        } else if (doc == "screen_design") {
            if (ch == "items" || ch == "ui_logic") mode = "sdef"
            if (sub3 == "events") { ei = col(nm("screen_design.tables.events.columns.operation"))
                if (ei == 0) unreadable("the event handling table has no \"" nm("screen_design.tables.events.columns.operation") "\" column"); else mode = "events" }
            if (sub3 == "responses") { ei = col(nm("screen_design.tables.responses.columns.event")); ci = col(nm("screen_design.tables.responses.columns.code"))
                if (ci == 0) unreadable("the response handling table has no \"" nm("screen_design.tables.responses.columns.code") "\" column"); else mode = "responses" }
        } else if (doc == "test_design") {
            if (ch == "use_cases" && !inh3) { ui = col(nm("test_design.tables.use_cases.columns.use_case")); ri = col(nm("test_design.tables.use_cases.columns.test_ref"))
                if (ui == 0) unreadable("the use case table has no \"" nm("test_design.tables.use_cases.columns.use_case") "\" column"); else mode = "tduc" }
            if (sub3 == "acceptance") { ci = col(nm("test_design.tables.acceptance.columns.criterion")); bi = col(nm("test_design.tables.acceptance.columns.covered_by"))
                if (ci == 0 || bi == 0) unreadable("the acceptance criteria coverage table lacks the \"" nm("test_design.tables.acceptance.columns.criterion") "\" or \"" nm("test_design.tables.acceptance.columns.covered_by") "\" column"); else mode = "tdac" }
        }
    }
    function row(   n, a, i, id, t, k, rest, cnt) {
        if (mode == "resp") {
            nc = 0
            if (codecell(R[ci], op, "design") == 0) { emit("badcode\t" loc() "\t" R[ci]); return }
            t = (cc > 0) ? R[cc] : ""; gsub(/`/, "", t); t = trim(t); if (t == "" || t == "-" || t == "–" || t == "—") t = ""
            for (i = 1; i <= nc; i++) emit("code\t" dir "\t" op "\t" CODES[i] "\t" t "\t" loc())
        } else if (mode == "tr") {
            id = rowid(P_TR, R[ti]); if (id != "") emit("def\t" dir "\t" file "\t-\tTR\t" id "\t" loc())
        } else if (mode == "rows") {
            id = rowid(doc == "api_test_design" ? P_AT : P_ST, R[ii]); if (id == "") return
            nrows++
            emit("def\t" dir "\t" file "\t-\t" (doc == "api_test_design" ? "AT" : "ST") "\t" id "\t" loc())
            if (ri > 0) trefs(R[ri])
            if (doc == "api_test_design") {
                if (ch == "operations") { nc = 0; codecell(R[ti], op, "design")
                    for (i = 1; i <= nc; i++) emit("tgt\t" dir "\tapi\tcode\t" op "|" CODES[i] "\t" id "\t" loc()) }
                n = tokens(R[ti], "(^|[^A-Za-z])" P_TR "-[0-9]+", a); for (i = 1; i <= n; i++) emit("tgt\t" dir "\tapi\tTR\t" strip(a[i]) "\t" id "\t" loc())
                n = tokens(R[ti], ID_BR, a); for (i = 1; i <= n; i++) emit("tgt\t" dir "\tapi\tBR\t" a[i] "\t" id "\t" loc())
                n = tokens(R[ti], ID_FL, a); for (i = 1; i <= n; i++) emit("tgt\t" dir "\tapi\tFL\t" a[i] "\t" id "\t" loc())
            } else {
                n = tokens(R[ti], "(^|[^A-Za-z])(" P_SCR ")-[0-9]+", a)
                for (i = 1; i <= n; i++) { t = strip(a[i]); k = t; sub(/-.*/, "", k); emit("tgt\t" dir "\tscreen\t" KIND[k] "\t" t "\t" id "\t" loc()) }
            }
        } else if (mode == "sdef" || mode == "events" || mode == "responses") {
            n = tokens(R[1], "^(" P_SCR ")-[0-9]+$", a)
            if (n > 0) { k = a[1]; sub(/-.*/, "", k); emit("def\t" dir "\t" file "\t" screen "\t" KIND[k] "\t" a[1] "\t" loc()) }
            if (mode == "events") { n = ticks(R[ei], a); for (i = 1; i <= n; i++) if (a[i] ~ /^[A-Za-z_][A-Za-z0-9_.]*$/) emit("evop\t" dir "\t" R[1] "\t" a[i] "\t" loc()) }
            if (mode == "responses") { codecell(R[ci], op, "rs")
                if (ei > 0) { n = tokens(R[ei], "(^|[^A-Za-z])" P_EV "-[0-9]+", a); for (i = 1; i <= n; i++) emit("rsev\t" dir "\t" strip(a[i]) "\t" loc()) } }
        } else if (mode == "tduc") {
            n = tokens(R[ui], ID_UC, a); for (i = 1; i <= n; i++) emit("tduc\t" dir "\t" a[i] "\t" loc())
            if (ri > 0) trefs(R[ri])
        } else if (mode == "tdac") {
            if (tokens(R[ci], acp "-[a-z0-9]+-[0-9]+-[0-9]+", a) > 0) {
                t = a[1]; k = t; sub(/.*-/, "", k); sub(/-[0-9]+$/, "", t); sub("^" acp, ucp, t)
                emit("tdac\t" dir "\t" t "\t" k "\t" loc())
            } else if (tokens(R[ci], ID_UC, a) > 0) {
                rest = R[ci]; sub(".*" a[1], "", rest)
                if (match(rest, /[0-9]+/)) emit("tdac\t" dir "\t" a[1] "\t" substr(rest, RSTART, RLENGTH) "\t" loc())
                else emit("unreadable\t" loc() "\tcannot read the acceptance criterion number: " R[ci])
            } else emit("unreadable\t" loc() "\tcannot read the use case ID of the acceptance criterion: " R[ci])
            cnt = 0
            n = tokens(R[bi], "(^|[^A-Za-z])(" P_AT "|" P_ST ")-[0-9]+", a); for (i = 1; i <= n; i++) { t = strip(a[i]); k = t; sub(/-.*/, "", k); emit("tdcov\t" dir "\t" (k == P_AT ? "AT" : "ST") "\t" t "\t" loc()); cnt++ }
            if (R[bi] ~ /::/) { trefs(R[bi]); cnt++ }
            if (cnt == 0) emit("nocov\t" loc() "\t" R[ci])
        }
    }
    END {
        if (doc == "requirements") for (u in AC) emit("reqac\t" dir "\t" u "\t" AC[u])
        if ((doc == "api_test_design" || doc == "screen_test_design") && nrows == 0) emit("unreadable\t" file "\tno test design row (" (doc == "api_test_design" ? P_AT : P_ST) "-NN) can be read")
    }
    ' "$ROOT/$3"
}

if [ -z "$TABLES_STATUS" ]; then
    while IFS=$'\t' read -r kind dir f; do
        [ -z "$kind" ] && continue
        printf 'doc\t%s\t%s\t%s\n' "$kind" "$dir" "$f"
        extract_facts "$kind" "$dir" "$f"
    done <<< "$TABLE_DOCS" > "$TABLE_FACTS"
fi

# Cross-check the facts and print one gap per line ("[category] content")
check_tables() {
    STDD_COMMON_CODES="$COMMON_CODES" awk -F'\t' -v lineup="$LINEUP" '
    function add(s) { G[++ng] = s }
    function band(c) { return substr(c, length(c) - 3, 1) }
    function serial(c) { return substr(c, length(c) - 2) + 0 }
    BEGIN { n = split(ENVIRON["STDD_COMMON_CODES"], cl, "\n"); for (i = 1; i <= n; i++) { split(cl[i], kv, "\t"); CC_CODE[kv[1]] = kv[2]; CC_NAME[kv[2]] = kv[1] } }
    $1 == "doc"        { DOC[$2, $3] = 1; DOCS[$3] = 1; if ($2 == "api_design") napi++ }
    $1 == "chap"       { CHAP[$2, $3, $4] = 1 }
    $1 == "unreadable" { add("[unreadable table] " $2 " : " $3) }
    $1 == "op"         { OP[$2, $3] = $4; OPS[++nop] = $2 SUBSEP $3 }
    $1 == "optable"    { OPT[$2, $3] = 1 }
    $1 == "code"       { k = $2 SUBSEP $3 SUBSEP $4
                         if (k in CODE) add("[duplicate code] " $4 " : the table of operation " $3 " has the same code more than once (" CODE[k] ", " $6 ")")
                         else { CODE[k] = $6; CODES[++ncode] = k; COMMONOF[k] = $5 }
                         OPCODE[$3, $4] = 1; OPCODES[$3] = OPCODES[$3] " " $4; KNOWNOP[$3] = 1 }
    $1 == "badcode"    { add("[code format] " $2 " : a code table row has no response code (" $3 ")") }
    $1 == "def"        { k = $3 SUBSEP $4 SUBSEP $6
                         if (k in DEF) add("[duplicate ID] " $6 " : defined more than once in the same document (" DEF[k] ", " $7 ")")
                         else DEF[k] = $7
                         DEFS[$2, $5, $6] = $7; DEFL[++ndef] = $2 SUBSEP $5 SUBSEP $6 }
    $1 == "brdesign"   { BRD[$2, $3] = $4; BRDL[++nbrd] = $2 SUBSEP $3 }
    $1 == "fldesign"   { if (!(($2, $3) in FLD)) { FLD[$2, $3] = $4; FLDL[++nfld] = $2 SUBSEP $3 } }
    $1 == "tgt"        { TGT[$2, $3, $4, $5] = 1; TGTL[++ntgt] = $2 SUBSEP $3 SUBSEP $4 SUBSEP $5 SUBSEP $6 SUBSEP $7 }
    $1 == "evop"       { CALL[$2, $4] = $5; CALLL[++ncall] = $2 SUBSEP $4 }
    $1 == "rsop"       { if (!(($2, $3) in CALL)) { CALL[$2, $3] = $4; CALLL[++ncall] = $2 SUBSEP $3 } }
    $1 == "rscode"     { RSC[$2, $3, $4] = $5; RSCL[++nrsc] = $2 SUBSEP $3 SUBSEP $4 }
    $1 == "rsband"     { RSB[$2, $3, $4] = 1 }
    $1 == "rscommon"   { RSN[$2, $3, $4] = 1 }
    $1 == "rsev"       { RSEV[++nrsev] = $2 SUBSEP $3 SUBSEP $4 }
    $1 == "requc"      { REQUC[$2, $3] = $4; REQUCL[++nrequc] = $2 SUBSEP $3; UCDIR[$2] = 1 }
    $1 == "reqbr"      { REQBR[$2, $3] = $4; REQBRL[++nreqbr] = $2 SUBSEP $3 }
    $1 == "reqac"      { REQAC[$2, $3] = $4; REQACL[++nreqac] = $2 SUBSEP $3 }
    $1 == "tduc"       { TDUC[$2, $3] = 1 }
    $1 == "tdac"       { TDAC[$2, $3, $4] = 1; TDACL[++ntdac] = $2 SUBSEP $3 SUBSEP $4 SUBSEP $5 }
    $1 == "tdcov"      { TDCOV[++ntdcov] = $2 SUBSEP $3 SUBSEP $4 SUBSEP $5 }
    $1 == "nocov"      { add("[no coverage target] " $2 " : the coverage target of the acceptance criterion (" $3 ") has neither a test design row ID nor a test reference (path::test name)") }
    END {
        # Document pairs: an overall test design for each feature with requirements, and a matching test design for each design document
        for (d in UCDIR) if (lineup == "layered" && !(("test_design", d) in DOC)) add("[missing document] " d " : the requirements have use cases but there is no TEST_DESIGN")
        for (d in DOCS) {
            if (("api_design", d) in DOC && !(("api_test_design", d) in DOC)) add("[missing document] " d " : API_DESIGN has no matching API_TEST_DESIGN")
            if (("screen_design", d) in DOC && !(("screen_test_design", d) in DOC)) add("[missing document] " d " : SCREEN_DESIGN has no matching SCREEN_TEST_DESIGN")
            if (("api_design", d) in DOC && !(("api_design", d, "operations") in CHAP)) add("[unreadable table] " d " : the operations chapter is not found in API_DESIGN")
            if (("screen_design", d) in DOC && !(("screen_design", d, "ui_logic") in CHAP)) add("[unreadable table] " d " : the UI logic chapter is not found in SCREEN_DESIGN")
            if (("test_design", d) in DOC && !(("test_design", d, "use_cases") in CHAP)) add("[unreadable table] " d " : the use cases chapter is not found in TEST_DESIGN")
        }
        # API design: match the operations with the code tables, and check code bands and common codes
        for (i = 1; i <= nop; i++) { split(OPS[i], p, SUBSEP); if (!((p[1], p[2]) in OPT)) add("[unreadable table] " OP[p[1], p[2]] " : operation " p[2] " has no response code table") }
        for (i = 1; i <= ncode; i++) { split(CODES[i], p, SUBSEP); c = p[3]; cm = COMMONOF[CODES[i]]; s = serial(c); bc = band(c) sprintf("%03d", s)
            if (s >= 800) {
                if (!(bc in CC_NAME)) add("[code format] " c " : serials 800-999 are reserved for common codes, but " bc " is not in the common code list (" CODE[CODES[i]] ")")
                else if (cm != CC_NAME[bc]) add("[code format] " c " : the commonCode of common code " bc " is " CC_NAME[bc] " (" CODE[CODES[i]] ")")
            } else if (cm != "") add("[code format] " c " : a feature-specific code (serial 001-799) has commonCode " cm " (" CODE[CODES[i]] ")")
            if (("api_test_design", p[1]) in DOC && !((p[1], "api", "code", p[2] "|" c) in TGT))
                add("[missing test design] " c " : the code of operation " p[2] " (" CODE[CODES[i]] ") has no API_TEST_DESIGN row")
        }
        for (i = 1; i <= ndef; i++) { split(DEFL[i], p, SUBSEP)
            if (p[2] == "TR" && ("api_test_design", p[1]) in DOC && !((p[1], "api", "TR", p[3]) in TGT)) add("[missing test design] " p[3] " : the state transition (" DEFS[DEFL[i]] ") has no API_TEST_DESIGN row")
            if (p[2] ~ /^(validation|event|response)$/ && ("screen_test_design", p[1]) in DOC && !((p[1], "screen", p[2], p[3]) in TGT)) add("[missing test design] " p[3] " : the screen design row (" DEFS[DEFL[i]] ") has no SCREEN_TEST_DESIGN row")
        }
        for (i = 1; i <= nbrd; i++) { split(BRDL[i], p, SUBSEP)
            if (("api_test_design", p[1]) in DOC && !((p[1], "api", "BR", p[2]) in TGT)) add("[missing test design] " p[2] " : the feature rule (" BRD[BRDL[i]] ") has no API_TEST_DESIGN row")
            if (!(BRDL[i] in REQBR)) add("[orphan reference] " p[2] " : the API_DESIGN feature rule (" BRD[BRDL[i]] ") is not in the business rules of the requirements") }
        for (i = 1; i <= nreqbr; i++) { split(REQBRL[i], p, SUBSEP)
            if (("api_design", p[1]) in DOC && !(REQBRL[i] in BRD)) add("[missing design] " p[2] " : the business rule (" REQBR[REQBRL[i]] ") has no feature rule section in API_DESIGN") }
        for (i = 1; i <= nfld; i++) { split(FLDL[i], p, SUBSEP)
            if (("api_test_design", p[1]) in DOC && !((p[1], "api", "FL", p[2]) in TGT)) add("[missing test design] " p[2] " : the other process flow (" FLD[FLDL[i]] ") has no API_TEST_DESIGN row") }
        # Is the target of each test design row in the design documents?
        for (i = 1; i <= ntgt; i++) { split(TGTL[i], p, SUBSEP); d = p[1]; where = p[6] " " p[5]
            if (p[3] == "code") { split(p[4], q, "|"); if (!((d, q[1], q[2]) in CODE)) add("[orphan reference] " q[2] " : the target of the test design row (" where ") is not in the code table of API_DESIGN operation " q[1]) }
            else if (p[3] == "TR") { if (!((d, "TR", p[4]) in DEFS)) add("[orphan reference] " p[4] " : the target of the test design row (" where ") is not in the state transitions of API_DESIGN") }
            else if (p[3] == "BR") { if (!((d, p[4]) in BRD)) add("[orphan reference] " p[4] " : the target of the test design row (" where ") is not in the feature rules of API_DESIGN") }
            else if (p[3] == "FL") { if (!((d, p[4]) in FLD)) add("[orphan reference] " p[4] " : the target of the test design row (" where ") is not in the other process flows of API_DESIGN") }
            else if (!((d, p[3], p[4]) in DEFS)) add("[orphan reference] " p[4] " : the target of the test design row (" where ") is not in SCREEN_DESIGN")
        }
        # Screen design: do the response handling rows (individual, band summary, common code name) receive every code that the called operations can return?
        for (i = 1; i <= ncall; i++) { split(CALLL[i], p, SUBSEP); d = p[1]; o = p[2]
            if (!(o in KNOWNOP)) { if (napi > 0) add("[orphan reference] " o " : the operation called by the screen (" CALL[CALLL[i]] ") is not in the code table of any API_DESIGN"); continue }
            m = split(OPCODES[o], cs, " ")
            for (j = 1; j <= m; j++) { c = cs[j]; if (c == "" || ((d, o, c) in SEEN)) continue; SEEN[d, o, c] = 1
                if ((d, o, c) in RSC) continue
                if ((d, o, band(c)) in RSB) continue
                nmc = ""; for (k in COMMONOF) { split(k, q, SUBSEP); if (q[2] == o && q[3] == c && COMMONOF[k] != "") nmc = COMMONOF[k] }
                if (nmc != "" && (d, o, nmc) in RSN) continue
                add("[unhandled on screen] " c " : no response handling row receives this code, returned by operation " o " that the screen calls (" CALL[CALLL[i]] ")")
            }
        }
        for (i = 1; i <= nrsc; i++) { split(RSCL[i], p, SUBSEP); if ((p[2] in KNOWNOP) && !((p[2], p[3]) in OPCODE)) add("[orphan reference] " p[3] " : operation " p[2] " does not return the code in the response handling row (" RSC[RSCL[i]] ")") }
        for (i = 1; i <= nrsev; i++) { split(RSEV[i], p, SUBSEP); if (!((p[1], "event", p[2]) in DEFS)) add("[orphan reference] " p[2] " : the event in the response handling row (" p[3] ") is not in the event handling table") }
        # Requirements and overall test design: use cases and acceptance criteria, in both directions
        for (i = 1; i <= nrequc; i++) { split(REQUCL[i], p, SUBSEP)
            if (("test_design", p[1]) in DOC && !(REQUCL[i] in TDUC)) add("[missing test design] " p[2] " : the use case (" REQUC[REQUCL[i]] ") is not in the use case table of TEST_DESIGN") }
        for (i = 1; i <= nreqac; i++) { split(REQACL[i], p, SUBSEP); if (!(("test_design", p[1]) in DOC)) continue
            for (k = 1; k <= REQAC[REQACL[i]] + 0; k++) if (!((p[1], p[2], k) in TDAC)) add("[uncovered acceptance criterion] " p[2] " acceptance criterion " k " : no row in the acceptance criteria coverage table of TEST_DESIGN (" REQUC[p[1], p[2]] ")") }
        for (i = 1; i <= ntdac; i++) { split(TDACL[i], p, SUBSEP)
            if (!((p[1], p[2]) in REQUC)) add("[orphan reference] " p[2] " : the use case of the acceptance criterion row (" p[4] ") is not in the requirements")
            else if (p[3] + 0 < 1 || p[3] + 0 > REQAC[p[1], p[2]] + 0) add("[orphan reference] " p[2] " acceptance criterion " p[3] " : the number of acceptance criteria in the requirements is " (REQAC[p[1], p[2]] + 0) " (" p[4] ")") }
        for (i = 1; i <= ntdcov; i++) { split(TDCOV[i], p, SUBSEP)
            if (!((p[1], p[2], p[3]) in DEFS)) add("[orphan reference] " p[3] " : the row named as the coverage target of the acceptance criterion (" p[4] ") is not in the test design") }
        for (i = 1; i <= ng; i++) print G[i]
    }
    ' "$TABLE_FACTS"
}

# Response code format (feature code: response_codes.feature_code_pattern), and existence of the paths in test references
check_codes_and_refs() {
    awk -F'\t' '$1 == "code" { print $4 "\t" $6 }' "$TABLE_FACTS" | while IFS=$'\t' read -r c l; do
        printf '%s\n' "$c" | grep -qE "^(${FEATURE_CODE_RE})-[019][0-9]{3}\$" ||
            echo "[code format] $c : not in the form <feature code>-<band 0/1/9><3-digit serial>, or the feature code does not match response_codes.feature_code_pattern ($l)"
        case "$c" in *-?000) echo "[code format] $c : serial 000 is not used ($l)" ;; esac
    done
    awk -F'\t' '$1 == "tref" { print $2 "\t" $3 }' "$TABLE_FACTS" | while IFS=$'\t' read -r l p; do
        p=${p#./}
        [ -e "$ROOT/$p" ] || echo "[broken test reference] $p : the file of the test reference does not exist ($l)"
    done
}

TABLE_GAPS=""
if [ -z "$TABLES_STATUS" ]; then
    TABLE_GAPS=$( { check_tables; check_codes_and_refs; } | LC_ALL=C sort -u)
fi

# ---------------------------------------------------------------------------
# Output helper (for the reverse modes): all linked locations of an ID
# ---------------------------------------------------------------------------
print_links() {  # $1=id
    local id="$1"
    awk -F'\t' -v id="$id" '
        $1==id { locs[$2]=locs[$2] (locs[$2]?", ":"") $3 }
        END {
            split("req design contract plan test impl", order, " ")
            label["req"]="requirements"; label["design"]="technical design"; label["contract"]="contract"; label["plan"]="test plan"
            label["test"]="tests"; label["impl"]="implementation"
            for (i=1;i<=6;i++) { k=order[i]
                if (k == "contract" && !locs[k]) continue
                printf "    - %-10s : %s\n", label[k], (locs[k] ? locs[k] : "(none)")
            }
        }
    ' "$RECORDS"
}

# Where an ID (response code, use case, and so on) appears in the design document tables (for --impact)
table_locations() {  # $1=id
    [ -s "$TABLE_FACTS" ] || return 0
    awk -F'\t' -v id="$1" '
        function put(label, l) { if (!((label, l) in seen)) { seen[label, l] = 1; out[label] = out[label] (out[label] ? ", " : "") l } }
        $1 == "code"   && $4 == id { put("API design code table", $6) }
        $1 == "rscode" && $4 == id { put("screen design response handling", $5) }
        $1 == "tgt"    && ($5 == id || $5 ~ ("[|]" id "$")) { put("test design row", $7) }
        $1 == "tduc"   && $3 == id { put("overall test design", $4) }
        $1 == "tdac"   && $3 == id { put("overall test design", $5) }
        END { n = split("API design code table|screen design response handling|test design row|overall test design", o, "|")
              for (i = 1; i <= n; i++) if (o[i] in out) printf "    - %s : %s\n", o[i], out[o[i]] }
    ' "$TABLE_FACTS"
}

# ---------------------------------------------------------------------------
# Reverse: --impact
# ---------------------------------------------------------------------------
if [ "$MODE" = "impact" ]; then
    echo "=========================================="
    echo "Traceability impact (--impact)"
    echo "=========================================="
    BLOCKING=0
    [ "${#ARGS[@]}" -eq 0 ] && { echo ""; echo "No ID was given"; exit 0; }
    for id in "${ARGS[@]}"; do
        echo ""
        echo "▶ $id"
        TABLE_LOCS=$(table_locations "$id")
        if ! grep -q "^$id	" "$RECORDS" && [ -z "$TABLE_LOCS" ]; then
            echo "    ⚠ This ID does not exist in any layer (it may be undefined or a typo)"
            [ "$ENFORCE" = "block" ] && BLOCKING=$((BLOCKING+1))
            continue
        fi
        grep -q "^$id	" "$RECORDS" && print_links "$id"
        [ -n "$TABLE_LOCS" ] && printf '%s\n' "$TABLE_LOCS"
    done
    echo ""
    [ "$ENFORCE" = "block" ] && [ "$BLOCKING" -gt 0 ] && exit 2
    exit 0
fi

# ---------------------------------------------------------------------------
# Reverse: --changed
# ---------------------------------------------------------------------------
if [ "$MODE" = "changed" ]; then
    echo "=========================================="
    echo "Impact of test/implementation changes (--changed)"
    echo "=========================================="
    is_in_set() { printf '%s\n' "$2" | grep -qxF "$1"; }
    UNTRACKED=()
    CHANGED_CONTRACTS=()
    IMPACT_IDS=""
    [ "${#ARGS[@]}" -eq 0 ] && { echo ""; echo "No changed files were given"; exit 0; }
    for raw in "${ARGS[@]}"; do
        f=${raw#./}
        is_in_set "$f" "$CONTRACT_FILES" && CHANGED_CONTRACTS+=("$f")
        ids=$(grep -F "	$f:" "$RECORDS" 2>/dev/null | cut -f1 | LC_ALL=C sort -u)
        if [ -n "$ids" ]; then
            IMPACT_IDS="$IMPACT_IDS
$ids"
        else
            # A test or implementation file without an ID is an "untraceable change"
            if is_in_set "$f" "$TEST_FILES" || is_in_set "$f" "$IMPL_FILES"; then
                UNTRACKED+=("$f")
            fi
        fi
    done

    UNIQ_IDS=$(printf '%s\n' "$IMPACT_IDS" | grep -vE '^$' | LC_ALL=C sort -u)
    if [ -n "$UNIQ_IDS" ]; then
        echo ""
        echo "## IDs linked to the changes, and their impact"
        while IFS= read -r id; do
            [ -z "$id" ] && continue
            echo ""
            echo "▶ $id"
            print_links "$id"
        done <<< "$UNIQ_IDS"
    else
        echo ""
        echo "No IDs are linked to the changed files"
    fi

    if [ "${#CHANGED_CONTRACTS[@]}" -gt 0 ]; then
        echo ""
        echo "## Changes to contract code (treated as Spec changes)"
        for f in "${CHANGED_CONTRACTS[@]}"; do
            echo "    ▷ $f : review it as a Spec and check that it matches the requirements"
        done
    fi

    BLOCKING=0
    if [ "${#UNTRACKED[@]}" -gt 0 ]; then
        echo ""
        echo "## Untraceable changes (tests/implementation not linked to any ID)"
        for f in "${UNTRACKED[@]}"; do
            echo "    ✗ $f : no ID tag or annotation, so it cannot be traced to a requirement"
        done
        [ "$ENFORCE" = "block" ] && BLOCKING=${#UNTRACKED[@]}
    fi
    echo ""
    [ "$BLOCKING" -gt 0 ] && exit 2
    exit 0
fi

# ---------------------------------------------------------------------------
# Forward: traceability matrix and gaps
# ---------------------------------------------------------------------------
REPORT=$(awk -F'\t' -v ucp="$UCP" -v flp="$FLP" -v acp="$ACP" -v req_impl="$REQ_IMPL" '
function has(layer, id) { return ((layer SUBSEP id) in seen) }
function startsWith(s, p) { return substr(s, 1, length(p)+1) == (p "-") }
function isort(a, n,   i, j, key) {
    for (i=2; i<=n; i++) { key=a[i]; j=i-1
        while (j>=1 && a[j] > key) { a[j+1]=a[j]; j-- }
        a[j+1]=key }
}
{
    id=$1; layer=$2; loc=$3
    seen[layer, id]=1
    locs[layer, id]=locs[layer, id] (locs[layer, id] ? ", " : "") loc
    allids[id]=1
    if (layer=="req"    && startsWith(id, ucp)) { if (decl_uc[id]++ == 0) ucl[++nuc]=id; else dup_uc[id]=1 }
    if (layer=="design" && startsWith(id, flp)) { if (decl_fl[id]++ == 0) fll[++nfl]=id; else dup_fl[id]=1 }
}
END {
    ng=0; nw=0; nblock=0
    print "## Traceability matrix"
    print ""
    print "| ID | type | design | test plan | tests | implementation | contract |"
    print "| --- | --- | :---: | :---: | :---: | :---: | :---: |"

    isort(ucl, nuc)
    for (i=1;i<=nuc;i++) { id=ucl[i]
        d = has("design",id) ? "✅" : "❌"
        p = has("plan",id)   ? "✅" : "❌"
        t = has("test",id)   ? "✅" : "❌"
        if (has("impl",id))        im="✅"
        else if (req_impl=="true") im="❌"
        else                       im="–"
        c = has("contract",id) ? "✅" : "–"
        printf "| %s | UC | %s | %s | %s | %s | %s |\n", id, d, p, t, im, c
        if (!has("design",id)) { gaps[++ng]="[missing design] " id " : in REQUIREMENTS(" locs["req",id] ") but not referenced in a design document (TECH_DESIGN / API_DESIGN / SCREEN_DESIGN)"; nblock++ }
        if (!has("plan",id))   { gaps[++ng]="[missing test plan] " id " : the test plan (TEST_PLAN / TEST_DESIGN) does not mention this ID"; nblock++ }
        if (!has("test",id))   { gaps[++ng]="[missing test implementation] " id " : no test has this ID"; nblock++ }
        if (!has("impl",id)) {
            if (req_impl=="true") { gaps[++ng]="[missing implementation] " id " : no implementation has the @stdd annotation"; nblock++ }
            else                  { warns[++nw]="[unannotated implementation] " id " : no @stdd annotation (optional; covered through tests)" }
        }
    }

    isort(fll, nfl)
    for (i=1;i<=nfl;i++) { id=fll[i]
        p = has("plan",id) ? "✅" : "❌"
        t = has("test",id) ? "✅" : "❌"
        if (has("impl",id))        im="✅"
        else if (req_impl=="true") im="❌"
        else                       im="–"
        c = has("contract",id) ? "✅" : "–"
        printf "| %s | FL | – | %s | %s | %s | %s |\n", id, p, t, im, c
        if (!has("plan",id)) { gaps[++ng]="[missing test plan] " id " : the test plan (TEST_PLAN §2 / API_TEST_DESIGN) does not mention this process flow"; nblock++ }
        if (!has("test",id)) { gaps[++ng]="[missing test implementation] " id " : no test has this ID"; nblock++ }
    }

    # Orphan references: references to undeclared IDs
    for (id in allids) {
        if (startsWith(id, ucp) && !(id in decl_uc)) {
            src=""
            if (has("design",id)) src=src "design(" locs["design",id] ") "
            if (has("contract",id)) src=src "contract(" locs["contract",id] ") "
            if (has("plan",id))   src=src "test-plan(" locs["plan",id] ") "
            if (has("test",id))   src=src "test(" locs["test",id] ") "
            if (has("impl",id))   src=src "impl(" locs["impl",id] ") "
            gaps[++ng]="[orphan reference] " id " : refers to a UC not declared in REQUIREMENTS → " src; nblock++
        }
        if (startsWith(id, flp) && !(id in decl_fl)) {
            src=""
            if (has("contract",id)) src=src "contract(" locs["contract",id] ") "
            if (has("plan",id)) src=src "test-plan(" locs["plan",id] ") "
            if (has("test",id)) src=src "test(" locs["test",id] ") "
            if (has("impl",id)) src=src "impl(" locs["impl",id] ") "
            gaps[++ng]="[orphan reference] " id " : refers to an FL not declared in a design document (TECH_DESIGN §4.2 / API_DESIGN chapter 4) → " src; nblock++
        }
    }

    # Duplicate ID declarations
    for (id in dup_uc) { gaps[++ng]="[duplicate ID] " id " : the same UC is declared more than once in REQUIREMENTS (" locs["req",id] ")"; nblock++ }
    for (id in dup_fl) { gaps[++ng]="[duplicate ID] " id " : the same FL is declared more than once in the design documents (" locs["design",id] ")"; nblock++ }

    isort(gaps, ng)
    isort(warns, nw)

    print ""
    if (ng==0 && nw==0) {
        print "## Gaps: none ✅"
    } else {
        if (ng>0) { print "## Gaps (" ng ")"; for (i=1;i<=ng;i++) print "  ✗ " gaps[i] }
        if (nw>0) { print ""; print "## Warnings (" nw ", non-blocking)"; for (i=1;i<=nw;i++) print "  ⚠ " warns[i] }
    }
    print ""
    print "__BLOCKING__ " nblock
}
' "$RECORDS")

BLOCKING=$(printf '%s\n' "$REPORT" | sed -n 's/^__BLOCKING__ //p')
BLOCKING=${BLOCKING:-0}

# Result of the design document table cross-check (layered). Shows the number of targets, so that "no gaps" is not shown when there are 0
TABLE_REPORT=""
if [ "$TABLES_STATUS" != "single" ]; then
    if [ -n "$TABLES_STATUS" ]; then
        TABLE_REPORT="## Design document table cross-check: not performed ($TABLES_STATUS)"
    else
        COUNTS=$(awk -F'\t' '$1 == "doc" { n[$2]++ } $1 == "code" { c++ } $1 == "def" { d++ }
            END { printf "requirements %d, API design %d, screen design %d, test design %d / codes %d, row IDs %d",
                  n["requirements"], n["api_design"], n["screen_design"], n["api_test_design"] + n["screen_test_design"] + n["test_design"], c, d }' "$TABLE_FACTS")
        NT=$(printf '%s' "$TABLE_GAPS" | grep -c .)
        if [ "$N_LAYERED" -eq 0 ]; then
            TABLE_REPORT="## Design document table cross-check: 0 target documents (docs.lineup=layered, but API_DESIGN / SCREEN_DESIGN / test design documents were not found)"
        elif [ "$NT" -eq 0 ]; then
            TABLE_REPORT="## Design document table cross-check ($COUNTS): no gaps ✅"
        else
            TABLE_REPORT="## Design document table cross-check ($COUNTS): gaps: $NT
$(printf '%s\n' "$TABLE_GAPS" | sed 's/^/  ✗ /')"
            BLOCKING=$((BLOCKING + NT))
        fi
    fi
fi

# SSoT locations: a "**SSoT**: `<path>`" line in a design document (*.md) that points to a missing file is a gap
SSOT_GAPS=$(printf '%s\n' "$ALL_FILES" | grep '\.md$' | while IFS= read -r f; do
    grep -nE '^(>[[:space:]]*)?\*\*SSoT\*\*:' "$ROOT/$f" 2>/dev/null | while IFS= read -r m; do
        line=${m%%:*}
        printf '%s\n' "${m#*:}" | grep -oE '`[^`]+`' | tr -d '`' | while IFS= read -r p; do
            p=${p#./}
            printf '%s' "$p" | grep -q '[[<]' && continue
            [ -e "$ROOT/$p" ] || echo "[broken SSoT reference] $p : the file named as the SSoT does not exist ($f:$line)"
        done
    done
done | LC_ALL=C sort -u)
SSOT_REPORT=""
if [ -n "$SSOT_GAPS" ]; then
    NS=$(printf '%s\n' "$SSOT_GAPS" | grep -c .)
    SSOT_REPORT="## SSoT locations: gaps: $NS
$(printf '%s\n' "$SSOT_GAPS" | sed 's/^/  ✗ /')"
    BLOCKING=$((BLOCKING + NS))
fi

echo "=========================================="
echo "Traceability audit (enforce=${ENFORCE})"
echo "=========================================="
printf '%s\n' "$REPORT" | grep -v '^__BLOCKING__'
[ -n "$TABLE_REPORT" ] && { printf '%s\n' "$TABLE_REPORT"; echo ""; }
[ -n "$SSOT_REPORT" ] && { printf '%s\n' "$SSOT_REPORT"; echo ""; }

if [ "$ENFORCE" = "block" ] && [ "$BLOCKING" -gt 0 ]; then
    echo "✗ Gaps: $BLOCKING (enforce=block). Stopping."
    exit 2
fi
if [ "$BLOCKING" -gt 0 ]; then
    echo "⚠ Gaps: $BLOCKING (not blocking because enforce=$ENFORCE)."
fi
exit 0
