# Checks before writing REQUIREMENTS.md

Checks to make before you start creating or updating REQUIREMENTS.md. For the outline, EARS and the SSoT principle, follow [SKILL.md](../SKILL.md).

## 1. What to read

- The Specs under `docs/` for the target feature and similar features, and the common-level REQUIREMENTS.md
- Related existing code, to understand the behavior visible to the user
- `AGENTS.md` / `CLAUDE.md` / `.claude/docs/coding-conventions.md` (if they exist)

## 2. Append or create

Check whether REQUIREMENTS.md already exists at its location (`docs.layout.requirements` in `.stdd.config.yml`); if it does, read it before deciding.

| Decision | Condition | How to write |
| --- | --- | --- |
| Append | An extension or change of the same feature or page as the existing one | Place it alongside the existing use cases and match the structure and heading format |
| Create | A completely new feature or page | Create it from the [template](../templates/requirements.md) |
| Unsure | It could be either | Ask the user |

## 3. What not to write

- Technical details (table names, implementation files, screen items) and test strategy. Write them in the technical design (documenting-tech-specs).
- File structure and implementation order. Write them in the PLAN (documenting-plans).
- The number of the input issue or the background of the work. Even when an issue is the input, write only the current specification in the Spec (SSoT principle).

## 4. After writing

- Go through the Self-check and the checklist in SKILL.md.
- When used from auto-implement, move on to the review by `requirements-reviewer` ([phases.md](../../auto-implement/references/phases.md) Phase 1a).
