# CLAUDE.md: codebase map

Interstellar Contractor (repo `spaceminer`, old names Galaxy at Large and Beltbreaker): a top-down voxel space career game in **Godot 4.8** (GDScript). Every session loads this file, so keep it under 8 KB. Look things up, don't read the docs whole:

- `grep -i <word> docs/MAP.md`: which file, art kit or screenshot script does it. One line each.
- `grep -i <word> docs/SYSTEMS.md`: how a system works (save keys, hooks, traps, how to add one).
- `DEVELOPMENT_ROADMAP.md`, `docs/galaxy/`: design history and the galaxy plan (tick `GALAXY_PROGRESS.md` in galaxy PRs).

Add or move a module: one line in its section of `docs/MAP.md` and one entry in `docs/SYSTEMS.md`, never a longer line here. On a merge conflict in those two, take main's side and add your lines again.

## Layout

| Path | What |
|---|---|
| `godot/game.gd` | Main node `g`: state schema (`new_state`), main loop (`sim_step`), startup in `_ready` (creates every module as `g.<name>`), dev flags |
| `godot/content.json` | Generated data. **Edit `tools/content*.py` and run `python3 tools/content.py`**; CI fails on drift. Early indices are saved as ints: never reorder |
| `godot/src/<area>/` | One module per system (below) |
| `godot/src/tests/` | Headless test suites and probes |
| `art/voxel/pipeline/` | Python scripts that build every voxel model, a file per kit. New ones build on `finer.py`. Some run in order: after rebuilding a hull `ship_parts`, `hull_fittings`, `wings`, `rcs`; after changing a cape, torso, pack or gun `cloth`, `carry`; after adding a gun `gun_mods` |
| `godot/tools/` | Screenshot and film scripts (`*_shot.gd` in the game, `*_sheet.gd` for models side by side, `*_tour.gd` for places) |
| `tools/` | `content.py` (data and stories), `audio.py`, `score*.py` (music), `posters*.py`, `broadside_cards.py`, `graffiti.py`, `brand*.py`, `release.py` (CI), `test.sh` |
| `changes/` | Patch-note fragments, one per PR |

## Systems (`godot/src/`)

Modules are `RefCounted` classes built with `.new(g)` and reached as `g.<name>` (some names differ from the file: see the map). They talk through `core/bus.gd` and keep save data in `core/stores.gd`. `content.json`, `game.gd` and `ui/ui.gd` are shared by almost everything: keep edits there small.

| Folder | What is in it | Test groups |
|---|---|---|
| `core/` | saving, loading, scenes, purchases, ship upgrades, controls, sound and music, records, performance, developer mode (F8) | core, rework, records |
| `galaxy/` | the galaxy and its simulation, news, routes and gates, navigation, fleet battles, motherships, criminal bases, planets from space, the captains you get to know | galaxy, core, hunts, nav, scenarios, finale, msiege, legacy, act3, light, hands, dens, hollow, captains |
| `flight/` | your ship, dogfights, damage and fires, guns, abilities, fuel, cargo hold, lightspeed, traffic and how it reacts to you, travel events, the wild animals of space | core, rework, raids, mining, wildlife, reactions, dockside |
| `careers/` | jobs of every kind, story, economy and trade, ship auctions, mining and salvage, law and crime, crafting, home base, what dying costs | casting, core, rework, missions, offers, runs, side, war, raids, hunts, flagship, goals, freight, cargo, auctions, crime, trade, drops, sraid, ladders, labs, haunts, logbook |
| `onfoot/` | walking, fighting and sneaking: guns, armour sets and their powers, enemies, bosses, loot, people's looks | rework, suits, area, ground, boosts, highs, bosses, once, duels, guns, blades, powers, beasts, robots, wreckers, company, crew, mates, tales, everyday, vault, sneak |
| `planets/` | biomes, wildlife, giant beasts, cities, outposts, landing, ground missions, weather, adverts | planets, outposts, beasts, streets, roofs, giants, relay, lake, walk, bighunt, fields, big, wear, wonders, camps |
| `stations/` | stations, shops, hangars, lifts, trams, your base inside, mission sites in space, aboard motherships and criminal bases | rework, core, area, flagship, aboard, station, deep, mend, festivals, museum, harbour, prison, deadweight, larder, hideout, shift, deeplife, ownpets |
| `factions/` | factions, reputation, war ranks, diplomacy, colonies, faction looks, trust with the peaceful aliens (Oruun, Thessil) | core, diplomacy, kith, thessil, joint, fermata |
| `puzzles/` | Beam Relay rules and chambers | puzzles |
| `broadside/` | the card game: rules, a card for every ship, its opponents, the cups that go from station to station, the table on the screen | broadside, cups |
| `arcade/` | old arcade machines, pool, darts, shooting galleries and drone races in a few places | arcade |
| `casino/` | the Perihelion, the only casino: its games, tables and place in space | casino |
| `progression/` | plans, goals, codex, the tutorial, your first ship, what opens when | core, goals, rework, opening |
| `ui/` | HUD, windows (`win_*`), menus, maps, cards. `stage3d` draws live 3D in any menu; a new kind of job needs a row in `job_model`, goods go through `ware_model`, Wristlink pages through `page_stage` ("3D in menus" in `docs/SYSTEMS.md`) | ui, rework, marks; also `godot/tools/ui_sweep.gd` |
| `art/` | voxel drawing, liquids, explosions, energy, adverts, ship parts and effects | core, air |

## Testing

Run only the groups near your change; CI runs the full suite on every PR, in four parts side by side. From the repo root:

```bash
tools/test.sh                        # list groups and suites
tools/test.sh missions marks         # whole groups
tools/test.sh test_jobs              # one suite, in every group that has it
tools/test.sh galaxy.test_strategy   # one suite in one group
```

- First run after a fresh clone: `godot --headless --path godot --editor --import --quit`. It takes about 20 minutes, so skip it for work that needs no game run (docs, data, Python art).
- Suites start from fixed seeds (`fresh()` in `tests.gd`) with one frame between them; seed any new module-level RNG there too. A new suite file needs `suites()` and an entry in `GROUPS` in `tests.gd`.
- Timing checks take the best of three samples. Probes (`--balance`, `--audit`, `--travel`, `--mission-bot`, perf flags) are listed in `docs/SYSTEMS.md`.
- CI (`.github/workflows/build.yml`, called by `godot.yml` for PRs, `release.yml` and `pages.yml` for main): validate `content.json`, import, compile every script, then the full suite in four parts and the web export, side by side. Code that already passed is not tested again. Suites must not depend on what ran before them.

## Conventions

- Amounts of credits: `"₢%s" % g.fmt(x)`, the sign before the number, never "CR" (glyph: `tools/credit_sign.py`).
- **Every PR adds `changes/<topic>.md`** with `bump: patch` (fix, small change) or `bump: minor` (stage or feature) and one short player-facing line per change, starting with `- `. Don't touch the version or `CHANGELOG.md`: on merge, `release.yml` bumps the version, writes the changelog, tags, publishes the GitHub release and redeploys Pages.
- Work is tracked as GitHub issues with `area:` labels (`CONTRIBUTING.md`). PR body: `Closes #<issue>`.
