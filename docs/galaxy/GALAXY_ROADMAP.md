# Galaxy redesign: roadmap

Part of the galaxy redesign plan. Start at [README.md](README.md).

Ten phases, grouped into four milestones. Every subphase is one PR, leaves
the game playable, adds a patch-note fragment, and runs the test groups near
it (`tools/test.sh <groups>`); CI runs the rest. Tick progress in
[GALAXY_PROGRESS.md](GALAXY_PROGRESS.md).

Format of each task: **Goal**, **Needs** (dependencies), **Files**, **Do**
(requirements), **Done when** (acceptance), **Tests**, **Risk**, and size
(S, M, L, XL relative complexity).

Milestones:

| Milestone | Phases | Playable result |
|---|---|---|
| A. Galactic Atlas | 1, 2 | New games start in the fixed 25-system galaxy on a new map |
| B. The Frontier | 3, 4, 5 | Regions, route types, gates and distinct systems |
| C. Underworld | 6, 7 | Jurisdictions, smuggling career, knowledge and hidden routes |
| D. Living Galaxy | 8, 9, 10 | Real economy, faction politics, news and history |

**Recommended first milestone:** Phase 1.1 to 1.5 plus 2.1 and 2.2. That
gets a new game into the atlas with a readable map, which is the foundation
for everything else, and it can be reviewed by Angus in game before any
mechanic changes.

---

## Phase 1: Galaxy structure

### 1.1 Atlas data (M)
- **Goal:** the 25 systems, 41 established and 10 hidden routes, regions and territories as data.
- **Needs:** nothing.
- **Files:** `tools/content.py` (new `ATLAS` block), `godot/content.json`.
- **Do:** systems with stable keys, display names, map coordinates, territory, capital flag, region, and either a reference to an existing home system (0-4) or generation hints (archetype, planet count, themes). Routes with id, ends, class, hidden flag and discovery requirement. Validation in `content.py`: unique keys and ids, no duplicate routes, both ends exist, coordinates inside the map.
- **Done when:** `python3 tools/content.py` writes the atlas and fails on any broken reference.
- **Tests:** content validation; a galaxy test that the atlas has 25 systems, 41 + 10 routes, no duplicates.
- **Risk:** low.

### 1.2 Old saves start fresh (S)
- **Goal:** a save from before the atlas never loads into a broken galaxy.
- **Needs:** none.
- **Files:** `core/save.gd`, `ui/front_menu.gd`.
- **Do:** bump `VERSION` with the atlas; an older save is copied to `.pre-atlas`, the player sees a one-line notice, and a new game starts. Include the `gsim.live` refresh fix from the shelved ring patch so a smaller galaxy in the same session can never index past its planets.
- **Done when:** loading any old fixture gives a clean new game and the backup file exists.
- **Tests:** old fixture save starts a new game; backup written; no script errors.
- **Risk:** low.

### 1.3 Atlas builder (L)
- **Goal:** the galaxy is built from the atlas.
- **Needs:** 1.1.
- **Files:** new `galaxy/atlas.gd`, `core/db.gd`.
- **Do:** fixed positions and lanes from data; home systems keep indices 0-4 and planets 0-29; the 20 new systems append in atlas order; planets of new systems generated with a per-system seed (`hash(key)`), reusing `galaxy_gen.gd`'s planet and resource helpers; faction, capital and protected flags from territory. Every raw resource still obtainable outside protected space (existing guarantee).
- **Done when:** `build_galaxy()` gives the atlas; changing one system's data changes only that system's planets.
- **Tests:** 25 systems, positions match data, lanes match data, all established routes connect settled space, Eastern Gulf reachable only by hidden routes, determinism, per-system seed isolation, resource obtainability.
- **Risk:** medium (the helpers assume generated archetypes).

### 1.4 Remove "generated galaxy" assumptions (M)
- **Goal:** everything that assumed a seeded galaxy or a 5-system home chain works on the atlas.
- **Needs:** 1.3.
- **Files:** found by grep: `archetype`, `generated`, `is_home`, `HOME_SECURITY`, `open_home`, `tier` (hops from home), `rank`, `galaxy.exchanges`, `capital_planet`, guided start, base options, `outlaw_si`.
- **Do:** give atlas systems explicit difficulty (rank) and security from data; keep archetypes as tags where gameplay uses them (free port, relic, abandoned...); place Gallows Rock in Outlaw Port via `outlaw_port: true`.
- **Done when:** no system falls back to a default because a field is missing.
- **Tests:** the existing suites run on a layout-2 game (see 1.5).
- **Risk:** medium.

### 1.5 Switch the game to the atlas (M)
- **Goal:** every game, new or loaded, uses the atlas; the seeded spiral layout is retired.
- **Needs:** 1.2, 1.4, 2.1.
- **Files:** `core/db.gd`, `game.gd`, `galaxy/galaxy_gen.gd` (keep only the helpers the atlas uses), `tests/tests.gd` and suites that hard-code seeded-galaxy facts, `tests/fixtures/`.
- **Do:** remove the per-save galaxy seed and size from new state (keep the per-system seeds); fix suites to ask the galaxy instead of assuming seeded facts; replace seeded fixtures with atlas fixtures; Kepler Reach start; check guided start text.
- **Done when:** the full suite passes on the atlas and a fresh game starts at Kepler Reach.
- **Tests:** full CI suite; new-game test; old-save test from 1.2.
- **Risk:** medium (volume of test edits).

## Phase 2: Galaxy map

### 2.1 Atlas map drawing (M)
- **Goal:** the map draws the atlas in the reference's style.
- **Needs:** 1.3.
- **Files:** `galaxy/galaxy_map.gd`, `ui/win_galaxy.gd`, a new shader for nebula and region fills.
- **Do:** 16:10 atlas frame, glowing stars, capital crowns, start marker, route styles by class (highway cyan, lane white, local thin, hidden passages invisible until known, gates as diamonds), region names in spaced caps.
- **Done when:** a screenshot reads like the reference at 1440x810 and on the Web build.
- **Tests:** UI sweep; render check (xvfb screenshot attached to the PR).
- **Risk:** low.

### 2.2 Organic territory borders (M)
- **Goal:** faction borders that follow actual control.
- **Needs:** 2.1.
- **Files:** new `galaxy/borders.gd`, `galaxy/galaxy_map.gd`.
- **Do:** influence field from owned systems (weighted by capital, garrison) sampled on a grid, contoured into soft blobs, baked to a texture when ownership changes; disputed areas where two fields overlap; legal claim outline vs enforcement fill.
- **Done when:** borders change when a system changes hands and are never circles or wedges.
- **Tests:** bake time under 20 ms; borders rebuilt only on change.
- **Risk:** medium (web performance).

### 2.3 Map controls (M)
- **Goal:** smooth pan, cursor zoom, focus, search, destination and multi-stop routes.
- **Needs:** 2.1, 4.4 for full route planning (a simple shortest route works before).
- **Files:** `galaxy/galaxy_map.gd`, `ui/win_galaxy.gd`, `core/controls.gd`, `ui/touch.gd`.
- **Do:** keep today's wheel and drag controls; add double-click focus, current-location key, a search box, set destination, add waypoint; adaptive labels by zoom and importance; controller and touch.
- **Done when:** every control works with mouse, keyboard, controller and touch.
- **Tests:** map input tests; UI sweep.
- **Risk:** low.

### 2.4 Overlays (M, then grows)
- **Goal:** political, security, trade, geography, resources, military, crime and discoveries overlays.
- **Needs:** each overlay waits for its data (security 6.2, trade 8.x, crime 6.x, discoveries 7.x).
- **Files:** `galaxy/galaxy_map.gd`.
- **Do:** start with political, geography, resources and discoveries; add the others in the phase that makes their data real. Never show numbers the player has not learned.
- **Done when:** each overlay shows only known information.
- **Tests:** overlay respects fog (unknown systems show nothing).
- **Risk:** low.

### 2.5 System information panel (M)
- **Goal:** the side panel shows what the player knows, and marks what they do not.
- **Needs:** 2.1; fields fill in as later phases add data.
- **Files:** `ui/win_galaxy.gd`.
- **Do:** name, territory, security label, economy, services, imports and exports, hazards, contracts, distance, jumps, fuel, and "last update" age; unknown fields shown as unknown.
- **Done when:** nothing shown is invented.
- **Tests:** panel content for a known, a charted and an unknown system.
- **Risk:** low.

## Phase 3: Galactic geography

### 3.1 Region modifier module (M)
- **Goal:** one module answers "what environment is here".
- **Needs:** 1.1.
- **Files:** new `galaxy/regions.gd`.
- **Do:** regions as data (polygons on the map, plus which systems and planets they cover); modifiers: scan range, detection, fuel, top speed, hull wear, hazard; a coarse grid lookup.
- **Done when:** any system or planet returns its modifier set in O(1).
- **Tests:** lookups; data validation.
- **Risk:** low.

### 3.2 Regions in play (L)
- **Goal:** modifiers change flight, scanning, combat and fuel, with warnings first.
- **Needs:** 3.1.
- **Files:** `flight/ship.gd`, `flight/pilot.gd`, `careers/explore.gd`, `careers/contraband.gd`, `flight/fuel.gd`, `ui/hud.gd`.
- **Do:** apply scan and detection to pings and customs scans (The Veil); dense rocks and wear by hull size (The Crucible); gravity shear (The Maelstrom); HUD warning and map tint before effects start.
- **Done when:** each region has one effect a player notices and a counter for it.
- **Tests:** each modifier changes the stat it should; warnings fire first.
- **Risk:** medium (balance).

### 3.3 Region content (L)
- **Goal:** each region has things to do: Graveyard wrecks, Crucible deposits, Veil hideouts, Gulf anomalies.
- **Needs:** 3.2, 1.3.
- **Files:** `galaxy/discoveries.gd`, `careers/salvage.gd`, `careers/explore.gd`, `careers/plots.gd`.
- **Do:** seeded per system and region, reusing existing site, derelict and signal kinds.
- **Done when:** a region is recognisable by what you find there.
- **Tests:** content appears only in its region.
- **Risk:** low.

### 3.4 Hull and gear counters (M)
- **Goal:** different ships handle terrain differently; gear mitigates hazards.
- **Needs:** 3.2.
- **Files:** `tools/content.py` (equipment), `flight/ship.gd`.
- **Do:** shielding, sensor booster, gravity stabiliser as equipment; hull size and stealth already exist and get terrain effects.
- **Done when:** a fit choice changes how a region plays.
- **Tests:** mitigation reduces each modifier.
- **Risk:** low.

## Phase 4: Travel and navigation

### 4.1 Route records and status (M)
- **Goal:** routes as first-class objects with class, toll, hazard, status and knowledge.
- **Needs:** 1.3.
- **Files:** new `galaxy/routes.gd`, `galaxy/galaxy.gd` (route and jump use it).
- **Do:** runtime state per route: known, open or blockaded, unstable windows; `galaxy.route()` and jumps go through it.
- **Done when:** a jump uses the route's fuel and toll; a closed route cannot be used.
- **Tests:** jump costs; blockade blocks; unknown routes unusable.
- **Risk:** low.

### 4.2 Jump gates as places (L)
- **Goal:** major lanes start at a physical gate in space: customs, tolls, queues, patrols.
- **Needs:** 4.1, 6.1 for customs rules (simple fixed customs first).
- **Files:** `galaxy/universe.gd` (sites), `flight/lightspeed.gd`, `flight/traffic.gd`, art.
- **Do:** gate site near each system's edge for highway and lane routes; fly in to jump; customs scan and toll there; NPC freighters queue.
- **Done when:** crossing into Vharr space through Vharr Gate feels like a border.
- **Tests:** gate jump path; toll charged once; scan rules.
- **Risk:** medium (touches the jump flow everyone uses).

### 4.3 Jump drive and natural passages (M)
- **Goal:** off-lane jumps with range limits, and discovered passages.
- **Needs:** 4.1, 7.1 for discovery.
- **Files:** `tools/content.py` (equipment), `galaxy/routes.gd`, `flight/lightspeed.gd`.
- **Do:** jump drive with range, spool and fuel; passages usable once known, with their catch.
- **Done when:** the Eastern Gulf can be reached with the drive or a found passage.
- **Tests:** range limit; passage needs knowledge; Gulf reachability.
- **Risk:** low.

### 4.4 Route planner (M)
- **Goal:** fastest, cheapest, safest, least monitored, avoid-faction routes, using only what the player knows.
- **Needs:** 4.1, security numbers 6.2 for "safest" (uses today's label until then).
- **Files:** `galaxy/routes.gd`, `galaxy/galaxy_map.gd`.
- **Do:** Dijkstra with cost profiles over known routes; fuel and range check with refuel stops; multi-stop.
- **Done when:** the map plans and shows each profile's route and its cost.
- **Tests:** each profile picks the expected route on fixtures; unreachable handled.
- **Risk:** low.

### 4.5 Fuel economy (M)
- **Goal:** regional fuel prices, depots, harvesting, rescue that never softlocks.
- **Needs:** 4.1.
- **Files:** `flight/fuel.gd`, `galaxy/universe.gd`.
- **Do:** fuel price by system (Glacier Drift cheap, the Gulf none), remote depots, rescue contract when stranded (existing stranding rescue stays the floor).
- **Done when:** planning fuel matters on long trips and nobody gets stuck.
- **Tests:** stranding always recovers.
- **Risk:** low.

### 4.6 Travel time pass (S)
- **Goal:** hit the brief's duration targets without dead time.
- **Needs:** 4.2.
- **Files:** `flight/lightspeed.gd`, `galaxy/universe.gd`.
- **Do:** measure with the mission bot; tune spool, gate and recharge times.
- **Done when:** timings in GALAXY_BALANCE.md are met within 25%.
- **Tests:** mission-bot timing probe.
- **Risk:** low.

## Phase 5: System identities (needs design questions 1 and 2)

Five batches of five systems, then a shared station pass.

### 5.1 Identity data model (M)
- **Goal:** each system's government, economy, imports, exports, population, landmarks and flavour as data.
- **Needs:** 1.1.
- **Files:** `tools/content.py`, `galaxy/galaxy.gd` (culture), `planets/capitals.gd`.
- **Do:** fields used by shops, traffic mix, contracts, music and ambience.
- **Done when:** a system's data changes what its station sells and who flies there.
- **Tests:** every system has every required field.
- **Risk:** low.

### 5.2 Concord batch (L): Concord Prime, Central Free Port, Highbank, plus retheming Kepler Reach, Ember Verge, Glacier Drift, Aurora Expanse.
### 5.3 Rustbanner batch (L): Clan Hold, Anvil, Cinder, Ironwake, Foundry.
### 5.4 Vharr batch (L): Vharr Hive, Keth, Silith, Broodfall, Vharr Gate.
### 5.5 Independent and contested batch (L): Haven, Crossroads, Outlaw Port, The Narrows, Abandoned Works.
### 5.6 Uncharted batch (M): Eidolon Rift, Pale Reach, Farwatch (little infrastructure by design).

For each batch:
- **Do:** planets and belts, station kind and shops, capital city theme and maker HQ, landmark, traffic mix, ambient audio, two or three signature contracts.
- **Done when:** each system is recognisable from a screenshot and gives one reason to come back.
- **Tests:** shops and services match the data; capitals build.
- **Risk:** content volume; keep the 5-system batches.

### 5.7 Station regional identity (L)
- **Goal:** walkable stations look and stock differently by region.
- **Needs:** 5.1.
- **Files:** `stations/exchange.gd`, `stations/shop_items.gd`, `stations/station_crowd.gd`, `factions/faction_style.gd`.
- **Do:** palette, signage, crowd mix and shop mix by authority; black market rooms where laws allow.
- **Done when:** Clan Hold's station is not mistakable for Concord Prime's.
- **Tests:** UI sweep; area map builds for each station kind.
- **Risk:** medium (art time).

## Phase 6: Security, law and reputation

### 6.1 Authorities and laws (M)
- **Goal:** each system has an authority with its own laws.
- **Needs:** 1.3.
- **Files:** new `careers/authority.gd`, `tools/content.py`.
- **Do:** laws per authority (weapons, contraband list, mining, salvage, trespass); `law.gd` asks the authority whether an act is a crime there.
- **Done when:** the same act is legal in one place and a crime in another.
- **Tests:** law table per authority.
- **Risk:** low.

### 6.2 Local security numbers (M)
- **Goal:** coverage, crime and customs per system (and per planet space), with the label derived.
- **Needs:** 6.1.
- **Files:** `careers/authority.gd`, `galaxy/universe.gd security()`.
- **Do:** numbers from authority, infrastructure (relays, checkpoints, stations) and faction sim; `security()` returns the derived label so every existing table keeps working; inside a system, distance from station and patrol lanes lowers coverage.
- **Done when:** no security comes from distance or ring.
- **Tests:** label changes when a relay is destroyed; existing law tests pass.
- **Risk:** medium (many callers).

### 6.3 Danger to you (S)
- **Goal:** danger = local security x your standing with whoever is there.
- **Needs:** 6.2, reputation.
- **Files:** `careers/authority.gd`, `ui/win_galaxy.gd`.
- **Do:** a per-player danger rating shown on map and HUD.
- **Done when:** a Concord capital shows Secured to a citizen and Hostile when wanted.
- **Tests:** danger by standing.
- **Risk:** low.

### 6.4 Records and response (M)
- **Goal:** local and faction-wide records, believable police response.
- **Needs:** 6.1.
- **Files:** `careers/law.gd`.
- **Do:** wanted spreads to an authority's other systems with delay; response time from coverage and distance to patrols; warnings before forces arrive.
- **Done when:** crimes in a remote asteroid field go unseen; at a station they do not.
- **Tests:** detection by witnesses and coverage.
- **Risk:** low (law.gd already has witnesses).

### 6.5 Smuggling career (L)
- **Goal:** a full career: declarations, contacts, corrupt officials, routes, insurance limits.
- **Needs:** 6.1, 4.2 (gate customs).
- **Files:** `careers/contraband.gd`, `careers/merchant.gd`, contracts.
- **Do:** declare or conceal at gates; bribe where corruption is high; contacts unlock jobs; insurance refuses illegal cargo; pay reflects risk and route.
- **Done when:** a smuggling run is a real choice against legal freight.
- **Tests:** scan, bribe and confiscation paths; pay formula.
- **Risk:** medium (balance).

### 6.6 Reputation with organisations (M)
- **Goal:** standing with authorities, guilds, syndicates and settlements, not one score.
- **Needs:** 6.1.
- **Files:** `factions/reputation.gd`.
- **Do:** organisations as data; effects on docking, prices, contracts, access.
- **Done when:** helping the Outlaw Port syndicate lowers Concord standing only through actual crimes, not a morality score.
- **Tests:** effects per threshold.
- **Risk:** low.

## Phase 7: Knowledge and exploration

### 7.1 Intel store (M)
- **Goal:** one API for everything the player knows, permanent or timed.
- **Needs:** 1.3.
- **Files:** new `careers/intel.gd`; wraps `galaxy.known`, merchant readings, explore data.
- **Do:** records with source, time, confidence, expiry; permanent discoveries never expire.
- **Done when:** map and planner read knowledge only through intel.
- **Tests:** expiry, persistence across save and load.
- **Risk:** medium (wrapping existing stores).

### 7.2 Hidden routes and places discovered (M)
- **Goal:** passages, hideouts and deposits found by play.
- **Needs:** 7.1, 4.3.
- **Files:** `careers/explore.gd`, `galaxy/routes.gd`.
- **Do:** each hidden route's discovery condition from data (ping, survey, contract, purchase, reputation).
- **Done when:** a hidden route stays invisible on map and planner until found.
- **Tests:** no leak through map, planner or tooltips.
- **Risk:** low.

### 7.3 Information trading (M)
- **Goal:** buy and sell charts, surveys and market intel.
- **Needs:** 7.1.
- **Files:** `careers/explore.gd`, a broker in stations.
- **Do:** value by rarity, age and exclusivity; selling the same intel twice to one buyer pays nothing.
- **Done when:** a broker at Crossroads sells a Veil chart.
- **Tests:** no infinite resale.
- **Risk:** low.

### 7.4 Personal map tools (M)
- **Goal:** markers, notes, saved routes, discovery history, recent journeys.
- **Needs:** 7.1, 2.3.
- **Files:** `careers/intel.gd`, `galaxy/galaxy_map.gd`.
- **Done when:** markers survive save and load and show on the map.
- **Tests:** persistence.
- **Risk:** low.

## Phase 8: Dynamic economy

### 8.1 Commodities and inventories (L)
- **Goal:** per-system stock of 12 commodities, prices from stock.
- **Needs:** 5.1.
- **Files:** new `careers/market.gd`, `careers/merchant.gd`, `tools/content.py`.
- **Do:** merchant trade reads inventories; price bounded by floor and ceiling with liquidity; no negative stock.
- **Done when:** buying out a station raises its price and empties its stock.
- **Tests:** conservation; bounds.
- **Risk:** medium.

### 8.2 Production and consumption (L)
- **Goal:** recipes per system consume real inputs.
- **Needs:** 8.1.
- **Files:** `careers/market.gd`.
- **Do:** Ironwake ore, Cinder metal, Anvil machinery, Foundry ships, Glacier fuel, Silith electronics, Broodfall food; production stops without inputs.
- **Done when:** cutting a supply line visibly starves the next link.
- **Tests:** chain stops and recovers; accelerated soak (Balance doc).
- **Risk:** medium.

### 8.3 Freight flows and NPC traffic (L)
- **Goal:** goods move along routes as flows; traffic shows them.
- **Needs:** 8.2, 4.1.
- **Files:** `careers/market.gd`, `flight/traffic.gd`.
- **Do:** flows chosen by price gaps; a visible hauler carries its flow; destroying it removes the cargo.
- **Done when:** piracy on a route raises prices downstream.
- **Tests:** no duplicate cargo across sim levels; blockades cause shortages.
- **Risk:** high (the sim-level hand-off).

### 8.4 Ore market regionalised (M)
- **Goal:** ore prices per system on top of the global market.
- **Needs:** 8.1.
- **Files:** `careers/economy.gd`.
- **Done when:** Cinder pays more for raw ore than Concord Prime.
- **Tests:** existing economy tests plus regional ones.
- **Risk:** low.

### 8.5 Economic contracts (M)
- **Goal:** contracts generated from real shortages and flows.
- **Needs:** 8.3.
- **Files:** `careers/jobs.gd`, `stations/contract_board.gd`.
- **Done when:** every delivery contract points at a real need.
- **Tests:** contract sources.
- **Risk:** low.

### 8.6 Mining concessions (M)
- **Goal:** plots become concessions with licences, depletion and quality.
- **Needs:** 8.1.
- **Files:** `careers/plots.gd`, `careers/claims.gd`.
- **Done when:** deposits deplete and recover without exhausting the economy.
- **Tests:** depletion floor.
- **Risk:** low.

## Phase 9: Faction politics and the late-game loop

### 9.1 Sovereignty vs control (M)
- **Goal:** separate legal owner, practical control and loyalty.
- **Needs:** 6.2.
- **Files:** `galaxy/galaxy_sim.gd`, `galaxy/galaxy.gd`.
- **Done when:** a Concord system can be under Clan military control without changing its laws overnight.
- **Tests:** transitions take sustained control.
- **Risk:** medium.

### 9.2 Supply-limited militaries (M)
- **Goal:** fleets need fuel and ships from the economy.
- **Needs:** 9.1, 8.2.
- **Done when:** blockading Foundry weakens Clan fleets over time.
- **Tests:** strength follows supply.
- **Risk:** medium.

### 9.3 Faction diplomacy (M)
- **Goal:** alliances, embargoes, wars, ceasefires with visible causes.
- **Needs:** 9.1.
- **Files:** `factions/diplomacy.gd`.
- **Done when:** every change has a logged reason.
- **Tests:** no random flips.
- **Risk:** low.

### 9.4 Conflict events (M)
- **Goal:** raids, blockades, sieges, liberation with warnings to the player.
- **Needs:** 9.1, 4.1.
- **Files:** `galaxy/galaxy_events.gd`.
- **Done when:** a Narrows blockade closes the route and opens alternatives.
- **Tests:** blockade closes and reopens the route.
- **Risk:** low.

### 9.5 Faction colonies (M)
- **Goal:** survey, outpost, settlement stages for factions, using the colony stages that exist.
- **Needs:** 8.2.
- **Files:** `factions/colonies.gd`.
- **Done when:** a faction colony grows only with delivered goods.
- **Tests:** stage needs resources.
- **Risk:** low.

### 9.5b Late-game loop: story chains, base network, ship collection (XL, split when started)
- **Goal:** the late game Angus asked for: missions first, story arcs told through mission chains, your bases across systems, and every ship to unlock. Faction territory is the backdrop, not something the player owns.
- **Needs:** 5.x identities (for regional stories), 6.6 reputation, 9.4 conflict events; story chains use 10.3 characters.
- **Files:** `careers/jobs.gd`, `stations/contract_board.gd`, `progression/goals.gd`, `careers/base.gd`, `factions/colonies.gd`, `stations/sales_hall.gd`, `tools/content.py` (chains and unlocks as data).
- **Do:** (a) mission chains as data: steps, characters, branching outcomes that change a region (a blockade lifted, a shipyard reopened); one chain per territory to start. (b) Bases in several systems, each unlocking local missions, services and income, building on today's base and station network. (c) A ship collection: every hull has an unlock path (buy, reputation, region dealer, story reward), shown as a collection screen.
- **Done when:** a player past the mid game always has a story chain to follow, a base to expand and a ship to chase.
- **Tests:** chain state survives save and load; outcomes apply once; every hull has a reachable unlock path.
- **Risk:** medium (content volume; ship chains per batch like Phase 5).

### 9.6 Anti-snowball and soak (M)
- **Goal:** no faction wipes the others in long runs.
- **Needs:** 9.1 to 9.5.
- **Done when:** 50 simulated hours keep all three factions alive with changing borders.
- **Tests:** accelerated soak.
- **Risk:** medium.

## Phase 10: Living universe

### 10.1 News feed (M): reports built from real events with source, time and propagation delay; never reveals unknown places.
### 10.2 History log (S): persistent record of wars, territory changes, discoveries and crises, summarised to stay small.
### 10.3 Named characters (M): about 30 persistent NPCs (leaders, dealers, brokers, rivals) following the `outlaws.gd` pattern.
### 10.4 Purpose-driven traffic (M): traffic mix from the economy and conflicts (war zones get patrols, refugees, salvagers).
### 10.5 Scenario checks (M): the brief's four scenarios (industrial disruption, Narrows blockade, Pale Reach discovery, Veil pirates) reproduced as automated sim tests that check the chain of consequences, not a script.

For each: **Needs** phases 7 to 9; **Done when** the scenario chains appear without scripted steps; **Risk** medium (emergence is hard to test, hence 10.5).

## Cross-cutting tasks

- **Dev tools (with each phase):** atlas graph view, region and security overlays, economy and faction inspectors, time acceleration, test blockades and shortages, behind the existing dev flags.
- **Docs:** update `CLAUDE.md` when a module is added or moved; update these files with each PR.
