---
name: kaizen
description: |-
  Development principles for continuous improvement and avoiding over-engineering. Provides Poka-Yoke (error prevention), YAGNI, the Rule of Three, and incremental refactoring.
when_to_use: |-
  Work related to "refactoring", "improvement", "over-engineering", "YAGNI", "keep it simple", "error prevention", "code quality", "design improvement", "incremental improvement", 「リファクタリング」「改善」「過剰設計」「シンプル」「エラー防止」「コード品質」「設計改善」「段階的改善」.
allowed-tools: Read, Edit, Grep, Glob
---

# Kaizen: continuous improvement

Improve in small steps, continuously. Prevent errors at design time. Follow proven patterns. Build only what is needed.

**Core idea**: many small improvements achieve more than one big all-or-nothing change.

## When to apply

- Implementing and refactoring code
- Architecture and design decisions
- Designing error handling and validation

## The 4 pillars

### 1. Continuous improvement (Kaizen)

Small, frequent improvements compound into large results.

**Proceed in steps**:
- Make the smallest change that improves quality
- One improvement at a time
- Verify each change before moving on

**Improve what you were asked to work on**:
- Along with the change, fix outdated comments in the places you change and remove code that the change leaves unused
- List problems found outside the scope at the end of the report without touching them

**Refine iteratively**:
1. First make it work
2. Then make it clear
3. Finally make it efficient
4. Do not do all 3 at once

**In practice**: when implementing a feature, start with the simplest version. When refactoring, fix one code smell at a time and commit after each improvement. Keep the tests passing at all times.

### 2. Poka-Yoke (error prevention)

Design systems that prevent errors at compile time and design time, not at run time.

**Make errors impossible**:
- Catch mistakes with the type system
- Make invalid states unrepresentable (discriminated unions)
- Detect errors early (during development, not in production)

**Layers of defense**:
1. **Type system** (compile time) - use union types instead of String
2. **Validation** (run time, early) - validate once at the boundary and the inside is safe
3. **Guard clauses** (preconditions) - state preconditions with early returns
4. **Error boundaries** (graceful degradation)

**In practice**:
- Designing APIs: constrain input with types and make invalid states unrepresentable
- Handling errors: validate at system boundaries, check preconditions with guard clauses, fail with clear messages
- Managing configuration: prefer required over optional, validate all settings at startup

### 3. Standardized work

Follow existing patterns. Document what works. Make good practices easy to follow.

**Consistency beats cleverness**:
- Follow the existing patterns of the codebase
- Do not reinvent solutions to solved problems
- Introduce a new pattern only if it is a significant improvement

**Automate the standards**:
- Enforce style with a linter
- Enforce contracts with type checking
- Verify behavior with tests
- Enforce quality gates with CI/CD

**In practice**:
- Before adding a new pattern: search the codebase for solutions to similar problems and check the conventions in AGENTS.md / CLAUDE.md
- When writing code: match the existing file structure, naming conventions, and error handling patterns

### 4. Just-In-Time (JIT)

Build only what is needed now. No more, no less.

**YAGNI (You Aren't Gonna Need It)**:
- Implement only the current requirements
- No "just in case" features
- No "we might need it someday" code
- Delete speculative code

**The simplest thing that works**:
- Start with the direct solution
- Add complexity only when it becomes necessary
- Refactor when requirements change

**When to abstract (Rule of Three)**:
- Abstract once the same pattern appears in 3 or more places
- Duplication is better than the wrong abstraction
- Refactor once the pattern is clear

**In practice**:
- Implementing: solve the problem in front of you and resist "what if" thinking
- Optimizing: measure first, then optimize
- Abstracting: wait for 3 or more similar cases

## Red flags

| Pillar | Red flag |
|---|---------|
| Continuous improvement | "I'll refactor it later" (it never happens) |
| Poka-Yoke | "Users just need to be careful" |
| Standardization | "I want to do it my way" |
| JIT | "We might need it someday" |

## Code examples

See [references/code-examples.md](references/code-examples.md) for detailed code examples:
- Incremental refactoring
- Preventing errors with the type system
- Over-engineering vs appropriate design
