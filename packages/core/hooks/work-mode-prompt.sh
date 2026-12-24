#!/bin/bash
# UserPromptSubmit Hook: records that the user explicitly said "緊急モード" ("emergency mode" in English).
#
# Emergency mode is a work mode entered only when the user chooses it (skill choosing-work-mode). work-mode.sh declare,
# which declares it, does not declare without the record of the user's request left by this hook.
# This hook does not run on agent messages or tool output, so the mechanism itself also prevents the AI from
# switching to emergency mode on its own judgment.
#
# The record lives outside the worktree (stdd-work-mode/request under the git common directory).
# The format is one key=value per line (requested_at=<epoch> / request=<excerpt of the message>).
# It is read by packages/core/skills/choosing-work-mode/scripts/work-mode.sh.
#
# If the message contains neither "緊急モード" nor "emergency mode" (case-insensitive), it does nothing. When it leaves a record, it prints a short
# context that says to follow the skill (in both Claude Code and Codex, the standard output of UserPromptSubmit is passed to the agent as context).
#
# If emergency_mode.enabled in .stdd.config.yml is false, it does nothing. Without a config it runs with the default (enabled).
# Requires: bash 3.2 or later, git. With jq it reads only the message text; without it, it searches the whole input.
# A failure does not stop the message from being sent (always exit 0).

KEYWORD="緊急モード"
# The English wording. The config key (emergency_mode) and parts of other words are not treated as a request
KEYWORD_EN='(^|[^[:alnum:]_])emergency[ -]mode([^[:alnum:]_]|$)'
# The Japanese keyword as escaped with \uXXXX in JSON
KEYWORD_ESCAPED='\\u7dca\\u6025\\u30e2\\u30fc\\u30c9'

input=$(cat)

if command -v jq >/dev/null 2>&1; then
    prompt=$(printf '%s' "$input" | jq -r '.prompt // empty' 2>/dev/null) || prompt="$input"
else
    prompt="$input"
fi

if ! printf '%s' "$prompt" | grep -qF -- "$KEYWORD" \
    && ! printf '%s' "$prompt" | grep -qiE -- "$KEYWORD_ESCAPED" \
    && ! printf '%s' "$prompt" | grep -qiE -- "$KEYWORD_EN"; then
    exit 0
fi

ROOT_DIR=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
CONFIG="$ROOT_DIR/.stdd.config.yml"
if [ -f "$CONFIG" ]; then
    enabled=$(awk '
        /^[^[:space:]#]/ { inblk = ($1 == "emergency_mode:"); next }
        inblk && $1 == "enabled:" { print $2; exit }
    ' "$CONFIG" | tr -d "\"'")
    [ "$enabled" = "false" ] && exit 0
fi

common=$(cd "$ROOT_DIR" && cd "$(git rev-parse --git-common-dir 2>/dev/null)" 2>/dev/null && pwd) || exit 0
dir="$common/stdd-work-mode"
mkdir -p "$dir" 2>/dev/null || exit 0

# Collapse the excerpt into one line and cut it at 400 bytes (a multibyte character cut in the middle is removed if iconv is available)
excerpt=$(printf '%s' "$prompt" | tr '\r\n\t' '   ' | sed 's/  */ /g; s/^ //; s/ $//' | head -c 400)
if command -v iconv >/dev/null 2>&1; then
    excerpt=$(printf '%s' "$excerpt" | iconv -c -f UTF-8 -t UTF-8 2>/dev/null || printf '%s' "$excerpt")
fi

{
    printf 'requested_at=%s\n' "${STDD_NOW:-$(date +%s)}"
    printf 'request=%s\n' "$excerpt"
} > "$dir/request" 2>/dev/null || exit 0

echo "STDD: the user's message mentions emergency mode. To choose a work mode, follow the choosing-work-mode skill (before declaring, confirm in the user's own words that they intend to choose emergency mode)."
exit 0
