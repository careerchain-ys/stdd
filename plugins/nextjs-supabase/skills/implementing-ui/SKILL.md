---
name: implementing-ui
description: |-
  Comprehensive guidelines for UI implementation. Provides admin screen patterns, form implementation with React Hook Form, and responsive design.
when_to_use: |-
  When working on UI: "UI implementation", "component", "admin screen", "list screen", "table view", "form", "React Hook Form", "validation", "useForm", "responsive design", "mobile support", "breakpoint", "Tailwind", 「UI」「コンポーネント」「管理画面」「一覧画面」「テーブル表示」「フォーム」「バリデーション」「レスポンシブ」「モバイル対応」「ブレークポイント」.
allowed-tools: Read, Write, Edit, Glob, Grep
---

# UI implementation skill

A comprehensive guide to implementing UI in the target project.

## Refer to the specs

Before starting UI implementation, read the following specs (the Spec is the SSoT for item names, validation and wording):

1. **REQUIREMENTS.md** - understand the purpose of the screen and its use cases
2. **TECH_DESIGN.md** - technical design and type definitions, plus the item details, validation rules and display formats in the "Screen items" section (required for screen features, omitted for non-screen features)

When TECH_DESIGN.md has a "Screen items" section:
- Follow the definition for form item names and data types
- Implement validation rules as defined
- Follow the definition for display formats (date format, currency, etc.)
- Implement option values and display text as defined

## Quick Navigation

| Section | Trigger keywords |
|-----------|------------------|
| [Admin screen patterns](#admin-screen-patterns) | admin screen, list screen, table view |
| [React Hook Form guidelines](#react-hook-form-guidelines) | form, React Hook Form, validation, useForm |
| [Responsive design](#responsive-design-guidelines) | responsive, mobile support, breakpoint, Tailwind |

---

## Admin screen patterns

List management screens in admin apps (the matching `apps[]` in `.stdd.config.yml`) use the following unified UI pattern.

### Screen layout

```
┌─────────────────────────────────────────────────────────┐
│ Screen title                   [bg-[#1e3a5f] dark blue] │
└─────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────┐
│ Search criteria                      [bg-blue-600 blue] │
├─────────────────────────────────────────────────────────┤
│  Field 1 [________]       Field 2 [________]            │
│  Field 3 [▼_______]       Field 4 [▼_______]            │
│                                    [Search] [Reset]     │
└─────────────────────────────────────────────────────────┘

Results: XX                        [New] [Edit] [Delete]

┌─────────────────────────────────────────────────────────┐
│ ☐ │ Col 1 │ Col 2 │...│              [bg-blue-600 blue] │
├───┼───────┼───────┼───┼─────────────────────────────────┤
│ ☐ │       │       │   │              [white background] │
└─────────────────────────────────────────────────────────┘

        [Prev] [1] [2] [3] [Next]
```

### Implementation pattern

```tsx
<div className="space-y-4 w-full">
  {/* Page header */}
  <div className="bg-[#1e3a5f] text-white px-6 py-4 rounded-t-lg -mx-4 -mt-4 md:-mx-6 md:-mt-6">
    <h1 className="text-xl font-bold">Screen title</h1>
  </div>

  {/* Search criteria section */}
  <div className="border border-gray-300 rounded-lg overflow-hidden">
    <div className="bg-blue-600 text-white px-4 py-2">
      <span className="font-medium">Search criteria</span>
    </div>
    <div className="p-4 bg-white">
      <div className="grid grid-cols-1 md:grid-cols-2 gap-4 mb-4">
        {/* Search fields */}
      </div>
      <div className="flex justify-end gap-2">
        <Button className="bg-blue-600 hover:bg-blue-700">Search</Button>
        <Button variant="outline">Reset</Button>
      </div>
    </div>
  </div>

  {/* Results section */}
  <div className="flex justify-between items-center">
    <div>Results: {count}</div>
    <div className="flex gap-2">{/* Action buttons */}</div>
  </div>

  {/* Table */}
  <div className="border rounded-lg overflow-hidden">
    <table className="w-full min-w-[1000px]">
      <thead className="bg-blue-600 text-white">{/* Header row */}</thead>
      <tbody className="bg-white divide-y divide-gray-200">{/* Data rows */}</tbody>
    </table>
  </div>

  {/* Pagination */}
</div>
```

### Row selection

- Select rows with checkboxes (single/multiple)
- Select/deselect all with the checkbox in the header
- Enable/disable buttons according to the selection
  - Edit button: enabled only when exactly 1 row is selected
  - Delete button: enabled when 1 or more rows are selected

### Reference implementation

Refer to the existing list management screen components in the admin app (the matching `apps[].path` in `.stdd.config.yml`). Example: `<apps[].path>/app/dashboard/<feature>/<Feature>Client.tsx`

---

## React Hook Form guidelines

### Basic principles

- Use React Hook Form with Zod validation
- Build form components with shadcn/ui components such as `Form`, `FormField` and `FormItem`
- Show validation error messages in the UI language the project defines (`project.language` if none is defined)
- Mark required fields with `*`

### Type management

Separate the API types from the form types (input fields handle strings, while the API handles numbers and booleans).

1. **Separate the API types from the form types**
   - Define the Entity type for the API (e.g. `UserWorkPreferencesEntity`) and the type for the form (e.g. `UserWorkPreferencesFormData`) separately
   - Clearly distinguish the fields that are string in the form but number or boolean in the API

2. **Cast values when setting defaultValues**
   ```typescript
   const form = useForm<UserWorkPreferencesFormData>({
     resolver: zodResolver(userWorkPreferencesSchema),
     defaultValues: {
       // API Entity (number) → form (string)
       desired_workload_min: workPreferences?.desired_workload_min?.toString() || '',
       // API Entity (boolean) → form (string)
       business_trip_available: workPreferences?.business_trip_available ? 'true' : 'false',
     },
   });
   ```

3. **Cast form values back when sending the API request**
   ```typescript
   const onSubmit = async (data: UserWorkPreferencesFormData) => {
     await saveAction({
       // form (string) → API Entity (number)
       desired_workload_min: data.desired_workload_min ? parseInt(data.desired_workload_min, 10) : null,
       // form (string) → API Entity (boolean)
       business_trip_available: data.business_trip_available === 'true',
     });
   };
   ```

### Form initialization and limits on useEffect

Use useEffect only in the cases listed in "When useEffect is acceptable" below (using it for derived calculations causes extra re-renders and state drift).

❌ **Bad**: building the values inside useEffect (the initial values are defined in two places, and the form is not cleared when editing ends)
```typescript
const form = useForm<FormType>({
  resolver: zodResolver(schema),
  defaultValues: { title: '', company: '' },
});

useEffect(() => {
  if (isEditing && editingItem) {
    form.reset({
      title: editingItem.title || '',
      company: editingItem.company || '',
    });
  }
}, [isEditing, editingItem]);
```

✅ **Good**: building defaultValues in one place with useMemo, and using useEffect only to reset when they change
```typescript
const defaultValues = useMemo(() => {
  if (isEditing && editingItem) {
    return {
      title: editingItem.title || '',
      company: editingItem.company || '',
      start_date: convertDateForMonthInput(editingItem.start_date) || '',
      end_date: convertDateForMonthInput(editingItem.end_date) || '',
    };
  }
  return { title: '', company: '', start_date: '', end_date: '' };
}, [isEditing, editingItem]);

const form = useForm<FormType>({
  resolver: zodResolver(schema),
  defaultValues,
});

useEffect(() => {
  form.reset(defaultValues);
}, [form, defaultValues]);
```

### Handling undefined items

Do not leave undefined in the form's defaultValues. Replace it according to the type of the field.

- String: an empty string ('')
- Number, boolean: an appropriate default value (0, false, etc.)
- Array: an empty array []
- Object: null

### When useEffect is acceptable

- Data fetching (API calls)
- When DOM manipulation is needed
- Subscriptions (WebSocket, event listeners, etc.)
- Resetting the form when defaultValues change
- Integration with external libraries

### When to avoid useEffect

- Derived state calculations (use useMemo or useCallback)
- Setting initial form values (use defaultValues)
- Processing that completes within an event handler
- Unnecessary watching of modal open/close state (isOpen)

### Dead code check after changing code

Delete what your change left unused, within the same change. Do not delete what was already unused before the change; write it in the report.

**What to delete**:
- Unused function and variable definitions
- Unused import statements and type definitions
- Old commented-out code

**How to check**:
- Check the IDE's unused code warnings
- Run `commands.typecheck` (`.stdd.config.yml`) and check for unused warnings along with type errors

---

## Responsive design guidelines

### Basic policy

- **Mobile-first approach**: design the base styles for mobile and extend them for larger screens with breakpoints
- **Every new component and page is required to be responsive**
- Apply responsive styles with Tailwind CSS breakpoint prefixes

### Breakpoint definitions

| Prefix | Minimum width | Target view |
|--------------|--------|-----------|
| (none) | 0px | Mobile (320px-767px) |
| `md:` | 768px | Tablet |
| `lg:` | 1024px | Desktop |

> **Prohibited prefixes**: do not use `sm:`, `xl:`, `2xl:` (policy of unifying on 3 views)

### Grid layout

```tsx
// 1 column → 2 columns → 3 columns (recommended pattern)
<div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
  {items.map((item) => <Card key={item.id} />)}
</div>

// 1 column → 2 columns → 4 columns
<div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4">
  {/* ... */}
</div>
```

### Flexbox layout

```tsx
// Mobile: stacked → tablet and up: side by side
<div className="flex flex-col md:flex-row gap-4 md:gap-8">
  {/* ... */}
</div>
```

### Container width and padding

```tsx
<div className="mx-auto max-w-7xl px-4 md:px-6 lg:px-8">
  {content}
</div>
```

### Showing and hiding

```tsx
// Desktop navigation (hidden on mobile)
<nav className="hidden lg:flex">
  <DesktopNavigation />
</nav>

// Mobile menu button (hidden on desktop)
<button className="lg:hidden">
  <MenuIcon />
</button>
```

### Text size

```tsx
// Responsive heading size
<h1 className="text-2xl md:text-3xl lg:text-4xl font-bold">Title</h1>

// Responsive body size
<p className="text-sm md:text-base lg:text-lg">Description</p>
```

### Responsive forms

```tsx
// Arrangement of form fields
<div className="grid grid-cols-1 md:grid-cols-2 gap-4">
  <FormField name="lastName" label="Last name" />
  <FormField name="firstName" label="First name" />
</div>

// Placement of buttons
<div className="flex flex-col md:flex-row justify-end gap-4">
  <Button variant="outline" className="w-full md:w-auto">Cancel</Button>
  <Button type="submit" className="w-full md:w-auto">Save</Button>
</div>
```

### Responsive tables

```tsx
// Horizontal scrolling
<div className="overflow-x-auto">
  <Table className="min-w-[600px]">
    {/* Table content */}
  </Table>
</div>

// Switch to cards on mobile (for complex tables)
<div className="hidden md:block">
  <Table>{/* Table view */}</Table>
</div>
<div className="md:hidden space-y-4">
  {items.map((item) => <MobileCard key={item.id} />)}
</div>
```

### Dialog implementation patterns

#### Responsive behavior

```tsx
<DialogContent className="w-[95vw] max-w-md md:max-w-lg">
  {/* 95% width on mobile, limited maximum width on larger screens */}
</DialogContent>
```

#### backdrop close (clicking outside)

**Close in every case**. Do not use `closeOnClickOverlay={false}`.

In dialogs with input, keep the input state by these rules:

- **Do not call reset() on close**: useState and React Hook Form state persists unless unmounted, so doing nothing keeps the state
- **Reset only on successful submission**: call reset() after the submission succeeds
- **Reset when the target changes**: when the same dialog is opened for a different target (another user, another project, etc.), detect the change of target ID with useEffect and reset

```tsx
// ✅ Do not reset on close (keep the state)
const [reason, setReason] = useState('');

const handleSubmit = async () => {
  await onRegister(reason);
  setReason(''); // Reset only on successful submission
};

// ✅ Reset when the target changes
useEffect(() => {
  setReason('');
}, [targetId]); // Reset when the target changes
```

#### Order of props spreading and handlers

When defining handlers in a shared UI component (`dialog.tsx` etc.), spread `{...props}` **first** and define the handlers **after** it. In the reverse order, handlers passed through props overwrite them.

```tsx
// ❌ Bad: overwritten by props
onInteractOutside={(e) => { /* internal logic */ }}
{...props}

// ✅ Good: the internal logic is always active and the caller's handler also runs
{...props}
onInteractOutside={(e) => {
  // Internal logic
  props.onInteractOutside?.(e);
}}
```

### Responsive implementation checklist

```
□ Displays correctly on mobile (320px)
□ Layout changes appropriately on tablet (768px)
□ Margins and content width are appropriate on desktop (1024px and up)
□ Button and link sizes suit touch operation (44px minimum recommended)
□ No horizontal scrolling (except where intended)
□ Font size is readable at each screen size
```

---

## UI implementation checklist

### Before starting implementation

```
□ Checked the purpose of the screen and its use cases in REQUIREMENTS.md
□ Checked the "Screen items" section of TECH_DESIGN.md (required for screen features, omitted for non-screen features)
□ Checked the type definitions and API design in TECH_DESIGN.md
```

### When TECH_DESIGN.md has a "Screen items" section

```
□ Form item names (item IDs) match the definition
□ Data types (string, number, date, select, etc.) match the definition
□ Required items are set as defined
□ Validation rules (format, length, range) are as defined
□ Error messages are as defined
□ Option values and display text are as defined
□ Display formats (date, number, text) are as defined
□ Cross-field checks are implemented as defined
```

---

## When NOT to Use This Skill

Do not use this skill in these cases:

- **Logic-only changes**: business logic fixes that do not affect the UI
- **Backend changes**: changes only to Server Actions, APIs or the database
- **Adding tests**: adding tests that do not affect the UI
