---
name: reverse-engineering-common-spec
description: |-
  When introducing STDD into an existing project, reverse-engineers the whole codebase to create the common-level specs (docs/common/REQUIREMENTS.md + ARCHITECTURE.md (system overview) + TABLE_DEFINITION.md (table definitions) + API_SPEC.md (if there is an API)). Generates, once at introduction, the SSoT that gives an overview of the service, system structure, repository structure, layer conventions, data model and API contract. To reverse-engineer a single feature/page, use reverse-engineering-feature-spec.
when_to_use: |-
  When working on "generate the common spec", "common level", "reverse-engineer the whole project", "create ARCHITECTURE.md", "document the architecture", 「共通spec生成」「common階層」「プロジェクト全体のリバースエンジニアリング」「ARCHITECTURE.md作成」「アーキテクチャのドキュメント化」. For requests to introduce STDD, use setup-stdd.
allowed-tools: Read, Write, Edit, Glob, Grep, Bash
---

# Reverse engineering the common spec

When introducing STDD into an existing (running) project, create the **common-level** specs with the whole codebase as input.

| Output | Content |
| ---- | ---- |
| `docs/common/REQUIREMENTS.md` | Service overview, actors, application structure (business requirements of the whole project) |
| `docs/common/ARCHITECTURE.md` | System overview (system structure, repository structure, layer conventions, stack, integrations, security, infrastructure; holds no data model/API) |
| `docs/common/TABLE_DEFINITION.md` | SSoT for all table definitions (card format, no ER diagram) |
| `docs/common/API_SPEC.md` | SSoT for the API contract (OpenAPI-style Markdown; if there is an API) |

Of these, `ARCHITECTURE.md` / `TABLE_DEFINITION.md` / `API_SPEC.md` are the common part of the technical specs (tech_specs) (→ `stdd-methodology.md` §3). For templates, see `../documenting-requirements/templates/requirements-common.md` (REQUIREMENTS) / `../documenting-tech-specs/templates/architecture-common.md` (ARCHITECTURE; TABLE_DEFINITION / API_SPEC are in the same directory).

## Position — only once, at introduction

The common level is an SSoT of which only 1 set exists in the whole project, and this skill is meant to run **only once, when introducing STDD**.
Later updates (e.g. architecture changes) are handled not by this skill but as regular spec updates with `documenting-requirements` (requirements) / `documenting-tech-specs` (technical design such as ARCHITECTURE).

```
STDD introduction flow (existing project)

1. reverse-engineering-common-spec  ← this skill (only once)
        ↓  the common level is in place
2. reverse-engineering-feature-spec ← repeat for each feature
        ↓
3. auto-implement                    ← forward STDD for new features from here on
```

**Reason for the order**: fixing the common level first (layer conventions, shared domain model, table definitions, API contract) makes the later per-feature reverse engineering (`reverse-engineering-feature-spec`) more accurate and faster.

---

## Principle — the implementation and configuration are the truth

At the common level too, **the implementation is the truth (Source of Truth)**. Do not write from guesses or ideals; check the primary source before writing.
Unlike the feature level, the primary sources to check are **structure, configuration and type definitions, not UI text**.

| What you write | Where to check (primary source) | Common mistakes |
| ------------ | ------------------ | -------------- |
| Application structure and responsibilities | Top-level directories / README | Making up app names and responsibilities |
| Package split | workspaces / dependency definitions in `package.json` | Guessing module boundaries |
| Layer conventions, dependency direction | Actual structure under `domain/`, lint rules | Writing generic Clean Architecture |
| External service integrations | Environment variables, places that import SDKs | Listing services not in use / missing ones in use |
| Table list (TABLE_DEFINITION) | Generated DB type definitions (`database.types.ts`, etc.) | Making up table and column names |
| Deployment, environments | CI/CD configuration (`.github/workflows`, etc.) | Guessing the branch → environment mapping |

---

## Reading order and checklist

The table of contents of `ARCHITECTURE.md` (system overview) is the reading order. The data model goes separately in `TABLE_DEFINITION.md` and the API contract in `API_SPEC.md`.

### 1. System structure (also gives the service overview and actors for `REQUIREMENTS.md`)

```
□ README / top-level directory structure → purpose of the service, application structure
□ Deployment configuration (vercel.json / Dockerfile / .github/workflows) → environments and branch strategy
□ Environment variables, SDK imports → external service integrations (authentication / DB / storage / email / monitoring, etc.)
```

### 2. Repository structure

```
□ workspaces / module split in package.json
□ Dependency management rules (which dependency lives where, whether imports between apps are restricted)
□ Responsibilities of shared packages (packages/shared, etc.)
```

### 3. Layered architecture

```
□ Structure under domain/ (models / repository / service / ports)
□ Dependency direction rules (UI → Service → Repository → DB, etc.), forbidden dependencies
□ 1 representative data flow (Server Action / API → Service → Repository)
```

### 4. Data model and DB design (→ write in `TABLE_DEFINITION.md`)

```
□ List the tables, taking the generated DB type definitions (database.types.ts, etc.) as correct
□ Classify into domain groups (card format, no ER diagram)
□ Design policy (logical deletion / primary keys / timestamp columns / migration conventions)
```

### 5. API contract (if there is an API → write in `API_SPEC.md`)

```
□ List the endpoints of Server Actions / API Route / RPC
□ Describe the types and contract of inputs/outputs (request / response) in OpenAPI-style Markdown
```

---

## Leave a "To confirm" marker where you are not certain

Where you are not certain of what you read from the implementation, state it with a **"To confirm" marker** (visible inline). In reverse engineering too, place it **together with a hypothesis**, "this is how the implementation reads", and have the user confirm or reject it. The SSoT for the syntax is [documenting-requirements SKILL, "To confirm" marker](../documenting-requirements/SKILL.md).
It is a **temporary note**: once human review settles the point, remove the marker (do not leave it permanently). Under the SSoT principle, a settled spec must not retain notes on the creation process or unsettled points.

```markdown
- **External wallet integration**: related tables and RPCs exist. ⚠️To confirm (hypothesis: enabled in production / confirm: scope currently in operation)
```

---

## Completion criteria

```
□ Created docs/common/REQUIREMENTS.md (service overview / actors / application structure)
□ Created docs/common/ARCHITECTURE.md (system overview: system structure / repository / layers; holds no data model/API)
□ Created docs/common/TABLE_DEFINITION.md (all table definitions, card format, no ER diagram)
□ Created docs/common/API_SPEC.md (if there is an API; SSoT for the API contract)
□ The table list matches the generated type definition file
□ No proper nouns or confidential values are included unnecessarily (if publication is expected)
□ Each "To confirm" marker comes with a hypothesis, and they are collected in the review request as "items for a human to confirm"
```

---

## When NOT to Use This Skill

- **Reverse engineering a single feature / page**: use `reverse-engineering-feature-spec`
- **Specifying a new feature**: use `documenting-requirements` (requirements) / `documenting-tech-specs` (technical design)
- **Updating the architecture after the common level exists**: handle it as a regular spec update with `documenting-tech-specs` (ARCHITECTURE/TABLE/API)

---

## Next steps

1. **Per-feature reverse engineering** → `reverse-engineering-feature-spec` (repeat for each feature, building on the common level)
2. **Implementing new features** → `auto-implement` (from here on, forward STDD: Spec → Test → Implementation)

---

## Reference files

- **Common templates**: `../documenting-requirements/templates/requirements-common.md` (REQUIREMENTS) / `../documenting-tech-specs/templates/architecture-common.md`, `table-definition-common.md`, `api-spec-common.md` (technical level)
- **Explanation of the 2-level structure**: `packages/core/docs/stdd-methodology.md` §3.1
- **Per-feature reverse engineering**: [reverse-engineering-feature-spec skill](../reverse-engineering-feature-spec/SKILL.md)
- **Requirements templates**: [documenting-requirements skill](../documenting-requirements/SKILL.md)
- **Technical design templates**: [documenting-tech-specs skill](../documenting-tech-specs/SKILL.md)
