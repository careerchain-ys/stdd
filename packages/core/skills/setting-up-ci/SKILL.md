---
name: setting-up-ci
description: |-
  Sets up CI in a project that uses STDD, so that type checks, lint, tests, the build and the traceability audit run on every PR. Inspects the project, drafts a workflow (or a step to add to existing CI) that calls the bundled ci-check.sh, and shows the user how to make the check required for merging.
when_to_use: |-
  When adding the STDD checks to CI or creating CI: "set up CI", "run the checks on every PR", "add GitHub Actions", 「CI を設定して」「CI を入れて」「PR ごとにテストを回して」「GitHub Actions を追加して」. Also from the bootstrap and introduction skills. To fix a CI run that failed because of the code, fix the code instead.
allowed-tools: Read, Write, Edit, Glob, Grep, Bash, AskUserQuestion
---

# Set up CI

Hooks only work on local agents, so the checks before a merge belong in CI. `scripts/ci-check.sh` decides **what** to check from
`.stdd.config.yml`; this skill prepares **where** it runs. The division of work is in
[`discipline-automation.md`](../../../packages/core/docs/discipline-automation.md) §3.4.

## 1. Inspect the project

- Existing CI: `.github/workflows/`, `.gitlab-ci.yml`, and so on, and which checks it already runs.
- `commands` and `apps[]` in `.stdd.config.yml`. The checks run every command in every app directory.
- Language versions, the lockfile, and the services and environment variables the tests need.
- Whether `git ls-files` lists `ci-check.sh` and `hooks/trace-audit.sh`. CI only sees committed files, so if they are ignored, ask the user to commit them.

Run the checks in a clean copy that holds only the files CI will see, and fix the configuration if a command does not work. The working folder hides
missing files, such as generated types that Git ignores.

```bash
copy=$(mktemp -d)
git ls-files -co --exclude-standard -z | rsync -a --from0 --files-from=- ./ "$copy/"
# In $copy: install the dependencies from the lockfile, then run
bash <path of this skill in the copy>/scripts/ci-check.sh
```

Use the same language version as CI. If a check needs a generated file, put the command that generates it in front of the check in `commands`.

If the code itself already fails, report it and ask the user whether to fix it first. Do not weaken a command to get a pass, because
CI would then show success for something that is broken.

### When there are no tests

`ci-check.sh` fails without `commands.test`. Do not fill it with a command that always passes, because CI would then show tests that do not exist.
Ask the user to choose:

- **Add one small test first** (recommended): pick behavior that breaks silently and that the type check and the build do not catch. If the test fails on
  the current code, find out whether the code or the test is wrong before changing either.
- **Set up CI later**: write the tests of the first feature with STDD, then come back to this skill.

## 2. Draft and agree

- **CI exists**: propose adding one step that calls `ci-check.sh` after the dependencies are installed. Leave the other jobs as they are. If a check
  would run twice, show the overlap and let the user choose which one to keep.
- **No CI, on GitHub**: fill in [`templates/ci-workflow.yml`](templates/ci-workflow.yml) and place it at `.github/workflows/stdd.yml`. Look up the current release
  of each action and pin it to the commit SHA, because a tag can be moved later.
- **Another CI service**: write the equivalent in its format. `ci-check.sh` does not depend on the service.

Show the draft and wait for the user's agreement before writing it. Pass only test values to the job: code in a PR can read whatever the job can read.

## 3. Confirm that it works

Creating the PR follows the user's request (`create-pr`). Once the job has run, read its log and confirm these before reporting completion:

- The number of checks passed matches the local run, and nothing unexpected is shown as `not performed`.
- A failure stops it. If the user agrees, push a commit that breaks one test, confirm that the job fails, and revert it.

## 4. Hand over the settings that need an administrator

A failing check does not stop a merge until it is made required. These are permission settings of the repository, so give the user the steps instead of changing them:

- Require a PR and the status check `stdd-check` on the primary branch, for administrators too.
- Require a code owner review for the files that decide what passes: the CI configuration, `.stdd.config.yml`, `.claude/` or `.agents/` and `.codex/`,
  and the settings of the test tools. Otherwise a PR can loosen its own checks. A person working alone cannot approve their own PR, so this one can be left out.
- Whether to raise `traceability.enforce` to `block`. With `warn`, gaps are shown and the check still passes.
