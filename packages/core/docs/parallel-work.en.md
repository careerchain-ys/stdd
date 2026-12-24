<!-- translation-of: parallel-work.md sha256:dfb9f68072ed84aa890273b410d6c5e92b08689127f235c70b6f439fc5f1451c -->
> This is a translation. The Japanese original is [parallel-work.md](./parallel-work.md).

# Discipline for parallel work

A chapter of the STDD methodology ([`stdd-methodology.en.md`](stdd-methodology.en.md)). It defines the discipline for avoiding damage to each other's changes, and duplicated work,
when several sessions or agents work in the same repository at the same time.

## 1. Purpose

With AI agents, it becomes normal for one developer to run several sessions in parallel. Within a single session, too,
an orchestrator launches several specialized agents at the same time. Three problems tend to occur.

- **Lost changes**: in a shared worktree, one agent runs a command that stashes or discards changes, and wipes out the
  uncommitted changes of another agent.
- **Mixed-in changes**: changes staged by another agent, or files it is still writing, slip into your own commit.
- **Duplicated work and conflicts**: you start without noticing that another session or an open PR is changing the same files, and
  hit conflicts when merging. Or the same issue is worked on in two places.

All of these are hard to notice, because tests and checks pass at the time, and they lead to rework later.

## 2. Discipline

### 2.1 One worktree per session

- Separate the worktree (`git worktree`) and the branch for each session. Do not run several sessions in the same worktree.
- Create worktrees with an **absolute path** based on the main worktree (the cloned directory). With a relative path, the worktree may be created nested inside
  another worktree that you had just moved into. A nested worktree disappears together with its parent when the parent is cleaned up.
- When running agents in parallel within one session, too, do not run **an agent that commits by itself** (such as one in charge of implementation)
  in parallel in the same worktree as other agents. To run them in parallel, separate the worktrees.

### 2.2 Check for overlap before starting

- Before starting, check whether the files you plan to touch overlap with **changes in other worktrees** or **changes in open PRs**
  (use the script in §3).
- If there is an overlap, agree on how to divide the work with the person in charge of the other work before starting. Do not resolve it by editing files in the other worktree directly.
- For work that starts from an issue, check who the issue is assigned to, and assign it to yourself before starting.

### 2.3 Do not use commands that stash or discard changes in a shared worktree

Treat a worktree as shared with other agents. The following commands wipe out other agents' uncommitted changes or
move them elsewhere, so do not use them. Do not use them even when erasing is not the purpose (for example, to return to the original state before editing).

- `git stash` (including `push` / `pop` / `apply`; the stash is shared by all worktrees)
- `git checkout -- <path>`, `git restore`, `git reset --hard`
- `git clean`

Use the following instead.

| What you want to do | How |
| --- | --- |
| Bring a file to the desired state | Edit the relevant part of the file |
| See a past version of a file | `git show <rev>:<path>` |
| Run a past state to compare | Check it out into another worktree with `git worktree add` |
| Confirm whether it also fails before the change | Leave it to the orchestrator (or the user), who knows what is running in parallel |

### 2.4 Do not mix other people's changes into a commit

- Stage by specifying paths (`git add <path> ...`). Do not use `git add -A`, `git add .` or `git commit -a`.
- Run `git commit` right after `git add`. Do not do other work while changes are staged (there is one staging area per worktree, and
  the staged content ends up in another agent's commit).
- Before committing, read `git status` and check that no files you did not touch are mixed in.
- Split the results of agents that ran in parallel into a separate commit per agent.

## 3. Automation

### 3.1 Detecting overlap

`.claude/hooks/work-overlap.sh` detects overlap between the files you touch and other work (it is not registered as a hook; call it before starting).

```bash
# Before starting: specify the files and directories you plan to touch
bash .claude/hooks/work-overlap.sh --path <path> [--path <path> ...]

# During work / before the PR: check the changes in the current worktree (the diff from the primary branch and uncommitted changes)
bash .claude/hooks/work-overlap.sh
```

- What it looks at: in other worktrees, the diff from the primary branch (`project.primary_branch`) and uncommitted changes (including untracked files); and
  the files changed in open PRs (using `gh`; the PR of the current branch is excluded).
- A directory you specify overlaps with the files under it.
- Exit codes: 0 means no overlap, 2 means overlap found, and 1 means invalid arguments or a read failure. If even one source cannot be read, it does not say
  "no overlap". To skip checking PRs, add `--no-pr`.
- It does not rewrite the index of other worktrees.

### 3.2 Limits

- Running sessions themselves are not visible. Overlap with a session that has not changed anything yet cannot be detected.
- The primary branch is used as it is in the local tracking branch (`origin/<primary_branch>`). If it is old, the diff comes out wider than it is, so run `git fetch` first if needed.
- It reads at most 200 open PRs. If it reaches 200, it fails because the list may have been cut off.
- Checking the assignee of an issue is not automated, because how issues are linked to work (branch names, PR bodies, project boards, etc.)
  differs with how each project operates.
- There is no hook yet that detects the use of the commands in §2.3 and §2.4.
