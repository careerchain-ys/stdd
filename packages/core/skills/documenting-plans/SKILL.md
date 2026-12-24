---
name: documenting-plans
description: |-
  Guidelines for creating and managing PLAN documents (implementation task lists). Manages the implementation plan of each session in the STDD methodology.
when_to_use: |-
  When working on a PLAN: "PLAN", "task list", "implementation plan", "session plan", "start implementation", "STDD implementation", "implement a feature", 「タスクリスト」「実装計画」「セッション計画」「実装開始」「STDD実装」「機能実装」.
allowed-tools: Read, Write, Edit, Glob, Grep
---

# Creating and managing PLAN documents

Create and manage PLAN documents, which hold the implementation tasks of each session in the STDD (Spec and Test Driven Development) methodology.

## Quick Start

### What a PLAN document is

**A task list that breaks the implementation work of the current session into implementable units**

The agent does the actual work by following this task list.

### Purpose

**To clearly separate the Spec documents, which are the SSoT (Single Source of Truth), from flow documents**

- Spec documents: the SSoT of requirements and specifications (always kept up to date)
- PLAN documents: the work plan of the current session

### Template

For the detailed template, see [templates/plan.md](./templates/plan.md).

## Document location rules

The location is set by the `docs.layout.plan` path template in `.stdd.config.yml`. Neutral example:

```
docs/<app>/<feature-path>/plans/[yyyy-mm-dd].md
```

`docs.layout.plan` is optional. A project without this setting does not use PLANs, so do not create one.

**Examples**:

```
docs/<app.id>/projects/project-list/plans/2026-01-30.md
docs/<app.id>/profile/skills/plans/2026-01-30.md
```

## When to create

### Implementing a new feature (creating new Spec documents)

```
1. Create REQUIREMENTS.md
   ↓
2. Create the technical design and test plan (lineup set by `docs.lineup`)
   ↓
3. Stakeholder / architect review
   ↓
4. ★ Create the PLAN document
   - Tasks are tests and implementation only
   ↓
5. Create tests → implement
   ↓
6. Review
```

### Adding to an existing feature (Spec documents already exist)

```
1. Update the Spec documents (`revising-specs`)
   ↓
2. ★ Create the PLAN document
   - Tasks are tests and implementation only
   ↓
3. Create tests → implement
   ↓
4. Review
```

## Structure of a PLAN document

Include the following sections in a PLAN document:

### 1. Implementation scope

- Which part of REQUIREMENTS.md / TECH_DESIGN.md to implement
- Which of P0/P1/P2 to target

### 2. Task list

Break down tasks in the order test creation → implementation:

1. **Create tests (Red)**: Unit → Integration → E2E
2. **Implement (Green)**: the implementation corresponding to the tests
3. **Run tests and verify**

Finish Spec updates before the PLAN. If the Spec needs fixing during the session, fix the Spec first and then adjust the PLAN.

### 3. File structure

**Purpose**: Make clear which files are created or changed in this session

**Legend**:

- `(new)`: A file to create
- `(modified)`: An existing file to modify
- `(unchanged)`: No change (reference only)

### 4. Implementation details

Describe the implementation approach of each file concisely:

- Page components: why a server or client component was chosen
- Server Actions: overview of the process flow
- Validation: main validation rules
- Domain layer: division of roles among Entity/Repository/Service

**Note**: Do not include code examples. For details, refer to the implementation files themselves.

### 5. Implementation notes

Record the technical points to watch that you learned during the session:

- Authentication and session constraints
- Error handling approach
- How external services are integrated

**Note**: Do not include code examples. For details, refer to the implementation files themselves.

### 6. Remarks

- Issues that came up and decisions made during the session
- Items to hand over to the next session

### 7. Known limitations

- Current limitations
- Out-of-scope items (linked with "Out of scope" in REQUIREMENTS.md)

## What to confirm at the start of a session

**In STDD, the agent confirms the following with the developer in every session before creating the PLAN document**:

### 1. Confirm the implementation scope

- Whether to implement part of the Spec or all of it
- If part, which part to implement in this session

### 2. Example of the confirmation

```
"I have read REQUIREMENTS.md. Which of the following should I implement in this session?

A) All use cases (P0 to P2)
B) Only the P0 Critical Paths
C) Only specific use cases (please specify)

Also, if there is an existing PLAN document, should I continue with it?"
```

### 3. Why this confirmation is needed

- Large features are often implemented over multiple sessions
- A clear scope makes the PLAN document more accurate
- It prevents misunderstandings with the developer

## Principles of task breakdown

**First task**: Create tests (Red) according to the test strategy (TEST_PLAN.md etc.)

Order of test creation:

1. **Unit tests are needed** → create the Unit tests
2. **Integration tests are needed** → create the Integration tests
3. **E2E tests are needed** → create the E2E tests

Order of implementation:

4. Create **the implementation for the Unit tests**
5. Create **the implementation for the Integration tests**
6. Create **the implementation for the E2E tests**

## Checklist

### When creating a PLAN document

```
□ Confirmed the implementation scope with the developer
□ Checked REQUIREMENTS.md and TECH_DESIGN.md
□ Stated the implementation scope
□ Wrote the file structure (distinguishing new/modified/unchanged)
□ Placed test creation tasks first (Unit → Integration → E2E)
□ Wrote concrete implementation tasks
```

### At the end of a session

```
□ Checked off the completed tasks
□ Wrote the implementation notes
□ If tasks remain, wrote the items to hand over to the next session in Remarks
□ Wrote the issues that came up and the decisions made in Remarks
□ Wrote the known limitations (if needed)
```

## When NOT to Use This Skill

Do not use this skill in the following cases:

- **Simple bug fixes**: when no task breakdown is needed
- **Documentation fixes only**: when no implementation is involved
- **Urgent fixes that need an immediate response**: when execution takes priority over planning

## Reference files

- [PLAN document template](./templates/plan.md)
- [STDD methodology guide](../../../packages/core/docs/stdd-methodology.md)
- [Requirements document skill](../documenting-requirements/SKILL.md)
- [Technical spec skill](../documenting-tech-specs/SKILL.md)
