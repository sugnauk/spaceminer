# Handoff: three reworks from the second content audit

Angus approved all three (audit doc: https://claude.ai/artifact/MUUk8i2VHqnTc1oa8qTwPD). Branch: `claude/project-thread-39tdmb`. Ship them as one PR with a `bump: minor` fragment in `changes/`, then delete this file before merging.

## 1. Fold Corp > Military into Corp > Fleet (done, compiles; full suite not yet run)
- `combat.gd`: one order per planet (`war_order`: guard / escort), `based_cap` (12, +6 fortress, +4 Great station), no doctrines or command points; `navy()` folds old fleets into one.
- `win_factions.gd` `build_warships()` is shown under Corp > Fleet (`ui.gd`); Military tab removed from `routes.gd` (old ids route to Fleet). Tests updated.

## 2. Drop belt clearance pay (done, compiles; full suite not yet run)
- No BELT CLEARED reward/banner, no royalties (old held royalties still collect), no x1.25 tax for cleared belts. `w.done` is still set (ring art, contract board).
- Industrial ring (the commercial station's megastructure) now gives +25% sale prices and +50% station taxes there (was x3 royalties). Tests updated.

## 3. Merge Corp > Plans into one Ship > Blueprints tab (not started)
- `src/ui/routes.gd`: rename Ship tab "craft" label "Recipes" to "Blueprints"; remove "plans" page from Corp; map "plans", "schematics", "retrofits", "research" features to "craft".
- `src/ui/hub_apps.gd` `build_recipes`: add the factory blueprints and retrofits sections from `src/ui/win_industry.gd` `build_plans` (owned, where sold, buy here). Remove `build_plans` from ui.gd build_page.
- Reword "There is no research" to say where blueprints and retrofits are sold.
- Tests: `tests_rework.gd` hub reachability lists old ids "research" etc.; they must still route.

## Checks before the PR
- `python3 tools/content.py` (CI fails if content.json differs)
- `godot --headless --path godot -- --smoke` (4150 checks passed on v0.78.1)
- `godot --headless --path godot -s res://tools/ui_sweep.gd` (no SCRIPT ERROR)
- Per project rules: patch notes in `changes/`, auto-merge when green, rebase onto main first.
