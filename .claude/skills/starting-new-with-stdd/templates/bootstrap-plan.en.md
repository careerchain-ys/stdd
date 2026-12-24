<!--
Bootstrap PLAN — a living, project-level checklist that holds the progress of bootstrapping a new project with STDD.

Position:
  - Separate from the regular feature/session PLANs. Tracks the "bootstrap" progress of the whole project in one file.
  - The starting-new-with-stdd skill drives the bootstrap while reading and writing this file.
  - Its role ends when the bootstrap has run its course (moved to regular operation).
  - Mutually exclusive with the introduction PLAN for existing projects (stdd-introduction.md): a project is either new or existing.

Location:
  docs/common/plans/stdd-bootstrap.md

How to edit:
  Replace the placeholders with actual values. List the expected features in priority order (P0→P1→P2).
  Change completed items from [ ] to [x]. Add format decisions to the "decision log".
-->

# STDD bootstrap PLAN — [Service name]

> Progress tracker. For detailed steps, see the `starting-new-with-stdd` skill / `guide-for-new-project.md`.
> **Started**: [yyyy-mm-dd] / **Base branch**: [main / develop, etc.]

---

## Progress

### Foundation

- [ ] step 0: Check `.stdd.config.yml` (the common level is assumed)
- [ ] step 1: Interview about the product concept (copy it to "Product concept" below)
- [ ] step 2: Generate the application skeleton (stack-specific. Confirm that `apps[].path` / `commands.*` work → set up CI with `setting-up-ci`)
- [ ] step 3: Design the common level up front (`docs/common/REQUIREMENTS.md` + `ARCHITECTURE.md`. Hypotheses)
- [ ] step 4: Write the spec of the first feature in forward order ([Feature name])
- [ ] step 5: Decide the format → tailor the templates (to the "decision log" below)

### Feature loop (step 6)

Priority order (P0 → P1 → P2). Each feature = `documenting-plans` → `auto-implement` → `verifying-consistency`.

- [ ] [Feature A]  (P0)
- [ ] [Feature B]  (P0)
- [ ] [Feature C]  (P1)
- [ ] [Feature D]  (P2)

### Transition

- [ ] step 7: Features have started to flow → from here on, use `auto-implement` (regular operation)

---

## Product concept (step 1)

Copy the user's single response **as is** (do not summarize or expand it). Whatever its level of detail, use it as the starting point for step 2 onward.

> [Copy the single response obtained from the user in step 1 here]

---

## Format decision log (step 5 / refinements during operation)

Record the spec format policies decided specifically for this project.

- Required spec files: [REQUIREMENTS / API_DESIGN / SCREEN_DESIGN / ... (TECH_DESIGN / TEST_PLAN with `single`)]
- Project-specific sections added to common ARCHITECTURE: [authentication and authorization / RLS / ...]
- docs.layout path convention: [docs/<app>/<feature>/...]
- Priority criteria: [definition of P0/P1/P2 in this project]
- Division of responsibility among test layers: [E2E for P0 only, etc.]

---

## Items to confirm from the up-front design (common level)

Items that were set as hypotheses in the up-front design and that the user should confirm or reject. Leave a **To confirm marker** (`**⚠️To confirm** | hypothesis: ... / confirm: ...`) in the spec itself as well, and list the items here to track them. Once an item is settled, remove the marker from the spec and change the item to `- [x]`.

- [ ] [Hypothesis 1] — Confirm: [what you want to verify]
- [ ] [Hypothesis 2] — Confirm: [what you want to verify]

---

## Notes and handover

- (Points to watch and pending items when moving across sessions)
