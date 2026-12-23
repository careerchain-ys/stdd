#!/bin/bash
# PreToolUse Hook: 実装ファイルの編集前に STDD の「Spec → テスト → 実装」順序を促す。
# 登録: Claude は Edit / Write / MultiEdit（settings.json）、Codex は apply_patch|Edit|Write（.codex/hooks.json）。
#
# 役割（Poka-Yoke）:
#   ad-hoc な「この実装を直して」等の指示でスキルを介さず実装ファイルを編集しようと
#   したとき、まず Spec / テストの更新を検討するようリマインドする。既定は非ブロッキング。
#
# このフックは下流プロジェクト固有の値をハードコードせず、リポジトリルートの
# .stdd.config.yml を実行時に読み取って動作する（設定駆動）。
#   - apps[].path                  : 実装ファイルとみなすディレクトリ（"." はリポジトリ全体）
#   - docs.layout.requirements     : Spec の配置（{{ より前の固定 prefix を Spec 領域とみなす）
#   - workflow.enforce_spec_first  : off | warn(既定) | block
#   - project.primary_branch       : block 判定でブランチ差分を比較する基準
#   - traceability.contract.{declaration,marker,globs} : contract のコードの宣言（既定は注釈 @stdd-contract）。
#                                    contract のコードは Spec として扱い、実装とはみなさない
#
# 入力（PreToolUse stdin JSON）:
#   - Claude: tool_input.file_path（単一ファイル）
#   - Codex : apply_patch は file_path を持たず tool_input.command にパッチ本文を載せる。
#             パッチの "*** (Add|Update|Delete) File: <path>" から編集対象を抽出する（複数可）。
# 出力（stdout JSON）は Claude / Codex 共通（hookSpecificOutput.permissionDecision / additionalContext）。
#
# 分類で Spec / テスト / docs / .claude / 設定・ロックファイルは免除（無言で許可）する。
# contract のコードは Spec の変更として許可し、要件との一致を確かめるよう文脈に注入する。
# 設定が無い / フックが失敗する場合はブロックせずスキップする（フェイルオープン）。
# 詳細な記述規約は docs/config-driven-authoring.md を参照。

hook_input=$(cat)

# 編集対象ファイルを取得する（Claude=file_path / Codex=apply_patch のパッチ本文）。
FILE_PATH=$(printf '%s' "$hook_input" | jq -r '.tool_input.file_path // empty' 2>/dev/null)
if [ -n "$FILE_PATH" ]; then
    FILES_RAW="$FILE_PATH"
else
    CMD=$(printf '%s' "$hook_input" | jq -r '.tool_input.command // empty' 2>/dev/null)
    FILES_RAW=$(printf '%s\n' "$CMD" | sed -n -E 's/^\*\*\* (Add|Update|Delete) File: (.+)$/\2/p')
fi
[ -z "$FILES_RAW" ] && exit 0

ROOT_DIR=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
CONFIG="$ROOT_DIR/.stdd.config.yml"
[ -f "$CONFIG" ] || exit 0

# 1 パスをリポジトリルート相対へ正規化
normalize_rel() {
    case "$1" in
        "$ROOT_DIR"/*) printf '%s' "${1#"$ROOT_DIR"/}" ;;
        ./*)           printf '%s' "${1#./}" ;;
        *)             printf '%s' "$1" ;;
    esac
}

# --- .stdd.config.yml パーサ（外部依存なし。pre-push-check.sh と同じ流儀） ---

# 指定セクション直下のスカラー値を取得: $1=section, $2=key
yaml_scalar() {
    awk -v sec="$1:" -v k="$2:" '
        /^[^[:space:]]/ { insec = ($1 == sec) }
        insec && $1 == k {
            sub(/^[[:space:]]*[^:]*:[[:space:]]*/, "", $0)
            print $0
            exit
        }
    ' "$CONFIG"
}

# apps[] の path を 1 行ずつ取得
yaml_apps_paths() {
    awk '
        /^[^[:space:]]/ { inapps = ($1 == "apps:") }
        inapps && $1 == "path:" {
            sub(/^[[:space:]]*path:[[:space:]]*/, "", $0)
            print $0
        }
    ' "$CONFIG"
}

# docs.layout.requirements の値（ネストキー。最初の requirements: 行を採用）
yaml_requirements() {
    awk '$1 == "requirements:" {
        sub(/^[[:space:]]*requirements:[[:space:]]*/, "", $0)
        print $0
        exit
    }' "$CONFIG"
}

strip_quotes() {
    local v="$1"
    v="${v%\"}"; v="${v#\"}"
    v="${v%\'}"; v="${v#\'}"
    printf '%s' "$v"
}

# traceability.contract.<key> のスカラー値 / globs の項目
contract_block() {
    awk '
        /^[^[:space:]]/ { intr = ($1 == "traceability:"); inc = 0; next }
        intr && $1 == "contract:" { inc = 1; match($0, /^ */); cind = RLENGTH; next }
        intr && inc {
            if ($0 ~ /^[[:space:]]*(#.*)?$/) next
            match($0, /^ */); if (RLENGTH <= cind) { inc = 0; next }
            print
        }
    ' "$CONFIG"
}
CONTRACT_BLOCK=$(contract_block)
contract_scalar() {
    printf '%s\n' "$CONTRACT_BLOCK" | awk -v k="$1:" '$1 == k { sub(/^[[:space:]]*[^:]*:[[:space:]]*/, ""); print; exit }'
}
CONTRACT_GLOBS=$(printf '%s\n' "$CONTRACT_BLOCK" | awk '
    $1 == "globs:" { inl = 1; next }
    inl && $1 == "-" { print $2; next }
    inl && $1 != "-" { inl = 0 }
')

# docs.layout.requirements の {{ より前の固定 prefix を Spec 領域として導出
REQ_TPL=$(strip_quotes "$(yaml_requirements)")
SPEC_PREFIX="${REQ_TPL%%\{\{*}"

CONTRACT_DECL=$(strip_quotes "$(contract_scalar declaration)"); CONTRACT_DECL=${CONTRACT_DECL:-annotation}
CONTRACT_MARK=$(strip_quotes "$(contract_scalar marker)");      CONTRACT_MARK=${CONTRACT_MARK:-@stdd-contract}
# 書き込む内容（Write の content / Edit の new_string）。新しく作る contract のコードのマーカーを読む
NEW_TEXT=$(printf '%s' "$hook_input" | jq -r '[.tool_input.content, .tool_input.new_string] | map(select(. != null)) | join("\n")' 2>/dev/null)

# --- パス分類 ---

is_contract() {
    local rel="$1" g
    case "$rel" in *.md) return 1 ;; esac
    if [ "$CONTRACT_DECL" = "annotation" ] || [ "$CONTRACT_DECL" = "both" ]; then
        grep -qF -- "$CONTRACT_MARK" "$ROOT_DIR/$rel" 2>/dev/null && return 0
        [ "$rel" = "$FIRST_REL" ] && printf '%s' "$NEW_TEXT" | grep -qF -- "$CONTRACT_MARK" && return 0
    fi
    if [ "$CONTRACT_DECL" = "glob" ] || [ "$CONTRACT_DECL" = "both" ]; then
        while IFS= read -r g; do
            g=$(strip_quotes "$g"); [ -z "$g" ] && continue
            # shellcheck disable=SC2053
            [[ "$rel" == $g ]] && return 0
        done <<GLOBS
$CONTRACT_GLOBS
GLOBS
    fi
    return 1
}

is_spec() {
    local rel="$1" base
    base=$(basename "$rel")
    case "$base" in
        REQUIREMENTS.md|TECH_DESIGN.md|TEST_PLAN.md|ARCHITECTURE.md|TABLE_DEFINITION.md|API_SPEC.md|DESIGN.md) return 0 ;;
        API_DESIGN.md|SCREEN_DESIGN.md|API_TEST_DESIGN.md|SCREEN_TEST_DESIGN.md|TEST_DESIGN.md) return 0 ;;
    esac
    case "$rel" in
        docs/*|*/docs/*) return 0 ;;
    esac
    if [ -n "$SPEC_PREFIX" ] && [ "$SPEC_PREFIX" != "$REQ_TPL" ]; then
        case "$rel" in
            "$SPEC_PREFIX"*) return 0 ;;
        esac
    fi
    return 1
}

is_test() {
    local rel="$1" base
    base=$(basename "$rel")
    case "$base" in
        *.test.*|*.spec.*|*_test.*|*_spec.*) return 0 ;;
    esac
    case "/$rel/" in
        */__tests__/*|*/__mocks__/*|*/tests/*|*/test/*|*/e2e/*|*/spec/*) return 0 ;;
    esac
    return 1
}

is_excluded() {
    local rel="$1" base
    base=$(basename "$rel")
    case "$rel" in
        .claude/*|*/.claude/*|.git/*|*/.git/*|node_modules/*|*/node_modules/*) return 0 ;;
        dist/*|*/dist/*|build/*|*/build/*|coverage/*|*/coverage/*|.next/*|*/.next/*) return 0 ;;
    esac
    case "$base" in
        .env*|*.lock) return 0 ;;
        *.md|*.txt|*.json|*.yml|*.yaml|*.toml|*.ini) return 0 ;;
        *.css|*.scss|*.sass|*.less|*.svg|*.png|*.jpg|*.jpeg|*.gif|*.ico|*.webp) return 0 ;;
    esac
    return 1
}

APPS_PATHS=$(yaml_apps_paths)
[ -z "$APPS_PATHS" ] && APPS_PATHS="."

in_apps() {
    local rel="$1" p
    while IFS= read -r raw; do
        [ -z "$raw" ] && continue
        p=$(strip_quotes "$raw")
        [ -z "$p" ] && continue
        [ "$p" = "." ] && return 0
        p="${p%/}"
        case "$rel" in
            "$p"/*) return 0 ;;
        esac
    done <<EOF
$APPS_PATHS
EOF
    return 1
}

# 編集対象のうち「apps 配下の実装ファイル（Spec/テスト/除外でない）」を 1 つ探す。
# 該当が無ければ（Spec/テスト/除外/apps 外のみ）無言で許可する。
REL=""
CONTRACT_REL=""
FIRST_REL=$(normalize_rel "$(printf '%s\n' "$FILES_RAW" | head -1)")
while IFS= read -r cand; do
    [ -z "$cand" ] && continue
    rel=$(normalize_rel "$cand")
    is_spec "$rel" && continue
    if is_contract "$rel"; then CONTRACT_REL=${CONTRACT_REL:-$rel}; continue; fi
    is_test "$rel" && continue
    is_excluded "$rel" && continue
    in_apps "$rel" || continue
    REL="$rel"
    break
done <<EOF
$FILES_RAW
EOF
MODE=$(strip_quotes "$(yaml_scalar workflow enforce_spec_first)")
MODE=${MODE:-warn}

# contract のコードだけを編集する: Spec の変更として許可し、要件との一致を確かめるよう促す
if [ -z "$REL" ]; then
    [ -z "$CONTRACT_REL" ] && exit 0
    [ "$MODE" = "off" ] && exit 0
    CONTRACT_NOTE="STDD reminder: you are about to edit contract code ($CONTRACT_REL). \
Contract code is treated as Spec. If the What (business rules, combinations) changes, update the requirements first (acceptance criteria and decision tables in REQUIREMENTS), \
then review, as Spec, whether the requirements and the contract code match (methodology §3.5)."
    jq -n --arg r "$CONTRACT_NOTE" \
        '{hookSpecificOutput:{hookEventName:"PreToolUse",additionalContext:$r}}'
    exit 0
fi

# --- 実装ファイル編集と判定。enforce_spec_first に従う ---

[ "$MODE" = "off" ] && exit 0

REMINDER="STDD reminder: you are about to edit an implementation file ($REL). \
If this change alters specified behavior, do not start with the implementation. Update the Spec \
(docs.layout in .stdd.config.yml) and the tests first (Spec → test → implementation). \
If it is a refactoring, formatting, or configuration change that keeps behavior the same, you can go ahead. \
You can delegate full feature work to the auto-implement skill, and Spec updates to the documenting-requirements (requirements) or documenting-tech-specs (technical design) skill."

if [ "$MODE" = "block" ]; then
    PRIMARY_BRANCH=$(strip_quotes "$(yaml_scalar project primary_branch)")
    PRIMARY_BRANCH=${PRIMARY_BRANCH:-main}

    branch_has_spec_or_test() {
        local base files f
        base=$(git merge-base HEAD "origin/$PRIMARY_BRANCH" 2>/dev/null || true)
        files=""
        [ -n "$base" ] && files=$(git diff --name-only "$base"...HEAD 2>/dev/null)
        files="$files
$(git diff --name-only 2>/dev/null)
$(git diff --name-only --cached 2>/dev/null)"
        while IFS= read -r f; do
            [ -z "$f" ] && continue
            if is_spec "$f" || is_test "$f" || is_contract "$f"; then return 0; fi
        done <<EOF
$files
EOF
        return 1
    }

    # ブランチに既に Spec / テストの変更があれば spec-first 充足とみなして許可
    if branch_has_spec_or_test; then
        exit 0
    fi

    DENY="STDD enforce_spec_first=block: this branch has no Spec or test changes yet. \
$REMINDER"
    jq -n --arg r "$DENY" \
        '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:$r}}'
    exit 0
fi

# warn（既定）: 非ブロッキングのリマインドを文脈に注入
jq -n --arg r "$REMINDER" \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",additionalContext:$r}}'
exit 0
