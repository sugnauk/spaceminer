# CLAUDE.md: codebase map

Galaxy at Large (repo `spaceminer`, old name Beltbreaker): a top-down voxel space career game in **Godot 4.8** (GDScript). This is the short map: go straight to the files it names. For a system's details (save keys, hooks, stage history) read its section in `docs/SYSTEMS.md`. Keep both current when you add or move a system.

## Layout

| Path | What |
|---|---|
| `godot/game.gd` | Main node `g`: state schema (`new_state`), main loop (`sim_step`), startup in `_ready` (creates every module as `g.<name>`), dev flags |
| `godot/content.json` | Generated data. **Edit `tools/content*.py` and run `python3 tools/content.py`**; CI fails on drift. Early indices are saved as ints: never reorder |
| `godot/src/<area>/` | One module per system (below) |
| `godot/src/tests/` | Headless test suites and probes |
| `art/voxel/pipeline/` | `fine_hulls` + `fine_small` + `fine_fighters` + `fine_medium` + `fine_large` + `fine_capital` + `fine_kit` + `fine_wear` (player ships in the fine style), `fine_fleets` + `fine_vharr` + `fine_rust` + `fine_concord` + `fine_war` (faction warships in the same style), `hull_fittings` (turrets, radiators, dishes on hulls), `ship_guns` (fitted ship guns by type and size). Voxel kits by place: `city`, `city_depth` (street depth), `deserted`, `facility`, `bunker`, `breach`, `prison`, `cargo` (all crates that move, cargo pods, cargo and loader drones, loader robot), `base_depth` (base, hangar and claim depth), `walls` (base walls per location, shared station, hangar and ship walls), `furnish` (shop decor, base location pieces), `props` (small everyday props: crates, barrels, terminals, vending, seats), `docking` (landing gear, deck clamps, thruster flames, dust, space door, roof iris, entry fire), `gates`, `shield_pylon`, `orbital` (satellites and orbital debris), `wreckage` (fireballs, flames, broken flagships), `spacefinds` (goods, pods, relic site, caches, veins, meteors), `energy` (lightning, beams, plasma, shields, portals), `strikes` (gun rounds, hits, mining bite, rock dust, gravity rings), `showroom` + `shipworks` + `shops` (station shop fittings, ship parts; barber, clothes, food), `atelier` (hub base furniture), `lab` (field engineering puzzles), `site_depth` (mission sites and puzzle chambers), `ship_cabin` (ship interiors, a kit per maker), `ship_depth` (their deck channels, hull frames), `wild_depth` (open ground on planets), `depth` (station hall terraces, channels, columns), `shop_depth` (shop floors, stages, trenches, walls, rails), `sales` (Ship Sales Hall: each maker's floor, walls, sign and showpiece; ship stands), `armoury`, `guns` (every personal gun's models), `food` (a dish per food), `figure` (the one body shape every person, suit and outfit is drawn on), `folk` (everyone else on foot: outfits by job, arm poses, heads), `enemies` (on-foot enemies, drone, turrets), `robots` (your fleet's drones, haulers and mining machines), `companions`, `ground_vehicles` (rover), `actions` (on-foot action poses, falls, hand tools and effects), `suits`, `looks` (heads, hair, clothes) |
| `godot/tools/` | Dev and screenshot scripts (`*_shot.gd` incl. `ui_shot.gd` for any window, `prop_sheet.gd` for small props, `port_film.gd` for frames of a docking or landing, `machine_shot.gd` for robots and the rover, `*_sheet.gd`, `ui_sweep.gd`, `plan_sheet.gd`); usage in `docs/SYSTEMS.md` |
| `tools/` | `content.py` (data), `release.py` (CI release), `audio.py`, `brand*.py`, `test.sh` |
| `changes/` | Patch-note fragments (one per PR) |
| The Oruun | `art/voxel/pipeline/oruun_people.py` (people) + `oruun.py` (their quarter); `godot/src/stations/oruun.gd`, `oruun_quarter.gd` (fifth deck at Crossroads), crowd life in `station_crowd.gd` |
| `DEVELOPMENT_ROADMAP.md`, `docs/galaxy/` | Design history per stage; galaxy plan (tick `GALAXY_PROGRESS.md` in galaxy PRs) |

## Systems (`godot/src/`)

Modules are `RefCounted` classes built with `.new(g)` and reached as `g.<name>`. They talk through `core/bus.gd` and keep save data in `core/stores.gd`. `content.json`, `game.gd` and `ui/ui.gd` are shared by almost everything: keep edits there small. Names differ from files where shown (`file → g.name`).

| Folder | Files | Test groups |
|---|---|---|
| `core/` | bus, stores, save (migration, packed belts), db, loader, scenes, purchases, refit, rentals, controls, audio, perf, photo, render_scale, build_info, devtools (dev only), devmode (F8 cheats, god mode) | core, rework |
| `galaxy/` | universe, galaxy (fog, jumps, ownership, `identity()`, `showcase()`), atlas, galaxy_gen, galaxy_sim → `gsim`, galaxy_map, galaxy_events → `gevents`, fleet_battle → `battle` (sieges as fleet battles), battle_goals → `bgoals` (their objectives, capital duel), titans (giant warships of a full siege: parts to shoot off, trench run; wreck fields and cover; models `art/voxel/pipeline/titans.py`), story_finale → `finale` (story chains that end aboard an enemy flagship), conflicts, news, people, routes, gates, finds, map_notes → `mapnotes`, planner, navigator → `nav`, regions, borders, landmarks, rocks, far_rocks, discoveries, planet_view + planet_hd + planet_palettes, space_sprites, background | galaxy, core, hunts, nav, scenarios, finale |
| `flight/` | ship, pilot, dogfight, combat + combat_view + damage, combat_fx → `cfx`, ship_guns → `sguns`, tactics, abilities, foe_abilities → `foeab`, ultimates → `ults` (war charge), ability_fx → `abfx` (how all three look), fuel, hold, haul, interact, lightspeed, region_fx → `rfx`, traffic, purpose, travel_events, aboard | core, rework, raids |
| `careers/` | economy, trade, merchant, market (station stock, freight lots), industry, fleet, claims, plots, salvage, orbit_junk → `junk` (satellites, debris fields and clearance jobs, satellite theft), explore, merc, outlaws, laurels (ships you earn), law (wanted, prison), authority, contraband, smuggling, intel, piracy, brokers, boarding, jobs, mission_log → `mlog`, conflict_jobs → `cjobs`, supply_runs → `sruns`, story, briefing → `brief`, twists, payscale → `pay`, tiers, ladder, crafting, cargo_bay → `cbay`, presence, roles, accounts, base, home, flagship, ownership (ship copies, insurance claims) | core, rework, missions, raids, hunts, flagship, goals |
| `onfoot/` | personal (`WEAPONS`, gun carry; face, hair and hat models come from `heads.py` in the voxel pipeline), ground, gait, acts (action poses and voxel effects on foot: loot, free, hack, cut, mine, heal, fight), gear, foe_look (which model and gun an enemy wears), folk (everyone who isn't you or an enemy: outfit, hands, where they look), loadout, floor_items → `dropped`, suits (armour `SETS`), companions, foot_bot, foot_zoom, area_map, foot_map, wristlink | rework, suits, area, ground |
| `planets/` | capitals + city_gen + city_depth (walls, light strings, cast shadows, air traffic), city_shop, sites, site_map, landing, descent, pad_fly, surface + surface_gen + terrain, night_ops, dropships, wilds, outposts, wild_depth (open ground: outcrops, gullies, landforms, camps, bunkers, caves), claim_depth (footings, trenches, pipe racks, shadows on claims, outposts and landing zones), weather, ground_kit + rover, local_makes, moon_view | planets, outposts |
| `stations/` | exchange + exchange_dock + hall_depth (terraces, channels, columns, shadows), shop_depth (shop stages, trenches, walls, rails), hangar (+ sizes, bay_door, flight_deck, bay_fly), deck_depth (terraces, trenches, trusses, hull and shadows in bases and hangars), hangar_ops, home_base (hub base), base_look (each base location's walls and dressing), ship_editor (workshop: holographic outline of each ship, fit parts), cargo_scene + cargo_panel (base cargo bay), showroom (physical shops), creator (character screen: barber, clothes, armour, mirrors), hull_cut, armoury_wall, contract_board, sales_hall + sales_ui + sales_depth (its makers' floors and walls, ship stands, columns, shadows), shop_items, shop_panel, shop_card, paint_shop, decor_shop, decor + decor_mode, ship_layout, site_layout + site_furnish, derelict, site_twist, site_beam, site_dark, site_power, site_stealth, site_bunker, site_breach, site_finale (the flagship boarding), site_depth (what sites are cut into, platforms, channels, pillars, shadows; kit `site_depth.py`), prison, station_crowd, airlock_seq, panels | rework, core, area, flagship |
| `factions/` | factions, reputation, war_ranks → `wranks`, orgs, influence, diplomacy, ftech, colonies, endgame, faction_style (`CREWS`: police, pirate, hunter and newer Vharr ships; models `art/voxel/pipeline/fine_crews.py`; the player's own Outrider and Gaff, and the Tidewright and Halcyon hulls: `fine_yards.py`) | core, diplomacy |
| `puzzles/` | beam (Beam Relay rules, solver replay), beam_chambers (graded chambers); scene side in `stations/site_beam` | puzzles |
| `progression/` | plans, goals, progress, feats, codex, guided_start → `guided` | core, goals, rework |
| `ui/` | ui (theme, window frame), hud, hud_kit, ui_kit, page_kit (picture cards, stat tiles and portraits for Wristlink pages), ui_style, slot_grid, crate_grid (cargo crates), inv_screen + inv_doll (inventory and loot screen), routes (Wristlink apps), hub_apps, `win_*` windows, app_contracts, mission_marks → `marks`, reward_layer, minimap, touch, front_menu, loading_screen, kiosk, visor, suit_hud, comms (voice cards) | ui, rework, marks; also `godot/tools/ui_sweep.gd` |
| `art/` | voxel + voxel_world, cargo_fx (crates, loader robots, set-down dust), wardrobe (cloth and skin colours of people), interior_light, draw, effects, blasts (3D explosions, broken ships, flames), energy (voxel lightning, beams, plasma in any colour), finds_fx → `ffx` (what you find in open space), strikes (gun rounds, missiles, beams, hits, mining, salvage and tractor effects), mining_fx → `mfx`, machines (moving parts of your fleet and companions), hull_fit, landing_gear (legs, clamps and jets fitted to any hull), port_fx (gas, dust, sparks round a landing ship), clutter, storage | core |

## Testing

Run only the groups near your change; CI runs the full suite (~5 min) on every PR. From the repo root:

```bash
tools/test.sh                        # list groups and suites
tools/test.sh missions marks         # whole groups
tools/test.sh test_jobs              # one suite, in every group that has it
tools/test.sh galaxy.test_strategy   # one suite in one group
```

- First run after a fresh clone: `godot --headless --path godot --editor --import --quit`.
- Suites start from fixed seeds (`fresh()` in `tests.gd`); seed any new module-level RNG there too. A new suite file needs `suites()` and an entry in `GROUPS` in `tests.gd`.
- Timing checks take the best of three samples. Probes (`--balance`, `--audit`, `--travel`, `--mission-bot`, perf flags) are listed in `docs/SYSTEMS.md`.
- CI (`.github/workflows/godot.yml`): validate `content.json`, import, compile every script, full suite, export Windows/Linux/Web.

## Conventions

- **Every PR adds `changes/<topic>.md`** with `bump: patch` (fix, small change) or `bump: minor` (stage or feature) and one short player-facing line per change. Don't touch the version or `CHANGELOG.md`: on merge, `release.yml` bumps the version, writes the changelog, tags, publishes the GitHub release and redeploys Pages.
- Work is tracked as GitHub issues with `area:` labels (`CONTRIBUTING.md`). PR body: `Closes #<issue>`.
