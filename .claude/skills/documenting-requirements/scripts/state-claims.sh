#!/bin/bash
# state-claims.sh — Find statements that assert the status or count of other documents (copied facts).
#
# Usage:
#   state-claims.sh [--root <dir>] [<file or directory>...]
#       Without paths, checks every Spec document listed in docs.layout of .stdd.config.yml.
#       Prints each match as "path:line: sentence" and exits 1. Exits 0 if there are none.
#
# It reports only sentences that contain both of the following.
#   (a) a count phrase … number + artifact noun ("3 screens"), or noun + number + Japanese counter ("画面 3 件")
#   (b) a status word  … a word that asserts the current status, such as "not yet created" or "already implemented"
# Sentences with only one of them are not reported. They would cause many false positives, such as statements about
# data ("when there are 0 rows") and heading numbers. So a pass does not prove that there are no copied facts. Review the rest by reading.
#
# Not checked: code blocks (fenced with ```), heading lines, and everything after a change history heading
# (a heading that contains "更新履歴" or "Change history"). Inline code (`...`) is checked.
#
# docs.state_claims in .stdd.config.yml overrides the vocabulary (each list you write replaces the default list).
#   nouns: list of artifact nouns
#   words: list of status words
# The default is chosen by project.language (ja / en; ja if omitted). The rule is defined in packages/core/docs/spec-revision.md §6.
#
# Requires: bash 3.2 or later, awk, find, grep.

set -u

ROOT=""
PATHS=()
while [ $# -gt 0 ]; do
    case "$1" in
        --root) ROOT="${2:-}"; shift 2 ;;
        --help|-h) sed -n '2,23p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) PATHS+=("$1"); shift ;;
    esac
done

[ -n "$ROOT" ] || ROOT=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
CONFIG="$ROOT/.stdd.config.yml"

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
language() {
    [ -f "$CONFIG" ] || { echo ja; return; }
    local v
    v=$(awk '
        /^[^[:space:]#]/ { insec = ($1 == "project:"); next }
        insec && $1 == "language:" { sub(/^[[:space:]]*[^:]*:[[:space:]]*/, ""); print; exit }
    ' "$CONFIG")
    v=$(unquote "$v")
    echo "${v:-ja}"
}
# Print the list in docs.state_claims.<key> (both the [a, b] form and the - a form), one word per line
claims_list() {
    [ -f "$CONFIG" ] || return 0
    awk -v k="$1:" '
        function emit(s) { gsub(/^[[:space:]]+|[[:space:]]+$/, "", s); gsub(/^["\047]|["\047]$/, "", s); if (s != "") print s }
        /^[^[:space:]#]/ { indocs = ($1 == "docs:"); insc = 0; inkey = 0; next }
        !indocs { next }
        /^  [^[:space:]#]/ { insc = ($1 == "state_claims:"); inkey = 0; next }
        !insc { next }
        /^    [^[:space:]#-]/ {
            inkey = ($1 == k)
            if (inkey) {
                v = $0; sub(/^[[:space:]]*[^:]*:[[:space:]]*/, "", v)
                if (v ~ /^\[/) { sub(/^\[/, "", v); sub(/\].*$/, "", v); n = split(v, a, ","); for (i = 1; i <= n; i++) emit(a[i]); inkey = 0 }
            }
            next
        }
        inkey && /^[[:space:]]*-[[:space:]]/ { v = $0; sub(/^[[:space:]]*-[[:space:]]*/, "", v); sub(/[[:space:]]#.*$/, "", v); emit(v) }
    ' "$CONFIG"
}
layout_templates() {
    [ -f "$CONFIG" ] || return 0
    awk '
        /^[^[:space:]#]/ { indocs = ($1 == "docs:"); inlayout = 0; next }
        indocs && /^  [^[:space:]#]/ { inlayout = ($1 == "layout:"); next }
        indocs && inlayout && /^    [^[:space:]#]/ && $1 != "plan:" && $1 != "wireframes:" {
            v = $0; sub(/^[[:space:]]*[^:]*:[[:space:]]*/, "", v); gsub(/["\047]/, "", v); sub(/[[:space:]]#.*$/, "", v); print v
        }
    ' "$CONFIG"
}

LANG_CODE=$(language)
NOUNS=$(claims_list nouns)
WORDS=$(claims_list words)
if [ -z "$NOUNS" ]; then
    if [ "$LANG_CODE" = "en" ]; then
        NOUNS=$(printf '%s\n' features screens endpoints operations tables documents specs files tests "use cases" skills agents rules)
    else
        NOUNS=$(printf '%s\n' 機能 画面 API 操作 エンドポイント テーブル 文書 設計書 ファイル テスト ユースケース skill agent 規約)
    fi
fi
if [ -z "$WORDS" ]; then
    if [ "$LANG_CODE" = "en" ]; then
        WORDS=$(printf '%s\n' "not yet created" "not yet implemented" "already created" "already implemented" "currently" "so far")
    else
        WORDS=$(printf '%s\n' 未作成 作成済み 未実装 実装済み 未対応 対応済み 未着手 まだ無い まだない 現時点で 現在は)
    fi
fi

# Files to check
collect() {
    local p pat
    if [ ${#PATHS[@]} -gt 0 ]; then
        for p in "${PATHS[@]}"; do
            if [ "${p#/}" = "$p" ]; then p="$ROOT/$p"; fi
            if [ -d "$p" ]; then find "$p" -type f -name '*.md' -not -path '*/node_modules/*' -not -path '*/.git/*'
            elif [ -f "$p" ]; then echo "$p"; fi
        done
    else
        layout_templates | while IFS= read -r p; do
            [ -n "$p" ] || continue
            pat=$(printf '%s' "$p" | sed 's/{{[^}]*}}/*/g')
            find "$ROOT" -path "$ROOT/$pat" -type f 2>/dev/null
        done
    fi
}
FILES=$(collect | sed '/^$/d' | sort -u)
if [ -z "$FILES" ]; then
    echo "state-claims: no documents to check"
    exit 0
fi

# Escape regular expression special characters and join with |
alt() { printf '%s\n' "$1" | sed '/^$/d; s/[][\.*^$+?(){}|/]/\\&/g' | paste -sd'|' -; }
NOUN_RE=$(alt "$NOUNS")
WORD_RE=$(alt "$WORDS")

FOUND=0
COUNT=0
while IFS= read -r f; do
    out=$(awk -v nre="$NOUN_RE" -v wre="$WORD_RE" -v en="$([ "$LANG_CODE" = en ] && echo 1 || echo 0)" '
        BEGIN {
            c1 = "[0-9]+[[:space:]]*(" nre ")"
            c2 = "(" nre ")[[:space:]]*[0-9]+[[:space:]]*(件|本|つ|個|種類)"
        }
        /^[[:space:]]*(```|~~~)/ { infence = !infence; next }
        infence { next }
        /^#/ { if ($0 ~ /更新履歴|[Cc]hange history/) stop = 1; next }
        stop { next }
        {
            line = $0
            if (en) gsub(/\. /, ".\n", line); else gsub(/。/, "。\n", line)
            n = split(line, s, "\n")
            for (i = 1; i <= n; i++) {
                if ((s[i] ~ c1 || s[i] ~ c2) && s[i] ~ ("(" wre ")")) {
                    t = s[i]; gsub(/^[[:space:]]+/, "", t)
                    print NR ": " t
                }
            }
        }
    ' "$f")
    if [ -n "$out" ]; then
        FOUND=1
        rel="${f#"$ROOT"/}"
        printf '%s\n' "$out" | sed "s|^|$rel:|"
        COUNT=$((COUNT + $(printf '%s\n' "$out" | wc -l | tr -d ' ')))
    fi
done <<EOF
$FILES
EOF

if [ "$FOUND" -eq 1 ]; then
    echo "state-claims NG: found $COUNT statement(s) that assert the status or count of other documents (copied facts). Rewrite them to refer to the source of truth" >&2
    exit 1
fi
echo "state-claims OK: checked $(printf '%s\n' "$FILES" | wc -l | tr -d ' ') document(s)"
exit 0
