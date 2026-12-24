# How to derive screens from use cases

Steps for deriving the screens to make into WF from the use cases (behavior + acceptance criteria) in REQUIREMENTS.md.

## 1. Assign the use case behavior (steps) to "screens"

Read the behavior (steps) of each use case and divide screens by **the unit in which the user sees / operates something**.

Example (a use case of list → detail → application):

| Behavior step | Screen |
| -------------- | ---- |
| Search and filter the list | List screen (search conditions + result table/cards) |
| Select 1 item and view its details | Detail screen |
| Fill in and submit the application form | Application form (modal or dedicated screen) |
| Confirm that submission is complete | Completion screen / toast |

- One use case can span multiple screens, and multiple use cases can share 1 screen.
- To avoid duplication, **go through all use cases and build the set of screens first**, and then make the WF.

## 2. Decide the "states" of each screen

For P0 / P1 use cases, make WF for the states that appear in the "on error (IF)" and "empty / boundary (WHERE)" parts of the acceptance criteria (EARS).

| State | Whether to make it | Example classes |
| ---- | ---------- | -------- |
| Normal (with data) | Required | `wf-table` / `wf-grid` / `wf-card` |
| Empty (0 items / nothing registered) | Required for lists and dashboards | `wf-empty` |
| Error (invalid input, fetch failure) | Required for forms and main operations | `wf-error` / `wf-empty` (fetch failure message) |
| Loading | Optional (a note can substitute if needed) | State "loading skeleton" with `wf-note` |

Make state variations separate files (e.g. `list.html`, `list-empty.html`), or show them together in 1 screen with notes (`wf-note`).

## 3. Choose a layout pattern

| Screen type | Skeleton |
| ---------- | ---- |
| toC list (search + cards) | `wf-header` → `wf-main` (`wf-search` + `wf-grid` + `wf-pagination`) |
| toB admin list (search + table) | `wf-header` → `wf-body` (`wf-sidebar` + `wf-main`: `wf-search` + `wf-toolbar` + `wf-table` + `wf-pagination`) |
| Form / detail editing | `wf-form(--2col)` + `wf-field` + `wf-button--primary` in the footer |
| Status management (kanban) | `wf-kanban--3` + `wf-kanban__col` + `wf-card` |
| Confirmation / application dialog | `wf-modal` (`wf-modal__head/body/foot`) |

## 4. Take text from the screen items in TECH_DESIGN.md / REQUIREMENTS.md

- The source for form item names, required/optional and options is the screen items section of `TECH_DESIGN.md` (with `docs.lineup: layered`, the screen items and the text and state catalog of `SCREEN_DESIGN.md`; if the screen feature has one). Otherwise, take them from the display elements in REQUIREMENTS.md.
- Take button text, tab names and empty-state messages from the use cases (behavior / acceptance criteria) in REQUIREMENTS.md.
- **Do not add things from imagination.** If you add items or buttons to the WF that are not in the Spec, the WF overrides the Spec and breaks the SSoT. When you want to add something, update REQUIREMENTS.md first.

## 5. Finish by arranging the index and the REQUIREMENTS link

- List all screens and all states in `index.html`.
- Point to `./wireframes/index.html` from "2.4 UI/UX and screens" in REQUIREMENTS.md, and also keep the key points of each screen (title, main buttons, display elements) as text (for readers who cannot open HTML and for diff reviews).
