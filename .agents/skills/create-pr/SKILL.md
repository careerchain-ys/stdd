---
name: create-pr
description: |-
  Creates a Pull Request from the current branch to the primary branch (`project.primary_branch` in `.stdd.config.yml`). Does it all in one go: collects the diff, analyzes the changes, generates the PR description, and runs `gh pr create`.
when_to_use: |-
  When the user asks to create a PR to merge a branch into the primary branch: "create PR", "pull request", "open a pull request", "merge request", 「PR作成」「プルリクエスト」「pull request」「PR出して」「create PR」「マージリクエスト」.
allowed-tools: Bash, Read, Grep
---

# Create a Pull Request

Create a PR from the current branch to the primary branch (`project.primary_branch` in `.stdd.config.yml`). Analyze the diff and generate a suitable title and description.

In the commands below, replace `<primary_branch>` with the value of `project.primary_branch` in `.stdd.config.yml`.

## 1. Collect the diff

```bash
# <primary_branch> is project.primary_branch in .stdd.config.yml
git fetch origin <primary_branch>
```

Run these in parallel:

```bash
git log --oneline origin/<primary_branch>...HEAD
git diff origin/<primary_branch>...HEAD --name-only
git diff origin/<primary_branch>...HEAD --stat
git branch --show-current
```

Check the details of the changes as needed:

```bash
git diff origin/<primary_branch>...HEAD
```

## 2. Analyze the changes

1. **Identify the type of change**: feat / fix / refactor / docs / test / style / perf / chore
2. **Identify the affected scope**: each `apps[].id` in `.stdd.config.yml`, and the areas outside the apps that changed (DB, E2E, docs, etc.; only those that exist)
3. **Extract the main changes**: new files, deleted files, heavily changed files

## 3. Check the issue information

If you find an issue number (in the form `#123`) in the arguments or commit messages:

- Add `Closes #123` at the end of the PR description so that the issue is closed automatically
- If there are several, list them as `Closes #123, Closes #456`
- **Put `Closes` only on issues that this PR actually resolves or addresses.** Do not put it on issues that `recording-dev-feedback` filed during this work (the numbers listed in Notes): this PR does not address them, so the merge should not close them

## 4. Create the PR

Create the PR with `gh pr create`. **Before creating it, pass the pre-PR review gate** (`reviewing-changes` skill §6).

```bash
# <reviewing-changes> is the directory of the reviewing-changes skill
bash <reviewing-changes>/scripts/review-ledger.sh gate
```

- If it fails, complete the action it shows (update the ledger, or run a review round) before creating the PR. The hook `review-gate.sh` also
  calls the same gate right before `gh pr create` (its strength is `workflow.enforce_review_gate` in `.stdd.config.yml`).
- For a PR that needs no review (only typo fixes, for example), put `STDD_REVIEW_GATE_SKIP_REASON="<reason>"` before `gh pr create`.
  In §5, declare the matching kind of reason with `--exempt`.
- If it passes, paste the output of `review-ledger.sh summary` into Notes.

### Title

- 70 characters or fewer
- Prefix it with the type of change (e.g. `feat: add filters to the user list`)

### Description template

On an emergency mode branch (one declared with `choosing-work-mode`; check with `work-mode.sh status`), put a
`## Emergency mode` section (`## 緊急モード` in Japanese documents) at the **top** of the body. `pr-telemetry.sh` in §5 checks for this heading. In normal mode, delete the whole section.

```markdown
## Emergency mode

- Reason: [the reason for the declaration shown by work-mode.sh status]
- Skipped phases: [e.g. code review, Spec reviewers, confirming Red]
- Checks left failing: [e.g. 2 failures in commands.test, gaps in the traceability audit. "None" if there are none]
- Needs follow-up: [unreviewed scope, fixing the failures, the Figma update, etc.]

## Overview

[Explain the purpose and background of the change in 1-2 sentences]

## Changes

- [Change 1]
- [Change 2]
- [Change 3]

## Affected scope

- [ ] <apps[].id>   <!-- Read apps[] in .stdd.config.yml and list one line per entry -->
- [ ] <area outside the apps>   <!-- List only those that exist, such as DB, E2E, docs -->

## How to check

1. [Step 1]
2. [Step 2]

## Notes

[Supplementary information for reviewers, if any]
[The "Development feedback: ..." ("開発フィードバック: …") line printed by triage of recording-dev-feedback (if stocktaking was done)]
[The output of review-ledger.sh summary for the pre-PR review (if a review was done)]
[Delete the whole section if there are none of these]

Closes #[issue number]
```

### Create command

Pass the body through a temporary file (avoid heredocs):

```bash
# <primary_branch> is project.primary_branch in .stdd.config.yml
# Write the body to a temporary file used only by this session (a fixed path gets mixed up with the body of a parallel session)
gh pr create --base <primary_branch> --title "Title" --body-file <body file>
```

## 5. Post process telemetry

**Right after creating the PR, post process telemetry as a PR comment.** Post it for PRs whose review was skipped too
(if the PRs without it are skewed, the conclusions of the aggregation are distorted). Skip this if `telemetry.enabled` in `.stdd.config.yml` is `false`.
For how it works and what the fields mean, see `packages/core/docs/feedback-loop.md`.

Use the bundled `scripts/pr-telemetry.sh` (path relative to the directory of this skill). Do not write it by hand.

```bash
# A PR that went through review (if there are phase records from mark review start/end, rounds are counted automatically)
bash <skill_dir>/scripts/pr-telemetry.sh post

# A PR that has no records but was reviewed N times
bash <skill_dir>/scripts/pr-telemetry.sh post --review-rounds <N>

# For a PR that was not reviewed, declare the kind of reason
#   typo_format_only / link_fix_only / regenerate_only / user_waived
bash <skill_dir>/scripts/pr-telemetry.sh post --exempt <kind>

# On an emergency mode branch, post with this kind whether or not it was reviewed (the number of rounds is recorded as is)
bash <skill_dir>/scripts/pr-telemetry.sh post --exempt emergency
```

- On an emergency mode branch, `post` stops without `--exempt emergency`. That kind cannot be used on a branch without a declaration.
  With `--exempt emergency`, it stops if the PR body does not have the emergency mode section.

- After posting, `post` reads the PR back and checks that it has a record matching the head SHA (`verify`).
  **If this fails, PR creation is not complete.** Fix the cause (not pushed, failed to post) and rerun.
- `post` stops if there is neither a review record nor an exemption. State one of them explicitly.
- If there is a pre-PR review ledger (`reviewing-changes`), the number of rounds, the breakdown of finding dispositions, independence, and the number of findings that could not be verified by running
  are also recorded automatically.
- It warns if there is no record of feedback stocktaking (`recording-dev-feedback`). If you have not done the stocktaking, do it here and post again.
- If you add commits or do another review after creating the PR, `post` again (append only; do not delete earlier comments).
- Do not put the source of the exemption (who instructed it) in the comment. Write it in the PR body if needed.

## 6. Finish

Show the URL of the PR you created.

## Notes

- State concisely what changed and why, in the language of `project.language`
- Put the purpose of the change before technical details
- Check only the boxes that apply in the affected scope
- In the steps to check, write the specific operations a reviewer should actually perform
- Check that no confidential information (API keys, passwords, etc.) is included
- If the branch has not been pushed to the remote, push it first
