# DESIGN.md template (common, optional)

**Purpose**: The SSoT that defines the project's design standards (design tokens, component rules, layout principles). Referred to by the implementation, wireframes and screen items of features with a UI.

**Location**: `docs/common/DESIGN.md` (follows `docs.layout.common_design` in `.stdd.config.yml`)

**When to create it** (optional; consider creating it in the following cases):

- Multiple screens share consistent UI tokens / components
- You standardize on the basis of an existing design system (e.g. getdesign)

## Chapter outline

| Chapter | Content |
| --- | --- |
| 1. Design principles | Tone and manner, accessibility policy |
| 2. Design tokens | Color / typography / spacing / corner radius and shadow |
| 3. Component rules | Common specifications for buttons / forms / tables / charts, etc. |
| 4. Layout principles | Grid / breakpoints / whitespace |

## Template structure

````markdown
# [Service name] design standards

> The SSoT referred to by the implementation and wireframes of features with a UI.
> Base design system: [getdesign(apple) / in-house, etc.]

## 1. Design principles

- [Policy for tone and manner / consistency / accessibility]

## 2. Design tokens

| Kind | Token | Value |
| --- | --- | --- |
| Color | `color.primary` | #... |
| Typography | `font.body` | ... |
| Spacing | `space.md` | 16px |

## 3. Component rules

- **Buttons**: [kinds, states, sizes]
- **Forms**: [input, display of validation]
- **Tables / charts**: [common rendering policy]

## 4. Layout principles

- **Grid / breakpoints**: ...
- **Whitespace / hierarchy**: ...

Template version: 1.0
````

## What not to write here (division of responsibility)

- Items and validation of each screen → each feature's `TECH_DESIGN.md` (Screen items)
- Implementation code (CSS / component implementation) → the implementation
- History, background, version (SSoT principle)

## Template history

The version in the latest row is the current version. When you change the template, raise the version by 0.1 and write the steps for bringing existing documents up to the new version.

| Version | Change | How to update existing documents |
| --- | --- | --- |
| 1.0 | Started version management (the content at this point is 1.0) | Add "Template version: 1.0" at the end of the document |
