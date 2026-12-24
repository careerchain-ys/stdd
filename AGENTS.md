# AGENTS.md

This file provides project information for AI agents, following the [agents.md](https://agents.md/) standard. AI agents, including Claude Code, read this file first before starting work in the repository.

---

## Project overview

**STDD (Spec and Test Driven Development)** is an OSS project that provides a methodology, templates, and a set of skills / agents for AI agents and human developers to work together in spec-driven, test-driven development.

- **Scope**: any web application project
- **Intended readers**: external developers introducing stdd / plugin developers / repository maintainers / AI agents
- **Language**: files that agents read (skills, agents, rules, this file) are in English. Human-facing documents have a Japanese original and an English translation. See "Code style" for details
- **License**: Apache License 2.0

References for agents to read first:

- `README.md` — overview of the repository
- `packages/core/docs/stdd-methodology.md` — STDD methodology (includes the development flow diagram)
- `docs/plugin-separation-policy.md` — plugin separation policy

---

## Setup

Right after cloning the repository, an agent runs the following setup.

```bash
# 1. Get the repository
git clone https://github.com/careerchain-ys/stdd.git
cd stdd

# 2. Get the JSON Schema validation tool (used for local validation; optional)
npx -y ajv-cli@5 compile --spec=draft2020 -s packages/core/schema/.stdd.config.schema.json

# 3. Check the plugin structure
ls plugins/
```

stdd itself consists of documents, templates, skill / agent definitions, and the installer command `packages/stdd` (`@careerchain/stdd`, TypeScript). `npm install` is needed only to build and test `packages/stdd`.

To add stdd to a downstream project, create `.stdd.config.yml` following the Quick Start in `README.md`.

---

## Build, test, and lint commands

Check the installer command with `npm test -w @careerchain/stdd` (includes the build). Check everything else with the **verification commands** below. `npm run verify` (after `npm ci`) runs all of them at once, except the audit for prohibited words and the validation of a `.stdd.config.yml`. Tests added as `test/*.test.sh` or `test/*.test.mjs` are picked up automatically.

| Purpose | Command |
| ----------------------------- | ------------------------------------------------------------------------------ |
| Validate the JSON Schema syntax | `npx -y ajv-cli@5 compile --spec=draft2020 -s packages/core/schema/.stdd.config.schema.json` |
| Validate `.stdd.config.yml` | Convert the YAML to JSON, then validate with `ajv-cli validate`. For the detailed steps, see "JSON Schema のローカル検証" ("Validating the JSON Schema locally") in [`packages/core/README.md`](packages/core/README.md) (includes a conversion example using `js-yaml`) |
| Validate the plugin metadata syntax | `for f in plugins/*/plugin.json; do python3 -m json.tool "$f" > /dev/null && echo "OK $f"; done` |
| Audit for prohibited words | Depending on the repository's visibility, check with `grep -rI` that no old names or proper nouns remain |
| Verify the traceability audit script | `bash test/trace-audit.test.sh` (behavior tests for forward gap detection and reverse impact scope in `packages/core/hooks/trace-audit.sh`) |
| Verify the cross-check of design document tables | `bash test/trace-tables.test.sh` (breaks a set of layered design documents one place at a time and confirms that the cross-check of response codes, row IDs, and acceptance criteria rejects each one, and that the example text in both the Japanese and English templates can be read) |
| Verify the feedback scripts | `bash test/dev-feedback.test.sh` / `bash test/pr-telemetry.test.sh` / `bash test/collect.test.sh` (check filing, recurrence, deferral, and telemetry posting and aggregation with a fake `gh` and `jq`) |
| Verify the pre-PR review ledger and gate | `bash test/review-gate.test.sh` (choosing reviewers, deriving dispositions, the gate's 3 conditions, and the hook just before `gh pr create`) |
| Verify detection of overlapping parallel work | `bash test/work-overlap.test.sh` (checks detection of overlap with other worktrees and PRs in progress) |
| Verify the emergency mode script and hooks | `bash test/work-mode.test.sh` (checks recording the request, declaring and lifting the mode, and the relaxed pre-push) |
| Verify the checks for CI of downstream projects | `bash test/ci-check.test.sh` (confirms that `ci-check.sh` of `setting-up-ci` fails when a check fails or cannot be judged, and that trailing comments in `.stdd.config.yml` do not change the result) |
| Verify the discipline hooks | `bash test/agent-scope-guard.test.sh` / `bash test/worktree-lock.test.sh` / `bash test/test-scope-guard.test.sh` (check the limits on reviewer writes, the worktree check, and the suppression of full test runs) |
| Verify how the review launch method is chosen | `bash test/review-runner.test.sh` (determines whether agent teams are available: env in settings, environment variables, Codex) |
| Check agent roles | `node --test test/agent-roles.test.mjs` (whether distributed agents have no write tools; the criteria are in `packages/core/docs/skill-and-agent.md`) |
| Check model selection | `node --test test/model-selection.test.mjs` (confirms that the defaults for agents and the main conversation follow §2 of the chapter, no fixed thinking budget is distributed, the Codex output names no model, and the alias list matches across the generator, the installer command, and the schema; the behavior of setting overrides is covered by `npm test` in `packages/stdd`) |
| Check for emphasis words in skills / agents | `node --test test/harness-wording.test.mjs` (whether words such as `必ず`, `絶対に`, or `IMPORTANT` appear; covers `packages/core`, `plugins/`, and this file; the convention is in `docs/config-driven-authoring.md` §11) |
| Check the size of skills / agents | `npm run check:harness-size` (limit per file and baseline for the total; the convention is in `docs/config-driven-authoring.md` §7; the script's own test is `node --test test/harness-size.test.mjs`) |
| Check the output language rules | `node --test test/output-language.test.mjs` (confirms that the rule and the agents state how the language of conversation and artifacts is decided, and that no skill hard-codes an output language; the policy is in `docs/config-driven-authoring.md`) |
| Check the structure definition of design documents | `node --test test/doc-structure.test.mjs` (whether chapter names, column names, and version declarations in the templates match `documenting-tech-specs/references/doc-structure.json`; both Japanese and English) |
| Check that the harness is written in English | `node --test test/harness-language.test.mjs` (rejects Japanese left in skills, agents, rules, script comments and this file, and skills whose `when_to_use` lacks Japanese trigger phrases; the convention is in `docs/config-driven-authoring.md` §13, the term list in `docs/glossary.md`) |
| Check that the English documents follow the Japanese originals | `npm run check:doc-translations` (rejects a missing English version, and an original that changed without the English version being reviewed; record the review with `node scripts/check-doc-translations.mjs --update <English version>`. The convention is in `docs/config-driven-authoring.md` §14. Links and untranslated text are checked by `node --test test/doc-translations.test.mjs`) |
| Check that Japanese and English templates correspond | `node --test test/template-languages.test.mjs` (rejects a missing English version `<name>.en.<ext>` in `templates/` and `examples/`, mismatches in structure and IDs, and untranslated text; the convention is in `docs/config-driven-authoring.md` §12) |
| Verify the checks for change propagation and copied facts | `bash test/spec-propagation.test.sh` / `bash test/state-claims.test.sh` (confirm that the documents to fix are derived from dependencies, that leftover outdated statements and copied facts are detected, and that STDD's own skills, agents, and conventions contain no copied facts) |
| Check generated files for drift | `npm run check:adapters` (checks that `.claude/` `.agents/` `.codex/` match `packages/core/`; agents are compared after the shared parts are inserted) |
| Check the shared parts of agents | `node --test test/shared-parts.test.mjs` (generation fails if a reference to a part is broken, and distributed agents contain no copies that were not moved into parts; the convention is in `docs/config-driven-authoring.md` §10) |

> **Core + Adapter**: the SSoT for skills / agents / hooks / the spec-first rule is `packages/core/{skills,agents,hooks,rules}`. `scripts/build-adapters.mjs` (`npm run build:adapters`) generates each agent's native format from it: the Claude view `.claude/`, and the Codex view `.agents/skills` and `.codex/` (agents as TOML, hooks as `.codex/hooks.json` + shared scripts). The generated files are committed. **Edit on the `packages/core/` side**; do not edit generated files such as `.claude/` directly (`npm run check:adapters` detects drift). `stdd init --agent claude|codex|both` handles installation into downstream projects.

In the downstream project's `.stdd.config.yml`, define `commands.typecheck` / `commands.test` / `commands.lint`. The stdd skills / agents run commands by referring to these settings.

---

## Code style

- **Language**:
  - Skills, agents, rules, `AGENTS.md`, script messages, and comments in distributed scripts are in English
  - Human-facing documents have a Japanese original and an English translation. Templates have both a Japanese and an English version
  - Internal design notes in `docs/` are in Japanese
  - Commit messages and code comments in this repository's own tests and tooling may be in Japanese
- **Markdown**: headings start from `#` (H1); fence code blocks with ` ``` `
- **JSON**: 2-space indent. `plugin.json` describes each plugin's metadata (`id` / `name` / `version` / `skills` / `description`)
- **YAML**: 2-space indent. Keys in `.stdd.config.yml` are snake_case (e.g. `primary_branch`)
- **File names**: IDs of skills / agents / plugins are kebab-case
- **Spec / PLAN documents**: follow the structure under `.claude/skills/documenting-requirements/templates/`, `.claude/skills/documenting-tech-specs/templates/`, and `.claude/skills/documenting-plans/templates/`

For details, see `.claude/skills/documenting-requirements/SKILL.md` (requirements), `.claude/skills/documenting-tech-specs/SKILL.md` (technical design), and `.claude/skills/documenting-plans/SKILL.md`.

---

## Testing policy

STDD proceeds in the order **Spec → Test → Implementation** (if the implementation is changed first, the Spec can no longer be trusted as the SSoT).

1. **Write the Spec**: first write `REQUIREMENTS.md` (business requirements), `TECH_DESIGN.md` (technical design), and `TEST_PLAN.md` (test strategy). The technical design documents (`TECH_DESIGN` / `TEST_PLAN` and the common `ARCHITECTURE` / `TABLE_DEFINITION` / `API_SPEC` / `DESIGN`) are collectively called technical specs (tech_specs). Tables and APIs are gathered in the common `TABLE_DEFINITION.md` / `API_SPEC.md` and referred to from features. For features with a UI, generate HTML wireframes with the `generating-wireframes` skill and refer to them from "2.4 UI/UX and screens" in REQUIREMENTS.md
2. **Write tests**: write tests based on the test strategy in TEST_PLAN.md (confirm the Red state)
3. **Implementation**: implement the minimum that makes the tests Green

Responsibilities of each test layer:

| Layer | Responsibility |
| ------------ | ------------------------------------------------------------- |
| Unit | Behavior of a single function or component |
| Integration | Cooperation between modules (DB / API / Server Action, etc.) |
| E2E | Scenarios from the user's point of view (if you use Playwright, see plugins/playwright) |

For stdd itself (documents and templates), the tests consist of audit scripts (grep / JSON validation / schema validation). For the specific commands, see the "verification commands" section of this file.

---

## Security notes

- **Secrets**: do not commit API keys, tokens, or passwords (this is a public repository, so deleting them later does not undo the leak). Exclude `.env` files with `.gitignore`
- **Personal information**: do not commit samples that contain information that can identify a person (names, email addresses, internal host names, etc.)
- **Information not handled in the public repository**: do not bring in values specific to internal projects, test user information, or production host names
- **Reporting vulnerabilities**: do not disclose vulnerabilities publicly; report them through GitHub Private Vulnerability Reporting as described in [`SECURITY.md`](SECURITY.md)

---

## Commit / change guidelines

> This repository is distributed read-only and does not accept issues or pull requests from outside (see [`README.md`](README.md)). The following are the maintainers' internal rules for making changes.

- **Commit granularity**: 1 commit = 1 logical change. Separate refactoring from feature additions
- **Commit messages**: state "what" and "why" in the body
- **Verification**: during the work, run only the verification commands related to the change, and run all of them once with `npm run verify` on macOS before creating a PR. CI (`.github/workflows/verify.yml`) runs the same script for every PR, but on Ubuntu, so it does not catch failures specific to the bash 3.2 and BSD tools of macOS
- **Evaluation results (eval-result)**: when changing a skill / agent, recording evaluation scores is **strongly recommended**
- **Breaking changes**: state breaking changes to the schema / skill API / plugin interface in the commit / release notes

---

## Reference: locations of the main files

| Type | Path |
| --------------------- | ----------------------------------------------- |
| Methodology document (includes the development flow diagram) | `packages/core/docs/stdd-methodology.md` |
| Feedback collection and the improvement loop | `packages/core/docs/feedback-loop.md` |
| Work modes and limits of applicability | `packages/core/docs/work-modes-and-limits.md` |
| Automating disciplines | `packages/core/docs/discipline-automation.md` |
| Pre-PR review | `packages/core/docs/review-process.md` |
| Discipline for parallel work | `packages/core/docs/parallel-work.md` |
| When to use a skill or an agent | `packages/core/docs/skill-and-agent.md` |
| Lineup and chapter structure of design documents | `packages/core/docs/spec-lineup.md` |
| Following specification changes | `packages/core/docs/spec-revision.md` |
| Cross-checking the ID chain | `packages/core/docs/id-chain.md` |
| SSoT for skills / agents / hooks / rules | `packages/core/{skills,agents,hooks,rules}/` |
| Requirements templates | `packages/core/skills/documenting-requirements/templates/` |
| Technical design template | `packages/core/skills/documenting-tech-specs/templates/tech-design.md` |
| PLAN template | `packages/core/skills/documenting-plans/templates/plan.md` |
| JSON Schema for the settings | `packages/core/schema/.stdd.config.schema.json` |
| View generator | `scripts/build-adapters.mjs` (`npm run build:adapters` / `check:adapters`) |
| Claude view (generated) | `.claude/skills/` `.claude/agents/` |
| Codex view (generated) | `.agents/skills/` `.codex/agents/*.toml` `.codex/hooks.json` `.codex/config.toml` |
| Design notes on multi-agent support | `docs/multi-agent-support.md` |
| Plugins | `plugins/` |
