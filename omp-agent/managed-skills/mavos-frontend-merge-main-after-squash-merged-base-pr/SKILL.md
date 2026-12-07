---
name: mavos-frontend-merge-main-after-squash-merged-base-pr
description: "Use when a mavos-frontend branch was built on top of another PR branch (stacked) and that base PR got squash-merged into main, so git merge origin/main conflicts in files the base PR added."
---

# Merging main into a branch whose base PR was squash-merged

Symptom: `git merge origin/main` gives add/add and content conflicts in every file the base PR touched, because main holds the squash commit, not the base branch's commits.

## Recipe (verified on MV-13802 after MV-13935 / #711 was squash-merged)
1. `git fetch origin`. Check `git log HEAD..origin/<own-branch>`: GitHub "Update branch" may have added a remote merge. `git merge --abort` any half-done merge, then `git merge --ff-only origin/<own-branch>`.
2. Merge the base PR branch's latest tip first: `git merge --no-edit origin/<base-branch>`. Reviewers often pushed fixes after you branched; skipping this makes the next step revert them.
3. Dry run: `git merge-tree --write-tree --name-only --merge-base=origin/<base-branch> HEAD origin/main`. Exit 0 and one tree hash means it is clean. Using the base branch tip as merge base is what removes the squash conflicts.
4. Build the merge commit with that tree (two parents, normal history):
   ```
   git merge -s ours --no-commit origin/main
   git read-tree --reset -u <tree-hash>
   ```
5. Check for doubled edits against main for any file you also changed there (for example a license header both sides added): `git diff --cached origin/main -- <file>`. Take main's version with `git show origin/main:<file> > <file>; git add <file>`.
6. Verify: `npm run check-license-header`, `npx tsc --noEmit`, related jest. If tsc errors are in files you did not touch, `mavos-types` in node_modules is stale: `npm install --no-save --no-audit --no-fund --ignore-scripts "github:Mav-Dev-MavOS/mavos-types#<tag from package.json>"` (the worktree node_modules must be a real dir).
7. `git commit` (default merge message), then `git push` alone and confirm `git status -sb` shows no ahead count.

After this the PR diff against main shrinks to only your own commits.
