---
name: e2e-testing
description: |-
  Guidelines for creating and running E2E tests. Provides Playwright best practices, Locator selection, Web First Assertions, and countermeasures for flaky tests.
when_to_use: |-
  When working on E2E tests: "E2E test", "Playwright", "write tests", "run E2E tests", "GitHub Actions", 「E2Eテスト」「テスト作成」「E2Eテスト実行」.
allowed-tools: Read, Write, Edit, Bash, Grep, Glob
---

# E2E test creation and execution skill

A guide to creating and running Playwright E2E tests in the target project.

## Quick Start

### 1. Where to put test files

Use a separate subdirectory for each `apps[]` in `.stdd.config.yml` (use `apps[].id` as the directory name).

```
e2e/tests/
├── <apps[].id>/       # E2E tests of each apps[] (repeat for every apps[])
│   └── *.spec.ts
└── ...
```

### 2. Basic test structure

Build the target app's base URL from `apps[].port` in `.stdd.config.yml` (`http://localhost:<apps[].port>`). Do not hard-code it.

```typescript
import {
  test,
  expect,
  loginWithCredentials,
} from '../../fixtures/<apps[].id>/test-fixtures';

test.describe('Feature name', () => {
  test('test case name', async ({ page, testUser }) => {
    // Log in from the UI when authentication is needed
    await loginWithCredentials(page, testUser.email, testUser.password);

    // Run the test (build the base URL from apps[].port)
    await page.goto(`http://localhost:${process.env.PORT}/dashboard`);
    await expect(
      page.getByRole('heading', { name: 'Dashboard' }),
    ).toBeVisible();
  });
});
```

### 3. Run tests (local)

```bash
cd e2e
npx playwright test tests/<apps[].id>/login.spec.ts --headed
```

## Locator selection priority

Test the "rendered output" that users actually see and operate.

| Priority | Locator               | Use                                       | Example                                   |
| -------- | --------------------- | ----------------------------------------- | ----------------------------------------- |
| 1        | `getByRole`           | Buttons, links, headings, form elements   | `getByRole('button', { name: 'Log in' })` |
| 2        | `getByLabel`          | Form inputs (associated with a label)     | `getByLabel('Email address')`             |
| 3        | `getByPlaceholder`    | Inputs with a placeholder                 | `getByPlaceholder('example@email.com')`   |
| 4        | `getByText`           | Static text content                       | `getByText('Registration complete')`      |
| 5        | `getByTestId`         | Last resort when none of the above works  | `getByTestId('submit-button')`            |
| ❌       | `locator('selector')` | **Avoid**: CSS selectors and XPath        | `locator('input[type="email"]')`          |

### Good and bad examples

```typescript
// ✅ Good: use accessibility locators
await page.getByRole('button', { name: 'Log in' }).click();
await page.getByLabel('Email address').fill('test@example.com');
await expect(
  page.getByRole('heading', { name: 'Dashboard' }),
).toBeVisible();

// ❌ Bad: use CSS selectors
await page.locator('button[type="submit"]').click();
await page.locator('input[type="email"]').fill('test@example.com');
await expect(page.locator('h1')).toContainText('Dashboard');
```

## Web First Assertions (auto-retry)

Use Playwright assertions that retry automatically (to avoid failures caused by rendering delays).

```typescript
// ✅ Good: Web First Assertions (auto-retry)
await expect(page.getByText('Login complete')).toBeVisible();
await expect(page.getByRole('button', { name: 'Submit' })).toBeEnabled();
await expect(page).toHaveURL('/dashboard');

// ❌ Bad: non-retrying assertion
expect(await page.getByText('Login complete').isVisible()).toBe(true);
```

**Main assertions**:

- `toBeVisible()` / `toBeHidden()` - visible/hidden
- `toBeEnabled()` / `toBeDisabled()` - enabled/disabled
- `toHaveText()` / `toContainText()` - text content
- `toHaveURL()` - page URL
- `toHaveValue()` - input value

## Avoid manual waits

```typescript
// ✅ Good: condition-based wait
await page.getByRole('button', { name: 'Submit' }).click();
await expect(page.getByText('Submission complete')).toBeVisible();
await page.waitForURL('/success');

// ❌ Bad: fixed-time wait
await page.waitForTimeout(2000); // Prohibited
```

## Test independence

Make each test runnable on its own, without depending on other tests.

1. **Do not share data between tests**
2. **Do the necessary setup in each test**
3. **Clean up after the test**

```typescript
test('can update user information', async ({ page, testUser }) => {
  // Log in for this test
  await loginWithCredentials(page, testUser.email, testUser.password);

  // Run the test
  await page.goto('/profile');
  // ...
});
```

## Preventing interference between tests in parallel runs (required)

⚠️ **E2E in the target project runs with `fullyParallel: true` + multiple workers in `playwright.config.ts`**. Specifically:

- Tests in the same spec file run in parallel by default
- Spec files also run in parallel with each other
- Tests are distributed over the workers (separate OS processes). A worker runs several tests in turn, and tests on different workers run at the same time

In other words, different specs insert/update/delete **the same tables** at the same time. Tests that ignore this become flaky tests that pass when run alone and fail when run in CI.

### Typical cases where interference occurs

| Case                                                              | What happens                                                                           | Countermeasure                                                           |
| ----------------------------------------------------------------- | -------------------------------------------------------------------------------------- | ------------------------------------------------------------------------ |
| Getting a seed agent with `agents.select('id').limit(1)`          | A parallel spec inserts/deletes agents → the result is unstable                        | **Create** a dedicated agent in beforeAll for isolation                  |
| Operating the first card with `getByTestId('listing-card').first()` | A parallel spec inserts a new record → the "first" one becomes another spec's        | Select a **specific record** with `.filter({ hasText: 'dedicated prefix' })` |
| Several tests using the shared seed user (`test@example.com`)     | The state of the same user's `saved_*` tables carries over between tests               | `mode: 'serial'` + clear the related tables in `beforeEach`              |
| `from('agents').delete()` (not limited by user_id etc.)           | Other specs' test data is deleted too                                                  | Limit with `.eq('user_id', ...)` or `.in('id', createdIds)`              |
| Tests in a spec operating on shared tables                        | Order dependence between tests in the same spec                                        | Make the whole spec `mode: 'serial'`                                     |

### Required rules

#### 1. Fully separate shared tables (agents/opportunities/applies/saved\_\* etc.) with a dedicated prefix

```typescript
// ❌ Bad: borrow the seed agent as is
const { data: agents } = await supabase.from('agents').select('id').limit(1);
const agentId = agents[0].id;

// ✅ Good: create one with a spec-specific prefix and delete it completely in cleanup
const PREFIX = 'E2E_<spec_name>_';
let testAgentId: string;
test.beforeAll(async () => {
  const { data: agent } = await supabase
    .from('agents')
    .insert({
      name: `${PREFIX}dedicated agent`,
      organization: `${PREFIX}test company`,
      // ...
    })
    .select('id')
    .single();
  testAgentId = agent.id;
});
test.afterAll(async () => {
  await supabase.from('agents').delete().eq('id', testAgentId);
});
```

#### 2. Use `mode: 'serial'` when several tests in a spec operate on shared resources

```typescript
test.describe('Feature name', () => {
  // Several tests share the opportunity/agent created in beforeAll → serial required
  test.describe.configure({ mode: 'serial' });

  test.beforeAll(async () => {
    /* insert shared data */
  });
  test.afterAll(async () => {
    /* cleanup */
  });

  test('test1', async ({ page, testUser }) => {
    /* ... */
  });
  test('test2', async ({ page, testUser }) => {
    /* ... */
  });
});
```

Criteria for adding `mode: 'serial'`:

- The spec inserts shared data in `test.beforeAll`
- The tests operate on a common seed user / the same opportunity / the same agent
- The spec has logic where **the state of test 1 affects test 2**

#### 3. Avoid locators that depend on "first/last"

```typescript
// ❌ Bad: the first one changes when a parallel spec inserts a new record
const card = page.getByTestId('listing-card').first();

// ✅ Good: narrow down by specific text/attributes
const card = page
  .getByTestId('listing-card')
  .filter({ hasText: 'E2E_dedicated agent' })
  .first();

// ✅ Good: narrow down to "a card with a specific badge etc." (when using a shared seed user)
const cardWithEvaluation = page
  .getByTestId('listing-card')
  .filter({ has: page.getByTestId('agent-evaluation-overall') })
  .first();
```

#### 4. Limit delete operations by ID/user_id

```typescript
// ❌ Dangerous: may delete other specs' data too
await supabase.from('agents').delete();
await supabase.from('skills').delete().neq('user_id', SEED_USER_ID); // Deletes everything except SEED

// ✅ Safe: delete only the IDs you created
await supabase.from('agents').delete().in('id', createdAgentIds);
await supabase.from('skills').delete().eq('user_id', testUser.id);
```

#### 5. Fixing the root cause of flakiness vs retrying

`retries: 1` in `playwright.config.ts` is the **last line of defense**. Do not write tests on the assumption that it will absorb failures:

- **First fix the root cause through the spec structure (serial mode + isolation)**
- Leave to retry only what cannot be eliminated, such as dev-server delays under parallel load
- After fixing a flaky test, run all tests once with `--workers=2` and confirm that it does not recur (running a single spec or `--workers=1` often does not reproduce flakiness)

### Verification steps (after adding or fixing tests)

```bash
# 1. DB reset (the actual command follows commands.db_reset in .stdd.config.yml)
<commands.db_reset>

# 2. Run all tests in parallel (the condition that reproduces flakiness). Set --project to the target apps[].id
cd e2e && npx playwright test --project=<apps[].id>

# 3. If anything fails, re-run with --workers=1 to tell flaky tests from real bugs
cd e2e && npx playwright test --project=<apps[].id> --workers=1
```

Passes with `workers=1` but fails with `workers=2` → flaky from parallel interference → apply the rules above.
Fails with `workers=1` too → a real bug or a problem in the test logic.

## Selecting a specific element among several cards

**Problematic pattern**:

```typescript
// ❌ Bad: select indirectly with .first()/.last()
await page.getByRole('button', { name: 'Rate client' }).first().click();
// → The first button may belong to another card
```

**Recommended approach**:

```typescript
// ✅ Good: identify the card by data-testid
const projectCard = page.locator('[data-testid="project-card"]').filter({
  hasText: 'Completed project',
});
await projectCard.getByRole('button', { name: 'Rate client' }).click();
```

## Dealing with flaky tests

| Cause                    | Countermeasure                       |
| ------------------------ | ------------------------------------ |
| Unstable locator         | Change to an accessibility locator   |
| Network delay            | Auto-retry with Web First Assertions |
| Fixed-time wait          | Change to a condition-based wait     |
| Dependence between tests | Make the tests independent           |

**How to debug**:

```bash
npx playwright test --trace on
npx playwright show-report
```

## Tests that need authentication

Except in tests of the sign-up/login flow, use the target app's login helper (e.g. `loginWithCredentials`).

```typescript
import {
  test,
  loginWithCredentials,
} from '../../fixtures/<apps[].id>/test-fixtures';

test('test of a feature that needs authentication', async ({ page, testUser }) => {
  await loginWithCredentials(page, testUser.email, testUser.password);
  // ...
});
```

**Exception**: when testing the sign-up or login feature itself, test it directly.

---

## Running E2E tests (local worktree environment)

Steps for running E2E tests in a worktree environment inside a devcontainer.

### Prerequisites

- The worktree has been created (`./scripts/create-worktree.sh -b claude/<name> -i <id>`)
- The devcontainer is running (`devcontainer up --workspace-folder ... --override-config ...`)

### Setup

```bash
# Define variables (the ID is the worktree's instance ID)
WT_ID=2
WF=/path/to/worktree-$WT_ID
OC=$WF/.devcontainer/devcontainer.override.json

# 1. DB reset (load test data). The actual command follows commands.db_reset in .stdd.config.yml
devcontainer exec --workspace-folder $WF --override-config $OC \
  bash -c "cd /workspace/supabase && <commands.db_reset>"

# 2. Install the Playwright browser (chromium alone is enough)
# Note: e2e dependencies are already installed by npm install at the root (workspaces)
devcontainer exec --workspace-folder $WF --override-config $OC \
  bash -c "cd /workspace/e2e && npx playwright install --with-deps chromium"
```

### Run tests

```bash
# E2E tests of each app (set --project to the target apps[].id; repeat for every apps[])
devcontainer exec --workspace-folder $WF --override-config $OC \
  bash -c "cd /workspace/e2e && npx playwright test --project=<apps[].id>"

# A specific test file only
devcontainer exec --workspace-folder $WF --override-config $OC \
  bash -c "cd /workspace/e2e && npx playwright test tests/<apps[].id>/login.spec.ts"
```

### Notes

- The worktree creation script has already adjusted the port numbers in e2e/.env.local
- The devcontainer's `postStartCommand` starts each `apps[]` automatically (with `SKIP_EMAIL_SEND=true` set)
- Supabase also starts automatically when the devcontainer starts

---

## Running E2E tests (through GitHub Actions)

When told to run E2E tests on Claude Code, follow these steps.

### Steps

1. **Create a branch for the test run and push it**

   For each app, use the target `apps[].id` (`.stdd.config.yml`) in the branch name and workflow name (repeat for every apps[]).

   ```bash
   # E2E tests of the target app (<apps[].id>)
   git checkout -b claude/execute-<apps[].id>-e2e/[change_name]
   git push -u origin claude/execute-<apps[].id>-e2e/[change_name]
   ```

2. **The workflow runs automatically**
   - `claude/execute-<apps[].id>-e2e/**` → `e2e-<apps[].id>.yml`

3. **Check the results**

   ```bash
   git fetch origin
   git checkout origin/claude/results-e2e/[change_name]/<apps[].id>-{run_id} -- result.json test-output.log
   cat result.json
   cat test-output.log
   ```

4. **Act on the results**
   - **Success**: the work is done; return to the original branch
   - **Failure**: check `test-output.log`, fix, and run again

### Structure of result.json

```json
{
  "workflow_name": "E2E Tests - <apps[].id>",
  "workflow_run_id": "12345678",
  "test_outcome": "success" | "failure",
  "target_app": "<apps[].id>"
}
```

### Notes

- A test run takes about 5-15 minutes
- Polling is needed until the results branch is created

---

## Reference links

- [Playwright Best Practices](https://playwright.dev/docs/best-practices)
- [Playwright Locators](https://playwright.dev/docs/locators)
- [Playwright Assertions](https://playwright.dev/docs/test-assertions)
