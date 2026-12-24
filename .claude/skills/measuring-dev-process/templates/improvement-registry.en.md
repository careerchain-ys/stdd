# Development process improvement registry

A working record of **the history of improvement measures for the development process** (skills, agents, hooks, check scripts, conventions, templates) **and of how their effect was measured**.
The `measuring-dev-process` skill holds the procedure for reading and writing it.

- **The collection script is the source of the numbers** (`measuring-dev-process/scripts/collect.sh`). Write here only the values that a verdict rests on,
  in a form that can be reproduced by rerunning with the same arguments (window and arguments).
- **Do not delete rows of measures.** When a verdict changes, append to it (measures that did not work also stay, as a record that keeps the same idea from being proposed again).
- Dates are GitHub merge dates (UTC).

## 1. Measurement history

| No. | Date | Window (collect.sh arguments) | Population | Report | Main conclusion |
| --- | --- | --- | --- | --- | --- |
| 1 | YYYY-MM-DD | `--since YYYY-MM-DD --until YYYY-MM-DD` | M with telemetry out of N merged | `reports/YYYY-MM-DD.md` | |

## 2. Measures

The verdict vocabulary is defined in `measuring-dev-process` §3 (worked / partial / did not work / offset / not measurable / pending).

| ID | Measure | PR | Landed on | Target metric and how to measure it | Verdict history |
| --- | --- | --- | --- | --- | --- |
| M-01 | | | | | pending (baseline: ...) |

## 3. Decisions

Decisions that set the direction of the measures. **If a proposal conflicts with one of these, raise it as a question of whether to revisit the decision.**

| Date | Decision | Reason |
| --- | --- | --- |

## 4. Rejected ideas

| Date | Idea | Reason for rejection |
| --- | --- | --- |

## 5. Known problems with the instruments

Values that are unusable or biased, with the period and the reason. Once fixed, append "Resolved: YYYY-MM-DD" (do not delete the row).

| Value | Period | Problem | Status |
| --- | --- | --- | --- |
