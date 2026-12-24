<!-- translation-of: guide-for-existing-project.md sha256:563dfb766a7b8a686873bb5fab44f52b59a8775275b7389abea99d886da96a13 -->
> This is a translation. The Japanese original is [guide-for-existing-project.md](./guide-for-existing-project.md).

# STDD introduction guide (existing projects)

This guide gives the steps and decision criteria for introducing STDD into a codebase that is already running.
**To bootstrap a new project (no code yet)**, see [`guide-for-new-project.en.md`](./guide-for-new-project.en.md).

> **How this guide relates to the tooling**
> - This guide = a reference that explains "**why** we do it this way" and "**what to decide** at each step" (read by humans)
> - The `introducing-stdd` skill = the **mechanism that actually drives** the introduction in a session (moves on to what to do next)
> - The introduction PLAN (`docs/common/plans/stdd-introduction.md`) = holds the **progress state** (which features have been reverse-engineered, etc.)
>
> The three do not overlap. The skill refers to this guide, and the state is written in the introduction PLAN.

---

## 1. Basic approach: the introduction is a "reverse bootstrap"

The steady state of STDD runs in one direction (forward): **Spec → Test → Implementation**.
In an existing project, however, the implementation is there first. So **only during the introduction**, the arrows run backwards:
**Implementation → Spec → Test** turns "the implementation that is running" into the SSoT (documents it and covers it with tests).

| Phase | Direction | SSoT (source of truth) | Skills used |
| --- | --- | --- | --- |
| **Introduction (bootstrap)** | Implementation → Spec → Test | **Implementation** | `reverse-engineering-common-spec` / `reverse-engineering-feature-spec` |
| **Operation (steady state)** | Spec → Test → Implementation | **Spec** | `auto-implement` |

Key points:

- The reverse direction is used **only once, during the introduction**. After one full pass, switch to the forward direction.
- In the reverse phase, "the implementation is the truth". Do not write Specs from ideals or guesses; always check the implementation, configuration and type definitions.
- Where you are not certain, leave a **"To confirm" marker** (`**⚠️To confirm** | hypothesis: … / confirm: …`). In reverse engineering too, write it **together with a hypothesis**, "this is how the implementation reads", and remove it once human review has settled whether it is right. The SSoT for the syntax is "To confirm" marker in `documenting-requirements`.

---

## 2. The whole introduction flow

| step | What to do | Skills used | Human decision |
| ---- | ---------- | ---------- | -------- |
| **0** | Setup (create `.stdd.config.yml`, place templates and skills) | — | △ Confirm the structure |
| **1** | Whole codebase → generate the common level | `reverse-engineering-common-spec` | △ Resolve the "To confirm" markers |
| **1.5** | Create a feature inventory + decide the priority order → create the introduction PLAN | — | ★ Priority order |
| **2** | Reverse-engineer 1 representative feature (spec + test) | `reverse-engineering-feature-spec` | ★ Granularity and scope |
| **3-4** | Decide the spec format → apply it to the templates (tailoring) | `tailoring-spec-format` | ★★ Format |
| **5** | Loop through the remaining features in the priority order of the introduction PLAN | `reverse-engineering-feature-spec` | ★ Granularity (per feature) |
| **6** | From here on, implement new features with forward STDD | `auto-implement` | Regular operation |
| **7** | Refine the format and templates during operation | `tailoring-spec-format` | ★ As needed |

★ = a decision point led by a human (the skill stops here and asks for confirmation).

---

## 3. What to decide at each step

### step 0: Setup

- Create `.stdd.config.yml` to match the project structure (`apps[]`, `commands`, `docs.layout`).
- The path convention of `docs.layout` depends on whether there is a single app or multiple apps.
- To use the common level, set `docs.layout.common_requirements` / `common_architecture`.
- For the concrete interactive steps (inspect → draft → confirm → write → validate against the schema), see "step 0: interactive setup" in the `introducing-stdd` skill.
- If you use GitHub, filing development feedback and process telemetry are available right after installation (`feedback` / `telemetry` in `.stdd.config.yml` work with their default values). Before the first issue is filed, `recording-dev-feedback` creates the labels (`dev-feedback.sh setup`). For how it works, see `feedback-loop.en.md`.

### step 1: Reverse-engineer the common spec

- Run `reverse-engineering-common-spec` to generate `docs/common/REQUIREMENTS.md` + `ARCHITECTURE.md` (system overview) + `TABLE_DEFINITION.md` (table definitions) + `API_SPEC.md` (when there is an API).
- Resolve the **"To confirm" markers** in the output later, as "items to confirm with a human (with hypotheses)".

### step 1.5: Feature inventory and priority order ★

- Identify the "list of features" from the routing, pages and main domains.
- Decide **the order in which to reverse-engineer them** (P0 features at the core of the business first). Do not do all features at once.
- Write the result into the **introduction PLAN** (as a checklist).

### step 2: Reverse-engineer a representative feature

- First take just 1 feature all the way through with `reverse-engineering-feature-spec`.
- The shape of the spec obtained here becomes the material for deciding the format in step 3-4.
- **Always confirm the Spec granularity (which screens and functions go into 1 Spec) with the developer.**

### step 3-4: Decide the format and tailor the templates ★★ (the core of this guide)

Looking at the actual results of steps 1 and 2, decide the spec format specific to this project and apply it to the templates.
The `tailoring-spec-format` skill drives the work from decision to application (humans decide; the skill presents options, records the decisions and applies them).
**Tailoring checklist**:

```
□ Decide which spec files are required / optional (feature, required: REQUIREMENTS [requirements spec] and the technical specs chosen with `docs.lineup` [`layered` (the default for new installs): API_DESIGN, SCREEN_DESIGN, their test designs and TEST_DESIGN; `single`: TECH_DESIGN, TEST_PLAN]; optional: wireframes. common: REQUIREMENTS and ARCHITECTURE / TABLE_DEFINITION / API_SPEC / DESIGN [technical specs; DESIGN is optional]. "Technical specs (tech_specs)" is the collective name for the technical design documents. Screen item definitions are a section of SCREEN_DESIGN (TECH_DESIGN with `single`))
□ Decide whether to add project-specific sections to the common ARCHITECTURE (system overview) (authentication and authorization / RLS / notifications / permission boundaries, etc.). The data model goes separately in TABLE_DEFINITION and the API contract in API_SPEC
□ Settle the path convention of docs.layout (single/multiple apps, how to divide feature_path)
□ Put the Priority (P0/P1/P2) criteria into words to match the business priorities of this project
□ Adjust the division of responsibilities among test layers (E2E for P0 only, etc.) to match the existing test assets
□ Align naming and terms with the project's own vocabulary (replace template placeholders with actual values)
□ Record the decisions in the "Format decision log" of the introduction PLAN
```

- The basic approach is to leave the original templates (`.claude/skills/*/templates/`) intact, and copy them under your project's `docs/` to tailor them.

### step 5: Feature loop

- Process the remaining features one after another with `reverse-engineering-feature-spec`, in the priority order of the introduction PLAN.
- Confirm the granularity and scope for each feature (do not turn it into a fully automatic batch).
- When each feature is complete, update the checks in the introduction PLAN. Check spec ⇔ test ⇔ implementation with `/verifying-consistency`.

### step 6: Move to forward operation

- Before moving, set up CI with `setting-up-ci` so that later PRs go through the checks (→ [`discipline-automation.en.md`](discipline-automation.en.md) §3.4).
- Once the specs of the existing features are all in place, carry out later new features and changes with `auto-implement` (Spec → Test → Implementation).
- The introduction (reverse) phase ends here.

### step 7: Refinement ★

- Adjust excesses and gaps in the format during operation. Apply changes to both the templates and the specs in operation.
- Rerun the same `tailoring-spec-format` skill as in step 3-4 (this includes identifying the impact on the specs in operation).
- Follow the SSoT principle (do not write history, background or "this change" in the specs).

### Notes on introducing STDD to a team

The burden tends to grow when developers other than the person who built STDD use it. For guidelines on judging this, see `work-modes-and-limits.en.md` §3.

- **Take time at the start to explain how to use it.** Skills are an abstraction of the procedure, and the background of why the procedure is the way it is does not reach the people who use them.
  The assumption that "a person will judge this as appropriate" does not carry over, so explain in advance the team's development flow and how to decide at the points that need judgment.
- **Reduce the points that need judgment.** Decide the document structure and default values with `tailoring-spec-format`, and settle the points where people hesitate in tables or configuration.
- **Decide how emergency mode is handled.** When speed is needed, for example for incident response, the user can explicitly choose emergency mode
  (`choosing-work-mode`). If emergency-mode PRs keep increasing, treat it as a sign that the normal way of working is too heavy, and review it.
- **In a team where different people handle requirements and implementation, decide first how to divide the work.** STDD currently assumes that developers are involved from the requirements onward.

---

## 4. Related documents

- Mechanism that drives the introduction in a session: `.claude/skills/introducing-stdd/SKILL.md`
- The 2-level structure and the methodology: `stdd-methodology.en.md` §3.1
- Development flow diagrams: `stdd-methodology.en.md` §5
- Feedback collection and the improvement loop: `feedback-loop.en.md`
- Work modes and limits of applicability: `work-modes-and-limits.en.md`
- Reverse engineering the common level: `.claude/skills/reverse-engineering-common-spec/SKILL.md`
- Reverse engineering a single feature: `.claude/skills/reverse-engineering-feature-spec/SKILL.md`
