#!/bin/bash
# PreToolUse Hook: prompts for the STDD order "Spec → test → implementation" before an implementation file is edited.
# Registered for: Claude: Edit / Write / MultiEdit (settings.json); Codex: apply_patch|Edit|Write (.codex/hooks.json).
#
# Role (Poka-Yoke):
#   When an ad-hoc request such as "fix this implementation" is about to edit an implementation file without going
#   through a skill, it reminds the agent to consider updating the Spec and tests first. Non-blocking by default.
#
# This hook hardcodes no project-specific values. It reads .stdd.config.yml at the repository root
# at run time (config-driven).
#   - apps[].path                  : directories whose files count as implementation ("." means the whole repository)
#   - docs.layout.requirements     : location of the Spec (the fixed prefix before {{ is treated as the Spec area)
#   - workflow.enforce_spec_first  : off | warn (default) | block
#   - project.primary_branch       : base for comparing the branch diff in the block decision
#   - traceability.contract.{declaration,marker,globs} : how contract code is declared (default: the annotation @stdd-contract).
#                                    Contract code is treated as Spec, not as implementation
#
# Input (PreToolUse stdin JSON):
#   - Claude: tool_input.file_path (a single file)
#   - Codex : apply_patch has no file_path and carries the patch body in tool_input.command.
#             The files to edit are extracted from "*** (Add|Update|Delete) File: <path>" in the patch (there can be several).
# Output (stdout JSON) is the same for Claude and Codex (hookSpecificOutput.permissionDecision / additionalContext).
#
# By classification, Spec / tests / docs / .claude / config and lock files are exempt (allowed silently).
# Contract code is allowed as a Spec change, and a note to check that it matches the requirements is injected into the context.
# If there is no config or the hook fails, it skips without blocking (fail-open).
# See docs/config-driven-authoring.md for the detailed conventions.

hook_input=$(cat)

# Get the files to edit (Claude = file_path / Codex = the apply_patch body).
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

# Normalize one path to be relative to the repository root
normalize_rel() {
    case "$1" in
        "$ROOT_DIR"/*) printf '%s' "${1#"$ROOT_DIR"/}" ;;
        ./*)           printf '%s' "${1#./}" ;;
        *)             printf '%s' "$1" ;;
    esac
}

# --- .stdd.config.yml parser (no external dependencies; same approach as pre-push-check.sh) ---

# Drop the trailing comment of a value (one per line). A # inside quotes is part of the value
drop_comment() {
    awk '{
        if (match($0, /^"([^"\\]|\\.)*"/) || match($0, /^\047([^\047]|\047\047)*\047/)) $0 = substr($0, 1, RLENGTH)
        else { sub(/^#.*$/, ""); sub(/[[:space:]]+#.*$/, "") }
        print
    }'
}

# Get a scalar value directly under a section: $1=section, $2=key
yaml_scalar() {
    awk -v sec="$1:" -v k="$2:" '
        /^[^[:space:]]/ { insec = ($1 == sec) }
        insec && $1 == k {
            sub(/^[[:space:]]*[^:]*:[[:space:]]*/, "", $0)
            print $0
            exit
        }
    ' "$CONFIG" | drop_comment
}

# Print each path in apps[], one per line
yaml_apps_paths() {
    awk '
        /^[^[:space:]]/ { inapps = ($1 == "apps:") }
        inapps && $1 == "path:" {
            sub(/^[[:space:]]*path:[[:space:]]*/, "", $0)
            print $0
        }
    ' "$CONFIG" | drop_comment
}

# Value of docs.layout.requirements (nested key; uses the first requirements: line)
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

# Scalar value of traceability.contract.<key> / items of globs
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

# Derive the Spec area from the fixed prefix before {{ in docs.layout.requirements
REQ_TPL=$(strip_quotes "$(yaml_requirements)")
SPEC_PREFIX="${REQ_TPL%%\{\{*}"

CONTRACT_DECL=$(strip_quotes "$(contract_scalar declaration)"); CONTRACT_DECL=${CONTRACT_DECL:-annotation}
CONTRACT_MARK=$(strip_quotes "$(contract_scalar marker)");      CONTRACT_MARK=${CONTRACT_MARK:-@stdd-contract}
# Content to be written (content of Write / new_string of Edit). Used to read the marker of newly created contract code
NEW_TEXT=$(printf '%s' "$hook_input" | jq -r '[.tool_input.content, .tool_input.new_string] | map(select(. != null)) | join("\n")' 2>/dev/null)

# --- Path classification ---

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

# Find one implementation file under apps (not Spec, test, or excluded) among the files to edit.
# If there is none (only Spec, tests, excluded files, or files outside apps), allow silently.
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

# Only contract code is edited: allow it as a Spec change, and prompt to check that it matches the requirements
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

# --- Classified as an implementation file edit. Follow enforce_spec_first ---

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

    # If the branch already has Spec or test changes, treat spec-first as satisfied and allow
    if branch_has_spec_or_test; then
        exit 0
    fi

    DENY="STDD enforce_spec_first=block: this branch has no Spec or test changes yet. \
$REMINDER"
    jq -n --arg r "$DENY" \
        '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:$r}}'
    exit 0
fi

# warn (default): inject a non-blocking reminder into the context
jq -n --arg r "$REMINDER" \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",additionalContext:$r}}'
exit 0
