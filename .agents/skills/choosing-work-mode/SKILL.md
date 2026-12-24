---
name: choosing-work-mode
description: |-
  Chooses the work mode (normal / emergency) when starting a task. Emergency mode does not require reviews by reviewers or passing quality gates (the Spec → tests → implementation order still holds). It is entered only when the user explicitly says so; the AI never switches on its own judgment. The declaration is per branch and is read by the pre-push hook and process telemetry.
when_to_use: |-
  When the user explicitly says "emergency mode" (「緊急モード」), including when a hook reports a mention of 「緊急モード」, or when started with `/choosing-work-mode`. Expressions of speed alone, such as "it's urgent", "prioritize speed", 「急ぎで」「スピード優先で」, do not lead to a declaration; confirm as in §1 of this skill. Without any instruction, stay in normal mode and do not use this skill.
allowed-tools: Read, Bash, AskUserQuestion
---

# Choose the work mode (normal / emergency)

**The default is normal mode** (go through the phases of `AGENTS.md`, `rules/stdd-spec-first.md`, `auto-implement` and so on as they are).
**Emergency mode is entered only when the user chooses it.** The AI does not switch to emergency mode on its own judgment
(do not declare it because "there seems to be little time" or "the change is small"). The background and reasoning are in the methodology chapter
"Work modes and limits" (`packages/core/docs/work-modes-and-limits.md`).

- Declare, check and clear with the bundled `scripts/work-mode.sh` (path relative to the directory of this skill).
- `work-mode.sh declare` does not declare without **a record that the user wrote "緊急モード" or "emergency mode" in a message**.
  The hook `work-mode-prompt.sh` (UserPromptSubmit) leaves the record only from the user's messages.
- **Do not create or rewrite the request or declaration files directly.** Anyone can write to where they are kept, so the mechanism
  does not prevent tampering. Treat them as a record of the user's choice.
- If `emergency_mode.enabled` in `.stdd.config.yml` is `false`, emergency mode is not available. Proceed in normal mode.

## 1. Choose (once, at the start)

- **Go straight to §2 only in these two cases**: the request explicitly says "emergency mode" ("緊急モード"), or emergency mode was chosen
  in the arguments of `/choosing-work-mode`.
- **In any other case** (only an expression of speed such as "it's urgent", `/choosing-work-mode` started without arguments, a question such as "what is emergency mode?", and so on),
  ask the user a single question (the options are "normal mode" and "emergency mode"; for emergency mode, ask for the reason in one line).
  **Do not declare before the answer.** If the user writes "緊急モード" or "emergency mode" in the answer, that message is recorded as the request.
- If normal mode is chosen, do nothing (do not create a declaration).

## 2. Declare emergency mode

**After** creating the working branch (worktree), declare on that branch. It cannot be declared on the primary branch.
The declaration is per branch and has no effect on other branches.

```bash
bash <skill_dir>/scripts/work-mode.sh --root <worktree> declare --reason "<the reason the user gave, in one line>"
bash <skill_dir>/scripts/work-mode.sh --root <worktree> status
```

- If it says "there is no record of a request from the user", do not declare; ask the user which work mode to use (§1).
- If it refuses because the record is old (`too old`; default 120 minutes, `emergency_mode.request_ttl_minutes`), ask the user again
  whether to proceed in emergency mode.
- **Only the orchestrator (this session) declares and clears.** Do not let subagents declare.

## 3. What emergency mode does not require

This table matches the **phases that currently exist** in the original STDD. When the review phases change, replace this table
(the methodology chapter refers to it, so nothing else needs fixing).

| Target | Normal mode | Emergency mode |
| --- | --- | --- |
| Spec review (reviewers and fix loops in Phase 1a / 1b) | Repeat until approved | **Optional**. If you run it, you may stop after 1 pass |
| PLAN document (Phase 1.5) | Write it | **Optional** |
| Confirming Red (that the tests fail before implementation) | Do it | **May be skipped** (still write the tests; §4) |
| Test review (Phase 2.5) | Required. Fix the findings and repeat until approved (up to 3 fix loops) | **May be skipped**. If you run it, you may stop after 1 pass |
| Pre-PR review rounds (Phase 3–4, `reviewing-changes`) | Required. Repeat until no finding with the disposition `fix` remains | **May be skipped**. If you run it, you may stop after 1 pass |
| Gate before creating the PR (the 3 conditions of the hook `review-gate.sh`) | Passing is a condition (strength is `workflow.enforce_review_gate`) | **Failure is tolerated**. The hook only warns and does not stop PR creation |
| Figma update (Phase 4.5) | Do it | **May be skipped** (list it as follow-up) |
| Feedback stocktaking (Phase 4.8, `recording-dev-feedback`) | Required | **Not done** (the phases differ from usual, so it is no reference for process problems) |
| Quality gates (pre-push tests, build and traceability audit; CI) | Passing is a condition | **Failure is tolerated**. The pre-push hook only warns on failure and does not stop the push |

## 4. What still holds in emergency mode

- **The Spec → tests → implementation order** (`rules/stdd-spec-first.md`). If the behavior changes, fix the Spec first and
  put it in the same PR as the implementation. Do not postpone the Spec. **Do not put in an implementation without tests** (confirming Red may be skipped).
- **The human review gates** (the user's check of the Spec in Phase 1a / 1b). The user decides whether to skip them.
  Do not skip them on the agent's judgment.
- **Work on a working branch.** Do not edit the primary branch directly. Get the user's approval before destructive operations.
- **Write a `## Emergency mode` section (`## 緊急モード` in Japanese documents) at the top of the PR body** (`create-pr`). Write these 4 points in enough detail to follow up after the merge.
  1. The reason for the declaration (the reason in `work-mode.sh status`)
  2. The skipped phases (e.g. code review, Spec reviewers, confirming Red)
  3. The names of the checks left failing (e.g. 2 failures in `commands.test`, gaps in the traceability audit)
  4. What needs follow-up (unreviewed scope, fixing the failures, the Figma update, etc.)
- **Post process telemetry** (`create-pr` §5). Post with `--exempt emergency` whether or not a review was done.
  On an emergency mode branch, `pr-telemetry.sh` checks this kind and the section in the PR body. The aggregation counts emergency mode PRs
  outside the review round statistics.
- **Other hooks do not change.** The spec-first hook (`spec-first-check.sh`) works the same way in emergency mode.

## 5. Clear

```bash
bash <skill_dir>/scripts/work-mode.sh --root <worktree> clear
```

The declaration stays within the branch, so **a new branch starts in normal mode**. Use `clear` only to return to the normal phases on the same branch.
