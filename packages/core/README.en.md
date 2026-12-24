<!-- translation-of: README.md sha256:0a7304b0b3d586959f27e3c1e4e86d4f79e1b10fc0efa4c33bc239201e2cf4d5 -->
> This is a translation. The Japanese original is [README.md](./README.md).

# @stdd/core

The core package that brings together the **methodology documents**, **Spec / PLAN templates** and **JSON Schema for project configuration** of STDD (Spec and Test Driven Development).

It contains only the general parts that do not depend on a technology stack or runtime environment.
Know-how for specific stacks (Next.js + Supabase, Playwright, devcontainer + worktree, etc.) is separated into plugins (`@stdd/plugin-*`).

---

## Directory structure

```
packages/core/
├── docs/
│   └── stdd-methodology.md       # What STDD is / development flow (includes Mermaid diagrams)
├── schema/
│   └── .stdd.config.schema.json  # JSON Schema for .stdd.config.yml (Draft 2020-12)
└── README.md                     # This file
```

> The spec / PLAN templates are collected in `.claude/skills/documenting-requirements/templates/` (REQUIREMENTS),
> `.claude/skills/documenting-tech-specs/templates/` (TECH_DESIGN and TEST_PLAN, API_DESIGN, SCREEN_DESIGN and their test designs, and the technical documents of the common level) and
> `.claude/skills/documenting-plans/templates/` (PLAN).

---

## If you are new here

1. Read `docs/stdd-methodology.en.md` to get the overall picture of STDD and its flow diagrams
2. Create `.stdd.config.yml` in your project and enable IDE completion / validation with `schema/.stdd.config.schema.json`
3. Start writing specs, referring to the templates of the `documenting-requirements` (requirements) and `documenting-tech-specs` (technical design) skills (`.claude/skills/documenting-requirements/templates/` and `.claude/skills/documenting-tech-specs/templates/`)

---

## Minimal example of `.stdd.config.yml`

```yaml
project:
  name: my-app
  primary_branch: main

apps:
  - id: web
    path: apps/web

commands:
  # Specify these for the stack you use (STDD does not depend on a stack. The following is a Node/TS example)
  typecheck: "npx tsc --noEmit"
  test: "npm test"

docs:
  lineup: "layered"   # single (when omitted): TECH_DESIGN + TEST_PLAN / layered: separate design documents for API and screens
  layout:
    # common level (specs that give an overview of the whole project. Optional)
    common_requirements: "docs/common/REQUIREMENTS.md"
    common_architecture: "docs/common/ARCHITECTURE.md"
    # feature level (specs per feature)
    requirements: "docs/{{app.id}}/{{feature_path}}/REQUIREMENTS.md"
    api_design: "docs/{{app.id}}/{{feature_path}}/API_DESIGN.md"
    api_test_design: "docs/{{app.id}}/{{feature_path}}/API_TEST_DESIGN.md"
    screen_design: "docs/{{app.id}}/{{feature_path}}/SCREEN_DESIGN.md"
    screen_test_design: "docs/{{app.id}}/{{feature_path}}/SCREEN_TEST_DESIGN.md"
    test_design: "docs/{{app.id}}/{{feature_path}}/TEST_DESIGN.md"
    plan: "docs/{{app.id}}/{{feature_path}}/plans/{{date}}.md"
```

`common_requirements` / `common_architecture` point to the **common level** specs that give an overview of the whole project
(the whole-project version of `REQUIREMENTS.md`, and `ARCHITECTURE.md`, the whole-project version of `TECH_DESIGN.md`). They are optional, and
projects that do not use the common level may omit them. Technical design documents such as `ARCHITECTURE` / `TECH_DESIGN` / `TABLE_DEFINITION` / `API_SPEC` / `TEST_PLAN` / `DESIGN` are collectively called technical specs (tech_specs). For details, see
[`docs/stdd-methodology.en.md`](docs/stdd-methodology.en.md) §3; for how to choose the lineup, see [`docs/spec-lineup.en.md`](docs/spec-lineup.en.md).

Place Next.js / Remix / SvelteKit or similar in `apps/web/` and this works as is.
For a setup with several apps (e.g. `admin` and `web`), add several items to `apps[]`.

### Enabling IDE completion

Add a `yaml-language-server` directive at the top of `.stdd.config.yml` to get completion and validation in VS Code, Neovim and other editors.

**(A) When referring from inside this repository (relative path)**:

```yaml
# yaml-language-server: $schema=./packages/core/schema/.stdd.config.schema.json
```

**(B) When referring from a downstream project (raw URL)**:

```yaml
# yaml-language-server: $schema=https://raw.githubusercontent.com/careerchain-ys/stdd/main/packages/core/schema/.stdd.config.schema.json
```

(B) fetches the schema from GitHub each time instead of vendoring this package directly.
For production use, we recommend replacing `main` with a release tag (e.g. `v0.1.0`) to pin the version.

> **Note**: The organization name in the URL above (`careerchain-ys`) is only the **name of the organization that hosts the public repository**. Using stdd involves no concepts or dependencies specific to that organization. The `$id` URL is resolved, as the identifier of the JSON Schema, from `yaml-language-server` references in downstream projects, so it is kept as is for compatibility. If the GitHub org / repo is renamed in the future, the URL will be updated in a separate phase.

---

## Validating the JSON Schema locally

You can validate the syntax of the schema itself with `ajv-cli`:

```bash
npx -y ajv-cli@5 compile --spec=draft2020 -s packages/core/schema/.stdd.config.schema.json
```

To validate a `.stdd.config.yml`, convert the YAML to JSON and then run `validate`:

```bash
npx -y js-yaml my-project/.stdd.config.yml > /tmp/stdd.json
npx -y ajv-cli@5 validate --spec=draft2020 \
  -s packages/core/schema/.stdd.config.schema.json \
  -d /tmp/stdd.json
```

---

## What this package does not include

- Generated files for each agent (`.claude/` `.agents/` `.codex/`) → `scripts/build-adapters.mjs` generates them from `packages/core/{skills,agents,hooks,rules}`, and they are committed at the repository root (not included in this package)
- Plugins (`@stdd/plugin-nextjs-supabase`, `@stdd/plugin-playwright`, `@stdd/plugin-worktree`)
- The renderer for config-driven authoring (`packages/shared-rendering/`)
- **Declaration of where test files go** (`e2e/tests/...`, `<app>/components/*.test.tsx`, etc. are currently written directly in the templates). Whether to introduce `tests.layout` into the schema will be reevaluated in Phase 1-B
- Sample projects (`examples/`)

These will be added step by step in separate issues / PRs from Phase 1-B onward.

---

## License

Apache License 2.0 (see `LICENSE` at the repository root)
