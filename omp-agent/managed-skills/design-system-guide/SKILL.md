---
name: design-system-guide
description: "Use for any mavos-frontend UI work or PR review involving Figma designs, shared components (Button etc.), variants/sizes/colors, design tokens, or prop/!-override styling; living guide for design-system architecture and best practices."
---

# Design system guide (living)

Owner rule: the user is following the design system and wants to stay consistent with **Variants** and **tokens**. This guide grows over time; add new architecture notes and best practices to the sections below (update this skill, do not create a sibling).

## 1. Core rule: suggest options, never patch with props or overrides
When Figma differs from a shared component (Button, TextField wrappers, tags, modals...):
1. Compare the Figma values with the component's existing variants, sizes, colors and Tailwind tokens FIRST.
2. If everything fits, use the variant/size as is.
3. If something does not fit, STOP. Do NOT apply it with a prop, a `!` Tailwind override, an inline `sx`, or an arbitrary class (`tracking-[...]`, `w-[...]`, `text-[20px]`).
4. Present a table (Figma value vs component value) and options, then wait for the user's pick:
   - keep as-is (use the standard variant; note the visual delta),
   - add a new Variant / Size / Color to the component (shared change, state the API shape),
   - add a Tailwind token (state the name; avoid clashing with existing keys),
   - ask Design (the Figma itself may be inconsistent),
   - one-off override (only if the user explicitly chooses it; add a comment saying it is deliberate).
5. Layout-only classes around a component (margins, flex, widths of the container) are fine; styling INSIDE the component (colour, padding, typography, border) is what this rule covers.
6. Before asking Design, check whether the Figma node is a real component instance. A FRAME named `.Base Button` with no `componentId` is a detached copy: its values are probably a one-off, not a variant.

## 2. PR reviews
Flag `!`-overrides, arbitrary-value classes, and colour/padding props on shared components as design-system questions (suggest the same options). Also run the `check-ts-deprecation-hints` skill. Only comment on lines the PR adds or changes.

## 3. How the design team works (verified via Figma REST, 2026-11)
- Tokens are Figma **styles** from a remote library (`remote: true`): colors `Teal/Teal-600`, `Grayscale/Gray-500`; text styles `Desktop/Body`, `Desktop/Body Bold`, `Desktop/XL` (20px/1.1), `Button/Medium` (14px bold, 0.0536em). No node uses bound variables; the variables API returns 403 (plan-limited), so variable existence is unknown.
- Components use variants: `Button` set (properties `Style`, `Size`, `State`, built on internal `.Base Button`), `Horizontal Tab` (`State`, `Selection`), `tag` (`type`). Variant names have typos (`type= error`).
- Library file key is unknown, so the full variant sets are not readable; infer from instances.
- Read nodes with `GET /v1/files/<key>/nodes?ids=...&depth=N`; the response `styles` map resolves style ids to names; `components`/`componentSets` list variant names.

## 4. Verified facts (mavos-frontend)
- `src/components/shared/button.tsx` (Tailwind v3)
  - `ButtonVariant`: FILLED (teal-500), OUTLINED, GHOST, UNDERLINED.
  - `ButtonColor` (axis on top of variant): DEFAULT, TEAL_600, TEAL_500. Colors live in the `COLOR[color][variant]` map so they never conflict with variant classes in CSS order (OUTLINED and GHOST text/border colors were moved out of `VARIANT` into `COLOR.DEFAULT`). TEAL_600 is defined for OUTLINED only (`text-teal-600 border-teal-600 tracking-button`); TEAL_500 for GHOST only (`text-teal-500 tracking-button`, Figma Ghost/Small "Refresh"). A color not defined for a variant falls back to `COLOR[DEFAULT][variant]` (`?? COLOR[ButtonColor.DEFAULT][variant]`, added after PR #711 review); FILLED/UNDERLINED have no color entries, so they ignore `color`. `color` replaces the native HTML `color` attribute in `ButtonProps` (`Omit`).
  - `ButtonSize`: SMALL `px-6 py-2`, MEDIUM `px-6 py-4`, LARGE `px-8 py-5`, XLARGE `px-6 py-6`, WIDE `px-8 py-4` (Figma 16/32).
  - Base is `rounded-full font-bold text-sm`. Figma applies `Button/Medium` tracking to every button, the base `Button` has none (only TEAL_600 / TEAL_500 get `tracking-button`): a known gap.
  - Docs page: `mavosUiLibraryComponents/button/buttonDocumentation.tsx` + `buttonExamples.tsx`: update both when the Button API changes.
  - Existing `!` overrides on Button are rare (`!border-teal-800` in two modals). Do not treat them as precedent for new ones.
- Tables: `shared/customTableContainer.tsx` is the FLAT style (no border, no cell lines, coloured header) and forces `none !important` on borders. For an outlined table (1px #DEDEDE border, 16px radius, row lines) use the plain MUI `TableContainer` with the border inline, as the Work Orders table does (plus `'tbody tr:last-child .MuiTableCell-root': {borderBottom: 'none'}`). Do not add opt-in props that re-add what the shared container strips: PR #711 review made me revert `bordered`/`rowDividers`.
- Tailwind (`tailwind.config.js`) is NOT default: fontSize `xs 12/14, sm 14/16, base 16/19, lg 24/28, xl 28/33`; `xl` is NOT Figma `Desktop/XL`. New tokens: `text-body-xl` (20px/22px = Figma Desktop/XL), `tracking-button` (0.0536em = Figma Button/Medium).
- Teal tokens: 50 #E9FDFF, 100 #B0E4E8, 200 #85CCD1, 300 #5AB3BA, 400 #2C98A0, 500 #00818A, 600 #006970, 700 #004C52, 800 #003538, 900 #00181A. Figma `Teal/Teal-N` maps to `teal-N`. Figma Teal-100 in frames is #C4ECEF, which differs from the config's teal-100 #B0E4E8, so do not map it blindly.
- Figma `Grayscale/Gray-500` (#A1A1A1) = `text-gray-500`, Gray-300 #DEDEDE.
- Figma outline buttons in standard frames use Teal-800 stroke and text; code OUTLINED default is teal-900. The design system itself has gaps; surface them.
- MUI is v7: use `slotProps` (`input`, `htmlInput`), not `InputProps`/`inputProps` (see `check-ts-deprecation-hints`).
- To verify new Tailwind tokens without a login: `npx tailwindcss -c tailwind.config.js -i src/styles/globals.css -o /tmp/tw.css` and grep the class.

## 5. Worked examples (MV-13935, open Work Orders)
- Empty state "Reload Data" button: Figma = detached frame, Teal-600 outline, padding 16/32, 0.0536em tracking; code OUTLINED/MEDIUM = teal-900, px-6, no tracking. First attempt used `!border-teal-600 !text-teal-600 !px-8 tracking-[0.0536em]` and the user objected. Correct flow: show table + options, ask Design (user did and confirmed), user chose a `ButtonColor` axis + `ButtonSize.WIDE` + tokens `body-xl` / `tracking-button`. Result: `<Button variant={OUTLINED} color={TEAL_600} size={WIDE}>`, no overrides.
- Footer "Refresh" button (moved from the header): Figma = Ghost/Small instance, teal-500 text, 0.0536em tracking; code GHOST was teal-900, no tracking. Presented options, user picked extending the color axis. Result: `<Button variant={GHOST} color={TEAL_500} size={SMALL}>`; existing ghost buttons unchanged (DEFAULT re-applies text-teal-900).

## 6. Reading Figma
Use `mavos-figma-rest-read` / `mavos-read-figma-node-rest` for exact values (padding, stroke, text style, icon nodes). Download vector icons with the figma image tool (path must be relative to /Users/ahmed.rezk/method/mavos).

## 7. Add new architecture and best-practice notes here
(Examples to grow into: when a new variant is justified, naming conventions for variants/sizes/colors, token mapping table, icon sourcing rules, empty-state/loading-state patterns, component API stability.)
