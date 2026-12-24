<!-- translation-of: skill-and-agent.md sha256:d47b9b381d550c04533d53003bdc53a5da4fa748375d31892c1db2640236ede9 -->
> This is a translation. The Japanese original is [skill-and-agent.md](./skill-and-agent.md).

# When to use a skill and when to use an agent

This is a chapter of the STDD methodology ([`stdd-methodology.en.md`](stdd-methodology.en.md)). It sets out the criteria for making a piece of work a skill (a procedure that the main session
loads and uses) or an agent (a subagent that runs in a separate context), and the setup that STDD ships.

## 1. Principles

**By default, the main session does the work using skills.** Use a subagent only in the following 4 situations, where running in a separate context
is meaningful in itself.

| Situation | Example | How STDD uses it |
| --- | --- | --- |
| Checking with eyes that have not seen how the work was written | Review | reviewer agents |
| Reading long output outside the main conversation | Full test runs, audits, logs, broad searches | `qa-engineer`, subagents for search and summarizing |
| Running mutually independent work in parallel | QA and code review | Launch them at the same time |
| Restricting the available tools | Preventing changes to the worktree under review | `tools` of the reviewers, a separate worktree, hooks |

Do not make other work a subagent, in particular the following.

- **Work that depends on the exchange with the user**: a subagent cannot see the conversation history. The main session, which knows the background,
  settles the requirements and makes the changes that reflect the user's comments.
- **Work that proceeds in order, and work that keeps editing the same files**: Spec → Test → Implementation proceeds by depending on the previous deliverable. If you split it,
  the context has to be gathered again at every handoff, which makes it slower and also increases usage.
- **Delegation that only redoes the same work in another context**: the result does not get better when the same model does the same work.

Each subagent uses its own context and can account for a large part of the session's usage. Launch one only when one of the situations above applies.

This principle holds whatever the model of the main session. §2 sets out how to handle the parts that can run in parallel.

## 2. What can run in parallel

Spec → Test → Implementation for 1 feature proceeds in order in a single session. On the other hand, work that does not depend on each other can
finish sooner when run in parallel. **Reviews run in parallel by default**; run other work in parallel when it meets the following conditions.

| Work | How to proceed | Condition for running in parallel |
| --- | --- | --- |
| Spec → Test → Implementation of 1 feature | In order, in a single session | — (each step depends on the previous deliverable, so do not run it in parallel) |
| Reviews of the same deliverable from several aspects (QA and code review, splitting code review by review aspect, etc.) | **Launch at the same time by default.** Agent teams if available, otherwise subagents. The main session integrates the results | The reviews do not need each other's results, and their review aspects do not overlap |
| Development of mutually independent features | A separate session and worktree for each feature ([`parallel-work.en.md`](parallel-work.en.md)) | The files to edit do not overlap, and neither assumes the result of the other |
| Development divided by layer (screens, API, tests, etc.) | Agent teams, or a session for each layer | The contract between the layers (`API_SPEC.md`, etc.) is settled first, and the files to edit are separate for each layer |
| Investigation with several candidate causes | A subagent for each candidate, or agent teams | Each candidate can be checked independently |

- **For reviews, use agent teams by default if they are available.** The official page lists "research and review" first among the uses of teams, and
  gives parallel code review split by review aspect as an example. Members can share findings and check each other's. Whether agent teams are available is decided by
  `scripts/review-runner.sh` of `auto-implement` (from the value of `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS`; Codex cannot use them).
  If they are not available, launch subagents at the same time. Write which one actually ran in the completion report and in Notes of the PR.
- **Outside reviews, use agent teams when the user chooses them.** They are an experimental feature, disabled by default, and usage grows with the number of members.
  Subagents are enough for work that only needs to return a result.
- **Use the reviewer definitions for team members too.** Members are restricted to the `tools` in the agent definition, so they have no writing tools. For members that run without a separate worktree, a hook restricts the shell to read-only.
  Start each name with the agent's name (the hook `agent-scope-guard.sh` recognizes them by the start of the name).
- **Split reviews by review aspect.** A single reviewer's attention tends to lean toward 1 kind of problem at a time. When running in parallel, give each reviewer one review aspect, and
  do not let them overlap (phases.md of `auto-implement`, "How to launch (parallel by default)").
- **Do not have several agents edit the same file.** For writing work done in parallel, divide the files among them before starting.
- **Settle the shared premises before writing in parallel.** Settle the requirements and the contracts between layers before starting to write in parallel.
  If a premise changes while the writing is under way, the rework spreads to everyone.
- **When running autonomously for a long time, give a time guideline.** Telling the agent the elapsed time and the guideline makes it easier to finish within the planned range.
  It may also cut the work short, so have it report the parts it did not finish.
  Treat a completion report as a report of results, and consider the work complete only after checking it with tests or the diff.
- **Check the subagents' model.** The more you launch in parallel, the more the choice of subagent model affects usage.

## 3. How STDD is set up

| Work | Form | Reason |
| --- | --- | --- |
| Writing requirements, technical design and PLANs | skill (`documenting-requirements` / `documenting-tech-specs` / `documenting-plans`) | Depends on the exchange with the user and proceeds in order |
| Writing tests and implementation | skill (`references/implementation.md` of `auto-implement`) | Keeps editing the same files and depends on the Spec and tests |
| Reviewing Specs, tests and code | agent (`requirements-reviewer` / `tech-specs-reviewer` / `test-reviewer` / `code-reviewer`) | Checks with eyes that have not seen how the work was written. Does not modify the worktree under review |
| QA | agent (`qa-engineer`) | Reads the long output of full test runs, audits and checks of the running app outside the main conversation, and returns only a summary |
| Moving through the phases | skill (`auto-implement`) | The main session proceeds by using the skills in order |

- Launch a reviewer only when there is a change it covers (for the conditions, see `references/phases.md` of `auto-implement`, "How to use reviewers").
- Give the reviewer the target files and the paths of the Specs to judge against. Do not give it the reasons for the decisions made while writing. If you do,
  it can only check from the same viewpoint as the author.
- A finding is material for judgment, not an instruction. The main session checks it against the actual files and the Spec, does not follow findings that do not apply, and rejects them
  with evidence. This is because a model may stop work or give in when another agent objects, even if the objection is wrong.
- The main session fixes the findings. Reviewers do not modify the worktree under review; they return findings as their result.
- `test-reviewer` and `code-reviewer` run tests and reproduction scripts in their own worktree (`isolation: worktree`), and
  attach the reproduction command and its output to findings whose disposition could be `fix`. This is because a finding that has not been run remains a guess, and is equally
  persuasive whether it is right or wrong. `requirements-reviewer` and `tech-specs-reviewer` review documents, so they do not run anything.
- Do not use agent teams for writing work, because a single session suits work that proceeds in order and edits to the same files better.
  As described in §2, launch reviews in parallel, by default with agent teams if available, otherwise with subagents (`multi_agent` on Codex).

## 4. When adding an agent or a skill

- **Add an agent only when one of the 4 situations in §1 applies.** Write any other procedure in a skill (or in
  `references/` of an existing skill).
- **Do not give writing tools to the agents that are shipped.** The main session does the writing work, so do not put
  `Edit` / `Write` and the like in the `tools` of an agent (for the check, see §6).
- **Give a shell (`Bash`) only to roles that check by running things.** Currently these are `qa-engineer` (full test runs and audits) and
  `test-reviewer` and `code-reviewer` (reproducing findings). When giving it to a reviewer, add `isolation: worktree` so that it runs
  outside the worktree under review (for the check, see §6; for the hook, see `discipline-automation.en.md` §3.1).
- **Do not write standing instructions that encourage delegation.** Writing "always delegate ... to a subagent" in a skill, an agent or a convention increases
  delegation even where it is not needed. Write when to delegate only inside the procedure of the phase concerned, together with the reason from §1.
- **Add the scope and the reason to absolute wording.** An instruction that says only "always" or "forbidden" also applies uniformly to situations it did not anticipate.
  Write in which situation, and why. For what must be followed without exception, use a hook or a check rather than text
  ([`discipline-automation.en.md`](discipline-automation.en.md)).
- **Make a discipline shared by several agents a shared part.** For text that would be the same, such as the attitude, the report format and the editing scope,
  do not copy it into each agent; make it a part in `packages/core/agents/_shared/` and insert it (`docs/config-driven-authoring.md` §10).
- Skill descriptions (`description` and `when_to_use`) are always loaded in every session. When adding a skill,
  first consider whether it can go in `references/` of an existing skill (for the character count limits, see `docs/config-driven-authoring.md` §7).

## 5. Codex and projects that already have STDD

- The generated files for Codex have the same setup. Only the reviewers and `qa-engineer` are shipped in `.codex/agents/`, and the main session does the writing work
  with skills.
- Codex agents have no setting for separate worktrees (`isolation` is not output to the generated files), so reviewers run read-only
  (`sandbox_mode = "read-only"` and a hook). The main session runs the reproduction steps written by the reviewer in a throwaway worktree. A `fix` finding that cannot be confirmed becomes `unconfirmed`.
- In projects that already have STDD, rerunning `stdd init` deletes agent definitions that are no longer shipped, if they have not been edited.
  Definitions that were edited remain, and this is reported. The remaining definitions are no longer called from `auto-implement`.

## 6. Mapping of disciplines to automation

| Discipline | How it is checked | What is not automated, and why |
| --- | --- | --- |
| Reviewers do not modify the worktree under review. If the worktree is not separate, they use the shell only for reading | Hook `agent-scope-guard.sh` (`discipline-automation.en.md` §3.1). Comparison of `git status --porcelain` and HEAD at integration (phases.md of `auto-implement`) | The hook cannot prevent changes by absolute path from an isolated shell; the comparison at integration detects them. A subagent launched with a name that does not start with the agent's name cannot be recognized |
| Shipped agents have no writing tools. Only `qa-engineer`, `test-reviewer` and `code-reviewer` have a shell, and reviewers run with `isolation: worktree` | Test `node --test test/agent-roles.test.mjs` | — |
| Test and code findings that could be `fix` come with a reproduction command and its output | At integration the main session reruns the reproduction and discards findings that do not reproduce | Whether a finding is sufficient as a reproduction involves judgment |
| Reviews are launched in parallel, with agent teams if available, otherwise with subagents | Decision script `review-runner.sh` (test `bash test/review-runner.test.sh`) | Which one actually ran can differ from the decision, for example in a non-interactive run, so the side that launched them writes it in the completion report and the PR |
| Subagents are used only in the situations in §1, and work runs in parallel only under the conditions in §2 | Text only (this chapter and the procedure of `auto-implement`) | Whether delegation or parallel work is appropriate depends on the content of the work and cannot be decided by a machine |
