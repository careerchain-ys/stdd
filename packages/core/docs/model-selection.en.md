<!-- translation-of: model-selection.md sha256:e0602c080f34298ca9389303089afc85f428061e6d7847944e756c4b4e73323f -->
> This is a translation. The Japanese original is [model-selection.md](./model-selection.md).

# Choosing models for subagents and skills

This is a chapter of the STDD methodology ([`stdd-methodology.en.md`](stdd-methodology.en.md)). It sets out the approach and the configuration for
using the model that suits the nature of the work, so that mechanical work takes less time and usage while the quality of judgment is kept.

**This chapter covers only the generated files for Claude Code.** No model is output to the generated files for Codex (`.codex/agents/*.toml`).
Claude Code model aliases are not Codex model IDs, so Codex uses the session's default model as is.

## 1. Principles

| Nature of the work | Examples | Model to use |
| --- | --- | --- |
| Work that needs judgment | Writing requirements and technical design, editing code, writing tests, reviewing, deciding whether to accept findings | A high-capability model (default `opus`) |
| Work with a fixed procedure | Running a set procedure and reporting the results, with no judgment involved | A model that balances speed and capability (`sonnet`; no agent uses it by default) |
| Mechanical work | Searching files across a broad scope, summarizing logs and test results, organizing aggregated telemetry | A subagent on a light model (default `haiku`) |

- **Do not lower the model by default for agents whose work is mainly judgment.** In particular, moving a reviewer to a light model may increase missed problems.
- **Do not tie the agents' model to the model of the main conversation.** The main model is chosen for the orchestrator's judgment.
  The agents use most of the tokens of the work, and their cost and quality should not be dragged along by that choice.
- The default model of the main conversation is also `opus`. The main session writes the Spec, tests and implementation, so if this is not set,
  the quality of the writing side alone depends on each user's settings (§2).
- **Delegate mechanical work to a subagent in a form where you receive only the conclusion.** The output of the subagent is a summary. When you use it as grounds for a judgment,
  check the original files and logs.
- **Do not mix judgment into the work you delegate.** For a request that includes judgment, such as "search, and fix any problems", delegate only the search;
  the side that delegated it decides whether to fix.

## 2. Default models

The defaults for the agents that STDD ships (`packages/core/agents/*.md`) are as follows. Writing requirements, technical design, PLANs, tests and implementation is done by
the main session with skills ([`skill-and-agent.en.md`](skill-and-agent.en.md)), so the model for that work is the model of the main conversation.
The default for the main conversation is set to `opus` by `model` in the shipped `.claude/settings.json`.

The model that `opus` points to is Opus 5.6 (as of 2026-12). Use Claude Code v2.1.354 or later. Opus 5.6 may not be available
in earlier versions. The uses in this chapter and the effort guidelines in §3.1 are written on the assumption of Opus 5.6.

| agent | Default | Reason |
| --- | --- | --- |
| requirements-reviewer | `opus` | Anything it misses causes rework in every later phase |
| tech-specs-reviewer | `opus` | Same as above |
| test-reviewer | `opus` | Detecting hollow tests requires understanding what the tests and the code mean |
| code-reviewer | `opus` | The last judgment before the PR. For changes with a large impact, raise the effort before the model (§3.1) |
| qa-engineer | `opus` | It judges and reports the causes of test failures, consistency with the Spec, and the results of checking the running app. Its work is mainly judgment, so it is not lowered by default |

- `inherit` (the same model as the main conversation) is not the default, because setting the main conversation to `fable` would raise the cost of every agent, and setting it to `haiku`
  would lower even the reviewers.
- `model` in the frontmatter takes precedence over the environment variable `CLAUDE_CODE_SUBAGENT_MODEL`, so the defaults above do not change even if the environment variable
  sets a light model as the subagent default (except when `CLAUDE_CODE_SUBAGENT_MODEL_FORCE=1` is set).
- `model` in `settings.json` is the choice made when a session starts; it is not enforced. `/model`, `claude --model` and the environment variable
  `ANTHROPIC_MODEL` take precedence. `stdd init` does not rewrite `model` if the target project's `settings.json` already has it.
- No agent uses `sonnet`, `haiku` or `fable` by default. `sonnet` is what you lower an agent to when you want to prioritize speed, `haiku` is for subagents that do mechanical work,
  and `fable` is what you raise an agent to with an override after confirming that it helps.

### 2.1 Where to use each alias

The capability, speed and price of each model change, so check the official list (https://platform.claude.com/docs/en/models/overview ) before choosing.
The guidelines for use in STDD are as follows.

| Alias | Official positioning | Where to use it in STDD |
| --- | --- | --- |
| `opus` | The model to choose first for many uses. Suits feature development and bug fixes, hard problems with a measurable goal, and work that reads images of drawings and screens | Default for the main conversation and for agents whose work is mainly judgment |
| `fable` | Suits coordinating many agents and unattended work that runs for several days. More expensive than `opus` | Not a default. Do not use it for developing or reviewing 1 feature; choose it as the main model for large-scale parallel work. Raise an agent to it only when problems are still being missed after raising the effort |
| `sonnet` | The best balance of speed and capability. Suits work that goes back and forth many times with short responses | Not used by default. What you lower an agent to, with an override, when you want to prioritize speed, such as qa-engineer, which goes back and forth with many commands |
| `haiku` | The fastest and cheapest. For high-volume processing such as classification, extraction and routing | Default for `models.mechanical`. Limit it to search, extraction and summarizing. The unit price goes up when the input is long, so narrow the scope you hand over |
| `inherit` | The same model as the main conversation | Not used by default. Use it in an override only for agents that you want to follow the main conversation |

- Do not lower the reviewers (requirements-reviewer, tech-specs-reviewer, test-reviewer, code-reviewer) to `sonnet` or below.
  What they miss does not show at the time; it appears as rework in later phases. Comparing only duration and usage therefore makes it hard to judge whether the change pays off.
- If you lower qa-engineer to `sonnet`, compare before and after with the method in §5 to see whether it misses more.

## 3. Overriding in the configuration

You can override the models with `models` in `.stdd.config.yml`. Write only a model **alias** as the value (`inherit` / `opus` / `sonnet` / `haiku` / `fable`);
do not write a model ID (a name starting with `claude-`), because IDs go out of date every time a new model is released.

```yaml
models:
  agents:            # model for each agent. Agents not listed keep the defaults in §2
    qa-engineer: sonnet
  mechanical: haiku  # model for delegating mechanical work to a subagent (default haiku). With inherit, the main model
```

- `models.agents` is applied to the `model` line of the agent definitions for Claude (`.claude/agents/<name>.md`) when `stdd init` is run.
  Run `stdd init` again after changing the configuration. As with other shipped files, agent definitions that the user has edited are not overwritten.
- The generated files for Codex do not change with this setting.
- `models.mechanical` is the model passed to the subagent when a skill's procedure delegates mechanical work to a subagent
  (the `model` argument of Claude Code's Agent tool). When it is `inherit`, `model` is not passed.

### 3.1 Reasoning strength (effort)

How deeply an agent thinks while working is decided by effort, not by the wording of its instructions. If you write a level
(`low` / `medium` / `high` / `xhigh` / `max`) for each agent in `models.effort`, `stdd init` writes an `effort` line in the agent definitions for Claude.

```yaml
models:
  agents:
    code-reviewer: opus
  effort:            # effort for each agent. No effort line is written for agents not listed
    code-reviewer: high
```

- **By default, effort is not written.** An agent without it runs at the session's effort if it uses the same model as the main conversation;
  if it uses a different model, it does not inherit the session's effort.
- Start the session's effort from the model's default (`medium` for Opus 5.6). For small work that you can check right away, try `low` too.
- Even when a level has the same name, its depth is not the same across model generations. Do not carry over a level chosen for an earlier model;
  go back to the default, then compare time and usage on the same work and choose again.
- Do not set a fixed thinking budget (the environment variable `MAX_THINKING_TOKENS`). Opus 5.6 adjusts how much it thinks by itself and a fixed budget
  is not applied, so leaving it in the configuration misleads people into believing it works.
- **If a reviewer's output feels shallow or it keeps missing problems, raise the effort before adding instructions.** Emphasis words such as "always" and "be careful"
  have no calibrated effect and tend only to increase usage (`docs/config-driven-authoring.md` §11).
  If raising the effort changes nothing, raise the model (§2.1) or revise the instructions.
- After raising it, compare before and after with the method in §5. If usage goes up and missed problems do not go down, revert it.
- The environment variable `CLAUDE_CODE_EFFORT_LEVEL` takes precedence over `effort` in the agent definitions. Use it when you want to fix one level across the target project.
- A level that the model does not support falls back to the highest level it does support.
- Effort is not output to the generated files for Codex (it is decided together with the model, and the model is not output).

## 4. How skill procedures delegate

- For searching files across a broad scope or finding where code is located, use Claude Code's built-in search subagent (Explore) if it is enough.
  By default Explore runs on the model of the main conversation (in some environments it becomes `opus` when the main conversation is `fable`), so to run it on a light model, pass `models.mechanical` in the `model` argument of the Agent tool.
- When logs, test results or the output of collection scripts are long, have a subagent on the `models.mechanical` model summarize them, and return only the conclusion and
  the relevant parts to the main conversation.
- Do not delegate the aggregation of numbers even to a subagent; do it with a script (e.g. `collect.sh` of `measuring-dev-process`).

## 5. How to measure the effect

When you change which models are used, compare before and after the change. Look at duration and the number of reviews in the process telemetry
([`feedback-loop.en.md`](feedback-loop.en.md)), and at usage in the agent's usage display or the billing screen.
Even if duration and usage go down, revert the change if defects missed in review or rework have increased. Make the comparison with `measuring-dev-process`, and
record the change in the registry as an improvement measure.

What an alias such as `opus` points to changes when a new model is released. When that happens, compare with the same method, and review the effort levels (§3.1) and
the amount of instructions in skills and agents (`docs/config-driven-authoring.md` §11).

The guidelines on where to use models and on effort are based on
[Getting the most out of Opus 5.6](https://claude.dev/blog/getting-the-most-out-of-opus-5-6/) and the official
[model configuration](https://code.claude.com/docs/en/model-config) page.

## 6. Out of scope

- A mapping table of models and effort for Codex.
- Effort in the frontmatter of skills (`SKILL.md`). A skill is a procedure for the main session, and its strength follows the session's effort.
