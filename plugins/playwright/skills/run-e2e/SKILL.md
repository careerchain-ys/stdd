---
name: run-e2e
description: |-
  Sets up and runs E2E tests (Playwright) inside the devcontainer of a worktree environment. Reuses a running devcontainer if there is one, and creates a new one otherwise. Covers determining the INSTANCE_ID, calculating ports, DB reset, browser installation, checking that servers are up, running the tests, and reporting the results.
when_to_use: |-
  When the user asks to run E2E tests: "run e2e", "run Playwright", "run the E2E tests", "test in the worktree", 「E2E実行」「Playwright実行」「e2eテスト走らせて」「E2Eテストを動かす」「worktreeでテスト」.
allowed-tools: Bash, Read
---

> **Prerequisite**: this skill assumes a parallel execution flow that uses git worktree + devcontainer. Enable the `worktree` plugin as well in `.stdd.config.yml`.

# Skill for running E2E tests on a worktree

Set up and run E2E tests inside the devcontainer of a worktree environment.
Use a running devcontainer if there is one; otherwise create a new one.

## 1. Find a running worktree devcontainer

```bash
for i in 1 2 3 4; do
  wt_dir="{{worktree.base_path}}/worktree-${i}"
  container=$(docker ps --filter "label=devcontainer.local_folder=${wt_dir}" --format "{{.Names}}" 2>/dev/null)
  if [ -n "$container" ]; then
    echo "FOUND:${i}:${container}"
  fi
done
```

### Decision logic

- **If `FOUND:N` is printed** → use the devcontainer with that INSTANCE_ID=N. Go to step 2
- **If nothing is printed** → there is no running worktree devcontainer. Create one in step 1-B

## 1-B. Create a new worktree + devcontainer

Run this only when there was no running worktree devcontainer.

### Find a free INSTANCE_ID

```bash
for i in 1 2 3 4; do
  wt_dir="{{worktree.base_path}}/worktree-${i}"
  if [ ! -d "$wt_dir" ]; then
    echo "AVAILABLE:${i}"
    break
  fi
done
```

Use the first free ID found. If none is free, advise the user to remove worktrees they no longer need, and stop.

### Create the worktree

```bash
./scripts/create-worktree.sh -b claude/e2e-run -i <INSTANCE_ID>
```

### Start the devcontainer

```bash
devcontainer up --workspace-folder {{worktree.base_path}}/worktree-<INSTANCE_ID> --override-config {{worktree.base_path}}/worktree-<INSTANCE_ID>/.devcontainer/devcontainer.override.json
```

Wait for startup to complete, then go to step 2.

## 2. Calculate the environment variables

Calculate the following from the INSTANCE_ID you identified:

```
WORKTREE_DIR = {{worktree.base_path}}/worktree-<INSTANCE_ID>
OVERRIDE_CONFIG = ${WORKTREE_DIR}/.devcontainer/devcontainer.override.json

# Port calculation (offset by INSTANCE_ID)
# The base port of each app is apps[].port in .stdd.config.yml (repeat for every apps[])
APP_PORT(<apps[].id>) = <apps[].port> + INSTANCE_ID * 100   (e.g. base=3000, ID=1 → 3100, ID=2 → 3200)
SUPABASE_API_PORT = 54321 + INSTANCE_ID * 1000
SUPABASE_DB_PORT = 54322 + INSTANCE_ID * 1000
```

Run all devcontainer exec commands from here on in this form:

```bash
devcontainer exec --workspace-folder <WORKTREE_DIR> --override-config <OVERRIDE_CONFIG> bash -c "COMMAND"
```

Start the command with `devcontainer exec`, without variable assignments in front (so that it matches the auto-approve pattern).

## 3. Set up the E2E test environment

If the arguments include `--skip-setup`, skip this whole step.

### 3-1. DB reset (prepare test data)

```bash
devcontainer exec --workspace-folder <WORKTREE_DIR> --override-config <OVERRIDE_CONFIG> bash -c "cd /workspace/supabase && <commands.db_reset>"
```

### 3-2. Install the Playwright browser

```bash
devcontainer exec --workspace-folder <WORKTREE_DIR> --override-config <OVERRIDE_CONFIG> bash -c "cd /workspace/e2e && npx playwright install --with-deps chromium"
```

### 3-3. Check that the application servers are up

For each `apps[]` in `.stdd.config.yml`, check connectivity on the calculated `APP_PORT(<apps[].id>)` (repeat for every apps[]).

```bash
devcontainer exec --workspace-folder <WORKTREE_DIR> --override-config <OVERRIDE_CONFIG> bash -c "curl -s -o /dev/null -w '%{http_code}' http://localhost:<APP_PORT> && echo ' <apps[].id> OK' || echo ' <apps[].id> NOT RUNNING'"
```

If a server is not running, start it in the background:

For each `apps[]`, start the dev server in the `apps[].path` directory (repeat for every apps[]).

```bash
devcontainer exec --workspace-folder <WORKTREE_DIR> --override-config <OVERRIDE_CONFIG> bash -c "cd /workspace/<apps[].path> && SKIP_EMAIL_SEND=true nohup npm run dev > /tmp/<apps[].id>.log 2>&1 &"
```

After starting, wait until every `apps[]` responds (list each `APP_PORT(<apps[].id>)`):

```bash
devcontainer exec --workspace-folder <WORKTREE_DIR> --override-config <OVERRIDE_CONFIG> bash -c "npx wait-on http://localhost:<APP_PORT> ... --timeout 120000"
```

## 4. Run the E2E tests

Run the tests according to the arguments (interpret them with `--skip-setup` removed).

### Argument patterns

Use `apps[].id` in `.stdd.config.yml` as the project name.

| Argument                   | What runs                                |
| -------------------------- | ---------------------------------------- |
| None / `all`               | All tests                                |
| `<apps[].id>`              | Only the project of the specified app    |
| `<apps[].id> <spec name>`  | A specific spec file of the specified app |
| Any other string           | Used as Playwright's `--grep` pattern    |

### Commands

**All tests (no argument / all):**

```bash
devcontainer exec --workspace-folder <WORKTREE_DIR> --override-config <OVERRIDE_CONFIG> bash -c "cd /workspace/e2e && npx playwright test"
```

**Specific project:**

```bash
devcontainer exec --workspace-folder <WORKTREE_DIR> --override-config <OVERRIDE_CONFIG> bash -c "cd /workspace/e2e && npx playwright test --project=<PROJECT>"
```

**Specific project + spec file:**

```bash
devcontainer exec --workspace-folder <WORKTREE_DIR> --override-config <OVERRIDE_CONFIG> bash -c "cd /workspace/e2e && npx playwright test --project=<apps[].id> tests/<apps[].id>/<SPEC>.spec.ts"
```

**grep pattern:**

```bash
devcontainer exec --workspace-folder <WORKTREE_DIR> --override-config <OVERRIDE_CONFIG> bash -c "cd /workspace/e2e && npx playwright test --grep '<PATTERN>'"
```

## 5. Report the test results

After the tests finish, report the following:

1. **Summary of passes/failures**: number passed, failed and skipped
2. **Details of failed tests**: names of the failed tests and their error messages
3. **Suggested next action**:
   - All tests passed → "All tests passed"
   - Some failed → analysis of the causes and suggested fixes

## Notes

- Timeouts during the run follow the Playwright settings (30 seconds/test)
- Ports inside the devcontainer are offset by INSTANCE_ID (create-worktree.sh has already rewritten the ports in `.env.local`)
- A newly created worktree remains after the tests. Remove it with the `remove-worktree` skill when it is no longer needed
