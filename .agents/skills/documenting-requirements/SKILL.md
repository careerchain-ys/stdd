---
name: documenting-requirements
description: |-
  Templates and guidelines for creating and updating REQUIREMENTS.md (business, functional and non-functional requirements) at both the feature level and the common level. The SSoT for requirements (What & Why) in the STDD methodology, and also the SSoT for the SSoT principle and the "To confirm" marker. For technical design (TECH_DESIGN / ARCHITECTURE etc.) use documenting-tech-specs.
when_to_use: |-
  When working on requirements: "requirements", "requirements definition", "REQUIREMENTS.md", "use case", "acceptance criteria", "business requirements", "functional requirements", "non-functional requirements", "common requirements", 「要件定義」「ユースケース」「受入基準」「業務要件」「機能要件」「非機能要件」「common 要件」. For technical design, table definitions, API specifications and test strategy use documenting-tech-specs.
allowed-tools: Read, Write, Edit, Glob, Grep
---

# Writing the requirements document (REQUIREMENTS.md)

Create and update REQUIREMENTS.md (at both the feature and common levels) following the STDD (Spec and Test Driven Development) methodology.
Once the requirements (What & Why) are settled, hand over to the [documenting-tech-specs Skill](../documenting-tech-specs/SKILL.md) for technical design.

## Quick Start

Before you start writing, go through [guides/writing-procedure.md](guides/writing-procedure.md) (what to read, append or create, what not to write).

### Creating the requirements document for a new feature

1. **Create REQUIREMENTS.md**

   ```
   docs/<app>/<path>/REQUIREMENTS.md
   ```

   - Write in 3 layers: **business requirements → functional requirements → non-functional requirements** (for the core and extension chapters of the functional requirements, and how to write use case IDs, behavior, acceptance criteria and Priority, see "Basic principles" below)
   - For features with metrics, fill in the metric definition table in §2.3 (calculation logic, data source, proxy note)
   - See the [template (feature)](templates/requirements.md)

2. **Generate wireframes (WF)** (for features with a UI)

   ```
   docs/<app>/<path>/wireframes/
   ```

   - Generate HTML wireframes from the use cases in REQUIREMENTS.md (low fidelity, with real values for the main text)
   - See the [generating-wireframes Skill](../generating-wireframes/SKILL.md)
   - After generating them, link to `./wireframes/index.html` from "2.4 UI/UX and screens" in REQUIREMENTS.md

3. **Move on to technical design** → [documenting-tech-specs Skill](../documenting-tech-specs/SKILL.md) (technical specs in the lineup set by `docs.lineup`)

### Updating the requirements document of an existing feature

1. Check the corresponding REQUIREMENTS.md
2. Update it according to the change (use cases, acceptance criteria, non-functional requirements)
3. If the change affects the technical design or test strategy, hand over to documenting-tech-specs

## Two-level structure of Specs (common / feature)

Requirements are handled at 2 levels: the feature level (per feature) and the common level (the whole project).

| Level     | Role of REQUIREMENTS | Example location |
| ----------- | --- | --- |
| **common**  | SSoT for service-wide business requirements, cross-cutting business rules, non-functional requirements and terminology | `docs/common/REQUIREMENTS.md` |
| **feature** | Business requirements, functional requirements and feature-specific non-functional requirements of one feature | `docs/<app>/<feature>/REQUIREMENTS.md` |

- A feature's REQUIREMENTS **assumes and refers to** the common level (service purpose, actors, cross-cutting business rules, non-functional requirements). It must not contradict common.
- Centralize non-functional requirements, cross-cutting business rules and terminology in common; features refer to them with "Follows common".
- Common template: [`requirements-common.md`](templates/requirements-common.md). To create common requirements from an existing implementation, see the `reverse-engineering-common-spec` skill.

## Document location rules

Determine the location by applying the target app's `app` (`apps[].id`) and `feature_path` to the `docs.layout.requirements` template in `.stdd.config.yml`.

**Example**: implementation `<app.path>/app/login/page.tsx` → `docs/<app.id>/login/REQUIREMENTS.md`; component `<app.path>/components/<name>.tsx` → `docs/<app.id>/components/<name>/REQUIREMENTS.md`

## SSoT principle (highest priority)

⚠️ **A Spec document is a Single Source of Truth (SSoT) that describes only the current, latest specification.** Do not write any history, background, issues in progress or "this change" in it. Readers only want to know what is correct now. Leave history to git log, PR descriptions and issues.

> This section is the **SSoT for the SSoT principle** across all of STDD. It applies to every spec document: REQUIREMENTS / TECH_DESIGN / TEST_PLAN / all common documents. documenting-tech-specs and the reverse-engineering skills refer to it.

### Prohibited

The following are **prohibited in every spec document (REQUIREMENTS / TECH_DESIGN / TEST_PLAN / all common documents)**:

1. **Mentions of issues**: `Fixed in issue #123`, `Added in #456`, `In this issue`, `Closes #...`, etc.
2. **Background and history**: `Before the change` / `After the change` / `Before the update` / `After the update` / `Reason for the change` / `Reason for removal` / `Old specification` / `Was ... but changed to ...`, etc.
3. **Descriptions of the process**: `Added this time`, `Newly added`, `Changes the existing ...`, `... is already implemented`, `In this work`, etc.
4. **Notes on how the document was made**: `This document was created by reverse engineering`, `Created with reference to ...`, `Created based on the following`, etc.
5. **Comparisons**: the forms `Before / After`, `Old / New`, `Differences before and after the change`
6. **Copied facts**: counts, lists or thresholds copied from other documents, and assertions about creation status (`M of N screens are not yet created`). Refer to the source of truth instead

### Violations and corrections

For violations and corrections (history, mentions of issues, removed test cases, etc.), see [STDD violations and countermeasures, "Examples"](guides/stdd-violations.md).

### Self-check (run before committing)

Grep for the words below (ignoring case) and read each matching sentence. If it describes how something changed, fix it; if it explains the current specification or structure (`reuses the existing ...`, `consolidated into the common error codes`), leave it.

English documents:

```text
# History, background, process
this time | existing | newly added | already implemented | before the change | after the change | before the update | after the update
reason for the change | reason for removal | old specification | issue # | Closes # | reverse engineer
this work | this issue | scope of this work | this change

# Framing that hints at a past reorganization of tests / use cases
integrated into | integrate | consolidated into | consolidate | combined into | combine | merged into | merge
split into separate tests | separated the tests | originally | initially | previously | used to
```

Japanese documents:

```text ja
# 履歴・経緯・過程の記述
今回 | 既存 | 新規追加 | 実装済み | 変更前 | 変更後 | 更新前 | 更新後
変更理由 | 削除理由 | 旧仕様 | issue # | Closes # | リバースエンジニアリング
本対応 | 本issue | 今回のスコープ | 今回の変更

# テスト/ユースケース再構成の履歴を暗示するフレーミング
に統合 | を統合 | に集約 | を集約 | にまとめ | をまとめ | にマージ | をマージ
別テストに分割 | テストを分けた | 元々は | 当初は | 以前は
```

Find copied facts with `bash <skill_dir>/scripts/state-claims.sh <document you wrote>`.

A "reason" that legitimately explains the current specification, such as in a use case name or the reason for an architecture decision, is fine. What is prohibited is **the reason for the change itself** (why the specification was changed) and **framing that hints at a reorganization from a past structure**.

> Before writing, read [STDD violations and countermeasures](guides/stdd-violations.md) (details of the SSoT principle).

---

## "To confirm" marker (state unknowns together with a hypothesis)

While writing a Spec, where you are not certain or need the user to settle something, **do not omit the chapter or leave it blank**; place a **"To confirm" marker** there. Always keep the chapter structure of the template, and fill the parts you cannot complete with "hypothesis + To confirm" so that the spec stays **complete in coverage**.

> This is the **only confirmation marker** in all of STDD, and this section is its SSoT. Forward design (new projects, `starting-new-with-stdd`), reverse engineering (existing projects, `reverse-engineering-*`) and technical design (`documenting-tech-specs`) use the same syntax, and each skill refers here.

### The only syntax (visible, inline)

Choose the English or Japanese form by the language of the document.

- Standard form (directly below a list item or paragraph):

  ```markdown
  **⚠️To confirm** | hypothesis: <the answer you consider most reasonable now> / confirm: <what you want the user to confirm or reject>
  ```

  ```text ja
  **⚠️要確認**｜仮説: <現時点で最も妥当と考える答え>／確認: <ユーザーに是非を確かめたいこと>
  ```

- Short form for tables and inline use:

  ```markdown
  | Authentication | Supabase Auth ⚠️To confirm (hypothesis: email + OAuth is enough / confirm: whether SSO is required) |
  ```

  ```text ja
  | 認証 | Supabase Auth ⚠️要確認(仮説: メール＋OAuth で足りる / 確認: SSO 要件の有無) |
  ```

Do not use HTML comments, because they are invisible when rendered, or `※要確認`, because it carries no hypothesis.

### 3 rules

1. **Pair it with a hypothesis.** Do not place "To confirm" alone. For an unknown, first form the most reasonable **hypothesis** you can now, and put it in a form that **has the user confirm or reject it** (move forward by presenting hypotheses instead of in-depth interviews).
2. **Do not omit chapters.** Keep the template structure, and fill places that lack information with a hypothesis + "To confirm" marker. Do not create "apparent completion" by leaving blanks or deleting chapters.
3. **Visible and temporary.** The marker is a temporary note that is visible when rendered. Once the user has settled whether it is right, replace the hypothesis with the settled value and remove the marker. Do not leave markers in a settled spec (SSoT principle).

For good and bad examples, see [STDD violations and countermeasures, "To confirm" marker examples](guides/stdd-violations.md).

---

## Basic principles: REQUIREMENTS.md (requirements document)

**Purpose**: Define a feature's requirements in 3 layers, "business requirements → functional requirements → non-functional requirements", as the primary input for what follows (TECH_DESIGN / tests / code)

**The 3 layers of the outline**:

| Layer | Question it answers | What to write |
| --- | --- | --- |
| **Business requirements** | Why build it (Why) | Business problems, goals, KPIs, target users, usage scenarios |
| **Functional requirements** | What can be seen / done (What) | **Core**: use cases (behavior [steps] + acceptance criteria [EARS]), business rules / **Extension (only features it applies to; otherwise omit the whole chapter)**: metric definitions, UI/UX, external interfaces |
| **Non-functional requirements** | How well (How well) | Performance, availability, security, accessibility (feature-specific only; for shared ones refer to common §6) |

**Notation**:

- Write each use case in 2 parts: **behavior (numbered steps) + acceptance criteria (EARS, decision tables)**
- **Behavior → numbered steps** (1. 2. 3. …). State the subject of each step ("The user ...", "The system ...") and express the main flow of user operations and system responses (happy path + main branches). Keep it abstract (business language); put test data and selectors in the test code
- **Acceptance criteria and business rules → EARS** (always / WHEN / WHILE / IF / WHERE). Cover the detailed conditions, exceptions and data constraints the flow must satisfy. Do not repeat the steps; integrate edge cases with IF / WHERE

**What not to write**:

- Data models, aggregation implementation, APIs, screen items → TECH_DESIGN.md (data structures and APIs go in TABLE_DEFINITION / API_SPEC in common)
- References to implementation files, function names, class names, test implementation details

**Use case heading format**: **Do not** put sequential IDs such as `UC1.` or `J1.` in use case headings. Follow the template form `#### [Use case name]` and use only descriptive text that expresses the content. When appending to an existing REQUIREMENTS, match its existing heading format.

**Put the traceability ID on the `**ID**:` line directly below the heading, not in the heading** (e.g. `**ID**: UC-<feature>-01 / **Priority**: P0`). The heading stays descriptive text only, and the ID `UC-<feature>-NN`, separated from the name, stays stable and is carried through TECH_DESIGN / TEST_PLAN / tests / implementation (→ "Traceability" in the methodology). The ID is not a sequential **heading name**, so this is compatible with "do not put sequential IDs in headings" above.

### Priority guidelines

| Priority | Definition                                               | Test strategy              |
| -------- | -------------------------------------------------------- | -------------------------- |
| **P0**   | Critical Path - directly tied to the business, high frequency, integrates multiple systems | E2E required + Integration |
| **P1**   | Important - important but not on the Critical Path       | Consider E2E, Integration required |
| **P2**   | Nice to Have - edge cases, low frequency                 | Integration or Unit        |

## Next steps

Once REQUIREMENTS.md has been written and reviewed (including human review), move on to technical design ([documenting-tech-specs](../documenting-tech-specs/SKILL.md)) → PLAN ([documenting-plans](../documenting-plans/SKILL.md)).

## When NOT to Use This Skill

- **Technical design only**: TECH_DESIGN / TEST_PLAN / ARCHITECTURE / TABLE_DEFINITION / API_SPEC → documenting-tech-specs
- **Simple bug fixes / refactoring**: when the requirements (externally visible behavior) do not change
- **Documentation fixes only**: updating README, AGENTS.md / CLAUDE.md

## Checklist

### When creating REQUIREMENTS.md

```
□ The 3 layers, business, functional and non-functional requirements, are all present (stated even when the non-functional requirements are "Follows common")
□ Every statement belongs to one of the 3 layers (no flat, unclassified items)
□ Every use case has Priority + behavior (numbered steps) + acceptance criteria (EARS)
□ The behavior steps stay at the main flow (abstract), with no test data or selectors mixed in
□ The acceptance criteria (EARS) cover detailed conditions, exceptions and data constraints (edge cases use IF/WHERE)
□ For features with metrics, the metric definition table in §2.3 is filled in (calculation / data source / proxy note)
□ Approximate and proxy metrics are explicitly marked "Note displayed = required"
□ UI/UX design (generate HTML wireframes and link them from "2.4 UI/UX and screens") → generating-wireframes Skill
□ The acceptance criteria contain no vague words (appropriately / correctly) and no How (table names, functions, APIs)
□ Use case headings have the form `#### [Use case name]` (no sequential IDs such as UC1./J1.) / the traceability ID is on the `**ID**: UC-<feature>-NN` line directly below the heading
□ Out of scope
□ No history of changes is written (the Self-check passes)
```
