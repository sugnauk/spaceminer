extends Node2D
## Beltbreaker main node: owns the save state (S), runs the simulation loop and
## exposes helpers and player commands to the modules in res://src.

const DB = preload("res://src/db.gd")
const Rocks = preload("res://src/rocks.gd")
const Ship = preload("res://src/ship.gd")
const Fleet = preload("res://src/fleet.gd")
const Fuel = preload("res://src/fuel.gd")
const Claims = preload("res://src/claims.gd")
const Factions = preload("res://src/factions.gd")
const Combat = preload("res://src/combat.gd")
const CombatView = preload("res://src/combat_view.gd")
const Galaxy = preload("res://src/galaxy.gd")
const Discoveries = preload("res://src/discoveries.gd")
const Jobs = preload("res://src/jobs.gd")
const GalaxySim = preload("res://src/galaxy_sim.gd")
const Scenes = preload("res://src/scenes.gd")
const Colonies = preload("res://src/colonies.gd")
const Endgame = preload("res://src/endgame.gd")
const Diplomacy = preload("res://src/diplomacy.gd")
const Trade = preload("res://src/trade.gd")
const FTech = preload("res://src/ftech.gd")
const Industry = preload("res://src/industry.gd")
const Economy = preload("res://src/economy.gd")
const Progress = preload("res://src/progress.gd")
const Goals = preload("res://src/goals.gd")
const RewardLayer = preload("res://src/reward_layer.gd")
const Saver = preload("res://src/save.gd")
const Drawer = preload("res://src/draw.gd")
const Background = preload("res://src/background.gd")
const PlanetView = preload("res://src/planet_view.gd")
const Audio = preload("res://src/audio.gd")
const UI = preload("res://src/ui.gd")
const Tests = preload("res://src/tests.gd")
const RaceSim = preload("res://src/race_sim.gd")
const RaceEntry = preload("res://src/race_entry.gd")

const BuildInfo = preload("res://src/build_info.gd")
const Bus = preload("res://src/bus.gd")
const Stores = preload("res://src/stores.gd")
const Universe = preload("res://src/universe.gd")
const Pilot = preload("res://src/pilot.gd")
const Law = preload("res://src/law.gd")
const Contraband = preload("res://src/contraband.gd")
const Merchant = preload("res://src/merchant.gd")
const Plots = preload("res://src/plots.gd")
const Salvage = preload("res://src/salvage.gd")
const Explore = preload("res://src/explore.gd")
const Merc = preload("res://src/merc.gd")
const Base = preload("res://src/base.gd")
const Personal = preload("res://src/personal.gd")
const Ground = preload("res://src/ground.gd")

## "v0.5.0 • build 1a2b3c4 (2026-12-11)", so a player can tell which deploy they have.
func version_label() -> String:
	var v := "v" + str(ProjectSettings.get_setting("application/config/version", "0"))
	if BuildInfo.COMMIT == "dev":
		return v + " • dev build"
	return v + " • build " + BuildInfo.COMMIT + (" (" + BuildInfo.DATE + ")" if BuildInfo.DATE != "" else "")

var db
var bus                     # event bus between systems (src/bus.gd)
var stores                  # the rework's save sections (src/stores.gd)
var universe                # security, orbital sites, stations, drive (src/universe.gd)
var pilot
var law
var contraband
var merchant
var plots
var salvage
var explore
var merc
var base
var personal
var ground
var rocks
var ship
var fleet
var fuel
var industry
var economy
var progress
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
var jobs                    # job board: hauling, bounty and salvage jobs
var galaxy                  # procedural galaxy: fog, permits, routes, ownership
var gsim                    # simulation service: active / nearby / distant levels
var galaxy_sim              # same object as gsim (name other stages use)
var scenes                  # view switching and jump transitions
var loader                  # background loading and warm-up (src/loader.gd)
var render_scale            # web: canvas resolution cap (src/render_scale.gd)
var loading                 # animated start-up screen while the loader works
const MODE_SIM_STEP := 0.1  # simulation step while a mode scene covers space
var mode_acc := 0.0
var colonies
var endgame
var diplomacy
var trade
var ftech
var audio
var ui
var bg
var planet_view
## Voxel presentation (voxel models lit in real time, asteroids carved voxel
## by voxel). Visual only: the simulation and saves are identical either way.
## Off with the "graphics" setting = "classic" or the --classic flag.
var voxel := true
var vworld                  # VoxelWorld when voxel is on
var mfx                     # mining laser heads, beam heat and fracture punch (mining_fx.gd)
var exchange                # trade exchanges: docking and the walkable interior
var S: Dictionary = {}
var settings: Dictionary = {}
var rt: Array = []
var time := 0.0
var camera: Camera2D
const PLAY_ZOOM := 0.85
const TITLE_ZOOM := 0.2
var cam_ease := 0.0
var zoom := 0.85
var perf = null            # dev: --profile frame-time profiler (src/perf.gd)
var fps_probe := 0          # dev: --fps prints the average frame time
var fps_t0 := 0
var zoom_target := 0.85
var paused := false
var overlay := false
var smoke := false
var slow_acc := 0.0
var save_t := 0.0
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

## The voxel look keeps the camera angled in play, linked to zoom: about 40
## degrees from straight down at the default zoom, up to 55 zoomed in for
## close-ups, down to 20 zoomed out to manage fleets; zooming out further
## blends into the orbital view. The world is squashed vertically by the cos.
func play_angle() -> float:
	if not voxel:
		return 0.0
	var lz := log(maxf(zoom, 0.01))
	if zoom >= 0.85:
		return lerpf(40.0, 55.0, clampf((lz - log(0.85)) / (log(2.5) - log(0.85)), 0.0, 1.0))
	return lerpf(20.0, 40.0, clampf((lz - log(0.35)) / (log(0.85) - log(0.35)), 0.0, 1.0))

## Vertical squash of the world: the single source of truth for the camera
## angle (planet, ring and voxel shaders all read it).
func tilt_sy() -> float:
	return lerpf(cos(deg_to_rad(play_angle())), TILT_K, tilt)      # [unit position, ore] pairs pulled by vehicle gravity beams this step
var rings: Array = []
var shake_amt := 0.0
var flash_col := Color(0, 0, 0, 0)
var cam_offset := Vector2.ZERO

const ACTIONS := {
	"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN], "move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
	"mine": [KEY_SPACE], "boost": [KEY_SHIFT], "return": [KEY_R], "unload": [KEY_F], "autopilot": [KEY_Q],
	"assist": [KEY_V], "overlay": [KEY_O], "pause": [KEY_P], "menu": [KEY_ESCAPE],
	"win_upgrades": [KEY_U], "win_shipyard": [KEY_B], "win_fleet": [KEY_N], "win_industry": [KEY_I],
	"win_research": [KEY_T], "win_market": [KEY_K], "win_galaxy": [KEY_G, KEY_M], "win_factions": [KEY_H], "win_military": [KEY_J], "win_colonies": [KEY_C], "win_goals": [KEY_Y], "win_racing": [KEY_L], "win_craft": [KEY_X], "win_jobs": [KEY_Z], "command": [KEY_E],
	"pip_wep": [KEY_1], "pip_shd": [KEY_2], "pip_eng": [KEY_3], "pip_reset": [KEY_4], "missile": [KEY_5], "flares": [KEY_6], "weapons_free": [KEY_7], "ping": [KEY_8], "interdict": [KEY_9],
}
const ACTION_NAMES := {
	"move_up": "Thrust up", "move_down": "Thrust down", "move_left": "Thrust left", "move_right": "Thrust right",
	"mine": "Mine (auto-target)", "boost": "Afterburner", "return": "Return to drop-off", "unload": "Unload to transport",
	"autopilot": "Autopilot to waypoint", "assist": "Toggle flight assist", "overlay": "Logistics overlay", "pause": "Pause",
	"menu": "Menu / close", "win_upgrades": "Upgrades", "win_shipyard": "Shipyard", "win_fleet": "Fleet command",
	"win_industry": "Industry", "win_research": "Research", "win_market": "Exchange (buyer's guide, market)", "win_galaxy": "Galaxy map", "win_factions": "Factions", "win_military": "Military", "win_colonies": "Colonies", "win_goals": "Goals and victory", "win_racing": "Drone racing", "win_craft": "Crafting bench", "win_jobs": "Missions", "command": "Command (last window)",
	"pip_wep": "Power to weapons", "pip_shd": "Power to shields", "pip_eng": "Power to engines", "pip_reset": "Balance power", "missile": "Fire missile (needs lock)", "flares": "Drop flares", "weapons_free": "Weapons free (fire on anyone)", "ping": "Scanner ping", "interdict": "Interdict a trader",
}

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
		perf = preload("res://src/perf.gd").new(self, pargs[pi_ + 1])
	fit_window()
	db = DB.new()
	pmark("content db")
	bus = Bus.new()
	add_child(bus)
	stores = Stores.new(self)
	rocks = Rocks.new(self)
	ship = Ship.new(self)
	mfx = preload("res://src/mining_fx.gd").new(self)
	fleet = Fleet.new(self)
	fuel = Fuel.new(self)
	claims = Claims.new(self)
	factions = Factions.new(self)
	combat = Combat.new(self)
	colonies = Colonies.new(self)
	endgame = Endgame.new(self)
	combat_view = CombatView.new(self)
	diplomacy = Diplomacy.new(self)
	trade = Trade.new(self)
	ftech = FTech.new(self)
	galaxy = Galaxy.new(self)
	universe = Universe.new(self)
	stores.register(universe)
	pilot = Pilot.new(self)
	stores.register(pilot)
	pilot.connect_bus()
	law = Law.new(self)
	stores.register(law)
	law.connect_bus()
	contraband = Contraband.new(self)
	stores.register(contraband)
	contraband.connect_bus()
	merchant = Merchant.new(self)
	stores.register(merchant)
	merchant.connect_bus()
	plots = Plots.new(self)
	stores.register(plots)
	salvage = Salvage.new(self)
	stores.register(salvage)
	explore = Explore.new(self)
	stores.register(explore)
	merc = Merc.new(self)
	stores.register(merc)
	merc.connect_bus()
	base = Base.new(self)
	stores.register(base)
	personal = Personal.new(self)
	stores.register(personal)
	ground = Ground.new(self)
	stores.register(ground)
	discoveries = Discoveries.new(self)
	jobs = Jobs.new(self)
	gsim = GalaxySim.new(self)
	galaxy_sim = gsim
	industry = Industry.new(self)
	industry.animate = not smoke
	economy = Economy.new(self)
	progress = Progress.new(self)
	goals = Goals.new(self)
	saver = Saver.new(self)
	drawer = Drawer.new(self)
	pmark("systems")
	settings = saver.load_settings() if not smoke else saver.load_settings().duplicate()
	voxel = str(settings.get("graphics", "voxel")) != "classic" and not "--classic" in OS.get_cmdline_user_args() and not smoke
	touch = detect_touch() and not smoke
	setup_input()
	audio = Audio.new(self)
	add_child(audio)
	pmark("audio")
	S = new_state(true)
	pmark("new state")
	var report := {}
	var loaded := false
	if not smoke and saver.load_game():
		loaded = true
		var elapsed := Time.get_unix_time_from_system() - float(S.get("time_saved", 0.0))
		if elapsed > 60.0 and float(S.get("time_saved", 0.0)) > 0.0:
			rebuild_all()
			report = saver.offline(elapsed)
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
		vworld = preload("res://src/voxel_world.gd").new(self)
		vworld.attach(self)
		pmark("voxel world")
	exchange = preload("res://src/exchange_dock.gd").new(self)
	add_child(exchange)
	pmark("exchange")
	var layer := CanvasLayer.new()
	layer.layer = -10
	add_child(layer)
	bg = Background.new(self)
	layer.add_child(bg)
	pmark("background")
	ui = UI.new(self)
	add_child(ui)
	pmark("ui")
	goals_ui = preload("res://src/ui_craft.gd").new(self)
	career_ui = preload("res://src/ui_career.gd").new(self)
	rewards = RewardLayer.new(self)
	add_child(rewards)
	scenes = Scenes.new(self)
	add_child(scenes)
	pmark("scenes")
	loader = preload("res://src/loader.gd").new(self)
	add_child(loader)
	render_scale = preload("res://src/render_scale.gd").new(self)
	add_child(render_scale)
	if vworld and not smoke:
		# stream the first planet's art and compile shaders behind an animated
		# screen instead of stalling the first frames of play
		loader.warm_shaders()
		loader.prepare_planet(int(S.current), S.player)
		if not "--no-loading" in OS.get_cmdline_user_args():
			loading = preload("res://src/loading_screen.gd").new(self)
			add_child(loading)
	pmark("loader")
	fit_window()
	apply_settings()
	var begin := func():
		if not report.is_empty():
			ui.show_offline(report)
		var dev_flags: bool = not OS.get_cmdline_user_args().is_empty() and not "--title" in OS.get_cmdline_user_args()
		if not loaded and not smoke and not base.chosen() and not dev_flags:
			ui.choose_base()
		if not smoke:
			ui.notify(("Welcome back to Beltbreaker " if loaded else "Welcome to Beltbreaker ") + version_label(), UI.C_ACC, 15.0)
	# title screen at launch (dev flags skip it unless --title is given)
	var uargs := OS.get_cmdline_user_args()
	if not smoke and (uargs.is_empty() or "--title" in uargs):
		zoom = TITLE_ZOOM
		zoom_target = TITLE_ZOOM
		ui.front.show_title(func():
			zoom_target = PLAY_ZOOM
			cam_ease = 2.0
			begin.call())
	else:
		begin.call()
	var args := OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == "--zoom":
			zoom = float(args[i + 1])
			zoom_target = zoom
	for i in range(args.size()):
		if args[i] == "--craft-demo":
			# dev: a stocked bench for screenshots (-- --demo --craft-demo [--bench KEY] [--card level|tier])
			for k in range(db.res_count):
				if not db.is_money(k):
					S.stock[k] = 0 if db.tier(k) >= 4 else (60 if db.tier(k) <= 2 else 14)
					if db.tier(k) <= 3:
						S.discovered[str(k)] = true
			for t in ["steel", "refining", "electronics"]:
				S.research[t] = true
			goals.state().tiers = {"1": true, "2": true, "3": true}
			for c in db.data.RECIPES:
				goals.state().seen[c.key] = true
			goals.cards.clear()
		if args[i] == "--no-cards":
			goals.cards.clear()
			goals.toasts.clear()
		if args[i] == "--bench" and i + 1 < args.size():
			rewards.open_bench.call_deferred(args[i + 1])
		if args[i] == "--card" and i + 1 < args.size():
			if args[i + 1] == "level":
				goals.add_xp(goals.xp_need(int(goals.state().level)) - float(goals.state().xp) + 5.0)
			else:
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
			cc.jobs = (colonies.DEFAULT_JOBS[args[i + 1]] as Array).duplicate()
			cc.pop = 2000.0
			cc.pop = 3000.0
		if args[i] == "--battle":
			# dev: a shipyard building a destroyer and a fight near the station, for renders
			var bw := int(S.current)
			if combat.shipyard(bw).is_empty():
				world().structures.append({"key": "shipyard", "p": Vector2(-260, -120), "recipe": "auto", "prog": 0.0, "busy": "", "status": "idle", "built": 0.0})
			combat.navy().queue.append({"cls": "destroyer", "wi": bw, "prog": 0.55, "fleet": 0})
			combat.navy().fleets[0].doctrine = "aggressive"
			var mine := ["gunship", "frigate", "destroyer", "fighter", "fighter", "corvette", "cruiser"]
			var theirs := ["fighter", "corvette", "destroyer", "fighter", "corvette", "cruiser"]
			for k in range(mine.size()):
				combat.spawn(bw, "you", mine[k], Vector2(120 + k * 40, 200 + (k % 3) * 35))
			for k in range(theirs.size()):
				var e: Dictionary = combat.spawn(bw, "vharr", theirs[k], Vector2(160 + k * 45, 330 + (k % 2) * 40))
				e.raid = true
			world().wrecks = [{"p": Vector2(-120, 260), "fac": "vharr", "cls": "corvette", "t": 0.0}]
		if args[i] == "--claims":
			# dev: two extra claimed sectors and an outpost, for renders
			var c0 := float(S.credits)
			S.credits = 1e9
			claims.claim(int(S.current), 2)
			claims.claim(int(S.current), 3)
			claims.build_outpost(int(S.current), 2)
			S.credits = c0
		if args[i] == "--diplo-demo":
			diplomacy.dev_demo()
		if args[i] == "--fac-page" and i + 1 < args.size():
			ui.dip_page(args[i + 1])
		if args[i] == "--race":
			# dev: own a racing drone and launch straight into a race
			RaceSim.career(S).drones = maxi(1, int(RaceSim.career(S).drones))
			S.credits = maxf(float(S.credits), 5000.0)
			(func(): RaceEntry.start(self)).call_deferred()
		if args[i] == "--fps":
			fps_probe = 1
		if args[i] == "--overlay":
			overlay = true
		if args[i] == "--planet" and i + 1 < args.size():
			# dev: jump straight to planet N (ignores unlocks) for renders
			var pi := int(args[i + 1])
			S.unlocked = maxi(int(S.unlocked), pi + 1)
			S.permits[str(db.system_of(pi))] = true
			travel(pi)
		if args[i] == "--settle":
			# dev: a grown station ring on the current planet, for renders
			var sw: Dictionary = world()
			for k in ["power", "lab", "factory", "terminal", "depot", "dronefab", "power", "lab", "factory", "terminal"]:
				sw.structures.append({"key": k, "p": industry.place(sw, db.struct_by_key[k], int(S.current)), "recipe": "auto", "prog": 0.0, "busy": "", "status": "working", "built": 0.0})
		if args[i] == "--hangar":
			# dev: docked in a station hangar straight away, for renders
			exchange._swap.call_deferred(exchange.HANGAR, {"bay": 1, "label": "KEPLER REACH EXCHANGE", "wi": int(S.current)})
		if args[i] == "--exchange":
			# dev: dock at the exchange straight away, for renders
			exchange.dock()
		if args[i] == "--concourse":
			# dev: straight onto the high street, for renders
			exchange._swap.call_deferred(exchange.SCENE, {"label": "KEPLER REACH EXCHANGE", "wi": int(S.current)})
		if args[i] == "--derelict":
			# dev: straight into an on-foot site, for renders
			var gm: Dictionary = ground.make_offer(false)
			gm.wi = int(S.current)
			ground.st().active = gm
			ground.board.call_deferred()
		if args[i] == "--megas":
			# dev: every megastructure on this planet, part-built, for renders
			var st := {"orbital_shipyard": [4, 0.0], "refinery_complex": [2, 0.6], "logistics_gate": [1, 0.5], "industrial_ring": [1, 0.4]}
			for k in st:
				S.mega[k] = {"planet": int(S.current), "stage": st[k][0], "progress": st[k][1], "funded": st[k][1] > 0.0}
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
				S.player = exchange.entry_of(exchange.spots(int(S.current))[0]) + Vector2(0, 40)
				camera.position = S.player
			if args[i + 1] == "hub":
				S.player = Vector2(0, 180)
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
			S.player = industry.HUB_CRUSHER + Vector2(-200, 40)
			camera.position = S.player
			var wr: Dictionary = world()
			wr.rocks = wr.rocks.filter(func(r): return r.p.distance_to(industry.HUB_CRUSHER) > 120.0 + float(r.size))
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
		if args[i] == "--write-save" and i + 1 < args.size():
			# dev: run a few seconds, write the save to a path and quit
			# (makes the fixture saves in tests/fixtures/)
			var out: String = args[i + 1]
			get_tree().create_timer(4.0).timeout.connect(func():
				saver.save(out)
				print("save written: ", out)
				get_tree().quit())
		if args[i] == "--shot" and i + 1 < args.size():
			add_child(preload("res://src/shot.gd").new(self, args[i + 1]))
		if args[i] == "--away" and i + 1 < args.size():
			# dev: simulate hours offline and show the report
			ui.show_offline(saver.offline(float(args[i + 1]) * 3600.0))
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
		var t = Tests.new(self)
		t.run()

## Developer showcase (--demo): a running mid-game operation for screenshots.
func pmark(label: String):
	if perf:
		perf.mark(label)

func demo():
	S.credits = 250000.0
	S.rp = 4000.0
	S.blueprints = 6
	for i in range(db.res_count):
		S.stock[i] = 40
	S.hull_owned = [0, 2, 9]
	S.hull_id = 9
	S.equipment.weapon = 1
	S.upgrades.laser = 4
	var w: Dictionary = world()
	for k in ["refinery", "power", "lab", "depot", "factory", "dronefab"]:
		var def: Dictionary = db.struct_by_key[k]
		if def.has("research"):
			S.research[def.research] = true
		industry.build(k, 0)
	S.research["refining"] = true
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
	if k >= 1:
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
	galaxy.state()
	for wi in range(S.worlds.size()):
		rocks.rebuild(wi)
	industry.refresh_needed()

func new_state(gen: bool) -> Dictionary:
	var s := {
		"version": 4, "time_saved": 0.0, "play_time": 0.0, "credits": 0.0, "earned": 0.0, "rp": 0.0, "blueprints": 0,
		"uniques": {}, "current": 0, "unlocked": 1, "permits": {}, "worlds": [], "stock": empty_cargo(), "policy": [],
		"upgrades": {}, "equipment": {}, "owned": {}, "research": {}, "hull_owned": [0], "hull_id": 0, "loadouts": [],
		"mastery": {}, "player": Vector2.ZERO, "velocity": Vector2.ZERO, "facing": 0.0, "cargo": empty_cargo(),
		"energy": 60.0, "heat": 0.0, "fuel": -1.0, "market": {"mult": [], "sold": [], "events": [], "t": 60.0},
		"rep": {}, "standing": {}, "gifts": {}, "fac_econ": {}, "contracts": {"offers": [], "active": [], "done": 0, "next": 1, "refresh": 20.0}, "mega": {},
		"fleets": [{"name": "Alpha fleet", "sector": -1, "behavior": "balanced", "pref": -1}],
		"achievements": {}, "tutorial": 0, "discovered": {}, "next_uid": 1,
		"galaxy": {"seed": db.DEFAULT_GALAXY_SEED, "size": db.GALAXY_SYSTEMS},
		"stats": {"mined": 0, "sold": 0, "rocks": 0, "formations": 0, "transferred": 0, "refined": 0, "manufactured": 0, "contracts": 0, "rescues": 0},
	}
	for i in range(db.res_count):
		s.policy.append("auto")
		s.market.mult.append(1.0)
		s.market.sold.append(0.0)
	for u in db.data.UP:
		s.upgrades[u.key] = 0
	for slot in db.slots:
		s.equipment[slot] = 0
		s.owned[slot] = [0]
	for i in range(4):
		s.loadouts.append({})
	if stores != null:
		stores.fill_new(s)
		# the rework opens the whole home cluster from the start
		universe.open_home(s)
	if gen:
		# a new game gets its own galaxy (tests keep the default seed)
		if not smoke:
			s.galaxy.seed = randi() % 1000000000
		s.galaxy.size = galaxy_size_arg()
		db.build_galaxy(int(s.galaxy.seed), int(s.galaxy.size))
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
	for a in ACTIONS:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		InputMap.action_erase_events(a)
		var keys: Array = ACTIONS[a]
		var bound = settings.get("binds", {}).get(a, null)
		if bound != null:
			keys = [int(bound)]
		for k in keys:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)

func rebind(action: String, keycode: int):
	settings.binds[action] = keycode
	setup_input()
	saver.save_settings()

func apply_settings():
	if ui:
		ui.apply_scale(float(settings.get("ui_scale", 1.0)))
	audio.apply_volumes()

## Test helpers
func procgen_size(size: float) -> int:
	return drawer.P.size_class(size)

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

func has_tech(k: String) -> bool:
	return S.research.get(k, false)

## Bonus from integrated foreign technology (0 when none).
func fmod(k: String) -> float:
	return ftech.mod(k) if ftech != null and not S.is_empty() else 0.0

func mega_done(k: String) -> bool:
	var m: Dictionary = S.mega.get(k, {})
	return not m.is_empty() and int(m.stage) >= db.mega_by_key[k].stages.size()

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

func royalty() -> float:
	var n := 0.0
	for i in range(S.worlds.size()):
		if S.worlds[i].done:
			var r := 2.0 * pow(db.rank(i) + 1.0, 2)
			var ring: Dictionary = S.mega.get("industrial_ring", {})
			if not ring.is_empty() and int(ring.planet) == i and mega_done("industrial_ring"):
				r *= 3.0
			n += r
	return n

func notify(text: String, col := Color("#a7e2d6")):
	if ui:
		ui.notify(text, col)

func save_now():
	if not smoke and not resetting:
		saver.save()

var resetting := false

## Erase the save (main file, backups and any half-written temp file) and
## restart into a fresh game. Settings and key bindings are kept.
func reset_progress():
	resetting = true
	paused = true
	var path: String = saver.PATH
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
	if beams.size() < 600:
		beams.append([a, b, col, w, kind, own])

func add_shot(d: Dictionary):
	if shots.size() < 300:
		d["life"] = 2.0
		shots.append(d)

func add_transfer(a: Vector2, b: Vector2):
	if transfers.size() < 200:
		transfers.append([a, b, 0.25])

## Particle kinds: 0 chip (square), 1 spark (glowing streak along its
## velocity), 2 smoke (soft puff that swells and fades), 3 ember (glowing dot).
func part(p: Vector2, v: Vector2, life: float, col: Color, size := 2.0, kind := 0):
	if settings.get("motion", false) and randf() < 0.6:
		return
	var d := {"p": p, "v": v, "life": life, "max": life, "col": col, "s": size, "k": kind}
	if parts.size() < 1400:
		parts.append(d)
	else:
		parts[part_i] = d
		part_i = (part_i + 1) % parts.size()

func res_color(t: int) -> Color:
	return Color(db.res(t).color) if t >= 0 else Color("#9fe8ff")

func fx_debris(p: Vector2, dir: Vector2, t: int, n: int):
	for i in range(n):
		part(p, dir.rotated(randf_range(-0.8, 0.8)) * randf_range(30, 110), randf_range(0.3, 0.9), res_color(t).darkened(randf() * 0.4), randf_range(1.5, 3.0))
	# a little rock dust with every chip
	if randf() < 0.5:
		part(p, dir * randf_range(8, 20), randf_range(0.5, 0.9), Color("#8a8590"), 3.0, 2)

func fx_spark(p: Vector2, col: Color, power: float):
	var n := clampi(int(log(power + 1.0)), 1, 2)
	for i in range(n):
		part(p, Vector2.from_angle(randf() * TAU) * randf_range(50, 160), randf_range(0.08, 0.22), col.lightened(0.5), 1.2, 1)
	# molten glow where the beam bites
	if randf() < 0.2:
		part(p, Vector2.ZERO, 0.15, col.lightened(0.3), 3.5, 3)

## Rocks (rock = true) burst smaller: the voxel layer throws real cubes for
## them, so the 2D chips, smoke and rings stay light and don't hide the view.
func fx_explosion(p: Vector2, size: float, t: int, rock := false):
	var k := 0.5 if rock else 1.0
	var n := clampi(int(size * 0.8 * k), 4, 50)
	for i in range(n):
		part(p + Vector2.from_angle(randf() * TAU) * randf() * size * 0.5, Vector2.from_angle(randf() * TAU) * randf_range(20, 40 + size * 3), randf_range(0.3, 1.0), res_color(t) if randf() < 0.6 else Color("#6d6873"), randf_range(2.0, 4.0))
	# hot sparks flung outwards
	for i in range(clampi(int(size * 0.3 * k), 2, 16)):
		part(p, Vector2.from_angle(randf() * TAU) * randf_range(120, 200 + size * 4), randf_range(0.2, 0.5), Color("#ffd58a"), 2.0, 1)
	# smoke that lingers after the flash
	for i in range(clampi(int(size * 0.15 * k), 1, 8)):
		part(p + Vector2.from_angle(randf() * TAU) * randf() * size * 0.4, Vector2.from_angle(randf() * TAU) * randf_range(6, 18), randf_range(0.8, 1.6), Color("#55505c"), size * randf_range(0.25, 0.45) * (0.7 if rock else 1.0), 2)
	# fireball core, then the shockwave
	rings.append({"p": p, "r": size * 0.2, "max": size * (0.55 if rock else 0.9), "life": 0.28, "col": Color("#ffb347"), "fill": true})
	rings.append({"p": p, "r": size * 0.4, "max": size * (1.2 if rock else 1.8), "life": 0.45 if not rock else 0.35, "col": Color("#fff2c8")})

func shake(a: float):
	shake_amt = minf(18.0, shake_amt + a * float(settings.get("shake", 1.0)) * (0.3 if settings.get("motion", false) else 1.0))

func flash(col: Color, a: float):
	if settings.get("flash", true):
		flash_col = Color(col, a)

func float_text(p: Vector2, text: String, col: Color):
	if floats.size() < 60:
		floats.append({"p": p, "text": text, "col": col, "life": 1.4})

func on_collect(t: int, n: int, pos: Vector2):
	S.stats.mined = int(S.stats.get("mined", 0)) + n
	progress.collected(t, n, pos)
	var r: int = db.rarity(t)
	if db.is_money(t):
		# money ores read as cash; crafting ores keep their material colour
		float_text(pos + Vector2(randf_range(-10, 10), -24), "+" + str(n) + " " + db.res(t).name + "  $", Color("#ffd27a"))
	else:
		float_text(pos + Vector2(randf_range(-10, 10), -24), "+" + str(n) + " " + db.res(t).name, db.rarity_color(r) if r >= 1 else res_color(t))
	audio.play("collect", pos, -10.0 + r * 2.0)
	industry.flow_of(int(S.current)).mined = float(industry.flow_of(int(S.current)).mined) + n

func step_effects(dt: float):
	var wi := int(S.current)
	for s in shots.duplicate():
		var t: Dictionary = rocks.by_id(wi, int(s.t))
		s.life = float(s.life) - dt
		if s.has("stuck"):
			s.fuse = float(s.fuse) - dt
			if not t.is_empty():
				s.p = t.p + s.off
			if float(s.fuse) <= 0.0:
				shots.erase(s)
				var n := 0
				for r in rocks.query(wi, s.p, 95.0):
					var f := 1.0 - minf(1.0, s.p.distance_to(r.p) / (95.0 + float(r.size)))
					rocks.damage(wi, r, float(s.dmg) * (0.4 + f), s.p, true, int(s.flags), true)
					n += 1
				fx_explosion(s.p, 40.0, -1)
				shake(3.0)
				audio.play("explode", s.p)
			continue
		if t.is_empty() or float(s.life) <= 0.0:
			shots.erase(s)
			continue
		var to: Vector2 = t.p - s.p
		var step := float(s.speed) * dt
		if to.length() <= step + float(t.size) * 0.8:
			if s.kind == "charge":
				s.stuck = true
				s.fuse = 0.8
				s.off = (s.p - t.p).limit_length(float(t.size) * 0.85)
				audio.play("clamp", s.p, -8.0)
			else:
				shots.erase(s)
				rocks.damage(wi, t, float(s.dmg), s.p, true, int(s.flags), true)
				fx_spark(s.p, s.col, float(s.dmg) * (3.0 if s.get("crit", false) else 1.0))
				if s.get("crit", false):
					float_text(s.p, "CRIT", Color("#fff2c8"))
		else:
			s.p = s.p + to.normalized() * step
	for i in range(parts.size() - 1, -1, -1):
		var p: Dictionary = parts[i]
		p.life = float(p.life) - dt
		if float(p.life) <= 0:
			parts.remove_at(i)
			continue
		p.p = p.p + p.v * dt
		p.v = p.v * exp(-1.5 * dt)
	part_i = 0
	for f in floats.duplicate():
		f.life = float(f.life) - dt
		f.p = f.p + Vector2(0, -26 * dt)
		if float(f.life) <= 0:
			floats.erase(f)
	for t in transfers.duplicate():
		t[2] = float(t[2]) - dt
		if float(t[2]) <= 0:
			transfers.erase(t)
	for r in rings.duplicate():
		r.life = float(r.life) - dt
		r.r = lerpf(float(r.r), float(r.max), minf(1.0, dt * 8))
		if float(r.life) <= 0:
			rings.erase(r)
	shake_amt = maxf(0.0, shake_amt - dt * 30.0)
	flash_col.a = maxf(0.0, flash_col.a - dt * 1.5)

# ------------------------------------------------------------- main loop

func _process(dt: float):
	if S.is_empty():
		return
	dt = minf(dt, 0.1)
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
		# a mode scene (interior, race...) is on screen: the simulation keeps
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
	input_dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var aim = not touch and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not ui.mouse_over_ui()
	var trigger = Input.is_action_pressed("mine") or aim
	if scenes.busy():
		# mid-jump: the ship coasts while the transition plays
		input_dir = Vector2.ZERO
		trigger = false
		aim = false
	sim_step(dt * mfx.time_scale(dt), trigger, aim, get_local_mouse_position(), Input.is_action_pressed("unload"))
	mfx.step(dt)
	update_camera(dt, S.velocity * 0.15)
	save_t += dt
	if save_t > 20.0:
		save_t = 0.0
		save_now()
	ui.tick(dt)
	audio.tick(dt)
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
	zoom = lerpf(zoom, zoom_target, minf(1.0, dt * k))
	# orbital view: zooming out past play distance eases the camera into an
	# oblique look at the planet and its ring (the ring plane squashes into an
	# ellipse); play itself always happens top-down
	var tt := clampf((TILT_FROM - zoom) / (TILT_FROM - TILT_FULL), 0.0, 1.0)
	tilt = lerpf(tilt, tt * tt * (3.0 - 2.0 * tt), minf(1.0, dt * 5))
	scale = Vector2(1.0, tilt_sy())
	var focus: Vector2 = (S.player + lead).lerp(rocks.ring(int(S.current)).c, tilt * 0.9)
	if dev_grinder > 0.0:
		focus = industry.HUB_CRUSHER + Vector2(0, 12)     # dev (--grinder): frame the grinder
	camera.position = camera.position.lerp(focus, minf(1.0, dt * 6))
	cam_offset = Vector2.from_angle(randf() * TAU) * shake_amt if shake_amt > 0.1 else Vector2.ZERO
	camera.offset = cam_offset
	camera.zoom = Vector2.ONE * zoom

## One simulation frame. Input is passed in so tests can drive the ship.
var bot_fire := false
var dev_grinder := 0.0          # dev (--grinder): seconds to the next demo delivery
func sim_step(dt: float, trigger := false, aim := false, mouse := Vector2.ZERO, unload := false):
	time += dt
	S.play_time = float(S.play_time) + dt
	beams.clear()
	trigger = trigger or bot_fire
	var wi := int(S.current)
	var w: Dictionary = S.worlds[wi]
	rocks.orbit(w, dt)
	factions.step_world(wi, dt)
	rocks.regen(wi, dt)
	rocks.rebuild(wi, true)
	var home: Dictionary = fleet.dropoff(w, S.player)
	if input_dir.length() > 0.1:
		ship.autopilot = false
	if ship.autopilot:
		# low on fuel, the autopilot heads for the station rather than a depot
		var dock_p: Vector2 = Vector2.ZERO if fuel.frac() < 0.5 else home.p
		var dest: Vector2 = dock_p if waypoint == null else waypoint
		var d: float = S.player.distance_to(dest)
		input_dir = S.player.direction_to(dest) * clampf(d / 120.0, 0.0, 1.0) if d > 20.0 else Vector2.ZERO
		if d <= 20.0:
			ship.autopilot = false
			if waypoint != null and S.player.distance_to(waypoint) <= 20.0:
				waypoint = null
	var down: bool = combat.flag_down()
	var thrusting: float = ship.fly(Vector2.ZERO if down else input_dir, dt)
	# with a hostile in gun range your weapons take over from the mining laser
	var shooting: bool = ship.fire(dt, trigger and not down and not pilot.engaged(), aim, mouse)
	combat.step_player(wi, dt, trigger)
	var pulling: bool = ship.tractor(dt)
	ship.transfer(dt, unload)
	ship.power(dt, shooting, thrusting, pulling)
	fuel.step(dt)
	discoveries.step(wi, S.player)
	universe.step(dt)
	pilot.step(dt, fuel.at_station())
	law.step(dt, fuel.at_station())
	contraband.step(dt, fuel.at_station())
	merchant.step(dt)
	plots.step(dt)
	salvage.step(dt, trigger, fuel.at_station())
	explore.step(dt, fuel.at_station())
	merc.step(dt)
	base.step(dt, unload)
	personal.step(dt)
	ground.step(dt)
	jobs.step(wi, S.player, dt)
	if industry.in_drop_zone(home, S.player) and total(S.cargo) > 0:
		var n := total(S.cargo)
		industry.receive(wi, S.cargo, S.player, home.p, not smoke, 0.0, true)
		progress.mastery_xp(n * 0.5)
		if ship.autopilot and waypoint == null:
			ship.autopilot = false
	rocks.step_ore(w, dt)
	grav_links.clear()
	fleet.step_world(wi, dt, true)
	combat.step_queue(dt)
	combat.step_world(wi, dt, true)
	colonies.step_all(dt)
	colonies.step_expansion(wi, dt)
	endgame.step(wi, dt, S.player)
	industry.step_intake(wi, dt)
	if dev_grinder > 0.0:
		dev_grinder -= dt
		if dev_grinder <= 0.0:
			dev_grinder = 1.6
			var hold: Array = empty_cargo()
			hold[randi() % 6] = 14
			hold[randi() % 6] += 10
			industry.receive(wi, hold, industry.HUB_CRUSHER + Vector2(randf_range(-110, 110), randf_range(-70, 90)), Vector2.ZERO, true)
	# every other world and the galaxy: nearby systems at 4 Hz, distant ones as
	# aggregate economies, faction strategy and probes (galaxy_sim.gd)
	gsim.step(dt)
	industry.step(dt)
	industry.mega_step(dt)
	economy.step(dt)
	diplomacy.step(dt)
	trade.step(dt)
	progress.step(dt)
	goals.step(dt)
	earn(royalty() * dt)
	step_effects(dt)

func _draw():
	if S.is_empty() or camera == null:
		return
	drawer.draw_world(self)
	if vworld:
		vworld.redraw()

func _unhandled_input(event):
	if event.is_action_pressed("menu"):
		ui.escape()
		return
	if event.is_action_pressed("pause"):
		paused = not paused
		notify("Paused" if paused else "Resumed")
		return
	if ui.blocking():
		return
	if event.is_action_pressed("return"):
		return_home()
	elif event.is_action_pressed("autopilot"):
		ship.autopilot = waypoint != null
	elif event.is_action_pressed("assist"):
		settings.assist = not settings.get("assist", true)
		notify("Flight assist " + ("ON: arcade handling" if settings.assist else "OFF: full inertia"))
		saver.save_settings()
	elif event.is_action_pressed("overlay"):
		overlay = not overlay
	elif event.is_action_pressed("pip_wep"):
		pilot.add_pip("wep")
	elif event.is_action_pressed("pip_shd"):
		pilot.add_pip("shd")
	elif event.is_action_pressed("pip_eng"):
		pilot.add_pip("eng")
	elif event.is_action_pressed("pip_reset"):
		pilot.balance_pips()
	elif event.is_action_pressed("missile"):
		pilot.fire_missile()
	elif event.is_action_pressed("flares"):
		pilot.drop_flares()
	elif event.is_action_pressed("interdict"):
		merc.interdict()
	elif event.is_action_pressed("ping"):
		explore.ping()
	elif event.is_action_pressed("weapons_free"):
		pilot.weapons_free = not pilot.weapons_free
		notify("Weapons free: you can fire on lawful ships (that is a crime)" if pilot.weapons_free else "Weapons safe: hostiles only", Color("#ffb347") if pilot.weapons_free else Color("#8fe07a"))
	for a in ["win_upgrades", "win_shipyard", "win_fleet", "win_industry", "win_research", "win_market", "win_galaxy", "win_factions", "win_military", "win_colonies", "win_goals", "win_racing", "win_jobs", "command"]:
		if event.is_action_pressed(a):
			ui.toggle(a.replace("win_", ""))
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_target = clampf(zoom_target * 1.13, 0.08, 2.4)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_target = clampf(zoom_target / 1.13, 0.08, 2.4)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			set_waypoint(get_local_mouse_position())

func set_waypoint(p: Vector2):
	waypoint = p
	ship.autopilot = true
	notify("Waypoint set: autopilot engaged (Q to resume, any thrust to cancel)")

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if not S.is_empty():
			save_now()

# -------------------------------------------------------------- commands

func buy_upgrade(key: String) -> bool:
	for u in db.data.UP:
		if u.key == key:
			var lvl := int(S.upgrades[key])
			if lvl >= int(u.max):
				return false
			if not industry.pay(price(u.base, u.grow, lvl), upgrade_mats(lvl)):
				return false
			S.upgrades[key] = lvl + 1
			ship.compute()
			audio.play("upgrade", S.player)
			return true
	return false

## Ship upgrades cost credits plus crafting materials from level 2 on; the
## material climbs the tiers as the level rises.
const UPGRADE_MATS := [[], [], ["Iron", 8], ["Iron", 14], ["Refined iron", 4], ["Refined iron", 8], ["Steel", 3], ["Steel", 6],
	["Titanium alloy", 4], ["Titanium alloy", 8], ["Cobalt", 12], ["Electronics", 4], ["Iridium", 6], ["Superconductor", 2], ["Void matter", 6]]

func upgrade_mats(lvl: int) -> Dictionary:
	var e: Array = UPGRADE_MATS[clampi(lvl, 0, UPGRADE_MATS.size() - 1)]
	if e.is_empty():
		return {}
	for i in range(db.res_count):
		if str(db.res(i).name) == str(e[0]):
			return {str(i): int(e[1])}
	return {}

func unit_discount(kind: int) -> float:
	var n := 0
	for b in world().structures:
		if b.key in ["factory", "dronefab"]:
			n += 1
	var d := minf(0.4, n * 0.1)
	if db.unit(kind).role in ["capital", "platform"] and mega_done("orbital_shipyard"):
		d += 0.2
	return d

func unit_cost(kind: int) -> int:
	var u: Dictionary = db.unit(kind)
	var count := 0
	var seen := {}
	for wl in [world(), S.worlds[base.st().wi] if base != null else world()]:
		if seen.has(wl.planet):
			continue
		seen[wl.planet] = true
		for x in wl.units:
			if int(x.kind) == kind and (not x.get("companion", false) or x.get("hired", false)):
				count += 1
	# The first few of each kind stay cheap, then a steep quadratic term and a
	# compounding 2.5% per unit take over, so mass fleets get expensive fast and
	# upgrades (Drone engineering, Fleet power routing) are the better path.
	var k := float(u.grow) - 1.0
	var mult := (1.0 + k * count + k * k * count * count * 0.3) * pow(1.025, count)
	return roundi(float(u.price) * mult / 5.0) * 5 * (1.0 - unit_discount(kind))

func unit_lock(kind: int) -> String:
	var u: Dictionary = db.unit(kind)
	if u.has("research") and not has_tech(u.research):
		return "Research " + db.tech_by_key[u.research].name
	if u.has("needs"):
		var ok := false
		for b in world().structures:
			if b.key == u.needs:
				ok = true
		if not ok:
			return "Needs a " + db.struct_by_key[u.needs].name + " here"
	if world().units.size() >= 400:
		return "Planet fleet limit (400)"
	return ""

func buy_unit(kind: int, fleet_i := 0) -> bool:
	if unit_lock(kind) != "":
		return false
	var u: Dictionary = db.unit(kind)
	if not industry.pay(unit_cost(kind), u.get("mats", {})):
		return false
	# v0.23: new vehicles are delivered to your home base and park there
	var w: Dictionary = S.worlds[base.st().wi] if base != null and int(base.st().wi) >= 0 else world()
	w.units.append(fleet.new_unit(kind, Vector2.ZERO, fleet_i))
	if u.key == "carrier":
		for j in range(4 if has_tech("carrier") else 2):
			w.units.append(fleet.new_unit(j % 2, Vector2.ZERO, fleet_i))
	audio.play("build", Vector2.ZERO)
	return true

func hull_cost(i: int) -> float:
	var h: Dictionary = db.hull(i)
	var c := float(h.price)
	for w in S.worlds:
		for b in w.structures:
			if b.key == "shipyard":
				c *= 0.9
				return c * (0.75 if mega_done("orbital_shipyard") else 1.0)
	return c * (0.75 if mega_done("orbital_shipyard") else 1.0)

func hull_lock(i: int) -> String:
	var h: Dictionary = db.hull(i)
	if h.has("research") and not has_tech(h.research):
		return "Research " + db.tech_by_key[h.research].name
	if int(h.tier) >= 3 and not S.hull_owned.has(i):
		for w in S.worlds:
			for b in w.structures:
				if b.key == "shipyard":
					return ""
		return "Needs a Shipyard"
	return ""

func select_hull(i: int) -> bool:
	var h: Dictionary = db.hull(i)
	if not S.hull_owned.has(i):
		if hull_lock(i) != "" or not industry.pay(hull_cost(i), h.get("mats", {})):
			return false
		S.hull_owned.append(i)
		audio.play("upgrade", S.player)
	var old := int(S.hull_id)
	S.hull_id = i
	ship.compute()
	if total(S.cargo) > int(ship.st.cap):
		S.hull_id = old
		ship.compute()
		notify("Unload your cargo before switching to a smaller hold")
		return false
	rebuild_companions()
	return true

func equip_lock(slot: String, i: int) -> String:
	var m: Dictionary = db.eq(slot, i)
	if m.has("research") and not has_tech(m.research):
		return "Research " + db.tech_by_key[m.research].name
	if m.get("craft", 0) and not S.owned[slot].has(i):
		return "Craft it at the bench (X)"
	return ""

func equip(slot: String, i: int) -> bool:
	var m: Dictionary = db.eq(slot, i)
	if equip_lock(slot, i) != "":
		return false
	var owned: Array = S.owned[slot]
	if not owned.has(i):
		if not industry.pay(float(m.cost), m.get("mats", {})):
			return false
		owned.append(i)
	var old := int(S.equipment[slot])
	S.equipment[slot] = i
	ship.compute()
	if total(S.cargo) > int(ship.st.cap):
		S.equipment[slot] = old
		ship.compute()
		notify("Unload your cargo before fitting a smaller hold")
		return false
	if slot == "bay":
		rebuild_companions()
	audio.play("equip", S.player)
	return true

## Companion units follow the player: bay drones + hull drone cradles.
func rebuild_companions():
	var w := world()
	for u in w.units.duplicate():
		if u.get("companion", false) and not u.get("hired", false):
			industry.deliver(int(S.current), u.cargo, u.p, false)
			fleet.claim(int(S.current), u, -1)
			w.units.erase(u)
	var kinds: Array = db.eq("bay", int(S.equipment.bay)).drones.duplicate()
	var extra := int(db.hull(int(S.hull_id)).drones) + (2 if ship.spec("command") >= 3 else 0)
	for i in range(extra):
		kinds.append(0 if i % 2 == 0 else 1)
	for k in kinds:
		w.units.append(fleet.new_unit(int(k), S.player, 0, true))

func save_loadout(slot: int, name: String):
	S.loadouts[slot] = {"name": name, "hull": int(S.hull_id), "equipment": S.equipment.duplicate()}

func apply_loadout(slot: int) -> String:
	var l: Dictionary = S.loadouts[slot]
	if l.is_empty():
		return "Empty loadout"
	if not S.hull_owned.has(int(l.hull)):
		return "Hull not owned"
	select_hull(int(l.hull))
	var skipped: Array = []
	for k in l.equipment:
		if S.owned.get(k, [0]).has(int(l.equipment[k])):
			equip(k, int(l.equipment[k]))
		else:
			skipped.append(k)
	return "Loadout applied" + ("" if skipped.is_empty() else " (not owned: " + ", ".join(skipped) + ")")

## Station relocation along the ring (see rocks.relocate).
func relocate_cost(wi: int) -> float:
	return roundf(1500.0 * pow(db.rank(wi) + 1.0, 1.4))

func ring_turn_minutes(wi: int) -> float:
	var rin := float(rocks.ring(wi)["in"])
	return TAU / (18.0 * sqrt(1150.0 / rin) / rin) / 60.0

func relocate_station() -> bool:
	var wi := int(S.current)
	var cost := relocate_cost(wi)
	if float(S.credits) < cost:
		return false
	var turn: float = rocks.relocate(wi)
	if turn == 0.0:
		notify("The station is already beside the richest arc")
		return false
	S.credits = float(S.credits) - cost
	for u in world().units:
		fleet.claim(wi, u, -1)
	flash(Color("#b58cff"), 0.5)
	shake(6.0)
	audio.play("warp", S.player)
	notify("Station relocated %d° along the ring" % int(absf(rad_to_deg(turn))), Color("#b58cff"))
	return true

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
	return true
