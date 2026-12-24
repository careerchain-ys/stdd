<!-- translation-of: id-chain.md sha256:17b7072b4f26a76a579a4b434a86ee2d8f95afc583225d55819ae2e2880ee73f -->
> This is a translation. The Japanese original is [id-chain.md](./id-chain.md).

# Cross-checking the ID chain

A chapter of the STDD methodology ([`stdd-methodology.md`](stdd-methodology.en.md)). It defines the mechanism that links requirements, designs, test designs, test code and implementation by ID
and finds broken links with checks. The basics of assigning IDs are in §6 of the methodology, and row IDs and the response code system are in
[`spec-lineup.md`](spec-lineup.en.md) §4 and §5.

## 1. Purpose

As design documents increase, people can no longer keep track of "which design row realizes this acceptance criterion, and which test verifies it".
In particular, where two documents must correspond, such as a code the API returns and the row where the screen handles it, fixing one side easily leaves the other
behind. So the correspondence is written as matching IDs, and a check confirms whether they match.

## 2. The two chains

| Chain | Links |
| --- | --- |
| Requirements chain | Use cases (`UC`), acceptance criteria, business rules (`BR`) → rows of the API design and screen design → rows of the test designs (`AT` / `ST`) → test code → implementation |
| Response code chain | Code tables of the API design → response handling rows of the screen design (`RS`) → rows of the test designs → code strings in the implementation |

In the `single` structure (`TECH_DESIGN.md` / `TEST_PLAN.md`), only `UC` and `FL` of the requirements chain are followed.
In the `layered` structure, the tables of the design documents are also cross-checked.

## 3. List of checks

`hooks/trace-audit.sh` does both kinds of check (called from pre-push, CI and the `verifying-consistency` skill).
How the results are treated follows `traceability.enforce` (`off` / `warn` / `block`).

### 3.1 Tracing IDs (both structures)

| Check | Content |
| --- | --- |
| Missing design, missing test plan | The use cases in the requirements are referenced in a design document and in a test plan (test design) |
| Missing test implementation | There are tests with the IDs of the use cases and other process flows (IDs in test names are identified with `traceability.patterns.test_tag`) |
| Implementation annotation | The implementation has a `@stdd <ID>` annotation. By default this is only a warning; `require_impl_annotation: true` makes it a gap |
| Orphan references, duplicate IDs | No undeclared ID is referenced. The same ID is not declared twice |
| Scope of impact (reverse) | `--impact <ID>` shows everything linked to an ID, and `--changed <file>` shows the IDs that the changed files are tied to. Response codes can be looked up too |

### 3.2 Cross-checking the tables of the design documents (layered)

| Check | Content |
| --- | --- |
| Document pairs | A feature with use cases in the requirements has `TEST_DESIGN.md`. `API_DESIGN.md` and `SCREEN_DESIGN.md` each have their paired test design |
| Whether the tables can be read | The expected chapters and columns are found. The number of operations matches the number of response code tables. At least 1 test design row can be read |
| Code format | The code has the form `<feature prefix>-<band><3-digit serial number>`, and the feature prefix matches `response_codes.feature_code_pattern`. Serial numbers `800`–`999` are in the list of common codes and the `commonCode` matches. Feature-specific codes do not have a `commonCode`. The same code is not written twice in the table of the same operation |
| API design → API test design | Every pair of operation and code, state transition (`TR`), feature rule (`BR`) and other process flow (`FL`) has a test design row. Conversely, the target of each test design row is in the API design |
| Requirements → API design | Each business rule in the requirements has a section in the feature rules of the API design. Each feature rule section is in the requirements |
| API design → screen design | Response handling rows handle every code that can be returned by the operations the screen calls ("Operation called" in the events, and the operation sections of the response handling). A code can be handled by a row that names the code, a summary row for the band (a row that says `` `9` ``) or a row that names the common code. Each code the screen handles is returned by that operation |
| Screen design → screen test design | Every validation, event and response handling row has a test design row. The target of each test design row is in the screen design. The event of each response handling row is in the events table |
| Requirements → overall test design | Every use case in the requirements is in the use case table of `TEST_DESIGN.md`. Every acceptance criterion has 1 row in the table "Coverage of acceptance criteria", and the table has no acceptance criterion that is not in the requirements |
| Covered by | What covers an acceptance criterion is written as a test design row ID or a test reference (`path::test name`), and that row exists |
| Test references | The file of each test reference written in a test design exists |

Acceptance criteria are counted from the top among the EARS lines (lines that start with `[WHEN]` and so on) and the decision table rows (rows whose first column is `AC-<feature>-NN-k`) in the use case's section of the requirements. The overall test design refers to them by
"use case ID + acceptance criterion number" or by `AC-<feature>-NN-k`.

## 4. How chapter and column names are read

- The checks identify chapters and tables by the keys in `documenting-tech-specs/references/doc-structure.json`. They use the display names for the language in `project.language`,
  and names written in `docs.structure` in `.stdd.config.yml` take precedence. The scripts do not hold chapter or column names.
- The number of a chapter heading is not used to identify it (`## 1. Operations` and `## Operations` are read as the same chapter).
- `jq` is used to read `doc-structure.json`. In an environment without `jq`, the cross-check of the tables is shown as `not performed`, not as a pass.
- The documents of 1 feature are assumed to be in the same directory, and the cross-check treats a directory as the unit of a feature.

## 5. How to name tests

Put the ID of the test design row and the ID of the use case at the start of the test name (e.g. `[AT-03] [UC-orders-01] rejects the order when out of stock`).
The settings template that `stdd init` creates sets `traceability.patterns.test_tag` to a regular expression that counts only this form as a test.
This keeps lines that merely mention an ID in a comment from being counted as tests. You may change the regular expression to suit your test framework.

## 6. What the checks cannot find

- **Whether meanings match**: even if the IDs correspond, the checks pass when the contents disagree. In particular, if an acceptance criterion is misunderstood when it is summarized in the test design,
  all later documents and tests stay consistent and a wrong implementation results. In review (`tech-specs-reviewer`), read the summary against
  the text of the requirements to see whether they match. The final confirmation is to break the implementation on purpose and see the tests fail, and to use integration tests.
- **Whether tests are actually run**: the checks go only as far as confirming that the file of a test reference exists. To avoid counting skipped tests, or tests that the test runner does not collect,
  as coverage, you need to cross-check against what the test runner collected. This depends on the technology stack, so it is not in core.
- **Whether the definition of the API shape matches**: whether the definitions in `API_SPEC.md` or OpenAPI match the code tables depends on the format of the definition, so it is not in core.
- **Whether the path from implementation to requirements is valid**: for whether a code string in the implementation can be traced to the requirements, only the existence of the rows is checked.
- **Old text left in descriptions**: when a specification changes, descriptions that still carry the old meaning are not found by the checks, even if all ID references are in place.
  Confirm that a change has propagated with the procedure in [`spec-revision.md`](spec-revision.en.md) (the `revising-specs` skill), searching by both the ID and the words used before the change.

## 7. Discipline and automation

| Discipline | How it is checked | What is not automated, and why |
| --- | --- | --- |
| Give IDs to the rows of design documents, and refer to them by ID in test designs | Table cross-check of `trace-audit.sh` | — |
| The screen and the test design handle every code an operation returns | Table cross-check of `trace-audit.sh` | Whether the way of handling is appropriate (whether a summary row is acceptable) needs judgment, so it is read in review |
| Do not change the meaning when copying acceptance criteria into the test design | Review (`tech-specs-reviewer`) | Whether meanings match cannot be determined mechanically (§6) |
