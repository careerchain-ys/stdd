---
name: generating-wireframes
description: |-
  Generates low-fidelity HTML wireframes from the use cases (behavior + acceptance criteria) in REQUIREMENTS.md. Uses plain, stack-independent HTML (CSS embedded in each HTML file with `<style>`, self-contained) to visualize screen layout, information design and main text (titles / buttons / item labels) for building agreement.
when_to_use: |-
  When working on wireframes: "wireframe", "WF", "screen design", "what the screen will look like", "before a mockup", "turn the UI/UX design into HTML", "create the screens in REQUIREMENTS", 「ワイヤーフレーム」「画面設計」「画面イメージ」「モックの前段」「UI/UX デザインのHTML化」「REQUIREMENTS の画面を作る」.
allowed-tools: Read, Write, Edit, Glob, Grep
---

# Generating wireframes

Generate low-fidelity HTML wireframes (WF) from the **use cases** (behavior + acceptance criteria) and **screen elements** in REQUIREMENTS.md. The WF are the substance of the "2.4 UI/UX and screens" section of REQUIREMENTS.md, and stakeholders use them to agree on screen structure, transitions and main text.

## What to make / what not to make

| Make | Do not make |
| ---- | -------- |
| Screen layout (header / sidebar / search / list / form / cards / kanban, etc.) | Final visual design (brand colors, final spacing values, typography) |
| Main text (screen titles, button text, item labels, tab names) with **real values** | Pixel-perfect mockups |
| State variations (normal / empty / error) | Real data, real API integration, JS behavior |
| Outline of responsive behavior (1 column on mobile → expanded on desktop) | Detailed animations and transitions |

⚠️ **Low fidelity, but real text.** Do not stop at dummies such as `[Button]`; put in the agreed real text such as "Search", "Create new", "Save" and "Cancel". Do not add color or decoration (so as not to constrain the freedom of implementation, and to stay brand-neutral as a public asset).

## Location rules

```
docs/<app>/<feature_path>/wireframes/
├── index.html           … Screen list (table of contents)
├── <screen-1>.html      … WF for each screen (state variations as <screen>-empty.html etc.)
└── <screen-2>.html
```

- Each HTML file is **self-contained**. **Embed** the CSS of the design system **directly** in `<head>` with `<style>`. **Do not create a separate CSS file (such as wireframe.css).**
- `<app>` / `<feature_path>` match the hierarchy of REQUIREMENTS.md (follow `docs.layout.wireframes` in `.stdd.config.yml` if it is set; otherwise use the fixed convention above).
- From REQUIREMENTS.md, point to `./wireframes/index.html` with a **relative link**.

## Generation steps

### 1. Read the input

- The target `REQUIREMENTS.md` (use cases: behavior + acceptance criteria, display elements)
- The screen items section of `TECH_DESIGN.md` (if the screen feature has one; this is the source for form item names, options, required/optional, and screen states [normal / empty / loading / error])
- Hand-drawn sketches, photos of whiteboards, images of existing screens (if there are any, read the images directly. Where they differ from REQUIREMENTS.md, check with the user before reflecting them in the WF)
- WF of existing similar screens (Glob `docs/**/wireframes/` and follow their text and structure)

### 2. Identify the screens

Work out "on which screen does this happen" for each step of the use case behavior, and make a list of screens. One use case may span multiple screens, and multiple use cases may share 1 screen. For each screen, decide the **states** it needs (normal / empty / error / loading). For details, see [guides/from-requirements.md](guides/from-requirements.md).

### 3. Copy the template and assemble

1. Copy `templates/screen.html` for each screen. This template already has the **`<style>` of the design system embedded** in `<head>` (= the design system itself). Assemble `<body>` from the components (`wf-*` in the table below).
2. Copy `templates/index.html` and list links to all screens with a 1-line description each.
3. Put the actual "screen name / state name" in `<title>` and `.wf-screen-label` of each screen.
4. Keep the content of the `<style>` block identical across screens (to change the design system, update the `<style>` of all screens together). Do not create a separate CSS file.

### 4. Update "2.4 UI/UX and screens" in REQUIREMENTS.md

Do not put in ASCII art. Write the following instead (the template follows the REQUIREMENTS template of `documenting-requirements`):

- A link to `./wireframes/index.html` (wireframe list)
- For each screen: screen name, main operations (button text), key points of the display elements
- A display element table / descriptions of the empty and error states

### 5. Self-check

- [ ] The screens for all P0 / P1 use cases have been made into WF
- [ ] Each screen has **real text** for titles, buttons and labels (no dummy `[...]` remains)
- [ ] There are WF for the empty state and the main error states
- [ ] The layout does not break at mobile width (previewed with `wf-page--mobile`, or structured so that it logically becomes 1 column)
- [ ] All screens can be reached from `index.html`
- [ ] Each HTML file is self-contained (embedded `<style>`, no reference to external CSS files)
- [ ] No brand colors or specific decoration have been brought in (kept grayscale)

## Component quick reference (classes in the embedded `<style>`)

| Use | Classes |
| ---- | ------ |
| Page frame | `wf-page` (mobile frame: `wf-page--mobile`) |
| Global header | `wf-header` / `wf-header__logo` / `wf-header__nav` / `wf-header__spacer` |
| Body layout | `wf-body` / `wf-sidebar` / `wf-sidebar__item(--active)` / `wf-main` |
| Headings | `wf-breadcrumb` / `wf-title` / `wf-subtitle` / `wf-tabs` / `wf-tabs__item(--active)` |
| Toolbar | `wf-toolbar` / `wf-toolbar__spacer` / `wf-count` |
| Search / filter | `wf-search` / `wf-search__head` / `wf-search__body` / `wf-search__actions` |
| Form | `wf-form(--2col)` / `wf-field(--full)` / `wf-label(--required)` / `wf-input` / `wf-select` / `wf-textarea` / `wf-help` / `wf-error` |
| Buttons | `wf-button` / `wf-button--primary` / `wf-button--ghost` / `wf-button--sm` |
| Table | `wf-table-wrap` / `wf-table` / `wf-td--muted` |
| Cards / grid | `wf-grid(--2/--3)` / `wf-card` / `wf-card__title` / `wf-card__meta` |
| Kanban | `wf-kanban(--3)` / `wf-kanban__col` / `wf-kanban__head` |
| Tag / image / avatar | `wf-tag` / `wf-img` / `wf-avatar` |
| Pagination | `wf-pagination` / `wf-pagination__item(--active)` |
| Empty / error | `wf-empty` |
| Modal | `wf-modal` / `wf-modal__head` / `wf-modal__body` / `wf-modal__foot` |
| Notes / utilities | `wf-note` / `wf-row` / `wf-stack` / `wf-muted` / `wf-mt` |

For working examples, see [examples/](examples/) (toC list / form, toB admin list / form).

## Place in the STDD flow

```
REQUIREMENTS.md (use cases)
  └─ Wireframe generation (this skill) ── becomes the substance of "2.4 UI/UX and screens"
       └─ TECH_DESIGN.md → tests → implementation
```

- WF are **part of the Spec**. Use them for stakeholder agreement before implementation (capturing real screens in Figma etc. is a separate phase **after** implementation; do not confuse the two).
- When the specification changes, follow the SSoT principle and update in the order REQUIREMENTS.md → WF (do not fix only the WF first).

## When NOT to Use This Skill

- Features without a UI (batch, API only, internal logic)
- Minor changes to only the text or logic of an existing screen (the screen structure does not change)
- Capturing real screens after implementation (that is a separate phase)

## Reference files

- [templates/screen.html](templates/screen.html) — Screen template (with the `<style>` of the generic design system embedded in `<head>` = the design system itself)
- [templates/index.html](templates/index.html) — Screen list template
- [guides/from-requirements.md](guides/from-requirements.md) — How to derive screens from use cases
- [examples/](examples/) — toC / toB sample WF
- Related: [documenting-requirements](../documenting-requirements/SKILL.md) (REQUIREMENTS template)
