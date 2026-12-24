<!-- translation-of: spec-revision.md sha256:009fa2f9aaa5ab9730488ebc02bc581b96df0ac1dbd3e3fb21279c7a460610c2 -->
> This is a translation. The Japanese original is [spec-revision.md](./spec-revision.md).

# Following specification changes

A chapter of the STDD methodology ([`stdd-methodology.en.md`](stdd-methodology.en.md)). It defines how to proceed when changing a feature that already has requirements, design documents, tests and an implementation,
how to carry a change across documents without gaps, and the discipline of not copying values between documents. The procedure is in the `revising-specs` skill.

## 1. Purpose

When you build a new feature, you write all the documents in order, starting from the requirements. When you change a feature that has already been built, you only need to revise the documents that change.
In exchange, **a document that should have been revised but was not** becomes a defect. Lower documents are written faithfully to the upper ones, so
if a single sentence in an upper document stays outdated, the lower documents and the tests keep following that old text, and every check passes.

So a revision puts a different priority first than new work does.

| | New work | Revision |
| --- | --- | --- |
| Priority | Create only the documents specified | Do not miss any document that should be revised |
| How the target documents are decided | A person specifies them | From the dependencies between documents (a person is not asked to list them) |
| Review | Right after writing each document | Chosen from 3 levels by the weight of the change (§4) |

The order (Spec → tests → implementation) is the same as for new work.

## 2. Two entry points

| Entry point | Starting point | What to decide first |
| --- | --- | --- |
| The requirements changed | A change to the requirements (`REQUIREMENTS.md`) | The kind of change (§3) |
| A design defect was found during implementation | A contradiction or gap found somewhere in the design documents, test designs or implementation | Which document the defect belongs to |

A defect found during implementation belongs not to the place where it was found but to **the document that should hold that fact**.

- The requirements themselves are written wrongly → join the entry point where the requirements changed.
- The requirements are correct, and a design document or test design does not express them correctly → revise from that document down. Do not change the requirements.
- All documents are correct and only the implementation differs → do not change the documents. Add a test that catches the defect, confirm Red, and then fix the implementation.

If you cannot decide which document it belongs to, ask the user. Rewriting documents to match the implementation defeats the purpose of making the Spec the source of truth.

## 3. Decide the documents to revise from the dependencies

Between documents there are dependencies of the form "if a decision in the upper document changes, the lower document may change". The dependencies are
determined by `docs.lineup` ([`spec-lineup.en.md`](spec-lineup.en.md)), and the actual files by `docs.layout`.

- `single`: requirements → `TECH_DESIGN.md` → `TEST_PLAN.md` → tests → implementation
- `layered`: requirements → `API_DESIGN.md` → `SCREEN_DESIGN.md` (the screen handles the codes the API returns) → per-layer test designs → `TEST_DESIGN.md` → tests → implementation
- The common level (`TABLE_DEFINITION.md`, `API_SPEC.md`, `DESIGN.md` and so on) sits above the design documents of a feature. When a change to the requirements reaches the shape of tables or APIs, common is also a target of the revision.

`scripts/spec-propagation.sh targets` of `revising-specs` looks up the settings and prints the documents reachable along the dependencies from the document the change belongs to, in the order to revise them.
Decide one by one whether each document is to be "revised" or "does not change", and keep the rationale for those you decide do not change.
A guide to which documents often change for each kind of change is in `references/change-kinds.md` of the skill.

Dependencies express only ID references, so they do not pick up facts that descriptions rely on implicitly. Decide by combining the candidates from the dependencies with the results of the search in §5.

## 4. Review strength

Choose the form of review from 3 levels to match the weight of the change.

| Level | Form | Changes it applies to |
| --- | --- | --- |
| Automated checks only | Do not launch reviewers. Pass with only the checks (`trace-audit.sh`, the check for leftovers in §5, the check for copied facts in §6) and the tests | Limited to **follow-up that does not change meaning**: fixing wording or formatting, replacing ID references, rewriting a summary to match a change in an upper document |
| Once, together | After writing all the documents to revise, launch the reviewer of each document you touched once, in parallel | Changes to design documents or test designs that change meaning (default) |
| Per document | Right after writing a document, launch its reviewer. Fix the findings before moving to the lower documents | Changes that change the meaning of the requirements, and breaking changes (changes to table columns, types or constraints, changes that break API compatibility, changes to the meaning of a response code) |

- The criterion is not the number of lines but **whether the meaning changes**. Do not pass a change that alters the meaning with automated checks only, even if it is 1 line.
  Checks only verify the form, and a change in meaning can only be found by reading.
- Requirements and breaking changes are reviewed per document because finding a mistake there at the end means rewriting all the lower documents.
  The lower documents are independent of each other, so once, together is enough.
- For a breaking change, get the user's approval before starting, with the scope of impact attached. What you are revising has an implementation and data already in operation.
- The main session decides the level by looking at the diff, and writes the decision and rationale in the report. If you cannot write it, do not choose a lighter level.
- Reviewers are assigned as for new work (`requirements-reviewer` for requirements, `tech-specs-reviewer` for each pair of design document and test design, `test-reviewer` for tests).
  The disposition of findings is decided by the same yardstick as the pre-PR review (`fix`, `file` or `may-defer` is derived from the 4 items and the confidence level; [`review-process.en.md`](review-process.en.md)).

## 5. Propagating a change

When a decision in an upper document changes, find the affected documents with the following steps and revise them without gaps.

1. **Search by both the ID and the words used before the change.** Search not only for the ID of the changed decision but also for the words used in the description before the change.
   When a change reverses the meaning, the ID stays as it is and it is the description that breaks. If you search only by ID, outdated descriptions remain.
2. **Apply the same revision sentence to every document you revise.** Put the changed decision into a single sentence and reflect it with the same sentence in each document.
   If you paraphrase per document, the same decision is read with a different meaning in each document. When splitting the work among several workers (parallel sessions or subagents),
   give the same sentence to all of them at the same time.
3. **After revising, confirm with the same search as in 1 that no old text remains.**
   Pass the same words as in 1 to `spec-propagation.sh search --expect-none` and confirm that there are 0 hits.

`trace-audit.sh` verifies missing ID references. Leftover words in descriptions are verified by the search in this procedure.

## 6. Refer, do not copy

For values that other documents also use, such as counts, lists and thresholds, **only the document that is the source of truth holds them**. Other documents refer to the source of truth by ID or link and do not copy the value.
A copied value becomes outdated without anyone noticing when the source of truth changes.

- **Write counts, lists and thresholds only in the source of truth.** Example: only the table of non-functional requirements holds a limit value, and design documents refer to the row of that table.
  Only `API_DESIGN.md` holds the list of response codes, and the screen design refers to the codes by ID.
- **Do not assert the creation status or counts of other documents in the text.** A sentence like "This feature has N screens, of which M are not yet created" becomes
  false whenever the other documents change. If the current status is needed, provide it in a form that is looked up with a check or a command.
- **Apply the same discipline to conventions and to skill and agent definitions, not only to design documents.** If a skill copies the procedure of another skill,
  the two diverge when the source procedure changes. For the procedure, refer to that skill ([`../../../docs/config-driven-authoring.md`](../../../docs/config-driven-authoring.md) §8).

`scripts/state-claims.sh` of `documenting-requirements` finds sentences that contain both a count phrase (a number with an artifact noun, such as "N screens") and a status word ("not yet created").
It does not look at sentences with only one of them (it would wrongly pick up statements about the state of data, such as "when there are 0 rows").
The vocabulary can be changed with `docs.state_claims` in `.stdd.config.yml`. This check finds only some of the copied facts, so read for the rest in review.

## 7. Mapping of disciplines to automation

| Discipline | Means of checking | Part not automated and why |
| --- | --- | --- |
| Decide the documents to revise from the dependencies, not from a list made by a person | `spec-propagation.sh targets` (looked up from `docs.lineup` and `docs.layout`) | Which of the candidates to revise is decided by reading the meaning of the change. The rationale is kept in the report |
| Pass with automated checks only for follow-up that does not change meaning | The skill procedure (write the decision and rationale in the report) | Whether the meaning changes cannot be judged without reading |
| Search by ID and by the words used before the change, and after revising confirm that no old text remains | `spec-propagation.sh search --expect-none`. ID references are checked with `trace-audit.sh` | Which words to search for is decided from the content of the change |
| Apply the same revision sentence to every document | The skill procedure | Identical sentences have to be reconciled with writing that fits the context of each document, so this is not enforced by machine |
| Do not assert the creation status or counts of other documents | `state-claims.sh` (a count phrase and a status word in the same sentence). For STDD's own skill, agent and convention definitions, `test/state-claims.test.sh` verifies this | Forms where the two do not occur together (count only, status only) cause many false positives, so they are not checked. They are read in review |
| Only the source of truth holds counts, lists and thresholds | Review | Which document is the source of truth is determined by the division of roles between documents ([`spec-lineup.en.md`](spec-lineup.en.md) §3), and there is no check yet that compares values by machine |

## 8. Out of scope

- Managing undecided matters (points waiting for confirmation), and the condition that implementation does not start while any remain. How this is run differs by project, so STDD does not define it.
  To write points that need confirmation, use the "To confirm" marker of `documenting-requirements`.
- The procedure for bringing existing documents up to a new version when the template version goes up (for the version declaration, see [`spec-lineup.en.md`](spec-lineup.en.md) §7).

## 9. Related

- [`stdd-methodology.en.md`](stdd-methodology.en.md) §5.2 — summary of this chapter and a diagram of the flow
- [`spec-lineup.en.md`](spec-lineup.en.md) — division of roles between documents, row IDs, and the lineup that the dependencies come from
- [`discipline-automation.en.md`](discipline-automation.en.md) — the policy of considering automation when adding a discipline
- `../skills/revising-specs/` — the revision procedure, the guide to kinds of change, and `spec-propagation.sh`
- `../skills/documenting-requirements/scripts/state-claims.sh` — the check for copied facts
