---
name: mavos-add-feature-flag
description: Use when adding a new MavOS feature flag (enum in mavos-types + seed in mavos-db) for a Jira ticket.
---

# Add a MavOS feature flag

1. Pick ID: fetch both `mavos-types` and `mavos-db`; grep ALL remote branches (incl. `origin/release/*` and open feature branches) for `FeatureFlag` enum values and `add_feature_flags.sql` rows. Take next free ID; never reuse commented-out IDs. Open PRs often hold the next IDs (MV-14700: main ended at 53, open PRs held 54 and 55, so 56 was taken). Confirm holders are still open: `gh pr list -R Mav-Dev-MavOS/<repo> --head <branch> --state all`.
2. Create worktrees off `origin/main`: `git -C mavos-types worktree add -b <branch> ../mavos-types__worktrees/<slug> origin/main` (same for `mavos-db`), then `git branch --unset-upstream` in each so a bare push cannot target main.
3. `mavos-types/src/core/stores.ts`: add `NAME = '<id>'` at end of `FeatureFlag` enum (SCREAMING_SNAKE_CASE).
4. `mavos-db/scripts/seed_data/add_feature_flags.sql`: add row `(id, 'NAME', 'description', 0)` (mind trailing commas; name<=50, desc<=250 chars). Do NOT add a `feature_flag_stores` row (e.g. `(id, 1011)`) by default: store 1011 is a PILOT store and that row turns the flag ON there (MV-13056 had to be reverted for this). Add a store row only if the ticket explicitly asks for a pilot store.
5. Verify types: `ln -s ../../mavos-types/node_modules node_modules`; `npx prettier --check src/core/stores.ts`; `npm run check-license-header`; remove symlink. (tsc errors about *AutoGen.json are unrelated, need build.)
6. Commit `feat: MV-XXXX add NAME feature flag` in each repo; do not touch package.json version (CI auto-tags on merge). Push with explicit refspec `git push -u origin <branch>:<branch>`. Open PRs types first, then db, using each repo's `.github/pull_request_template.md` (Jira Ticket / Context / Changes / Additional Notes / Checklist), base `main`.
7. If the ID skips numbers, say so in the Additional Notes of BOTH PRs, naming the open PRs that hold the skipped IDs (types and db PR numbers). In MV-14700 two reviewers asked "why 56 not 54?" on every thread because the body only said the ID matched the other PR. Gaps are harmless; a duplicate ID would overwrite the other flag's row in the seed MERGE.
8. FE: no work until first consumer; that PR bumps `mavos-types` tag in package.json and uses `checkFeatureFlag(FeatureFlag.NAME)` from `src/utils/featureFlags`, mocking it in jest tests.
9. BE reads flag via `dbo.feature_flag_is_enabled_for_store(storeId, id)`; ID is the contract.
10. Removing a store row later: delete the line from the `feature_flag_stores` MERGE; NOT MATCHED BY SOURCE soft-deletes it, and `post_deploy.sql` re-runs the seed each deploy. Fix every branch that carries it (main and active `release/*`).
11. Replying to PR review threads: `gh api -X POST repos/Mav-Dev-MavOS/<repo>/pulls/<n>/comments/<comment_id>/replies -F body=@file`. Get comment IDs from `gh api repos/.../pulls/<n>/comments`.
