---
name: revising-specs
description: |-
  Changes a feature that already has requirements, design documents and an implementation. Starts from one of 2 entry points, a requirement change or a design defect found during implementation; decides which document the change belongs to and the kind of change; determines the documents to revise from the dependencies between documents (docs.lineup and docs.layout); and revises them in dependency order. Searches for the impact by ID and by the words used before the change, and after revising confirms with the same search that no old text remains. Chooses the review strength from 3 levels by the weight of the change.
when_to_use: |-
  When revising a feature that has already been built: "the requirements changed, so update it", "add an acceptance criterion and take it through implementation", "found a contradiction in the design during implementation", 「要件が変わったので直して」「受入基準を足して実装まで」「実装中に設計の矛盾が見つかった」. For new features use auto-implement; for creating new documents use documenting-requirements / documenting-tech-specs.
allowed-tools: Read, Grep, Glob, Bash, Edit, Write, Agent, Skill, AskUserQuestion
---

# Revising a feature that has already been built

Change a feature that already has requirements, design documents and an implementation. Use this in the main session. The source of truth for the discipline is
`packages/core/docs/spec-revision.md` (it is not distributed to target projects, so the essentials are written in this skill).

- Creating new documents means "create only the documents specified". Revising puts **"do not miss any document that should be revised"** first.
  Lower documents are written faithfully to the upper ones, so if a single sentence above stays outdated, the implementation follows the old text while every check still passes.
- **Do not have a person list the documents to revise.** Produce candidates from the dependencies, and decide one by one whether to revise each.
- The order is the same as for new work (Spec → tests → implementation).

The bundled script is `<skill_dir>/scripts/spec-propagation.sh` (`<skill_dir>` is this skill's directory).

## 1. Check the input and the current state

1. **Check the target feature** (`feature_path`) and **what changes**. For a defect found during implementation, a description of the defect is enough.
   If you are given an annotated image, do not change the parts without annotations.
2. **Read all documents of the target feature.** List the documents in the settings with `spec-propagation.sh order`, and read the target feature's requirements, design documents, test designs,
   the related common documents and the implementation. Do not start revising without reading the current state.
3. **For a breaking change, get the user's approval before starting.** For changes to table columns, types or constraints, changes that break API compatibility, and changes to the meaning of a response code,
   ask with the scope of impact attached. There is already a running implementation and data.

## 2. Decide which document the change belongs to

| Entry point | What to decide |
| --- | --- |
| The requirements changed | The starting point is the requirements. Decide the kind of change in §3 |
| A defect was found during implementation | Which document the defect belongs to (not where it was found, but the document that should hold that fact) |

Sort a defect found during implementation as follows.

- The requirements are written wrongly → join the "requirements changed" entry point.
- The requirements are correct, and a design document or test design does not express them correctly → start from that document. Do not change the requirements.
- All documents are correct and only the implementation differs → do not change the documents. Add a test that catches the defect, confirm Red, and fix the implementation (go to §6).

If you cannot decide, ask the user. Do not rewrite documents to match the implementation.

## 3. Decide the kind of change and the documents to revise

1. **Decide the kind of change.** The documents that often change for each kind, and a guide to the review strength, are in
   [`references/change-kinds.md`](references/change-kinds.md) (for both `single` and `layered` in `docs.lineup`).
2. **Produce candidates from the dependencies.**

   ```bash
   bash <skill_dir>/scripts/spec-propagation.sh targets <key of the starting document> --feature <feature_path>
   ```

   The documents reachable from the starting document along the dependencies are printed in the order to revise them (keys are those of `docs.layout`, e.g. `requirements`, `api_design`).
3. **Search by ID and by the words used before the change.** Pass both the IDs that change (`UC`, `BR`, acceptance criteria, response codes, row IDs) and words from the description before the change.
   When a change reverses the meaning, the ID remains and the description becomes outdated, so do not skip the search by words.

   ```bash
   bash <skill_dir>/scripts/spec-propagation.sh search <ID> "<words before the change>" ...
   ```

   Search the documents of other features too (do not add `--feature`). To also search tests and implementation, add them with `--also <path>`.
4. **Sort the candidates one by one into "revise / does not change".** Dependencies express only ID references, so decide by combining the candidates from 2 with the search results from 3 and
   the guide for the kind of change. For documents you decide do not change, keep the rationale (write it in the report in §7).
   - If a document that should cite the ID has 0 hits, that fact has not made it into the document. Do not fill it in silently; write it in the report.

## 4. Choose the review strength

| Level | Form | Changes it applies to |
| --- | --- | --- |
| Automated checks only | Do not launch reviewers | Limited to **follow-up that does not change meaning** (wording and formatting, replacing ID references, rewriting a summary to match a change above) |
| Once, together (default) | After revising all documents, launch the reviewer of each document you touched once, in parallel | Changes to design documents or test designs that change meaning |
| Per document | Right after writing a document, launch its reviewer, fix the findings, then move down | Changes that change the meaning of the requirements, and breaking changes |

- The criterion is whether the meaning changes, not the number of lines. If the meaning changes even in 1 line, do not pass it with automated checks only.
- Decide the level by looking at the diff, and write the decision and rationale in the report in §7. If you cannot write it, do not choose a lighter level.
- Reviewer assignment, how to launch them, and the disposition of findings (deriving `fix`, `file` or `may-defer` from the 4 items) are the same as in `references/phases.md` of `auto-implement` ("How to use reviewers" and Phases 1a and 1b).

## 5. Revise in dependency order

1. **Put the changed decision into a single sentence and reflect it with the same sentence in every document you revise.** Do not paraphrase per document.
   When splitting the work among several workers (parallel sessions or subagents), give the same sentence to all of them at the same time.
2. **Revise in the order from §3.** Follow `documenting-requirements` for requirements and `documenting-tech-specs` for technical specs.
   - When you delete a row or ID, do not renumber (leave the number unused).
   - Write counts, lists and thresholds only in the document that is their source of truth; other documents refer to it by ID or link. Do not assert the creation status or counts of other documents.
3. **Confirm that no old text remains.** Search with the same words as in step 3 of §3 and confirm there are 0 hits.

   ```bash
   bash <skill_dir>/scripts/spec-propagation.sh search --expect-none <ID> "<words before the change>" ...
   ```

4. **Pass the checks.** `trace-audit.sh` (ID gaps) and `scripts/state-claims.sh <revised documents>` of `documenting-requirements` (copied facts).

## 6. Tests and implementation

After revising the documents, use `auto-implement` with `impl-only` to proceed through tests (Red) → implementation (Green) → pre-PR review (`reviewing-changes`) → PR.
If new defects are found during implementation, do not stop and send them back one by one; collect what you find and then return to §2.

## 7. Report

Write the following in the completion report (including the PR body).

- The starting document and the kind of change
- The documents revised and the review strength of each (with the rationale for those given a lighter level)
- The candidates not revised, and the rationale for judging that they do not change
- The IDs and words used in the search, and the result of the check for leftovers (0 hits). Documents that should cite the ID but had 0 hits
- Whether there was a breaking change, and the user's approval
