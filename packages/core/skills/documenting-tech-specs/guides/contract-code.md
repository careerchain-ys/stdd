# Writing and reviewing contract code

Contract code expresses in code the agreement that is decided before the implementation and that the implementation must satisfy (data shapes, inputs and outputs, preconditions, postconditions, invariants).
Schemas, types, OpenAPI, decision table data, the properties of property-based tests and the propositions of formal verification are examples. The thinking behind it is in methodology §3.5.

## Declaration

- The default is an annotation in the file. Write `@stdd-contract` anywhere in the file. The declaration follows the file when it is moved.
- With `traceability.contract` in `.stdd.config.yml` you can switch to declaring by glob (`declaration: "glob"`) or use both (`"both"`).
- Give contract code tied to a requirement an ID with the same annotation as the implementation (`@stdd UC-<feature>-NN`). `trace-audit.sh` counts it as a "contract" layer, separate from the implementation.

## Relation to design documents

- Design documents do not copy the content of contract code. They show its location with a `` **SSoT**: `<path>` `` line and write only the policy and intent.
- Generate the listings of table definitions and API specifications from the contract code and commit them. Detect drift from the code in the project's CI.
- `trace-audit.sh` reports it as a gap when the file named on a `**SSoT**:` line does not exist.

## Review aspects

Review contract code as a Spec. tech-specs-reviewer checks the following.

- [ ] Each row of the decision tables (acceptance criterion ID) is reflected in the contract code and the tests
- [ ] The properties of the property-based tests match the invariants written in natural language in the requirements
- [ ] The contract code does not decide behavior that is not in the requirements (business rules, combinations). If it does, fix the requirements first
- [ ] The design documents do not copy the content of the contract code, and show its location with a `**SSoT**:` line
