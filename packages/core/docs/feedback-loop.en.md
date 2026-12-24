<!-- translation-of: feedback-loop.md sha256:a76c9add9b226fa91cbbb8a208dc439fb412316c465eca2da0d8c35e0485fc75 -->
> This is a translation. The Japanese original is [feedback-loop.md](./feedback-loop.md).

# Collecting feedback and the improvement loop

A chapter of the STDD methodology ([`stdd-methodology.en.md`](stdd-methodology.en.md)). It defines the mechanism for continuously improving the development process itself
(skills, agents, hooks, check scripts, conventions, templates) based on actual development results.

## 1. Purpose

Collect where developers and AI agents got stuck, and what took time, **within the flow of development, without relying on interviews**.
Aggregate the collected problems and durations periodically, decide the next improvement, and confirm with the same metrics whether that improvement worked.

Relying only on interviews and retrospective meetings leads to the following.

- Only events that people remember become problems, and small rework that keeps happening stays invisible.
- When an improvement is introduced, there are no numbers to compare to see whether it worked.
- The same improvement idea comes up again and again, because nobody knows why it was rejected before.

## 2. The whole loop

```mermaid
flowchart LR
    subgraph Work["Unit of work (1 PR)"]
        Dev[Spec → tests → implementation<br/>phase records: mark]
        Review[Review]
        Triage[Stocktaking of problems<br/>recording-dev-feedback]
        PR[Create the PR<br/>post process telemetry]
        Dev --> Review --> Triage --> PR
    end
    Issues[(Problem issues<br/>open = not yet applied)]
    Tel[(Process telemetry<br/>in PR comments)]
    Triage --> Issues
    PR --> Tel
    Measure[Periodic aggregation and effect measurement<br/>measuring-dev-process]
    Issues --> Measure
    Tel --> Measure
    Registry[(Improvement registry)]
    Measure <--> Registry
    Measure --> Improve[Implement improvements<br/>separate unit of work]
    Improve -- "Closes #issue" --> Issues
    Improve --> Dev
```

| Mechanism | Handled by | Location |
| --- | --- | --- |
| Filing problems | `recording-dev-feedback` skill | GitHub issues (`feedback.labels.base` label) |
| Process telemetry | `create-pr` skill (`scripts/pr-telemetry.sh`). Phases are recorded by `auto-implement` and others | PR comments |
| Periodic aggregation and effect measurement | `measuring-dev-process` skill (`scripts/collect.sh`) | Report (Markdown) |
| Registry of improvement measures | `measuring-dev-process` skill | `feedback.registry` (default `docs/process/improvement-registry.md`) |

The source of truth for the rules on problems (what to file, priority, limit, recurrence, deferral) is
`recording-dev-feedback/references/feedback-rules.md`. This chapter describes the background and the thinking behind the design.

## 3. Filing problems

**Once only, after the review is finished and before creating the PR**, take stock of the process problems that arose in the work and file them.

- **Only process problems are covered.** Insufficient instructions, repeated rework, ad hoc decisions, defects that an automated check could have prevented.
  Errors in the specification of the target feature and implementation bugs are fixed in the Spec or in that PR (handled within the one-way flow of STDD).
- **Do not file in the middle of the work.** When you notice a problem, it is not yet decided whether it can be fixed within that PR.
- **Appending to a single Markdown file is not used.** Several parallel PRs would edit the same file and conflict,
  which gives people a reason to avoid filing. Items already applied would stay in the file, and "listed = not yet handled" would not hold either.
  With issues, `Closes #<number>` in the PR that applied the change closes them automatically, so "open = not yet applied" holds.
- **The script (`dev-feedback.sh`) verifies the labels, the limit, the format of recurrence comments and the decision to raise the priority.**
  People and AI only judge what to file.

## 4. Keep the backlog from growing too large

**Applying is more of a bottleneck than filing.** Every piece of work adds issues, but applying them takes a separate unit of work.
Without rules, the unapplied backlog grows without limit, and only the effort of duplicate checks and stocktaking increases. So the following 3 rules are set together.

| Rule | Content | Reason |
| --- | --- | --- |
| Do not file low priority | Do not file a problem whose "loss is the same whenever it is fixed" | Filing does not reduce the loss; it only adds to the backlog |
| Limit per PR | 5 by default. Group before counting, and do not count recurrence comments | Matches the inflow to the capacity to apply. The number not filed is recorded, so that whether the limit is appropriate can be checked later |
| Deferral | Close `priority:medium` issues with no activity for 14 days as `not planned`. Reopen them on recurrence | Reduces the backlog already piled up. Recurrence is the route for picking them up again |

Priority is decided not by the amount of work but by **"does the loss from postponing it grow over time?"**.
When the same problem reaches 2 recurrence comments, raise it to `priority:high`.

**Deferral is not automated on a schedule; a person applies it at aggregation time.** Deferral and picking up again on recurrence have to work as a pair.
If only the picking up fails to run, for example because of CI permissions, issues end up closed without anyone noticing.
The script extracts the candidates and rechecks the conditions right before closing, and a person decides when to apply it.

## 5. Process telemetry

**Right after creating a PR, post the phase records of that PR as a PR comment.** Post it even for a PR that skipped review
(if the PRs without a post are concentrated in a particular type, the conclusions of the aggregation are distorted).

The items are kept to a minimum. The items from `review.findings` down are read from the ledger of the pre-PR review (`reviewing-changes`), and are `null` if there is no ledger.

| Item | Content | Source |
| --- | --- | --- |
| `head_sha` / `base` / `pr` | Which snapshot the record is for | `gh pr view` |
| `size` | Number of changed files, added lines, deleted lines and commits | `gh pr view` |
| `duration_min.lead_time` | Minutes from the first record or the first commit to the post | Phase records and git |
| `duration_min.steps` | Minutes per phase (`spec` / `plan` / `test` / `implement` / `qa` / `review`) | Phase records (`pr-telemetry.sh mark`) |
| `review.rounds` | Number of reviews | The larger of the phase records and the number of rounds in the ledger, or as declared |
| `review.findings` | Number of findings in the ledger of the pre-PR review, with a breakdown by disposition (`total` / `fix` / `file` / `may_defer` / `unconfirmed`). `null` if there is no ledger | `review-ledger.sh summary` ([`review-process.en.md`](review-process.en.md)) |
| `review.independent` | Whether a different model did the review (`true` / `false`, or `"mixed"` if it varies by round) | Same as above |
| `review.unconfirmed` | Number, per reviewer, of `fix` findings on tests and code that became `unconfirmed` because they could not be confirmed by running | Same as above |
| `review.exempt` | The category of the reason for not reviewing (`typo_format_only` / `link_fix_only` / `regenerate_only` / `user_waived`). For PRs in emergency mode, `emergency` whether or not there was a review ([`work-modes-and-limits.en.md`](work-modes-and-limits.en.md)) | As declared |
| `feedback` | Result of the stocktaking (number filed, number of recurrence comments, number not filed because of the limit) | Records of `dev-feedback.sh` |

The thinking behind the design:

- **A value that could not be measured is `null`, distinct from 0.** Reading a phase without records as "0 minutes" gives the false impression that it got faster.
- **The location is PR comments, not the repository.** A record file that gets committed causes conflicts between parallel PRs, just like a ledger file of problems.
  Aggregates across PRs are not stored; they are derived from the PR comments at each aggregation.
- **Phase records are kept outside the worktree** (under the common git directory). They appear in neither commits nor diffs.
- **After posting, read it back to confirm.** A command that succeeds does not guarantee that the comment can be read from the PR.
- **PR comments are self-reported and unsigned.** The aggregation reads only comments by repository members, but this is not a mechanism that prevents forgery.
  Treat them as material for reading trends, and open the PR to confirm when you base a decision on them.
- **For metrics specific to the review phase**, version 2 of `schema` added only what can be read from the ledger of the pre-PR review ([`review-process.en.md`](review-process.en.md))
  (the number of findings with the breakdown by disposition, independence, and the number unconfirmed). Things such as the time taken per reviewer or
  the share of fixes that introduced new defects are not included. The aggregation can also read version 1 records.

## 6. Periodic aggregation and effect measurement

There is no fixed interval. Run it when the backlog becomes a concern, or some time after measures were introduced. One cycle proceeds in the following order.

1. **Collect** — Aggregate over a window with the collection script. Do not write throwaway scripts for each aggregation (definitions drift and the results cannot be compared).
2. **Question the instruments** — Before reading the numbers, check the definitions of the aggregation, bias in the input, and gaps in the population.
3. **Judge the previous measures** — Using the metrics written in the registry, give one of: worked / partial / did not work / offset / not measurable / pending.
   Do not round "not measurable" to "did not work".
4. **Identify bottlenecks** — Take the top items on 3 dimensions: time, stalls, and repetition.
5. **Clean up the backlog** — Fix inconsistent labels, raise priorities, and apply deferrals.
6. **Check what exists before proposing** — Check against the mechanisms on the current primary branch, past decisions and rejected ideas before presenting a proposal.
   If an existing mechanism does not work, the proposal is to "fix the reason it does not work", not to create a new one.
7. **Report and update the registry.**

### Registry of improvement measures

For each measure, keep **the target metric and the history of verdicts**. In the same place, also keep the decisions that set the direction of measures, rejected ideas, and known problems with the instruments.
Do not delete rows of measures. Measures that did not work also serve as a record that keeps the same idea from being proposed again.

## 7. Mapping of disciplines to automation

When disciplines are only written as text, they are followed less as more agents and people are involved. The disciplines added in this chapter are
verified automatically by the following means. For those not automated, the reason is recorded.

| Discipline | Means of checking | Part not automated and why |
| --- | --- | --- |
| Take stock of problems before creating the PR | The skill procedure (`auto-implement` Phase 4.8). `pr-telemetry.sh verify` warns if there is no record of the stocktaking | What to file needs judgment, so it is not automated |
| Do not file low priority | `dev-feedback.sh file` rejects `low` | Deciding the priority itself needs judgment |
| Exactly 1 priority, and 1 or more categories | `file` fixes the labels it attaches. `audit` lists those attached by hand | The route where a person files from the web can be checked with GitHub Actions, but `stdd init` does not distribute `.github/`, so this is not a default |
| Limit per PR | `file` counts by the source branch and stops when the limit is reached | — |
| Format of recurrence comments, and reopening and raising the priority on recurrence | `dev-feedback.sh recur` fixes the format, and reopens and raises the priority according to the rules | — |
| Deferral | `audit` lists the candidates, and `close-stale` fetches the conditions again right before closing | A person decides when to apply it (§4) |
| Post telemetry for every PR | `create-pr` runs `pr-telemetry.sh post`, then reads it back from the PR to confirm. If that fails, PR creation is not treated as complete | It is not a required check in CI (it is not serious enough to stop a PR from being created; gaps show up as "PRs without telemetry" in the aggregation) |
| Declare the reason for a PR that was not reviewed | `post` stops when there is neither a review record nor a declaration. Only the listed categories are accepted | — |
| Check existing mechanisms, decisions and rejected ideas before proposing | The procedure of `measuring-dev-process` and the columns of the table in the report | It needs judgment, so it is not automated |

## 8. Settings

Adjust with `feedback` and `telemetry` in `.stdd.config.yml` (defined in `packages/core/schema/.stdd.config.schema.json`).
Every value has a default, so it works right after introduction.

```yaml
feedback:
  enabled: true
  labels:
    base: "dev-feedback"
    priority_high: "priority:high"
    priority_medium: "priority:medium"
    category_prefix: "category:"
  max_issues_per_pr: 5
  stale_days: 14
  recurrence_to_high: 2
  registry: "docs/process/improvement-registry.md"
telemetry:
  enabled: true
```

- This assumes GitHub issues, PR comments and the `gh` command. In an environment where they are not available, the skills skip filing and posting and move on.
- Create the labels with `dev-feedback.sh setup` before filing the first issue (idempotent).
- If people file from the web, put `recording-dev-feedback/templates/dev-feedback.yml` in `.github/ISSUE_TEMPLATE/`.
