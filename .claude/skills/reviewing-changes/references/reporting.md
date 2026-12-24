# Review report format

The report format reviewers use in every STDD review (the pre-PR review, and Phases 1a, 1b and 2.5 of auto-implement).
The caller passes the path of this file in the request.

## 1. What to write for each finding

Give findings neither a severity nor an overall verdict (PASS and so on) (impact values such as `critical` express only how serious it is when it occurs). Write the four items below and the confidence level, and
do not write a disposition (whether to fix). The caller decides the disposition, and whether to move on, from the four items with a script.

| Item | What to write |
| --- | --- |
| Trigger | Under which input, state or permission it occurs (for Spec findings, which statement leads to an error when read in which way). Take it from the actual files, like the grounds |
| Frequency | `always`, `conditional` (under certain conditions) or `rare`. Choose by the guides in §2 and §3 |
| Impact | `critical` (fatal), `major` (hinders work or use) or `minor` (slight). Choose by the guides in §2 and §3 |
| Affected parties | Use case IDs, screens, API operations, permission scopes, file paths, chapters, names of skills and agents. List **only IDs and paths that exist**, separated by commas if there are several |
| Confidence level | How far you confirmed it (1 to 5 in `assessing-change-impact` §1). Attach the `file:line` of the grounds |

- Set the impact independently of the frequency, by how serious it is when it occurs. The question to ask is "when it occurs, can someone notice it, can it be undone, does it mislead someone's judgment".
- The four items say how much trouble it causes if it occurs, and the confidence level says how far you confirmed it; they are different measures. Write both.
- Keep the frequency and impact values as the English words above, whatever the language of the report (they are passed to the ledger script).
- When in doubt, choose the heavier value. The caller can raise the four items but cannot lower them.
- **For the security aspect**, do not write a frequency, because an attacker can create rare conditions themselves. Judge the impact by the result of a successful attack.

## 2. Guide for findings on implementation, tests and harness

| Impact | Question to ask | Implementation findings | Harness and convention findings |
| --- | --- | --- | --- |
| `critical` | It cannot be noticed, or cannot be undone. Wrong things keep being produced | Data corruption or loss, authorization bypass, access beyond the user's scope, wrong amounts of money, missing audit records | A path where a check misses failures, a path that can silence a check |
| `major` | It can be noticed and undone, but work stops or a wrong result appears | Wrong display, state or response; recoverable errors | A false positive or wrong guidance adds one round of rework |
| `minor` | It does not affect work or use | Appearance, wording, log quality | Document formatting, links, poor readability |

**The impact of a test finding inherits the impact of the defects that test would miss.** Do not set it by the quality of the test itself.

| Frequency | Question to ask | Implementation findings | Harness findings |
| --- | --- | --- | --- |
| `always` | You hit it in ordinary use | Occurs every time in normal operation | A path every PR goes through |
| `conditional` | You hit it under certain conditions | Occurs with a specific input, state or permission | Goes through only for a specific role or trigger |
| `rare` | You hit it only when conditions coincide | Occurs only with a coincidence of several conditions, a race, or a combination with external failures | Goes through only on exceptional paths such as aborts and retries |

## 3. Guide for Spec findings

Findings on requirements, technical design and test design cannot be confirmed by running, so set the same four items by the guide for the Spec.
Decide the impact by "what happens if it is built from this statement as is", and the frequency by "does everyone who implements from this statement trip on it every time".

| Impact | Question to ask | Examples |
| --- | --- | --- |
| `critical` | If built from this statement as is, the wrong thing is built, and the error cannot be noticed even afterwards | Wrong acceptance criteria or business rules, wrong permission or data scope, a contradiction between requirements and design where one is wrong, missing test design for a P0 use case |
| `major` | Readers hesitate or rework occurs, but it can be built correctly by tracing the source of truth | Ambiguous words ("appropriately", "適切に" and so on), missing mapping between use cases and test design, background or history mixed in (SSoT principle violation), missing exceptions or boundaries |
| `minor` | It does not affect what is built | Discrepancies in information that can be derived mechanically, duplicated or awkward wording, formatting |

| Frequency | Question to ask | Examples |
| --- | --- | --- |
| `always` | Everyone who implements from this statement trips on it every time | Behavior of a main use case, chapters everyone reads (overview, data shape, API contract) |
| `conditional` | People trip on it only when handling a specific feature, modification or input | Items of a specific screen or API, a specific error case |
| `rare` | Hardly any phase is expected to read it | Supplementary notes, explanations of exceptional paths, reference information |

## 4. Additional rules for the test and code roles (`test-reviewer`, `code-reviewer`)

- **Confirm findings whose disposition could be `fix` by running (confidence level 4 or higher).** Attach these three.
  - **Reproduction steps**: commands that can be run as is (including the full text of any test or script you placed temporarily)
  - **Intended output**: the result that should appear if it were implemented correctly
  - **Actual output**: the result you got by running (if you could not run it, the expected result and the reason)
- **Where to run**: in your own worktree (`isolation: worktree`), after switching to the commit in the request with `git checkout --detach <SHA>`.
  The caller runs the steps once more to confirm. When worktrees cannot be separated (Codex, or members of agent teams
  that work without separate worktrees), use the shell only for reading, write the steps, and leave running them to the caller. The caller runs them in a
  disposable worktree made from the commit under review.
- **A `fix` finding that could not be confirmed by running becomes `unconfirmed`.** It does not count toward the exit conditions and is listed separately.
  You may still submit it as a finding even if you know it cannot be confirmed.
- Do not include the following in findings. If needed, write one line in "Observations".
  - Preferences on style, naming or structure
  - Risks that become a problem only with a future change (those for which you cannot show a failure with the current code and tests)
- When you find a discrepancy with the requirements or design, write it by the guide in §3, and show the conflicting place in the Spec as `file:line` instead of reproduction steps.

## 5. Shape of the report

```markdown
## Findings

### <ID>: <one-line summary>
- Trigger: ...
- Frequency: always | conditional | rare (omit for the security aspect)
- Impact: critical | major | minor — <reason for the judgment>
- Affected parties: ...
- Confidence level: 1-5 (grounds: `file:line`)
- Reproduction steps, intended output, actual output (for test and code role findings that could be `fix`)
- Proposed fix: ...

## Checked and found no problem
- <target>: <reason>

## Observations
- <Process problems, and what you did not include in findings. "None" if there are none>

Finding IDs: <ID>, <ID>
```

- IDs are `R<round>-<role>-<number>` (e.g. `R2-security-1`). The role and round are in the request.
  Reviews without rounds (Phases 1a, 1b and 2.5) use `<Phase>-<role>-<number>` (e.g. `1a-requirements-1`).
- **Make the last line the list `Finding IDs:`** (`指摘 ID:` in Japanese documents). If there are no findings, write `Finding IDs: none` (`指摘 ID: なし` in Japanese documents). The caller reads this line
  to confirm that no finding is missing from the records.
