---
name: remove-worktree
description: |-
  Automatically identifies and removes the worktree environment used by the current session (worktree directory + devcontainer + related resources). Safely handles determining the INSTANCE_ID, checking for uncommitted changes, and running `./scripts/remove-worktree.sh`.
when_to_use: |-
  When the user asks to clean up the development environment: "remove worktree", "delete the worktree", "clean up the worktree", "stop the devcontainer", "clean up the environment", 「worktree破棄」「worktree削除」「worktreeを片付けて」「devcontainerを停止」「環境を片付け」.
allowed-tools: Bash, Read
---

# Worktree removal skill

Automatically identify and remove the worktree environment used in the current session.

## 1. Determine the current worktree number

Check the current working directory with this command:

```bash
pwd
```

- If it contains the form `worktree-N`, N is the INSTANCE_ID
- Otherwise (e.g. the project's main worktree), check "Additional working directories" in the Environment information and identify the INSTANCE_ID from the entry that matches `worktree-N`
- If there are several, ask the user

## 2. Check active worktrees and related containers

```bash
for i in 1 2 3 4; do
  dir="../worktree-${i}"
  if [ -d "$dir" ]; then
    branch=$(git -C "$dir" branch --show-current 2>/dev/null || echo "unknown")
    container=$(docker ps -a --filter "label=devcontainer.local_folder=$(cd "$dir" && pwd)" --format "{{.Names}} ({{.Status}})" 2>/dev/null || echo "none")
    echo "  worktree-${i}: branch=${branch}, container=${container:-none}"
  fi
done
```

## 3. Check for uncommitted and unpushed changes

Check with the INSTANCE_ID you identified:

```bash
git -C "../worktree-<INSTANCE_ID>" status
git -C "../worktree-<INSTANCE_ID>" log <primary_branch>..HEAD --oneline 2>/dev/null  # <primary_branch> = project.primary_branch in .stdd.config.yml
```

## 4. Remove

```bash
./scripts/remove-worktree.sh -i <INSTANCE_ID>
```

By default, Docker images are kept to speed up the next start.
With `--clean`, images are removed too, for a complete deletion.

## 5. Check after removal

```bash
docker images --format "table {{.Repository}}\t{{.Tag}}\t{{.Size}}" | grep -E "REPOSITORY|vsc-<project_name>"
docker volume ls --format "table {{.Name}}" | grep -E "NAME|<project_name>|dind"
```

## Notes

- Check beforehand that there are no uncommitted changes
- Check that there are no branches with commits not yet pushed
- Docker images are kept by default (to speed up the next start)
