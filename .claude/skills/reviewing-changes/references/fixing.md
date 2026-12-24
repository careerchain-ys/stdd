# How to fix findings and run rounds

Details of `SKILL.md` §5.

## 1. Fix point by point

- **Fix by point, not by file.** Put the fix for one point (one cause) in one commit.
  When fixes for several points touch one file, still split the commits by point. This is so that the ledger (`fixed`) can link
  which finding was fixed in which commit.
- **Look at the actual files once more before fixing.** If time has passed since you received the finding, another fix may have changed the situation.
- **For a fix that changes the specified behavior**, go back to the order Spec → test → implementation (`rules/stdd-spec-first.md`). If you change the Spec,
  the Spec roles launch in the next round.
- When you delegate a fix to a subagent or another session, also make the request point by point, and hand over the verified content of the findings (`file:line`, reproduction steps).

## 2. The principle of one round, one commit

- One round targets one commit (HEAD at the time of `round start`). **Do not commit fixes in the middle of a round.**
  If you commit before all reports are in, it becomes unclear which role saw which snapshot. `round end` warns about violations but does not stop.
- If the commits after a round are only the fixes that the fixed findings point to, you can create the PR without another round (gate condition 1).
  Taking in the primary branch (merge) is not counted in this condition. If you rewrote history with a rebase, run another round.

## 3. Fix acceptance check (advisory)

Before another round, confirm that the fixes really closed the findings. This is not a gate condition.

1. Run the finding's reproduction steps again on the fixed code and confirm that you get the intended output.
2. Confirm that the test added with the fix fails when the fix is removed (temporarily revert the fixed lines, or break them on purpose, and run).
   Mechanisms that automate mutation (breaking on purpose) depend on the technology stack, so use one if a plugin provides it.
3. Sort the result of each finding into one of the following and write it in the completion report.
   - **Fix**: it was not closed. Fix it again
   - **Confirmed correct as it stands**: confirmed by both the reproduction steps and the test
   - **Defer**: there is no way to confirm it, or it is not worth the effort (write the reason)

## 4. How to finish

- Move on to the gate (`SKILL.md` §6) when either of these holds.
  - The last round produced no new findings whose disposition is `fix` or `file`
  - Every `fix` was resolved with a local fix (`SKILL.md` §5) and linked with `fixed`. Every `file` was turned into an issue
- Rounds are limited to 3 by default (`review.max_rounds` in `.stdd.config.yml`). `round start` does not start a round beyond the limit.
  This is because, when new `fix` findings keep appearing in round after round, it is often a sign that the premise (the Spec or the design) is off rather than the way of fixing, and
  having the same roles run again does not improve the result.
- At the limit, tell the user the remaining findings and the points that keep recurring, and ask them to decide. If the user decides to continue,
  start with `round start --beyond-limit "<the user's decision>"`, writing that decision as the reason (the reason stays in the ledger).
- Even before the limit, when findings on the same point appear in every round, doubt the premise and ask the user to decide.
