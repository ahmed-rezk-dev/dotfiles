---
name: mavos-types-build-before-pr
description: "Use whenever making changes in the mavos-types repo (new types, feature flags, enums) before committing or opening a PR: build locally, commit tracked dist/, and mark the PR as an enhancement."
x-omp-provenance:
  generator: learn
  created: 2026-12-03T20:24:12.359Z
  updated: 2026-12-03T20:24:12.359Z
  sessions:
    - 01a23d92-d961-7204-acd7-9b86cd449ba5
  projects:
    - /Users/ahmed.rezk/method/mavos
---

# mavos-types: build locally, commit dist, mark as enhancement

`dist/` is tracked in git and consumers install `github:Mav-Dev-MavOS/mavos-types#vX.Y.Z`, so the compiled output must be part of the PR.

## Steps
1. Make the `src/` change (bump `version` in package.json if the change is released as a new tag).
2. Build locally in the mavos-types checkout/worktree: `npm run build` (runs add-license-header, `node openApi`, `tsc --noEmit`, `bunchee`). Do not skip; CI does not build for you.
3. Confirm `git status` shows changes under `dist/{core,helpers,openapi,jsonSchema}/index.{js,mjs,esm.js,d.ts}` (and that gitignored `src/openapi/openApiAutoGen.json` / `jsonSchemaAutoGen.json` are not staged).
4. Commit src + dist together (or dist as a follow-up commit on the same branch) BEFORE pushing/opening the PR.
5. In the PR body, state explicitly that this is an **enhancement**, and apply the `enhancement` label/type if the repo has it. Mention that dist was rebuilt locally.

## Gotchas
- Husky/license hooks in fresh worktrees may need `npm install` first (see mavos-store-services-worktree-commit / mavos-frontend-commit-hook-workarounds).
- Frontend/backend consumers with a stale `node_modules/mavos-types` will fail tsc until reinstalled at the new tag.
