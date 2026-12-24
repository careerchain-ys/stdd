# Development feedback rules

Rules for handling **process problems** that come up during development (missing instructions, repeated rework, defects an automated check could have caught, etc.)
as GitHub issues. **This document is the source of truth for the criteria.** The procedure is in
[`../SKILL.md`](../SKILL.md), and the thinking behind the whole mechanism is in `packages/core/docs/feedback-loop.md`.

Values such as label names, limits, and days can be changed under `feedback` in `.stdd.config.yml`. The text below uses the defaults
(read `dev-feedback` as `feedback.labels.base`, `priority:high` as `feedback.labels.priority_high`, and so on).

---

## 1. What to file

There is one criterion: **"Will the same thing happen in the next piece of work or in another feature?"** If it will, file it; if not,
handle it at the destination in the table below.

**File** (affects the process, conventions, skills, or agents):

- Coding or documentation practices are inconsistent (no convention covers it, or the clause is vague and was interpreted differently)
- Instructions in a skill or agent were insufficient, so the same rework or the same finding was repeated
- Matters decided case by case because templates and conventions have no place for them
- Assumptions that people supply verbally every time (could become a checklist or an automated check)
- Defects that passed review but that a script could have detected mechanically
- Places where the steps of the development flow differ from how work actually proceeds

**Do not file** (handled elsewhere):

| Problem | Destination |
| --- | --- |
| Error or gap in the feature's specification | Fix the Spec (REQUIREMENTS.md / TECH_DESIGN.md) |
| Implementation bug or missing test | Fix it in the PR in question |
| Undecided matter or pending decision | "To confirm" marker in the Spec (written as `documenting-requirements` defines) |
| Typo or formatting that can be fixed on the spot | Fix it on the spot |
| TODO limited to this piece of work | Task management within the session |

Work that is not a process problem but lies outside the PR in question (such as a bug in another feature) may be opened as a regular work issue
**without** `dev-feedback`. Only the presence of the label distinguishes the two.

## 2. Issue state (open = not yet applied)

An open `dev-feedback` issue **always means "not yet applied"**. Do not manage the state separately.

- **Close it once applied.** Write `Closes #<number>` in the body of the PR that changed the target (convention, template, skill, agent, check script, etc.),
  so that merging closes it automatically.
- **Do not close it when only part has been applied.** Remove the applied part from the body so that only the remaining work can be read.
- **If you decide not to apply it, close it as `not planned`.** Leave the reason in a comment before closing.
- **When merging issues, close as `duplicate`.** Write the number of the issue you keep in a comment, and write "Merged #<number>" on the one you keep.
- **Do not write `Closes` in the PR that filed the issue.** The change is not applied within that PR, so merging it must not close the issue.
- **Do not rewrite the body.** Only when a factual error is found, leave the original text and append a `Correction` (`訂正` in Japanese documents) comment.

## 3. Priority

**Decide by "does the loss from postponing it grow over time?", not by the amount of work.** Attach exactly 1 label.

| Priority | When to start | Criterion |
| --- | --- | --- |
| `priority:high` | Before starting the next unit of work | The cost of fixing it later jumps sharply. (1) Actual harm has already occurred (a broken state is on the primary branch, a value or decision was lost). (2) It can only be changed before a precedent sets or before others refer to it (the first example spreads to other features, IDs already referred to cannot be renumbered). (3) The same kind of problem keeps occurring (judge by the recurrence count in §6) |
| `priority:medium` | Before the number of features grows | The loss grows in proportion to the number of features. The effect is the same whenever it is introduced, but the later it is, the more there is to fix (new checks, reinforcing skills or agents, bringing templates up to date). Defects that human review rarely notices also go here, even without actual harm |
| Low | Do not start | **Do not file.** The loss is the same whenever it is fixed (a one-off decision on notation or location, a problem with an established workaround whose only harm is time, an impact confined to 1 file or 1 feature) |

- **Do not file low.** Filing does not reduce the loss; it only adds to what the stocktaking has to cover. If you judge an already open issue to be low,
  close it as `not planned` (an open issue that is "not yet applied, but will not be started" is incompatible with "open = not yet applied").
- **There is no mechanism for picking up later what was not filed.** Recurrence is counted from an existing issue (§6), so
  a problem that was not filed is a "first occurrence" again the next time. Not needing to be picked up again is the definition of low, and that is the reason for not filing it.
  If you feel you would want to pick it up again, it is not low, so judge again and make it medium.
- Set the priority when filing; it may be revised later (it is the current judgment, not a history).

## 4. Categories

A category is the kind of target. Attach all that apply (1 or more).

| Key | Label (default) | Typical targets |
| --- | --- | --- |
| `spec-format` | `category:spec-format` | Spec templates, document conventions, how IDs are assigned |
| `skill` | `category:skill` | Skill procedures, code examples, prohibited patterns |
| `agent` | `category:agent` | Agent definitions (scope, instructions, review aspects) |
| `automation` | `category:automation` | Hooks, check scripts, CI |
| `flow` | `category:flow` | Development flow (order of phases, assignment of skills and agents) |
| `coding-rules` | `category:coding-rules` | Coding conventions, common technical design |
| `other` | `category:other` | The target is not decided when filing. Write `TBD` (`未定` in Japanese documents) as the "Candidate target" in the body |

**The labels are the source of truth** for priority and category. Do not write them in the body (they would be maintained in two places).

## 5. Limit on filing

**One unit of work (1 PR) may file up to 5 issues** (`feedback.max_issues_per_pr`).

Do these 2 things before counting.

1. **Group.** Combine problems that point to the same target, or defects of the same kind, into 1 issue.
2. **If an issue already exists, make it a recurrence comment** (§6). A recurrence comment is not filing, so it does not count.

If you still exceed the limit, file up to the limit in descending order of priority and do not file the rest. Within the same priority,
put those that actually caused rework in this work first. **However, take "defects that review missed and a later stage found" first,
regardless of priority** (if the limit hid them, review itself would never improve). This is the order within the quota;
the quota does not grow.

- **The reason for the limit is that applying is the bottleneck.** Filing beyond the capacity to apply does not get things applied; it only adds
  effort for stocktaking and duplicate checks. Without a limit, the unapplied backlog grows without end.
- **Record the number not filed.** Without it, you cannot judge later whether the limit is too strict or too loose.
  Record the number in the process telemetry ([`../SKILL.md`](../SKILL.md) §5).
- Regular work issues without `dev-feedback` are not subject to the limit.

## 6. Recurrence and raising the priority

**When the same problem recurs, do not open a new issue.** Add a comment in the following form to the issue in question.

```text ja
再発 — YYYY-MM-DD（<ブランチ> ／ <PR>）: <一言>
Recurrence — YYYY-MM-DD (<branch> / <PR>): <one line>
```

- Write it in `project.language`. Counting covers both Japanese and English (so that the record stays continuous if the language is switched).
- **Start the first line with `Recurrence —` (`再発 —` in Japanese documents) at the beginning of the line.** A machine counts by the beginning of the line, so put no symbol or space before it.
- **If the issue is closed:**
  - Reopen one closed as `completed` (applied). It is evidence that the change was not enough, so do not split the history.
  - Reopen one closed by deferral (§7), that is, one with a `Deferred —` / `見送り —` comment later than the last reopen.
  - **Do not reopen one that a person decided to close as `not planned` / `duplicate`** (only leave the comment).
- **When there are 2 recurrence comments (`feedback.recurrence_to_high`), raise `priority:medium` to `priority:high`.**
  Filing is the 1st occurrence, so the 2nd comment is the 3rd occurrence of the same problem.
  - Count only comments written by repository members (`OWNER` / `MEMBER` / `COLLABORATOR`).
  - Only raise, never lower. Leave a priority that a person reset as it is until the next recurrence comment.

## 7. Deferral (keeping the backlog from growing too large)

Even with a limit on filing, the existing backlog does not shrink. **Among open `priority:medium` issues, close as `not planned` those with no activity for 14 days
(`feedback.stale_days`), on the view that their loss is not growing.**

- **Scope**: open issues with both `dev-feedback` and `priority:medium`. `priority:high` is excluded
  (it is a promise to start before the next unit of work, so inactivity is no reason for deferral).
- **Count the period without activity** from the latest of filing, reopening, and comments.
- **Do not close an issue if any of these applies.**
  - An open PR refers to it
  - It has an assignee (the sign that work has started; when you start, assign yourself, and when you let go, remove yourself)
  - A file in the repository refers to it as `#<number>` or by issue URL
  - Information needed for the judgment (labels, comments, references) cannot be retrieved
- **Leave 1 comment before closing.** Start the first line with `Deferred — YYYY-MM-DD` (`見送り — YYYY-MM-DD` in Japanese documents), and from the second line on write the criterion and what to do on recurrence.
- **A person applies deferral, at measurement time (`measuring-dev-process`). Do not automate it on a schedule.**
  Deferral and picking up again on recurrence have to work as a pair; if only one runs automatically, issues end up closed without anyone noticing.
  The script extracts candidates and applies the deferral (`dev-feedback.sh audit` / `close-stale`); a person decides when to apply it.
- **Do not relabel a deferred issue as low.** Low is not filed because it "does not need to be picked up again"; deferral closes an issue because it
  "has not recurred for a while", and if it recurs, §6 picks it up again.

## 8. Format for filing

- **Title**: a one-line summary. No prefix such as `FB:` (labels make the distinction).
- **Labels**: `dev-feedback` + 1 priority + 1 or more categories.
- **Body**: at the top, a table with the date recorded, the source, and the candidate target (added by `dev-feedback.sh file`), followed by the 3 headings of
  [`../templates/issue-body.md`](../templates/issue-body.md) (What happened, Why it matters, Proposal; in Japanese documents "現象", "なぜ問題か", "提案").
  - Write "What happened" concretely enough to reproduce (files, agent names, actual exchanges). Do not file impressions.
  - Write in "Proposal" what to add or change in the target, down to the direction of the wording. If you cannot decide, list the options.
  - Link to files in the repository by absolute URL (relative links do not resolve in issue bodies).
- **Do not use issues to store the text of conventions.** For a long draft convention, write only the gist, and write the final wording in the target.

## 9. Applying and closing

Apply the change in **a separate unit of work (a separate PR)** from the filing.

1. Choose the issue to start (from `priority:high`).
2. Assign yourself (`gh issue edit <number> --add-assignee @me`).
3. Change the target. The full text goes in the target; the issue keeps only the gist and the target.
4. Write `Closes #<number>` in the PR body. If only part is applied, do not write it; reduce the issue body to the remaining work.
5. Check whether other open issues relate to the target you changed.
