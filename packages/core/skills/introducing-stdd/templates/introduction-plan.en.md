<!--
Introduction PLAN — a living, project-level checklist that holds the progress of introducing STDD.

Position:
  - Separate from the regular feature/session PLANs. Tracks the "introduction" progress of the whole project in one file.
  - The introducing-stdd skill drives the introduction while reading and writing this file.
  - Its role ends when the introduction has run its course (moved to forward operation).

Location:
  docs/common/plans/stdd-introduction.md

How to edit:
  Replace the placeholders with actual values. List the features identified in step 1.5 in priority order (P0→P1→P2).
  Change completed items from [ ] to [x]. Add format decisions to the "decision log".
-->

# STDD introduction PLAN — [Service name]

> Progress tracker. For detailed steps, see the `introducing-stdd` skill / `guide-for-existing-project.md`.
> **Started**: [yyyy-mm-dd] / **Base branch**: [main / develop, etc.]

---

## Progress

### Foundation

- [ ] step 0: Create `.stdd.config.yml` and place the templates/skills
- [ ] step 1: Generate the common level (`docs/common/REQUIREMENTS.md` + `ARCHITECTURE.md`)
  - [ ] Resolve the **To confirm markers** (with hypotheses) (a human confirms or rejects each → remove the marker)
- [ ] step 1.5: Settle the feature inventory + priority order (reflect it in "Feature loop" below)
- [ ] step 2: Reverse-engineer a representative feature ([Feature name])
- [ ] step 3-4: Decide the format → tailor the templates (to the "decision log" below)

### Feature loop (step 5)

Priority order (P0 → P1 → P2). Each feature = `reverse-engineering-feature-spec` → `verifying-consistency`.

- [ ] [Feature A]  (P0)
- [ ] [Feature B]  (P0)
- [ ] [Feature C]  (P1)
- [ ] [Feature D]  (P2)

### Transition

- [ ] step 6: The specs of all existing features are done → set up CI (`setting-up-ci`) → from here on, use `auto-implement` (forward operation)

---

## Format decision log (step 3-4 / 7)

Record the spec format policies decided specifically for this project.

- Required spec files: [REQUIREMENTS / API_DESIGN / SCREEN_DESIGN / ... (TECH_DESIGN / TEST_PLAN with `single`)]
- Project-specific sections added to common ARCHITECTURE: [authentication and authorization / RLS / ...]
- docs.layout path convention: [docs/<app>/<feature>/...]
- Priority criteria: [definition of P0/P1/P2 in this project]
- Division of responsibility among test layers: [E2E for P0 only, etc.]

---

## Notes and handover

- (Points to watch and pending items when moving across sessions)
