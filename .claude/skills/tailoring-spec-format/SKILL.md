---
name: tailoring-spec-format
description: |-
  Decides this project's own spec format / lineup and applies it to the templates and configuration. Covers both the initial format decisions when introducing STDD (existing project) or bootstrapping (new project) and refinements during operation. Using the common spec and the first feature spec as material, it settles the required/optional spec files, project-specific sections, docs.layout, Priority criteria, test layer responsibilities and naming, records the decisions in the introduction PLAN / bootstrap PLAN, and applies them to the templates/configuration. To write the spec of an individual feature, use documenting-requirements (requirements) / documenting-tech-specs (technical design).
when_to_use: |-
  When working on "deciding the spec format", "tailoring templates", "tailoring", "deciding the spec lineup", "refining the spec format", "adapting STDD to the project", 「specフォーマット策定」「テンプレ特化」「テーラリング」「spec構成を決める」「specフォーマットのブラッシュアップ」「STDDをプロジェクトに合わせる」.
allowed-tools: Read, Write, Edit, Glob, Grep, Bash
---

# Tailoring the spec format

Rework the STDD templates to be **specific to this project** (tailoring).
Covers the **initial format decisions** when introducing STDD (existing project, step 3-4) or bootstrapping (new project, step 5), and **refinements** during operation (step 7).

> For the whole introduction/bootstrap flow, see [`guide-for-existing-project.md`](../../../packages/core/docs/guide-for-existing-project.md) / [`guide-for-new-project.md`](../../../packages/core/docs/guide-for-new-project.md);
> for the drivers, see [`introducing-stdd`](../introducing-stdd/SKILL.md) (existing) / [`starting-new-with-stdd`](../starting-new-with-stdd/SKILL.md) (new). This skill can also be called on its own.

## Design policy (important)

- **The format decisions themselves belong to a human** (business and team judgment). This skill sticks to the procedure of **prompting, recording and applying** them.
- **No agent orchestration**. The agent presents the decision points one at a time in the main session and has the human decide.
- Decisions are collected in the **"Format decision log" of the introduction PLAN / bootstrap PLAN** (SSoT). Do not write background or history in the specs themselves.

## Prerequisites (material)

- **Initial**: `docs/common/` (common spec) and the first feature spec already exist (reverse-engineered for an existing-project introduction, written in forward order for a new-project bootstrap).
- **Refinement**: multiple feature specs are already in operation.

---

## Procedure

### 1. Review the material

Understand the current state.

```
□ docs/common/REQUIREMENTS.md / ARCHITECTURE.md (structure of the common level)
□ The actual representative feature spec (REQUIREMENTS.md and the technical specs of the lineup in `docs.lineup`)
□ The current .stdd.config.yml (docs.layout / apps / commands)
□ The templates in use (`.claude/skills/documenting-requirements/templates/`, `.claude/skills/documenting-tech-specs/templates/`, or copies on the project side)
□ (step 7 only) Inconsistencies, excesses and gaps across all feature specs in operation
```

### 2. Present the decision points one at a time (★a human decides)

For each item, present **current state → options → recommendation** and have the user decide. Do not push everything at once.

| Decision point | Question | Where to apply |
| ------------ | ---- | ------ |
| **Spec file lineup** | How to combine the lineup of feature technical specs (`single`: TECH_DESIGN / TEST_PLAN; `layered`: API_DESIGN, SCREEN_DESIGN, the per-layer test designs and TEST_DESIGN; the default for new installs is `layered`), optional files (wireframes) and common (technical specs: TABLE_DEFINITION / API_SPEC / DESIGN) | `docs.lineup` in `.stdd.config.yml`, the project's templates |
| **Project-specific common sections** | Cross-cutting topics to add to common ARCHITECTURE (authentication and authorization / RLS and permissions / notifications / audit logs, etc.) | `docs/common/ARCHITECTURE.md` |
| **docs.layout path convention** | Single/multiple apps, how to divide `feature_path`, where common lives | `docs.layout` in `.stdd.config.yml` |
| **Priority criteria** | Concrete definitions of P0/P1/P2 in this project (what counts as Critical) | Template notes + decision log |
| **Division of responsibility among test layers** | Where to draw the line between E2E/Integration/Unit (match the existing test assets) | Test strategy section of the TEST_DESIGN template (TEST_PLAN with `single`) |
| **Naming and terms** | Project-specific vocabulary (actor names, domain terms), replacing template placeholders with actual values | Templates, common spec |

### 3. Record the decisions

Append each decision to the **"Format decision log"** of the PLAN in `docs/common/plans/` (existing-project introduction: `stdd-introduction.md` / new-project bootstrap: `stdd-bootstrap.md`).
Where there is no PLAN (e.g. running a refinement on its own), you may record them in the project's spec convention document (e.g. `docs/common/SPEC_CONVENTIONS.md`).

### 4. Apply to templates and configuration (mechanical)

Update the **project-side** artifacts according to the decisions (do not break the STDD core `.claude/skills/*/templates/` themselves).

```
□ Update docs.lineup / docs.layout in .stdd.config.yml (add/change common_* if needed). To change chapter or column names, write them in docs.structure; to change the feature abbreviations or common codes of response codes, write them in response_codes
□ Add the project-specific sections to docs/common/ARCHITECTURE.md
□ In the project-side templates (if the project has copies): delete unneeded sections / add project-specific sections / replace placeholders with actual values
□ If there are no project-side templates, state in the decision log that this is "the policy to apply to the next feature spec to be written"
```

### 5. (step 7 only) Identify the impact on existing specs

Changing the format creates differences in the feature specs in operation. List the affected scope, present it to the user, and treat the fixes as a separate task (create a PLAN if needed). Do not fix everything automatically in bulk.

---

## Rules

- **Decisions belong to a human**. The skill sticks to presenting options, recording and applying.
- Do not settle all items at once; get **agreement on each decision point**.
- **Do not edit the STDD core templates (`.claude/skills/*/templates/`) directly**. Apply changes on the project side.
- Collect decisions in the decision log; do not write background or "before/after the change" in the specs themselves (SSoT).

---

## When NOT to Use This Skill

- **Writing the spec of an individual feature**: use `documenting-requirements` (requirements) / `documenting-tech-specs` (technical design)
- **Deriving specs from an existing implementation**: use `reverse-engineering-feature-spec` / `reverse-engineering-common-spec`
- **Advancing the whole introduction flow**: `introducing-stdd` (it calls this skill at step 3-4 / 7)

---

## Reference files

- **Introduction guide (why / decision criteria)**: [guide-for-existing-project.md](../../../packages/core/docs/guide-for-existing-project.md) §step 3-4
- **Introduction driver**: [introducing-stdd skill](../introducing-stdd/SKILL.md)
- **Spec templates**: `../documenting-requirements/templates/` (REQUIREMENTS: feature / common) / `../documenting-tech-specs/templates/` (TECH_DESIGN and TEST_PLAN; API_DESIGN, SCREEN_DESIGN and their test designs; common technical level) / `../documenting-plans/templates/` (PLAN)
- **Spec writing skills**: [documenting-requirements skill](../documenting-requirements/SKILL.md) (requirements) / [documenting-tech-specs skill](../documenting-tech-specs/SKILL.md) (technical design)
- **Configuration schema**: `packages/core/schema/.stdd.config.schema.json`
