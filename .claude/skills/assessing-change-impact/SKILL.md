---
name: assessing-change-impact
description: |-
  Checks, before merging, what a change could break outside the diff. Instead of listing callers, it looks for breakage that grep cannot show (library implementation, execution timing, data shape), narrows the facts that the safety of the change depends on to 1 or 2, and confirms them by actually running code. Keeps the confirming script as a test where possible.
when_to_use: |-
  When asked "what could break", "check the impact", "is this diff safe", 「何が壊れうるか」「影響範囲を見て」「この差分は安全か」. When estimating the impact of modifying an existing feature, or when looking before a PR at a diff that is small but hard to trust. For impact between documents (requirements → design → test design), use verifying-consistency.
allowed-tools: Read, Grep, Glob, Bash
---

# Check what a change could break

Check, before merging, what a change could break **outside the diff**. Use this in the main session.

- **The goal is not to list callers.** grep gives that in an instant. Look for breakage that grep cannot show.
- **A plausible explanation has no value.** An explanation is equally persuasive whether it is right or wrong. Instead of writing one,
  find the 1 or 2 facts that the safety of the change depends on, and **confirm them by actually running code**.

## 1. Confidence levels

For each fact that supports safety, move down the levels as far as the effort is worth, and write where you stopped.

| Level | Meaning |
| --- | --- |
| 1 | Only stated. Not grounds on its own |
| 2 | Showed the relevant line (`file:line`, or the relevant part of the library implementation) |
| 3 | Traced the failure path in order and showed that it is not reached |
| 4 | Ran a script or test that calls the real code (in a form that fails if you are wrong) |
| 5 | Reproduced it in the running app |

In most cases, level 4 takes one small script: load the same library as the app and call the very function you are concerned about.

## 2. Procedure

### 2.1 Read the change

Read the diff, the symbols added, changed or deleted, and **how the behavior changed**. Include changes not written in the diff
(default values, call order, exception types, the shape of return values). Read the PR and commit descriptions with `gh pr view` and `git log`.

### 2.2 Check the impact on the Spec side

Look up in reverse the requirement, design and test design IDs linked to the changed files (methodology §6.3).

```bash
bash .claude/hooks/trace-audit.sh --changed $(git diff --name-only origin/<primary_branch>...HEAD)
```

- Treat a change linked to no ID as an untraceable change (`rules/stdd-spec-first.md`).
- If the change alters the specified behavior, stop here and go back to the order Spec → test → implementation (methodology §5.2).
- This skill does not follow impact between documents (which designs and test designs a requirement change reaches).
  Leave that to `verifying-consistency` and the mechanisms for ID cross-checking and change propagation.

### 2.3 Find the facts that safety depends on

Many changes that look risky are safe thanks to one fact (e.g. "the only thing this call deletes is expired
cache entries, and it does nothing else"). Find that fact. If it holds, most of the risky cases are settled at once.
Spend your time here rather than on a long list of possibilities.

### 2.4 Look where grep does not reach

- **Libraries**: read the implementation of the library being called. Check the pinned version and any locally applied patches.
- **Execution timing**: the order of asynchronous processing, cleanup (disposal, unmounting, processing at exit), retries.
- **Data shape**: JSON returned by APIs, DB columns, wire formats, code in another language that reads the same data, feature flags, consumers several steps away.

Only when the search area is wide (places that read the data shape are scattered across the repository, or it spans multiple services),
delegate the exploration to a subagent and have it return only conclusions and `file:line`. Do the judging and confirming in the main session.

### 2.5 Write the risks honestly

For each risk, write the trigger (under which input, state or permission it occurs), frequency, impact (can someone notice it, can it be undone, does it mislead someone's judgment) and
affected parties (use case IDs, screens, API operations, files). The confidence level (§1) is the strength of the grounds and these four items are
the weight of the risk; write both side by side.

- List what you checked and found no problem separately from the risks.
- Show a `file:line` that exists. Also write as a result that a search returned nothing. Do not make up callers or APIs by guessing.

### 2.6 Confirm the facts and keep them as tests

Write a script or test that confirms the fact, run it, and paste the output.

- **Facts related to specified behavior**: do not throw the check away; keep it as a test. Put the corresponding use case ID in the test name and
  add it to the relevant row of TEST_PLAN.md (without breaking the order Spec → test → implementation).
- **Facts internal to the implementation** (library behavior and so on): keep them as a test if that lets someone notice when they break; otherwise
  pasting the script and output into the report is enough.
- Narrow down the tests you run (pass the target to `commands.test`). Leave running the full suite to the QA phase, pre-push and CI.

### 2.7 Large changes

When the change is large or wide, recommend an independent review (put the same question to another session or another model and compare the answers).
Do not make it mandatory.

## 3. What to return

```markdown
## What changed
<What changed. Include changes that are hard to read from the diff>

## Facts that support safety
- <fact> (level <1-5>): <how you confirmed it and the result. Write "unproven" if you could not confirm it>

## Impact on the Spec
<Result of trace-audit.sh --changed. Linked IDs, whether there are untraceable changes, whether the specified behavior changes>

## Risks
| How it breaks | Location | Trigger | Frequency | Impact | Affected parties | How to confirm |

## Checked and found no problem
- <target>: <reason>

## Before merging
<The test or reproduction steps that catch a real defect most cheaply. Include the scripts you wrote and what you kept as tests>
```

Before pasting this in a public place (PR body, comments), remove secret values and personally identifiable information.

## What not to do

- Do not finish by returning only a list of callers.
- Do not write an unconfirmed fact as if you had confirmed it (write the level).
- Do not rewrite the Spec within this skill. If you find that the specified behavior changes, start over from updating the Spec.

Source: the ideas of `blast-radius` (MIT) in [pstack](https://github.com/cursor/plugins/tree/main/pstack), rewritten to fit the STDD phases.
