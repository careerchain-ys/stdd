# Accuracy guide - wording in the spec accurately reflects the implementation

The principle of reverse engineering. When creating a spec from an existing implementation, **do not write from guesses or generalizations; check the implementation code before writing** (errors in a spec written from guesses go unnoticed until a test detects the difference from the implementation).

---

## Principle

```
The implementation code is the truth (Single Source of Truth)
The spec faithfully documents that truth
```

In regular STDD the spec comes first, in the order Spec → Test → Implementation. In reverse engineering the implementation already exists, so work in the order **Implementation → Spec → Test** and create a spec faithful to the implementation.

---

## What to check in each category

### 1. UI text (button labels, headings, placeholders)

**Where to check**: text nodes in the view/template (e.g. JSX), `aria-label`, `placeholder`

```typescript
// Example: JSX
// Implementation code
<Button type="submit">Save and continue</Button>
<h1>Register profile</h1>
<Input placeholder="e.g. 090-1234-5678" />
```

| Write | Do not write |
|------------|-------------------|
| "Save and continue" button | "Continue" button |
| "Register profile" heading | "Enter profile" heading |
| Placeholder "e.g. 090-1234-5678" | Placeholder "Phone number" |

### 2. Validation rules

**Where to check**: validation definitions (e.g. Zod schema `schema.ts` / `lib/schemas/*.ts`)

```typescript
// Example: Zod schema
// Implementation code
const schema = z.object({
  phone: z.string()
    .min(10, { message: 'Enter a phone number of at least 10 characters' })
    .regex(/^[0-9-]+$/, { message: 'Only digits and hyphens are allowed' }),
  email: z.string()
    .email({ message: 'Enter a valid email address' }),
});
```

| Write | Do not write |
|------------|-------------------|
| At least 10 characters, digits and hyphens only | 10-11 digits (hyphens allowed) |
| Error: "Enter a phone number of at least 10 characters" | Error: "The phone number format is invalid" |

**Watch in particular**: copy the values of digit counts and limits (e.g. Zod `min()` / `max()`), format patterns (e.g. `regex()`) and error wording (e.g. `message`) accurately.

### 3. Error messages

**Where to check**: messages in the validation definitions (e.g. Zod `message`), return values of the handler/business logic layer (e.g. `return { error: '...' }` in Server Actions), toast/Snackbar wording

```typescript
// Example: Server Actions
// Server Actions
if (!user) {
  return { error: 'User not found' };
}

// Snackbar
showSnackbar('Profile updated', 'success');
```

| Write | Do not write |
|------------|-------------------|
| "User not found" | "The user does not exist" |
| "Profile updated" | "Saved" |

### 4. Screen transitions and URLs

**Where to check**: routing/redirects (e.g. `router.push()`, `redirect()`, `<Link href="...">`, `useRouter`)

```typescript
// Example: Next.js
// Implementation code
router.push('/dashboard');
redirect('/onboarding?step=2');
```

| Write | Do not write |
|------------|-------------------|
| Goes to `/dashboard` | Goes to the dashboard (path unknown) |
| Goes to `/onboarding?step=2` | Goes to step 2 |

### 5. Form fields

**Where to check**: label elements (e.g. `<label>`, `<FormLabel>`, `aria-label`), field registration in the form library (e.g. React Hook Form `register` names)

```typescript
// Example: React + React Hook Form
// Implementation code
<FormField name="last_name" label="Last name" required />
<FormField name="first_name" label="First name" required />
<FormField name="nickname" label="Nickname" />
```

| Write | Do not write |
|------------|-------------------|
| Last name (required), First name (required) | Full name (required) |
| Nickname (optional) | Nickname (required) |

### 6. Type definitions and data model

**Where to check**: domain model types (e.g. `domain/models/*.ts`), generated DB type definitions (e.g. Supabase `database.types.ts`)

```typescript
// Example: TypeScript / domain/models
// Implementation code - domain/models/user.ts
export interface UserEntity {
  id: string;
  last_name: string | null;
  first_name: string | null;
  nickname: string | null;
  phone: string;
  email: string;
}
```

| Write | Do not write |
|------------|-------------------|
| `last_name: string \| null` | `lastName: string` |
| `phone: string` | `phone: string \| null` |

**Note**: Entity types (DB layer) use snake_case, UI types use camelCase. Do not mix them up.

### 7. DB operations and table names

**Where to check**: generated DB type definitions (e.g. Supabase `database.types.ts`), queries in the data access layer (e.g. `.from('table_name')` in the repository layer)

```typescript
// Example: Supabase repository
// Implementation code - repository
const { data } = await supabase
  .from('users')
  .select('id, last_name, first_name')
  .eq('id', userId);
```

| Write | Do not write |
|------------|-------------------|
| `users` table | `user` table (singular) |
| `last_name` column | `lastName` column |

---

## Common mistake patterns

### Pattern 1: Writing from general knowledge

```
❌ "The phone number is 10-11 digits" (common knowledge in Japan)
✅ "The phone number is at least 10 characters, digits and hyphens only" (actual validation definition, e.g. Zod schema)
```

### Pattern 2: Similar but different wording

```
❌ "Back" button (generic UI term)
✅ "Previous" button (actual text in the view/template, e.g. JSX)
```

### Pattern 3: Guessing column names

```
❌ career table (guessed as singular)
✅ careers table (checked in the generated DB type definitions, e.g. Supabase database.types.ts)
```

### Pattern 4: Overlooking nullable

```
❌ first_name: string (overlooked nullable)
✅ first_name: string | null (checked in the generated DB type definitions, e.g. Supabase database.types.ts)
```

---

## How to verify

### 1. Self-review after writing the spec

For each piece of wording in the spec, check:

```
□ Can you say which file and which line this wording came from?
□ Is there any guesswork written without looking at the implementation code?
□ Are there any vague expressions such as "probably" or "it seems"?
```

### 2. Use /verifying-consistency

It automatically checks the three-way consistency of spec, tests and implementation. If a mismatch is found, in principle fix the spec to match the implementation.

### 3. Match wording with grep

```bash
# Check that a button label written in REQUIREMENTS.md exists in the implementation
# <app.path> is apps[].path in .stdd.config.yml (with multiple apps, loop over apps[])
grep -r "Save and continue" <app.path>/

# Check that a validation rule written in TECH_DESIGN.md exists in the implementation
# Example: search for min(10 in a Zod schema (map it to the notation of the stack in use)
grep -r "min(10" <app.path>/
```
