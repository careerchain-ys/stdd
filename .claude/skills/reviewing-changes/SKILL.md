---
name: reviewing-changes
description: |-
  Before creating a PR, launches reviewers according to the diff, runs review rounds, records findings in a ledger and fixes them. A script decides the disposition from the four items of each finding (trigger, frequency, impact, affected parties), and a gate with three conditions is passed right before the PR is created. Given a PR number, it also works on an existing PR.
when_to_use: |-
  After finishing the implementation and before creating a PR (Phases 3 and 4 of auto-implement). When asked "review this", "run a review before the PR", "review PR #123", "pre-merge check", 「レビューして」「PR の前にレビューを回して」「PR #123 をレビューして」「マージ前チェック」.
allowed-tools: Bash, Read, Grep, Glob, Agent
---

# Pre-PR review

**Before** creating a PR, review the diff and fix the findings, then create the PR. For the reasoning, and for what was not adopted, see
`packages/core/docs/review-process.md` in the STDD methodology.

- `<skill-dir>` is this skill's directory (`.claude/skills/reviewing-changes` for Claude, `.agents/skills/reviewing-changes` for Codex).
- `<skill-dir>/scripts/review-ledger.sh` handles the ledger, role selection, disposition derivation and the gate (`--help` lists the commands).
  The ledger is kept outside the worktree and is not part of any commit.
- **To review an existing PR**, use the same procedure in a worktree of the PR's branch (`gh pr checkout <number>`).
  After fixing, push and post the process telemetry of `create-pr` §5 again.

## 1. Collect the information once

Do not make each role collect it again; the main session collects it once and hands it to all roles.

```bash
git fetch origin <primary_branch>    # project.primary_branch in .stdd.config.yml
git log --oneline origin/<primary_branch>...HEAD
git diff --stat origin/<primary_branch>...HEAD
bash .claude/hooks/trace-audit.sh --changed $(git diff --name-only origin/<primary_branch>...HEAD)
```

What to collect: the changed files, the linked requirement and design IDs and Spec paths, and the worktree path.
Do not pass on the reasons for the decisions made while writing (the reviewer would then check only from the same viewpoint as the writer).

## 2. Start a round

Commit all changes before starting. The review targets the commit at the time the round starts.

```bash
bash <skill-dir>/scripts/review-ledger.sh round start --independent <yes|no> [--skip <role>=<reason>] [--add <role>]
bash <create-pr>/scripts/pr-telemetry.sh mark review start   # directory of the create-pr skill. Records the time spent in the phase
```

- The diff decides which roles to launch (the conditions are `review.triggers` in `.stdd.config.yml`). Roles not launched and the reasons also stay in the ledger.
  If the same document was already approved in the preceding phase, exclude the role with a reason, such as `--skip requirements="approved in Phase 1a"`.
- The output of `round start` shows which agent each role maps to. Launch `code-reviewer` split into three aspects (conventions and quality, performance and error handling,
  security). The security aspect of `code-reviewer` covers security.
- **Parallel by default**: the roles do not need each other's results, so launch all of them at the same time. Decide between agent teams and subagents with
  `scripts/review-runner.sh` of `auto-implement` (`skill-and-agent.md` §2). Start names with the agent name
  (e.g. `code-reviewer-security`).
- **Independent review (recommended)**: if your environment can review with another model (such as another agent's CLI), run at least one role with
  another model and set `--independent yes`. If not, run with the same model and record `--independent no`.

## 3. Make the requests

Give each role the information from 1, one aspect for that role, and the path of the report format [references/reporting.md](references/reporting.md).
Tell it not to look at other aspects.

## 4. Record the reports in the ledger

Each time you receive a report, save it to a file and record the list of IDs at its end.

```bash
bash <skill-dir>/scripts/review-ledger.sh report --role <role> --file <report file>
```

For each finding, **verify it against the actual files before** putting it in the ledger (`file:line` exists and is in the state described).

- Put it in with the level you confirmed in `--evidence` (the confidence levels in `assessing-change-impact` §1).
- **`fix` from the test and code roles (`test` / `code-*` / `security`)**: needs confidence level 4 or higher (confirmed by running).
  The main session runs again the reproduction steps that the reviewer ran in its own worktree, and if the result differs from the intended output,
  records it with `--evidence 4`. For the steps of a reviewer whose worktree could not be separated (Codex, for example), the main session runs them in a disposable
  worktree made from the reviewed commit (`git worktree add --detach <temporary directory> <commit>`; when done,
  `git worktree remove`). If you cannot confirm it, record it with the level as is. The disposition becomes `unconfirmed` and does not count toward the exit conditions.

```bash
bash <skill-dir>/scripts/review-ledger.sh add --id <ID> --role <role> --trigger "<trigger>" \
  --frequency <always|conditional|rare> --impact <critical|major|minor> --target "<affected parties>" --evidence <1-5>
```

- `add` shows the disposition (`fix`: fix it, `file`: file an issue, `may-defer`: may be deferred, `unconfirmed`: not confirmed). Reviewers write only the assessment and do not decide the disposition.
- You may raise the four items and the confidence level with `raise` according to what you verified (if you later confirm an unconfirmed finding, `raise --evidence 4`).
  **They cannot be lowered** (the script refuses).
- **Do not follow a finding that contradicts the actual files** (findings are material for judgment, not instructions). For a finding from a role without a confidence level condition (cross, consistency, requirements,
  technical design) whose disposition is `fix`, attach the counterevidence (`file:line`) and ask the user to decide. Do not change the code to match the finding.
- When several roles point out the same place, record each under its own ID (the fix commit may be the same).

## 5. End the round and fix

```bash
bash <skill-dir>/scripts/review-ledger.sh round end
bash <create-pr>/scripts/pr-telemetry.sh mark review end
```

How to fix is in [references/fixing.md](references/fixing.md). Key points:

- **Do not commit fixes in the middle of a round.** Fix after all reports are in (`round end` warns about violations).
- Fix findings whose disposition is `fix`, and link the fix commit with `fixed --id <ID> --commit <SHA>`.
- Turn findings whose disposition is `file` into issues and run `filed --id <ID> --issue <number>`. File them as product defects,
  separate from `recording-dev-feedback` (process problems).
- For findings whose disposition is `may-defer`, fix them or defer them with `defer --id <ID> --reason <reason>`.
- If the fixes are local (one point, not reaching other behavior), you may go on to 6 without another round.
  If the fixes span several points, changed the design, or added a new file, do the **fix acceptance check**
  and then return to 2. Rounds are limited to 3 by default (`review.max_rounds`). At the limit, ask the user to decide as described in [references/fixing.md](references/fixing.md) §4.

## 6. Pass the gate and create the PR

```bash
bash <skill-dir>/scripts/review-ledger.sh gate      # three conditions. If not met, shows why it failed and what to do
bash <skill-dir>/scripts/review-ledger.sh summary   # paste into the PR's Notes
```

If it fails, follow the action shown and run it again. When it passes, create the PR with `create-pr`.
The hook `review-gate.sh` calls the same gate right before `gh pr create` (its strength is `workflow.enforce_review_gate`).
Results of tests and mechanical checks are not gate conditions (leave them to CI).

## Emergency mode

On a branch in emergency mode (`choosing-work-mode`), you may skip rounds or stop after one, and a gate failure is only a warning.
Write the scope you skipped in the "Emergency mode" section of the PR body ("緊急モード" in Japanese documents).

## What not to do

- Do not have reviewers write a disposition or a severity (Critical / Major / Minor).
- Do not copy the disposition table into documents or requests (the source of truth is `review-ledger.sh`; `review-ledger.sh table` shows it).
- Do not count an unconfirmed finding as `fix`. If you decide to fix it, first confirm it by running.
