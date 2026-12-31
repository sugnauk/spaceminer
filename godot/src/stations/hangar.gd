extends Node2D
## A station hangar deck: a row of landing bays along the space doors, a
## walkway along the south side and a lift up to the exchange concourse.
## Your ship lands on its assigned bay; if its hull has a walkable interior
## it is drawn as a cutaway (bridge, crafting room, cargo bay, stern ramp)
## and you start in the pilot seat: walk aft, down the ramp and over to the
## lift. To leave, walk back aboard, sit down and launch. Smaller hulls park
## whole and you board them at the bay. The other bays hold traffic that
## lands, parks and launches, with ground crew on the walkway. Same voxel
## shader as the exchange; static floors are baked once (Voxel.Baked).
## Hosted by exchange_dock.gd.
##
## v0.24: your active companion bot follows you (companion_follow.gd).
## v0.24: loader robots wait by your bay and carry cargo crates between the
## ship's ramp and a pile on the hangar floor whenever the crates aboard
## change (selling, buying, loading: hold.gd take_moves()); they roll out to
## meet the ship when it lands. Storage fittings aboard open the inventory
## panel (win_inventory.gd).
##
## v0.25 (#70) true scale and hangar sizes: every hull is drawn at its real
## size next to people (ship_layout.gd hull_k: an XL hull is 4 times a small
## one) and its walkable interior follows that size. The hangar fits the
## class (hangar_sizes.gd): small ships share a pad deck, medium, large and
## capital ships get M, L and XL hangars with their own floor, doors and
## lighting, and the Worldbreaker moors outside a docking arm: you walk a
## gangway tube into an airlock lobby that looks out on the ship through big
## windows. Same low, close 65-degree camera as the exchange, zoomed per size.
##
## v0.47 "aboard" mode (opts.aboard, flight/aboard.gd): just your ship in
## open space, walked while the autopilot flies or the ship is parked. The
## ramp stays shut, there are no bays, crew or lift, and taking the pilot
## seat returns you to flight. A capital's flight deck console launches the
## ships in its hangar there (flagship.gd), and stows them while docked.
##
## v0.62 space doors and your home hangar: every bay's space door runs a
## staged sequence (bay_door.gd: klaxon and beacons, slats lifting one by
## one, an atmosphere shield across the opening) and ships only pass once
## it's open; it closes behind a landing. At your base (opts.home) this is
## your own hangar: no station traffic (your other hulls park in the other
## bays), a few of your ground crew, and the lift goes up into your base.
##
## A hangar's floor, walls, doors and style are laid by hangar_kit.gd; a lift
## stands at each end of the walkway (lift_car.gd). A new ship that does not
## fit a bay (test_hangar_scale) needs a bigger bay in hangar_sizes.gd.
##
## Room space: world units, +x east, +y south. Tiles are 16 voxels = 24 wu.

const Skid := preload("res://src/onfoot/skid.gd")
const Gangway := preload("res://src/art/gangway.gd")
const KithShips := preload("res://src/factions/kith_ships.gd")
const CrewLife := preload("res://src/stations/crew_life.gd")
const CrewUI := preload("res://src/ui/crew_ui.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Voxel := preload("res://src/art/voxel.gd")
const RoomMoves := preload("res://src/stations/room_moves.gd")
const Life := preload("res://src/art/room_life.gd")
const InteriorLight := preload("res://src/art/interior_light.gd")
const FootZoom := preload("res://src/onfoot/foot_zoom.gd")
const Vary := preload("res://src/art/vx_vary.gd")
const Clutter := preload("res://src/art/clutter.gd")
const ShipLayout := preload("res://src/stations/ship_layout.gd")
const Armoury := preload("res://src/stations/armoury_wall.gd")
const Sizes := preload("res://src/stations/hangar_sizes.gd")
const Refit := preload("res://src/core/refit.gd")
const HullFit := preload("res://src/art/hull_fit.gd")
const Gear := preload("res://src/art/landing_gear.gd")
const PortFx := preload("res://src/art/port_fx.gd")
const Oruun := preload("res://src/stations/oruun.gd")
const Thessil := preload("res://src/stations/thessil.gd")
const FactionStyle := preload("res://src/factions/faction_style.gd")
const DeckDepth := preload("res://src/stations/deck_depth.gd")
const DeckSouth := preload("res://src/stations/deck_south.gd")
const HullCut := preload("res://src/stations/hull_cut.gd")
const ShipRepair := preload("res://src/stations/ship_repair.gd")
const Dock := preload("res://src/stations/exchange_dock.gd")
const Style := preload("res://src/ui/ui_style.gd")
const InvWin := preload("res://src/ui/win_inventory.gd")
const CraftWin := preload("res://src/ui/win_crafting.gd")
const Follow := preload("res://src/onfoot/companion_follow.gd")
const DecorMode := preload("res://src/stations/decor_mode.gd")
const CardTable := preload("res://src/broadside/table.gd")
const Ops := preload("res://src/stations/hangar_ops.gd")
const HangarStaff := preload("res://src/stations/hangar_staff.gd")
const Kit := preload("res://src/stations/hangar_kit.gd")
const CargoFx := preload("res://src/art/cargo_fx.gd")
const CargoPanel := preload("res://src/stations/cargo_panel.gd")

const T := 24.0
const V := 1.5
const VIEW_DEG := FootZoom.VIEW_DEG   # the shared on-foot camera angle
const SPEED := 104.0
const GUEST_SLOT := 52          # tint slot of an auction rival's ship
const SLOT := 56
const ARRIVE_T := 5.0           # seconds of landing inside the hangar (S pads)
const LAUNCH_T := 4.0
const ARM := 3                  # docking arm length (tiles), external moorings
const TRAFFIC := ["vx_ship_sparrow", "vx_ship_mule", "vx_ship_prospector", "vx_ship_pilgrim", "vx_ship_kestrel", "vx_ship_cutter"]

## The hangar's size (hangar_sizes.gd) and its measures, set in setup().
var size := "S_pad"
var spec: Dictionary = {}
var W := 46                     # deck width (tiles)
var H := 35                     # deck depth (tiles)
var games = null                # the old machine out there, in two of the styles (arcade/spots.gd)
var south = null                # the open area past the walkway, an own one per style (deck_south.gd)
var BAYS := 4
var BAY_D := 26                 # bays run rows 0..BAY_D-1; walkway below
var bays: Array = []            # [{x0, w, cls, cy}]
var LIFT_P := Vector2(3.5, 26.5)    # where you stand to call the lift nearest your bay (tiles)
var lift_at = null              # the one you're taking
var lifts: Array = []           # LiftCar at each end of the walkway (lift_car.gd)
var kit                         # the station's style: floors, walls, doors (hangar_kit.gd)
var external := false           # moored outside a docking arm (class X)
var lobby_y := 0                # external: first lobby row (tiles)
var tube := Rect2()             # external: the gangway tube (wu)
var exterior := false           # external: the hull is drawn whole (you're in the lobby)
var arrive_t := ARRIVE_T
var launch_t := LAUNCH_T
var hull_cls := "S"
var cls_of := {}                # hull key -> class

var g
var opts := {}
var vox
var floor_layer
var hull_layer = null           # the hull below the south edge (deck_depth.gd)
var world: Node2D
var bg: ColorRect
var stars: Node2D
var hud
var t := 0.0
var zoom := 3.6
var gaze = null                 # what the camera looks at in your place, in a drone race (a Vector2; arcade/race_table.gd)
var gaze_see := 0.0             # and how much of the deck it sees then, top to bottom
var zoom_now := 1.4             # eases from the wide landing view to zoom
var skid = Skid.new(self)          # the slide (skid.gd)
var player := {"p": Vector2.ZERO, "face": -PI * 0.5, "walk": 0.0, "moving": false, "seated": false}
var cam := Vector2.ZERO
var solids: Array = []
var props: Array = []           # [model, pos, angle, slot, lift, order, scale?]
var statics: Array = []         # [model, pos, angle, slot, lift, order, scale?]
var lamps: Array = []
var lmap                        # InteriorLight.Map of the deck (relight())
var cabin                       # the same with your ship's own lights over its deck
var npcs: Array = []
var moves := RoomMoves.new()     # machines and furniture that move
var staff = null                # attendants, cleaners and guards (hangar_staff.gd)
var traffic: Array = []         # one per other bay: {bay, model, state, k, wait}
var bay := 1                    # your bay
var hull_key := ""
var ship                        # ShipLayout of your hull (null = no interior)
var near = null                 # {"kind", "p"}
var repair = null               # battle damage on the deck and mending it (ship_repair.gd)
var pod_flash = null            # [pod index, 0..1]: the suit-up flash (armoury_wall.gd)
var arrive := -1.0              # landing 0..1 (-1: landed)
var arrive_hold := -1.0         # dev: freeze the landing here
var launch_hold := -1.0         # dev: freeze the launch here (--hg-launch)
var door_hold := -1.0           # dev: freeze your bay door here (--hg-door)
var launch := -1.0              # launch 0..1 (-1: not launching)
var view_rect := Rect2(0, 0, 4000, 4000)
var baked_scale := Vector2.ZERO
var port                        # gas and vapour round the bays (art/port_fx.gd)
var through                     # Voxel layer over the doors' shields: the part of a hull that is through
var outside                     # hides anything beyond the space doors
var bots: Array = []            # loader robots: {p, home, path, job, carry, face, wait, k}
var jobs: Array = []            # crates to move: {dir: "off"/"on", size}
var dust := CargoFx.new()        # crates being set down
var pile: Array = []            # crate sizes on the floor pile by your bay
var poll_t := 0.0
var mates = null                # your crew living aboard (crew_life.gd)
var modal = null                # inventory panel while open
var buddy                       # your companion bot on foot (companion_follow.gd)
var decor_ui                    # v0.25: decor in your ship and the Decorate mode (decor_mode.gd)
const BOT_SPEED := 64.0
var rng := RandomNumberGenerator.new()
var view_deg := VIEW_DEG        # v0.55: eases to FootZoom.SHIP_DEG while you're inside the ship
var aboard := false             # v0.47: walking your ship in space (no hangar around it)
var ground = null               # ... or on a planet pad: the site round you (planets/pad_walk.gd)
var stepped_out := false
## v0.191 your parked ship as its whole hull until you walk up to it, then
## cut open to its deck (hull_cut.gd); null moored outside.
var cut
var free_later := true          # scenes.gd: we may leave from inside our own call
const Flagship := preload("res://src/careers/flagship.gd")
const FlightDeck := preload("res://src/stations/flight_deck.gd")
const BayDoor := preload("res://src/stations/bay_door.gd")
const LiftPanel := preload("res://src/stations/lift_panel.gd")
const BayFly := preload("res://src/stations/bay_fly.gd")
var fly = null                  # v0.181 the flown docking or launch in this hangar (bay_fly.gd)
var doors: Array = []           # v0.62: one BayDoor per bay (the space doors)
var home := false               # v0.62: your own hangar at your base (opts.home)
var ops                         # v0.158: bay services terminal, ground crew, traffic pilots, deck PA (hangar_ops.gd)

## Which hangar a hull lands in: "S_pad", "M", "L", "XL" or "external"
## (hangar_sizes.gd; home-base hangars use the same sizes).
static func hangar_size_for(hull_index: int, db = null) -> String:
	return Sizes.hangar_size_for(hull_index, db)

var depth = null                # trenches, pillars, trusses, hull and shadows (deck_depth.gd); null aboard

func setup(game, o := {}):
	g = game
	opts = o
	rng.seed = 777 + int(o.get("wi", 0)) * 13
	aboard = bool(o.get("aboard", false))
	ground = o.get("ground")
	home = bool(o.get("home", false)) and not aboard
	pick_size()
	for b in range(BAYS):
		doors.append(BayDoor.new())
	bg = ColorRect.new()
	bg.color = Color("#05070a")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	stars = Stars.new(self)
	stars.visible = external or (aboard and ground == null)
	bg.visible = ground == null       # on a pad the site shows round the ship
	add_child(stars)
	world = Node2D.new()
	add_child(world)
	vox = Voxel.new(null)
	vox.draw_fn = draw_room
	# v0.153 cosy interiors: dim cool ambient, light from the lamps' pools
	InteriorLight.mood(vox.material, "ship" if aboard else "hangar")
	vox.material.set_shader_parameter("bands", 14.0)
	vox.material.set_shader_parameter("grain", 0.1)
	vox.set_tint(SLOT, Color("#e0823a"))
	if g != null and g.get("db") != null:
		# crate labels: ore colours, freight and contraband livery
		for i in range(mini(g.db.res_count, 48)):
			vox.tints_img.set_pixel(i, 0, Color(str(g.db.res(i).color)))
		vox.tints_tex.update(vox.tints_img)
		vox.set_tint(62, Color("#2ab8a0"))
		vox.set_tint(63, Color("#8a4ad0"))
	if g != null and g.get("S") != null:
		Refit.paint_into(vox, Refit.PAINT_SLOT, g.S, int(g.S.hull_id))
	if g != null and g.get("personal") != null:
		g.personal.apply_tints(vox)
	build()
	relight()
	floor_layer = Voxel.Baked.new(vox, Rect2(-40, -90, W * T + 80, H * T + 130), draw_statics)
	floor_layer.calm = true
	floor_layer.thin = true
	floor_layer.tune = func(m): cabin.apply(m, float(vox.material.get_meta("interior_k", 1.0)))
	world.add_child(floor_layer)
	if depth != null:
		hull_layer = Voxel.Baked.new(vox, Rect2(-40, H * T, W * T + 80, end_y() - H * T + 90), func(v):
			depth.draw_under(v, -1)
			if south != null:          # its floor lies in this picture, so the deck's own stays as small as it was
				south.draw_floor(v))
		hull_layer.tune = floor_layer.tune
		hull_layer.calm = true
		hull_layer.thin = true
		world.add_child(hull_layer)
		depth.add_layers(world)
	world.add_child(vox)
	if depth != null:
		depth.add_over(world)
	if ship != null and not external:
		cut = HullCut.new(vox, world)
		cut.light(lmap, cabin)
		cut.landed = not aboard or ground != null
		cut.fold = 0.0 if aboard and ground == null else 1.0      # under way her wings are out; parked they fold
	port = PortFx.new(vox, Color(0.74, 0.78, 0.82))
	if not external and not aboard:
		world.add_child(BayDoor.Field.new(self))
	outside = OutsideMask.new(self)
	world.add_child(outside)
	if not external and not aboard:
		# over the shield: whatever has already come through it
		through = Voxel.new(null)
		through.material = vox.material.duplicate()
		through.share_tints(vox)
		through.sprites = vox.sprites
		through.front_y = DOOR_Y
		through.draw_fn = draw_through
		through.show_behind_parent = false     # or it goes under the shields with the rest
		world.add_child(through)
	hud = Hud.new(self)
	add_child(hud)
	if g != null:
		decor_ui = DecorMode.new(self)
		add_child(decor_ui)
	if ship != null and g != null and g.get("damage") != null and g.get("personal") != null:
		repair = ShipRepair.new(self)
		ship.mends = repair
	# where you start: at the helm after a landing, at the lift coming down
	# from the concourse, beside a whole-parked hull otherwise
	if ground != null and ship != null:
		player.p = ship.tile(ship.cc, ship.deck + 1.3)      # up your own ramp
		player.face = -PI * 0.5
	elif aboard and ship != null:
		# up from the seat (or out of a ship just landed in the bay)
		player.p = ship.seat_p + Vector2(0, 14)
		player.face = PI * 0.5
		if bool(o.get("at_bay", false)) and ship.carrier:
			player.p = ship.deck_p + Vector2(0, 16)
	elif bool(o.get("from_lift", false)):
		player.p = LIFT_P * T + Vector2(0, 8)
		player.face = PI * 0.5
		if not (g != null and g.get("smoke")):
			lift_near(player.p).arrive(player)      # out through its doors
	elif bool(o.get("at_ramp", false)):
		# v0.62: walked down from your base: at the foot of your ship's ramp
		player.p = board_p() + Vector2(0, 0.4 * T)
		player.face = -PI * 0.5
	elif ship != null:
		player.p = ship.seat_p
		player.seated = true
	else:
		player.p = board_p() + Vector2(0, 10)
	if bool(o.get("flown", false)) and not external and not aboard:
		# v0.181 the flown docking: you bring her in through the door yourself (bay_fly.gd)
		arrive = 0.0
		if bay < doors.size():
			doors[bay].set_open(true)
		start_fly("in")
		if bool(o.get("over_pad", false)):
			fly.over_the_pad()             # you came in seen from outside (dock_run.gd)
	elif bool(o.get("arrive", false)) and not g.smoke:
		arrive = float(o.get("arrive_k", 0.3))
		if bay < doors.size():
			doors[bay].set_open(true)      # flown in through the open door
	var args := OS.get_cmdline_user_args()
	var zi := args.find("--hg-zoom")
	if zi >= 0 and zi + 1 < args.size():
		zoom = float(args[zi + 1])
	var j := args.find("--hg-xy")
	if j >= 0 and j + 2 < args.size():
		player.p = Vector2(float(args[j + 1]), float(args[j + 2])) * T
		player.seated = false
		player.moving = true
	var ai := args.find("--hg-arrive")
	if ai >= 0 and ai + 1 < args.size():
		arrive_hold = float(args[ai + 1])
		arrive = arrive_hold
	var li := args.find("--hg-launch")
	if li >= 0 and li + 1 < args.size():
		launch = float(args[li + 1])
		launch_hold = launch
	var di := args.find("--hg-door")
	if di >= 0 and di + 1 < args.size():
		# dev: freeze your bay's door part-way (0 shut .. 1 open), alarm on
		door_hold = float(args[di + 1])
	if args.has("--hg-deck") and aboard:
		open_flight_deck.call_deferred()
	if args.has("--hg-bench"):
		open_craft.call_deferred("ship")
	if args.has("--hg-stock") and g.get("gear") != null:
		# dev: stock the ship's storage for renders
		var gp = g.personal
		for k in ["light", "medium", "heavy"]:
			gp.grant("torso", k)
		gp.grant("helmet", "combat")
		gp.wear("helmet", "")
		g.gear.st().rack = [{"key": "rifle", "r": 0}, {"key": "shotgun", "r": 1}, {"key": "smg", "r": 0}, {"key": "energy", "r": 3}]
		g.gear.st().fridge = {"noodles": 4, "tea": 3, "skewers": 2}
	if args.has("--hg-inv"):
		open_inventory.call_deferred(args[args.find("--hg-inv") + 1] if args.find("--hg-inv") + 1 < args.size() else "")
	if args.has("--hg-robots"):
		# dev: robots busy carrying crates both ways
		for sz in ["2x2", "1x2", "1x1", "2x2", "1x1"]:
			jobs.append({"dir": "off" if jobs.size() % 2 == 0 else "on", "size": sz})
			if jobs.back().dir == "on":
				pile.append(sz)
		for k in range(5):
			pile.append(["2x2", "1x1", "1x2"][k % 3])
	if g != null and g.get("companions") != null:
		buddy = Follow.new(g, self)
		add_child(buddy)
	exterior = in_lobby()
	cam = player.p
	_process(0.0)
	if bool(o.get("auto_launch", false)):
		start_launch()                    # v0.62: launched from the base's bay console

## Your hull, its class and the hangar that takes it; then your bay.
## opts.size (or --hg-size) forces a hangar size.
func pick_size():
	if g != null and g.get("db") != null:
		for h in g.db.data.HULLS:
			cls_of[str(h.key)] = str(h.get("cls", "S"))
	hull_key = str(opts.get("hull", ""))
	if hull_key == "" and g != null and g.get("db") != null:
		hull_key = str(g.db.hull(int(g.S.hull_id)).key)
	hull_cls = key_cls(hull_key)
	size = Sizes.size_for_class(hull_cls)
	var args := OS.get_cmdline_user_args()
	var si := args.find("--hg-size")
	if si >= 0 and si + 1 < args.size() and str(args[si + 1]) in Sizes.SIZES:
		size = str(args[si + 1])
	if str(opts.get("size", "")) in Sizes.SIZES:
		size = str(opts.size)
	if aboard and size == "external":
		size = "XL"           # no mooring in open space: the XL lighting and pace
	spec = Sizes.spec(size)
	W = int(spec.w)
	H = int(spec.h)
	BAY_D = int(spec.bay_d)
	bays = (spec.bays as Array).duplicate(true)
	BAYS = bays.size()
	external = size == "external"
	lobby_y = int(spec.get("lobby_y", BAY_D))
	zoom = float(spec.zoom)
	zoom_now = float(spec.wide)
	var rank := ShipLayout.size_rank(str(spec.cls))
	arrive_t = ARRIVE_T * (1.0 + 0.15 * rank + (0.15 if external else 0.0))
	launch_t = LAUNCH_T * (1.0 + 0.15 * rank + (0.15 if external else 0.0))
	# your bay: one built for your class (any pad on the pad deck)
	var mine: Array = []
	for i in range(BAYS):
		if str(bays[i].cls) == str(spec.cls):
			mine.append(i)
	bay = int(mine[posmod(int(opts.get("bay", 1)), mine.size())]) if not mine.is_empty() else 0
	kit = Kit.new(self, opts)

## The columns where a wall stands between two bays.
func edges() -> Array:
	var out: Array = []
	for b in bays:
		out.append(int(b.x0))
	out.append(int(bays[BAYS - 1].x0) + int(bays[BAYS - 1].w))
	return out

## The lift nearest a point.
func lift_near(p: Vector2):
	var best = null
	for l in lifts:
		if best == null or p.distance_to(l.p) < p.distance_to(best.p):
			best = l
	return best

func lift_busy() -> bool:
	return lifts.any(func(l): return l.busy())

func key_cls(key: String) -> String:
	if cls_of.has(key):
		return str(cls_of[key])
	return Sizes.cls_of_key(key)

func tint(slot: int) -> Color:
	return Color(float(slot) / 255.0, 0, 0, 1)

func bay_centre(b: int) -> Vector2:
	var by: Dictionary = bays[b]
	return Vector2((float(by.x0) + float(by.w) * 0.5) * T, float(by.cy) * T)

## The bay a deck column belongs to (-1: the side walls).
func bay_at(x: int) -> int:
	for i in range(BAYS):
		if x >= int(bays[i].x0) and x < int(bays[i].x0) + int(bays[i].w):
			return i
	return -1

## Space door scale for a bay: the door model is 11 tiles wide.
func door_scale(b: int) -> float:
	return float(bays[b].w) / 11.0

## Where you board a hull that parks whole: the foot of its bay.
func board_p() -> Vector2:
	return ship.ramp_foot() + Vector2(0, 0.6 * T) if ship != null else bay_centre(bay) + Vector2(0, 7.5 * T)

## External moorings: you're in the airlock lobby (the hull outside is
## drawn whole, through the windows) rather than aboard or in the tube.
func in_lobby() -> bool:
	return external and float(player.p.y) > lobby_y * T + 0.4 * T

# --------------------------------------------------------------- layout

func build():
	# your ship's armoury tops up your spare magazines (shops stage 2)
	if g.get("loadout") != null:
		g.loadout.restock()
	if aboard:
		build_aboard()
		return
	var rw := W * T
	var rh := H * T
	solids.append(Rect2(-40, -40, rw + 80, 40))
	solids.append(Rect2(-40, 0, 40, rh))
	solids.append(Rect2(rw, 0, 40, rh))
	if DeckSouth.fits(self):
		south = DeckSouth.new(self)
	else:
		solids.append(Rect2(-40, rh, rw + 80, 40))
	ops = Ops.new(self)
	depth = DeckDepth.new(self)
	depth.plan_hangar()
	if south != null:
		south.build()
	# a lift at each end of the walkway, then the bays between them
	if external:
		build_lobby()
	else:
		build_bays()
	LIFT_P = lift_near(bay_centre(bay)).front() / T
	# walkway: benches and crates
	var k := 0
	var x := 4.0
	# v0.29 set dressing: chunky cargo piles against the south wall, odd
	# bits of kit and a planter between them (src/art/clutter.gd)
	var add := func(m: String, q: Vector2, sz: Vector2):
		props.append([m, q, 0.0, SLOT, 0.0, q.y])
		solids.append(Rect2(q - sz * 0.5, sz))
	while x < W - 3.0:
		if south == null or not south.at(int(x), 2):
			var cp := Vector2(x * T, (H - 1.6) * T)
			if k % 2 == 0:
				Clutter.pile(add, "work" if home else "cargo", cp + Vector2(0, 0.3 * T), 3)
			else:
				props.append(["vx_int_bench", cp, 0.0, SLOT, 0.0, cp.y])
				solids.append(Rect2(cp - Vector2(12, 8), Vector2(24, 16)))
			if k % 2 == 0 or size == "S_pad":
				lamps.append(cp + Vector2(0, -2 * T))
			k += 1
		var mx := x + 5.0
		if mx < W - 3.0 and (south == null or not south.at(int(mx), 2)):
			Clutter.pile(add, ["work", "green", "work" if home else "cargo"][k % 3], Vector2(mx * T, (H - 1.1) * T), 2)
		x += 10.0
	# your ship
	if ShipLayout.has_interior(hull_key):
		var hd := hull_entry()
		var dims := hull_dims("vx_ship_" + hull_key)
		ship = ShipLayout.new(hull_key, ship_centre(dims), dims, hd)
		fit_carrier()
		ship.build(self, hold_fill())
		if external:
			# the gangway tube: from the foot of the ramp to the lobby door
			var x0: float = ship.tile(ship.ramp_c0, 0).x
			var x1: float = ship.tile(ship.ramp_c1 + 1, 0).x
			var y0: float = ship.tile(0, ship.deck + 1.5).y
			tube = Rect2(x0, y0, x1 - x0, lobby_y * T + T - y0)
			build_tube()
	else:
		var c1 := bay_centre(bay)
		solids.append(Rect2(c1 - Vector2(3.0 * T, 6.0 * T), Vector2(6.0 * T, 12.0 * T)))
	# traffic on the other bays (at home: your other hulls, parked for good)
	var spare := home_fleet()
	for b in range(BAYS):
		if b == bay or external:
			continue
		var c2 := bay_centre(b)
		if home:
			var pick := ""
			for k2 in spare:
				if key_cls(str(k2)) == str(bays[b].cls):
					pick = str(k2)
					break
			if pick != "":
				spare.erase(pick)
				traffic.append({"bay": b, "model": "vx_ship_" + pick, "state": "parked", "k": 0.0, "wait": INF, "home": true})
		else:
			var st := "parked" if rng.randf() < 0.7 else "empty"
			var tr := {"bay": b, "model": "", "state": st, "k": 0.0, "wait": rng.randf_range(6.0, 40.0)}
			call_in(tr)
			traffic.append(tr)
		# the bay is kept clear: crew walk round, not under, a parked ship
		var bw := float(bays[b].w) - 1.8
		solids.append(Rect2((c2.x - bw * 0.5 * T), T, bw * T, (BAY_D - 5.0) * T))
	if external:
		# ships passing the windows instead of bays of traffic
		for i in range(2):
			traffic.append({"bay": -1, "model": traffic_model(-1), "state": "empty", "k": 0.0,
				"wait": rng.randf_range(2.0, 14.0) + i * 9.0, "lane": i})
	ops.build()
	depth.dress_hangar()
	depth.bake_shadows()
	setup_bots()
	# ground crew and pilots
	for n in range(3 if home else (10 if not external else 7)):
		npcs.append({"p": rand_spot(), "to": rand_spot(), "wait": rng.randf_range(0.0, 3.0),
			"model": "crew" if n % 3 else "pilot", "speed": rng.randf_range(34.0, 56.0), "face": 0.0, "walk": rng.randf() * 10.0})
	_oruun_hands()
	staff = HangarStaff.new(self)
	staff.build()

## Some of a friendly station's deck crew and pilots are Oruun (oruun.gd) or
## Thessil (thessil.gd).
func _oruun_hands():
	if home or g == null or g.get("S") == null:
		return
	var si := int(g.db.system_of(int(g.S.current)))
	var mix: Dictionary = FactionStyle.station(FactionStyle.station_key(g, si)).get("crowd", {})
	var share := float(mix.get("oruun", 0.0))
	var r := RandomNumberGenerator.new()
	r.seed = 4177 + int(g.S.current)
	for n in npcs:
		if r.randf() < share * 2.0:      # they like ships
			n["oruun"] = Oruun.worker("pilot" if n.model == "pilot" else "crew", r, SLOT)
	r.seed = 7331 + int(g.S.current)
	for n in npcs:
		if not n.has("oruun") and r.randf() < float(mix.get("thessil", 0.0)) * 1.5:
			n["oruun"] = Thessil.worker("pilot" if n.model == "pilot" else "crew", r, SLOT)

## v0.62 home hangar: the other hulls you own (keys), to fill the other bays.
func home_fleet() -> Array:
	var out: Array = []
	if not home or g == null or g.get("S") == null:
		return out
	for i in g.S.hull_owned:
		if int(i) != int(g.S.hull_id) and int(i) < g.db.data.HULLS.size():
			out.append(str(g.db.hull(int(i)).key))
	return out

## In flight the sun comes in at the side of the ship that faces it, and swings
## across the cabins as she turns; at lightspeed the stars stream by outside
## and their light runs aft over the deck (art/air.gd).
const SUN_WAY := -2.2            # where the sun stands in space, as the voxel light has it
const WALL_UP := 16.5            # how high her partitions stand off the deck (ship_cabin.py WALL)
const COOLING := 50.0             # seconds her drives glow after she has set down
var set_down := -COOLING         # when that was
## The sky outside, turned as she is turned: nose up, the star goes round you.
func air_sky() -> Dictionary:
	if not (external or aboard) or fly != null or (aboard and g.lightspeed.busy()):
		return {}
	var o := {"dark": 0.12, "hide": [stars]}
	if aboard:
		var to := Vector2.from_angle(SUN_WAY - float(g.S.facing) - PI * 0.5)
		o["sun"] = Vector2(0.5, 0.5) + Vector2(to.x * 0.36, to.y * 0.34)
	return o

func air_lights(air):
	if ship == null:
		return
	var up := Vector2(0, ship.DECK_Z * float(vox.view_tan))
	if not aboard:
		var hot := 1.0 - (t - set_down) / COOLING
		if hot > 0.0 and launch < 0.0:
			for ex in ship.engine_cols():
				var p: Vector2 = ship.tile(ex, float(ship.deck) + 0.7)
				air.light(Life.POOL, p, Vector2(64, 44), Life.FLAME, 1.2 * hot * hot)
				air.light(Life.HEAT, p, Vector2(20, 46), Color.WHITE, hot, 0.0, 8.0)
		return
	var way := Vector2.from_angle(SUN_WAY + PI - float(g.S.facing) - PI * 0.5)      # the way the light falls, nose up
	var warp: bool = g.lightspeed.busy()
	var walls: Array = ship.light_walls((WALL_UP * float(vox.view_tan)))
	var inside: Callable = ship.on_deck
	for r in range(1, ship.rows.size() - 1):
		var row: Array = ship.rows[r]
		if str(row[2]) in ["cargo", "bay", "engine", "nose"]:
			continue
		if warp:
			var u := fposmod(t * 2.6 + float(r) * 0.21, 1.0)
			for side in [[float(row[0]), 1.0], [float(row[1]) + 1.0, -1.0]]:
				var p: Vector2 = ship.tile(side[0], r + u) + Vector2(float(side[1]) * 4.0, 0)     # (inside her hull)
				air.walled(Life.POOL, p - Vector2(0, 20), p + Vector2(0, 20), Vector2(float(side[1]) * 42.0, 0), Color(0.5, 0.8, 1.0), 0.8 * (1.0 - u), walls, inside, up)
		elif r % 3 == 1 and absf(way.x) > 0.12:
			var x := float(row[0]) + 0.4 if way.x > 0.0 else float(row[1]) + 0.6
			var len := clampf(1.0 / absf(way.x), 1.0, 2.2) * 62.0
			air.walled(-1, ship.tile(x, r + 0.1), ship.tile(x, r + 1.5), way * len, air.star, 0.95 * smoothstep(0.12, 0.45, absf(way.x)), walls, inside, up)

## v0.47 aboard mode: the room is just your ship with open space round it.
func build_aboard():
	var hd := hull_entry()
	var dims := hull_dims("vx_ship_" + hull_key)
	var sz := ShipLayout.size_for(dims, hull_cls, hd)
	W = sz.x + 24
	H = sz.y + 18
	BAY_D = H
	bays = [{"x0": 0, "w": W, "cls": hull_cls, "cy": H * 0.5}]
	BAYS = 1
	bay = 0
	LIFT_P = Vector2(-1000, -1000)
	ship = ShipLayout.new(hull_key, Vector2(W * 0.5 * T, H * 0.5 * T), dims, hd)
	fit_carrier()
	ship.build(self, hold_fill())
	var rw := W * T
	var rh := H * T
	solids.append(Rect2(-40, -40, rw + 80, 40))
	solids.append(Rect2(-40, 0, 40, rh))
	solids.append(Rect2(rw, 0, 40, rh))
	solids.append(Rect2(-40, rh, rw + 80, 40))

## A capital's hangar (flagship.gd): its bay shows the ships stowed in it.
func fit_carrier():
	if ship == null or not Flagship.is_capital_key(hull_key):
		return
	ship.carrier = true
	if g == null or g.get("flagship") == null:
		return
	var cap := int(g.S.hull_id)
	if str(g.db.hull(cap).key) != hull_key:
		return
	for i in g.flagship.stowed(cap):
		var h: Dictionary = g.db.hull(int(i))
		ship.carried.append([str(h.key), str(h.get("cls", "S"))])

## Your ship's content.json entry ({} without a game).
func hull_entry() -> Dictionary:
	if g != null and g.get("db") != null:
		for h in g.db.data.HULLS:
			if str(h.key) == hull_key:
				return h
	return {}

## Where your ship's walkable interior sits: on your bay, its stern lined up
## with the stern of the true-scale hull (a capital deck is shorter than its
## hull); moored outside, its ramp meets the docking arm.
func ship_centre(dims: Vector2) -> Vector2:
	var sz := ShipLayout.size_for(dims, hull_cls, hull_entry())
	var cut := float(sz.y + 2)
	var c := bay_centre(bay)
	var len_t := dims.x * V * fit_scale("vx_ship_" + hull_key) / T
	if external:
		# the hull lies alongside the arm, nose east, its side airlock at
		# the tube; the walkable deck plan runs north from the tube
		var south := float(lobby_y - ARM)
		var beam_t := dims.y * V * fit_scale("vx_ship_" + hull_key) / T
		bays[bay].cy = south - beam_t * 0.5
		return Vector2(W * 0.5 * T, (south - cut * 0.5) * T)
	return c + Vector2(0, ShipLayout.hull_ahead(hull_key, len_t, sz.y) * T)

## The bay floors, markings, doors' walls, dividers, clamps, carts and lamps.
func build_bays():
	var lamp: Dictionary = spec.lamp
	kit.build()
	for b in range(BAYS):
		var c := bay_centre(b)
		var x0 := float(bays[b].x0)
		var bw := float(bays[b].w)
		var cp := Vector2((x0 + 1.2) * T, (BAY_D - 1.5) * T)
		props.append(["vx_int_bay_console", cp, 0.0, SLOT, 0.0, cp.y])
		solids.append(Rect2(cp - Vector2(6, 5), Vector2(12, 10)))
		# ceiling lights down the bay, two rows in a wide one
		var cols: Array = [0.0] if bw < 20.0 else [-bw * 0.25, bw * 0.25]
		var y := 2.0
		while y < BAY_D - 2.0:
			for lx in cols:
				lamps.append(Vector2(c.x + float(lx) * T, y * T))
			y += float(lamp.every)
		# a fuel cart by the walkway
		var fc := Vector2((x0 + bw - 1.1) * T, (BAY_D - 1.9) * T)
		if b != bay:
			props.append(["vx_int_fuel_cart", fc, 0.0, SLOT, 0.0, fc.y])
			solids.append(Rect2(fc - Vector2(12, 7), Vector2(24, 14)))      # your bay's cart drives (hangar_ops.gd)
	for x in [0, W - 1]:
		props.append([Vary.tile("vx_int_wall_back", x, 0, 24), Vector2((x + 0.5) * T, -4.5), 0.0, SLOT, 0.0, -4.5])

## External moorings: the airlock lobby (rows lobby_y..H-1) with a window
## wall on its north side; north of that is open space, where the ship lies
## alongside the docking arm.
func build_lobby():
	var ly := lobby_y * T
	for y in range(lobby_y, H):
		for x in range(W):
			var p := Vector2((x + 0.5) * T, (y + 0.5) * T)
			var h := Vary.cell_hash(x, y, 5)
			var nm: String = "line" if y == lobby_y + 4 else "walk" + ("_v2" if h % 19 == 0 else ("_v3" if h % 47 == 1 else ""))
			statics.append([kit.nm(nm), p, 0.0, SLOT, 0.0, -10000.0 + y * T, 1.0])
	vox.set_tint(SLOT, Color(str(Kit.TINT[kit.style])))
	for s in [-1.0, 1.0]:
		kit.lift_bank(Vector2((W * 0.5 + s * (W * 0.5 - 3.6)) * T, ly + 0.2 * T))
	# window wall: a glass sill between tall mullions, open at the arm
	var mid := W * 0.5
	for x in range(W):
		if absf(x + 0.5 - mid) < 2.0 or x < 7 or x >= W - 7:
			continue
		props.append(["vx_int_rail", Vector2((x + 0.5) * T, ly), 0.0, SLOT, 0.0, ly])
		if x % 4 == 0:
			props.append(["vx_int_wall_corner", Vector2(x * T, ly), 0.0, SLOT, 0.0, ly + 1.0])
	solids.append(Rect2(0, ly - 4, (mid - 1.5) * T, 8))
	solids.append(Rect2((mid + 1.5) * T, ly - 4, (W - mid - 1.5) * T, 8))
	for sx in [-1.5, 1.5]:
		props.append(["vx_int_wall_corner", Vector2((mid + sx) * T, ly), 0.0, SLOT, 0.0, ly + 1.0])
	# the airlock mouth: hazard plates and a console
	for x in [-1, 0]:
		statics.append(["vx_int_floor_hazard", Vector2((mid + x + 0.5) * T, ly + 0.5 * T), PI, SLOT, 0.0, -9900.0 + ly, 1.0])
	var cp := Vector2((mid - 3.2) * T, ly + 1.4 * T)
	props.append(["vx_int_bay_console", cp, 0.0, SLOT, 0.0, cp.y])
	solids.append(Rect2(cp - Vector2(6, 5), Vector2(12, 10)))
	# benches facing the windows, planters between
	for i in range(int((W - 6) / 6)):
		var bx := 5.0 + i * 6.0
		if absf(bx - mid) < 4.0 or bx < 8.0 or bx + 3.0 > W - 8.0:
			continue
		var bp := Vector2(bx * T, ly + 5.0 * T)
		props.append(["vx_int_bench", bp, PI, SLOT, 0.0, bp.y])
		solids.append(Rect2(bp - Vector2(12, 8), Vector2(24, 16)))
		var pp := Vector2((bx + 3.0) * T, ly + 1.2 * T)
		if absf(bx + 3.0 - mid) > 3.0:
			props.append(["vx_int_planter_big", pp, 0.0, SLOT, 0.0, pp.y])
			solids.append(Rect2(pp - Vector2(10, 8), Vector2(20, 16)))
			var gp := pp + Vector2(1.5 * T, 0.2 * T)
			var gm := Clutter.pick("green", gp)
			props.append([gm, gp, 0.0, SLOT, 0.0, gp.y])
			solids.append(Rect2(gp - Clutter.solid_of(gm) * 0.5, Clutter.solid_of(gm)))
	var lamp: Dictionary = spec.lamp
	var x := 4.0
	while x < W:
		lamps.append(Vector2(x * T, ly + 2.5 * T))
		lamps.append(Vector2(x * T, ly + 9.0 * T))
		x += float(lamp.every)

## The gangway tube across open space: a grated floor between glass rails.
func build_tube():
	var y := tube.position.y + 0.5 * T
	while y < lobby_y * T:
		statics.append(["vx_int_floor_grate", Vector2(tube.get_center().x, y), 0.0, SLOT, 0.0, -8100.0 + y, 1.0])
		for sx in [tube.position.x - 2.0, tube.end.x + 2.0]:
			statics.append(["vx_int_floor_grate", Vector2(sx, y), 0.0, SLOT, 0.0, -8100.0 + y, 0.3])
			props.append(["vx_int_rail_side", Vector2(sx, y), 0.0, SLOT, 0.0, y])
		y += T
	var n := 0
	y = tube.position.y + T
	while y < lobby_y * T:
		if n % 3 == 0:
			lamps.append(Vector2(tube.get_center().x, y))
		n += 1
		y += T
	solids.append(Rect2(tube.position.x - 6.0, tube.position.y, 6.0, tube.size.y - T))
	solids.append(Rect2(tube.end.x, tube.position.y, 6.0, tube.size.y - T))

## Whose culture runs the system this hangar is in.
func culture() -> String:
	return str(g.galaxy.culture_key(g.db.system_of(int(g.S.current)))) if g != null and g.get("galaxy") != null and not g.S.is_empty() else "frontier"

## Which ship calls at a traffic bay next: now and then a rival from the ship
## auctions (careers/auctions.gd), in what they won.
func call_in(tr: Dictionary):
	var b := int(tr.bay)
	tr.model = traffic_model(b)
	tr.erase("guest")
	tr.erase("captain")
	if not home and not aboard and _captain_in(tr):
		return
	if home or g == null or g.get("auctions") == null or g.S.is_empty() or traffic.any(func(o): return o.has("guest")):
		return
	var want := str(bays[b].cls)
	var who: Dictionary = g.auctions.guest(int(g.S.current), func(i):
		var h: Dictionary = g.db.hull(i)
		var m := "vx_ship_" + str(h.key)
		return str(h.cls) == want and vox.has_sprite(m) and Sizes.fits(bays[b], BAY_D, hull_dims(m), want))
	if who.is_empty():
		return
	tr["guest"] = who
	tr.model = "vx_ship_" + str(g.db.hull(int(who.hull)).key)
	vox.lots.erase(GUEST_SLOT)
	if str(who.paint) != "":
		Refit.coat(vox, GUEST_SLOT, Refit.paint_def(str(who.paint)), int(who.hull))

## A captain docked here (galaxy/captains.gd) whose ship fits the bay: theirs
## is the ship you see, about every other time.
func _captain_in(tr: Dictionary) -> bool:
	if g == null or g.get("captains") == null or g.S.is_empty() or vox == null or rng.randf() < 0.45:
		return false
	var b := int(tr.bay)
	var want := str(bays[b].cls)
	for i in g.captains.docked_at(int(g.S.current)):
		var m: String = g.captains.model(i)
		if traffic.any(func(o): return int(o.get("captain", -1)) == i) or key_cls(m.trim_prefix("vx_ship_")) != want or not vox.has_sprite(m) or not Sizes.fits(bays[b], BAY_D, hull_dims(m), want):
			continue
		tr["captain"] = i
		tr.model = m
		return true
	return false

func coat_of(tr: Dictionary) -> Color:
	return tint(GUEST_SLOT) if tr.has("guest") and str(tr.guest.paint) != "" else Color(0, 0, 0, 1)

## A traffic hull for a bay (bay -1: ships passing the windows): one of the
## game's hulls of the bay's class that fits it.
func traffic_model(b: int) -> String:
	var want := "S" if b < 0 else str(bays[b].cls)
	var pool: Array = []
	if g != null and g.get("db") != null:
		for h in g.db.data.HULLS:
			if str(h.get("cls", "S")) != want:
				continue
			var m := "vx_ship_" + str(h.key)
			if vox == null or not vox.has_sprite(m) or not KithShips.calls_at(m, culture()):
				continue
			if b >= 0 and not Sizes.fits(bays[b], BAY_D, hull_dims(m), want):
				continue
			pool.append(m)
	if b < 0:
		# a mix of small and medium ships outside
		for h in (g.db.data.HULLS if g != null and g.get("db") != null else []):
			if str(h.get("cls", "")) == "M" and vox.has_sprite("vx_ship_" + str(h.key)) and KithShips.calls_at("vx_ship_" + str(h.key), culture()):
				pool.append("vx_ship_" + str(h.key))
	if pool.is_empty():
		pool = TRAFFIC
	return str(pool[rng.randi() % pool.size()])

## How full your hold is (0..1): the cargo bay shows that many containers.
func hold_fill() -> float:
	if g == null or g.get("ship") == null:
		return 0.0
	var cap := float(g.ship.st.get("cap", 0))
	return clampf(float(g.total(g.S.cargo)) / cap, 0.0, 1.0) if cap > 0.0 else 0.0

## The south end of the deck, with what lies past the walkway.
func end_y() -> float:
	return (H + (south.deep if south != null else 0)) * T

func rand_spot() -> Vector2:
	if south != null and rng.randf() < 0.4:
		for _i in range(12):
			var q: Vector2 = south.spot(rng)
			if not blocked(q, 8.0):
				return q
	var y0 := float(lobby_y) + 1.0 if external else BAY_D - 1.0
	for _i in range(30):
		var p := Vector2(rng.randf_range(1.0, W - 1.0) * T, rng.randf_range(y0, H - 2.2) * T)
		if not blocked(p, 8.0):
			return p
	return Vector2(W * 0.5 * T, (H - 3) * T)

func blocked(p: Vector2, r: float) -> bool:
	var box := Rect2(p - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2))
	for s in solids:
		if s.intersects(box):
			return true
	if ship != null and ship.blocked(box, p):
		return true
	if aboard and ground == null and ship != null:
		# open space round the hull, and the ramp is shut: only the deck holds you
		for q in [box.position, box.position + Vector2(box.size.x, 0), box.position + Vector2(0, box.size.y), box.end]:
			if not ship.on_deck(q) or ship.floor_z(q) < ShipLayout.DECK_Z - 0.1:
				return true
	if external:
		# beyond the lobby is open space: only the deck and the tube hold you
		for q in [box.position, box.position + Vector2(box.size.x, 0), box.position + Vector2(0, box.size.y), box.end]:
			if not walkable_out(q):
				return true
	if decor_ui != null and decor_ui.blocks(box):
		return true
	return repair != null and repair.blocks(box)

## External moorings: floor under this point (lobby, tube, ramp or deck)?
func walkable_out(q: Vector2) -> bool:
	if q.y >= lobby_y * T:
		return true
	if tube.has_point(q):
		return true
	return ship != null and (ship.on_deck(q) or ship._ramp_zone(q))

func floor_z(p: Vector2) -> float:
	return ship.floor_z(p) if ship != null else 0.0

## The tallest space door's scale (camera headroom).
func max_door() -> float:
	var m := 1.0
	for b in range(BAYS):
		m = maxf(m, door_scale(b))
	return m

## The bay's space door isn't fully shut (bay_door.gd runs its sequence).
func door_open(b: int) -> bool:
	return b >= 0 and b < doors.size() and not doors[b].shut()

## v0.62 the space doors: your bay's opens for a launch (the hull lifts and
## waits for it) and closes behind a landing; traffic bays the same. Each
## door's klaxon, motors and seals play as it goes (yours loud, others soft).
func step_doors(dt: float):
	if external or aboard:
		return
	for b in range(doors.size()):
		var d = doors[b]
		if b == bay:
			if launch >= 0.0:
				d.request(true)
			elif arrive >= 0.0:
				if arrive >= 0.88:
					d.request(false)
				elif not d.want:
					d.set_open(true)        # flying in: the door is already open
			else:
				d.request(false)
		d.step(dt)
		if b == bay and door_hold >= 0.0:
			d.want = true
			d.warn = d.WARN_T
			d.k = door_hold
		for ev in d.events:
			if g != null and g.get("audio") != null:
				g.audio.play("hangar_" + str(ev), Vector2.ZERO, 0.0 if b == bay else -12.0)
			door_gas(b, str(ev))
		d.events.clear()

## The seals let go in jets of gas at the locks as the slats start, and
## breathe out along the sill as they close.
func door_gas(b: int, ev: String):
	if ev == "klaxon" or port == null:
		return
	var c := bay_centre(b)
	var ds := door_scale(b)
	var hw := BayDoor.OPENING.x * V * ds
	var shut: bool = not doors[b].want and doors[b].k <= 0.0
	if ev == "seal" and not shut:
		return
	for s: float in [-1.0, 1.0]:
		var way := PI * 0.5 + s * 1.05
		if shut:
			for i in range(3):
				port.vent(Vector2(c.x + s * hw * (0.2 + 0.3 * i), DOOR_Y + 4.0), 4.0, PI * 0.5 + s * 0.2, 0.8 * ds, 0.7)
		else:
			for z: float in BayDoor.LOCKS:
				port.vent(Vector2(c.x + s * hw, DOOR_Y + 5.0), z * V * ds, way, 1.1 * ds, 0.8)
			port.vent(Vector2(c.x + s * hw, DOOR_Y + 5.0), 6.0 * ds, way, 1.5 * ds, 1.1)

# ----------------------------------------------------------------- step

func _process(dt: float):
	if g == null:
		return
	t += dt
	port.step(dt)
	if pod_flash is Array:
		pod_flash[1] = float(pod_flash[1]) + dt / 0.7
		if float(pod_flash[1]) >= 1.0:
			pod_flash = null
	if fly != null:
		fly.step(dt)
	if arrive >= 0.0 and fly == null:
		var was_a := arrive
		arrive = arrive_hold if arrive_hold >= 0.0 else arrive + dt / arrive_t
		if was_a < 0.4 and arrive >= 0.4 and bay < doors.size():
			doors[bay].pulse()
		if arrive >= 1.0:
			arrive = -1.0
			set_down = t
			baked_scale = Vector2.ZERO      # re-bake with the cutaway deck
			g.audio.play("tick", Vector2.ZERO)
			if ops != null:
				ops.arrived()               # the fuel cart and a hand come out
	moves.step_all(dt, player.p, npcs.filter(func(n): return float(n.get("wait", 0.0)) > 0.0).map(func(n): return n.p), g.settings.get("motion", false), g.smoke, func(snd, db): g.audio.play(snd, Vector2.ZERO, db))
	step_doors(dt)
	if launch >= 0.0 and fly == null:
		var was := launch
		launch += dt / launch_t
		g.audio.ship.fly(0.08)              # lit and waiting for the door
		if not external and bay < doors.size() and not doors[bay].open() and not g.smoke:
			launch = minf(launch, 0.3)      # lifted off, engines up, waiting on the door
		if was < 0.62 and launch >= 0.62 and bay < doors.size():
			doors[bay].pulse()              # through the atmosphere shield
		if was < EXIT_K and launch >= EXIT_K and can_fly():
			launch = EXIT_K
			start_fly("out")                # you fly her out through the door (bay_fly.gd)
		if launch_hold >= 0.0:
			launch = launch_hold
		if launch >= 1.0 and not g.smoke:
			launch = 1.0
			var host = g.get("exchange")
			if host != null and host.has_method("launch_done"):
				host.launch_done()
	var busy: bool = g.get("exchange") != null and g.exchange.busy()
	# mending battle damage aboard (ship_repair.gd): you stay put while you work
	if repair != null and arrive < 0.0 and launch < 0.0:
		repair.step(dt)
	var fixing: bool = repair != null and repair.busy()
	if fixing:
		player.moving = false
	step_lifts(dt)
	if arrive < 0.0 and launch < 0.0 and not player.seated and not busy and modal == null and not fixing and not lift_busy():
		walk(dt)
		# down the ramp of a ship on a pad: out onto the ground
		if ground != null and not stepped_out and ship.floor_z(player.p) <= 0.0:
			stepped_out = true
			ground.call_deferred("disembark")
	# hold thrust in the pilot seat to launch (controls audit)
	if g.controls.seat_launch(dt, bool(player.seated) and arrive < 0.0 and launch < 0.0 and not busy and modal == null and not fixing and fly == null):
		start_launch()
	for n in npcs:
		step_npc(n, dt)
	if staff != null:
		staff.step(dt)
	step_bots(dt)
	for tr in traffic:
		step_traffic(tr, dt)
	if ops != null:
		ops.step(dt)
	update_near()
	if external and in_lobby() != exterior:
		exterior = in_lobby()
		baked_scale = Vector2.ZERO          # swap the cutaway deck for the hull
	var vs := get_viewport_rect().size
	# v0.55: near top-down while you're inside your ship, so the rooms read
	# without the walls in the way; the normal on-foot angle out on the deck
	var inside := in_ship()
	view_deg = FootZoom.ship_angle(view_deg, inside, dt)
	var sy := cos(deg_to_rad(view_deg))
	var vt := tan(deg_to_rad(view_deg))
	var focus: Vector2 = player.p - Vector2(0, floor_z(player.p) * vt)
	# nothing aboard fades; this only eases out what a drone race turned on
	vox.xray_k = FootZoom.xray(vox.xray_k, false, dt)
	vox.xray_p = focus
	var wide := arrive >= 0.0 or launch >= 0.0
	if wide:
		focus = bay_centre(bay) - Vector2(0, 2.0 * T)
		if fly != null:
			focus = fly.focus()
		if external:
			focus = Vector2(W * 0.5 * T, (lobby_y - 18.0) * T)
	var zt := minf(zoom, float(spec.wide)) if wide else zoom
	if exterior and not wide:
		# the lobby: pull back and look out of the windows at the ship
		zt = minf(zoom, float(spec.get("lobby_zoom", zoom)))
		focus.y -= 3.0 * T
	if not wide:
		zt *= FootZoom.level       # the player's on-foot zoom (src/onfoot/foot_zoom.gd)
		if inside:
			zt *= FootZoom.SHIP_ZOOM
	if gaze != null:
		focus = gaze
		zt = vs.y / (gaze_see * sy)
	zoom_now = lerpf(zoom_now, zt, minf(1.0, dt * 2.5)) if dt > 0.0 else zt
	if absf(zoom_now - zt) < 0.01:
		zoom_now = zt
	cam = cam.lerp(focus, minf(1.0, dt * (4.0 if gaze == null else 6.0))) if dt > 0.0 else focus
	var hw := vs.x * 0.5 / zoom_now
	var hh := vs.y * 0.5 / (zoom_now * sy)
	cam.x = clampf(cam.x, minf(hw - 30.0, W * T * 0.5), maxf(W * T - hw + 30.0, W * T * 0.5))
	var top := hh - 200.0 - (0.0 if external else 90.0 * V * vt * 0.35 * (max_door() - 1.0))
	if (external and wide) or fly != null:
		top = -INF
	cam.y = clampf(cam.y, top, maxf(end_y() - hh + (95.0 if depth != null else 40.0), top))
	world.scale = Vector2(zoom_now, zoom_now * sy)
	world.position = (vs * 0.5 - cam * world.scale + skid.motion.jolt(g)).round()
	if fly != null and fly.shake > 0.0:
		world.position += Vector2(sin(t * 53.0), cos(t * 47.0)) * 4.0 * fly.shake
	view_rect = Rect2(-world.position / world.scale, vs / world.scale)
	bg.size = vs
	vox.view_tan = vt
	step_cut(dt)
	if FootZoom.needs_bake(baked_scale, world.scale, zoom_now == zt and view_deg == (FootZoom.SHIP_DEG if inside else VIEW_DEG)):
		baked_scale = world.scale
		floor_layer.bake(world.scale, vt)
		if hull_layer != null:
			hull_layer.bake(world.scale, vt)
	vox.queue_redraw()
	if through != null:
		through.view_tan = vt
		through.queue_redraw()
	if depth != null:
		depth.step(dt)
	if ship != null and mates == null and g.crew.berths() > 0:
		mates = CrewLife.new(g, self)
	if mates != null and ship != null and arrive < 0.0 and launch < 0.0:
		mates.step(dt)
	hud.queue_redraw()

## The lifts at both ends: their doors, and you going in or coming out.
func step_lifts(dt: float):
	if lifts.is_empty():
		return
	if g != null and g.get("exchange") != null and g.exchange.covered():
		return                    # the ride still hides the room
	var others: Array = npcs.map(func(n): return n.p)
	if ops != null:
		others.append_array(ops.pilots.map(func(n): return n.p))
	for l in lifts:
		l.step(dt, player, others)
		if l.sound != "" and g.get("audio") != null and l.p.distance_to(player.p) < 200.0:
			g.audio.play(l.sound, Vector2.ZERO, -8.0)

## Into a lift: up to the station's deck, or a panel of floors where it goes
## to more than one (lift_panel.gd). At your base it only goes up into it.
func take_lift(l):
	lift_at = l
	var to := lift_dests()
	if to.size() > 1 and not g.smoke:
		modal = LiftPanel.new(g, self)
		add_child(modal)
		modal.closed.connect(func(): modal = null)
	else:
		ride_to(int(to[0].to))

## Where this hangar's lifts go: [{to, label, sub, trip}], trip being
## exchange_dock.to_concourse()'s opts.
func lift_dests() -> Array:
	if room_is_plain():
		return [{"to": 1, "label": "L1  MAIN DECK", "sub": "", "trip": {}}]
	var Exchange = load("res://src/stations/exchange.gd")
	var out: Array = []
	if str(opts.get("style", "")) == "den":
		for k in range(Exchange.BASE_FLOORS.size()):
			var fd: Dictionary = Exchange.BASE_FLOORS[k]
			out.append({"to": int(fd.lv), "label": "L%d  %s" % [int(fd.lv), str(fd.name)], "sub": str(fd.sub), "trip": {"floor": k}})
		return out
	out.append({"to": 1, "label": "L1  MAIN DECK", "sub": "Shops · contracts · trams", "trip": {}})
	for fd in Exchange.floors_at(g, int(opts.get("wi", g.S.current))).slice(Exchange.BASE_FLOORS.size()):
		out.append({"to": int(fd.lv), "label": "L%d  %s" % [int(fd.lv), str(fd.name)], "sub": str(fd.sub), "trip": {"quarter": true, "zone": ""}})
	return out

func room_is_plain() -> bool:
	return bool(opts.get("home", false)) or opts.has("mother") or opts.has("lair") or opts.has("fermata") or opts.has("casino")

func lift_here() -> String:
	return "HANGAR"

func ride_to(to: int) -> bool:
	var host = g.get("exchange")
	if host == null or not host.has_method("to_concourse"):
		return false
	var trip := {}
	for d in lift_dests():
		if int(d.to) == to:
			trip = d.trip
	if g.smoke or lift_at == null:
		return host.to_concourse(trip)
	lift_at.ride(func(): host.to_concourse(trip))
	return true

## v0.191 whole ships until you walk aboard (hull_cut.gd): your parked hull,
## stern over the deck's stern as in ship_centre(), opens when you come
## within a few strides of its deck, stand aboard or walk it in space.
func hull_p() -> Vector2:
	var m := "vx_ship_" + hull_key
	var len_t := hull_dims(m).x * V * fit_scale(m) / T
	var c: Vector2 = ship.o + Vector2(ship.cc * T, (ship.deck + 2) * 0.5 * T)
	return c - Vector2(0, ShipLayout.hull_ahead(hull_key, len_t, ship.deck) * T)

func step_cut(dt: float):
	if cut == null or ship == null:
		return
	var m := "vx_ship_" + hull_key
	var hp := hull_p()
	var cs := ShipLayout.class_scale(key_cls(hull_key), hull_key)
	if cut.model != m or cut.p != hp or cut.deck.position != ship.o:
		cut.skin = g.vworld.fit.parts._skin if g != null and g.get("vworld") != null and not g.S.is_empty() and hull_key == str(g.db.hull(int(g.S.hull_id)).key) else null
		cut.set_hull(m, hp, -PI * 0.5, fit_scale(m), cs, v_idle(paint_tint()), ship, hp.y + hull_len(m) * 0.5)
	if ship.way != null and arrive < 0.0 and launch < 0.0:
		var comers: Array = bots.filter(func(b): return not (b.path as Array).is_empty()).map(func(b): return b.p)
		if not player.seated:
			comers.append(player.p)
		var people: Array = [player.p] + comers
		if mates != null:
			people.append_array(mates.folk.map(func(b): return b.p))
		ship.way.step(dt, comers, people, not aboard or ground != null, g.smoke, g.audio.ship.ramp.bind(ship.maker), func(snd, db): g.audio.play(snd, Vector2.ZERO, db))
		ship.moves.still = bool(g.settings.get("motion", false))
		ship.moves.step(dt, people, aboard and ground == null, g.smoke, func(snd, db): g.audio.play(snd, Vector2.ZERO, db))
	var open: bool = arrive < 0.0 and launch < 0.0 and (aboard or in_ship() or cut.near(player.p) or (ship.way != null and ship.way.busy()))
	cut.step(dt, open)

func v_idle(c: Color) -> Color:
	return Voxel.engines(c, Voxel.ENGINES_IDLE)

## Your ship drawn whole on its pad (no deck walked, too far to open).
func ship_whole() -> bool:
	return cut != null and cut.whole() and not aboard

## In your ship's cutaway (on its deck or in the seat), not out on the floor
## or watching it land or launch.
func in_ship() -> bool:
	if ship == null or exterior or arrive >= 0.0 or launch >= 0.0:
		return false
	return aboard or player.seated or ship.floor_z(player.p) > ShipLayout.DECK_Z * 0.5

func walk(dt: float):
	# v0.57 eased steps: the input ramps up and down over a beat (Gait)
	var dir: Vector2 = skid.lead(Gait.ease_move(player, g.controls.move_vector() if g != null else Vector2.ZERO, dt), dt)
	player.moving = dir.length() > 0.02
	if not player.moving:
		return
	var p: Vector2 = player.p
	player.face = lerp_angle(float(player.face), dir.angle(), minf(1.0, dt * 14.0))
	var step: Vector2 = dir * SPEED * float(spec.pace) * dt * (repair.pace() if repair != null else 1.0)
	if ship != null and ship.way != null:
		step = ship.way.lead(p, step, 6.0)
	if not stopped(p + Vector2(step.x, 0), 6.0):
		p.x += step.x
	if not stopped(p + Vector2(0, step.y), 6.0):
		p.y += step.y
	player.p = p
	player.walk = float(player.walk) + step.length()

## In your way: what blocks anyone, or a ship's door not open yet.
func stopped(p: Vector2, r: float) -> bool:
	return blocked(p, r) or (ship != null and ship.way != null and ship.way.blocks(Rect2(p - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2))))

func step_npc(n: Dictionary, dt: float):
	if n.wait > 0.0:
		n.wait -= dt
		return
	var d: Vector2 = n.to - n.p
	if d.length() < 4.0:
		n.wait = rng.randf_range(1.0, 5.0)
		n.to = rand_spot()
		return
	var v: Vector2 = d.normalized() * n.speed * dt
	var np: Vector2 = n.p + v
	if blocked(np, 5.0) or np.distance_to(player.p) < 12.0:
		n.to = rand_spot()
		return
	n.face = lerp_angle(float(n.face), v.angle(), minf(1.0, dt * 10.0))
	n.p = np
	n.walk += v.length()

## Station traffic: parked hulls launch out of the space door after a while,
## empty bays take the next arrival.
func step_traffic(tr: Dictionary, dt: float):
	if int(tr.bay) < 0:
		# external moorings: a ship crossing the windows now and then
		if str(tr.state) == "empty":
			tr.wait -= dt
			if tr.wait <= 0.0:
				tr.state = "flyby"
				tr.k = 0.0
				tr.model = traffic_model(-1)
		else:
			tr.k += dt / 14.0
			if tr.k >= 1.0:
				tr.state = "empty"
				tr.wait = rng.randf_range(8.0, 26.0)
		return
	step_way(tr, dt)
	var door = doors[int(tr.bay)] if int(tr.bay) < doors.size() else null
	match str(tr.state):
		"parked", "empty":
			tr.wait -= dt
			if tr.wait <= 0.0:
				tr.k = 0.0
				if tr.state == "parked":
					ops.board(tr)           # its pilot walks out first, then it launches
				else:
					tr.state = "landing"
					call_in(tr)
					ops.inbound(tr)
		"landing", "launching":
			if door != null:
				door.request(true)
			var kk: float = tr.k + dt / (6.0 * (1.0 + 0.15 * ShipLayout.size_rank(key_cls(str(tr.model).trim_prefix("vx_ship_")))))
			if door != null and not door.open():
				# launching: lift off and wait on the door; landing: hold outside
				kk = minf(kk, 0.3) if tr.state == "launching" else 0.0
			tr.k = kk
			if tr.k >= 1.0:
				if tr.state == "landing":
					ops.landed(tr)
				elif not home and not aboard and g != null and g.get("traffic") != null:
					g.traffic.departures.gone(tr, ops.ship_name(tr))      # it's out there when you launch
				tr.state = "parked" if tr.state == "landing" else "empty"
				tr.wait = rng.randf_range(20.0, 60.0)
				if door != null:
					door.request(false)

func update_near():
	near = null
	if arrive >= 0.0 or launch >= 0.0:
		return
	if ship != null:
		near = ship.near(player.p, bool(player.seated), g.gear.rack().size() if g != null and g.get("gear") != null else 0)
		# battle damage aboard takes priority over the fittings beside it
		if not player.seated and repair != null:
			var ds = repair.near(player.p)
			if ds != null:
				near = ds
			elif near == null:
				near = repair.near_door(player.p)
		if near == null and not player.seated and decor_ui != null:
			near = g.broadside.near(decor_ui, player.p)
			if near == null:
				near = g.arcade.near(decor_ui, player.p)
	elif player.p.distance_to(board_p()) < 30.0:
		near = {"kind": "board", "p": board_p()}
	for l in lifts:
		if player.p.distance_to(l.front()) < 26.0:
			near = {"kind": "lift", "p": l.front(), "lift": l}
	if ops != null and ops.term_p != Vector2.INF and player.p.distance_to(ops.term_p + Vector2(0, 10)) < 24.0:
		near = {"kind": "terminal", "p": ops.term_p}
	if (near == null or str(near.kind) == "cards") and not player.seated and mates != null:
		var m = mates.near(player.p)
		near = m if near == null or m != null and m.has("who") else near
	if near == null and games != null and not player.seated and not games.near(player.p).is_empty():
		var m: Dictionary = games.near(player.p)
		near = {"kind": "play", "p": m.p, "game": m.kind, "place": games.place, "spot": m, "label": games.ask(m)}
	if not player.seated and g != null and g.get("dropped") != null:
		var fl: Dictionary = g.dropped.in_reach()
		if not fl.is_empty():
			near = {"kind": "floor", "i": -1, "it": fl, "p": g.dropped.pos(fl), "label": g.dropped.prompt(fl)}

func _unhandled_input(e: InputEvent):
	if g == null or arrive >= 0.0 or launch >= 0.0 or lift_busy():
		return
	if modal != null:
		return
	if g.controls.ui_captures(e) or (decor_ui != null and decor_ui.active and g.controls.is_pad_event(e)):
		return
	if FootZoom.handle(e):
		get_viewport().set_input_as_handled()
		return
	if g.controls.hit(e, "interact"):
		interact()
		get_viewport().set_input_as_handled()
	elif not player.seated and not (repair != null and repair.busy()) and skid.key(e):
		get_viewport().set_input_as_handled()
	elif not player.seated and g.controls.by_id.has("drop") and g.controls.hit(e, "drop"):
		g.dropped.drop_drawn()
		get_viewport().set_input_as_handled()
	elif player.seated and g.controls.hit(e, "launch"):
		start_launch()
		get_viewport().set_input_as_handled()

func interact():
	if player.seated:
		player.seated = false
		player.p = ship.seat_p + Vector2(0, 14)
		player.face = PI * 0.5
		return
	if near == null or (repair != null and repair.busy()):
		return
	match str(near.kind):
		"mate":
			modal = CrewUI.talk(g, self, near.c)
			add_child(modal)
			modal.closed.connect(func(): modal = null)
		"floor":
			g.dropped.take(near.it)
		"repair":
			repair.start(near)
		"bulkhead":
			repair.toggle(int(near.i))
		"seat":
			player.seated = true
			player.p = ship.seat_p
			player.face = -PI * 0.5
			if aboard and g.get("aboard") != null:
				g.aboard.take_seat()
		"bunk":
			rest(false)
		"med_bed":
			rest(true)
		"flight_deck":
			open_flight_deck()
		"board":
			start_launch()
		"bench":
			open_craft("ship")
		"cargo":
			open_inventory("hold")
		"gun_bay":
			if Armoury.use_bay(g, "ship", int(near.i)):
				g.audio.play("tick", Vector2.ZERO)
		"pod":
			if Armoury.use_pod(g, int(near.i)):
				pod_flash = [int(near.i), 0.0]
				g.audio.play("tick", Vector2.ZERO)
		"storage":
			if str(near.get("what", "")) == "galley":
				open_craft("galley")
			else:
				open_inventory(InvWin.focus_for(str(near.get("what", ""))))
		"cards":
			modal = CardTable.Board.new(g, self, near.who[0], near.who) if near.has("who") else CardTable.Board.new(g, self)
			add_child(modal)
			modal.closed.connect(func(): modal = null)
		"play" when near.has("spot"):     # out on the deck: a machine, or a drone course
			games.open(self, near.spot)
		"play":
			modal = g.arcade.screen(str(near.game), str(near.place)) if near.has("place") else g.arcade.at_home(str(near.game))
			add_child(modal)
			modal.closed.connect(func(): modal = null)
		"terminal":
			open_ops()
		"lift":
			take_lift(near.get("lift"))

## Bunks and med beds aboard (v0.47): heal up; on a capital you'll also wake
## here if you go down while it's parked (flagship.gd).
func rest(med: bool):
	if g.get("roles") != null:
		g.roles.set_injury(0.0)
	var cap: bool = g.get("flagship") != null and g.flagship.set_spawn()
	var what := "Patched up in the med bay" if med else "Rested in your bunk"
	g.notify(what + (": injuries healed, and you'll wake aboard if you go down" if cap else ": injuries healed"), Color("#8fe07a"))
	g.audio.play("tick", Vector2.ZERO)

## Leaving the deck any way (lift, launch, quitting): paid crew work is done.
func _exit_tree():
	if repair != null:
		repair.done()
	if ops != null:
		ops.flush()
	if g != null and g.get("dropped") != null:
		g.dropped.left("bay")

## Things you drop (floor_items.gd): on your ship's deck they stay aboard
## for good; on a station bay's floor only while you're in the hangar.
func floor_areas() -> Array:
	var out: Array = []
	if ship != null:
		out.append("ship:%d" % int(g.S.hull_id))
	if not aboard and not home:
		out.append("bay")
	return out

func floor_area() -> String:
	if ship != null and (aboard or home or ship.on_deck(player.p)):
		return "ship:%d" % int(g.S.hull_id)
	return "bay" if not aboard and not home else ""

## Put a panel up (the tutorial's cards: guided_start.gd).
func open_modal(m):
	if modal != null:
		modal.queue_free()
	modal = m
	add_child(m)
	g.audio.play("panel", Vector2.ZERO, -4.0)
	m.closed.connect(func(): modal = null)

## v0.158 the bay services terminal (hangar_ops.gd): your ship's state, the
## deck board, and the ground crew sent out to repair, rearm and refuel.
func open_ops():
	if modal != null or ops == null or not ops.on:
		return
	modal = Ops.Terminal.new(g, self, ops)
	add_child(modal)
	g.audio.play("panel", Vector2.ZERO, -4.0)
	modal.closed.connect(func(): modal = null)

## v0.190 cargo control (cargo_panel.gd): this station's storage lot, or
## your base's cargo bay from your own hangar. The loader robots carry the
## crates (poll_bots sees the hold change).
func open_cargo(first_tab := "here"):
	if modal != null or g.get("cbay") == null:
		return
	modal = CargoPanel.new(g, self, "base" if home else g.cbay.here_station(), "here" if home else first_tab)
	add_child(modal)
	g.audio.play("panel", Vector2.ZERO, -4.0)
	modal.closed.connect(func():
		modal = null
		if ship != null and g.get("hold") != null:
			ship.refresh_crates(g.hold))

## The flight deck console of a capital: launch and stow carried ships.
func open_flight_deck():
	if modal != null or g.get("flagship") == null:
		return
	modal = FlightDeck.new(g, self)
	add_child(modal)
	g.audio.play("panel", Vector2.ZERO, -4.0)
	modal.closed.connect(func(): modal = null)

## After a launch from the flight deck: back out to space in the new ship.
func launched():
	modal = null
	if g.get("aboard") != null:
		g.aboard.force_exit()

## The hangar changed (a ship stowed or taken out): redraw the bay.
func refresh_bay():
	if ship == null:
		return
	ship.carried.clear()
	ship.bay_ships.clear()
	fit_carrier()
	# rebuild the layout so the bay's ships and their solids match
	var keep_p: Vector2 = player.p
	var hd: Dictionary = g.db.hull(int(g.S.hull_id))
	var dims := hull_dims("vx_ship_" + hull_key)
	var c: Vector2 = ship.o + Vector2(ship.cc * T, (ship.deck + 2) * 0.5 * T)
	ship = ShipLayout.new(hull_key, c, dims, hd)
	fit_carrier()
	ship.build(self, hold_fill())
	relight()
	player.p = keep_p
	baked_scale = Vector2.ZERO

## v0.153 cosy interiors (src/art/interior_light.gd): every lamp of the
## deck painted once as a pool of light, soft white over the bays and warm
## amber along the walkway, a cyan line where each bay meets the walkway,
## a teal glow at the bay consoles and your ship's cabin. Rebuilt with the
## ship's layout; the floor rebakes after it.
func relight():
	var lm := InteriorLight.Map.new(Rect2(-40, -90, W * T + 80, end_y() + 130), 10.0)
	var lamp: Dictionary = spec.lamp
	var pr := clampf(float(lamp.r) * 0.55, 4.0 * T, 12.0 * T)
	var dim := 0.68 if kit != null and kit.style == "white" else 1.0      # pale floors throw the light back
	for l in lamps:
		if not external and l.y < BAY_D * T:
			lm.pool(l, pr, InteriorLight.SOFT, 0.9 * dim)
		else:
			lm.pool(l, pr * 0.8, InteriorLight.WARM, dim)
	if not external and not aboard:
		for b in bays:
			var x0 := float(b.x0) * T
			var x1 := x0 + float(b.w) * T
			lm.strip(Vector2(x0 + T, BAY_D * T), Vector2(x1 - T, BAY_D * T), T * 0.9, InteriorLight.CYAN, 0.35)
			lm.pool(Vector2((float(b.x0) + 0.9) * T, (BAY_D - 1.5) * T), T * 2.2, InteriorLight.TEAL, 0.5)
		# a warm skirting glow along the back wall of the walkway
		lm.strip(Vector2(T, (H - 0.6) * T), Vector2((W - 1) * T, (H - 0.6) * T), T * 1.2, InteriorLight.WARM, 0.25)
	if south != null:
		south.glow(lm)
	lmap = lm
	cabin = lm
	if ship != null:
		ship.spill(lm)
		cabin = lm.copy()
		ship.light(cabin)
	lm.apply(vox.material)
	if cut != null:
		cut.light(lm, cabin)

## The flown launch (bay_fly.gd): once the door is open and the hull is
## up off the deck, you take the stick and fly it out through the door and
## the shield, in this hangar, seen from its own camera. Not moored outside,
## not aboard a capital, not with reduced motion (Settings), not in tests or
## a frozen dev launch.
const EXIT_K := 0.34

func can_fly() -> bool:
	if g == null or g.smoke or external or aboard or launch_hold >= 0.0:
		return false
	if g.get("settings") != null and bool(g.settings.get("motion", false)):
		return false
	return g.get("exchange") != null and g.exchange.has_method("launch_done")

## Hand the hull to the flown docking ("in") or launch ("out").
func start_fly(how: String):
	if fly != null or external or aboard:
		return
	fly = BayFly.new()
	add_child(fly)
	fly.setup(self, "vx_ship_" + hull_key, how)
	stars.visible = true

## The flown run is over: docked, the hangar's landing finishes (the door
## closes behind you); launched, back out to space.
func fly_done():
	if fly == null:
		return
	if fly.mode == "in":
		fly.queue_free()
		fly = null
		stars.visible = external or aboard
		arrive = 0.9
		return
	var host = g.get("exchange") if g != null else null
	if host != null and host.has_method("launch_done"):
		host.launch_done()

## Request launch: the bay door opens, the hull lifts and leaves through it.
func start_launch():
	if launch >= 0.0:
		return
	if ground != null:
		player.seated = true
		player.p = ship.seat_p
		if not stepped_out:
			stepped_out = true
			if g.smoke:
				ground.fly_home()
			else:
				ground.call_deferred("fly_home")
		return
	if aboard:                          # already in space: back to the helm, no launch
		player.seated = true
		player.p = ship.seat_p
		if g.get("aboard") != null:
			g.aboard.take_seat()
		return
	launch = 0.0
	g.exchange.run.warm()
	player.seated = true
	if ops != null:
		ops.flush()                     # paid crew work is done before you go
	if g.get("hold") != null:
		g.hold.seen = {}                # next dock starts a fresh count
	baked_scale = Vector2.ZERO          # the cutaway deck goes with the ship
	g.audio.play("tick", Vector2.ZERO)
	g.audio.ship.start()                # she lights while the door opens
	if g.smoke:
		launch = 1.0

# ------------------------------------------------------------ inventory

## The crafting bench aboard (v0.26): ship mods, weapons and munitions at
## the bench, cooking at the galley.
func open_craft(ctx: String):
	if modal != null:
		return
	modal = CraftWin.Bench.new(g, self, ctx)
	add_child(modal)
	g.audio.play("panel", Vector2.ZERO, -4.0)
	modal.closed.connect(func(): modal = null)

func open_inventory(focus := ""):
	if modal != null:
		return
	modal = InvWin.SidePanel.new(g, focus)
	add_child(modal)
	g.audio.play("panel", Vector2.ZERO, -4.0)
	modal.closed.connect(func():
		modal = null
		if ship != null and g.get("hold") != null:
			ship.refresh_crates(g.hold))

# --------------------------------------------------------- loader robots

## Where the robots park, pick crates up and drop them.
func bot_home(i: int) -> Vector2:
	if external:
		return Vector2((W * 0.5 + 2.6 + 0.9 * i) * T, (lobby_y + 2.2) * T)
	return Vector2(bay_centre(bay).x + (-2.2 - 0.9 * i) * T, (BAY_D - 2.1) * T)

func pile_p() -> Vector2:
	if external:
		return Vector2((W * 0.5 + 4.2) * T, (lobby_y + 1.1) * T)
	return Vector2(bay_centre(bay).x - 3.6 * T, (BAY_D - 4.5) * T)

func ramp_top() -> Vector2:
	return ship.tile(ship.cc, ship.deck + 0.25) if ship != null else board_p()

func ramp_low() -> Vector2:
	return ship.ramp_foot() + Vector2(0, 0.5 * T) if ship != null else board_p()

func setup_bots():
	if g == null or g.get("hold") == null:
		return
	g.hold.settle()                     # after a hull change
	var n := 2
	var h: Dictionary = g.db.hull(int(g.S.hull_id))
	if ShipLayout.size_rank(str(h.get("cls", "M"))) >= 2:
		n = 3
	for i in range(n):
		bots.append({"p": bot_home(i), "home": bot_home(i), "path": [], "job": {}, "carry": "", "face": -PI * 0.5, "wait": 0.0, "k": 0.0})
	poll_bots(true)
	if bool(opts.get("arrive", false)):
		# roll out to meet the ship at its ramp
		for i in range(bots.size()):
			bots[i].wait = arrive_t * (1.0 - float(opts.get("arrive_k", 0.0))) + 0.4 * i
			bots[i].path = [ramp_low() + Vector2((i - 1) * 14.0, 6.0), bots[i].home]

## Check the crates aboard against the last look and queue the difference.
func poll_bots(first := false):
	var mv: Dictionary = g.hold.take_moves()
	for sz in mv.off:
		jobs.append({"dir": "off", "size": sz})
	for sz in mv.on:
		jobs.append({"dir": "on", "size": sz})
		pile.append(sz)                  # bought goods wait on the floor
	if not first and ship != null:
		ship.refresh_crates(g.hold)

func step_bots(dt: float):
	dust.step(dt)
	if bots.is_empty():
		return
	poll_t -= dt
	if poll_t <= 0.0:
		poll_t = 0.5
		poll_bots()
	for b in bots:
		b.k = float(b.k) + dt
		var set_down := CargoFx.step_bot(b, dt, float(b.wait) <= 0.0 and not (b.path as Array).is_empty())
		if set_down != "" and bool(b.get("to_pile", false)):
			pile.append(set_down)
			while pile.size() > 18:
				pile.pop_front()
			dust.puff(b.from, 12.0)
		if float(b.wait) > 0.0:
			b.wait = float(b.wait) - dt
			continue
		if (b.path as Array).is_empty():
			_next_leg(b)
			continue
		var to: Vector2 = b.path[0]
		var d: Vector2 = to - b.p
		var stp := BOT_SPEED * dt
		if d.length() <= stp:
			b.p = to
			b.path.pop_front()
			if (b.path as Array).is_empty():
				_arrived(b)
		else:
			b.p = b.p + d.normalized() * stp
			b.face = lerp_angle(float(b.face), d.angle(), minf(1.0, dt * 10.0))

## A robot with nothing to do takes the next crate job.
func _next_leg(b: Dictionary):
	if not (b.job as Dictionary).is_empty() or jobs.is_empty() or arrive >= 0.0 or launch >= 0.0:
		if (b.job as Dictionary).is_empty() and b.p.distance_to(b.home) > 2.0:
			b.path = [b.home]
		return
	var j: Dictionary = jobs.pop_front()
	b.job = {"dir": j.dir, "size": j.size, "stage": "fetch"}
	# not all through the hatch at once
	b.wait = 0.8 * bots.filter(func(o): return o != b and str((o.job as Dictionary).get("stage", "")) == "fetch").size()
	if j.dir == "off":
		b.path = [ramp_low(), ramp_top()]
	else:
		b.path = [pile_p() + Vector2(10, 4)]

func _arrived(b: Dictionary):
	var j: Dictionary = b.job
	if j.is_empty():
		return
	if j.stage == "fetch":
		j.stage = "deliver"
		b.wait = 0.5
		if j.dir == "off":
			CargoFx.bot_take(b, j.size, b.p)
			b.path = [ramp_low(), pile_p() + Vector2(10, 4)]
		else:
			var i := pile.rfind(j.size)
			CargoFx.bot_take(b, j.size, pile_at(i) if i >= 0 else b.p)
			if i >= 0:
				pile.remove_at(i)
			b.path = [ramp_low(), ramp_top()]
	else:
		b.wait = 0.4
		b.to_pile = j.dir == "off"
		CargoFx.bot_put(b, pile_at(pile.size() % 6) if b.to_pile else b.p)
		b.job = {}
		b.path = [ramp_low(), b.home] if j.dir == "on" else [b.home]

## v0.71 crew jobs: your companion bots at their stations aboard
## (companions.crew_spots): the co-pilot beside the pilot seat, the engineer
## at the panel it is fixing (sparks and a welding glow while it works),
## gunners at the gun feeds. Your follower stays with you in a hangar; aboard
## in space it goes to its station like the rest.
func draw_crew(v, t: float):
	var cm = g.get("companions") if g != null else null
	if cm == null:
		return
	var fid: int = int(buddy.bot.get("id", -1)) if buddy != null and not buddy.hidden() else -1
	var i := 0
	for e in cm.crew_spots(ship):
		var b: Dictionary = e.bot
		i += 1
		if int(b.id) == fid or not visible_at(e.p, 30.0):
			continue
		var kd: Dictionary = cm.kind_of(b)
		var hov: bool = bool(kd.get("hover", false))
		var fz := floor_z(e.p)
		var z := fz + (5.0 + sin(t * 2.2 + i) * 1.2 if hov else 0.0)
		var ang: float = float(e.face)
		if bool(e.busy):
			ang += sin(t * 3.0 + i) * 0.12
		v.put(g.machines.bot_pose(cm.model(b), "work" if bool(e.busy) else "", t + i * 1.7), e.p, ang, cm.DRAW_SCALE, Color(0, 0, 0, 1), z, e.p.y + 0.1)
		match str(e.job):
			"engineer":
				if bool(e.busy):
					var flick := 0.5 + 0.5 * absf(sin(t * 23.0)) * (0.6 + 0.4 * sin(t * 5.0))
					v.add_light(e.p + Vector2(0, -8), fz + 8.0, 26.0, Color(1.0, 0.7, 0.35), flick)
			"copilot":
				v.add_light(e.p + Vector2(0, -8), fz + 10.0, 18.0, Color(1.0, 0.35, 0.3) if bool(e.busy) else Color(0.45, 0.95, 1.0), 0.45)

## Where crate i of the pile stands: six to a layer.
func pile_at(i: int) -> Vector2:
	var q := i % 6
	return pile_p() + Vector2(float(q % 3 - 1) * 21.0, float(q / 3) * 19.0)

func draw_bots(v):
	for i in range(pile.size()):
		var lay := i / 6
		var cp := pile_at(i)
		v.put("vx_int_crate_" + str(pile[i]), cp, 0.0, 0.85 if str(pile[i]) == "2x2" else 1.0, tint(SLOT), lay * 14.0, cp.y + lay * 0.5)
	for b in bots:
		if visible_at(b.p, 30.0):
			CargoFx.draw_bot(v, b, tint(SLOT), tint(SLOT), floor_z(b.p) + (absf(sin(float(b.k) * 9.0)) * 0.3 if not (b.path as Array).is_empty() else 0.0))
	dust.draw(v)

# ----------------------------------------------------------------- draw

func draw_statics(v):
	for st in statics:
		v.put(st[0], st[1], st[2], float(st[6]) if st.size() > 6 else 1.0, tint(st[3]), st[4], st[5])
	if depth != null:
		depth.draw_under(v, 0)
	if ship != null and arrive < 0.0 and launch < 0.0 and not exterior:
		ship.draw_statics(v)
	# the baked floor takes 12 lights: the lamps nearest your ship's ramp
	var focus: Vector2 = ship.ramp_foot() if ship != null else bay_centre(bay)
	var ls := lamps.duplicate()
	ls.sort_custom(func(a, b): return a.distance_to(focus) < b.distance_to(focus))
	var lamp: Dictionary = spec.lamp
	for i in range(mini(ls.size(), 0 if lmap != null else Voxel.MAX_LIGHTS)):
		v.add_light(ls[i], float(lamp.h), float(lamp.r), lamp.col, 0.6)

func visible_at(p: Vector2, r: float, h := 0.0) -> bool:
	var q := p - Vector2(0, h * vox.view_tan)
	return view_rect.grow(r).has_point(q)

## True scale: every hull is drawn at SHIP_K times its class's size over a
## small ship's (ship_layout.gd hull_k), so ships in the hangar are to scale
## with each other and with people: a scout is a few strides long, a
## capital hull fills a hangar of its own.
func fit_scale(m: String) -> float:
	return ShipLayout.hull_k(key_cls(m.trim_prefix("vx_ship_")), m.trim_prefix("vx_ship_"))

## A hull model's footprint in voxels: [length, beam].
func hull_dims(m: String) -> Vector2:
	if vox == null or not vox.has_sprite(m):
		return Vector2(72, 40)
	var n: String = Voxel.stands.get(m, m)
	return Voxel.dims_of(n) if Voxel.has_file(n) else Voxel.dims(vox.sprite(m))

## The hulls on the deck, for their shadows: [centre, half size, height].
func hull_shades() -> Array:
	var out: Array = []
	if external:
		return out
	for tr in traffic:
		var k: float = {"launching": float(tr.k), "landing": 1.0 - float(tr.k), "parked": 0.0, "boarding": 0.0}.get(str(tr.state), 1.0)
		if k < 0.5:
			var d := hull_dims(str(tr.model)) * V * fit_scale(str(tr.model)) * 0.5
			out.append([bay_centre(int(tr.bay)), Vector2(d.y, d.x), 0.0])
	if fly == null and arrive < 0.0 and launch < 0.0 and (cut == null or cut.whole()):
		var m := "vx_ship_" + hull_key
		var d2 := hull_dims(m) * V * fit_scale(m) * 0.5
		out.append([bay_centre(bay), Vector2(d2.y, d2.x), 0.0])
	return out

func hull_len(m: String) -> float:
	return hull_dims(m).x * V * fit_scale(m)

## The space door (vx_int_bay_door_tall): 11 tiles wide, its opening 160 x
## 88 voxels, scaled to its bay (door_scale), so every hull that fits the
## bay fits through its door.
const HOVER_Z := 15.0            # high enough to hang clear of its landing gear
const DOOR_Y := -4.5
const WAY_IN := 22.0             # how far under a hull's stern the sill of its ramp is

## A whole hull on a bay: k = 0 parked, 1 gone out through the door. It
## lifts off its landing gear (art/landing_gear.gd), folds it away and slides north through the door opening; from
## the moment its nose meets the doorway the door frame and the atmosphere
## field are drawn over it, so it passes through, never over, the door.
## Moored outside (external), it backs away from the docking arm instead.
## Your own hull wears its paint scheme (refit.gd); everyone else's is factory.
func paint_tint() -> Color:
	if g == null or g.get("S") == null or Refit.paint_color(g.S, int(g.S.hull_id)).a <= 0.0 or hull_key != str(g.db.hull(int(g.S.hull_id)).key):
		return Color(0, 0, 0, 1)
	return tint(Refit.PAINT_SLOT)

func draw_hull(v, m: String, b: int, k: float, _sc := 1.0, paint := Color(0, 0, 0, 1), away := 1.0):
	var c := bay_centre(b)
	var half := hull_len(m) * 0.5
	var cs := ShipLayout.class_scale(key_cls(m.trim_prefix("vx_ship_")), m.trim_prefix("vx_ship_"))
	var slide := smoothstep(0.3, 1.0, k)
	var at := hull_run(m, b, k)
	var p: Vector2 = at[0]
	var z: float = at[1]
	var ang := -PI * 0.5
	if external:
		# moored side-on: it arrives from the west and leaves to the east
		ang = 0.0
		p = c + Vector2(away * slide * (half * 2.0 + 30.0 * T), 0)
		z = lerpf(1.0, HOVER_Z, smoothstep(0.0, 0.3, k)) * cs
	var up := z - cs
	var burn := 0.9 * smoothstep(0.3, 0.7, k)          # lifted off on its jets first
	if burn > 0.0:
		for ex in [-1.6, 1.6]:
			var ep := Vector2(-half, ex * T * cs) if external else Vector2(ex * T * cs, half)
			v.add_light(p + ep, z + 10.0 * cs, 110.0 * cs, Color(1.0, 0.55, 0.25), 1.4 * minf(1.0, burn * 4.0))
	var order: float = c.y + (hull_dims(m).y * V * fit_scale(m) * 0.5 if external else half)
	if not external and p.y - half <= DOOR_Y + 0.5 * T:
		order = DOOR_Y - 6.0
	var reach := maxf(half, hull_dims(m).y * V * fit_scale(m) * 0.5) + 60.0
	if visible_at(p, reach, z) and (external or p.y + half > DOOR_Y - 2.0 * T):
		# parked ships idle on a pilot light; engines light up for launch
		var mine: bool = m == "vx_ship_" + hull_key and b == bay and g != null and g.get("vworld") != null and not g.S.is_empty()
		HullFit.Parts.put_hull(v, m, p, ang, fit_scale(m), v.engines(paint, Gear.bells(burn)), z, order, g.vworld.fit.parts.parked(1.0 - smoothstep(0.12, 0.34, k)) if mine else HullFit.Parts.state(1.0 - smoothstep(0.12, 0.34, k)))
		if not external:
			var sc := fit_scale(m)
			Gear.draw(v, m, p, ang, sc, 1.0 - smoothstep(0.3, 0.42, k), up, 0.0, order, paint)
			Gear.jets(v, m, p, ang, sc, up, 0.0, order, smoothstep(0.02, 0.12, k) * (1.0 - smoothstep(0.42, 0.6, k)), t)
			Gear.burn(v, m, p, ang, sc, z, order, burn, t)
		# your own hull wears what you fitted to it (guns, turrets, radiators, mast)
		if m == "vx_ship_" + hull_key and g != null and not g.S.is_empty():
			var h: Dictionary = g.db.hull(int(g.S.hull_id))
			if str(h.get("key", "")) == hull_key:
				HullFit.draw_on(v, g.S, h, m, p, ang, fit_scale(m), z, order, paint, [], [], 0.0, t)

## The height a hull flies through a bay's door at: the middle of the
## opening, or lower if its tallest part would meet the header.
func door_z(m: String, b: int, cs: float) -> float:
	var s = vox.sprite(m)
	var tall := 40.0 if s == null else (float(s.get("base", 0)) + float(s.get("depth", 32))) * float(s.get("fine", 1.0)) * V * fit_scale(m)
	var top: float = BayDoor.OPENING.y * V * door_scale(b)
	return maxf(HOVER_Z * cs, minf((top - tall) * 0.5, top - tall - 6.0))

## Where a hull is on its plain way out: [centre, height], k as in draw_hull().
func hull_run(m: String, b: int, k: float) -> Array:
	var c := bay_centre(b)
	var half := hull_len(m) * 0.5
	var cs := ShipLayout.class_scale(key_cls(m.trim_prefix("vx_ship_")), m.trim_prefix("vx_ship_"))
	var way := smoothstep(0.3, 1.0, k) * (c.y + half + 2.0 * T)
	var z := lerpf(1.0, HOVER_Z, smoothstep(0.0, 0.3, k)) * cs
	# up to the middle of the door by the time its nose is there
	z = lerpf(z, door_z(m, b, cs), smoothstep(0.0, maxf(1.0, c.y - half - DOOR_Y), way))
	return [c - Vector2(0, way), z]

## Does a hull centred at p (half its length along the way through) still
## stand in its doorway (its flames too), or overlap the shield on screen?
func in_doorway(p: Vector2, half: float, z: float, cs: float) -> bool:
	return p.y + half + 60.0 * cs > DOOR_Y and p.y - half - (z + 60.0 * cs) * vox.view_tan < DOOR_Y

## The shields are laid over the whole deck's voxels, so a hull is drawn once
## more over them, only as much of it as is on this side of the door: it comes
## out through the shield, not from under it.
func draw_through(v):
	v.front_end = DOOR_Y + 8.0 * V * max_door()      # past the frame's sill, which hides the deck's copy
	if fly != null:
		fly.draw_through(v)
	elif arrive >= 0.0:
		_hull_through(v, "vx_ship_" + hull_key, bay, 1.0 - smoothstep(0.0, 0.9, arrive), paint_tint())
	elif launch >= 0.0:
		_hull_through(v, "vx_ship_" + hull_key, bay, launch, paint_tint())
	for tr in traffic:
		if str(tr.state) in ["launching", "landing"]:
			_hull_through(v, str(tr.model), int(tr.bay), float(tr.k) if str(tr.state) == "launching" else 1.0 - float(tr.k), coat_of(tr))
	v.lights = vox.lights.duplicate()      # lit as it is under the shield

func _hull_through(v, m: String, b: int, k: float, paint: Color):
	var at := hull_run(m, b, k)
	if in_doorway(at[0], hull_len(m) * 0.5, at[1], ShipLayout.class_scale(key_cls(m.trim_prefix("vx_ship_")), m.trim_prefix("vx_ship_"))):
		v.front_lift = at[1]
		draw_hull(v, m, b, k, 1.0, paint)

## A neighbour's ramp or stairs (art/gangway.gd), down while its pilot comes or goes.
func draw_way(v, tr: Dictionary):
	var k := float(tr.get("way", 0.0))
	var maker: String = Gangway.maker_of(g.db, str(tr.model)) if k > 0.0 else ""
	if maker != "":
		var c := bay_centre(int(tr.bay))
		var half := hull_len(str(tr.model)) * 0.5
		Gangway.outside(v, maker, c + Vector2(0, half - WAY_IN), k, 0.0, c.y + half)

func step_way(tr: Dictionary, dt: float):
	var c := bay_centre(int(tr.bay))
	var foot := c + Vector2(0, hull_len(str(tr.model)) * 0.5)
	var out: bool = str(tr.state) in ["parked", "boarding"] and ops != null and ops.pilots.any(func(p): return absf(p.p.x - foot.x) < 2.5 * T and p.p.y - foot.y < 5.0 * T)
	tr["way"] = move_toward(float(tr.get("way", 0.0)), 1.0 if out else 0.0, dt / 1.2)

## A ship passing the lobby windows (external moorings).
func draw_flyby(v, tr: Dictionary):
	var lane := int(tr.get("lane", 0))
	var dir := 1.0 if lane == 0 else -1.0
	var m := str(tr.model)
	var span := W * T + 60.0 * T
	var x := -30.0 * T + span * float(tr.k)
	if dir < 0.0:
		x = W * T - x
	var p := Vector2(x, (lobby_y - 3.0 - lane * 2.0) * T)
	var z := 70.0 + lane * 90.0
	if visible_at(p, 300.0, z):
		v.put(m, p, 0.0 if dir > 0.0 else PI, fit_scale(m), Color(0, 0, 0, 1), z, p.y)
		v.add_light(p - Vector2(dir * hull_len(m) * 0.5, 0), z, 90.0, Color(1.0, 0.55, 0.25), 1.2)

func draw_room(v):
	if not external and not aboard:
		for b in range(BAYS):
			var c := bay_centre(b)
			# flying through it, your door shows real space (and your hull) beyond
			doors[b].draw(v, c.x, DOOR_Y, door_scale(b), tint(SLOT), fly != null and b == bay)
			if b == bay or visible_at(Vector2(c.x, DOOR_Y), 200.0, 60.0):
				doors[b].lights(v, c.x, DOOR_Y, door_scale(b))
	for l in lifts:
		if visible_at(l.p, 120.0):
			l.draw(v, tint(SLOT))
			l.light(v)
	for pr in props:
		if visible_at(pr[1], 120.0, pr[4]):
			var sc := float(pr[6]) if pr.size() > 6 else 1.0
			v.put(moves.skin_at(pr[0], pr[1], pr[2], sc, tint(pr[3]), pr[4], pr[5]), pr[1], pr[2], sc, tint(pr[3]), pr[4], pr[5])
	moves.draw_seen(v)
	if games != null:
		games.draw(v, view_rect, floor_z, t)
	if g != null and g.get("dropped") != null:
		var hl = near.get("it") if near is Dictionary else null
		for a in floor_areas():
			g.dropped.draw(v, str(a), floor_z, hl, visible_at)
	for tr in traffic:
		match str(tr.state):
			"parked", "boarding":
				draw_hull(v, str(tr.model), int(tr.bay), 0.0, 1.0, coat_of(tr))
				draw_way(v, tr)
			"launching":
				draw_hull(v, str(tr.model), int(tr.bay), float(tr.k), 1.0, coat_of(tr))
			"landing":
				draw_hull(v, str(tr.model), int(tr.bay), 1.0 - float(tr.k), 1.0, coat_of(tr))
			"flyby":
				draw_flyby(v, tr)
	# your ship: landing and launching as a whole hull, the cutaway between
	# (moored outside, the whole hull too while you're in the lobby)
	var mine := "vx_ship_" + hull_key
	if fly != null:
		fly.draw_front(v)
	elif arrive >= 0.0:
		draw_hull(v, mine, bay, 1.0 - smoothstep(0.0, 0.9, arrive), 1.05, paint_tint(), -1.0)
		v.add_light(bay_centre(bay), 4.0, 160.0, Color(1.0, 0.75, 0.3), 0.6 + 0.4 * sin(t * 6.0))
	elif launch >= 0.0:
		draw_hull(v, mine, bay, launch, 1.05, paint_tint())
	elif ship_whole():
		draw_hull(v, mine, bay, 0.0, 1.0, paint_tint())
	elif ship != null and not exterior:
		ship.draw_live(v, self)
		if decor_ui != null:
			decor_ui.draw(v)
		if repair != null:
			repair.draw(v)
	else:
		draw_hull(v, mine, bay, 0.0, 1.0, paint_tint())
		if external:
			# mooring lights along the arm
			for i in range(3):
				v.add_light(Vector2(tube.get_center().x, tube.position.y + (0.5 + i) * T * 1.6), 20.0, 80.0, Color(1.0, 0.4, 0.3), 0.6 + 0.4 * sin(t * 3.0 + i))
	port.draw(v)
	for n in npcs:
		if not visible_at(n.p, 30.0):
			continue
		if n.has("oruun"):
			var go: bool = n.wait <= 0.0
			Oruun.put(v, n.oruun, Oruun.pose(float(n.walk), go, false), n.p, n.face, floor_z(n.p) + bounce(n.walk, go), n.p.y + 0.1, 0.0,
				"" if go else Folk.doing(n.oruun, "idle", t), Folk.toward(n.p, float(n.face), player.p) if n.p.distance_to(player.p) < 44.0 else Folk.glance(n.oruun, t) * (0.5 if go else 1.0))
			continue
		var who := Folk.of(n, "pilot" if n.model == "pilot" else ["dockhand", "engineer", "dockhand"][int(n.speed) % 3], int(n.speed * 100.0))
		var mv: bool = n.wait <= 0.0
		var r := Folk.dice(who, 1)
		var arms := ("carry" if r < 0.35 else ("slate0" if r < 0.55 else "")) if mv else Folk.doing(who, "idle", t)
		var look := Folk.glance(who, t) * (0.5 if mv else 1.0)
		if n.p.distance_to(player.p) < 44.0:
			look = Folk.toward(n.p, float(n.face), player.p)
		Folk.draw(v, who, n.p, n.face, floor_z(n.p), n.p.y + 0.1, float(n.walk), mv, arms, "", look)
	draw_bots(v)
	if staff != null:
		staff.draw(v, t)
	if ops != null:
		ops.draw(v, t)
	if ship != null and not exterior and arrive < 0.0 and launch < 0.0:
		draw_crew(v, t)
		if mates != null and arrive < 0.0 and launch < 0.0:
			mates.draw(v)
	if buddy != null:
		buddy.draw(v)
	if g.get("guided") != null:
		g.guided.draw_bot(v, self)
	if arrive < 0.0 and launch < 0.0:
		var pm := "vx_chr_player_idle" if player.seated else frame("vx_chr_player", player.walk, player.moving)
		if repair != null and repair.busy():
			pm = repair.pose()
		var order: float = player.p.y + 0.1
		var pz := floor_z(player.p) + bounce(player.walk, player.moving and not player.seated)
		if player.seated:
			order = player.p.y - 1.0
			pz += 3.0
		if g != null and g.get("personal") != null:
			skid.draw(v, pz, order, pm.trim_prefix("vx_chr_player_"))
		else:
			v.put(pm, player.p, player.face, 1.0, Color(0, 0, 0, 1), pz, order)
	var ls := lamps.duplicate()
	ls.sort_custom(func(a, b): return a.distance_to(player.p) < b.distance_to(player.p))
	var lamp: Dictionary = spec.lamp
	for i in range(mini(0 if lmap != null else 5, ls.size())):
		v.add_light(ls[i], float(lamp.h), float(lamp.r), lamp.col, 0.7)
	if near is Dictionary:
		v.add_light(near.p, floor_z(near.p) + 16.0, 50.0, Color(0.45, 0.95, 1.0), 1.0)

func frame(base: String, dist: float, moving: bool) -> String:
	if not moving:
		return base + "_idle"
	return Gait.frame(base, dist, true, vox)

func bounce(dist: float, moving: bool) -> float:
	return Gait.bounce(dist, moving)

func to_screen(p: Vector2, h := 0.0) -> Vector2:
	return world.position + (p - Vector2(0, h * vox.view_tan)) * world.scale

## Beyond the space doors is open space: anything out there (a ship halfway
## out of a door) is hidden above the door tops, so ships always read as
## passing through the doors, never over them. Each bay is masked above its
## own door. Moored outside there are no doors: nothing is masked.
class OutsideMask extends Node2D:
	var room
	func _init(r):
		room = r
	func _process(_dt):
		queue_redraw()
	func _draw():
		if room.external or room.aboard:
			return
		var vt: float = room.vox.view_tan
		if room.fly != null:
			return              # flying through the door: open space out there, stars and your hull
		var h: float = 90.0 * room.V * vt
		var top: float = room.DOOR_Y - h * room.max_door() - 2.0
		var col: Color = room.bg.color
		draw_rect(Rect2(-400, top - 6000, room.W * room.T + 800, 6000), col)
		for b in range(room.BAYS):
			var bt: float = room.DOOR_Y - h * room.door_scale(b) - 2.0
			if bt > top + 1.0:
				var x0: float = float(room.bays[b].x0) * room.T
				draw_rect(Rect2(x0, top - 1.0, float(room.bays[b].w) * room.T, bt - top + 1.0), col)
		var first: float = float(room.bays[0].x0) * room.T
		var last: float = float(room.bays[room.BAYS - 1].x0 + room.bays[room.BAYS - 1].w) * room.T
		var st: float = room.DOOR_Y - h - 2.0
		draw_rect(Rect2(-400, top - 1.0, first + 400, st - top + 1.0), col)
		draw_rect(Rect2(last, top - 1.0, room.W * room.T + 400 - last, st - top + 1.0), col)

## Stars behind the open space around an external mooring.
class Stars extends Node2D:
	var room
	var pts: Array = []
	func _init(r):
		room = r
		var rr := RandomNumberGenerator.new()
		rr.seed = 4242
		for i in range(260):
			pts.append([Vector2(rr.randf(), rr.randf()), rr.randf_range(0.6, 1.8), rr.randf_range(0.25, 0.9)])
	func _process(_dt):
		queue_redraw()
	func _draw():
		var vs := get_viewport_rect().size
		var drift: Vector2 = -room.cam * 0.02
		for s in pts:
			var q: Vector2 = s[0]
			var p := Vector2(fposmod(q.x * vs.x + drift.x, vs.x), fposmod(q.y * vs.y + drift.y, vs.y))
			draw_circle(p, float(s[1]), Color(0.8, 0.88, 1.0, float(s[2])))

## Bay numbers and lift signs in the world; the place chip, the docking
## steps and the prompt are on the Suit HUD (src/ui/suit_hud.gd, v0.28).
class Hud extends Control:
	var room
	var font: Font
	var suit
	var suit_t := 1.0
	func _init(r):
		room = r
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		font = ThemeDB.fallback_font
		if r.g != null and r.g.get("ui") != null and r.g.ui.get("ui_caps") != null:
			font = r.g.ui.ui_caps
			suit = preload("res://src/ui/suit_hud.gd").new(r.g)
			add_child(suit)

	func _process(dt: float):
		suit_t += dt
		if suit == null or suit_t < 0.1:
			return
		suit_t = 0.0
		var g = room.g
		if room.ground != null:
			suit.set_place("ABOARD  ·  " + str(g.db.hull(int(g.S.hull_id)).name).to_upper(), "LANDED  ·  " + str(room.ground.site.get("name", "")))
		elif room.aboard:
			var ab = g.get("aboard")
			suit.set_place("ABOARD  ·  " + str(g.db.hull(int(g.S.hull_id)).name).to_upper(), "%s  ·  %s" % [ab.status() if ab != null else "", str(g.db.planets[int(g.S.current)].name) + ("  ·  " + room.repair.air_line() if room.repair != null and room.repair.air_line() != "" else "")])
		var where: String = "Docking arm A" if room.external else ("Pad 0%d" if room.size == "S_pad" else "Bay 0%d") % (room.bay + 1)
		if not room.aboard:
			suit.set_place(str(room.opts.get("label", "EXCHANGE")) + "  ·  " + ("YOUR HANGAR" if room.home else str(room.spec.name)), "%s  ·  %s" % [where, str(g.db.hull(int(g.S.hull_id)).name)])
		if room.arrive >= 0.0:
			var steps: Array = room.Dock.dock_steps(room.bay)
			var lines: Array = []
			for i in range(steps.size()):
				var st0: float = steps[i][1]
				var st1: float = steps[i + 1][1] if i + 1 < steps.size() else 1.0
				var done: bool = room.arrive >= st1 or i == 0
				var cur: bool = room.arrive >= st0 and not done
				lines.append([("✓  " if done else ("›  " if cur else "·  ")) + str(steps[i][0]), Style.GOOD if done else (Color.WHITE if cur else Style.DIM)])
			suit.set_objective("DOCKING  ·  " + str(room.opts.get("label", "HANGAR")), lines)
			suit.set_prompt("")
			return
		var jobs: Array = room.repair.lines() if room.repair != null and room.launch < 0.0 and room.in_ship() else []
		var raid: Array = g.aboard.card() if room.aboard else []
		if raid.is_empty():
			suit.set_objective("DAMAGE CONTROL" if not jobs.is_empty() else "", jobs)
		else:
			suit.set_objective(raid[0], raid[1])
		var msg := ""
		if room.launch >= 0.0:
			var dr = room.doors[room.bay] if room.bay < room.doors.size() and not room.external else null
			if dr == null or dr.open():
				msg = "Launching  ·  through the atmosphere shield"
			elif dr.k <= 0.0:
				msg = "Bay door  ·  clear the bay  ·  launch klaxon"
			else:
				msg = "Bay door opening  ·  %d%%" % int(dr.k * 100.0)
		elif room.repair != null and room.repair.busy():
			msg = {"fire": "Putting the fire out", "hole": "Welding", "fuse": "Working on the fuses"}[str(room.repair.work.kind)] + "  ·  %d%%" % int(room.repair.progress() * 100.0)
		elif room.aboard and g.get("aboard") != null and g.aboard.alert_text() != "" and not (room.near is Dictionary and str(room.near.kind) == "seat"):
			msg = g.aboard.alert_text()
		elif room.player.seated:
			msg = g.controls.fill("{interact} Leave pilot seat   Hold {launch} " + ("Take off" if room.ground != null else "Launch"))
		elif room.near is Dictionary:
			msg = str(room.near.label) if str(room.near.kind) in ["repair", "floor", "bulkhead"] else "{interact} " + str(room.near.label) if str(room.near.kind) in ["mate", "play"] or room.near.has("who") else {"seat": "{interact} Take the pilot seat", "bench": "{interact} Crafting bench", "cargo": "{interact} Cargo hold and crates", "storage": "{interact} Ship storage",
				"lift": "{interact} Lift into your base" if room.home else "{interact} Lift to the concourse", "board": "{interact} Board and launch",
				"bunk": "{interact} Rest in the bunk", "med_bed": "{interact} Med bay: heal up", "flight_deck": "{interact} Flight deck: launch and stow ships",
				"cards": "{interact} " + CardTable.PROMPT, "terminal": "{interact} Bay services: repair, rearm, refuel"}.get(str(room.near.kind), "")
			if room.aboard and str(room.near.kind) == "seat":
				msg = "{interact} Take the pilot seat" + ("" if room.ground != null else " and fly")
			elif str(room.near.kind) == "gun_bay":
				msg = "{interact} " + Armoury.bay_prompt(g, "ship", int(room.near.i))
			elif str(room.near.kind) == "pod":
				msg = "{interact} " + Armoury.pod_prompt(g, int(room.near.i))
			msg = g.controls.fill(msg)
		suit.set_prompt(msg)

	func _draw():
		for b in range(room.BAYS):
			if room.external or room.aboard:
				break
			var bp := Vector2((float(room.bays[b].x0) + 1.6) * room.T, (room.BAY_D - 2.6) * room.T)
			var sp: Vector2 = room.to_screen(bp, 22.0)
			var col := Color("#ffb347") if b == room.bay else Color(0.6, 0.75, 0.9)
			var word := "PAD 0" if str(room.bays[b].cls) == "S" else "BAY 0"
			draw_string(font, sp + Vector2(-30, 0), word + str(b + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, col)
			for tr in room.traffic:
				if int(tr.bay) == b and tr.has("guest") and str(tr.state) in ["parked", "boarding"]:
					draw_string(font, sp + Vector2(-30, 18), str(tr.guest.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#ffd36a"))
				elif int(tr.bay) == b and tr.has("captain") and str(tr.state) in ["parked", "boarding"]:
					draw_string(font, sp + Vector2(-30, 18), str(room.g.captains.who(int(tr.captain)).ship), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#8fd8ff"))
		if room.external:
			var ap: Vector2 = room.to_screen(Vector2(room.W * 0.5 * room.T, (room.lobby_y + 0.4) * room.T), 30.0)
			draw_string(font, ap + Vector2(-60, -10), "DOCKING ARM A", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#ffb347"))
		# v0.158 the deck PA (hangar_ops.gd): top centre, fading
		if room.ops != null:
			var pl: Array = room.ops.pa_line()
			if str(pl[0]) != "" and float(pl[1]) > 0.0:
				var txt := "HANGAR PA  ·  " + str(pl[0]).to_upper()
				var tw: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
				var bx := Vector2(get_viewport_rect().size.x * 0.5 - tw * 0.5 - 14.0, 74.0)
				var a: float = float(pl[1])
				draw_rect(Rect2(bx, Vector2(tw + 28.0, 26.0)), Color(0.02, 0.05, 0.07, 0.78 * a))
				draw_rect(Rect2(bx, Vector2(3.0, 26.0)), Color(1.0, 0.7, 0.28, a))
				draw_string(font, bx + Vector2(14.0, 18.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.86, 0.6, a))
		for l in room.lifts:
			var lp: Vector2 = room.to_screen(l.p, 112.0)
			draw_string(font, lp + Vector2(-60, -8), "BASE LIFT" if room.home else "CONCOURSE LIFT", HORIZONTAL_ALIGNMENT_CENTER, 120, 13, Color(0.5, 0.95, 1.0))
		if room.arrive >= 0.0:
			return
		if room.ship != null and room.launch < 0.0 and room.repair != null and room.in_ship():
			room.repair.draw_fx(self, room.g.ui.ui_bold if room.g.get("ui") != null else font)
