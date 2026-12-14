# Beltbreaker — Development Roadmap

> **Historical record.** This file tracks the original 50 overhaul objectives and the work just after them. The game has moved on since (research was replaced by shop plans in v0.66, controls were simplified in v0.62, space grew in v0.67), so some notes below describe older designs. `CHANGELOG.md` is the current source for what is in the game. Rows marked *(updated v0.70)* were corrected in the v0.70 content audit.

Status values: **Not started** · **In progress** · **Implemented** (the code runs in the game) · **Verified** (covered by an automated test, marked T, or a recorded render check, marked R).

Automated tests live in `godot/src/tests/tests.gd` and run with `godot --headless --path godot -- --smoke`. Render checks are xvfb captures of the running game (`--demo`, `--open <window>`, `--fire`, `--overlay`, `--zoom <z>`, `--fps`, `--gallery`, `--cargo <fraction>`, `--near <unit>`, `--fuel <fraction>`, `--strand`, `--rescue`, `--border` developer flags).

| # | Objective | Status | Notes |
|---|---|---|---|
| 01 | Spacecraft artwork overhaul | Verified | 32 maker hulls as lit voxel models (`godot/assets/voxel/vx_ship_*`), with engine, muzzle and light anchors. The original pixel hull grids were removed in v0.56. Checked in game and on voxel contact sheets (R). |
| 02 | Industrial vehicle artwork | Verified | Every fleet vehicle has a voxel model (`vx_unit_*`, `vx_drone_*`) with its own anchors; the pixel vehicle grids were removed in v0.56 (R). |
| 03 | Animated spacecraft components | Implemented | Engine flames scale with thrust, RCS puffs, blinking nav lights, cargo doors, robot arms, crusher drums, charge glow and overheat glow. Flames and lights seen in renders; doors and arms not yet captured in a render. |
| 04 | Asteroid artwork overhaul | Verified | Voxel rocks carved voxel by voxel from baked volumes (`voxel_world.gd`), mineral veins per category, rare glints and damage stages; the procedural pixel rocks were removed in v0.56. A test confirms 30+ variants (T). |
| 05 | Planetary artwork | Verified | Each planet sits in the world under its own ring, drawn by the HD planet renderer (`planet_hd.gd`, `shaders/planet_hd.gdshader`): smooth lighting, terrain relief, day and night sides, clouds with shadows, ring shadows, atmosphere and city lights that spread as the ring is cleared. Galaxy-map thumbnails are smooth, anti-aliased renders of the same palettes (`planet_palettes.gd`). The Classic pixel planet shader was removed in v0.56 (R). |
| 06 | Parallax space environments | Verified | Far to near: a two-layer nebula shader with a dark dust lane (flat steps, no dithering), faint far stars, distant galaxies, the system's star, a distant moon, twinkling mid stars, bright cross-shaped stars, drifting dust, then the planet below the ring, two layers of decorative ring debris between planet and play plane (smaller, hazier and slower with depth, orbiting at Kepler speeds), ring dust in the ring plane (Keplerian shear matching the rocks, thinning with clearance), foreground motes, and dark out-of-focus asteroids above the plane that slide past faster than the world and fade out near the centre of the screen. Reduced motion damps every layer (R). |
| 07 | Industrial station artwork | Verified | Voxel hub station with modules, crusher and lamps that expand with the operation (`voxel_world.gd`) (R, demo render). |
| 08 | Consistent visual scale | Implemented | Voxel models are built at true scale per class; canvas textures filter smoothly (linear) by default, and only the voxel and terrain data textures sample with nearest filtering. |
| 09 | Asteroid orbital physics | Verified | Each planet's belt is a wide ring around the planet, which sits directly above the station. The station is just inside the inner edge and the ring turns slowly past it (one turn near the station takes about 30 minutes), with differential orbits (v ~ 1/sqrt(r)), fragment drift with decay and anomalous wobble. Tests check every rock starts in the band, radius is preserved around the planet, inner rocks are faster and the revolution time (T). |
| 10 | Asteroid fragmentation | Verified | Large rocks split into 2-4 drifting fragments plus loose ore. A test checks exact ore conservation (T). |
| 11 | Progressive asteroid destruction | Verified | HP damage chips ore off in batches while cutting, 3 crack stages and hit flash. A test checks several hits are needed and ore is conserved (T). |
| 12 | Mining laser overhaul | Implemented | Beam charge-up, width from DPS, muzzle anchors, multi-mount secondary beams, per-kind colours and sparks. Voxel laser heads per weapon (`art/voxel/pipeline/laser_heads.py`) that track the target, spool, recoil and heat; a block-built voxel beam, rock heat glow, fracture gauge and fracture hit-stop (`src/art/mining_fx.gd`) (R). |
| 13 | Distinct mining weapon mechanics | Verified | 9 weapon kinds: beam, plasma (+40% vs large), charge (sticky AoE), lance (ignores formation armour), pulse (crits), pierce, chain, wide, graviton. A test checks each kind damages rock and conserves ore (T). |
| 14 | Tractor beam physics | Verified | Limited streams, throughput budget and acceleration into the hold. A test checks ore lands in cargo with nothing lost (T). The ship's tractor and every vehicle's ore pickup are drawn as rippling gravity beams with pressure rings running back to the emitter (R). |
| 15 | Flight overhaul | Verified | Mass from hull, equipment and cargo; RCS; boost; assist versus inertial modes (V toggles). Tests check inertial mode keeps momentum and capital hulls accelerate more slowly (T). |
| 16 | Mining impact feedback | Implemented | Screen shake and flash scaled by size and power, particles, explosion rings, floating text, discovery banners. Shake slider and flash toggle in settings (R). |
| 17 | Expanded spacecraft roster | Verified | 32 maker hulls in 5 tiers with roles and specials, bought in shops and showrooms (research gates removed in v0.66). Counts are tested (T). *(updated v0.70)* |
| 18 | Modular equipment (60+) | Verified | 66 items in 9 slots. Count tested; purchase and fitting tested (T). |
| 19 | Reactor and energy | Verified | Reactor output, capacitor, per-system draw, brownout. A test checks a shortfall causes brownout (T). |
| 20 | Thermal management | Verified | Weapon heat, cooling, buffer, overheat penalty and environment heat. Tested (T). |
| 21 | Shipyard interface | Implemented | Tiered hull list, animated preview, stat comparison with deltas, 9 slots with per-item deltas, mastery specialisations, 4 loadouts (R). |
| 22 | Physical ship upgrades | Done (v0.71) | Fitted guns, turrets, radiators and the sensor mast are drawn on every voxel hull (`art/voxel/pipeline/hull_fittings.py`, `godot/src/art/hull_fit.gd`), with cargo pods and mining heads from earlier work. |
| 23 | Ship mastery and specialisation | Verified | XP per hull, 5 levels, 5 specialisation paths with 3 ranks each. Tested (T). |
| 24 | Drone intelligence | Verified | Claim-based scoring, fleet behaviours, sector and resource preferences, retarget throttling. A test checks drones spread across rocks (T). |
| 25 | Mining robots and attachment | Verified | Robots land on rocks, rotate with them and strip the surface; deep drillers work formations. A test checks attachment (T). |
| 26 | Cargo logistics | Implemented | Real cargo moves between holds (no duplication): collectors, field transports acting as depots, haulers, player F-transfer. Covered by the fleet conservation test (T); haulers lack a dedicated test. |
| 27 | Processing chains | Verified | 16 recipes across refinery and factory. Inputs are consumed at cycle start and outputs added at the end. Tests check whole-batch consumption, no excess output and starvation status (T). |
| 28 | Orbital infrastructure | Verified | 9 structure types placed in the world (modules ring the hub, field depots on the ring's centre line beside the station, so the belt streams past them), with power and storage. Count and build tested (T); rendered (R). Ore crushers: the hub and every field drop-off have one. On the visible planet a delivered hold is split into chunks; gravity beams from the crusher's two pylons swing them into the hopper, and the meshing rollers crush them one at a time, with shake, dust, gravel from the chute and hazard lights. Each chunk is stocked or sold only once it is crushed. Off-screen planets, offline progress and tests deliver instantly. Tests check every unit is paid exactly once, the queue cap, and that a save taken mid-crush pays out on load (T); seen in renders at the hub and a field depot (R). |
| 29 | Fleet management | Implemented | Named fleets with sector, behaviour and resource preference; per-unit task, cargo and productivity; reassign; relocate to other planets (R). |
| 30 | Logistics overlay | Verified | Routes, structure statuses, rates and an automatic bottleneck diagnosis (mining, transport, inputs, storage, power) (R, demo render). |
| 31 | Capital machinery | Implemented | Crusher swallows fragments, excavator AoE, carrier wings, titan and platform anchoring. The stress test runs them; no dedicated behaviour test. |
| 32 | 40+ minerals and materials | Verified | 47 resources (32 raw, 15 manufactured), each with a producer and consumer (content validator in `tools/content.py`, CI checks drift). |
| 33 | Rarity and discovery | Verified | 6 rarity tiers in use, discovery rewards in credits, banners, rare cores giving unique blueprints whose bonus applies at once (T for tiers and discovery). *(updated v0.70)* |
| 34 | Technology tree | Replaced | Research was removed in v0.66. What it unlocked is sold in shops: plain stock, plus 24 plans (schematics, retrofits and megastructure charters) in `content.json` PLANS (`src/progression/plans.gd`). Old saves keep their plans and are refunded for the rest (T). *(updated v0.70)* |
| 35 | Dynamic economy | Verified | Per-resource saturation, 60% floor, recovery, events, planetary demand. Tested (T). |
| 36 | Contracts | Verified | Every job sits in the Contracts app on one five-tier scale (Easy to Elite), paying credits, items and reputation. A test covers the delivery path end to end (T). *(updated v0.70)* |
| 37 | Economic balancing | In progress | A scripted autoplay test checks early milestones. A perfect bot reaches first sale at ~27s, first equipment at ~2 min, first drone at ~3 min and a self-sustaining fleet at ~5-6 min; a human should take roughly twice as long, which is within the 1-2 / 3-5 / 5-10 / 15-25 minute targets. A planet-clearance probe (`-- --smoke --measure`, a bot that mines, sells and buys drones greedily) clears the first ring 25% at 17.5 min, 50% at 24 min, 90% at 38 min and 99% at 41 min; a human should take noticeably longer. The later game is not yet measured. |
| 38 | Offline progression | Verified | v0.47: capped at 2h and pays no taxes, royalties or trade (station accounts, `src/careers/accounts.gd`). Before: capped at 8h, limited by fleet mining and hauling throughput, real ore removal, storage and processing; detailed report on return. Tests check conservation, cap and no refill (T). |
| 39 | Multiple solar systems | Verified | 5 home systems with 5-8 planets each (30 planets) plus a generated galaxy beyond, free to jump between (jump permits removed in v0.60). Tested (T). *(updated v0.70)* |
| 40 | Galaxy map | Verified | Strategic map of the procedural galaxy with fog, ten overlays and orders (stage 6 section below). Generation, fog, free jumps, simulation levels and faction strategy are tested (T); every overlay rendered (R). |
| 41 | Planetary environment mechanics | Implemented | Environment keys (heat, cold, dense rings, magnetic sensor storms, dark fields, hard rock, shatter, accel) affect ship and economy. A test only checks they are present (T); individual effects are not yet tested. |
| 42 | Unique asteroid formations | Verified | Named multi-layer formations resist normal damage and peel layer by layer. Tested (T). |
| 43 | Planetary transformation | Implemented | City lights spread with clearance, development beacons and traffic lanes, habitat ring when cleared, industrial ring megastructure. Not yet captured in a render. |
| 44 | Megastructures | Implemented | 4 megastructures with staged credit and material supply and gameplay effects. Not yet covered by a test. |
| 45 | Interface redesign | Implemented | Rajdhani and Exo 2 typefaces with a smooth symbol font fallback, HUD bars, windows for every system, tooltips, escape menu, offline report (R, 1440x810). |
| 46 | Minimap and navigation | Implemented | Minimap with density heatmap, units, structures, formations and waypoint click; right-click waypoints; autopilot (E resumes) and return (R); cruise (Ctrl) for long legs (R). *(updated v0.70)* |
| 47 | Sound design | Implemented | 24 synthesized effects (`tools/audio.py`), pooled spatial players with voice limits. Files load without errors; every effect measured as non-silent with peaks at or below 0.9 (no clipping). Not yet judged by ear. |
| 48 | Dynamic soundtrack | Implemented | 4 synthesized stems layered by empire size on separate Music/Ambience/SFX buses with volume sliders. The stems are 20-second loops (measured non-silent and unclipped), so long sessions may feel repetitive. Not yet judged by ear. |
| 49 | Tutorial, achievements, accessibility | Implemented | Step tutorial, 26 achievements (unlocking is tested), remappable keys, UI scale, colour-assist symbols, pause, reduced motion, shake and flash settings. Landscape touch controls (multitouch floating stick, hold buttons, tap waypoints, pinch zoom, portrait rotate prompt) were checked in the exported Web build under Android phone emulation in Chromium; not yet tried on a physical device. The remap UI has not been exercised in an automated test. |
| 50 | Performance, saves, release engineering | Verified | Spatial grid, cached fleet data, 4 Hz off-screen sim: 500 units and 3000 rocks run at ~31 ms per frame headless (T). Saves are versioned with atomic write, 2 backups, corruption fallback and v3 migration (T). Web and Linux exports were built locally with the 4.8 rc3 templates. The exported Linux binary passes the full suite, and the Web build loads, renders, takes keyboard input and fills the browser window in headless Chromium (only autoplay-audio warnings logged). CI compiles every script, runs the suite and exports Windows/Linux/Web; all three workflows passed on main after the merge (commit daf4740), including the Windows export. The welcome notice and menu show the version and the CI-stamped commit and date, so a player can tell which deploy is loaded. |

## Ring layout and station relocation (post-overhaul)

Belts were small discs around the station and a planet cleared in about 10 minutes, so the layout changed:

- The planet sits directly above the station. Its ring is three times its old belt radius and holds twelve times as many rocks (about 1,000 on the first planet), and it turns slowly past the station. The clearance probe went from about 10 min to 41 min for the first planet.
- Rings are generated when a planet is first reached, which keeps saves small. Unreached planets count as 0% cleared.
- The next planet charts at 40% clearance (it was 75%).
- **Relocate station** (Industry window) brings the richest remaining arc round to the station. It turns the ring rather than moving the station, so vehicles and structures stay with the base. Its cost scales with the planet. Tests check that ore is conserved and that ore comes back within reach.
- **Orbital view:** zooming out past play distance tilts the camera into a Saturn-style oblique view centred on the planet. The world is squashed vertically, the planet is drawn round and lit in the tilted frame, and it hides the far side of the ring and anything on it. Play stays top-down when zoomed in, and mouse and touch input go through the game node's transform so aiming and waypoints stay correct while tilted.
- **Station at the bottom (save version 6):** the planet now sits straight above the station, so the station is at the bottom of the ring and, in the zoomed-out orbital view, in front of the planet; a pulsing beacon of constant screen size marks it when zoomed out. Version 5 saves turn every world's rocks, ore, vehicles, structures and queued intake about the station by the change of direction (-1.25 pi), along with the player, and renumber fleet sectors (eighths around the station) by the same five steps. A test turns a save back into the old layout, migrates it and checks that rocks land within half a unit of where they were, every rock is in the band, nothing is lost and sectors map to the same ground.
- Save version 5 regenerates each reached planet in the new layout. It removes whole rocks until the planet's clearance matches what it was before, and keeps loose ore, vehicles with their cargo, and structures. A test checks the carry-over on a legacy save.

## Fuel, rescue and the flight border (post-overhaul)

Code: `godot/src/flight/fuel.gd` (refuelling, warnings, rescue tug, refuelling drone) and the flight model in `godot/src/flight/ship.gd`.

- **Fuel:** the tank holds 60 x sqrt(hull mass / 10), +40% per Fuel tanks upgrade level; bigger hulls burn proportionally more, so range per tank depends on the upgrade, not the hull. Thrust burns 1 x sqrt(mass / 10) per second at full thrust, x3 while boosting; drifting burns nothing. Docking at the station (not field depots) refuels at 60 per second for free. Old saves start with a full tank.
- **Warnings:** a low-fuel warning at 25%, a "bingo" warning once the tank can no longer cover the flight home at cruise (with a 25% margin), and a blinking fuel bar. Below half a tank, R and HOME head for the station rather than the nearest depot.
- **Stranded:** an empty tank cuts thrust and the ship drifts to a stop. R, HOME or the on-screen button call a rescue tug: 300 x (planet + 1)^1.3 + 20% of credits (debt does not lower it). If you cannot pay you go into debt: credits go negative, the HUD shows DEBT in red, every purchase is refused (they already required credits >= cost), and income pays it off; a notice marks the debt being cleared. The tug flies out, latches on with a cable, tows the ship home and refills it.
- **Refuelling drone** (shop stock since v0.66; 1800 CR): escorts the ship, pumps 22 fuel per second through a hose once the tank is below 65% (or empty), carries 120 fuel shown in its towed tank, and flies home to refill when dry, leaving you on your own meanwhile.
- **Flight-control border:** the player ship is held within the ring's outer edge + 3000 (since v0.67; it was planet radius + 400) (it was already clamped there silently). It now pushes back softly and shimmers at the contact point; vehicles are not limited.
- Tests cover burn and drift, the upgrade, no thrust when dry, stranding, the fee (charged once and capped by credits), the tow home and refill, station refuelling, the drone's research gate, conservation of fuel and its tank limit, its refill trip, the border holding the player, and vehicles passing it. The autoplay bot never strands (its lowest fuel is about half a tank) and the early milestones are unchanged.

## External cargo storage (post-overhaul)

Every vehicle that carries ore shows its hold outside the hull, and the hold visibly fills and empties (`godot/src/art/storage.gd`). It is purely a view of the existing cargo arrays, so capacity, balance and saves are unchanged.

- Styles: towed hopper trains (the player ship, with 1-6 hoppers by hold size; shuttles, freighters and haulers), a towed cargo net that swells (collectors), side-slung skips (barges), a towed tank that shows processing throughput (refinery ships, which refine as they scoop), and container racks (capital ships and platforms).
- Towed parts follow on a rope chain. Ore lumps sit at seeded positions, fill from the rear forward, and interleave resources in proportion. The lump colours are cached until the hold changes.
- The old hull-mounted cargo pods are gone; the hold upgrades now show as a longer hopper train.
- Tests check that the fill matches the hold, the resource shares, the interleaving, that a single unit of ore still shows, that every hauling vehicle has storage, and that a bigger hold tows more hoppers. Visuals were checked in captures with the `--gallery` and `--cargo <fraction>` developer flags, and frame time was unchanged.

## Ring sectors and claims (factions stage 1)

First stage of the factions, colonisation and combat design. Code: `godot/src/careers/claims.gd`.

- Each planet's ring is split into 12 sectors fixed in space around the planet; the belt turns through them. Sector 1 is the arc beside the station. The station's sector and its two neighbours start as yours (they cover everything the player ship can reach), so early play is unchanged.
- Vehicles only pick rocks in sectors you own; the player ship can mine anywhere. Extraction platforms anchor only in owned sectors.
- **Claim** (Industry window, Ring sectors): a new claim must border a sector you own. It costs 250 x (planet + 1)^1.3, x1.55 for each claim beyond the home three.
- **Outpost:** a drop-off depot built in the middle of a claimed sector (2.5 x the depot price, scaled by planet), so vehicles working there unload nearby.
- The ring shows sector borders and an ownership band (solid orange for yours, dashed grey for open), sector names when zoomed out, and a beacon pylon in each claimed sector.
- Saves: `w.sectors` is created on first use, so older saves need no migration and start with the three home sectors. Offline throughput is unchanged.
- Tests check the home sectors, the sector mapping, that vehicles only pick claimed rocks, claim adjacency, cost and escalation, outposts as drop-offs, and that claims survive a save. The clearance probe (bot claims next to its income) clears the first planet in about 43 min, in line with the 41 min before.
- Dev flag `--claims` claims two extra sectors and builds an outpost for renders.

## Factions and standing (factions stage 2)

Code: `godot/src/factions/factions.gd`; the window is Factions (H).

- Three AI factions: the Vharr Swarm (enemy, starts at -60, Hostile), the Rustbanner Clans (neutral, 0) and the Aurelian Concord (friendly, +20). Standing runs from -100 to +100 in five tiers: Hostile, Wary, Neutral, Friendly, Allied.
- Territory: factions hold ring sectors on the planets of their home systems: Kepler Reach has one Rustbanner sector on each planet after Terra, Ember Verge 4 Rustbanner, Glacier Drift 2 Concord + 2 Rustbanner, Aurora Expanse 5 Vharr, Eidolon Rift 4 Concord + 2 Vharr. Holdings fill from the far side of the ring, so the player's three home sectors stay free. A faction sector cannot be claimed (buying and force come in stages 3 and 4). Seeding happens once per world, so stage 1 saves pick it up.
- Faction miners (two per held sector) strip rocks in their own sectors only and carry the ore to their outpost. What they take is counted (`stats.faction_mined`) and funds the faction's treasury (`S.fac_econ`), which later stages spend on fleets and expansion.
- Standing changes: gifts (+6; Vharr tribute +4 but never above Wary), contracts posted by the Clans and the Concord (+6), and mining a rock in a faction's sector (-3, with a notice at most every 45 s).
- The old contract factions are the player's own divisions; their reputation and sale bonus are unchanged.
- Visuals: voxel faction outposts and miners (`vx_<faction>_outpost`, `vx_<faction>_hauler`), voxel claim beacons, and claimed outposts use `vx_struct_outpost`. Sector bands take the owner's colour.
- **Belt regrowth:** once a belt is 85% cleared (or done), small common rocks drift back in at 1.2% of the original ore per hour, up to 25% of the original belt. It runs offline too (inside the existing 8 h cap). This replaces "asteroids never respawn" at Angus's request.
- **Repeatable tests:** each suite seeds the global RNG and rock fragmentation draws from it, so smoke runs give the same result every time (the autoplay checks used to fail about one run in three).
- Tests: faction starting tiers, Vharr holdings on an Aurora planet, faction sectors locked, miners strip only their own sectors and fund their treasury, poaching, gifts and the tribute cap, faction contracts, save round trip, and belt regrowth (none on a fresh belt, about 1.2% an hour, small and common rocks, stops at 25%).
- Dev flag `--visit-sector <k>` parks the (paused) ship beside a ring sector for renders.

## Combat core (factions stage 3)

Every ship is a remotely piloted drone: losses cost money, never lives.

- `src/flight/combat.gd` (pure sim) and `src/flight/combat_view.gd` (drawing). Ten warship classes (fighter to dreadnought, plus point-defence batteries) with roles, a counter table and command points (10 + 2 per owned sector).
- Shipyards build one hull at a time from credits and factory parts. War fleets have doctrines (defensive, aggressive, escort, interception, siege), a retreat threshold and optional auto-replacement of losses.
- Hostile factions raid only where they hold a base, or from deep space once your territory is large. Raids are announced 45 s ahead, steal cargo and disable drones, and never enter 420 px of your station. Sieges capture faction sectors.
- Wrecks: your own refund half their cost once the field is calm; foreign wrecks give parts and tech fragments (four unlock a faction tech; carriers and dreadnoughts need one).
- Flagship drone: can be destroyed, losing its cargo; it relaunches at the station after 8 s for a fee of 25% of the hull price, capped at 20% of credits.
- Offline: no ship or territory losses; raid losses are capped at 10% of what was earned.
- Hooks for stage 4 (null-checked): `diplomacy.raids_allowed`, `diplomacy.allies_defend`, `ftech.active/owned/add_salvage`.
- Tests: `test_combat` (counters, repair, salvage, raids, sieges, flagship, offline, saves). A 120-ship battle steps in about 10 ms.
- Dev flag `--battle` sets up a skirmish and a shipyard build for renders. Military window: J.

## Diplomacy and trade (factions stage 4)

Code: `src/factions/diplomacy.gd` (treaties, truces, land), `src/careers/trade.gd` (routes, freighters, shop entry points), `src/factions/ftech.gd` (foreign technology), `src/ui/ui_diplomacy.gd` (Factions window pages), tests in `src/tests/tests_diplomacy.gd`. All state is created on first use (`S.diplo`, `S.trade`, `S.ftech`, `S.fgoods`, `lease` on sectors), so stage 3 saves load unchanged; save version stays 6.

- **Treaties** (Factions → Standing & treaties): border pact (standing -15), open trade (+10), non-aggression (0), alliance (+50). Each costs credits paid into that faction's treasury, raises standing by 3, and lapses if standing falls 10 below its minimum. Non-aggression and alliance stop that faction's raids (combat checks `raids_allowed`); allies send three ships when you are raided (`allies_defend`); colonies (stage 5) read `border_pact`. The Vharr sign nothing.
- **Vharr truce:** raw ore from stock (commonest first) worth 600 x planets^1.4 CR buys 30 minutes without Vharr raids. Each truce in a row costs 35% more; the price relaxes one step per hour without one. The ore goes to the Vharr treasury.
- **Land:** buy or lease faction sectors on charted planets. The Clans sell at standing -30 or better, the Concord at +15, the Vharr never. Price = (1000 x (planet+1)^1.3 + 20% of the ore value in the sector) x (2.2 - standing/100, 1.2 to 3.0), -10% with open trade. A faction keeps half its holdings on each planet of its home system. A lease costs 12% up front, then 25% (20% with open trade) of the value of every ore chunk freed there; their miners stand down, your vehicles may work it, and mining it is not poaching. Leases end if standing collapses.
- **Trade routes** (Factions → Trade routes): freighters (2500 CR x 1.18 per freighter, plus 10 refined iron and 6 copper wire) run from a station to a Clan or Concord port on a charted planet. Up to 6 routes, 6 freighters each, 40 units per freighter per trip. Trips take 60 s inside one ring (the freighters fly out to the ring's inner edge and follow it round to the port), 150 s to another planet and +120 s per system. Auto export ships what the faction wants most (Clans: common raw ore at 1.25x, Concord: refined goods at 1.4x), never "keep" stock or anything your industry consumes. Price x (1 + standing/250), less a 12% tariff unless open trade. Each trip raises standing by 0.3, returns that faction's goods (contraband or relic shards), and adds 20% of the value to the partner's treasury.
- **Raids on routes:** risk comes from Vharr presence on the route's systems (or an active combat threat), and from the Clans when they are hostile, scaled by your territory (25% for a new operation up to 100% at 9+ claimed sectors). Mercenaries (6% of sales, needs Clan standing 0 or the Mercenary charter) x0.35, Concord alliance x0.5, Concord shield lattice x0.7, an escort war fleet 1/(1 + power/50), a Vharr truce removes the Vharr share. A raid steals one freighter's cargo (never credits) and puts that freighter in repair for 3 minutes; freighters are never destroyed. Urgent alerts use combat's alert banner.
- **v0.47:** unescorted sales wait in the home station's account (3 unclaimed trips, then the freighters wait at port); escorted convoys (merc escort on your own freighter) can't be raided and pay 30% more on arrival. Routes stand still offline. Before v0.47: routes ran in the same 24 time slices as industry. Expected losses replace dice rolls, stay under 10% of route sales, and no freighter is put out of action. The offline report lists trips, credits, goods and losses.
- **Foreign technology** (Factions → Foreign tech, and the Research window): replaces skill trees. Your corporation keeps its own tree (modular equipment, adaptable manufacturing, conventional weapons); twelve foreign technologies, four per faction, each with effects no other faction offers. Vharr: lance emitters (+25% warship damage, +15% mining), self-repairing armour, spawning pods (-30% claims and outposts), swarm coordination (+15% vehicle speed). Rustbanner: salvaged plating (free, faster repairs, -40% rescue fee), scavenger rigs (+50% salvage, +25% tractor), scrap flingers (+15% warship damage, +10% mining), mercenary charter. Concord: shield lattice (+40% shields, -30% route raids), precision focusing (+30% range, +50% vs formation shells), harmonic reactors (+20% grid power, +15% ship reactor), relic resonance (+25% lab research). Get them by buying (Clans and Concord, priced by standing), researching (RP plus that faction's goods; Vharr cores also drop when you break rocks in Vharr sectors) or salvage (four fragments; combat calls `add_salvage`). Integration slots: 2, +1 per 8 corporation technologies, up to 8. Stage 3's `S.navy` fragments migrate in.
- **Shops:** `trade.item_price/item_lock/item_buy({kind, key}, wi, vendor)` are the shared purchase entry points for the physical station shops; remote purchase stays the default.
- **Window tabs** now sit on their own wrapping row, so the window no longer runs off screen with the Military tab (and the Colonies tab to come).
- **Tests:** 130 checks: tech purchase, price by standing, integration slots and effects, research and salvage, navy migration; treaty locks, lapse and allies; truce cost, conservation and expiry; land prices, home-region protection, Concord and Vharr rules; lease royalties, no poaching, miners standing down, lease ending; route conservation (stock out = sold + stolen, credits match), goods, standing, timing, risk factors, raid rate, repair; offline conservation and the 10% cap; save round trip and loading a save with no stage 4 data. The full suite is 609 checks and the 500-unit stress frame is unchanged (23.6 ms). Six full routes and every lease cost 0.007 ms a frame; the royalty hook 2 us per ore chunk.
- Builds: Linux, Windows and Web exported locally with the 4.8 rc3 templates. The Linux binary passes the suite; the Web build loads in headless Chromium with no errors and opens the Factions window.
- Dev flags: `--diplo-demo` (a mid-game diplomatic position with routes, treaties, a lease and foreign tech) and `--fac-page <standing|land|trade|tech>` with `--open factions` for renders; `-- --smoke --diplo` runs only the stage 4 suites.

## Colonies and influence (factions stage 5)

- `src/factions/colonies.gd`: settle a planet where you hold four sectors. Colonies are always in space, as orbital stations, ring habitats or asteroid colonies, never on a planet's surface.
- Seven templates: mining (asteroid colony), manufacturing, commercial, research, military fortress, logistics hub and balanced (ring habitat), each with its own bonus. `colony_look(wi)` gives views the template, form, seed and city-light level, so every settled planet can look different.
- Per-colony budgets: a colony keeps a chosen share of its taxes and spends it on automatic build priorities (claims, outposts, point defence, a fleet requirement, production targets), top first.
- Production targets run real factory recipes from your stock while it is below target. Manufacturing colonies work 2.5x faster.
- Regional administration: colonies are grouped by star system. Each system supports two colonies plus two per hub, and settings can be applied to every colony in a system at once.
- Population grows when you supply Fuel cells (plus Electronics at hubs) and pays taxes under a chosen policy. Cleared belts pay 25% more, and their outposts are refitted as housing.
- Hubs (seven sectors and 1,500 people) add a shipyard and command points, reach the whole planet and stop faction spread there. Beyond a system's admin cap, tax efficiency falls.
- Influence: a colony lets you claim two sectors out from your own. AI factions spread slowly into empty sectors beside theirs, the Vharr fastest; a border pact from stage 4 stops it.
- v0.47: taxes pay into the station account (10 minutes held, collected by docking); nothing offline. Tests: `test_colonies`. Window: C. Dev flag: `--colony <template> [--hub]`.

## Endgame (factions stage 7)

- `src/factions/endgame.gd`: galaxy share (from `galaxy_sim.share("you")` when stage 6 is present, otherwise owned sectors out of all sectors), 24 milestones in eight areas with credit and research rewards, and four victory paths. Each path is won once, and play continues afterwards.
- Vharr incursion war arc: triggered by escalation, with three escalating waves against your most valuable planet. It pauses during a truce, and breaking it pays 500K CR and standing with the other factions.
- Concord relic sites: one per charted planet from the fourth on. Hold your ship within range for 20 s to excavate it for research and Concord tech (via `ftech.add_salvage` when present).
- Combat visuals now use `FStyle`: faction ship models and plumes, faction beams, shipyard scaffold and hull stages, and wreck models.
- Goals window: Y. Tests: `test_endgame`. Dev flag: `--relic`.
## Procedural galaxy and strategic map (factions stage 6)

Code: `src/galaxy/galaxy_gen.gd` (seeded generation, pure data), `src/galaxy/galaxy.gd` (fog, jump routes, ownership, archetype effects, surveys), `src/galaxy/galaxy_sim.gd` (simulation levels and faction strategy), `src/core/scenes.gd` (scene and transition layer), `src/galaxy/galaxy_map.gd` (strategic map). Tests: `src/tests/tests_galaxy.gd` (run alone with `-- --smoke --galaxy-only`).

- **Size is one setting:** `db.GALAXY_SYSTEMS` (25 for now: the 5 hand-built systems plus 20 generated). A save keeps the seed and size it started with, so changing the setting later only affects new games. Dev: `--galaxy-size N`. New games get a random seed; tests and pre-galaxy saves use a fixed default seed.
- **Layout:** a three-arm spiral (four arms from 80 systems). The home cluster sits at the outer end of arm 0 with Kepler Reach outermost. Lanes are the home chain, a Euclidean minimum spanning tree (so every system is reachable), then short non-crossing extra links. Kepler always has a free generated neighbour.
- **Eight archetypes**, each with its own planets, resources and effects: industrial (4-6 dense metal worlds), trade junction (many lanes, +5% sale price), chokepoint (articulation points of the lane graph, defenders x1.6), ancient relic (anomalous worlds, relics and chronite, rare-core luck x1.6), hostile stronghold (faction capital, protected, defenders x2), isolated frontier (dead ends with rare minerals), neutral commercial capital (free port: +10% sale price, never claimable), abandoned industrial territory (belts 35-60% stripped, derelicts pay salvage once).
- **Strategic value** = economy x archetype weight + lane position (betweenness, doubled for chokepoints). Across 24 seeds the best system is worth 4.8 to 11.8 times a lower-quartile one. Galaxy share (`galaxy.share`, also `galaxy_sim.share("you")`) is value-weighted.
- **Guarantees (tested over 24 seeds):** connected; all eight archetypes; every raw resource in a generated system outside the factions' protected home regions; a free-port exchange within two jumps of Kepler (the centralised NPC exchanges for docking; `galaxy.exchanges()` and `galaxy.nearest_exchange(si)`).
- **Difficulty:** generated planets get a rank on the home cluster's 0-29 scale from their jumps to home, and every price, reward and royalty that used the planet index now uses `db.rank(pi)`. Home planet indices 0-29 never change.
- **Faction home regions:** Rustbanner in the arm next to yours, Vharr in the far arm, Concord in the core, each a capital plus nearby systems, protected and visible as landmarks.
- **Fog of war:** systems are hidden, charted (name, owner, lanes) or surveyed (planets, resources). Arriving surveys a system and charts its neighbours; survey probes fly along lanes and survey remotely. Rings generate only when first reached.
- **Jumps:** no permits (removed in v0.57). Any system with a lane route through systems on your map can be jumped to; drive fuel per lane limits one jump, and arriving charts the system.
- **Three simulation levels:** the planet you are at runs in full; the rest of your system, systems one lane away and any world with warships in it run the real simulation at 4 Hz with nothing drawn; everything else runs as an aggregate economy every 5 s (the offline throughput model, no ship, rock or projectile moves). Belt regrowth checks are batched (10 s nearby, 60 s distant). Combat and colony steps are called through null-checked hooks.
- **Faction strategy:** each faction earns from the systems it holds, pays garrison upkeep, buys garrison strength up to what each system supports, expands into free neighbours and sends fleets along lanes against factions it is at war with (Vharr against both others; Rustbanner and Concord only skirmish with a big edge). Battles use attrition with the defender's terrain bonus. Protected home regions never fall. It never targets the player or the home cluster, and offline it cannot take anything from you. It is deterministic per seed. `galaxy_sim.strength(fac, si)` and `threat(si)` are there for raid sizing.
- **Strategic map (G):** zoom, pan, fog, lanes, owner rings, protected regions and capitals, route preview, and ten overlays: territory, diplomacy, military, trade, resources, industry, colonies, fleets, contested and threats. Orders from the map: jump, send a survey probe, relocate a fleet, claim the next sector. Galaxy share for you and each faction is shown.
- **Scene and transition layer:** jumps play a steerable hyperspace tunnel (WASD bends it) that hides the system change behind a flash; if anything is still loading it keeps playing. Other modes plug in with `register_sequence` and `register_mode`, then `enter` and `exit`: scenes load on a thread during the in-sequence, the sim keeps running, and everything is freed on exit. The walkable-stations and racing threads use this.
- **Saves:** no version bump. `S.galaxy` holds the seed, size, fog, owners, garrisons, fleets, battles, probes and salvage, and is filled in for older saves. Tests: round trip, loading the save's own galaxy over a different one, a 30-system save staying 30, and a pre-galaxy save migrating and running.
- **Checks:** 78 stage 6 checks, including ore conservation in the aggregate simulation (ore leaving the belt equals ore delivered), and that distant worlds move no ships or rocks. Full suite: 806 checks pass. The Linux export passes the stage 6 suite, and the Web export loads and opens the map in headless Chromium with no console errors.
- **Benchmark (300 systems, 1,134 planets):** generation 420-480 ms (once per load), faction strategy about 5 ms per step (every 2 s), the aggregate step for 20 distant fleets about 13 ms (every 5 s), service overhead about 0.01 ms a frame.
- **Left for full size:** spread the 5-second aggregate step over frames so it never hitches; make stub worlds lazy (1,134 stubs are fine, several thousand would bloat saves); cache `combat.escalation()`, which loops every world each call; draw the map's lanes and labels with level of detail past about 100 systems; tune faction expansion rates for a big galaxy. Dev flags: `--jump-demo`, and on the map `--map-overlay`, `--map-zoom`, `--map-system`, `--reveal`, `--map-sim`.

## Roaming area (done)

- The flight border is a circle round the planet covering the whole ring plus 1,400 units of open space (it was the planet radius plus 400 round the station). `ship.border()` and `ship.border_centre()`.
- Fuel: field depots and outposts refuel at half rate (`fuel.pump()`, `pump_dist()`); the bingo warning and the fuel-home estimate measure to the nearest pump.
- Minimap follows the player; station and signals show as edge pips when off the map.
- `src/galaxy/discoveries.gd`: 8 seeded points of interest per world (derelict, cache, vein), positions from the planet seed, found ids saved in `w.pois_found`, so old saves need no migration.
- Dev flags: `--poi N`, `--farside`.

## Balance pass (after v0.10)

- Probe: `godot --headless --path godot -- --smoke --balance [--income]` prints opening-hour income, colony growth and payback by planet and template, raid sizes and timing by escalation, incursion waves and milestone rewards (`src/tests/balance_probe.gd`).
- Baseline: about 120K CR is earned in the first hour on Terra.
- Colonies: growth 0.001/s logistic (hub size around 50 min, full around 90 min). Tax per person is 0.004, 0.006 or 0.009 by policy, times 1 + 0.15 x planet rank. Cost is 90K x 1.6^colonies x (1 + rank)^0.7. Payback runs from about 75 min (Terra, commercial) to 3 h (later planets).
- Raids: size = min(2500(1+e)^1.6, 3000(1+e)^1.3 + half the local treasury), with home space paying any shortfall. The first raid comes after 600/(1+0.15e) s, then every 600 to 1000/(1+0.15e) s.
- Incursion at escalation 5; waves of 25K, 50K and 100K x (1 + 0.25e). Faction spread: Vharr 40 min, Rustbanner 60 min and Concord 80 min per sector.

## Missions (Star Citizen parity, phase 1)

Code: `godot/src/careers/jobs.gd`, generation in `economy.make_contract`, window `ui.build_jobs` (Industry hub, Missions tab, Z). Tests: `test_jobs` (run alone with `-- --smoke --jobs-only`). Dev flag: `--jobs` takes an extraction, a bounty and a salvage mission on Vulcan, travels there and parks by the prize rock (`--jobs-here` stays at Terra).

- v0.16 shipped a job board with crate hauling and bounties that pulled players away from mining. Angus asked for every mission to be about mining and to need travel, so the board became the mission board: contracts and field missions in one list, under Industry, with no command-bar button and no autopilot on accept (Track sets a waypoint, Travel opens the Galaxy map on the destination).
- **Extraction:** a prize rock (34/46/58 size by tier) of a rare ore, usually the destination's own, is placed on another planet's ring when you arrive. Progress counts that ore delivered after accepting (`industry.deliver` calls `jobs.on_delivered`). Priority and Elite rocks are guarded by Vharr fighters (and a corvette on Elite). If the rock is gone and none of its ore is loose or in your hold, a new one is charted after 45 s.
- **Bounty (claim-jumpers):** a named Vharr raider (Fighter / Corvette + 1 / Destroyer + 2 by tier) camps on another planet's outer rim, beyond the ring; Bounty and Elite missions prefer other star systems. Any kill pays.
- **Salvage:** a voxel wreck on another planet's ring or rim; hold within 95 units for 12 / 18 / 25 s. **Prospecting:** find a discovery point on another planet.
- Ore orders, clearance and expansion are unchanged; stock-only rare orders are no longer generated. Pay scales with travel: x1.35 for another planet, +0.6 per jump.
- Tiers, rep thresholds, blueprint hooks and saves are as in v0.16. Old hauling jobs in a save are cancelled without penalty.

## Starting-point audit

- `godot/game.gd` (665 lines): a single script holding the whole simulation. It has 8 planets with seeded, finite, orbiting asteroids, a manual laser, 10 autonomous unit types, 3 structure types, 3 research keys, 6 hulls and equipment in 6 slots limited by reactor power. Delivered ore was sold at once. Saves used `store_var` with no version field.
- `godot/art.gd`: 19 small ASCII pixel grids, with rocks recoloured per mineral.
- `godot/content.json`: 14 resources, 8 planets, 7 upgrade tracks, hulls, units, equipment, research and structures.
- CI: `godot.yml` exports for Windows and Linux. `pages.yml` exports the Web build to GitHub Pages.


## v0.22 rework: space career game

The plan and its milestones live in the project's planning doc. Every milestone is a module in `godot/src/` with its own save store (`stores.gd`) and talks to the others through the event bus (`bus.gd`). The checks are in `godot/src/tests/tests_rework.gd` (run with `-- --smoke --rework-only`).

| # | Milestone | Status | Module | Notes |
|---|---|---|---|---|
| M0 | Foundations | Verified | `bus.gd`, `stores.gd`, `save.gd`, `far_rocks.gd` | Event bus, domain stores, compressed save v7 with backup of the old file, four v0.21 fixture saves that must migrate (T). Zoomed-out batching: draw calls 2,716 → ~351 at zoom 0.12 (R). |
| M1 | Universe | Verified | `universe.gd` | Home cluster open, security levels, a station per system, 2 seeded orbital sites per planet, lightspeed drive and drive fuel (T). |
| M2 | Piloted combat | Verified | `pilot.gd` | Shield faces, power pips, subsystems, missiles/flares, site defenders and bounties, ambush, disable and strip, death, med bay and insurance (T). |
| M3 | Law | Verified | `law.gd` | Wanted 0-5 per jurisdiction, witnesses and relays, fines, police, hunters, Gravelock prison with merits and escape (T). |
| M4 | Contraband | Verified | `contraband.gd` | Lab stashes, crates, open hold vs shielded compartment, scans and evasion, Outer Rim black markets (T). |
| M5 | Merchant | Verified | `merchant.gd`, `ui_career.gd` | Per-station commodities, saturation and recovery, events, aging price data, contracts with twists, insurance, warehouses (T). |
| M6 | Miner | Verified | `plots.gd` | Survey grades, leases, contract plots, unlicensed mining, Cindrite (T). |
| M7 | Salvager and crafting | Verified | `salvage.gd` | Derelict stripping with the salvage beam, black boxes, rare tech, blueprint-gated gear crafting (old saves keep all recipes) (T). |
| M8 | Explorer | Verified | `explore.gd` | No jump permits: jumping in charts a system, scanner ping, signals, relics, colony ratings, data sales (T). |
| M9 | Mercenary and pirate | Verified | `merc.gd` | Escorts, bounties, conflict zones and bonds, wingmen, traders, interdiction and boarding, Clan runners; classic 2D racing view removed (T). |
| M10 | Balance and migration | Verified | | Early-game pacing checks pass on a fixed seed; home plots carry no grade bonus or Cindrite; v0.21 fixtures migrate and run (T). |
