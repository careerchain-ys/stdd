# SCREEN_DESIGN.md template (feature, frontend)

**Purpose**: Define the specification needed to implement a screen (screen items, validation, events, response handling, text) in enough detail that
an implementer can build the screen from this file alone. Used with `docs.lineup: layered`.

**Location**: `docs.layout.screen_design` in `.stdd.config.yml` (e.g. `docs/<feature>/SCREEN_DESIGN.md`). Do not create it for features without a screen.
When one feature has several screens, separate them within the same file with one `# UI-<feature>-NN` heading per screen.

**Division with the API**: For the response codes the screen receives, the source of truth for their conditions is [`API_DESIGN.md`](./api-design.md), and for their shape the common `API_SPEC.md`.
This document describes only how the screen behaves when it receives a code. For design standards (tokens, shared components), refer to the common `DESIGN.md`.

## Chapter outline

| Chapter | Content | Applies |
| --- | --- | --- |
| 1. Screen transitions | Transitions into and out of this screen | Always |
| 2. Screen items | Items, options and action buttons (with IDs) | Always |
| 3. UI logic | 3.1 Validation → 3.2 Events → 3.3 Response handling | Always |
| 4. Text and state catalog | Text for each combination of element and state | Always |

Chapter 2 describes only the structure of the screen (what is there); all behavior goes in chapter 3.

## Template structure

````markdown
# UI-<feature>-01: [Screen name]

> For requirements see [`REQUIREMENTS.md`](./REQUIREMENTS.md), for the meaning of the APIs called see [`API_DESIGN.md`](./API_DESIGN.md),
> and for the test design see [`SCREEN_TEST_DESIGN.md`](./SCREEN_TEST_DESIGN.md).

| Item | Value |
| --- | --- |
| Screen ID | UI-<feature>-01 |
| Route | `/orders/new` (`—` for screens without a route, such as modals) |
| Use cases | UC-<feature>-01, UC-<feature>-02 |
| Wireframe | [Screen](./wireframes/[screen].html) |

## 1. Screen transitions

```mermaid
flowchart LR
    UI-<feature>-01 -->|Saved successfully| UI-<feature>-02
    UI-<feature>-01 -->|Cancel| List
```

## 2. Screen items

| Item ID | Label | Component | Type | Validation | Enabled when | Visible when | Initial value | Data source | Notes |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| I-01 | `[Label]` | TextInput | string | VA-01 | Always enabled | Always | Empty | `getOrder` → `order.name` | |
| I-02 | `[Label]` | Select | enum | – | Disabled when [condition] | Visible only with [permission] | Not selected | `getOrder` → `order.status` | Options are S-01 to S-02 |

**Options**

| ID | Label | Value | Notes |
| --- | --- | --- | --- |
| S-01 | `[Display label]` | `draft` | |
| S-02 | `[Display label]` | `submitted` | |

**Action buttons**

| ID | Label | Visible when | Enabled when | Action |
| --- | --- | --- | --- | --- |
| B-01 | `[Save]` | Always | Validation passes | EV-02 (`createOrder`) |
| B-02 | (icon only) | Editing | Always | EV-03 |

## 3. UI logic

### 3.1 Validation

| ID | Rule | Notes |
| --- | --- | --- |
| VA-01 | Required (not empty after trimming leading and trailing whitespace) | When it is evaluated and how the screen reacts are in EV-01. The same check on the server is BR-<feature>-02 |

### 3.2 Events

| ID | Trigger | Operation called | Screen behavior |
| --- | --- | --- | --- |
| EV-01 | Input to I-01 | – | - Evaluate VA-01 and update whether B-01 is enabled |
| EV-02 | B-01 pressed | `createOrder` | - Enter the submitting state (disable B-01)<br>- Call `createOrder` (response in 3.3) |
| EV-03 | B-02 pressed | – | - [On-screen behavior that calls no API] |

**List** [only for screens with a list]: sort order, paging, filtering, and what is shown for 0 items

### 3.3 Response handling

#### `createOrder`

| ID | Event | Response code | Screen behavior | Notes |
| --- | --- | --- | --- | --- |
| RS-01 | EV-02 | `XXX-0001` | - Go to UI-<feature>-02<br>- Show a success toast | Text is in 4 |
| RS-02 | EV-02 | `XXX-0002` | - [How to present an already created target that was returned] | Each kind of success result gets its own row |
| RS-03 | EV-02 | `XXX-1001` | - Show the reason inside the form<br>- Keep the input | Text is in 4 |
| RS-04 | EV-02 | `XXX-1800` | - Follow the common default (`VALIDATION_ERROR`) | Common error handling |
| RS-05 | EV-02 | `XXX-9001` | - [How the permission error is shown] | |
| RS-06 | EV-02 | Other codes in the `9` band / `NETWORK_ERROR` | - Follow the common default<br>- Leave the submitting state and keep the input | Common error handling |

## 4. Text and state catalog

| Element | State | Text | Notes |
| --- | --- | --- | --- |
| List | Empty (0 items) | `[Text]` | [Next step offered to the user] |
| List | Loading | – | [5 skeleton rows / spinner in the center of the list] |
| List | Column headings | `[Heading]` / `[Heading]` / (action column) none | |
| B-01 | Submitting | `[Text]` | |
| Whole screen (toast) | Success | `[Text]` | [Disappears after 3 seconds / does not disappear] |
| I-01 | Validation error (VA-01) | `[Text]` | Shown inline |
| I-02 | All values | `[Display label for draft]` / `[Display label for submitted]` | Values map one-to-one to the allowed values in API_SPEC |
| I-02 | Not selected | `[Text]` | Shown as the placeholder |
| I-03 | Optional input | `(optional)` | Shown next to the label |
| I-04 | No value | `—` | |
| I-05 | Display format | `YYYY/MM/DD HH:mm` | |

Template version: 1.0
````

## Notation rules

- **Give every displayed item an ID** (items `I-NN`, options `S-NN`, action buttons `B-NN`). This includes display-only items.
- **Write the data source as "operation name → field path".** Do not point directly at table columns (in a setup that reads the database without going through an API,
  write the column in `TABLE_DEFINITION.md`).
- **In 3.1 Validation, write only the rules the screen checks before submitting.** Do not write constraints checked only on the server; how a rejection looks is
  handled by the `VALIDATION_ERROR` row in 3.3. When a rule is evaluated and how the screen reacts go in 3.2, and the text shown on violation goes in 4.
- **In the screen behavior of 3.2 Events, write only changes that happen without waiting for a response.** For events that call an API, fill in "Operation called" and
  put the behavior after the response in 3.3. Use a bullet list when there are several steps.
- **In 3.3 Response handling, create one `#### operation name` section per operation and handle every code that operation can return.**
  - Handle each kind of success result (0 items, already created target returned, update with identical values, partial success) in its own row.
  - Codes with the same behavior and text may share one row. Common codes without their own row are handled by a summary row per band.
  - Give a common code its own row only when its behavior differs from the default ([Response code system §4](../guides/response-codes.md)), and write the reason in Notes.
  - Number `RS-NN` sequentially across all of 3.3 (one row can handle several codes, so an ID separate from the code is needed). Do not add an HTTP column.
  - In Screen behavior, write observable behavior that a test can check as is (transitions, display, focus, keeping input).
- **In 4 Text and state catalog, put the element (button, input, list, whole screen, etc.) in the Element column and the separate situation in the State column.** Put only the displayed string in the Text column
  and any supplement in Notes. The following have rows in 4 (without a row, the implementation ends up deciding the text):
  1. The display labels of all values, for items that display options
  2. The text shown on violation of every validation (including exceeding an upper limit)
  3. The initial value of selection inputs, and how "not selected" looks
  4. Table column headings (if there is none, write "none")
  5. How optional input is indicated (next to the label / placeholder / nothing shown)
  6. The time until a toast disappears (or that it does not disappear)
  7. The extent of the loading display (number of skeleton rows, position of the spinner)
  8. The fallback display when unset, when there are 0 items, and when fetching fails
  9. Display formats for dates, times and numbers
  10. How several values are laid out in one element (down to the separator)
  11. What is shown when a value is null or empty
- **Write an ID where an ID is expected.** Do not replace it with a reference such as "same as above".

## Writing criteria checklist

```
□ The table at the top (Screen ID, Route, Use cases, Wireframe) is filled in
□ Every displayed item, option and action button is in chapter 2 with an ID
□ Differences in visibility and enabled state by permission appear in chapter 2
□ Every operation this screen calls appears either in Data source in chapter 2 or in "Operation called" in 3.2
□ 3.1 contains only rules the screen checks
□ Events in 3.2 that call an API have "Operation called", and behavior after the response is gathered in 3.3
□ 3.3 is divided into one section per operation, and every code each operation can return is handled by its own row or a summary row
□ Each kind of success result is handled in its own row (the row for 0 items corresponds to "Empty (0 items)" in 4)
□ 4 satisfies the 11 coverage conditions
□ There is no description of history or implementation status (SSoT principle)
□ "Template version: X.Y" is at the end, and that version is in this template's history
```

## What not to write here (division of responsibility)

- Conditions for codes, evaluation of business rules → `API_DESIGN.md`
- Schemas, allowed values → common `API_SPEC.md`
- Design standards, shared components → common `DESIGN.md`
- Test coverage → `SCREEN_TEST_DESIGN.md`, `TEST_DESIGN.md`
- Use cases, acceptance criteria → `REQUIREMENTS.md`

## Template history

The version in the latest row is the current version. When you change the template, raise the version by 0.1 and write the steps for bringing existing documents up to the new version.

| Version | Change | How to update existing documents |
| --- | --- | --- |
| 1.0 | Initial version | — |
