---
name: introducing-stdd
description: |-
  Drives the introduction of STDD into an existing (running) project step by step in agent sessions. Following the introduction guide, it goes from common spec generation → feature inventory → reverse engineering a representative feature → format decisions → feature loop → transition to forward operation, calling existing skills in order (reverse-engineering-common-spec / reverse-engineering-feature-spec / auto-implement / verifying-consistency). Progress is kept in the introduction PLAN, so work can resume across sessions. To reverse-engineer only a single feature, use reverse-engineering-feature-spec directly.
when_to_use: |-
  When starting or resuming the introduction of STDD into an existing (running) project and the existing-project flow is settled: "add stdd to an existing project", "continue the introduction", "introduction bootstrap", 「既存プロジェクトにstddを入れる」「導入の続き」「導入ブートストラップ」. When new/existing is not yet settled, the first entry point is setup-stdd (router), which decides and delegates to this skill.
allowed-tools: Read, Write, Edit, Glob, Grep, Bash
---

# STDD introduction driver (existing projects)

A **thin driver** that advances the introduction of STDD into an existing project one step at a time in a session.
It has no implementation logic of its own: at each step it **calls existing skills in order**, stops at human decision points, and records progress in the **introduction PLAN**.

> For the "why" and "what to decide at each step", see [`guide-for-existing-project.md`](../../../packages/core/docs/guide-for-existing-project.md).
> This skill is its operational executor.

## Design policy (important)

- **No agent orchestration**. This is a lightweight driver in which the agent works through the procedure in the main session.
- The introduction happens once and consists mainly of decisions, so **always keep a human in the loop** (confirm format decisions, priority order and granularity with the user).
- State lives only in the introduction PLAN (`docs/common/plans/stdd-introduction.md`). This skill is stateless.

---

## On launch

### 1. Check whether the introduction PLAN exists

```
docs/common/plans/stdd-introduction.md
```

- **Does not exist → first run**: run the "First-run flow" below and create the introduction PLAN.
- **Exists → resume**: read the introduction PLAN, present the first unchecked item (`- [ ]`) as "what to do next", and run that step.

### 2. Check the configuration

Read `.stdd.config.yml` and note `apps[]` / `docs.layout` (including `common_requirements` / `common_architecture`). If the file is missing, run **step 0 (interactive setup)** (see "step 0" below for details).

---

## Step table

Each step has a "skill to call" and "what to stop and confirm with a human".

| step | What to do | Skill to call | ★Stop and confirm |
| ---- | -------- | ---------- | ------------- |
| 0 | Create `.stdd.config.yml` interactively (see "step 0" below) / place templates and skills | — | Structure (single/multiple apps, path convention) |
| 1 | Generate the common level | `reverse-engineering-common-spec` | List of **"To confirm" markers** after generation |
| 1.5 | Feature inventory + priority order → write to the introduction PLAN | — | ★ Feature list and priority order (from P0) |
| 2 | Reverse-engineer 1 representative feature | `reverse-engineering-feature-spec` | ★ Spec granularity and scope |
| 3-4 | Decide the format → tailor the templates | `tailoring-spec-format` | ★★ Format decisions (tailoring) |
| 5 | Loop through the remaining features in priority order | `reverse-engineering-feature-spec` | ★ Granularity of each feature |
| 6 | Move to forward operation. Set up CI first, so that later PRs go through the checks | `setting-up-ci` → `auto-implement` (from here on) | ★ CI draft; confirm the introduction is complete |

After reverse-engineering each feature, check that spec ⇔ test ⇔ implementation are consistent with `verifying-consistency`.

---

## First-run flow (when there is no introduction PLAN)

1. **Inspect the project**: get a quick picture of the directory structure, `package.json` and routing.
2. **step 0 (interactive setup)**: if `.stdd.config.yml` is missing, go through inspect → draft → confirm → write interactively, following "step 0" below.
3. **Run step 1**: call `reverse-engineering-common-spec` to generate the common level. List the **"To confirm" markers** (with hypotheses) and present them to the human.
4. **step 1.5 (★human decision)**: identify features from the routing and main domains, and **agree on the priority order with the user**.
5. **Create the introduction PLAN**: create `docs/common/plans/stdd-introduction.md` from `templates/introduction-plan.md`, listing the features in priority order.
6. Present "Next is step 2 (reverse-engineer a representative feature)" and stop.

---

## Resume flow (when the introduction PLAN exists)

1. Read the introduction PLAN and note what is done (`- [x]`) and not started (`- [ ]`).
2. Present only the first item not started as "what to do next".
3. After the user agrees, call the skill for that step and run it.
4. When done, change the item in the introduction PLAN to `- [x]`, and append any format decisions to the "decision log".
5. Present the next item not started and stop (**1 step at a time**; do not turn it into a fully automatic batch).

---

## step 0: interactive setup (details)

When `.stdd.config.yml` is missing, this skill itself goes through **inspect → draft → confirm → write** interactively (it calls no sub-skill).

### 0-1. Inspect the repository (automatic)

Read the repository and infer the structure:

```
□ Top-level structure / workspaces in package.json → apps[] candidates (id, path)
   - monorepo: each workspaces entry, apps under apps/* or packages/*
   - single app: root structure (id is the project name, "web", etc.)
□ scripts in package.json → commands (test / typecheck(tsc) / lint / format)
□ DB type generation command (e.g. supabase gen types) → commands.db_types candidate
□ git default branch → project.primary_branch
□ framework (next / remix / vite / sveltekit, etc.) → apps[].framework
□ Existing docs/ structure → infer the docs.layout pattern
```

### 0-2. Present a draft

Generate a draft `.stdd.config.yml` from the inspection results and present it. Put the `yaml-language-server` schema directive at the top. **Do not leave items blank even when you cannot fully infer them: fill in the inferred value (hypothesis), add a `# ⚠️To confirm: …` comment, and ask the user whether it is right** (this applies the same "hypothesis + confirmation" principle as the ["To confirm" marker](../documenting-requirements/SKILL.md) in specs to the config draft).

```yaml
# yaml-language-server: $schema=<URL or relative path of the schema>
project:
  name: <inferred>
  primary_branch: <git default branch>
apps:
  - id: <inferred>          # ^[a-z][a-z0-9_-]*$
    path: <inferred>
commands:
  typecheck: <inferred>
  test: <inferred>
docs:
  lineup: layered    # use single to keep the technical specs in 2 files, TECH_DESIGN / TEST_PLAN
  layout:
    common_requirements: docs/common/REQUIREMENTS.md    # only when using the common level
    common_architecture: docs/common/ARCHITECTURE.md
    common_table_definition: docs/common/TABLE_DEFINITION.md
    common_api_spec: docs/common/API_SPEC.md             # when there is an API
    requirements: docs/{{app.id}}/{{feature_path}}/REQUIREMENTS.md
    api_design: docs/{{app.id}}/{{feature_path}}/API_DESIGN.md
    api_test_design: docs/{{app.id}}/{{feature_path}}/API_TEST_DESIGN.md
    screen_design: docs/{{app.id}}/{{feature_path}}/SCREEN_DESIGN.md
    screen_test_design: docs/{{app.id}}/{{feature_path}}/SCREEN_TEST_DESIGN.md
    test_design: docs/{{app.id}}/{{feature_path}}/TEST_DESIGN.md
    plan: docs/{{app.id}}/{{feature_path}}/plans/{{date}}.md
```

### 0-3. ★Confirm (stop)

Before writing, confirm these in particular with the user:

```
□ Single / multiple apps, and the id and path of each app
□ docs.layout path convention (adjustments such as omitting {{app.id}} for a single app)
□ Whether the test / typecheck commands actually work
□ Whether to use the common level (if so, include common_requirements / common_architecture)
□ Whether to use worktree / devcontainer (whether to add a workflow section)
```

### 0-4. Write & validate

- After agreement, write `.stdd.config.yml` to the repository root.
- Validate against the schema (procedure in `packages/core/README.md` "JSON Schema のローカル検証" ("Validating the JSON Schema locally")):
  ```
  npx -y js-yaml .stdd.config.yml > /tmp/stdd.json
  npx -y ajv-cli@5 validate --spec=draft2020 -s packages/core/schema/.stdd.config.schema.json -d /tmp/stdd.json
  ```
- If the skills / agents / templates are not yet in place (vendored or referenced), tell the user how to do it.
- Once validation passes, go to step 1.

### Completion criteria

```
□ .stdd.config.yml exists and passes schema validation
□ The apps / commands / docs.layout that later steps refer to are all present
```

> Placement may be delegated to `npx @careerchain/stdd init` (installs `.claude/` and `.stdd.config.yml` in the current directory). If it has not been run, step 0 points the user to it.

---

## Rules

- **1 step at a time**. Do not process multiple features in a row without confirmation.
- **Stop at ★ points** and ask the user (priority order, granularity, format).
- In the reverse-engineering phase, "the implementation is the truth". Do not write specs from guesses.
- Keep progress and history nowhere but the introduction PLAN (SSoT principle: do not write "this time", "before the change", etc. in the specs themselves).

---

## When NOT to Use This Skill

- You want to **reverse-engineer only a single feature**: use `reverse-engineering-feature-spec` directly
- You want to create **only the common level**: use `reverse-engineering-common-spec` directly
- You want to **implement a new feature** (in a project that already has STDD): use `auto-implement`
- Bootstrapping a **new project** (no code yet): use `starting-new-with-stdd`

---

## Reference files

- **Introduction guide (why / decision criteria)**: [guide-for-existing-project.md](../../../packages/core/docs/guide-for-existing-project.md)
- **Introduction PLAN template**: [templates/introduction-plan.md](templates/introduction-plan.md)
- **Reverse engineering the common level**: [reverse-engineering-common-spec skill](../reverse-engineering-common-spec/SKILL.md)
- **Reverse engineering a feature**: [reverse-engineering-feature-spec skill](../reverse-engineering-feature-spec/SKILL.md)
- **Format decisions and tailoring (step 3-4 / 7)**: [tailoring-spec-format skill](../tailoring-spec-format/SKILL.md)
- **Consistency check**: [verifying-consistency skill](../verifying-consistency/SKILL.md)
- **Forward operation (implementing new features)**: [auto-implement skill](../auto-implement/SKILL.md)
