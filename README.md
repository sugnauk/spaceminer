# INTERSTELLAR CONTRACTOR

A top-down voxel space career game, built in Godot 4.8. Fly your own ship across five open star systems and beyond, and make a living however you like: mine and run an automated mining operation, trade between stations, salvage derelicts, chart uncharted systems, or hunt bounties and turn pirate. There is a crime stat with police and a prison, so every choice has consequences.

**Play in the browser:** https://sugnauk.github.io/spaceminer/

To check which build you are playing, look at the welcome notice in the bottom-left when the game loads, or open the menu (Esc). It shows the version and the commit and date of the deploy, for example `v0.5.0 • build 1a2b3c4 (2026-12-11)`. If it still shows an older build after an update, refresh the page; GitHub Pages can cache the old files for a few minutes.

## Play

- **Browser:** open the link above. Progress saves in the browser.
- **Windows / Linux:** on the repository's Actions tab, open **Build Godot 4.8**, press **Run workflow** on `main`, then download the `InterstellarContractor-Godot-Windows` or `InterstellarContractor-Godot-Linux` artifact from that run.
- **From source:** open `godot/project.godot` in Godot 4.8 and run the main scene.

## Controls

All keys can be remapped in Menu → Settings. Touch controls are described below the keyboard table.

| Input | Action |
|---|---|
| W A S D / arrow keys | Thrust |
| Space / hold left mouse | Mine and fire (auto-target, or aim with the mouse) |
| Shift | Afterburner |
| Ctrl (hold) | Cruise: spool up, then fly at 5x speed (drops out near rocks, stations and hostiles) |
| E | Interact: dock in a docking lane, land in a planet's landing zone, land over your base pad or aboard your parked capital, board a disabled ship, tag loose cargo, resume the autopilot, leave the pilot seat. A prompt names what it will do |
| B | Lightspeed hop: to your waypoint, else the far marker ahead (3 s spool; B again cancels). Every lightspeed trip, hop, planet or system, shares a 2 minute recharge |
| F | Unload cargo to a nearby transport or hauler |
| R | Autopilot to the nearest drop-off (to the station when fuel is below half); call a rescue tug when out of fuel |
| Right mouse / minimap click | Set a waypoint and engage the autopilot; E resumes it |
| ` (backquote) or middle click | Pilot console: flight assist, weapons safe / free, interdiction, special missiles, the logistics overlay and every flight command |
| Tab (pad View) | Wristlink: every screen in one hub, in space and on foot. Seven apps: Home, Contracts, Map, Ship, Corp, Market, Records. 1-7 jump to an app, Q / E step through the tabs (pad: LB/RB app, LT/RT tab) |
| M · I · J | Map (pad Y on foot) · Inventory · Contracts (every job in one list) |
| 1 · 2 · 3 · 4 | Power to weapons · shields · engines · balance |
| Q · G · V | Fire a missile (once the lock ring turns red) · drop flares · scanner ping |
| P | Pause |
| \\ (backslash) | Photo mode: free camera with the HUD hidden, filters and frames; Space saves a screenshot |
| Esc | Close window / menu |
| Mouse wheel | Zoom |

Other keys (the old one-letter window keys, flight assist, weapons free, interdiction, the logistics overlay) are unbound by default and live on the pilot console or in the Wristlink. You can bind any of them in Settings > Controls.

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
| USE | Appears in gold when there is something to use (dock, land, board): the E key |
| WRIST · MAP · MENU · CMD | Wristlink · galaxy map · menu · pilot console |
| FULL | Fullscreen (in the browser; Android also locks landscape) |

Steering and the hold buttons work at the same time, so you can fly with one thumb while mining with the other.

## What is in the game

- **Careers (v0.22 rework):** mining is one of five careers. Your own ship has front and rear shields, power routing, subsystems, missiles and flares. If you die, you wake in a station med bay and wait for an insurance claim. Each system has a security level (Core, Frontier or Outer Rim), a station and two orbital sites at every planet. *Law:* you get a wanted level from 0 to 5 in each system, but only for crimes someone witnesses. Small crimes are fines. The police come for you at wanted 2, and bounty hunters at wanted 3. Dying while wanted sends you to Gravelock prison, where you mine for merits or try to escape. *Contraband:* take drugs from Rustbanner hideouts, hide them in a shielded compartment, and sell them at Outer Rim black markets. *Merchant:* trade commodities with prices that differ by station, aging price data, cargo contracts with twists and cargo insurance (Trade terminal). *Miner:* plots with survey grades, mining contracts, unlicensed mining and restricted Cindrite. *Salvager:* use the salvage beam on derelict hulks for components, black boxes and blueprints; gear crafting needs blueprints. *Explorer:* no jump permits (jumping in charts a system), and scanner signals, relics, colony ratings and data sales pay. *Mercenary and pirate:* escorts, bounties, conflict zones, wingmen, interdiction and boarding. The Records app's Pilot record shows all of it.
- **Mining:** asteroids orbit at different speeds, crack progressively, split into drifting fragments and spill ore that you pull in with a gravity beam. Delivered ore is dragged by gravity beams into animated ore crushers at the station and field depots, and pays out as it is crushed. Nine weapon types behave differently (beams, plasma, sticky charges, lances, pulses, chain, graviton and more), limited by reactor energy and heat.
- **Planetary rings:** your station sits at the bottom edge of a huge ring of asteroids that circles the planet above it, so in the zoomed-out view it sits at the front of the ring with a beacon marking it. The ring turns slowly past the station, so you work through all of it over time; strip your stretch too fast and you can relocate the station to the richest arc. Zoom right out and the camera tilts into an orbital view of the whole planet and its ring. Ring dust thins and city lights spread across the planet's night side as you clear it. Since v0.67 every planet's space is three times bigger, and belts bunch into dense fields with open lanes between them.
- **Belts:** ore is never duplicated, and mined belts slowly drift back. Each planet has named multi-layer formations to break open.
- **Ships:** 32 hulls from six makers in five tiers, 71 equipment items in nine slots that also appear on the ship, four saved loadouts, and mastery with six specialisation paths, earned by flying.
- **Visible cargo:** holds live outside the hull and fill up as you watch. Your ship tows a train of open ore hoppers that grows with your hold, collector drones drag cargo nets that swell, transports pull ore wagons, mining barges carry side skips, refinery ships tow a glowing tank, and capital ships and platforms carry container racks. The lumps are coloured by resource, so you can read a load at a glance.
- **Docking and hangars:** trade exchanges are great stations, about ten times the size of your ship, with a dock for each hull class. Fly into the docking lane for your class and press E; the autopilot brings you in while the hangar loads, then your ship glides through the bay's atmosphere field and settles on the clamps. Hulls from the tier 2 haulers up (Nomad, Packhorse and every tier 3+) have a walkable cutaway interior: you start in the pilot seat (E to stand), walk aft past the crafting bench (E opens it) and the cargo bay, whose containers follow how full your hold is, and down the stern ramp. Smaller hulls park whole and you board them at the foot of the bay. The other bays hold traffic that lands and launches, with ground crew on the walkway, and ships fly in and out of the exchange in space. Take the lift to the concourse to shop; the dock gate brings you back down to your bay. To leave, sit in the pilot seat and press Space: the bay's klaxon sounds, the space door's slats lift one by one behind an atmosphere shield and you fly out through it. At your home base you land in your own hangar the same way; its lift goes up into the base, and your ship's bay in the base leads back down to walk aboard or launch.
- **Walk your ship and capital ships as mobile bases (v0.47):** on autopilot or parked, E at the pilot seat gets you up to walk the interior in space (lockers, armour stands, weapon wall, galley, med station, bench, hold); the autopilot keeps flying and the seat stays locked with hostiles close unless crew are aboard. The XL and X hulls (Leviathan, Bastion, Monarch, Worldbreaker) are capitals: bunks and med beds set where you wake, and a flight deck carries S ships you own (Monarch and Worldbreaker: one M too). Launch one in space and the capital stays parked as a base you can tip ore into; fly back alongside to land aboard.
- **Fuel:** your ship burns fuel whenever it thrusts (boost burns it three times as fast) and refuels free at the station. Warnings tell you when fuel is low and when you no longer have enough to get home. Run dry and you drift; a rescue tug will tow you home for a big fee (a base charge plus a fifth of your credits). If you can't pay, you go into debt: the HUD shows it in red, nothing can be bought, and your mining and sales pay it off. A refuelling drone, bought in shops, escorts you and tops you up through a hose, but it carries only 120 fuel and has to fly home to refill. The Fuel tanks upgrade enlarges your tank.
- **Flight-control border:** your ship can't fly beyond an invisible border around the station (it shimmers when you push against it), but your vehicles can, so the far reaches of the ring are worked by your fleet.
- **Automation:** 15 vehicle types with distinct roles and visible in-world behaviour. Fleets can be named and assigned sectors, targeting behaviours and resource preferences, and vehicles can be relocated between planets.
- **Industry:** 9 structure types, 16 refining and manufacturing recipes, stock policies, power and storage, plus four megastructures that crown your Great stations. Stations you own are walkable, built from the same modules as your home base.
- **Economy and progress:** 47 resources in six rarity tiers, plans (blueprints and retrofits) bought in shops instead of research, a market that reacts to what you sell, faction contracts and reputation, achievements, and a short tutorial.
- **Missions (Contracts app, J):** every job in one list: space missions, on-foot and surface contracts, cargo runs, mining plots, merc work, rescue calls and Back Room jobs. Every mission uses one five-tier scale, Easy, Standard, Hard, Veteran and Elite, and each tier expects a ship and, on foot, gear. Core space posts Easy and Standard work, the Frontier Standard to Veteran, and the Outer Rim and faction strongholds Veteran and Elite. The galaxy map's Danger overlay shows which tiers each system posts.
- **Diplomacy and trade:** three AI factions with standing. Sign border pacts, open trade, non-aggression pacts and alliances; buy the Vharr off with ore tribute for a truce; run freighter trade routes to faction ports (their sales wait in your station account until you collect, and they can be raided in Vharr space); and buy, reverse-engineer or salvage twelve foreign technologies, which you integrate into your corporation's slots instead of climbing skill trees. Standing app in the Wristlink.
- **Campaign:** 30 planets across five open home systems with different environments, a generated galaxy beyond them that you chart system by system, and a galaxy map with five overlays (Territory, Danger, Trade, Resources and Your stations). Capital worlds are busy, lit planets with city landings; the rest are quieter.
- **Income from play:** taxes from your own stations and unescorted trade sales wait in your station account at each planet (up to 10 minutes of income) until you dock there to collect. Escort your own trade convoys for a bonus. Offline time only finishes refining and building for up to 2 hours; nothing pays while you are away.
- **Accessibility:** landscape touch controls for phones and tablets, remappable keys, interface scale, colour-assist ore symbols, reduced motion, and screen-shake and flash settings. Volume sliders for music, ambience and effects.

## Development

| Path | Contents |
|---|---|
| `godot/game.gd` | Save-state schema, main loop (`sim_step`), effects, purchase commands |
| `godot/src/` | One module per system (rocks, ship, fleet, industry, economy, progress, save, art, audio, UI, tests); see `godot/README.md` |
| `tools/content.py` | Generates and validates `godot/content.json` (resources, equipment, hulls, vehicles, plans, planets) |
| `tools/audio.py` | Synthesizes the sound effects and music stems |
| `tools/score_epic.py` | Composes the clans' orchestral themes. Orchestra sounds: FluidR3 GM soundfont by Frank Wen (MIT licence) |
| `tests/fixtures/` | Old save files the test suite upgrades |
| `DEVELOPMENT_ROADMAP.md` | The original 50 overhaul objectives (a historical record; `CHANGELOG.md` is the current source) |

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

On pull requests, **Build Godot 4.8** checks the generated content, compiles every script, runs the test suite and exports the Web build (run it by hand for Windows and Linux too). Code that has passed is not tested again when it is merged. **Deploy Godot Web to Pages** builds the Web version and publishes it to GitHub Pages.

## Status

What changed in each release is in `CHANGELOG.md`. The original 50 overhaul objectives are kept in `DEVELOPMENT_ROADMAP.md` as a record. Most are implemented and covered by automated tests or screenshot checks. Still open: balancing beyond the early game, tests for individual megastructure effects and individual planet environments, and listening tests for the synthesized audio.
