extends Node2D
## Your walkable home base (v0.25, tickets #88 #93). The modules you've built
## (src/careers/home.gd) laid out on their grid, each one a room, with doors
## between neighbours and corridors where you've built them. Same fixed on-foot
## camera and voxel shader as the high street (exchange.gd). Static floors
## are baked once per room (Voxel.Baked); walls, furniture and people are
## drawn live, and only on screen.
##
## Rooms and what you do there (E at the lit spot):
##   command hub   the base planner terminal (and a lift down to the landing
##                 pad, only while the ship you fly is too big for your bays)
##   hangar bays   your hulls, berthed by size. The bay of the ship you fly
##                 holds a lift down to your own hangar (hangar.gd, home
##                 mode), where the ship waits: you land there, walk aboard
##                 and launch through its space door; launch at the bay
##                 console to ride down seated, straight into the launch
##   ore line      crusher and refinery: stock and refining jobs
##   storage       ship storage: spare ship equipment
##   armoury       the hall of armour: lit gun walls, suit pods and a holo
##                 plinth (armoury_wall.gd); every bay and pod is used in place
##   workshop      repairs, paint, mods, fitting stored equipment; the
##                 crafting bench (v0.26: mods, weapons, munitions)
##   trophy room   achievements, kill tallies and contracts on pedestals
##   mission ops   holo map table: the mission board and the galaxy map
##   firing range  shoot pop-up targets with your own gun (F or click)
##   hire hall     crew and parked vehicles for your wing
##   hydroponics   pick the food packs the garden grows; cook at the galley
##   quarters      rest in your bunk, change at the mirror
## Each room keeps decor spots free (home.decor_spots) and draws what's
## placed there.
##
## Mounted by exchange_dock.gd (landing at home, or the old hangar's lift)
## and freed on exit.
## Room space: world units, +x east, +y south. Tiles are 16 voxels = 24 wu;
## base tile (x, y) is grid cell (x / CW, y / CH).

const Skid := preload("res://src/onfoot/skid.gd")
const CrewLife := preload("res://src/stations/crew_life.gd")
const CrewUI := preload("res://src/ui/crew_ui.gd")
const Adverts := preload("res://src/art/adverts.gd")
const BaseDecor := preload("res://src/stations/base_decor.gd")
const GunMods := preload("res://src/onfoot/gun_mods.gd")
const LiftBank := preload("res://src/stations/lift_bank.gd")
const LiftCar := preload("res://src/stations/lift_car.gd")
const Voxel := preload("res://src/art/voxel.gd")
const RoomMoves := preload("res://src/stations/room_moves.gd")
const Air := preload("res://src/art/air.gd")
const InteriorLight := preload("res://src/art/interior_light.gd")
const FootZoom := preload("res://src/onfoot/foot_zoom.gd")
const Vary := preload("res://src/art/vx_vary.gd")
const Clutter := preload("res://src/art/clutter.gd")
const Home := preload("res://src/careers/home.gd")
const Refit := preload("res://src/core/refit.gd")
const CharPanels := preload("res://src/stations/char_panels.gd")
const Panels := preload("res://src/stations/base_panels.gd")
const ShipEditor := preload("res://src/stations/ship_editor.gd")
const HoloShip := preload("res://src/stations/holo_ship.gd")
const Follow := preload("res://src/onfoot/companion_follow.gd")
const Style := preload("res://src/ui/ui_style.gd")
const CraftBench := preload("res://src/stations/craft_bench.gd")
const CraftWin := preload("res://src/ui/win_crafting.gd")
const Armoury := preload("res://src/stations/armoury_wall.gd")
const ShipLayout := preload("res://src/stations/ship_layout.gd")
const InvWin := preload("res://src/ui/win_inventory.gd")
const CargoScene := preload("res://src/stations/cargo_scene.gd")
const CargoPanel := preload("res://src/stations/cargo_panel.gd")
const DeckDepth := preload("res://src/stations/deck_depth.gd")
const BaseLook := preload("res://src/stations/base_look.gd")
const Museum := preload("res://src/stations/museum_hall.gd")
const MuseumUI := preload("res://src/stations/museum_ui.gd")
const Bots := preload("res://src/stations/service_bots.gd")
const FishTank := preload("res://src/stations/fish_tank.gd")
const HomePets := preload("res://src/stations/home_pets.gd")
const PetPanel := preload("res://src/stations/pet_panel.gd")
const RecordPlayer := preload("res://src/stations/record_player.gd")
const CardTable := preload("res://src/broadside/table.gd")
const HullCut := preload("res://src/stations/hull_cut.gd")
const Gear := preload("res://src/art/landing_gear.gd")
const Parts := preload("res://src/art/ship_parts.gd")
const BaseMenu := preload("res://src/stations/base_menu.gd")
const Reach := preload("res://src/stations/base_reach.gd")
const PortFx := preload("res://src/art/port_fx.gd")

const T := 24.0
const EDITOR_Z := 56.0          # how high the middle of the workshop's hologram stands
const V := 1.5
const CW := Home.CW
const CH := Home.CH
var VIEW_DEG := FootZoom.VIEW_DEG
var ZOOM := 2.9
const SPEED := 104.0
## Tint slots. Only slots 48 and up swap a model's orange paint (see the
## voxel shader), so rooms share a few colour families.
const WALL_SLOT := 0             # walls draw on their own themed layer
const FLOOR_SLOT := 56           # furniture: the theme's floor colour
const TRIM_SLOT := 62            # the theme's trim
const NPC_SLOT := 51
const ROOM_SLOTS := {"cargo": 48, "hangar_s": 48, "hangar_m": 48, "hangar_l": 48, "hangar_xl": 48, "workshop": 48, "ore": 48,
	"core": 49, "ops": 49, "obs": 49, "corridor": 49, "storage": 50, "trophy": 50, "armoury": 51, "range": 51,
	"quarters": 52, "common": 52, "hire": 52, "paint": 52, "hydro": 53, "lifesup": 53, "reactor": 55}
const SLOT_COLS := {48: "#e0823a", 49: "#3a8fd8", 50: "#d9a522", 51: "#c8303a", 52: "#d03a8a", 53: "#4ec26a", 55: "#ffb347"}
## Bays: the ship you fly wears its paint; one more hull can too.
const BAY_SLOTS := [54, 63]
const PAINT_SLOT := 57          # v0.181 the ship in the paint bay's booth, in its paint
const BAY_SCALE := {"S": 1.2, "M": 1.5, "L": 1.9, "XL": 2.2}
const BULLET_SPEED := 900.0
const TARGET_DOWN := 1.4

var g
var opts := {}
var vox
var wvox                        # walls, in the theme's wall colour
var fvox                        # floors (bake source), in the theme's floor colour
var nvox                        # v0.184 natural wood rooms: their walls, untinted
var nfvox                       # and their floors' bake source, untinted
var wwalls: Array = []          # [model, pos, order, angle] on the wood wall layer
var world: Node2D
var fx: Node2D
var bg: ColorRect
var sky: Node2D                 # the space the base floats in, as a still picture
var sky_drawn := 0
var shafts: Array = []          # tiles in the narrow gaps between rooms, where no sky shows
var hud
var modal = null
var mates = null                # your crew at home (crew_life.gd)
var decor_ui                    # what you have placed here and the Decorate mode (base_decor.gd)
var layers: Array = []          # one baked floor per room
var rooms: Array = []           # {id, key, rect: Rect2i, c, idx, statics: []}
var room_by_id := {}
var tiles := {}                 # Vector2i -> room id
var lit                         # InteriorLight.Map of the base (relight())
var cabin                       # the same with your ship's own lights over its deck
var solids: Array = []
var bank                        # LiftBank: the lifts (lift_bank.gd)
var props: Array = []           # [model, pos, ang, slot, lift, order, scale]
var walls: Array = []           # [model, pos, order, angle] on the themed wall layer
var stations: Array = []        # {kind, p, room, label, i}
var lamps: Array = []
var moves := RoomMoves.new()     # machines and furniture that move
var npcs: Array = []            # {p, face, t, model, slot}, or a robot: {p, face, t, bot, busy} (service_bots.gd)
var targets: Array = []         # {p, down, room}
var bullets: Array = []
var sparks: Array = []
var bays: Array = []            # {room, hull, p, scale, slot}
var trophy_spots: Array = []    # {room, p, i}
var arm_walls: Array = []       # gun walls: [pos, order, [index in the base's guns]] (armoury_wall.gd)
var stand_spots: Array = []     # suit pods: [pos, order]
var arm_keep := Rect2()          # the gun board's stretch of wall: no rib or planter stands there, board up or not
var arm_art = null              # where a painting hangs while there's no gun board
var holo_plinths: Array = []    # the armoury's holo plinth: your drawn gun turns over it
var pod_flash = null            # [pod index, 0..1]: the suit-up flash
var arm_boards: Array = []      # the bosses' guns: [pos, order, [index in the base's guns]]
var arm_room := {}              # the hall, its solids and what was in it when last laid out
var arm_solids: Array = []
var arm_sig := 0
var crate_spots: Array = []     # [pos, order]
var holo_tables: Array = []     # room points for the ops holo
var editor_at := Vector2.INF    # the ship editor's table
var bench = null                # the crafting bench's arms (craft_bench.gd)
var reach = Reach.new(self)       # using things from any side, by click, and walking there (base_reach.gd)
var hover = null                # the station under the pointer
var editor_holo                 # your ships over it (holo_ship.gd Hologram)
var paint_spot: Array = []      # v0.181 paint bays: [booth centre, west arm, east arm]
var obs_views: Array = []       # v0.182 observation decks' glass floors (world rects)
var under: Node2D               # draws what you see through the glass (draw_under)
var skid = Skid.new(self)          # the slide (skid.gd)
var player := {"p": Vector2.ZERO, "face": PI * 0.5, "walk": 0.0, "moving": false, "cool": 0.0, "seated": false}
var cam := Vector2.ZERO
var near = null
var t := 0.0
var view_rect := Rect2(0, 0, 4000, 4000)
var baked_scale := Vector2.ZERO
var bounds_w := Rect2()
var leaving := false
## v0.28 landing and launch in your ship's bay: 0..1 while running, else -1.
var arrive := -1.0
var launch := -1.0
var port                        # vapour and gas under the lifting hull (art/port_fx.gd)
var lift_t := 0.0
const ARRIVE_T := 3.2
const LAUNCH_T := 3.6
const LIFT_H := 260.0           # how high a hull climbs out of its bay
var range_score := 0
var buddy
var rng := RandomNumberGenerator.new()
var aim := Vector2.RIGHT
## v0.175 hub base: the round hub, its holo mission table (centre, room
## space) and the galaxy it shows.
var hub := false
var look := "yard"              # the location's character: walls and dressing (base_look.gd)
var depth                       # terraces, trenches, arches, hull and shadows (deck_depth.gd)
var ship = null                # v0.179 the walkable deck of the ship you fly, in its gallery bay
## v0.191 that ship whole until you walk up to it, then cut open to its
## deck (hull_cut.gd)
var cut
var ship_room := -1
var cargo = null                # v0.190 the cargo bay's crates and drones (cargo_scene.gd)
var cosy: Array = []           # v0.178 warm lamp pools: [pos, radius, colour, k]
var museum = null               # the museum's hall (museum.gd)
var players: Array = []         # its record players (record_player.gd)
var tank = null                 # the fish tank in the armoury (fish_tank.gd)
var tank_glow: Array = []       # its light on the room: an entry of cosy
var pets = null                 # your cat and dog (home_pets.gd)
var close_up := 0.0            # 0..1: the camera leans in while you set up the tank or a pet, or choose a record
var bed: Array = []            # the quarters bed: [prop index, where you stand, bed centre]
var sleep_t := -1.0            # 0..1 while you sleep in it
const SLEEP_T := 4.0
var hub_holo := Vector2.INF
var holo_stars: Array = []      # [unit-disc point, system index]
var holo_lanes: Array = []      # [a, b] indexes into holo_stars
## v0.177 the hangar gallery: the gantry crane's rail (room space, x from
## and to, y) and its trolley; ships gliding to a new bay after a reorder
## ({from} on their bay, k 0..1) and bays being built (k 0..1).
var gantry := Vector3.ZERO
var trolley_x := 0.0
const GLIDE_T := 2.2
const BUILD_T := 6.0

func setup(game, o := {}):
	g = game
	opts = o
	# v0.77: a station you own walks with its own layout
	g.home.use_site(int(o.get("wi", g.base.base_wi())))
	rng.seed = 9091
	hub = g.home.is_hub()
	look = str(g.home.st().shape) if g.home.site < 0 else BaseLook.key_for(g, g.home.site)
	var th: Dictionary = g.home.theme().duplicate()
	if hub and str(g.home.lay().theme) == "atelier":
		th.merge(BaseLook.TONE.get(look, {}), true)
	bg = ColorRect.new()
	bg.color = Color("#04060a")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	sky = Node2D.new()
	sky.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	sky.draw.connect(draw_sky)
	add_child(sky)
	world = Node2D.new()
	add_child(world)
	under = Node2D.new()
	under.show_behind_parent = true      # with the voxel layers, first of them
	under.draw.connect(draw_under)
	world.add_child(under)
	vox = Voxel.new(null)
	vox.draw_fn = draw_room
	style(vox, Color(1, 1, 1), 0.0)
	vox.material.set_shader_parameter("livery_from", FishTank.SLOT_FROM)
	# walls and floors draw with the theme's colours mixed into the palette
	wvox = Voxel.new(null)
	wvox.draw_fn = draw_walls
	style(wvox, Color(str(th.wall)), 0.7, float(th.get("lift", 0.0)), true)
	fvox = Voxel.new(null)
	style(fvox, Color(str(th.floor)), 0.75, float(th.get("flift", 0.0)))
	nvox = Voxel.new(null)
	nvox.draw_fn = draw_wood_walls
	style(nvox, Color(1, 1, 1), 0.0)
	nfvox = Voxel.new(null)
	style(nfvox, Color(1, 1, 1), 0.0)
	if look != "yard":
		for v in [nvox, nfvox]:
			v.material.set_shader_parameter("palette", timber_palette(BaseLook.TIMBER[look]))
	bank = LiftBank.new(g, LiftCar.kit_for({}))
	apply_theme()
	build()
	relight(th)
	g.losses.arrived()                 # the armour aboard goes to the armoury
	if hub and bool(o.get("arrive", false)) and g.home.site < 0:
		g.cbay.auto_unload()           # v0.190 the bay's auto rules: the drones start at once
	for r in rooms:                  # the trenches, seen through the floor
		var hole := int(r.id)
		var lo = Voxel.Baked.new(nfvox, Rect2(Vector2(r.rect.position) * T, Vector2(r.rect.size) * T).grow(T), func(v): depth.draw_under(v, hole, -1))
		lo.calm = true
		lo.roam = true
		layers.append(lo)
		world.add_child(lo)
	for r in rooms:
		var rr: Dictionary = r
		var rect := Rect2(Vector2(rr.rect.position) * T - Vector2(3.0 * T, 3.0 * T), Vector2(rr.rect.size) * T + Vector2(6.0 * T, 6.5 * T))
		var lay = Voxel.Baked.new(nfvox if wood_room(rr) else fvox, rect, func(v): draw_statics(v, rr))
		lay.calm = true
		lay.roam = true
		layers.append(lay)
		world.add_child(lay)
	for r in rooms:                  # over every room's plain floor
		var rc := Rect2(Vector2(r.rect.position) * T, Vector2(r.rect.size) * T).grow(3.0 * T)
		var own := int(r.id)
		var up = Voxel.Baked.new(nfvox, rc.grow_side(SIDE_BOTTOM, 2.0 * T), func(v): depth.draw_under(v, own, 1))
		up.calm = true
		up.roam = true
		layers.append(up)
		world.add_child(up)
	depth.add_layers(world)
	world.add_child(wvox)
	world.add_child(nvox)
	world.add_child(vox)
	depth.add_over(world)
	cut = HullCut.new(vox, world)
	if lit != null:
		cut.light(lit, cabin)
	port = PortFx.new(vox, null, FLOOR_SLOT)
	fx = Node2D.new()
	fx.draw.connect(draw_fx)
	world.add_child(fx)
	if editor_at != Vector2.INF:
		editor_holo = HoloShip.Hologram.new(g)
		world.add_child(editor_holo)
	hud = Panels.Hud.new(g, self)
	add_child(hud)
	decor_ui = BaseDecor.new(self)
	add_child(decor_ui)
	if decor_ui.tidy() > 0:
		g.notify("Decor that lost its place here is back in your inventory", Color("#8fe07a"))
	# arrive by the lift in the command hub
	var core: Dictionary = first_room("core")
	if not core.is_empty():
		player.p = at(core, 5.0, 6.6) if hub else at(core, 2.5, 3.2)
		if hub:
			player.face = -PI * 0.5
	# v0.28: landed (or woke up) at home: in your ship's bay, at the lift
	# up from your hangar where your ship waits
	if bool(o.get("at_bay", false)) and ship != null:
		# landed in your bay (or came home): at the helm, or at the ramp
		if bool(o.get("arrive", false)):
			player.seated = true
			player.p = ship.seat_p
			player.face = -PI * 0.5
			if not g.smoke:
				arrive = 0.0
		else:
			player.p = ship.ramp_foot() + Vector2(0, 0.6 * T)
			player.face = -PI * 0.5
	elif bool(o.get("at_bay", false)):
		var bs = lift_station()
		if bs == null:
			bs = bay_station()
		if bs != null:
			player.p = bs.p
			player.face = -PI * 0.5
			if bool(o.get("arrive", false)) and not g.smoke:
				arrive = 0.0
	var args := OS.get_cmdline_user_args()
	var ri := args.find("--bw-room")
	if ri >= 0 and ri + 1 < args.size():
		var rm: Dictionary = first_room(args[ri + 1])
		if not rm.is_empty():
			player.p = (Vector2(rm.rect.position) + Vector2(rm.rect.size) * Vector2(0.5, 0.62)) * T
	var j := args.find("--bw-xy")
	if j >= 0 and j + 2 < args.size():
		player.p = Vector2(float(args[j + 1]), float(args[j + 2])) * T
	var zi := args.find("--bw-zoom")
	if zi >= 0 and zi + 1 < args.size():
		ZOOM = float(args[zi + 1])
	if g.get("companions") != null:
		buddy = Follow.new(g, self)
		add_child(buddy)
	if not g.smoke and arrive < 0.0 and not bool(player.seated) and bool(o.get("at_bay", false)):
		var lc = bank.nearest(player.p)
		if lc != null and lc.front().distance_to(player.p) < 40.0:
			bank.arrive(player, lc)
	if g.home.site < 0:
		pets = HomePets.new(self)
	cam = player.p
	var refund := float(g.home.st().get("refund", 0.0))
	if g.home.site < 0 and refund > 0.0:
		g.home.st().refund = 0.0
		g.notify("Your base now grows round its new hub. ₢%s refunded for rooms it no longer needs." % g.fmt(refund), Color("#7fe6ff"))
	_process(0.0)

## Shader look shared by the three voxel layers; k mixes a colour into the
## palette (0 = the plain palette).
func style(v, col: Color, k: float, lift := 0.0, walls_only := false):
	var th: Dictionary = g.home.theme()
	# v0.153 cosy interiors: a dim ambient leaning to the theme's tone, the
	# light itself from the lamp pools (relight())
	InteriorLight.mood(v.material, "atelier" if g.home.is_hub() else "home")
	var amb: Color = v.material.get_shader_parameter("amb_col")
	v.material.set_shader_parameter("amb_col", amb.lerp(Color(str(th.amb)), 0.35))
	v.material.set_shader_parameter("bands", 14.0)
	v.material.set_shader_parameter("grain", 0.08)
	if k > 0.0:
		v.material.set_shader_parameter("palette", themed_palette(col, k, lift, walls_only))

## v0.153 cosy interiors (src/art/interior_light.gd): every room lit by
## a grid of ceiling pools in a colour that suits it (warm amber where you
## live, paler over the hangar bays, green over hydroponics, orange by the
## reactor), a thin glow in the theme's trim colour along every wall and
## cyan over the holo tables. Painted once for all three voxel layers.
const ROOM_LIGHT := {"cargo": "soft", "hangar_s": "soft", "hangar_m": "soft", "hangar_l": "soft", "hangar_xl": "soft",
	"hydro": "green", "reactor": "sodium", "lifesup": "cyan", "ops": "cyan", "range": "soft"}

func rc_mid(rc: Rect2i) -> Vector2:
	return (Vector2(rc.position) + Vector2(rc.size) * 0.5) * T

func relight(th: Dictionary):
	if tiles.is_empty():
		return
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := -lo
	for q in tiles:
		lo = Vector2i(mini(lo.x, q.x), mini(lo.y, q.y))
		hi = Vector2i(maxi(hi.x, q.x), maxi(hi.y, q.y))
	var rect := Rect2(Vector2(lo) * T - Vector2(4, 4) * T, Vector2(hi - lo + Vector2i.ONE) * T + Vector2(8, 8) * T)
	var lm := InteriorLight.Map.new(rect, 10.0)
	var cols := {"soft": InteriorLight.SOFT, "green": Color(0.6, 1.0, 0.55), "sodium": InteriorLight.SODIUM, "cyan": Color(0.55, 0.9, 1.0)}
	for r in rooms:
		var rr: Rect2i = r.rect
		var col: Color = cols.get(ROOM_LIGHT.get(str(r.key), ""), InteriorLight.WARM)
		if str(r.key) == "museum":
			lm.pool(rc_mid(rr), T * maxf(rr.size.x, rr.size.y) * 0.54, museum.AIR[museum.look][0], museum.AIR[museum.look][1])
			continue
		var nx := maxi(1, roundi(rr.size.x / 5.0))
		var ny := maxi(1, roundi(rr.size.y / 5.0))
		for i in range(nx):
			for j in range(ny):
				var p := (Vector2(rr.position) + Vector2(rr.size) * Vector2((i + 0.5) / nx, (j + 0.5) / ny)) * T
				lm.pool(p, T * 3.0, col, 1.0)
	var trim := Color(str(th.trim))
	if hub:
		trim = trim.lerp(InteriorLight.WARM, 0.7)   # v0.184 warm strips; the holograms stay cyan
	for w in walls + wwalls:
		var wp: Vector2 = w[1]
		var along := Vector2(0, T * 0.5) if str(w[0]).ends_with("side") else Vector2(T * 0.5, 0)
		lm.strip(wp - along, wp + along, T * 0.7, trim, 0.22)
	for hp in holo_tables:
		lm.pool(hp, T * 2.4, InteriorLight.CYAN, 0.6)
	for cl in cosy:
		lm.pool(cl[0], cl[1], cl[2], cl[3])
	lit = lm
	cabin = lm
	if ship != null:
		ship.spill(lm)
		cabin = lm.copy()
		ship.light(cabin)       # over the deck only: the floors, and the live layer once the hull is open
	for v in [vox, wvox, nvox]:
		lm.apply(v.material)
	for v in [fvox, nfvox]:
		cabin.apply(v.material)
	if cut != null:
		cut.light(lm, cabin)

## The voxel palette with a colour multiplied into every swatch.
## lift (v0.175, the white atelier theme) also raises every swatch toward
## the colour itself, so dark plating reads as pale panels.
## walls_only tints just the panels and lifts the metal behind them half as
## far, so lamps, wood, plants and pictures on a wall keep their own colours
## and a recess stays darker than its frame.
const WALL_PANELS := [1, 2, 3, 4]            # white, white2, orange, orange2 (voxlib.MATERIALS)
const WALL_METAL := [5, 6, 7, 8]             # gunmetal and steel
static func themed_palette(col: Color, k: float, lift := 0.0, walls_only := false) -> ImageTexture:
	var img: Image = (load(Voxel.DIR + "palette.png") as Texture2D).get_image()
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var lum: float = maxf(0.05, col.r * 0.3 + col.g * 0.55 + col.b * 0.15)
	var m := Color(col.r / lum, col.g / lum, col.b / lum) * 0.85
	var full := lift
	for i in range(img.get_width() * (1 if walls_only else img.get_height() / 2)):
		var x := i % img.get_width()
		var y := i / img.get_width() * 2             # the shared colours, then each book's (voxlib.py BOOKS)
		if walls_only:
			if not WALL_PANELS.has(x) and not WALL_METAL.has(x):
				continue
			lift = full if WALL_PANELS.has(x) else full * 0.35
		var c := img.get_pixel(x, y)
		var tc := Color(c.r * m.r, c.g * m.g, c.b * m.b, c.a)
		var o := c.lerp(Color(clampf(tc.r, 0, 1), clampf(tc.g, 0, 1), clampf(tc.b, 0, 1), c.a), k)
		if lift > 0.0:
			# keep each swatch's shading, lifted into the theme's pale range
			var l2 := o.r * 0.3 + o.g * 0.55 + o.b * 0.15
			o = Color(col.r, col.g, col.b, o.a) * lerpf(1.0, 0.55 + l2 * 0.9, 1.0 - lift * 0.5)
			o = c.lerp(o, lift)
			o.a = c.a
		img.set_pixel(x, y, o)
	return ImageTexture.create_from_image(img)

## The palette with its timber stained: only the wood swatches change.
const WOODS := [141, 142, 152, 153]          # bark, bark2, wood_warm, wood_warm2
static func timber_palette(col: Color) -> ImageTexture:
	var img: Image = (load(Voxel.DIR + "palette.png") as Texture2D).get_image()
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for x in WOODS:
		var c := img.get_pixel(x, 0)
		var l := c.get_luminance() / 0.45
		img.set_pixel(x, 0, Color(c.lerp(Color(col.r * l, col.g * l, col.b * l), 0.7), c.a))
	return ImageTexture.create_from_image(img)

func slot_of(key: String) -> int:
	return int(ROOM_SLOTS.get(key, 49))

func _exit_tree():
	if g != null and g.get("home") != null:
		g.home.use_site(-1)
	# the floor palette's source layer never joins the tree
	if fvox != null and is_instance_valid(fvox) and fvox.get_parent() == null:
		fvox.free()
		fvox = null
	if nfvox != null and is_instance_valid(nfvox) and nfvox.get_parent() == null:
		nfvox.free()
		nfvox = null

func apply_theme():
	var th: Dictionary = g.home.theme()
	for v in [vox, wvox, fvox, nvox, nfvox]:
		if v == null:
			continue
		for sl in SLOT_COLS:
			v.set_tint(int(sl), Color(str(SLOT_COLS[sl])).lerp(Color(str(th.trim)), 0.2))
		v.set_tint(FLOOR_SLOT, Color(str(th.floor)).lightened(0.25))
		v.set_tint(TRIM_SLOT, Color(str(th.trim)))
		if g.get("personal") != null:
			g.personal.apply_tints(v)

# --------------------------------------------------------------- layout

func tint(slot: int) -> Color:
	return Color(float(slot) / 255.0, 0, 0, 1)

## A room-local point (tiles from the room's north-west floor tile) in world units.
func at(r: Dictionary, fx_: float, fy: float) -> Vector2:
	return (Vector2(r.rect.position) + Vector2(fx_, fy)) * T

func first_room(key: String) -> Dictionary:
	for r in rooms:
		if str(r.key) == key:
			return r
	return {}

## The room a point is in ({} in a doorway or outside).
func room_at(p: Vector2) -> Dictionary:
	var q := Vector2i(floori(p.x / T), floori(p.y / T))
	for r in rooms:
		if (r.rect as Rect2i).has_point(q):
			return r
	return {}

func carve(r: Rect2i, id: int):
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var q := Vector2i(x, y)
			if not tiles.has(q):
				tiles[q] = id

## v0.175 a hub base is one open space (Angus: "mostly connected"): rooms
## in a wing open into each other along the whole shared wall, and the hub
## opens into each wing through a wide arch reaching into its round floor.
## Rooms of different wings, and rooms side by side in the south wing, meet at
## an arch too, so their walls keep their furniture.
func open_arch(q: Vector2i, d: Vector2i, ra: Dictionary, rb: Dictionary):
	var a_core := str(ra.key) == "core"
	var b_core := str(rb.key) == "core"
	var core := a_core or b_core
	if not core and str(ra.key) in ["common", "quarters", "workshop"] and str(rb.key) in ["common", "quarters", "range", "storage"]:
		core = str(rb.key) != "storage" or d.y == 1      # an arch, so both rooms keep their walls
	if Home.one_door(ra.c, rb.c, d) or (d.x == 1 and str(ra.c.get("wing", "")) == "south" and str(ra.key) != "museum"):
		core = true
	if d.x == 1:
		var ex := (q.x + 1) * CW
		var y0 := q.y * CH + (CH / 2 - 2 if core else 1)
		var y1 := q.y * CH + (CH / 2 + 1 if core else CH - 2)
		var x0 := ex - 1 - (2 if a_core else 0)
		var x1 := ex + (2 if b_core else 0)
		carve(Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1), int(ra.id))
	else:
		var ey := (q.y + 1) * CH
		var x0b := q.x * CW + (CW / 2 - 2 if core else 1)
		var x1b := q.x * CW + (CW / 2 + 1 if core else CW - 2)
		var y0b := ey - 1 - (2 if a_core else 0)
		var y1b := ey + (2 if b_core else 0)
		carve(Rect2i(x0b, y0b, x1b - x0b + 1, y1b - y0b + 1), int(ra.id))

## The hub's round floor: the ellipse inside its rect, so the walls step
## round it. Doors meet it at the middle of each side.
func carve_round(r: Rect2i, id: int):
	var c := Vector2(r.position) + Vector2(r.size) * 0.5
	var rad := Vector2(r.size) * 0.5 + Vector2(0.35, 0.35)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var d := (Vector2(x, y) + Vector2(0.5, 0.5) - c) / rad
			if d.length_squared() <= 1.0:
				var q := Vector2i(x, y)
				if not tiles.has(q):
					tiles[q] = id

## How far a tile is from the hub's centre (0 centre, 1 at the wall).
func hub_d(r: Dictionary, q: Vector2i) -> float:
	var rr: Rect2i = r.rect
	var c := Vector2(rr.position) + Vector2(rr.size) * 0.5
	return ((Vector2(q) + Vector2(0.5, 0.5) - c) / (Vector2(rr.size) * 0.5)).length()

func add_prop(nm: String, p: Vector2, slot: int, ang := 0.0, solid := Vector2.ZERO, lift := 0.0, order = null, sc := 1.0):
	if depth != null:
		lift += depth.rise(p)
	props.append([nm, p, ang, slot, lift, p.y if order == null else float(order), sc])
	if solid != Vector2.ZERO:
		solids.append(Rect2(p - solid * 0.5, solid))

## A lift you walk into, its sill at p (lift_car.gd).
func add_lift(p: Vector2):
	solids.append(bank.add(p, depth.rise(p) if depth != null else 0.0).solid())

## One of a location's own pieces (base_look.gd), with its floor and glow.
func add_piece(nm: String, p: Vector2, slot: int):
	add_prop(nm, p, slot, 0.0, BaseLook.FOOT.get(nm, Vector2(16, 14)))
	if BaseLook.GLOW.has(nm):
		var gl: Array = BaseLook.GLOW[nm]
		cosy.append([p, T * float(gl[1]), gl[0], float(gl[2])])

## A corner to sit in: two armchairs either side of a lit side table, facing
## each other, or both facing north from a south wall.
func seat_pair(r: Dictionary, x: float, y: float, north := false):
	var rs := int(r.slot)
	add_piece("vx_at_side", at(r, x, y), rs)
	for sd in [-1.0, 1.0]:
		add_piece("vx_at_chair_n" if north else ("vx_at_chair_e" if sd < 0.0 else "vx_at_chair_w"), at(r, x + sd * 0.86, y), rs)

## The loose pieces this base's location puts in a hub room.
func dress(r: Dictionary):
	for q in BaseLook.pieces(look, str(r.key)):
		var x := float(q[1])
		var p := at(r, x if x >= 0.0 else float((r.rect as Rect2i).size.x) + x, float(q[2]))
		add_piece(str(q[0]), p, int(r.slot))
		if str(q[0]) == CardTable.TABLE:
			add_station(CardTable.KEY, p + Vector2(0, 1.1 * T), r, CardTable.PROMPT)

func add_station(kind: String, p: Vector2, r: Dictionary, label: String, i := 0):
	stations.append({"kind": kind, "p": p, "room": int(r.get("id", -1)), "label": label, "i": i})

## The prompt at a station: gun bays and suit pods say what they'd do.
func station_label(s: Dictionary) -> String:
	var aboard := bool(s.get("aboard", false))      # your ship's own (ship_layout.gd near())
	match str(s.kind):
		"gun_bay":
			return Armoury.bay_prompt(g, "ship" if aboard else "base", int(s.i))
		"pod":
			return Armoury.pod_prompt(g, int(s.i))
	if s.has("label"):
		return str(s.label)
	if str(s.get("what", "")) == "galley":
		return "Galley: cook a meal"
	return str({"seat": "Take the pilot seat", "bench": "Crafting bench", "cargo": "Cargo hold and crates", "storage": "Ship storage",
		"bunk": "Rest in the bunk", "cards": CardTable.PROMPT, "med_bed": "Med bay: heal up"}.get(str(s.kind), ""))

func build():
	if g.get("loadout") != null:
		g.loadout.restock()        # the base armoury tops up your magazines
	var keys: Array = Home.MODULES.keys()
	for c in g.home.cells():
		var key := str(c.key)
		var r := {"id": int(c.id), "key": key, "c": c, "idx": keys.find(key), "slot": slot_of(key), "statics": [],
			"rect": Home.room_rect_tiles(c), "name": g.home.name_of(key)}
		if key == "corridor":
			var cx := int(c.x) * CW + CW / 2 - 1
			var cy := int(c.y) * CH + CH / 2 - 1
			r.rect = Rect2i(cx, cy, 3, 3)
		rooms.append(r)
		room_by_id[int(c.id)] = r
	# floors: rooms first (they own their tiles), then doors and corridor arms
	for r in rooms:
		if hub and str(r.key) == "core":
			carve_round(r.rect, int(r.id))
		else:
			carve(r.rect, int(r.id))
	for l in g.home.links():
		var q: Vector2i = l.q
		var d: Vector2i = l.d
		var ra: Dictionary = room_by_id[int(l.a)]
		var rb: Dictionary = room_by_id[int(l.b)]
		if hub:
			open_arch(q, d, ra, rb)
			continue
		if d.x == 1:
			var ex := (q.x + 1) * CW
			var y0 := q.y * CH + CH / 2 - 1
			var x0 := ex - 1
			var x1 := ex
			if str(ra.key) == "corridor":
				x0 = q.x * CW + CW / 2 + 2
			if str(rb.key) == "corridor":
				x1 = (q.x + 1) * CW + CW / 2 - 2
			carve(Rect2i(x0, y0, x1 - x0 + 1, 3), int(ra.id))
		else:
			var ey := (q.y + 1) * CH
			var xx := q.x * CW + CW / 2 - 1
			var y0b := ey - 1
			var y1b := ey
			if str(ra.key) == "corridor":
				y0b = q.y * CH + CH / 2 + 2
			if str(rb.key) == "corridor":
				y1b = (q.y + 1) * CH + CH / 2 - 2
			carve(Rect2i(xx, y0b, 3, y1b - y0b + 1), int(ra.id))
	# bounds of everything walkable
	var first := true
	for q in tiles:
		var rr := Rect2(Vector2(q) * T, Vector2(T, T))
		bounds_w = rr if first else bounds_w.merge(rr)
		first = false
	find_shafts()
	depth = DeckDepth.new(self)
	depth.plan_base()
	# floors (baked per room) and walls round every edge
	for q in tiles:
		var r: Dictionary = room_by_id[int(tiles[q])]
		floor_tile(r, q)
	for q in tiles:
		var c := (Vector2(q) + Vector2(0.5, 0.5)) * T
		if not tiles.has(q + Vector2i(0, -1)):
			# the outer wall has windows onto space; inner walls are lower
			var inner := tiles.has(q + Vector2i(0, -3)) or tiles.has(q + Vector2i(0, -2))
			var nm := "vx_bw_wall" if inner else ("vx_int_wall_back_window" if posmod(q.x, 4) == 1 else Vary.tile("vx_int_wall_back", q.x, q.y, 23))
			if not (room_by_id[int(tiles[q])].rect as Rect2i).has_point(q):
				nm = "vx_bw_low"               # doorways and corridor arms stay low
			add_wall(q, nm, c + Vector2(0, -T * 0.5 - (2.5 if inner else 4.5)), c.y - T * 0.5 - 2.0)
		if not tiles.has(q + Vector2i(0, 1)):
			add_wall(q, "vx_bw_low", c + Vector2(0, T * 0.5 + 4.0), c.y + T * 0.5 + 2.0)
		for sd in [-1, 1]:
			if not tiles.has(q + Vector2i(sd, 0)):
				add_wall(q, "vx_bw_side", c + Vector2(sd * (T * 0.5 + 4.0), 0), c.y, PI if sd > 0 else 0.0)
	var berth: Dictionary = g.home.berths()
	for r in rooms:
		build_room(r, berth)
		lamps.append((Vector2(r.rect.position) + Vector2(r.rect.size) * 0.5) * T)
	if hub:
		build_gallery()
	depth.dress_base()
	depth.bake_shadows()

## v0.184 the warm pass: a hub's south wing (where you live) is natural
## wood, walls and floors, on their own untinted layers (the theme's white
## would bleach the wood); the rest keeps its white panels.
func wood_room(r: Dictionary) -> bool:
	if not hub:
		return false
	if str(r.key) == "museum":
		return true
	var w: Array = g.home.theme().get("wood", [])
	return w.has(str(Home.WING_OF.get(str(r.key), "")))

## The museum's hall, made when first asked for: its floor and walls come before the room.
func hall(r: Dictionary):
	if museum == null:
		museum = Museum.new(self, r)
	return museum

## One wall piece on the tile q (art/voxel/pipeline/walls.py): timber in a
## wood room, else the theme's panels, which differ from tile to tile.
const WOOD_WALL := {"vx_bw_wall": "vx_at_wall_wood", "vx_bw_low": "vx_at_wall_wood_low", "vx_bw_side": "vx_at_wall_wood_low_side",
	"vx_int_wall_back_window": "vx_at_wall_wood_window"}
func add_wall(q: Vector2i, nm: String, p: Vector2, order: float, ang := 0.0):
	if str(room_by_id[int(tiles[q])].key) == "museum":
		wwalls.append([hall(room_by_id[int(tiles[q])]).nm("low" if nm == "vx_bw_low" else ("side" if nm == "vx_bw_side" else ("wall_pic" if posmod(q.x, 4) == 1 else "wall"))), p, order, ang])
		return
	if wood_room(room_by_id[int(tiles[q])]):
		wwalls.append([Vary.tile(str(WOOD_WALL.get(nm, "vx_at_wall_wood")), q.x, q.y, 31), p, order, ang])
		return
	var ribbed := nm == "vx_bw_wall" and posmod(q.x, 4) % 2 == 1      # the ribs and planters stand on these tiles
	nm = BaseLook.wall(look, nm)
	if not ribbed:
		nm = Vary.tile(nm, q.x, q.y, 37)
	walls.append([nm, p, order, ang])

## v0.177 the gallery's shared fittings: the hangar terminal just east of
## the hub's north arch, the gantry rail along the north wall, and the
## animations queued for it (new bays, ships moved along the row).
## v0.179 the ship you fly, standing in its gallery bay as a walkable deck
## (ship_layout.gd, as in the station hangars): its stern lined up with the
## stern of the true-scale hull, the ramp down at the south of the bay.
func build_deck(r: Dictionary, hi: int, cpos: Vector2):
	var hd: Dictionary = g.db.hull(hi)
	var key := str(hd.key)
	var dims := Vector2(72, 40)
	var s = vox.sprite("vx_ship_" + key)
	if s != null:
		dims = Voxel.dims(s)
	var cls := str(hd.get("cls", "M"))
	var sz := ShipLayout.size_for(dims, cls, hd)
	var len_t := dims.x * V * ShipLayout.hull_k(cls, key) / T
	var c := cpos + Vector2(0, ShipLayout.hull_ahead(key, len_t, sz.y) * T)
	ship = ShipLayout.new(key, c, dims, hd)
	ship.build(self, hold_fill())
	ship_room = int(r.id)

## Where a gallery ship stands in its bay: nose north, its stern a few
## strides in from the bay's south side, so you meet it walking in.
func gallery_spot(r: Dictionary, hi: int) -> Vector2:
	var rc: Rect2i = r.rect
	var dims := Vector2(72, 40)
	var s = vox.sprite("vx_ship_" + str(g.db.hull(hi).key))
	if s != null:
		dims = Voxel.dims(s)
	var fit := minf((rc.size.x - 1.0) * T / (dims.y * V), (rc.size.y - 2.5) * T / (dims.x * V))
	var half := dims.x * V * minf(ShipLayout.hull_k(str(g.db.hull(hi).get("cls", "M")), str(g.db.hull(hi).key)), fit) * 0.5
	var c := at(r, float(rc.size.x) * 0.5, float(rc.size.y) * 0.5)
	c.y = maxf(c.y, float(rc.end.y - 3) * T - half)
	return c

func hold_fill() -> float:
	if g.get("ship") == null:
		return 0.0
	var cap := float(g.ship.st.get("cap", 0))
	return clampf(float(g.total(g.S.cargo)) / cap, 0.0, 1.0) if cap > 0.0 else 0.0

## Aboard: on the deck or in the pilot seat (the walls in front fade).
func in_ship() -> bool:
	if ship == null or arrive >= 0.0 or launch >= 0.0:
		return false
	return bool(player.seated) or ship.floor_z(player.p) > ShipLayout.DECK_Z * 0.5

## v0.191 whole ships until you walk aboard (hull_cut.gd): the ship you fly
## stands whole in its bay and opens to its deck as you come up to it.
func step_cut(dt: float):
	if cut == null:
		return
	var b = deck_bay()
	if b == null or ship == null:
		cut.model = ""
		cut.step(dt, false)
		return
	var bp := gallery_p(b)
	if cut.model != str(b.model) or cut.p != bp or cut.deck.position != ship.o:
		cut.skin = g.vworld.fit.parts._skin if int(b.hull) == int(g.S.hull_id) and g.get("vworld") != null else null
		cut.set_hull(str(b.model), bp, float(b.get("ang", 0.0)), float(b.scale), 4.0, Voxel.engines(tint(int(b.slot)), Voxel.ENGINES_IDLE), ship, float(bp.y))
	if ship.way != null:
		var people: Array = [player.p]
		if mates != null:
			people.append_array(mates.folk.map(func(m): return m.p))
		ship.way.step(dt, [] if bool(player.seated) else [player.p], people, true, g.smoke, g.audio.ship.ramp.bind(ship.maker), func(snd, db): g.audio.play(snd, Vector2.ZERO, db))
		ship.moves.still = bool(g.settings.get("motion", false))
		ship.moves.step(dt, people, false, g.smoke, func(snd, db): g.audio.play(snd, Vector2.ZERO, db))
	cut.step(dt, arrive < 0.0 and launch < 0.0 and lift_k() <= 0.0 and (in_ship() or cut.near(player.p) or (ship.way != null and ship.way.busy())))

## The gallery bay that holds your walkable deck.
func deck_bay():
	for b in bays:
		if bool(b.get("deck", false)):
			return b
	return null

## How high the floor is under a point (the ship's deck and ramp).
func floor_z(p: Vector2) -> float:
	var z: float = ship.floor_z(p) if ship != null and arrive < 0.0 and launch < 0.0 else 0.0
	return z if z > 0.0 else depth.rise(p)

## The hulls in their bays, for their shadows: [centre, half size, height].
func hull_shades() -> Array:
	var out: Array = []
	for b in bays:
		var s = vox.sprite(str(b.model))
		if s == null or bool(b.get("below", false)) or (bool(b.get("deck", false)) and cut != null and not cut.whole() and lift_k() <= 0.0):
			continue
		var h := Voxel.dims(s) * V * float(b.scale) * 0.5
		var up := lift_k() * LIFT_H if int(b.hull) == int(g.S.hull_id) else 0.0
		out.append([gallery_p(b) if hub else b.p, Vector2(h.y, h.x) if hub else h, up + (gallery_up(b) if hub else 0.0)])
	return out

func build_gallery():
	var bays_r: Array = rooms.filter(func(rr): return str(rr.get("c", {}).get("wing", "")) == "north")
	if bays_r.is_empty():
		return
	var tp := Vector2(8.6, -2.3) * T
	var near_r: Dictionary = room_at(tp + Vector2(0, T))
	if not near_r.is_empty():
		add_prop("vx_int_terminal", tp, TRIM_SLOT, 0.0, Vector2(12, 10))
		add_station("hterm", tp + Vector2(0, 0.9 * T), near_r, "Hangar terminal: fly, move or hide your ships")
	var x0 := INF
	var x1 := -INF
	var y0 := INF
	for rr in bays_r:
		var rc: Rect2i = rr.rect
		x0 = minf(x0, float(rc.position.x) * T)
		x1 = maxf(x1, float(rc.end.x) * T)
		y0 = minf(y0, float(rc.position.y) * T)
	gantry = Vector3(x0 + T, x1 - T, y0 + T * 0.6)
	trolley_x = (x0 + x1) * 0.5
	# a reorder or hide from the terminal: ships glide from where they were
	var glide: Dictionary = opts.get("glide", {})
	for b in bays:
		if glide.has(int(b.hull)) and (glide[int(b.hull)] as Vector2).distance_to(b.p) > 4.0:
			b["from"] = glide[int(b.hull)]
			b["gk"] = 0.0
	opts.erase("glide")
	# bays built for ships you've bought since you were last here
	for hi in g.home.take_new():
		for b in bays:
			if int(b.hull) == int(hi) and not g.smoke:
				b["bk"] = 0.0

## Before a terminal change: remember where every ship stands, so the
## rebuilt gallery can glide them to their new bays.
func before_change():
	if not opts.has("glide"):
		var gl := {}
		for b in bays:
			gl[int(b.hull)] = b.p
		opts["glide"] = gl
	return opts.glide

## Gallery animations: gliding ships, bays being built, the trolley.
func step_gallery(dt: float):
	var want := trolley_x
	var carry := false
	for b in bays:
		if b.has("gk"):
			b.gk = minf(1.0, float(b.gk) + dt / GLIDE_T)
			want = gallery_p(b).x
			carry = true
			if float(b.gk) >= 1.0:
				b.erase("gk")
				b.erase("from")
		if b.has("bk"):
			b.bk = minf(1.0, float(b.bk) + dt / BUILD_T)
			want = b.p.x
			if rng.randf() < dt * 14.0:
				var r: Dictionary = room_by_id.get(int(b.room), {})
				if not r.is_empty():
					var rc: Rect2i = r.rect
					var e := Vector2(rc.position.x if rng.randf() < 0.5 else rc.end.x, rng.randf_range(rc.position.y, rc.end.y)) * T
					sparks.append({"p": e, "t": 0.4})
			if float(b.bk) >= 1.0:
				b.erase("bk")
				g.audio.play("upgrade", Vector2.ZERO)
	if not in_range():
		for sp in sparks:
			sp.t = float(sp.t) - dt
		sparks = sparks.filter(func(sp): return float(sp.t) > 0.0)
	if gantry != Vector3.ZERO:
		if want == trolley_x:
			want = lerpf(gantry.x, gantry.y, 0.5 + 0.5 * sin(t * 0.07))
		# the trolley carries a gliding ship, else it potters along the rail
		trolley_x = clampf(want, gantry.x, gantry.y) if carry else move_toward(trolley_x, clampf(want, gantry.x, gantry.y), dt * 140.0)

## Where a bay's ship is drawn now: gliding along the row on the gantry.
func gallery_p(b: Dictionary) -> Vector2:
	if not b.has("gk"):
		return b.p
	var k := float(b.gk)
	var e := k * k * (3.0 - 2.0 * k)
	return (b.from as Vector2).lerp(b.p, e)

## How high a gallery ship hangs: lifted on the gantry while it glides,
## lowered into its new bay while the bay is built.
func gallery_up(b: Dictionary) -> float:
	if b.has("gk"):
		return sin(float(b.gk) * PI) * 46.0
	if b.has("bk"):
		var k := clampf((float(b.bk) - 0.4) / 0.6, 0.0, 1.0)
		return (1.0 - k) * 120.0
	return 0.0

## v0.175 the hub: the holo mission table in the middle (E: the Contracts
## board), the base planner and the galaxy map at consoles either side of
## the north door, seats and plants round the ring.
func build_hub(r: Dictionary, berth: Dictionary):
	var rs := int(r.slot)
	var c := at(r, 5.0, 3.9)
	hub_holo = c
	# v0.178 the atelier furniture (art/voxel/pipeline/atelier.py)
	add_prop("vx_at_holo_table", c, rs, 0.0, Vector2(84, 76))
	holo_tables.append(c)
	add_station("ops", c + Vector2(0, 1.9 * T), r, "Holo table: missions (Contracts board)")
	add_prop("vx_at_console", at(r, 1.9, 0.9), rs, 0.0, Vector2(30, 16))
	add_station("planner", at(r, 1.9, 1.8), r, "Base planner: rooms, style, theme")
	add_prop("vx_at_console", at(r, 8.1, 0.9), rs, 0.0, Vector2(30, 16))
	add_station("map", at(r, 8.1, 1.8), r, "Galaxy map")
	dress(r)
	if not berth.values().has(int(g.S.hull_id)):
		# the ship you fly has no bay big enough: it waits on the pad below
		add_lift(at(r, 7.6, 5.4) + Vector2(0, 10))
		add_station("lift", at(r, 7.6, 6.6), r, "Lift down to the landing pad")
	# the galaxy over the table: every system on a disc, the open lanes
	holo_stars.clear()
	holo_lanes.clear()
	var lo := Vector2(INF, INF)
	var hi := -lo
	for sy in g.db.systems:
		lo = lo.min(sy.pos)
		hi = hi.max(sy.pos)
	var mid := (lo + hi) * 0.5
	var span := maxf(1.0, maxf(hi.x - lo.x, hi.y - lo.y) * 0.5)
	for i in range(g.db.systems.size()):
		holo_stars.append([(Vector2(g.db.systems[i].pos) - mid) / span, i])
	for l in g.db.routes:
		if not bool(l.get("hidden", false)):
			holo_lanes.append([int(l.ia), int(l.ib)])

## v0.180 base revamp stage 4, laid out again as a collection: the hall of
## armour. The bosses' guns hang on the lit board in the middle of the back
## wall with the gun walls either side, their armour stands in front in the
## middle of the runner, ordinary suits either side of it. Only what you own
## shows, and it closes up round what is there (lay_armoury), so the hall is
## never half empty. More walls and pods are fitted at the console or from
## the planner.
const ARM_WALL_X := [8.0, 13.3, 2.1, 20.1]       # columns 15 to 18 are the cargo bay's doorway
const ARM_BOARD_X := [10.55, 13.5, 7.6, 20.1]     # each board after the first takes a wall's place
const ARM_MID := 11.0
const HEAD_AT := [Vector2(4.7, 5.0), Vector2(17.4, 5.3), Vector2(1.8, 3.9), Vector2(20.3, 5.3), Vector2(6.0, 7.0), Vector2(13.6, 7.0), Vector2(20.7, 7.1)]
var head_spots: Array = []      # [pos, order, giants.gd head]
func build_hall(r: Dictionary):
	arm_room = r
	arm_sig = 0
	lay_armoury()
	var hp := at(r, 18.0, 3.1)
	holo_plinths.append(hp)
	solids.append(Rect2(hp - Vector2(10, 8), Vector2(20, 16)))
	add_station("armoury", hp + Vector2(0, 18), r, "Armoury console: every gun and suit you own")

## Put every gun and suit you keep here in its place. Runs again whenever
## one comes or goes (step_armoury).
func lay_armoury():
	var r: Dictionary = arm_room
	for s in arm_solids:
		solids.erase(s)
	arm_solids = []
	stations = stations.filter(func(s): return not (int(s.room) == int(r.id) and str(s.kind) in ["gun_bay", "pod", "giant_head"]))
	arm_walls = []
	arm_boards = []
	arm_art = null
	stand_spots = []
	var walls: int = g.home.arm_count("wall")
	var pods: int = g.home.arm_count("pod")
	if not hub:
		walls = ARM_WALL_X.size()
		pods = 8
	var got: Dictionary = Armoury.arrange(g.home.guns(), walls)
	var free: Array = ARM_WALL_X.slice(0, walls)
	for k in range(got.boards.size()):
		var bp := at(r, ARM_BOARD_X[k], 0.6)
		if k > 0:
			free.erase([13.3, 8.0, 20.1][k - 1])
		if k == 0:
			arm_keep = Rect2(bp - Vector2(35, 14), Vector2(70, 30))
		if got.boards[k].is_empty():
			arm_art = Vector2(bp.x, at(r, 0.0, 0.05).y)      # no boss's gun yet: a painting hangs there
			continue
		arm_boards.append([bp, bp.y, got.boards[k]])
		arm_solids.append(Rect2(bp - Vector2(35, 6), Vector2(70, 12)))
		# left to right along the board; the two on top answer from its ends
		var row: Array = [[], [0], [0, 1], [1, 0, 2], [0, 2, 3, 1]][got.boards[k].size()]
		for b in range(row.size()):
			add_station("gun_bay", bp + Vector2((float(b) - float(row.size() - 1) * 0.5) * 15.0, 26), r, "Gun", int(got.boards[k][row[b]]))
	for w in range(got.walls.size()):
		var wp := at(r, free[w], 0.6)
		var list: Array = got.walls[w]
		arm_walls.append([wp, wp.y, list])
		arm_solids.append(Rect2(wp - Vector2(25, 5), Vector2(50, 10)))
		for k in range(list.size()):
			add_station("gun_bay", Armoury.bay_pos(wp, k, list.size()) + Vector2(0, 22), r, "Gun bay", int(list[k]))
		if list.size() < Armoury.BAYS:
			add_station("gun_bay", wp + Vector2(Armoury.HANG_X * V if list.size() > 0 else 0.0, 25), r, "Gun bay", g.home.guns().size())
	# the giant beasts you killed, each a toy figure on a stand of its own (giants.gd)
	head_spots = []
	var heads: Array = g.giants.heads()
	for k in range(mini(heads.size(), HEAD_AT.size())):
		var wp := at(r, HEAD_AT[k].x, HEAD_AT[k].y)
		head_spots.append([wp, wp.y, heads[k]])
		arm_solids.append(Rect2(wp - Vector2(28, 19), Vector2(56, 38)))
		add_station("giant_head", wp + Vector2(0, 24), r, "%s: %s" % [str(heads[k].name), g.giants.about(heads[k])], k)
	# suits: from the middle out, the bosses' first
	var show: Array = Armoury.stands(g, pods)
	var gap := clampf(19.0 / maxf(1.0, float(show.size() - 1)), 1.45, 2.0)
	var xs: Array = []
	for k in range(show.size()):
		xs.append(ARM_MID + (float(k) - float(show.size() - 1) * 0.5) * gap)
	xs.sort_custom(func(a, b): return absf(a - ARM_MID) < absf(b - ARM_MID) - 0.01 or (absf(absf(a - ARM_MID) - absf(b - ARM_MID)) <= 0.01 and a < b))
	var plain := 0
	for k in range(show.size()):
		var e: Dictionary = show[k]
		var sp := at(r, xs[k], 5.2 if e.rare else 4.8)
		stand_spots.append([sp, sp.y, e])
		add_station("pod", sp + Vector2(0, 22 if e.rare else 19), r, "Suit pod", int(e.i))
		arm_solids.append(Rect2(sp - (Vector2(15, 12) if e.rare else Vector2(11, 9)), Vector2(30, 24) if e.rare else Vector2(22, 18)))
		plain += 0 if e.rare else 1
	# where the next suit goes: what you have on comes off there
	if plain < pods:
		var list: Array = Armoury.suits(g)
		var gapi := list.find({})
		add_station("pod", at(r, ARM_MID + float(show.size() + 1) * 0.5 * gap, 5.6), r, "Suit pod", gapi if gapi >= 0 else list.size())
	solids.append_array(arm_solids)
	if depth != null:
		depth.stand_shadows()

## A gun or suit came or went: close the hall up round what is left.
func step_armoury():
	if arm_room.is_empty():
		return
	var sig: int = Armoury.signature(g)
	if sig != arm_sig:
		if arm_sig != 0:
			lay_armoury()
			near = null
		arm_sig = sig

func build_armoury(r: Dictionary):
	var rs := int(r.slot)
	build_hall(r)
	# a fish tank between the west gun walls, an olive tree in the far
	# corner; columns 15 to 18 stay clear for the ways to the cargo bay
	# (north) and the common room (south)
	add_tank(at(r, 4.65, 0.55), r)
	dress(r)
	# a sofa against the south wall: sit and look over the hall
	add_prop("vx_at_sofa_n", at(r, 9.25, 7.2), rs, 0.0, Vector2(70, 24))
	add_piece("vx_at_side", at(r, 7.45, 7.3), rs)
	cosy.append([at(r, 11.0, 1.2), T * 3.0, Color(1.0, 0.42, 0.38), 0.45])

## The fish tank (fish_tank.gd), its back to a north wall: one to a base.
func add_tank(p: Vector2, r: Dictionary):
	tank = FishTank.new(self, p)
	add_prop("vx_ft_tank", p, FishTank.SLOT_WOOD, 0.0, FishTank.SIZE)
	add_station("tank", p + Vector2(0, FishTank.SIZE.y * 0.5 + 13.0), r, "Fish tank: feed, stock and restyle")
	tank_glow = [p + Vector2(0, 10), T * 2.2, tank.colour("water"), 0.55]
	cosy.append(tank_glow)

## What the camera leans in to while its panel is open, or null.
func _leaning_at():
	if modal is FishTank.TankPanel:
		return tank.p
	if modal is PetPanel.PetPanel and pets.beds.has(modal.sort):
		return pets.beds[modal.sort].p
	if modal is RecordPlayer.Shelf:
		var l := players.duplicate()
		l.sort_custom(func(a, b): return a.p.distance_squared_to(player.p) < b.p.distance_squared_to(player.p))
		return l[0].p if not l.is_empty() and l[0].p.distance_to(player.p) < 90.0 else null      # not from the base menu, rooms away
	return null

## A record player (record_player.gd): it faces south.
func add_player(p: Vector2, r: Dictionary):
	players.append(RecordPlayer.new(self, p))
	add_prop(RecordPlayer.model(g.discs.mine().size()), p, int(r.slot), 0.0, RecordPlayer.SIZE)
	add_station("records", p + Vector2(0, RecordPlayer.SIZE.y * 0.5 + 12.0), r, "Record player: choose what plays at home")

## The water changed colour, and so does the light it throws on the room.
func tank_lit():
	tank_glow[2] = tank.colour("water")
	relight(g.home.theme())
	baked_scale = Vector2.ZERO

## v0.181 base revamp stage 5: a hub base's workshop. The upgrade bay's
## terrace has ship parts out for service (repairs, fitting stored gear);
## the workbench is the crafting bench; amber work lights. Paint and
## hull mods moved next door to the paint bay (build_paint).
func build_workshop(r: Dictionary):
	var rs := int(r.slot)
	var pc := at(r, 8.0, 3.8)
	service_bay(pc, rs)
	add_station("workshop", at(r, 8.0, 6.3), r, "Ship editor: parts, guns, mods, repairs")
	craft_bench(at(r, 12.4, 1.1), r)           # clear of the bays' doorways, columns 3 to 6 and 15 to 18
	add_prop("vx_at_tool_cart", at(r, 19.9, 2.4), rs, 0.0, Vector2(28, 16))
	suit_bench(at(r, 18.4, 4.3), r)
	dress(r)
	add_prop("vx_int_rack", at(r, 20.0, 0.6), rs, 0.0, Vector2(26, 12))
	seat_pair(r, 13.4, 7.2, true)      # a break from the bench, out of the way
	npcs.append({"p": at(r, 13.0, 3.6), "bot": "smith", "busy": true, "face": PI, "t": 1.5})
	cosy.append([at(r, 12.5, 1.4), T * 2.6, InteriorLight.WARM, 0.9])

## The crafting bench: two robot arms build what you queue (craft_bench.gd).
func craft_bench(p: Vector2, r: Dictionary):
	add_prop("vx_wb_bench", p, int(r.slot), 0.0, CraftBench.SOLID)
	bench = CraftBench.new(g, p, int(r.slot))
	add_station("craft", p + Vector2(0, 36), r, "Crafting bench: ship mods, parts, missiles, hunter's gear")

## The armour bench: a suit on its stand, where what you own is raised to
## Mk III (armour_bench.gd).
func suit_bench(p: Vector2, r: Dictionary):
	add_prop("vx_arm_pod", p, int(r.slot), 0.0, Vector2(26, 16))
	add_station("suitbench", p + Vector2(0, 20), r, "Armour bench: upgrade your armour")
	cosy.append([p, T * 1.6, InteriorLight.WARM, 0.5])

## The ship editor: a projector with your ships over it one after
## another (holo_ship.gd Hologram), an engine and a reactor out on
## stands either side.
func service_bay(c: Vector2, slot: int):
	add_prop("vx_at_projector", c, slot, 0.0, Vector2(102, 44))
	editor_at = c
	for q in [[-76.0, "vx_sh_part_engine"], [76.0, "vx_sh_part_reactor"]]:
		var p := c + Vector2(q[0], 4)
		add_prop("vx_sh_stand", p, slot, 0.0, Vector2(28, 18))
		add_prop(q[1], p, slot, 0.0, Vector2.ZERO, 7.0, p.y + 1.0)
	cosy.append([c, T * 3.0, InteriorLight.WARM, 0.8])

## v0.181 the paint bay: a spray booth with your ship's hologram
## between two paint robots, the paint shelves, the bay's console.
func build_paint(r: Dictionary):
	var rs := int(r.slot)
	var c := at(r, 5.0, 3.7)
	add_prop("vx_int_platform", c, rs, 0.0, Vector2.ZERO, 0.0, -9000.0 + c.y, 1.0)
	solids.append(Rect2(c - Vector2(38, 22), Vector2(76, 44)))
	var aw := at(r, 2.0, 5.6)
	var ae := at(r, 8.0, 5.6)
	add_prop("vx_at_paint_arm_e", aw, rs, 0.0, Vector2(24, 20))
	add_prop("vx_at_paint_arm_w", ae, rs, 0.0, Vector2(24, 20))
	paint_spot.append([c, aw + Vector2(18, -10), ae + Vector2(-18, -10)])
	coat(PAINT_SLOT, int(g.S.hull_id))
	add_prop("vx_at_paint_rack", at(r, 8.3, 0.55), rs, 0.0, Vector2(60, 14))
	add_prop("vx_at_console", at(r, 2.2, 0.9), rs, 0.0, Vector2(30, 16))
	add_station("paint", at(r, 2.2, 1.8), r, "Paint bay: repaint your ship")
	add_prop("vx_at_tool_cart", at(r, 8.2, 6.8), rs, 0.0, Vector2(28, 16))
	add_prop("vx_at_ship_case", at(r, 0.6, 0.4), rs, 0.0, Vector2(22, 14))      # v0.184
	cosy.append([c, T * 2.4, Color(1.0, 0.6, 0.75), 0.5])

## v0.182 base revamp stage 6: the quarters' expansions in a hub base.
## Each south room keeps the way through clear (room-local columns 3 to 6)
## and its four corner decor spots.
## Galley and garden: four planter beds you pick food packs from, a herb
## counter that is a second galley, two chairs in the green.
func build_garden(r: Dictionary):
	var rs := int(r.slot)
	var beds: Array = BaseLook.pieces(look, "beds")
	for i in range(4):
		var pp := at(r, [1.5, 1.5, 8.5, 8.5][i], [1.3, 3.5, 1.3, 3.5][i])      # clear of the ways through at the sides
		add_piece(str(beds[i]), pp, rs)
		add_station("hydro", pp + Vector2(0, 22), r, "Garden: pick food packs")
	add_prop("vx_int_counter", at(r, 1.6, 6.6), rs, 0.0, Vector2(52, 16))
	add_station("galley", at(r, 1.6, 5.8), r, "Galley: cook meals from your greens")
	add_prop("vx_at_planter", at(r, 1.9, 0.4), rs, 0.0, Vector2(48, 12))      # v0.184
	seat_pair(r, 8.45, 6.3)
	npcs.append({"p": at(r, 7.35, 3.0), "bot": "grower", "busy": true, "face": 0.0, "t": 0.5})

## Lounge and trophies: the trophy pedestals down the west wall under a
## banner. To the east the seats are drawn up round the fire: a sofa facing
## it, an armchair and a lit side table at the end, music along the sofa's back.
func build_lounge(r: Dictionary):
	var rs := int(r.slot)
	add_prop("vx_int_banner", at(r, 1.2, 0.2), rs, 0.0, Vector2.ZERO, 14.0)
	var k := 0
	for yy in [1.4, 3.1, 4.8, 6.5]:
		var pp := at(r, 1.2, yy)
		trophy_spots.append({"room": int(r.id), "p": pp, "i": k})
		solids.append(Rect2(pp - Vector2(9, 7), Vector2(18, 14)))
		add_station("trophy", pp + Vector2(16, 6), r, "Trophy", k)
		cosy.append([pp, T * 1.2, InteriorLight.WARM, 0.5])
		k += 1
	add_prop("vx_at_hearth", at(r, 7.9, 0.7), rs, 0.0, Vector2(48, 20))
	cosy.append([at(r, 7.9, 1.1), T * 2.6, Color(1.0, 0.55, 0.25), 1.0])
	add_prop("vx_at_rug", at(r, 7.9, 3.4), FLOOR_SLOT, 0.0, Vector2.ZERO, 0.0, -9000.0 + at(r, 7.9, 3.4).y)
	add_prop("vx_at_coffee", at(r, 7.7, 3.2), rs, 0.0, Vector2(32, 18))
	add_prop("vx_at_chair_w", at(r, 9.4, 3.1), rs, 0.0, Vector2(24, 22))
	add_piece("vx_at_side", at(r, 9.5, 2.1), rs)
	add_prop("vx_at_sofa_n", at(r, 7.7, 5.15), rs, 0.0, Vector2(70, 24))
	add_player(at(r, 7.7, 5.94), r)
	dress(r)
	cosy.append([at(r, 8.6, 3.0), T * 2.4, InteriorLight.WARM, 0.9])

## Crew deck: the hire desk with its keeper, crew bunks, a table they eat at.
func build_crew(r: Dictionary):
	var rs := int(r.slot)
	add_prop("vx_int_counter", at(r, 1.8, 1.3), rs, 0.0, Vector2(52, 16))
	npcs.append({"p": at(r, 1.8, 0.6), "bot": "clerk", "busy": true, "face": PI * 0.5, "t": 0.0})
	add_station("hire", at(r, 1.8, 2.3), r, "Hire hall: crew, haulers and drones")
	for bx in [0.7, 2.2]:
		add_prop("vx_int_bunk", at(r, bx, 5.6), rs, 0.0, Vector2(22, 46), 0.0, at(r, bx, 5.6).y + 20.0)
	dress(r)
	npcs.append({"p": at(r, 7.0, 6.0), "bot": "dome", "face": 0.0, "t": 2.0})
	npcs.append({"p": at(r, 8.1, 6.0), "bot": "porter", "face": PI, "t": 3.0})
	add_prop("vx_at_bookshelf", at(r, 8.0, 0.4), rs, 0.0, Vector2(48, 12))      # v0.184
	cosy.append([at(r, 8.0, 4.0), T * 2.4, InteriorLight.WARM, 0.9])
	cosy.append([at(r, 1.8, 1.3), T * 1.6, InteriorLight.WARM, 0.6])

## v0.190 the cargo bay at the west end of the hangar row: its floor grid
## (floor_tile), the crates on it and the drones (cargo_scene.gd), the
## cargo control console by the open east side, a drone pad and racks.
func build_cargo(r: Dictionary):
	var ct: Vector2 = CargoScene.console_tile()
	add_prop("vx_cb_console", at(r, ct.x, ct.y), 0, 0.0, Vector2(18, 10))
	add_station("cargo", at(r, ct.x, ct.y + 1.0), r, "Cargo control: move cargo between your ship, this bay and your station storage")
	add_prop("vx_int_rack", at(r, 20.8, 16.6), FLOOR_SLOT, 0.0, Vector2(26, 12))
	add_prop("vx_int_fuel_cart", at(r, 2.2, 16.0), FLOOR_SLOT, 0.0, Vector2(26, 16))
	cosy.append([at(r, ct.x, ct.y), T * 3.0, InteriorLight.CYAN, 0.45])
	cargo = CargoScene.new(self, r)

## Observation deck: a glass floor over open space (draw_under), a sofa and
## a pair of chairs looking across it from either side.
func build_obs(r: Dictionary):
	var rs := int(r.slot)
	var rr: Rect2i = r.rect
	obs_views.append(Rect2(Vector2(rr.position + OBS_GLASS.position) * T, Vector2(OBS_GLASS.size) * T))
	dress(r)
	# the seats look north over the glass from the south corners, so the ways
	# through on all four sides stay clear
	add_prop("vx_at_sofa_n", at(r, 8.45, 6.45), rs, 0.0, Vector2(70, 24))
	for xx in [0.5, 2.4]:
		add_piece("vx_at_chair_n", at(r, xx, 6.45), rs)
	add_piece("vx_at_side", at(r, 1.45, 6.5), rs)
	add_prop("vx_at_telescope", at(r, 7.8, 1.0), rs, 0.0, Vector2(14, 12))      # v0.184
	cosy.append([at(r, 5.0, 4.0), T * 3.0, Color(0.5, 0.7, 1.0), 0.4])

## What you see through an observation deck's glass: deep space, drifting
## stars, the edge of the planet the base orbits, now and then a ship.
func draw_under():
	for q in shafts:
		under.draw_rect(Rect2(Vector2(q) * T, Vector2(T, T)).grow(0.5), Color("#04060a"))
	for vr in obs_views:
		var rc: Rect2 = vr
		if not visible_at(rc.get_center(), rc.size.x):
			continue
		under.draw_rect(rc, Color(0.012, 0.018, 0.045))
		g.bg.look_out(under, rc, Vector2(t * 1.5, 0.0), get_process_delta_time())
		_obs_world(rc)
		# now and then a ship's lights crossing
		var u := fposmod(t * 0.05, 1.0)
		if u < 0.3:
			var sp := rc.position + Vector2(u / 0.3 * rc.size.x, rc.size.y * 0.3)
			under.draw_circle(sp, 1.5, Color(1.0, 0.8, 0.5))
			under.draw_line(sp, sp - Vector2(10, 0), Color(1.0, 0.8, 0.5, 0.35), 1.0)

## The planet you orbit, itself, sliding slowly across under the glass.
var obs_globes := {}                # glass floor -> what draws it there
func _obs_world(rc: Rect2):
	if g.planet_view == null:
		return
	if not obs_globes.has(rc):
		var pane := Control.new()                # it stops at the edge of the glass
		pane.clip_contents = true
		pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pane.position = rc.position
		pane.size = rc.size
		pane.show_behind_parent = false
		under.add_child(pane)
		var obs_globe := ColorRect.new()
		obs_globe.material = g.planet_view.hd.material
		obs_globe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pane.add_child(obs_globe)
		obs_globes[rc] = obs_globe
	var half := rc.size.x * 0.62
	obs_globes[rc].size = Vector2(half, half) * 2.0
	obs_globes[rc].position = Vector2(rc.size.x * 0.80 + sin(t * 0.03) * 10.0, rc.size.y * 1.62) - Vector2(half, half)

## v0.178 the cosy quarters of a hub base, v0.278 twice as wide: the
## kitchen, the dining table and a sofa facing the holo screen to the west, under the
## hub's arch; a reading corner, then the bedroom and wardrobe to the east. The ways through stay clear:
## room-local columns 3 to 6 (and 15 to 18 below), rows 2 to 5 at the west.
func build_quarters(r: Dictionary):
	var rs := int(r.slot)
	add_prop("vx_at_kitchen", at(r, 1.45, 0.5), rs, 0.0, Vector2(68, 22))
	add_station("galley", at(r, 1.6, 1.5), r, "Kitchen: cook a meal from your greens")
	cosy.append([at(r, 1.45, 0.9), T * 2.0, InteriorLight.WARM, 0.8])
	add_prop("vx_at_dining", at(r, 8.6, 1.5), rs, 0.0, Vector2(40, 34))
	cosy.append([at(r, 8.6, 1.5), T * 1.8, InteriorLight.WARM, 0.6])
	# the sofa faces the holo screen
	add_prop("vx_at_media", at(r, 8.3, 4.05), rs, 0.0, Vector2(39, 12))
	add_prop(Adverts.slot("tv"), at(r, 8.3, 4.05) + Vector2(0, 2), rs, 0.0, Vector2.ZERO, 14.0, null, 0.75)       # with the news on
	cosy.append([at(r, 8.3, 4.5), T * 1.8, Color(0.45, 0.8, 1.0), 0.45])
	add_prop("vx_at_rug", at(r, 7.9, 5.5), FLOOR_SLOT, 0.0, Vector2.ZERO, 0.0, -9000.0 + at(r, 7.9, 5.5).y)
	add_prop("vx_at_coffee", at(r, 7.9, 5.3), rs, 0.0, Vector2(32, 18))
	add_prop("vx_at_sofa_n", at(r, 7.9, 6.55), rs, 0.0, Vector2(70, 24))
	add_piece("vx_at_side", at(r, 9.68, 6.5), rs)
	cosy.append([at(r, 8.6, 5.2), T * 2.6, InteriorLight.WARM, 1.0])
	# the bedroom
	var bp := at(r, 20.45, 1.45)
	bed = [props.size(), at(r, 18.6, 1.7), bp]
	add_prop("vx_at_bed", bp, rs, 0.0, Vector2(70, 64))
	add_station("bunk", at(r, 18.6, 1.7), r, "Bed: sleep (heal up, wake here)")
	cosy.append([bp + Vector2(0, -12), T * 2.4, InteriorLight.WARM, 0.8])
	add_prop("vx_at_wardrobe", at(r, 11.9, 0.35), rs, 0.0, Vector2(34, 14))      # columns 15 to 18: the way to the workshop
	add_station("mirror", at(r, 11.9, 1.3), r, "Wardrobe mirror")
	add_prop("vx_at_ship_case", at(r, 21.4, 6.4), rs, 0.0, Vector2(22, 14))
	add_prop("vx_at_tree", at(r, 19.9, 7.2), rs, 0.0, Vector2(20, 14))
	# between them a corner to read in, by the shelves
	add_prop("vx_at_bookshelf", at(r, 13.9, 0.4), rs, 0.0, Vector2(48, 12))
	add_prop("vx_at_rug", at(r, 13.3, 2.7), FLOOR_SLOT, 0.0, Vector2.ZERO, 0.0, -9000.0 + at(r, 13.3, 2.7).y)
	seat_pair(r, 13.3, 2.6)
	dress(r)

## v0.278 the common room, west of the quarters, in three parts: a library
## corner, the seats drawn up round the hearth, and to the east a game table
## with a drinks machine near it. The range's door (columns 3 to 6) and
## the quarters' (rows 2 to 5) stay clear.
func build_common(r: Dictionary):
	var rs := int(r.slot)
	for x in [2.2, 4.4]:
		add_prop("vx_at_bookshelf", at(r, x, 0.4), rs, 0.0, Vector2(48, 12))
	add_prop("vx_at_rug", at(r, 3.3, 2.7), FLOOR_SLOT, 0.0, Vector2.ZERO, 0.0, -9000.0 + at(r, 3.3, 2.7).y)
	seat_pair(r, 3.3, 2.6)
	# round the fire
	add_prop("vx_at_hearth", at(r, 10.5, 0.6), rs, 0.0, Vector2(48, 20))
	cosy.append([at(r, 10.5, 1.0), T * 2.8, Color(1.0, 0.55, 0.25), 1.0])
	add_prop("vx_at_rug", at(r, 10.5, 3.5), FLOOR_SLOT, 0.0, Vector2.ZERO, 0.0, -9000.0 + at(r, 10.5, 3.5).y)
	add_prop("vx_at_coffee", at(r, 10.5, 3.3), rs, 0.0, Vector2(32, 18))
	add_prop("vx_at_chair_e", at(r, 8.5, 3.2), rs, 0.0, Vector2(24, 22))
	add_prop("vx_at_chair_w", at(r, 12.5, 3.2), rs, 0.0, Vector2(24, 22))
	add_prop("vx_at_sofa_n", at(r, 10.5, 4.8), rs, 0.0, Vector2(70, 24))
	add_player(at(r, 10.5, 5.57), r)
	add_piece("vx_at_side", at(r, 12.4, 4.7), rs)
	cosy.append([at(r, 10.5, 4.0), T * 2.8, InteriorLight.WARM, 0.9])
	# a game and a drink
	add_piece("vx_bh_drinks", at(r, 13.4, 0.6), rs)
	add_prop("vx_at_art", at(r, 20.4, 0.05), rs, 0.0, Vector2.ZERO, 16.0)
	add_prop("vx_at_rug", at(r, 17.4, 6.1), FLOOR_SLOT, 0.0, Vector2.ZERO, 0.0, -9000.0 + at(r, 17.4, 6.1).y)
	add_piece(CardTable.TABLE, at(r, 17.4, 6.0), rs)
	add_station(CardTable.KEY, at(r, 17.4, 7.1), r, CardTable.PROMPT)
	cosy.append([at(r, 17.4, 4.6), T * 2.2, InteriorLight.WARM, 0.7])
	dress(r)

## One floor tile, by room kind: plating, a carpet in the room's colour,
## hangar decking with hazard edges, range lanes, garden grates.
func floor_tile(r: Dictionary, q: Vector2i):
	var rect: Rect2i = r.rect
	if depth.open_at(q):
		return                          # a trench (deck_depth.gd)
	var p := (Vector2(q) + Vector2(0.5, 0.5)) * T
	var key := str(r.key)
	var nm := "vx_int_floor_dark"
	var slot := FLOOR_SLOT
	var inside := rect.has_point(q)
	var lx := q.x - rect.position.x
	var ly := q.y - rect.position.y
	if not inside:
		if not hub:
			nm = "vx_int_floor_line"
			slot = TRIM_SLOT
	elif hub and key == "cargo" and CargoScene.grid_tile(r, q, g.cbay.rows(), g.cbay.ROWS0 + g.cbay.ROW_STEP * g.cbay.ROW_PRICE.size(), g.cbay.BAY_W) != "":
		nm = "vx_cb_floor_cell"           # v0.190 a cell of the cargo bay's grid (cargo_scene.gd)
	elif hub and key == "obs" and obs_glass(rect, q):
		return                          # the glass: space shows through from below (draw_under)
	elif hub and key == "obs" and obs_glass(rect, q, true):
		nm = "vx_int_floor_line"        # the window's lit frame
		slot = TRIM_SLOT
	elif hub and key in ["core", "quarters", "common", "hydro", "trophy", "hire", "obs", "cargo", "workshop", "paint"]:
		pass                            # plain white deck; the light ring is drawn (draw_fx)
	elif hub and key == "armoury":
		if ly >= 4 and ly <= 5 and lx >= 6 and lx <= 15:
			nm = "vx_int_floor_shop"    # the red runner the suit pods stand on
			slot = int(r.slot)
	elif key.begins_with("hangar"):
		var edge := lx == 0 or ly == 0 or lx == rect.size.x - 1 or ly == rect.size.y - 1
		nm = "vx_int_floor_hazard" if edge else "vx_int_bay_floor"
		slot = int(r.slot)
	elif key == "range" and lx >= 5 and lx <= rect.size.x - 2:
		nm = "vx_int_floor_grate" if ly % 3 != 0 else "vx_int_floor_line"
	elif key == "hydro":
		nm = "vx_int_floor_grate"
	elif key == "corridor":
		nm = "vx_int_floor_line" if ly == 1 else "vx_int_floor_dark"
		slot = TRIM_SLOT if ly == 1 else FLOOR_SLOT
	elif lx >= 2 and ly >= 2 and lx <= rect.size.x - 3 and ly <= rect.size.y - 3:
		nm = "vx_int_floor_shop"
		slot = int(r.slot)
	if key == "museum":
		nm = hall(r).tile(lx, ly)
		if nm == "":
			return
	elif nm == "vx_int_floor_dark" and wood_room(r):
		nm = "vx_at_floor_wood"         # v0.184 the south wing's wooden boards
	r.statics.append([nm if key == "museum" else Vary.tile(nm, q.x, q.y), p, 0.0, slot, 0.0, -10000.0 + p.y])

## v0.182 the observation deck's glass floor: room-local tiles 2..7 across,
## 2..5 down.
const OBS_GLASS := Rect2i(2, 2, 6, 4)
func obs_glass(rect: Rect2i, q: Vector2i, rim := false) -> bool:
	var gr := Rect2i(rect.position + OBS_GLASS.position, OBS_GLASS.size)
	return (gr.grow(1) if rim else gr).has_point(q)

## v0.29 set dressing: n chunky clutter pieces from a kit (src/art/clutter.gd)
## at a room-local tile spot, clear of doors and decor spots.
func _clut(r: Dictionary, kit: String, fx_: float, fy: float, n := 1):
	Clutter.pile(func(m: String, p: Vector2, sz: Vector2): add_prop(m, p, int(r.slot), 0.0, sz), kit, at(r, fx_, fy), n)

## Furniture, displays and the spots you use, per kind of room. Room-local
## tile coordinates; door approaches (N/S columns 4-6, W/E rows 3-5 of each
## cell) and decor spots stay clear.
func build_room(r: Dictionary, berth: Dictionary):
	var w := (r.rect as Rect2i).size.x
	var h := (r.rect as Rect2i).size.y
	var rs := int(r.slot)
	match str(r.key):
		"core" when hub:
			build_hub(r, berth)
		"core":
			if not berth.values().has(int(g.S.hull_id)):
				# the ship you fly has no bay big enough: it waits on the pad below
				add_lift(at(r, 2.5, 1.1) + Vector2(0, 14))
				add_station("lift", at(r, 2.5, 2.6), r, "Lift down to the landing pad")
			add_prop("vx_int_terminal", at(r, 7.5, 1.0), rs, 0.0, Vector2(12, 10))
			add_station("planner", at(r, 7.5, 1.9), r, "Base planner: build, sell, theme")
			add_prop("vx_int_bench", at(r, 7.5, 5.6), FLOOR_SLOT, 0.0, Vector2(22, 10))
			add_prop("vx_int_plant", at(r, 2.0, 6.3), rs, 0.0, Vector2(12, 12))
		"quarters" when hub:
			build_quarters(r)
		"common":
			build_common(r)
		"armoury" when hub:
			build_armoury(r)
		"workshop" when hub:
			build_workshop(r)
		"paint":
			build_paint(r)
		"hydro" when hub:
			build_garden(r)
		"trophy" when hub:
			build_lounge(r)
		"hire" when hub:
			build_crew(r)
		"obs":
			build_obs(r)
		"museum":
			hall(r).build()
		"cargo":
			build_cargo(r)
		"quarters":
			add_prop("vx_int_bunk", at(r, 8.5, 2.6), rs, 0.0, Vector2(22, 46), 0.0, at(r, 8.5, 2.6).y + 20.0)
			add_station("bunk", at(r, 7.3, 2.8), r, "Rest: heal up, wake here")
			add_prop("vx_int_mirror", at(r, 2.5, 0.5), rs, 0.0, Vector2(22, 8))
			add_station("mirror", at(r, 2.5, 1.5), r, "Wardrobe mirror")
			add_prop("vx_int_locker", at(r, 1.5, 5.8), rs, 0.0, Vector2(22, 14))
			add_station("armoury", at(r, 2.4, 5.8), r, "Locker: guns and armour")
			add_prop("vx_int_mat", at(r, 5.0, 4.5), rs)
			add_prop("vx_int_plant", at(r, 7.6, 6.3), FLOOR_SLOT, 0.0, Vector2(12, 12))
		"ops":
			add_prop("vx_int_table", at(r, 5.0, 4.0), rs, 0.0, Vector2(52, 30), 0.0, null, 2.2)
			holo_tables.append(at(r, 5.0, 4.0))
			add_station("ops", at(r, 5.0, 5.9), r, "Holo map: mission board and galaxy map")
			add_prop("vx_int_crew_seat", at(r, 2.4, 4.0), FLOOR_SLOT, 0.0, Vector2(16, 14))
			add_prop("vx_int_crew_seat", at(r, 7.6, 4.0), FLOOR_SLOT, PI, Vector2(16, 14))
			add_prop("vx_int_terminal", at(r, 8.0, 0.9), rs, 0.0, Vector2(12, 10))
			add_prop("vx_int_terminal", at(r, 2.0, 0.9), rs, 0.0, Vector2(12, 10))
		"storage":
			add_prop("vx_int_rack", at(r, 2.5, 0.6), FLOOR_SLOT, 0.0, Vector2(26, 12))
			add_prop("vx_int_rack", at(r, 7.6, 0.6), FLOOR_SLOT, 0.0, Vector2(26, 12))
			add_prop("vx_int_terminal", at(r, 1.4, 2.4), rs, 0.0, Vector2(12, 10))
			add_station("storage", at(r, 2.3, 2.4), r, "Ship storage: spare ship parts")
			for yy in [3.4, 4.9, 6.4]:
				for xx in [3.6, 5.2, 6.8, 8.3]:
					crate_spots.append([at(r, xx, yy), at(r, xx, yy).y])
			npcs.append({"p": at(r, 5.0, 2.4), "model": "vx_int_loader_bot", "slot": rs, "face": 0.0, "t": 1.0})
			_clut(r, "cargo", 1.3, 6.6)
		"trophy":
			add_prop("vx_int_banner", at(r, 2.5, 0.2), rs, 0.0, Vector2.ZERO, 14.0)
			add_prop("vx_int_banner", at(r, 7.5, 0.2), rs, 0.0, Vector2.ZERO, 14.0)
			var k := 0
			for yy in [2.6, 5.2]:
				for xx in [2.4, 4.2, 5.8, 7.6]:
					var pp := at(r, xx, yy)
					trophy_spots.append({"room": int(r.id), "p": pp, "i": k})
					solids.append(Rect2(pp - Vector2(9, 7), Vector2(18, 14)))
					add_station("trophy", pp + Vector2(0, 16), r, "Trophy", k)
					k += 1
		"hire":
			add_prop("vx_int_counter", at(r, 5.0, 1.7), rs, 0.0, Vector2(52, 16))
			npcs.append({"p": at(r, 5.0, 0.9), "bot": "clerk", "busy": true, "face": PI * 0.5, "t": 0.0})
			add_station("hire", at(r, 5.0, 2.8), r, "Hire hall: crew, haulers and drones")
			add_prop("vx_int_jump_seat", at(r, 1.6, 5.6), FLOOR_SLOT, 0.0, Vector2(16, 14))
			add_prop("vx_int_jump_seat", at(r, 8.4, 5.6), FLOOR_SLOT, 0.0, Vector2(16, 14))
			npcs.append({"p": at(r, 2.6, 5.4), "bot": "dome", "face": 0.3, "t": 2.0})
			npcs.append({"p": at(r, 7.4, 6.0), "bot": "porter", "face": PI - 0.4, "t": 3.0})
		"hydro":
			for pp in [at(r, 2.8, 2.8), at(r, 7.2, 2.8), at(r, 2.8, 5.6), at(r, 7.2, 5.6)]:
				add_prop("vx_int_planter_big", pp, rs, 0.0, Vector2(30, 24))
				add_station("hydro", pp + Vector2(0, 22), r, "Garden: pick food packs")
			add_prop("vx_int_plant", at(r, 5.0, 0.6), rs, 0.0, Vector2(12, 10))
			_clut(r, "green", 1.2, 0.8)
			_clut(r, "green", 8.8, 0.8)
			add_station("galley", at(r, 5.0, 1.8), r, "Galley: cook meals from your greens")
			npcs.append({"p": at(r, 5.0, 4.2), "bot": "grower", "busy": true, "face": PI * 0.5, "t": 0.5})
		"reactor":
			add_prop("vx_struct_power", at(r, 5.0, 3.6), rs, 0.0, Vector2(84, 60), 0.0, null, 0.85)
			add_station("utility", at(r, 5.0, 6.4), r, "Reactor: +8 power")
			_clut(r, "wall", 1.6, 0.6)
			_clut(r, "work", 8.5, 0.8)
			_clut(r, "cargo", 1.4, 7.3)
		"lifesup":
			add_prop("vx_dec_tanks", at(r, 3.2, 3.2), rs, 0.0, Vector2(54, 44), 0.0, null, 1.4)
			add_prop("vx_dec_radiator", at(r, 7.2, 3.2), rs, 0.0, Vector2(50, 34), 0.0, null, 1.1)
			add_station("utility", at(r, 5.0, 6.2), r, "Life support: +8")
			_clut(r, "wall", 1.8, 0.6)
			_clut(r, "work", 8.6, 7.2)
		"ore":
			add_prop("vx_crusher", at(r, 5.0, 3.8), rs, 0.0, Vector2(66, 46), 0.0, null, 0.9)
			add_prop("vx_refinery_conveyor_0", at(r, 9.6, 3.8), rs, 0.0, Vector2(24, 14))
			add_prop("vx_refinery", at(r, 14.6, 3.9), rs, 0.0, Vector2(110, 80), 0.0, null, 0.85)
			add_prop("vx_int_terminal", at(r, 9.5, 0.9), rs, 0.0, Vector2(12, 10))
			add_station("ore", at(r, 9.5, 1.8), r, "Ore line: stock and refining")
			add_prop("vx_int_crates", at(r, 20.0, 6.2), FLOOR_SLOT, 0.0, Vector2(22, 18))
			add_prop("vx_int_cargo_box", at(r, 20.0, 1.4), FLOOR_SLOT, 0.0, Vector2(22, 22))
			_clut(r, "cargo", 11.6, 6.9, 2)
		"armoury":
			build_hall(r)
		"workshop":
			service_bay(at(r, 7.5, 4.0), rs)
			add_station("workshop", at(r, 7.5, 6.3), r, "Ship editor: parts, guns, mods, paint, repairs")
			craft_bench(at(r, 17.0, 1.1), r)
			add_prop("vx_int_fuel_cart", at(r, 19.5, 5.6), FLOOR_SLOT, 0.0, Vector2(26, 16))
			add_prop("vx_int_rack", at(r, 13.2, 0.6), FLOOR_SLOT, 0.0, Vector2(26, 12))
			suit_bench(at(r, 17.0, 4.6), r)
			npcs.append({"p": at(r, 14.5, 4.5), "bot": "smith", "busy": true, "face": PI, "t": 1.5})
		"range":
			for yy in [1.6, 4.0, 6.4]:
				add_prop("vx_int_cover_barricade", at(r, 4.6, yy), FLOOR_SLOT, PI * 0.5, Vector2(12, 34))
			add_prop("vx_int_terminal", at(r, 1.5, 1.0), rs, 0.0, Vector2(12, 10))
			add_station("range", at(r, 1.5, 1.9), r, "Range: scores")
			for yy in [1.5, 3.2, 4.8, 6.4]:
				for xx in [w - 6.0, w - 9.5]:
					targets.append({"p": at(r, xx + (0.6 if int(yy * 10.0) % 2 == 0 else 0.0), yy), "down": 0.0, "room": int(r.id)})
		"hangar_s", "hangar_m", "hangar_l", "hangar_xl":
			var cls := str(Home.MODULES[str(r.key)].bay)
			var cpos := at(r, float(w) * 0.5, float(h) * 0.5)
			if hub and berth.has(int(r.id)):
				cpos = gallery_spot(r, int(berth[int(r.id)]))
			for cc in [Vector2(1.2, 1.2), Vector2(w - 1.2, 1.2), Vector2(1.2, h - 2.2), Vector2(w - 1.2, h - 2.2)]:
				add_prop("vx_int_clamp", at(r, cc.x, cc.y), TRIM_SLOT)
			add_prop("vx_int_bay_console", at(r, 1.5, h - 1.6), rs, 0.0, Vector2(14, 14))
			var flown: bool = berth.has(int(r.id)) and int(berth[int(r.id)]) == int(g.S.hull_id)
			add_station("bay", at(r, 2.6, h - 0.8), r, ("Bay %s: launch your ship" % cls) if flown else ("Bay %s" % cls))
			if flown and hub:
				# v0.179 the gallery: the ship you fly stands in its bay as its
				# walkable deck, nose north; up the ramp to the pilot seat
				build_deck(r, int(berth[int(r.id)]), cpos)
				flown = false
			elif flown:
				# the ship you fly waits below in your hangar (hangar.gd, home
				# mode): its bay here holds the lift down to it, not the hull
				add_lift(cpos + Vector2(0, 14))
				add_station("board", cpos + Vector2(0, 1.3 * T), r, "Lift down to your hangar")
			if berth.has(int(r.id)):
				var hi: int = int(berth[int(r.id)])
				var m := "vx_ship_" + str(g.db.hull(hi).key)
				var dims := Vector2(72, 40)
				var s = vox.sprite(m)
				if s != null:
					dims = Voxel.dims(s)
				var fit := minf((w - 4.0) * T / (dims.x * V), (h - 2.0) * T / (dims.y * V))
				var sc := minf(float(BAY_SCALE[cls]), fit)
				var ang := 0.0
				if hub:
					# nose north at true scale, as in the station hangars
					ang = -PI * 0.5
					fit = minf((w - 1.0) * T / (dims.y * V), (h - 2.5) * T / (dims.x * V))
					sc = minf(ShipLayout.hull_k(str(g.db.hull(hi).get("cls", "M")), str(g.db.hull(hi).key)), fit)
				# the ship you fly first, so it always shows its paint
				var slot := 0
				var paint: String = Refit.paint_of(g.S, hi)
				if hi == int(g.S.hull_id):
					slot = BAY_SLOTS[0]
				elif paint != "" and not bays.any(func(bb): return int(bb.slot) == int(BAY_SLOTS[1])):
					slot = BAY_SLOTS[1]
				if slot > 0:
					coat(slot, hi)
				var deck: bool = ship != null and ship_room == int(r.id)
				bays.append({"room": int(r.id), "hull": hi, "model": m, "p": cpos, "scale": sc, "slot": slot, "below": flown, "ang": ang, "deck": deck})
				if not flown and not deck:
					var foot := Vector2(minf(dims.x * V * sc * 0.84, (w - 6.0) * T), minf(dims.y * V * sc * 0.64, (h - 3.0) * T))
					if hub:
						foot = Vector2(dims.y * V * sc * 0.7, dims.x * V * sc * 0.86)
					solids.append(Rect2(cpos - foot * 0.5, foot))
			if h > 10:
				var cart := at(r, w - 1.3, h - 1.4) if hub else at(r, w - 2.5, h - 3.5)
				add_prop("vx_int_fuel_cart", cart, FLOOR_SLOT, 0.0, Vector2(26, 16))
		"corridor":
			pass

# ----------------------------------------------------------------- step

func floor_at(p: Vector2) -> bool:
	return tiles.has(Vector2i(floori(p.x / T), floori(p.y / T)))

func blocked(p: Vector2, r: float) -> bool:
	for d in [Vector2(r, 0), Vector2(-r, 0), Vector2(0, r * 0.6), Vector2(0, -r * 0.6)]:
		if not floor_at(p + d):
			return true
	var box := Rect2(p - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2))
	for s in solids:
		if s.intersects(box):
			return true
	if ship != null and ship.blocked(box, p):
		return true
	if cargo != null and cargo.blocked(box, player.p):
		return true
	return decor_ui != null and decor_ui.blocks(box)

func _process(dt: float):
	if editor_holo != null:
		editor_holo.visible = visible_at(editor_at, 160.0)
		editor_holo.step(dt, editor_at - Vector2(0, (EDITOR_Z + depth.rise(editor_at)) * vox.view_tan), (EDITOR_Z - 14.0) * vox.view_tan,
			int(modal.hull) if modal is ShipEditor else -1, str(modal.pick) if modal is ShipEditor else "")
	if g == null:
		return
	t += dt
	moves.step_all(dt, player.p, mates.folk.map(func(m): return m.p) if mates != null else [], g.settings.get("motion", false), g.smoke, func(snd, db): g.audio.play(snd, Vector2.ZERO, db))
	if hub:
		step_gallery(dt)
	if cargo != null:
		cargo.step(dt)
	step_armoury()
	if tank != null and visible_at(tank.p, 120.0):
		tank.step(minf(dt, 0.1))
	for q in players:
		if visible_at(q.p, 120.0):
			q.step(minf(dt, 0.1))
	if museum != null:
		museum.step(minf(dt, 0.1))
	if pod_flash is Array:
		pod_flash[1] = float(pod_flash[1]) + dt / 0.7
		if float(pod_flash[1]) >= 1.0:
			pod_flash = null
	var busy: bool = g.get("exchange") != null and g.exchange.busy()
	if arrive >= 0.0 and not busy:
		arrive += dt / ARRIVE_T
		if arrive >= 1.0:
			arrive = -1.0
			baked_scale = Vector2.ZERO      # set down: the deck comes back
			g.audio.play("tick", Vector2.ZERO)
	if launch >= 0.0 and launch < 1.0:
		launch = minf(1.0, launch + dt / LAUNCH_T)
		if launch >= 1.0:
			var host = g.get("exchange")
			if host != null and host.has_method("launch_done"):
				host.launch_done()
	step_lift(dt)
	step_sleep(dt)
	bank.step(dt, player)
	if not leaving and not bank.busy() and modal == null and not busy and not g.smoke and arrive < 0.0 and launch < 0.0 and sleep_t < 0.0 and not bool(player.seated):
		walk(dt)
	# hold thrust in the pilot seat to launch (controls audit)
	if g.controls.seat_launch(dt, bool(player.seated) and not leaving and modal == null and not busy and arrive < 0.0 and launch < 0.0):
		start_launch()
	step_range(dt)
	update_near()
	hover = pointed() if not g.smoke and not g.touch and modal == null and not in_range() and not in_ship() and g.controls.shown_device() != "pad" else null
	var vs := get_viewport_rect().size
	var sy := cos(deg_to_rad(VIEW_DEG))
	var vt := tan(deg_to_rad(VIEW_DEG))
	var focus: Vector2 = player.p - Vector2(0, (18.0 + floor_z(player.p)) * vt)
	# aboard your ship: walls and fittings between the camera and you fade
	vox.xray_k = FootZoom.xray(vox.xray_k, in_ship(), dt)
	vox.xray_p = focus
	step_cut(dt)
	var fb = flown_bay()
	if fb != null and (arrive >= 0.0 or launch >= 0.0):
		focus = (fb.p as Vector2) - Vector2(0, 30.0 * vt)
	var lean_at = _leaning_at()
	if lean_at == null:
		cam = cam.lerp(focus, minf(1.0, dt * 5.0)) if dt > 0.0 else focus
	# setting up the fish tank or a pet, or choosing a record: the camera leans in, clear of the panel
	var lean := 0.0 if lean_at == null else 1.0
	close_up = move_toward(close_up, lean, dt * 2.2)
	var z := ZOOM * lerpf(FootZoom.tick(dt), 1.75, smoothstep(0.0, 1.0, close_up))
	if lean > 0.0:
		var clear: float = modal.panel_w(vs) * 0.5 / z
		cam = cam.lerp(lean_at + Vector2(clear, 14.0 - 26.0 * vt), minf(1.0, dt * 5.0))
	# keep the base on screen: no wide margins of empty space
	var hw := vs.x * 0.5 / z
	var hh := vs.y * 0.5 / (z * sy)
	var bx := bounds_w.grow(2.0 * T)
	cam.x = clampf(cam.x, minf(bx.position.x + hw, bx.get_center().x), maxf(bx.end.x - hw, bx.get_center().x))
	cam.y = clampf(cam.y, minf(bx.position.y - 3.0 * T + hh, bx.get_center().y), maxf(bx.end.y - hh, bx.get_center().y))
	world.scale = Vector2(z, z * sy)
	world.position = (vs * 0.5 - cam * world.scale + skid.motion.jolt(g)).round()
	view_rect = Rect2(-world.position / world.scale, vs / world.scale)
	if bg.size != vs:
		bg.size = vs
		sky_drawn = 0
	if sky_drawn < SKY_SETTLES and sky.visible:
		sky.queue_redraw()
	vox.view_tan = vt
	wvox.view_tan = vt
	wvox.queue_redraw()
	nvox.view_tan = vt
	nvox.queue_redraw()
	if (close_up == lean or baked_scale == Vector2.ZERO) and FootZoom.needs_bake(baked_scale, world.scale, FootZoom.settled()):
		baked_scale = world.scale
		for lay in layers:
			lay.bake(world.scale, vt)
	vox.queue_redraw()
	depth.step(dt)
	fx.queue_redraw()
	if not obs_views.is_empty():
		under.queue_redraw()
	if mates == null and arrive < 0.0:
		mates = CrewLife.new(g, self, false)
	if mates != null:
		mates.step(dt)
	if pets != null:
		pets.step(dt)
	hud.refresh()

func walk(dt: float):
	var dir: Vector2 = reach.steer(g.controls.move_vector(), dt)
	if modal != null:
		return                    # walked up to something and opened it
	var mv: Vector2 = skid.lead(Gait.ease_move(player, dir, dt), dt)    # v0.57 eased steps
	player.moving = mv.length() > 0.02
	if in_range():
		var stick: Vector2 = g.controls.aim_vector()
		if stick.length() > 0.2:
			aim = stick.normalized()
		elif g.controls.device == "pad" or g.touch:
			if dir.length() > 0.1 and not g.touch:
				aim = dir.normalized()
		else:
			var ma := mouse_room() - (player.p as Vector2)
			if ma.length() > 4.0:
				aim = ma.normalized()
		player.face = aim.angle()
		if g.ui.touch_ctrl.fire_held() and not g.controls.ui_captures_any():
			fire()
	if not player.moving:
		return
	var p: Vector2 = player.p
	if not in_range():
		player.face = lerp_angle(float(player.face), mv.angle(), minf(1.0, dt * 14.0))
	var step: Vector2 = mv * SPEED * g.personal.speed_mult() * dt
	if ship != null and ship.way != null:
		step = ship.way.lead(p, step, 7.0)
	if not stopped(p + Vector2(step.x, 0), 7.0):
		p.x += step.x
	if not stopped(p + Vector2(0, step.y), 7.0):
		p.y += step.y
	player.p = p
	player.walk = float(player.walk) + step.length()

## In your way: what blocks anyone, or a ship's door not open yet.
func stopped(p: Vector2, r: float) -> bool:
	return blocked(p, r) or (ship != null and ship.way != null and ship.way.blocks(Rect2(p - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2))))

func mouse_room() -> Vector2:
	var m := get_viewport().get_mouse_position()
	var q: Vector2 = (m - world.position) / world.scale
	return q + Vector2(0, 21.0 * vox.view_tan)

func in_range() -> bool:
	return str(room_at(player.p).get("key", "")) == "range"

## One shot down the range (your own gun's rate and spread).
func fire() -> bool:
	if float(player.cool) > 0.0:
		return false
	var gs: Dictionary = g.personal.gun_stats(g.personal.gun())
	player.cool = 1.0 / float(gs.rate)
	for k in range(int(gs.pellets)):
		var a := aim.angle() + rng.randf_range(-float(gs.spread), float(gs.spread))
		bullets.append({"p": (player.p as Vector2) + aim * 12.0, "v": Vector2.from_angle(a) * BULLET_SPEED, "life": float(gs.range) / BULLET_SPEED})
	g.audio.play("pulse", Vector2.ZERO, -8.0)
	return true

func step_range(dt: float):
	player.cool = maxf(0.0, float(player.cool) - dt)
	for tg in targets:
		tg.down = maxf(0.0, float(tg.down) - dt)
	for b in bullets:
		b.life = float(b.life) - dt
		var np: Vector2 = b.p + b.v * dt
		if not floor_at(np):
			b.life = 0.0
		for tg in targets:
			if float(tg.down) <= 0.0 and (tg.p as Vector2).distance_to(np) < 11.0:
				tg.down = TARGET_DOWN
				b.life = 0.0
				range_score += 1
				g.home.st().range_hits = int(g.home.st().range_hits) + 1
				g.home.st().range_best = maxi(int(g.home.st().range_best), range_score)
				sparks.append({"p": np, "t": 0.4})
				break
		b.p = np
	bullets = bullets.filter(func(b): return float(b.life) > 0.0)
	for s in sparks:
		s.t = float(s.t) - dt
	sparks = sparks.filter(func(s): return float(s.t) > 0.0)

## v0.178 a night in your own bed: you climb in, the room goes dark, you
## wake rested (healed, and this is where you wake) and get up beside it.
func step_sleep(dt: float):
	if sleep_t < 0.0:
		return
	var was := sleep_t
	sleep_t = minf(1.0, sleep_t + dt / SLEEP_T)
	if was < 0.5 and sleep_t >= 0.5:
		g.home.rest()
	if sleep_t >= 1.0:
		sleep_t = -1.0
		player.p = bed[1]
		player.face = 0.0
		g.notify("Slept well: injuries healed, and you'll wake here", Color("#8fe07a"))

## In bed: from climbing in until you get up.
func asleep() -> bool:
	return sleep_t >= 0.12 and sleep_t < 0.9

func update_near():
	near = null
	if arrive >= 0.0 or launch >= 0.0 or sleep_t >= 0.0:
		return
	if not bool(player.seated) and g != null and g.get("dropped") != null:
		var fl: Dictionary = g.dropped.in_reach()
		if not fl.is_empty():
			var why: String = g.dropped.take_lock(fl)
			near = {"kind": "floor", "i": -1, "it": fl, "p": g.dropped.pos(fl), "label": ("Pick up " + g.dropped.name_of(fl)) if why == "" else "%s: %s" % [g.dropped.name_of(fl), why]}
			return
	if ship != null:
		if bool(player.seated):
			return
		var sn = ship.near(player.p, false, g.gear.rack().size())
		if sn != null:
			near = sn
			near["aboard"] = true
			return
	near = reach.nearest(player.p, float(player.face))
	if near == null:
		near = g.broadside.near(decor_ui, player.p)
	if near == null:
		near = g.arcade.near(decor_ui, player.p)
	if mates != null and not bool(player.get("moving", false)):      # somebody closer than the thing beside them
		var m = mates.near(player.p)
		if m != null and (near == null or m.has("who") and str(near.kind) == "cards" or (m.p as Vector2).distance_to(player.p) < (near.p as Vector2).distance_to(player.p)):
			near = m
	if near == null and pets != null:
		near = pets.near()

func _unhandled_input(e: InputEvent):
	if g == null or leaving or bank.busy() or modal != null or arrive >= 0.0 or launch >= 0.0 or sleep_t >= 0.0:
		return
	if g.controls.ui_captures(e) or (decor_ui != null and decor_ui.active and g.controls.is_pad_event(e)):
		return
	if FootZoom.handle(e):
		get_viewport().set_input_as_handled()
		return
	if ((near != null and str(near.kind) == "bay" and near == bay_station()) or bool(player.seated)) and g.controls.hit(e, "launch"):
		start_launch()
		get_viewport().set_input_as_handled()
	elif g.controls.hit(e, "interact") or g.controls.hit(e, "interact_alt"):
		interact()
		get_viewport().set_input_as_handled()
	elif not bool(player.seated) and skid.key(e):
		get_viewport().set_input_as_handled()
	elif not bool(player.seated) and g.controls.by_id.has("drop") and g.controls.hit(e, "drop"):
		g.dropped.drop_drawn()
		get_viewport().set_input_as_handled()
	elif g.controls.hit(e, "shop_terminal") and open_terminal():
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not in_range():
		var s = pointed()
		if s != null and not bool(player.seated):
			if not reach.go(s):
				g.notify("No clear way there from here", Color("#ff8a4a"))
			get_viewport().set_input_as_handled()
		elif near != null:
			interact()
			get_viewport().set_input_as_handled()

## The station under the pointer, or null.
func pointed():
	return reach.under((get_viewport().get_mouse_position() - world.position) / world.scale)

## The base menu's prompt and touch button (like a shop's, shop_terminal.gd).
func shop_here() -> Array:
	if g == null or bool(player.seated) or leaving or modal != null or arrive >= 0.0 or launch >= 0.0 or sleep_t >= 0.0:
		return []
	return ["Home base" if g.home.site < 0 else "Your station", Style.NEON]

func shop_word() -> String:
	return "Base menu"

func open_terminal() -> bool:
	if shop_here().is_empty() or bank.busy():
		return false
	reach.stop()
	g.audio.play("tick", Vector2.ZERO)
	open_modal(BaseMenu.new(g, self))
	return true

func interact():
	if bool(player.seated):
		# up out of the pilot seat
		player.seated = false
		player.p = ship.seat_p + Vector2(0, 14)
		player.face = PI * 0.5
		return
	if near == null:
		return
	var s: Dictionary = near
	if str(s.kind) == "floor":
		g.dropped.take(s.it)
		return
	if str(s.kind) == "mate":
		open_modal(CrewUI.talk(g, self, s.c))
		return
	if str(s.kind) == "own_pet":
		pets.pet(s.pet)
		return
	if s.has("who"):                 # two of your crew at cards
		open_modal(CardTable.Board.new(g, self, s.who[0], s.who))
		return
	if bool(s.get("aboard", false)):
		interact_ship(s)
		return
	g.audio.play("tick", Vector2.ZERO)
	Air.pulse(self, s.p, InteriorLight.CYAN, 70.0, 0.6)
	match str(s.kind):
		"lift":
			bank.go(player, bank.nearest(player.p), leave)
		"planner":
			open_modal(Panels.Planner.new(g, self))
		"bay":
			open_modal(Panels.Bay.new(g, self, int(s.room)))
		"board":
			bank.go(player, bank.nearest(player.p), func(): board(false))
		"hterm":
			open_modal(Panels.HangarTerm.new(g, self))
		"cargo":
			open_modal(CargoPanel.new(g, self, "base"))
		"armoury":
			open_modal(Panels.Armoury.new(g, self))
		"gun_bay":
			Armoury.use_bay(g, "base", int(s.i))
		"pod":
			if Armoury.use_pod(g, int(s.i)):
				pod_flash = [int(s.i), 0.0]
		"storage":
			open_modal(Panels.Storage.new(g, self))
		"workshop":
			open_modal(ShipEditor.new(g, self, "workshop" if hub else "all"))
		"paint":
			open_modal(Panels.Workshop.new(g, self, "paint"))
		"craft":
			open_modal(CraftWin.Bench.new(g, self, "workshop"))
		"galley":
			open_modal(CraftWin.Bench.new(g, self, "galley"))
		"trophy":
			open_modal(Panels.Trophies.new(g, self, int(s.i)))
		"giant_head":
			open_modal(Panels.Trophies.new(g, self, 0))
		"map":
			g.ui.open("win_map")
		"ops":
			if not g.guided.open_picker():      # the tutorial's three first jobs
				g.ui.open("c_all")      # the mission terminal is the Contracts app (v0.28)
		"hire":
			open_modal(Panels.Hire.new(g, self))
		"hydro":
			var n: int = g.home.harvest()
			if n > 0:
				g.notify("Picked %d food pack%s (pouch, then the ship's fridge)" % [n, "" if n == 1 else "s"], Color("#8fe07a"))
			elif int(g.home.st().pantry) > 0:
				g.notify("Pouch and fridge are full", Color("#ff8a4a"))
			else:
				g.notify("Nothing ripe yet: the garden grows a pack every few minutes", Color("#a7e2d6"))
		"bunk":
			if bed.is_empty() or g.smoke:
				g.home.rest()
				g.notify("Rested: injuries healed, and you'll wake here", Color("#8fe07a"))
			else:
				sleep_t = 0.0              # into bed: the lights go down (step_sleep)
		"mirror":
			open_modal(preload("res://src/stations/creator.gd").new(g, self))
		"suitbench":
			open_modal(preload("res://src/stations/armour_bench.gd").new(g, self))
		"tank":
			open_modal(FishTank.TankPanel.new(g, self))
		"pet_bed":
			open_modal(PetPanel.PetPanel.new(g, self, HomePets.SORTS[int(s.i)]))
		"records":
			open_modal(RecordPlayer.Shelf.new(g, self))
		"play":
			open_modal(g.arcade.at_home(str(s.game)))
		"cards":
			open_modal(CardTable.Board.new(g, self))
		"curator":
			open_modal(MuseumUI.Desk.new(g, self))
		"exhibit":
			open_modal(MuseumUI.Exhibit.new(g, self, str(s.wing)))
		"range":
			open_modal(Panels.RangeDesk.new(g, self))
		"ore":
			open_modal(Panels.Ore.new(g, self))
		"utility":
			g.notify(g.home.utility_text(), Color("#7fd3ff"))

## v0.179 aboard your ship in its gallery bay: everything works as it does
## in a station hangar (hangar.gd interact): the pilot seat (sit, then
## launch), the bench, the hold, the gun wall and suit pods, the galley,
## lockers and fridge, bunks and the med bed.
func interact_ship(s: Dictionary):
	g.audio.play("tick", Vector2.ZERO)
	match str(s.kind):
		"seat":
			player.seated = true
			player.p = ship.seat_p
			player.face = -PI * 0.5
			g.notify(g.controls.fill("At the helm: hold {launch} to launch, {interact} to get up"), Color("#7fd3ff"))
		"bench":
			open_modal(CraftWin.Bench.new(g, self, "ship"))
		"cards":
			open_modal(CardTable.Board.new(g, self))
		"cargo":
			open_inventory("hold")
		"gun_bay":
			Armoury.use_bay(g, "ship", int(s.i))
		"pod":
			Armoury.use_pod(g, int(s.i))
		"storage":
			if str(s.get("what", "")) == "galley":
				open_modal(CraftWin.Bench.new(g, self, "galley"))
			else:
				open_inventory(InvWin.focus_for(str(s.get("what", ""))))
		"bunk", "med_bed":
			g.home.rest()
			g.notify("Patched up in the med bay: injuries healed" if str(s.kind) == "med_bed" else "Rested in your bunk: injuries healed", Color("#8fe07a"))

func open_inventory(focus := ""):
	open_modal(InvWin.SidePanel.new(g, focus))
	modal.closed.connect(func():
		if ship != null and g.get("hold") != null:
			ship.refresh_crates(g.hold))

func open_modal(m):
	if modal != null and is_instance_valid(modal):
		modal.queue_free()
	modal = m
	add_child(m)
	m.closed.connect(func():
		modal = null
		apply_theme())

func leave():
	if leaving:
		return
	var host = g.get("exchange")
	if host != null and host.has_method("undock"):
		leaving = host.undock()

# ------------------------------------------------------- launch (v0.28)

## The berthed hull you fly ({room, hull, p, ...} from bays), or null.
func flown_bay():
	for b in bays:
		if int(b.hull) == int(g.S.hull_id):
			return b
	return null

## The bay console of the ship you fly, or null.
func bay_station():
	var b = flown_bay()
	if b == null:
		return null
	for s in stations:
		if str(s.kind) == "bay" and int(s.room) == int(b.room):
			return s
	return null

## The lift down to your hangar in the bay of the ship you fly, or null.
func lift_station():
	var b = flown_bay()
	if b == null:
		return null
	for s in stations:
		if str(s.kind) == "board" and int(s.room) == int(b.room):
			return s
	return null

## You can fly out from here: the ship you fly sits in one of the bays.
func can_launch() -> bool:
	return flown_bay() != null

## Launch from your ship's bay (v0.62): down to your hangar seated at the
## helm, where the space door runs its sequence and you fly out through it.
func start_launch() -> bool:
	if launch >= 0.0 or not can_launch():
		return false
	if ship != null:
		# v0.179 the gallery: up from the pilot seat, out through the roof
		if modal != null and is_instance_valid(modal):
			modal.queue_free()
			modal = null
		player.seated = true
		player.p = ship.seat_p
		launch = 0.0
		baked_scale = Vector2.ZERO          # the cutaway deck goes with the ship
		if g.get("hold") != null:
			g.hold.seen = {}
		g.audio.play("tick", Vector2.ZERO)
		if g.smoke:
			launch = 1.0
		return true
	return board(true)

## The lift down to your own hangar (hangar.gd home mode): out at its lift
## to walk aboard, or (launch) seated at the helm, straight into the launch.
func board(launch_now := false) -> bool:
	if leaving or not can_launch():
		return false
	if modal != null and is_instance_valid(modal):
		modal.queue_free()
		modal = null
	var host = g.get("exchange")
	if host == null or not host.has_method("board_home"):
		return false
	if launch_now:
		launch = 0.0
	leaving = host.board_home(launch_now)
	if not leaving:
		launch = -1.0
	g.audio.play("tick", Vector2.ZERO)
	return leaving

## How far the hull you fly has lifted out of its bay (0 parked, 1 gone).
func lift_k() -> float:
	if launch >= 0.0:
		var l := maxf(0.0, launch - 0.2) / 0.8        # once the roof is open
		return l * l * l
	if arrive >= 0.0:
		var a := maxf(0.0, 0.88 - arrive) / 0.88      # then it settles
		return a * a
	return 0.0

## v0.183 the base has moved: you're in it at its new station, in the hub.
func moved_home():
	var host = g.get("exchange")
	if host == null or host.node != self:
		return
	var wi: int = g.base.base_wi()
	g.travel(wi)
	host._swap(host.BASE, {"wi": wi, "home": true, "label": "HOME BASE", "sub": ""})

## The base layout changed (planner): rebuild the scene in place.
func relayout():
	var host = g.get("exchange")
	if host != null and host.node == self:
		var o: Dictionary = opts.duplicate()
		var p: Vector2 = player.p
		host._swap(host.BASE, o)
		var nn = host.node
		if nn != null and nn.has_method("room_at") and nn.floor_at(p) and not nn.blocked(p, 6.0):
			nn.player.p = p
			nn.cam = p

## The museum has a new expansion (museum_ui.gd): the curator shows you in.
func museum_grown():
	relayout()
	var nn = g.exchange.node
	if nn != null and nn != self and nn.museum != null:
		var q: Vector2 = nn.museum.pl.stand
		nn.player.p = nn.museum.at(q.x, q.y)
		nn.player.seated = false
		nn.cam = nn.player.p

# ----------------------------------------------------------------- draw

func draw_statics(v, r: Dictionary):
	for st in r.statics:
		v.put(st[0], st[1], st[2], 1.01 if str(r.key) == "museum" else 1.0, tint(st[3]), st[4], st[5])      # so wide a floor shows hairlines between its slabs
	if ship != null and int(r.id) == ship_room and arrive < 0.0 and launch < 0.0:
		ship.draw_statics(v)
	if lit == null:
		var c := (Vector2(r.rect.position) + Vector2(r.rect.size) * 0.5) * T
		v.add_light(c, 50.0, 220.0 + float(r.rect.size.x) * 6.0, Color(1.0, 0.9, 0.75), 0.8)

## Walls (their own layer, under everything that stands in the rooms).
func draw_walls(v):
	for w in walls:
		if visible_at(w[1], 60.0, 20.0):
			v.put(w[0], w[1], w[3], 1.0, Color(0, 0, 0, 1), 0.0, w[2])
	for l in nearest_lamps(6):
		v.add_light(l, 50.0, 210.0, Color(1.0, 0.9, 0.75), 0.75)

func draw_wood_walls(v):
	for w in wwalls:
		if visible_at(w[1], 60.0, 20.0):
			v.put(w[0], w[1], w[3], 1.0, Color(0, 0, 0, 1), 0.0, w[2])

func nearest_lamps(n: int) -> Array:
	if lit != null:
		return []          # painted into the light map instead
	var ls := lamps.duplicate()
	ls.sort_custom(func(a, b): return a.distance_to(player.p) < b.distance_to(player.p))
	return ls.slice(0, n)

## The rooms that rest at a low light until you walk in (art/air.gd).
func air_rooms() -> Array:
	return rooms.map(func(r): return [Rect2(Vector2(r.rect.position) * T, Vector2(r.rect.size) * T), str(r.key)])

## The base floats in space: the system's own sky behind it (art/air.gd).
func air_sky() -> Dictionary:
	return {"dark": 0.2, "hide": [sky]}

## The same sky without its movement, where Atmosphere is light or off: drawn
## for a few frames, until the nebula's picture is in, then left alone.
const SKY_SETTLES := 8
func draw_sky():
	sky_drawn += 1
	g.bg.look_out(sky, Rect2(Vector2.ZERO, bg.size), Vector2.ZERO, 0.0)
	sky.draw_rect(Rect2(Vector2.ZERO, bg.size), Color(0.0, 0.0, 0.01, 0.2))

## Narrow gaps between two rooms are the inside of the base: they stay dark.
## Wider ones are open to space.
const SHAFT_MOST := 6
func find_shafts():
	var all := Rect2i((bounds_w.position / T).round(), (bounds_w.size / T).round())
	for y in range(all.position.y, all.end.y):
		for x in range(all.position.x, all.end.x):
			var q := Vector2i(x, y)
			if not tiles.has(q) and (shut_in(q, Vector2i.RIGHT) or shut_in(q, Vector2i.DOWN)):
				shafts.append(q)

## Floor both ways along d from an empty tile, no more than SHAFT_MOST apart?
func shut_in(q: Vector2i, d: Vector2i) -> bool:
	var a := 1
	while a <= SHAFT_MOST and not tiles.has(q - d * a):
		a += 1
	var b := 1
	while a + b - 1 <= SHAFT_MOST and not tiles.has(q + d * b):
		b += 1
	return a + b - 1 <= SHAFT_MOST

## Glass in the roofs of the rooms you live in: where the sun comes down.
const SKYLIGHTS := {"quarters": [Vector2(0.62, 0.66), Vector2(44, 40)], "hydro": [Vector2(0.5, 0.42), Vector2(26, 46)],
	"trophy": [Vector2(0.56, 0.56), Vector2(34, 38)], "hire": [Vector2(0.5, 0.6), Vector2(34, 34)]}
func air_skylights() -> Array:
	var out := []
	for r in rooms:
		if hub and SKYLIGHTS.has(str(r.key)):
			var s: Array = SKYLIGHTS[str(r.key)]
			out.append([(Vector2(r.rect.position) + Vector2(r.rect.size) * s[0]) * T, s[1]])
	return out

func visible_at(p: Vector2, r: float, h := 0.0) -> bool:
	var q := p - Vector2(0, h * vox.view_tan)
	return view_rect.grow(r).has_point(q)

## Things you drop (floor_items.gd) stay at your base for good, or aboard
## your ship when you drop them on its deck.
func floor_areas() -> Array:
	return ["base", "ship:%d" % int(g.S.hull_id)] if ship != null else ["base"]

func floor_area() -> String:
	if ship != null and ship.on_deck(player.p):
		return "ship:%d" % int(g.S.hull_id)
	return "base"

func draw_room(v):
	if g != null and g.get("dropped") != null:
		var hl = near.get("it") if near is Dictionary else null
		for a in floor_areas():
			g.dropped.draw(v, str(a), floor_z, hl, visible_at)
	var sleeper := int(bed[0]) if not bed.is_empty() and asleep() else -1
	for i in range(props.size()):
		var pr: Array = props[i]
		if visible_at(pr[1], 90.0, 20.0):
			var nm := moves.skin_at(pr[0], pr[1], pr[2], float(pr[6]), tint(pr[3]), pr[4], pr[5])
			v.put("vx_at_bed_sleep" if i == sleeper else nm, pr[1], pr[2], float(pr[6]), tint(pr[3]), pr[4], pr[5])
	moves.draw_seen(v)
	# hulls in their bays
	var lk := lift_k()
	for b in bays:
		if bool(b.get("deck", false)) and arrive < 0.0 and launch < 0.0 and (cut == null or not cut.whole()):
			ship.draw_live(v, self)          # close by or aboard: the deck in the cut-open hull
			continue
		if not bool(b.get("below", false)) and visible_at(b.p, 300.0 + LIFT_H):
			var up := 0.0
			var sc := float(b.scale)
			if lk > 0.0 and int(b.hull) == int(g.S.hull_id):
				up = lk * LIFT_H
				sc *= 1.0 + lk * 0.35
				v.add_light(b.p, 40.0, 160.0, Color(1.0, 0.7, 0.4), 0.9 * (1.0 - lk))
			var bp: Vector2 = b.p
			if hub:
				bp = gallery_p(b)
				var gu := gallery_up(b)
				if gu > 0.0:
					up += gu
					sc *= 1.0 + gu / 400.0
			var ord := float(bp.y) + up
			if lk > 0.0 and int(b.hull) == int(g.S.hull_id) and up > ROOF_Z:
				ord = 1.0e6 + 1.0        # out through the roof
			var wings := 1.0 - smoothstep(0.02, 0.3, lk) if int(b.hull) == int(g.S.hull_id) else 1.0      # folded in the bay, out as it lifts
			var mine: bool = int(b.hull) == int(g.S.hull_id) and g.get("vworld") != null
			Parts.put_hull(v, str(b.model), bp, float(b.get("ang", 0.0)), sc, v.engines(tint(int(b.slot)), Voxel.ENGINES_IDLE), 4.0 + up, ord, g.vworld.fit.parts.parked(wings) if mine else Parts.state(wings))
			if hub and ship != null and (launch >= 0.0 or arrive >= 0.0) and int(b.hull) == int(g.S.hull_id):
				draw_lift(v, b, bp, sc, up, ord)
			else:
				Gear.draw(v, str(b.model), bp, float(b.get("ang", 0.0)), sc, 1.0, up, 0.0, ord, tint(int(b.slot)))
			var lc := Color(1.0, 0.8, 0.55)
			if hub:
				# bay lights in the ship's own paint, brighter as you walk past
				lc = Refit.paint_color(g.S, int(b.hull)).lerp(Color.WHITE, 0.45)
				var near_k := clampf(1.0 - player.p.distance_to(b.p) / 260.0, 0.0, 1.0)
				v.add_light(b.p + Vector2(0, 30), 60.0, 220.0, lc, 0.45 + near_k * 0.5)
			else:
				v.add_light(b.p + Vector2(0, 30), 60.0, 220.0, lc, 0.6)
	if ship != null and (launch >= 0.0 or arrive >= 0.0):
		draw_roof(v)
	port.draw(v)
	# the paint bay: your ship turning slowly in the booth, in its paint
	for ps in paint_spot:
		var pp: Vector2 = ps[0]
		if visible_at(pp, 100.0):
			var m2 := "vx_ship_" + str(g.db.hull(int(g.S.hull_id)).key)
			var s2 = v.sprite(m2)
			if s2 != null:
				Parts.put_hull(v, m2, pp, PI * 0.5 + sin(t * 0.25) * 0.5, minf(90.0 / (Voxel.dims(s2).x * V), 1.0), tint(PAINT_SLOT), 8.0 + depth.rise(pp), pp.y + 0.5, Parts.state())
			v.add_light(pp, 30.0, 100.0, paint_col(), 0.7)
	if bench != null and visible_at(bench.p, 90.0, 30.0):
		bench.draw(v, t, depth.rise(bench.p), tint(bench.slot))
	if cargo != null:
		cargo.draw(v, t)
	if tank != null and visible_at(tank.p, 120.0):
		tank.draw(v)
	for q in players:
		if visible_at(q.p, 120.0):
			q.draw(v)
	if museum != null:
		museum.draw(v)
	draw_armoury(v)
	draw_storage(v)
	draw_trophies(v)
	draw_decor(v)
	if decor_ui != null:
		decor_ui.draw(v)
	# range targets
	for tg in targets:
		if float(tg.down) <= 0.0 and visible_at(tg.p, 30.0):
			v.put("vx_chr_guard_idle", tg.p, PI, 1.0, tint(NPC_SLOT), 0.0, tg.p.y + 0.1)
		elif float(tg.down) > TARGET_DOWN - 0.15:
			v.put("vx_chr_guard_idle", tg.p, PI, 1.0, Color(float(NPC_SLOT) / 255.0, 0, 1.0, 1), 0.0, tg.p.y + 0.1)
	# people
	for n in npcs:
		if not visible_at(n.p, 30.0):
			continue
		if n.has("bot"):
			Bots.draw_npc(v, n, player.p, t, floor_z(n.p))
			continue
		var m2 := str(n.model)
		var bob := 0.0
		if m2 == "vx_int_loader_bot":
			bob = absf(sin(t * 2.0 + float(n.t))) * 1.5
		var face: float = float(n.face) + sin(t * 0.4 + float(n.t)) * 0.25
		v.put(m2, n.p, face, 1.0, tint(int(n.slot)), bob + floor_z(n.p), n.p.y + 0.1)
	if mates != null:
		mates.draw(v)
	if pets != null:
		pets.draw(v)
	if buddy != null:
		buddy.draw(v)
	if g.get("guided") != null:
		g.guided.draw_bot(v, self)
	var pose := "idle" if not player.moving else Gait.pose(float(player.walk), true)
	if pets != null and pose == "idle" and pets.pose() != "":
		pose = pets.pose()
	if in_range():
		pose = "aim" if pose == "idle" else "aim_" + pose
	var bz := Gait.bounce(float(player.walk), player.moving)
	if arrive < 0.0 and launch < 0.0 and not asleep():      # aboard while landing or launching; in bed
		var pz := bz + floor_z(player.p)
		var order: float = player.p.y + 0.1
		if bool(player.seated):
			pose = "idle"
			pz = floor_z(player.p) + 3.0
			order = player.p.y - 1.0
		skid.draw(v, pz, order, pose)
	bank.draw(v, view_rect)
	bank.light(v, player.p)
	# lights: the nearest lamps, the spot you're at, the lift, the holo tables
	for l in nearest_lamps(6):
		v.add_light(l, 50.0, 210.0, Color(1.0, 0.9, 0.75), 0.75)
	for hp2 in holo_tables:
		v.add_light(hp2, 26.0, 90.0, Color(0.3, 0.9, 1.0), 0.9 + 0.2 * sin(t * 3.0))
	if editor_at != Vector2.INF:
		v.add_light(editor_at, 26.0, 120.0, Color(0.36, 0.9, 1.0), 0.9)
	if near is Dictionary:
		v.add_light(reach.centre(near) if near.has("room") else near.p, 20.0, 60.0, Color(0.45, 0.95, 1.0), 1.0)

## The hall of armour: a gun in each bay of the walls, a suit standing in
## each pod, your drawn gun as a hologram over the plinth.
func draw_armoury(v):
	if arm_walls.is_empty() and stand_spots.is_empty() and head_spots.is_empty():
		return
	if arm_art != null and visible_at(arm_art, 60.0, 30.0):
		v.put("vx_at_art", arm_art, 0.0, 1.0, tint(slot_of("armoury")), 16.0, arm_art.y)
	var show: Dictionary = g.home.armoury_display()
	var tn := tint(slot_of("armoury"))
	var lit_kind := str(near.kind) if near != null else ""
	var lit_i := int(near.i) if near != null and near.has("i") else -1
	var keys := func(list: Array) -> Array: return list.filter(func(i): return int(i) < show.guns.size()).map(func(i): return show.guns[int(i)])
	for wa in arm_walls:
		if visible_at(wa[0], 60.0, 30.0):
			Armoury.draw_wall(v, wa[0], keys.call(wa[2]), tn, 0.0, wa[1], wa[2].find(lit_i) if lit_kind == "gun_bay" else -1)
	for ba in arm_boards:
		if visible_at(ba[0], 80.0, 40.0):
			Armoury.draw_board(v, ba[0], keys.call(ba[2]), tn, 0.0, ba[1], ba[2].find(lit_i) if lit_kind == "gun_bay" else -1)
	for k in range(head_spots.size()):
		var hs: Array = head_spots[k]
		if visible_at(hs[0], 90.0, 90.0):
			g.giants.draw_figure(v, hs[0], depth.rise(hs[0]), g.giants.figure(hs[2]), hs[1], lit_kind == "giant_head" and lit_i == k, int(hs[2].get("tier", 0)) >= 5, t)
	for sp in stand_spots:
		if not visible_at(sp[0], 40.0, 40.0):
			continue
		var i := int(sp[2].i)
		var lift: float = depth.rise(sp[0])
		if sp[2].rare:
			Armoury.draw_rare(v, sp[0], sp[2].e, tn, lift, sp[1], lit_kind == "pod" and lit_i == i)
		else:
			Armoury.draw_pod(v, sp[0], sp[2].e, tn, lift, sp[1], lit_kind == "pod" and lit_i == i)
		if pod_flash is Array and int(pod_flash[0]) == i:
			Armoury.draw_flash(v, sp[0], lift, float(pod_flash[1]))
	for hp in holo_plinths:
		if not visible_at(hp, 60.0, 30.0):
			continue
		v.put("vx_arm_plinth", hp, 0.0, 1.0, tn, 0.0, hp.y)
		var m := "vx_int_gun_" + str(g.personal.gun().get("key", "pistol")) + GunMods.tag(g.personal.gun())
		if v.has_sprite(m):
			v.put(m, hp, t * 0.8, 1.8, Color(0, 0, 0.18 + 0.1 * sin(t * 3.0), 1), 16.0 + sin(t * 1.5) * 1.5, hp.y + 0.5)
		v.add_light(hp, 24.0, 70.0, Armoury.CYAN, 0.9)

## A crate for every stored thing and every delivery that's landed.
func draw_storage(v):
	if crate_spots.is_empty():
		return
	var n: int = g.home.items().size() + g.home.stored_equipment().size()
	var kinds := ["vx_int_crate_2x2", "vx_int_crate_1x2", "vx_int_cargo_box_small", "vx_int_crate_1x1"]
	for i in range(mini(n, crate_spots.size())):
		var cs: Array = crate_spots[i]
		if visible_at(cs[0], 30.0):
			v.put(kinds[i % kinds.size()], cs[0], 0.0, 1.0, tint(slot_of("storage")), 0.0, cs[1])

func draw_trophies(v):
	if trophy_spots.is_empty():
		return
	var tr: Array = g.home.trophies()
	var holos := ["vx_holo_laser", "vx_holo_engine", "vx_holo_cargo", "vx_holo_refine", "vx_holo_range", "vx_holo_droneTech", "vx_holo_fleetPower", "vx_holo_tractor"]
	var cols := [Color("#c8c8c8"), Color("#cd7f32"), Color("#d8d8e8"), Color("#ffcf4a")]
	for i in range(trophy_spots.size()):
		var ts: Dictionary = trophy_spots[i]
		if not visible_at(ts.p, 40.0):
			continue
		v.put("vx_int_pedestal", ts.p, 0.0, 1.0, tint(slot_of("trophy")), depth.rise(ts.p), ts.p.y)
		if i >= tr.size():
			continue
		var tp: Dictionary = tr[i]
		var m: String = holos[i % holos.size()]
		if str(tp.kind) == "kills":
			m = "vx_ship_hound"
		elif str(tp.kind) == "giant":
			m = str(tp.get("model", "vx_gb_worm_jaw"))
		elif str(tp.kind) == "contracts":
			m = "vx_int_loot_crate_rare"
		var s = v.sprite(m)
		var sc := 1.0
		if s != null:
			sc = 14.0 / maxf(Voxel.dims(s).x, Voxel.dims(s).y)
		v.put(m, ts.p, t * 0.7 + i, sc, Color(0, 0, 0.1, 1), 9.0 + depth.rise(ts.p) + sin(t * 2.0 + i) * 1.2, ts.p.y + 0.2)
		v.add_light(ts.p, 18.0, 40.0, cols[clampi(int(tp.tier), 0, 3)], 0.8)

## Decor placed on a room's free spots: the item's key is its sprite.
func draw_decor(v):
	for d in g.home.lay().decor:
		var r: Dictionary = room_by_id.get(int(d.get("room", -1)), {})
		if r.is_empty():
			continue
		var p := at(r, float(d.x) + 0.5, float(d.y) + 0.5)
		if visible_at(p, 40.0) and v.has_sprite(str(d.key)):
			v.put(str(d.key), p, 0.0, 1.0, tint(int(r.slot)), depth.rise(p), p.y)

## Holo map over the ops table, bullets and sparks (room space).
func draw_fx():
	var vt: float = vox.view_tan
	reach.draw(fx, t)
	if gantry != Vector3.ZERO:
		draw_gantry(vt)
	if hub_holo != Vector2.INF and visible_at(hub_holo, 120.0):
		draw_hub_holo(hub_holo - Vector2(0, (30.0 + depth.rise(hub_holo)) * vt), vt)
	for hp in holo_tables:
		if hp == hub_holo or not visible_at(hp, 80.0):
			continue
		var c: Vector2 = hp - Vector2(0, (22.0 + depth.rise(hp)) * vt)
		var rr := 34.0
		fx.draw_circle(c, rr, Color(0.2, 0.8, 1.0, 0.08))
		fx.draw_arc(c, rr, 0.0, TAU, 48, Color(0.3, 0.9, 1.0, 0.5), 1.0)
		fx.draw_arc(c, rr * 0.6, t * 0.4, t * 0.4 + TAU * 0.8, 36, Color(0.3, 0.9, 1.0, 0.35), 0.8)
		var hr := RandomNumberGenerator.new()
		hr.seed = 33
		var pts: Array = []
		for i in range(14):
			var a := hr.randf() * TAU + t * 0.05
			var d := sqrt(hr.randf()) * rr * 0.9
			pts.append(c + Vector2.from_angle(a) * d)
		for i in range(pts.size() - 1):
			if i % 3 != 2:
				fx.draw_line(pts[i], pts[i + 1], Color(0.3, 0.9, 1.0, 0.25), 0.6)
		for i in range(pts.size()):
			var pulse := 0.6 + 0.4 * sin(t * 3.0 + i)
			fx.draw_circle(pts[i], 1.6, Color(0.6, 0.95, 1.0, pulse))
		fx.draw_circle(pts[0], 3.0, Color(1.0, 0.75, 0.3, 0.5 + 0.5 * sin(t * 5.0)))
	for ps in paint_spot:
		if visible_at(ps[0], 100.0):
			draw_spray(ps, vt)
	if sleep_t >= 0.0:
		draw_sleep(vt)
	for b in bullets:
		var q: Vector2 = b.p - Vector2(0, 21.0 * vt)
		fx.draw_line(q, q - (b.v as Vector2).normalized() * 10.0, Color(1.0, 0.85, 0.5), 1.2)
	for s in sparks:
		var q2: Vector2 = s.p - Vector2(0, 20.0 * vt)
		fx.draw_circle(q2, 6.0 * float(s.t) / 0.4, Color(1.0, 0.8, 0.4, float(s.t) / 0.4))

## A hull's paint in a tint slot; factory finish is the makers' orange trim.
func coat(slot: int, hi: int):
	if not Refit.paint_into(vox, slot, g.S, hi):
		vox.set_tint(slot, Color("#e0631c"), Color("#b84a16"))

## v0.181 after a repaint: the booth's ship and the flown ship's bay.
func repaint():
	var hi := int(g.S.hull_id)
	coat(PAINT_SLOT, hi)
	coat(int(BAY_SLOTS[0]), hi)

## The colour your ship is painted (the paint bay's mist and light).
func paint_col() -> Color:
	return Refit.paint_color(g.S, int(g.S.hull_id))

## v0.181 the paint robots' spray: a fine mist in your ship's colour, in
## short bursts from each arm towards the hull.
func draw_spray(ps: Array, vt: float):
	var col := paint_col()
	var c: Vector2 = ps[0] - Vector2(0, 14.0 * vt)
	for side in [1, 2]:
		var on := fmod(t + float(side) * 1.3, 3.2) < 1.6
		if not on:
			continue
		var a: Vector2 = ps[side] - Vector2(0, 46.0 * vt)
		for k in range(14):
			var u := fmod(t * 1.7 + float(k) * 0.071 + float(side) * 0.37, 1.0)
			var sp := Vector2(sin(float(k) * 12.9898) * 8.0, cos(float(k) * 78.233) * 6.0) * u
			fx.draw_circle(a.lerp(c, u * 0.8) + sp, 1.0 + u * 2.2, Color(col, 0.45 * (1.0 - u)))

## v0.179 the roof over your ship's bay opens for a launch or a landing:
## two leaves slide back into a rectangular frame (vx_bd_roof_*, voxel
## models) high over the bay, and the hull goes up or comes down through it.
const ROOF_Z := 96.0
const ROOF_OPEN := Vector2(81.0, 108.0)   # half its opening at scale 1, world units (docking.py ROOF)
func draw_roof(v):
	var b = flown_bay()
	if b == null:
		return
	var open := smoothstep(0.07, 0.25, launch) if launch >= 0.0 else 1.0 - 0.6 * smoothstep(0.74, 0.88, arrive)
	# the roof is cut away while you walk about: it slides into view to open,
	# and out of it again once you are down
	var away := 1.0 - smoothstep(0.0, 0.07, launch) if launch >= 0.0 else smoothstep(0.88, 1.0, arrive)
	var sz: Vector2 = v.size_of(str(b.model)) * float(b.scale)
	var sc := maxf(sz.x / ROOF_OPEN.y, sz.y / ROOF_OPEN.x) * 0.5 * 1.12      # she stands nose north, with room to spare
	v.put("vx_bd_roof_%d" % clampi(int(round(open * 9.0)), 0, 9), b.p, 0.0, sc, tint(TRIM_SLOT), ROOF_Z + 700.0 * away, 1.0e6 - 1.0)
	v.put("vx_bd_roof_rim", b.p, 0.0, sc, tint(TRIM_SLOT), ROOF_Z + 700.0 * away, 1.0e6)
	for i in range(2):
		v.add_light((b.p as Vector2) + Vector2.from_angle(t * 3.0 + i * PI) * ROOF_OPEN * sc, 50.0, 130.0, Color(1.0, 0.7, 0.25), 1.1)

## Landing gear, thrusters and vapour as the hull you fly lifts out of its
## bay or sets down in it. up: its height over where it parks.
func draw_lift(v, b: Dictionary, bp: Vector2, sc: float, up: float, order: float):
	var m := str(b.model)
	var ang := float(b.get("ang", 0.0))
	var out := launch >= 0.0
	var gear := 1.0 - smoothstep(20.0, 110.0, up)
	var jets := smoothstep(0.1, 0.24, launch) if out else 1.0 - smoothstep(0.84, 0.92, arrive)
	Gear.draw(v, m, bp, ang, sc, gear, up, 0.0, order, tint(int(b.slot)))
	Gear.jets(v, m, bp, ang, sc, up, 0.0, order, jets, t)
	Gear.burn(v, m, bp, ang, sc, 4.0 + up, order, Gear.IDLE * jets, t)          # straight up and down: the jets carry it

## The vapour the jets roll out over the bay floor, and the struts' breath.
func step_lift(dt: float):
	port.step(dt)
	if arrive < 0.0 and launch < 0.0:
		return
	var b = flown_bay()
	if b == null:
		return
	var up := lift_k() * LIFT_H
	var r: float = vox.size_of(str(b.model)).x * float(b.scale)
	lift_t -= dt
	if lift_t <= 0.0 and up < 60.0 and (launch > 0.14 or (arrive >= 0.0 and arrive < 0.84)):
		lift_t = 0.5
		port.wash(b.p, 0.0, r * 0.85, 1.4, 0.45)
	if arrive >= 0.84 and arrive - dt / ARRIVE_T < 0.84:
		g.audio.play("clamp", Vector2.ZERO)
		port.wash(b.p, 0.0, r * 0.95, 1.6, 0.3)
		for l in Gear.stand(vox, str(b.model), b.p, float(b.get("ang", 0.0)), float(b.scale)):
			port.vent(l[2], 7.0, float(l[1]) + 0.9, 0.35 * float(b.scale), 0.8)

## Sleeping: the room dims to night, a few z's drift up off the pillow.
func draw_sleep(vt: float):
	var k := sleep_t
	var dark := clampf(k / 0.25, 0.0, 1.0) * clampf((1.0 - k) / 0.25, 0.0, 1.0)
	dark = dark * dark * (3.0 - 2.0 * dark)
	fx.draw_rect(view_rect.grow(40.0), Color(0.01, 0.015, 0.04, 0.82 * dark))
	if asleep():
		var head: Vector2 = (bed[2] as Vector2) + Vector2(-9, -12) - Vector2(0, (18.0 + depth.rise(bed[2])) * vt)
		var font := ThemeDB.fallback_font
		for i in range(3):
			var u := fmod(t * 0.45 + i / 3.0, 1.0)
			var zp := head + Vector2(6.0 + u * 10.0 + sin(u * 6.0 + i) * 2.0, -u * 26.0)
			fx.draw_string(font, zp, "z", HORIZONTAL_ALIGNMENT_LEFT, -1, int(6 + u * 6), Color(0.85, 0.92, 1.0, sin(u * PI) * 0.9))

## The cables from the gantry's hoist (deck_depth.gd draws it and its truss)
## to a ship it carries along the row.
func draw_gantry(vt: float):
	for bb in bays:
		if bb.has("gk"):
			var gp := gallery_p(bb)
			var top := gp - Vector2(0, (gallery_up(bb) + 30.0) * vt)
			var hook := Vector2(gp.x, gantry.z - DeckDepth.HOIST_Z * vt)
			fx.draw_line(hook, top, Color(0.75, 0.85, 0.95, 0.8), 1.2)
			fx.draw_line(hook + Vector2(-5, 0), hook + Vector2(5, 0), Color(0.75, 0.85, 0.95, 0.9), 2.0)

## The hub's hologram: the galaxy as a tilted, slowly turning disc of
## stars and lanes, your base's system warm, systems with jobs for you
## pinned amber, the tracked job's red and pulsing, scan rings round it.
func draw_hub_holo(c: Vector2, vt: float):
	# the light ring set into the floor round the table, and its dais glow
	var fc := c + Vector2(0, 30.0 * vt)
	var cy := Color(0.35, 0.9, 1.0)
	for k in range(2):
		var rad := Vector2(3.6, 2.9) * T * (1.0 + k * 0.06)
		var fl := PackedVector2Array()
		for i in range(65):
			var a := float(i) / 64.0 * TAU
			fl.append(fc + Vector2(cos(a) * rad.x, sin(a) * rad.y))
		fx.draw_polyline(fl, Color(cy, 0.5 - k * 0.3 + 0.08 * sin(t * 2.0)), 2.0 - k)
	var dais := PackedVector2Array()
	for i in range(40):
		var a2 := float(i) / 40.0 * TAU
		dais.append(fc + Vector2(cos(a2) * 2.2 * T, sin(a2) * 1.6 * T))
	fx.draw_colored_polygon(dais, Color(0.3, 0.85, 1.0, 0.07))
	var rr := 46.0
	var sq := clampf(vt, 0.35, 0.8)          # the disc lies flat: squash it
	var cyan := Color(0.35, 0.9, 1.0)
	var rot := t * 0.06
	var pt := func(u: Vector2) -> Vector2:
		var v := u.rotated(rot)
		return c + Vector2(v.x, v.y * sq) * rr
	# glow, rim, rotating scan ring
	fx.draw_circle(c, rr * 1.05, Color(0.2, 0.75, 1.0, 0.06))
	for k in range(3):
		var a0 := t * (0.5 + k * 0.2) + k * 2.0
		var pts := PackedVector2Array()
		for i in range(25):
			var a := a0 + float(i) / 24.0 * TAU * (0.35 + k * 0.15)
			pts.append(c + Vector2(cos(a), sin(a) * sq) * rr * (1.0 + k * 0.08))
		fx.draw_polyline(pts, Color(cyan, 0.45 - k * 0.12), 1.0)
	var ring := PackedVector2Array()
	for i in range(49):
		var a := float(i) / 48.0 * TAU
		ring.append(c + Vector2(cos(a), sin(a) * sq) * rr)
	fx.draw_polyline(ring, Color(cyan, 0.55), 1.0)
	# lanes and stars
	for l in holo_lanes:
		if l[0] < holo_stars.size() and l[1] < holo_stars.size():
			fx.draw_line(pt.call(holo_stars[l[0]][0]), pt.call(holo_stars[l[1]][0]), Color(cyan, 0.18), 0.6)
	var jobs := {}
	var tracked := -1
	if g.get("marks") != null:
		for tg in g.marks.targets():
			jobs[int(tg.si)] = true
		var tk: Dictionary = g.marks.tracked()
		if not tk.is_empty():
			tracked = int(tk.si)
	var home: int = g.db.system_of(g.base.base_wi())
	for s in holo_stars:
		var p: Vector2 = pt.call(s[0])
		var si: int = int(s[1])
		var tw := 0.55 + 0.45 * sin(t * 2.0 + si * 1.7)
		fx.draw_circle(p, 1.3, Color(0.7, 0.95, 1.0, 0.5 + 0.4 * tw))
		if si == home:
			fx.draw_circle(p, 2.6, Color(1.0, 0.78, 0.4, 0.9))
			fx.draw_arc(p, 5.0, 0.0, TAU, 16, Color(1.0, 0.78, 0.4, 0.5), 0.8)
		if jobs.has(si):
			var pin := Color(1.0, 0.25, 0.22) if si == tracked else Color(1.0, 0.72, 0.3)
			var up := p - Vector2(0, 9.0)
			fx.draw_line(p, up, Color(pin, 0.7), 0.8)
			fx.draw_circle(up, 2.2, pin)
			if si == tracked:
				var k2 := fmod(t * 0.8, 1.0)
				fx.draw_arc(p, 3.0 + k2 * 10.0, 0.0, TAU, 20, Color(pin, 1.0 - k2), 1.0)
	# a column of light from the table to the disc
	fx.draw_line(c + Vector2(0, 30.0 * vt), c, Color(cyan, 0.25), 6.0)
	fx.draw_line(c + Vector2(0, 30.0 * vt), c, Color(cyan, 0.5), 1.5)

## Screen position of a room point at a height above the floor.
func to_screen(p: Vector2, h := 0.0) -> Vector2:
	return world.position + (p - Vector2(0, h * vox.view_tan)) * world.scale
