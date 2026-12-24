<!-- translation-of: README.ja.md sha256:9be36c154de84db8bb5821a4b57ffcad2aece82c3c3edf2fe56245042e8c14ac -->
English | [日本語](https://github.com/careerchain-ys/stdd/blob/main/packages/stdd/README.ja.md)

# @careerchain/stdd

A CLI that **introduces STDD (Spec and Test Driven Development) into an existing or new project with one command**.

It places the views for the selected agents (Claude = `.claude/`, Codex = `.agents/skills`, `.codex/` and `AGENTS.md`),
`.stdd.config.yml` and `docs/` in the current directory. Each view is generated from the single SSoT of STDD itself (`packages/core`).

## Usage

```bash
cd my-project        # An existing project, or a new empty directory
npx @careerchain/stdd init   # Install the STDD set (default both. --agent claude|codex|both)
claude               # Start Claude Code (or codex)
```

After it starts, tell Claude Code / Codex "**Set up STDD**". The `setup-stdd` skill determines automatically whether the project is new or existing
and delegates to the matching driver skill (new = `starting-new-with-stdd` / existing = `introducing-stdd`).

## Commands

```bash
npx @careerchain/stdd init [options]
```

> If you installed it globally (`npm i -g @careerchain/stdd`), you can run it as `stdd init`.

| option | Description |
| --- | --- |
| `--agent <claude\|codex\|both>` | Agent views to install (default: both) |
| `--name <name>` | `project.name` in `.stdd.config.yml` (default: the directory name) |
| `--lang <ja\|en>` | Language of the templates and of the artifacts the AI writes (Spec, PLAN, PR, etc.). If omitted, `project.language` in the existing `.stdd.config.yml`; if there is none, `ja` |
| `--force` | Also overwrite tailored (edited) STDD files with the latest version (does not overwrite the exclusion record) |
| `--exclude <kind>:<name>` | Do not install a skill / agent / hook. Adds it to the exclusion record, so running again does not restore it (`kind` is `skill` / `agent` / `hook`. Can be given more than once) |
| `--include <kind>:<name>` | Remove from the exclusion record and install again |
| `--yes`, `-y` | Skip the interactive prompts and proceed with the defaults |
| `--help`, `-h` | Show help |
| `--version`, `-v` | Show the version |

## Behavior

The view of each agent is **merged non-destructively, file by file rather than directory by directory**. Existing settings and
files you wrote are not polluted.

Claude view (`--agent claude|both`):

- **`.claude/` (skills / agents / hooks / rules)**: creates and updates only the files that STDD distributes.
  - Files you wrote (that do not collide with STDD paths) are kept as they are.
  - A file you placed at an STDD path under the same name is **skipped, not overwritten** (you are prompted to check it manually).
  - STDD files you edited (tailored) are **kept** (use `--force` only if you want the latest version).
  - Old STDD files that are no longer distributed (and not edited) are cleaned up.
- **`.claude/settings.json`**: **deep-merged**. `permissions.allow` / `enabledMcpjsonServers` /
  `hooks` are merged as a union, your value wins when scalars conflict, and only missing STDD settings are added.
  The default model of the main conversation (`model: opus`) is also added only when `model` is not set.
- **`.mcp.json`**: generated if missing; an existing one is kept.

Codex view (`--agent codex|both`):

- **`.agents/skills` (same SKILL.md standard), `.codex/agents` (TOML), `.codex/hooks` + `.codex/hooks.json`**:
  the same non-destructive merge as the Claude view (collisions skipped, tailoring kept, orphans cleaned up).
- **`AGENTS.md`**: the spec-first rule is **injected non-destructively** in a marker block (`STDD:BEGIN/END`). The existing text is kept and only the block is updated (idempotent).
- **`.codex/config.toml` (MCP)**: generated if missing; an existing one is kept.

Common:

- **`.stdd.config.yml`**: generated if missing; an existing one is kept (the `project.language` line is rewritten only when `--lang` is given).
- **`docs/`**: created if missing.

### Switching the language later

Run `stdd init --lang en` (or `ja`) again, and the templates you have not edited are replaced with the version in the selected language.
Edited templates are kept and reported. Specs you have already written are not translated. The language of the conversation does not depend on this setting; it is the language you speak to the agent in.

### Keeping deleted files from coming back (exclusion record)

If you delete skills / agents you do not need, or remove the registration of a hook, and then run `stdd init` again,
they do not come back. What not to install is recorded in `.stdd/exclusions.json` and applied to both views.

```json
{
  "skills": ["kaizen"],
  "agents": [],
  "hooks": ["pre-push-check"]
}
```

- **Recorded automatically**: if all files of a skill / agent recorded in the manifest are gone, it is taken as deleted by you and recorded.
  The same applies when you remove the registration of an STDD hook from `.claude/settings.json` (the names of the hooks registered last time are kept in `settingsHooks` in the manifest).
  If you deleted the whole view (none of the recorded items remain), it is treated as a fresh installation and nothing is recorded.
  If only some files of a skill are gone, it is not treated as a deletion, and the files are created again.
- **Recorded explicitly**: specify it as in `stdd init --exclude skill:kaizen`. This works from the first installation.
  Unedited files of the recorded skill / agent are deleted, and edited files are kept and reported.
- **Excluding a hook** removes only its registration (`.claude/settings.json` for Claude, `.codex/hooks.json` for Codex).
  The script itself is kept, because other procedures may call it.
- **To restore**, run `stdd init --include skill:kaizen`. You may also edit the record file directly.
- Commit the record file to the repository. Everyone on the team can then reinstall with the same configuration.

Hook registrations are matched by name (`hooks/<name>.sh`). Registrations you changed (such as a different `timeout`) are kept, and
the STDD registration is not added on top. Registrations of hooks that are no longer distributed are removed.

### Marking what came from STDD

You can identify installed files as "from STDD" by the following.

- **manifest**: Claude = `.claude/.stdd/manifest.json`, Codex = `.stdd/codex-manifest.json`. Records the relative path, `sha256` and `source: "stdd"`
  of every installed file (used for diffs on update, edit detection, and a future uninstall).
- **frontmatter marker**: `source: stdd` is added at the top of each skill / agent in the Claude view.

## License

Apache License 2.0
