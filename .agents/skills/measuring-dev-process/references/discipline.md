# Discipline for aggregating and proposing

Details of [`../SKILL.md`](../SKILL.md) §2 (question the instruments) and §6 (check what exists).
Every item is there to prevent misreading the aggregated numbers or proposing again a mechanism that already exists.

## 1. Question the instruments

Before interpreting the numbers, check these from top to bottom.

| # | What to check | Typical error |
| --- | --- | --- |
| 1 | Are you using a value listed in registry §5 (known problems with the instruments)? | Reading a value from a period with a known defect as the effect of an improvement |
| 2 | Are PRs without telemetry concentrated in a particular group? | Only the PRs of a certain author or route do not post telemetry, so most of the changes are outside the aggregation |
| 3 | Are the conditions of the 2 groups you compare the same (review method, type of work)? | Reading a difference between groups under different conditions as the effect of a measure |
| 4 | Do the metrics have the same denominator? | Comparing values that share a metric name but have different denominators |
| 5 | Do outliers dominate? (Show the median and p90 side by side, and also look at the values without outliers) | A few large PRs make up most of the total, so the mean does not represent reality |
| 6 | Did the composition of the population change between windows? | The median changed because the mix of PR types changed, not because of the measure |
| 7 | Did you hit the limit on the number of items fetched? | Reading a count truncated by the list limit as the size of the backlog |
| 8 | Are you reading "no value" as 0? | Reading a phase without records as "took 0 minutes" |
| 9 | Are exempt or integration PRs mixed with reviewed PRs? (`emergency`, for emergency mode, counts as exempt even if the PR was reviewed. It also has no stocktaking, so it falls under "without" a triage record) | Reading an increase in exempt PRs as "the number of reviews went down" |

If you find a discrepancy, **withhold the verdict and turn to fixing the instrument** (fix the script in the regular development flow).
Until it is fixed, write in registry §5 which value is unusable, since when, and why.

## 2. Check what exists before proposing

For each proposal, go through these 4 steps and fill in the 3 columns of the report table (existing mechanisms / related decisions / alternatives already rejected).

1. **Search the actual content of the primary branch.** `git fetch origin`, then `git grep -n <word> origin/<primary_branch>`.
   Your local worktree may be out of date.
2. **Read the reasons for not adopting something.** Search the descriptions of the related skills and scripts for "rejected", "not adopted", "reason", and "decision" ("棄却", "採らない", "理由", "判断" in Japanese documents), and read the matching sections.
3. **Read registry §3 (decisions) and §4 (rejected ideas).** Raise a proposal that conflicts with a decision as a question of whether to revisit the decision (do not present it without saying so).
4. **Search the existing development feedback issues.** If an issue for the same problem exists, the proposal refers to that issue.

Typical errors:

- Proposing an existing mechanism as new (without having looked at the actual content).
- Proposing a previously rejected idea again without reading the reason.
- Adding another mechanism with the same purpose when an existing one does not work (the question to ask is "why does it not work?").

## 3. How to write proposals

- **One question per proposal.** Split "fix A and B" into 2 rows.
- **Write the expected effect in numbers** (which metric should move, in which direction, and by how much). Once copied to the registry, this becomes the basis for the next verdict.
- **Write the cost too** (size of the work, time added to phases). An improvement can add time to another phase.
- **If you add a discipline, also write how to check it automatically.** If it is not automated, write the reason.
- **Put the correct design first.** Do not recommend a compromise because of cost. If the work is large, split it into an ordered sequence instead of giving it up.
