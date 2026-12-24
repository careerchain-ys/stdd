<!-- translation-of: guide-for-new-project.md sha256:a1b8be95f9697304b2b08303edc591188c4c00b9d8c3551a9d77ba561450c34f -->
> This is a translation. The Japanese original is [guide-for-new-project.md](./guide-for-new-project.md).

# STDD bootstrap guide (new projects)

This guide gives the steps and decision criteria for bootstrapping a project that is about to be built (no code yet) with STDD.
**To introduce STDD into a codebase that is already running**, see [`guide-for-existing-project.en.md`](./guide-for-existing-project.en.md).

> **How this guide relates to the tooling**
> - This guide = a reference that explains "**why** we do it this way" and "**what to decide** at each step" (read by humans)
> - The `starting-new-with-stdd` skill = the **mechanism that actually drives** the bootstrap in a session (moves on to what to do next)
> - The bootstrap PLAN (`docs/common/plans/stdd-bootstrap.md`) = holds the **progress state** (which features have been built so far, etc.)
>
> The three do not overlap. The skill refers to this guide, and the state is written in the bootstrap PLAN.

---

## 1. Basic approach

The steady state of STDD runs in one direction: **Spec → Test → Implementation**. A new project has no existing implementation, so you can simply run this flow as it is. The introduction phase that existing projects need, "deriving the Spec from the implementation", does not exist here, and the reverse skills (`reverse-engineering-*`) are not used.

| | New (this guide) | Existing ([guide-for-existing-project](./guide-for-existing-project.en.md)) |
| --- | --- | --- |
| SSoT | **Spec** from the start | Implementation during the introduction → Spec after one full pass |
| Common level | **Forward design** (written as hypotheses, verified through features) | **Reverse-engineered** from the implementation |
| Main skills used | `documenting-requirements`, `documenting-tech-specs` / `auto-implement` | `reverse-engineering-*` |

Key points:

- The common level is a **forward design**. There is no code, so write the "purpose, actors and initial architecture" as **hypotheses**, then verify and update them while building features. Where something is not settled, **do not omit the chapter**: leave a **"To confirm" marker** (a note that comes with a hypothesis and asks the user to confirm or reject it; the SSoT for the syntax is "To confirm" marker in `documenting-requirements`). Once it is settled, remove the marker and fill in the content.
- The bootstrap is effectively complete once the first feature has gone all the way through. From then on, work continues seamlessly into regular operation (adding to and changing existing features).

---

## 2. The whole bootstrap flow

| step | What to do | Skills used | Human decision |
| ---- | ---------- | ---------- | -------- |
| **0** | Check the scaffold / `.stdd.config.yml` (the common level is assumed) | — | △ Confirm the structure |
| **1** | **Interview about the product concept** (what to build / outline of the requirements, at least 1 response) | — | ★ What kind of app / outline of the requirements |
| **2** | Generate the application skeleton (stack-specific) | (delegate to the stack's procedure) | ★ Structure, and that the commands work |
| **3** | **Forward design** of the common level (fill in docs/common) | `documenting-requirements` → `documenting-tech-specs` | ★ Purpose, actors, initial architecture |
| **4** | Write the spec of the first feature in forward order (1 from the P0 core) | `documenting-requirements` → `generating-wireframes` → `documenting-tech-specs` | ★ Granularity and scope |
| **5** | Decide the spec format → tailor the templates | `tailoring-spec-format` | ★★ Format |
| **6** | Loop through features with forward STDD | `documenting-plans` → `auto-implement` → `verifying-consistency` | ★ Granularity (per feature) |
| **7** | Bootstrap complete → continue into regular operation | `auto-implement` (from here on) | Confirm completion |

★ = a decision point led by a human (the skill stops here and asks for confirmation).

---

## 3. What to decide at each step

### step 0: Setup

- If STDD was installed with `npx @careerchain/stdd init`, `.stdd.config.yml`, `.claude/` and `docs/` are in place. Only check them.
- The path convention of `docs.layout` depends on whether there is a single app or multiple apps. The common level is enabled by default (`docs.layout.common_requirements` / `common_architecture`).
- If you use GitHub, filing development feedback and process telemetry are available right after installation (`feedback` / `telemetry` in `.stdd.config.yml` work with their default values). Before the first issue is filed, `recording-dev-feedback` creates the labels (`dev-feedback.sh setup`). For how it works, see `feedback-loop.en.md`.

### step 1: Interview about the product concept ★

- **Always do this before confirming the technology stack or anything else.** Ask "What kind of system / app / service do you want to build? What is the outline of the requirements?" and get **at least 1 response**.
- **The level of detail does not matter.** Once you have 1 response, go on to the next step without digging deeper with follow-up questions (the premise is that gaps are filled in step 3 with hypotheses + "To confirm" markers, then verified and updated during feature development).
- Copy the answer **as is** into the "Product concept" section of the bootstrap PLAN. Both step 2 (input for choosing the stack) and step 3 (starting point for the forward design of the common level) refer to it.

### step 2: Generate the application skeleton (stack-specific)

- **STDD is stack-independent.** It is not tied to a particular framework; you can bootstrap with any stack the user chooses (Next.js / Rails / Django / Laravel / Vite+React, etc.). **This guide does not list commands.**
- The `starting-new-with-stdd` skill branches 3 ways depending on the stack the user specified, and drives the work interactively (it uses the concept from step 1 as input):
  - **Next.js / Supabase specified** → bootstrap with the bundled `nextjs-supabase-starter` (includes playwright) as the SSoT.
  - **Another stack specified** → drive generically with that framework's official scaffold CLI as the SSoT.
  - **Not specified** → make a concrete proposal of a stack that suits the concept. For a straightforward web app, put the bundled `nextjs-supabase` forward as the default candidate and top recommendation; if another stack suits it better, recommend that one with reasons.
- After generating the skeleton, check `apps[].path` / `commands.*` against reality (do `commands.test` / `typecheck` actually work?). Depending on the stack, `commands.typecheck` is not necessarily `tsc` (e.g. `mypy` / `rubocop` / may be omitted).
- Once the commands work, set up CI with `setting-up-ci` so that later PRs go through the checks (→ [`discipline-automation.en.md`](discipline-automation.en.md) §3.4).

### step 3: Forward design of the common level ★

- Write `docs/common/REQUIREMENTS.md` (purpose of the service, actors, app structure) and `ARCHITECTURE.md` (system overview: system structure, layer conventions) together with a human. Write the data model separately in `TABLE_DEFINITION.md`, and the API contract in `API_SPEC.md` (when there is an API). `ARCHITECTURE` / `TABLE_DEFINITION` / `API_SPEC` are the common part of the technical specs (tech_specs) (→ `stdd-methodology.en.md` §3). Start from the concept in step 1.
- **Because this is a forward design, "the implementation is the truth" does not apply.** Write the parts that cannot be fully settled as **hypotheses**, and attach a **"To confirm" marker** so that the user confirms or rejects them. Do not omit chapters of the template; fill them with hypotheses to keep coverage, then verify and update them during feature development (do not over-build).

### step 4: The first feature

- Choose 1 P0 core feature and write its spec in forward order (REQUIREMENTS → wireframe if needed → technical specs: API_DESIGN / SCREEN_DESIGN and their test designs with `layered`, TECH_DESIGN / TEST_PLAN with `single`).
- The spec written here becomes the material for deciding the format in step 5. **Take one all the way through before generalizing** (Rule of Three).
- **Always confirm the Spec granularity (which screens and functions go into 1 Spec).**

### step 5: Decide the format and tailor the templates ★★

- Looking at the actual results of steps 3 and 4, decide the spec format specific to this project and apply it. The `tailoring-spec-format` skill drives this.
- In a new project the common level is still thin, so provisional decisions are fine (rerun `tailoring-spec-format` during operation from step 7 onward to develop them).

### step 6: Feature loop

- Create a PLAN with `documenting-plans`, then go test (Red) → implementation (Green). `auto-implement` can drive this.
- When each feature is complete, run `verifying-consistency` (spec ⇔ test ⇔ implementation). For matters such as E2E for P0 only, follow `stdd-methodology.en.md` §4.

### step 7: Continue into regular operation

- The bootstrap is complete once features have started to flow. Later additions and changes are the same as regular forward STDD (`stdd-methodology.en.md` §5). The bootstrap PLAN has then served its purpose.

### Notes on introducing STDD to a team

The burden tends to grow when developers other than the person who built STDD use it. For guidelines on judging this, see `work-modes-and-limits.en.md` §3.

- **Take time at the start to explain how to use it.** Skills are an abstraction of the procedure, and the background of why the procedure is the way it is does not reach the people who use them.
  The assumption that "a person will judge this as appropriate" does not carry over, so explain in advance the team's development flow and how to decide at the points that need judgment.
- **Reduce the points that need judgment.** Decide the document structure and default values with `tailoring-spec-format`, and settle the points where people hesitate in tables or configuration.
- **Decide how emergency mode is handled.** When speed is needed, for example for incident response, the user can explicitly choose emergency mode
  (`choosing-work-mode`). If emergency-mode PRs keep increasing, treat it as a sign that the normal way of working is too heavy, and review it.
- **In a team where different people handle requirements and implementation, decide first how to divide the work.** STDD currently assumes that developers are involved from the requirements onward.

---

## 4. Quick comparison with introduction into an existing project

| Aspect | New (this guide) | Existing |
| --- | --- | --- |
| Reverse direction (reverse engineering) | **None** | Yes (only during the introduction) |
| Common level | Forward design (hypotheses) | Reverse engineering (the implementation is the truth) |
| Initial direction | Forward | Reverse → forward |
| Specific step | Generate the application skeleton | Feature inventory + priority order |
| Driving skill | `starting-new-with-stdd` | `introducing-stdd` |

---

## 5. Related documents

- Mechanism that drives the bootstrap in a session: `.claude/skills/starting-new-with-stdd/SKILL.md`
- Introduction into an existing project: [`guide-for-existing-project.en.md`](./guide-for-existing-project.en.md)
- Regular forward flow and test strategy: `stdd-methodology.en.md` (§4 test strategy / §5 development flow and flow diagrams)
- Feedback collection and the improvement loop: [`feedback-loop.en.md`](./feedback-loop.en.md)
- Work modes and limits of applicability: [`work-modes-and-limits.en.md`](./work-modes-and-limits.en.md)
- Skeleton procedure for each stack: the README of the template in use (e.g. `nextjs-supabase-starter`) / each plugin
