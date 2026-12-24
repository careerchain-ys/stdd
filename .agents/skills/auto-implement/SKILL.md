---
name: auto-implement
description: |-
  Takes something to implement (a GitHub issue, a free-form request, an existing document, a URL, or any other input), first pins down the target by interviewing the user, then goes through Spec writing (requirements, then technical design), PLAN writing, implementation (STDD), QA, code review, the Figma update and PR creation. The main session does the work by using skills in order; reviews and QA go to independent reviewer subagents.
when_to_use: |-
  When the user asks for end-to-end automatic implementation starting from a task or request (not only an issue; free-form text or a document also works): "auto implement", "implement this", "take it all the way to a PR", "implement from the issue", "implement #123", 「auto implement」「自動実装」「これを実装して」「PR まで作って」「issue から実装」「#123 を実装して」. Even if the input is vague, make the target concrete in the first interview and then proceed.
allowed-tools: Bash, Read, Write, Edit, Grep, Glob, Agent
---

# Automatic implementation orchestration

An orchestration skill that takes something to implement (a GitHub issue, a free-form request, an existing document, a reference to Slack or Notion, or a URL), pins down the target in an interview, and then automatically runs Spec writing → implementation → QA → code review → PR creation.

**The input is not limited to GitHub issues.** Use an issue number if there is one, but it is not required. If the input is missing or vague, make the target concrete in the **Step 1 interview** before proceeding.

## Arguments

**Format**: `[<input>] [--mode <full|spec-only|impl-only|quick>]`

- `<input>` (optional): any of `#<issue number>`, an issue URL, a free-form task description, or a document path or URL. Can be omitted.
- `--mode` (optional): the run mode.

## Step 1: Interview and confirm the input

This phase pins down the target of auto-implement (the issue, problem or request to implement). **Do not jump into implementation; make the target clear here first.**

1. **Take in the initial input**: if an input was given as an argument, determine its kind.
   - `#<number>` or an issue URL → **GitHub issue** (fetched with `gh` in Step 2)
   - Free-form text → use it as the **task description** as is
   - File path or document URL → read it and use it as material for the **task description**
2. **Interview**: if there is no input, or the above is not enough to start auto-implement, ask the user the following (briefly, with `AskUserQuestion` or similar):
   - **What they want to implement** (purpose, background, problem to solve)
   - **Input source** (GitHub issue / free-form / existing document / other); if it is an issue, ask for the number
   - **Scope and constraints** (target app or feature, what to include and exclude, known constraints)
3. **Confirm**: once the task is concrete enough to start writing the Spec, repeat the key points back to the user and get confirmation. Do not move on while it is still vague.

If there are hand-drawn diagrams, screen images or drawings, read the images directly without asking for a description in words. When there are several inputs (an issue and
images, an existing Spec and other material, and so on), include the points where they contradict each other in what you repeat back, because a contradiction costs more to fix in later phases.

Use the result of this interview (the equivalent of a task title, a body, and the scope) as the **input (task description)** for the following phases.

## Step 2: Fetch and normalize the input

Normalize the input confirmed in Step 1 into a **task description** (title, body, supplementary information) that the following phases can use.

- **GitHub issue**: fetch it with the GitHub MCP tools or `gh issue view`.
  - Title / body (description) / labels / comments
- **Anything else** (free-form text, documents, etc.): build the title, body and scope from the interview result and the referenced documents. Treat it as having no labels.

Where the following steps say "issue", read it as this normalized task description when the input is not an issue.

## Step 3: Determine the run mode

If `--mode` is given, use that mode. Otherwise determine it automatically with the logic below (for inputs other than issues, the label conditions do not apply; judge by the title and body):

| Condition                                                                                    | Mode        |
| -------------------------------------------------------------------------------------------- | ----------- |
| (For an issue) the labels include `bug`, or the main purpose is fixing a defect              | `impl-only` |
| The labels include `documentation`, or the title contains "Spec" or "reverse engineering" ("リバースエンジニアリング") | `spec-only` |
| A small change that does not change the behavior in the Spec (one that falls under the exceptions in `rules/stdd-spec-first.md`; do not decide by how short the body is) | `quick`     |
| None of the above                                                                            | `full`      |

To modify a feature that already exists, update the Spec with `revising-specs`, and proceed with `impl-only` once that is done.

Show the result, and **if `--mode` was not given, ask the user to confirm**:

```
Run mode: <mode> (reason for automatic choice: <reason>)

Proceed in this mode? (y/n, or name another mode: full / spec-only / impl-only / quick)
```

Do not go to the next step until it is approved.

### Work mode (normal / emergency)

Separately from the run mode, there is a work mode. **The default is normal mode**, which goes through the phases below as they are.

- Only when the request explicitly says "emergency mode" ("緊急モード"), or it was chosen with `/choosing-work-mode`, declare emergency mode after creating the branch in Step 4,
  following the `choosing-work-mode` skill. **Do not switch to emergency mode on your own judgment.**
  If the request only expresses speed, such as "it's urgent", ask the user a single question about which work mode to use.
- On an emergency mode branch, decide which phases are not required from the table in `choosing-work-mode` §3
  (the Spec → tests → implementation order and the human review gates are not skipped). Report skipped phases as `SKIP (emergency mode)` in the completion report.

## Step 4: Create the branch and prepare the worktree

Read `project.primary_branch` in `.stdd.config.yml` as the branch to merge into.

```bash
# <primary_branch> is project.primary_branch in .stdd.config.yml
git fetch origin <primary_branch>
```

Generate the branch name from the title of the task description (the issue title, or the summary confirmed in Step 1): `<branch_prefix><kebab-case-summary>`, where `branch_prefix` is `workflow.branch_prefix` in `.stdd.config.yml` (default `claude/`).
Decide where to work from `workflow` in `.stdd.config.yml`.

- `worktree.enabled` is `true`: create a worktree with the script in `worktree.script` (follow the script's description for its arguments).
- `worktree.enabled` is `false` or not set: create a branch from `origin/<primary_branch>` in the current worktree.
- `devcontainer.enabled` is `true`: start the devcontainer of that worktree (pass `override_config` if set) and run all later commands inside it.

When working in a worktree, declare that worktree before launching subagents. Once it is declared, the hook
`worktree-lock-guard.sh` compares where subagents write and run commands with the declaration (without a declaration it checks nothing).

```bash
# <skill-dir> is the directory of this skill (.claude/skills/auto-implement for Claude, .agents/skills/auto-implement for Codex)
bash <skill-dir>/scripts/worktree-lock.sh lock --root <absolute path of the worktree>
```

To let subagents use a temporary directory, add `--allow <directory>`. When the work is done, release it with `unlock`.

## Step 5: Run the phases

The main session using this skill writes the Spec, implements and makes fixes. This work proceeds in order and builds on the conversation so far, so
do not split it out to subagents. Subagents are used only for reviews by eyes that have not seen how the work was written, and for isolating long output
(the criteria are in the STDD methodology, `packages/core/docs/skill-and-agent.md`).

| Who | Uses | Phase |
| --- | --- | --- |
| Main session | `documenting-requirements`, `generating-wireframes` | 1a Requirements |
| Main session | `documenting-tech-specs` | 1b Technical design |
| Main session | `documenting-plans` | 1.5 PLAN |
| Main session | [references/implementation.md](references/implementation.md) | 2 Tests and implementation |
| Separate context (parallel) | `requirements-reviewer` / `tech-specs-reviewer` | 1a / 1b reviews |
| Separate context (parallel) | `test-reviewer` | 2.5 Test review |
| Main session + separate context (parallel) | `reviewing-changes` (`qa-engineer`, `code-reviewer`, and reviewers chosen from the diff) | 3 and 4 Pre-PR review |
| Main session | Figma update, `recording-dev-feedback`, `create-pr` | 4.5, 4.8, 5 |

- Give reviewers the paths of the target files and of the Spec to judge against. Do not give them the reasons behind the decisions made while writing.
- By default, launch reviews that do not need each other's results at the same time (QA and each code review aspect, each document). If agent teams are available, use them by default (phases.md "How to launch").
- **Respect the human review gates**: in Phase 1a (requirements) and Phase 1b (technical design), once the reviewer's review has 0 `fix` findings, stop and ask for **the user's confirmation** (details in phases.md).
- Before starting, say in 1 or 2 sentences how you will proceed. After that, give a short update when entering a Phase, changing the approach, or starting something that takes time.
- The conversation gets long, so keep progress in the PLAN and in commits. Make it possible to resume from files even if the conversation is compacted.

For the detailed steps of each phase, see [references/phases.md](references/phases.md).
At the start and end of each Phase, record it (`pr-telemetry.sh mark`; phases.md "Phase records (process telemetry)").
Run the following phases in order, depending on the mode:

| Phase      | Name                          | full | spec-only | impl-only | quick |
| ---------- | ----------------------------- | ---- | --------- | --------- | ----- |
| Phase 1a   | Write requirements → human review gate 1 | ✓    | ✓         |           |       |
| Phase 1b   | Write technical design → human review gate 2 | ✓    | ✓         |           |       |
| Phase 1.5  | Write PLAN                    | ✓    |           | ✓         |       |
| Phase 2   | Implementation         | ✓    |           | ✓         | ✓     |
| Phase 2.5 | Test review            | ✓    |           | ✓         |       |
| Phase 3–4 | Pre-PR review (QA and code review) | ✓    |           | ✓         |       |
| Phase 4.5 | Figma update           | ✓    |           | ✓         |       |
| Phase 4.8 | Feedback stocktaking   | ✓    | ✓         | ✓         | ✓     |
| Phase 5   | Create PR              | ✓    | ✓         | ✓         | ✓     |

## Step 6: Completion report

Report the result in this format:

```
## Run complete

- **Target**: <`#<issue number> <title>` for a GitHub issue, otherwise a summary of the task>
- **Mode**: <mode> (work mode: normal / emergency)
- **Branch**: <branch-name>
- **PR**: <PR URL>

### Phase results
| Phase | Status | Notes |
|---------|------|------|
| Write requirements (REQUIREMENTS) | OK / SKIP | |
| Requirements review | OK / SKIP | |
| Human review gate 1 (requirements) | OK / SKIP | |
| Write technical design (TECH_DESIGN+TEST_PLAN) | OK / SKIP | |
| Technical design review | OK / SKIP | |
| Human review gate 2 (technical design) | OK / SKIP | |
| Write PLAN | OK / SKIP | |
| Write tests | OK / SKIP | |
| Test review | OK / SKIP | |
| Implementation | OK / SKIP | |
| Pre-PR review | OK / SKIP | Number of rounds and breakdown of finding dispositions (`review-ledger.sh summary`) |
| Figma update | OK / SKIP | |
| How reviews ran | agent teams / subagent | |
| Feedback stocktaking | OK / SKIP | Filed, recurred, and not filed because of the limit |
| Create PR | OK | |
| Process telemetry | OK / SKIP | |
```

## Error handling

- If a Spec or test phase (1a / 1b / 2.5) exceeds 3 fix loops, stop at that phase, commit and push the current state, and create a draft PR (it does not pass the pre-PR review gate, so prefix the command with a reason in `STDD_REVIEW_GATE_SKIP_REASON`)
- Describe the unresolved problems in the PR description and ask for manual handling
- The pre-PR review (Phase 3–4) runs up to 3 rounds by default (`review.max_rounds`). When the limit is reached, or findings on the same point keep recurring, ask the user to decide (`references/fixing.md` of `reviewing-changes`)

## Notes

- Give broad searches and log summaries to a subagent on the `models.mechanical` model (`packages/core/docs/model-selection.md`)
