# BELTBREAKER

A top-down 16-bit pixel-art incremental space mining and automation game, built in Godot 4.8. Start as a lone prospector with one small ship, break apart finite asteroid belts, and grow an industrial operation: drone fleets, surface robots, cargo haulers, refineries and factories, across five star systems.

**Play in the browser:** https://sugnauk.github.io/spaceminer/
The original HTML5 version is still available at https://sugnauk.github.io/spaceminer/classic/

To check which build you are playing, look at the welcome notice in the bottom-left when the game loads, or open the menu (Esc). It shows the version and the commit and date of the deploy, for example `v0.5.0 • build 1a2b3c4 (2026-12-11)`. If it still shows an older build after an update, refresh the page; GitHub Pages can cache the old files for a few minutes.

## Play

- **Browser:** open the link above. Progress saves in the browser.
- **Windows / Linux:** download the `Beltbreaker-Godot-Windows` or `Beltbreaker-Godot-Linux` artifact from the latest successful **Build Godot 4.8** run on the repository's Actions tab.
- **From source:** open `godot/project.godot` in Godot 4.8 and run the main scene.

## Controls

All keys can be remapped in Menu → Settings. Touch controls are described below the keyboard table.

| Input | Action |
|---|---|
| W A S D / arrow keys | Thrust |
| Space / hold left mouse | Mine (auto-target, or aim with the mouse) |
| Shift | Afterburner |
| V | Flight assist on (arcade) / off (full inertia) |
| F | Transfer cargo to a nearby transport |
| R | Autopilot to the nearest drop-off (to the station when fuel is below half); call a rescue tug when out of fuel |
| Right mouse / minimap click | Set a waypoint and engage autopilot; Q resumes |
| U · N · I · T · H · G · K | Command hubs: Ship · Fleet · Industry · Research · Factions · Galaxy · Exchange (buyer's guide). Z opens Missions. B, J, C, Y and L jump straight to Shipyard, Military, Colonies, Goals and Racing |
| L | Drone racing (buy a racing drone, launch into a race) |
| E | Reopen the last command window |
| O | Logistics overlay with bottleneck diagnosis |
| P | Pause |
| Esc | Close window / menu |
| Mouse wheel | Zoom |

### Touch (phones and tablets, landscape)

Touch controls appear automatically on phones and tablets, or whenever the screen is touched; pressing a key switches back. You can force them on or off in Menu → Settings. Turn the device sideways: in portrait the game pauses and asks you to rotate.

| Touch | Action |
|---|---|
| Left thumb anywhere on the left half | Floating stick: fly |
| MINE (hold) | Mine the nearest asteroid |
| BOOST (hold) · DROP (hold) | Afterburner · transfer cargo to a nearby transport |
| HOME | Autopilot to the nearest drop-off (to the station when fuel is below half); call a rescue tug when out of fuel |
| Tap open space · tap the minimap | Set a waypoint |
| Pinch · + / − | Zoom |
| CMD · MAP · MENU · INFO | Command windows · galaxy map · menu · logistics overlay |
| FULL | Fullscreen (in the browser; Android also locks landscape) |

Steering and the hold buttons work at the same time, so you can fly with one thumb while mining with the other.

## What is in the game

- **Mining:** asteroids orbit at different speeds, crack progressively, split into drifting fragments and spill ore that you pull in with a gravity beam. Delivered ore is dragged by gravity beams into animated ore crushers at the station and field depots, and pays out as it is crushed. Nine weapon types behave differently (beams, plasma, sticky charges, lances, pulses, chain, graviton and more), limited by reactor energy and heat.
- **Planetary rings:** your station sits at the bottom edge of a huge ring of asteroids that circles the planet above it, so in the zoomed-out view it sits at the front of the ring with a beacon marking it. The ring turns slowly past the station, so you work through all of it over time; strip your stretch too fast and you can relocate the station to the richest arc. Zoom right out and the camera tilts into an orbital view of the whole planet and its ring. Ring dust thins and city lights spread across the planet's night side as you clear it.
- **Finite belts:** nothing respawns, and ore is never duplicated. Each planet has named multi-layer formations to break open.
- **Ships:** 20 hulls in five tiers, 66 equipment items in nine slots that also appear on the ship, four saved loadouts, and mastery with five specialisation paths.
- **Visible cargo:** holds live outside the hull and fill up as you watch. Your ship tows a train of open ore hoppers that grows with your hold, collector drones drag cargo nets that swell, transports pull ore wagons, mining barges carry side skips, refinery ships tow a glowing tank, and capital ships and platforms carry container racks. The lumps are coloured by resource, so you can read a load at a glance.
- **Drone racing:** every ship you fly is a remote drone, so you can also race one for money. Press L (or Menu → Drone racing) to buy a small racing drone and launch it into the Shardline Circuit against three faction rival drones. The view switches to a 3D chase camera behind your drone, with the drones and rocks built from the game's voxel models (a lighter classic sprite-scaled view is a switch in the racing window): fly through the hoops placed around the rocks (each refills your boost, each miss adds a second), three laps, prizes for the top three. Fees, drone prices and prizes grow with your corporation's lifetime earnings, so racing stays worth it late in the game. Three hard impacts destroy the drone: you lose it and the entry fee, but nobody gets hurt. Entering and leaving plays a drone uplink handshake in signal static (tune the carrier with A/D while it connects) instead of a loading screen, everything the race loaded is freed when you leave, and your mines, fleets and factories keep running while you race. In a race: A/D steer, W/S climb and dive, Shift boost, Space airbrake, Esc twice to recall the drone; on touch, steer with the left thumb and hold the right side to boost.
- **Docking and hangars:** fly into a trade exchange's approach ring and the station grants you one of four hangar bays; the autopilot brings you in while the hangar loads, then your ship glides through the bay's atmosphere field and settles on the clamps. Hulls from the tier 2 haulers up (Nomad, Packhorse and every tier 3+) have a walkable cutaway interior: you start in the pilot seat (E to stand), walk aft past the crafting bench (E opens it) and the cargo bay, whose containers follow how full your hold is, and down the stern ramp. Smaller hulls park whole and you board them at the foot of the bay. The other bays hold traffic that lands and launches, with ground crew on the walkway, and ships fly in and out of the exchange in space. Take the lift to the concourse to shop; the dock gate brings you back down to your bay. To leave, sit in the pilot seat and press Space: the bay door opens and you launch.
- **Fuel:** your ship burns fuel whenever it thrusts (boost burns it three times as fast) and refuels free at the station. Warnings tell you when fuel is low and when you no longer have enough to get home. Run dry and you drift; a rescue tug will tow you home for a big fee (a base charge plus a fifth of your credits). If you can't pay, you go into debt: the HUD shows it in red, nothing can be bought, and your mining and sales pay it off. Later, Orbital refuelling research unlocks a refuelling drone that escorts you and tops you up through a hose, but it carries only 120 fuel and has to fly home to refill. The Fuel tanks upgrade enlarges your tank.
- **Flight-control border:** your ship can't fly beyond an invisible border around the station (it shimmers when you push against it), but your vehicles can, so the far reaches of the ring are worked by your fleet.
- **Automation:** 15 vehicle types with distinct roles and visible in-world behaviour. Fleets can be named and assigned sectors, targeting behaviours and resource preferences, and vehicles can be relocated between planets.
- **Industry:** 9 structure types, 16 refining and manufacturing recipes, stock policies, power and storage, plus four multi-stage megastructures.
- **Economy and progress:** 47 resources in six rarity tiers, 49 technologies in seven branches, a market that reacts to what you sell, faction contracts and reputation, achievements, and a short tutorial.
- **Missions (Industry window, or Z):** every mission is about mining, and most send you travelling. Extraction missions chart a prize rock of a rare ore on another planet (guarded by Vharr claim-jumpers on harder tiers): break it and bring the ore home. Bounties send you to hunt claim-jumpers camped on another planet's outer rim, Elite ones in other systems. Salvage and prospecting missions send you to wrecks and signals. Ore orders, clearance and expansion work round it out. Missions come in Standard, Priority and Elite tiers that unlock with reputation, and pay more the further you travel.
- **Diplomacy and trade:** three AI factions with standing. Sign border pacts, open trade, non-aggression pacts and alliances; buy the Vharr off with ore tribute for a truce; buy or lease faction sectors; run freighter trade routes to faction ports (they keep running offline and can be raided in Vharr space); and buy, reverse-engineer or salvage twelve foreign technologies, which you integrate into your corporation's slots instead of climbing skill trees. Factions window: H.
- **Campaign:** 30 planets across five star systems with different environments, a galaxy map, and jump permits between systems. Cleared planets visibly develop.
- **Offline progress:** up to 8 hours, limited by your fleet's real mining and hauling capacity and the ore that is left, with a report when you return.
- **Accessibility:** landscape touch controls for phones and tablets, remappable keys, interface scale, colour-assist ore symbols, reduced motion, and screen-shake and flash settings. Volume sliders for music, ambience and effects.

## Development

| Path | Contents |
|---|---|
| `godot/game.gd` | Save-state schema, main loop (`sim_step`), effects, purchase commands |
| `godot/src/` | One module per system (rocks, ship, fleet, industry, economy, progress, save, art, audio, UI, tests); see `godot/README.md` |
| `tools/content.py` | Generates and validates `godot/content.json` (resources, equipment, hulls, vehicles, tech, planets) |
| `tools/audio.py` | Synthesizes the sound effects and music stems |
| `index.html`, `tests/` | The original HTML5 game and its Node smoke test |
| `DEVELOPMENT_ROADMAP.md` | Status of each overhaul objective and how it was verified |

Run the Godot test suite (about 290 checks, including a stress test and a scripted playthrough of the early game):

```sh
godot --headless --path godot -- --smoke
```

After editing content, regenerate it; CI fails if `content.json` and the generator disagree:

```sh
python3 tools/content.py
```

The original HTML5 game's test:

```sh
node tests/smoke.cjs
```

### CI and deployment

On pushes to `main` and on pull requests, **Build Godot 4.8** checks the generated content, compiles every script, runs the test suite and exports Windows, Linux and Web builds. **Deploy Godot Web to Pages** publishes the Web build to GitHub Pages, with the HTML5 game under `/classic`.

## Status

The 50 overhaul objectives are tracked in `DEVELOPMENT_ROADMAP.md`. Most are implemented and covered by automated tests or screenshot checks. Still open: balancing beyond the early game (planet clearance is not yet measured), tests for megastructures and individual planet environments, and listening tests for the synthesized audio.
