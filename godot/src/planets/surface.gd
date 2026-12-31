extends "res://src/stations/derelict.gd"
## Planet surface on foot (v0.29, issue #110). One landing site, generated
## from its seed (src/planets/surface_gen.gd), under the same fixed 65° voxel
## camera as the stations, zoomed out a little for the open air. Your ship
## stands on its pad; walk out to shop, take contracts, hand-mine ore into
## your backpack, cut salvage from a wreck or fight an outcast camp, then
## walk back aboard and take off.
##
## Built on the derelict scene (src/stations/derelict.gd): it inherits the
## whole on-foot shooter (movement, roll, guns, cover, enemy AI, your crew,
## loot crates, the Suit HUD) and swaps the generated station for terraced
## ground: terraces you can't walk or see over except by ramps, props that
## stand on the ground at its height, a sky behind the back ridge, and the
## chunked HD voxel terrain (src/planets/terrain.gd).
##
## Mounted by g.scenes ("surface" mode, src/planets/sites.gd) with opts
## {site_key, pad}; leaving calls g.landing.take_off() (the ascent), or
## falls back to the scene exit when there is no landing module.

const Gangway := preload("res://src/art/gangway.gd")
const KithShips := preload("res://src/factions/kith_ships.gd")
const Gen := preload("res://src/planets/surface_gen.gd")
const NightOps := preload("res://src/planets/night_ops.gd")
const Dropships := preload("res://src/planets/dropships.gd")
const CityGen := preload("res://src/planets/city_gen.gd")
const CityForm := preload("res://src/planets/city_form.gd")
const Houses := preload("res://src/art/houses.gd")
const CityDepth := preload("res://src/planets/city_depth.gd")
const Carriage := preload("res://src/stations/carriage.gd")
const TransitMap := preload("res://src/stations/transit_map.gd")
const TransitHud := preload("res://src/stations/transit_hud.gd")
const WildDepth := preload("res://src/planets/wild_depth.gd")
const Biomes := preload("res://src/planets/biomes.gd")
const Flora := preload("res://src/planets/flora.gd")
const Meadow := preload("res://src/planets/meadow.gd")
const DenFloor := preload("res://src/planets/giants/den_floor.gd")
const Wildlife := preload("res://src/planets/wildlife.gd")
const AdGiants := preload("res://src/art/ad_giants.gd")
const Wonders := preload("res://src/art/wonders.gd")
const SmallFinds := preload("res://src/art/small_finds.gd")
const Spots := preload("res://src/arcade/spots.gd")
const Discs := preload("res://src/core/discs.gd")
const GiantHunt := preload("res://src/planets/giants/giant_hunt.gd")
const HuntScenes := {"relay": preload("res://src/planets/giants/relay_hunt.gd"), "lake": preload("res://src/planets/giants/lake_hunt.gd"),
	"walk": preload("res://src/planets/giants/hill_walk.gd"), "stand": preload("res://src/planets/giants/old_stand.gd"), "den": preload("res://src/planets/giants/den_home.gd")}      # a story's own, or a home's (hunt.scene)
const Canyon := preload("res://src/planets/canyon.gd")
const Kettle := preload("res://src/planets/kettle.gd")
const Hunting := preload("res://src/planets/hunting.gd")
const Daylight := preload("res://src/planets/daylight.gd")
const Tracks := preload("res://src/planets/tracks.gd")
const Survey := preload("res://src/planets/survey.gd")
const Lively := preload("res://src/art/lively.gd")
const RoomMoves := preload("res://src/stations/room_moves.gd")
const Liquid := preload("res://src/art/liquid.gd")
const Terrain := preload("res://src/planets/terrain.gd")
const ShipLayout := preload("res://src/stations/ship_layout.gd")
const PadWalk := preload("res://src/planets/pad_walk.gd")
const Refit := preload("res://src/core/refit.gd")
const SKY_SHADER := preload("res://shaders/surface_sky.gdshader")
const CityShop := preload("res://src/planets/city_shop.gd")
const CraftWin := preload("res://src/ui/win_crafting.gd")
const CrowdTalk := preload("res://src/stations/crowd_talk.gd")
const StreetDealer := preload("res://src/planets/street_dealer.gd")
const CityCompany := preload("res://src/planets/city_company.gd")
const Roster := preload("res://src/stations/roster.gd")
const Regulars := preload("res://src/stations/regulars.gd")
const CityAdverts := preload("res://src/planets/city_adverts.gd")
const ShopSigns := preload("res://src/stations/shop_signs.gd")
const ShopItems := preload("res://src/stations/shop_items.gd")
const Ware := preload("res://src/ui/ware_model.gd")
const ShopCard := preload("res://src/stations/shop_card.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Weather := preload("res://src/planets/weather.gd")
const Mech := preload("res://src/planets/mech.gd")
const WEATHER_SHADER := preload("res://shaders/weather.gdshader")
const PadFly := preload("res://src/planets/pad_fly.gd")
const FactionStyle := preload("res://src/factions/faction_style.gd")
const Gear := preload("res://src/art/landing_gear.gd")
const Parts := preload("res://src/art/ship_parts.gd")
const StreetJobs := preload("res://src/planets/street_jobs.gd")
const FieldLife := preload("res://src/planets/field_life.gd")
const FieldJobs := preload("res://src/planets/field_jobs.gd")
var way_k := 1.0                 # your ship's ramp or stairs: 1 down (you have just come out), 0 away
var pfly = null                  # v0.181 the flown final approach or lift-off here (pad_fly.gd)
var inside = null                # your ship's deck while you are aboard here (pad_walk.gd)

const SF_ZOOM := 3.0             # a little further out than the stations (3.4)
var zoom := SF_ZOOM               # dev: --surface-zoom for wide review shots
const STEP_UP := 0.4             # terrace levels you can step in one move (ramps only)
const SEE_OVER := 0.45           # terrain this far above both ends blocks sight and shots
const CUT_T := 4.0               # seconds to cut a salvage part free by hand
const WAY_IN := 22.0             # how far under the stern the sill of her ramp is
const SHIP_R := 46.0             # stand this close to the ramp to board
const SKY_SHARE := 0.3           # most of the screen the sky may take at the back ridge
const NPC_SPEED := 34.0

var site := {}
var map := {}
var terrain
var sky: ColorRect
var shade: Node2D
var contract := {}               # the active ground contract here, or {}
var ship_pad := {}
var ship_model := ""
var ship_k := 1.0
var ship_len := 0.0
var ramp_p := Vector2.ZERO
var ore_nodes: Array = []
var salvage_pts: Array = []
var kiosks: Array = []
var npcs: Array = []
var talk                        # what a city says about you (crowd_talk.gd)
var survivors: Array = []
var work := {}                   # what you're drilling or cutting: {kind, ref, acc, t}
var nofire := false
var warn_t := -9.0
var look := {}
var ridge_y := 0.0               # world y of the ridge line drawn against the sky
var started := false
var calm := false                # dev: --surface-calm holds everyone still for review shots
var modal = null                 # an open shop counter (city_shop.gd), v0.48
var gaze = null                  # what the camera looks at in your place, at a shooting gallery (a Vector2)
var gaze_see := 0.0              # and how much of the world it sees then, top to bottom
var gaze_k := 0.0
var showcase: Array = []         # capital showroom displays: [{p, model, k}]
var stands: Array = []           # v0.85: street display stands: [{p, zone, n, item, info, t}]
var stand_items                  # shop_items.gd for the stands (a city counter's stock)
var stand_stage                 # what is on that card, in 3D (ware_model.gd)
var stand_card: PanelContainer   # the card for the stand you're at (shop_card.gd)
var stand_box: VBoxContainer
var stand_key := ""
var ship_solid := Rect2()
var claim_wi := -1               # v0.83: this is your outpost on that planet (outposts.gd)
var claim_rev := -1              # the outpost layout this scene was built from
var raid_on := false             # raiders were on the plot when you landed
var wx := {"kind": "", "phase": "calm", "strength": 0.0, "left": 0.0}   # the weather now (weather.gd, v0.84)
var veil: ColorRect               # the storm drawn over the world
var mech = null                  # your mech here (mech.gd), or null
var traffic: Array = []           # v0.94 city spaceport: ships landing, parked, lifting off
var depth = null                  # cast shadows and what moves: city streets (city_depth.gd), every other site (wild_depth.gd)
var flora = null                  # what grows here (flora.gd)
var duel_zoom := 1.0
var meadow = null                 # a field of flowers in the wind (meadow.gd)
var canyon = null                 # the drop beside the ground, and all that is in it (canyon.gd)
var kettle = null                 # who waits beside the Kettle, and its lookout (kettle.gd)
var den_floor = null              # the ground of a giant's own place (giants/den_floor.gd)
var giant = null                  # a giant beast's hunt (giants/giant_hunt.gd)
var survey = null                 # a field survey's marks (survey.gd)
var water = null                  # rivers, streams and puddles: what they mirror, who wades in them (art/liquid.gd)
const Flagship := preload("res://src/planets/flagship.gd")
var store = null                  # the walk-in flagship stores of an outpost (flagship.gd)
var shopkeep                      # what the shopkeepers do (stations/shopkeep.gd)
var keepers: Array = []           # v0.94 shopkeepers behind the city counters
var street = null                 # a job in a city's streets: tail, chase, witness (street_jobs.gd)
var pets = null                   # the animals people keep (town_pets.gd)
var fun = null                    # music, cards, painters and a city's children (street_play.gd)
var mingle = null                 # who stops to talk (city_company.gd)
var roster = null                 # who works here, by name (stations/roster.gd)
var regulars = null               # those who are always here and know you (stations/regulars.gd)
var moves := RoomMoves.new()      # machines, stalls and dishes that move
var dealer = null                 # who buys drugs in a back street (street_dealer.gd)
var day = null                    # a city's hours: shops, shifts, who sleeps (city_day.gd)
var brood_yard = null             # the Vharr at work in their own capital (brood_yard.gd)
var outpost_day := false          # ... an outpost's (town_day.gd)
var hours = null                  # wild country: the light of the hour (daylight.gd)
var tracks = null                 # prints in the ground (tracks.gd)
var night := {}                   # missions play item 7: a night job's flares and sight (night_ops.gd)
var ships: Array = []             # ... dropships coming down, sitting, lifting off (dropships.gd)
var xfil := {}                    # ... the way out: their reaction force, your engines spooling

## Only a street is; open ground gives dust.
func hard_floor() -> bool:
	return street != null

func setup(game, o := {}):
	g = game
	opts = o
	site = g.sites.site(str(o.get("site_key", "greenfall")))
	if o.has("site"):
		site = o.site             # ground no map shows: the ice round Gravelock (prison_run.gd)
	if site.is_empty():
		site = g.sites.all()[0]
	var gsite := site
	if str(site.get("kind", "")) == "city":
		# a capital is one city (city_form.gd); dev tools can ask for one district alone
		gsite = site.duplicate()
		if bool(o.get("alone", false)):
			gsite.district = district_for(o)
	# a ground contract for this site, or the site's own trouble
	var act: Dictionary = g.ground.active() if g.get("ground") != null else {}
	if o.has("run"):
		contract = o.run
		mission = contract
	elif str(act.get("site_key", "")) == str(site.key):
		contract = act
		mission = act
	else:
		var wild: Dictionary = g.haunts.visit(site)          # a boss lives here (haunts.gd)
		if wild.is_empty():
			wild = g.bhunts.stray_for(site)      # a giant with no contract on it
		if not wild.is_empty():
			contract = wild
			mission = wild
	if giant_job():
		gsite = site.duplicate()
		gsite.kind = "den"
		gsite.beast = str(contract.hunt.get("kind", ""))
		gsite.den_of = DenFloor.place_of(contract.hunt)
		if str(contract.hunt.get("scene", "")) == "stand":
			gsite.clear = HuntScenes.stand.clear(contract.hunt)
			gsite.yard = HuntScenes.stand.YARD
		elif str(contract.hunt.get("scene", "")) == "den" and gsite.den_of == "":
			gsite.clear = HuntScenes.den.clear(contract.hunt)
			gsite.roads = HuntScenes.den.roads(contract.hunt)
	if FieldJobs.wants(self):
		gsite = FieldJobs.ground_for(self)      # a settlement or a gorge road, for this contract alone
		site = site.duplicate()
		site.name = str(contract.site)          # what the people who live there call it
	if duel.fits(contract):                    # a boss with ground of their own (lair_gen.gd)
		gsite = site.duplicate()
		gsite.kind = "lair"
		gsite.lair = str(contract.named)
	elif site.has("lair"):                     # ... who lives here, and is dead (haunts.gd)
		gsite = site.duplicate()
		gsite.kind = "lair"
		gsite.after = true
	if site.has("canyon"):
		gsite = site.duplicate()
		gsite.kind = "canyon"                  # a place with ground of its own (canyon_gen.gd)
		gsite.after = g.haunts.beaten(str(site.get("home", "")))
	map = Gen.generate(Gen.wild_plans().as_left(gsite, g.get("story")))
	map.seed = int(site.seed)
	nofire = str(site.get("law", "")) == "nofire"
	if contract.is_empty():
		var tier := 1 + mini(3, g.pay.rank() / 2)
		mission = {"type": "none", "foe": str(site.get("foe", "")) if str(site.get("foe", "")) != "" else "bandit", "tier": tier, "seed": int(site.seed),
			"illegal": false, "name": str(site.name), "site": str(site.name), "wi": g.sites.planet_of(site), "reward": 0}
		if gsite.get("after", false) and site.has("lair"):
			mission.after_of = str(site.lair)
	foe = g.ground.FOES.get(str(mission.foe), g.ground.FOES.bandit)
	rng.seed = int(site.seed) ^ int(mission.get("seed", 0))
	look = site_look()
	if not contract.is_empty() and not o.has("run"):
		mission_look(look)
		if NightOps.is_night(self):
			NightOps.look(self, look)       # a night job: moonlight (missions play item 7)
	if map.has("lair"):
		Gen.lair_gen().look(look)
	sky = ColorRect.new()
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = SKY_SHADER
	sm.set_shader_parameter("biome", int(map.biome))
	sm.set_shader_parameter("zenith", look.zenith)
	sm.set_shader_parameter("haze", look.haze)
	sm.set_shader_parameter("range_col", look.ranges)
	sm.set_shader_parameter("seed", float(int(site.seed) % 997))
	sky.material = sm
	add_child(sky)
	bg = ColorRect.new()          # kept for the parent class; the sky stands in for it
	bg.visible = false
	add_child(bg)
	world = Node2D.new()
	add_child(world)
	map.mat_swap = g.sites.capitals.STYLE_MATS.get(str(map.get("style", "meadow")), {}) if g.get("sites") != null else {}
	terrain = Terrain.new(map, look)
	flora = Flora.new(self)
	terrain.live.material.set_shader_parameter("palette", Biomes.palette(map.land))
	world.add_child(terrain)
	if str(map.kind) == "city":
		depth = CityDepth.new(self)
	else:
		depth = WildDepth.new(self)
	if map.has("stores"):
		store = Flagship.new(self)
		world.add_child(store.floors)
	if depth != null:
		world.add_child(depth.node)
	var low := Node2D.new()          # sunk into the ground: a giant beast's pit
	world.add_child(low)
	shade = Node2D.new()
	shade.draw.connect(draw_shade)
	world.add_child(shade)
	vox = Voxel.new(null)
	vox.show_behind_parent = false
	vox.draw_fn = draw_room
	vox.material.set_shader_parameter("palette", Biomes.palette(map.land))
	terrain.plants = vox
	if map.has("lair"):               # who fights there is lit as the place is; the land round it stays dark
		look = Gen.lair_gen().lit(look, str(map.lair))
	vox.material.set_shader_parameter("sun_dir", look.sun_dir)
	vox.material.set_shader_parameter("sun_col", look.sun_col)
	vox.material.set_shader_parameter("sun_power", float(look.sun_power))
	vox.material.set_shader_parameter("amb_col", look.amb_col)
	vox.material.set_shader_parameter("fill_col", look.fill_col)
	vox.material.set_shader_parameter("rim_col", look.rim_col)
	vox.material.set_shader_parameter("rock_tint", look.rock_tint)
	vox.material.set_shader_parameter("bands", 32.0)
	vox.material.set_shader_parameter("grain", 0.08)
	vox.set_tint(RUST_SLOT, Color("#6a4a36"))
	vox.set_tint(SITE_SLOT, Color("#d9a522"))
	Refit.paint_into(vox, Refit.PAINT_SLOT, g.S, int(g.S.hull_id))
	g.personal.apply_tints(vox)
	if str(map.kind) == "city" or bool(map.get("shops", false)):
		for sc in range(ShopItems.SECTORS.size()):
			vox.set_tint(Gen.sector_slot(sc), ShopItems.SECTORS[sc].livery)
	if str(map.get("district", "")) == "show" or bool(map.get("whole", false)):
		vox.material.set_shader_parameter("livery_from", int(PAINT_SLOTS[0]))
	if bool(map.get("whole", false)):
		vox.material.set_shader_parameter("livery_from", int(Houses.SLOTS[0]))
		Houses.paint(vox, str(CityForm.FORMS[str(map.form)].look), int(site.get("seed", 1)))
	vox.material.set_shader_parameter("room_lights", map.has("lair"))      # its lamps shine from where they stand
	generate()
	if bool(map.get("whole", false)):
		_file_props()
	if str(map.get("den_of", "")) != "":
		den_floor = DenFloor.new(self, low)
	flora.build()
	if map.has("meadow"):
		meadow = Meadow.new(self, low)
	water = Liquid.new(self)
	terrain.liquid = water.mat
	if str(map.kind) != "city" and not giant_job():
		tracks = Tracks.new(self)
		world.add_child(tracks)
		world.move_child(tracks, shade.get_index())
	fauna = Wildlife.new(self)
	if giant_job():
		giant = HuntScenes.get(str(contract.hunt.get("scene", "")), GiantHunt).new(self, low)
	if str(contract.get("type", "")) == "survey":
		survey = Survey.new(self)
	vox.view_tan = tan(deg_to_rad(view_deg))
	if map.has("canyon"):
		canyon = Canyon.new(self)
		low.add_child(canyon)
		if str(map.canyon) == "kettle":
			kettle = Kettle.new(self, low)
	duel.setup()
	if site.has("lair"):
		home_folk = HomeFolk.new(self, str(site.lair) + (":after" if mission.has("after_of") else ""))
	if store != null:
		store.setup()
	if depth != null:
		depth.build()
	if StreetJobs.wants(self):
		street = StreetJobs.new(self)
	elif FieldJobs.wants(self):
		street = FieldJobs.new(self)
	Dropships.setup(self)
	NightOps.setup(self)
	doorways.hang(map.get("yards", []).map(func(y): return y.door))
	SiteOffer.setup(self)
	g.casting.hand_kit(mission)
	SiteRun.setup(self)
	SiteTwist.setup(self)            # the contract's twist, by dropship here (site_twist.gd)
	terrain.lamps = []
	if str(map.kind) == "city":
		city_light()
		if street == null and map.has("keepers") and bool(map.get("whole", false)) and g.get("routines") != null:
			if str(site.get("faction", "")) == "vharr":
				brood_yard = load("res://src/planets/brood_yard.gd").new(self)
			else:
				day = load("res://src/planets/city_day.gd").new(self)
	else:
		for l in map.lamps:
			terrain.lamps.append([l, 30.0, float(look.get("lamp_r", 110.0)), look.lamp, float(look.lamp_k)])
		for l in look.get("fires", []):
			terrain.lamps.append([l, 20.0, 230.0, Color(1.0, 0.42, 0.12), 1.8])
		if str(map.kind) == "outpost" and contract.is_empty() and giant == null and street == null and bool(site.get("shops", false)) and g.get("routines") != null:
			outpost_day = true
	if life == null:
		life = FieldLife.make(self)      # what they do until you turn up
	if contract.is_empty() and giant == null and street == null:
		_small_finds()
	floor_layer = terrain           # the parent's bake hook is ours now
	world.add_child(vox)
	if meadow != null:
		world.add_child(meadow.over)
	fx_node = Node2D.new()
	fx_node.draw.connect(draw_fx)
	world.add_child(fx_node)
	shock_node = Node2D.new()
	shock_node.material = Blasts.shock_material()
	shock_node.draw.connect(draw_shocks)
	world.add_child(shock_node)
	_weather_setup()
	if outpost_day:
		day = load("res://src/planets/town_day.gd").new(self)
	elif Daylight.fits(self):
		hours = Daylight.new(self)
	_spawn_mech()
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(draw_hud)
	if map.has("keepers"):
		talk = CrowdTalk.new(g, g.db.system_of(int(g.S.current)), func(p): return world.position + (p - Vector2(0, (ground_lift(p) + 34.0) * vox.view_tan)) * world.scale)
		add_child(talk)
		if street == null and contract.is_empty() and str(site.get("faction", "")) != "vharr":
			roster = Roster.new(self, talk, func(n): return visible_at(n.p, 0.0) and not _behind(n.p))
	if street == null and contract.is_empty() and not npcs.is_empty() and str(site.get("faction", "")) != "vharr":
		if day != null and not outpost_day:
			_regulars()
		mingle = CityCompany.new(self)
		if contract.is_empty() and giant == null and (outpost_day or str(map.kind) == "city"):
			pets = load("res://src/planets/town_pets.gd").new(self)
			fun = load("res://src/planets/street_play.gd").new(self)
	if StreetDealer.here(self):
		dealer = StreetDealer.new(self)
	add_child(hud)
	suit = SuitHud.new(g)
	hud.add_child(suit)
	player.hp = g.personal.max_hp()
	if g.get("roles") != null:
		player.hp = maxf(1.0, player.hp - g.roles.injury())
	spawn_allies()
	player.shield = g.personal.max_shield()
	player.ammo = int(stats().mag)
	player.gi = int(g.personal.st().gun)
	player.loaded = {}
	if g.get("loadout") != null:
		g.loadout.first_mags()
	player.stam = g.personal.stamina_cap()
	player.stam_t = -99.0
	_dev_spot(str(o.get("spot", "")))
	var args := OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == "--surface-zoom":
			zoom = clampf(float(args[i + 1]), 1.0, 4.0)
	calm = "--surface-calm" in args
	cam = player.p
	started = true
	# your gear, if you died here
	restore_boxes()
	# v0.181 down through the clouds: fly the final approach onto your pad here
	var ld = g.get("landing")
	if ld != null and bool(ld.get("fly_in")):
		ld.fly_in = false
		if ship_len > 0.0:
			start_pad_fly("in")
	_process(0.0)

## Little scenes that have moved on since you were last here.
func _small_finds():
	var free := func(p: Vector2, r: float) -> bool:
		return not blocked(p, r) and absf(elev(p) - elev(p + Vector2(0, 1.5 * T))) < 0.01 and p.distance_to(map.spawn) > 120.0 \
			and not map.kiosks.any(func(k): return p.distance_to(k.p) < 60.0) and not map.get("stops", {}).values().any(func(q): return p.distance_to(q) < 150.0) \
			and not map.pads.any(func(q): return Rect2(Vector2(q.r.position) * T, Vector2(q.r.size) * T).grow(2.0 * T).has_point(p))
	small = SmallFinds.seat(g, str(site.get("key", "")), map.lamps, free, str(site.get("faction", "")) == "vharr")
	for a in small:
		solids.append(SmallFinds.solid(a))
	record = g.discs.seat(str(site.get("key", "")), map.lamps, free, small)
	if not record.is_empty():
		solids.append(Discs.solid(record))
	if Spots.AT.has(str(site.get("key", ""))):
		games = Spots.new(g, str(site.key))
		games.level = ground_lift
		games.wet = water.at
		games.dry = func(p: Vector2) -> bool: return not water.at(p) and (str(map.kind) == "city" or int(map.surf[Gen.idx(Gen.tile_of(p).x, Gen.tile_of(p).y)]) == Gen.SURF_GROUND)      # nor across a road
		games.clear = func(r: Rect2) -> bool: return not map.get("flora", []).any(func(e): return r.has_point(e[1]) and Flora.kind_of(Flora.TREES, e[0]) != null)
		var by: Array = map.lamps.duplicate()
		var r := RandomNumberGenerator.new()
		r.seed = hash(games.place)
		var c: Vector2 = by[r.randi() % by.size()]
		by.sort_custom(func(a, b): return a.distance_squared_to(c) < b.distance_squared_to(c))
		var out := func(p: Vector2, r: float) -> bool:      # in the street, not in a shop or among the ships for sale
			return free.call(p, r) and not map.kiosks.any(func(k): return k.has("room") and (k.room as Rect2).grow(T).has_point(p))
		solids.append_array(games.seat(by, out))

func _unhandled_input(e: InputEvent):
	if inside == null:           # aboard, the deck has the keys
		super(e)

## Down the ramp again (the deck asks, pad_walk.gd).
func disembark():
	PadWalk.leave_ship(self)

## The pilot seat asks to lift off.
func fly_home():
	PadWalk.take_off(self)

## Your ship's ramp or stairs on the pad (art/gangway.gd): down while you are
## near, away as you walk off, and up before she lifts.
func step_way(dt: float):
	var near_it: bool = pfly == null and not driving() and player.p.distance_to(ramp_p) < Gangway.REACH + ship_way_out()
	var was := way_k
	way_k = move_toward(way_k, 1.0 if near_it else 0.0, dt / (1.5 if pfly == null else 0.5))
	if visible_at(ramp_p, 200.0) and g.get("audio") != null and not g.smoke:
		if was <= 0.0 and way_k > 0.0 or was >= 1.0 and way_k < 1.0:
			g.audio.play("hangar_seal", Vector2.ZERO, -14.0)
		elif was < 1.0 and way_k >= 1.0:
			g.audio.play("clamp", Vector2.ZERO, -12.0)

func ship_way_out() -> float:
	return 2.0 * T

func draw_way(v):
	var maker: String = Gangway.maker_of(g.db, ship_model)
	if maker != "" and way_k > 0.0:
		var c: Vector2 = ship_pad.c
		Gangway.outside(v, maker, c + Vector2(0, ship_len * 0.5 - WAY_IN), way_k, ground_lift(c), c.y + ship_len * 0.45)

## The flown final approach ("in") or lift-off ("out") over this site.
func start_pad_fly(how: String):
	if pfly != null or ship_len <= 0.0:
		return
	pfly = PadFly.new()
	hud.add_child(pfly)
	pfly.setup(self, how)

## Landed: you're at the ramp. Lifted off: the ascent's climb takes over.
func pad_fly_done():
	if pfly == null:
		return
	if pfly.mode == "in":
		pfly.queue_free()
		pfly = null
		g.audio.play("tick", Vector2.ZERO)
		return
	var ld = g.get("landing")
	if ld != null and ld.has_method("take_off"):
		ld.take_off(true)

## Lift-off is flown here unless reduced motion (Settings), tests, or your
## ship isn't on a pad in this district.
func can_pad_fly() -> bool:
	if g.smoke or ship_len <= 0.0 or g.get("landing") == null:
		return false
	return not (g.get("settings") != null and bool(g.settings.get("motion", false)))

## v0.94 the spaceport's traffic: every pad but yours sees ships land, sit
## a while and lift off again. Nothing drives in a city: its streets are for
## people on foot. Seeded, so the same visit starts the same way.
const TRAFFIC_Z := 560.0          # height a ship comes down from (wu)
func _traffic_setup():
	traffic = []
	keepers = (map.get("keepers", []) as Array).duplicate()
	if not keepers.is_empty() or store != null:
		shopkeep = preload("res://src/stations/shopkeep.gd").new(self, preload("res://src/factions/faction_style.gd").station_key(g, int(g.db.system_of(int(g.S.current)))))
	if str(map.get("kind", "")) != "city" or (map.pads as Array).is_empty():
		return
	var small: Array = []
	var big: Array = []
	for i in range(g.db.data.HULLS.size()):
		var h: Dictionary = g.db.hull(i)
		var cls := str(h.get("cls", "S"))
		if not vox.has_sprite("vx_ship_" + str(h.key)) or not KithShips.calls_at("vx_ship_" + str(h.key), str(g.galaxy.culture_key(g.db.system_of(g.sites.planet_of(site))))):
			continue
		if cls in ["S", "M"]:
			small.append(str(h.key))
		elif cls == "L":
			big.append(str(h.key))
	if small.is_empty():
		return
	if big.is_empty():
		big = small
	for pd in map.pads:
		if int(pd.n) == int(ship_pad.get("n", -1)):
			continue
		var pool: Array = big if bool(pd.big) else small
		var tr := {"pad": pd, "pool": pool, "model": "", "k": 1.0, "len": 0.0, "state": "gone", "t": rng.randf_range(1.0, 30.0), "dur": 1.0, "z": TRAFFIC_Z, "solid": Rect2()}
		if rng.randf() < 0.55:
			_traffic_pick(tr)
			tr.state = "sit"
			tr.t = rng.randf_range(4.0, 50.0)
			tr.z = 0.0
			_traffic_park(tr, true)
		traffic.append(tr)

func _traffic_pick(tr: Dictionary):
	var pool: Array = tr.pool
	tr.model = "vx_ship_" + str(pool[rng.randi() % pool.size()])
	var pd: Dictionary = tr.pad
	var spr = vox.sprite(tr.model)
	var w: float = Voxel.dims(spr).x if spr != null else 80.0
	tr.k = minf(ShipLayout.hull_k("L" if bool(pd.big) else "M"), float(pd.size) * T * 0.8 / maxf(1.0, w * V))
	tr.len = w * V * float(tr.k)

func _traffic_park(tr: Dictionary, on: bool):
	if tr.solid != Rect2():
		solids.erase(tr.solid)
		tr.solid = Rect2()
	if on:
		var c: Vector2 = tr.pad.c
		var l := float(tr.len)
		tr.solid = Rect2(c - Vector2(l * 0.18, l * 0.42), Vector2(l * 0.36, l * 0.84))
		solids.append(tr.solid)

func _traffic_step(dt: float):
	for tr in traffic:
		tr.t = float(tr.t) - dt
		match str(tr.state):
			"gone":
				if float(tr.t) <= 0.0:
					_traffic_pick(tr)
					tr.state = "down"
					tr.dur = rng.randf_range(5.0, 7.0)
					tr.t = tr.dur
			"down":
				tr.z = TRAFFIC_Z * pow(maxf(0.0, float(tr.t)) / float(tr.dur), 2.0)
				if float(tr.t) <= 0.0:
					tr.state = "sit"
					tr.z = 0.0
					tr.t = rng.randf_range(18.0, 60.0)
					_traffic_park(tr, true)
			"sit":
				if float(tr.t) <= 0.0:
					tr.state = "up"
					tr.dur = rng.randf_range(4.5, 6.5)
					tr.t = tr.dur
					_traffic_park(tr, false)
			"up":
				tr.z = TRAFFIC_Z * pow(1.0 - maxf(0.0, float(tr.t)) / float(tr.dur), 2.0)
				if float(tr.t) <= 0.0:
					tr.state = "gone"
					tr.z = TRAFFIC_Z
					tr.t = rng.randf_range(6.0, 30.0)

func _traffic_draw(v):
	for tr in traffic:
		if str(tr.state) == "gone":
			continue
		var c: Vector2 = tr.pad.c
		if not visible_at(c, float(tr.len) + 40.0) and float(tr.z) < 1.0:
			continue
		var gl := ground_lift(c)
		v.put(str(tr.model), c, -PI * 0.5, float(tr.k), v.engines(Color(0, 0, 0, 1), v.ENGINES_IDLE), gl + 3.0 + float(tr.z), c.y + float(tr.len) * 0.45)
		Gear.fly_by(v, str(tr.model), c, -PI * 0.5, float(tr.k), float(tr.z), gl, c.y + float(tr.len) * 0.45, str(tr.state) != "sit", t)
		if str(tr.state) != "sit":
			v.add_light(c, gl + float(tr.z), 150.0, Color(0.45, 0.75, 1.0), 1.2)
	for kp in keepers:
		var p2: Vector2 = kp.p
		if visible_at(p2, 30.0) and not kp.has("away"):
			if not kp.has("folk"):
				kp["folk"] = Folk.make(Folk.keeper_job(str(kp.zone)) if kp.has("zone") else "vendor", int(p2.x + p2.y))
			Folk.keeper(v, kp, ground_lift(p2), p2.y, t, player.p)

## v0.94 which part of a capital city the scene opens on: the district the
## mag-train brought you to, else the one a dev or Sales Hall spot is in,
## else the spaceport where your ship is.
static func district_for(o: Dictionary) -> String:
	var d := str(o.get("district", ""))
	if d != "":
		return d
	match str(o.get("spot", "")):
		"market", "park", "river", "lift":
			return "market"
		"showroom":
			return "show"
	return "port"

## v0.94: ride the mag-train to another district of this capital.
func _ride(to: String):
	if leaving or g.scenes.busy() or not ride.is_empty():
		return
	if map.has("stops"):
		# one city: the train carries you along its line, no loading
		var a: Vector2 = map.stops[CityForm.area_at(map, player.p).d]
		var b: Vector2 = map.stops[to]
		ride = {"from": a, "to": b, "at": str(CityForm.area_at(map, player.p).d), "d": to, "t": 0.0, "dur": ride_time(a, b)}
		near = null
		if g.smoke or bool(g.settings.get("motion", false)):
			_ride_end(_free_spot(b))
		else:
			_train(ride.at).board(player.p, func(): g.audio.play("launch", Vector2.ZERO))
		return
	var o := opts.duplicate()
	o.district = to
	o.spot = "train"
	o.pad = int(ship_pad.get("n", 1))     # your ship stays on its pad
	o.label = "MAG-TRAIN"
	o.sub = str(site.name) + " · " + str(CityGen.NAMES.get(to, ""))
	if g.sites.pack_units() > 0:
		g.sites.stow()
	g.audio.play("tick", Vector2.ZERO)
	leaving = g.scenes.switch("surface", o)

## The ride: you walk on through the train's doors as you would into a lift
## (stations/carriage.gd), the camera follows it down the line, and you walk off
## at the other end. Use or Esc hurries it.
const RIDE_SPEED := 1000.0        # world units a second
const RIDE_WIDE := 1250.0         # in a wide city, so that you see what you pass
const RIDE_GATHER := 2.0          # seconds of speeding up and slowing down there
const TRAIN_LONG := 280.0         # half a train
const TRAIN_Y := 10.4 * 24.0      # the line, where the map has no `train_y` of its own
var thud                          # the stop's card and the strip over a ride
var giants: Array = []            # the giant adverts here (art/ad_giants.gd)
var cam_rate := 6.0               # how fast the camera catches up (faster aboard)
var ride := {}                    # {from, to, at (district you got on in), d (and off), t, dur}
var trains := {}                  # district -> the middle car of the train at its platform

## How long the train takes from stop a to stop b: by how far it is, at one
## speed, so a further stop always takes longer. In a wide city (more than
## three stops) it is a real journey.
func ride_time(a: Vector2, b: Vector2) -> float:
	var far := a.distance_to(b)
	if map.stops.size() <= 3:
		return maxf(far / RIDE_SPEED, 3.0)
	return far / RIDE_WIDE + RIDE_GATHER

## What is at each stop, for the picker and the strip over the ride.
const STOPS := {"port": ["Your ship · contracts", "ship"], "market": ["Clothes · armour · guns · supplies", "shops"], "show": ["Ships · fitters · paint", "ships"], "food": ["Food and drink", "food"]}

## The stop picker (stations/transit_map.gd), as on a station's tube and trams.
func open_transit():
	if ride.is_empty() and modal == null:
		open_modal(TransitMap.new(g, self))

func ride_stop(to):
	_ride(str(to))

## The city's stops along the line, west to east.
func transit() -> Dictionary:
	var here := str(CityForm.area_at(map, player.p).get("d", "port"))
	var y := float(map.get("train_y", TRAIN_Y))
	var rows: Array = map.stops.keys().map(func(d): return {"to": d, "name": CityGen.name_of(map, d), "sub": STOPS.get(d, [""])[0], "col": TransitMap.COL[STOPS.get(d, ["", "plain"])[1]],
		"here": d == here, "time": ride_time(map.stops[here], map.stops[d]), "shut": "", "p": Vector2(map.stops[d].x, y)})
	rows.sort_custom(func(a, b): return a.p.x < b.p.x)
	return {"title": "MAG-TRAIN", "sub": "Runs the length of %s. Pick a stop." % str(site.name), "train": [["vx_city_train", 0.0], ["vx_city_train_nose", CityGen.TRAIN_CAR]],
		"lines": [PackedVector2Array([rows[0].p, rows[-1].p])], "stops": rows, "way": func(to): return PackedVector2Array([Vector2(map.stops[here].x, y), Vector2(map.stops[to].x, y)])}

## The ride you are on, for the strip at the top (stations/transit_hud.gd).
func transit_ride() -> Dictionary:
	if ride.is_empty():
		return {}
	if not ride.has("stops"):
		var far: float = ride.to.x - ride.from.x
		ride.stops = transit().stops.map(func(s): return {"name": s.name, "col": s.col, "u": (s.p.x - ride.from.x) / far}).filter(func(s): return s.u > -0.001 and s.u < 1.001)
		ride.stops.sort_custom(func(a, b): return a.u < b.u)
	var u := clampf(float(ride.t) / float(ride.dur), 0.0, 1.0)
	return {"title": "MAG-TRAIN", "u": smoothstep(0.0, 1.0, u), "left": float(ride.dur) * (1.0 - u), "stops": ride.stops,
		"stage": {"ride": "ride", "open": "off", "out": "off"}.get(_train(ride.at).stage, "aboard")}

func _train(at: String) -> Carriage:
	if not trains.has(at):
		var c := Carriage.new("train", "vx_city_train", "vx_city_traindoor", trains.size() * 2 + 1)
		c.p = Vector2(map.stops[at].x, float(map.get("train_y", TRAIN_Y)))
		c.z = ground_lift(c.p)
		trains[at] = c
	return trains[at]

func _ride_step(dt: float):
	var car := _train(ride.at)
	if car.riding():
		ride.t = float(ride.t) + dt * (3.0 if Input.is_action_pressed("interact") and float(ride.t) > 0.6 else 1.0)
		var u := clampf(float(ride.t) / float(ride.dur), 0.0, 1.0)
		car.p.x = lerpf(ride.from.x, ride.to.x, smoothstep(0.0, 1.0, u))
		car.z = ground_lift(car.p)
		car.carry(player)
		if u >= 1.0:
			car.arrive()
			g.audio.play("clamp", Vector2.ZERO)
	car.step(dt, player)
	if car.sound != "":
		g.audio.play(car.sound, Vector2.ZERO, -8.0)
	if not car.busy():
		trains.erase(ride.at)             # it is the other platform's train now
		trains[ride.d] = car
		_ride_end(player.p)

func _ride_end(p: Vector2):
	player.p = p
	player.face = PI * 0.5
	opts.district = ride.d
	ride = {}

## The trains that stand at the platforms open their doors as you come near.
func _trains_step(dt: float):
	for at in map.stops if ride.is_empty() else {}:
		var c := _train(at)
		var by: bool = absf(c.p.x - player.p.x) < 150.0 and absf(c.p.y - player.p.y) < 130.0
		if by or c.k > 0.0:
			c.step(dt, player, by)
			if c.sound != "":
				g.audio.play(c.sound, Vector2.ZERO, -10.0)

func _trains_draw(v):
	for at in map.stops:
		if not ride.is_empty() and at != ride.at and (at == ride.d or _train(ride.at).riding()):
			continue                      # one track: nobody stands in your way
		var c := _train(at)
		var glow := Color(0, 0, 0.14 if _by_train() and near.k.p == c.p else 0.0, 1)      # yours to press
		for e in [-1.0, 1.0]:
			var p := c.p + Vector2(e * CityGen.TRAIN_CAR, 0)
			if visible_at(p, 200.0):
				v.put("vx_city_train_nose", p, 0.0 if e > 0.0 else PI, 1.0, glow, c.z, c.order())
		if visible_at(c.p, 200.0):
			c.draw(v, glow)
			c.light(v, Color(0.5, 0.9, 1.0))
		if c.riding():
			v.add_light(c.p + Vector2(signf(ride.to.x - ride.from.x) * 300.0, 0), c.z + 24.0, 170.0, Color(0.8, 0.95, 1.0), 1.4)

## The district you're in, in a capital: port, market or show ("" elsewhere).
func district_now() -> String:
	return str(CityForm.area_at(map, player.p).get("d", "")) if map.has("areas") else str(map.get("district", "") if str(map.kind) == "city" else "")

## Light and sky per body: Terra under a high morning sun, Selka in hard
## airless light with black shadows and Terra overhead.
func site_look() -> Dictionary:
	var lk := _base_look()
	if str(map.get("kind", "")) == "city":
		return _city_look()
	# v0.48 capital cities stand on every kind of world: tint the sky, the
	# far ranges and the rock to the planet's type
	var tints := {
		"desert": {"zenith": Color(0.42, 0.5, 0.66), "haze": Color(0.9, 0.8, 0.64), "ranges": Color(0.62, 0.46, 0.32), "rock_tint": Color(1.12, 0.94, 0.76)},
		"metallic": {"zenith": Color(0.4, 0.46, 0.58), "haze": Color(0.84, 0.78, 0.66), "ranges": Color(0.55, 0.47, 0.36), "rock_tint": Color(1.08, 0.98, 0.82)},
		"volcanic": {"zenith": Color(0.3, 0.17, 0.14), "haze": Color(0.74, 0.46, 0.3), "ranges": Color(0.32, 0.2, 0.18), "rock_tint": Color(0.82, 0.74, 0.72), "rim_col": Color(1.0, 0.55, 0.3)},
		"toxic": {"zenith": Color(0.28, 0.34, 0.12), "haze": Color(0.68, 0.72, 0.38), "ranges": Color(0.36, 0.4, 0.2), "rock_tint": Color(0.92, 0.96, 0.8)},
		"frozen": {"zenith": Color(0.34, 0.55, 0.82), "haze": Color(0.88, 0.93, 0.98), "ranges": Color(0.62, 0.7, 0.8), "rock_tint": Color(0.9, 0.96, 1.06)},
		"ocean": {"zenith": Color(0.18, 0.4, 0.74), "haze": Color(0.7, 0.82, 0.92)},
		"crystalline": {"zenith": Color(0.06, 0.02, 0.1), "haze": Color(0.2, 0.1, 0.28), "rock_tint": Color(0.96, 0.86, 1.12)},
		"anomalous": {"zenith": Color(0.08, 0.01, 0.08), "haze": Color(0.26, 0.08, 0.22), "rock_tint": Color(0.98, 0.84, 1.04)},
	}
	lk.merge(tints.get(str(site.get("ptype", "")), {}), true)
	lk.merge(map.land.get("look", {}), true)
	return lk

## v0.153 cosy lighting in the capitals (src/art/interior_light.gd): every
## street lamp of the district painted once into a light map for the ground
## and everything on it, the neon cyan of the city's look with warm amber
## and magenta pools mixed in, so the streets glow in colour between the
## dark towers instead of a few live lamps around you.
const CITY_POOLS := preload("res://src/planets/city_air.gd").POOLS

func city_light():
	var lm := InteriorLight.Map.new(Rect2(0, 0, Gen.W * Gen.T, Gen.H * Gen.T), 10.0 if not bool(map.get("whole", false)) else 18.0)
	var i := 0
	for l in map.lamps:
		var h := absi(int(l.x * 7.0 + l.y * 13.0) / 24) + i
		if map.get("shop_lamps", []).has(l):
			lm.pool(l, 150.0, Color(1.0, 0.76, 0.46), 2.2)     # warm and cosy inside, neon outside
		else:
			lm.pool(l, 160.0, CITY_POOLS[h % CITY_POOLS.size()], 1.0)
		i += 1
	lmap = lm
	lm.apply(terrain.live.material, 1.15)
	lm.apply(vox.material, 1.15)

## v0.94 cyberpunk capitals: always night, a dark sky tinted by the
## planet's type, dim moonlight, and the neon doing the lighting.
func _city_look() -> Dictionary:
	var lk := {"sun_dir": Vector3(-0.55, 0.3, 0.78), "sun_col": Color(1.0, 0.72, 0.62), "sun_power": 0.5, "amb_col": Color(0.17, 0.16, 0.27),
		"fill_col": Color(0.26, 0.23, 0.38), "rim_col": Color(0.95, 0.35, 0.85), "rock_tint": Color(1, 1, 1),
		"zenith": Color(0.02, 0.02, 0.06), "haze": Color(0.2, 0.1, 0.28), "ranges": Color(0.08, 0.06, 0.14), "fog": Color(0.12, 0.06, 0.2, 0.0),
		"lamp": Color(0.55, 0.9, 1.0), "lamp_k": 1.1}
	var haze := {"desert": Color(0.34, 0.2, 0.1), "metallic": Color(0.3, 0.22, 0.14), "volcanic": Color(0.38, 0.1, 0.06), "toxic": Color(0.16, 0.24, 0.08),
		"frozen": Color(0.1, 0.22, 0.32), "ocean": Color(0.06, 0.16, 0.3), "crystalline": Color(0.24, 0.08, 0.32), "anomalous": Color(0.3, 0.05, 0.22)}
	var pt := str(site.get("ptype", ""))
	if haze.has(pt):
		lk.haze = haze[pt]
	if int(map.biome) == 1:
		lk.zenith = Color(0.0, 0.0, 0.01)
		lk.haze = (lk.haze as Color).darkened(0.5)
	return lk

## Missions pass 2: a contract site sets its own hour and mood, so a job
## never looks like a plain visit. A bandit camp at dusk round its fires,
## a bunker raid at night under cold floodlights, a cave in grey overcast
## gloom with lanterns at the mouth, a crash under a smoky red sky with the
## wreck still burning. Airless worlds keep their black sky.
## First light, over whatever a mission's place looks like (contract key `dawn`).
const DAWN := {"sun_dir": Vector3(0.82, 0.24, 0.5), "sun_col": Color(1.0, 0.78, 0.66), "sun_power": 0.56, "amb_col": Color(0.15, 0.18, 0.27), "fill_col": Color(0.28, 0.32, 0.43),
	"rim_col": Color(1.0, 0.74, 0.6), "zenith": Color(0.24, 0.32, 0.52), "haze": Color(0.95, 0.72, 0.62), "ranges": Color(0.34, 0.35, 0.47), "fog": Color(0.72, 0.68, 0.72, 0.6)}
const MISSION_LOOKS := {
	# a base on a plateau at dusk: the sun behind the cliff, their lamps already lit
	"fortress": {"sun_dir": Vector3(-0.78, 0.3, 0.55), "sun_col": Color(1.0, 0.66, 0.44), "sun_power": 0.72, "amb_col": Color(0.17, 0.17, 0.25),
		"fill_col": Color(0.3, 0.28, 0.38), "rim_col": Color(1.0, 0.6, 0.36), "zenith": Color(0.15, 0.18, 0.38), "haze": Color(0.88, 0.52, 0.4),
		"ranges": Color(0.3, 0.23, 0.32), "fog": Color(0.82, 0.52, 0.42, 0.45), "lamp": Color(1.0, 0.76, 0.46), "lamp_k": 1.1, "lamp_r": 170.0},
	# where a warship came down: a pale sun through its smoke
	"fallen": {"sun_dir": Vector3(-0.62, 0.36, 0.7), "sun_col": Color(1.0, 0.82, 0.62), "sun_power": 0.8, "amb_col": Color(0.19, 0.19, 0.24),
		"fill_col": Color(0.32, 0.31, 0.36), "rim_col": Color(1.0, 0.72, 0.46), "zenith": Color(0.3, 0.33, 0.42), "haze": Color(0.8, 0.66, 0.54),
		"ranges": Color(0.4, 0.35, 0.35), "fog": Color(0.72, 0.6, 0.52, 0.6), "lamp": Color(1.0, 0.66, 0.36), "lamp_k": 0.9, "lamp_r": 150.0},
	# a village as the lamps come on: a low red sun, blue in the shadows
	"settlement": {"sun_dir": Vector3(-0.8, 0.26, 0.54), "sun_col": Color(1.0, 0.7, 0.48), "sun_power": 0.7, "amb_col": Color(0.17, 0.16, 0.24),
		"fill_col": Color(0.3, 0.27, 0.36), "rim_col": Color(1.0, 0.62, 0.38), "zenith": Color(0.18, 0.18, 0.38), "haze": Color(0.92, 0.58, 0.42),
		"ranges": Color(0.34, 0.25, 0.32), "fog": Color(0.85, 0.55, 0.42, 0.45), "lamp": Color(1.0, 0.7, 0.36), "lamp_k": 1.0, "lamp_r": 150.0},
	# a gorge at midday heat: hard light down one wall, cool shade under the other
	"gorge": {"sun_dir": Vector3(-0.5, 0.42, 0.76), "sun_col": Color(1.0, 0.9, 0.74), "sun_power": 0.95, "amb_col": Color(0.2, 0.2, 0.26),
		"fill_col": Color(0.33, 0.31, 0.34), "rim_col": Color(1.0, 0.8, 0.52), "zenith": Color(0.28, 0.42, 0.62), "haze": Color(0.92, 0.8, 0.64),
		"ranges": Color(0.52, 0.42, 0.36), "fog": Color(0.92, 0.8, 0.64, 0.5), "lamp": Color(1.0, 0.72, 0.4), "lamp_k": 0.6, "lamp_r": 130.0},
	# a giant's den late in the day: long shadows, warm air, dust on the skyline
	"den": {"sun_dir": Vector3(-0.72, 0.3, 0.63), "sun_col": Color(1.0, 0.84, 0.62), "sun_power": 0.95, "amb_col": Color(0.24, 0.21, 0.25),
		"fill_col": Color(0.36, 0.32, 0.36), "rim_col": Color(1.0, 0.72, 0.42), "zenith": Color(0.32, 0.34, 0.5), "haze": Color(0.96, 0.72, 0.5),
		"ranges": Color(0.5, 0.35, 0.3), "fog": Color(0.95, 0.7, 0.48, 0.5), "lamp": Color(1.0, 0.65, 0.3), "lamp_k": 0.7, "lamp_r": 140.0},
	# ... and an Ice kraken's: the hour after sunset, blue on blue, what is under the ice brighter than the sky
	"den_ice": {"sun_dir": Vector3(-0.62, 0.42, 0.62), "sun_col": Color(0.84, 0.90, 1.0), "sun_power": 0.74, "amb_col": Color(0.17, 0.20, 0.27),
		"fill_col": Color(0.27, 0.33, 0.42), "rim_col": Color(0.6, 0.8, 1.0), "zenith": Color(0.05, 0.08, 0.2), "haze": Color(0.42, 0.5, 0.68),
		"ranges": Color(0.2, 0.27, 0.4), "fog": Color(0.45, 0.55, 0.72, 0.5), "lamp": Color(1.0, 0.68, 0.34), "lamp_k": 1.1, "lamp_r": 160.0},
	# ... and a Storm ray's: under the thunderhead, slate light with a yellow band low in the west
	"den_storm": {"sun_dir": Vector3(-0.60, 0.36, 0.70), "sun_col": Color(0.80, 0.84, 0.95), "sun_power": 0.62, "amb_col": Color(0.15, 0.16, 0.22),
		"fill_col": Color(0.25, 0.28, 0.36), "rim_col": Color(0.86, 0.80, 0.62), "zenith": Color(0.06, 0.07, 0.12), "haze": Color(0.38, 0.38, 0.42),
		"ranges": Color(0.17, 0.17, 0.22), "fog": Color(0.30, 0.31, 0.37, 0.55), "lamp": Color(1.0, 0.68, 0.34), "lamp_k": 1.1, "lamp_r": 160.0},
	# ... and a Volcano crab's: under its own smoke, dim ashen light, the lava brighter than the sky
	"den_lava": {"sun_dir": Vector3(-0.62, 0.36, 0.70), "sun_col": Color(0.98, 0.82, 0.70), "sun_power": 0.70, "amb_col": Color(0.20, 0.16, 0.18),
		"fill_col": Color(0.36, 0.26, 0.25), "rim_col": Color(1.0, 0.56, 0.28), "zenith": Color(0.12, 0.08, 0.11), "haze": Color(0.62, 0.32, 0.22),
		"ranges": Color(0.22, 0.14, 0.15), "fog": Color(0.48, 0.28, 0.22, 0.5), "lamp": Color(1.0, 0.6, 0.3), "lamp_k": 1.0, "lamp_r": 160.0},
	# ... and a Stiltwalker's: deep wood late in the day, warm light coming in low between the trunks
	"den_wood": {"sun_dir": Vector3(-0.66, 0.34, 0.67), "sun_col": Color(1.0, 0.88, 0.62), "sun_power": 0.86, "amb_col": Color(0.17, 0.22, 0.20),
		"fill_col": Color(0.26, 0.34, 0.30), "rim_col": Color(1.0, 0.86, 0.5), "zenith": Color(0.12, 0.22, 0.24), "haze": Color(0.62, 0.72, 0.5),
		"ranges": Color(0.16, 0.26, 0.2), "fog": Color(0.55, 0.68, 0.48, 0.5), "lamp": Color(1.0, 0.68, 0.34), "lamp_k": 0.95, "lamp_r": 150.0},
	# ... and the giant stag's: the last blue of the evening, so its own light is the brightest thing there
	"den_meadow": {"sun_dir": Vector3(-0.62, 0.30, 0.72), "sun_col": Color(0.96, 0.88, 1.0), "sun_power": 0.72, "amb_col": Color(0.20, 0.20, 0.29),
		"fill_col": Color(0.31, 0.29, 0.42), "rim_col": Color(0.74, 0.70, 1.0), "zenith": Color(0.07, 0.07, 0.2), "haze": Color(0.40, 0.33, 0.62),
		"ranges": Color(0.15, 0.13, 0.28), "fog": Color(0.38, 0.32, 0.62, 0.5), "lamp": Color(1.0, 0.68, 0.40), "lamp_k": 1.0, "lamp_r": 150.0},
	"camp": {"sun_dir": Vector3(-0.86, 0.12, 0.5), "sun_col": Color(1.0, 0.56, 0.32), "sun_power": 0.55, "amb_col": Color(0.12, 0.1, 0.16),
		"fill_col": Color(0.25, 0.2, 0.28), "rim_col": Color(1.0, 0.5, 0.25), "zenith": Color(0.16, 0.12, 0.3), "haze": Color(0.95, 0.52, 0.3),
		"ranges": Color(0.3, 0.2, 0.25), "fog": Color(0.9, 0.5, 0.3, 0.4), "lamp": Color(1.0, 0.55, 0.2), "lamp_k": 1.0, "lamp_r": 170.0},
	"bunker": {"sun_dir": Vector3(0.4, 0.35, 0.85), "sun_col": Color(0.55, 0.65, 0.95), "sun_power": 0.35, "amb_col": Color(0.06, 0.07, 0.12),
		"fill_col": Color(0.15, 0.17, 0.25), "rim_col": Color(0.5, 0.6, 1.0), "zenith": Color(0.01, 0.02, 0.06), "haze": Color(0.1, 0.12, 0.2),
		"ranges": Color(0.08, 0.1, 0.15), "fog": Color(0.1, 0.12, 0.2, 0.3), "lamp": Color(0.9, 0.95, 1.0), "lamp_k": 1.2, "lamp_r": 210.0},
	"cave": {"sun_dir": Vector3(-0.3, 0.4, 0.86), "sun_col": Color(0.75, 0.8, 0.78), "sun_power": 0.45, "amb_col": Color(0.13, 0.15, 0.15),
		"fill_col": Color(0.25, 0.28, 0.28), "rim_col": Color(0.6, 0.8, 0.7), "zenith": Color(0.32, 0.36, 0.38), "haze": Color(0.55, 0.6, 0.58),
		"ranges": Color(0.3, 0.34, 0.34), "fog": Color(0.55, 0.6, 0.58, 0.75), "lamp": Color(1.0, 0.65, 0.3), "lamp_k": 0.95, "lamp_r": 140.0},
	"crash": {"sun_dir": Vector3(-0.7, 0.2, 0.68), "sun_col": Color(1.0, 0.62, 0.4), "sun_power": 0.7, "amb_col": Color(0.16, 0.12, 0.12),
		"fill_col": Color(0.3, 0.22, 0.2), "rim_col": Color(1.0, 0.45, 0.2), "zenith": Color(0.35, 0.25, 0.25), "haze": Color(0.7, 0.45, 0.35),
		"ranges": Color(0.35, 0.26, 0.24), "fog": Color(0.6, 0.4, 0.32, 0.6), "lamp": Color(1.0, 0.45, 0.15), "lamp_k": 1.1, "lamp_r": 160.0},
}

## The air out here (art/air.gd): sun coming down between the trees, clouds
## going over open ground, and in a capital the neon standing in wet air and
## on wet streets. [clouds, rays, dust] by what grows there; the hour and the
## mist's colour come from the look.
const WILD_AIRS := {"meadow": [0.34, 0.25, 0.25], "woodland": [0.2, 0.75, 0.5], "savanna": [0.3, 0.3, 0.4], "marsh": [0.22, 0.55, 0.5],
	"beach": [0.24, 0.2, 0.0], "jungle": [0.14, 0.95, 0.6], "desert": [0.12, 0.0, 0.3], "oasis": [0.12, 0.35, 0.3], "badlands": [0.26, 0.15, 0.3],
	"ironwood": [0.28, 0.35, 0.4], "ashland": [0.36, 0.0, 0.6], "emberwood": [0.26, 0.4, 0.7], "fungal": [0.22, 0.6, 0.9], "mire": [0.3, 0.5, 0.7],
	"snowfield": [0.34, 0.1, 0.35], "taiga": [0.24, 0.6, 0.4], "tundra": [0.36, 0.15, 0.2], "crystal": [0.18, 0.4, 0.7], "glowwild": [0.12, 0.45, 1.0], "crags": [0.2, 0.2, 0.2]}
const DRY_CITIES := ["desert", "metallic", "volcanic"]          # it hasn't rained here in years
func air_mood() -> Dictionary:
	if map.has("areas"):
		return {"glow": 1.0, "life": 1.4, "haze": 0.18, "haze_col": (look.haze as Color).lerp(Color(1.0, 0.8, 0.95), 0.45), "bleed": 0.35, "motes": 0.3, "edge": 0.34,
			"wet": 0.12 if str(site.get("ptype", "")) in DRY_CITIES else 0.85, "hush": str(mission.type) == "none"}
	if int(map.biome) == 1:
		return {"haze": 0.0, "edge": 0.34}             # no air to hang in
	var a: Array = WILD_AIRS.get(Biomes.key_of(site), [0.2, 0.2, 0.2])
	var clear := 1.0 - float(wx.strength)
	var day := clampf(float(look.sun_power) * 2.2 - 0.6, 0.0, 1.0) * clear
	if outpost_day or hours != null:                   # no shafts of sun at night
		day *= clampf(float((self.day if outpost_day else hours).sun), 0.0, 1.0)
	return {"clouds": float(a[0]) * day, "rays": float(a[1]) * day, "motes": float(a[2]) * clear,
		"haze_col": (look.haze as Color).lerp(look.sun_col, 0.5), "haze": 0.08 + 0.1 * float(a[1]) * clear}

func mission_look(lk: Dictionary):
	var kind := str(map.get("kind", ""))
	if kind == "den" and str(map.get("beast", "")) == "kraken":
		kind = "den_ice"
	elif kind == "den" and str(map.get("beast", "")) == "ray":
		kind = "den_storm"
	elif kind == "den" and str(map.get("beast", "")) == "crab":
		kind = "den_lava"
	elif kind == "den" and str(map.get("beast", "")) == "stilt":
		kind = "den_wood"
	elif kind == "den" and str(map.get("beast", "")) == "stag":
		kind = "den_meadow"
	var ml: Dictionary = MISSION_LOOKS.get(kind, {})
	if ml.is_empty():
		return
	var airless := int(map.biome) == 1
	for k in ml:
		if k in ["zenith", "haze", "ranges", "fog"]:
			if airless:
				continue
			# keep a little of the planet's own colour
			lk[k] = (lk.get(k, ml[k]) as Color).lerp(ml[k], 0.75)
		else:
			lk[k] = ml[k]
	var fires: Array = []
	if kind == "crash" and map.has("wreck"):
		var c: Vector2 = map.wreck.p
		for off in [Vector2(-70, -10), Vector2(50, 20), Vector2(110, -30), Vector2(-20, 45)]:
			fires.append(c + off.rotated(float(map.wreck.a)))
	elif kind == "fallen":
		var gp: Vector2 = map.fallen.gap
		fires.append_array([gp + Vector2(-60, -90), gp + Vector2(20, 120), Vector2(map.fallen.front.position.x + 40.0, gp.y + 150.0), Vector2(map.fallen.back.end.x + 60.0, gp.y - 40.0)])
	elif kind == "camp" and map.has("camp"):
		fires.append(Vector2(map.camp.get_center()) * T)
	lk.fires = fires
	if bool(contract.get("dawn", false)):
		for k in DAWN:
			if not (airless and k in ["zenith", "haze", "ranges", "fog"]):
				lk[k] = DAWN[k]

func _base_look() -> Dictionary:
	if int(map.biome) == 1:
		return {"sun_dir": Vector3(-0.66, 0.22, 0.72), "sun_col": Color(1.0, 0.98, 0.94), "sun_power": 1.05, "amb_col": Color(0.1, 0.105, 0.13),
			"fill_col": Color(0.2, 0.21, 0.25), "rim_col": Color(0.9, 0.85, 0.8), "rock_tint": Color(0.86, 0.86, 0.88),
			"zenith": Color(0.01, 0.01, 0.02), "haze": Color(0.07, 0.07, 0.08), "ranges": Color(0.3, 0.3, 0.32), "fog": Color(0.05, 0.05, 0.06, 0.0),
			"lamp": Color(1.0, 0.82, 0.55), "lamp_k": 0.9}
	return {"sun_dir": Vector3(-0.62, 0.28, 0.73), "sun_col": Color(1.0, 0.95, 0.85), "sun_power": 0.85, "amb_col": Color(0.2, 0.24, 0.31),
		"fill_col": Color(0.3, 0.33, 0.38), "rim_col": Color(1.0, 0.72, 0.45), "rock_tint": Color(1.05, 0.95, 0.85),
		"zenith": Color(0.2, 0.42, 0.72), "haze": Color(0.74, 0.83, 0.9), "ranges": Color(0.38, 0.5, 0.6), "fog": Color(0.74, 0.83, 0.9, 0.6),
		"lamp": Color(1.0, 0.85, 0.6), "lamp_k": 0.35}

# ------------------------------------------------------- weather, mech

## v0.84 surface weather: the storm veil over the world (weather.gd).
func _weather_setup():
	wx = Weather.state(site, float(g.S.get("play_time", 0.0))) if giant == null or giant.rain() < 0.0 else {"kind": "thunder", "phase": "storm", "strength": 0.0, "left": 0.0}
	veil = ColorRect.new()
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = WEATHER_SHADER
	veil.material = sm
	veil.visible = false
	var kd: Dictionary = Weather.info(str(wx.kind))
	if not kd.is_empty():
		sm.set_shader_parameter("col", kd.col)
		sm.set_shader_parameter("streak", kd.streak)
		sm.set_shader_parameter("wind", kd.wind)
		sm.set_shader_parameter("speed", float(kd.speed))
		sm.set_shader_parameter("streak_len", float(kd.len))
		sm.set_shader_parameter("ember", 1.0 if kd.get("ember", false) else 0.0)
	add_child(veil)
	var args := OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == "--surface-storm":
			_dev_storm = clampf(float(args[i + 1]), 0.0, 1.0)

var _dev_storm := -1.0            # dev: --surface-storm 0..1 holds the storm at that strength

const CITY_STORM := 0.15
const STORM_JOB := 0.8
const CLIFF_STORM := 0.2

func _weather_step():
	wx = Weather.state(site, float(g.S.get("play_time", 0.0)))
	if _dev_storm >= 0.0 and str(wx.kind) != "":
		wx.strength = _dev_storm
		wx.phase = "storm" if _dev_storm > 0.0 else "calm"
	elif str(wx.kind) != "" and bool(contract.get("storm", false)):
		wx.strength = maxf(float(wx.strength), STORM_JOB)      # this one was always going to be wet
		wx.phase = "storm"
	if giant != null and giant.rain() >= 0.0:
		wx = {"kind": "thunder", "phase": "storm", "strength": giant.rain(), "left": 0.0}
	if map.has("areas"):
		wx.strength = float(wx.strength) * CITY_STORM      # the walls and towers of a capital break the storm
	elif map.has("platform"):
		wx.strength = float(wx.strength) * CLIFF_STORM     # every wind-up has to be read, storm or not
	if duel.hush > 0.0:
		wx.strength = float(wx.strength) * (1.0 - 0.92 * duel.hush)      # and it holds off while a boss fights you
	if veil == null:
		return
	var s := float(wx.strength)
	veil.visible = s > 0.01
	if not veil.visible:
		return
	var vs := get_viewport_rect().size
	veil.size = vs
	var sm: ShaderMaterial = veil.material
	var pc: Vector2 = world.position + (player.p - Vector2(0, (GUN_H + ground_lift(player.p)) * vox.view_tan)) * world.scale
	sm.set_shader_parameter("strength", s)
	sm.set_shader_parameter("centre", pc)
	sm.set_shader_parameter("clear_r", see_r() * world.scale.x * 0.6)
	sm.set_shader_parameter("size", vs)
	sm.set_shader_parameter("t", t)

## How far you and they can see in this weather (1 on a clear day).
func see_mult() -> float:
	return Weather.see_mult(str(wx.kind), float(wx.strength))

## the mech rides down in your ship's bay (ground_kit.gd).
func _spawn_mech():
	mech = street.vehicle() if street != null else null
	if mech != null:
		return
	if "--surface-mech" in OS.get_cmdline_user_args():
		# dev: a mech on the ground whatever you fly, for review shots
		g.sites.kit.rv().owned = true
		g.sites.kit.rv().wrecked = false
		mech = Mech.new(self, _free_spot(ramp_p + Vector2(64.0, 6.0), Mech.R), -PI * 0.5)
		if "--surface-drive" in OS.get_cmdline_user_args() and not ore_nodes.is_empty():
			# dev: strapped in, the drill on the first ore node
			var o: Dictionary = ore_nodes[0]
			mech.p = _free_spot(o.p + Vector2(-34.0, 6.0))
			mech.ang = (o.p - mech.p).angle()
			mech.board()
			mech.start_arm(o)
		return
	var own: bool = g.get("sites") != null and g.sites.kit.deploys() and not bool(g.sites.kit.rv().wrecked) \
		and not (g.get("landing") != null and g.landing.shuttle())
	if not own and not FieldJobs.LENDS.has(str(contract.get("type", ""))):
		return
	var at: Vector2 = _free_spot(ramp_p + Vector2(64.0, 6.0), Mech.R)
	mech = Mech.new(self, at, -PI * 0.5)
	mech.lent = not own              # the client left one for the job

func driving() -> bool:
	return mech != null and mech.driving

# ------------------------------------------------------------- generation

func generate():
	for r in map.rooms:
		rooms.append(r)
	if rooms.is_empty():
		rooms.append(Rect2i(Gen.tile_of(map.focus) - Vector2i(10, 6), Vector2i(20, 12)))
	solids = (map.solids as Array).duplicate()
	covers = (map.covers as Array).duplicate()
	for pr in map.props:
		var nm := Lively.varied(pr[0], pr[1], str(map.get("style", "")))
		if nm != pr[0]:
			pr = (pr as Array).duplicate()
			pr[0] = nm
		props.append(pr)
	for k in map.kiosks:
		if str(k.kind) == "sf_train" and map.has("stops"):     # one train, one picker
			k = (k as Dictionary).duplicate()
			k.label = "Mag-train · Pick a stop"
		kiosks.append(k)
		if k.has("zone") and g != null:
			props.append_array(ShopSigns.city(g, k, site))
	CityAdverts.put(self)
	for o in map.ore:
		ore_nodes.append((o as Dictionary).duplicate())
	var strip: bool = g.sites.stripped(str(site.key))
	for s in map.salvage:
		var d: Dictionary = (s as Dictionary).duplicate()
		d.done = strip
		d.t = 0.0
		salvage_pts.append(d)
	for c in map.crates:
		crates.append({"p": c.p, "rare": c.rare, "open": false})
	if contract.is_empty() and not crates.is_empty():
		mission["crates"] = g.sites.opened(str(site.key))      # what you emptied stays empty for a while
	restore_crates()
	var town: bool = map.has("keepers")       # a capital city, not an outpost
	var mix: Dictionary = Neighbours.mix(g, int(g.db.system_of(int(g.S.current)))) if g != null and g.get("S") != null else {}
	for p in map.npcs:
		var nd := {"p": p, "to": p, "face": rng.randf() * TAU, "walk": 0.0, "wait": rng.randf_range(0.0, 3.0), "moving": false,
			"model": "plate" if npcs.size() % 4 == 0 and not town else "folk"}
		var nk := npcs.size()
		nd["folk"] = Neighbours.make(mix, ("officer" if nk % 8 == 3 else "town") if town else ["officer", "engineer", "dockhand", "flannel", "medic", "engineer"][nk % 6], int(site.seed) % 100003 + nk * 31)
		if nd.model == "plate":
			var si := int(g.db.system_of(int(g.S.current))) if g != null and g.get("S") != null else -1
			var st: Dictionary = FactionStyle.station(FactionStyle.station_key(g, si))
			var kit := str(st.crowd.get("plate", "brace"))
			nd["plate"] = {"set": kit if kit in Suits.SETS else "brace", "cloth": Folk.near(Color(str(st.hall)))}
		for z in map.get("npc_zones", []):
			if (z as Rect2).grow(4.0).has_point(p):
				nd.zone = z
				break
		nd["id"] = npcs.size()
		npcs.append(nd)
	npcs = npcs.filter(func(n): return not g.crew.st().hired.has(g.crew.key_of(self, n)))      # who joined your crew
	_showcase()
	_stands()
	_place_ship()
	exit_p = ramp_p
	player.p = ramp_p + Vector2(18, 10)
	everyday = Everyday.new(g, self)
	if (map.pads as Array).is_empty() and map.has("train_p"):
		player.p = map.train_p
	elif map.has("stops"):
		var to := district_for(opts)
		if to != "port" or str(opts.get("spot", "")) == "train":
			player.p = map.stops[to]
	_traffic_setup()
	# who's here: the site's own trouble, more of it for a contract
	var tier := tier_n()
	var hostile := str(site.get("foe", "")) != "" and not nofire
	var n_extra := 0
	if not contract.is_empty():
		hostile = true
		# v0.47: the playtest found sites trivial past tier 1 (no damage taken
		# with mid-game gear), so a contract brings two more per tier, spread
		# over the site's trouble spots, with the tier's share of heavies,
		# snipers and drones
		n_extra = tier * 2 + maxi(0, tier - 3) * 2     # Veteran and Elite bring a crowd
	if StreetJobs.TYPES.has(str(contract.get("type", ""))):
		hostile = false             # nobody has drawn a gun yet (street_jobs.gd)
	if FieldJobs.wants(self):
		hostile = false             # they come in their own time (field_jobs.gd)
	if str(contract.get("type", "")) == "hunt":
		hostile = false             # the animals have the place to themselves (hunting.gd)
	if str(contract.get("type", "")) == "survey":
		hostile = false
	if contract.has("story_job"):
		hostile = str(contract.type) in ["clear", "bounty", "rescue", "salvage"] and int(contract.get("beasts", 0)) <= 0 and not contract.get("quiet", false)
		_story_crew()
	if hostile:
		for f in map.foes:
			spawn_enemy(f.p, int(f.room), "?" if not contract.is_empty() else "")
		for k in range(n_extra):
			var ri := rng.randi() % rooms.size()
			var r: Rect2i = rooms[ri]
			spawn_enemy(Vector2((r.position.x + rng.randf_range(1.0, r.size.x - 1.0)) * T, (r.position.y + rng.randf_range(1.0, r.size.y - 1.0)) * T), ri)
	# the contract's objective
	var ty := str(contract.get("type", "none"))
	if contract.has("item"):                # one of your crew came for something (crew_tales_own.gd)
		ty = "fetch"
	match ty:
		"fetch":
			var sp: Vector2 = map.boss_p if map.boss_p != Vector2.ZERO else (map.wreck.p if map.has("wreck") else map.focus)
			objective = {"kind": "fetch", "p": clear_spot(sp + Vector2(0, 14)), "done": false, "taken": false}
		"bounty":
			objective = {"kind": "bounty", "p": map.boss_p, "done": false, "taken": false}
			var b := spawn_enemy(map.boss_p, 0, "")
			b.boss = true
			b.hp = float(foe.hp) * 4.0 + 60.0 * tier
			b.max_hp = b.hp
			b.dmg = float(foe.dmg) * 1.5
			b.name = str(contract.get("boss", "The boss"))
			g.bosses.fit(b, contract)
		"rescue":
			var sp: Vector2 = map.survivors[0] if not (map.survivors as Array).is_empty() else map.boss_p
			objective = {"kind": "rescue", "p": sp, "done": false, "taken": false}
			crew = {"p": sp, "following": false, "face": 0.0, "walk": 0.0, "moving": false}
			if str(contract.get("race", "")) != "":
				crew.folk = Neighbours.of(str(contract.race), "town", int(contract.seed))
			elif Cast.key_of(str(contract.get("passenger", ""))) != "":
				crew.folk = Cast.person(Cast.key_of(str(contract.passenger)))
		"salvage":
			objective = {"kind": "salvage", "p": map.wreck.p if map.has("wreck") else map.focus, "done": false, "taken": false}
			for s in salvage_pts:
				s.done = false
				if str(s.kind) == "box" and str(contract.get("box", "")) != "":
					s.label = str(contract.box)
			var names: Array = contract.get("parts", [])      # what a story has you take instead
			for i in range(mini(names.size(), salvage_pts.size())):
				if str(salvage_pts[i].kind) == "part":
					salvage_pts[i].label = str(names[i])
		"clear":
			objective = {"kind": "clear", "p": map.focus, "done": false, "taken": false}
		"hunt":
			objective = {"kind": "hunt", "p": map.focus, "done": false, "taken": false}
		"survey":
			objective = {"kind": "survey", "p": map.focus, "done": false, "taken": false}
		_:
			objective = {"kind": "none", "p": map.focus, "done": true, "taken": false}
	# v0.83 your outpost: raiders on the plot are the fight
	if str(site.get("kind", "")) == "claim":
		claim_wi = int(site.get("claim_wi", -1))
		claim_rev = int(g.outposts.rev)
		raid_on = int(site.get("raiders", 0)) > 0 and contract.is_empty()
		if raid_on:
			objective = {"kind": "clear", "p": map.boss_p, "done": false, "taken": false, "raid": true}
			var tk: int = g.outposts.turret_kills(claim_wi)
			g.notify(("Your turrets took out %d raiders. " % tk if tk > 0 else "") + "Clear the rest off your claim!", Color("#ff6a5a"))

## Neutral people a story puts at the site (story.gd land_contract): the first
## is crew_who, the rest crew_as. They talk; nobody shoots.
func _story_crew():
	var at: Vector2 = map.wreck.p if map.has("wreck") else map.focus
	for i in range(int(contract.get("crew", 0))):
		var p := _free_spot(at + Vector2((i - 1) * 46.0, 88.0 + 16.0 * (i % 2)))
		npcs.append({"p": p, "to": p, "face": -PI * 0.5 + i * 0.6, "walk": 0.0, "wait": 3.0 + i, "moving": false, "model": str(contract.get("crew_model", "vx_chr_rust")),
			"zone": Rect2(p - Vector2(30, 14), Vector2(60, 28)), "says": contract.get("crew_says", [])})
		if i == 0 and Cast.key_of(str(contract.get("crew_who", "Dagny Brack"))) != "":
			npcs[-1].model = "folk"
			npcs[-1].folk = Cast.person(Cast.key_of(str(contract.get("crew_who", "Dagny Brack"))))

## Capital showroom: the maker's hulls on the display platforms, scaled to
## fit (smallest class first, so the line-up reads S, M, L).
func _showcase():
	showcase = []
	if not map.has("displays") or g.get("sites") == null:
		return
	var mk: String = g.sites.capitals.maker(g.db.system_of(g.sites.planet_of(site)))
	var pick: Array = []
	for cls in ["S", "M", "L"]:
		for i in range(g.db.data.HULLS.size()):
			var h: Dictionary = g.db.hull(i)
			if str(h.get("cls", "")) == cls and g.sites.capitals.maker_builds(mk, i) and not pick.has(i):
				pick.append(i)
				break
	for i in range(g.db.data.HULLS.size()):
		if pick.size() >= (map.displays as Array).size():
			break
		if g.sites.capitals.maker_builds(mk, i) and not pick.has(i):
			pick.append(i)
	var own := pick.size()
	while own > 0 and pick.size() < (map.displays as Array).size():
		pick.append(pick[pick.size() - own])     # no empty rings: the line-up again
	if not pick.is_empty() and bool((map.displays as Array)[0].get("hero", false)):
		# v0.94: the hero ring in the middle of the city showroom shows the maker's biggest hull
		var best := 0
		for j0 in range(pick.size()):
			if "SMLXL".find(str(g.db.hull(int(pick[j0])).get("cls", "S"))) > "SMLXL".find(str(g.db.hull(int(pick[best])).get("cls", "S"))):
				best = j0
		var hb = pick[best]
		pick.remove_at(best)
		pick.push_front(hb)
	for j in range(mini(pick.size(), (map.displays as Array).size())):
		var h2: Dictionary = g.db.hull(int(pick[j]))
		var model := "vx_ship_" + str(h2.key)
		var spr = vox.sprite(model)
		var w: float = Voxel.dims(spr).x if spr != null else 80.0
		var fit := 230.0 if bool(map.displays[j].get("hero", false)) else 118.0
		var k: float = minf(ShipLayout.hull_k(str(h2.get("cls", "S")), str(h2.key)) * (1.4 if fit > 200.0 else 1.0), fit / maxf(1.0, w * V))
		showcase.append({"p": map.displays[j].p, "model": model, "k": k, "name": str(h2.name)})

## v0.85: street display stands outside the shops, filled with each shop's
## featured stock the way the station exchange fills its pedestals; walk up
## to one for the same shop card, and buy it there with the use key.
const Showroom := preload("res://src/stations/showroom.gd")
const CrewUI := preload("res://src/ui/crew_ui.gd")
const Terminal := preload("res://src/stations/shop_terminal.gd")
var term                         # the shop terminal prompt while you are in a shop
## The city showroom has no ore, so its paint shop borrows mineral slots.
const PAINT_SLOTS := [42, 43, 44, 45]
const STAND_SKIP := ["catalogue", "suitshop", "wardrobe", "paintshop", "decor_cat", "missions", "lawdesk", "fabricator", "gunbench", "shipdir", "hauler"]
const STAND_R := 24.0

func _stands():
	for st in stands:
		solids.erase(st.solid)
	stands = []
	if not map.has("shop_stands") or g.get("sites") == null:
		return
	if stand_items == null:
		stand_items = ShopItems.new(g)
		stand_items.city = true
		stand_items.outpost = str(site.get("kind", "")) == "outpost"
	var per := {}
	for sd in map.shop_stands:
		var zone := str(sd.zone)
		if sd.has("pick"):          # a flagship store's: its whole range, by kind
			zone += "/" + str(sd.pick)
			if not per.has(zone):
				per[zone] = _picked(str(sd.zone), str(sd.pick))
		elif not per.has(zone):
			var lst: Array = stand_items.stock(zone).filter(func(it): return not STAND_SKIP.has(str(it.kind)))
			per[zone] = Showroom.floor_items(zone, lst)
		var items_z: Array = per[zone]
		zone = str(sd.zone)
		if int(sd.n) >= items_z.size():
			continue
		var p: Vector2 = sd.p
		var base: String = str(sd.get("base", Showroom.city_fitting(items_z[int(sd.n)])))
		var ssz: Vector2 = Showroom.stand_solid(base)
		var solid := Rect2(p - ssz * 0.5, ssz)
		if ssz != Vector2.ZERO:
			solids.append(solid)
		stands.append({"p": p, "zone": zone, "zi": ShopItems.zone_index(zone), "item": items_z[int(sd.n)], "info": {}, "t": -1.0, "solid": solid,
			"base": base, "livery": Gen.sector_slot(int(ShopItems.ZONES[ShopItems.zone_index(zone)].sector))})
		if str(items_z[int(sd.n)].kind) == "localship":
			stands[-1]["model"] = "vx_sh_sgun_" + ["laser", "cannon", "rail", "scatter"][int(items_z[int(sd.n)].key) % 4]
		if base == "turntable":
			# each paint scheme in its own colours (as in exchange.gd)
			var pd: Dictionary = Refit.paint_def(str(items_z[int(sd.n)].key))
			stands[-1].slot = PAINT_SLOTS[int(sd.n)]
			Refit.coat(vox, PAINT_SLOTS[int(sd.n)], pd, int(g.S.hull_id))

## What a flagship store lays out on its stands (map "pick"): the guns, the
## magazines, the local makes or the medium ships.
func _picked(zone: String, pick: String) -> Array:
	match pick:
		"local":
			return g.sites.capitals.makes.range_of(str(site.key))
		"hull":
			return Flagship.range_of(g, g.sites.capitals.maker(int(site.si)), "M").map(func(i): return {"kind": "hull", "key": i})
		"":
			return stand_items.stock(zone).filter(func(it): return not STAND_SKIP.has(str(it.kind)))
		"suitset", "helmet", "pack":
			return Flagship.Halls.pick(int(site.si), pick, stand_items.region())
	return stand_items.stock(zone).filter(func(it): return str(it.kind) == pick)

func stand_info(st: Dictionary) -> Dictionary:
	st.info = g.sites.capitals.makes.info(st.item) if CityShop.local(st.item) else stand_items.info(st.item)
	return st.info

## Buy what's on a stand, through the station shop code.
func use_stand(st: Dictionary):
	var inf := stand_info(st)
	if str(st.item.kind) == "chair":
		open_shop(str(st.zone))
		return
	if str(st.item.kind) == "rack":
		open_shop(str(st.zone), false, "clothes:" + str(st.item.key))
		return
	if str(inf.lock) != "" or inf.get("short", false):
		g.notify(str(inf.lock) if str(inf.lock) != "" else "Not enough credits", Color("#ff8a4a"))
		g.audio.play("tick", Vector2.ZERO)
		if shopkeep != null:
			shopkeep.refused(st.zone, keepers + (store.staff if store != null else []))
		return
	var before := float(g.S.credits)
	if g.sites.capitals.makes.buy(st.item) if CityShop.local(st.item) else stand_items.buy(st.item):
		if str(st.item.kind) == "hull":
			_replace_ship()
		st.t = t
		g.audio.play("purchase", Vector2.ZERO, -4.0)
		g.notify("Bought: %s" % str(inf.name), Color("#8fe07a"))
		if shopkeep != null:
			shopkeep.sold(st.zone, before - float(g.S.credits), keepers + (store.staff if store != null else []))
		g.personal.apply_tints(vox)
		var was: Dictionary = st
		_stands()
		for s2 in stands:
			if s2.p == was.p:
				s2.t = t
	else:
		g.audio.play("tick", Vector2.ZERO)
	stand_key = ""

## The stand card: the station display card (shop_card.gd), on the right.
## UI overhaul stage 3: the shop_dest key flips where a stand's kit goes
## (shop_items.gd). True when a stand card was open.
func stand_dest() -> bool:
	if not (near is Dictionary and str(near.get("kind", "")) == "sf_stand") or stand_items == null:
		return false
	stand_items.toggle_dest()
	stand_key = ""
	g.audio.play("tick", Vector2.ZERO)
	return true

## The counter of the shop you are standing in ({} outside one): its kiosk's
## "room" is the shop's floor (city_gen.gd, surface_gen.gd).
func shop_kiosk() -> Dictionary:
	if driving() or pfly != null:
		return {}
	for k in kiosks:
		if k.has("room") and (k.room as Rect2).has_point(player.p):
			return k
	return {}

func shop_here() -> Array:
	var k := shop_kiosk()
	if k.is_empty():
		return []
	var zi := ShopItems.zone_index(str(k.zone))
	return [str(k.label).split(" · ")[0], ShopItems.livery(zi) if zi >= 0 else Style.EXCHANGE]

## The shop's terminal, from anywhere inside it (stations/shop_terminal.gd).
func open_terminal() -> bool:
	var k := shop_kiosk()
	if k.is_empty() or leaving or modal != null or not work.is_empty():
		return false
	use_kiosk(k)
	return true

func term_update():
	if term == null:
		term = Terminal.Bar.new(g, func(): open_terminal())
		hud.add_child(term)
	var sh: Array = shop_here() if modal == null and not leaving else []
	term.show_for(str(sh[0]) if not sh.is_empty() else "", sh[1] if not sh.is_empty() else Style.EXCHANGE)

func stand_card_update():
	var st = near.get("s") if near is Dictionary and str(near.get("kind", "")) == "sf_stand" else null
	if stand_card == null:
		stand_card = PanelContainer.new()
		stand_card.mouse_filter = Control.MOUSE_FILTER_PASS
		stand_box = VBoxContainer.new()
		stand_box.add_theme_constant_override("separation", 3)
		stand_card.add_child(stand_box)
		hud.add_child(stand_card)
	stand_card.visible = st != null and modal == null
	if not stand_card.visible:
		stand_key = ""
		return
	var key: String = str(st.item) + str(g.S.credits) + g.controls.shown_device() + str(g.touch) + str(g.gear.st().get("dest", "you"))
	if key != stand_key:
		stand_key = key
		for c in stand_box.get_children():
			stand_box.remove_child(c)
			c.queue_free()
		var tint: Color = ShopItems.livery(int(st.zi)) if int(st.zi) >= 0 else Style.EXCHANGE
		stand_card.add_theme_stylebox_override("panel", Kiosk.frame(tint, 10.0))
		if not g.touch:
			stand_stage = Ware.stage_of(g, stand_stage)
		ShopCard.build(g, stand_box, st.item, stand_info(st), int(st.zi), func(text, col):
			return Kiosk.action_bar(g, text, func(): use_stand(st), col, Kiosk.key_for(g, "interact"), true), {"stage": stand_stage, "redraw": func(): stand_key = ""})
	stand_card.reset_size()
	var vs := get_viewport_rect().size
	stand_card.position = Vector2(vs.x - stand_card.size.x - 12.0, clampf(76.0, 8.0, maxf(8.0, vs.y - stand_card.size.y - 40.0))).round()

## Your ship on its pad: the pad the tower gave you (1-based), else the
## first that fits the hull. XL and X hulls stay in orbit: the landing-zone
## shuttle that brought you stands there instead.
func _place_ship():
	var h: Dictionary = g.db.hull(int(g.S.hull_id))
	var cls := str(h.get("cls", "S"))
	ship_model = "vx_ship_" + str(h.key)
	ship_k = ShipLayout.hull_k(cls, str(h.key))
	if g.get("landing") != null:
		g.landing.sync_hull()
		ship_model = g.landing.pad_model()
		ship_k = g.landing.ground_scale()
	var pads: Array = map.pads
	var want := int(opts.get("pad", 0))
	if pads.is_empty():
		# v0.94 a city district off the spaceport: your ship is back there
		ship_pad = {"n": maxi(1, want), "c": Vector2(-1.0e6, -1.0e6), "size": 0, "big": false, "r": Rect2i()}
		ramp_p = ship_pad.c
		ship_len = 0.0
		return
	ship_pad = pads[0]
	if want >= 1 and want <= pads.size():
		ship_pad = pads[want - 1]
	elif cls == "L":
		for pd in pads:
			if pd.big:
				ship_pad = pd
	var s = vox.sprite(ship_model)
	var dims := Voxel.dims(s) if s != null else Vector2(80, 44)
	ship_len = dims.x * V * ship_k
	var beam := dims.y * V * ship_k
	var c: Vector2 = Gen.wild_plans().ship_at(ship_pad, ship_len)
	if c != ship_pad.c:                      # a long ship on a short patch
		ship_pad = ship_pad.duplicate()
		ship_pad.c = c
	ramp_p = c + Vector2(0, ship_len * 0.5 + 16.0)
	if ship_solid.size != Vector2.ZERO:
		solids.erase(ship_solid)
	ship_solid = Rect2(c - Vector2(beam * 0.38, ship_len * 0.44), Vector2(beam * 0.76, ship_len * 0.86))
	solids.append(ship_solid)

## The tint your ship is drawn with: your paint job, never on the shuttle.
func ship_paint() -> Color:
	if by_shuttle() or Refit.paint_color(g.S, int(g.S.hull_id)).a <= 0.0:
		return Color(0, 0, 0, 1)
	return Color(float(Refit.PAINT_SLOT) / 255.0, 0, 0, 1)

func by_shuttle() -> bool:
	return ship_model == "vx_unit_shuttle"

func _dev_spot(spot: String):
	var p = null
	match spot:
		"lift":                    # back down from the roofs (street_lift.gd)
			if (opts.get("lift_p", Vector2.INF) as Vector2) != Vector2.INF:
				p = opts.lift_p
		"plaza", "town":
			if map.has("plaza"):
				p = Vector2(map.plaza.get_center()) * T + Vector2(0, 3.0 * T)
		"wreck":
			if map.has("wreck"):
				p = map.wreck.p + Vector2(40, 120)
		"camp":
			if map.has("camp"):
				p = Vector2(map.camp.get_center()) * T + Vector2(0, 9.0 * T)
		"ore":
			if not ore_nodes.is_empty():
				p = ore_nodes[0].p + Vector2(0, 30)
		"yard":
			if map.has("yard"):
				p = Vector2(map.yard.get_center()) * T + Vector2(0, 4.0 * T)
		"ridge":
			p = Vector2(map.focus.x, (Gen.RIDGE + 4) * T)
		"plot":
			if map.has("plot"):
				p = Vector2(map.plot.get_center()) * T
		"cave":
			if map.has("cave"):
				p = Vector2(map.cave.get_center()) * T + Vector2(0, 8.0 * T)
		"bunker":
			if map.has("bunker"):
				p = Vector2(map.bunker.get_center().x, map.bunker.end.y + 3) * T
		"market":
			if map.has("streets"):
				p = Vector2(map.streets[0].get_center()) * T + Vector2(0, 2.0 * T)
		"river":
			if map.has("promenade"):
				p = Vector2(map.promenade.get_center()) * T + Vector2(10.0 * T, 0)
		"train":
			if map.has("train_p"):
				p = map.train_p if not map.has("stops") else map.stops[district_for(opts)]
		"park":
			if map.has("park"):
				p = Vector2(map.park.get_center()) * T + Vector2(0, 7.0 * T)
		"showroom":
			if map.has("showroom"):
				p = Vector2(map.showroom.get_center()) * T + Vector2(0, 6.0 * T)
		"port":
			if map.has("concourse"):
				p = Vector2(map.concourse.get_center()) * T + Vector2(0, 2.0 * T)
		"town":
			if map.has("plaza"):
				p = Vector2(map.plaza.get_center().x, map.plaza.end.y + 3) * T
	if p != null:
		player.p = p
		if spot != "ridge":
			player.p = _free_spot(player.p)

func _free_spot(p: Vector2, r := 7.0) -> Vector2:
	for k in range(40):
		var q: Vector2 = p + Vector2.from_angle(float(k) * 2.4) * (float(k) * 6.0)
		if not blocked(q, r):
			return q
	return p

# ------------------------------------------------------------- geometry

func floor_at(p: Vector2) -> bool:
	return not Gen.blocked_tile(map, Gen.tile_of(p))

func elev(p: Vector2) -> float:
	return Gen.elev(map, p)

func ground_lift(p: Vector2) -> float:
	return Gen.lift_at(map, p) + (store.show.floor_z(p) if store != null else 0.0) + (den_floor.height(p) if den_floor != null else 0.0) + (giant.rise(p) if giant != null else (street.rise(p) if street != null else 0.0))

## The site's own ground, whatever a giant beast has made of it.
func site_lift(p: Vector2) -> float:
	return Gen.lift_at(map, p)

## A boss's ground gets darker as they do away with the light.
var dusk_k := 1.0
var small: Array = []            # small finds (art/small_finds.gd)
const Everyday := preload("res://src/onfoot/everyday.gd")
var everyday                     # vending machines, food stalls and seats in the street, or null
var record := {}                 # one left lying here (core/discs.gd): {key, p}
var games: Spots                 # old machines and pool tables (arcade/spots.gd), or null
func _dusk(dt: float):
	var k: float = duel.b.dusk() if duel.b != null and (duel.box as Rect2).grow(T * 4.0).has_point(player.p) else 1.0
	if absf(k - dusk_k) < 0.002:
		return
	dusk_k = move_toward(dusk_k, k, dt * 0.35)
	terrain.modulate = Color(dusk_k, dusk_k, lerpf(dusk_k, 1.0, 0.12))
	vox.material.set_shader_parameter("sun_power", float(look.sun_power) * dusk_k)
	vox.material.set_shader_parameter("amb_col", (look.amb_col as Color) * dusk_k)
	vox.material.set_shader_parameter("fill_col", (look.fill_col as Color) * dusk_k)

## The ground a boss of duel.gd fights on: its tiles, the way in that shuts
## and how high it lies.
func duel_ground() -> Dictionary:
	var r: Rect2i = map.arena
	return {"r": r, "holes": map.holes, "up": Gen.lift_at(map, (Vector2(r.position) + Vector2(r.size) * 0.5) * T)}

func giant_job() -> bool:
	return contract.get("hunt") is Dictionary and str(contract.hunt.get("mode", "")) == "giant"

## Walking: terraces are cliffs, ramps are slopes. A step may climb at most
## STEP_UP, and nowhere within the body's radius may drop or rise past it.
func step_ok(from: Vector2, to: Vector2, r: float) -> bool:
	var e0 := elev(from)
	var e1 := elev(to)
	if absf(e1 - e0) > STEP_UP:
		return false
	for d in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r * 0.6), Vector2(0, -r * 0.6)]:
		if absf(elev(to + d) - e1) > 0.6:
			return false
	return true

## On foot (everyone): a blizzard drags at your boots (weather.gd).
func move(p: Vector2, step: Vector2, r: float) -> Vector2:
	step *= Weather.walk_mult(str(wx.kind), float(wx.strength))
	if giant != null:
		step *= giant.pace(p)          # swimming, where the ice broke
	# a long step (running at a low frame rate) is several short ones: taken
	# whole it is too much of a climb for a short flight of stairs
	var n := ceili(step.length() / 3.0)
	for _k in range(n):
		p = _move(p, step / n, r)
	var q: Vector2 = flora.nudge(p, r)          # round the trunks
	return q if q == p or (not blocked(q, r) and step_ok(p, q, r)) else p

func _move(p: Vector2, step: Vector2, r: float) -> Vector2:
	var nx := p + Vector2(step.x, 0)
	if not blocked(nx, r) and step_ok(p, nx, r):
		p = nx
	var ny := p + Vector2(0, step.y)
	if not blocked(ny, r) and step_ok(p, ny, r):
		p = ny
	return p

## Sight and shots: higher ground in between blocks them (you can shoot
## down off a terrace, and up at its edge), so do solid props.
func los(a: Vector2, b: Vector2) -> bool:
	if doorways.stops(a, b):
		return false
	var top := maxf(elev(a), elev(b)) + SEE_OVER
	var d := b - a
	var n := int(d.length() / 8.0) + 1
	if bool(map.get("whole", false)):
		return _city_los(a, d, n, top)
	for i in range(1, n):
		var q := a + d * (float(i) / n)
		if not floor_at(q) and Gen.tile_of(q).y >= Gen.H - Gen.EDGE:
			return false
		if elev(q) > top:
			return false
		for s in solids:
			if s.has_point(q):
				return false
	return true

## A round stops at a solid prop, and at the face of ground well above where it
## was fired from, unless it is meant for somebody standing at that edge.
## Ramps and banks rise gently and let it by.
const CLIFF := 0.35              # a rise this sharp in 4 units is a wall, not a ramp

func walled(a: Vector2, b: Vector2, h := 0.0) -> bool:
	if doorways.stops(a, b):
		return true
	var n := maxi(1, ceili(a.distance_to(b) / 4.0))
	var was := elev(a)
	for i in range(1, n + 1):
		var q := a.lerp(b, float(i) / n)
		if not floor_at(q) and Gen.tile_of(q).y >= Gen.H - Gen.EDGE:
			return true
		var e := elev(q)
		if e - was > CLIFF and e > h + SEE_OVER and not _at_edge(q, e):
			return true
		was = e
	var near: Array = solids
	if bool(map.get("whole", false)):
		_file_sight()
		near = sight_cells.get(Vector2i((a / SIGHT_CELL).floor()), []) + sight_cells.get(Vector2i((b / SIGHT_CELL).floor()), [])
	return _solid_across(near, a, b)

## Is anyone who can be shot standing at the top of the edge at q?
func _at_edge(q: Vector2, e: float) -> bool:
	return ([player] + enemies + allies).any(func(m): return not m.get("dead", false) and (m.p as Vector2).distance_to(q) < T * 1.5 and elev(m.p) > e - CLIFF)

func height_at(p: Vector2) -> float:
	return elev(p)

## The same in a whole city, whose thousands of solids are filed by small
## cells: only the ones along the line are looked at.
const SIGHT_CELL := 96.0
var sight_cells := {}
var sight_n := -1

func _file_sight():
	if sight_n != solids.size():
		sight_n = solids.size()
		sight_cells = {}
		for s: Rect2 in solids:
			for y in range(floori(s.position.y / SIGHT_CELL), floori(s.end.y / SIGHT_CELL) + 1):
				for x in range(floori(s.position.x / SIGHT_CELL), floori(s.end.x / SIGHT_CELL) + 1):
					sight_cells.get_or_add(Vector2i(x, y), []).append(s)

func _city_los(a: Vector2, d: Vector2, n: int, top: float) -> bool:
	_file_sight()
	var south := float(Gen.H - Gen.EDGE) * T
	var cell := Vector2i(-9, -9)
	var here: Array = []
	for i in range(1, n):
		var q := a + d * (float(i) / n)
		if q.y >= south or elev(q) > top:
			return false
		var c := Vector2i(floori(q.x / SIGHT_CELL), floori(q.y / SIGHT_CELL))
		if c != cell:
			cell = c
			here = sight_cells.get(c, [])
		for s: Rect2 in here:
			if s.has_point(q):
				return false
	return true

# ------------------------------------------------------------- step

func _process(dt: float):
	if g == null or not started:
		return
	dt = g.highs.slow(rolls.slow(feel.slow(dt)), self)
	t += dt
	hurt_flash = maxf(0.0, hurt_flash - dt * 3.0)
	var busy: bool = g.get("scenes") != null and g.scenes.busy()
	if inside != null:
		PadWalk.follow(self, dt)     # aboard: the site holds still round you
		return
	step_way(dt)
	if pfly != null:
		pfly.step(dt)             # aboard and flying in or out: the site holds still
	busy = busy or (g.get("entrances") != null and g.entrances.on())      # looking out over a new city
	busy = busy or giant != null and giant.grips()
	if pfly == null and not dead and not leaving and not busy and modal == null and not duel.holds():
		if not ride.is_empty():
			_ride_step(dt)
		elif driving():
			mech.drive(dt)
		elif everyday != null and alive() == 0 and everyday.hold(g.controls.move_vector()):
			pass
		elif street == null or not street.leaping(dt):
			step_player(dt)
			PadWalk.step_in(self)
			if inside != null:
				return
	for e in enemies:
		if not e.dead and not calm and pfly == null and (giant == null or not giant.drives(e, dt)):
			step_enemy(e, dt)
	if map.has("stops") and pfly == null and not g.smoke:
		_trains_step(dt)
	step_allies(dt)
	step_bullets(dt)
	step_nades(dt)
	step_npcs(dt)
	if shopkeep != null and pfly == null:
		shopkeep.step(dt, keepers + (store.staff if store != null else []))
	moves.step_all(dt, player.p, npcs.filter(func(n): return not bool(n.get("moving", false)) and visible_at(n.p, 60.0)).map(func(n): return n.p), g.settings.get("motion", false), g.smoke, func(snd, db): g.audio.play(snd, Vector2.ZERO, db))
	if day != null and not calm:
		day.step(dt)
	if brood_yard != null:
		brood_yard.step(dt)
	if hours != null:
		hours.step(dt)
	if dealer != null and pfly == null:
		dealer.step(dt)
	if street != null and pfly == null:
		street.step(dt)
	if life is FieldLife and pfly == null:
		life.step(dt)
	if talk != null:
		var hush: bool = leaving or modal != null or pfly != null or driving()
		talk.step(dt, player.p, npcs, hush or near is Dictionary)
		if roster != null:
			roster.step(dt, player.p, hush)
		if regulars != null:
			regulars.step(dt, player.p, hush)
	fauna.step(dt)
	if pets != null:
		pets.step(dt)
	if fun != null:
		fun.step(dt)
	if tracks != null:
		tracks.step(dt)
	flora.shots()
	if meadow != null:
		meadow.step()
	if den_floor != null:
		den_floor.step()
	if giant != null:
		giant.step(dt)
	if canyon != null:
		canyon.step(dt)
	if kettle != null:
		kettle.step(dt)
	if home_folk != null:
		home_folk.step(dt)
	if not calm:
		_traffic_step(dt)
	step_crew(dt)
	acts.step(dt)
	glimmer.step(dt)
	sprig.step(dt)
	feel.step(dt)
	rolls.step(dt)
	doorways.step(dt)
	tactics.step(dt)
	brood.step(dt)
	robots.step(dt)
	wreckers.step(dt)
	company.step(dt)
	if pfly == null:
		duel.step(dt)
	if map.has("lair"):
		_dusk(dt)
	tricks.step(dt)
	gfx.step(dt)
	Dropships.step(self, dt)
	NightOps.step(self, dt)
	for s in sparks:
		s.t -= dt
	sparks = sparks.filter(func(s): return s.t > 0.0)
	step_work(dt)
	check_objective()
	SiteOffer.step(self, dt)
	SiteRun.step(self, dt)
	if not duel.shut_in():
		SiteTwist.step(self, dt)      # the bonus objective's record (missions play item 1)
	if everyday != null:
		everyday.step(dt)
	update_near()
	stand_card_update()
	term_update()
	_claim_changed()
	# camera: low and fixed like the stations, clamped to the site; at the
	# back the sky shows over the ridge
	var vs := get_viewport_rect().size
	view_deg = g.cams.foot(self, view_deg, dt)
	var sy := cos(deg_to_rad(view_deg))
	var vt := tan(deg_to_rad(view_deg))
	var focus: Vector2 = player.p - Vector2(0, (GUN_H + ground_lift(player.p)) * vt) + (aim * 70.0 if player.aim else aim * 24.0)
	if pfly != null:
		focus = pfly.focus()
	elif not ride.is_empty():
		focus = player.p + Vector2(0, 14.0 - ground_lift(player.p) * vt)     # the line runs along a high terrace
	cam_rate = move_toward(cam_rate, 16.0 if not ride.is_empty() and _train(ride.at).riding() else 6.0, dt * 14.0)
	if street != null:
		focus += street.lean()
	var ent = g.get("entrances")
	if ent != null:
		focus = ent.city_focus(self, focus)
	if giant != null and pfly == null:
		focus = giant.focus(focus)
	elif canyon != null and pfly == null:
		focus = canyon.focus(focus)
	focus = duel.frame(focus) if gaze == null else gaze
	cam = cam.lerp(focus, minf(1.0, dt * cam_rate)) if dt > 0.0 else focus
	duel_zoom = move_toward(duel_zoom, duel.wide(), dt * 0.4) if dt > 0.0 else duel.wide()
	gaze_k = move_toward(gaze_k, 0.0 if gaze == null else 1.0, dt * 2.0)
	var nearer := lerpf(1.0, vs.y / maxf(1.0, gaze_see * sy) / zoom, smoothstep(0.0, 1.0, gaze_k)) if gaze_k > 0.0 else 1.0
	world.scale = Vector2(zoom, zoom * sy) * (pfly.zoom_k() if pfly != null else 1.0) * (ent.city_zoom(self) if ent != null else 1.0) * (giant.zoom() if giant != null else canyon.zoom() if canyon != null else 1.0) * duel_zoom * nearer
	var half := vs / world.scale * 0.5
	ridge_y = -(Gen.BASE_H + Gen.MAX_LV * Gen.LEVEL_H) * Gen.VOX * vt
	var x0 := float(Gen.EDGE) * T + half.x
	var x1 := float(Gen.W - Gen.EDGE) * T - half.x
	cam.x = clampf(cam.x, x0, maxf(x0, x1))
	var ytop := ridge_y + 20.0 - half.y * 2.0 * SKY_SHARE + half.y
	var ybot := float(Gen.H - 1) * T - half.y
	cam.y = clampf(cam.y, ytop, maxf(ytop, ybot))
	world.position = (vs * 0.5 - cam * world.scale + shake_offset()).round()
	view_rect = Rect2(-world.position / world.scale, vs / world.scale)
	sky.size = vs
	var sm: ShaderMaterial = sky.material
	sm.set_shader_parameter("horizon", world.position.y + (ridge_y + 95.0) * world.scale.y)
	sm.set_shader_parameter("cam_x", cam.x)
	sm.set_shader_parameter("t", t)
	vox.view_tan = vt
	# a crown between you and the camera thins out
	vox.xray_k = FootZoom.xray(vox.xray_k, flora.hiding or store != null and store.show.hides(player.p) or giant != null and giant.hides(player.p), dt)
	vox.xray_p = player.p - Vector2(0, ground_lift(player.p) * vt)
	_weather_step()
	if den_floor != null:
		den_floor.place_it(vt, dt, vox.lights)
	if giant != null:
		giant.place_sand(vt)
	water.step(dt)
	terrain.update(ent.city_bake(self, view_rect) if ent != null else view_rect, world.scale, vt)
	vox.queue_redraw()
	if store != null:
		store.show.step(dt)
		store.floors.view_tan = vt
		store.floors.queue_redraw()
	shade.queue_redraw()
	fx_node.queue_redraw()
	shock_node.queue_redraw()
	hud.queue_redraw()
	suit_t += dt
	if suit_t >= 0.1:
		suit_t = 0.0
		feed_suit()

func mouse_room() -> Vector2:
	var m := get_viewport().get_mouse_position()
	var q: Vector2 = (m - world.position) / world.scale
	return q + Vector2(0, (GUN_H + ground_lift(player.p)) * vox.view_tan)

## A few of the crowd are always here, each in a stretch of street of their own.
func _regulars():
	regulars = Regulars.new(g, "site:" + str(site.key), talk, func(n): return visible_at(n.p, 0.0) and not _behind(n.p))
	var hub: Vector2 = map.focus
	var from: Array = npcs.filter(func(n): return n.has("zone") and str(n.model) == "folk" and str(n.folk.job) != "officer" and not n.has("rt") and not n.has("face_id") and not blocked(n.p, 6.0) and not _behind(n.p))
	from.sort_custom(func(a, b): return (a.p as Vector2).distance_squared_to(hub) < (b.p as Vector2).distance_squared_to(hub))
	regulars.seat(day.mix, from.slice(0, 48))
	for n in regulars.all:
		n.zone = (n.zone as Rect2).intersection(Rect2(n.p - Vector2(90, 90), Vector2(180, 180)))

## Does something stand in front of p, between it and you (a billboard, a machine)?
func _behind(p: Vector2) -> bool:
	return props.any(func(pr): return absf((pr[1] as Vector2).x - p.x) < 44.0 and (pr[1] as Vector2).y - p.y > 2.0 and (pr[1] as Vector2).y - p.y < 64.0)

## Townsfolk and security wander the plaza.
func step_npcs(dt: float):
	var whole := bool(map.get("whole", false))
	for n in npcs:
		n.moving = false
		if whole and absf(n.p.x - player.p.x) > 1100.0:
			continue                    # across the city, out of sight
		if street != null and street.npc(n, dt):
			continue                    # running for cover
		if day != null and n.has("rt"):
			day.person(n, dt)
			continue
		if n.has("hail"):
			n.face = Gait.turn(float(n.face), (player.p - n.p).angle(), dt, 6.0)
			continue                    # stops to greet you
		if mingle != null and mingle.step(n, dt):
			continue
		n.wait = float(n.wait) - dt
		if float(n.wait) <= 0.0:
			n.to = map.focus + Vector2(rng.randf_range(-20, 20) * T, rng.randf_range(-6, 4) * T)
			if n.has("zone"):
				var zr: Rect2 = n.zone
				n.to = zr.position + Vector2(rng.randf() * zr.size.x, rng.randf() * zr.size.y)
			if blocked(n.to, 6.0) or fun != null and fun.taken(n.to):
				n.to = n.p
			n.wait = rng.randf_range(4.0, 9.0)
		var d: Vector2 = n.to - n.p
		if d.length() > 4.0:
			var np := move(n.p, d.normalized() * NPC_SPEED * dt, 6.0)
			n.moving = np.distance_to(n.p) > 0.01
			n.walk = float(n.walk) + np.distance_to(n.p)
			n.face = Gait.turn(float(n.face), d.angle(), dt, 10.0)
			n.p = np
			if not n.moving:
				n.to = n.p

func fire() -> bool:
	if driving():
		return false
	if nofire:
		if t - warn_t > 3.0:
			warn_t = t
			g.notify("%s is a no-fire zone: weapons are locked" % str(site.name), Color("#ffb347"))
		return false
	return super.fire()

func quick_rolls() -> bool:
	return giant != null and giant.quick()

func wild_shot(b: Dictionary, q: Vector2):
	if giant != null:
		giant.shot(b, q)
	if street != null:
		street.shot(b, q)
	super(b, q)

func wild_hit(p: Vector2, q: Vector2) -> bool:
	return (giant != null and giant.on_line(p, q)) or super(p, q)

func wild_foe(b: Dictionary, q: Vector2) -> bool:
	if street != null and street.foe_shot(b, q):
		return true
	return super(b, q)

func wild_bite(a: Dictionary, dmg: float, from: Vector2):
	if a.has("thing"):
		street.hurt_thing(a, dmg, from)
		return
	super(a, dmg, from)

## What the job gives them to go for, before any beast that has come among them.
func target_of(e: Dictionary) -> Dictionary:
	if street != null and str(e.state) == "fight":
		return _beast_first(e, street.target(e, _target_of(e)))
	return super(e)

func wild_melee(r := float(MELEE.r), arc := float(MELEE.arc), dmg := float(MELEE.dmg) * float(g.personal.dmg_mult())) -> bool:
	if giant != null and giant.swing(r, arc, dmg):
		return true
	return super(r, arc, dmg)

func wild_blast(p: Vector2, r: float, dmg: float):
	if meadow != null:
		meadow.struck(p, r)
	if den_floor != null:
		den_floor.struck(p, r)
	flora.struck(p, r)
	if giant != null:
		giant.blast(p, r, dmg)
	super(p, r, dmg)

func explode(p: Vector2, by_player: bool, r: float = NADE.r, dmg: float = NADE.dmg, gun := ""):
	super(p, by_player, r, dmg, gun)
	if street != null and by_player:
		street.blast(p, r, dmg)

## What they came for, on a settlement or convoy contract.
func quarry(e: Dictionary) -> Vector2:
	return e.goal if e.has("goal") and street != null else super(e)

## A village wall can be shot over but not walked through: those who march on
## one go round by its gates (field_jobs.gd).
func chase(e: Dictionary, to: Vector2, sp: float, dt: float, see := false):
	if street == null or not street.way(e, to, sp, dt):
		super(e, to, sp, dt, see)

func pace_mult() -> float:
	return super() * (street.pace() if street != null else 1.0)

## What stands inside a hull (crashed_ship.gd draws it, props doesn't hold it), as props has things: for vault.gd.
var _within = null
func within() -> Array:
	if _within == null:
		_within = map.get("fallen", {}).get("inside", []).map(func(q): return [q[0], q[1], q[2], 1.0, 0, Vector2.ZERO])
	return _within

## The ways round a wild site without a contract, once somebody needs them.
var yard_nav

## A street job's people know the whole city's streets (street_nav.gd).
func path_to(a: Vector2, b: Vector2) -> Array:
	var nav = street.nav if street != null else (life.nav if life is FieldLife else yard_nav)
	if nav == null:
		if map.get("yards", []).is_empty():
			return super(a, b)
		if not map.has("reached"):       # nobody hired you: still the way in and out of a yard is its door
			map.reached = Gen.reach(map, Gen.tile_of(map.spawn))
		yard_nav = FieldLife.Nav.new(map, solids + covers, [])
		nav = yard_nav
	var r: Array = nav.route(a, b)
	return r if not r.is_empty() else [b]

func grenade() -> bool:
	if driving():
		return false
	if nofire:
		fire()
		return false
	return super.grenade()

func melee() -> bool:
	if driving():
		return false
	if street != null and not dead and street.strike():
		return true
	if nofire:
		fire()
		return false
	return super.melee()

## Open ground: everyone shoots further than in a station's rooms, and
## snipers are twice as common (the playtest found rifles outranged every
## camp, so nobody ever got a shot back).
const OPEN_RANGE := 1.4
const OPEN_SEE := 620.0           # v0.55: in the open they spot you as far as a rifle reaches

func see_r() -> float:
	# v0.84: storms close it right in; on a night job, the dark (night_ops.gd)
	return OPEN_SEE * g.bonds.deeds.unseen() * see_mult() * NightOps.sight(self) * (street.sight() if street != null else 1.0)

func hurt_enemy(e: Dictionary, dmg: float, from: Vector2, blast := false, mine := true):
	super(e, dmg * (street.guard(e, mine) if street != null else 1.0), from, blast, mine)

## The flare key on a night job (night_ops.gd).
func flare() -> bool:
	return NightOps.throw(self)

## Missions play item 7 (site_twist.gd on a planet): a squad of foe `fk`
## comes down in a dropship a little way off (husks burrow up).
func drop_squad(n: int, fk: String, role: String, fix: Callable, say := ""):
	var p := Dropships.spot(self, player.p, 340.0)
	Dropships.call_in(self, fk, n, p, role, fix)
	g.audio.play("alert", Vector2.ZERO)
	if say == "":
		say = "A dropship is coming in: enemy reinforcements" if Dropships.MODELS.has(fk) else "The ground's heaving: more husks are burrowing up"
	g.notify(say, Color("#ff8a4a"))

## A bounty on the run heads for a pickup dropship (site_twist.gd bolt).
func pickup(e: Dictionary):
	pod_p = Dropships.pickup(self, e)
	g.audio.play("alert", Vector2.ZERO)
	g.notify("%s is running for a pickup dropship: stop them!" % str(e.name), Color("#ff8a4a"))

func escape_text(e: Dictionary) -> String:
	if Dropships.MODELS.has(str(mission.get("foe", ""))):
		return "%s got away on a dropship" % str(e.name)
	return "%s got away down a burrow" % str(e.name)

## Where a downed pilot waits (the distress twist): open ground well off
## the way between your ship and the job.
func sos_spot(r: RandomNumberGenerator) -> Vector2:
	var best := Vector2.INF
	for k in range(80):
		var p := Vector2(r.randf_range(float(Gen.EDGE + 6), float(Gen.W - Gen.EDGE - 6)), r.randf_range(float(Gen.RIDGE + 6), float(Gen.H - Gen.EDGE - 6))) * T
		if not floor_at(p) or blocked(p, 12.0):
			continue
		if p.distance_to(ramp_p) < 520.0 or p.distance_to(map.focus) < 320.0:
			continue
		best = p
		break
	return best if best != Vector2.INF else clear_spot(map.focus + Vector2(400.0, 0.0))

## A job can dress you: an inmate's jumpsuit (prison_run.gd).
func player_look() -> Dictionary:
	return street.look() if street != null else {}

func in_stance() -> bool:
	return player_look().is_empty() and super()

func gun_out() -> bool:
	return player_look().is_empty() and super()

func roll():
	if driving():
		return
	super()

func draw_enemy(v, e: Dictionary):
	if e.has("street") and street != null and not e.get("surrendered", false):
		street.draw_foe(v, e)
	else:
		super(v, e)

## strapped into the mech, shots hit it instead of you.
func hurt_player(dmg: float, from: Vector2, air := false):
	if mech != null and mech.absorb(dmg):
		return
	super(dmg, from, air)

func spawn_enemy(p: Vector2, room: int, role := "?") -> Dictionary:
	var e: Dictionary = super.spawn_enemy(p, room, role)
	if str(e.role) != "sniper":
		e.range = float(e.range) * OPEN_RANGE
	return e

func roll_role() -> String:
	var r := super.roll_role()
	if r == "" and not str(mission.foe) in ["husk", "machine", "wrecker"] and rng.randf() < 0.04 * float(tier_n()):
		return "sniper"
	return r

# ---------------------------------------------------------- mining, salvage

func step_work(dt: float):
	if street != null and street.toiling(dt):
		return
	if work.is_empty():
		return
	if near == null or near.get("ref") != work.ref or player.moving or dead:
		work = {}
		return
	match str(work.kind):
		"scan":
			if survey.work(work.ref, dt):
				work = {}
		"ore":
			var o: Dictionary = work.ref
			var res := int(o.res)
			work.acc = float(work.acc) + g.sites.drill_rate(res) * g.sites.kit.tool_rate() * dt
			if float(work.acc) >= 1.0:
				var n := mini(int(work.acc), int(o.n))
				work.acc = float(work.acc) - n
				var got: int = g.sites.pack_add(res, n)
				o.n = int(o.n) - got
				if got > 0 and rng.randf() < 0.3:
					sparks.append({"p": o.p + Vector2(rng.randf_range(-8, 8), 0), "t": 0.3, "col": Color(g.db.res(res).color)})
				if g.sites.pack_room(res) <= 0:
					g.notify("Backpack full: stow it in your ship (%s)" % g.sites.pack_text(), Color("#ffcf4a"))
					work = {}
				elif int(o.n) <= 0:
					g.notify("Ore node worked out", Color("#a7e2d6"))
					work = {}
		"salvage":
			var s: Dictionary = work.ref
			s.t = float(s.t) + dt
			if int(t * 8.0) % 2 == 0:
				sparks.append({"p": s.p + Vector2(rng.randf_range(-6, 6), rng.randf_range(-4, 4)), "t": 0.15, "col": Color(1.0, 0.8, 0.4)})
			if float(s.t) >= cut_time():
				finish_cut(s)
				work = {}

func cut_time() -> float:
	var r: float = g.salvage.rating() if g.get("salvage") != null else 1.0
	return CUT_T / clampf(0.5 + 0.5 * r, 0.5, 2.0) / g.kith.cut_k()

## A part cut free goes on your salvage rack (sold at any station or a
## surface buyer); the black box is data the stations pay for.
func finish_cut(s: Dictionary) -> String:
	s.done = true
	var got := ""
	if contract.has("parts"):                    # for the story, not for sale
		got = str(s.label)
		loot_log.append(got)
		g.notify("You have: %s" % got, Color("#8fe07a"))
		g.audio.play("collect", Vector2.ZERO)
		return got
	if str(s.kind) == "box":
		g.salvage.st().boxes = int(g.salvage.st().boxes) + 1
		got = "Black box"
	else:
		got = g.salvage.add_component()
		var cr = g.get("crafting")
		if cr != null and cr.has_method("salvage_parts"):
			cr.salvage_parts(1, 0.3)
	g.sites.st().salvaged = int(g.sites.st().salvaged) + 1
	loot_log.append(got)
	g.notify("Cut free: %s" % got, Color("#8fe07a"))
	g.audio.play("collect", Vector2.ZERO)
	var left := 0
	for q in salvage_pts:
		if not q.done:
			left += 1
	if left == 0 and street == null:
		g.sites.mark_stripped(str(site.key))
	return got

## For tests: drill an ore node for dt seconds of work.
func drill(o: Dictionary, secs: float) -> int:
	var before: int = g.sites.pack_units()
	near = {"kind": "sf_ore", "ref": o}
	work = {"kind": "ore", "ref": o, "acc": 0.0}
	var k := 0
	while k < int(secs * 10.0) and not work.is_empty():
		player.moving = false
		near = {"kind": "sf_ore", "ref": o}
		step_work(0.1)
		k += 1
	return g.sites.pack_units() - before

# ------------------------------------------------------------- objective

func check_objective():
	if objective.done or SiteOffer.holds(self):
		return
	match str(objective.kind):
		"street":
			return                  # it says when it is over (street_jobs.gd)
		"clear":
			objective.done = alive() == 0
		"bounty":
			for e in enemies:
				if e.boss and e.dead:
					objective.done = true
		"rescue":
			objective.done = crew.following and crew.p.distance_to(ramp_p) < 70.0
		"fetch":
			objective.done = objective.taken
		"salvage":
			var left := 0
			for s in salvage_pts:
				if not s.done:
					left += 1
			objective.done = left <= 1 and _box_done()
		"hunt":
			objective.done = giant.check() if giant != null else fauna.hunt.check()
		"survey":
			objective.done = survey.check()
	if objective.done:
		g.audio.play("contract", Vector2.ZERO)
		if bool(objective.get("raid", false)) and claim_wi >= 0:
			g.outposts.repelled(claim_wi)
			claim_rev = int(g.outposts.rev)

func _box_done() -> bool:
	for s in salvage_pts:
		if str(s.kind) == "box" and not s.done:
			return false
	return true

func objective_text() -> String:
	if str(objective.kind) == "none":
		return ""
	if giant != null and str(objective.kind) == "hunt":
		return giant.text()
	if str(objective.kind) == "street":
		return street.text()
	if objective.done:
		if bool(objective.get("raid", false)):
			return ""
		return "Done: walk back to your ship and take off" + ("" if contract.get("stray", false) else " to finish the contract")
	match str(objective.kind):
		"fetch":
			return "%s, %d m" % [str(contract.item.where), int((objective.p as Vector2).distance_to(player.p) / 10.0)]
		"clear":
			if bool(objective.get("raid", false)):
				return "Raid! Drive the raiders off your claim: %d left" % alive()
			return "Clear %s: %d hostiles left" % [str(site.name), alive()]
		"bounty":
			return "Take down %s" % str(contract.get("boss", "the boss"))
		"hunt":
			return fauna.hunt.text()
		"survey":
			return survey.text()
		"rescue":
			return "Walk the survivors back to your ship" if crew.following else "Find the survivors (%s to help them up)" % g.controls.prompt("interact")
		"salvage":
			if str(contract.get("box", "")) != "":
				if contract.has("parts"):
					return "Fill your pockets: three of the trays, and %s (%s)" % [str(contract.box).to_lower(), g.controls.prompt("interact")]
				return "Cut %s and spare parts out of the wreck (%s)" % [str(contract.box), g.controls.prompt("interact")]
			return "Recover the black box and cut parts free (%s at the wreck)" % g.controls.prompt("interact")
	return ""

# ------------------------------------------------------------ interaction

func update_near():
	var keep = near if not work.is_empty() else null
	near = null
	prompt = ""
	if driving():
		var ni: Array = mech.near_info()
		near = ni[0]
		prompt = ni[1]
		return
	if lug.on() and lug.near():
		return                   # your hands are full
	var p: Vector2 = player.p
	for a in allies:
		if a.down and p.distance_to(a.p) < REVIVE_R:
			near = {"kind": "sf_revive", "a": a, "at": a.p}
			prompt = g.controls.prompt("interact") + " Revive %s" % str(a.name)
			return
	if keep != null and str(keep.kind) in ["sf_ore", "sf_salvage"] and p.distance_to(keep.at) < maxf(46.0, g.sites.kit.tool_reach() + 6.0):
		near = keep
		prompt = "Drilling..." if str(keep.kind) == "sf_ore" else "Cutting... %d%%" % int(100.0 * float(keep.ref.t) / cut_time())
		return
	if keep != null and str(keep.kind) == "sf_scan" and p.distance_to(keep.ref.p) < survey.reach(keep.ref) + 10.0:
		near = keep
		prompt = survey.prompt(keep.ref, true)
		return
	if giant != null and giant.near():
		return
	if kettle != null and kettle.near() or home_folk != null and home_folk.near():
		return
	if SiteOffer.near(self):
		return
	if street != null and street.near():
		return
	if life is FieldLife and life.near():
		return
	if dealer != null and dealer.near():
		return
	if SiteTwist.near(self):
		return            # a downed pilot (the distress twist)
	if p.distance_to(ramp_p) < SHIP_R:
		near = {"kind": "sf_ship", "at": ramp_p}
		if Dropships.spooling(self):
			prompt = "Engines spooling: hold the ramp  %.1f s" % float(xfil.spool)
		elif g.sites.pack_units() > 0 and g.sites.hold_room() > 0:
			prompt = g.controls.prompt("interact") + " Stow %s in the hold" % g.sites.pack_text()
		else:
			prompt = g.controls.prompt("interact") + " Board and take off" + (" (finishes the contract)" if not contract.is_empty() and objective.done and not GiantHunt.wild(contract) and not contract.get("stray", false) else "")
		if PadWalk.can(self) and not Dropships.spooling(self):
			prompt += "  ·  walk up the ramp to go aboard"
		return
	if mech != null and not mech.wrecked and not SiteOffer.laden(self) and p.distance_to(mech.p) < Mech.BOARD_R:
		near = {"kind": "sf_mech", "at": mech.p}
		prompt = g.controls.prompt("interact") + " " + mech.board_text() + ("  ·  ore bin %s" % g.sites.kit.hopper_text() if g.sites.kit.hopper_units() > 0 else "")
		return
	if str(objective.get("kind", "")) == "fetch" and not objective.taken and p.distance_to(objective.p) < 34.0:
		near = {"kind": "sf_fetch", "at": objective.p}
		prompt = g.controls.prompt("interact") + " Take %s" % str(contract.item.name)
		return
	if games != null and not games.near(p).is_empty():
		var m: Dictionary = games.near(p)
		near = {"kind": "machine", "m": m, "at": m.p}
		prompt = g.controls.prompt("interact") + " " + games.ask(m)
		return
	if Discs.close_to(record, p):
		near = {"kind": "record", "at": record.p}
		prompt = g.controls.prompt("interact") + " Take the record"
		return
	for st in stands:
		if p.distance_to(st.p + Vector2(0, 10)) < STAND_R:
			var si := stand_info(st)
			near = {"kind": "sf_stand", "s": st, "at": st.p}
			prompt = g.controls.prompt("interact") + " %s: %s" % [str(si.verb), str(si.name)]
			return
	for k in kiosks:
		if p.distance_to(k.p) < 34.0 and not (str(k.kind) == "sf_train" and map.has("stops")):
			near = {"kind": "sf_kiosk", "k": k, "at": k.p}
			prompt = g.controls.prompt("interact") + " " + str(k.label)
			return
	if not crew.is_empty() and not crew.following and not crew.get("lame", false) and p.distance_to(crew.p) < 34.0:
		near = {"kind": "sf_survivor", "at": crew.p}
		prompt = g.controls.prompt("interact") + " Help the survivors up"
		return
	for n in npcs:
		if n.has("says") and not (n.says as Array).is_empty() and p.distance_to(n.p) < 34.0:
			near = {"kind": "sf_talk", "n": n, "at": n.p}
			prompt = g.controls.prompt("interact") + " Talk to %s" % str(contract.get("crew_as", "the Clan crew"))
			return
	var cut := 34.0                          # a part to cut free that is nearer than the body lying on it goes first
	for q in salvage_pts:
		if not q.done:
			cut = minf(cut, p.distance_to(q.p))
	for d in drops:
		if p.distance_to(d.p) < 32.0 and not (d.items as Array).is_empty() and (cut >= 34.0 or p.distance_to(d.p) < cut):
			near = {"kind": "drop", "d": d, "at": d.p}
			prompt = g.controls.prompt("interact") + (box_prompt(d) if d.kind == "box" else " Skin %s" % str(d.who) if d.has("an") else " Search them" if d.get("cuffed", false) else " Search the body")
			return
	if lug.near():
		return
	var fl: Dictionary = g.dropped.in_reach() if g.get("dropped") != null else {}
	if not fl.is_empty():
		near = {"kind": "floor", "it": fl, "at": g.dropped.pos(fl)}
		prompt = g.dropped.prompt(fl)
		return
	for c in crates:
		if not c.open and p.distance_to(c.p) < 30.0:
			near = {"kind": "sf_crate", "c": c, "at": c.p}
			prompt = g.controls.prompt("interact") + " Open the %s" % ("cache" if c.rare else "crate")
			return
	for s in salvage_pts:
		if not s.done and p.distance_to(s.p) < 34.0:
			near = {"kind": "sf_salvage", "ref": s, "at": s.p}
			prompt = g.controls.prompt("interact") + " %s: %s" % ["Take" if contract.has("parts") else "Cut free", str(s.label)]
			return
	var mk: Dictionary = survey.in_reach() if survey != null else {}
	if not mk.is_empty():
		near = {"kind": "sf_scan", "ref": mk, "at": mk.p}
		prompt = survey.prompt(mk, false)
		return
	for o in ore_nodes:
		if int(o.n) > 0 and p.distance_to(o.p) < g.sites.kit.tool_reach():
			near = {"kind": "sf_ore", "ref": o, "at": o.p}
			var room: int = g.sites.pack_room(int(o.res))
			prompt = (g.controls.prompt("interact") + " Drill %s" % str(g.db.res(int(o.res)).name)) if room > 0 else "Backpack full: stow it in your ship"
			return
	if giant != null and giant.near_last():
		return
	SiteOffer.last(self)
	if near == null and contract.is_empty() and calm and modal == null and pfly == null:
		near = g.crew.beside(self, npcs)
		if near != null:
			prompt = g.controls.prompt("interact") + " Talk to %s  ·  %s" % [str(near.c.name), str(near.what)]
	var pet = pets.near() if pets != null and modal == null and pfly == null and (near == null or near.has("p") and str(near.kind) == "person") else null
	if pet != null and (near == null or float(pet.d) < (near.p as Vector2).distance_to(p)):
		near = pet
		prompt = g.controls.prompt("interact") + " %s  ·  %s" % [str(pet.what), str(pet.name)]
	if near == null:
		_everyday_near()
	if near == null and map.has("stops") and ride.is_empty() and pfly == null and not driving():
		for d in map.stops:            # anywhere along the train: you press the train itself
			var c := _train(d)
			if absf(p.x - c.p.x) < TRAIN_LONG and p.y - c.front(0.0).y > -62.0 and p.y < map.stops[d].y + 34.0:     # as far back as the stop on the map
				near = {"kind": "sf_kiosk", "k": {"kind": "sf_train", "p": c.p}, "at": Vector2(clampf(p.x, c.p.x - 200.0, c.p.x + 200.0), c.p.y - 14.0)}

## Is this point of the screen on the train you stand by?
func on_train(s: Vector2) -> bool:
	if not _by_train():
		return false
	return _train(CityForm.area_at(map, player.p).d).struck((s - world.position) / world.scale, vox.view_tan, TRAIN_LONG)

func _by_train() -> bool:
	return near is Dictionary and near.has("k") and str(near.k.kind) == "sf_train" and map.has("stops") and modal == null and pfly == null and ride.is_empty()

## What is there for anybody: a machine, a stall, a free seat (onfoot/everyday.gd).
func _everyday_near():
	if everyday == null or modal != null or pfly != null or driving() or alive() > 0:
		return
	var a: Dictionary = everyday.near()
	if not a.is_empty():
		near = {"kind": "thing", "at": a.p, "thing": a}
		prompt = "%s %s  ·  %s" % [g.controls.prompt("interact"), everyday.title(a), everyday.what(a)]
		return
	var s: Dictionary = everyday.near_seat([], npcs.filter(func(n): return (n.p as Vector2).distance_to(player.p) < 80.0).map(func(n): return n.p))
	if not s.is_empty():
		near = {"kind": "seat", "at": s.p, "seat": s}
		prompt = g.controls.prompt("interact") + " Sit down"

func player_pose() -> String:
	var ps := super()
	var mine: String = everyday.pose(ps) if everyday != null else ""
	if games != null and games.pose() != "":
		return games.pose()
	return ps if mine == "" else mine

func interact():
	if everyday != null and everyday.sat():
		everyday.rise()
		return
	if near == null:
		open_terminal()
	if near == null or leaving or modal != null:
		return
	if str(near.kind).begins_with("mech_"):
		mech.interact(near)
		return
	if near.has("pet"):
		pets.pet(near.pet)
		return
	if str(near.kind) == "person":
		CrewUI.talk_to(g, self, near)
		return
	acts.used(near)
	match str(near.kind):
		"giant":
			giant.use(near)
		"kettle":
			kettle.use(near)
		"folk":
			home_folk.use(near)
		"machine":
			games.open(self, near.m)
		"thing":
			everyday.use(near.thing)
		"seat":
			everyday.sit(near.seat)
		"record":
			g.discs.take(record)
		"street":
			street.use(near)
		"life":
			life.use(near)
		"dealer":
			dealer.use()
		"sf_mech":
			mech.board()
		"sf_revive":
			revive(near.a)
		"sf_talk":
			var li := int(contract.get("said", 0))
			var ls: Array = near.n.says
			contract.said = li + 1
			near.n.face = (player.p - (near.n.p as Vector2)).angle()
			near.n.wait = 6.0
			var who := str(contract.get("crew_as", "the Clan crew")).trim_prefix("the ").capitalize()
			g.comms.say(str(contract.get("crew_who", "Dagny Brack")) if li % ls.size() == 0 else who, str(site.name), str(ls[li % ls.size()]), g.factions.color("rust"), false, true)
		"sf_scan":
			work = {"kind": "scan", "ref": near.ref, "acc": 0.0}
			g.audio.play("clamp", Vector2.ZERO)
		"sf_ship":
			use_ship()
		"sf_kiosk":
			use_kiosk(near.k)
		"lug":
			lug.use(near)
		"sf_stand":
			use_stand(near.s)
		"sf_crate":
			open_crate(near.c)
		"drop":
			var dr: Dictionary = near.d
			if dr.has("an"):
				g.audio.play("skin", Vector2.ZERO)
			acts.then(0.35, func(): open_drop(dr))
		"floor":
			if g.dropped.take(near.it) > 0 and str(near.it.k).begins_with("gun:"):
				swapped()
		"sf_fetch":
			objective.taken = true
			loot_log.append(str(contract.item.name))
			g.notify("You have: %s" % str(contract.item.name), Color("#8fe07a"))
			g.audio.play("collect", Vector2.ZERO)
			alert_near(player.p, 260.0)
		"sf_salvage":
			work = {"kind": "salvage", "ref": near.ref, "acc": 0.0}
		"sf_ore":
			if g.sites.pack_room(int(near.ref.res)) > 0:
				work = {"kind": "ore", "ref": near.ref, "acc": 0.0}
				g.audio.play("clamp", Vector2.ZERO)
		"sos":
			SiteTwist.use(self)
		"offer_cuff", "offer_lift", "offer_down":
			SiteOffer.use(self, near)
		"sf_survivor":
			crew.following = true
			g.notify("The survivors are following you: get them to your ship", Color("#8fe07a"))

func use_ship():
	if g.sites.pack_units() > 0 and g.sites.hold_room() > 0:
		var n: int = g.sites.stow()
		g.notify("Stowed %d units in the hold" % n, Color("#8fe07a"))
		g.audio.play("collect", Vector2.ZERO)
		return
	if not Dropships.take_off(self):
		return            # they're on you: the engines spool while you hold the ramp
	leave()

## You can land here with or without a contract, so gear waits for the place.
func body_key() -> String:
	return "site:" + str(site.key)

func site_key_now() -> String:
	return str(opts.get("site_key", site.get("key", "")))

## Shops and desks. Each is the matching Wristlink page or a counter action.
func use_kiosk(k: Dictionary):
	var wi: int = g.sites.planet_of(site)
	match str(k.kind):
		"sf_train":
			if map.has("stops"):
				open_transit()
			else:
				_ride(str(k.get("to", "port")))
			return
		"sf_shop", "sf_showroom", "sf_workshop":
			open_shop(str(k.get("zone", "")), str(k.kind) == "sf_workshop", "", int(k.get("hull", -1)))
		"sf_hall":
			# v0.77: the walkable Sales Hall is part of the capital city
			leaving = g.sales_hall_enter_city(site_key_now(), int(ship_pad.n))
		"sf_contracts":
			g.ui.open("c_onfoot")
		"sf_fab":
			open_modal(CraftWin.Bench.new(g, self, "station"))
		"sf_outfit":
			g.ui.open("inventory")
		"sf_tower":
			g.notify("%s Tower: you're on pad %d. Contracts at the board, fuel at the pads." % [str(site.name), int(ship_pad.n)], Color("#7fd3ff"))
		"sf_med":
			var fee: float = g.pay.tidy(120.0 * g.pay.cost_mult()) if g.pay.has_method("tidy") else 120.0
			if float(player.hp) >= g.personal.max_hp() and (g.get("roles") == null or g.roles.injury() <= 0.0):
				g.notify("The medic waves you through: nothing to patch up", Color("#a7e2d6"))
				return
			if float(g.S.credits) < fee:
				g.notify("The med bay wants ₢%s" % g.fmt(fee), Color("#ff8a4a"))
				return
			g.S.credits = float(g.S.credits) - fee
			player.hp = g.personal.max_hp()
			if g.get("roles") != null:
				g.roles.set_injury(0.0)
			g.notify("Patched up (₢%s)" % g.fmt(fee), Color("#8fe07a"))
		"sf_galley":
			if float(g.S.credits) < 30.0:
				return
			g.S.credits = float(g.S.credits) - 30.0
			player.hp = minf(g.personal.max_hp(), float(player.hp) + 25.0)
			g.needs.fill({"food": 60.0, "water": 60.0})
			g.notify("A hot meal at the galley (₢30)", Color("#8fe07a"))
		"sf_fuel":
			g.S.fuel = g.fuel.cap()
			var cost: float = g.pilot.repair_cost() if g.get("pilot") != null else 0.0
			if cost > 0.0 and float(g.S.credits) >= cost:
				g.pilot.repair_all()
				g.notify("Refuelled and repaired (₢%s)" % g.fmt(cost), Color("#8fe07a"))
			else:
				g.notify("Refuelled", Color("#8fe07a"))
		"sf_claim":
			g.ui.open("outposts")
		"sf_silo":
			var n: int = g.outposts.load_hold(claim_wi) if claim_wi >= 0 else 0
			if n > 0:
				g.notify("Loaded %d units from the silo into your hold" % n, Color("#8fe07a"))
			elif claim_wi >= 0 and g.outposts.silo_units(claim_wi) > 0:
				g.notify("No room in your hold", Color("#ff8a4a"))
			elif claim_wi >= 0 and g.outposts.lifted(claim_wi):
				g.notify("The silo goes up to your stock and cargo bay by orbital lift", Color("#a7e2d6"))
			else:
				g.notify("The silo is empty", Color("#a7e2d6"))
		"sf_bunk":
			player.hp = g.personal.max_hp()
			if g.get("roles") != null:
				g.roles.set_injury(0.0)
			g.notify("You rest in the hab: patched up", Color("#8fe07a"))
		"sf_garage":
			g.notify("The garage keeps your ground vehicles repaired and fuelled", Color("#a7e2d6"))
		"sf_trade":
			var v: float = g.sites.sell_pack(wi)
			var r: float = g.salvage.sell_rack() if g.get("salvage") != null else 0.0
			if v > 0.0:
				g.notify("Ore sold: +₢%s" % g.fmt(v), Color("#ffd27a"))
			elif r <= 0.0:
				g.notify("Nothing to sell: bring ore in your backpack or salvage on your rack", Color("#a7e2d6"))
	g.audio.play("tick", Vector2.ZERO)

## v0.83: you built, sold or repaired something on this claim, or raiders
## arrived: rebuild the site around you (once no window is open).
func _claim_changed():
	if claim_wi < 0 or leaving or g.get("outposts") == null or int(g.outposts.rev) == claim_rev:
		return
	if (g.ui != null and g.ui.blocking()) or modal != null or g.scenes.busy() or alive() > 0:
		return
	claim_rev = int(g.outposts.rev)
	if not g.outposts.has_claim(claim_wi):
		return
	var o := opts.duplicate()
	o.label = str(site.name).to_upper()
	o.pad = int(ship_pad.get("n", 1))     # your ship stays on its pad
	g.scenes.switch("surface", o)

## A capital city's shop counter (city_shop.gd), over the scene.
func open_shop(zone: String, workshop := false, section := "", hull := -1):
	if modal != null:
		modal.queue_free()
	var m
	if Terminal.LOOK.has(zone) and not workshop:
		var lk: Array = Terminal.LOOK[zone]
		m = Terminal.Creator.new(g, self, str(lk[0]), "", str(lk[1]) if str(lk[1]) != "" else section)
	elif zone == "law":
		m = preload("res://src/stations/char_panels.gd").LawDesk.new(g, self)
	else:
		m = CityShop.new(g, self, zone, site, workshop)
		if hull >= 0:
			m.show_hull(hull)
		m.on_bought = func(item):
			if str(item.get("kind", "")) == "hull":
				_replace_ship()
	open_modal(m)

func open_modal(m):
	if modal != null and is_instance_valid(modal) and modal != m:
		modal.queue_free()
	modal = m
	add_child(m)
	g.audio.play("panel", Vector2.ZERO, -4.0)
	m.closed.connect(func():
		modal = null
		g.personal.apply_tints(vox))

## A new hull from the showroom stands on your pad at once.
func _replace_ship():
	_place_ship()
	exit_p = ramp_p

func leave():
	if leaving or street != null and street.leaves():
		return
	var note := ""
	SiteOffer.leaving(self)
	if street != null:
		street.left()
	if g.get("roles") != null:
		g.roles.squad_back(allies, objective.done)
		g.roles.set_injury(g.personal.max_hp() - float(player.hp))
	if g.sites.pack_units() > 0:
		g.sites.stow()
	if mech != null and not mech.lent or g.sites.kit.hopper_units() > 0 or bool(g.sites.kit.rv().wrecked):
		var rn: String = g.sites.kit.recover()
		if rn != "":
			g.notify(rn, Color("#a7e2d6"))
	if str(contract.get("type", "")) == "hunt" and objective.done and giant == null and not fauna.hunt.hand_over():
		objective.done = false        # sold or dropped some of the hides since
	var visit: bool = bool(contract.get("stray", false))      # a boss at home, whom nobody pays for (haunts.gd)
	if visit:
		g.haunts.left(contract)
	elif not contract.is_empty() and objective.done and not GiantHunt.wild(contract):
		if not loot_log.is_empty():
			note = " · loot: " + ", ".join(loot_log.slice(0, 4))
		g.ground.complete(note)
	if giant != null:
		giant.lost()
	leaving = true
	if GiantHunt.wild(contract):
		g.bhunts.left_stray(contract, giant.met, giant.roused)
	elif giant != null and bool(contract.hunt.get("gone", false)) and not objective.done:
		g.ground.fail("%s has gone" % str(contract.hunt.name))
		g.notify("Contract lost: %s has gone somewhere nobody will follow" % str(mission.hunt.name), Color("#ff8a4a"))
	var ld = g.get("landing")
	if can_pad_fly() and ld.landed():
		start_pad_fly("out")      # v0.181 lift off from the real pad, then the climb
	elif ld != null and ld.has_method("take_off"):
		ld.take_off()
	elif g.get("scenes") != null:
		g.scenes.exit({"exit_label": "LIFT OFF", "exit_sub": str(site.name)})

# ------------------------------------------------------------- draw

func draw_room(v):
	var vt: float = v.view_tan
	NightOps.lights(self, v)          # flares and the suit light first, so they get light slots
	duel.draw(v)
	Dropships.draw(self, v)
	SiteTwist.draw(self, v)
	SiteRun.draw(self, v)
	SiteOffer.draw(self, v)
	var still: bool = g.settings.get("motion", false)      # reduced motion
	for pr in _props_near():
		var p: Vector2 = pr[1]
		if visible_at(p, 140.0):
			var fl := 0.0
			if near is Dictionary and near.has("k") and near.k.p == p:
				fl = 0.22
			var tn := Color(float(pr[4]) / 255.0, 0, fl, 1)
			var gz := ground_lift(p) + (float(pr[7]) if pr.size() > 7 else 0.0)
			var ord: float = pr[6] if pr.size() > 6 else p.y
			var nm := moves.skin_at(pr[0], p, pr[2], pr[3], tn, gz, ord)
			v.put(nm if still else Lively.pose(v, nm, p, t), p, pr[2], pr[3], tn, gz, ord)
	moves.draw_seen(v)
	for a in giants:
		if view_rect.grow_individual(AdGiants.REACH.x, 40.0, AdGiants.REACH.x, AdGiants.REACH.y).has_point(a.p):
			AdGiants.draw(v, a, ground_lift(a.p), 0.0 if still else t)
	SmallFinds.draw(v, small, view_rect, ground_lift)
	if games != null:
		games.draw(v, view_rect, ground_lift, 0.0 if still else t)
	if not record.is_empty() and visible_at(record.p, 60.0):
		Discs.draw(v, record, ground_lift(record.p), 0.0 if still else t)
	for a in map.get("wonders", []):
		if Wonders.seen(a, view_rect):
			Wonders.draw(v, a, ground_lift(a.p), 0.0 if still else t)
	for o in ore_nodes:
		if visible_at(o.p, 50.0):
			var hl := 0.25 if near is Dictionary and near.get("ref") == o else 0.0
			var sc := (1.3 if o.big else 1.0) * (0.55 + 0.45 * float(o.n) / float(o.max))
			v.put("vx_ter_ore_%d" % int(o.v), o.p, float(int(o.p.x) % 7), sc, Color(float(o.res) / 255.0, 0, hl, 1), ground_lift(o.p), o.p.y)
			if int(o.n) > 0:
				v.add_light(o.p, 14.0 + ground_lift(o.p), 60.0, Color(g.db.res(int(o.res)).color), 0.5)
	if str(objective.get("kind", "")) == "fetch" and not objective.taken and visible_at(objective.p, 60.0):
		CrewSite.stand(self, v, contract.item, objective.p, ground_lift(objective.p))
	for s in salvage_pts:
		if not s.done and visible_at(s.p, 40.0):
			v.add_light(s.p, 10.0 + ground_lift(s.p), 50.0, Color(1.0, 0.75, 0.3) if str(s.kind) == "part" else Color(1.0, 0.3, 0.2), 0.5 + 0.3 * sin(t * 4.0))
	if g.get("dropped") != null:
		g.dropped.draw(v, floor_area(), ground_lift, near.get("it") if near is Dictionary else null, visible_at)
	for d in drops:
		if visible_at(d.p, 40.0):
			var lit: bool = near is Dictionary and near.has("d") and is_same(near.d, d)
			if d.has("an"):
				Hunting.draw_body(self, v, d, lit)
			elif not (d.items as Array).is_empty():
				var gz := ground_lift(d.p)
				if d.kind == "box":
					v.put("vx_int_body_box", d.p, 0.0, 1.0, Color(0, 0, 0.3 if lit else 0.0, 1), gz, d.p.y)
				else:
					v.put("vx_int_loot_drop", d.p + Vector2(10, 7), 0.5, 0.65, Color(0, 0, 0.3 if lit else 0.0, 1), gz, d.p.y - 2.0)
				v.add_light(d.p, 12.0 + gz, 40.0, Color(0.3, 1.0, 0.9) if d.kind == "box" else Color(1.0, 0.75, 0.3), 0.5)
	for c in crates:
		if visible_at(c.p, 40.0):
			v.put(acts.crate_model(c), c.p, 0.0, 1.0 if not c.rare else 1.3, Color(0, 0, 0.3 if near is Dictionary and near.get("c") == c else 0.0, 1), ground_lift(c.p), c.p.y)
	for st in stands:
		if not visible_at(st.p, 50.0):
			continue
		var gz := ground_lift(st.p)
		if (st.info as Dictionary).is_empty() or t - float(st.get("it", -9.0)) > 1.0:
			stand_info(st)          # prices and locks follow your credits
			st.it = t
		Showroom.draw_stand(self, v, st, st.info, gz, near is Dictionary and near.get("s") == st)
		v.add_light(st.p, gz + 30.0, 46.0, Color(1.0, 0.84, 0.62), 0.35)
	for d in showcase:
		if visible_at(d.p, 80.0):
			v.put(d.model, d.p, -PI * 0.5 + 0.35 * sin(t * 0.3), float(d.k), Color(0, 0, 0, 1), ground_lift(d.p) + 8.0, d.p.y + 30.0)
			v.add_light(d.p, ground_lift(d.p) + 40.0, 90.0, Color(0.7, 0.85, 1.0), 0.5)
	# your ship on its pad, gear down
	var c0: Vector2 = ship_pad.c
	if pfly != null:
		pfly.draw_ship(v)
	elif inside == null and visible_at(c0, ship_len):
		var paint := ship_paint()
		Parts.put_hull(v, ship_model, c0, -PI * 0.5, ship_k, paint, ground_lift(c0) + 3.0, c0.y + ship_len * 0.45, g.vworld.fit.parts.parked() if g != null and g.get("vworld") != null and not g.S.is_empty() else null)
		Gear.draw(v, ship_model, c0, -PI * 0.5, ship_k, 1.0, 0.0, ground_lift(c0), c0.y + ship_len * 0.45, paint)
		draw_way(v)
		v.add_light(ramp_p, ground_lift(ramp_p) + 12.0, 70.0, Color(0.5, 0.9, 1.0), 0.8)
	_traffic_draw(v)
	if map.has("stops"):
		_trains_draw(v)
	if depth != null:
		depth.draw(v)
	if store != null:
		store.draw(v)
	if map.has("marks"):
		Gen.towns().draw(self, v)
	if day != null:
		day.draw(v)
	if brood_yard != null:
		brood_yard.draw(v)
	if dealer != null:
		dealer.draw(v)
	flora.draw(v)
	if den_floor != null:
		den_floor.draw(v)
	if meadow != null:
		meadow.draw(v)
	fauna.draw(v)
	if pets != null:
		pets.draw(v)
	if fun != null:
		fun.draw(v)
	if giant != null:
		giant.draw(v)
	if kettle != null:
		kettle.draw(v)
	if home_folk != null:
		home_folk.draw(v)
	if survey != null:
		survey.draw(v)
	if mech != null:
		mech.draw(v)
	if street != null:
		street.draw(v)
	if life is FieldLife:
		life.draw_place(v)
	for e in enemies:
		if not e.dead and visible_at(e.p, 30.0):
			draw_enemy(v, e)
	for nd in nades:
		if visible_at(nd.p, 20.0):
			v.put(Boosts.model(str(nd.kind)), nd.p, float(nd.t) * 9.0, 1.0, Color(0, 0, 0, 1), ground_lift(nd.p) + nade_z(nd), nd.p.y + 0.2)
	for b in blasts:
		v.add_light(b.p, ground_lift(b.p) + 16.0, float(b.r) * 2.2, Color(1.0, 0.65, 0.3), float(b.t) * 3.0)
	draw_booms(v)
	for n in npcs:
		if visible_at(n.p, 30.0):
			if street != null and street.draw_npc(v, n):
				continue
			var base := str(n.model)
			if base == "folk":
				var near_you: bool = player.p.distance_to(n.p) < 46.0
				var r := Folk.dice(n.folk, 1)
				var arms := ("drink0" if r < 0.1 else ("slate0" if r < 0.2 else ("carry" if r < 0.28 else ""))) if n.moving else Folk.doing(n.folk, "idle", t)
				if day != null:
					var a: String = day.arms(n)
					arms = arms if a == "-" else a
				if mingle != null and not n.has("hail"):
					var c: String = mingle.arms(n)
					arms = arms if c == "-" else c
				var turn := Folk.toward(n.p, float(n.face), player.p) if near_you or n.has("hail") else Folk.glance(n.folk, t) * (0.5 if n.moving else 1.0)
				if n.get("ring") != null and not n.moving and not n.has("hail") and not n.has("heed"):
					turn = mingle.turn(n)
				Folk.draw(v, n.folk, n.p, n.face, ground_lift(n.p), n.p.y + 0.1, float(n.walk), n.moving, arms, str(n.get("legs", "")), turn)
				continue
			if base == "plate":              # the landing zone's guards, in a set of their own
				Folk.armoured(v, n.plate, n.p, float(n.face), Gait.pose(float(n.walk), true) if n.moving else "idle", ground_lift(n.p) + Gait.bounce(float(n.walk), n.moving), n.p.y + 0.1)
				continue
			var nm2 := Gait.frame(base, float(n.walk), true, v) if n.moving else base + "_idle"
			v.put(nm2, n.p, n.face, 1.0, Color(0, 0, 0, 1), ground_lift(n.p), n.p.y + 0.1)
	if not crew.is_empty() and not crew.get("carried", false):
		acts.person(v, crew, ground_lift(crew.p), crew.p.y + 0.1, false, Color(0, 0, 0, 1), not crew.following)
	for a in allies:
		if visible_at(a.p, 30.0):
			acts.person(v, a, ground_lift(a.p), a.p.y + 0.1)
	if inside == null and not dead and not driving() and pfly == null and not might.under():
		var pose := player_pose()
		var lift: float = ground_lift(player.p) + player_bob(pose) + (street.lift() if street != null else 0.0)
		var ord: float = vaults.order(player.p.y) + 0.1
		if not ride.is_empty():           # on the train's floor, over its cut side
			var car := _train(ride.at)
			lift += car.lift(player.p) - car.z
			ord = car.your_order(player.p)
		rolls.draw(v)
		if everyday != null:
			lift += everyday.up()
			everyday.draw(v, lift, ord)
		var n0: int = v.queue.size()
		g.personal.draw(v, player.p, acts.face(float(player.face)), lift, ord, pose, player_look() if games == null or games.look().is_empty() else games.look(), feel.your_kick(), acts.spin(), acts.joints(pose))
		duel.mine(v, n0)
	if not driving() and pfly == null:
		pair.draw(v)
		might.draw(v)
	doorways.draw(v)
	feel.draw(v)
	acts.draw(v)
	glimmer.draw(v)
	sprig.draw(v)
	acts.draw_shots(v, GUN_H)
	# lights: the nearest lamps, your suit lamp, muzzle flashes
	var ls: Array = (map.lamps as Array).duplicate() if lmap == null else []
	ls.sort_custom(func(a, b): return a.distance_to(player.p) < b.distance_to(player.p))
	for i in range(mini(4, ls.size())):
		v.add_light(ls[i], 30.0 + ground_lift(ls[i]), 110.0, look.lamp, float(look.lamp_k) if not outpost_day else maxf(float(look.lamp_k), day.lamp_k() * (1.0 - day.sun)))
	v.add_light(player.p, 30.0 + ground_lift(player.p), 100.0, Color(0.7, 0.85, 1.0), 0.3)
	var nb := 0
	for b in bullets:
		if nb < 6 and visible_at(b.p, 20.0):
			v.add_light(b.p, GUN_H + ground_lift(b.p), 40.0, b.col, 0.8)
			nb += 1

## A whole city has thousands of props and solids: both are filed by cell, so
## a frame and a footstep only look at what is near. Solids come and go (ships
## on the pads): the file is made again when their number changes.
const CELL := 384.0
var prop_cells := {}
var solid_cells := {}
var solid_n := -1

func _file_props():
	prop_cells = {}
	for pr in props:
		var p: Vector2 = pr[1]
		prop_cells.get_or_add(Vector2i(floori(p.x / CELL), floori(p.y / CELL)), []).append(pr)

func _props_near() -> Array:
	if prop_cells.is_empty():
		return props
	var out: Array = []
	var a := ((view_rect.position - Vector2(160, 160)) / CELL).floor()
	var b := ((view_rect.end + Vector2(160, 160)) / CELL).floor()
	for y in range(int(a.y), int(b.y) + 1):
		for x in range(int(a.x), int(b.x) + 1):
			out.append_array(prop_cells.get(Vector2i(x, y), []))
	return out

func _solids_near(p: Vector2) -> Array:
	if not bool(map.get("whole", false)):
		return solids
	if solid_n != solids.size() + covers.size():
		solid_n = solids.size() + covers.size()
		solid_cells = {}
		for s: Rect2 in solids + covers:
			if s.size.x > CELL * 12.0:          # the rail: a band across the map
				solid_cells.get_or_add("wide", []).append(s)
				continue
			for y in range(floori((s.position.y - 16.0) / CELL), floori((s.end.y + 16.0) / CELL) + 1):
				for x in range(floori((s.position.x - 16.0) / CELL), floori((s.end.x + 16.0) / CELL) + 1):
					solid_cells.get_or_add(Vector2i(x, y), []).append(s)
	return solid_cells.get(Vector2i(floori(p.x / CELL), floori(p.y / CELL)), []) + solid_cells.get("wide", [])

## Everything that stops your feet within a couple of steps of p.
func low_near(p: Vector2) -> Array:
	var out: Array = []
	var seen := {}
	for d in [Vector2(-70, -70), Vector2(70, -70), Vector2(-70, 70), Vector2(70, 70)]:
		var c := Vector2i(floori((p.x + d.x) / CELL), floori((p.y + d.y) / CELL))
		if not seen.has(c):
			seen[c] = true
			out.append_array(_solids_near(p + d))
	return out

## After props and covers were put down in a city already standing (street_rows.gd).
func sort_low():
	if bool(map.get("whole", false)):
		_file_props()
		solid_n = -1

func blocked(p: Vector2, r: float) -> bool:
	if store != null and store.show.blocked(p, r):
		return true
	if not bool(map.get("whole", false)):
		return super.blocked(p, r)
	for d in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r * 0.6), Vector2(0, -r * 0.6)]:
		if not floor_at(p + d):
			return true
	var box := Rect2(p - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2))
	for s: Rect2 in _solids_near(p):
		if s.intersects(box):
			return true
	return thrown.blocks(box)

## Soft contact shadows under everything that stands on the ground (people,
## props, your ship): grounding the voxels in the terrain.
var _blob: Texture2D
func blob() -> Texture2D:
	if _blob == null:
		var gt := GradientTexture2D.new()
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 64
		gt.height = 64
		var gr := Gradient.new()
		gr.set_color(0, Color(0, 0, 0, 0.42))
		gr.set_color(1, Color(0, 0, 0, 0.0))
		gt.gradient = gr
		_blob = gt
	return _blob

func _shadow(p: Vector2, r: float, a := 1.0):
	var vt: float = vox.view_tan
	var q := p - Vector2(0, ground_lift(p) * vt) + Vector2(r * 0.25, r * 0.2)
	shade.draw_texture_rect(blob(), Rect2(q - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1, 1, 1, a))

func draw_shade():
	if depth != null:
		depth.shade(shade)
	if store != null:
		store.shade(shade)
	if map.has("bridges"):
		Gen.towns().shade(self, shade)
	if day != null:
		day.shade(shade)
	if brood_yard != null:
		brood_yard.shade()
	if dealer != null:
		dealer.shade()
	fauna.shade()
	if pets != null:
		pets.shade(func(p, r): _shadow(p, r))
	if fun != null:
		fun.shade(func(p, r): _shadow(p, r))
	if giant != null:
		giant.shade()
	if kettle != null:
		kettle.shade()
	if home_folk != null:
		home_folk.shade()
	if duel.on():
		duel.b.shade_more()
	for o in ore_nodes:
		if visible_at(o.p, 30.0):
			_shadow(o.p, 22.0 if o.big else 15.0, 0.7)
	if pfly != null:
		pfly.draw_shadow()
	elif visible_at(ship_pad.c, ship_len):
		_shadow(ship_pad.c, ship_len * 0.42, 0.9)
	for e in enemies:
		if not e.dead and visible_at(e.p, 20.0):
			_shadow(e.p, 11.0 if not duel.owns(e) else (0.0 if duel.away() else duel.b.WIDE * 1.7))
	for n in npcs:
		if visible_at(n.p, 20.0):
			_shadow(n.p, 11.0)
	for a in allies:
		if visible_at(a.p, 20.0):
			_shadow(a.p, 11.0)
	if not crew.is_empty() and not crew.get("carried", false):
		_shadow(crew.p, 11.0)
	if street != null:
		street.shade()
	if mech != null and visible_at(mech.p, 60.0):
		_shadow(mech.p, 28.0, 0.9)
	Dropships.shade(self)
	if not dead and not driving():
		_shadow(player.p, 11.0)

## Marks over the voxels, lifted to gun height above the
## ground they fly over; the haze that softens the back ridge into the sky.
func draw_fx():
	var vt: float = vox.view_tan
	draw_combat_fx(func(p): return Vector2(0, -(GUN_H + ground_lift(p)) * vt))
	draw_cone(Vector2(0, -(GUN_H + ground_lift(player.p)) * vt))
	Dropships.fx(self, vt)
	if depth != null:
		depth.fx(fx_node, vt)
	NightOps.fx(self, vt)
	if mech != null:
		mech.draw_fx(fx_node, vt)
	draw_aim(Vector2(0, -(GUN_H + ground_lift(player.p)) * vt))
	for e in enemies:
		if not e.dead and not e.has("duel") and (e.boss or float(e.hp) < float(e.max_hp)) and visible_at(e.p, 20.0):
			var top: Vector2 = e.p + Vector2(-10, -(40.0 + ground_lift(e.p)) * vt - 6.0)
			fx_node.draw_rect(Rect2(top, Vector2(20, 2.5)), Color(0, 0, 0, 0.6))
			fx_node.draw_rect(Rect2(top, Vector2(20.0 * float(e.hp) / float(e.max_hp), 2.5)), Color(1.0, 0.3, 0.2))
			g.bosses.name_tag(fx_node, e, top, t)
	if giant != null:
		giant.fx(fx_node, vt)
	if fauna.hunt != null:
		fauna.hunt.bars(fx_node, vt)
	if street != null:
		street.fx()
	if life is FieldLife:
		life.fx()
	if dealer != null:
		dealer.fx()
	if survey != null:
		survey.draw_fx(fx_node, vt)
	# the pad ring under your ship's ramp, so you can always find the way home
	var rl := Vector2(0, -ground_lift(ramp_p) * vt)
	if inside == null:
		fx_node.draw_arc(ramp_p + rl, 16.0 + sin(t * 3.0) * 1.5, 0.0, TAU, 40, Color(0.45, 0.9, 1.0, 0.55), 1.2)
	# aerial haze over the back ridge: the far terrain melts into the sky
	var fog: Color = look.fog
	if fog.a > 0.0:
		var y0 := ridge_y + 50.0
		var y1 := float(Gen.RIDGE + 8) * T
		var xa := view_rect.position.x - 10.0
		var xb := view_rect.end.x + 10.0
		var c0 := Color(fog.r, fog.g, fog.b, fog.a)
		var c1 := Color(fog.r, fog.g, fog.b, 0.0)
		fx_node.draw_polygon(PackedVector2Array([Vector2(xa, y0), Vector2(xb, y0), Vector2(xb, y1), Vector2(xa, y1)]), PackedColorArray([c0, c0, c1, c1]))

func hud_tiles() -> Array:
	var out: Array = super()
	if NightOps.on(self):
		var n: int = NightOps.flares(self)
		out.append({"icon": "flare", "name": "Flare", "col": Color("#ff7a4a"), "key": g.controls.label("foot_flare"), "count": str(n), "dim": n <= 0})
	if not player_look().is_empty():        # an inmate has what a body can do, no more
		out = out.filter(func(d): return not str(d.icon) in ["grenade", "light", "melee"] and not d.has("boost"))
	return out

func hud_guns() -> Array:
	return [] if not player_look().is_empty() else super()

func feed_suit():
	if suit == null:
		return
	var law := {"nofire": "no-fire zone", "lawless": "lawless: weapons free", "system": "local law"}
	suit.set_place(str(site.name), "%s  ·  %s" % [g.sites.body_name(site), law.get(str(site.get("law", "")), "")])
	var lines: Array = []
	if not contract.is_empty():
		lines.append([objective_text(), Style.GOLD if objective.done else Color("#a7e2d6")])
		if street != null:
			lines.append_array(street.hud())
		if life is FieldLife:
			lines.append_array(life.hud())
		lines.append_array(SiteOffer.hud(self))
		lines.append_array(SiteTwist.hud(self))
		lines.append_array(SiteRun.hud(self))
		lines.append_array(Dropships.hud(self))
		var nl: Array = NightOps.hud(self)
		if not nl.is_empty():
			lines.append(nl)
	if not ore_nodes.is_empty() or g.sites.pack_units() > 0:
		var res: int = int(ore_nodes[0].res) if not ore_nodes.is_empty() else 0
		lines.append(["Backpack %d / %d%s" % [g.sites.pack_units(), g.sites.pack_cap(res), ("  ·  " + g.sites.pack_text()) if g.sites.pack_units() > 0 else ""], Color("#ffcf4a")])
	var left := 0
	for s in salvage_pts:
		if not s.done:
			left += 1
	if not salvage_pts.is_empty():
		lines.append([("%d places to dig" if contract.has("parts") else "Salvage: %d to cut") % left if left > 0 else "Wreck stripped", Color("#8fe07a")])
	lines.append(["%s: pad %d" % ["Shuttle" if by_shuttle() else "Your ship", int(ship_pad.n)] if not ship_pad.get("bare", false) else "Your ship is across the ice" if opts.has("run") else "Your ship is on the flats", Color("#7fd3ff")])
	if mech != null:
		lines.append(mech.hud_line())
	if str(wx.kind) != "":
		lines.append([Weather.forecast(site, float(g.S.get("play_time", 0.0))) if _dev_storm < 0.0 else "%s (held)" % str(Weather.info(str(wx.kind)).name), Color("#ffb347") if float(wx.strength) > 0.0 else Color("#a7e2d6")])
	suit.set_objective("BREAKOUT" if opts.has("run") else "CONTRACT" if not contract.is_empty() and not GiantHunt.wild(contract) else "SITE", lines)
	var gd: Dictionary = g.personal.gun()
	var ammo := "DRIVING" if driving() else "LOCKED" if nofire else ("RELOADING" if float(player.reload) > 0.0 else ammo_text())
	var squad := ""
	if not allies.is_empty():
		squad = "SQUAD  %d/%d STANDING" % [allies.size() - downed(), allies.size()]
	suit.set_combat({"hp": player.hp, "max_hp": g.personal.max_hp(), "shield": player.shield, "max_shield": g.personal.max_shield(),
		"stam": float(player.get("stam", -1.0)), "stam_cap": g.personal.stamina_cap(), "sprint": bool(player.get("sprint", false)),
		"gun": g.personal.gun_name(gd) if player_look().is_empty() else "Impounded", "gun_col": Color(g.personal.RARITY_COL[int(gd.get("r", 0))]), "ammo": ammo,
		"load": -1.0 if driving() or nofire else ammo_load(), "hints": [] if driving() or nofire else hud_hints(), "guns": hud_guns(), "tiles": hud_tiles(),
		"squad": squad, "squad_col": Style.CYAN if downed() == 0 else Color("#ffb347")})
	var at = null
	if near is Dictionary and near.has("at"):
		var np: Vector2 = near.at
		at = world.position + (np - Vector2(0, 30.0 + ground_lift(np) * vox.view_tan)) * world.scale
	if pfly != null:
		prompt = ""               # aboard, flying
	if not acts.held.is_empty():
		# clear of the work itself: under your feet
		at = world.position + (player.p + Vector2(0, 46.0 - ground_lift(player.p) * vox.view_tan)) * world.scale
	# a train's stop has the card a station's has
	var stop := _by_train()
	if thud == null and (stop or not ride.is_empty()):
		thud = TransitHud.new(g, suit, interact, on_train)
		hud.add_child(thud)
	if thud != null:
		thud.show_stop("MAG-TRAIN" if stop else "", "Pick a stop", at if at != null else Vector2.ZERO)
		thud.show_ride(transit_ride())
	if stop:
		prompt = ""
	suit.set_prompt(prompt if prompt != "" else doorways.prompt(), at)

func die():
	if dead or might.fall():
		return
	if street != null and street.falls():
		return
	if giant != null:
		if giant.fall():
			return
		giant.lost()
	super()

func draw_hud():
	super()
	if giant != null:
		giant.hud(hud)
	if street != null:
		street.over_hud()
	if (str(map.get("kind", "")) != "city" and not bool(map.get("shops", false))) or g.ui == null or g.ui.ui_caps == null:
		return
	var f: Font = g.ui.ui_caps
	var vt: float = vox.view_tan
	# v0.85: price tags over the stands near you (gold price, green when
	# it's yours, red when something's in the way)
	var fb: Font = g.ui.ui_bold if g.ui.ui_bold != null else f
	for st in stands:
		if (st.info as Dictionary).is_empty() or player.p.distance_to(st.p) > 7.0 * T or not visible_at(st.p, 40.0):
			continue
		if near is Dictionary and near.get("s") == st:
			continue
		var tt: Array = ShopCard.tag_text(g, st.info)
		var wp2: Vector2 = st.p - Vector2(0, (ground_lift(st.p) + 9.0 * V + 26.0) * vt)
		var sp2: Vector2 = world.position + wp2 * world.scale
		var w2 := fb.get_string_size(str(tt[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		hud.draw_rect(Rect2(sp2 - Vector2(w2 * 0.5 + 5.0, 12.0), Vector2(w2 + 10.0, 17.0)), Color(0.02, 0.03, 0.05, 0.8))
		hud.draw_string(fb, sp2 - Vector2(w2 * 0.5, 0), str(tt[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, tt[1])
