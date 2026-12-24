---
name: recording-dev-feedback
description: |-
  Takes stock of process problems that came up during the work (missing instructions, repeated rework, ad hoc decisions, defects an automated check could have caught) and files them as GitHub issues. Turns a problem that already has an issue into a recurrence comment and keeps to the limit per PR. Errors in the feature's spec and implementation bugs are out of scope.
when_to_use: |-
  Stocktaking after review and before creating the PR (such as Phase 4.8 of auto-implement). When asked to "file feedback", "record development problems", "dev-feedback", 「フィードバックを起票して」「開発の課題を記録して」「dev-feedback」. Do not file problems noticed at other stages on the spot; carry them over as notes.
allowed-tools: Read, Grep, Glob, Bash
---

# Record development feedback

File **process problems** that came up during the work as GitHub issues.

- **[`references/feedback-rules.md`](references/feedback-rules.md) is the source of truth for the criteria.** This skill holds only the procedure and does not
  repeat the criteria (read and apply the rules for what to file, priority, categories, the limit, and recurrence).
- Operate through the bundled `scripts/dev-feedback.sh` (`dev-feedback.sh` below; path relative to this skill's directory).
  The script checks labels, the limit, the recurrence comment format, and promotion, so do not use `gh issue create` directly.
- The scope of this skill **ends at filing**. Changes are made in a separate unit of work, and the PR that makes them closes the issue with `Closes #<number>` (rules §9).

If `feedback.enabled` in `.stdd.config.yml` is `false`, this skill does nothing and ends.

## 0. Check the prerequisites

```bash
bash <skill_dir>/scripts/dev-feedback.sh check
```

- If it says labels are missing, run `dev-feedback.sh setup` (idempotent; on the first run after introduction, this creates them).
- If `gh` is missing or not authenticated, do not file, and tell the user why. Do not block creating the PR.

## 1. When to do it

**Do it once, after review and before creating the PR.** Do not do it on an emergency mode branch (`choosing-work-mode`)
(the phases differ from usual, so it tells you little about process problems).

- **Do not file problems noticed during the work on the spot; carry them over as notes.** When you notice one,
  it is not yet settled whether it can be fixed within that PR. If you file first and then fix it in the PR, "open = not yet applied" breaks down,
  and the stocktaking picks up the same thing and files it twice.
- When the user explicitly tells you to file, file at that point.
- **The main session (this session) does the filing.** Do not let subagents such as reviewers
  file (have them write what they noticed in their completion reports, and pick it up here).

## 2. Stocktaking

Look back over the whole work (writing the Spec, implementation, review) and pick up the following 4 kinds. If the conversation is long, also use the git history.

1. **Corrections from the user**: practices or ways of working where the user said "not like that" or "I say this every time"
2. **Repeated rework**: review aspects redone 2 or more times for the same finding, errors fixed again and again for the same cause
3. **Ad hoc decisions**: matters you decided yourself because no convention covers them, assumptions supplied verbally
4. **Things a check could have caught**: defects that passed review but that a script could have detected mechanically

```bash
# Aid: what was done on this branch (<primary_branch> is project.primary_branch in .stdd.config.yml)
git log --oneline origin/<primary_branch>...HEAD
git diff origin/<primary_branch>...HEAD --stat
```

Sort what you picked up by rules §1 and **keep only what should be filed**. Fix errors in the feature's Spec and implementation bugs
on the spot (in the PR in question) without filing. When in doubt, do not file. Do not file anything that counts as low priority (rules §3).

## 3. Group, then check for existing issues

1. **Group.** Combine defects with the same target or of the same kind into 1 issue.
2. **Look for existing issues.** Look at closed ones as well as open ones (those closed by deferral are picked up again on recurrence).

```bash
# Pass the search words through a variable (a ' in the words would end the quotes early)
KW='<keywords of the problem>'
gh issue list --label <feedback.labels.base> --state all --limit 50 --search "\"$KW\"" \
  --json number,title,state,stateReason --jq '.[] | "#\(.number)\t\(.state)\t\(.stateReason)\t\(.title)"'
```

3. **If one exists, make it a recurrence comment** (it does not count toward the number filed). The script decides on reopening and raising the priority according to rules §6.

```bash
bash <skill_dir>/scripts/dev-feedback.sh recur <number> --note "<one line>"
```

## 4. Apply the limit and file

Apply the **limit** (rules §5; `feedback.max_issues_per_pr`, default 5) to what remains, and file in descending order of priority.
Regardless of priority, start with defects that review missed and that were found at a later stage.

Write the body to a temporary file under the 3 headings of [`templates/issue-body.md`](templates/issue-body.md) (What happened, Why it matters, Proposal; in Japanese documents "現象", "なぜ問題か", "提案")
and pass it to the script. The script puts a table with the date recorded, the source (branch, PR), and the candidate target at the top.

```bash
bash <skill_dir>/scripts/dev-feedback.sh file \
  --title "<one-line summary>" \
  --priority high|medium \
  --category <category key>[,<category key>...] \
  --target "<path of the target; omit if undecided (becomes TBD)>" \
  --body-file <body file>
```

- The category keys are `spec-format` / `skill` / `agent` / `automation` / `flow` / `coding-rules` / `other` (rules §4).
- If the limit has been reached, it stops with exit 2. **Do not file the rest; just keep count of them.**
- Write "What happened" concretely enough to reproduce, and "Proposal" down to the direction of the wording to add to the target. Refer to files in the repository by absolute URL.

For work that is not a process problem but lies outside the PR in question (such as a bug in another feature), do not use this script;
open a regular issue without `dev-feedback` (not subject to the limit).

## 5. Record the end of the stocktaking

**Run this even with 0 issues** (without a record, the PR cannot be told apart from one where no stocktaking was done). Pass the number not filed because of the limit.

```bash
bash <skill_dir>/scripts/dev-feedback.sh triage --skipped <number not filed because of the limit>
```

The record goes into the process telemetry (posted by `create-pr`), so whether stocktaking was done and the counts can be aggregated later.
Put the 1 line the command prints into "Notes" ("備考" in Japanese documents) in the PR body.

## 6. Report

Include the following in the completion report.

- Number, summary, and priority of the issues filed
- Numbers of the existing issues that got a recurrence comment (say so if they were reopened or promoted)
- Result of applying the limit ("the limit was not reached" / "the limit was reached and N were not filed")
- What was handled within the PR in question without filing (so that the user can check whether that judgment was sound)

## What not to do

- Do not edit the targets (conventions, templates, skills, agents, check scripts) in this skill. Do not mix filing and applying in the same PR.
- Do not close issues. The PR that applies the change closes them, or the person who decided on deferral (`measuring-dev-process`).
- Do not write the numbers of issues you filed in `Closes` of the PR (they are not applied in this PR).
- Do not write priority or category in the body (the labels are the source of truth).
