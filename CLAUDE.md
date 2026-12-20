# CLAUDE.md: codebase map

Galaxy at Large (repo `spaceminer`, old name Beltbreaker): a top-down voxel space career game in **Godot 4.8** (GDScript). Read this first and go straight to the files below instead of exploring. Keep it current when you add or move a system.

## Layout

| Path | What |
|---|---|
| `godot/game.gd` | Main node `g`: state schema (`new_state`), main loop (`sim_step`), effects, startup in `_ready` (creates every module as `g.<name>`), dev flags |
| `godot/content.json` | Generated data tables (resources, hulls, units, structures, plans, codex, galaxy atlas). **Edit `tools/content.py` (+ `content_codex.py`, `content_atlas.py`, `content_identity.py`, `content_showcase.py`, `content_law.py`) and run `python3 tools/content.py`**; CI fails on drift. Early indices are saved as ints: never reorder |
| `godot/src/<area>/` | One module per system; see below |
| `godot/src/tests/` | Headless test suites (see Testing) |
| `art/voxel/pipeline/city.py` | City voxel kit (`vx_city_*`: megatowers, shop shells, train, terminal, railings, signs) |
| `godot/tools/` | Dev scripts: `ui_sweep.gd` (open every window), `kiosk_shot.gd` (screenshot the Security office kiosk, run under xvfb-run), `gate_shot.gd` (screenshot a jump gate), `landmark_shot.gd` (screenshot a system's landmark), `station_shot.gd` (screenshot a system's station concourse, compare regional styles), `bake_volumes.gd`, sheet/closeup renderers, `galaxy_bench.gd` |
| `godot/shaders/`, `godot/assets/` | Shaders; music, sfx, fonts, brand, voxel models |
| `tools/` | `content.py` (data), `release.py` (CI release), `audio.py` (generated sound), `brand*.py`, `foot_sweep.sh`, `test.sh` |
| `tests/fixtures/` | Old saves for migration tests |
| `changes/` | Patch-note fragments (one per PR) |
| `DEVELOPMENT_ROADMAP.md` | Design history per stage; read only the section you need |
| `docs/galaxy/` | Galaxy redesign plan (fixed 25-system atlas, living universe): start at `README.md`, tick `GALAXY_PROGRESS.md` in every galaxy PR |

## Systems (`godot/src/`)

Modules are `RefCounted` classes built with `.new(g)` and reached as `g.<name>` (e.g. `g.jobs`, `g.ui.w_industry`). They talk through the event bus (`core/bus.gd`) and keep their save data in stores (`core/stores.gd`). `game.gd` and `ui/ui.gd` keep thin forwarders for moved functions. `content.json`, `game.gd` and `ui.gd` are shared by almost everything: keep edits there small.

| Folder | Systems (file → `g.` name) | Test groups |
|---|---|---|
| `core/` | `bus`, `stores`, `save` (saver, atomic + 2 backups, migration), `db` (content + galaxy build), `loader`, `scenes`, `purchases`, `refit`, `rentals`, `controls`, `audio`, `perf`, `photo`, `render_scale`, `build_info` (CI-stamped) | core, rework |
| `galaxy/` | `universe`, `galaxy` (fog, jumps, ownership, cultures, `identity(si)`: each system's government, economy, exports/imports, population, landmark, traffic mix, music/ambience from `tools/content_identity.py`; drives station markets and traffic; `showcase(si)`: named worlds, station name, capital city and maker, landmark, signature contracts from `tools/content_showcase.py`), `landmarks` (each showcased system's landmark in orbit and its signature contracts on the cargo and mercenary boards), `routes` (jump route records: class, fuel, toll, blockades, known passages and their catches, the jump drive), `gates` (jump gates as places at each highway and lane end: queue, customs, toll, spool; map trips hand you gate to gate), `finds` (7.2: hidden routes found by play, each by its ways from atlas data `how` (scan, sweep, salvage, contract, signal, buy, trust, standing, drive); chart sales on the contract board CHARTS tab; region places hidden until a ping or a close pass), `map_notes` (`mapnotes`, 7.4: your map marks and notes, saved routes, recent journeys, finds history; the "Your notes" map overlay), `planner` (route planner: fastest/cheapest/safest/least-monitored profiles, avoid a faction, refuel stops; `galaxy.route()` follows the plotted plan), `regions` (environmental regions: modifier set per system, planet or map point; balance in `regions.gd MODS`, what you find there in `CONTENT`), `borders` (map territory field + `shaders/territory.gdshader`, owned by `galaxy_map`), `atlas` (the fixed 25-system map from `content.json` ATLAS, data in `tools/content_atlas.py`), `galaxy_gen` (seeded dev/bench galaxies + planet helpers the atlas reuses), `galaxy_sim` (`gsim`: sim levels, faction strategy; 9.1 `sovereignty()`: a conquest changes control at once, the legal owner `galaxy.sovereign(si)` and its law only after sustained control wears `galaxy.loyalty(si)` to 0; `galaxy.owner()` is control; 9.2 `supply(si)`: garrisons are sized by war goods (plating, parts, coolant) from the works a faction controls that reach it over open routes, `supplied_cap(si)`), `galaxy_map`, `galaxy_events` (`gevents`: sim battles near you as joinable events), `conflicts` (9.4: blockades (`routes.blockade()`), raids (`market.raid()`), sieges and liberations raised by the sim, warnings for what is near you or on your plotted route, log in `S.galaxy.conflicts`), `rocks` (belts, orbits, ore), `far_rocks`, `discoveries`, planet views/palettes, `background` | galaxy, core, hunts |
| `flight/` | `ship`, `pilot`, `dogfight`, `combat` + `combat_view` + `damage`, `fuel` (thruster fuel and tug; drive fuel prices by system, depots, hold fuel, fuel courier), `hold`, `haul`, `interact` (the E key), `lightspeed`, `region_fx` (`rfx`: region warnings, then speed, fuel, scan, detection, wear, gravity shear in flight; `fit()` counters from shielding, sensor booster, hull scan and stealth), `traffic` (NPC ships; haulers fly real market lots, 8.3), `travel_events`, `aboard` | core, rework, raids |
| `careers/` | `economy` (global ore market; 8.4 regional ore rate `region_si()` from the system's bulk ore role and stock), `trade`, `merchant`, `industry`, `fleet` (drones/units), `claims`, `plots` (survey grades, contract plots, cindrite; 8.6 concessions: licences for faction-held plots, deposit wear and recovery with a floor, `yield_si()` slows a system's bulk ore output in `market.gd`), `salvage`, `explore`, `merc`, `outlaws`, `law` (wanted per system, `witness()` who saw a crime, faction-wide records that spread, police `response_eta()` and warnings, fines, Gravelock prison, bounty hunters), `authority` (who rules each system and its laws: `penalty(kind, si)`, banned goods; security numbers `numbers(si)` (coverage, crime, customs) and the derived label behind `universe.security()`, `coverage_at()` for witnesses; `danger(si)` / `danger_key(si)`: danger to you from your standing and record, used by ambushes, travel events, interdiction and the planner; data in `tools/content_law.py`), `contraband`, `smuggling` (smuggling career, 6.5: customs hail with declare/bribe/stay quiet before any scan, smuggler contacts and their trust from content.json CONTACTS in `tools/content_law.py`, run pay from customs on the route, cargo insurance limits, paperwork bribes), `intel` (7.1: everything the player knows as records with source, time, confidence and expiry; wraps fog charts, passages, sightings, merchant price readings and explorer contacts, stores anything else with `learn()`; the map, its panel, borders and the planner read knowledge only through it), `market` (8.1: station inventories: real stock of the twelve commodities in content.json COMMODITIES from `tools/content_market.py`, prices from stock with floor and ceiling, liquidity from population; `merchant.gd` trades through it; 8.2: makers make from inputs in content.json MAKES, buyers use goods up, `disrupt(si)` stops a system's works; 8.3: goods move as saved lots in transit (`freight()`, `ship()`), ordered by price gaps over open routes; `flight/traffic.gd` haulers `claim()` a lot and `deliver()` it on docking, losing the hauler `lose()`s it; `raid(route id)` pirates take a share of lots crossing a route; 8.5: cargo contracts come from real needs, `needs_from()`, `need()`, loads move real stock), `brokers` (7.3: information brokers in six stations buy and sell intel records on the contract board INTEL tab; value by rarity, age and exclusivity, each piece pays once per broker), `boarding`, `jobs` + `mission_log` (`mlog`) + `payscale` (`pay`) + `tiers` + `ladder`, `crafting`, `roles`, `accounts`, `base`, `home`, `flagship` | core, rework, missions, raids, hunts, flagship, goals |
| `onfoot/` | `personal` (your character), `ground` (on-foot combat), `gait`, `gear`, `loadout`, `suits`, `companions` (+ follow), `foot_bot`, `foot_zoom`, `area_map`, `foot_map`, `wristlink` | rework, suits, area |
| `planets/` | `capitals` + `city_gen` (cyberpunk capital: port/market/show districts, mag-train, terraces), `city_shop`, `sites`, `site_map`, `landing`, `descent`, `surface` + `surface_gen` + `terrain`, `wilds`, `outposts` (land claims), `weather`, `ground_kit` + `rover` (rover, hand tools), `local_makes`, `moon_view` | planets, outposts |
| `stations/` | `exchange` + `exchange_dock`, `hangar` (+ sizes, `bay_door`, `flight_deck`), `home_base`, `contract_board` (Contract Hub / Back Room terminal); Gallows Rock outlaw port: `universe.outlaw_si()`, `exchange_dock.den_port()`, `exchange.gd` `den` + `DEN_ZONES`, `sales_hall` + `sales_ui`, shops (`shop_items`, `shop_panel`, `shop_card` (the item card every shop shares, stations and ground), `paint_shop`, `decor_shop`), `decor` + `decor_mode`, `ship_layout`, `site_layout` + `site_furnish`, `derelict`, `station_crowd`, `airlock_seq`, panels | rework, core (`test_exchange`), area, flagship |
| `factions/` | `factions`, `reputation`, `orgs` (standing with organisations below faction level: customs, guilds, syndicates, settlements, data in `tools/content_law.py` ORGS; docking, prices, contract pay and perks by rank), `diplomacy` (your treaties and Vharr truces; 9.3 faction relations: war, ceasefire, rivals, peace, alliance and embargo between the factions from measured causes (weariness, occupation, borders, common enemy), every change logged with its reason in `S.galaxy.dlog`; `galaxy_sim.at_war()`/`rivals()` read it, `market.gd` skips embargoed freight), `ftech`, `colonies` (your stations; 9.5 faction colonies: survey, outpost, settlement in `S.galaxy.fcol`, grown only by freight lots tagged `col` that land via `market._land()`; `fmult(si)` scales garrison cap and income; `galaxy_sim.expand()` now plants a survey), `endgame`, `faction_style` (also STATIONS: each authority's station look, crowd and shop mix, read by `stations/exchange.gd`) | core, diplomacy |
| `progression/` | `plans`, `goals`, `progress`, `feats`, `codex`, `guided_start` (`guided`) | core, goals, rework |
| `ui/` | `ui.gd` (theme, helpers, window frame), `hud`, `hud_kit`, `ui_kit`, `ui_style`, `slot_grid` (the grid inventory every store shares), `routes` (Wristlink apps), `hub_apps`, `win_*.gd` (one per window group), `app_contracts`, `mission_marks` (`marks`), `minimap`, `touch`, `front_menu`, `loading_screen`, `kiosk`, `visor`, `suit_hud` | ui, rework, marks; also run `godot/tools/ui_sweep.gd` |
| `art/` | `voxel` + `voxel_world` (voxel engine), `draw` (world drawing), `effects`, `mining_fx` (`mfx`), `hull_fit`, `clutter`, `storage` | core (`test_no_pixel_art`, `test_perf`) |

## Testing

Run only the groups near your change; CI runs the full suite (~5 min) on every PR. From the repo root:

```bash
tools/test.sh                        # list groups and suites
tools/test.sh missions marks         # whole groups
tools/test.sh test_jobs              # one suite, in every group that has it
tools/test.sh galaxy.test_strategy   # one suite in one group
tools/test.sh all --timings          # full suite with per-suite times
```

`tools/test.sh` wraps `godot --headless --path godot -- --smoke [--group=a,b] [--only=x,y] [--list] [--timings]`. Groups: `core` (`tests.gd`), `rework`, `diplomacy`, `suits`, `raids`, `planets`, `outposts`, `ground`, `missions`, `marks`, `flagship`, `area`, `hunts`, `ui` (one file each, `tests_<name>.gd`; `area` is `tests_area_map.gd`), plus `galaxy` and `goals`, which also run inside `core`. A new suite file needs a `suites()` method and an entry in `GROUPS` in `tests.gd`. The old `--xxx-only` flags still work.

- First run after a fresh clone: `godot --headless --path godot --editor --import --quit`.
- Every suite starts from fixed seeds (`fresh()` in `tests.gd` seeds the global RNG and `g.ground.rng`), so results repeat run to run. Seed any new module-level RNG there too.
- Slow suites: `galaxy.test_benchmark` (~60 s, builds a 300-system galaxy and 20 full belts). `test_stress` and `test_benchmark` time the best of three samples so a stalled CI runner does not fail them; do the same for any new timing check.
- Probes (not checks): `--balance`, `--loops`, `--measure`, `--travel` (`tests/travel_probe.gd`: flies the galaxy travel time targets through the real sim; long trips take minutes), `--mission-bot` (`tests/mission_bot.gd`: plays board missions, ladder rungs and plain mining through the real sim with each tier's ship; `--mb-kinds`, `--mb-tiers`, `--mb-fuel`, `--mb-trace`, `--mb-board` prints the Contracts app). Perf: `--profile out.json --perf-run|--perf-exchange|--perf-scenes` (see `godot/README.md`).
- CI (`.github/workflows/godot.yml`): validate `content.json`, import, compile every script, full suite with `--timings`, export Windows/Linux/Web.

## Conventions

- **Every PR adds `changes/<topic>.md`** with `bump: patch` (fix, small change) or `bump: minor` (stage or feature) and one short player-facing line per change. Don't touch the version or `CHANGELOG.md`: on merge, `release.yml` runs `tools/release.py`, bumps `application/config/version` in `godot/project.godot`, writes the changelog, tags and publishes the GitHub release, and redeploys Pages.
- Work is tracked as GitHub issues with `area:` labels (`CONTRIBUTING.md`). PR body: `Closes #<issue>`.
- Design reference: Star Citizen feel, adapted to our voxel style and our own factions/brands; never its names or logos. Big design calls go to Angus first.
- Stay on Godot.

## Credit efficiency

- Read this map first and go straight to the files it names; don't re-explore the repo.
- Locally, run only the test groups near your change and let CI run the full suite. Don't rerun the full suite repeatedly.
- Start a fresh, short thread for each new ask instead of sending follow-ups into long-running threads (long threads re-read their whole history every step). Close each thread as soon as its work merges.
- Run one or two threads at a time.
- Use lower effort for routine fixes; keep high effort for design work.
- No repeat audits unless Angus asks for one.
