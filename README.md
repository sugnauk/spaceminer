# GALAXY AT LARGE

A top-down voxel space career game, built in Godot 4.8. Fly your own ship across five open star systems and beyond, and make a living however you like: mine and run an automated mining operation, trade between stations, salvage derelicts, chart uncharted systems, or hunt bounties and turn pirate. There is a crime stat with police and a prison, so every choice has consequences.

**Play in the browser:** https://sugnauk.github.io/spaceminer/

To check which build you are playing, look at the welcome notice in the bottom-left when the game loads, or open the menu (Esc). It shows the version and the commit and date of the deploy, for example `v0.5.0 • build 1a2b3c4 (2026-12-11)`. If it still shows an older build after an update, refresh the page; GitHub Pages can cache the old files for a few minutes.

## Play

- **Browser:** open the link above. Progress saves in the browser.
- **Windows / Linux:** download the `GalaxyAtLarge-Godot-Windows` or `GalaxyAtLarge-Godot-Linux` artifact from the latest successful **Build Godot 4.8** run on the repository's Actions tab.
- **From source:** open `godot/project.godot` in Godot 4.8 and run the main scene.

## Controls

All keys can be remapped in Menu → Settings. Touch controls are described below the keyboard table.

| Input | Action |
|---|---|
| W A S D / arrow keys | Thrust |
| Space / hold left mouse | Mine (auto-target, or aim with the mouse) |
| Shift | Afterburner |
| Ctrl (hold) | Cruise: spool up, then fly at 5x speed (drops out near rocks, stations and hostiles) |
| B | Lightspeed hop: to your waypoint, else the far marker ahead (3 s spool; B again cancels) |
| V | Flight assist on (arcade) / off (full inertia) |
| F | Transfer cargo to a nearby transport |
| R | Autopilot to the nearest drop-off (to the station when fuel is below half); call a rescue tug when out of fuel |
| Right mouse / minimap click | Set a waypoint and engage autopilot; Q resumes |
| F3 | Leave the pilot seat and walk your ship (on autopilot or parked); sit back down to fly |
| Tab (pad View) | Wristlink: every screen in one hub, in space and on foot. Ten apps: Home, Contracts, Map, Inventory, Ship, Corp, Standing, Market, Craft, Records. 1-0 jump to an app, Q / E step through the tabs (pad: LB/RB app, LT/RT tab) |
| M · I · J · F4 | Map (pad Y on foot) · Inventory · Contracts (every job in one list) · Records |
| U · B · N · T · K · H · C · Y · Z · G · X | Deep links into the Wristlink in flight: Loadout, Hangar, Fleet, Research, Market, Standing, Colonies, Goals, Space board, Galaxy, Craft. Industry and Military are in the Corp app |
| L | Land on a planet or take off (in a descent corridor, or pick a site on Map > Landing) |
| 1 · 2 · 3 · 4 | Power to weapons · shields · engines · balance |
| 5 · 6 | Fire a missile (once the lock ring turns red) · drop flares |
| 7 | Weapons free (lets you fire on lawful ships, which is a crime) |
| 8 · 9 | Scanner ping · interdict a nearby trader |
| O | Logistics overlay with bottleneck diagnosis |
| P | Pause |
| \\ (backslash) | Photo mode: free camera with the HUD hidden, filters and frames; Space saves a screenshot |
| Esc | Close window / menu |
| Mouse wheel | Zoom |

### Touch (phones and tablets, landscape)

Touch controls appear automatically on phones and tablets, or whenever the screen is touched; pressing a key switches back. You can force them on or off in Menu → Settings. Turn the device sideways: in portrait the game pauses and asks you to rotate.

| Touch | Action |
|---|---|
| Left thumb anywhere on the left half | Floating stick: fly |
| MINE (hold) | Mine the nearest asteroid |
| BOOST (hold) · DROP (hold) | Afterburner · transfer cargo to a nearby transport |
| MSL · FLR · SCAN | Fire a missile (with a lock) · drop flares · scanner ping |
| HOME | Autopilot to the nearest drop-off (to the station when fuel is below half); call a rescue tug when out of fuel |
| Tap open space · tap the minimap | Set a waypoint |
| Pinch · + / − | Zoom |
| WRIST · MAP · MENU · INFO | Wristlink · galaxy map · menu · logistics overlay |
| FULL | Fullscreen (in the browser; Android also locks landscape) |

Steering and the hold buttons work at the same time, so you can fly with one thumb while mining with the other.

## What is in the game

- **Careers (v0.22 rework):** mining is one of five careers. Your own ship has front and rear shields, power routing, subsystems, missiles and flares. If you die, you wake in a station med bay and wait for an insurance claim. Each system has a security level (Core, Frontier or Outer Rim), a station and two orbital sites at every planet. *Law:* you get a wanted level from 0 to 5 in each system, but only for crimes someone witnesses. Small crimes are fines. The police come for you at wanted 2, and bounty hunters at wanted 3. Dying while wanted sends you to Gravelock prison, where you mine for merits or try to escape. *Contraband:* take drugs from Rustbanner hideouts, hide them in a shielded compartment, and sell them at Outer Rim black markets. *Merchant:* trade commodities with prices that differ by station, aging price data, cargo contracts with twists, insurance and warehouses (Trade terminal). *Miner:* plots with survey grades, leases, mining contracts, unlicensed mining and restricted Cindrite. *Salvager:* use the salvage beam on derelict hulks for components, black boxes and blueprints; gear crafting needs blueprints. *Explorer:* no jump permits (jumping in charts a system), and scanner signals, relics, colony ratings and data sales pay. *Mercenary and pirate:* escorts, bounties, conflict zones, wingmen, interdiction and boarding. The Pilot record window (Ship hub) shows all of it.
- **Mining:** asteroids orbit at different speeds, crack progressively, split into drifting fragments and spill ore that you pull in with a gravity beam. Delivered ore is dragged by gravity beams into animated ore crushers at the station and field depots, and pays out as it is crushed. Nine weapon types behave differently (beams, plasma, sticky charges, lances, pulses, chain, graviton and more), limited by reactor energy and heat.
- **Planetary rings:** your station sits at the bottom edge of a huge ring of asteroids that circles the planet above it, so in the zoomed-out view it sits at the front of the ring with a beacon marking it. The ring turns slowly past the station, so you work through all of it over time; strip your stretch too fast and you can relocate the station to the richest arc. Zoom right out and the camera tilts into an orbital view of the whole planet and its ring. Ring dust thins and city lights spread across the planet's night side as you clear it.
- **Finite belts:** nothing respawns, and ore is never duplicated. Each planet has named multi-layer formations to break open.
- **Ships:** 20 hulls in five tiers, 66 equipment items in nine slots that also appear on the ship, four saved loadouts, and mastery with five specialisation paths.
- **Visible cargo:** holds live outside the hull and fill up as you watch. Your ship tows a train of open ore hoppers that grows with your hold, collector drones drag cargo nets that swell, transports pull ore wagons, mining barges carry side skips, refinery ships tow a glowing tank, and capital ships and platforms carry container racks. The lumps are coloured by resource, so you can read a load at a glance.
- **Drone racing:** a station event. Dock, then open Racing in the Wristlink (or Menu → Drone racing) to buy a small racing drone and launch it into the Shardline Circuit against three faction rival drones. The view switches to a 3D chase camera behind your drone, with the drones and rocks built from the game's voxel models: fly through the hoops placed around the rocks (each refills your boost, each miss adds a second), three laps, prizes for the top three. Fees, drone prices and prizes grow with your corporation's lifetime earnings, so racing stays worth it late in the game. Three hard impacts destroy the drone: you lose it and the entry fee, but nobody gets hurt. Entering and leaving plays a drone uplink handshake in signal static (tune the carrier with A/D while it connects) instead of a loading screen, everything the race loaded is freed when you leave, and your mines, fleets and factories keep running while you race. In a race: A/D steer, W/S climb and dive, Shift boost, Space airbrake, Esc twice to recall the drone; on touch, steer with the left thumb and hold the right side to boost.
- **Docking and hangars:** fly into a trade exchange's approach ring and the station grants you one of four hangar bays; the autopilot brings you in while the hangar loads, then your ship glides through the bay's atmosphere field and settles on the clamps. Hulls from the tier 2 haulers up (Nomad, Packhorse and every tier 3+) have a walkable cutaway interior: you start in the pilot seat (E to stand), walk aft past the crafting bench (E opens it) and the cargo bay, whose containers follow how full your hold is, and down the stern ramp. Smaller hulls park whole and you board them at the foot of the bay. The other bays hold traffic that lands and launches, with ground crew on the walkway, and ships fly in and out of the exchange in space. Take the lift to the concourse to shop; the dock gate brings you back down to your bay. To leave, sit in the pilot seat and press Space: the bay's klaxon sounds, the space door's slats lift one by one behind an atmosphere shield and you fly out through it. At your home base you land in your own hangar the same way; its lift goes up into the base, and your ship's bay in the base leads back down to walk aboard or launch.
- **Walk your ship and capital ships as mobile bases (v0.47):** on autopilot or parked, F3 gets you up from the seat to walk the interior in space (lockers, armour stands, weapon wall, galley, med station, bench, hold); the autopilot keeps flying and the seat stays locked with hostiles close unless crew are aboard. The XL and X hulls (Leviathan, Bastion, Monarch, Worldbreaker) are capitals: bunks and med beds set where you wake, and a flight deck carries S ships you own (Monarch and Worldbreaker: one M too). Launch one in space and the capital stays parked as a base you can tip ore into; fly back alongside to land aboard.
- **Fuel:** your ship burns fuel whenever it thrusts (boost burns it three times as fast) and refuels free at the station. Warnings tell you when fuel is low and when you no longer have enough to get home. Run dry and you drift; a rescue tug will tow you home for a big fee (a base charge plus a fifth of your credits). If you can't pay, you go into debt: the HUD shows it in red, nothing can be bought, and your mining and sales pay it off. Later, Orbital refuelling research unlocks a refuelling drone that escorts you and tops you up through a hose, but it carries only 120 fuel and has to fly home to refill. The Fuel tanks upgrade enlarges your tank.
- **Flight-control border:** your ship can't fly beyond an invisible border around the station (it shimmers when you push against it), but your vehicles can, so the far reaches of the ring are worked by your fleet.
- **Automation:** 15 vehicle types with distinct roles and visible in-world behaviour. Fleets can be named and assigned sectors, targeting behaviours and resource preferences, and vehicles can be relocated between planets.
- **Industry:** 9 structure types, 16 refining and manufacturing recipes, stock policies, power and storage, plus four multi-stage megastructures.
- **Economy and progress:** 47 resources in six rarity tiers, 49 technologies in seven branches, a market that reacts to what you sell, faction contracts and reputation, achievements, and a short tutorial.
- **Missions (Industry window, or Z):** every mission is about mining, and most send you travelling. Extraction missions chart a prize rock of a rare ore on another planet (guarded by Vharr claim-jumpers on harder tiers): break it and bring the ore home. Bounties send you to hunt claim-jumpers camped on another planet's outer rim, Elite ones in other systems. Salvage and prospecting missions send you to wrecks and signals. Ore orders, clearance and expansion work round it out. Missions come in Standard, Priority and Elite tiers that unlock with reputation, and pay more the further you travel.
- **Diplomacy and trade:** three AI factions with standing. Sign border pacts, open trade, non-aggression pacts and alliances; buy the Vharr off with ore tribute for a truce; buy or lease faction sectors; run freighter trade routes to faction ports (they keep running offline and can be raided in Vharr space); and buy, reverse-engineer or salvage twelve foreign technologies, which you integrate into your corporation's slots instead of climbing skill trees. Factions window: H.
- **Campaign:** 30 planets across five open home systems with different environments, a generated galaxy beyond them that you chart system by system, and a galaxy map. Cleared planets visibly develop.
- **Income from play:** colony taxes, belt royalties and unescorted trade sales wait in your station account at each planet (up to 10 minutes of income) until you dock there to collect. Escort your own trade convoys for a bonus. Offline time only finishes refining and building for up to 2 hours; nothing pays while you are away.
- **Accessibility:** landscape touch controls for phones and tablets, remappable keys, interface scale, colour-assist ore symbols, reduced motion, and screen-shake and flash settings. Volume sliders for music, ambience and effects.

## Development

| Path | Contents |
|---|---|
| `godot/game.gd` | Save-state schema, main loop (`sim_step`), effects, purchase commands |
| `godot/src/` | One module per system (rocks, ship, fleet, industry, economy, progress, save, art, audio, UI, tests); see `godot/README.md` |
| `tools/content.py` | Generates and validates `godot/content.json` (resources, equipment, hulls, vehicles, tech, planets) |
| `tools/audio.py` | Synthesizes the sound effects and music stems |
| `tests/fixtures/` | Old save files the test suite upgrades |
| `DEVELOPMENT_ROADMAP.md` | Status of each overhaul objective and how it was verified |

Run the Godot test suite (about 3,100 checks, including a stress test, a scripted playthrough of the early game and v0.21 save fixtures in `tests/fixtures/` that must upgrade cleanly):

```sh
godot --headless --path godot -- --smoke
# only the rework (v0.22) checks, about 4 seconds:
godot --headless --path godot -- --smoke --rework-only
```

After editing content, regenerate it; CI fails if `content.json` and the generator disagree:

```sh
python3 tools/content.py
```

### CI and deployment

On pushes to `main` and on pull requests, **Build Godot 4.8** checks the generated content, compiles every script, runs the test suite and exports Windows, Linux and Web builds. **Deploy Godot Web to Pages** publishes the Web build to GitHub Pages.

## Status

The 50 overhaul objectives are tracked in `DEVELOPMENT_ROADMAP.md`. Most are implemented and covered by automated tests or screenshot checks. Still open: balancing beyond the early game (planet clearance is not yet measured), tests for megastructures and individual planet environments, and listening tests for the synthesized audio.
