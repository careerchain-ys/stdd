# Auto Implement - Phase details

Detailed steps for each phase. Referenced from SKILL.md.

## How to use reviewers

Launch `requirements-reviewer` / `tech-specs-reviewer` / `test-reviewer` / `code-reviewer` and `qa-engineer` in a context separate from
the main session, so that eyes other than the author's judge from the deliverables alone. The main session does the writing
(Spec, tests, implementation) in order; only reviews run in parallel.

| reviewer | When to launch |
| --- | --- |
| `requirements-reviewer` | When REQUIREMENTS.md (feature / common) was created or changed |
| `tech-specs-reviewer` | When a feature's technical design or test design (those in the `docs.lineup` lineup) or a common technical document was created or changed |
| `test-reviewer` | When tests were added or changed, before starting implementation (except in `quick`) |
| `qa-engineer`, `code-reviewer` | In the pre-PR review of Phase 3–4, `review-ledger.sh round start` of `reviewing-changes` decides from the diff |

### How to launch (parallel by default)

Launch reviews that do not need each other's results **at the same time by default**.

| Launched at the same time | Phase |
| --- | --- |
| Each changed REQUIREMENTS.md (feature and common) | 1a |
| Each pair of a feature design document and its test design (passed as a pair because the correspondence is checked: TECH_DESIGN.md + TEST_PLAN.md for `single`; API_DESIGN.md + API_TEST_DESIGN.md, SCREEN_DESIGN.md + SCREEN_TEST_DESIGN.md, and TEST_DESIGN.md + REQUIREMENTS.md for `layered`), and each changed common technical document | 1b |
| All roles that `round start` of `reviewing-changes` decided to launch (`code-reviewer` is split into 3 review aspects) | 3–4 |

Before launching, decide how to launch with this script (line 1 is `teams` or `subagents`, line 2 is the reason).

```bash
# <skill-dir> is the directory of this skill
bash <skill-dir>/scripts/review-runner.sh
```

- **`teams`**: launch with agent teams. Each member uses the definition of a reviewer agent above, and its name starts with the agent's name
  (e.g. `code-reviewer-security`), because the hook `agent-scope-guard.sh` recognizes reviewers by the start of the name.
  The main session acts as the lead and does not move on until everyone's results are in. Shut the members down when finished.
- **`subagents`**: launch the same requests as several subagents within one response (Codex, or an environment where agent teams are disabled).
- **Record**: write which one actually ran in the Step 6 completion report and in Notes of the PR description, as `How reviews ran: agent teams / subagent`.
  In a non-interactive run no team is created even if the result is `teams`, and ordinary subagents run, so write what actually happened, not the script's result.

### Separate worktrees (`code-reviewer`, `test-reviewer`)

`code-reviewer` and `test-reviewer` back up their findings by running failing tests and reproduction scripts in their own worktree.
Launch them in a separate worktree so that they do not modify the worktree under review.

- **Launch**: the agent definitions have `isolation: worktree`. Also specify `isolation: "worktree"` in the Agent call.
- **Commit before launching**: the created worktree contains only committed content. By default it is created from the default branch
  (from HEAD only when `worktree.baseRef` is `"head"`), so pass the SHA of the target commit in the request and have the reviewer
  switch to it with `git checkout --detach <SHA>`.
- **Check before and after**: before launching, note `git status --porcelain` and `git rev-parse HEAD` of the worktree under review;
  before integrating the results, take them again and confirm that they match. If they changed, do not use that reviewer's results; revert the changes and launch it again
  (the hook cannot prevent writes by absolute path from an isolated shell; see the top of `agent-scope-guard.sh`).
- **Confirm `fix` findings by rerunning**: for a finding whose disposition is `fix`, the main session runs the reviewer's reproduction command
  again and confirms the failure. Treat only confirmed ones as confidence level 4, and list those that cannot be confirmed separately as `unconfirmed`
  (they do not count toward the exit conditions).
- **When it cannot be separated**: for Codex (`.codex/agents/` has no setting for separate worktrees) and for agent teams members that run without a separate
  worktree, the hook restricts them to read-only. In that case the main session runs the reproduction steps written by the reviewer in a throwaway
  worktree made from the commit under review (`git worktree add --detach <temporary directory> <SHA>`).

`requirements-reviewer` and `tech-specs-reviewer` review documents, so they do not use a separate worktree and have no shell.

### Requests and verdicts

- **What to request**: pass the target files, the paths of the Spec to judge against, the path of the worktree, the SHA of the target commit, and the report format
  (`references/reporting.md` of `reviewing-changes`). Do not pass the reasons behind the decisions made while writing.
- **The script decides the verdict**: reviewers write 4 items and a confidence level for each finding, and do not write a severity or an overall verdict. The main session derives
  a disposition for each finding, and **moves on when there are 0 findings with the disposition `fix`** (for `file`, create an issue; `may-defer` does not block moving on).
  The 4 items can be raised but not lowered.

  ```bash
  # <reviewing-changes> is the directory of the reviewing-changes skill. Nothing is recorded in the ledger
  bash <reviewing-changes>/scripts/review-ledger.sh derive --role <role> --frequency <frequency> --impact <impact> --target "<affected parties>" --evidence <level>
  ```

  The role is `requirements` (1a), `tech-specs` (1b) or `test` (2.5). Phase 3–4 records in the ledger (`reviewing-changes`).
- **Check findings against the actual files before following them**: a finding is material for judgment, not an instruction. Read the target files and the Spec, and reject findings that contradict the facts
  without deriving a disposition. Write rejected findings and the evidence (`file:line`) at the human review gate or in the PR description.
  Do not reject because of preference or effort. Ask the user about findings you cannot judge as right or wrong. In Phase 3–4, follow `reviewing-changes` §4.
- **The main session makes the fixes**: fix the findings with the disposition `fix`, then show the whole result to the same reviewer again (not only the diff, so that it checks whether other findings come up).
- **Stop after 3**: Phase 1a / 1b / 2.5 can be sent back up to 3 times (the limit for the pre-PR review in Phase 3–4 is `review.max_rounds`; beyond it, ask the user to decide). Beyond that, commit and push the current state, create a draft PR, and write the remaining `fix` findings in the PR description. It has not gone through the pre-PR review, so prefix `gh pr create` with the reason (e.g. `STDD_REVIEW_GATE_SKIP_REASON="draft: Phase 1b was sent back more than 3 times" gh pr create --draft ...`).

## Human review gates (required reading)

The Spec phases are not approved automatically by reviewer reviews alone; **ask the user (a human) to confirm at checkpoints**. When a reviewer's review reaches 0 `fix` findings, it means **the work is ready for human review**, not that the whole flow is approved.

- **Gate 1 (requirements)**: when `requirements-reviewer` has 0 `fix` findings in Phase 1a, present the key points of REQUIREMENTS.md to the user and **stop to ask for approval**. Do not go to Phase 1b until the user approves.
- **Gate 2 (technical design)**: when `tech-specs-reviewer` has 0 `fix` findings in Phase 1b, present the key points of TECH_DESIGN.md / TEST_PLAN.md to the user and **stop to ask for approval**. Do not go to Phase 1.5 until the user approves.
- If the user asks for changes, the main session makes them and goes through the reviewer's review → human gate again.
- Skipping the human gates on the user's instruction (fully automatic) is possible, but **the default is to stop and confirm**.

## Phase records (process telemetry)

The durations and review counts in the process telemetry posted after PR creation (`create-pr` §5) are aggregated from the records the main session makes at the
start and end of each Phase. Skip this if `telemetry.enabled` in `.stdd.config.yml` is `false`.

```bash
# <create-pr> is the directory of the create-pr skill
bash <create-pr>/scripts/pr-telemetry.sh mark <step> start   # when entering the Phase
bash <create-pr>/scripts/pr-telemetry.sh mark <step> end     # when leaving the Phase
```

| Phase | step |
| --- | --- |
| 1a Write requirements / 1b Technical design (including the wait at the human review gates) | `spec` |
| 1.5 Write PLAN | `plan` |
| Test writing in 2 Implementation (until Red is confirmed) and 2.5 Test review | `test` |
| Implementation (Green) in 2 Implementation | `implement` |
| 3–4 Pre-PR review (**record start / end for every round**; `reviewing-changes` §2 and §5) | `review` |

- Records are written outside the worktree and are not included in commits. Do not stop the work if recording fails.
- A Phase without records is left out of the aggregation as "not measurable" (it is not treated as 0 minutes).

## Phase 1a: Write requirements (`full`, `spec-only` only)

This phase settles the requirements (What & Why). Do not go on to the technical design (Phase 1b); first complete REQUIREMENTS.md and get it approved.

Following the `documenting-requirements` skill, write REQUIREMENTS.md from the input (the task description: the issue information for a GitHub issue, otherwise the task description confirmed in the Step 1 interview).

1. Create the directory of the feature under `docs/` (if it does not exist)
2. Write `REQUIREMENTS.md`:
   - Organize the business requirements (problem to solve, target users, business goals)
   - Functional requirements: for each use case, define the behavior (numbered steps with explicit subjects) + acceptance criteria (EARS) + Priority
   - Clarify the non-functional requirements (those specific to the feature; shared ones follow common)
3. Generate wireframes (WF) (for features with a UI):
   - Following the `generating-wireframes` skill, generate HTML WFs in `docs/<app>/<feature-path>/wireframes/`
   - Link to `./wireframes/index.html` from "2.4 UI/UX and screens" in REQUIREMENTS.md
   - Skip this for features without a UI (batch, API only, etc.)

Commit the REQUIREMENTS.md you wrote.

Launch `requirements-reviewer` to review the REQUIREMENTS.md you wrote.

Check items:

- Coverage of the requirements (whether every request in the input (task description) is covered by use cases and acceptance criteria)
- The 3-layer structure (business → functional → non-functional) and use case quality (Priority + behavior + EARS)
- SSoT compliance (no history, background or mention of issues)
- Consistency with existing documents and the common level

### Verdict and send-back loop (reviewer)

Derive a disposition for each finding ("How to use reviewers", "Requests and verdicts"). A violation of the SSoT principle is a finding regardless of degree.

- **`fix` remains**: the main session fixes it and shows it to `requirements-reviewer` again. Loop **up to 3 times**.
- **0 `fix`**: go to **human review gate 1**.
- **Still unresolved after 3 loops**: do not go to human review gate 1; follow "Stop after 3" in "Requests and verdicts", create a draft PR and stop.

### 🧑 Human review gate 1 (requirements)

When there are 0 `fix` findings, **stop and ask the user to confirm REQUIREMENTS.md**.

- Briefly present the key points of REQUIREMENTS.md (list of use cases, Priority, main acceptance criteria, out of scope)
- Ask the user whether to proceed to the technical design with these requirements
- **Do not go to Phase 1b until the user approves**
- If changes are requested, the main session makes them and goes through the `requirements-reviewer` re-review → this gate again
- Go to Phase 1b without stopping only if the user explicitly says that you may skip the human gates and proceed automatically

## Phase 1b: Write the technical design (`full`, `spec-only` only)

This phase writes the technical design **based on the REQUIREMENTS.md approved at human review gate 1**.

Following the `documenting-tech-specs` skill, write the technical specs in the lineup of `docs.lineup` in `.stdd.config.yml`.
For `layered`, write them in the order in writing-procedure §6 of the skill (API_DESIGN → SCREEN_DESIGN → per-layer test designs → TEST_DESIGN).
The following is for `single`. From this phase on, for `layered`, read TECH_DESIGN.md / TEST_PLAN.md as the design documents (API_DESIGN.md / SCREEN_DESIGN.md)
and the test designs (TEST_DESIGN.md and the per-layer test designs).

1. Write `TECH_DESIGN.md`:
   - Technical design approach (overview + table of use cases covered / key design decisions / logic design / error handling)
   - For features with screens, include the "Screen items" section (omit it for features without screens)
   - Refer to the common `TABLE_DEFINITION.md` for data structures and the common `API_SPEC.md` for APIs (if new tables or APIs are needed, update the common side)
2. Write `TEST_PLAN.md` (test strategy and list of test cases; a separate document per feature)

Commit the technical design you wrote.

Launch `tech-specs-reviewer` to review the technical design you wrote.

Check items:

- Requirements coverage (whether every use case in REQUIREMENTS is mapped to the design documents and the test plan)
- Feasibility of the technical design and consistency with existing documents and the common level
- Sufficiency of the test strategy (test level classification, rationale, P0 E2E policy)
- SSoT compliance (no history and no "integrated / consolidated" ("統合/集約") framing)

### Verdict and send-back loop (reviewer)

Derive a disposition for each finding ("How to use reviewers", "Requests and verdicts"). A violation of the SSoT principle, a missing use case mapping, and a missing P0 E2E policy are findings regardless of degree.

- **`fix` remains**: the main session fixes it and shows it to `tech-specs-reviewer` again. Loop **up to 3 times**.
- **0 `fix`**: go to **human review gate 2**.
- **Still unresolved after 3 loops**: do not go to human review gate 2; follow "Stop after 3" in "Requests and verdicts", create a draft PR and stop.

### 🧑 Human review gate 2 (technical design)

When there are 0 `fix` findings, **stop and ask the user to confirm TECH_DESIGN.md / TEST_PLAN.md**.

- Briefly present the key points of the technical design (key design decisions, outline of the logic design, test levels per use case, P0 E2E policy)
- Ask the user whether to proceed to PLAN writing and implementation with this technical design
- **Do not go to Phase 1.5 until the user approves**
- If changes are requested, the main session makes them and goes through the `tech-specs-reviewer` re-review → this gate again
- Go to Phase 1.5 without stopping only if the user explicitly says that you may skip the human gates and proceed automatically

## Phase 1.5: Write the PLAN document (`full`, `impl-only`)

Following the `documenting-plans` skill, write the PLAN document based on the Spec documents.
A project without `docs.layout.plan` in `.stdd.config.yml` does not use PLANs, so SKIP this Phase and go to Phase 2.

1. Check the use cases (behavior + acceptance criteria) and Priority in REQUIREMENTS.md and decide the scope (`full`: P0 and P1, P2 optional / `impl-only`: the full scope of TEST_PLAN.md)
2. Break the work into tasks based on the test strategy in TEST_PLAN.md
3. Write the task list in the order tests → implementation
4. State the file structure (new / existing to modify / existing to keep)
5. Commit the PLAN document

Location: the path template in `docs.layout.plan` (neutral example: `docs/<app>/<feature-path>/plans/[yyyy-mm-dd].md`)

## Phase 2: Implementation (`full`, `impl-only`, `quick`)

The main session implements with the steps in [implementation.md](implementation.md), following the PLAN document if there is one.

1. **Write tests (Red)** (may be skipped in `quick` mode): write the tests, run only the tests you wrote to confirm that they fail, and commit.
   **Except in `quick` mode, go to Phase 2.5 (test review) here**, and return to implementation once there are 0 `fix` findings.
2. **Implement (Green)**: implement so that the target tests pass, get `commands.typecheck` to pass, and commit. Fix build and type errors here too.

## Phase 2.5: Test review (`full`, `impl-only` only)

**Run this Phase right after step 1 of Phase 2 (writing tests) is done and the tests are committed, before starting step 2 (implementation).** Checking that the tests themselves are valid before implementation prevents wasted implementation based on wrong tests.

### Skip conditions

- `quick` mode (because test writing itself is skipped)
- There is no PLAN document (e.g. the PLAN was skipped in `impl-only`) and no test code changed

### Steps

Launch `test-reviewer` in a separate worktree ("How to use reviewers", "Separate worktrees") to review the tests you wrote. With `docs.lineup: layered`, pass the paths of TEST_DESIGN.md and the per-layer test designs as the test plan.

Review aspects:

1. **Spec compliance**: whether the tests follow the test strategy in TEST_PLAN.md (the test level for each target ID)
2. **Detecting hollow tests**: whether there are meaningless tests, such as tautologies, asserting a mock's return value, or assertions that do not verify content
   - In E2E tests, however, verification that relies on UI elements (role, aria-label, data-testid, visible text, etc.) is acceptable
3. **General test quality**: AAA structure, independence, naming, resistance to flakiness, specific assertions

### Handling the verdict

Derive a disposition for each finding ("How to use reviewers", "Requests and verdicts"). Among test findings with the disposition `fix`, count only those confirmed by running
(confidence level 4 or higher), and list those that cannot be confirmed separately as `unconfirmed`.

- **0 `fix`**: return to step 2 of Phase 2 (implementation) and continue.
- **`fix` remains**: the main session fixes the tests → commits again → has `test-reviewer` review again. Loop **up to 3 times**.
  If the test design itself is wrong, for example an acceptance criterion is not verified at all, go back and revise TEST_PLAN.md (Phase 1b) or the acceptance criteria (Phase 1a).
- **Still unresolved after 3 loops**: do not go to step 2 of Phase 2 (implementation); follow "Stop after 3" in "Requests and verdicts", create a draft PR and stop.

## Phase 3–4: Pre-PR review (`full`, `impl-only` only)

After finishing the implementation and before creating the PR, run the review with the steps of the `reviewing-changes` skill. QA (`qa-engineer`) and code review
(the 3 review aspects of `code-reviewer`) are among the roles that this skill launches based on the diff, and run in parallel in the same round.
If the diff contains Specs or tests, their reviewers are launched in the same round too. Launch `code-reviewer` and `test-reviewer`
in separate worktrees ("How to use reviewers", "Separate worktrees").

- If the Spec approved in Phase 1a / 1b has not changed since, exclude its role with a reason, as in
  `round start --skip requirements="approved in Phase 1a"`.
- The ledger script decides the disposition of findings (`fix`, `file`, `may-defer`, `unconfirmed`).
- The cross-cutting role (`qa-engineer`) runs the full test suite, the traceability audit and the operation check (Playwright MCP; when `commands.dev` is defined and there is a UI)
  as needed, and returns the results as findings. Completing them locally is not a gate condition (leave that to CI).
- Up to 3 rounds by default (`review.max_rounds`). For how to finish and what to do at the limit, see `references/fixing.md` of `reviewing-changes`.
- After passing the gate, paste the output of `review-ledger.sh summary` into Notes of the PR description in Phase 5.

### When you modified an existing feature

If you changed the behavior of existing code (files from before this branch), the main session uses `assessing-change-impact` at the same time as the pre-PR review
to check for breakage outside the diff. Use it when any of these applies.

- You changed the shape of a public function, API, type or table, a default value, an exception type, or the order of calls
- You changed a shared component used by several features
- You made a change involving a library update, configuration, or execution timing (async, cache, transactions)

Write the result (the confidence level) in the PR description, and if you kept the checking script as a test, tell the cross-cutting role of the pre-PR review.
Do not use it when only new files are added or only documents change.

## Phase 4.5: Update the Figma design (`full`, `impl-only` only)

For an implementation with UI changes, check whether the target Spec document (REQUIREMENTS.md) has a "Figma design" section, and update the Figma file if it does.

### Deciding whether to run

1. Read the target REQUIREMENTS.md and check for a `#### Figma design` section (`#### Figmaデザイン` in Japanese documents)
2. If the section exists and has a Figma file URL → **run the Figma update**
3. If the section does not exist → **skip** (go to Phase 4.8)

### Update steps

1. **UI capture**: use the Playwright MCP to take screenshots of the screens that reflect the change
   - Capture each screen state listed in the "Figma design" section of REQUIREMENTS.md
   - Only the screens affected by the change (no need to recapture every screen)
   - If login is needed, use the test user information in AGENTS.md / CLAUDE.md
2. **Update the Figma file**: use the Figma MCP to update the corresponding nodes in the Figma file with the captured images
   - Update the nodes that match the node-ids in REQUIREMENTS.md
   - If a new screen state was added, add it as a new node
3. **Update the links in REQUIREMENTS.md**: if you added a new node, add its link to the Figma design section and commit

### On errors

- If the Figma MCP is not available or an error occurs, **skip** and go to Phase 4.8
- Write the reason for skipping in the notes column of the completion report
- A failed Figma update does not block PR creation

## Phase 4.8: Feedback stocktaking (all modes)

**After the reviews and before creating the PR**, run the `recording-dev-feedback` skill and file the process problems that arose during this work
(corrections from the user, repeated rework, ad hoc decisions, defects that checks should have caught).
Skip this if `feedback.enabled` in `.stdd.config.yml` is `false`. Also skip it on an emergency mode branch (`choosing-work-mode` §3).

- Pick up the "Observations" in each reviewer's completion report here too. Do not let subagents file issues.
- File up to the limit per PR (default 5). Record the number not filed because of the limit with `triage --skipped` (run it even when it is 0).
- Do not file errors in the target feature's Spec or implementation bugs; fix them in this PR.
- A failure to file (`gh` is unavailable, etc.) does not block PR creation. Write the reason in the notes of the completion report.

## Phase 5: Create the PR (all modes)

Push all commits and create the PR with the same flow as the `create-pr` skill. Right before `gh pr create`, pass the pre-PR review
gate (`reviewing-changes` §6). In modes without a pre-PR review (`quick` / `spec-only`), prefix the command with
`STDD_REVIEW_GATE_SKIP_REASON="<mode and reason>"`.

Include in the PR description:

- The issue number (`Closes #<issue number>`), **only when starting from a GitHub issue**. For other inputs, write a summary of the task instead. Do not put `Closes` on issues filed in Phase 4.8.
- The run mode
- A summary of the result of each phase (for the pre-PR review, the output of `review-ledger.sh summary`)
- In Notes, the "Development feedback: ..." ("開発フィードバック: …") line printed by `triage` in Phase 4.8, and one line `How reviews ran: agent teams / subagent`
- On an emergency mode branch, a `## Emergency mode` section (`## 緊急モード` in Japanese documents) at the top (the description template in `create-pr`)

After creating the PR, post process telemetry as in `create-pr` §5. If no code review was done, as in `quick` / `spec-only` modes,
the review count is 0, so declare the kind of reason with `--exempt` (`user_waived` if the user approved the mode).
On an emergency mode branch, post with `--exempt emergency` whether or not a review was done.
