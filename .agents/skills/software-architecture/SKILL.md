---
name: software-architecture
description: |-
  Software design guidelines based on Clean Architecture and DDD. Provides the Library-First approach, naming conventions, and anti-pattern avoidance.
when_to_use: |-
  Work related to "architecture", "software design", "Clean Architecture", "DDD", "domain-driven design", "refactoring", "code quality", "naming conventions", "separation of concerns", 「アーキテクチャ」「設計」「ドメイン駆動設計」「リファクタリング」「コード品質」「命名規則」「責務分離」.
allowed-tools: Read, Edit, Grep, Glob
---

# Software architecture

## Implementation patterns for the domain layer

> **The code in this section is one example, on the Next.js + Supabase + TypeScript stack.** The layer responsibilities of Clean Architecture /
> DDD (separating Entity / Repository / Service, swapping in mocks through an interface) are
> universal, stack-independent principles; adapt the syntax, generated file names, and handler types to your stack.
> The SSoT for the actual layer conventions is the common `ARCHITECTURE.md`.

Example data flow (4 layers):

```
DB types (database.types.ts) → Entity types (models/) → Service (service/) → Server Actions (app/*/actions.ts)
                                        ↓
                              Repository (repository/)
```

### 1. Entity layer (models/)

**Combining a type definition and a class**: define the structure with a type and implement business logic in a class.

```typescript
// domain/models/opportunity/index.ts

// Structure (type)
export type OpportunityEntity = {
  id: string;
  title: string;
  salary_min: number;
  salary_max: number | null;
  deleted_at: string | null;
};

// Logic (class)
export class Opportunity {
  public readonly id: string;
  public readonly salaryMin: number;
  public readonly deletedAt: string | null;

  constructor(entity: OpportunityEntity) {
    this.id = entity.id;
    this.salaryMin = entity.salary_min;
    this.deletedAt = entity.deleted_at;
  }

  isHighPay(): boolean {
    return this.salaryMin >= 1000000;
  }

  isDeleted(): boolean {
    return this.deletedAt !== null;
  }

  // Convert the Entity type to the UI type
  toJob(): Job {
    return {
      id: this.id,
      salary: `From JPY ${this.salaryMin.toLocaleString()}`,
      highPay: this.isHighPay(),
    };
  }
}
```

**Criterion**: use a class if business rules are involved; for a simple data structure, a type alone is enough.

### 2. Repository layer (repository/)

**Interface + implementation class**: makes it possible to swap in mocks in tests.

```typescript
// domain/repository/saved-agent/index.ts

export interface ISavedAgentRepository {
  create(userId: string, agentId: string): Promise<SavedAgent>;
  findByUserAndAgent(
    userId: string,
    agentId: string,
  ): Promise<SavedAgent | null>;
  softDeleteByUserAndAgent(
    userId: string,
    agentId: string,
  ): Promise<SavedAgent | null>;
  restore(userId: string, agentId: string): Promise<SavedAgent | null>;
}

export class SavedAgentRepository implements ISavedAgentRepository {
  private admin = createSupabaseAdmin();

  async create(userId: string, agentId: string): Promise<SavedAgent> {
    const { data, error } = await this.admin
      .from('saved_agents')
      .insert({ user_id: userId, agent_id: agentId })
      .select()
      .single();

    if (error?.code === '23505') {
      throw new Error('Already saved');
    }
    if (error) throw error;
    return SavedAgent.fromDatabase(data);
  }
}
```

**Standard performance optimizations**:

| Technique           | Example                                                                        |
| ------------------- | ------------------------------------------------------------------------------ |
| Avoid N+1           | Fetch in bulk, then join with a Map: `new Map(agents.map(a => [a.id, a]))` |
| Optimize counting   | `.select('*', { count: 'exact', head: true })` |
| Parallelize         | `Promise.all([countQuery, dataQuery])` |
| Soft delete         | Always add `.is('deleted_at', null)` |

### 3. Service layer (service/)

**The place for coordination between Repositories and for business logic.**

```typescript
// domain/service/saved-agent/index.ts
export class SavedAgentService {
  private repository: ISavedAgentRepository;

  constructor(repo?: ISavedAgentRepository) {
    this.repository = repo || new SavedAgentRepository();
  }

  async toggle(userId: string, agentId: string): Promise<{ isSaved: boolean }> {
    const existing = await this.repository.findByUserAndAgent(userId, agentId);

    if (existing && !existing.isDeleted()) {
      await this.repository.softDeleteByUserAndAgent(userId, agentId);
      return { isSaved: false };
    }

    if (existing && existing.isDeleted()) {
      await this.repository.restore(userId, agentId);
      return { isSaved: true };
    }

    await this.repository.create(userId, agentId);
    return { isSaved: true };
  }
}
```

**Deciding what the Service layer does**:

- No business logic: you may call the Repository directly (do not create an unnecessary delegation layer)
- Several Repositories need to work together: bring them together in a Service
- Type conversion (Entity → UI type): implement it in the Entity's own `toXxx()` method or in a Service

### 4. Application layer / handlers (e.g. Server Actions)

The handler layer that serves as the entry point from the UI. **Follow the framework's recommendation** (e.g. in Next.js,
prefer Server Actions over API routes). Use a uniform return format such as `{ success, error?, data? }`.

```typescript
// Example with Next.js Server Actions
// app/feature/actions.ts
'use server';

export async function approveCertification(id: string) {
  try {
    const certification = await certificationRepository.getById(id);
    if (!certification) {
      return { success: false, error: 'Certification not found' };
    }

    if (!certification.canApprove()) {
      return { success: false, error: 'Cannot be approved in its current state' };
    }

    const approved = certification.approve();
    await certificationRepository.update(approved);
    await sendApprovalNotification(certification.userId);

    return { success: true };
  } catch (error) {
    console.error('Approval error:', error);
    return { success: false, error: 'An error occurred during approval' };
  }
}
```

## Code style rules

### Basic principles

- **Early return**: return early with guard clauses to reduce nesting
- **Arrow functions**: prefer arrow functions over function declarations
- **Function length**: consider splitting above 50 lines
- **File length**: consider splitting above 200 lines
- **Nesting depth**: at most 3 levels

### Library-First approach

Custom code carries maintenance and testing costs, so if an existing library solves the problem, prefer it.

**When custom code is justified**:

- Domain-specific business logic
- Performance-critical processing
- Existing libraries do not meet the requirements

### Naming conventions

| Target            | Rule                               | Example                       |
| ----------------- | ---------------------------------- | ----------------------------- |
| Entity type       | `XxxEntity`                        | `UserEntity`, `ProjectEntity` |
| Repository        | `IXxxRepository` / `XxxRepository` | `IProjectRepository`          |
| Service           | `XxxService`                       | `OpportunityService`          |
| Handler function (e.g. Server Action) | camelCase + verb | `createProject`, `updateUser` |
| File / folder     | kebab-case                         | `saved-agent/index.ts`        |

**Names to avoid**: `utils`, `helpers`, `common`, `shared`, `misc`
→ Use domain-specific names: `SalaryFormatter`, `CertificationValidator`

### Anti-patterns

| Anti-pattern                 | Instead                                      |
| ---------------------------- | -------------------------------------------- |
| Collecting miscellaneous functions in `utils.ts` | Split into modules by domain |
| Business logic in a Repository | Move it to the Service layer |
| DB operations inside a UI component | Go through the application layer / handlers (e.g. Server Actions) |
| Abstracting with 1 place of use | Rule of Three: abstract once it is duplicated in 3 or more places |
| `as` type casts | Type annotations, `satisfies`, explicit mapping functions |
| `!` non-null assertions | Explicit check with `assert()` |

> For detailed coding conventions, see `.claude/docs/coding-conventions.md` (if it exists)

## Guidelines for design decisions

### Server-side vs client-side processing (e.g. Next.js server/client components)

> The following is one example for a framework with a server/client split (e.g. React Server Components in Next.js).
> Adapt it to the rendering model of your framework.

| Criterion        | Server side            | Client side                  |
| ---------------- | ---------------------- | ---------------------------- |
| Data fetching    | Can access the DB directly | Through handlers (e.g. Server Actions) |
| Interaction      | None                   | Forms, modals, state management |
| SEO              | Supported              | Not supported                |

**Principle (e.g. Next.js)**: server components by default. Use `'use client'` only when interaction is needed.

### Deciding where a responsibility belongs

```
Q1. Simple CRUD operation? → Repository
Q2. Logic across several Entities? → Service
Q3. Checking or converting the Entity's own state? → Method of the Entity (Model)
Q4. Entry point for a UI operation? → Application layer / handler (e.g. Server Action)
Q5. Calculation or formatting for display? → Component or Entity.toXxx()
```

## When NOT to Use This Skill

- **UI implementation only**: use the `implementing-ui` skill (when listed in `plugins` of `.stdd.config.yml`; e.g. `plugins/nextjs-supabase/skills/implementing-ui/`)
- **DB migrations**: use the `migrating-supabase` skill (same condition; e.g. `plugins/nextjs-supabase/skills/migrating-supabase/`)
- **Writing tests**: use the skill of the E2E plugin (same condition; e.g. `plugins/playwright/skills/e2e-testing/`)
