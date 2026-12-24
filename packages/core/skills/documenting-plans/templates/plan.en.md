# PLAN document template

**Purpose**: Manage the implementation tasks of each session and make the work plan clear

**Location**: `docs/<app>/<feature-path>/plans/[yyyy-mm-dd].md`

## Template structure

````markdown
# PLAN: [Feature name] - [Date]

## Implementation scope

**Target**: Which part of REQUIREMENTS.md / TECH_DESIGN.md to implement. **List the target use cases by ID** (e.g. `UC-<feature>-01`, `UC-<feature>-03`, `FL-<feature>-01`).

- [ ] P0: Critical Paths (list the target IDs)
- [ ] P1: Important (list the target IDs)
- [ ] P2: Nice to Have (list the target IDs)

**Excluded**: What will not be implemented in this session

---

## Task list

### 1. Write tests (Red)

> Tag the title of each test with the target ID (e.g. `describe('[UC-<feature>-01] …')`). This is the "test link" for the traceability audit.

**Unit Test**:
- [ ] `lib/validation/<schema>/index.test.ts` - Validation tests (N tests)

**Integration Test**:
- [ ] `components/<feature>/<Component>/index.test.tsx` - Component tests (N tests)

**E2E Test (P0 only)**:
- [ ] `e2e/tests/<app>/<feature>.spec.ts` - E2E tests (N tests)

### 2. Implement (Green)

> Optionally add a `@stdd <target ID>` annotation comment to implementation files so that the implementation can be located (required when `traceability.require_impl_annotation: true`).

**Implementation for the unit tests**:
- [ ] `lib/validation/<schema>/index.ts` - Validation schema

**Implementation for the integration tests**:
- [ ] `actions/<feature>-actions/index.ts` - Server Actions
- [ ] `components/<feature>/<Component>/index.tsx` - Component

**Implementation for the E2E tests**:
- [ ] `app/<feature>/page.tsx` - Page

### 3. Run tests and verify

- [ ] Unit tests pass
- [ ] Integration tests pass
- [ ] E2E tests pass
- [ ] Type check passes with `commands.typecheck` (`.stdd.config.yml`)
- [ ] The traceability audit (`.claude/hooks/trace-audit.sh`) shows no gaps for the target IDs

---

## File structure

The files to create or change in this session.

> The file structure below is an example for a Next.js + TypeScript stack. Adapt the placement of `app/`, `actions/`, `domain/`, etc.
> and the file names to the layer conventions of your stack (common `ARCHITECTURE.md`).

```
<app>/
├── app/
│   └── <feature>/
│       └── page.tsx                    # Page component (new / modified)
├── components/
│   └── <feature>/
│       ├── <Component>/
│       │   ├── index.tsx               # Component (new / modified)
│       │   └── index.test.tsx          # Integration test
├── lib/
│   └── validation/
│       └── <schema>/
│           ├── index.ts                # Validation schema (e.g. Zod)
│           └── index.test.ts           # Unit test
├── actions/
│   └── <feature>-actions/
│       ├── index.ts                    # Server Actions
│       └── index.test.ts               # Server Actions tests
└── domain/
    ├── models/
    │   └── <entity>.ts                 # Entity definition
    ├── repository/
    │   └── <entity>.ts                 # Repository
    └── services/
        └── <entity>Service.ts          # Service
```

**Legend**:
- `(new)`: A file to create
- `(modified)`: An existing file to modify
- `(unchanged)`: No change (reference only)

### Implementation details

Describe the implementation details of each file.

- **UI / screen layer**: Why the rendering strategy was chosen (e.g. server or client component)
- **Application layer / handlers**: Overview of the process flow (e.g. Server Actions)
- **Validation**: Main validation rules
- **Domain layer**: Division of roles among Entity/Repository/Service (if used)

---

## Implementation notes

Record the points to watch in the implementation that you learned during the session.

### Authentication and sessions

- (Example) The `/set-password` page works only on the redirect after authentication by the authentication service
- (Example) The session is not kept after a reload or browser restart

### Error handling

- (Example) Error display: the title "Authentication error" and a specific message
- (Example) User recovery: provide a path to restart the flow from the beginning

### External service integration

- (Example) Sending email through an email delivery service
- (Example) Token verification flow of the authentication service

---

## Remarks

Record the issues that came up and the decisions made during the session.

- (Example) Changed the implementation approach for XX to YY
- (Example) Items to hand over to the next session

---

## Known limitations

Current limitations and Out of Scope items.

- (Example) Password reset: not implemented (Out of Scope)
- (Example) Session invalidation: immediate invalidation is not possible because of the JWT strategy (up to 24 hours)
````

## Key points

### About the File structure section

**Purpose**: Make clear which files this session touches (do not write this in TECH_DESIGN.md)

- Make clear which files to create or change
- State the role of each file and its corresponding tests
- Use the legend to distinguish "new", "modified" and "unchanged"

### About the Implementation details section

**Purpose**: Describe the implementation approach of each file concisely

- Do not include code examples
- Describe the overview of the process flow and the key design decisions
- For details, refer to the implementation file itself

### About the Implementation notes section

**Purpose**: Record the technical points to watch that you learned during implementation

- Authentication and session constraints
- Error handling approach
- How external services are integrated

**Note**: Do not include code examples. For code details, refer to the implementation file itself.

### About the Known limitations section

**Purpose**: State the current limitations and out-of-scope items

- If this overlaps with "Out of scope" in REQUIREMENTS.md, you may refer to REQUIREMENTS.md instead
- Record new limitations found during the session here, then reflect them in REQUIREMENTS.md as needed
