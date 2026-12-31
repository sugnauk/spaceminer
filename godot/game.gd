extends Node2D
## Interstellar Contractor main node: owns the save state (S), runs the simulation loop and
## exposes helpers and player commands to the modules in res://src.

const DB = preload("res://src/core/db.gd")
const Effects = preload("res://src/art/effects.gd")
const Purchases = preload("res://src/core/purchases.gd")
const DevTools = preload("res://src/core/devtools.gd")
const Rocks = preload("res://src/galaxy/rocks.gd")
const Ship = preload("res://src/flight/ship.gd")
const Fleet = preload("res://src/careers/fleet.gd")
const Fuel = preload("res://src/flight/fuel.gd")
const Claims = preload("res://src/careers/claims.gd")
const Factions = preload("res://src/factions/factions.gd")
const Combat = preload("res://src/flight/combat.gd")
const CombatView = preload("res://src/flight/combat_view.gd")
const Galaxy = preload("res://src/galaxy/galaxy.gd")
const Discoveries = preload("res://src/galaxy/discoveries.gd")
const Jobs = preload("res://src/careers/jobs.gd")
const GalaxySim = preload("res://src/galaxy/galaxy_sim.gd")
const Scenes = preload("res://src/core/scenes.gd")
const Colonies = preload("res://src/factions/colonies.gd")
const Endgame = preload("res://src/factions/endgame.gd")
const Diplomacy = preload("res://src/factions/diplomacy.gd")
const FTech = preload("res://src/factions/ftech.gd")
const Industry = preload("res://src/careers/industry.gd")
const Economy = preload("res://src/careers/economy.gd")
const Progress = preload("res://src/progression/progress.gd")
const Plans = preload("res://src/progression/plans.gd")
const Goals = preload("res://src/progression/goals.gd")
const RewardLayer = preload("res://src/ui/reward_layer.gd")
const Saver = preload("res://src/core/save.gd")
const Drawer = preload("res://src/art/draw.gd")
const Background = preload("res://src/galaxy/background.gd")
const PlanetView = preload("res://src/galaxy/planet_view.gd")
const Audio = preload("res://src/core/audio.gd")
const UI = preload("res://src/ui/ui.gd")

const BuildInfo = preload("res://src/core/build_info.gd")
const Bus = preload("res://src/core/bus.gd")
const Stores = preload("res://src/core/stores.gd")
const Universe = preload("res://src/galaxy/universe.gd")
const Pilot = preload("res://src/flight/pilot.gd")
const Law = preload("res://src/careers/law.gd")
const Authority = preload("res://src/careers/authority.gd")
const Reputation = preload("res://src/factions/reputation.gd")
const Contraband = preload("res://src/careers/contraband.gd")
const Merchant = preload("res://src/careers/merchant.gd")
const Plots = preload("res://src/careers/plots.gd")
const Salvage = preload("res://src/careers/salvage.gd")
const Explore = preload("res://src/careers/explore.gd")
const Merc = preload("res://src/careers/merc.gd")
const Haul = preload("res://src/flight/haul.gd")
const Boarding = preload("res://src/careers/boarding.gd")
const Base = preload("res://src/careers/base.gd")
const Home = preload("res://src/careers/home.gd")
const Flagship = preload("res://src/careers/flagship.gd")
const Ownership = preload("res://src/careers/ownership.gd")
const Aboard = preload("res://src/flight/aboard.gd")
const Interact = preload("res://src/flight/interact.gd")
const Personal = preload("res://src/onfoot/personal.gd")
const Ground = preload("res://src/onfoot/ground.gd")
const Roles = preload("res://src/careers/roles.gd")
const Hold = preload("res://src/flight/hold.gd")
const Gear = preload("res://src/onfoot/gear.gd")
const Loadout = preload("res://src/onfoot/loadout.gd")
const Crafting = preload("res://src/careers/crafting.gd")
const Damage = preload("res://src/flight/damage.gd")
const Companions = preload("res://src/onfoot/companions.gd")
const Decor = preload("res://src/stations/decor.gd")
const CardTable = preload("res://src/broadside/table.gd")
const Arcade = preload("res://src/arcade/arcade.gd")
const Discs = preload("res://src/core/discs.gd")
const Casino = preload("res://src/casino/casino.gd")
const TravelEvents = preload("res://src/flight/travel_events.gd")
const Lightspeed = preload("res://src/flight/lightspeed.gd")
const Codex = preload("res://src/progression/codex.gd")
const Sites = preload("res://src/planets/sites.gd")

## "v0.5.0 • build 1a2b3c4 (2026-12-11)", so a player can tell which deploy they have.
func version_label() -> String:
	var v := "v" + str(ProjectSettings.get_setting("application/config/version", "0"))
	if BuildInfo.COMMIT == "dev":
		return v + " • dev build"
	return v + " • build " + BuildInfo.COMMIT + (" (" + BuildInfo.DATE + ")" if BuildInfo.DATE != "" else "")

var db
var bus                     # event bus between systems (src/core/bus.gd)
var stores                  # the rework's save sections (src/core/stores.gd)
var universe                # security, orbital sites, stations, drive (src/galaxy/universe.gd)
var pilot
var dogfight              # shots, attack runs, lead marker (src/flight/dogfight.gd)
var cams                     # how low the camera stands, in space and on foot (src/core/cameras.gd)
var sroll                    # rolling your ship over, a dodge in a fight (src/flight/ship_roll.gd)
var cfx                   # space combat hit feedback (src/flight/combat_fx.gd)
var cover                 # asteroids and wrecks stop shots and hide you (src/flight/cover.gd)
var gheat                 # guns heat up as they fire, yours and theirs (src/flight/gun_heat.gd)
var sboss                 # bounty captains and flagships as boss fights in phases (src/flight/space_boss.gd)
var fparts                # guns, engines and emitters of big ships that come off (src/flight/foe_parts.gd)
var fwounds               # holes, fire and smoke on the ships you shoot (src/flight/foe_wounds.gd)
var blasts               # Blasts: 3D explosions and broken ships (src/art/blasts.gd)
var ffx                  # FindsFx: models of the things found in open space (src/art/finds_fx.gd)
var space_air            # SpaceAir: glow, sun shafts, hot exhaust and the light of a system in flight (src/galaxy/space_air.gd)
var jrings               # JobRings: where to stay at a space job, as lights and buoys (src/art/job_rings.gd)
var strikes              # Strikes: weapon, mining and salvage effects as 3D models (src/art/strikes.gd)
var sguns                 # ship gun types per hardpoint (src/flight/ship_guns.gd)
var fpilots               # how your enemies fly: on your tail, off yours, round you (src/flight/foe_pilots.gd)
var tactics               # enemy wing tactics, running, aces (src/flight/tactics.gd)
var abilities             # ship special abilities on keys 1-3 (src/flight/abilities.gd)
var ults                  # war charge and ultimates (src/flight/ultimates.gd)
var abfx                  # how all of those look, as voxels (src/flight/ability_fx.gd)
var foeab                 # enemy ship abilities, aces and bosses (src/flight/foe_abilities.gd)
var law
var ups                     # ship upgrades: marks per hull, prices, who fits them (src/core/upgrades.gd)
var law_card                   # pop-up notices for fines, warrants, scans, arrest (ui/law_card.gd)
var hull_alarm                 # damage control while something aboard can cost you the ship (ui/hull_alarm.gd)
var loss_screen                # what went wrong, after losing a ship (ui/loss_screen.gd)
var smuggling                  # galaxy 6.5: customs hail, contacts, run pay (careers/smuggling.gd)
var authority                  # galaxy 6.1: who rules each system and its laws (careers/authority.gd)
var reputation              # faction ranks, unlocks and discounts (src/factions/reputation.gd)
var influence               # your missions shift faction power (src/factions/influence.gd)
var cjobs                   # conflict contracts: blockades, raids, sieges, colonies post work (src/careers/conflict_jobs.gd)
var piracy                  # piracy on real freight: Gallows Rock prize contracts, raided lots hurt their faction (src/careers/piracy.gd)
var choice                  # the card a story decision is made on (src/ui/story_choice.gd)
var story                   # story chains told by the named characters (src/careers/story.gd)
var sruns                   # supply runs: war and colony cargo for factions lands as real freight (src/careers/supply_runs.gd)
var intel                   # galaxy 7.1: everything the player knows, permanent or timed (src/careers/intel.gd)
var finds                   # galaxy 7.2: hidden routes and places found by play (src/galaxy/finds.gd)
var brokers                 # galaxy 7.3: information brokers buy and sell intel (src/careers/brokers.gd)
var market                  # galaxy 8.1: station stock of every commodity, prices from stock (src/careers/market.gd)
var mapnotes                # galaxy 7.4: your marks, notes, saved routes and journeys on the map (src/galaxy/map_notes.gd)
var orgs                    # galaxy 6.6: standing with organisations below faction level (src/factions/orgs.gd)
var contraband
var merchant
var plots
var salvage
var sraid                   # robbing the storage deck of a lawful station (src/careers/station_raid.gd)
var bmarket                 # Black Market Contracts and what there is to steal (src/careers/blackmarket.gd)
var highs                   # taking what you smuggle: the rush, the look, the crash, who notices (src/onfoot/highs.gd)
var btrade                  # selling drugs: market prices, crew bosses, city dealers (src/careers/black_trade.gd)
var drops                   # mid-space drop-offs (src/careers/dead_drop.gd)
var watch                   # the satellite ring and customs cutters (src/flight/watch.gd)
var junk                    # satellites and orbital debris to salvage (src/careers/orbit_junk.gd)
var explore
var merc
var haul                    # v0.38 loader drones and loose cargo in space
var boarding                # v0.48 boarding disabled ships on foot (src/careers/boarding.gd)
var base
var base_hull               # your base from space, built from its rooms (src/stations/base_hull.gd)
var home                    # walkable home base: modules, deliveries, armoury (src/careers/home.gd)
var flagship                # capital ships as mobile bases: hangars, parked capitals (src/careers/flagship.gd)
var guards                  # your ships, flown by your crew, guarding your stations (src/careers/guards.gd)
var losses                  # what dying costs, and what is safe (src/careers/losses.gd)
var epod                    # the escape pod out of a lost ship, and your wreck (src/flight/escape_pod.gd)
var ownership               # ship copies and insurance claims (src/careers/ownership.gd)
var aboard                  # walk your ship in space (src/flight/aboard.gd)
var interact                # v0.58 the one interact key in flight (src/flight/interact.gd)
var wristlink               # mission board from anywhere (src/onfoot/wristlink.gd)
var area_map                # floor plans and routes on foot (src/onfoot/area_map.gd)
var foot_map                # the on-foot minimap (src/onfoot/foot_map.gd)
var contracts_app           # every job in one list: the Wristlink's Contracts app (src/ui/app_contracts.gd)
var marks                   # where active jobs want you, for the maps (src/ui/mission_marks.gd)
var personal
var needs                   # hunger and thirst (src/onfoot/needs.gd)
var boosts                  # combat stims, shock and smoke grenades, shield cells (src/onfoot/boosts.gd)
var ground
var roles                   # role loops: dropship crew, rescue, med bay (src/careers/roles.gd)
var hold                    # cargo crates and the hidden hold (src/flight/hold.gd)
var cbay                    # cargo storage: base cargo bay, station storage, freight crews (src/careers/cargo_bay.gd)
var presence                # your base, outposts, stations and drones as supply and dues in the galaxy sim (src/careers/presence.gd)
var gear                    # body slots and ship storage (src/onfoot/gear.gd)
var dropped                 # things you dropped on foot (src/onfoot/floor_items.gd)
var loadout                 # v0.35 personal inventory, weapon slots, body boxes (src/onfoot/loadout.gd)
var gmods                   # attachments for your guns (src/onfoot/gun_mods.gd)
var crafting                # v0.26 blueprints, bench jobs, mods, munitions, meals (src/careers/crafting.gd)
var damage                  # ship damage model: failures, wear, repair spots (src/flight/damage.gd)
var bonds                   # how at home they are, and the stories they tell you (src/onfoot/crew_bonds.gd)
var crew                    # the people who live with you (src/onfoot/crew.gd)
var companions              # companion bots: follower and turret crew (src/onfoot/companions.gd)
var decor                   # decor you own and where it is placed (src/stations/decor.gd)
var pictures                # the photos you took, and hanging them at your base (src/stations/pictures.gd)
var life                    # the wild animals of space, and hunting them (src/flight/space_life.gd)
var drifter                 # the Chain, a giant jellyfish you come across (src/flight/drifter.gd)
var gentle                  # whales, a turtle, leaf dragons, cuttlefish: harmless (src/flight/gentle.gd)
var flutter                 # the giant butterflies round lost stars and hot planets (src/flight/flutter.gd)
var broadside               # the Broadside match you have on, and its tables (src/broadside/table.gd)
var discs                   # the records you have found and what plays at your base (src/core/discs.gd)
var racing                  # your racing drone, what you won with it (src/arcade/race_kit.gd)
var arcade                  # the old machines in stations and cities, and your best scores (src/arcade/arcade.gd)
var casino                  # the only casino: its games and what lies on its tables (src/casino/casino.gd)
var lightspeed              # v0.68 lightspeed hops inside a planet's space (src/flight/lightspeed.gd)
var nav                     # semi-automatic course to the tracked mission (src/galaxy/navigator.gd)
var giants                  # the giant beasts: contracts, what you have killed (src/planets/giants/giants.gd)
var once                    # bosses you kill once: who is dead, clues, what must not be lost (src/careers/once.gd)
var leaders                 # mini bosses of ordinary bounties: tricks and loot (src/onfoot/ringleaders.gd)
var bosses                  # named outlaws who carry the rare gear (src/onfoot/bosses.gd)
var auctions                # ship auctions: rare colourways and one-off ships (src/careers/auctions.gd)
var first_ship              # your first ship, built up a part at a time (src/progression/first_ship.gd)
var opening                 # the game opens a step at a time (src/progression/opening.gd)
var laurels                 # ships you earn, not buy (src/careers/laurels.gd)
var outlaws                 # named outlaws: the persistent wanted list (src/careers/outlaws.gd)
var battle                  # fleet battles: a siege fought out where you are (src/galaxy/fleet_battle.gd)
var mothers                 # motherships and war bases (src/galaxy/motherships.gd)
var fermata                 # the Oruun and Thessil home ship at Crossroads (src/galaxy/home_ship.gd)
var dens                    # criminal bases you dock at (src/galaxy/dens.gd)
var legacy                  # wrecks, talk and friends your deeds leave behind (src/galaxy/legacy.gd)
var routines                # the stations' clock, shop hours, people you know (src/stations/routines.gd)
var msiege                  # motherships and war bases in a siege: the fight, the escape, the break-up (src/galaxy/mother_siege.gd)
var titans                  # giant warships and wrecks of a siege (src/galaxy/titans.gd)
var bfields                 # where fleet battles are fought (src/galaxy/battlefields.gd)
var bmoves                  # how the ships of a fleet battle fly and shoot (src/galaxy/battle_moves.gd)
var bgoals                  # battle objectives and the capital duel (src/galaxy/battle_goals.gd)
var wfinale                 # a final chapter's last battle, boarding and endings (src/galaxy/war_finale.gd)
var muster                  # and its first mission: the closed jump lanes (src/careers/muster.gd)
var finale                  # a story chain's fleet battle, boarding and escape (src/galaxy/story_finale.gd)
var entrances               # the first sight of something huge: camera, horn, name, voice (src/galaxy/entrances.gd)
var comms: CanvasLayer      # voices over the radio (src/ui/comms.gd)
var wranks                  # your rank in each faction's war fleet (src/factions/war_ranks.gd)
var gevents                 # galaxy events: sim battles you can join (src/galaxy/galaxy_events.gd)
var conflicts               # 9.4 conflict events: blockades, raids, sieges, liberations (src/galaxy/conflicts.gd)
var news                    # 10.1-10.2 galaxy news feed and history log (src/galaxy/news.gd)
var aftermath               # what the walls say about you: murals, changed posters, memorials (src/art/aftermath.gd)
var adverts                 # adverts, posters, graffiti and news screens, painted as shown (src/art/adverts.gd)
var captains                # two hundred captains with ships, homes and memories (src/galaxy/captains.gd)
var people                  # 10.3 named characters: leaders, admirals, fixers, brokers, rivals (src/galaxy/people.gd)
var travel_events           # travel event director: distress calls, ambushes, derelicts, storms (src/flight/travel_events.gd)
var codex                   # v0.27 codex and expanded achievements (src/progression/codex.gd, feats.gd)
var sites                   # v0.29 planet landing sites on foot: surface scene, backpack (src/planets/sites.gd)
var outposts                # v0.83 your planet outposts: claims, modules, silo, raids (src/planets/outposts.gd)
var landing                 # v0.29 planet landings: sites, descent, ascent, landed state (src/planets/landing.gd)
var rocks
var ship
var fleet
var fuel
var industry
var economy
var progress
var plans                   # v0.66 schematics, retrofits and charters bought in shops (src/progression/plans.gd)
var goals                   # corporation goals, craft orders and corp level
var goals_ui                # Craft & goals panel (Industry window)
var career_ui
var rewards                 # level-up / unlock cards and reward toasts
var saver
var drawer
var claims
var factions
var combat
var combat_view
var discoveries             # seeded points of interest round each ring
var mlog                    # v0.47 mission record per type (src/careers/mission_log.gd)
var jobs                    # job board: hauling, bounty and salvage jobs
var brief                   # missions pass 1: briefings, objectives, bonus objectives, debriefs (src/careers/briefing.gd)
var records                 # the job that deletes your file after a prison break (src/careers/records_job.gd)
var heists                  # break-ins planned at the Last Call: the way in, the crew (src/careers/heists.gd)
var bigjob                  # the heist on the casino, planned at the Last Call (src/careers/casino_heist.gd)
var crewwork                # four jobs for each crew, the last a big one (src/careers/crew_work.gd)
var pit                     # fights at the Last Call: who, what they pay, how you stand (src/careers/pit.gd)
var chop                    # the Shears' tug and what they pay for a whole ship (src/careers/chop.gd)
var casting                 # who and what turns up in a job, so everything in the game does (src/careers/casting.gd)
var special                 # unstable ore, live animals, reactor cores in cargo contracts (src/careers/special_cargo.gd)
var refinery                # refining ore at a station (src/careers/refinery.gd)
var deals                   # timed deals on the market (src/careers/deals.gd)
var freight                 # freight charters: containers towed behind your ship (src/careers/freight.gd)
var sjobs                   # police patrols, convoy raids, satellite repair and theft (src/careers/side_jobs.gd)
var ojobs                   # the Oruun's own work: bells, choir, hush, tune (src/careers/oruun_jobs.gd)
var tjobs                   # the Thessil's: sow, rounds, herd, blight (src/careers/thessil_jobs.gd)
var jjobs                   # the two joint projects with human ship makers (src/careers/joint_jobs.gd)
var mjobs                   # a ship to stay with, in the stories of your crew (src/careers/mate_jobs.gd)
var kjobs                   # story missions round the Fermata (src/careers/kin_jobs.gd)
var festivals               # Song Night and The Bloom: when, where, how big (src/stations/festivals.gd)
var fjobs                   # work for them (src/careers/festival_jobs.gd)
var kith                    # the peaceful races: trust, their envoys and gifts (src/factions/kith.gd)
var wjobs                   # mothership supply, finding theirs, war base sabotage (src/careers/war_jobs.gd)
var war                     # who you went to war with, and who stands with you (src/careers/war_side.gd)
var dhunts                  # her giants in space, for small ships (src/careers/deep_hunts.gd)
var line                    # the old freight line you open again: its stations and lanes (src/galaxy/old_line.gd)
var yards                   # those stations in space, to dock at (src/galaxy/line_yards.gd)
var harbour                 # your ships moored round your base, and the collection (src/careers/harbour.gd)
var museum                  # what the museum at your base has a record of (src/careers/museum.gd)
var logbook                 # what each of your ships and guns has been through (src/careers/logbook.gd)
var haunts                  # bosses that live somewhere: their homes, found and beaten (src/careers/haunts.gd)
var dhomes                  # who and what is round the space giants' homes (src/careers/deep_homes.gd)
var holds                   # the outlaws' places among them: what is round them, the way in, afterwards (src/careers/strongholds.gd)
var bhunts                  # the big hunt: who brings it, its bait, giants met in the wild (src/careers/big_hunts.gd)
var deep: RefCounted          # giants fought in your ship, inside places of their own (galaxy/deep/)
var runs                    # three linked jobs and then a named boss (src/careers/runs.gd)
var dilemmas                # an offer in the middle of a job, and what your answer costs later (src/careers/dilemmas.gd)
var twists                  # missions play item 1: one hidden twist per mission (src/careers/twists.gd)
var pay                     # pay scale: CR per minute by rank (src/careers/payscale.gd)
var ladder                  # combat ladder contracts (src/careers/ladder.gd)
var guided                  # guided start for new games (src/progression/guided_start.gd)
var galaxy                  # procedural galaxy: fog, jump routes, ownership
var landmarks               # system showcases in play: landmarks, signature contracts (src/galaxy/landmarks.gd)
var gates                   # jump gates as places: queue, customs, toll, spool (src/galaxy/gates.gd)
var routes                  # jump route records: class, fuel, toll, status, known (src/galaxy/routes.gd)
var planner                 # route planner: cost profiles, refuel stops (src/galaxy/planner.gd)
var regions                 # environmental regions: modifier set per system, planet or map point (src/galaxy/regions.gd)
var rfx                     # region effects in flight: warning, then speed, fuel, scan, wear, shear (src/flight/region_fx.gd)
var gsim                    # simulation service: active / nearby / distant levels
var galaxy_sim              # same object as gsim (name other stages use)
var scenes                  # view switching and jump transitions
var loader                  # background loading and warm-up (src/core/loader.gd)
var render_scale            # web: canvas resolution cap (src/core/render_scale.gd)
var loading                 # animated start-up screen while the loader works
const MODE_SIM_STEP := 0.1  # simulation step while a mode scene covers space
var mode_acc := 0.0
var colonies
var endgame
var diplomacy
var accounts            # station accounts: held taxes, royalties and old route sales (src/careers/accounts.gd)
var ftech
var audio
var ui
var effects  # src/art/effects.gd
var purchases  # src/core/purchases.gd
var bg
var planet_view
## Voxel presentation (voxel models lit in real time, asteroids carved voxel
## by voxel). Always on; only headless test runs skip building the voxel layer.
var voxel := true
var vworld                  # VoxelWorld when voxel is on
var machines                # moving parts of robots, vehicles and companion bots (src/art/machines.gd)
var crack                   # the charge in a big rock you are breaking (flight/fracture.gd)
var odd                     # big rocks with a danger or a find in them (galaxy/odd_rocks.gd)
var mfx                     # mining laser heads, beam heat and fracture punch (mining_fx.gd)
var exchange                # trade exchanges: docking and the walkable interior
var traffic                 # NPC ships flying between stations (src/flight/traffic.gd)
var controls                # input actions, pad support, rebinding, prompts (src/core/controls.gd)
var photo                   # photo mode: free camera, filters, screenshots (src/core/photo.gd)
var S: Dictionary = {}
var settings: Dictionary = {}
var rt: Array = []
var time := 0.0
var camera: Camera2D
const PLAY_ZOOM := 0.85
const TITLE_ZOOM := 0.2
var cam_ease := 0.0
var zoom := 0.85
var perf = null            # dev: --profile frame-time profiler (src/core/perf.gd)
var devtools = null        # dev: --devtools galaxy graph, inspectors, time acceleration (src/core/devtools.gd)
var devmode                # Settings > Developer: in-game dev mode and cheats, any build (src/core/devmode.gd)
var fps_probe := 0          # dev: --fps prints the average frame time
var fps_t0 := 0
var zoom_target := 0.85
var paused := false
var overlay := false
var smoke := false
var slow_acc := 0.0
var save_t := 0.0
var page_saver             # browser build: saves when the page is hidden (src/core/page_saver.gd)
var input_dir := Vector2.ZERO
var waypoint = null

# effects
var beams: Array = []
var shots: Array = []
var parts: Array = []
var part_i := 0
var floats: Array = []
var transfers: Array = []
var grav_links: Array = []
var tilt := 0.0                 # 0 = top-down play view, 1 = full orbital view
const TILT_FROM := 0.3          # zoom where the camera starts to tilt
const TILT_FULL := 0.12         # zoom where the tilt is complete
const TILT_K := 0.36            # vertical squash of the ring plane at full tilt
const ZOOM_OUT_MAX := 0.03      # furthest the player can zoom out
const PAN_FROM := 0.05          # zoom where the camera starts to pan from the ship to the planet

var dev_angle := 0.0            # dev (tools/roll_shot.gd): the camera at this angle, whatever the zoom

## The voxel look keeps the camera angled in play, linked to zoom: about 28
## degrees from straight down at the default zoom, up to 42 zoomed in for
## close-ups; zooming out keeps 28 and then blends into the orbital view,
## so the angle only ever steepens one way. The world is squashed vertically by the cos.
## (v0.37 steepened it from 40 / 55 / 20 so you can see what's going on.)
func play_angle() -> float:
	if not voxel:
		return 0.0
	if dev_angle > 0.0:
		return dev_angle
	return maxf(usual_angle(), cams.deg if cams != null else 0.0)

func usual_angle() -> float:
	var lz := log(maxf(zoom, 0.01))
	# zooming out holds 28 rather than flattening toward top-down: the
	# orbital tilt then steepens it, and a flatten-then-steepen swing read as
	# the camera flipping over
	return lerpf(28.0, 42.0, clampf((lz - log(0.85)) / (log(2.5) - log(0.85)), 0.0, 1.0))

## Vertical squash of the world: the single source of truth for the camera
## angle (planet, ring and voxel shaders all read it).
func tilt_sy() -> float:
	if photo != null and photo.sy_override > 0.0:
		return photo.sy_override      # photo mode's own camera tilt
	return lerpf(cos(deg_to_rad(play_angle())), TILT_K, tilt)      # [unit position, ore] pairs pulled by vehicle gravity beams this step
var rings: Array = []
var shake_amt := 0.0
var flash_col := Color(0, 0, 0, 0)
var cam_offset := Vector2.ZERO

## The view in world units, for culling (wider while photo mode rolls the
## camera, so the turned corners stay filled).
func view_world() -> Vector2:
	var vs := get_viewport_rect().size
	if photo != null and photo.rolled():
		vs = Vector2.ONE * vs.length()
	return vs / zoom / Vector2(1.0, tilt_sy())

## Input actions, their default keys and pad buttons, rebinding and the
## on-screen prompts live in src/core/controls.gd (g.controls).

func _init():
	effects = Effects.new(self)
	purchases = Purchases.new(self)

# Modules here are load()ed, not preload()ed: preloads compile together with this
# file and hold every script's parse tree at once, over 100 MB more than a phone's
# browser has to spare ("Starting in a browser" in docs/SYSTEMS.md).
func _ready():
	smoke = "--smoke" in OS.get_cmdline_user_args() or "--test" in OS.get_cmdline_user_args()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	get_window().content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	get_window().size_changed.connect(fit_window)
	var pargs := OS.get_cmdline_user_args()
	var pi_ := pargs.find("--profile")
	if pi_ >= 0 and pi_ + 1 < pargs.size():
		perf = load("res://src/core/perf.gd").new(self, pargs[pi_ + 1])
	fit_window()
	db = DB.new()
	pmark("content db")
	bus = Bus.new()
	add_child(bus)
	stores = Stores.new(self)
	rocks = Rocks.new(self)
	ship = Ship.new(self)
	mfx = load("res://src/art/mining_fx.gd").new(self)
	crack = load("res://src/flight/fracture.gd").new(self)
	odd = load("res://src/galaxy/odd_rocks.gd").new(self)
	machines = load("res://src/art/machines.gd").new(self)
	fleet = Fleet.new(self)
	fuel = Fuel.new(self)
	claims = Claims.new(self)
	factions = Factions.new(self)
	combat = Combat.new(self)
	colonies = Colonies.new(self)
	endgame = Endgame.new(self)
	combat_view = CombatView.new(self)
	diplomacy = Diplomacy.new(self)
	ftech = FTech.new(self)
	galaxy = Galaxy.new(self)
	routes = load("res://src/galaxy/routes.gd").new(self)
	planner = load("res://src/galaxy/planner.gd").new(self)
	regions = load("res://src/galaxy/regions.gd").new(self)
	rfx = load("res://src/flight/region_fx.gd").new(self)
	universe = Universe.new(self)
	gates = load("res://src/galaxy/gates.gd").new(self)
	landmarks = load("res://src/galaxy/landmarks.gd").new(self)
	traffic = load("res://src/flight/traffic.gd").new(self)
	intel = load("res://src/careers/intel.gd").new(self)
	stores.register(intel)
	stores.register(universe)
	stores.register(landmarks)
	mothers = load("res://src/galaxy/motherships.gd").new(self)
	stores.register(mothers)
	dens = load("res://src/galaxy/dens.gd").new(self)
	stores.register(dens)
	fermata = load("res://src/galaxy/home_ship.gd").new(self)
	pilot = Pilot.new(self)
	stores.register(pilot)
	pilot.connect_bus()
	dogfight = load("res://src/flight/dogfight.gd").new(self)
	sroll = load("res://src/flight/ship_roll.gd").new(self)
	cfx = load("res://src/flight/combat_fx.gd").new(self)
	fwounds = load("res://src/flight/foe_wounds.gd").new(self)
	fparts = load("res://src/flight/foe_parts.gd").new(self)
	sboss = load("res://src/flight/space_boss.gd").new(self)
	gheat = load("res://src/flight/gun_heat.gd").new(self)
	cover = load("res://src/flight/cover.gd").new(self)
	blasts = load("res://src/art/blasts.gd").new(self)
	ffx = load("res://src/art/finds_fx.gd").new(self)
	strikes = load("res://src/art/strikes.gd").new(self)
	jrings = load("res://src/art/job_rings.gd").new(self)
	sguns = load("res://src/flight/ship_guns.gd").new(self)
	stores.register(sguns)
	tactics = load("res://src/flight/tactics.gd").new(self)
	fpilots = load("res://src/flight/foe_pilots.gd").new(self)
	tactics.connect_bus()
	abilities = load("res://src/flight/abilities.gd").new(self)
	stores.register(abilities)
	foeab = load("res://src/flight/foe_abilities.gd").new(self)
	ults = load("res://src/flight/ultimates.gd").new(self)
	ults.connect_bus()
	abfx = load("res://src/flight/ability_fx.gd").new(self)
	ups = load("res://src/core/upgrades.gd").new(self)
	stores.register(ups)
	law = Law.new(self)
	stores.register(law)
	law.connect_bus()
	authority = Authority.new(self)
	authority.connect_bus()
	reputation = Reputation.new(self)
	stores.register(reputation)
	reputation.connect_bus()
	influence = load("res://src/factions/influence.gd").new(self)
	stores.register(influence)
	cjobs = load("res://src/careers/conflict_jobs.gd").new(self)
	stores.register(cjobs)
	story = load("res://src/careers/story.gd").new(self)
	stores.register(story)
	sruns = load("res://src/careers/supply_runs.gd").new(self)
	stores.register(sruns)
	piracy = load("res://src/careers/piracy.gd").new(self)
	stores.register(piracy)
	orgs = load("res://src/factions/orgs.gd").new(self)
	stores.register(orgs)
	orgs.connect_bus()
	finds = load("res://src/galaxy/finds.gd").new(self)
	stores.register(finds)
	finds.connect_bus()
	brokers = load("res://src/careers/brokers.gd").new(self)
	stores.register(brokers)
	mapnotes = load("res://src/galaxy/map_notes.gd").new(self)
	stores.register(mapnotes)
	mapnotes.connect_bus()
	contraband = Contraband.new(self)
	stores.register(contraband)
	contraband.connect_bus()
	bmarket = load("res://src/careers/blackmarket.gd").new(self)
	stores.register(bmarket)
	bmarket.connect_bus()
	sraid = load("res://src/careers/station_raid.gd").new(self)
	stores.register(sraid)
	watch = load("res://src/flight/watch.gd").new(self)
	special = load("res://src/careers/special_cargo.gd").new(self)
	refinery = load("res://src/careers/refinery.gd").new(self)
	stores.register(refinery)
	deals = load("res://src/careers/deals.gd").new(self)
	merchant = Merchant.new(self)
	stores.register(merchant)
	market = load("res://src/careers/market.gd").new(self)
	stores.register(market)
	merchant.connect_bus()
	btrade = load("res://src/careers/black_trade.gd").new(self)
	stores.register(btrade)
	drops = load("res://src/careers/dead_drop.gd").new(self)
	stores.register(drops)
	highs = load("res://src/onfoot/highs.gd").new(self)
	stores.register(highs)
	smuggling = load("res://src/careers/smuggling.gd").new(self)
	stores.register(smuggling)
	smuggling.connect_bus()
	plots = Plots.new(self)
	stores.register(plots)
	salvage = Salvage.new(self)
	stores.register(salvage)
	junk = load("res://src/careers/orbit_junk.gd").new(self)
	stores.register(junk)
	explore = Explore.new(self)
	stores.register(explore)
	merc = Merc.new(self)
	stores.register(merc)
	merc.connect_bus()
	outlaws = load("res://src/careers/outlaws.gd").new(self)
	laurels = load("res://src/careers/laurels.gd").new(self)
	stores.register(outlaws)
	stores.register(laurels)
	first_ship = load("res://src/progression/first_ship.gd").new(self)
	stores.register(first_ship)
	opening = load("res://src/progression/opening.gd").new(self)
	stores.register(opening)
	opening.connect_bus()
	auctions = load("res://src/careers/auctions.gd").new(self)
	stores.register(auctions)
	outlaws.connect_bus()
	battle = load("res://src/galaxy/fleet_battle.gd").new(self)
	titans = load("res://src/galaxy/titans.gd").new(self)
	msiege = load("res://src/galaxy/mother_siege.gd").new(self)
	bfields = load("res://src/galaxy/battlefields.gd").new(self)
	bmoves = load("res://src/galaxy/battle_moves.gd").new(self)
	bgoals = load("res://src/galaxy/battle_goals.gd").new(self)
	wranks = load("res://src/factions/war_ranks.gd").new(self)
	stores.register(wranks)
	finale = load("res://src/galaxy/story_finale.gd").new(self)
	wfinale = load("res://src/galaxy/war_finale.gd").new(self)
	comms = load("res://src/ui/comms.gd").new(self)
	add_child(comms)
	entrances = load("res://src/galaxy/entrances.gd").new(self)
	cams = load("res://src/core/cameras.gd").new(self)
	stores.register(entrances)
	add_child(entrances)
	gevents = load("res://src/galaxy/galaxy_events.gd").new(self)
	stores.register(gevents)
	gevents.connect_bus()
	legacy = load("res://src/galaxy/legacy.gd").new(self)
	stores.register(legacy)
	legacy.connect_bus()
	routines = load("res://src/stations/routines.gd").new(self)
	stores.register(routines)
	conflicts = load("res://src/galaxy/conflicts.gd").new(self)
	news = load("res://src/galaxy/news.gd").new(self)
	stores.register(news)
	adverts = load("res://src/art/adverts.gd").new(self)
	aftermath = load("res://src/art/aftermath.gd").new(self)
	people = load("res://src/galaxy/people.gd").new(self)
	stores.register(people)
	captains = load("res://src/galaxy/captains.gd").new(self)
	stores.register(captains)
	haul = Haul.new(self)
	stores.register(haul)
	boarding = Boarding.new(self)
	stores.register(boarding)
	base = Base.new(self)
	stores.register(base)
	home = Home.new(self)
	base_hull = load("res://src/stations/base_hull.gd").new(self)
	flagship = Flagship.new(self)
	stores.register(flagship)
	ownership = Ownership.new(self)
	stores.register(ownership)
	guards = load("res://src/careers/guards.gd").new(self)
	stores.register(guards)
	aboard = Aboard.new(self)
	interact = Interact.new(self)
	personal = Personal.new(self)
	needs = load("res://src/onfoot/needs.gd").new(self)
	boosts = load("res://src/onfoot/boosts.gd").new(self)
	stores.register(personal)
	ground = Ground.new(self)
	stores.register(ground)
	bosses = load("res://src/onfoot/bosses.gd").new(self)
	stores.register(bosses)
	once = load("res://src/careers/once.gd").new(self)
	stores.register(once)
	leaders = load("res://src/onfoot/ringleaders.gd").new(self)
	giants = load("res://src/planets/giants/giants.gd").new(self)
	stores.register(giants)
	roles = Roles.new(self)
	stores.register(roles)
	roles.connect_bus()
	hold = Hold.new(self)
	stores.register(hold)
	cbay = load("res://src/careers/cargo_bay.gd").new(self)
	stores.register(cbay)
	presence = load("res://src/careers/presence.gd").new(self)
	gear = Gear.new(self)
	stores.register(gear)
	loadout = Loadout.new(self)
	stores.register(loadout)
	dropped = load("res://src/onfoot/floor_items.gd").new(self)
	stores.register(dropped)
	losses = load("res://src/careers/losses.gd").new(self)
	epod = load("res://src/flight/escape_pod.gd").new(self)
	stores.register(losses)
	gmods = load("res://src/onfoot/gun_mods.gd").new(self)
	stores.register(gmods)
	crafting = Crafting.new(self)
	stores.register(crafting)
	damage = Damage.new(self)
	stores.register(damage)
	damage.connect_bus()
	companions = Companions.new(self)
	stores.register(companions)
	crew = load("res://src/onfoot/crew.gd").new(self)
	stores.register(crew)
	bonds = load("res://src/onfoot/crew_bonds.gd").new(self)
	decor = Decor.new(self)
	stores.register(decor)
	pictures = load("res://src/stations/pictures.gd").new(self)
	stores.register(pictures)
	broadside = CardTable.new(self)
	stores.register(broadside)
	arcade = Arcade.new(self)
	stores.register(arcade)
	racing = load("res://src/arcade/race_kit.gd").new(self)
	stores.register(racing)
	discs = Discs.new(self)
	stores.register(discs)
	casino = Casino.new(self)
	stores.register(casino)
	life = load("res://src/flight/space_life.gd").new(self)
	stores.register(life)
	flutter = load("res://src/flight/flutter.gd").new(self)
	drifter = load("res://src/flight/drifter.gd").new(self)
	stores.register(drifter)
	gentle = load("res://src/flight/gentle.gd").new(self)
	stores.register(gentle)
	travel_events = TravelEvents.new(self)
	stores.register(travel_events)
	travel_events.connect_bus()
	lightspeed = Lightspeed.new(self)
	sites = Sites.new(self)
	stores.register(sites)
	outposts = load("res://src/planets/outposts.gd").new(self)
	stores.register(outposts)
	landing = load("res://src/planets/landing.gd").new(self)
	stores.register(landing)
	codex = Codex.new(self)
	add_child(codex)
	stores.register(codex)
	contracts_app = load("res://src/ui/app_contracts.gd").new(self)
	stores.register(contracts_app)
	marks = load("res://src/ui/mission_marks.gd").new(self)
	nav = load("res://src/galaxy/navigator.gd").new(self)
	codex.connect_bus()
	discoveries = Discoveries.new(self)
	mlog = load("res://src/careers/mission_log.gd").new(self)
	stores.register(mlog)
	jobs = Jobs.new(self)
	casting = load("res://src/careers/casting.gd").new(self)
	freight = load("res://src/careers/freight.gd").new(self)
	sjobs = load("res://src/careers/side_jobs.gd").new(self)
	stores.register(sjobs)
	ojobs = load("res://src/careers/oruun_jobs.gd").new(self)
	stores.register(ojobs)
	tjobs = load("res://src/careers/thessil_jobs.gd").new(self)
	stores.register(tjobs)
	jjobs = load("res://src/careers/joint_jobs.gd").new(self)
	mjobs = load("res://src/careers/mate_jobs.gd").new(self)
	kjobs = load("res://src/careers/kin_jobs.gd").new(self)
	kith = load("res://src/factions/kith.gd").new(self)
	stores.register(kith)
	festivals = load("res://src/stations/festivals.gd").new(self)
	stores.register(festivals)
	fjobs = load("res://src/careers/festival_jobs.gd").new(self)
	chop = load("res://src/careers/chop.gd").new(self)
	stores.register(chop)
	pit = load("res://src/careers/pit.gd").new(self)
	stores.register(pit)
	heists = load("res://src/careers/heists.gd").new(self)
	stores.register(heists)
	heists.connect_bus()
	bigjob = load("res://src/careers/casino_heist.gd").new(self)
	stores.register(bigjob)
	crewwork = load("res://src/careers/crew_work.gd").new(self)
	stores.register(crewwork)
	crewwork.connect_bus()
	records = load("res://src/careers/records_job.gd").new(self)
	records.connect_bus()
	wjobs = load("res://src/careers/war_jobs.gd").new(self)
	stores.register(wjobs)
	muster = load("res://src/careers/muster.gd").new(self)
	war = load("res://src/careers/war_side.gd").new(self)
	stores.register(war)
	brief = load("res://src/careers/briefing.gd").new(self)
	twists = load("res://src/careers/twists.gd").new(self)
	dilemmas = load("res://src/careers/dilemmas.gd").new(self)
	stores.register(dilemmas)
	runs = load("res://src/careers/runs.gd").new(self)
	stores.register(runs)
	bhunts = load("res://src/careers/big_hunts.gd").new(self)
	stores.register(bhunts)
	harbour = load("res://src/careers/harbour.gd").new(self)
	stores.register(harbour)
	line = load("res://src/galaxy/old_line.gd").new(self)
	stores.register(line)
	yards = load("res://src/galaxy/line_yards.gd").new(self)
	museum = load("res://src/careers/museum.gd").new(self)
	stores.register(museum)
	museum.connect_bus()
	logbook = load("res://src/careers/logbook.gd").new(self)
	stores.register(logbook)
	logbook.connect_bus()
	dhunts = load("res://src/careers/deep_hunts.gd").new(self)
	stores.register(dhunts)
	haunts = load("res://src/careers/haunts.gd").new(self)
	holds = load("res://src/careers/strongholds.gd").new(self)
	dhomes = load("res://src/careers/deep_homes.gd").new(self)
	stores.register(haunts)
	jobs.connect_bus()
	deep = load("res://src/galaxy/deep/deep.gd").new(self)
	pay = load("res://src/careers/payscale.gd").new(self)
	ladder = load("res://src/careers/ladder.gd").new(self)
	stores.register(ladder)
	guided = load("res://src/progression/guided_start.gd").new(self)
	stores.register(guided)
	accounts = load("res://src/careers/accounts.gd").new(self)
	stores.register(accounts)
	gsim = GalaxySim.new(self)
	galaxy_sim = gsim
	industry = Industry.new(self)
	industry.animate = not smoke
	economy = Economy.new(self)
	progress = Progress.new(self)
	progress.connect_bus()
	plans = Plans.new(self)
	goals = Goals.new(self)
	saver = Saver.new(self)
	drawer = Drawer.new(self)
	pmark("systems")
	settings = saver.load_settings() if not smoke else saver.load_settings().duplicate()
	voxel = not smoke
	settings.erase("graphics")   # the retired Classic graphics setting
	touch = detect_touch() and not smoke
	controls = load("res://src/core/controls.gd").new(self)
	add_child(controls)
	codex.register_controls()
	setup_input()
	audio = Audio.new(self)
	add_child(audio)
	pmark("audio")
	S = new_state(true)
	pmark("new state")
	var loaded := false
	# dev/profiling: --fresh (and --perf-scenes) start a new game and never
	# read or write the save, so runs are repeatable
	no_save = "--fresh" in OS.get_cmdline_user_args() or "--perf-scenes" in OS.get_cmdline_user_args()
	if not smoke and not no_save and saver.load_game():
		loaded = true
		var elapsed := Time.get_unix_time_from_system() - float(S.get("time_saved", 0.0))
		if elapsed > 60.0 and float(S.get("time_saved", 0.0)) > 0.0:
			rebuild_all()
			saver.offline(elapsed)
	rebuild_all()
	ship.compute()
	pmark("load save + rebuild")
	camera = Camera2D.new()
	camera.position = S.player
	add_child(camera)
	camera.make_current()
	planet_view = PlanetView.new(self)
	add_child(planet_view)
	pmark("planet view")
	if voxel:
		vworld = load("res://src/art/voxel_world.gd").new(self)
		vworld.attach(self)
		blasts.attach(self)
		pmark("voxel world")
	exchange = load("res://src/stations/exchange_dock.gd").new(self)
	add_child(exchange)
	pmark("exchange")
	var layer := CanvasLayer.new()
	layer.layer = -10
	add_child(layer)
	bg = Background.new(self)
	layer.add_child(bg)
	if voxel and not smoke:
		space_air = load("res://src/galaxy/space_air.gd").new(self)
		add_child(space_air)
	pmark("background")
	ui = UI.new(self)
	if saver.pre_atlas:
		notify.call_deferred("This save is from the old galaxy. It is kept as a .pre-atlas backup and a new game has started.", Color("#ffce69"))
	add_child(ui)
	add_child(load("res://src/ui/boss_bar.gd").new(self))
	add_child(ui.hub)        # the Wristlink hub's own layer, above the scenes
	pmark("ui")
	goals_ui = load("res://src/ui/ui_craft.gd").new(self)
	career_ui = load("res://src/ui/ui_career.gd").new(self)
	rewards = RewardLayer.new(self)
	add_child(rewards)
	add_child(preload("res://src/ui/event_prompt.gd").new(self))
	law_card = load("res://src/ui/law_card.gd").new(self)
	add_child(law_card)
	hull_alarm = load("res://src/ui/hull_alarm.gd").new(self)
	add_child(hull_alarm)
	add_child(preload("res://src/ui/rock_card.gd").new(self))
	add_child(preload("res://src/ui/care_card.gd").new(self))
	loss_screen = load("res://src/ui/loss_screen.gd").new(self)
	add_child(loss_screen)
	choice = load("res://src/ui/story_choice.gd").new(self)
	add_child(choice)
	scenes = Scenes.new(self)
	add_child(scenes)
	wristlink = load("res://src/onfoot/wristlink.gd").new(self)
	add_child(wristlink)
	area_map = load("res://src/onfoot/area_map.gd").new(self)
	foot_map = load("res://src/onfoot/foot_map.gd").new(self)
	add_child(foot_map)
	add_child(guided)
	add_child(landing)
	pmark("scenes")
	loader = load("res://src/core/loader.gd").new(self)
	add_child(loader)
	render_scale = load("res://src/core/render_scale.gd").new(self)
	add_child(render_scale)
	photo = load("res://src/core/photo.gd").new(self)
	add_child(photo)
	devmode = load("res://src/core/devmode.gd").new(self)
	add_child(devmode)
	devmode.sync_tools()    # makes the galaxy dev tools for --devtools or developer mode
	if vworld and not smoke:
		# stream the first planet's art and compile shaders behind an animated
		# screen instead of stalling the first frames of play
		loader.warm_shaders()
		loader.prepare_planet(int(S.current), S.player)
		if not "--no-loading" in OS.get_cmdline_user_args():
			loading = load("res://src/ui/loading_screen.gd").new(self)
			add_child(loading)
	if OS.has_feature("web") and not smoke:
		page_saver = preload("res://src/core/page_saver.gd").new(self)
	pmark("loader")
	fit_window()
	apply_settings()
	var begin := func():
		var dev_flags: bool = not OS.get_cmdline_user_args().is_empty() and not "--title" in OS.get_cmdline_user_args()
		if not smoke and not dev_flags:
			guided.on_begin(loaded)
		if not smoke:
			ui.notify(("Welcome back to Interstellar Contractor " if loaded else "Welcome to Interstellar Contractor ") + version_label(), UI.C_ACC, 15.0)
			ups.tell_refund()
		if float(S.get("plans_refund", 0.0)) > 0.0:
			# v0.66: a save from before research was removed
			ui.notify("Research is gone: gear and plans are now sold in shops. Your research and blueprint points were refunded: +₢%s" % fmt(float(S.plans_refund)), UI.C_GOLD, 20.0)
			S.erase("plans_refund")
		for k in ["route_refund", "company_refund", "tech_refund"]:
			if S.has(k):
				ui.notify(str(S[k]), UI.C_GOLD, 20.0)
				S.erase(k)
		S.erase("route_cr")
		S.erase("company_cr")
	# title screen at launch (dev flags skip it unless --title is given)
	var uargs := OS.get_cmdline_user_args()
	if not smoke and (uargs.is_empty() or "--title" in uargs) and not devmode.arriving() and not (loaded and render_scale.resuming()):
		zoom = TITLE_ZOOM
		zoom_target = TITLE_ZOOM
		ui.front.show_title(func():
			zoom_target = PLAY_ZOOM
			cam_ease = 2.0
			begin.call())
	else:
		begin.call()
	if devmode.arriving():
		devmode.resume.call_deferred()
	var args := OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == "--zoom":
			zoom = float(args[i + 1])
			zoom_target = zoom
	for i in range(args.size()):
		if args[i] == "--craft-demo":
			# dev: a stocked bench for screenshots (-- --demo --craft-demo [--bench KEY] [--card tier])
			for k in range(db.res_count):
				if not db.is_money(k):
					S.stock[k] = 0 if db.tier(k) >= 4 else (60 if db.tier(k) <= 2 else 14)
					if db.tier(k) <= 3:
						S.discovered[str(k)] = true
			for t in ["steel", "refining", "electronics"]:
				S.plans[t] = true
			goals.state().tiers = {"1": true, "2": true, "3": true}
			for c in db.data.RECIPES:
				goals.state().seen[c.key] = true
			goals.cards.clear()
		if args[i] == "--broadside":
			broadside.dev_open(args.slice(i + 1))
		if args[i] == "--arcade":
			arcade.dev_open(args.slice(i + 1))
		if args[i] == "--casino":
			casino.dev_open(args.slice(i + 1))
		if args[i] == "--no-cards":
			goals.cards.clear()
			goals.toasts.clear()
		if args[i] == "--bench" and i + 1 < args.size():
			ui.open.call_deferred("refine")
		if args[i] == "--card" and i + 1 < args.size():
			if args[i + 1] == "tier":
				goals.state().tiers.erase("3")
		if args[i] == "--demo":
			demo()
		if args[i] == "--hull" and i + 1 < args.size():
			# dev: fly a given hull (index into HULLS) for renders
			S.hull_id = int(args[i + 1])
			if not int(args[i + 1]) in S.hull_owned:
				S.hull_owned.append(int(args[i + 1]))
			ship.compute()
		if args[i] == "--visit-sector" and i + 1 < args.size():
			# dev: park beside a ring sector's middle (renders of faction outposts)
			S.player = claims.centre(int(S.current), int(args[i + 1])) + Vector2(-160, 120)
			paused = true  # the flight border would pull the ship straight home
			camera.position = S.player
		if args[i] == "--relic":
			# dev: park beside this planet's Concord relic site, half excavated
			var rw := int(S.current)
			var rr: Dictionary = endgame.relic(rw)
			if not rr.is_empty():
				rr.prog = 0.45
				S.player = endgame.relic_pos(rw) + Vector2(-60, 40)
				paused = true
				camera.position = S.player
		if args[i] == "--colony" and i + 1 < args.size():
			# dev: settle the current planet with a template, for renders
			var cw := int(S.current)
			var cc: Dictionary = colonies.colony(cw)
			cc.stage = 2 if "--hub" in args else 1
			cc.template = args[i + 1]
			cc.pop = 2000.0
			cc.pop = 3000.0
		if args[i] == "--battle":
			# dev: a shipyard and a fight near the station, for renders
			var bw := int(S.current)
			if combat.shipyard(bw).is_empty():
				world().structures.append({"key": "shipyard", "p": Vector2(-260, -120), "recipe": "auto", "prog": 0.0, "busy": "", "status": "idle", "built": 0.0})
			var mine := ["gunship", "frigate", "destroyer", "fighter", "fighter", "corvette", "cruiser"]
			var theirs := ["fighter", "corvette", "destroyer", "fighter", "corvette", "cruiser"]
			for k in range(mine.size()):
				combat.spawn(bw, "you", mine[k], Vector2(120 + k * 40, 200 + (k % 3) * 35))
			for k in range(theirs.size()):
				var e: Dictionary = combat.spawn(bw, "vharr", theirs[k], Vector2(160 + k * 45, 330 + (k % 2) * 40))
				e.raid = true
			world().wrecks = [{"p": Vector2(-120, 260), "fac": "vharr", "cls": "corvette", "t": 0.0}]
		if args[i] == "--diplo-demo":
			diplomacy.dev_demo()
		if args[i] == "--fac-page" and i + 1 < args.size():
			ui.dip_page(args[i + 1])
		if args[i] == "--fps":
			fps_probe = 1
		if args[i] == "--overlay":
			overlay = true
		if args[i] == "--planet" and i + 1 < args.size():
			# dev: jump straight to planet N (ignores unlocks) for renders
			var pi := int(args[i + 1])
			S.unlocked = maxi(int(S.unlocked), pi + 1)
			S.open_systems[str(db.system_of(pi))] = true
			travel(pi)
		if args[i] == "--den":
			# dev: at Gallows Rock's lane beacon, the outlaw port, for renders
			var dwi: int = universe.outlaw_wi()
			S.open_systems[str(db.system_of(dwi))] = true
			travel(dwi)
			S.player = exchange.den_port(dwi).entry + Vector2(250, 120)
			camera.position = S.player
		if args[i] == "--settle":
			# dev: a grown station ring on the current planet, for renders
			var sw: Dictionary = world()
			for k in ["factory", "terminal", "depot", "dronefab", "tradeport", "factory", "terminal"]:
				sw.structures.append({"key": k, "p": industry.place(sw, db.struct_by_key[k], int(S.current)), "recipe": "auto", "prog": 0.0, "busy": "", "status": "working", "built": 0.0})
		if args[i] == "--damaged":
			# dev: a battered ship (hull 25%, engines and power failed), for renders
			S.flag_hp = combat.flag_max() * 0.25
			S.flag_calm = -30.0
			damage.st().scar = damage.SCAR_MAX
			pilot.st().sub.engines = 0.0
			pilot.st().sub.power = 0.0
			pilot.st().sub.weapons = 0.3
			pilot.st().sub.shields = 0.6
		if args[i] == "--hangar":
			# dev: docked in a station hangar straight away, for renders
			exchange._swap.call_deferred(exchange.HANGAR, {"bay": 1, "label": "KEPLER REACH EXCHANGE", "wi": int(S.current)})
		if args[i] == "--home-hangar":
			# dev: in your own hangar at your base (v0.62), at your ship's ramp
			exchange._swap.call_deferred(exchange.HANGAR, {"bay": 0, "label": "HOME BASE", "wi": base.base_wi(), "home": true, "at_bay": true, "at_ramp": true})
		if args[i] == "--aboard":
			# dev: up from the seat walking your ship in space, for renders;
			# a capital gets its hangar stocked with the small ships
			if flagship.is_capital(int(S.hull_id)):
				for k in ["sparrow", "kestrel", "vesper", "swift"]:
					for hi in range(db.data.HULLS.size()):
						if str(db.hull(hi).key) == k:
							if not S.hull_owned.has(hi):
								S.hull_owned.append(hi)
							flagship.stow(int(S.hull_id), hi)
			if "--flagship-out" in args and flagship.flying_capital() >= 0 and not flagship.stowed(int(S.hull_id)).is_empty():
				# dev: launched a fighter, the capital parked beside you
				flagship.launch(int(flagship.stowed(int(S.hull_id))[0]))
			else:
				(func(): aboard.enter({"at_bay": "--aboard-bay" in args})).call_deferred()
		if args[i] == "--exchange":
			# dev: dock at the exchange straight away, for renders
			exchange.dock()
		if args[i] == "--bots":
			# dev: own all three companion bots, Glim and Tink crewing turrets
			companions.dev_grant()
		if args[i] == "--sales-hall":
			# dev: straight into the ship sales hall, for renders
			(func(): sales_hall_enter()).call_deferred()
		if args[i] == "--base-walk":
			# dev: straight into your walkable home base, every module built
			home.dev_full()
			exchange._swap.call_deferred(exchange.BASE, {"label": "HOME BASE", "wi": base.base_wi(), "home": true})
		if args[i] == "--concourse":
			# dev: straight onto the high street, for renders
			exchange._swap.call_deferred(exchange.SCENE, {"label": "KEPLER REACH EXCHANGE", "wi": int(S.current)})
		if args[i] == "--land" and i + 1 < args.size():
			# dev: straight into a landing at a site, for renders
			# (-- --land greenfall [in|out [seconds]])
			var lst: String = args[i + 2] if i + 2 < args.size() and not args[i + 2].begins_with("--") else ""
			var lt: float = float(args[i + 3]) if lst != "" and i + 3 < args.size() and not args[i + 3].begins_with("--") else -1.0
			landing.dev_land.call_deferred(args[i + 1], lst, lt)
		if args[i] == "--travel-event" and i + 1 < args.size():
			# dev: a travel event (distress, ambush, derelict, storm) out in open space
			S.player = Vector2(1600, 0)
			camera.position = S.player
			travel_events.queue(args[i + 1], int(S.current))
		if args[i] == "--suit" and i + 1 < args.size():
			# dev: wear a whole v0.35 suit set (and the heaviest pack it takes)
			var sk: String = args[i + 1]
			for sl in ["torso", "legs", "helmet"]:
				personal.grant(sl, sk)
				personal.wear(sl, sk)
			var pk: String = ["satchel", "fieldpack", "mule"][personal.suit_class()]
			personal.grant("pack", pk)
			personal.wear("pack", pk)
		if args[i] == "--guided" and i + 1 < args.size():
			# dev: jump the guided start to a step, for renders (tour, pick, job:mine, shop, careers)
			guided.dev_jump.call_deferred(args[i + 1])
		if args[i] == "--board":
			# dev: a disabled cargo ship beside you, then aboard it on foot
			# (-- --board [gunship|corvette|frigate|cruiser] [lawful])
			var bc: String = args[i + 1] if i + 1 < args.size() and not args[i + 1].begins_with("--") else "corvette"
			boarding.dev_board.call_deferred(bc, "lawful" in args)
		if args[i] == "--lastwar":
			# dev: a final chapter from any point (-- --lastwar [concord|clans] [lanes|eve|battle|door|inside|heart|home|lure|carry|beacon|chains|moot])
			var lw: Array = Array(args.slice(i + 1)).filter(func(x): return not x in ["concord", "clans"])
			wfinale.dev_start.call_deferred("patient_light" if "concord" in args.slice(i) else "first_hands" if "clans" in args.slice(i) else "sixth_ship", str(lw[0]) if not lw.is_empty() else "battle")
		if args[i] == "--finale":
			# dev: a story chain's flagship finale (-- --finale [warmaster|archivist] [open|aboard])
			finale.dev_start.call_deferred("archivist" if "archivist" in args else "warmaster", "aboard" if "aboard" in args else ("open" if "open" in args else ""))
		if args[i] == "--derelict":
			# dev: straight into an on-foot site, for renders
			var gt := args.find("--g-type")
			var gm: Dictionary = ground.make_offer(false, args[gt + 1] if gt >= 0 and ground.TYPES.has(args[gt + 1]) and ground.TYPES[args[gt + 1]].legal else "")
			gm.wi = int(S.current)
			if "--g-type" in args or "--g-foe" in args or "--g-tier" in args or "--g-seed" in args or "--g-named" in args:
				gm = preload("res://src/onfoot/foot_bot.gd").dev_mission(self, gm)
			(func():
				if not preload("res://src/onfoot/foot_bot.gd").dev_boss(self):
					ground.st().active = gm
					ground.board()).call_deferred()
		if args[i] == "--high" and i + 1 < args.size():
			# dev: over a capital city (-- --high front|service|roof|lift --g-type rooftop|afterhours)
			preload("res://src/onfoot/foot_bot.gd").dev_high.call_deferred(self, args[i + 1])
		if args[i] == "--deep" and i + 1 < args.size():
			# dev: a prison ship, refinery or Vharr nest (-- --deep hulk|refinery|nest --g-sv breakout|bounty|riot|trapped|meltdown|sabotage|raiders|engineers|heart|crew|map|egg)
			preload("res://src/onfoot/foot_bot.gd").dev_deep.call_deferred(self, args[i + 1])
		if args[i] == "--surface" and i + 1 < args.size():
			# dev: straight onto a planet site on foot, no descent (add
			# --surface-pad N, --surface-spot plaza|wreck|camp|ore|yard|ridge)
			var sk := args[i + 1]
			var spad := 0
			var sspot := ""
			for j in range(args.size() - 1):
				if args[j] == "--surface-pad":
					spad = int(args[j + 1])
				if args[j] == "--surface-spot":
					sspot = args[j + 1]
			if "--g-type" in args:
				preload("res://src/onfoot/foot_bot.gd").dev_surface(self, sk)
			(func(): sites.enter(sk, spad, {"spot": sspot})).call_deferred()
		if args[i] == "--outpost":
			# dev: a built-up land claim on this planet, then onto it on foot
			# (-- --outpost [raid]; see src/planets/outposts.gd dev_full)
			var ok_k: String = outposts.dev_full(int(S.current), "raid" in args)
			if ok_k != "":
				(func(): sites.enter(ok_k, 0, {"spot": "plot"})).call_deferred()
		if args[i] == "--foot-kit" and i + 1 < args.size():
			# dev: a starter, mid or late-game gear set for on-foot playtests
			preload("res://src/onfoot/foot_bot.gd").dev_kit(self, args[i + 1])
		if args[i] == "--foot-bot":
			# dev: a bot plays the on-foot scene and reports (src/onfoot/foot_bot.gd)
			add_child(preload("res://src/onfoot/foot_bot.gd").new(self))
		if args[i] == "--at" and i + 1 < args.size():
			# dev: park beside the first structure of a kind (e.g. --at depot, --at hub)
			if args[i + 1] == "space":
				S.player = Vector2(-260, -40)
				camera.position = S.player
			if args[i + 1].begins_with("mega"):
				S.player = [Vector2(-560, 300), Vector2(560, 300), Vector2(0, -540), Vector2(0, 520)][int(args[i + 1].substr(4))]
				camera.position = S.player
			if args[i + 1] == "landmark" and vworld != null:
				S.player = vworld.look(int(S.current)).land_pos + Vector2(0, 90)
				camera.position = S.player
			if args[i + 1] == "exchange":
				# just outside your dock's lane, facing the station
				var xpt: Dictionary = exchange.dock_for(exchange.spots(int(S.current))[0], exchange.my_class())
				S.player = (xpt.entry as Vector2) + (xpt.dir as Vector2) * 260.0
				S.facing = float(xpt.face)
				camera.position = S.player
			if args[i + 1] == "exchange_lane":
				# dev: in your dock's lane, so the docking approach starts
				var lpt: Dictionary = exchange.dock_for(exchange.spots(int(S.current))[0], exchange.my_class())
				S.player = (lpt.door as Vector2) + (lpt.dir as Vector2) * 300.0
				S.facing = float(lpt.face)
				camera.position = S.player
			if args[i + 1] == "hub":
				S.player = Vector2(0, 180)
				camera.position = S.player
			if not landing.moon(args[i + 1]).is_empty():
				# v0.29: beside a moon (e.g. --at selka)
				S.player = landing.corridor(args[i + 1]) + Vector2(0.0, 0.25) * landing.corridor_r(args[i + 1])
				camera.position = S.player
			for b in world().structures:
				if b.key == args[i + 1]:
					S.player = b.p + Vector2(-70, 30)
					camera.position = S.player
					break
		if args[i] == "--dock":
			# dev: arrive at the hub with a full hold to watch the crusher intake
			for k in range(6):
				S.cargo[k * 2] = int(ship.st.cap) / 6
			S.player = Vector2(-50, 55)
			camera.position = S.player
		if args[i] == "--grinder":
			# dev: watch the hub's ore grinder work (deliveries keep arriving)
			dev_grinder = 0.01
			S.player = industry.hub_crusher() + Vector2(-200, 40)
			camera.position = S.player
			var wr: Dictionary = world()
			wr.rocks = wr.rocks.filter(func(r): return r.p.distance_to(industry.hub_crusher()) > 120.0 + float(r.size))
		if args[i] == "--face" and i + 1 < args.size():
			# dev: point the ship at an angle in degrees (0 = right, 180 = left)
			S.facing = deg_to_rad(float(args[i + 1]))
		if args[i] == "--cargo" and i + 1 < args.size():
			# dev: fill every hold to a fraction to show the external storage
			var f := float(args[i + 1])
			S.cargo = empty_cargo()
			for k in range(4):
				S.cargo[k * 3] = int(int(ship.st.cap) * f / 4.0)
			for u in S.worlds[int(S.current)].units:
				var c: int = fleet.capacity(u)
				u.cargo = empty_cargo()
				for k in range(3):
					u.cargo[k * 4 + 1] = int(c * f / 3.0)
		if args[i] == "--gallery":
			# dev: one of every vehicle in a column beside the player
			var wg: Dictionary = S.worlds[int(S.current)]
			S.player = Vector2(0, 700)
			for k in range(db.data.UNITS.size()):
				var u: Dictionary = fleet.new_unit(k, S.player + Vector2(-160 + (k % 2) * 320, -330 + (k / 2) * 95))
				u.angle = 0.0
				wg.units.append(u)
			S.player += Vector2(0, -20)
			camera.position = S.player
		if args[i] == "--near" and i + 1 < args.size():
			# dev: park beside the first vehicle of a kind, e.g. --near collector
			for u in S.worlds[int(S.current)].units:
				if str(db.unit(int(u.kind)).key) == args[i + 1]:
					S.player = u.p + Vector2(0, 90)
					camera.position = S.player
					break
		if args[i] == "--fuel" and i + 1 < args.size():
			S.fuel = float(ship.st.fuel_cap) * float(args[i + 1])
		if args[i] == "--strand":
			# dev: out of fuel out in the ring; add --rescue to call the tug
			S.player = Vector2.from_angle(-0.6) * 900.0
			S.fuel = 0.0
			camera.position = S.player
		if args[i] == "--rescue":
			fuel.call_rescue()
		if args[i] == "--border":
			# dev: ram the flight-control border to show the shimmer
			var lim: float = ship.border()
			S.player = ship.border_centre() + Vector2.from_angle(-0.9) * (lim - 30.0)
			S.velocity = Vector2.from_angle(-0.9) * 400.0
			camera.position = S.player
		if args[i] == "--poi" and i + 1 < args.size():
			# dev: park beside discovery N of this system
			var pl: Array = discoveries.pois(int(S.current))
			var pp: Dictionary = pl[int(args[i + 1]) % pl.size()]
			S.player = pp.p + Vector2(160, 60)
			camera.position = S.player
		if args[i] == "--farside":
			# dev: the far side of the ring, opposite the station
			S.player = Vector2(rocks.ring(int(S.current)).c) * 2.0 + Vector2(0, -float(rocks.ring(int(S.current)).w) * 0.2)
			camera.position = S.player
		if args[i] == "--weapon" and i + 1 < args.size():
			# dev: fit weapon N (index into EQUIPMENT.weapon) for renders
			S.equipment["weapon"] = int(args[i + 1])
			ship.compute()
		if args[i] == "--fire":
			var r: Dictionary = rocks.nearest(int(S.current), S.player, 5000.0)
			if "--fire-big" in args:
				# dev: a big rock that holds out for the whole capture
				r = rocks.nearest(int(S.current), S.player, 5000.0, func(o): return float(o.size) >= 34.0 and not o.has("layers"))
				r.max = float(r.max) * 40.0
				r.hp = float(r.max) * 0.45
				ship.target_id = int(r.id)
			S.player = r.p + Vector2(float(r.size) + 50.0, 10.0)
			S.facing = PI
			camera.position = S.player
			bot_fire = true
		if args[i] == "--jobs":
			jobs.dev_demo()
		if args[i] == "--marks-demo":
			marks.dev_demo(args[i + 1] if i + 1 < args.size() and not args[i + 1].begins_with("--") else "here")
		if args[i] == "--raid-demo":
			haul.dev_demo.call_deferred(args[i + 1] if i + 1 < args.size() and not args[i + 1].begins_with("--") else "haul")
		if args[i] == "--write-save" and i + 1 < args.size():
			# dev: run a few seconds, write the save to a path and quit
			# (makes the fixture saves in tests/fixtures/)
			var out: String = args[i + 1]
			get_tree().create_timer(4.0).timeout.connect(func():
				saver.save(out)
				print("save written: ", out)
				get_tree().quit())
		if args[i] == "--console":
			# dev: open the pilot console, for renders
			get_tree().create_timer(2.0).timeout.connect(func(): controls.open_quick())
		if args[i] == "--shot" and i + 1 < args.size():
			add_child(preload("res://src/core/shot.gd").new(self, args[i + 1]))
		if args[i] == "--away" and i + 1 < args.size():
			# dev: simulate hours offline
			saver.offline(float(args[i + 1]) * 3600.0)
		if args[i] == "--settings-page" and i + 1 < args.size():
			ui.settings_page = args[i + 1]
		if args[i] == "--open" and i + 1 < args.size():
			ui.open.call_deferred(args[i + 1])
		if args[i] == "--touch":
			set_touch.call_deferred(true)
	if perf:
		pmark("dev flags")
		add_child(perf)
	if smoke:
		# loaded only for test runs: the suites are about a fifth of the game's
		# script and compiling them slowed every start-up
		var ts = load("res://src/tests/tests.gd") if ResourceLoader.exists("res://src/tests/tests.gd") else null
		if ts == null:
			# exported builds leave the suites out (export_presets.cfg)
			push_error("--smoke: the test suites are not in this build; run from the project")
			get_tree().quit(1)
			return
		var t = ts.new(self)
		t.run()

## Developer showcase (--demo): a running mid-game operation for screenshots.
func pmark(label: String):
	if perf:
		perf.mark(label)

func demo():
	S.credits = 250000.0
	for i in range(db.res_count):
		S.stock[i] = 40
	S.hull_owned = [0, 2, 9]
	S.hull_id = 9
	S.equipment.weapon = 1
	ups.set_level("laser", 4)
	var w: Dictionary = world()
	for k in ["refinery", "depot", "factory", "dronefab"]:
		industry.build(k, 0)
	S.plans["refining"] = true
	for i in range(10):
		w.units.append(fleet.new_unit(0, Vector2.from_angle(i) * 500.0))
	for i in range(4):
		w.units.append(fleet.new_unit(1, Vector2.from_angle(i) * 400.0))
	for i in range(3):
		w.units.append(fleet.new_unit(2, Vector2.from_angle(i * 2) * 600.0))
	w.units.append(fleet.new_unit(3, Vector2(600, 0)))
	w.units.append(fleet.new_unit(6, Vector2(-600, 0)))
	S.player = Vector2(700, 200)
	camera.position = S.player
	ship.compute()
	rebuild_all()
	for k in range(600):
		sim_step(1.0 / 30.0)

## Pixel-perfect scaling that fills any window: pick the largest integer
## factor that keeps at least the 960x540 base view, then expand the view to
## the window. Done in code because integer stretch letterboxes on the web.
## On touch screens the base view is 640x360 so text and buttons stay
## finger-sized on a phone held in landscape.
func fit_window():
	var win := get_window()
	var ws: Vector2i = win.size
	if ws.x <= 0 or ws.y <= 0:
		return
	var base_h := 360.0 if touch else 540.0
	var base_w := base_h * 16.0 / 9.0
	var k := floori(minf(ws.x / base_w, ws.y / base_h))
	var f := minf(ws.x / base_w, ws.y / base_h)
	if touch and f - k > 0.35:
		# rounding down would leave a phone's buttons a third smaller or worse
		win.content_scale_size = Vector2i(roundi(ws.x / f), roundi(ws.y / f))
	elif k >= 1:
		win.content_scale_size = Vector2i(ws.x / k, ws.y / k)
	else:
		# smaller than the base view: shrink to fit rather than crop
		win.content_scale_size = Vector2i(roundi(ws.x * base_h / ws.y), int(base_h))

## Touch controls: "auto" turns them on for phones and tablets and whenever
## the screen is touched, and off again when a keyboard key is pressed.
var touch := false

func touch_auto() -> bool:
	return str(settings.get("touch", "auto")) == "auto"

func detect_touch() -> bool:
	match str(settings.get("touch", "auto")):
		"on": return true
		"off": return false
	if not DisplayServer.is_touchscreen_available():
		return false
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")

func set_touch(on: bool):
	if on == touch:
		return
	touch = on
	if not on:
		ui.touch_ctrl.release_all()
	fit_window()
	ui.apply_touch()

func return_home():
	if fuel.stranded():
		fuel.call_rescue()
		return
	if rescue_active():
		return
	waypoint = null
	ship.autopilot = true

func rescue_active() -> bool:
	return not fuel.rescue.is_empty()

func toggle_fullscreen():
	var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
	if OS.has_feature("web") and not full:
		# Android browsers allow an orientation lock once fullscreen
		JavaScriptBridge.eval("try{screen.orientation.lock('landscape').catch(function(){})}catch(e){}")

func rebuild_all():
	battle.pod = {}
	epod.reset()
	battle.prep = 0.0
	galaxy.state()
	for wi in range(S.worlds.size()):
		rocks.rebuild(wi)

func new_state(gen: bool) -> Dictionary:
	var s := {
		"version": 4, "time_saved": 0.0, "play_time": 0.0, "credits": 0.0, "earned": 0.0,
		"uniques": {}, "current": 0, "unlocked": 1, "open_systems": {}, "worlds": [], "stock": empty_cargo(), "policy": [],
		"upgrades": {}, "equipment": {}, "owned": {}, "plans": {}, "hull_owned": [db.starter], "hull_id": db.starter, "loadouts": [],
		"mastery": {}, "player": Vector2.ZERO, "velocity": Vector2.ZERO, "facing": 0.0, "cargo": empty_cargo(),
		"energy": 60.0, "heat": 0.0, "fuel": -1.0, "market": {"mult": [], "sold": [], "events": [], "t": 60.0},
		"standing": {}, "gifts": {}, "fac_econ": {}, "contracts": {"offers": [], "active": [], "done": 0, "next": 1, "refresh": 20.0}, "mega": {},
		"fleets": [{"name": "Alpha fleet", "sector": -1, "behavior": "balanced", "pref": -1}],
		"achievements": {}, "discovered": {}, "next_uid": 1,
		"galaxy": {"seed": db.DEFAULT_GALAXY_SEED, "size": db.GALAXY_SYSTEMS},
		"stats": {"mined": 0, "sold": 0, "rocks": 0, "formations": 0, "transferred": 0, "refined": 0, "manufactured": 0, "contracts": 0, "rescues": 0},
	}
	for i in range(db.res_count):
		s.policy.append("auto")
		s.market.mult.append(1.0)
		s.market.sold.append(0.0)
	for u in db.data.UP:
		if not u.has("ship"):       # a ship's own marks: core/upgrades.gd
			s.upgrades[u.key] = 0
	for slot in db.slots:
		s.equipment[slot] = 0
		s.owned[slot] = [0]
	for i in range(4):
		s.loadouts.append({})
	if gen:
		# every game is on the fixed atlas (db.gd); --galaxy-size N builds a
		# seeded dev galaxy instead
		s.galaxy.size = galaxy_size_arg()
		if int(s.galaxy.size) != db.GALAXY_SYSTEMS:
			s.galaxy.seed = 20261211
		db.build_galaxy(int(s.galaxy.seed), int(s.galaxy.size))
	if stores != null:
		stores.fill_new(s)
		# the starting region is open from the start
		universe.open_home(s)
	if gen:
		S = s
		# only the first ring exists at the start; the rest generate on unlock
		for i in range(db.planets.size()):
			s.worlds.append(rocks.gen_world(i) if i == 0 else rocks.stub_world(i))
	return s

## Galaxy size for a new game: db.GALAXY_SYSTEMS, or --galaxy-size N (dev).
func galaxy_size_arg() -> int:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == "--galaxy-size":
			return int(args[i + 1])
	return db.GALAXY_SYSTEMS

func setup_input():
	controls.apply()

## Bind an action's keyboard key (kept for older callers; see controls.gd).
func rebind(action: String, keycode: int):
	controls.set_binding(action, "kb", [keycode])

func apply_settings():
	if ui:
		ui.apply_scale(float(settings.get("ui_scale", 1.0)))
	audio.apply_volumes()
	if controls:
		controls.apply()

## Test helpers
func procgen_size(size: float) -> int:
	return preload("res://src/galaxy/planet_palettes.gd").size_class(size)

func ore_merge_check(w: Dictionary):
	rocks.merge_ore(w)

# --------------------------------------------------------------- helpers

func world(i := -1) -> Dictionary:
	return S.worlds[int(S.current) if i < 0 else i]

func empty_cargo() -> Array:
	var a: Array = []
	a.resize(db.res_count if db else 47)
	a.fill(0)
	return a

func total(a: Array) -> int:
	var n := 0
	for v in a:
		n += int(v)
	return n

## v0.66: a plan (schematic, retrofit or charter) the corporation owns.
func has_plan(k: String) -> bool:
	return S.get("plans", {}).get(k, false)

func mega_done(k: String) -> bool:
	# v0.77: megastructures only come as the crown of a Great station
	return colonies != null and colonies.mega_station(k) >= 0

func sector_of(p: Vector2) -> int:
	return int(fposmod(p.angle(), TAU) / TAU * 8)

func earn(x: float):
	S.credits = float(S.credits) + x
	S.earned = float(S.earned) + maxf(0.0, x)

func fmt(x: float) -> String:
	var a := absf(x)
	if a >= 1e9:
		return str(snappedf(x / 1e9, 0.01)) + "B"
	if a >= 1e6:
		return str(snappedf(x / 1e6, 0.01)) + "M"
	if a >= 1e4:
		return str(snappedf(x / 1e3, 0.1)) + "K"
	return str(int(x))

func price(base: float, growth: float, count: int) -> int:
	return roundi(base * pow(growth, count) / 5.0) * 5

func notify(text: String, col := Color("#a7e2d6")):
	if ui:
		ui.notify(text, col)

## Why the game isn't being saved right now ("" when it can be).
func save_block() -> String:
	if (smoke and saver.at == "") or resetting or no_save:
		return "Saving is off in this session"
	if deep != null and deep.inside():
		return "You can't save in here. The game was saved on your way in"
	if scenes != null and not scenes.can_save():
		return "You can't save in the middle of this. The game was saved on your way in"
	return ""

## Save everything at once. False when it was skipped or could not be written.
func save_now() -> bool:
	return save_block() == "" and saver.save()

const AUTOSAVE_EVERY := 20.0
const AUTOSAVE_USEC := 2000        # its share of a frame, and behind a scene change
const AUTOSAVE_VEILED_USEC := 8000

## Every frame of play, in flight, on foot and with a window open: a save is
## started every AUTOSAVE_EVERY seconds and carried on a little each frame.
func autosave(dt: float):
	if save_block() != "":
		saver.drop()
		return
	if saver.saving():
		saver.step(AUTOSAVE_VEILED_USEC if scenes.busy() else AUTOSAVE_USEC)
		saver.warn()
		return
	if paused:
		return
	save_t += dt
	if save_t >= AUTOSAVE_EVERY and not scenes.busy():
		save_t = 0.0
		saver.begin()

var resetting := false
var no_save := false        # dev: --fresh / --perf-scenes leave the save alone

## Erase the save (main file, backups and any half-written temp file) and
## restart into a fresh game. Settings and key bindings are kept.
func reset_progress():
	resetting = true
	paused = true
	var path: String = saver.here()
	for e in ["", ".bak1", ".bak2", ".tmp"]:
		if FileAccess.file_exists(path + e):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + e))
	if OS.has_feature("web"):
		# user:// is a copy in memory of the browser's IndexedDB, and Godot
		# does not reliably copy deletions back before the page goes away.
		# Delete the save records from IndexedDB directly, then reload once
		# the deletion has committed.
		var keys: Array = []
		for e in ["", ".bak1", ".bak2", ".tmp"]:
			keys.append(ProjectSettings.globalize_path(path + e))
		JavaScriptBridge.eval("""(function(keys){
			var done = function(){ location.reload(); };
			try {
				var req = indexedDB.open('/userfs');
				req.onerror = done;
				req.onsuccess = function(){
					try {
						var tx = req.result.transaction('FILE_DATA', 'readwrite');
						var st = tx.objectStore('FILE_DATA');
						keys.forEach(function(k){ st.delete(k); });
						tx.oncomplete = done; tx.onerror = done; tx.onabort = done;
					} catch (e) { done(); }
				};
			} catch (e) { done(); }
		})(%s);""" % JSON.stringify(keys))
	else:
		get_tree().reload_current_scene()

# ---------------------------------------------------------------- effects

func add_beam(a: Vector2, b: Vector2, col: Color, w: float, kind: String, own := false):
	return effects.add_beam(a, b, col, w, kind, own)

func add_shot(d: Dictionary):
	return effects.add_shot(d)

func add_transfer(a: Vector2, b: Vector2):
	return effects.add_transfer(a, b)
func part(p: Vector2, v: Vector2, life: float, col: Color, size := 2.0, kind := 0):
	return effects.part(p, v, life, col, size, kind)

func res_color(t: int) -> Color:
	return effects.res_color(t)

func fx_debris(p: Vector2, dir: Vector2, t: int, n: int):
	return effects.fx_debris(p, dir, t, n)

func fx_spark(p: Vector2, col: Color, power: float):
	return effects.fx_spark(p, col, power)
func fx_explosion(p: Vector2, size: float, t: int, rock := false, seated := false, z := 0.0):
	return effects.fx_explosion(p, size, t, rock, seated, z)

func shake(a: float):
	return effects.shake(a)

func flash(col: Color, a: float):
	return effects.flash(col, a)

func float_text(p: Vector2, text: String, col: Color):
	return effects.float_text(p, text, col)

func on_collect(t: int, n: int, pos: Vector2):
	return effects.on_collect(t, n, pos)

func step_effects(dt: float):
	return effects.step_effects(dt)

func _process(dt: float):
	if S.is_empty():
		return
	dt = minf(dt, 0.1)
	if wfinale != null:
		wfinale.tick(dt)
	if ui and ui.front and ui.front.title_active() and not scenes.in_mode():
		# title screen: the world keeps turning under a slow orbital camera
		input_dir = Vector2.ZERO
		sim_step(dt)
		update_camera(dt, Vector2.ZERO)
		ui.tick(dt)
		audio.tick(dt)
		queue_redraw()
		bg.queue_redraw()
		planet_view.step()
		return
	autosave(dt)
	if paused or (ui and ui.blocking()):
		if ui:
			ui.tick(dt)
		queue_redraw()
		bg.queue_redraw()
		planet_view.step()
		return
	if smoke:
		return
	if scenes.in_mode():
		# a mode scene (interior, surface...) is on screen: the simulation keeps
		# running with the ship parked, unless the mode holds it
		# at 10 steps a second: nothing of space is drawn, so the frame time
		# goes to the scene on screen (the browser build especially)
		if not scenes.sim_held():
			mode_acc += dt
			if mode_acc >= MODE_SIM_STEP:
				input_dir = Vector2.ZERO
				sim_step(minf(mode_acc, 0.25))
				mode_acc = 0.0
		return
	if fps_probe > 0:
		fps_probe += 1
		if fps_probe == 60:
			fps_t0 = Time.get_ticks_usec()
		elif fps_probe == 300:
			print("fps probe: %.2f ms per frame, %d rocks" % [(Time.get_ticks_usec() - fps_t0) / 240000.0, S.worlds[int(S.current)].rocks.size()])
	input_dir = controls.move_vector()
	var aim = not touch and Input.is_action_pressed("fire_pointer") and not ui.mouse_over_ui()
	var aim_at := get_local_mouse_position()
	# a pad's right stick aims and fires like holding the mouse button
	var stick_at = controls.flight_aim_point()
	if stick_at != null and not ui.blocking():
		aim = true
		aim_at = stick_at
	# in a fight the nose follows the pointer or the aim stick (dogfight.gd)
	if stick_at != null:
		dogfight.face_at = stick_at
	elif touch or ui.mouse_over_ui():
		dogfight.face_at = null
	else:
		dogfight.face_at = aim_at
	var trigger = (Input.is_action_pressed("mine") and not controls.typing() and not (controls.device == "pad" and controls.active_surface() != null)) or aim
	if scenes.busy() or entrances.on():
		# mid-jump: the ship coasts while the transition plays
		input_dir = Vector2.ZERO
		trigger = false
		aim = false
	var pt := Time.get_ticks_usec() if perf else 0
	# the galaxy map's own keys (F focuses) must not run the tractor behind it
	var gm = ui.get("galaxy_ctrl")
	var unload: bool = Input.is_action_pressed("unload") and not controls.typing() and not (gm != null and is_instance_valid(gm) and gm.is_visible_in_tree())
	sim_step(dt * mfx.time_scale(dt) * abilities.time_scale(dt) * finale.time_scale(dt) * msiege.time_scale(dt) * entrances.time_scale(), trigger, aim, aim_at, unload)
	if perf: pt = perf.zone("sim_step", pt)
	mfx.step(dt)
	odd.step(dt)
	update_camera(dt, S.velocity * 0.15 + finale.look() + msiege.look() + wfinale.look())
	ui.tick(dt)
	if perf: pt = perf.zone("ui.tick", pt)
	audio.tick(dt)
	if perf: pt = perf.zone("audio.tick", pt)
	queue_redraw()
	bg.queue_redraw()
	planet_view.step()


## True while the title screen is up (world labels stay hidden under it).
func title_up() -> bool:
	return ui != null and ui.front != null and ui.front.title_active()

## Camera follow, zoom easing and the orbital tilt (zooming out past play
## distance eases into an oblique look at the planet and its ring).
func update_camera(dt: float, lead: Vector2):
	var k := 10.0
	if ui and ui.front and ui.front.title_active():
		k = 1.2
	elif cam_ease > 0.0:
		# the swoop down from the title screen's orbital view
		cam_ease -= dt
		k = 2.2
	var led: bool = entrances.leads()      # a big entrance has the camera
	zoom = entrances.zoom(dt) if led else lerpf(zoom, zoom_target * cams.close(dt), minf(1.0, dt * k))
	# orbital view: zooming out past play distance eases the camera into an
	# oblique look at the planet and its ring (the ring plane squashes into an
	# ellipse); play itself always happens top-down
	var tt := clampf((TILT_FROM - zoom) / (TILT_FROM - TILT_FULL), 0.0, 1.0)
	tilt = lerpf(tilt, tt * tt * (3.0 - 2.0 * tt), minf(1.0, dt * 5))
	cams.step(dt, usual_angle())
	scale = Vector2(1.0, tilt_sy())
	var focus: Vector2 = (S.player + lead).lerp(rocks.ring(int(S.current)).c, planet_pull())
	if dev_grinder > 0.0:
		focus = industry.hub_crusher() + Vector2(0, 12)     # dev (--grinder): frame the grinder
	if led:
		focus = entrances.focus(focus)
	if deep.inside():
		zoom_target = deep.zoom_ok(zoom_target)
		focus = deep.focus(focus)
	camera.position = camera.position.lerp(focus, minf(1.0, dt * (entrances.RATE if led and entrances.on() else 6.0)))
	cam_offset = Vector2.from_angle(randf() * TAU) * shake_amt if shake_amt > 0.1 else Vector2.ZERO
	camera.offset = cam_offset
	camera.zoom = Vector2.ONE * zoom

## How far the camera slides from the ship to the planet (0..0.9). The tilt
## comes in from zoom 0.3, but the view stays on your ship until you're
## nearly all the way out (PAN_FROM down to ZOOM_OUT_MAX). The title screen
## keeps its old framing, which follows the tilt.
func planet_pull() -> float:
	if title_up():
		return tilt * 0.9
	var t := clampf((log(PAN_FROM) - log(maxf(zoom, 0.001))) / (log(PAN_FROM) - log(ZOOM_OUT_MAX)), 0.0, 1.0)
	return 0.9 * t * t * (3.0 - 2.0 * t)

## One simulation frame. Input is passed in so tests can drive the ship.
var bot_fire := false
var dev_grinder := 0.0          # dev (--grinder): seconds to the next demo delivery
func sim_step(dt: float, trigger := false, aim := false, mouse := Vector2.ZERO, unload := false):
	time += dt
	S.play_time = float(S.play_time) + dt
	festivals.step(dt)
	broadside.cup.step(dt)
	deep.tick(dt)
	dhunts.look()
	if deep.inside():
		deep.step(dt, trigger or bot_fire)      # a place of its own: nothing else runs (galaxy/deep/)
		return
	beams.clear()
	trigger = trigger or bot_fire
	var wi := int(S.current)
	var w: Dictionary = S.worlds[wi]
	rocks.orbit(w, dt)
	factions.step_world(wi, dt)
	gsim.regen(wi, dt, 2.0)   # belt regrowth, batched (it sums the whole belt)
	rocks.rebuild(wi, true)
	var home: Dictionary = fleet.dropoff(w, S.player)
	# a course to the tracked mission sets the next leg (navigator.gd)
	nav.step(dt)
	if lightspeed.busy():
		input_dir = Vector2.ZERO     # the drive holds the ship on the line while it spools
	if input_dir.length() > 0.1:
		ship.autopilot = false
	if not ship.autopilot:
		ship.cruise_auto = false
	if ship.autopilot and aboard.holding():
		ship.cruise_auto = false
		input_dir = aboard.hold_off()      # enemies close and nobody in the seat: don't fly into them
	elif ship.autopilot:
		# low on fuel, the autopilot heads for the station rather than a depot
		var dock_p: Vector2 = Vector2.ZERO if fuel.frac() < 0.5 else home.p
		if dock_p == Vector2.ZERO and waypoint == null:
			dock_p = exchange.home_point()       # over your own bay
		var dest: Vector2 = dock_p if waypoint == null else waypoint
		# stop short of a solid station rather than ramming it, and steer
		# round rocks on the way (ship.gd)
		var d: float = S.player.distance_to(dest) - ship.standoff(dest)
		# long legs cruise (ship.gd), dropping out with room to slow down
		ship.cruise_auto = d > (1300.0 if ship.cruising() else ship.CRUISE_AUTO_R)
		# very long legs to a waypoint hop at lightspeed (lightspeed.gd)
		lightspeed.autopilot(dest, d)
		input_dir = ship.avoid(S.player.direction_to(dest) * clampf(d / 120.0, 0.0, 1.0), dest) if d > 20.0 else Vector2.ZERO
		ship.step_unstick(dt, input_dir)
		if d <= 20.0:
			ship.autopilot = false
			if waypoint != null and S.player.distance_to(waypoint) - ship.standoff(waypoint) <= 20.0:
				waypoint = null
			exchange.arrived(dest)      # it docks or lands you too
	var down: bool = combat.flag_down()
	# a lightspeed hop moves the ship itself (lightspeed.gd)
	var thrusting: float = 0.0
	if not lightspeed.step(dt):
		thrusting = ship.fly(Vector2.ZERO if down else input_dir, dt)
	# with a hostile in gun range your weapons take over from the mining laser
	var shooting: bool = ship.fire(dt, trigger and not down and not pilot.engaged() and not life.takes() and not drifter.takes() and not gentle.takes(), aim, mouse)
	life.step(dt)
	flutter.step(dt)
	drifter.step(dt)
	gentle.step(dt)
	combat.step_player(wi, dt, trigger)
	var pulling: bool = ship.tractor(dt)
	ship.transfer(dt, unload)
	ship.power(dt, shooting, thrusting, pulling)
	fuel.step(dt)
	rfx.step(dt, fuel.at_station())
	discoveries.step(wi, S.player)
	universe.step(dt)
	traffic.step(dt)
	pilot.step(dt, fuel.at_station())
	damage.step(dt)
	law.step(dt, fuel.at_station())
	contraband.step(dt, fuel.at_station())
	smuggling.step(dt)
	btrade.step(dt)
	drops.step(dt)
	watch.step(dt)
	merchant.step(dt)
	special.step(dt)
	refinery.step(dt)
	plots.step(dt)
	salvage.step(dt, trigger, fuel.at_station(), mouse if aim else null)
	explore.step(dt, fuel.at_station())
	finds.step(dt)
	merc.step(dt)
	outlaws.step(dt)
	laurels.step(dt)
	auctions.step(dt)
	people.step(dt)
	gevents.step(dt)
	legacy.step(dt)
	war.step(dt)
	haul.step(dt, fuel.at_station())
	base.step(dt, unload)
	self.home.step(dt)
	cbay.step(dt)
	flagship.step(dt, unload)
	ownership.step(dt)
	losses.step(dt)
	once.step(dt)
	epod.step_wrecks()
	aboard.step(dt)
	personal.step(dt)
	crafting.step(dt)
	ground.step(dt)
	dilemmas.step()
	runs.step(dt)
	bhunts.step(dt)
	harbour.step(dt)
	line.step(dt)
	museum.step(dt)
	logbook.step(dt)
	dhunts.step(dt)
	haunts.step(dt)
	outposts.step(dt)
	roles.step(dt, fuel.at_station())
	crew.step(dt, fuel.at_station())
	captains.step(dt, fuel.at_station())
	travel_events.step(dt)
	jobs.step(wi, S.player, dt)
	industry.step_dropoff(wi, home)   # stores materials; ore sells only at a station
	rocks.step_ore(w, dt)
	grav_links.clear()
	fleet.step_world(wi, dt, true)
	guards.step(dt)
	combat.step_world(wi, dt, true)
	colonies.step_all(dt)
	endgame.step(wi, dt, S.player)
	industry.step_intake(wi, dt)
	if dev_grinder > 0.0:
		dev_grinder -= dt
		if dev_grinder <= 0.0:
			dev_grinder = 1.6
			var hold: Array = empty_cargo()
			hold[randi() % 6] = 14
			hold[randi() % 6] += 10
			industry.receive(wi, hold, industry.hub_crusher() + Vector2(randf_range(-110, 110), randf_range(-70, 90)), Vector2.ZERO, true)
	# every other world and the galaxy: nearby systems at 4 Hz, distant ones as
	# aggregate economies, and faction strategy (galaxy_sim.gd)
	gsim.step(dt)
	industry.step(dt)
	economy.step(dt)
	diplomacy.step(dt)
	progress.step(dt)
	goals.step(dt)
	accounts.step(dt)
	step_effects(dt)

func _draw():
	if S.is_empty() or camera == null:
		return
	var pt := Time.get_ticks_usec() if perf else 0
	drawer.draw_world(self)
	if perf: perf.zone("draw_world", pt)
	if vworld:
		vworld.redraw()

func _unhandled_input(event):
	if controls.hit(event, "menu"):
		ui.escape()
		return
	if controls.hit(event, "pause"):
		do_action("pause")
		return
	if ui.blocking() or controls.ui_captures(event):
		return
	if controls.hit(event, "quick_menu"):
		controls.open_quick()
		get_viewport().set_input_as_handled()
		return
	for a in ["ult", "use", "return", "autopilot", "assist", "overlay", "ability_1", "ability_2", "ability_3", "ability_4", "ship_roll", "sub_aim", "missile", "flares", "interdict", "haul", "ping", "weapons_free", "missile_cycle", "land", "leave_seat", "lightspeed", "nav"]:
		if controls.hit(event, a):
			if not controls.chord_wait(event, a):
				do_action(a)
			break
	# window keys open the Wristlink hub: handled by src/onfoot/wristlink.gd
	# in every scene (routes.gd ACTIONS)
	if controls.hit(event, "zoom_in"):
		zoom_target = clampf(zoom_target * 1.13, ZOOM_OUT_MAX, 2.4)
	elif controls.hit(event, "zoom_out"):
		zoom_target = clampf(zoom_target / 1.13, ZOOM_OUT_MAX, 2.4)
	elif controls.hit(event, "waypoint"):
		set_waypoint(get_local_mouse_position(), true)

## One flight command by action name (keys, pad buttons and the pad's quick
## menu all come through here).
func do_action(a: String):
	if deep.inside() and a in ["use", "return", "autopilot", "interdict", "haul", "land", "leave_seat", "lightspeed", "nav", "overlay"]:
		return
	match a:
		"pause":
			paused = not paused
			notify("Paused" if paused else "Resumed")
		"use":
			interact.use()
		"return":
			return_home()
		"autopilot":
			ship.autopilot = waypoint != null
		"assist":
			settings.assist = not settings.get("assist", true)
			notify("Flight assist " + ("ON: arcade handling" if settings.assist else "OFF: decoupled, flip the nose and burn to stop"))
			saver.save_settings()
		"overlay":
			overlay = not overlay
		"ability_1", "ability_2", "ability_3", "ability_4":
			abilities.use(int(a.right(1)) - 1)
		"ult":
			ults.use()
		"ship_roll":
			sroll.press()
		"missile":
			pilot.fire_missile()
		"flares":
			pilot.drop_flares()
		"damage_control":
			damage.spread.act()
		"eject":
			damage.spread.eject()
		"sub_aim":
			pilot.cycle_aim()
		"missile_cycle":
			crafting.cycle_missile()
		"interdict":
			merc.interdict()
		"haul":
			haul.tag_near()
		"ping":
			explore.ping()
		"land":
			landing.on_key()
		"leave_seat":
			aboard.leave_seat()
		"lightspeed":
			lightspeed.press()
		"nav":
			nav.press()
		"weapons_free":
			pilot.weapons_free = not pilot.weapons_free
			notify("Weapons free: you can fire on lawful ships (that is a crime)" if pilot.weapons_free else "Weapons safe: hostiles only", Color("#ffb347") if pilot.weapons_free else Color("#8fe07a"))

## `seen`: p was clicked on the flight view itself, not on a map or set by code.
func set_waypoint(p: Vector2, seen := false):
	waypoint = landing.beacons.snap(p, seen) if landing != null else p
	if waypoint == p:
		waypoint = exchange.snap(p)
	ship.autopilot = true
	notify(controls.fill("Waypoint set: autopilot engaged (any thrust cancels, {use} resumes)"))

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if not S.is_empty():
			save_now()

# -------------------------------------------------------------- commands

func buy_upgrade(key: String) -> bool:
	return purchases.buy_upgrade(key)
const UPGRADE_MATS := [[], [], ["Iron", 8], ["Iron", 14], ["Refined iron", 4], ["Refined iron", 8], ["Steel", 3], ["Steel", 6],
	["Titanium alloy", 4], ["Titanium alloy", 8], ["Cobalt", 12], ["Electronics", 4], ["Iridium", 6], ["Superconductor", 2], ["Void matter", 6]]

func upgrade_mats(lvl: int) -> Dictionary:
	return purchases.upgrade_mats(lvl)

func unit_discount(kind: int) -> float:
	return purchases.unit_discount(kind)

func unit_cost(kind: int) -> int:
	return purchases.unit_cost(kind)

func unit_lock(kind: int) -> String:
	return purchases.unit_lock(kind)

func buy_unit(kind: int, fleet_i := 0) -> bool:
	return purchases.buy_unit(kind, fleet_i)

func hull_cost(i: int) -> float:
	return purchases.hull_cost(i)

func hull_lock(i: int) -> String:
	return purchases.hull_lock(i)

func select_hull(i: int) -> bool:
	return purchases.select_hull(i)

func equip_lock(slot: String, i: int) -> String:
	return purchases.equip_lock(slot, i)

func equip(slot: String, i: int) -> bool:
	return purchases.equip(slot, i)
func rebuild_companions():
	return purchases.rebuild_companions()

func save_loadout(slot: int, name: String):
	return purchases.save_loadout(slot, name)

func apply_loadout(slot: int) -> String:
	return purchases.apply_loadout(slot)

## Planet landings (v0.29): the landing module calls this once the descent
## has set you down. Opens the site on foot (src/planets/surface.gd) with
## your ship on pad `pad` (1-based as the tower calls it; 0 = any that fits).
func surface_enter(site_key: String, pad: int, more := {}) -> bool:
	return sites.enter(site_key, pad, more)

## The Ship Sales Hall (src/stations/sales_hall.gd): from a docked station
## it replaces the concourse; anywhere else it opens as a scene mode.
func sales_hall_enter() -> bool:
	# load(), not preload(): the hall's scripts compile on the first visit
	# instead of at every start-up
	return load("res://src/stations/sales_hall.gd").enter(self)

## v0.77: walk from a capital city's showroom into the Sales Hall; its lift
## brings you back to the showroom.
func sales_hall_enter_city(site_key: String, pad: int) -> bool:
	return load("res://src/stations/sales_hall.gd").enter(self, {"from_city": {"site_key": site_key, "pad": pad}})

## A ship auction (src/stations/auction_house.gd), "round" or "drop": in place of
## the station you are docked at.
func auction_enter(house: String) -> bool:
	return load("res://src/stations/sales_hall.gd").enter(self, {"house": house, "title": str(auctions.HOUSES[house].name).to_upper()})

func relocate_cost(wi: int) -> float:
	return purchases.relocate_cost(wi)

func ring_turn_minutes(wi: int) -> float:
	return purchases.ring_turn_minutes(wi)

func relocate_station() -> bool:
	return purchases.relocate_station()

func travel(i: int) -> bool:
	if not progress.planet_open(i) or i == int(S.current):
		return false
	rocks.ensure(i)
	var w := world()
	var companions: Array = []
	for u in w.units.duplicate():
		if u.get("companion", false):
			fleet.claim(int(S.current), u, -1)
			w.units.erase(u)
			u.p = Vector2.ZERO
			u.tid = -1
			u.state = "idle"
			companions.append(u)
	industry.flush_intake(int(S.current))
	S.current = i
	if i < db.home_planets:
		S.unlocked = maxi(int(S.unlocked), i + 1)   # how far into the cluster you have flown
	world().units.append_array(companions)
	S.player = Vector2.ZERO
	S.velocity = Vector2.ZERO
	camera.position = S.player
	waypoint = null
	parts.clear()
	shots.clear()
	rocks.rebuild(i)
	ship.compute()
	bg.set_planet(i)
	galaxy.arrive(db.system_of(i))
	audio.play("warp", Vector2.ZERO)
	notify("Arrived at " + db.planets[i].name + " (" + db.systems[db.system_of(i)].name + ")", Color("#9fe8ff"))
	gates.arrived(i)   # out of a jump gate, or at a gate's approach (gates.gd)
	return true
