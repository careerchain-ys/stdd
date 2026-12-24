<!-- translation-of: README.ja.md sha256:5a493368329965344a76e0008bc223552a5a58549ed99bae1be79ca57b7ee526 -->
English | [日本語](README.ja.md)

# STDD (Spec and Test Driven Development)

[![npm version](https://img.shields.io/npm/v/@careerchain/stdd)](https://www.npmjs.com/package/@careerchain/stdd)
[![npm downloads](https://img.shields.io/npm/dm/@careerchain/stdd)](https://www.npmjs.com/package/@careerchain/stdd)
[![license](https://img.shields.io/npm/l/@careerchain/stdd)](LICENSE)

STDD is an open source project that provides a **methodology, templates, and a set of skills and agents** for AI agents and human developers to build software together, driven by specs and tests.

```bash
npx @careerchain/stdd init   # Introduce STDD into an existing or new project
```

The development flow runs in one direction, "**Spec → Test → Implementation**", and AI agents continuously verify that Spec, Plan, Test and Code are consistent. The aim is a development experience in which consistent documents and the project can coexist, even as the project grows and development continues over a long period.

---

## Getting started with STDD

**The steps are the same for new and existing projects.** Install STDD and tell Claude Code or Codex to set it up.
The router skill (`setup-stdd`) determines automatically whether the project is new or existing, and hands over to the matching driver skill.

```bash
cd my-project                 # An existing project, or a new empty directory
npx @careerchain/stdd init    # (1) Install the STDD set (both Claude and Codex by default. --agent claude|codex|both)
claude                        # (2) Start Claude Code (or codex)
# (3) Say "Set up STDD"
```

What the 3 steps do:

1. **`npx @careerchain/stdd init`** — places the views for the selected agents, `.stdd.config.yml` and `docs/` in the **current directory** (`--agent claude|codex|both`, default both). The Claude view is `.claude/` (skills / agents / hooks / settings). The Codex view is `.agents/skills`, `.codex/` (agents / hooks / config) and `AGENTS.md` (the spec-first rule is injected). Everything is **merged non-destructively**, file by file (existing settings and files you wrote are not polluted; `settings.json` is deep-merged, and only the marker block of `AGENTS.md` is updated). A manifest (`.claude/.stdd/manifest.json` / `.stdd/codex-manifest.json`) identifies what came from STDD.
2. **`claude` (or `codex`)** — starts the AI coding agent.
3. **"Set up STDD"** — the `setup-stdd` router checks whether there is code, confirms with you, and delegates as follows.

| Verdict | Skill it delegates to | Flow it drives | Guide |
| --- | --- | --- | --- |
| **New** (no code) | `starting-new-with-stdd` | App scaffold → common design → first feature → format decisions → feature loop | [`guide-for-new-project.en.md`](packages/core/docs/guide-for-new-project.en.md) |
| **Existing** (has code) | `introducing-stdd` | Reverse-engineer the common spec → feature inventory → reverse-engineer a representative feature → format decisions → feature loop → forward operation | [`guide-for-existing-project.en.md`](packages/core/docs/guide-for-existing-project.en.md) |

Progress is kept in `docs/common/plans/` (new = `stdd-bootstrap.md` / existing = `stdd-introduction.md`), so you can resume across sessions.
If it is clear whether the project is new or existing, you can also name `starting-new-with-stdd` / `introducing-stdd` directly without going through the router.

### Updating from an earlier version

When you run `npx @careerchain/stdd init` again, files that are no longer distributed are deleted if you have not edited them, and kept and reported if you have.
The writer agents for requirements, technical design and PLAN, and the `implementer` agent, are no longer distributed. The main session now writes using skills
([`skill-and-agent.en.md`](packages/core/docs/skill-and-agent.en.md)). If definitions of `requirements-writer` / `tech-specs-writer` /
`plan-writer` / `implementer` remain because you edited them, `auto-implement` does not call them, so delete them if you do not need them.

---

## Directory structure

```
stdd/
├── README.md / README.ja.md   # This file (English / Japanese)
├── AGENTS.md                  # AI agent configuration (follows the agents.md standard)
├── LICENSE                    # Apache License 2.0
├── NOTICE                     # Copyright notice
├── packages/
│   ├── core/                  # SSoT (agent-independent) — source for generating each view
│   │   ├── docs/  schema/     # Methodology / introduction guides / JSON Schema
│   │   └── skills/ agents/ hooks/ rules/  # skills / agents / hooks / spec-first rule
│   └── stdd/                  # Introduction CLI (npm package `@careerchain/stdd`)
├── scripts/
│   └── build-adapters.mjs     # Generator from core to each agent view (--check detects drift)
├── templates/                 # Project templates for reference
│   ├── minimal/               # Minimal template
│   └── nextjs-supabase-starter/ # Next.js + Supabase starter (plugins included)
├── plugins/                   # Plugins by technology stack
│   ├── nextjs-supabase/       # Skills for Next.js + Supabase
│   ├── playwright/            # Skills for Playwright E2E
│   └── worktree/              # Skills for git worktree + devcontainer
├── .claude/                   # Claude view (generated from core, committed): agents / skills / hooks / rules
├── .agents/skills/            # Codex view: skills (same SKILL.md standard, generated)
├── .codex/                    # Codex view: agents (TOML) / hooks / config (generated)
└── docs/                      # Policies, authoring conventions, design notes
```

`.claude/`, `.agents/` and `.codex/` are committed artifacts that `scripts/build-adapters.mjs` generates from `packages/core/` (edit on the core side, and check for drift with `npm run check:adapters`). Each plugin directory contains `plugin.json` (plugin metadata) and `skills/`. For the plugin separation policy, see [`docs/plugin-separation-policy.md`](docs/plugin-separation-policy.md).

---

## Related documents

**Introduction guides (by use case)**

- [`packages/core/docs/guide-for-new-project.en.md`](packages/core/docs/guide-for-new-project.en.md) — bootstrapping a new project (forward from the start)
- [`packages/core/docs/guide-for-existing-project.en.md`](packages/core/docs/guide-for-existing-project.en.md) — introduction to an existing project (retroactive bootstrap → forward)

**Methodology**

- [`packages/core/docs/stdd-methodology.en.md`](packages/core/docs/stdd-methodology.en.md) — the STDD methodology (one-way flow starting from the Spec, two-level Spec structure, test strategy, development flow diagrams)

**Reference for development and operation**

- [`AGENTS.md`](AGENTS.md) — project information for AI agents
- [`packages/core/README.en.md`](packages/core/README.en.md) — the core package and details of `.stdd.config.yml`
- [`docs/plugin-separation-policy.md`](docs/plugin-separation-policy.md) — plugin separation policy and list of core skills
- [`docs/config-driven-authoring.md`](docs/config-driven-authoring.md) — conventions for config-driven authoring of skills / agents / hooks
- [`SECURITY.en.md`](SECURITY.en.md) — how to report security vulnerabilities

---

## Current limitations

- **The scope is limited to "web apps operated in a browser".** The methodology and templates themselves do not depend on a technology stack, and you can bootstrap with any web framework (Next.js / Rails / Django / Laravel, etc.). However, browser checks in the QA flow (Playwright MCP), wireframes and UI captures **assume a browser UI**, so native mobile apps (React Native, etc.) and CLIs or backend-only services without a UI are currently outside the main scope.
- **The methodology has limits of applicability.** STDD prioritizes quality by default, so the burden is heavy at stages where requirements change often or speed is needed. [`Work modes and limits`](packages/core/docs/work-modes-and-limits.en.md) describes emergency mode, for situations that need speed (entered only when the user explicitly says so), and guides for judging when STDD should not be applied as is.
- The officially supported AI agents are **Claude Code** and **OpenAI Codex**. The native format of each agent (Claude = `.claude/`, Codex = `.agents/skills`, `.codex/` and `AGENTS.md`) is generated from a single SSoT (`packages/core`). Select with `npx @careerchain/stdd init --agent claude|codex|both` (default both). For Claude Code, Opus 5.6 (alias `opus`) is the default model, and v2.1.354 or later is recommended (details in [`model-selection.en.md`](packages/core/docs/model-selection.en.md)). Support for other agents is under consideration as needed, since `AGENTS.md`, which follows the agents.md standard, is also provided.

---

## Contributing

This repository is **distributed read-only**. Issues, pull requests and community contributions from outside are not accepted (you are free to fork and use it within the terms of the Apache License 2.0).

The one exception is **reports of security vulnerabilities**, which are accepted through GitHub Private Vulnerability Reporting as described in [`SECURITY.en.md`](SECURITY.en.md).

---

## License

[Apache License 2.0](LICENSE)

For the copyright notice, see [`NOTICE`](NOTICE).
