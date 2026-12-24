<!-- translation-of: review-process.md sha256:bb97fcd0630ce9fefa170b480b61cf50a7c161a2fc3fb2590c82d884d6b90b49 -->
> This is a translation. The Japanese original is [review-process.md](./review-process.md).

# Pre-PR review

A chapter of the STDD methodology ([`stdd-methodology.en.md`](stdd-methodology.en.md)). It places the review before the PR is created, and defines the
setup, the records and the way to finish when the review runs over several rounds. The source of truth for the procedure is the `reviewing-changes` skill, and the source of truth for the ledger and the verdicts is
`scripts/review-ledger.sh` of the same skill.

## 1. Purpose and policy

If you review after creating the PR, the content of the PR changes each time a finding is fixed, and it becomes unclear who looked at which snapshot.
STDD therefore runs the review before the PR is created, records the findings in a ledger, fixes them, and then creates the PR.

- **Stop in only one place, right before the PR is created.** The conditions checked there are limited to 3 (§7).
  Incomplete records during the review do not stop the work; they only produce a warning.
- **Leave tests and mechanical checks to CI.** Completing the tests and checks locally is not a condition for creating the PR.
  The time needed to run everything locally, and the misjudgments when the result is used as a condition, outweigh the assurance gained.
- **Reviewers write only the assessment, and a script decides the disposition.** Even if reviewers differ in how they weigh findings,
  the decision on whether to fix does not vary.

To review an existing PR afterwards, use the same skill and specify the PR.

## 2. Flow

```mermaid
flowchart TD
    Impl[Finish tests and implementation] --> Collect[Collect the information once]
    Collect --> Start[Start a round<br/>Decide the roles from the diff]
    Start --> Review[Launch the roles in parallel]
    Review --> Ledger[Record the reports in the ledger<br/>A script decides the disposition]
    Ledger --> Fix{Any fix or file left?}
    Fix -- Local fixes --> Gate
    Fix -- Wide fixes --> Check[Fix acceptance check] --> Start
    Fix -- None --> Gate{Gate before creating the PR<br/>3 conditions}
    Gate -- Pass --> PR[Create the PR]
    Gate -- Fail --> Ledger
```

In auto-implement, Phase 3 (QA) and Phase 4 (code review) follow this flow. The Spec reviews (Phases 1a / 1b) and
the test review (Phase 2.5) are done within their own phases and are prerequisites for the human review gates.

## 3. Launching the roles

The diff decides the roles. In addition to the cross role, which is always launched, the consistency, requirements, technical design, test, code and security roles
are launched when the diff contains files that match them. The conditions can be changed with `review.triggers` (regular expressions on paths) in `.stdd.config.yml`.
Roles that were not launched, and the reasons, also stay in the ledger.

| Role | agent | What it looks at |
| --- | --- | --- |
| Cross | `qa-engineer` | Logic errors, boundary values and the impact of the change, across the whole change |
| Consistency | `qa-engineer` | The mapping Spec ⇔ test ⇔ implementation, tracing of requirement IDs |
| Requirements, technical design | `requirements-reviewer`, `tech-specs-reviewer` | Changed Specs |
| Test | `test-reviewer` | Changed tests |
| Conventions and quality, performance and error handling, security | `code-reviewer` (one per review aspect) | Changed implementation |

- The roles are launched in parallel by default. If agent teams are available, use them ([`skill-and-agent.en.md`](skill-and-agent.en.md) §2).
- The security aspect of `code-reviewer` covers security. There is no dedicated role with the attacker's viewpoint.
- The main session collects the information (the diff, the linked IDs, the Spec paths) once and hands it to all roles. It does not pass on the reasons for the decisions made while writing.
- **Independent review is only a recommendation.** If your environment can review with another model, run at least one role with another model.
  If not, run with the same model and record in the process telemetry that the review was not independent. Having several models try to break the same diff
  and comparing their results is likewise only a recommendation.

## 4. Criteria for judging findings

These criteria apply not only to the pre-PR review but to every STDD review (including Phases 1a, 1b and 2.5 of auto-implement).

For each finding, the reviewer writes four items, **trigger**, **frequency** (`always`, `conditional`, `rare`), **impact** (`critical`, `major`, `minor`) and **affected parties**, and
the **confidence level**. The guides for writing them are in `references/reporting.md` of `reviewing-changes`, which has separate guides for implementation, tests and harness, and
for the Spec (where the frequency means "does everyone who implements from this statement trip on it every time").

- Judge the impact by "when it occurs, can someone notice it, can it be undone, does it mislead someone's judgment".
- The kind (`product`, `harness`) and the scope (`global`, `multiple`, `single`) are decided mechanically from the diff and the affected parties.
  The kind depends on whether the diff contains only harness files (`review.harness_paths`). The scope depends on the number of affected parties and on
  words and paths that reach the whole (`review.global_words`, `review.global_paths`).
- The frequency and scope give the likelihood (`high`, `medium`, `low`), and the kind, likelihood and impact give the disposition (`fix`: fix it, `file`: file an issue, `may-defer`: may be deferred).
  **The two tables are kept only in `review-ledger.sh` and are not copied into documents** (`review-ledger.sh table` shows them).
- Findings are not given a severity, and overall verdicts by reviewers (PASS and so on) are not used. The impact value expresses only how serious it is when it occurs; the disposition decides whether to fix.
- **The condition for moving on or stopping is that there are 0 findings with the disposition `fix`** (and that each `file` finding has an issue). The end of the pre-PR review and
  the send-backs in Phases 1a, 1b and 2.5 are both decided by this condition.
- The main session may raise the four items but may not lower them.
- Findings from the security aspect are not assessed for frequency, because an attacker can create rare conditions themselves. The disposition is decided by the impact alone, and
  even `minor` is filed as an issue.
- The values are kept in English whatever the language. Scripts also convert values in ledgers that earlier versions wrote in Japanese.

**Relation to the confidence level**: the confidence levels (1 to 5) in `assessing-change-impact` §1 express how far a finding was confirmed.
The four items express how much trouble it causes if it occurs. They are different measures, so the ledger keeps both side by side (the confidence level is in the "Evidence" column).

The effect of these criteria has not been measured yet. They will be reviewed after aggregating the breakdown of dispositions and the number of rounds to completion from the process telemetry ([`feedback-loop.en.md`](feedback-loop.en.md) §5),
and checking whether deferred findings later became defects.

## 5. Confirm `fix` findings on code and tests by running

Among the findings of the test and code roles (`test-reviewer` and the 3 aspects of `code-reviewer`), those whose disposition is `fix`
require **confidence level 4 or higher (confirmed by running)**.

- The reviewer switches to the commit under review in its own worktree (`isolation: worktree`), runs the reproduction steps (commands), and
  attaches the intended output and the actual output. The main session runs the steps once more to confirm.
- When worktrees cannot be separated (Codex, or members of agent teams that work without separate worktrees), the reviewer uses the shell only for reading
  ([`discipline-automation.en.md`](discipline-automation.en.md) §3.1) and writes the steps. The main session runs them in a
  disposable worktree made from the reviewed commit. The worktree of the PR's branch is not touched ([`parallel-work.en.md`](parallel-work.en.md)).
- `fix` findings that could not be confirmed are listed separately as `unconfirmed` and do not count toward the exit conditions. Their number is reported per role in the process telemetry.
- Preferences on style, naming or structure, and risks that become a problem only with a future change, are not included in the findings of these roles.
- Findings on requirements and design cannot be confirmed by running, so their four items are set by the guide for the Spec. The confidence level condition does not apply to them.
- The main session also checks the findings of roles without a confidence level condition against the actual files. It does not change the Spec or the code to match
  a finding that contradicts the actual files. It records the finding with counterevidence (`file:line`) and tells the user that it was rejected.

This approach comes from `interrogate` and `arena` in [pstack](https://github.com/cursor/plugins/tree/main/pstack) (MIT).
It was rewritten to fit the phases of STDD and the constraints on reviewers.

## 6. Ledger and rounds

- The columns of the **ledger** are finding ID, round, role, the four items, kind, scope, likelihood, disposition (`fix`, `file`, `may-defer`, `unconfirmed`), status, and evidence (confidence level).
  It is kept outside the worktree (under the git common directory) and is not part of any commit or diff. `review-ledger.sh` does the writing.
- A **round** is run against one commit, the one at the time the round starts. Do not commit fixes in the middle of a round (a violation only produces a warning).
- Rounds are limited to 3 by default (`review.max_rounds`). `round start` does not start a round beyond the limit; the main session
  tells the user about the remaining findings and asks for a decision. To continue, the user's decision is recorded in the ledger as the reason (`--beyond-limit`).
  The idea of putting a limit on retries and returning repeated failures to a person follows the recommendation in
  [Unhobbling agent harnesses](https://claude.dev/blog/unhobbling-agent-harnesses/).
- The **fix acceptance check** is advice to follow before running another round, not a gate condition. Mutation runs, which break a fix on purpose and confirm that the tests
  fail, depend on the technology stack, so core does not automate them (use a mechanism if a plugin provides one). Sort the results into "fix", "confirmed that it is correct as it is" and "defer (reason)",
  and write them in the report.

## 7. Gate before creating the PR

Right before `gh pr create`, the hook `review-gate.sh` calls `review-ledger.sh gate` and checks the following 3 conditions.

1. **The content of the PR has been reviewed.** The commit reviewed in the last round is an ancestor of HEAD, and the commits after it are
   only the fixes that the fixed findings in the ledger point to (merges from the primary branch are excluded).
2. **No finding that should be fixed remains.** All findings with the disposition `fix` are fixed. Findings with the disposition `file` have an issue.
3. **No finding is missing from the records.** The reports of all launched roles are recorded, and all finding IDs at the end of the reports are in the ledger.

- The strength is `workflow.enforce_review_gate` (`off` / `warn` / `block`; default `warn`). Raise it to `block` after confirming that there are no false positives.
- For a PR that does not need a review (such as one that only fixes typos), prefix the command with `STDD_REVIEW_GATE_SKIP_REASON="<reason>"`.
- An exact match between the reviewed state and the content of the PR is not required. It would mean another round after every fix, and the review would never end.

## 8. Emergency mode

On a branch in emergency mode, you may skip rounds or stop after one, and a gate failure is only a warning
([`work-modes-and-limits.en.md`](work-modes-and-limits.en.md), `choosing-work-mode` §3).

## 9. Mapping of disciplines to automation

| Discipline | How it is checked | What is not automated, and why |
| --- | --- | --- |
| Create the PR only after it passes review (3 conditions) | The hook `review-gate.sh` and `review-ledger.sh gate` (test: `bash test/review-gate.test.sh`) | PRs created by means other than `gh pr create` (the web UI, the API) cannot be checked |
| Decide the disposition from the four items by the tables, and do not lower the four items | `add` / `raise` of `review-ledger.sh` | Whether the four items the reviewer writes are appropriate is a matter of judgment |
| Do not use a severity or overall verdicts by reviewers | Test `bash test/review-gate.test.sh` (confirms that the agents, auto-implement and reviewing-changes contain no severity format) | Wording within sentences is not checked |
| Keep the disposition tables in one place only | Test `bash test/review-gate.test.sh` (confirms that documents contain no rows of the tables) | — |
| Require confidence level 4 or higher for `fix` findings on tests and code | `review-ledger.sh add` / `derive` (below 4, the disposition becomes unconfirmed) | Whether it was actually run relies on what the main session declares |
| Do not commit fixes in the middle of a round | Warning from `review-ledger.sh round end` | Does not stop the work (the policy is not to make incomplete records a gate condition) |
| Fix acceptance check | Procedure in the skill (advice) | Not a gate. Mutation runs depend on the technology stack |
