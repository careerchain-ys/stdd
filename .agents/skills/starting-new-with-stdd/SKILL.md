---
name: starting-new-with-stdd
description: |-
  Drives bootstrapping a new project (no code yet) with STDD step by step in agent sessions. Following the bootstrap guide, it goes from application skeleton → forward design of the common level → first feature → format decisions → feature loop → transition to regular operation, calling the skills for requirements, technical design, wireframes, format decisions, PLAN, implementation and consistency checks in order. Progress is kept in the bootstrap PLAN, so work can resume across sessions. To introduce STDD into code that is already running, use introducing-stdd.
when_to_use: |-
  When starting or resuming the bootstrap of a new project (no code yet) and the new-project flow is settled: "bootstrap a new project with stdd", "continue the bootstrap", "greenfield stdd", 「新規プロジェクトをstddで立ち上げる」「立ち上げの続き」. When new/existing is not yet settled, the first entry point is setup-stdd (router), which decides and delegates to this skill.
allowed-tools: Read, Write, Edit, Glob, Grep, Bash
---

# STDD bootstrap driver (new projects)

A **thin driver** that advances the STDD bootstrap of a new project one step at a time in a session.
It has no implementation logic of its own: at each step it **calls existing skills in order**, stops at human decision points, and records progress in the **bootstrap PLAN**.

> For the "why" and "what to decide at each step", see [`guide-for-new-project.md`](../../../packages/core/docs/guide-for-new-project.md).
> This skill is its operational executor. To introduce STDD into an existing (running) project, see [`introducing-stdd`](../introducing-stdd/SKILL.md).

## Design policy (important)

- **No agent orchestration**. This is a lightweight driver in which the agent works through the procedure in the main session.
- Bootstrapping consists mainly of decisions, so **always keep a human in the loop** (confirm architecture decisions, format decisions and granularity with the user).
- State lives only in the bootstrap PLAN (`docs/common/plans/stdd-bootstrap.md`). This skill is stateless.
- New projects go **forward from the start** (Spec → Test → Implementation). Do not use `reverse-engineering-*` (reverse).

---

## On launch

### 1. Check whether the bootstrap PLAN exists

```
docs/common/plans/stdd-bootstrap.md
```

- **Does not exist → first run**: run the "First-run flow" below and create the bootstrap PLAN.
- **Exists → resume**: read the bootstrap PLAN, present the first unchecked item (`- [ ]`) as "what to do next", and run that step.

### 2. Check the configuration

Read `.stdd.config.yml` and note `apps[]` / `commands` / `docs.layout` (including `common_requirements` / `common_architecture`).
If STDD was installed with `npx @careerchain/stdd init`, these are in place. If not, point the user to step 0.

---

## Step table

Each step has a "skill to call" and "what to stop and confirm with a human".

| step | What to do | Skill to call | ★Stop and confirm |
| ---- | -------- | ---------- | ------------- |
| 0 | Check the scaffold / `.stdd.config.yml` (the common level is assumed) | — | Structure (single/multiple apps, path convention) |
| 1 | **Interview about the product concept** (see "step 1" below) | — | ★ What kind of app / outline of the requirements (at least 1 response) |
| 2 | **Build the application skeleton interactively** (stack-specific) | (delegate to the stack's procedure; see "step 2" below) | ★ Structure, and that the commands work |
| 3 | **Forward design of the common level** (fill in docs/common) | `documenting-requirements` (REQUIREMENTS) → `documenting-tech-specs` (ARCHITECTURE, etc.) | ★ Purpose, actors, initial architecture |
| 4 | Write the spec of the first feature in forward order (1 from the P0 core) | `documenting-requirements` → `generating-wireframes` → `documenting-tech-specs` | ★ Spec granularity and scope |
| 5 | Decide the format → tailor the templates | `tailoring-spec-format` | ★★ Format decisions |
| 6 | Loop through features with forward STDD | `documenting-plans` → `auto-implement` | ★ Granularity of each feature |
| 7 | Move to regular operation | `auto-implement` (from here on) | Confirm the bootstrap is complete |

After implementing each feature, check that spec ⇔ test ⇔ implementation are consistent with `verifying-consistency`.

---

## First-run flow (when there is no bootstrap PLAN)

1. **Check the scaffold**: check that what `npx @careerchain/stdd init` installs (`.stdd.config.yml`, `.claude/`, `docs/`) is in place. If not installed, point the user to `npx @careerchain/stdd init`.
2. **step 1 (★human decision, top priority)**: **interview the user about the product concept** following "step 1" below and get at least 1 response. Do this before confirming the technology stack or anything else.
3. **step 2 (application skeleton)**: generate the stack-specific skeleton interactively following "step 2" below. Use the concept from step 1 as input for choosing the stack.
4. **step 3 (★human decision)**: do the **forward design** of `docs/common/REQUIREMENTS.md` with `documenting-requirements` and of `docs/common/ARCHITECTURE.md` with `documenting-tech-specs` (fill them in as hypotheses, starting from the concept in step 1).
5. **step 4 (★human decision)**: choose 1 P0 core feature and write its feature spec in forward order.
6. **Create the bootstrap PLAN**: create `docs/common/plans/stdd-bootstrap.md` from `templates/bootstrap-plan.md`, copy the concept from step 1 into the "Product concept" section, and list the expected features in priority order.
7. Present "Next is step 5 (format decisions)" and stop.

---

## Resume flow (when the bootstrap PLAN exists)

1. Read the bootstrap PLAN and note what is done (`- [x]`) and not started (`- [ ]`).
2. Present only the first item not started as "what to do next".
3. After the user agrees, call the skill for that step and run it.
4. When done, change the item in the bootstrap PLAN to `- [x]`, and append any format decisions to the "decision log".
5. Present the next item not started and stop (**1 step at a time**; do not turn it into a fully automatic batch).

---

## step 1: product concept interview (details)

**Do this first** (until the concept is settled, there is no basis for deciding the technology stack or skeleton). Get 1 response from the user **before** confirming anything else, including the technology stack, skeleton and common documents.
What you learn here feeds both step 2 (input for choosing the stack) and step 3 (starting point for the forward design of the common level).

### 1-1. What to ask

Start from "**What kind of system / app / service do you want to build? Please give me an outline of the requirements**" and let the user answer free-form in their own words.
Do not force bullet points or a form. You may offer the following as examples, but do not constrain the answer:

- Problem to solve / expected users / core features / expected scale, etc.

### 1-2. Condition for moving on (important)

- Once you have **at least 1 response**, go to the next step **regardless of its level of detail**. Do not dig deeper with follow-up questions.
- From step 3 (forward design of the common level) onward, fill gaps with **hypotheses**. Attach a **"To confirm" marker** to each hypothesis so the user can confirm or reject it, and verify and update it during feature development (→ ["To confirm" marker](../documenting-requirements/SKILL.md)).

### 1-3. Record

- Copy the user's 1 response **as is** into the "Product concept" section of the bootstrap PLAN (`docs/common/plans/stdd-bootstrap.md`) (do not summarize it or expand it on your own).
- It is the starting point for writing the common `REQUIREMENTS.md` in step 3.

---

## step 2: building the application skeleton interactively (details)

A new project has no application yet, so set up the stack-specific skeleton (framework, DB, E2E).
**This skill is stack-independent**, so it holds no actual commands; it refers to the procedure of the stack in use as the SSoT and helps run it.

### 2-1. Identify the stack (3 branches depending on what the user specified)

First read `plugins` / `apps[].framework` in `.stdd.config.yml`. If the stack is already settled, follow it.
If not, branch 3 ways depending on **whether the user specified a technology stack, and which one**. Use the concept from step 1 as input.

```
① The user explicitly specified Next.js / Supabase
   → Follow the bundled nextjs-supabase starter / plugin
     ("アプリ骨組み" (application skeleton) in the README of the source template is the SSoT; playwright is bundled too)

② The user explicitly specified a technology other than Next.js/Supabase (Rails / Django / Laravel / Vite+React, etc.)
   → Drive that framework's official scaffold procedure generically (2-2 route B)
     The official documentation / official CLI (e.g. rails new / django-admin startproject /
     npm create vite@latest) is the SSoT; this skill does not write out the commands

③ The user did not specify a technology
   → Read the product concept from step 1 and make a concrete proposal of a suitable stack:
     - If the concept is a straightforward web app, put this forward as the default candidate and your
       top recommendation: "With nextjs-supabase, a starter / plugin is bundled, so you can
       get going right away"
     - If another stack clearly suits the concept better (mobile-centered / data analysis /
       existing assets in another language, etc.), recommend that stack with reasons
   → If the user picks nextjs-supabase, go to ①; if another stack, go to ②
```

> nextjs-supabase is positioned as the **bundled default starter**, not the only supported stack.
> In ③, do not push it; decide with the user on the choice that best fits the concept.

### 2-2. Generate the skeleton interactively

**Present the chosen stack's steps one at a time and run them with the user's confirmation**. This skill holds no concrete commands; follow the referenced source.

- **Route A (nextjs-supabase)**: "アプリ骨組み" (application skeleton) in the starter template README and each plugin guide are the SSoT (e.g. `create-next-app` / `supabase init` / installing Playwright).
- **Route B (any other stack)**: the framework's official scaffold CLI is the SSoT; confirm and run the initialization commands one at a time (e.g. `rails new` / `django-admin startproject` / `npm create vite@latest`). After generation, find out the test / type check / build and other commands, and align `commands.*` in `.stdd.config.yml` with them in 2-3.

### 2-3. Align the configuration with reality (★confirm)

```
□ apps[].path / apps[].port match reality
□ commands.test / typecheck / build / db_* actually work
```

Once they work, set up CI with [`setting-up-ci`](../setting-up-ci/SKILL.md), so that every feature PR from step 4 onward goes through the checks.

> If a skeleton is already in place, skip step 2 and go to step 3.

---

## Rules

- **1 step at a time**. Do not process multiple features in a row without confirmation.
- **Stop at ★ points** and ask the user (architecture decisions, granularity, format).
- The common level is a **forward design = hypothesis**. Do not over-build it; verify and update it during feature development. Where something is not settled, **do not omit the chapter**; keep coverage by placing a **"To confirm" marker** (`**⚠️To confirm** | hypothesis: … / confirm: …`) together with a hypothesis. The SSoT for the syntax is [documenting-requirements SKILL, "To confirm" marker](../documenting-requirements/SKILL.md).
- Keep progress and history nowhere but the bootstrap PLAN (SSoT principle: do not write "this time", "before the change", etc. in the specs themselves).
- Do not use the reverse skills (`reverse-engineering-*`) (a new project has no code).

---

## When NOT to Use This Skill

- Introducing STDD into **code that is already running**: use `introducing-stdd`
- Only **writing the spec of / implementing a single feature**: use `documenting-requirements`, `documenting-tech-specs` / `auto-implement` directly
- Redoing **only the format decisions**: use `tailoring-spec-format` directly

---

## Reference files

- **Bootstrap guide (why / decision criteria)**: [guide-for-new-project.md](../../../packages/core/docs/guide-for-new-project.md)
- **Bootstrap PLAN template**: [templates/bootstrap-plan.md](templates/bootstrap-plan.md)
- **Writing common / feature requirements**: [documenting-requirements skill](../documenting-requirements/SKILL.md)
- **Writing common / feature technical design**: [documenting-tech-specs skill](../documenting-tech-specs/SKILL.md)
- **Wireframes**: [generating-wireframes skill](../generating-wireframes/SKILL.md)
- **Format decisions and tailoring**: [tailoring-spec-format skill](../tailoring-spec-format/SKILL.md)
- **Writing PLANs**: [documenting-plans skill](../documenting-plans/SKILL.md)
- **Forward implementation**: [auto-implement skill](../auto-implement/SKILL.md)
- **Consistency check**: [verifying-consistency skill](../verifying-consistency/SKILL.md)
- **Introduction to an existing project**: [introducing-stdd skill](../introducing-stdd/SKILL.md)
