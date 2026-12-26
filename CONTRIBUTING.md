# Working on Interstellar Contractor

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
- Run the tests near your change: `tools/test.sh <group>` (groups are in `CLAUDE.md`, the file map in `docs/MAP.md`). CI runs the full suite.

## Code map

Scripts live in `godot/src/`, one folder per area, matching the `area:` labels. Two tickets in the same folder are the ones most likely to conflict, so check the board first.

| Folder | Area label | What's in it |
|---|---|---|
| `core/` | tech | Event bus, stores, saves, database, loading, scenes, purchases, perf and dev tools, audio |
| `galaxy/` | galaxy | Universe, galaxy generation, sim and map, planets, backdrop, asteroid belts, discoveries |
| `flight/` | flight, combat | Your ship, piloted combat, fleet combat, fuel |
| `careers/` | careers, economy, missions, law | Merchant, miner plots, salvage, explorer, merc and pirate, law, contraband, missions, trade, economy, industry, drones, claims, home base |
| `onfoot/` | on-foot | Your character and on-foot contracts |
| `stations/` | stations, interiors | Docking, hangar, exchange interior, shops, ship layouts, derelicts |
| `factions/` | factions | Factions, diplomacy, colonies, faction tech and styles, endgame |
| `progression/` | | Plans (shop schematics and retrofits), achievements, goals |
| `ui/` | ui | `ui.gd` (theme, helpers, window frame), `hud.gd`, one `win_*.gd` per group of windows, menus, minimap, touch |
| `art/` | art | Voxel engine, sprites, world drawing, mining and world effects |
| `tests/` | tech | Smoke tests and balance probes |

`game.gd` (the main node) and `ui.gd` keep thin forwarders for functions that moved out, so `g.buy_unit(...)` and `g.ui.build_jobs()` still work. New code can call the module directly (`g.purchases`, `g.ui.w_industry`).

`content.json`, `game.gd` and `ui.gd` are shared by almost everything. Keep edits there small and merge often.

Dev check for the interface: `godot --headless --path godot -s res://tools/ui_sweep.gd` opens every window and settings page and prints `ui sweep: N windows opened`; any `SCRIPT ERROR` above that line is a broken window.
