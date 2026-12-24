---
name: verifying-consistency
description: |-
  Checks the consistency of Spec (REQUIREMENTS.md / TECH_DESIGN.md) ⇔ test ⇔ implementation per feature. Extracts the diff from the branch point and detects inconsistencies among requirements, design, tests and implementation (missing features, missing tests, divergence between design and implementation, and so on).
when_to_use: |-
  When asked for an STDD-based quality check, such as "verify consistency", "check Spec compliance", "check for missing tests", "diff between Spec and implementation", 「整合性チェック」「Spec準拠確認」「テスト漏れ確認」「STDD整合性」「要件と実装の乖離」「Specと実装の差分」.
allowed-tools: Read, Grep, Glob, Bash
---

# Consistency check of Spec, tests and implementation

Check the consistency of the Spec, tests and implementation for the features created or modified in this session/branch.

## 1. Identify the target files

### Identify the diff from the branch point

Read `project.primary_branch` (the PR/integration target branch) in `.stdd.config.yml` and identify the diff from that branch point.

```bash
# <primary_branch> is project.primary_branch in .stdd.config.yml (e.g. main / develop)
git fetch origin <primary_branch>
git log --oneline origin/<primary_branch>...HEAD
git diff origin/<primary_branch>...HEAD --name-only
```

Identify the following:

- **Spec documents**: `REQUIREMENTS.md`, `TECH_DESIGN.md` under `docs/` (with `docs.lineup: layered`, `API_DESIGN.md` / `SCREEN_DESIGN.md` and the test designs. Read TECH_DESIGN.md / TEST_PLAN.md below the same way)
- **Tests**: `*.test.ts`, `*.test.tsx`, `e2e/tests/**/*.spec.ts`
- **Implementation**: files under `app/`, `components/`, `lib/`, `actions/`, `domain/`

## 2. ID-based traceability audit (mechanical, highest priority)

Cross-check requirements → technical design → test → implementation by **stable IDs** (`UC-<feature>-NN` / `FL-<feature>-NN`), not by matching names.
Leave detection to the common scanner `.claude/hooks/trace-audit.sh` (no dependencies, same logic as pre-push / CI), and
interpret and report the results. The settings are `traceability` in `.stdd.config.yml` (`enforce` / `patterns` / `scan` and so on).

### 2A. Forward (detecting omissions)

```bash
bash .claude/hooks/trace-audit.sh
```

- It outputs the traceability matrix (ID × design / test plan / test / implementation) and a list of omissions.
- Omissions it detects: missing design (`missing design`) / missing test plan (`missing test plan`) / missing test implementation (`missing test implementation`) / missing implementation (`missing implementation`, when `require_impl_annotation` is set) / orphan references (`orphan reference`) / duplicate IDs (`duplicate ID`).
- With `docs.lineup: layered`, it also outputs the cross-check of design document tables (`Design document table cross-check`): response codes, row IDs and acceptance criteria; the list is in `id-chain.md` of the methodology. Do not treat `not performed` or `0 target documents` as a pass.
- When `traceability.enforce=block`, it exits non-zero if there are omissions (use that for the NG verdict).

### 2B. Reverse (changes that start from tests/implementation → impact)

Pass the changed files of this session / branch (already obtained in §1) to detect **which requirements** a change that starts from tests or implementation **reaches**,
and **untraceable changes** (test / implementation changes linked to no ID = suspected deviation from spec-first).

```bash
# <primary_branch> is project.primary_branch in .stdd.config.yml
CHANGED=$(git diff --name-only origin/<primary_branch>...HEAD)
bash .claude/hooks/trace-audit.sh --changed $CHANGED

# To trace everything linked to a specific ID
bash .claude/hooks/trace-audit.sh --impact UC-<feature>-01
```

- It lists the IDs each change is linked to and everything linked to those IDs (corresponding requirements, places in the technical design, other tests / other implementations).
- Report test / implementation changes that resolve to no ID as **untraceable changes**, and prompt a return to spec-first (starting from the Spec).

> Put the omissions and untraceable changes detected by the traceability audit in the §4 output as the traceability matrix and impact summary. In §3 below, a person/AI complements the audit by checking what IDs cannot mechanize (whether design decisions are reflected, mock consistency and so on).

## 3. Consistency check items (complementary, checked by a person/AI)

### A. REQUIREMENTS.md ⇔ implementation

- [ ] Are the use cases in REQUIREMENTS.md (behavior + acceptance criteria) covered by the implementation
- [ ] Does the screen specification in REQUIREMENTS.md (buttons, forms, display items) match the implementation
- [ ] Are all functional requirements in REQUIREMENTS.md implemented

### B. TECH_DESIGN.md ⇔ implementation

- [ ] Is it implemented as "Logic design" and "Error handling" describe
- [ ] If there are "Key design decisions", is the chosen approach reflected in the implementation
- [ ] For screen features, do "Screen items" and the implementation match

### C. TEST_PLAN.md ⇔ test

- [ ] Are there tests for all the target IDs and test levels that TEST_PLAN.md marks "✅ Do"
- [ ] Are there no tests for target IDs that are not in TEST_PLAN.md

### D. Test ⇔ implementation

- [ ] Do the tests verify the implementation correctly (has an implementation change broken a test)
- [ ] Do the mock settings in the tests match how the implementation actually behaves

## 4. Output format

Report the results in this format:

```
## Consistency check results

### Target feature: [feature name]

### Traceability matrix (trace-audit.sh forward)
| ID | Kind | Design | Test plan | Test | Implementation |
|----|------|:---:|:---:|:---:|:---:|
| UC-<feature>-01 | UC | ✅ | ✅ | ✅ | ✅ |

### Impact (trace-audit.sh reverse / when changes start from tests or implementation)
- Change → linked IDs → requirements, designs and other tests/implementations it reaches
- Untraceable changes (tests/implementation not linked to an ID): [list if any]

### Check result summary
| Item | Status | Notes |
|------|------|------|
| Traceability (ID omissions) | OK / WARN / NG | Number of omissions from trace-audit.sh |
| Untraceable changes | OK / WARN / NG | Test/implementation changes not linked to an ID |
| REQUIREMENTS.md ⇔ implementation | OK / WARN / NG | |
| TECH_DESIGN.md ⇔ implementation | OK / WARN / NG | |
| TEST_PLAN.md ⇔ test | OK / WARN / NG | |
| Test ⇔ implementation | OK / WARN / NG | |

### Inconsistencies detected
1. [What is inconsistent]
   - Expected: [what the Spec says]
   - Actual: [what the test/implementation does]
   - Recommended action: [how to fix]

### Recommendations
- [Write improvement suggestions, if any]
```

## 5. Notes

- When `traceability.enabled=false` / there are no settings, report that trace-audit.sh skips, and do only the complementary checks in §3
- If the Spec documents do not exist, report that
- Report minor inconsistencies (differences in comments and so on) as WARN
- Report serious inconsistencies (missing features, missing tests and so on) as NG
- When inconsistencies are found, also present the priority of the fixes
