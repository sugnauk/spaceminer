# Working on Beltbreaker

Several people and Claude threads work on the game at once. The ticket board keeps that from colliding.

## The board

- Every piece of work is a GitHub issue: https://github.com/sugnauk/spaceminer/issues
- Each issue has one or more **area** labels (`area: galaxy`, `area: stations`, ...) and a milestone (`v0.23.0`, `Backlog`).
- Status labels: `status: in progress` (someone is on it), `status: blocked` (waiting on a decision or another ticket), `status: needs design` (agree the design with Angus first).

## Before you start

1. Search open and closed issues for the feature. If it exists, work on that issue; don't open a second one.
2. Check nothing `status: in progress` touches the same files (see the code map below). If something does, coordinate first.
3. Claim the issue: add `status: in progress` and comment with your branch name.

## When you open a pull request

- Put `Closes #<issue>` in the PR body so the issue closes on merge.
- Add a patch-note fragment in `changes/` (see `changes/README.md`). CI bumps the version, writes the changelog and publishes the release when it merges.
- Run the smoke tests: `godot --headless --path godot -- --smoke`.

## Code map

Which files belong to which area. Two tickets in the same area are the ones most likely to conflict.

| Area | Files |
|---|---|
| tech (core) | `game.gd`, `src/bus.gd`, `src/stores.gd`, `src/save.gd`, `src/storage.gd`, `src/db.gd`, `src/loader.gd`, `src/scenes.gd`, `src/build_info.gd`, `src/tests*.gd`, `src/*_probe.gd`, `tools/` |
| galaxy | `src/universe.gd`, `src/galaxy*.gd`, `src/procgen.gd`, `src/planet_view.gd`, `src/background.gd`, `src/rocks.gd`, `src/far_rocks.gd` |
| flight / combat | `src/ship.gd`, `src/pilot.gd`, `src/combat*.gd`, `src/shot.gd`, `src/fuel.gd` |
| stations / interiors | `src/exchange_dock.gd`, `interior/` |
| careers / economy / missions / law | `src/merchant.gd`, `src/plots.gd`, `src/salvage.gd`, `src/explore.gd`, `src/merc.gd`, `src/trade.gd`, `src/economy.gd`, `src/industry.gd`, `src/fleet.gd`, `src/claims.gd`, `src/jobs.gd`, `src/law.gd`, `src/contraband.gd` |
| factions | `src/factions.gd`, `src/diplomacy.gd`, `src/colonies.gd`, `src/ftech.gd`, `src/faction_style.gd`, `src/endgame.gd`, `src/goals.gd` |
| ui | `src/ui*.gd`, `src/front_menu.gd`, `src/loading_screen.gd`, `src/minimap.gd`, `src/touch.gd`, `src/font.gd`, `src/reward_layer.gd` |
| art | `src/voxel*.gd`, `src/sprites.gd`, `src/draw.gd`, `src/mining_fx.gd`, `shaders/`, `assets/`, `../art/` |
| racing | `src/race_*.gd` |
| audio | `src/audio.gd`, `tools/audio.py` |

`content.json` and `ui.gd` are shared by almost everything. Keep edits there small and merge often.
