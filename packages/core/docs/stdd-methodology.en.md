<!-- translation-of: stdd-methodology.md sha256:b8b66e4f8cae6f22e6845ee403592404fa3641bd5a2714bebc3d8f26c97ca181 -->
> This is a translation. The Japanese original is [stdd-methodology.md](./stdd-methodology.md).

# STDD (Spec and Test Driven Development): Methodology guide

## 1. What STDD is

### 1.1 Definition

A development method in which you define the specification (Spec) first, write tests based on it, and then implement to make the tests pass.

### 1.2 Characteristics and benefits

STDD has two characteristics.

- Each fact in the specification has exactly one SSoT (Single Source of Truth), which is always kept up to date. Most SSoTs are natural-language Specs, but for some facts the SSoT is code that is decided before the implementation (contract code) (→ 3.5)
- Development moves in one direction, Spec → tests → implementation, which keeps the Spec, tests and implementation consistent

These bring the following benefits.

- Documents do not go stale. AI agents and stakeholders can always learn the current specification by reading the Spec (and the contract code whose location the Spec shows)
- The direction of development is settled at the Spec review stage, which minimizes rework
- The cost of reviewing implementation code drops substantially
- The Spec and the implementation structurally cannot diverge, so you can refactor the internal implementation in any way without worrying about regressions

### 1.3 Working with AI agents

STDD is designed on the assumption that you work with AI agents (Claude Code, OpenAI Codex and others). The roles are divided as follows.

- Humans fix "what to build (What)" in the Spec. The parts of "how to build it" that are decided before the implementation (data shapes, API contracts and so on) are also fixed, as contract code
- AI realizes the rest of "how to build it (How)" through tests and implementation

AI takes the Spec as input and does everything from writing tests that follow the Test Strategy to the implementation. However, a natural-language specification cannot capture every intention.
To keep AI from silently deciding combinations and boundaries that are not written down, write combinations as decision tables, and mark undecided rows as "To confirm" and check them with the person who decides the What (→ 3.5).
Humans review the Spec (natural-language requirements, decision tables and contract code). Implementation code is verified by tests.

### 1.4 Role of each artifact

The three artifacts have the following roles and stay consistent with each other.

- Spec: the SSoT for business requirements and technical specifications. It always holds the current "What / Why". It consists of natural-language documents and the contract code whose location those documents show
- Tests: executable proof of the specification. They put the demands of the Spec into a form that can be verified mechanically
- Implementation: the means of making the tests pass. Green tests prove that the specification is satisfied

---

## 2. CORE: a one-way waterfall that always starts from the Spec

The core of STDD is never breaking the one-way flow of Spec → tests → implementation. The arrows never go backward.

As a result:

- The Spec and the implementation structurally cannot diverge
- AI agents and stakeholders can learn the current specification by reading only the Spec

```mermaid
flowchart LR
    subgraph SSoT["Single Source of Truth (Spec)"]
        Req[REQUIREMENTS.md<br/>What & Why]
        WF[Wireframes<br/>HTML / agreement on screens]
        Tech[TECH_DESIGN.md / TEST_PLAN.md<br/>How + Test Strategy]
        Req --> WF
        WF --> Tech
    end

    Tech --> Test[Tests<br/>E2E / Integration / Unit]
    Test --> Impl[Implementation]
```

---

## 3. Structure of the Spec documents

Specs are organized by two kinds according to purpose (requirements specs / technical specs (tech_specs)) and by two levels according to scope (common / feature). The levels are described in 3.1 and the kinds in 3.2 and 3.3.

### 3.1 Two levels of Specs (common / feature)

Specs are divided into the common level, which looks at the whole project, and the feature level, which looks at individual features. Cross-cutting elements such as table definitions and API specifications are gathered in common, and the feature side refers to them.

| Level   | Documents                                                                                                                                                                  | Example location        |
| ------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------- |
| common  | `REQUIREMENTS.md` (business requirements) / `ARCHITECTURE.md` (system overview) / `TABLE_DEFINITION.md` (table definitions) / `API_SPEC.md` (API specification) / `DESIGN.md` (optional) | `docs/common/`          |
| feature | `REQUIREMENTS.md` / `TECH_DESIGN.md` / `TEST_PLAN.md`                                                                                                                      | `docs/<app>/<feature>/` |

The common level has the following roles.

- It describes the purpose of the service, the actors and the application structure (REQUIREMENTS)
- It describes the structure, stack, integrations, security and infrastructure as a system overview (ARCHITECTURE)
- It serves as the SSoT that gathers in one place the cross-cutting context that multiple features assume

The feature level has the following role.

- It describes the requirements (REQUIREMENTS), technical design (TECH_DESIGN) and test strategy (TEST_PLAN) of each feature

Notes on naming and location.

- Set the location with `docs.layout.common_*` in `.stdd.config.yml` (optional; projects that do not use the common level can omit it)
- For templates, see `.claude/skills/documenting-requirements/templates/` (`requirements-common.md`) and `.claude/skills/documenting-tech-specs/templates/` (`architecture-common.md` / `table-definition-common.md` / `api-spec-common.md` / `design-common.md`)

### 3.2 Requirements specs (REQUIREMENTS.md)

These describe "what to build and why" from the user's point of view: the problem to solve, target users, business goals, use cases with a Priority (P0 / P1 / P2), UI / UX, success criteria and so on.

Readers: stakeholders, PMs, designers, engineers

### 3.3 Technical specs (tech_specs)

The collective name for the design documents that describe "how to build it" from a technical point of view. They consist of the following files.

- `ARCHITECTURE.md`: structure, stack and integrations of the whole system (common)
- `TECH_DESIGN.md`: technical design of one feature, covering the overview, design decisions, screen items, logic design and error handling (feature)
- `TABLE_DEFINITION.md`: definitions of all tables (common)
- `API_SPEC.md`: API contract (common)
- `TEST_PLAN.md`: test strategy, that is, which use case is covered at which test level (feature)
- `DESIGN.md`: design standards (common, optional)

Readers: engineers, AI agents, architects

### 3.4 Lineup of design documents

Choose the structure of a feature's technical specs with `docs.lineup` in `.stdd.config.yml`. `single` (used when omitted) is the two documents above, `TECH_DESIGN.md` and `TEST_PLAN.md`.
`layered` (the default for new introductions) splits them into `API_DESIGN.md` and `API_TEST_DESIGN.md` for the backend, `SCREEN_DESIGN.md` and `SCREEN_TEST_DESIGN.md` for the frontend,
and `TEST_DESIGN.md`, which holds the test coverage of the whole feature. In `layered`, every branch of an API response gets a response code, and the screen design handles all the codes.
For the division of responsibility between documents, row IDs, the response code system, and the definitions of chapter and column names, see [`spec-lineup.md`](spec-lineup.en.md).

### 3.5 Where the SSoT lives (natural language and code)

Read SSoT not as "one document" but as "one place per fact". An SSoT can be a natural-language document, a decision table, a schema, a type or design data.
Other places refer to it or are generated from it; they do not copy it.

**What and How**. Divide facts into two by what they decide.

- What (what to build): purpose, business rules, results as seen by the user, appearance
- How (how to build it): data shapes, API contracts, calculation procedures, internal structure

Who decides the What and the How depends on the members of the project, and STDD does not define the roles (product owner, client, designer, developer and so on are examples, and one person may hold several).

**Choosing the place**. Put an SSoT in a form that the people who decide it and the people who review it can read without misunderstanding.

- If the What is placed in code or a formal language, the people who decide it approve it while misreading it, and a wrong specification is implemented correctly
- If the How is placed in natural language, precision drops, and double management with the code causes drift

Even in projects where the people who decide the What can read code, put the What in natural language and decision tables. This way AI and people who join later do not have to infer the intent from the implementation.

| Kind of fact | What / How | Where the SSoT lives |
| --- | --- | --- |
| Purpose, background, scope, flow of behavior | What | Natural language (REQUIREMENTS) |
| Combinations and boundaries of business rules | What | Decision tables (acceptance criteria in REQUIREMENTS). Give each row an acceptance criterion ID and turn it directly into a test |
| Calculation rules (rounding, proration and so on) | Invariants are What, procedures are How | Invariants in natural language; procedures in contract code and property-based tests |
| Data shapes and API contracts | How | Contract code such as schemas, types and OpenAPI. Design documents state the policy and the location of the SSoT, and listings are generated from the code |
| Appearance of screens | What | Design data and wireframes |
| Internal structure of the implementation | How | Implementation code only (not written in the Spec) |

**Contract code**. "Contract" is used in the same sense as in API contract, contract-first and design by contract. It means an agreement that is decided before the implementation and that the implementation must satisfy
(data shapes, inputs and outputs, preconditions, postconditions, invariants). Contract code is that agreement expressed in code.

- Review contract code as a Spec, and treat changes to it as Spec changes. STDD's "you do not have to read the code" applies only to implementation code
- The default way to declare it is an annotation in the file (`@stdd-contract`). With `traceability.contract` in `.stdd.config.yml` you can switch to declaring by glob, or use both
- Design documents do not copy its content; they show its location with a `**SSoT**: <path>` line. Documents generated from code are committed by default, and a check detects drift
- Give contract code IDs too (`@stdd UC-<feature>-NN`) and include it in the ID chain (→ 6.2)

**Division of review**. The people who decide the What review the natural-language requirements and the decision tables. People who can read code and the reviewer agents check that the requirements and the contract code match (whether each row of the decision tables is reflected in the contract and the tests,
whether the property code matches the invariants, and whether the contract decides any behavior that is not in the requirements).
If an ambiguity is found, check with the people who decide the What and fix the requirements side.

**When you may write code first**. For the How, you may write the contract code first and review it as a Spec. You may also write a prototype to check behavior,
but until what you learned has been put into decision tables or requirements and has passed review, do not treat the prototype code as an SSoT. Do not decide the What in code without going through requirements or decision tables.
Otherwise the What is decided silently by the implementer or by AI, and is buried where the people who should decide it cannot read it.

Propositions of formal verification (Lean and others) can also be treated as contract code. STDD itself does not assume formal verification; support for generating propositions and running verification is provided by plugins.

---

## 4. Test strategy

In STDD, tests are executable proof of the specification, and which use case is covered at which test level is decided at the Spec stage, not during implementation. The Priority (P0 / P1 / P2) given to each use case in REQUIREMENTS.md determines the test composition, and the mapping is recorded in TEST_PLAN.md.

### 4.1 Test levels

| Level       | Target                                              | Purpose                                       |
| ----------- | --------------------------------------------------- | --------------------------------------------- |
| E2E         | One feature or one page                             | Critical Paths only                           |
| Integration | Integration of components / modules below the page  | Error cases, connections between components   |
| Unit        | A single function / method                          | Detailed logic, validation, pure functions    |

### 4.2 Priority and recommended test composition

| Priority | Definition                                                                                                                          | Recommended test composition                                               |
| -------- | ----------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------- |
| P0       | Critical Path<br>Directly tied to the business, very high frequency, integration of multiple systems, involves data loss / security | E2E required + Integration + Unit                                          |
| P1       | Important<br>Important but not Critical, high frequency, most error cases                                                           | Consider E2E (decide by complexity and cost) + Integration required        |
| P2       | Nice to Have<br>Edge cases, low frequency, UX improvements                                                                          | E2E not needed + consider Integration + Unit                               |

### 4.3 The "E2E for P0 only" principle

- E2E is expensive both to run and to maintain
- If you cover every use case with E2E, tests break easily and CI takes a long time
- Protect only the P0 flows with E2E, and leave the rest to Integration / Unit

### 4.4 Write error cases as use cases too

- Write errors in REQUIREMENTS.md as proper use cases, not as "other"
- This keeps the behavior on errors (messages, recovery paths) from becoming an implicit specification, and lets you map it to tests

---

## 5. Development flow

### 5.1 New feature development

```mermaid
flowchart TD
    Start([Start a new feature])
    Req[Write REQUIREMENTS.md<br/>Use cases + Priority]
    WF[Generate wireframes<br/>HTML / low fidelity]
    StakeholderReview{Stakeholder<br/>review}
    Tech[Write TECH_DESIGN.md + TEST_PLAN.md<br/>Technical design + Test Strategy]
    ArchReview{Architect<br/>review}
    Plan[Write the PLAN document<br/>Agree on the session scope]
    Red[Write tests — Red state]
    RedCheck{Confirm Red<br/>Do the tests fail?}
    Green[Implement — minimum code to pass the tests]
    GreenCheck{Confirm Green<br/>All tests pass}
    Refactor["Refactor<br/>as needed"]
    CodeReview{Pre-PR review<br/>3 gate conditions}
    PR[Create the PR]
    Merge([Merge])

    Start --> Req
    Req --> WF
    WF --> StakeholderReview
    StakeholderReview -- Needs changes --> Req
    StakeholderReview -- Approved --> Tech
    Tech --> ArchReview
    ArchReview -- Needs changes --> Tech
    ArchReview -- Approved --> Plan
    Plan --> Red
    Red --> RedCheck
    RedCheck -- Unexpected PASS --> RedFix[Fix the tests<br/>Strengthen assertions]
    RedFix --> RedCheck
    RedCheck -- FAIL confirmed --> Green
    Green --> GreenCheck
    GreenCheck -- FAIL --> Green
    GreenCheck -- PASS --> Refactor
    Refactor --> CodeReview
    CodeReview -- Fix --> Green
    CodeReview -- Passed --> PR
    PR --> Merge
```

Generate wireframes only for features with a UI. Write tests in the order Unit → Integration → E2E.

### 5.2 Adding to or changing an existing feature

Even for a change, the starting point is the Spec (→ 2). However, for a feature that has already been built, you do not go through all the same phases as new development.
Instead, **revise only the documents that change, without missing any**. Lower documents are written faithfully to the upper ones, so if a single sentence in an upper document stays outdated,
the implementation follows the old text while every check still passes.

- There are 2 entry points: the requirements changed, or a design defect was found during implementation. For the latter, first decide which document the defect belongs to.
- Do not have a person list the documents to revise. Produce candidates from the dependencies between documents, derived from `docs.lineup` and `docs.layout`, and decide one by one whether to revise each.
- Search for the changed decision by both its ID and the words used before the change, apply the same corrected sentence to every document, and after revising confirm with the same search that no old text remains.
- Choose the review strength from 3 levels by the weight of the change (automated checks only, once together, per document). Passing with automated checks only is limited to follow-up that does not change meaning.
- Only the document that is the source of truth holds counts, lists and thresholds; other documents refer to it (they do not copy).

For the procedure see `revising-specs`, and for details see [`spec-revision.md`](spec-revision.en.md).

```mermaid
flowchart TD
    R([The requirements changed])
    E([A design defect was found during implementation])
    Owner{Which document does the defect belong to?}
    Kind[Decide the kind of change]
    Targets[Produce candidate documents from the dependencies<br/>Search by ID and by the words before the change]
    Strength[Choose the review strength<br/>Automated checks only / once, together / per document]
    Fix[Revise documents in dependency order<br/>Apply the same corrected sentence to all]
    Residual{Same search:<br/>0 hits for old text?}
    Red[Write / update tests — Red state]
    Green[Implement — Green state]
    Verify[Verify<br/>All tests pass]
    PreReview{Pre-PR review<br/>3 gate conditions}
    PR[Create the PR]
    Merge([Merge])

    R --> Kind
    E --> Owner
    Owner -- Error in the requirements --> Kind
    Owner -- Error in a design document or test design --> Targets
    Owner -- Error only in the implementation --> Red
    Kind --> Targets
    Targets --> Strength
    Strength --> Fix
    Fix --> Residual
    Residual -- Some remain --> Fix
    Residual -- 0 hits --> Red
    Red --> Green
    Green --> Verify
    Verify --> PreReview
    PreReview -- Fix --> Green
    PreReview -- Passed --> PR
    PR --> Merge
```

### 5.2.1 Check what the change could break

When you change existing code, first check the impact on the Spec side by reverse lookup of IDs (→ 6.3), then investigate what could break outside the diff
(library implementations, execution timing, data shapes). Narrow the facts that the safety of the change depends on to 1 or 2,
and verify them by actually running code, not just by writing an explanation. Where possible, keep the script you used as a test
(`assessing-change-impact`).

### 5.2.2 Pre-PR review

Run the review before creating the PR. Decide the reviewers from the diff and launch them in parallel. Have them write the trigger, frequency, impact and affected parties for each finding.
A script decides the disposition from a table (`fix`: fix it, `file`: file an issue, `may-defer`: may be deferred), and you proceed when there are 0 findings whose disposition is `fix`. Severity is not used. For tests and code, only `fix` findings confirmed by running (confidence level 4 or higher) are counted.
There is one place that stops you, right before creating the PR, and the conditions checked are limited to 3 (the review has been done, no findings that should be fixed remain,
and no findings are missing from the record). Leave tests and mechanical checks to CI (`reviewing-changes`). For details see
[`review-process.md`](review-process.en.md).

### 5.3 Red-Green-Refactor cycle (per task)

```mermaid
flowchart LR
    Spec[The relevant use case in the Spec] --> Write[Write tests]
    Write --> Run1{Run tests}
    Run1 -- FAIL confirmed --> Impl[Write the implementation]
    Run1 -- Unexpected PASS --> Fix[Fix the tests<br/>Strengthen assertions]
    Fix --> Run1
    Impl --> Run2{Run tests}
    Run2 -- FAIL --> Impl
    Run2 -- PASS --> Refactor[Refactor]
    Refactor --> Run3{Run tests}
    Run3 -- FAIL --> Refactor
    Run3 -- PASS --> Done([Done])
```

- If a test passes instead of going Red, it is not observing the behavior of the implementation. Strengthen the assertions before moving on to the implementation
- Always rerun the tests after refactoring too, and keep them Green

### 5.4 Splitting sessions and the PLAN document

While the Spec holds "the specification that is always current", a PLAN holds "the work plan for one session". Use it when you split a large feature across several sessions.

- Several PLANs are issued for one REQUIREMENTS.md / TECH_DESIGN.md
- Splitting sessions in Priority order (P0 → P1 → P2) gets the most important part working early
- If the Spec needs to be corrected during a PLAN session, update the Spec immediately (do not let the PLAN run ahead on its own)

Set the location with `docs.layout.plan` in `.stdd.config.yml`. The default example is `docs/<app>/<feature_path>/plans/<yyyy-mm-dd>.md`. In a setup that does not create PLANs, leave out `docs.layout.plan` (it is optional). In that case, skip writing the PLAN and go straight to implementation from the test strategy in TEST_PLAN.md.

---

## 6. Traceability (linking Spec, tests and implementation by ID)

STDD keeps consistency with the one-way flow of Spec → tests → implementation (→ 2). But unless you can trace **mechanically** "which requirement is realized by which design, tested where and implemented where", finding gaps (requirements without tests, tests not tied to any requirement and so on) depends on human review. Linking by **matching names** of use cases breaks silently when something is renamed.

STDD therefore gives each unit of tracking a **stable ID** and carries that ID through the technical design, tests and implementation, so that the mapping and the gaps can be determined mechanically.

### 6.1 ID scheme

The stable unit of tracking is the **use case** (the unit that is followed 1:1 between REQUIREMENTS and TEST_PLAN). IDs are separate from names and do not change when something is renamed.

| Kind | ID format | Example | Origin |
| --- | --- | --- | --- |
| Use case | `UC-<feature>-NN` | `UC-applies-01` | Each use case in REQUIREMENTS §2.1 |
| Other process flow | `FL-<feature>-NN` | `FL-applies-01` | Other process flows in TECH_DESIGN §4.2 |
| Acceptance criterion (optional granularity) | `AC-<feature>-NN-k` | `AC-applies-01-2` | The default is UC granularity. Tracking at AC granularity is optional |

**Do not include the ID in the heading name** (the heading contains descriptive text only). Put the ID of a use case on the `**ID**:` line directly below the heading, together with the Priority, and put the ID of an other process flow on the `**ID**:` line directly below the flow's heading.

### 6.2 Traceability chain (carrying the ID through)

1. **REQUIREMENTS §2.1**: write the ID directly below each use case heading: `**ID**: UC-applies-01 / **Priority**: P0`
2. **TECH_DESIGN §1.1**: give the "Use cases covered" table a **Requirement ID column** (design link). Add `**ID**: FL-...` to each flow in §4.2
   - **Contract code** (→ 3.5): add the same annotation as the implementation, `@stdd UC-applies-01`. The audit counts contract code as a "contract" layer, separate from the implementation, and reports changes to it as Spec changes
3. **TEST_PLAN §1 / §2**: give the tables a **Target ID column** (UC / FL) (test plan link)
4. **Test code**: include the ID in the title (**required**): `describe('[UC-applies-01] ...')`. This does not depend on the framework, can be searched with grep, and also appears in test reports. The template that `stdd init` creates counts only IDs placed at the start of the test name ([`id-chain.md`](id-chain.en.md) §5)
5. **Implementation**: optionally add the annotation comment `@stdd UC-applies-01` so that the implementation can be located

```mermaid
flowchart LR
    REQ["REQUIREMENTS §2.1<br/>**ID**: UC-applies-01"]
    TD["TECH_DESIGN §1.1/§4<br/>Requirement ID: UC-applies-01"]
    TP["TEST_PLAN §1<br/>Target ID: UC-applies-01"]
    TEST["Tests<br/>describe('[UC-applies-01] …')"]
    IMPL["Implementation<br/>// @stdd UC-applies-01"]
    REQ --> TD --> TP --> TEST --> IMPL
    IMPL -. "Reverse lookup (scope of impact)" .-> REQ
```

### 6.3 Two-way tracing

Because IDs are shared by all layers, the audit builds a **two-way index** `ID → { requirements, design, tests[], impl[] }` as its core data structure and derives detection in 2 directions from it.

- **Forward (gap detection)**: starting from the requirements, check that the design, tests and implementation are all present. Gaps detected:
  - Missing design: a UC in REQUIREMENTS is not referenced in TECH_DESIGN §1.1
  - Missing test plan: a UC / FL is not in TEST_PLAN
  - Missing test implementation: planned (✅) in TEST_PLAN, but no test has that ID
  - Implementation not annotated / missing implementation: a UC has no `@stdd` annotation anywhere (annotations are optional, so the default is a warning; `require_impl_annotation: true` raises it to a gap)
  - Orphan tests / orphan annotations: tests and annotations that refer to an ID that does not exist
  - Duplicate IDs / invalid format
- **Reverse (examining the scope of impact)**: for a change that **starts from tests / implementation**, extract the IDs in the changed files and list everything linked to those IDs (the corresponding requirements, places in the technical design, and other tests / other implementation that share the same ID). It can state mechanically: "This test change is tied to `UC-applies-01`; that requirement is defined in REQUIREMENTS §2.1 / TECH_DESIGN §4.1; and N other tests and M other implementation files share the same ID".

### 6.4 How this complements the spec-first principle

STDD has encouraged "always starting from the Spec, even when changing tests or implementation" through a rule (`rules/stdd-spec-first.md`) and a hook (`spec-first-check.sh`). Reverse lookup of IDs **complements this mechanically**.

- The existing hook only prompted "did this change touch the Spec?".
- With reverse lookup of IDs, you can trace **which requirement ID** a change to tests / implementation is tied to.
- A test / implementation change that does not resolve to any requirement ID is detected as an **untraceable change**, which is mechanical evidence of a departure from spec-first (a change that did not start from the Spec).

### 6.5 Audit and enforcement level

Run the traceability audit with the **`verifying-consistency` skill** (interactive, forward + reverse) and with the scanner it shares, **`hooks/trace-audit.sh`** (a bash script that can be called from pre-push / CI; only the cross-check of design document tables needs `jq`). Configure the behavior with `traceability` in `.stdd.config.yml`.

- `traceability.enabled`: enables the traceability audit
- `traceability.enforce`: `off` / `warn` (default, report only) / `block` (gaps make pre-push and CI fail)
- `traceability.patterns`: regular expressions for test tags and implementation annotations (adjustable to the project's test framework)
- `traceability.scan`: globs of the tests / implementation to scan

`enforce` works in the same way as `workflow.enforce_spec_first` of the spec-first hook. We recommend `warn` early in the introduction and raising it to `block` once the project has matured.

### 6.6 Cross-checking the tables of the design documents

With `docs.lineup: layered`, `trace-audit.sh` cross-checks the tables of the design documents in addition to tracing IDs. For example, it checks whether the response handling in the screen design
and the test design handle the response codes in the API design, and whether each acceptance criterion in the requirements is covered in the overall test design.
The list of checks, and what the checks cannot find (such as whether meanings match), is in [`id-chain.md`](id-chain.en.md).

---

## 7. Best practices

- Put specification review first. Freeze the Spec before implementation and minimize rework in later phases
- Confirm the scope at the start of a session. Split large features into several PLANs
- Carry IDs through the requirements, tests and implementation, and keep gaps and the scope of impact mechanically detectable (→ 6)
- Write counts, lists and thresholds only in the document that is their source of truth, and refer to it from other documents. When revising a feature that has already been built, determine the documents to revise from the dependencies and do not miss any (→ 5.2)
- Collect problems in the development process itself with every piece of work, and regularly measure the effect and improve (→ 8)
- Choose how strictly to apply STDD according to the situation. When speed is needed, the user explicitly chooses emergency mode, and the work is reviewed later through the normal phases (→ 9)
- When you add a discipline, prepare the automation that checks it (a hook, a check script or a skill procedure) together with it (→ 10)
- The main session does the writing work using skills. Use subagents only for reviews, isolating long output, parallel work and restricting tools (→ 12)
- When working in parallel, use one worktree per session, and before starting check for overlap with other worktrees and open PRs. In a shared worktree, do not use commands that set aside or discard changes (such as `git stash`) (→ [`parallel-work.md`](parallel-work.en.md))
- Do work that needs judgment with a high-capability model, and leave mechanical work such as searching and summarizing to subagents on a lighter model (→ 11)

---

## 8. Collecting feedback and the improvement loop

Even with mechanisms that keep the Spec, tests and implementation consistent, missing instructions and repeated rework become visible as you use them. For each unit of work (1 PR), STDD
files process problems as GitHub issues (`recording-dev-feedback`), and for each PR it posts
process telemetry (size, time taken, number of reviews, stocktaking results) as a PR comment (`create-pr`).
These are aggregated regularly, and you judge whether the previous improvement worked before deciding on the next one (`measuring-dev-process`).

Acting on issues is more of a bottleneck than filing them, so a limit on filing and rules for deferral are set together with it. For details see
[`feedback-loop.md`](feedback-loop.en.md).

---

## 9. Work modes and limits of applicability

By default STDD puts quality first, and development is slower for it. For situations where speed should come first, such as incident response,
there is an **emergency mode**. It is entered only when the user states it explicitly at the start of the work (AI does not switch to it on its own judgment),
and it does not require reviews by reviewers or passing the quality gates. The order Spec → tests → implementation is kept,
and the PR body states that the work was done in emergency mode (`choosing-work-mode`).

The chapter also describes situations where applying STDD as is places a heavy burden, such as a stage where requirements change often or building from scratch, and guidelines for judging them.
For details see [`work-modes-and-limits.md`](work-modes-and-limits.en.md).

---

## 10. Automating discipline

Discipline written in prose is followed less and less as agents and phases increase. In STDD, when you add a discipline to a convention or a skill, you consider at the same time
a means of checking it. Consider the means in this order: a hook, a check script, a confirmation step in a skill, prose only. For a discipline that stays as prose only,
record the reason. Keep the number of checks that stop an operation small, make the default a warning, and raise it to a blocking setting after confirming that there are no false positives.

For mistakes that agents repeat, do not add instructions; prevent them at the highest possible level in the order of structure, types, lint, tests, documents
(`correcting-repeated-mistakes`). Hooks are also provided that restrict writes by reviewers, cross-check worktrees and suppress running all tests. For details see
[`discipline-automation.md`](discipline-automation.en.md).

---

## 11. Choosing models for subagents and skills

Do work that needs judgment, such as writing requirements and technical designs, editing code and reviewing, with a high-capability model, and leave mechanical work,
such as wide-ranging searches and summarizing logs, to subagents on a lighter model. The agents that STDD distributes have a default model per role, and the reviewers and
qa-engineer, whose work is mainly judgment, use `opus`. The default for the main conversation is also `opus`. You can override the model per agent with `models` in `.stdd.config.yml` (Claude Code only). For details see
[`model-selection.md`](model-selection.en.md).

---

## 12. Choosing between skills and agents

By default, the main session does the work using skills. Writing requirements, technical designs, PLANs, tests and implementation depends on the exchange with the user
and on the previous artifacts and proceeds in sequence, so it is not split off to subagents. Use subagents only in 4 situations: review by eyes that have not seen how the work was written,
isolating long output, running independent work in parallel, and restricting tools. The agents that STDD distributes are 4 reviewers and
`qa-engineer`, and none of them modifies the worktree under review. `test-reviewer` and `code-reviewer` run reproductions in their own worktree and attach the reproduction command and its output to findings whose disposition could be `fix`. Reviews are launched in parallel by default, per review aspect and per document, and if agent teams are available
they are used by default. Parallel work other than reviews, such as developing features whose files do not overlap, is done when the conditions are met. For details see [`skill-and-agent.md`](skill-and-agent.en.md).

---

## 13. Related documents

- `guide-for-existing-project.en.md`: how to introduce STDD to an existing project (retroactive bootstrap → forward operation)
- `guide-for-new-project.en.md`: how to bootstrap a new project with STDD (forward from the start)
- `feedback-loop.en.md`: collecting feedback and the improvement loop (filing problems, process telemetry, regular measurement of effects)
- `work-modes-and-limits.en.md`: work modes and limits of applicability (emergency mode, situations STDD does not suit and guidelines for judging them)
- `discipline-automation.en.md`: automating discipline (the policy for adding a discipline, the list of hooks and their limits)
- `parallel-work.en.md`: discipline for parallel work (1 worktree per session, detecting overlap, commands not to use in a shared worktree)
- `model-selection.en.md`: choosing models for subagents and skills (models by nature of work, defaults per agent, overriding in the settings)
- `review-process.en.md`: pre-PR review (launching reviewers, the 4 items of a finding and its disposition, confirming `fix` findings by running, the ledger and rounds, the gate before creating the PR)
- `skill-and-agent.en.md`: choosing between skills and agents (when to use a subagent, conditions for running in parallel, how STDD is composed, criteria for adding an agent)
- `id-chain.en.md`: cross-checking the ID chain (the list of checks that link requirements, designs, test designs and response codes by ID, and what the checks cannot find)
- `spec-lineup.en.md`: lineup and chapter outline of the design documents (the single / layered structures, division of responsibility between documents, row IDs, the response code system, chapter and column names)
- `spec-revision.en.md`: following specification changes (the 2 entry points for revision, determining the documents to revise from the dependencies, review strength, propagating changes, referring instead of copying)
- `.claude/skills/documenting-requirements/templates/`: requirements templates (feature: `requirements.md`, common: `requirements-common.md`)
- `.claude/skills/documenting-tech-specs/templates/`: technical spec templates (feature: `tech-design.md` / `test-plan.md`, layered: `api-design.md` / `screen-design.md` / `api-test-design.md` / `screen-test-design.md` / `test-design.md`, common: `architecture-common.md` / `table-definition-common.md` / `api-spec-common.md` / `design-common.md`)
- `.claude/skills/documenting-plans/templates/plan.md`: implementation plan template
- `../schema/.stdd.config.schema.json`: JSON Schema of the project settings
