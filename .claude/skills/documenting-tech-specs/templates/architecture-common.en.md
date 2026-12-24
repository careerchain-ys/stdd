# ARCHITECTURE.md template (common)

**Purpose**: The SSoT that gives a system overview of the whole project. It is the common-level technical design in STDD, one level above each feature's `TECH_DESIGN.md` (whole system = ARCHITECTURE / per feature = TECH_DESIGN).

**Location**: `docs/common/ARCHITECTURE.md` (follows `docs.layout.common_architecture` in `.stdd.config.yml`)

## Chapter outline

Everything is gathered under "System overview", fixing in one place the cross-cutting technical context that multiple features rely on.
**The data model lives in [`TABLE_DEFINITION.md`](./table-definition-common.md) and the API specification in [`API_SPEC.md`](./api-spec-common.md)**; this document does not hold them.

| Section | Content | Applies |
| --- | --- | --- |
| 1.1 System structure | Overall structure, characteristics, repository structure, layer rules | Always |
| 1.2 Technology stack | Frontend / backend / testing / CI/CD | Always |
| 1.3 System integration | Main integrations, integration policy, external integrations | Always |
| 1.4 Data flow | One representative request flow (sequence diagram) | Always |
| 1.5 Security | Authentication and access control / communication / data protection | Always |
| 1.6 Infrastructure | Hosting / availability / operations and monitoring | Always |

**Do not include**:

- Data model (table and column definitions) → [`TABLE_DEFINITION.md`](./table-definition-common.md)
- API specification (endpoints, contract) → [`API_SPEC.md`](./api-spec-common.md)
- Per-feature logic design, screen items, test strategy → each feature's `TECH_DESIGN.md` / `TEST_PLAN.md`
- Implementation progress, history, background of changes (as the SSoT, keep only the current structure)

For the **purpose of the service, actors and business requirements**, refer to [`REQUIREMENTS.md`](./requirements-common.md) (common) at the same level.

## Using certainty markers

- Where the implementation or interviews do not give you certainty, place a **"To confirm" marker** (right after reverse engineering, during forward design, etc.). **Pair it with a hypothesis**, in the form `**⚠️To confirm** | hypothesis: ... / confirm: ...` (in tables and inline, `⚠️To confirm (hypothesis: ... / confirm: ...)`), and remove it once the user has settled whether it is right. For the SSoT of the syntax, see [documenting-requirements SKILL, "To confirm" marker](../../documenting-requirements/SKILL.md).
- To distinguish how reliable metrics or data are, add marks such as `[Exact]` (directly computable) / `[Approx.]` (proxy population or approximate metric).

## Template structure

Replace the placeholders with actual values and delete sections and diagrams you do not need. For a single-app setup, collapse the descriptions that assume multiple apps.

````markdown
# [Service name] architecture design

> **Role**: This document is the SSoT that gives a system overview of the whole of [Service name] (common-level technical design).
> For business requirements such as the purpose of the service and its actors, see [`REQUIREMENTS.md`](./REQUIREMENTS.md).
> For the data model see [`TABLE_DEFINITION.md`](./TABLE_DEFINITION.md), and for the API specification see [`API_SPEC.md`](./API_SPEC.md).
> For the technical design of each feature or screen, see `docs/<app>/<feature>/TECH_DESIGN.md`.
>
> **Last updated**: [yyyy-mm-dd] / **Base branch**: [main / develop, etc.]

---

## 1. System overview

### 1.1 System structure

(State concisely what this system is, its overall structure and its characteristics. Include one structure diagram)

**Overall structure**

- Frontend layer: [technology, rendering method, main screens]
- Backend layer: [newly built / existing one reused, where responsibilities are delegated]
- Data sources: [DB, main groups of tables]

```mermaid
flowchart TB
    subgraph Frontend["Frontend"]
        APP["[App]"]
    end
    subgraph Backend["Backend / data platform"]
        AUTH["[Authentication]"]
        DB[("[DB]")]
    end
    EXT["[External service]"]

    APP --> AUTH & DB
    APP --> EXT
```

**Characteristics**

- [Basic nature, such as read-only / with writes]
- [Data constraints and policy, such as how proxy metrics and approximations are handled]

**Repository structure / layer rules**

```
[repo]/
├── [app]/             # (role)
├── docs/              # Per-feature specs + project-wide documents (including this one)
└── .github/workflows/ # CI/CD
```

| Layer | Responsibility | Dependency direction |
| --- | --- | --- |
| UI / application layer | Display, input, guards | Depends only on lower layers |
| Service | Business logic | Depends on the Repository interface |
| Repository | Data access | DB |

(Dependencies go one way. Lower layers do not know about upper layers. Add project-specific rules, such as a ban on imports between apps)

### 1.2 Technology stack

**Frontend**

- [Framework / language / main libraries]

**Backend / data platform**

- [DB / authentication / data access method / access control]

**Testing**

- [Tools adopted for E2E / Integration / Unit]

**CI/CD and hosting**

- [Build and deployment automation / hosting provider]

### 1.3 System integration

**Main integrations**

1. [App] ⇔ [Integration target A]: [purpose, method]
2. [App] ⇔ [Integration target B]: [purpose, method]

**Integration policy**

- [Policy, such as whether to have a dedicated backend / integrate directly]

**External integrations**

- [Integrations with external systems. If there are none, "Not defined at this point"]

### 1.4 Data flow

(Show one representative request flow as a sequence diagram. Put feature-specific flows in each feature's TECH_DESIGN)

```mermaid
sequenceDiagram
    participant UI as UI
    participant App as Application layer
    participant Svc as Service
    participant Repo as Repository
    participant DB as DB

    UI->>App: Call
    App->>App: Authentication / input check
    App->>Svc: Execute
    Svc->>Repo: Business logic
    Repo->>DB: CRUD
    DB-->>Repo: rows
    Repo-->>Svc: Entity / Model
    Svc-->>App: Result
    App-->>UI: Response
```

### 1.5 Security

- **Authentication and access control**: [method, scope]
- **Session / token management**: [policy for storage, verification and revocation]
- **Communication**: [TLS, etc.]
- **Data protection**: [RLS, encryption, handling of confidential information]

### 1.6 Infrastructure

- **Hosting**: [where the frontend / backend are deployed]
- **Data and authentication platform**: [new / existing one reused, whether migration is needed]
- **Availability**: [uptime target, maintenance policy]
- **CI/CD, operations and monitoring**: [automation, monitoring, notifications]
- **Performance and scalability**: [concurrent connections, supported browsers, optimization policy]

---

## Appendix: related documents

- Common requirements: [`./REQUIREMENTS.md`](./REQUIREMENTS.md)
- Table definitions: [`./TABLE_DEFINITION.md`](./TABLE_DEFINITION.md)
- API specification: [`./API_SPEC.md`](./API_SPEC.md)
- Per-feature specs: `docs/<app>/<feature>/TECH_DESIGN.md`

Template version: 1.0
````

## What not to write here (division of responsibility)

- Purpose of the service, actors, business requirements → common [`REQUIREMENTS.md`](./requirements-common.md)
- Table and column definitions → common [`TABLE_DEFINITION.md`](./table-definition-common.md)
- API contract → common [`API_SPEC.md`](./api-spec-common.md)
- Feature-specific logic design, screen items, tests → each feature's `TECH_DESIGN.md` / `TEST_PLAN.md`
- Concrete implementation code of functions / methods. Do not include specific type definitions (data structures are in `TABLE_DEFINITION.md`, interfaces in `API_SPEC.md`)
- History, background, version (SSoT principle)

## Template history

The version in the latest row is the current version. When you change the template, raise the version by 0.1 and write the steps for bringing existing documents up to the new version.

| Version | Change | How to update existing documents |
| --- | --- | --- |
| 1.0 | Started version management (the content at this point is 1.0) | Add "Template version: 1.0" at the end of the document |
