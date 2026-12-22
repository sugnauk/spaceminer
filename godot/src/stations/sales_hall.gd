extends Node2D
## The Ship Sales Hall (v0.25, ticket #57): a huge walkable showroom where
## every hull in the game is on show. Six brand zones line a central nave,
## three a side (Optimus, Atlas and Corvane in warm amber light on the west,
## WarTech, Helix and Umbra in cool light on the east). Each zone has its
## maker's best S and M hulls at full size on lit display plinths, with spec
## terminals beside them, and holograms of the rest of its range on holo
## pads (collaborations show in both makers' zones). The capital ships (XL
## and X) are far too big for any hall, so they float as a giant cycling
## hologram over a projector in the middle of the nave. The sales desk and
## its salesperson stand by the doors; a mezzanine with the makers' lounges
## runs along the back wall under tall windows onto space, with brand
## banners hanging from the ceiling.
##
## Walk up to a ship or hologram and press E for the deal panel: Buy, Rent,
## Upgrade, Insure and Customise (sales_ui.gd). Renting goes through
## g.purchases.rentals (src/core/rentals.gd).
##
## Scale: people are built at CHAR_M metres per voxel and ships per class
## (CLASS_M), so a full-size display is drawn at CLASS_M / CHAR_M times its
## model: an M-class hull is three times a small one's voxel size and
## dwarfs the shoppers walking round it.
##
## Drawing: the same fixed 65-degree camera and voxel shader as the exchange.
## The polished floor, light pools, windows and banners are flat 2D layers
## under and over the voxel layer (cheap at this size, and the floor can
## glow); holograms are voxel layers inside CanvasGroups whose shader turns
## them into cyan, translucent scanlined light.
##
## Entered with SalesHall.enter(g) (game.gd sales_hall_enter()): from a
## docked station it replaces the concourse or hangar through the exchange
## host; from anywhere else it is the "sales_hall" scene mode. The lift by
## the doors goes back to the concourse (or out, as a scene mode). Two more
## lifts are set into the mezzanine wall either side of the grand stair, at
## the head of the nave behind the capital stage; each has a floor picker for every floor of the station and the hangar.
##
## Room space: world units, +x east, +y south (toward the camera). Tiles are
## T = 24 wu; voxels V = 1.5 wu.

const Voxel := preload("res://src/art/voxel.gd")
const FootZoom := preload("res://src/onfoot/foot_zoom.gd")
const Clutter := preload("res://src/art/clutter.gd")
const Vary := preload("res://src/art/vx_vary.gd")
const Refit := preload("res://src/core/refit.gd")
const Follow := preload("res://src/onfoot/companion_follow.gd")
const SalesUI := preload("res://src/stations/sales_ui.gd")
const Exchange := preload("res://src/stations/exchange.gd")
const SalesDepth := preload("res://src/stations/sales_depth.gd")
const SCENE := "res://src/stations/sales_hall.tscn"

const T := 24.0
const V := 1.5
const W := 150                  # hall width (tiles)
const H := 92                   # hall depth (tiles)
const DECK_D := 11              # mezzanine: rows 0..10
const DECK_Z := 36.0            # mezzanine height (24 voxels)
## Stairs up to the mezzanine: [west column, width in tiles] (2 per model).
const STAIRS := [[18, 2], [73, 4], [130, 2]]
const NAVE_X0 := 67             # the central nave, columns 67..82
const NAVE_X1 := 83
const ZONE_W := 63
const ZONE_D := 23
const VIEW_DEG := FootZoom.VIEW_DEG
const SPEED := 132.0
const REACH := 30.0
const CHAR_M := 0.09            # metres per voxel of the people
const CLASS_M := {"S": 0.18, "M": 0.27, "L": 0.45, "XL": 0.72, "X": 1.08}
const MAX_FULL := 31.0 * 24.0   # the longest hull shown at full size (wu)
const PLINTH_H := 9.0           # display plinth height (wu)
const LIFT_P := Vector2(75.0, 90.6)
const DESK_P := Vector2(75.0, 79.0)
const CAP_P := Vector2(75.0, 52.0)
## Two lifts built into the mezzanine wall at the head of the nave, one each
## side of the grand stair, on the capital stage's axis. Each goes to any
## floor of the station (sales_ui.gd LiftPicker).
const STAGE_LIFTS := [Vector2(69.6, 11.9), Vector2(80.4, 11.9)]
const LIFT_SC := 1.25
const CAP_SCALE := 2.1          # vx_int_platform_hero under the capital hologram
const CAP_LEN := 560.0          # capital hologram length (wu)
const BRAND_SLOT := 48          # tint slots 48..53: the six makers
const PAINT_SLOTS := [54, 62, 63]
const HALL_SLOT := 55           # amber hall trim
const COOL_SLOT := 56           # cool trim (holo pads, lift)
const LOUNGES := [14.0, 36.0, 56.0, 94.0, 114.0, 136.0]   # the makers' lounges (x, tiles)
const AMBER := Color(1.0, 0.74, 0.4)
const COOL := Color(0.45, 0.82, 1.0)
const HOLO := Color(0.35, 0.92, 1.0)

## The six makers' zones. side -1: west of the nave, 1: east; row 0..2 north
## to south. col: house colour (content.json / BRANDS.md), light: the zone's
## lamps.
const ZONES := [
	{"brand": "Optimus Heavy Industries", "short": "OPTIMUS", "tag": "HEAVY INDUSTRIES", "col": "#f2c230", "light": "#ffb04a", "side": -1, "row": 0, "emblem": "chevron"},
	{"brand": "Atlas Haulage", "short": "ATLAS", "tag": "HAULAGE", "col": "#6fae5a", "light": "#ffc27a", "side": -1, "row": 1, "emblem": "crate"},
	{"brand": "Corvane Systems", "short": "CORVANE", "tag": "SYSTEMS", "col": "#d8b25a", "light": "#ffd391", "side": -1, "row": 2, "emblem": "crown"},
	{"brand": "WarTech Arms", "short": "WARTECH", "tag": "ARMS", "col": "#c8323a", "light": "#ff7464", "side": 1, "row": 0, "emblem": "blade"},
	{"brand": "Helix Dynamics", "short": "HELIX", "tag": "DYNAMICS", "col": "#7fe6ff", "light": "#86e8ff", "side": 1, "row": 1, "emblem": "helix"},
	{"brand": "Umbra Works", "short": "UMBRA", "tag": "WORKS", "col": "#9a6cff", "light": "#a986ff", "side": 1, "row": 2, "emblem": "eye"},
]

var g
var opts := {}
var vox                         # the hall: props, full-size ships, people
var holo_vox                    # holograms on the pads (under the people)
var cap_vox                     # the capital hologram (over the nave)
var out_vox                     # traffic outside the windows
var world: Node2D
var bg: ColorRect
var floor_layer: Node2D
var pool_layer: Node2D
var space_layer: Node2D
var frame_layer: Node2D
var banner_layer: Node2D
var fx_layer: Node2D
var holo_group: CanvasGroup
var cap_group: CanvasGroup
var holo_mat: ShaderMaterial
var overlay                     # sales_ui.gd Overlay
var modal = null                # the deal or desk panel while open
var t := 0.0
var zoom := 1.5
var zoom_to := 1.5
var fz_seen := FootZoom.level     # pinches arrive through FootZoom (touch, trackpad)
var sy := cos(deg_to_rad(VIEW_DEG))
var vt := tan(deg_to_rad(VIEW_DEG))
var player := {"p": Vector2.ZERO, "face": -PI * 0.5, "walk": 0.0, "moving": false}
var cam := Vector2.ZERO
var displays: Array = []        # {kind: ship/holo/capital, hull, model, p, ang, sc, lift, ...}
var solids: Array = []          # Rect2 blockers
var ovals: Array = []           # [centre, rx, ry, angle] elliptical blockers (plinths, pads)
var props: Array = []           # [model, pos, angle, scale, slot, lift, order]
var lamps: Array = []           # [pos, height, radius, colour, intensity]
var pools: Array = []           # floor light pools: [pos, radius, colour, strength]
var npcs: Array = []
var reps: Array = []            # sales reps: the desk's and one per zone
var traffic: Array = []         # ships drifting past the windows
var near = null                 # a display, {"kind": "desk"} or {"kind": "lift"}
var view_rect := Rect2(0, 0, 4000, 4000)
var flash := 0.0
var leaving := false
var free_later := true          # scenes.gd: we may leave from inside our own call
var rng := RandomNumberGenerator.new()
var buddy
var paint_slot := {}            # hull index -> tint slot of its paint
var font: Font

## Enter the hall: through the exchange host when docked, else as the
## "sales_hall" scene mode. Returns false while something else is running.
static func enter(game, o := {}) -> bool:
	var ex = game.get("exchange")
	if ex != null and ex.get("node") != null:
		if ex.busy():
			return false
		var oo: Dictionary = ex.node.opts.duplicate() if "opts" in ex.node else {}
		oo.merge(o, true)
		oo["zone"] = ""
		oo["arrive"] = false
		if game.smoke:
			ex._swap(SCENE, oo)
			return true
		ResourceLoader.load_threaded_request(SCENE)
		ex._begin(SCENE, oo, "airlock", "SHIP SALES HALL")
		return true
	var sc = game.get("scenes")
	if sc == null or not sc.has_method("register_mode"):
		return false
	if not sc.modes.has("sales_hall"):
		var seq := "airlock" if sc.sequences.has("airlock") else "fade"
		sc.register_mode("sales_hall", {"scene": SCENE, "sequence": seq, "exit_sequence": seq, "keep_sim": true})
	var od := {"label": "SHIP SALES HALL", "sub": "Every hull from all six makers", "wi": int(game.S.current)}
	od.merge(o, true)
	# v0.77: from a capital city's showroom the hall replaces the city scene
	if sc.in_mode() and sc.has_method("switch"):
		return sc.switch("sales_hall", od)
	return sc.enter("sales_hall", od)

func setup(game, o := {}):
	g = game
	opts = o
	rng.seed = 5757 + int(o.get("wi", 0))
	font = g.ui.ui_caps if g.get("ui") != null and g.ui.get("ui_caps") != null else ThemeDB.fallback_font
	var args := OS.get_cmdline_user_args()
	var zi := args.find("--sh-zoom")
	if zi >= 0 and zi + 1 < args.size():
		zoom = float(args[zi + 1])
		zoom_to = zoom
	bg = ColorRect.new()
	bg.color = Color("#04060a")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	world = Node2D.new()
	add_child(world)
	space_layer = Layer.new(self, "draw_space")
	world.add_child(space_layer)
	out_vox = make_vox(draw_out, 1.1, Color(0.16, 0.2, 0.3))
	world.add_child(out_vox)
	frame_layer = Layer.new(self, "draw_frame")
	world.add_child(frame_layer)
	floor_layer = Layer.new(self, "draw_floor")
	world.add_child(floor_layer)
	pool_layer = Layer.new(self, "draw_pools")
	pool_layer.material = add_mat()
	world.add_child(pool_layer)
	holo_mat = make_holo_mat()
	holo_group = CanvasGroup.new()
	holo_group.material = holo_mat
	world.add_child(holo_group)
	holo_vox = make_vox(draw_holo, 1.0, Color(0.5, 0.6, 0.7))
	holo_group.add_child(holo_vox)
	vox = make_vox(draw_room, 0.8, Color(0.33, 0.31, 0.34))
	world.add_child(vox)
	banner_layer = Layer.new(self, "draw_banners")
	world.add_child(banner_layer)
	fx_layer = Layer.new(self, "draw_fx")
	fx_layer.material = add_mat()
	world.add_child(fx_layer)
	cap_group = CanvasGroup.new()
	cap_group.material = holo_mat
	world.add_child(cap_group)
	cap_vox = make_vox(draw_cap, 1.0, Color(0.5, 0.6, 0.7))
	cap_group.add_child(cap_vox)
	for zi2 in range(ZONES.size()):
		for v in [vox, holo_vox]:
			v.set_tint(BRAND_SLOT + zi2, Color(str(ZONES[zi2].col)))
	for v in [vox, holo_vox, out_vox]:
		v.set_tint(HALL_SLOT, Color("#d99a3a"))
		v.set_tint(COOL_SLOT, Color("#3ab8d8"))
	if g.get("personal") != null:
		g.personal.apply_tints(vox)
	depth = SalesDepth.new(self)
	build()
	build_tiles()
	refresh_paints()
	overlay = SalesUI.Overlay.new(g, self)
	add_child(overlay)
	player.p = Vector2(LIFT_P.x * T, (LIFT_P.y - 3.2) * T)
	player.face = -PI * 0.5
	var j := args.find("--sh-xy")
	if j >= 0 and j + 2 < args.size():
		player.p = Vector2(float(args[j + 1]), float(args[j + 2])) * T
	var k := args.find("--sh-at")
	if k >= 0 and k + 1 < args.size() and not displays.is_empty():
		var d: Dictionary = displays[int(args[k + 1]) % displays.size()]
		player.p = stand_spot(d)
	var hk := args.find("--sh-hull")
	if hk >= 0 and hk + 1 < args.size():
		for d2 in displays:
			if str(g.db.hull(int(d2.hull)).key) == args[hk + 1]:
				player.p = stand_spot(d2)
				player.face = -PI * 0.5
				break
	if g.get("companions") != null:
		buddy = Follow.new(g, self)
		add_child(buddy)
	cam = focus()
	_process(0.0)
	if args.has("--sh-deal") and near != null:
		interact()

func make_vox(fn: Callable, sun: float, amb: Color):
	var v = Voxel.new(null)
	v.show_behind_parent = false      # keep tree order with the 2D layers
	v.draw_fn = fn
	v.material.set_shader_parameter("sun_dir", Vector3(-0.25, -0.45, 0.86))
	v.material.set_shader_parameter("sun_power", sun)
	v.material.set_shader_parameter("bands", 14.0)
	v.material.set_shader_parameter("grain", 0.08)
	v.material.set_shader_parameter("amb_col", amb)
	return v

func add_mat() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return m

## Holograms: the group's pixels become cyan light by brightness, with
## scanlines, a slow bright band sweeping up and a little flicker.
func make_holo_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform float time = 0.0;
uniform vec4 tint : source_color = vec4(0.35, 0.92, 1.0, 1.0);
void fragment() {
	vec4 c = textureLod(screen_tex, SCREEN_UV, 0.0);
	if (c.a < 0.01) { discard; }
	vec3 rgb = c.rgb / max(c.a, 0.001);
	float lum = dot(rgb, vec3(0.3, 0.59, 0.11));
	float scan = mod(floor(FRAGCOORD.y / 2.0), 2.0) < 0.5 ? 1.0 : 0.55;
	float band = smoothstep(0.92, 1.0, 1.0 - abs(fract(FRAGCOORD.y / 420.0 + time * 0.22) - 0.5) * 2.0);
	float flick = 0.92 + 0.08 * sin(time * 37.0 + FRAGCOORD.y * 0.05);
	vec3 col = tint.rgb * (0.38 + lum * 1.35) + vec3(0.6, 0.9, 1.0) * band * 0.45;
	COLOR = vec4(col * scan * flick, c.a * (0.5 + 0.2 * band) * scan);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	return m

# --------------------------------------------------------------- layout

func tint(slot: int) -> Color:
	return Color(float(slot) / 255.0, 0, 0, 1)

func zone_rect(z: int) -> Rect2:
	var zd: Dictionary = ZONES[z]
	var x0 := 3.0 if int(zd.side) < 0 else 84.0
	var y0 := 14.0 + float(zd.row) * 26.0
	return Rect2(x0 * T, y0 * T, ZONE_W * T, ZONE_D * T)

func zone_col(z: int) -> Color:
	return Color(str(ZONES[z].col))

## The maker a hull is filed under: the first one named in its brand.
static func main_brand(h: Dictionary) -> String:
	var b := str(h.get("brand", ""))
	var best := ""
	var at := 1 << 30
	for zd in ZONES:
		var k := b.find(str(zd.brand).split(" ")[0])
		if k >= 0 and k < at:
			at = k
			best = str(zd.brand)
	return best

static func capital(h: Dictionary) -> bool:
	return str(h.get("cls", "S")) in ["XL", "X"]

func hull_model(i: int) -> String:
	return "vx_ship_" + str(g.db.hull(i).key)

## Full-size draw scale of a hull: its class's metres per voxel over the
## people's.
func true_scale(i: int) -> float:
	return float(CLASS_M.get(str(g.db.hull(i).get("cls", "S")), 0.18)) / CHAR_M

## Length of a hull drawn at full size (wu); INF without a model.
func full_len(i: int) -> float:
	var s = vox.sprite(hull_model(i))
	return float(s.w) * V * true_scale(i) if s != null else INF

func is_stair(p: Vector2) -> bool:
	for s in STAIRS:
		if p.x >= float(s[0]) * T and p.x <= float(s[0] + s[1]) * T and p.y >= DECK_D * T - 2.0 and p.y <= (DECK_D + 2) * T:
			return true
	return false

## Floor height at a point: mezzanine, stairs or the showroom floor.
func floor_z(p: Vector2) -> float:
	if is_stair(p):
		return DECK_Z * clampf(1.0 - (p.y - DECK_D * T) / (2.0 * T), 0.0, 1.0)
	return (DECK_Z if p.y < DECK_D * T else 0.0) + (depth.rise(p) if depth != null else 0.0)

func on_stairs(p: Vector2) -> bool:
	var z := floor_z(p)
	return is_stair(p) and z > 0.5 and z < DECK_Z - 0.5

func add_prop(nm: String, p: Vector2, slot: int, ang := 0.0, sc := 1.0, solid := Vector2.ZERO, lift := -1.0, order = null):
	var z := floor_z(p) if lift < 0.0 else lift
	props.append([nm, p, ang, sc, slot, z, p.y if order == null else float(order)])
	if solid != Vector2.ZERO:
		solids.append(Rect2(p - solid * 0.5, solid))
		depth.cast(nm, p, sc, solid, z)

## v0.29 voxel floor plating for the nave and the mezzanine: the same worn
## tiles as the exchange (vx_vary.gd picks a variant per cell), baked in
## chunks (Voxel.Baked: the voxel shader is costly drawn live over a whole
## floor, and one texture for the whole hall would be too coarse). The
## makers' carpets stay painted; draw_marks puts the trim back on top.
const NAVE_ROWS := 27            # nave rows per baked chunk
const DECK_COLS := 25            # mezzanine columns per baked chunk
var tile_chunks: Array = []      # {rect, tiles: [[model, pos, lift, order, tint slot, angle]], layer} (the last two may be left out)
var baked_zoom := 0.0
var marks_layer: Node2D
var shade_layer: Node2D          # moving shadows
var depth                        # platforms, channels, columns, shadows (sales_depth.gd)

func build_tiles():
	var y0 := DECK_D
	while y0 < H:
		var y1 := mini(H, y0 + NAVE_ROWS)
		var tl: Array = []
		for y in range(y0, y1):
			for x in range(NAVE_X0, NAVE_X1):
				var p := Vector2((x + 0.5) * T, (y + 0.5) * T)
				if depth.channel(x, y):
					tl.append(["vx_sd_trench_works" + ("_v2" if x % 2 == 1 else ""), p, SalesDepth.CHANNEL_LIFT, -10000.0 + p.y])
				else:
					tl.append([Vary.tile("vx_int_floor_dark", x, y, 11), p, 0.0, -10000.0 + p.y])
		tile_chunks.append({"rect": Rect2(NAVE_X0 * T - 8.0, y0 * T - 30.0, (NAVE_X1 - NAVE_X0) * T + 16.0, (y1 - y0) * T + 40.0), "tiles": tl})
		y0 = y1
	var mo := DECK_Z * vt
	var x0 := 0
	while x0 < W:
		var x1 := mini(W, x0 + DECK_COLS)
		var tl2: Array = []
		for y in range(DECK_D):
			for x in range(x0, x1):
				var p2 := Vector2((x + 0.5) * T, (y + 0.5) * T)
				tl2.append([Vary.tile("vx_int_floor_walk", x, y, 12), p2, DECK_Z, -9000.0 + p2.y])
		tl2.append_array(depth.stage_tiles(x0, x1))
		tile_chunks.append({"rect": Rect2(x0 * T - 8.0, -mo - 30.0, (x1 - x0) * T + 16.0, DECK_D * T + 40.0), "tiles": tl2})
		x0 = x1
	tile_chunks.append_array(depth.chunks())
	var at := floor_layer.get_index() + 1
	for c in tile_chunks:
		var ch: Dictionary = c
		var b = Voxel.Baked.new(vox, ch.rect, func(v): _draw_tiles(v, ch))
		b.calm = true
		world.add_child(b)
		world.move_child(b, at)
		at += 1
		ch.layer = b
	marks_layer = Layer.new(self, "draw_marks")
	world.add_child(marks_layer)
	world.move_child(marks_layer, at)
	shade_layer = Node2D.new()
	shade_layer.draw.connect(func(): depth.draw_live(shade_layer))
	world.add_child(shade_layer)
	world.move_child(shade_layer, at + 1)

func _draw_tiles(v, ch: Dictionary):
	for tl in ch.tiles:
		v.put(tl[0], tl[1], tl[5] if tl.size() > 5 else 0.0, 1.0, tint(tl[4] if tl.size() > 4 else HALL_SLOT), tl[2], tl[3])
	var c: Vector2 = (ch.rect as Rect2).get_center()
	var ls := lamps.duplicate()
	ls.sort_custom(func(a, b): return (a[0] as Vector2).distance_to(c) < (b[0] as Vector2).distance_to(c))
	for l in ls.slice(0, 12):
		v.add_light(l[0], float(l[1]) + floor_z(l[0]), l[2], l[3], l[4])

## Re-bake the floor chunks when the zoom has moved on (not every frame of
## the wheel's ease, and once more when it settles).
func bake_tiles():
	if tile_chunks.is_empty():
		return
	var settled := absf(zoom - zoom_to) < 0.001
	if baked_zoom > 0.0 and absf(zoom - baked_zoom) < baked_zoom * 0.12 and not (settled and absf(zoom - baked_zoom) > 0.002):
		return
	baked_zoom = zoom
	for c in tile_chunks:
		c.layer.bake(world.scale, vt)

## v0.29 set dressing: one clutter piece (src/art/clutter.gd) as a prop.
func _clut_add(m: String, p: Vector2, solid: Vector2):
	add_prop(m, p, HALL_SLOT, 0.0, 1.0, solid)

func add_lamp(p: Vector2, h: float, r: float, col: Color, k := 0.8):
	lamps.append([p, h, r, col, k])

func build():
	var rw := W * T
	var rh := H * T
	solids.append(Rect2(-40, -40, rw + 80, 40))
	solids.append(Rect2(-40, 0, 40, rh))
	solids.append(Rect2(rw, 0, 40, rh))
	solids.append(Rect2(-40, rh, rw + 80, 40))
	# mezzanine edge, open at the stairs; stair side rails
	var dy := DECK_D * T
	for x in range(W):
		if not is_stair(Vector2((x + 0.5) * T, dy)):
			solids.append(Rect2(x * T, dy - 4.0, T, 10.0))
	for s in STAIRS:
		solids.append(Rect2(float(s[0]) * T - 6.0, dy, 6.0, 2.0 * T))
		solids.append(Rect2(float(s[0] + s[1]) * T, dy, 6.0, 2.0 * T))
	build_mezzanine()
	for z in range(ZONES.size()):
		build_zone(z)
	build_nave()
	depth.build()
	# low walls round the showroom floor
	for x in range(W):
		add_prop("vx_int_wall_front", Vector2((x + 0.5) * T, rh + 3.0), HALL_SLOT, 0.0, 1.0, Vector2.ZERO, 0.0, rh + 3.0)
	for y in range(H):
		var z := DECK_Z if y < DECK_D else 0.0
		for wx in [-3.0, rw + 3.0]:
			add_prop("vx_int_wall_side", Vector2(wx, (y + 0.5) * T), HALL_SLOT, 0.0, 1.0, Vector2.ZERO, z, (y + 0.5) * T)
	# shoppers on both floors
	for k in range(46):
		var up := k < 8
		var n := {"p": rand_spot(up), "up": up, "wait": rng.randf_range(0.0, 4.0), "model": "crew" if k % 3 != 0 else "pilot",
			"slot": BRAND_SLOT + rng.randi() % ZONES.size(), "speed": rng.randf_range(36.0, 58.0), "face": rng.randf() * TAU, "walk": rng.randf() * 10.0,
			"v": Vector2.ZERO, "mv": false, "gaze": rng.randf() * 3.0, "pace": rng.randf() * TAU}
		n["to"] = rand_spot(up)
		npcs.append(n)
	# ships drifting past the windows
	var names := ["vx_ship_leviathan", "vx_ship_monarch", "vx_ship_packhorse", "vx_ship_nomad", "vx_ship_tender"]
	for i in range(5):
		traffic.append({"m": names[i], "x": rng.randf_range(0.0, rw), "y": -rng.randf_range(260.0, 900.0), "v": rng.randf_range(10.0, 28.0) * (1.0 if i % 2 == 0 else -1.0), "sc": rng.randf_range(0.35, 0.7)})

## The mezzanine: windows onto space, the six makers' lounges along the back
## wall, tables and planters, a railing over the showroom and three stairs.
func build_mezzanine():
	var dy := DECK_D * T
	for x in range(W):
		add_prop("vx_int_wall_back_window" if x % 3 == 1 else Vary.tile("vx_int_wall_back", x, 0, 22), Vector2((x + 0.5) * T, -4.5), HALL_SLOT, 0.0, 1.0, Vector2.ZERO, DECK_Z, -4.5)
	# the makers' lounges: a branded shopfront each
	var fronts := ["arch", "pillars", "neon", "pillars", "neon", "arch"]
	for k in range(6):
		var z: int = k
		var p := Vector2(float(LOUNGES[k]) * T, 12.0)
		add_prop("vx_int_shopfront_" + str(fronts[k]), p, BRAND_SLOT + z, 0.0, 1.0, Vector2.ZERO, DECK_Z, 12.5)
		add_lamp(p + Vector2(0, 2.0 * T), DECK_Z + 40.0, 180.0, Color(str(ZONES[z].light)), 0.7)
		pools.append([p + Vector2(0, 2.5 * T), 130.0, Color(str(ZONES[z].col)), 0.16])
		for sg in [-1.0, 1.0]:
			solids.append(Rect2(p + Vector2(sg * 3.6 * T - 5.0, -5.0), Vector2(10, 10)))
	# the deck's front and railing, the stairs
	for x in range(W):
		if is_stair(Vector2((x + 0.5) * T, dy)):
			continue
		add_prop(Vary.tile("vx_int_deck_front", x, 0, 26), Vector2((x + 0.5) * T, dy + 3.0), HALL_SLOT, 0.0, 1.0, Vector2.ZERO, 0.0, dy + 3.0)
		add_prop("vx_int_rail", Vector2((x + 0.5) * T, dy - 2.0), HALL_SLOT, 0.0, 1.0, Vector2.ZERO, DECK_Z, dy - 2.0)
	for s in STAIRS:
		for k in range(int(s[1]) / 2):
			add_prop("vx_int_stairs_wide", Vector2((float(s[0]) + 1.0 + k * 2.0) * T, dy + T), HALL_SLOT, 0.0, 1.0, Vector2.ZERO, 0.0, dy + 2.0 * T - 1.0)
	# lounge furniture and planters along the rail
	for x in [7.0, 25.0, 46.0, 64.0, 86.0, 104.0, 125.0, 143.0]:
		var tp := Vector2(x * T, 6.0 * T)
		add_prop("vx_int_table", tp, HALL_SLOT, 0.0, 1.0, Vector2(26, 18))
		add_prop("vx_int_bench", tp + Vector2(0, 1.2 * T), HALL_SLOT, 0.0, 1.0, Vector2(30, 10))
		add_prop("vx_int_planter_big", Vector2((x + 4.5) * T, 9.0 * T), HALL_SLOT, 0.0, 1.0, Vector2(28, 20))
		Clutter.pile(_clut_add, "green", Vector2((x + 6.1) * T, 9.3 * T), 1)
		add_lamp(tp, DECK_Z + 40.0, 150.0, AMBER, 0.55)
	for x2 in [69.0, 81.0]:
		add_prop("vx_int_planter_big", Vector2(x2 * T, 8.6 * T), HALL_SLOT, 0.0, 1.0, Vector2(28, 20))

## One maker's zone: its best M and S hulls at full size on plinths (the M
## by the nave, so the nave is lined with big ships), the rest (and its
## collaborations) as holograms on pads at the far side, brand totems
## at the nave corners and the zone's own light.
func build_zone(z: int):
	var zd: Dictionary = ZONES[z]
	var r := zone_rect(z)
	var side := int(zd.side)
	var lcol := Color(str(zd.light))
	var mine: Array = []
	var partner: Array = []
	for i in range(g.db.data.HULLS.size()):
		var h: Dictionary = g.db.hull(i)
		if capital(h):
			continue
		if main_brand(h) == str(zd.brand):
			mine.append(i)
		elif str(h.get("brand", "")).contains(str(zd.brand).split(" ")[0]):
			partner.append(i)
	mine.sort_custom(func(a, b): return float(g.db.hull(a).price) > float(g.db.hull(b).price))
	var hero_m := -1
	var hero_s := -1
	for i in mine:
		var c := str(g.db.hull(i).get("cls", "S"))
		if c == "M" and hero_m < 0 and full_len(i) <= MAX_FULL:
			hero_m = i
		elif c == "S" and hero_s < 0 and full_len(i) <= MAX_FULL * 0.55:
			hero_s = i
	var heroes: Array = []
	for i in [hero_m, hero_s]:
		if i >= 0:
			heroes.append(i)
	var slots := [Vector2(46.0 if side < 0 else 17.0, 11.5), Vector2(21.0 if side < 0 else 42.0, 9.5)]
	for k in range(heroes.size()):
		var sp: Vector2 = slots[k]
		add_ship(int(heroes[k]), r.position + sp * T, z)
	var holos: Array = []
	for i in mine:
		if not heroes.has(i):
			holos.append(i)
	partner.sort_custom(func(a, b): return float(g.db.hull(a).price) < float(g.db.hull(b).price))
	holos.append_array(partner)
	# holo pads in two columns on the far side from the nave
	var rows := maxi(1, ceili(holos.size() / 2.0))
	var gap := minf(5.4, 20.0 / float(rows))
	for k in range(holos.size()):
		var col := k % 2
		var row := k / 2
		var px := (8.0 - col * 5.4) if side < 0 else (55.0 + col * 5.4)
		var py := 3.4 + row * gap + (gap * 0.5 if col == 1 else 0.0)
		add_holo(int(holos[k]), r.position + Vector2(px, py) * T, z)
	# brand totems at the corners on the nave side
	var nx := r.end.x - 0.8 * T if side < 0 else r.position.x + 0.8 * T
	for ty in [r.position.y + 0.6 * T, r.end.y - 0.6 * T]:
		add_prop("vx_int_banner", Vector2(nx, ty), BRAND_SLOT + z, 0.0, 1.6, Vector2(16, 10))
		add_lamp(Vector2(nx, ty), 70.0, 120.0, lcol, 0.6)
	# zone lighting: over the hero plinths and the holo pads
	for d in displays:
		if int(d.get("zone", -1)) == z and str(d.kind) == "ship":
			add_lamp(d.p, 190.0, maxf(float(d.rx), 200.0) * 1.3, lcol, 0.95)
			pools.append([d.p, float(d.rx) * 1.25, lcol, 0.22])
	var hp := r.position + Vector2((5.3 if side < 0 else 57.7) * T, 12.0 * T)
	add_lamp(hp, 80.0, 220.0, HOLO, 0.5)
	pools.append([hp, 220.0, HOLO, 0.10])
	pools.append([r.get_center(), r.size.x * 0.55, Color(str(zd.col)), 0.07])

## A full-size hull on an oval plinth with a spec terminal and a sales rep.
func add_ship(i: int, c: Vector2, z: int):
	var side := int(ZONES[z].side)
	var m := hull_model(i)
	var s = vox.sprite(m)
	if s == null:
		add_holo(i, c, z)
		return
	var sc := true_scale(i)
	var length := float(s.w) * V * sc
	var beam := float(s.h) * V * sc
	var yaw := 0.16
	var ang := yaw if side < 0 else PI - yaw
	var rx := length * 0.5 + 34.0
	var ry := beam * 0.5 + 30.0
	var tilt := yaw if side < 0 else -yaw
	var d := {"kind": "ship", "hull": i, "model": m, "p": c, "ang": ang, "sc": sc, "lift": PLINTH_H + 2.0 + SalesDepth.STEP_Z,
		"rx": rx, "ry": ry, "tilt": tilt, "zone": z, "t": -1.0, "len": length}
	# spec terminal at the plinth's front corner on the nave side
	var a := deg_to_rad(62.0 if side < 0 else 118.0)
	var e := c + Vector2(cos(a) * rx, sin(a) * ry).rotated(tilt)
	var tp := e + Vector2(0, 18)
	d["term"] = tp
	displays.append(d)
	ovals.append([c, rx, ry, tilt])
	add_prop("vx_int_terminal", tp, BRAND_SLOT + z, -PI * 0.5, 1.8, Vector2(16, 12))
	# rim lamps round the plinth
	for k in range(6):
		var aa := TAU * (float(k) + 0.5) / 6.0
		var lp := c + Vector2(cos(aa) * (rx + 10.0), sin(aa) * (ry + 10.0)).rotated(tilt)
		if lp.distance_to(tp) > 40.0:
			add_prop("vx_int_lamp", lp, HALL_SLOT, 0.0, 2.0, Vector2(12, 8))
	# a sales rep beside the terminal
	var rp := tp + Vector2(22.0 * (1 if side < 0 else -1), 8.0)
	reps.append({"p": rp, "zone": z, "face": -PI * 0.5, "rest": PI * 0.5, "state": "idle", "st": 0.0, "d": d})
	solids.append(Rect2(rp - Vector2(8, 5), Vector2(16, 10)))

## A hologram on a holo pad (drawn at a showroom size by class).
func add_holo(i: int, p: Vector2, z: int):
	var s = vox.sprite(hull_model(i))
	var cls := str(g.db.hull(i).get("cls", "S"))
	var want: float = {"S": 96.0, "M": 118.0, "L": 140.0, "XL": 150.0, "X": 160.0}.get(cls, 110.0)
	var sc := want / (float(s.w) * V) if s != null else 1.0
	var d := {"kind": "holo", "hull": i, "model": hull_model(i), "p": p, "ang": 0.0, "sc": sc, "lift": 44.0 + SalesDepth.STEP_Z,
		"zone": z, "t": -1.0, "phase": rng.randf() * TAU, "term": p + Vector2(0, 26)}
	displays.append(d)
	ovals.append([p, 22.0, 16.0, 0.0])
	add_prop("vx_int_pedestal", p, BRAND_SLOT + z if z >= 0 else COOL_SLOT, 0.0, 2.4)

## The nave: the doors and lift at the south end, the sales desk, the
## capital hologram projector in the middle, pillars and benches, the grand
## stair up to the mezzanine at the north end.
func build_nave():
	# the lift: a low platform by the south doors (a tall shaft here would
	# hide everyone standing in front of it from the camera)
	var lp := LIFT_P * T
	add_prop("vx_int_platform", lp + Vector2(0, -0.6 * T), COOL_SLOT, 0.0, 1.0)
	for sg in [-1.0, 1.0]:
		add_prop("vx_int_lamp", lp + Vector2(sg * 2.3 * T, -0.6 * T), COOL_SLOT, 0.0, 2.2, Vector2(12, 8))
		add_prop("vx_int_planter_big", lp + Vector2(sg * 4.2 * T, -0.6 * T), HALL_SLOT, 0.0, 1.0, Vector2(28, 20))
		Clutter.pile(_clut_add, "green", lp + Vector2(sg * 5.7 * T, -0.3 * T), 1)
	add_lamp(lp + Vector2(0, -T), 50.0, 190.0, COOL, 1.0)
	pools.append([lp + Vector2(0, -0.6 * T), 120.0, COOL, 0.3])
	# the sales desk: three counters in a row, the salesperson behind, screens
	var dp := DESK_P * T
	for k in [-1.0, 0.0, 1.0]:
		add_prop("vx_int_counter", dp + Vector2(k * 51.0, 0), HALL_SLOT, 0.0, 1.0, Vector2.ZERO)
	solids.append(Rect2(dp + Vector2(-78, -9), Vector2(156, 18)))
	add_prop("vx_int_terminal", dp + Vector2(-34, -4), COOL_SLOT, 0.0, 1.0)
	add_prop("vx_int_terminal", dp + Vector2(34, -4), COOL_SLOT, 0.0, 1.0)
	add_prop("vx_int_screen", dp + Vector2(0, -2.4 * T), HALL_SLOT, 0.0, 1.0, Vector2(100, 10))
	for sg in [-1.0, 1.0]:
		add_prop("vx_int_kiosk_brand", dp + Vector2(sg * 4.2 * T, 0), HALL_SLOT, 0.0, 1.3, Vector2(16, 12))
		add_prop("vx_int_planter_big", dp + Vector2(sg * 5.6 * T, -0.4 * T), HALL_SLOT, 0.0, 1.0, Vector2(28, 20))
	reps.append({"p": dp + Vector2(0, -1.1 * T), "zone": -1, "face": PI * 0.5, "rest": PI * 0.5, "state": "idle", "st": 0.0, "desk": true})
	solids.append(Rect2(dp + Vector2(-80, -1.6 * T), Vector2(160, 0.9 * T)))
	add_lamp(dp + Vector2(0, -T), 90.0, 240.0, AMBER, 1.0)
	pools.append([dp, 260.0, AMBER, 0.24])
	# the capital hologram projector
	var cp := CAP_P * T
	var caps: Array = []
	for i in range(g.db.data.HULLS.size()):
		var h: Dictionary = g.db.hull(i)
		if capital(h) or main_brand(h) == "":
			caps.append(i)
	caps.sort_custom(func(a, b): return float(g.db.hull(a).price) < float(g.db.hull(b).price))
	if not caps.is_empty():
		var rr := 48.0 * V * CAP_SCALE
		displays.append({"kind": "capital", "list": caps, "cur": 0, "hull": int(caps[0]), "model": hull_model(int(caps[0])),
			"p": cp, "ang": 0.0, "sc": 1.0, "lift": 120.0, "zone": -1, "t": -1.0, "rx": rr, "ry": rr, "tilt": 0.0, "cycle": 0.0,
			"term": cp + Vector2(0, rr + 22.0)})
		ovals.append([cp, rr, rr, 0.0])
		add_prop("vx_int_platform_hero", cp, COOL_SLOT, 0.0, CAP_SCALE)
		add_prop("vx_int_terminal", cp + Vector2(0, rr + 14.0), COOL_SLOT, -PI * 0.5, 1.8, Vector2(16, 12))
		add_lamp(cp, 150.0, 340.0, HOLO, 1.0)
		pools.append([cp, 330.0, HOLO, 0.2])
	build_stage_lifts()
	# lamps at the columns down both sides of the nave (sales_depth.gd)
	for py in SalesDepth.COLUMN_ROWS:
		for px in [NAVE_X0 - 0.5, NAVE_X1 + 0.5]:
			var pp := Vector2(px * T, py * T)
			add_lamp(pp + Vector2(0, 10), 80.0, 200.0, AMBER if px < 75.0 else COOL, 0.7)
	for py2 in [26.0, 44.0, 60.0]:
		for px2 in [NAVE_X0 + 1.4, NAVE_X1 - 1.4]:
			add_prop("vx_int_bench", Vector2(px2 * T, py2 * T), HALL_SLOT, PI * 0.5, 1.0, Vector2(10, 30))
	# runner lights down the nave
	for k in range(9):
		var y := (18.0 + k * 8.5) * T
		pools.append([Vector2(75.0 * T, y), 150.0, AMBER if k % 2 == 0 else COOL, 0.08])

## The stage lifts: set into the mezzanine wall either side of the grand
## stair (like the exchange's lift lobby), doors facing down the nave toward
## the capital stage, with a cool light and a floor glow.
func build_stage_lifts():
	for lt in STAGE_LIFTS:
		var lp: Vector2 = lt * T
		add_prop("vx_int_lift_floor", lp, COOL_SLOT, 0.0, LIFT_SC, Vector2(40, 22) * LIFT_SC)
		for sg in [-1.0, 1.0]:
			add_prop("vx_int_lamp", lp + Vector2(sg * 1.5 * T, 0.9 * T), COOL_SLOT, 0.0, 1.6, Vector2(10, 8))
		add_lamp(lp + Vector2(0, 1.2 * T), 60.0, 170.0, COOL, 0.9)
		pools.append([lp + Vector2(0, 1.3 * T), 90.0, COOL, 0.3])

## Where you stand to call a stage lift.
func stage_lift_front(k: int) -> Vector2:
	return (STAGE_LIFTS[k] as Vector2) * T + Vector2(0, 1.5 * T)

## Where a stage lift can take you: every floor of the station (and your
## hangar bay), or only back to your ship when the hall stands alone.
func lift_dests() -> Array:
	var out: Array = []
	var ex = g.get("exchange")
	if ex != null and ex.get("node") == self:
		for f in range(Exchange.FLOORS.size()):
			var fd: Dictionary = Exchange.FLOORS[f]
			out.append({"to": f, "label": "L%d  %s" % [int(fd.lv), str(fd.name)], "sub": str(fd.sub)})
		out.append({"to": -1, "label": "HANGAR", "sub": "Down to your ship's bay"})
	else:
		out.append({"to": -3, "label": "BACK TO YOUR SHIP", "sub": "Leave the sales hall"})
	return out

func lift_here() -> String:
	return "SHIP SALES HALL"

## Ride a stage lift: to = a station floor, -1 the hangar, -3 out.
func ride_to(to: int) -> bool:
	if leaving:
		return false
	var ex = g.get("exchange")
	if ex == null or ex.get("node") != self or to == -3:
		leave()
		return leaving
	if to == -1:
		leaving = ex.to_hangar()
	elif to == 0:
		leaving = ex.to_concourse({"zone": "yard", "arrive": false, "from_lift": false})
	elif to > 0 and to < Exchange.FLOORS.size():
		leaving = ex.to_concourse({"zone": "", "floor": to, "arrive": false, "from_lift": true})
	return leaving

## A free spot for a shopper (showroom floor or mezzanine).
func rand_spot(up: bool) -> Vector2:
	for _i in range(40):
		var p := Vector2(rng.randf_range(4.0, W - 4.0) * T, (rng.randf_range(3.0, DECK_D - 1.5) if up else rng.randf_range(14.0, H - 2.0)) * T)
		if not blocked(p, 10.0) and not is_stair(p):
			return p
	return Vector2(75.0 * T, (6.0 if up else 70.0) * T)

func blocked(p: Vector2, r: float) -> bool:
	var box := Rect2(p - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2))
	for s in solids:
		if s.intersects(box):
			return true
	for o in ovals:
		var q: Vector2 = (p - o[0]).rotated(-float(o[3]))
		var ax: float = float(o[1]) + r
		var ay: float = float(o[2]) + r * 0.6
		if (q.x * q.x) / (ax * ax) + (q.y * q.y) / (ay * ay) < 1.0:
			return true
	return false

## Where you stand to look at a display (dev renders, tests).
func stand_spot(d: Dictionary) -> Vector2:
	var tp: Vector2 = d.get("term", d.p)
	for off in [Vector2(0, 22), Vector2(26, 18), Vector2(-26, 18), Vector2(0, 40)]:
		if not blocked(tp + off, 7.0):
			return tp + off
	return tp + Vector2(0, 44)

## Tint slots for the paint on the full-size hulls you own.
func refresh_paints():
	paint_slot.clear()
	var k := 0
	for d in displays:
		if str(d.kind) != "ship":
			continue
		var i := int(d.hull)
		var pc: Color = Refit.paint_color(g.S, i)
		if g.S.hull_owned.has(i) and pc.a > 0.0 and k < PAINT_SLOTS.size():
			vox.set_tint(int(PAINT_SLOTS[k]), pc, Refit.paint_accent(g.S, i))
			paint_slot[i] = int(PAINT_SLOTS[k])
			k += 1

## The capital hologram shows another ship.
func cycle_capital(d: Dictionary, step: int):
	var l: Array = d.list
	d.cur = posmod(int(d.cur) + step, l.size())
	d.hull = int(l[int(d.cur)])
	d.model = hull_model(int(d.hull))
	d.t = t
	d.cycle = 0.0

# ----------------------------------------------------------------- step

func focus() -> Vector2:
	return player.p - Vector2(0, floor_z(player.p) * vt)

func _process(dt: float):
	if g == null:
		return
	t += dt
	flash = maxf(0.0, flash - dt * 2.0)
	if not leaving and modal == null and not (g.get("scenes") != null and g.scenes.busy()):
		walk(dt)
	step_npcs(dt)
	for tr in traffic:
		tr.x = fposmod(float(tr.x) + float(tr.v) * dt + 400.0, W * T + 800.0) - 400.0
	for d in displays:
		if str(d.kind) == "capital" and not (modal != null and modal.get("d") == d):
			d.cycle = float(d.cycle) + dt
			if float(d.cycle) > 7.0:
				cycle_capital(d, 1)
	update_near()
	for r in reps:
		step_rep(r, dt)
	if FootZoom.level != fz_seen:
		zoom_to = clampf(zoom_to * FootZoom.level / fz_seen, 1.1, 3.4)
		fz_seen = FootZoom.level
	zoom = lerpf(zoom, zoom_to, minf(1.0, dt * 6.0)) if dt > 0.0 else zoom_to
	var vs := get_viewport_rect().size
	var f := focus()
	cam = cam.lerp(f, minf(1.0, dt * 5.0)) if dt > 0.0 else f
	var hw := vs.x * 0.5 / zoom
	var hh := vs.y * 0.5 / (zoom * sy)
	cam.x = clampf(cam.x, minf(hw - 60.0, W * T * 0.5), maxf(W * T - hw + 60.0, W * T * 0.5))
	cam.y = clampf(cam.y, -260.0 + hh * 0.2, maxf(H * T - hh + 60.0, -260.0 + hh * 0.2))
	world.scale = Vector2(zoom, zoom * sy)
	world.position = (vs * 0.5 - cam * world.scale).round()
	view_rect = Rect2(-world.position / world.scale, vs / world.scale)
	bg.size = vs
	bake_tiles()
	holo_mat.set_shader_parameter("time", t)
	for v in [vox, holo_vox, cap_vox, out_vox]:
		v.view_tan = vt
		v.queue_redraw()
	banner_layer.queue_redraw()
	shade_layer.queue_redraw()
	fx_layer.queue_redraw()
	if overlay != null:
		overlay.queue_redraw()
		overlay.refresh()

func walk(dt: float):
	# v0.57 eased steps: the input ramps up and down over a beat (Gait)
	var dir: Vector2 = Gait.ease_move(player, g.controls.move_vector(), dt)
	player.moving = dir.length() > 0.02
	if not player.moving:
		return
	var p: Vector2 = player.p
	if on_stairs(p):
		dir.x *= 0.3
	player.face = lerp_angle(float(player.face), dir.angle(), minf(1.0, dt * 14.0))
	var step: Vector2 = dir * SPEED * (0.75 if on_stairs(p) else 1.0) * dt
	if not blocked(p + Vector2(step.x, 0), 7.0):
		p.x += step.x
	if not blocked(p + Vector2(0, step.y), 7.0):
		p.y += step.y
	player.p = p
	player.walk = float(player.walk) + step.length()

## Shoppers stroll between showroom spots like people: they ease
## up to speed, curve round displays and each other rather than stepping
## sideways, slow down to stop, look about while they browse, and step
## aside when you walk through them.
func step_npcs(dt: float):
	var cnt := npcs.size()
	var ps := PackedVector2Array()
	ps.resize(cnt)
	for i in range(cnt):
		ps[i] = npcs[i].p
	var sep := PackedVector2Array()
	sep.resize(cnt)
	for i in range(cnt):
		var pa := ps[i]
		for j in range(i + 1, cnt):
			var d := ps[j] - pa
			if absf(d.x) >= 15.0 or absf(d.y) >= 15.0:
				continue
			var dl := d.length()
			var dir: Vector2 = d / dl if dl > 0.01 else Vector2.from_angle(float(i) * 2.4)
			sep[i] -= dir * (1.0 - dl / 15.0)
			sep[j] += dir * (1.0 - dl / 15.0)
			if dl < 11.0:
				# nobody overlaps: both shuffle half the overlap apart
				var half := dir * (11.0 - dl) * 0.5
				if not blocked(pa - half, 4.0):
					npcs[i].p = pa - half
				if not blocked(ps[j] + half, 4.0):
					npcs[j].p = ps[j] + half
	for i in range(cnt):
		step_npc(npcs[i], dt, sep[i])

func step_npc(n: Dictionary, dt: float, sep := Vector2.ZERO):
	var v: Vector2 = n.get("v", Vector2.ZERO)
	# you walk through people: they step aside by the overlap
	var pd: Vector2 = n.p - player.p
	if pd.length() < 13.0 and absf(floor_z(n.p) - floor_z(player.p)) < 8.0:
		var np: Vector2 = n.p + (pd.normalized() if pd.length() > 0.01 else Vector2.RIGHT) * (13.0 - pd.length())
		if not blocked(np, 4.0) and not is_stair(np):
			n.p = np
	if n.wait > 0.0:
		n.wait -= dt
		v = v.move_toward(Vector2.ZERO, 220.0 * dt)
		n.v = v
		n.p += v * dt
		n.walk += v.length() * dt
		n.mv = v.length() > 6.0
		# browse: glance around
		n.gaze = float(n.get("gaze", 0.0)) - dt
		if float(n.gaze) <= 0.0:
			n.gaze = rng.randf_range(1.5, 3.5)
			n.look_a = float(n.face) + rng.randf_range(-1.2, 1.2)
		if n.has("look_a"):
			n.face = _turn(float(n.face), float(n.look_a), dt, 2.5)
		return
	var d: Vector2 = n.to - n.p
	var dl := d.length()
	if dl < 4.0:
		n.wait = rng.randf_range(1.5, 6.0)
		n.to = rand_spot(n.up)
		return
	n.pace = float(n.get("pace", rng.randf() * TAU)) + dt * 0.35
	var sp: float = n.speed * (1.0 + 0.12 * sin(float(n.pace))) * clampf(dl / 22.0, 0.3, 1.0)
	var want: Vector2 = d / dl * sp + sep * sp * 0.9
	# swerve round you if you're just ahead
	var tp: Vector2 = player.p - n.p
	if tp.length() < 30.0 and tp.dot(want) > 0.0:
		var side := want.orthogonal().normalized()
		if side.dot(tp) > 0.0:
			side = -side
		want += side * sp * (1.0 - tp.length() / 30.0) * 1.2
	v = v.move_toward(want, 150.0 * dt)
	var np: Vector2 = n.p + v * dt
	if blocked(np, 5.0) or is_stair(np):
		# curve round whatever is in the way: try bending left and right
		var ok := false
		for a in [0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
			var vv := v.rotated(a) * 0.85
			np = n.p + vv * dt
			if not blocked(np, 5.0) and not is_stair(np):
				v = vv
				ok = true
				break
		if not ok:
			n.to = rand_spot(n.up)
			n.v = Vector2.ZERO
			n.mv = false
			return
	n.v = v
	n.mv = v.length() > 6.0
	if v.length() > 4.0:
		n.face = _turn(float(n.face), v.angle(), dt, 7.0)
	n.p = np
	n.walk += v.length() * dt

## Ease round toward an angle, never faster than half a turn in a third
## of a second.
func _turn(face: float, to: float, dt: float, rate: float) -> float:
	var dd := angle_difference(face, to)
	return face + clampf(dd * minf(1.0, dt * rate), -9.0 * dt, 9.0 * dt)

## Sales reps: wave when you come close, turn to follow you, point at the
## ship you're looking at, bow when you buy or rent.
func step_rep(r: Dictionary, dt: float):
	r.st += dt
	var close: bool = player.p.distance_to(r.p) < 110.0 and floor_z(player.p) <= SalesDepth.STEP_Z
	if close and not r.get("close", false) and r.state != "bow":
		r.state = "wave"
		r.st = 0.0
	r["close"] = close
	var want: float = float(r.rest)
	if close:
		want = (player.p - r.p).angle()
	r.face = lerp_angle(float(r.face), want, minf(1.0, dt * 6.0))
	match str(r.state):
		"wave":
			if r.st > 1.6:
				r.state = "idle"
				r.st = 0.0
		"bow":
			if r.st > 1.0:
				r.state = "idle"
				r.st = 0.0
		_:
			var pointing: bool = close and near is Dictionary and r.has("d") and near == r.d
			r.state = "point" if pointing else "idle"

func rep_frame(r: Dictionary) -> String:
	match str(r.state):
		"wave":
			return "vx_chr_keeper_wave" + str(int(r.st * 5.0) % 2)
		"bow":
			return "vx_chr_keeper_bow"
		"point":
			return "vx_chr_keeper_point"
	return "vx_chr_keeper_idle" + str(int((t + r.p.x * 0.01) * 1.4) % 2)

## What you're standing at: a display, the desk or the lift.
func update_near():
	near = null
	if floor_z(player.p) > SalesDepth.STEP_Z:      # on the stairs or upstairs
		return
	var p: Vector2 = player.p
	var best := INF
	for d in displays:
		var q: Vector2 = (p - d.p).rotated(-float(d.get("tilt", 0.0)))
		var score := INF
		if str(d.kind) == "holo":
			score = q.length() / 46.0
		else:
			var ax: float = float(d.rx) + REACH
			var ay: float = float(d.ry) + REACH
			score = sqrt((q.x * q.x) / (ax * ax) + (q.y * q.y) / (ay * ay))
		var tp: Vector2 = d.get("term", d.p)
		score = minf(score, p.distance_to(tp) / 40.0)
		if score < 1.0 and score < best:
			best = score
			near = d
	var dp := DESK_P * T
	if p.y > dp.y and absf(p.x - dp.x) < 90.0 and p.y - dp.y < 44.0:
		near = {"kind": "desk", "p": dp}
	var lp := LIFT_P * T
	if p.distance_to(lp + Vector2(0, -0.6 * T)) < 52.0:
		near = {"kind": "lift", "p": lp}
	for k in range(STAGE_LIFTS.size()):
		if p.distance_to(stage_lift_front(k)) < 34.0:
			near = {"kind": "stage_lift", "p": (STAGE_LIFTS[k] as Vector2) * T, "k": k}

func _unhandled_input(e: InputEvent):
	if g == null or leaving:
		return
	if g.controls.ui_captures(e):
		return
	# zoom: the flight zoom actions (wheel, or the stick clicks on a pad);
	# pinches go through FootZoom and are picked up in _process
	if e is InputEventMagnifyGesture:
		FootZoom.step(e.factor)
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("zoom_in") or e.is_action_pressed("zoom_out"):
		zoom_to = clampf(zoom_to + (0.15 if e.is_action_pressed("zoom_in") else -0.15), 1.1, 3.4)
		get_viewport().set_input_as_handled()
		return
	if modal != null:
		return
	if g.controls.hit(e, "interact") or g.controls.hit(e, "interact_alt"):
		interact()
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and near != null:
		interact()
		get_viewport().set_input_as_handled()

func interact():
	if near == null:
		return
	var d: Dictionary = near
	match str(d.kind):
		"lift":
			leave()
		"stage_lift":
			open_modal(SalesUI.LiftPicker.new(g, self))
		"desk":
			open_modal(SalesUI.Desk.new(g, self))
		_:
			if g.get("codex") != null:
				g.codex.see_ship(int(d.get("hull", -1)))
			open_modal(SalesUI.Deal.new(g, self, d))

func open_modal(m):
	if modal != null and is_instance_valid(modal):
		modal.queue_free()
	modal = m
	add_child(m)
	m.closed.connect(func():
		if modal == m:
			modal = null)

## A display (or the desk) sold or rented something: the rep bows.
func on_deal(d: Dictionary):
	d["t"] = t
	flash = 1.0
	refresh_paints()
	for r in reps:
		if r.get("d") == d or r.get("desk", false):
			r.state = "bow"
			r.st = 0.0

## The first display of a hull (the capital projector for the big ones).
func display_of(i: int) -> Dictionary:
	for d in displays:
		if int(d.hull) == i and str(d.kind) != "capital":
			return d
	for d in displays:
		if str(d.kind) == "capital" and d.list.has(i):
			d.cur = d.list.find(i)
			d.hull = i
			d.model = hull_model(i)
			return d
	return {}

## Back out: the lift up to the concourse, or out of the scene mode.
func leave():
	if leaving:
		return
	var ex = g.get("exchange")
	if ex != null and ex.get("node") == self:
		leaving = ex.to_concourse({"zone": "yard", "arrive": false, "from_lift": false})
		return
	var sc = g.get("scenes")
	if sc != null and sc.in_mode() and sc.mode == "sales_hall":
		var fc: Dictionary = opts.get("from_city", {})
		if not fc.is_empty() and g.get("sites") != null:
			# v0.77: back out through the doors into the city's showroom
			var s: Dictionary = g.sites.site(str(fc.site_key))
			g.sites.ensure_mode()
			leaving = sc.switch("surface", {"label": str(s.get("name", "")).to_upper(), "sub": g.sites.body_name(s), "site_key": str(fc.site_key), "pad": int(fc.get("pad", 0)), "spot": "showroom"})
			return
		leaving = sc.exit({"exit_label": "SHIP SALES HALL", "exit_sub": "Back to your ship"})

# ----------------------------------------------------------------- draw

func visible_at(p: Vector2, r: float, h := 0.0) -> bool:
	var q := p - Vector2(0, h * vt)
	return view_rect.grow(r).has_point(q)

func char_order(p: Vector2) -> float:
	if on_stairs(p) or (floor_z(p) >= DECK_Z - 0.5 and p.y > DECK_D * T - 8.0):
		return (DECK_D + 2) * T + 0.5
	return p.y + 0.1

func frame(base: String, dist: float, moving: bool) -> String:
	if not moving:
		return base + "_idle"
	return Gait.frame(base, dist, true, vox)

func bounce(dist: float, moving: bool) -> float:
	return Gait.bounce(dist, moving)

func to_screen(p: Vector2, h := 0.0) -> Vector2:
	return world.position + (p - Vector2(0, h * vt)) * world.scale

## The hall's voxel layer: props, the full-size hulls, people, lights.
func draw_room(v):
	for pr in props:
		if visible_at(pr[1], 140.0 * float(pr[3]), pr[5]):
			v.put(pr[0], pr[1], pr[2], pr[3], tint(pr[4]), pr[5], pr[6])
	for d in displays:
		if str(d.kind) != "ship" or not visible_at(d.p, float(d.len) * 0.6 + 60.0, 60.0):
			continue
		var hl: bool = near is Dictionary and near == d
		var pop := 0.25 * maxf(0.0, 1.0 - (t - float(d.t)) * 1.5) if float(d.t) >= 0.0 else 0.0
		var col := tint(int(paint_slot.get(int(d.hull), 0)))
		col.b = (0.12 + 0.1 * sin(t * 6.0) if hl else 0.0) + pop
		v.put(d.model, d.p, d.ang, d.sc, v.engines(col, v.ENGINES_IDLE), d.lift, d.p.y)
	for r in reps:
		if visible_at(r.p, 30.0):
			v.put(rep_frame(r), r.p, r.face, 1.0, tint(BRAND_SLOT + int(r.zone) if int(r.zone) >= 0 else HALL_SLOT), floor_z(r.p), r.p.y + 0.1)
	for n in npcs:
		if not visible_at(n.p, 30.0, floor_z(n.p)):
			continue
		if n.model != "pilot":
			Gait.crew(v, n.p, n.face, tint(n.slot), floor_z(n.p), char_order(n.p), float(n.walk), bool(n.get("mv", false)))
			continue
		var mdl: String = frame("vx_chr_player", n.walk, bool(n.get("mv", false)))
		v.put(mdl, n.p, n.face, 1.0, tint(n.slot), floor_z(n.p) + bounce(n.walk, bool(n.get("mv", false))), char_order(n.p))
	if buddy != null:
		buddy.draw(v)
	var pose := "idle" if not player.moving else Gait.pose(float(player.walk), true)
	if on_stairs(player.p) and player.moving:
		pose = "climb" + str(int(player.walk / 9.0) % 2)
	var pz := floor_z(player.p) + bounce(player.walk, player.moving)
	if g.get("personal") != null:
		g.personal.draw(v, player.p, player.face, pz, char_order(player.p), pose)
	else:
		v.put("vx_chr_player_idle", player.p, player.face, 1.0, Color(0, 0, 0, 1), pz, char_order(player.p))
	add_lights(v, 11)
	if near is Dictionary:
		v.add_light(near.p, 40.0, 140.0, HOLO, 0.8 + flash)

## The nearest lamps to the camera (the shader takes 12 lights).
func add_lights(v, n: int):
	var c := cam + Vector2(0, 160)
	var ls := lamps.duplicate()
	ls.sort_custom(func(a, b): return (a[0] as Vector2).distance_squared_to(c) < (b[0] as Vector2).distance_squared_to(c))
	for i in range(mini(n, ls.size())):
		var l: Array = ls[i]
		v.add_light(l[0], float(l[1]) + floor_z(l[0]), l[2], l[3], float(l[4]) * (1.0 + 0.04 * sin(t * 2.0 + float(i))))

func draw_holo(v):
	for d in displays:
		if str(d.kind) != "holo" or not visible_at(d.p, 120.0, 60.0):
			continue
		var bob := sin(t * 1.6 + float(d.phase)) * 2.5
		var pop := 1.0 + 0.25 * maxf(0.0, 1.0 - (t - float(d.t)) * 2.0) if float(d.t) >= 0.0 else 1.0
		var hl: bool = near is Dictionary and near == d
		v.put(d.model, d.p, t * 0.45 + float(d.phase), float(d.sc) * pop, Color(0, 0, 0.25 if hl else 0.0, 1), float(d.lift) + bob, d.p.y)
	add_lights(v, 6)

func draw_cap(v):
	for d in displays:
		if str(d.kind) != "capital" or not visible_at(d.p, 500.0, 200.0):
			continue
		var s = v.sprite(d.model)
		if s == null:
			continue
		var sc := CAP_LEN / (float(s.w) * V)
		var age := t - float(d.t)
		var grow := clampf(age * 2.5, 0.0, 1.0) if float(d.t) >= 0.0 else 1.0
		v.put(d.model, d.p, -PI * 0.5 + 0.35 * sin(t * 0.25), sc * (0.6 + 0.4 * grow), Color(0, 0, 0, 1), float(d.lift) + sin(t * 0.8) * 4.0, d.p.y)
	v.add_light(CAP_P * T, 260.0, 600.0, Color(1, 1, 1), 1.0)

func draw_out(v):
	for tr in traffic:
		var p := Vector2(float(tr.x), float(tr.y))
		if visible_at(p, 300.0):
			v.put(tr.m, p, 0.0 if float(tr.v) > 0.0 else PI, tr.sc, Color(0, 0, 0, 1), 0.0, p.y)
	v.add_light(Vector2(W * T * 0.3, -700.0), 200.0, 1400.0, Color(0.6, 0.75, 1.0), 0.8)

# ------------------------------------------------------------ 2D layers

## A flat drawing layer in room space; calls room.<fn>(self) to draw.
class Layer extends Node2D:
	var room
	var fn := ""
	func _init(r, f: String):
		room = r
		fn = f
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	func _draw():
		room.call(fn, self)

## Transform for drawing on a vertical surface standing at ground point p:
## local x is world x, local -y is height (screen-true units).
func wall(ci: CanvasItem, p: Vector2, h := 0.0):
	ci.draw_set_transform(Vector2(p.x, p.y - h * vt), 0.0, Vector2(1.0, 1.0 / sy))

## Height in wall units (see wall()) of a real height in wu.
func hw(h: float) -> float:
	return h * vt * sy

## Space through the tall windows behind the mezzanine: stars, a big blue
## planet with its ring, a distant station.
func draw_space(ci: CanvasItem):
	var x0 := -600.0
	var x1 := W * T + 600.0
	wall(ci, Vector2(0, -4.5), DECK_Z)
	var top := -1400.0
	ci.draw_rect(Rect2(x0, top, x1 - x0, 1400.0), Color("#050a18"))
	for k in range(6):
		var a := float(k) / 6.0
		ci.draw_rect(Rect2(x0, top * (1.0 - a), x1 - x0, -top / 6.0), Color(0.05 + a * 0.04, 0.08 + a * 0.05, 0.2 + a * 0.08, 0.6))
	var srng := RandomNumberGenerator.new()
	srng.seed = 9
	for i in range(520):
		var sp := Vector2(srng.randf_range(x0, x1), srng.randf_range(top, -40.0))
		var b := srng.randf_range(0.35, 1.0)
		ci.draw_rect(Rect2(sp, Vector2(2.0, 2.0) * (2.0 if b > 0.93 else 1.0)), Color(0.75 + 0.25 * b, 0.85, 1.0, b))
	# nebula haze
	for i in range(7):
		var np := Vector2(W * T * (0.55 + 0.07 * i), -500.0 - 60.0 * sin(float(i)))
		ci.draw_circle(np, 260.0 - i * 18.0, Color(0.42, 0.2, 0.6, 0.05))
	# the planet
	var pc := Vector2(W * T * 0.3, -560.0)
	var pr := 300.0
	ci.draw_circle(pc, pr + 26.0, Color(0.3, 0.6, 1.0, 0.18))
	ci.draw_circle(pc, pr + 10.0, Color(0.35, 0.65, 1.0, 0.3))
	ci.draw_circle(pc, pr, Color("#1d3f7a"))
	for k in range(9):
		var kk := float(k) / 9.0
		ci.draw_circle(pc + Vector2(-pr * 0.32 * kk, -pr * 0.3 * kk), pr * (1.0 - kk * 0.55), Color(0.25 + kk * 0.3, 0.45 + kk * 0.25, 0.85, 0.16))
	for k in range(14):
		var yy := pc.y - pr * 0.8 + k * pr * 0.115
		var half := sqrt(maxf(0.0, pr * pr - (yy - pc.y) * (yy - pc.y))) * 0.92
		ci.draw_line(Vector2(pc.x - half, yy), Vector2(pc.x + half, yy), Color(0.6, 0.8, 1.0, 0.06 + 0.04 * (k % 3)), 9.0)
	ci.draw_arc(pc, pr * 1.55, PI * 1.04, PI * 1.96, 64, Color(0.75, 0.85, 1.0, 0.25), 10.0)
	ci.draw_arc(pc, pr * 1.68, PI * 1.06, PI * 1.94, 64, Color(0.7, 0.8, 1.0, 0.14), 18.0)
	# a distant station
	var st := Vector2(W * T * 0.72, -380.0)
	ci.draw_rect(Rect2(st + Vector2(-260, -8), Vector2(520, 16)), Color(0.16, 0.2, 0.3))
	ci.draw_rect(Rect2(st + Vector2(-40, -90), Vector2(80, 180)), Color(0.18, 0.22, 0.32))
	ci.draw_rect(Rect2(st + Vector2(-120, -30), Vector2(240, 60)), Color(0.14, 0.17, 0.26))
	for k in range(12):
		ci.draw_rect(Rect2(st + Vector2(-240 + k * 42, -3), Vector2(6, 6)), Color(1.0, 0.8, 0.45, 0.9))
	ci.draw_set_transform(Vector2.ZERO)

## The window frames over space and the ceiling, the hall's big sign.
func draw_frame(ci: CanvasItem):
	wall(ci, Vector2(0, -4.5), DECK_Z)
	var steel := Color("#141a24")
	var steel2 := Color("#222b38")
	var x1 := W * T
	var sill := -hw(36.0)
	var beam := -hw(150.0)
	var lid := -hw(300.0)
	ci.draw_rect(Rect2(-600, -2400, x1 + 1200, 2400 + lid), Color("#07090e"))
	ci.draw_rect(Rect2(-600, lid - 20.0, x1 + 1200, 26.0), steel2)
	ci.draw_rect(Rect2(-600, beam - 10.0, x1 + 1200, 20.0), steel)
	ci.draw_rect(Rect2(-600, sill - 14.0, x1 + 1200, 14.0), steel2)
	for k in range(40):
		ci.draw_rect(Rect2(-600 + k * 120.0 + 30.0, beam - 3.0, 60.0, 6.0), Color(1.0, 0.72, 0.35, 0.85))
		ci.draw_rect(Rect2(-600 + k * 120.0 + 30.0, lid - 10.0, 60.0, 5.0), Color(1.0, 0.78, 0.45, 0.7))
	var x := -600.0
	while x < x1 + 600.0:
		ci.draw_rect(Rect2(x - 7.0, lid, 14.0, sill - lid), steel)
		ci.draw_rect(Rect2(x - 2.0, lid, 4.0, sill - lid), steel2)
		x += 5.0 * T
	# the big sign over the middle of the hall
	var sw := 620.0
	var sx := 75.0 * T - sw * 0.5
	var sy0 := -hw(232.0)
	ci.draw_rect(Rect2(sx - 10, sy0 - 10, sw + 20, 130), Color("#0b1220"))
	ci.draw_rect(Rect2(sx, sy0, sw, 110), Color("#101b30"))
	ci.draw_rect(Rect2(sx, sy0 + 104, sw, 6), Color(1.0, 0.7, 0.3))
	ci.draw_rect(Rect2(sx, sy0, sw, 4), Color(0.4, 0.85, 1.0))
	ci.draw_string(font, Vector2(sx, sy0 + 62), "SHIP SALES HALL", HORIZONTAL_ALIGNMENT_CENTER, sw, 58, Color("#eaf6ff"))
	ci.draw_string(font, Vector2(sx, sy0 + 94), "SIX MAKERS  ·  EVERY HULL  ·  BUY  ·  RENT  ·  INSURE", HORIZONTAL_ALIGNMENT_CENTER, sw, 22, Color(1.0, 0.75, 0.4))
	ci.draw_set_transform(Vector2.ZERO)

## The polished showroom floor: tiles, the nave runner with its amber edge
## lights, each maker's carpet with its name on the floor, the plinths and
## holo pads, and the mezzanine's floor.
func draw_floor(ci: CanvasItem):
	var rw := W * T
	var rh := H * T
	ci.draw_rect(Rect2(0, 0, rw, rh), Color("#0b0e14"))
	for y in range(0, H, 3):
		for x in range(0, W, 3):
			if (x / 3 + y / 3) % 2 == 0:
				ci.draw_rect(Rect2(x * T, y * T, 3.0 * T, 3.0 * T), Color("#0e121a"))
	# the nave
	var n0 := NAVE_X0 * T
	var n1 := NAVE_X1 * T
	ci.draw_rect(Rect2(n0, DECK_D * T, n1 - n0, rh - DECK_D * T), Color("#121824"))
	# the makers' zones
	for z in range(ZONES.size()):
		var r := zone_rect(z)
		r.position.y -= SalesDepth.STEP_Z * vt      # the platforms' tops
		var col := zone_col(z)
		ci.draw_rect(r, Color(col.r * 0.13, col.g * 0.13, col.b * 0.15, 1.0))
		for yy2 in range(0, ZONE_D, 2):
			for xx2 in range(0, ZONE_W, 2):
				if (xx2 / 2 + yy2 / 2) % 2 == 0:
					ci.draw_rect(Rect2(r.position + Vector2(xx2, yy2) * T, Vector2(2.0 * T, 2.0 * T)).intersection(r), Color(col.r * 0.17, col.g * 0.17, col.b * 0.2, 1.0))
		for k in range(3):
			ci.draw_rect(r.grow(-4.0 - k * 4.0), Color(col.r, col.g, col.b, 0.5 - k * 0.15), false, 3.0 - k)
		# chevrons pointing to the nave
		var side := int(ZONES[z].side)
		var cx := r.end.x - 1.6 * T if side < 0 else r.position.x + 1.6 * T
		for k in range(5):
			var cy := r.position.y + (4.0 + k * 3.8) * T
			var dx := 14.0 * (1 if side < 0 else -1)
			ci.draw_polyline(PackedVector2Array([Vector2(cx - dx, cy - 16), Vector2(cx + dx, cy), Vector2(cx - dx, cy + 16)]), Color(col, 0.45), 4.0)
		# the maker's name on the floor in front of its small hull
		var tx := r.position.x + (13.0 if side < 0 else 34.0) * T
		var ty := r.position.y + 20.8 * T
		ci.draw_set_transform(Vector2(tx, ty), 0.0, Vector2(1.0, 1.0))
		ci.draw_string(font, Vector2(0, 0), str(ZONES[z].short), HORIZONTAL_ALIGNMENT_CENTER, 16.0 * T, 92, Color(col, 0.5))
		ci.draw_string(font, Vector2(0, 40), str(ZONES[z].tag), HORIZONTAL_ALIGNMENT_CENTER, 16.0 * T, 34, Color(col.lightened(0.3), 0.35))
		ci.draw_set_transform(Vector2.ZERO)
	var grid := Color(0.32, 0.4, 0.52, 0.13)
	for x in range(W + 1):
		ci.draw_line(Vector2(x * T, 0), Vector2(x * T, rh), grid, 1.0)
	for y in range(H + 1):
		ci.draw_line(Vector2(0, y * T), Vector2(rw, y * T), grid, 1.0)
	# the mezzanine floor (raised DECK_Z)
	var mo := DECK_Z * vt
	ci.draw_rect(Rect2(0, -mo, rw, DECK_D * T), Color("#121019"))

## v0.29: what lies on top of the voxel floor tiles (nave and mezzanine are
## baked voxel plating now): the nave's amber edge lights, the medallion,
## the plinths and the mezzanine trim.
func draw_marks(ci: CanvasItem):
	var rw := W * T
	var rh := H * T
	var n0 := NAVE_X0 * T
	var n1 := NAVE_X1 * T
	for k in range(3):
		var a := 0.5 - k * 0.15
		var w := 2.0 + k * 5.0
		for ex in [n0 + 10.0, n1 - 10.0]:
			ci.draw_line(Vector2(ex, DECK_D * T + 60.0), Vector2(ex, rh), Color(1.0, 0.68, 0.3, a), w)
	for ex2 in [n0 + 2.2 * T, n1 - 2.2 * T]:
		ci.draw_line(Vector2(ex2, DECK_D * T + 60.0), Vector2(ex2, rh), Color(1.0, 0.62, 0.25, 0.35), 3.0)
	var ry0 := (DECK_D + 4) * T
	while ry0 < rh - T:
		ci.draw_line(Vector2(n0 + 2.2 * T, ry0), Vector2(n0 + 4.0 * T, ry0), Color(1.0, 0.62, 0.25, 0.3), 3.0)
		ci.draw_line(Vector2(n1 - 4.0 * T, ry0), Vector2(n1 - 2.2 * T, ry0), Color(1.0, 0.62, 0.25, 0.3), 3.0)
		ry0 += 3.0 * T
	var yy := DECK_D * T + 70.0
	while yy < rh:
		ci.draw_rect(Rect2(75.0 * T - 3.0, yy, 6.0, 30.0), Color(0.45, 0.85, 1.0, 0.45))
		yy += 64.0
	# floor medallion between the desk and the doors
	var mc := Vector2(75.0 * T, 85.0 * T)
	for k in range(4):
		ci.draw_arc(mc, 70.0 + k * 22.0, 0.0, TAU, 64, Color(1.0, 0.72, 0.35, 0.35 - k * 0.07), 3.0)
	ci.draw_string(font, mc + Vector2(-200, 16), "SALES HALL", HORIZONTAL_ALIGNMENT_CENTER, 400, 44, Color(0.85, 0.9, 1.0, 0.22))
	depth.draw_fixed(ci)
	# plinths: an oval of dark gloss with a glowing rim, raised PLINTH_H
	var top := Vector2(0, SalesDepth.STEP_Z * vt)
	for d in displays:
		var kind := str(d.kind)
		if kind == "ship":
			var col2: Color = zone_col(int(d.zone))
			draw_plinth(ci, d.p - top, float(d.rx), float(d.ry), float(d.tilt), col2)
			depth.hull_shadow(ci, d)
		elif kind == "holo":
			ci.draw_set_transform(d.p - top, 0.0, Vector2(1, 1))
			for k in range(4):
				ci.draw_arc(Vector2.ZERO, 30.0 + k * 9.0, 0.0, TAU, 40, Color(HOLO, 0.35 - k * 0.08), 2.0)
			ci.draw_set_transform(Vector2.ZERO)
		elif kind == "capital":
			for k in range(5):
				ci.draw_arc(d.p, float(d.rx) + 20.0 + k * 18.0, 0.0, TAU, 96, Color(HOLO, 0.32 - k * 0.06), 3.0)
	var mo := DECK_Z * vt
	ci.draw_line(Vector2(0, DECK_D * T - mo - 6.0), Vector2(rw, DECK_D * T - mo - 6.0), Color(1.0, 0.7, 0.35, 0.6), 3.0)
	# the stairs' landings
	for s in STAIRS:
		ci.draw_rect(Rect2(float(s[0]) * T, (DECK_D + 2) * T, float(s[1]) * T, 1.2 * T), Color(1.0, 0.7, 0.3, 0.12))

func draw_plinth(ci: CanvasItem, c: Vector2, rx: float, ry: float, tilt: float, col: Color):
	var pts := PackedVector2Array()
	var top := PackedVector2Array()
	for k in range(48):
		var a := TAU * float(k) / 48.0
		var q := Vector2(cos(a) * rx, sin(a) * ry).rotated(tilt)
		pts.append(c + q)
		top.append(c + q - Vector2(0, PLINTH_H * vt))
	# the side: ground outline filled, then the top over it
	ci.draw_colored_polygon(pts, Color("#151b26"))
	for k in range(48):
		var a2 := pts[k]
		var b2 := pts[(k + 1) % 48]
		var a3 := top[k]
		var b3 := top[(k + 1) % 48]
		if a2.y > c.y - ry * 0.2:
			ci.draw_colored_polygon(PackedVector2Array([a2, b2, b3, a3]), Color("#1b2230"))
	ci.draw_colored_polygon(top, Color("#1a2130"))
	# a glossy inner turntable and rim lights
	var inner := PackedVector2Array()
	for k in range(48):
		var a := TAU * float(k) / 48.0
		inner.append(c + Vector2(cos(a) * rx * 0.82, sin(a) * ry * 0.82).rotated(tilt) - Vector2(0, PLINTH_H * vt))
	ci.draw_colored_polygon(inner, Color("#202a3b"))
	top.append(top[0])
	inner.append(inner[0])
	ci.draw_polyline(top, Color(col, 0.9), 3.0)
	ci.draw_polyline(inner, Color(col, 0.35), 2.0)
	var mid := PackedVector2Array()
	for k in range(49):
		var a := TAU * float(k) / 48.0
		mid.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(tilt) - Vector2(0, PLINTH_H * vt * 0.45))
	ci.draw_polyline(mid, Color(1.0, 0.72, 0.35, 0.8), 2.0)

var _pool_tex: Texture2D

func pool_tex() -> Texture2D:
	if _pool_tex == null:
		var gt := GradientTexture2D.new()
		gt.width = 128
		gt.height = 128
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		gr.add_point(0.4, Color(1, 1, 1, 0.45))
		gt.gradient = gr
		_pool_tex = gt
	return _pool_tex

## Additive light pools on the floor.
func draw_pools(ci: CanvasItem):
	var tex := pool_tex()
	for pl in pools:
		var r: float = pl[1]
		var c: Color = pl[2]
		ci.draw_texture_rect(tex, Rect2(pl[0] - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(c.r, c.g, c.b, float(pl[3])))

## Brand banners: one hanging over the front of each zone, between its two
## full-size hulls, and one over each maker's lounge on the mezzanine.
func draw_banners(ci: CanvasItem):
	for z in range(ZONES.size()):
		var r := zone_rect(z)
		var side := int(ZONES[z].side)
		var p := Vector2(r.position.x + (30.4 if side < 0 else 32.6) * T, r.end.y - 0.5 * T)
		if visible_at(p, 240.0, 300.0):
			draw_banner(ci, p, z, 0.6 * sin(t * 0.7 + float(z)), 1.0)
	for k in range(6):
		var lp := Vector2(float(LOUNGES[k]) * T, 0.6 * T)
		if visible_at(lp, 240.0, 300.0):
			draw_banner(ci, lp, k, 0.5 * sin(t * 0.6 + float(k) * 1.7), 0.8)
	ci.draw_set_transform(Vector2.ZERO)

func draw_banner(ci: CanvasItem, p: Vector2, z: int, sway: float, k := 1.0):
	var col := zone_col(z)
	var zd: Dictionary = ZONES[z]
	ci.draw_set_transform(Vector2(p.x, p.y - (DECK_Z if p.y < DECK_D * T else 0.0) * vt), 0.0, Vector2(k, k / sy))
	var top := -hw(360.0) / k
	var bot := -hw(215.0) / k
	var w := 92.0
	var x0 := -w * 0.5 + sway
	# the hanging rod and wires
	ci.draw_line(Vector2(-w * 0.4, top - 400.0), Vector2(-w * 0.4, top), Color(0.3, 0.34, 0.4, 0.7), 2.0)
	ci.draw_line(Vector2(w * 0.4, top - 400.0), Vector2(w * 0.4, top), Color(0.3, 0.34, 0.4, 0.7), 2.0)
	ci.draw_rect(Rect2(-w * 0.6, top - 8.0, w * 1.2, 10.0), Color("#2a313d"))
	var cloth := PackedVector2Array([Vector2(x0, top), Vector2(x0 + w, top), Vector2(x0 + w + sway, bot), Vector2(x0 + w * 0.5 + sway, bot + 30.0), Vector2(x0 + sway, bot)])
	ci.draw_colored_polygon(cloth, col.darkened(0.55))
	var inner := PackedVector2Array([Vector2(x0 + 7, top + 4), Vector2(x0 + w - 7, top + 4), Vector2(x0 + w - 7 + sway, bot - 4), Vector2(x0 + w * 0.5 + sway, bot + 22.0), Vector2(x0 + 7 + sway, bot - 4)])
	ci.draw_colored_polygon(inner, col.darkened(0.25))
	inner.append(inner[0])
	ci.draw_polyline(inner, col.lightened(0.35), 2.0)
	draw_emblem(ci, Vector2(sway * 0.5, (top + bot) * 0.5 + 6.0), 26.0, str(zd.emblem), col.lightened(0.6))
	ci.draw_string(font, Vector2(x0 - 30.0, top + 34.0), str(zd.short), HORIZONTAL_ALIGNMENT_CENTER, w + 60.0, 28, Color.WHITE)
	ci.draw_string(font, Vector2(x0 - 30.0, bot - 12.0), str(zd.tag), HORIZONTAL_ALIGNMENT_CENTER, w + 60.0, 12, col.lightened(0.7))

## Simple geometric maker marks (our own designs).
func draw_emblem(ci: CanvasItem, c: Vector2, s: float, kind: String, col: Color):
	match kind:
		"chevron":
			for k in range(3):
				var y := c.y - s * 0.6 + k * s * 0.55
				ci.draw_polyline(PackedVector2Array([Vector2(c.x - s, y), Vector2(c.x, y + s * 0.45), Vector2(c.x + s, y)]), col, 6.0)
		"crate":
			ci.draw_rect(Rect2(c - Vector2(s, s * 0.8), Vector2(s * 2.0, s * 1.6)), col, false, 5.0)
			ci.draw_line(c + Vector2(-s, -s * 0.8), c + Vector2(s, s * 0.8), col, 4.0)
			ci.draw_line(c + Vector2(s, -s * 0.8), c + Vector2(-s, s * 0.8), col, 4.0)
		"crown":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-s, s * 0.6), c + Vector2(-s, -s * 0.5), c + Vector2(-s * 0.4, s * 0.05), c + Vector2(0, -s * 0.8), c + Vector2(s * 0.4, s * 0.05), c + Vector2(s, -s * 0.5), c + Vector2(s, s * 0.6), c + Vector2(-s, s * 0.6)]), col, 4.0)
		"blade":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.9, s * 0.7), c + Vector2(0, s * 0.3), c + Vector2(-s * 0.9, s * 0.7)]), col)
		"helix":
			var a := PackedVector2Array()
			var b := PackedVector2Array()
			for k in range(17):
				var y := c.y - s + k * s * 2.0 / 16.0
				a.append(Vector2(c.x + sin(k * 0.8) * s * 0.7, y))
				b.append(Vector2(c.x - sin(k * 0.8) * s * 0.7, y))
			ci.draw_polyline(a, col, 4.0)
			ci.draw_polyline(b, col.darkened(0.2), 4.0)
		_:
			var e := PackedVector2Array()
			for k in range(25):
				var an := TAU * float(k) / 24.0
				e.append(c + Vector2(cos(an) * s, sin(an) * s * 0.5))
			ci.draw_polyline(e, col, 4.0)
			ci.draw_circle(c, s * 0.28, col)

## Additive glow over everything: light shafts from the ceiling onto the
## plinths, holo pad beams, the capital projector's beams.
func draw_fx(ci: CanvasItem):
	for d in displays:
		var kind := str(d.kind)
		if not visible_at(d.p, 400.0, 200.0):
			continue
		if kind == "ship":
			var col: Color = Color(str(ZONES[int(d.zone)].light))
			var w0: float = float(d.rx) * 0.7
			var gp: Vector2 = d.p
			var tp := gp - Vector2(0, 520.0 * vt)
			ci.draw_polygon(PackedVector2Array([tp + Vector2(-w0 * 0.25, 0), tp + Vector2(w0 * 0.25, 0), gp + Vector2(w0, 0), gp + Vector2(-w0, 0)]),
				PackedColorArray([Color(col, 0.0), Color(col, 0.0), Color(col, 0.12), Color(col, 0.12)]))
		elif kind == "holo":
			var base: Vector2 = d.p - Vector2(0, 20.0 * vt)
			var hi: Vector2 = d.p - Vector2(0, (float(d.lift) + 6.0) * vt)
			var fl := 0.12 + 0.05 * sin(t * 9.0 + float(d.phase))
			ci.draw_polygon(PackedVector2Array([base + Vector2(-6, 0), base + Vector2(6, 0), hi + Vector2(42, 0), hi + Vector2(-42, 0)]),
				PackedColorArray([Color(HOLO, fl * 2.0), Color(HOLO, fl * 2.0), Color(HOLO, 0.0), Color(HOLO, 0.0)]))
		elif kind == "capital":
			var rr: float = float(d.rx) * 0.83
			for k in range(4):
				var a := PI / 4.0 + k * PI / 2.0
				var bp: Vector2 = d.p + Vector2(cos(a), sin(a)) * rr - Vector2(0, 26.0 * CAP_SCALE * vt)
				var hp: Vector2 = d.p - Vector2(0, float(d.lift) * vt)
				var fl2 := 0.10 + 0.04 * sin(t * 7.0 + k)
				ci.draw_polygon(PackedVector2Array([bp + Vector2(-4, 0), bp + Vector2(4, 0), hp + Vector2(30, 0), hp + Vector2(-30, 0)]),
					PackedColorArray([Color(HOLO, fl2 * 2.5), Color(HOLO, fl2 * 2.5), Color(HOLO, fl2 * 0.4), Color(HOLO, fl2 * 0.4)]))
	# a warm wash down from the window line onto the mezzanine
	if visible_at(Vector2(75.0 * T, 0), 2000.0, 100.0):
		var y0 := -DECK_Z * vt
		ci.draw_polygon(PackedVector2Array([Vector2(0, y0 - 80.0), Vector2(W * T, y0 - 80.0), Vector2(W * T, y0 + 120.0), Vector2(0, y0 + 120.0)]),
			PackedColorArray([Color(0.4, 0.6, 1.0, 0.05), Color(0.4, 0.6, 1.0, 0.05), Color(0.4, 0.6, 1.0, 0.0), Color(0.4, 0.6, 1.0, 0.0)]))
