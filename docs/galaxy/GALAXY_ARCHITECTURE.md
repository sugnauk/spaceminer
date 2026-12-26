# Galaxy redesign: repository audit and architecture

Part of the galaxy redesign plan. Start at [README.md](README.md).

Audited against `main` at v0.92.0 (December 2026). File paths are relative to
`godot/src/` unless they start with `godot/`, `tools/` or `docs/`.

---

## 1. Assessment of the existing game

Interstellar Contractor is already a large, working career game in Godot 4.8
(GDScript), about 300 modules, with a headless test suite of roughly 4,200
checks that CI runs on every PR, and Windows, Linux and Web exports. The
architecture is sound for this redesign:

- **Modules** are small `RefCounted` classes reached as `g.<name>`, talking
  through an event bus (`core/bus.gd`) and saving into per-module stores
  (`core/stores.gd`).
- **Saves** are versioned (`core/save.gd`, `VERSION := 11`), written
  atomically with two rotating backups and a migration path tested against
  old fixture saves (`tests/fixtures/`).
- **Simulation levels of detail already exist** (`galaxy/galaxy_sim.gd`):
  level 0 is the planet you are at, level 1 is nearby planets at 4 Hz with
  nothing drawn, level 2 is distant worlds as aggregate throughput.
- **Data** lives in `tools/content.py`, generated into `godot/content.json`,
  with CI failing on drift.

The galaxy itself is the part that does not match the brief: 5 hand-built
home systems (planets 0 to 29) plus 20 systems generated from a seed on a
spiral (`galaxy/galaxy_gen.gd`), with security derived from faction owner
and archetype (`galaxy/universe.gd security()`).

## 2. What already exists, mapped to the brief

| Brief asks for | Already in the game | Where | Verdict |
|---|---|---|---|
| 25 systems, graph of lanes | 25 systems (5 hand-built + 20 seeded), lanes list | `galaxy/galaxy_gen.gd`, `core/db.gd build_galaxy` | **Modify**: fixed atlas replaces the seeded layout |
| Fog of war, knowledge | `S.galaxy.known` (1 charted, 2 surveyed), merchant price readings with age, explorer data | `galaxy/galaxy.gd`, `careers/merchant.gd`, `careers/explore.gd` | **Extend** into the knowledge layer |
| Galaxy map with overlays | Pan, zoom, system view, 5 overlays (territory, danger, trade, resources, your stations), route preview | `galaxy/galaxy_map.gd`, `ui/win_galaxy.gd` | **Rework** visuals and overlays, keep controls |
| Security levels | core, frontier, outer strings; ~15 balance tables keyed by them | `galaxy/universe.gd` and callers | **Keep the API**, compute the label from local numbers |
| Law, crime, prison | Wanted 0-5 per system, witnesses, relays, fines, bounties, Gravelock prison with escape, security office | `careers/law.gd`, `onfoot/ground.gd` | **Keep**, add jurisdictions and laws per authority |
| Customs and smuggling | Contraband goods, checkpoints, scans and deep scans, shielded and hidden holds, smuggler hulls, black markets | `careers/contraband.gd` | **Extend** (declarations, contacts, corruption, routes) |
| Outlaw station | Gallows Rock in development, looked up by `outlaw_port: true` | PR 235, `galaxy/universe.gd outlaw_si()` | **Move** to the Outlaw Port system |
| Reputation | One ladder of ranks per faction, standing effects | `factions/reputation.gd`, `factions/factions.gd` | **Extend** to organisations and local authorities |
| Travel | Flight, cruise, lightspeed hops in a planet's space, planet-to-planet and system jumps, drive fuel, one shared recharge (20 s since 4.6), travel events | `flight/ship.gd`, `flight/lightspeed.gd`, `galaxy/universe.gd`, `flight/travel_events.gd` | **Extend**: route classes, gates as places, jump drive, hidden passages |
| Fuel logistics | Thruster fuel and drive fuel, stranding rescue | `flight/fuel.gd` | **Extend**: regional prices, depots |
| Station interiors | Walkable exchange, hangars, sales hall, shops, crowds, capital cities on the ground | `stations/*`, `planets/capitals.gd` | **Keep**, give regional identity |
| Economy | Global ore market (`S.market.mult` per resource, bounded); merchant commodities seeded per station with stock and recovery; industry stock | `careers/economy.gd`, `careers/merchant.gd`, `careers/industry.gd` | **Rework** into per-system inventories (Phase 8) |
| NPC traffic | Persistent NPC ships per station with jobs (haulers, couriers, miners, police, bandits), not saved | `flight/traffic.gd` | **Extend**: driven by real flows |
| Faction simulation | Owners, garrison strength, fleets on lanes, battles, expansion, protected home regions, offline safety | `galaxy/galaxy_sim.gd`, `galaxy/galaxy_events.gd` | **Extend**: sovereignty vs control, supply |
| Diplomacy | Treaties, Vharr tribute truces | `factions/diplomacy.gd` | **Extend** to faction–faction relations |
| Colonies | Player stations: outpost, station, great station, population, taxes | `factions/colonies.gd` | **Keep** for the player; add faction colonies |
| Mining claims | Plots, rights, illegal mining, restricted ore | `careers/plots.gd`, `careers/claims.gd` | **Extend** into concessions |
| Persistent NPCs | Named outlaws with history | `careers/outlaws.gd` | **Pattern to reuse** |
| News, history | Galaxy events as timed notices | `galaxy/galaxy_events.gd` | **New** log on top |
| Dev tools | Perf profiler, galaxy bench, ui sweep, screenshot tools, dev flags | `core/perf.gd`, `godot/tools/` | **Extend** with atlas and sim inspectors |

## 3. Entirely new systems

1. Atlas data (fixed systems, routes, regions) and its loader.
2. Environmental region modifiers (one reusable module).
3. Route records with classes, tolls, status and discovery requirements; a
   route planner with cost profiles.
4. Physical jump gates in space (customs, tolls, queues).
5. Jump drive equipment for off-lane jumps.
6. Authorities and laws as data (who governs, what is illegal there).
7. Per-system security numbers and their derived label.
8. Intelligence store (time-sensitive records) and personal map markers.
9. Per-system commodity inventories, production recipes and freight flows.
10. Faction sovereignty and control as separate values; supply-limited
    military.
11. News feed and history log.

## 4. Conflicts between the brief and the current architecture

| Conflict | Resolution |
|---|---|
| The brief wants the galaxy fixed; today 20 systems come from a per-save seed, and existing saves depend on that seed for planet indices 30+ | Old saves are not kept (Angus, design decision 4). The atlas replaces the seeded layout outright; a pre-atlas save is detected by its save version, backed up, and a new game starts with a notice. The seeded generator's planet and resource helpers are reused for the new systems' secondary detail |
| Planet indices are global integers saved everywhere (worlds, missions, bases) | Atlas systems append planets in a fixed, append-only order; tests freeze the order. Stable string keys (`concord_prime`) are added for lookups by name |
| The home cluster is one chain of 5 systems; the brief scatters them (Eidolon goes east) | Indices 0 to 4 keep their planets; only positions and lanes change. Anything that assumes "home cluster = 5 adjacent systems" (guided start, `open_home`, `HOME_SECURITY`, ranks by hops from home) is listed in task 1.4 |
| ~15 balance tables are keyed by `core / frontier / outer` | Keep the string API: `security(si)` returns the computed label (Secured maps to `core`, Patrolled to a new `patrolled` key, Frontier to `frontier`, Lawless to `outer`). The shelved ring work already added `patrolled` to every table |
| Ore prices are one global market | Phase 8 adds per-system multipliers on top first, then inventories. The global market stays the fallback so nothing breaks midway |
| Traffic NPCs are not saved and are rebuilt on load | Fine for incidental ships. Cargo that matters (freight flows) lives in the economy store, and traffic only *shows* it, so nothing duplicates or vanishes |
| "Concord" are ancient aliens and the Vharr never trade in today's lore | Design questions 1 and 2 in GALAXY_DESIGN.md |
| v0.71 removed territory from the player's late game | Kept that way: Angus chose a mission-led late game (design decision 3); faction territory is simulated as the backdrop |
| 7 security variables, 16 route fields, 30 entity types in the brief | Simplified, see section 7 |

## 5. Target architecture

Keep the existing module pattern. New code goes in new small modules, not in
`game.gd` or `ui.gd`.

```
tools/content.py  ──►  content.json: ATLAS (systems, routes, regions, authorities, commodities, recipes)
                                   │  static, data-driven, versioned
core/db.gd  build_galaxy()
   └─ galaxy/atlas.gd  (fixed systems + seeded secondary detail per system;
                        reuses galaxy_gen.gd's planet and resource helpers)
                                   │
runtime state (stores, saved)      ▼
   galaxy/galaxy.gd        fog, ownership (exists)
   galaxy/routes.gd        NEW route status, discovery, planner
   galaxy/regions.gd       NEW environmental modifiers by position
   careers/authority.gd    NEW jurisdictions, laws, security numbers
   careers/intel.gd        NEW intelligence records, markers, history
   careers/market.gd       NEW per-system inventories, production, flows (Phase 8)
   galaxy/galaxy_sim.gd    faction strategy (exists; extended)
   galaxy/news.gd          NEW news and history log (Phase 10)
                                   │
rendering / UI                     ▼
   galaxy/galaxy_map.gd    map (reworked), ui/win_galaxy.gd side panel
```

Rules:

- **Static vs mutable:** anything in `ATLAS` is never written at runtime.
  Runtime state lives in stores, keyed by system key or route id.
- **Seeds per system:** secondary content (planets' rocks, sites, NPC
  names) uses `hash(system_key, purpose)`, so editing one system never
  reshuffles another.
- **One reader per concept:** e.g. only `authority.gd` answers "is this
  legal here", only `routes.gd` answers "can I go there and what does it
  cost".

## 6. Data model (only what the plan needs)

| Entity | Shape | Phase |
|---|---|---|
| System | `{key, name, idx, pos, territory, capital, star, nebula, region, authority, planets[] | gen, tags}` | 1 |
| Route | `{id, a, b, class, hidden, discover, restrict, toll, hazard, fuel_mult}` + runtime `{status, known, blockade}` | 1, 4 |
| Region | `{key, name, shape (polygon or blobs), mods {scan, fuel, speed, wear, hazard}}` | 3 |
| Authority | `{key, faction, laws {item: penalty}, customs, corruption}` | 6 |
| SecurityState | per system `{coverage, crime, customs}` + derived label | 6 |
| IntelRecord | `{id, kind, si, src, t, ttl, value, data}` | 7 |
| Marker | `{id, pos or si, label, icon, note}` | 7 |
| Commodity | `{key, cat, base, legal_in}` | 8 |
| Recipe | `{at, in {}, out {}, per_min}` | 8 |
| Inventory | per system `{commodity: units}` + `cap` | 8 |
| Flow | `{from, to, commodity, units, eta, carrier}` | 8 |
| Sovereignty | per system `{owner, control, influence {}, loyalty}` | 9 |
| HistoryEvent | `{t, kind, si, text, causes[]}` | 10 |

The brief's other entities (Ship, Fleet, Contract, Settlement, Station,
Planet, Moon...) already exist in some form and are extended, not
duplicated.

## 7. Simplifications recommended (same depth, less machinery)

1. **Three security numbers, not seven.** Coverage, crime and customs per
   system drive everything players feel; military presence comes from the
   faction sim, stability and infrastructure from the economy. The label is
   derived.
2. **Five route classes with flags,** not nine types: highway, lane,
   local, passage (hidden or unstable) and corridor (restricted). Smuggling
   route, blockaded and selected are states, not classes.
3. **Knowledge reuses what exists:** fog levels, merchant readings and
   explorer data become intel records behind one API instead of a second
   parallel database.
4. **Freight as flows, not ships.** Distant freight moves as flow records
   along routes; `traffic.gd` puts a ship on screen for a flow when you are
   there. Destroying that ship removes the flow's cargo. This gives exact
   conservation with no duplicate risk.
5. **Twelve commodities to start** (four raw, four processed, four
   manufactured) plus the existing contraband, data-driven so more can be
   added.
6. **Persistent NPCs only for named roles** (about 30: leaders, dealers,
   brokers, rivals), following the `outlaws.gd` pattern.
7. **No real-time multi-minute cruises between systems.** Keep today's jump
   model and make the 5-10 minute capital-to-capital target come from
   several hops with decisions in between (gates, customs, tolls, routes).
8. **Faction colonies reuse the player station stages** in `colonies.gd`
   rather than a second colony system.

## 8. Dependency map

```
1 Galaxy structure ──► 2 Map ──────────────┐
        │                                  │
        ├──► 3 Geography ──► 4 Travel ─────┤
        │                      │           │
        └──► 5 System identities (needs design Qs 1-2)
                               │           │
              6 Security & reputation ◄────┤
                               │           │
              7 Knowledge (needs 4 routes, 6 laws for intel kinds)
                               │
              8 Economy (needs 5 identities, 4 routes)
                               │
              9 Factions (needs 8 supply, 6 control; design Q 3)
                               │
             10 Living universe (needs 7, 8, 9)
```

## 9. Save strategy

Old saves are not kept (design decision 4), so there is no legacy layout and
no migration of pre-atlas worlds.

- The atlas switch bumps `save.gd VERSION`. Loading an older save shows a
  notice ("this save is from the old galaxy"), keeps the file as a
  `.pre-atlas` backup and starts a new game. Nothing is deleted.
- From the atlas on, saves are versioned as today: each phase that adds
  saved state bumps `VERSION`, with a migration and a fixture test, so
  players are not wiped again by later phases.
- Every new store has `store_default()` and `store_migrate()`; a missing
  store is filled on load (existing `stores.gd` behaviour).
- Never reuse or reorder a saved integer index (systems, planets,
  resources). Atlas lists are append-only from the first atlas release.
- The old fixture saves in `tests/fixtures/` that hold seeded galaxies are
  replaced by atlas fixtures; tests check the "old save starts a new game"
  path once.

## 10. Performance strategy

Today's budgets (from `galaxy.test_benchmark` and `--profile`): faction
strategy ~5 ms per step every 2 s on 300 systems; distant aggregate ~35-60
ms every 5 s for 20 fleets. With 25 systems there is large headroom.

- Economy ticks every 60 s, politics every 5 minutes, spread across frames
  (one system per frame) instead of all at once.
- Route planning is cached per (from, to, profile, knowledge version).
- Map borders and nebulae are baked to textures when ownership changes, not
  redrawn per frame.
- Region lookups use a coarse grid over the map.
- Every new sim gets a timing check in tests (best of three samples, as
  the existing benchmarks do).

## 11. Technical risks

| Risk | Impact | Mitigation |
|---|---|---|
| Hidden assumptions that systems 5+ are generated (archetype, `generated: true`, ranks from hops) | Crashes or odd difficulty on the atlas | Task 1.4 audit with a grep list; tests run every suite on an atlas game |
| Tests written against the seeded default galaxy | Many failures when the atlas lands | Task 1.4 fixes them in the same PR series; the atlas lands behind a dev flag until the suite passes |
| Save bloat from inventories, intel and history | Slow saves on web | Caps and pruning (history keeps summaries; intel expires) |
| Simulation runaway (inflation, snowballing) | Broken long games | Accelerated soak tests per phase (Balance doc section 6) |
| Map rendering cost of organic borders and nebulae on web | Frame drops | Bake to textures; measure with `--profile` on the Web export |
| Scope | Never-finished phases | Each subphase ships alone and leaves the game playable |
| Parallel work by other threads in the same files (`universe.gd`, `galaxy_map.gd`) | Merge conflicts | Small PRs, rebase before merge, note claims in the progress file |
