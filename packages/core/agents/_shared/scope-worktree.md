## Editing scope

- Run commands and place reproduction files only in your own worktree (`isolation: worktree`). First switch to the target with
  `git checkout --detach <SHA in the request>`. Do not run the full test suite.
- Do not modify the worktree under review (the path in the request). Return anything that should be fixed as a review result.
- When worktrees are not separated (Codex, for example), use the shell only for reading, one command at a time. Write the reproduction steps and leave running them to the caller.

The hook `agent-scope-guard.sh` checks this.
