<!-- translation-of: discipline-automation.md sha256:544c5dd00f0268ce3e6afcd870e54466b741876f523a03af8fcf04baffdfe645 -->
> This is a translation. The Japanese original is [discipline-automation.md](./discipline-automation.md).

# Automating disciplines

A chapter of the STDD methodology ([`stdd-methodology.en.md`](stdd-methodology.en.md)). It defines how hooks, check scripts and
skill procedures verify the disciplines written in conventions and skills. Follow the procedure in this chapter when you add a new discipline.

## 1. Purpose

Many STDD disciplines are written as text in conventions and in skill and agent definitions. Whether a written discipline is followed is left to
the agent's judgment, so the more agents and phases there are, the less it is followed. Even an operation explicitly forbidden in the request can
happen again as the same violation by another agent. On top of that, most violations cannot be recognized from the deliverables (if an agent edits a file in the wrong worktree,
the edit succeeds as long as a file with the same name exists there).

For this reason, STDD does not add a discipline as text alone. It adopts the discipline together with the automation that verifies it.

## 2. Policy

### 2.1 Add a discipline together with its automation

When you write a new discipline in a convention, skill or agent, consider at the same time how to verify it automatically. Choose from the following 4 means,
listed from the most effective.

| Order | Means | Suited to |
| --- | --- | --- |
| 1 | A hook before tool execution (PreToolUse) that reports or stops the violating operation on the spot | What can be judged from the literal text of the operation (the file being edited, the command being run) |
| 2 | A check script that detects violations (run locally, at pre-push and in CI) | What can be judged from the state of the deliverables (document structure, ID mapping, generated files matching their source) |
| 3 | A verification step built into a skill procedure | What needs judgment, but where the time to verify can be fixed |
| 4 | Text only | What none of the above can verify |

For a discipline where you chose 4, record why it is not automated (it needs judgment and a machine cannot decide, it is not worth the effort, the way STDD is distributed
means it cannot reach the target project, and so on). Write the reason in the same place as the discipline, or in the "Mapping of disciplines to automation" table of the chapter on that mechanism
(example: [`feedback-loop.en.md`](feedback-loop.en.md) §7).

When defects of the same kind keep turning up in review, do not add instructions for the reviewers; write a check script.
Even with more instructions, the same oversight happens with another reviewer.

### 2.2 What to decide when automating

When you add a hook or a check, decide the following 3 points as well.

1. **Whether to report or stop on a violation.** Make the strength switchable in `.stdd.config.yml` (`off` / `warn` / `block`).
2. **Whether to pass or stop when the hook itself fails.** Decide what happens when there is no configuration, the input cannot be read, or a required command is missing, and
   write it at the top of the script. STDD hooks pass as a rule (a broken hook that stops all work does more harm).
3. **Whether the message on a violation shows what to do.** Write it so that the message alone tells the reader what the violation is, what to do about it, and what to do when an exception
   is needed.

### 2.3 Keep the number of blocking checks small, and start with warnings

Automation has a cost. When a false positive stops correct work, people start using the exception route routinely, or disable the check
altogether. So proceed as follows.

- Make `warn` the default strength of a new hook. Raise it to `block` at the project's discretion, after confirming that there are no false positives.
- Limit `block` to checks where a violation causes a large loss and the judgment is unlikely to be wrong.
- For a check that can have legitimate exceptions, provide a way to pass by leaving a reason (example: `STDD_FULL_TEST_REASON="<reason>"` for running all tests).

### 2.4 What hooks cannot do

- A hook can only return "a note in the context" or "allow / deny". It cannot run a skill on the agent's behalf.
  The role of a hook is to remind the agent of the discipline right before the work. The source of truth for a discipline stays in the convention, skill or agent definition.
- A hook sees only the string passed to the tool. It cannot judge child processes started from inside a script, or
  the result of shell expansion. Hooks prevent careless violations, not deliberate evasion.
- Hooks have no effect under settings that approve confirmations automatically, or in execution environments that do not load hooks. The last line of defense is CI checks and human review.

### 2.5 Levels for product code and levels for the harness

The 4 means in §2.1 verify the disciplines of the harness (conventions, skills, agents, hooks). For mistakes that agents repeat in
product code, use a separate set of levels. The higher the level, the more effective it is, and if a higher level can close off the mistake, the lower ones are not needed.

| Level | Product code | Harness (§2.1) |
| --- | --- | --- |
| Make it impossible | Structure (give each piece of state a single owner, provide only one way to do a task, replace lists synchronized by hand with generation from the source of truth) | Keep the source of truth in one place, and verify by a check that generated files match it (`check:adapters` and so on) |
| Make it unwritable, or stop it on the spot | Types, lint | Hooks |
| Detect it in the deliverables | CI checks, behavior tests | Check scripts (pre-push, CI) |
| Fix the time to verify | — | Verification steps in skills |
| Text only | Documents, conventions | Text |

- Which side a mistake belongs to depends on **where it happened**. Close off errors in how code is written at the product levels, and skipped phases or
  edits outside the allowed scope at the harness levels.
- At either set of levels, confirm that a new check **fails on a mistake that actually happened** before you introduce it (step 4 in §5).
- The procedure for finding repeated mistakes and choosing the level is in the `correcting-repeated-mistakes` skill.

## 3. Hooks provided by STDD

| Hook | Discipline it verifies | Setting (default) | Target |
| --- | --- | --- | --- |
| `spec-first-check.sh` | Update the Spec and tests before the implementation | `workflow.enforce_spec_first` (`warn`) | Edits to implementation files |
| `agent-scope-guard.sh` | A reviewer does not modify the worktree under review. If the worktree is not separate, the shell is used only for reading | `workflow.enforce_agent_scope` (`warn`) | Edits and shell commands of reviewer subagents |
| `worktree-lock-guard.sh` | A subagent works inside the specified worktree | `workflow.enforce_worktree_lock` (`warn`) | Edits and shell commands of subagents in a session that declared a worktree |
| `test-scope-guard.sh` | Narrow the tests when confirming Red / Green. Running all tests is the job of the QA phase, pre-push and CI | `workflow.enforce_test_scope` (`warn`) | Running `commands.test` without narrowing the target |
| `pre-push-check.sh` | Pass the tests, the build and the traceability audit before pushing | `traceability.enforce` and others | `git push` |
| `review-gate.sh` | Create a PR only after it has passed review (the 3 conditions in [`review-process.en.md`](review-process.en.md) §7) | `workflow.enforce_review_gate` (`warn`) | `gh pr create` |
| `work-mode-prompt.sh` | Enter emergency mode only when the user explicitly says so | `emergency_mode` | User messages |

The comment at the top of each script is the source of truth for the details and limits of its judgment. Hooks are registered in `.claude/settings.json` for Claude and
in `.codex/hooks.json` for Codex (generated by `scripts/build-adapters.mjs`). `pre-push-check.sh` is registered only for Claude.

### 3.1 Restricting writes by reviewers (`agent-scope-guard.sh`)

This hook covers only the `requirements-reviewer` / `tech-specs-reviewer` / `test-reviewer` / `code-reviewer` subagents.
The main agent and the QA agent are not covered. The main session writes design documents and implementation using skills
([`skill-and-agent.en.md`](skill-and-agent.en.md)), so this hook does not verify the scope of the writing side.

What it protects is that "a reviewer does not modify the worktree under review", not that "a reviewer runs nothing". If running things were forbidden,
findings would be nothing but guesses. So instead of preventing all writes, STDD separates the worktrees and detects writes to the original worktree.

- **When isolated** (the git toplevel of the subagent's cwd differs from the toplevel of `CLAUDE_PROJECT_DIR`; this is a
  `test-reviewer` or `code-reviewer` launched with `isolation: worktree`): the shell passes. A write is a violation only when the git toplevel of its destination is the same as the worktree under review.
  Claude can create worktrees inside the path of the worktree under review (`.claude/worktrees/`), so the hook does not judge by path prefix.
- **When not isolated, or when `CLAUDE_PROJECT_DIR` is not set** (Codex, agent teams members that run without a separate worktree, and so on):
  a write is a violation regardless of its destination, and the shell may run only a single command that fully matches the read-only allowlist. Anything that contains chaining, pipes, redirects or substitutions
  is a violation. If commands were allowed by their leading name alone, chaining or write options could get around the discipline.
- **What the hook cannot prevent**: an isolated shell modifying the original worktree through an absolute path. The main session detects this at integration by
  confirming that `git status --porcelain` and HEAD are the same as before the launch ("Separate worktrees" in phases.md of `auto-implement`).

For a subagent launched with a name, or for an agent teams member, `agent_type` in the input may contain the given name.
For this reason, a name that consists of the agent name followed by "-" and more (such as `code-reviewer-security`) is also treated as a reviewer. When you name a reviewer,
start the name with the agent name.

### 3.2 Checking the place of work (`worktree-lock-guard.sh`)

The side that launches the subagent (the main agent) declares the worktree to work in. The declaration is made with
`scripts/worktree-lock.sh lock` of the `auto-implement` skill and is stored under the common git directory (it is not included in commits).
For subagents of a session that made a declaration, the hook verifies that write destinations and the directories where shell commands run are inside the declared worktree. It does nothing for
sessions without a declaration.

Asking the one who has the wrong worktree to report where it is working would not prevent the mistake, so the launching side makes the declaration. Commands that leave the worktree through a relative path
(such as `../other`) are not judged.

### 3.3 Holding back runs of all tests (`test-scope-guard.sh`)

The hook reports when `commands.test` is run without passing any target (an argument that does not start with `-`). It does not cover `qa-engineer`, whose role is to
run all tests, or runs prefixed with a reason. Tests started inside the pre-push hook or CI do not go through the hook, so they are
not affected. How to select the tests to run from a diff depends on the technology stack, so STDD itself does not provide it
(provide it as a plugin if needed).

### 3.4 Checks in CI (`ci-check.sh`)

Hooks only work on local agents, so the same checks are run in CI before a merge. STDD divides the work as follows.

| Part | Who takes care of it |
| --- | --- |
| What to check | `scripts/ci-check.sh` of the `setting-up-ci` skill. It runs typecheck, lint, test and build from `commands` in every `apps[]` entry, and runs `trace-audit.sh` once |
| Runtime environment (language versions, dependencies, DB) | The `setting-up-ci` skill inspects the target project and drafts a workflow. If CI already exists, it proposes adding a step instead of replacing it |
| Conditions for merging (required checks, code owners) | The administrator of the target project sets them. They are permission settings of the repository, so the agent does not change them |

`ci-check.sh` is the last line of defense, so unlike the hooks it fails, rather than passes, when it cannot judge.

- It fails when the configuration file, `apps[].path` or `commands.test` cannot be read, or when the directory of an app does not exist.
- If an optional command (such as lint) is not set, it shows that the check was not performed.
- If a check fails, it still runs the rest and lists the failed checks at the end.
- Whether gaps in the traceability audit cause a failure follows `traceability.enforce` (a failure only with `block`).

## 4. Mapping of disciplines to automation

The disciplines adopted in each chapter and the means that verify them. When you add a new discipline, add a row here or to the mapping table in the chapter on that mechanism.

| Discipline | Means of checking | Part not automated and why |
| --- | --- | --- |
| Update the Spec and tests before the implementation | Hook `spec-first-check.sh`. The scope of impact by ID is checked with `trace-audit.sh` | Whether a change alters the behavior in the specification needs judgment |
| Pass type checks, lint, tests, the build and the traceability audit in CI before merging | `ci-check.sh` (§3.4) | The CI runtime environment depends on the technology stack, so the skill drafts it. Making the check required needs administrator permission, so STDD only shows the steps |
| Carry IDs through requirements, design, tests and implementation | Check script `trace-audit.sh` (pre-push, CI) | — |
| The paired document takes up the rows and response codes of a design document with nothing missing and nothing extra | The table matching in `trace-audit.sh` ([`id-chain.en.md`](id-chain.en.md)) | Agreement in meaning (such as a wrongly summarized acceptance criterion) cannot be judged, so it is read in review |
| Check scripts do not pass on 0 items or on tables they cannot read | Behavior tests (`test/trace-tables.test.sh` and others; `docs/config-driven-authoring.md` §9) | — |
| A reviewer does not modify the worktree under review | Hook `agent-scope-guard.sh`, plus comparing `git status --porcelain` and HEAD at integration | The hook cannot prevent writes through an absolute path from an isolated shell; the comparison detects them. A subagent launched with a name that does not start with the agent name cannot be judged (§3.1) |
| Findings on tests and code that may be a `fix` come with a reproduction | The main session reruns the reproduction at integration (phases.md of `auto-implement`) | Whether it is sufficient as a reproduction needs judgment |
| Distributed agents do not get tools for writing | Test `test/agent-roles.test.mjs` ([`skill-and-agent.en.md`](skill-and-agent.en.md)) | — |
| A subagent works in the specified worktree | Hook `worktree-lock-guard.sh` and the declaration script | Whether to make the declaration is left to the procedure of the launching side (`auto-implement` Step 4) |
| Narrow the tests when confirming Red / Green | Hook `test-scope-guard.sh` | How to choose which tests are the target depends on the technology stack |
| Decide in advance how much to verify (do not rerun tests that passed, do not take measurements or make comparisons nobody asked for, return out-of-scope work as a list) | Text only ("How much to verify" in `rules/stdd-spec-first.md`, and implementation.md §6 of `auto-implement`). Only runs of all tests are covered by a hook, `test-scope-guard.sh` | Whether a rerun or a measurement is needed takes judgment based on how risky the change is |
| Confirm a reviewer's finding against the actual files before following it | For findings on tests and code, the conditions for the confidence level (`review-ledger.sh`). For the rest, the skill procedure ("Requests and verdicts" in phases.md of `auto-implement`) | Whether a finding on requirements or design is right needs judgment |
| The source of truth for skills and agents matches the generated files | `npm run check:adapters` | — |
| Disciplines shared by several agents are inserted as a shared part, not copied | The generator `scripts/build-adapters.mjs` (fails if a reference is broken) and the test `node --test test/shared-parts.test.mjs` (detects copies; `docs/config-driven-authoring.md` §10) | Matching phrases of about one sentence, and places where the wording was changed on purpose, are not tracked. Whether to make something a shared part needs judgment on whether the wording is uniform |
| Skill, agent and rule definitions do not exceed the character limit or the baseline for the total | `npm run check:harness-size` (`docs/config-driven-authoring.md` §7) | Whether to raise the baseline needs judgment, so the reason is written in the PR body |
| Before starting, check for overlap with other worktrees and open PRs | `work-overlap.sh` ([`parallel-work.en.md`](parallel-work.en.md)) | A machine has no way to know when work starts, so it is called from the procedure instead of being a hook |
| Take stock of development problems before the PR | The skill procedure ([`feedback-loop.en.md`](feedback-loop.en.md) §7) | What to file needs judgment |
| Write agent models as aliases, and do not lower the default for agents whose work is mainly judgment. The default for the main conversation is `opus`, and no fixed thinking budget is set | The check in `build-adapters.mjs` (fails on anything other than an alias), the settings check at introduction (`stdd init`), `test/model-selection.test.mjs` ([`model-selection.en.md`](model-selection.en.md)) | Which work to give to a lighter model needs judgment |
| Enter emergency mode only when the user explicitly says so | Hook `work-mode-prompt.sh` and the declaration script ([`work-modes-and-limits.en.md`](work-modes-and-limits.en.md)) | — |
| Confirm by running the facts that the safety of a change depends on, before merging | The skill procedure (`assessing-change-impact`). The impact on the Spec side is checked with `trace-audit.sh --changed` | Which facts are the basis, and how far to verify them, needs judgment. Where possible, the script used to confirm is kept as a test, and from then on the test verifies it |
| Create a PR only after it has passed review | Hook `review-gate.sh` and `review-ledger.sh gate` ([`review-process.en.md`](review-process.en.md) §9) | PRs created by any means other than `gh pr create` cannot be checked |
| Close off repeated mistakes at a higher level, without adding instructions | The skill procedure (`correcting-repeated-mistakes`). Its input is the recurrence comments on development feedback and the process telemetry | Which level can close off the mistake needs judgment. Once it is closed off, the check at that level verifies it |

## 5. Procedure for adding a discipline

1. Write the discipline in one sentence (what to follow, and when).
2. Choose how to verify it from the 4 means in §2.1. If you leave it as text only, write the reason.
3. If you make it a hook or a check, decide the 3 points in §2.2, and add the strength setting to the definition of `.stdd.config.yml` (`packages/core/schema/`).
   Make the default `warn`.
4. Provide behavior tests for hooks and check scripts too (under `test/`). For a check that closes off a repeated mistake,
   keep the mistake that actually happened in the tests as an example that should be rejected, and confirm that the check fails on it.
5. Write the name of the means that verifies the discipline in its source of truth (the convention, skill or agent definition). Add a row to the table in §4.

## 6. Related

- [`stdd-methodology.en.md`](stdd-methodology.en.md) §10 — summary of this chapter
- [`feedback-loop.en.md`](feedback-loop.en.md) — filing and aggregating development problems (to see whether problems of the same kind keep recurring)
- [`work-modes-and-limits.en.md`](work-modes-and-limits.en.md) — emergency mode (when quality gates are relaxed temporarily)
- `../skills/correcting-repeated-mistakes/` — procedure for grouping repeated mistakes by kind and closing them off at the levels in §2.5
- `../skills/assessing-change-impact/` — procedure for confirming by running the facts that the safety of a change depends on
- `../hooks/` — the hooks themselves (the comment at the top of each describes its judgment and limits)
