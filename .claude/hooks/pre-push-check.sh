#!/bin/bash
# PreToolUse Hook: runs tests and builds before git push.
# If any of them fails, the push is stopped.
#
# This hook hardcodes no project-specific values. It reads .stdd.config.yml at the repository root
# at run time (config-driven).
#   - apps[].path            : directories of the apps to check
#   - commands.test          : test command run in each app (required)
#   - commands.build         : build command run in each app (optional)
#   - project.primary_branch : branch to compare with when no upstream is set
#
# On a branch in emergency mode (declared with the skill choosing-work-mode), it still runs the tests, the build,
# and the traceability audit, but a failure only prints a warning and does not stop the push.
# Checking the declaration is left to choosing-work-mode/scripts/work-mode.sh active.
#
# If there is no config or a required key is missing, it skips without blocking the push.
# See docs/config-driven-authoring.md for the detailed conventions.

hook_input=$(cat)
command=$(echo "$hook_input" | jq -r '.tool_input.command // empty')

# Check whether this is a git push command
if ! echo "$command" | grep -qE "git push"; then
    exit 0
fi

# Skip if the --no-verify option is given
if echo "$command" | grep -qE "\-\-no-verify"; then
    exit 0
fi

# Get the project root directory
ROOT_DIR=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
CONFIG="$ROOT_DIR/.stdd.config.yml"

if [ ! -f "$CONFIG" ]; then
    echo "Pre-push check: skipped because .stdd.config.yml was not found"
    exit 0
fi

# --- .stdd.config.yml parser (no external dependencies) ---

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

# Remove surrounding quotes
strip_quotes() {
    local v="$1"
    v="${v%\"}"; v="${v#\"}"
    v="${v%\'}"; v="${v#\'}"
    printf '%s' "$v"
}

PRIMARY_BRANCH=$(strip_quotes "$(yaml_scalar project primary_branch)")
PRIMARY_BRANCH=${PRIMARY_BRANCH:-main}
TEST_CMD=$(strip_quotes "$(yaml_scalar commands test)")
BUILD_CMD=$(strip_quotes "$(yaml_scalar commands build)")

# --- Work mode (in emergency mode, the quality gates only warn) ---
WORK_MODE="$ROOT_DIR/.claude/skills/choosing-work-mode/scripts/work-mode.sh"
EMERGENCY=0
if [ -f "$WORK_MODE" ] && bash "$WORK_MODE" --root "$ROOT_DIR" active >/dev/null 2>&1; then
    EMERGENCY=1
    echo "Pre-push check: this branch is in emergency mode. Failed checks only warn and do not stop the push"
fi

# --- Traceability audit gate (config-driven) ---
# trace-audit.sh itself interprets traceability.enforce:
#   off / warn → exit 0 even with gaps (does not block)
#   block      → nonzero exit if there are gaps (stops the push)
# The audit does not depend on commands.test, so it runs before the test skip.
TRACE_AUDIT="$ROOT_DIR/.claude/hooks/trace-audit.sh"
if [ -f "$TRACE_AUDIT" ]; then
    TRACE_OUT=$(bash "$TRACE_AUDIT" --root "$ROOT_DIR" 2>&1)
    TRACE_RC=$?
    if [ "$TRACE_RC" -ne 0 ] && [ "$EMERGENCY" -eq 1 ]; then
        echo "⚠ The traceability audit found gaps (the push continues because of emergency mode)"
        echo "$TRACE_OUT"
        echo "  Record it in the emergency mode section of the PR body as a check left failing"
    elif [ "$TRACE_RC" -ne 0 ]; then
        echo "=========================================="
        echo "✗ The traceability audit found gaps (traceability.enforce=block)"
        echo "=========================================="
        echo "$TRACE_OUT"
        echo "The push is stopped. Resolve the gaps, or lower enforce to warn."
        exit 2
    fi
fi

if [ -z "$TEST_CMD" ]; then
    echo "Pre-push check: skipped because commands.test is not defined"
    exit 0
fi

# Get the diff from the remote branch (the commits to push)
# If no upstream is set, compare with origin/<primary_branch>
UPSTREAM=$(git rev-parse --abbrev-ref @{upstream} 2>/dev/null || echo "origin/$PRIMARY_BRANCH")
CHANGED_FILES=$(git diff --name-only "$UPSTREAM"...HEAD 2>/dev/null \
    || git diff --name-only "origin/$PRIMARY_BRANCH"...HEAD 2>/dev/null \
    || echo "")

# Get the apps to check (apps[].path). If undefined, treat the repository root as a single app
APPS_PATHS=$(yaml_apps_paths)
if [ -z "$APPS_PATHS" ]; then
    APPS_PATHS="."
fi

echo "=========================================="
echo "Pre-push check: checking apps with changes"
echo "=========================================="

FAILED=0
ANY=0

while IFS= read -r raw_path; do
    [ -z "$raw_path" ] && continue
    appdir=$(strip_quotes "$raw_path")
    [ -z "$appdir" ] && continue

    # Check whether there are changes
    if [ "$appdir" = "." ]; then
        # The root is the single app: any change makes it a target
        if [ -n "$CHANGED_FILES" ]; then changed=1; else changed=0; fi
    else
        if echo "$CHANGED_FILES" | grep -qE "^${appdir%/}/"; then changed=1; else changed=0; fi
    fi

    if [ "$changed" -eq 0 ]; then
        echo "⏭ $appdir: skipped, no changes"
        continue
    fi

    ANY=1
    echo ""
    echo "▶ $appdir: running tests... ($TEST_CMD)"
    if ( cd "$ROOT_DIR/$appdir" && eval "$TEST_CMD" 2>&1 ); then
        echo "✓ $appdir: tests passed"
    else
        echo "✗ $appdir: tests failed"
        FAILED=1
        break
    fi

    if [ -n "$BUILD_CMD" ]; then
        echo ""
        echo "▶ $appdir: running build... ($BUILD_CMD)"
        if ( cd "$ROOT_DIR/$appdir" && eval "$BUILD_CMD" 2>&1 ); then
            echo "✓ $appdir: build passed"
        else
            echo "✗ $appdir: build failed"
            FAILED=1
            break
        fi
    fi
done <<EOF
$APPS_PATHS
EOF

echo ""
echo "=========================================="
if [ "$ANY" -eq 0 ]; then
    echo "Pre-push check: skipped because no target app has changes"
    echo "=========================================="
    exit 0
fi

if [ "$FAILED" -eq 1 ] && [ "$EMERGENCY" -eq 1 ]; then
    echo "⚠ Tests or the build failed (the push continues because of emergency mode)"
    echo "  Record it in the emergency mode section of the PR body as a check left failing"
    echo "=========================================="
    exit 0
elif [ "$FAILED" -eq 1 ]; then
    echo "✗ Tests or the build failed. The push is stopped."
    echo "=========================================="
    exit 2
else
    echo "✓ All tests and builds passed. The push continues."
    echo "=========================================="
    exit 0
fi
