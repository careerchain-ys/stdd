# Checklists by phase

When finishing each phase of [SKILL.md](../SKILL.md), check the matching section for gaps.

## After code reading

```
□ Read the page/screen components
□ Read the client/UI components
□ Read the validation definitions (e.g. Zod schema)
□ Read the handler/business logic layer (e.g. Server Actions)
□ Read the domain layer (e.g. models, repository, service)
□ Checked the related tables in the generated DB type definitions (e.g. Supabase database.types.ts)
□ Checked the seed data
```

## When creating REQUIREMENTS.md

```
□ Copied button labels and link text from the implementation's view/template (e.g. JSX)
□ Copied form field names from the implementation's label elements (e.g. <label> / aria-label)
□ Copied error messages from the messages in the validation definitions (e.g. Zod message)
□ Wrote the actual paths of the routing/redirects (e.g. router.push / redirect) for screen transitions
□ Gave every use case a Priority (P0/P1/P2) + behavior (steps) + acceptance criteria (EARS)
□ Placed "To confirm" markers on items that cannot be read from the implementation (business goals, Priority, etc.)
```

## When capturing the UI → creating Figma

Use [Figma capture guide "Checklists"](figma-capture.md) (covers each stage: capture plan, capture, Figma creation, REQUIREMENTS.md entries, screenshot deletion).

## When creating TECH_DESIGN.md

```
□ Copied type definitions accurately from the domain model (e.g. under domain/models)
□ Copied validation rules accurately from the validation definitions (e.g. Zod schema schema.ts)
□ Wrote out the logic design (input → validation → logic → persistence → output) from the implementation
□ Refers to the common TABLE_DEFINITION.md / API_SPEC.md for the data model/ER/API (no duplicates in TECH_DESIGN)
□ For a feature with screens, wrote the Screen items section
□ Checked that there are no implementation or code examples (except type definitions and I/F)
```

## When creating TEST_PLAN.md

```
□ Wrote the test strategy (test mapping by use case)
```

## When writing tests

```
□ Took E2E test locators from the text of the implementation's view/template (e.g. JSX)
□ Checked the contents of the seed files for test data
□ Covered all test cases in the test strategy of TEST_PLAN.md
□ Ran the tests and all passed
```

## Final check

```
□ Ran /verifying-consistency
□ Fixed all mismatches found (by aligning the spec with the implementation)
□ The TypeScript type check (`commands.typecheck` in `.stdd.config.yml`) is clean
```
