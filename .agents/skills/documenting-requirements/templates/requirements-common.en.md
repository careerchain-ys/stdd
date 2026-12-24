# REQUIREMENTS.md template (common)

**Purpose**: The SSoT that gives an overview of the requirements of the whole project. Each feature's REQUIREMENTS.md assumes it.

**Location**: `docs/common/REQUIREMENTS.md`

## Chapter outline (three layers + core/extension)

As with features, the outline is the three layers **business requirements → functional requirements (optional) → non-functional requirements**.
Because common spans the whole project, it opens with "Service overview / Actors / Glossary".
Write functional requirements only when there are requirements that affect the architecture design.
Non-functional requirements and cross-cutting business rules are centralized here (features refer to them with "Follows common").

| Category | Section | Applies |
| --- | --- | --- |
| Opening [core] | Service overview / Actors / Glossary | Always |
| Business requirements [core] | Business problems / Business goals and KPIs | Always |
| Functional requirements | * Define as needed | Only if applicable |
| Non-functional requirements [core] | Performance, availability, security, cross-cutting business rules | Always |
| Out of scope [core] | | Always |

**Notation**: Use cases have two parts, **behavior (numbered steps with explicit subjects) + acceptance criteria (EARS)**. Cross-cutting business rules use EARS.

## Template structure

````markdown
# [Project name] — Overall requirements (common)

Requirements for individual features go in each feature's `REQUIREMENTS.md`, which assumes this document.

## 1. Service overview

(Problem to solve, value provided, basic characteristics)

## 2. Actors

| Actor | Description | Permissions |
| ----- | ----------- | ----------- |
|       |             |             |

## 3. Glossary

| Term | Definition |
| ---- | ---------- |
|      |            |

## 4. Business requirements

### 4.1 Business problems

| Problem | Current situation |
| ------- | ----------------- |
|         |                   |

### 4.2 Business goals / KPIs

| Goal | KPI | Target |
| ---- | --- | ------ |
|      |     |        |

## 5. Functional requirements

## 6. Non-functional requirements

### 6.1 Performance / availability

### 6.2 Security / authorization

### 6.3 Accessibility / usability

### 6.4 Cross-cutting business rules

```
[ALWAYS] The system shall ...
```

## 7. Out of scope

Template version: 1.0
````

## Notation and writing criteria

- Functional requirements are optional. Write them in §5 only when there are overall requirements that affect the architecture design; otherwise §5 may be omitted entirely.
- When you write functional requirements, use EARS. Use cases of individual features (behavior + acceptance criteria) go in each feature's `REQUIREMENTS.md`, not in common.
- Centralize cross-cutting business rules in EARS, and have features refer to them as "Follows common / see common" (do not duplicate them).

## Writing criteria checklist

```
□ The core chapters (opening, business requirements, non-functional requirements, out of scope) are all present
□ Functional requirements (§5) are optional. If written, they are limited to overall requirements that affect the architecture design
□ If functional requirements are written, each one is written in EARS
□ The glossary defines the terms that are interpreted differently across features
□ Cross-cutting business rules are centralized in EARS
□ Non-functional requirements are gathered in §6, not scattered
□ There is no history, background or version description (SSoT)
```

## What not to write here (division of responsibility)

- Detailed requirements of individual features (use cases, acceptance criteria, metrics) → each feature's **REQUIREMENTS.md**
- System architecture diagrams, layer conventions, tech stack details → common **ARCHITECTURE.md**
- Table definitions → common **TABLE_DEFINITION.md** / API specifications → common **API_SPEC.md**
- E2E test implementation details → test code
- History, background, version (SSoT principle)

## Template history

The version in the last row is the current version. When you change the template, raise the version by 0.1 and write the steps for bringing existing documents up to the new version.

| Version | Change | How to update existing documents |
| --- | --- | --- |
| 1.0 | Started version management (the content at this point is 1.0) | Add "Template version: 1.0" to the end of the document |
