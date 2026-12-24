<!-- translation-of: work-modes-and-limits.md sha256:143f3effa2c5638ed1bd87808a36bbd4e227457d22b30aa31d1b2687c306b835 -->
> This is a translation. The Japanese original is [work-modes-and-limits.md](./work-modes-and-limits.md).

# Work modes and limits

A chapter of the STDD methodology ([`stdd-methodology.en.md`](stdd-methodology.en.md)). It defines in which situations, and how strictly, to apply STDD.
The first half describes **emergency mode**, which temporarily lightens the way of working. The second half describes situations STDD does not suit, and
guides for judging them.

## 1. Purpose

By default, STDD is a way of working that puts quality first. You write the Spec first, and merge only after passing reviews by independent reviewers and
the quality gates. This prevents missed requirements and serious defects, but it takes time.
When speed should come first, as in incident response or a fix with a close deadline, this weight becomes the bottleneck.

The methodology therefore makes the following two things explicit.

- **The line between what may be relaxed and what may not.** When speed is needed, what may be skipped and what may not.
- **Guides for deciding not to apply STDD, or to relax it.** In which situations STDD should not be applied as is in the first place.

## 2. Work modes

There are two work modes, **normal** and **emergency**, set per branch. The default is normal mode, which goes through the phases of `AGENTS.md`, the conventions and the skills
as they are.

The "execution mode" of `auto-implement` (`full` / `spec-only` / `impl-only` / `quick`) selects which phases to run
by the type of task, and is a separate axis from the work mode. Emergency mode can be combined with any execution mode.

### 2.1 Emergency mode

Emergency mode is entered **only when the user explicitly says so at the start**. On a branch in emergency mode, the following are not required.

- **The number of reviews.** Reviews by reviewer subagents may be skipped, and if you run them, you may stop after 1 pass.
- **Passing the quality gates.** Push and PR creation are not stopped even if the tests, the build or the traceability audit still fail.

The following still hold in emergency mode.

- **The Spec → tests → implementation order.** If the behavior changes, fix the Spec first and put it in the same PR as the implementation. Do not
  put in an implementation without tests (confirming that the tests fail first, that is, Red, may be skipped).
- **Stating it in the PR body.** Write that the PR was made in emergency mode, the skipped phases, the checks left failing, and what needs follow-up.

Changes on a branch that proceeded in emergency mode are reviewed later through the normal phases (review and quality gates). The follow-up items written in the PR body
are the starting point.

The list of which phases are not required is in §3 of the skill `choosing-work-mode`. The list matches the phases that currently exist in the original STDD,
and when the review phases change, only that list is replaced.

| Mechanism | Handled by | Where it is kept |
| --- | --- | --- |
| Choosing, declaring and clearing the work mode | `choosing-work-mode` skill (`scripts/work-mode.sh`) | `stdd-work-mode/` under the git common directory (outside the worktree) |
| Recording the user's request | Hook `work-mode-prompt.sh` (UserPromptSubmit) | Same as above |
| Relaxing the quality gates | Hook `pre-push-check.sh` | — |
| Checking the PR body and process telemetry | `create-pr` skill (`scripts/pr-telemetry.sh`; kind `emergency`) | PR comment |

### 2.2 How the AI is kept from switching on its own

Emergency mode lightens the phases, so for an agent it is the "easy way out". If an agent enters it on its own judgment because "there seems to be little time",
reviews and quality gates silently drop out. The condition for entering is therefore limited to the user explicitly saying so, and
the mechanisms support this as follows.

1. When a user's message contains "emergency mode" (or "緊急モード"), the UserPromptSubmit hook records it as a **request**.
   This hook runs only on the user's messages, so nothing is recorded from the agent's output or tool results.
2. `work-mode.sh declare` does not declare without a record of a request that is still valid (default 120 minutes). One request allows only
   one declaration, and it cannot be declared on the primary branch.
3. When there is only an expression of speed such as "it's urgent", the skill asks a single question about the work mode. It does not declare before the answer.
4. The declaration stays within the branch. A new branch always starts in normal mode.

Anyone can write to where these are kept, so the mechanism does not prevent tampering. The records are "a note of what the user chose", and
the skill and the conventions forbid writing the request or declaration files directly.

Emergency mode PRs are recorded in the process telemetry with the kind `emergency`, and the aggregation in `measuring-dev-process` counts them outside the
review round statistics. If the share of emergency mode stays high, treat it as a sign that the normal way of working is too heavy (→ 3.2).

## 3. Limits of applicability

### 3.1 Situations STDD does not suit

STDD prioritizes quality by default, and development is slower for it. Quality and speed are a trade-off, and in some situations
STDD itself becomes the bottleneck.

- **Stages where requirements change often or are not settled.** Even if you write a Spec, you soon have to rewrite it. The time spent keeping things consistent
  easily exceeds the time spent building.
- **Stages where speed is needed.** Building something that works first, and producing the documents later by reverse engineering, can be faster and more
  efficient. Another option is to deliberately allow the documents and the implementation to differ for a limited period. Emergency mode is one form of this.
- **Applying STDD too strictly when building from scratch.** Ensuring consistency takes up time, and acceptance criteria that later turn out to be unnecessary pile up.
  Some of the common design only becomes visible as a result of moving the implementation forward first. Deciding on a document lineup and chapter structure that fit the project also
  takes time, and there is the added work of fixing the templates as the design progresses and applying the fixes to existing documents.
- **When there is a deadline and most of the developers are not used to the harness.** The set of skills, agents, hooks and conventions is hard to see into for anyone
  other than those who made it. Applying it strictly without time to explain how to use it becomes a heavy burden.

Conversely, STDD tends to be effective when you want to cover the requirements and implement them without omissions, or to move forward while preventing serious defects.

### 3.2 Guides for judgment

| Situation | Guide |
| --- | --- |
| Requirements are settled, and covering them and quality can come first | Apply in normal mode |
| Speed is needed temporarily, as in incident response or a fix with a close deadline | The user explicitly chooses emergency mode, and the changes are reviewed later through the normal phases |
| Requirements change often, or it is a prototype stage | Prototype outside STDD. Once the requirements are settled, produce the Spec and tests with `reverse-engineering-feature-spec`, and operate in normal mode from then on |
| Building from scratch | Do not handle every feature strictly from the start. Decide the document lineup with the common level and a representative feature, then expand (`starting-new-with-stdd`, `tailoring-spec-format`). Make a draft of the documents and expect to fix it as you operate |
| A team is starting to use it, or many developers are not used to the harness | First explain how to use it and how to decide the points that need judgment, and settle those decisions in advance with tables and defaults ("Notes on introducing STDD to a team" in the introduction guides) |
| The share of emergency mode stays high | Take it as a sign that the normal way of working is too heavy, and use `measuring-dev-process` to identify the phases that take time and review them |

## 4. Related

- `choosing-work-mode` skill — choosing, declaring and clearing the work mode, and the list of phases not required in emergency mode
- [`feedback-loop.en.md`](feedback-loop.en.md) — process telemetry and periodic effect measurement (the share of emergency mode is also tracked here)
- [`guide-for-new-project.en.md`](guide-for-new-project.en.md) / [`guide-for-existing-project.en.md`](guide-for-existing-project.en.md) — introduction guides (notes on introducing STDD to a team)
