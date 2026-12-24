---
name: setup-stdd
description: |-
  The entry point (router) for introducing STDD. Runs first when the user asks to introduce, start or set up STDD. A thin dispatcher that determines whether the target project is new (no code yet) or existing (has running code) and delegates to the matching driver skill (new = starting-new-with-stdd / existing = introducing-stdd). If an introduction PLAN or bootstrap PLAN is already in progress, it takes precedence and work resumes from there. Confirms the verdict briefly with the user before delegating.
when_to_use: |-
  The first time the user asks to introduce STDD and it is not yet settled which flow applies: "introduce STDD", "set up STDD", "start using STDD", "add stdd", "setup stdd", "start stdd", 「STDDを導入して」「STDDを始めて」「STDDをセットアップ」「STDDを使い始める」「stddを入れて」. If new/existing is clear and you are continuing the work, use starting-new-with-stdd / introducing-stdd directly.
allowed-tools: Read, Glob, Grep, Bash, Skill
---

# STDD introduction router

The **first point of contact** when the user says "introduce STDD". Inspect the target project,
determine whether it is **new (no code)** or **existing (has running code)**, and delegate to the matching driver skill.
This skill is a thin role that only determines and delegates; it does not write specs or implement anything itself.

---

## Procedure

### 1. Check for a PLAN in progress first

If an introduction or bootstrap has already started, resume it. Check whether either of these exists:

```
□ docs/common/plans/stdd-introduction.md exists → continue the existing-project flow → introducing-stdd
□ docs/common/plans/stdd-bootstrap.md exists    → continue the new-project flow → starting-new-with-stdd
```

If either exists, tell the user "I'll resume the introduction from where it left off", delegate to that skill, and skip the rest of the determination.

### 2. Determine new / existing

If there is no PLAN, decide by whether application source code actually exists in the repository.

```
□ Does application source exist (implementation files in src / app / pages / packages, etc.)?
□ Does package.json list real product dependencies (not just a scaffold)?
□ Does the git history contain commits that implement features?
```

Criteria:
- **Effectively no code** (an empty directory, or only scaffolding such as README / `.stdd.config.yml` / `.claude/` / `docs/`) → **new**
- **Application source exists** (there are features that already work) → **existing**

Example of gathering evidence:

```bash
# Quick look for real source, excluding .git / node_modules / .claude / docs / config files
git ls-files 2>/dev/null | grep -vE '^(\.claude/|docs/|\.stdd\.config\.yml|README|LICENSE|\.gitignore)' | head -50
```

### 3. Confirm with the user, then delegate

State the verdict briefly and confirm it is right before delegating (this prevents misjudgment).

- Example (existing): "I found application source code. I'll proceed with this as an **introduction to an existing project**. Is that OK?"
- Example (new): "There doesn't seem to be any code yet. I'll proceed with this as **bootstrapping a new project**. Is that OK?"

Once confirmed, launch the matching driver skill:

| Verdict | Skill to delegate to |
| --- | --- |
| New (no code) | `starting-new-with-stdd` |
| Existing (has code) | `introducing-stdd` |

After delegation, that skill drives the rest of the flow (spec generation, format decisions, feature loop, etc.).

---

## Prerequisites

- This skill is meant for projects where `stdd init` (placing `.claude/` and `.stdd.config.yml`) has been done.
  If `.stdd.config.yml` is missing, first point the user to `npx @careerchain/stdd init`.
- If the verdict remains ambiguous, do not settle it by assumption; ask the user which way to proceed.

---

## When NOT to Use This Skill

- **New/existing is clear and you want to continue**: call `starting-new-with-stdd` / `introducing-stdd` directly.
- **You only want to reverse-engineer a single feature**: use `reverse-engineering-feature-spec` directly.
- **New implementation of an individual feature**: use `auto-implement` (forward STDD).
