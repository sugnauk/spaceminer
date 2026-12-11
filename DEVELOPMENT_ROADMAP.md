# Beltbreaker — Development Roadmap

Status values: **Not started** · **In progress** · **Implemented** (the code runs in the game) · **Verified** (covered by an automated test, marked T, or a recorded render check, marked R).

Automated tests live in `godot/src/tests.gd` and run with `godot --headless --path godot -- --smoke`. Render checks are xvfb captures of the running game (`--demo`, `--open <window>`, `--fire`, `--overlay`, `--zoom <z>` developer flags).

| # | Objective | Status | Notes |
|---|---|---|---|
| 01 | Spacecraft artwork overhaul | Verified | 20 hand-authored hull grids in `src/sprites.gd`: mirrored, auto-outlined, top-left lit, with nozzle/muzzle/light anchors. Checked on a contact sheet and in game (R). |
| 02 | Industrial vehicle artwork | Verified | 14 vehicle grids with distinct silhouettes per role. Checked on a contact sheet and in the fleet window (R). |
| 03 | Animated spacecraft components | Implemented | Engine flames scale with thrust, RCS puffs, blinking nav lights, cargo doors, robot arms, crusher drums, charge glow and overheat glow. Flames and lights seen in renders; doors and arms not yet captured in a render. |
| 04 | Asteroid artwork overhaul | Verified | Procedural pixel rocks: 8 shapes x 13 size classes, mineral veins per category, rare glints, damage-stage crack overlays. A test confirms 30+ variants (T). |
| 05 | Planetary artwork | Verified | 12 planet palettes sampled on a sphere with dithered shading, glow layer and city-light layer; rings. Rendered in the background and galaxy map (R). |
| 06 | Parallax space environments | Verified | Nebula, two star layers, galaxies, planet, moon and dust at separate depths; reduced-motion setting damps it (R). |
| 07 | Industrial station artwork | Verified | Hub sprite plus 10 building sprites. The station visibly expands with trusses, solar wings and depots as the operation grows (R, demo render). |
| 08 | Consistent visual scale | Implemented | Everything draws at one density (PX = 2 world units per sprite pixel) with nearest filtering. Rocks use fine size classes and draw at exactly PX. Background planets use integer multiples only. |
| 09 | Asteroid orbital physics | Verified | Differential orbits (v ~ 1/sqrt(r)), fragment drift with decay, anomalous wobble. A test checks that radius is preserved and inner rocks are faster (T). |
| 10 | Asteroid fragmentation | Verified | Large rocks split into 2-4 drifting fragments plus loose ore. A test checks exact ore conservation (T). |
| 11 | Progressive asteroid destruction | Verified | HP damage chips ore off in batches while cutting, 3 crack stages and hit flash. A test checks several hits are needed and ore is conserved (T). |
| 12 | Mining laser overhaul | Implemented | Beam charge-up, width from DPS, muzzle anchors, multi-mount secondary beams, per-kind colours and sparks (R). |
| 13 | Distinct mining weapon mechanics | Verified | 9 weapon kinds: beam, plasma (+40% vs large), charge (sticky AoE), lance (ignores formation armour), pulse (crits), pierce, chain, wide, graviton. A test checks each kind damages rock and conserves ore (T). |
| 14 | Tractor beam physics | Verified | Limited streams, throughput budget and acceleration into the hold. A test checks ore lands in cargo with nothing lost (T). The ship's tractor and every vehicle's ore pickup are drawn as rippling gravity beams with pressure rings running back to the emitter (R). |
| 15 | Flight overhaul | Verified | Mass from hull, equipment and cargo; RCS; boost; assist versus inertial modes (V toggles). Tests check inertial mode keeps momentum and capital hulls accelerate more slowly (T). |
| 16 | Mining impact feedback | Implemented | Screen shake and flash scaled by size and power, particles, explosion rings, floating text, discovery banners. Shake slider and flash toggle in settings (R). |
| 17 | Expanded spacecraft roster | Verified | 20 hulls in 5 tiers with roles, specials and research/material gates. Counts are tested (T). |
| 18 | Modular equipment (60+) | Verified | 66 items in 9 slots. Count tested; purchase and fitting tested (T). |
| 19 | Reactor and energy | Verified | Reactor output, capacitor, per-system draw, brownout. A test checks a shortfall causes brownout (T). |
| 20 | Thermal management | Verified | Weapon heat, cooling, buffer, overheat penalty and environment heat. Tested (T). |
| 21 | Shipyard interface | Implemented | Tiered hull list, animated preview, stat comparison with deltas, 9 slots with per-item deltas, mastery specialisations, 4 loadouts (R). |
| 22 | Physical ship upgrades | Implemented | Fitted equipment adds visible parts (pods, turrets, radiators, dishes, nacelles, bays) to the hull sprite. Not yet captured per item in a render. |
| 23 | Ship mastery and specialisation | Verified | XP per hull, 5 levels, 5 specialisation paths with 3 ranks each. Tested (T). |
| 24 | Drone intelligence | Verified | Claim-based scoring, fleet behaviours, sector and resource preferences, retarget throttling. A test checks drones spread across rocks (T). |
| 25 | Mining robots and attachment | Verified | Robots land on rocks, rotate with them and strip the surface; deep drillers work formations. A test checks attachment (T). |
| 26 | Cargo logistics | Implemented | Real cargo moves between holds (no duplication): collectors, field transports acting as depots, haulers, player F-transfer. Covered by the fleet conservation test (T); haulers lack a dedicated test. |
| 27 | Processing chains | Verified | 16 recipes across refinery and factory. Inputs are consumed at cycle start and outputs added at the end. Tests check whole-batch consumption, no excess output and starvation status (T). |
| 28 | Orbital infrastructure | Verified | 9 structure types placed in the world (modules ring the hub, field depots in the belt), with power and storage. Count and build tested (T); rendered (R). Ore crushers: the hub and every field drop-off have one. On the visible planet a delivered hold is split into chunks; gravity beams from the crusher's two pylons swing them into the hopper, and the meshing rollers crush them one at a time, with shake, dust, gravel from the chute and hazard lights. Each chunk is stocked or sold only once it is crushed. Off-screen planets, offline progress and tests deliver instantly. Tests check every unit is paid exactly once, the queue cap, and that a save taken mid-crush pays out on load (T); seen in renders at the hub and a field depot (R). |
| 29 | Fleet management | Implemented | Named fleets with sector, behaviour and resource preference; per-unit task, cargo and productivity; reassign; relocate to other planets (R). |
| 30 | Logistics overlay | Verified | Routes, structure statuses, rates and an automatic bottleneck diagnosis (mining, transport, inputs, storage, power) (R, demo render). |
| 31 | Capital machinery | Implemented | Crusher swallows fragments, excavator AoE, carrier wings, titan and platform anchoring. The stress test runs them; no dedicated behaviour test. |
| 32 | 40+ minerals and materials | Verified | 47 resources (32 raw, 15 manufactured), each with a producer and consumer (content validator in `tools/content.py`, CI checks drift). |
| 33 | Rarity and discovery | Verified | 6 rarity tiers in use, discovery RP, banners, rare cores giving blueprints and uniques (T for tiers and discovery). |
| 34 | Technology tree | Verified | 49 technologies in 7 branches with prerequisites, RP/blueprint costs and unique-blueprint gates. Prerequisite integrity and research are tested (T). |
| 35 | Dynamic economy | Verified | Per-resource saturation, 60% floor, recovery, events, planetary demand. Tested (T). |
| 36 | Contracts | Verified | Deliver, clear, rare and build contracts from 4 factions with credits, RP, blueprints, items and reputation. A test covers the delivery path end to end (T). |
| 37 | Economic balancing | In progress | A scripted autoplay test checks early milestones. A perfect bot reaches first sale at ~27s, first equipment at ~2 min, first drone at ~3 min and a self-sustaining fleet at ~5-6 min; a human should take roughly twice as long, which is within the 1-2 / 3-5 / 5-10 / 15-25 minute targets. Planet-clearance time (30-60 min) and later game are not yet measured. |
| 38 | Offline progression | Verified | Capped at 8h, limited by fleet mining and hauling throughput, real ore removal, storage and processing; detailed report on return. Tests check conservation, cap and no refill (T). |
| 39 | Multiple solar systems | Verified | 5 systems with 5-8 planets each (30 planets), with jump permits. Tested (T). |
| 40 | Galaxy map | Implemented | Galaxy and system zoom levels, planet thumbnails, clearance, vehicles, installations, resources, travel and permits (R). |
| 41 | Planetary environment mechanics | Implemented | Environment keys (heat, cold, dense rings, magnetic sensor storms, dark fields, hard rock, shatter, accel) affect ship and economy. A test only checks they are present (T); individual effects are not yet tested. |
| 42 | Unique asteroid formations | Verified | Named multi-layer formations resist normal damage and peel layer by layer. Tested (T). |
| 43 | Planetary transformation | Implemented | City lights spread with clearance, development beacons and traffic lanes, habitat ring when cleared, industrial ring megastructure. Not yet captured in a render. |
| 44 | Megastructures | Implemented | 4 megastructures with staged credit and material supply and gameplay effects. Not yet covered by a test. |
| 45 | Interface redesign | Implemented | Pixel-font theme, HUD bars, windows for every system, tooltips, escape menu, offline report (R, 1440x810). |
| 46 | Minimap and navigation | Implemented | Minimap with density heatmap, units, structures, formations and waypoint click; right-click waypoints; autopilot (Q) and return (R) (R). |
| 47 | Sound design | Implemented | 24 synthesized effects (`tools/audio.py`), pooled spatial players with voice limits. Files load without errors; every effect measured as non-silent with peaks at or below 0.9 (no clipping). Not yet judged by ear. |
| 48 | Dynamic soundtrack | Implemented | 4 synthesized stems layered by empire size on separate Music/Ambience/SFX buses with volume sliders. The stems are 20-second loops (measured non-silent and unclipped), so long sessions may feel repetitive. Not yet judged by ear. |
| 49 | Tutorial, achievements, accessibility | Implemented | Step tutorial, 26 achievements (unlocking is tested), remappable keys, UI scale, colour-assist symbols, pause, reduced motion, shake and flash settings. The remap UI has not been exercised in an automated test. |
| 50 | Performance, saves, release engineering | Verified | Spatial grid, cached fleet data, 4 Hz off-screen sim: 500 units and 3000 rocks run at ~31 ms per frame headless (T). Saves are versioned with atomic write, 2 backups, corruption fallback and v3 migration (T). Web and Linux exports were built locally with the 4.8 rc3 templates. The exported Linux binary passes the full suite, and the Web build loads, renders, takes keyboard input and fills the browser window in headless Chromium (only autoplay-audio warnings logged). CI compiles every script, runs the suite and exports Windows/Linux/Web; all three workflows passed on main after the merge (commit daf4740), including the Windows export. |

## Starting-point audit

- `godot/game.gd` (665 lines): a single script holding the whole simulation. It has 8 planets with seeded, finite, orbiting asteroids, a manual laser, 10 autonomous unit types, 3 structure types, 3 research keys, 6 hulls and equipment in 6 slots limited by reactor power. Delivered ore was sold at once. Saves used `store_var` with no version field.
- `godot/art.gd`: 19 small ASCII pixel grids, with rocks recoloured per mineral.
- `godot/content.json`: 14 resources, 8 planets, 7 upgrade tracks, hulls, units, equipment, research and structures.
- CI: `godot.yml` exports for Windows and Linux. `pages.yml` exports the Web build to GitHub Pages and keeps the classic HTML game at `/classic`.
