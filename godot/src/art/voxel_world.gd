extends RefCounted
## Voxel presentation of the world: which objects are drawn as voxel models,
## voxel asteroids that are carved away voxel by voxel as they are mined, and
## the additive effects layer (engine plumes, beam glow, lamp halos).
## Visual only: reads game state, never changes it (saves are unaffected).

const Keepsakes := preload("res://src/stations/keepsakes.gd")
const BaseDeck = preload("res://src/stations/base_deck.gd")
const Voxel = preload("res://src/art/voxel.gd")
const Packed := preload("res://src/art/packed_tex.gd")
const Refit = preload("res://src/core/refit.gd")
const HullFit = preload("res://src/art/hull_fit.gd")
const VOXEL := 1.5
const Odd := preload("res://src/galaxy/odd_rocks.gd")
const ROCK_VARIANTS := 10      # the ordinary ones, then the odd ones (odd_rocks.gd vol)
const ROCK_VOLUMES := 16
const Energy = preload("res://src/art/energy.gd")
const DECK := 6.0          # refinery deck height (voxels) that its moving parts stand on

## Vehicle kinds with voxel models (content.json UNITS keys).
## Unit models: these three keep their drone names, the rest are vx_unit_<key>.
const UNIT_SPRITES := {"drone": "vx_drone_miner", "collector": "vx_drone_collector", "robot": "vx_drone_robot"}
## Hull models are vx_ship_<key> (see hull_name).
## Structures use vx_struct_<key> when that model exists (see struct_name).
const STRUCT_SPRITES := {"refinery": "vx_refinery"}
## Hub station add-on modules by station level: [model, offset, scale].
const HUB_MODULES := [
	[["vx_struct_power", Vector2(-92, -34), 0.42], ["vx_struct_power", Vector2(92, -34), 0.42]],
	[["vx_struct_terminal", Vector2(-96, 40), 0.4], ["vx_struct_terminal", Vector2(96, 40), 0.4]],
	[["vx_struct_depot", Vector2(-58, -86), 0.38], ["vx_struct_depot", Vector2(58, -86), 0.38]],
]

var g
var fit               # HullFit: guns, turrets, radiators and mast on your hull (hull_fit.gd)
var far               # FarRocks: zoomed-out rocks as one batch of dots (far_rocks.gd)
var layer             # Voxel node (lit voxel objects, behind the game node's own drawing)
var fx: Node2D        # additive glow on top of the world
var dark: Node2D      # behind it all: the murk round a criminal base
var over: Node2D      # normal-blend layer just over the hull: battle damage soot and smoke

# rock volumes: variant -> {s, z, mat: PackedByteArray, top: PackedByteArray, bot: PackedByteArray, r}
var vols := {}
var rock_cache := {}  # "variant|n" -> ImageTexture (uncut)
var rock_state := {}  # rock id -> {tex, data, hs, cut, n, s, u, v, removed, ...} (cut rocks)
var rocks_of = null   # the world rock_state, rock_info and seen_rocks belong to
## Zoomed out further than this, vehicles draw as dots in the far batch.
const FAR_UNIT_ZOOM := 0.2
const UNIT_DOT := Color(0.62, 0.9, 1.0)
const CARVE_PER_FRAME := 120   # bites carved per frame across all rocks
var carve_left := CARVE_PER_FRAME
var seen_rocks := {}  # id -> last position (for break-up bursts)

func _init(game):
	g = game
	fit = HullFit.new(game)
	layer = Voxel.new(game)
	layer.draw_fn = draw_layer
	layer.material.set_shader_parameter("shade_reach", 60.0)     # tall stations throw their whole shadow
	layer.material.set_shader_parameter("rock_beds", true)
	layer.material.set_shader_parameter("soft", 0.5)             # white hulls keep their plates in full sun
	fx = Node2D.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fx.material = m
	fx.draw.connect(draw_fx)
	# battle damage over the hull: soot and smoke need normal blending
	over = Node2D.new()
	over.draw.connect(draw_over)

func attach(parent: Node):
	far = preload("res://src/galaxy/far_rocks.gd").new(g)
	parent.add_child(far)
	dark = Node2D.new()         # the murk round a criminal base (galaxy/dens.gd)
	dark.show_behind_parent = true
	dark.draw.connect(func(): g.dens.draw_haze(dark))
	parent.add_child(dark)
	parent.add_child(layer)
	parent.add_child(over)
	parent.add_child(fx)

func redraw():
	layer.queue_redraw()
	over.queue_redraw()
	fx.queue_redraw()
	dark.queue_redraw()

func unit_name(key: String) -> String:
	return str(UNIT_SPRITES.get(key, "vx_unit_" + key))

func has_unit(u: Dictionary) -> bool:
	return layer.has_sprite(unit_name(str(g.db.unit(int(u.kind)).key)))

func has_hull() -> bool:
	return layer.has_sprite(hull_name())

## The player's hull is drawn (photo mode can hide it).
func ship_shown() -> bool:
	if g.get("battle") != null and g.battle.pod_on():
		return false          # you are in the escape pod (fleet_battle.gd)
	if g.epod.on():
		return false
	return has_hull() and not (g.get("photo") != null and g.photo.hiding_self())

## v0.24 hull models are built at true scale per class (0.18 m per voxel
## for small ships up to 1.08 m for the Worldbreaker). In flight the size gap
## is compressed so big ships stay playable on screen.
const FLIGHT_K := {"S": 0.7, "M": 0.9, "L": 1.15, "XL": 1.5, "X": 1.9}

func hull_scale() -> float:
	var h: Dictionary = g.db.hull(int(g.S.hull_id))
	return float(FLIGHT_K.get(str(h.get("cls", "S")), 1.0)) * float(preload("res://src/stations/ship_layout.gd").GROWN.get(str(h.key), {}).get("k", 1.0))

## The player's paint scheme (purchases.refit), in the PAINT_SLOT tint: which
## scheme on which hull it holds. Factory finish draws untinted.
var paint_applied := ""

func paint_tint() -> Color:
	var key: String = Refit.paint_of(g.S, int(g.S.hull_id))
	if key == "" or Refit.paint_def(key).is_empty() or Refit.paint_def(key).has("model"):
		return Color(0, 0, 0, 1)
	var on := "%s@%d" % [key, int(g.S.hull_id)]
	if on != paint_applied:
		Refit.paint_into(layer, Refit.PAINT_SLOT, g.S, int(g.S.hull_id))
		paint_applied = on
	return Color(float(Refit.PAINT_SLOT) / 255.0, 0, 0, 1)

func hull_name() -> String:
	return Refit.model_of(g.S, int(g.S.hull_id), g.db)

func struct_name(b: Dictionary) -> String:
	if b.has("outpost"):
		return "vx_struct_outpost"
	var key := str(b.key)
	return str(STRUCT_SPRITES[key]) if STRUCT_SPRITES.has(key) else "vx_struct_" + key

func has_struct(b: Dictionary) -> bool:
	return layer.has_sprite(struct_name(b))

## The hub model at this planet, and the deck round it (base_deck.gd).
var base_deck = null

func deck():
	if base_deck == null:
		base_deck = BaseDeck.new(g)
	return base_deck

func hub_name() -> String:
	return deck().hub_name(int(g.S.current))

func has_station() -> bool:
	return layer.has_sprite(hub_name()) and centre_kind() != "none"

## What stands at the centre of this planet: your "hub", a trade "station"
## or "none" (open space).
func centre_kind() -> String:
	return g.base.hub_kind(int(g.S.current)) if g.get("base") != null else "hub"

## Crusher positions: the hub's and one per drop-off structure.
func crushers() -> Array:
	var out: Array = [g.industry.hub_crusher()] if centre_kind() == "hub" else []
	for b in g.world().structures:
		if g.db.struct_by_key[b.key].has("dropoff"):
			out.append(g.industry.crusher_pos(b.p))
	return out

# ------------------------------------------------------------ voxel layer

func draw_layer(v):
	if g.S.is_empty():
		return
	fx_q.clear()
	g.strikes.begin()
	g.blasts.begin_waves()
	carve_left = CARVE_PER_FRAME
	var d = g.drawer
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	if not is_same(w, rocks_of):
		# another planet or save: its rocks reuse the same ids
		rocks_of = w
		rock_state.clear()
		rock_info.clear()
		seen_rocks.clear()
	v.material.set_shader_parameter("rock_tint", rock_tone(str(g.db.planets[wi].type)))
	apply_livery(wi)
	if g.deep.inside():
		g.deep.draw_layer(self, v)
		return
	if has_station() and d.visible(Vector2.ZERO, maxf(1100.0, g.base_hull.reach() + 200.0) if g.base_hull.on(wi) else 1100.0):
		draw_station(v, w)
	if home_hull():
		g.harbour.view.draw(v, liv)
	else:
		g.harbour.view.away()
	if has_megas():
		draw_megas(v, wi)
	for b in w.structures:
		if has_struct(b) and d.visible(b.p, 140):
			if str(b.key) == "refinery":
				draw_refinery(v, b)
			else:
				draw_struct(v, b)
	g.universe.draw_voxel(v, wi)
	g.explore.draw_voxel(v, wi)
	g.salvage.draw_voxel(v, wi)
	g.watch.draw_voxel(v, wi)
	g.drops.draw_voxel(v, wi)
	g.sraid.draw_voxel(v, wi)
	g.life.draw_voxel(v)
	g.flutter.draw_voxel(v)
	g.drifter.draw_voxel(v)
	g.haunts.draw_voxel(v)
	g.gentle.draw_voxel(v)
	g.factions.draw_voxel(v, wi)
	g.combat_view.draw_voxel(v, wi)
	g.ffx.draw_voxel(v, wi)
	g.jrings.draw_voxel(v)
	if g.exchange != null:
		g.exchange.draw_voxel(v, wi)
	if g.get("traffic") != null:
		g.traffic.draw_voxel(v, wi)
	g.freight.draw_voxel(v, wi)
	if g.get("haul") != null:
		g.haul.draw_voxel(v, wi)
	if g.get("ground") != null:
		g.ground.draw_voxel(v, wi)
	if g.get("fuel") != null:
		d.draw_rescue_voxel(v)
	if has_grinder():
		for c in crushers():
			if d.visible(c, 60):
				draw_crusher(v, c)
		draw_intake(v, w)
	glints = 0
	see_scale()
	var oi := 0
	for o in w.ore:
		oi += 1
		if d.visible(o.p, 20) and not d.behind(o.p):
			draw_ore(v, o, oi)
	var alive := {}
	var lod: bool = far != null and far.active()
	if far != null:
		far.begin()
	# the drawer already picked this frame's on-screen rocks (same test)
	var same_frame: bool = d.vis_frame == Engine.get_process_frames()
	for r in (d.vis_rocks if same_frame else w.rocks):
		if same_frame or (d.visible(r.p, float(r.size) * 1.3) and not d.behind(r.p)):
			if lod and far.wants(r):
				far.add(r.p, float(r.size), int(r.type))
				var sr = seen_rocks.get(int(r.id))
				if sr != null:
					sr[0] = r.p
			else:
				draw_rock(v, r)
			alive[int(r.id)] = true
	burst_destroyed(alive)
	step_debris()
	draw_debris(v)
	g.blasts.draw_voxel(v)
	g.strikes.draw_voxel(v)
	g.abfx.draw_voxel(v, w)
	g.lightspeed.draw_voxel(v)
	draw_streaks(v)
	g.blasts.end_waves()
	for u in w.units:
		if float(u.get("transit", 0.0)) <= 0.0 and has_unit(u) and d.visible(u.p, 140) and not d.behind(u.p):
			if lod and far.z() < FAR_UNIT_ZOOM:
				far.add_col(u.p, 7.0 / far.z(), UNIT_DOT)
			else:
				draw_unit(v, u)
	if far != null:
		far.finish()
	draw_me(v)

## Your own ship, all that moves on it, and the light it throws.
func draw_me(v):
	if ship_shown():
		var ab = g.get("abilities")
		# the Cloak (abilities.gd): the hull comes apart into a shimmer
		var veil: float = ab.veil() if ab != null else 0.0
		var tint: Color = v.energy(ab.def("cloak").col, -0.2, 0.93 * veil) if veil > 0.0 else paint_tint()
		var down: float = g.base_hull.landed()        # sinking through your bay's roof door
		fit.parts.step()
		v.spun = g.sroll.spin(v)
		fit.parts.put_hull(v, hull_name(), g.S.player, float(g.S.facing), hull_scale() * (1.0 - 0.12 * down), tint, -g.base_hull.LAND_SINK * down, null, fit.parts.me)
		if veil <= 0.0:
			Thrusters.work(v, "me", hull_name(), g.S.player, float(g.S.facing), hull_scale() * (1.0 - 0.12 * down), -g.base_hull.LAND_SINK * down,
				(g.S.player as Vector2).y, float(g.time), Thrusters.PUSH, 1.0 if float(g.S.fuel) > 0.0 else 0.0)
		# Decoy Holo (abilities.gd): a hologram of your hull flies on
		if ab != null and ab.decoy_on():
			var flick := 0.5 + 0.5 * sin(float(g.time) * 31.0)
			v.put(hull_name(), ab.decoy.p, float(ab.decoy.a), hull_scale(), v.energy(ab.def("decoy_holo").col, 0.0, 0.08 + 0.2 * flick))
		if veil <= 0.0:
			draw_cargo_pods(v)
			fit.draw_voxel(v)
		v.spun = []
		g.mfx.draw_voxel(v)
		g.odd.draw_voxel(v)
		if g.get("damage") != null:
			g.damage.draw_voxel(v)
	# local lights: mining impacts and laser flares light nearby voxels
	for b in g.beams:
		v.add_light(b[1], 10.0, 70.0 + float(b[3]) * 10.0, b[2], 1.4)
	if ship_shown():
		var lit: float = (0.35 + 0.65 * g.strikes.burning()) * g.drops.my_lights()
		for p in fit.parts.spots(v, hull_name(), "engine", fit.parts.me, g.S.player, float(g.S.facing), hull_scale()):
			v.add_light(p - Vector2.from_angle(float(g.S.facing)) * 8.0, 6.0, 45.0, Color(0.35, 0.65, 1.0), lit)

func rock_tone(tone: String) -> Color:
	match tone:
		"volcanic": return Color(1.08, 0.86, 0.78)
		"frozen": return Color(0.9, 1.0, 1.15)
		"crystalline": return Color(0.98, 0.92, 1.12)
		"metallic": return Color(0.92, 0.96, 1.05)
		"desert": return Color(1.15, 1.0, 0.8)
		"toxic": return Color(0.95, 1.08, 0.85)
	return Color(1.0, 0.97, 0.94)

func draw_unit(v, u: Dictionary):
	var key := str(g.db.unit(int(u.kind)).key)
	g.machines.draw_unit(v, u, key, unit_name(key))      # frames, tools and loads (machines.gd)

func draw_refinery(v, b: Dictionary):
	var s = v.sprite("vx_refinery")
	if s == null:
		return
	var p: Vector2 = b.p
	var working := str(b.get("status", "")) in ["working", "researching"]
	v.put("vx_refinery", p, 0.0)
	var parts: Dictionary = s.parts
	var lift := DECK * VOXEL
	var o := p.y + 0.5
	var t: float = g.time
	if parts.has("drum"):
		var dr: Dictionary = parts.drum
		v.put(dr.sprite, p + Vector2(dr.pos[0], dr.pos[1]), t * (2.4 if working else 0.3), 1.0, Color(0, 0, 0, 1), lift * 0.5, o)
	if parts.has("fan"):
		var fa: Dictionary = parts.fan
		v.put(fa.sprite, p + Vector2(fa.pos[0], fa.pos[1]), t * 6.0, 1.0, Color(0, 0, 0, 1), lift, o)
	if parts.has("conveyor"):
		var cv: Dictionary = parts.conveyor
		var fr := int(t * float(cv.fps)) % int(cv.frames) if working else 0
		v.put(str(cv.sprite) % fr, p + Vector2(cv.pos[0], cv.pos[1]), 0.0, 1.0, Color(0, 0, 0, 1), lift * 0.5, o)
	if parts.has("crane"):
		var cr: Dictionary = parts.crane
		var sw: Array = cr.swing_deg
		var k := 0.5 + 0.5 * sin(t * 0.35)
		var deg: float = lerpf(float(sw[0]), float(sw[1]), smoothstep(0.1, 0.9, k)) if working else float(cr.rest_deg)
		v.put(cr.sprite, p + Vector2(cr.pos[0], cr.pos[1]), deg_to_rad(deg), 1.0, Color(0, 0, 0, 1), lift, o + 0.1)
	# furnace glow lights the deck around it
	for f in v.anchor("vx_refinery", "furnace", p, 0.0):
		var fl := 0.8 + 0.2 * sin(t * 13.0) + 0.1 * sin(t * 31.0)
		v.add_light(f, 14.0, 70.0, Color(1.0, 0.5, 0.15), (1.2 if working else 0.4) * fl)

## Any structure model: body plus its animated parts from the manifest
## (spinning dishes, a swinging assembly arm).
func draw_struct(v, b: Dictionary):
	var name := struct_name(b)
	var s = v.sprite(name)
	var p: Vector2 = b.p
	var working := str(b.get("status", "")) in ["working", "researching"]
	v.put(name, p, 0.0, 1.0, liv)
	draw_parts(v, s, p, 1.0, working)
	for f in v.anchor(name, "furnace", p, 0.0) + v.anchor(name, "core", p, 0.0):
		var fl := 0.85 + 0.15 * sin(g.time * 11.0)
		v.add_light(f, 14.0, 60.0, Color(1.0, 0.6, 0.2), (1.0 if working else 0.35) * fl)

func draw_parts(v, s: Dictionary, p: Vector2, sc: float, working: bool):
	var t: float = g.time
	var o := p.y + 0.5
	for key in s.parts:
		var pt: Dictionary = s.parts[key]
		if not pt.has("sprite"):
			continue
		var lift := float(pt.get("lift", float(pt.get("z", 0.0)) * VOXEL)) * sc
		var at := p + Vector2(pt.pos[0], pt.pos[1]) * sc
		var a := 0.0
		if pt.get("spin", false):
			var rpm := float(pt.get("rpm", 6.0)) * (1.0 if working else 0.35)
			a = t * rpm * TAU / 60.0 * float(pt.get("dir", 1.0))
		elif pt.has("swing_deg"):
			var sw: Array = pt.swing_deg
			var k := 0.5 + 0.5 * sin(t * 0.6)
			a = deg_to_rad(lerpf(float(sw[0]), float(sw[1]), smoothstep(0.1, 0.9, k)) if working else float(pt.get("rest_deg", sw[0])))
		if pt.has("pivot"):
			at -= (Vector2(pt.pivot[0], pt.pivot[1]) * sc).rotated(a)
		v.put(str(pt.sprite), at, a, sc, liv, lift, o + 0.1)

## Your home base is drawn from its rooms (stations/base_hull.gd).
func home_hull() -> bool:
	return g.base_hull.on(int(g.S.current)) and g.base_hull.ready(layer)

## The hub on its deck, its rotating radar and the modules it grows with level.
func draw_station(v, w: Dictionary):
	if home_hull():
		var hl = g.base_hull
		hl.draw(v, liv)
		var gd: float = hl.ground(g.S.player)
		if ship_shown() and gd >= 0.0:
			v.shadow(hull_name(), g.S.player, float(g.S.facing), hull_scale(), hl.SHIP_SHADE, gd, 14.0)
		draw_links(v, w)
		return
	var lk := look(int(g.S.current))
	var K: float = g.industry.HUB_SCALE
	var hub := hub_name()
	var lvl: int = g.drawer.station_level(w)
	deck().draw(v, int(g.S.current), w, lk, lvl)
	v.put(hub, Vector2.ZERO, 0.0, K, liv)
	draw_parts(v, v.sprite(hub), Vector2.ZERO, K, true)
	v.shadow(hub, Vector2.ZERO, 0.0, K, BaseDeck.SHADE)
	for b in w.structures:
		if not g.db.struct_by_key[b.key].has("field") and has_struct(b) and g.drawer.visible(b.p, 180):
			v.shadow(struct_name(b), b.p, 0.0, 1.0, BaseDeck.SHADE)
	if ship_shown() and deck().under(int(g.S.current), g.S.player):
		v.shadow(hull_name(), g.S.player, float(g.S.facing), hull_scale(), BaseDeck.SHADE + 5.0e5, 0.0, 16.0)
	draw_links(v, w)
	var mods: Array = lk.mods
	for i in range(mini(lvl, mods.size())):
		for m in mods[i]:
			if v.has_sprite(m[0]):
				v.put(m[0], m[1], 0.0, m[2], liv)
				v.shadow(m[0], m[1], 0.0, m[2], BaseDeck.SHADE)
	draw_settlement(v, lk, lvl)
	for b in v.anchor(hub, "beacon", Vector2.ZERO, 0.0, K):
		v.add_light(b, 30.0 * K, 60.0 * K, Color(1.0, 0.85, 0.6), 0.6)

# ------------------------------------------------- connectors and transport
# Ring buildings hang off the hub on open glass transit tubes with trams
# running in them; outlying field structures (depots, refineries, terminals)
# are served by free-flying cargo ferries (draw_ferries). Trams run faster
# and busier while their building is working; ferries fly only to ones with cargo.

const LINK_SEG := 24.0       # tube segment length (16 voxels)
const LINK_Z := 6.0          # tube floor height (4 voxels)
const HUB_R := 150.0         # where tubes and ferry berths start: the hub's edge

func links(w: Dictionary) -> Array:
	var out: Array = []   # [from, to, working, field, uid]
	var k := 0
	for b in w.structures:
		var working := str(b.get("status", "")) in ["working", "researching"]
		var field: bool = g.db.struct_by_key[b.key].has("field")
		var d: Vector2 = b.p
		if field:
			out.append([d.normalized() * HUB_R, d, working, true, k])
		elif not g.base_hull.on(int(g.S.current)):      # at home they stand in the works yard
			var half: Vector2 = layer.size_of(struct_name(b)) * 0.5 if has_struct(b) else Vector2(40, 40)
			var reach := minf(half.x, half.y) * 0.85
			out.append([d.normalized() * HUB_R, d - d.normalized() * reach, working, false, k])
		k += 1
	return out

func draw_links(v, w: Dictionary):
	if not v.has_sprite("vx_link_tube"):
		return
	var t: float = g.time
	var style := str(look(int(g.S.current)).link)
	cable_fx.clear()
	pipe_fx.clear()
	var field: Array = []
	for l in links(w):
		var a: Vector2 = l[0]
		var e: Vector2 = l[1]
		var dir := (e - a).normalized()
		var ang := dir.angle()
		var L := a.distance_to(e)
		if l[3]:
			field.append(l)
			continue
		if not g.drawer.visible((a + e) * 0.5, L * 0.5 + 40.0):
			continue
		if style == "cable" and v.has_sprite("vx_link_cablepylon"):
			draw_cableway(v, a, e, l[2], int(l[4]))
			continue
		var seg: String = {"bridge": "vx_link_bridge", "pipe": "vx_link_pipe"}.get(style, "vx_link_tube")
		if not v.has_sprite(seg):
			seg = "vx_link_tube"
		var n := maxi(1, int(ceil(L / LINK_SEG)))
		var step := L / n
		for i in range(n):
			var c := a + dir * (step * (i + 0.5))
			v.put(seg, c, ang, 1.0, liv, 0.0, c.y)
		v.put("vx_link_pylon", e, 0.0, 1.0, liv, 0.0, e.y + 0.05)
		if seg == "vx_link_pipe":
			# pipelines carry pulses of product instead of trams
			pipe_fx.append([a, e, 0.5 if l[2] else 0.2, int(l[4])])
			continue
		# trams shuttle back and forth; a working building gets a second car
		var cars := 2 if l[2] else 1
		var speed := 0.32 if l[2] else 0.16
		for c2 in range(cars):
			var ph := fmod(t * speed + float(l[4]) * 0.37 + c2 * 0.5, 2.0)
			var f := ph if ph < 1.0 else 2.0 - ph
			f = smoothstep(0.0, 1.0, f) * 0.9 + 0.05
			var tp := a + dir * L * f
			v.put("vx_link_tram", tp, ang if ph < 1.0 else ang + PI, 1.0, Color(0, 0, 0, 1), LINK_Z, tp.y + 0.3)
	draw_ferries(v, field)

## Cargo ferries are free traffic, not shuttles on rails. Each one sits on a
## berth on the hub rim, lifts off, flies its own curved course to one of the
## outlying structures (a different one and a different course each trip),
## sets down on its pad, turns on the spot while it loads, and flies a new
## curve home to a new berth. Ferries only exist while there is cargo to
## move: one for each outlying structure that is working or has had a drone
## or transport drop off ore in the last 45 s, none otherwise.
## Stateless: every trip comes from g.time and a hash of (ferry, trip), so
## nothing is saved and the traffic replays the same.
const FERRY_DOCK := 3.5      # seconds parked at each end
const FERRY_SPEED := 70.0    # cruise speed, world units per second
const FERRY_MAX := 8
const FERRY_PAD_H := 16.0    # height parked on a deck
const FERRY_CRUISE_H := 30.0 # extra height at mid-flight

func _fh(i: int, k: int, c: int) -> float:
	return float(hash([i, k, c]) & 0xffff) / 65535.0

## Field structure ferry i visits on trip k (only working ones are passed in).
func _ferry_dest(field: Array, i: int, k: int) -> Vector2:
	var l: Array = field[int(_fh(i, k, 1) * field.size()) % field.size()]
	return (l[1] as Vector2) + Vector2.from_angle(_fh(i, k, 2) * TAU) * 6.0

## Hub berth ferry i leaves from on trip k: on the rim, roughly facing its destination.
func _ferry_berth(field: Array, i: int, k: int) -> Vector2:
	var d := _ferry_dest(field, i, k)
	return Vector2.from_angle(d.angle() + (_fh(i, k, 3) - 0.5) * 1.4) * HUB_R

## One leg as a cubic curve [p0, c1, c2, p3]; the bends are hashed per leg.
func _ferry_leg(p0: Vector2, p3: Vector2, i: int, k: int, c: int, out_dir: Vector2) -> Array:
	var L := p0.distance_to(p3)
	var c1 := p0 + out_dir.rotated((_fh(i, k, c) - 0.5) * 1.2) * L * (0.3 + 0.2 * _fh(i, k, c + 1))
	var side := (p3 - p0).orthogonal().normalized() * L * (_fh(i, k, c + 2) - 0.5) * 0.9
	var c2 := p3 + (p0 - p3) * 0.3 + side
	return [p0, c1, c2, p3]

func _bez(q: Array, u: float) -> Vector2:
	var w := 1.0 - u
	return q[0] * w * w * w + q[1] * 3.0 * w * w * u + q[2] * 3.0 * w * u * u + q[3] * u * u * u

func _bez_dir(q: Array, u: float) -> Vector2:
	var w := 1.0 - u
	return (q[1] - q[0]) * 3.0 * w * w + (q[2] - q[1]) * 6.0 * w * u + (q[3] - q[2]) * 3.0 * u * u

func draw_ferries(v, field: Array):
	if not v.has_sprite("vx_link_ferry"):
		return
	for fp in ferry_poses(field, g.time):
		var p: Vector2 = fp[0]
		var h: float = fp[2]
		if not g.drawer.visible(p, 30):
			continue
		v.put("vx_link_ferry", p, fp[1], 1.0, Color(0, 0, 0, 1), h, p.y + h * 0.01)
		if fp[3] > 0.0:
			ferry_fx.append([p - Vector2(0, h * layer.view_tan), fp[1], clampf(fp[3] * 2.0, 0.3, 1.0)])

## Where every ferry is at time t: [pos, heading, height, flight 0..1].
## field is links() rows for the outlying structures; only those with cargo get ferries.
func ferry_poses(field: Array, t: float) -> Array:
	var drops: Dictionary = g.fleet.recent_drop if g.fleet != null else {}
	field = field.filter(func(l): return l[2] or float(drops.get(l[1], -1e9)) > t - 45.0)
	var out: Array = []
	if field.is_empty():
		return out
	var far := 0.0
	for l in field:
		far = maxf(far, (l[1] as Vector2).length())
	var n := mini(FERRY_MAX, field.size())
	var fly := maxf(6.0, far * 1.3 / FERRY_SPEED)
	var period := 2.0 * (fly + FERRY_DOCK)
	for i in range(n):
		var tt: float = t + (float(i) / n + _fh(i, 0, 9) * 0.3) * period
		var k := int(floor(tt / period))
		var ph := tt - k * period
		var berth := _ferry_berth(field, i, k)
		var dest := _ferry_dest(field, i, k)
		var home := _ferry_berth(field, i, k + 1)
		var outq := _ferry_leg(berth, dest, i, k, 10, berth.normalized())
		var back := _ferry_leg(dest, home, i, k, 20, (home - dest).normalized().rotated((_fh(i, k, 30) - 0.5) * 2.0))
		var p: Vector2
		var heading: float
		var f := 0.0   # 0 parked .. 1 cruising
		if ph < FERRY_DOCK:
			# parked on the hub berth, swinging round from the last arrival to face out
			var pd := _ferry_dest(field, i, k - 1)
			var prev := _ferry_leg(pd, berth, i, k - 1, 20, (berth - pd).normalized().rotated((_fh(i, k - 1, 30) - 0.5) * 2.0))
			p = berth
			heading = lerp_angle(_bez_dir(prev, 1.0).angle(), _bez_dir(outq, 0.0).angle(), smoothstep(0.3, 0.9, ph / FERRY_DOCK))
		elif ph < FERRY_DOCK + fly:
			var u := smoothstep(0.0, 1.0, (ph - FERRY_DOCK) / fly)
			p = _bez(outq, u)
			heading = _bez_dir(outq, clampf(u, 0.02, 0.98)).angle()
			f = sin(u * PI)
		elif ph < 2.0 * FERRY_DOCK + fly:
			# set down on the structure's pad, turning while it loads
			p = dest
			heading = lerp_angle(_bez_dir(outq, 1.0).angle(), _bez_dir(back, 0.0).angle(), smoothstep(0.3, 0.9, (ph - FERRY_DOCK - fly) / FERRY_DOCK))
		else:
			var u := smoothstep(0.0, 1.0, (ph - 2.0 * FERRY_DOCK - fly) / fly)
			p = _bez(back, u)
			heading = _bez_dir(back, clampf(u, 0.02, 0.98)).angle()
			f = sin(u * PI)
		out.append([p, heading, FERRY_PAD_H + FERRY_CRUISE_H * pow(f, 0.6), f])
	return out

var ferry_fx: Array = []   # [screen pos, heading, thrust] for this frame's plumes

# ------------------------------------------------------------ ore grinder
# The hub's ore grinder (vx_crusher, art/voxel/pipeline/buildings.py): gravity
# masts haul delivered chunks into the hopper, they sink to the
# toothed rolls and are ground, chips and dust spray from the throat, and the
# gravel rides the conveyor into the receiving bin. The simulation is in
# industry.gd (step_intake); everything here is presentation.

const GRAVEL_SPEED := 16.0      # belt speed, world units / s (matches the belt frames)
var gravel: Array = []          # {c, x, y, m, tint, a, s}: cubes riding a grinder belt
var grind_geo_set := false

func has_grinder() -> bool:
	return layer.has_sprite("vx_crusher")

## Feed the model's anchors to the simulation once, so chunks fall where the
## rolls are drawn.
func sync_grind_geo():
	if grind_geo_set or not has_grinder():
		return
	grind_geo_set = true
	var mo: Array = layer.anchor("vx_crusher", "mouth", Vector2.ZERO, 0.0)
	var ni: Array = layer.anchor("vx_crusher", "nip", Vector2.ZERO, 0.0)
	if not mo.is_empty() and not ni.is_empty():
		g.industry.grind_geo = {"mouth": mo[0], "nip": ni[0]}

func grind_z(key: String, fallback: float) -> float:
	var s = layer.sprite("vx_crusher")
	return float(s.get(key, fallback)) * VOXEL if s != null else fallback * VOXEL

## Belt frames advance while anything rides the belt or the rolls are busy.
func belt_running(c: Vector2) -> bool:
	if float(g.industry.crusher_kick.get(c, 0.0)) > 0.0:
		return true
	for gr in gravel:
		if gr.c == c:
			return true
	return false

func draw_crusher(v, c: Vector2):
	sync_grind_geo()
	var kick := float(g.industry.crusher_kick.get(c, 0.0))
	var busy := kick > 0.0
	# a one-voxel shudder while the rolls bite
	var o := c + (Vector2(signf(sin(g.time * 70.0)) * 0.75, 0.0) if busy else Vector2.ZERO)
	var s = v.sprite("vx_crusher")
	v.put("vx_crusher", o, 0.0)
	var running := belt_running(c)
	for key in s.parts:
		var pt: Dictionary = s.parts[key]
		var at: Vector2 = o + Vector2(pt.pos[0], pt.pos[1])
		var lift := float(pt.get("z", 0)) * VOXEL
		if pt.has("frames"):
			var fr := int(g.time * float(pt.get("fps", 8))) % int(pt.frames) if running else 0
			v.put(str(pt.sprite) % fr, at, 0.0, 1.0, Color(0, 0, 0, 1), lift, o.y + 0.05)
		else:
			var rate := (10.0 if busy else 1.2) if str(key).begins_with("gear") else (7.0 if busy else 1.5)
			var a: float = g.time * rate * float(pt.get("dir", 1.0))
			v.put(str(pt.sprite), at, a, 1.0, Color(0, 0, 0, 1), lift, o.y + 0.1)
	draw_gravel(v, c)

## Delivered chunks on their way in, held in the beams at mast
## height, sinking down the funnel to the rolls, then shaking apart in the nip.
func draw_intake(v, w: Dictionary):
	var rim := grind_z("rim_z", 15.0)
	var roll := grind_z("roll_z", 4.0) + 3.0 * VOXEL
	var emit := grind_z("emit_z", 15.0)
	for c in w.get("intake", []):
		var p: Vector2 = c.p
		if not g.drawer.visible(p, 60):
			continue
		var n := int(c.n)
		var tint := Color(float(c.t) / 255.0, 0, 0, 1)
		var st := int(c.s)
		if st == 0:
			var spin := float(c.age) * 3.0 + float(c.seed)
			var z := lerpf(emit * 0.6, rim + 4.0, clampf(float(c.age) * 0.8, 0.0, 1.0))
			v.put(ore_name(int(c.t), n), p, spin, 1.0, tint, z, p.y + z * 0.01 + 0.2)
		elif st == 1:
			var z := lerpf(rim, roll, smoothstep(0.0, 1.0, float(c.get("drop", 0.0))))
			v.put(ore_name(int(c.t), mini(n, 7)), p, float(c.seed), 0.8, tint, z, c.to.y + 0.3)
		else:
			var k := clampf(float(c.age) / 0.25, 0.0, 1.0)
			var jig := Vector2(randf_range(-1.0, 1.0), randf_range(-0.6, 0.6))
			v.put(ore_name(int(c.t), mini(n, 7)), p + jig, randf() * TAU, 0.8 - 0.5 * k, tint, roll - k * 2.0, c.to.y + 0.3)

## Lifted screen point of a ground-plane position at height z (world units).
func lifted(p: Vector2, z: float) -> Vector2:
	return p - Vector2(0, z * layer.view_tan)

## Mast tops for the gravity beams (screen space, lifted to the emitter discs).
func grind_emitters(c: Vector2) -> Array:
	var out: Array = []
	var z := grind_z("emit_z", 15.0)
	for e in layer.anchor("vx_crusher", "emitters", c, 0.0):
		out.append(lifted(e, z))
	return out

## The grinder mast nearest to chunk c, where its gravity beam starts.
func mast_near(c: Dictionary) -> Vector2:
	var em := grind_emitters(c.to)
	var at := intake_screen(c)
	var e: Vector2 = em[0] if not em.is_empty() else at
	for x in em:
		if x.distance_squared_to(at) < e.distance_squared_to(at):
			e = x
	return e

## Where a held chunk is drawn (screen space), for the beam's grip end.
func intake_screen(c: Dictionary) -> Vector2:
	var rim := grind_z("rim_z", 15.0)
	var emit := grind_z("emit_z", 15.0)
	return lifted(c.p, lerpf(emit * 0.6, rim + 4.0, clampf(float(c.age) * 0.8, 0.0, 1.0)))

## While a chunk is in the rolls: grey dust cubes kick up out of the throat.
func grind_fx(to: Vector2, c: Dictionary, _dt: float):
	if randf() > 0.6 or (g.settings.get("motion", false) and randf() < 0.6):
		return
	var np_: Vector2 = g.industry.nip(to)
	var roll := grind_z("roll_z", 4.0)
	add_debris({"p": np_ + Vector2(randf_range(-6, 6), randf_range(-3, 3)), "z": roll + 2.0, "v": Vector2(randf_range(-16, 16), randf_range(-10, 10)),
		"vz": randf_range(30, 60), "a": randf() * TAU, "av": randf_range(-8, 8), "m": 32 + randi() % 2, "tint": 0.0,
		"s": 1, "life": randf_range(0.35, 0.6), "max": 0.0, "ore": false, "hot": 0.0, "grind": true})

## A chunk is ground: a burst of ore-tinted chips out of the throat, and its
## gravel drops onto the belt toward the bin.
func grind_out(to: Vector2, c: Dictionary):
	var np_: Vector2 = g.industry.nip(to)
	var roll := grind_z("roll_z", 4.0)
	var tint := float(c.t) / 255.0
	for k in range(5):
		add_debris({"p": np_ + Vector2(randf_range(-4, 4), randf_range(-2, 2)), "z": roll + 3.0, "v": Vector2(randf_range(-20, 20), randf_range(-14, 14)),
			"vz": randf_range(40, 80), "a": randf() * TAU, "av": randf_range(-12, 12), "m": 240, "tint": tint,
			"s": 1, "life": randf_range(0.3, 0.5), "max": 0.0, "ore": false, "hot": 0.0, "grind": true})
	var bi: Array = layer.anchor("vx_crusher", "belt_in", Vector2.ZERO, 0.0)
	var bo: Array = layer.anchor("vx_crusher", "belt_out", Vector2.ZERO, 0.0)
	if bi.is_empty() or bo.is_empty():
		return
	for k in range(clampi(int(c.n) / 2, 2, 6)):
		gravel.append({"c": to, "x": float(bi[0].x) - k * 3.0 - randf() * 2.0, "end": float(bo[0].x), "y": float(bi[0].y) + randf_range(-3.5, 3.5),
			"m": 240 if randf() < 0.6 else 32 + randi() % 4, "tint": tint, "a": randf() * TAU, "s": 1 + int(randf() < 0.5)})

## Gravel riding the belt; at the end it tips into the bin.
func draw_gravel(v, c: Vector2):
	var bz := grind_z("belt_z", 4.0) + 2.0 * VOXEL
	var dt := clampf(g.time - gravel_t, 0.0, 0.1)
	gravel_t = g.time
	var keep: Array = []
	for gr in gravel:
		if gr.c != c:
			keep.append(gr)
			continue
		gr.x = float(gr.x) + GRAVEL_SPEED * dt
		if float(gr.x) > float(gr.end):
			var bin: Array = layer.anchor("vx_crusher", "bin", c, 0.0)
			if not bin.is_empty():
				add_debris({"p": c + Vector2(float(gr.end), float(gr.y)), "z": bz, "v": (bin[0] - (c + Vector2(float(gr.end), float(gr.y)))) * 1.6,
					"vz": 10.0, "a": float(gr.a), "av": randf_range(-6, 6), "m": int(gr.m), "tint": float(gr.tint),
					"s": int(gr.s), "life": 0.45, "max": 0.0, "ore": false, "hot": 0.0, "grind": true})
			continue
		keep.append(gr)
		var x0: float = layer.anchor("vx_crusher", "belt_in", Vector2.ZERO, 0.0)[0].x
		if float(gr.x) >= x0:
			var p := c + Vector2(float(gr.x), float(gr.y))
			v.put_tex(cube(int(gr.m), int(gr.s)), p, float(gr.a), 1.0, Color(float(gr.tint), 0, 0, 1), float(gr.s) + 1.0, bz, c.y + 0.08)
	gravel = keep

var gravel_t := 0.0

## The hold rides in cargo pods clamped to the hull by gravity (one per
## ~30 units of capacity, at least two, up to the hull's six mounts).
func pod_count() -> int:
	return clampi(int(ceil(float(g.ship.st.cap) / 30.0)), 2, 6)

func pod_mounts() -> Array:
	var s = layer.sprite(hull_name())
	var out: Array = []
	if s == null or not layer.has_sprite("vx_cargo_pod"):
		return out
	var mounts: Array = fit.parts.ride(layer, hull_name(), "cargo", fit.parts.me)
	for i in range(mini(pod_count(), mounts.size())):
		out.append(mounts[i])
	return out

func draw_cargo_pods(v):
	var ang := float(g.S.facing)
	var bob := sin(g.time * 2.2) * 0.6
	var mounts := pod_mounts()
	for i in range(mounts.size()):
		var m: Vector2 = mounts[i]
		var open := roundi(g.haul.lid(i) * 3.0) if g.get("haul") != null else 0
		var local: Vector2 = m * hull_scale() + Vector2(0, signf(m.y) * bob)
		# the pod's clamp lugs face +y (port mounts are flipped to face the hull)
		var a := ang + (PI if m.y < 0.0 else 0.0)
		# sort by the pod's own depth: pods on the far side of the hull draw
		# behind it, so they never show through when the ship turns
		var p: Vector2 = g.S.player + local.rotated(ang)
		v.put("vx_cargo_pod" + ("_%d" % open if open > 0 else ""), p, a, 1.0, Color(0, 0, 0, 1), 0.0, p.y)
		if open > 0:
			v.add_light(p, 12.0, 26.0, Color(0.4, 0.9, 1.0), 0.25 * open)

# ------------------------------------------------------------ megastructures

const MEGA_POS := {"orbital_shipyard": Vector2(-560, 420), "refinery_complex": Vector2(560, 420),
	"logistics_gate": Vector2(0, -680), "industrial_ring": Vector2(0, 640)}

func has_megas() -> bool:
	return layer.has_sprite("vx_mega_gate_seg")

## [key, position, built fraction, finished stages, stage count] for this planet.
func megas(wi: int) -> Array:
	var out: Array = []
	# v0.71: a Great station is crowned with its speciality's megastructure
	var co = g.get("colonies")
	if co != null and co.stage(wi) >= 2:
		var mk := str(co.MEGA_OF.get(co.template(wi), ""))
		if MEGA_POS.has(mk) and g.db.mega_by_key.has(mk):
			var n: int = g.db.mega_by_key[mk].stages.size()
			out.append([mk, MEGA_POS[mk], 1.0, n, n])
	return out

## Megastructures assemble piece by piece as their stages are funded.
func draw_megas(v, wi: int):
	for me in megas(wi):
		var key: String = me[0]
		var pos: Vector2 = me[1]
		var frac: float = me[2]
		if not g.drawer.visible(pos, 300):
			continue
		match key:
			"logistics_gate":
				var segs := 24
				for k in range(segs):
					var f := float(k) / segs
					if f >= frac:
						continue
					var a := k * TAU / segs
					v.put("vx_mega_gate_seg", pos + Vector2.from_angle(a) * 130.0, a + PI / 2)
			"industrial_ring":
				var n := int(frac * 8.0 + 0.999)
				for k in range(n):
					v.put("vx_mega_ring_seg", pos + Vector2((k - 3.5) * 52.0, 0), 0.0)
			_:
				var model := "vx_struct_shipyard" if key == "orbital_shipyard" else "vx_refinery"
				var parts := maxi(1, int(frac * 4.0 + 0.999))
				for k in range(parts):
					var off := Vector2((k % 2 - 0.5) * 120.0, (k / 2 - 0.5) * 100.0)
					v.put(model, pos + off, 0.0, 0.85)

func hull_half_length() -> float:
	return layer.size_of(hull_name()).x * 0.56 * hull_scale()

# --------------------------------------------------------------- loose ore
# Loose ore is a small broken-off piece of what grows on the asteroids, in the
# ore's own colours (art/voxel/pipeline/ores.py, which says what each look is).

const ORE_LOOK := {"crystal": "spire", "precious": "spire", "exotic": "burst", "radioactive": "burst", "ice": "column", "gas": "nodule"}

static func ore_look(cat: String) -> String:
	return str(ORE_LOOK.get(cat, "chunk"))

## The model of a piece of n units of resource t.
func ore_name(t: int, n: int) -> String:
	var sc := 0 if n < 3 else (1 if n < 8 else 2)
	return "vx_ore_%s_%d_%d" % [ore_look(str(g.db.res(t).get("cat", "metal"))), sc, (t + n) % 2]

## i: its place in the list, so no two pieces bob or glint together.
func draw_ore(v, o: Dictionary, i := 0):
	var t: float = g.time
	var p: Vector2 = o.p
	# a slow tumble round the vertical, like a shard drifting in space
	var spin := fposmod(p.x * 0.037 + p.y * 0.021 + t * 0.6, TAU)
	# thrown off a rock it flies high, then settles as it slows
	var fast := minf((o.get("v", Vector2.ZERO) as Vector2).length() * 0.18, 10.0)
	var z := 2.0 + fast + sin(t * 1.7 + i * 2.4) * 1.3
	v.put(ore_name(int(o.type), int(o.n)), p, spin, 1.0, Color(float(o.type) / 255.0, 0, 0, 1), z, p.y)
	glint(v, p, z + 11.0, i * 0.618, 0.36)

# ---------------------------------------------------------------- glints

const GLINT_EVERY := 3.4      # seconds between one crystal's glints
const GLINT_LEN := 0.13       # share of that it shows
const MAX_GLINTS := 24
const GLINT_COL := Color("#dff4ff")
var glints := 0               # drawn this frame

## Where in its cycle a crystal is: [which glint this is, 0..1 through it or -1].
func glint_at(seed_: float) -> Array:
	var u: float = g.time / GLINT_EVERY + seed_
	var f := fposmod(u, 1.0) / GLINT_LEN
	return [int(floor(u)), f if f < 1.0 else -1.0]

## A crystal at p, z up, catching the light now and then.
func glint(v, p: Vector2, z: float, seed_: float, k := 0.6):
	if glints >= MAX_GLINTS or coarse():
		return
	var f: float = glint_at(seed_)[1]
	if f < 0.0:
		return
	glints += 1
	v.put("vx_fx_star", p, f * 0.9, k * sin(f * PI), v.energy(GLINT_COL, 0.4), z, p.y + 30.0)

# ------------------------------------------------------------- asteroids

func volume(k: int) -> Dictionary:
	if vols.has(k):
		return vols[k]
	var vd := load_volume(k)
	vols[k] = vd
	return vd

## Rock volume k from its baked cache (assets/voxel/vx_rock_NN.vol, written
## by tools/bake_volumes.gd), falling back to decoding the volume texture.
## Exports ship only the cache (export_presets.cfg leaves out *_vol.png).
## Decoding walks 144 x 144 x 108 voxels in script, about a fifth of a second
## a rock on a desktop and several times that in the browser, so the game ships the cache.
## Thread-safe: touches no scene or GPU state, so the preloader can run it on a
## worker thread.
static func load_volume(k: int) -> Dictionary:
	var name := "vx_rock_%02d" % k
	var f := FileAccess.open_compressed(Voxel.DIR + name + ".vol", FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f != null:
		var vd = f.get_var()
		if vd is Dictionary and int(vd.get("bake", 0)) == VOL_BAKE:
			return vd
	return decode_volume(k)

const VOL_BAKE := 2      # bump when decode_volume's output changes

static func decode_volume(k: int) -> Dictionary:
	var name := "vx_rock_%02d" % k
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Voxel.DIR + name + ".json"))
	var res = load(Voxel.DIR + name + "_vol.png")
	var img: Image = res if res is Image else res.get_image()
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var S := int(man.vol_size[0])
	var Z := int(man.vol_size[2])
	var raw := img.get_data()
	var mat := PackedByteArray()
	mat.resize(S * S * Z)
	var top := PackedByteArray()
	top.resize(S * S)
	var bot := PackedByteArray()
	bot.resize(S * S)
	var tmat := PackedByteArray()
	tmat.resize(S * S)
	var foot := PackedByteArray()     # where the ore at a column's top ends
	foot.resize(S * S)
	var under := PackedByteArray()    # the rock's own top below that (0 = open space)
	under.resize(S * S)
	var ao := PackedByteArray()       # how open to the sky its top is
	ao.resize(S * S)
	var map = load(Voxel.DIR + name + ".png")
	var mimg: Image = map if map is Image else map.get_image()
	mimg.convert(Image.FORMAT_RGBA8)
	var mraw := mimg.get_data()
	var W := S * Z
	for y in range(S):
		var row := S - 1 - y
		for x in range(S):
			var t := 0
			var b := 255
			var tm := 0
			var ft := 0
			var un := 0
			var ore := -9
			for z in range(Z):
				var o := (row * W + z * S + x) * 4
				if raw[o + 3] > 127:
					var m := raw[o]
					mat[(z * S + y) * S + x] = m
					t = z + 1
					tm = m
					if m < 240:
						un = z + 1
						ft = un
					else:
						if z != ore + 1:
							ft = z
						ore = z
					if b == 255:
						b = z
			foot[y * S + x] = ft
			under[y * S + x] = un
			ao[y * S + x] = mraw[(row * S + x) * 4 + 2]
			top[y * S + x] = t
			bot[y * S + x] = 0 if b == 255 else b
			tmat[y * S + x] = tm
	var tm := 0
	for q in range(S * S):
		tm = maxi(tm, top[q])
	return {"bake": VOL_BAKE, "foot": foot, "under": under, "ao": ao, "tips": tips(S, top, tmat), "s": S, "z": Z, "mat": mat, "top": top, "bot": bot, "tmat": tmat, "r": float(man.radius), "top_max": tm}

## The points of a rock's bigger crystals, from its middle: x, y (down), height.
static func tips(S: int, top: PackedByteArray, tmat: PackedByteArray) -> PackedVector3Array:
	var out := PackedVector3Array()
	for y in range(4, S - 4):
		for x in range(4, S - 4):
			var q := y * S + x
			if tmat[q] != M_CORE or top[q] < 24:
				continue
			var best := true
			for j in range(-4, 5):
				for i in range(-4, 5):
					var o := top[q + j * S + i]
					if o > top[q] or (o == top[q] and (j < 0 or (j == 0 and i < 0))):
						best = false
			if best:
				out.append(Vector3(x + 0.5 - S * 0.5, S * 0.5 - y - 0.5, top[q]))
	return out

func variant(r: Dictionary) -> int:
	var odd: Dictionary = Odd.info(r)
	if not odd.is_empty():
		return int(odd.vol)
	return (int(r.get("shape", 0)) * 7 + int(r.id)) % ROCK_VARIANTS

# Rocks are drawn at ROCK_VOX, half the world's voxel, like the ships. Their
# images come in steps of ROCK_STEP voxels, each stretched a few percent to
# fit, so a belt of a thousand rocks shares a couple of hundred of them. Zoomed
# out, where a fine voxel would be smaller than a pixel, a rock takes the image
# of one half its size: a quarter of the shading and no shimmer.

const ROCK_VOX := 0.75
const ROCK_STEP := 8
const ROCK_MAX_N := 256       # the giants keep to this, at a slightly bigger voxel
const COARSE_PX := 1.2       # screen pixels to a world unit under which that happens
const M_CORE := 243

func coarse() -> bool:
	return low_now

var low_now := false          # worked out once a frame (draw_layer)

func see_scale():
	var px: float = far.z() if far != null else float(g.zoom)
	if layer.is_inside_tree():
		px *= layer.get_viewport().get_final_transform().get_scale().x
	low_now = px < COARSE_PX

## How a rock of this size is drawn: [n, s, u] = image size, canonical voxels
## to image voxels, world units per image voxel.
static func rock_fit(size: float, vd: Dictionary, low := false) -> Array:
	var want := float(vd.s) * size / (ROCK_VOX * (2.0 if low else 1.0) * float(vd.r))
	var n := clampi(ceili(want / ROCK_STEP) * ROCK_STEP, ROCK_STEP * 2, ROCK_MAX_N)
	var s := float(n) / float(vd.s)
	return [n, s, size / (float(vd.r) * s)]

## A rock's image, n wide, two maps one below the other (read by
## shaders/voxel.gdshader; put_tex is told with map_w = -n):
##  * n rows, the data map: R height, G material, B AO, A bottom (the column's
##    lowest voxel, for the angled camera);
##  * n rows, for columns topped with ore: B where the ore ends, R the top of
##    the rock below it and G that rock's material. A crystal leaning out has
##    a gap between the two.
func build_rock_image(vd: Dictionary, s: float, n: int) -> Image:
	var job := {"vd": vd, "s": s, "n": n, "j": 0, "px": null}
	while not rock_rows(job, 1 << 62):
		pass
	return job.img

## Works on a rock image row by row until the clock (usec) reaches `until`.
## True when it is done: the image is in job.img. The browser build has one
## thread, and a big rock takes several frames' worth of it (loader.gd).
## Thread-safe: writes only to its own job.
func rock_rows(job: Dictionary, until: int) -> bool:
	var vd: Dictionary = job.vd
	var s: float = job.s
	var n: int = job.n
	var S: int = vd.s
	var top: PackedByteArray = vd.top
	var tmat: PackedByteArray = vd.tmat
	var bot: PackedByteArray = vd.bot
	var aos: PackedByteArray = vd.ao
	var foot: PackedByteArray = vd.foot
	var under: PackedByteArray = vd.under
	if job.px == null:
		# worked out once for every column and every height
		var cols_ := PackedInt32Array()
		var x0_ := PackedInt32Array()
		var fx_ := PackedFloat64Array()
		for i in range(n):
			cols_.append(clampi(int((float(i) + 0.5) / s), 0, S - 1))
			var x := (float(i) + 0.5) / s - 0.5
			x0_.append(clampi(int(x), 0, S - 2))
			fx_.append(clampf(x - float(x0_[i]), 0.0, 1.0))
		var tall_ := PackedInt32Array()
		for t in range(256):
			tall_.append(maxi(1, roundi(t * s)))
		job.cols = cols_
		job.x0 = x0_
		job.fx = fx_
		job.tall = tall_
		var px_ := PackedInt32Array()
		px_.resize(n * n * 2)
		job.px = px_
	var cols: PackedInt32Array = job.cols
	var x0: PackedInt32Array = job.x0
	var fx: PackedFloat64Array = job.fx
	var tall: PackedInt32Array = job.tall
	var px: PackedInt32Array = job.px       # a texel each: R | G << 8 | B << 16 | A << 24
	job.px = false                          # one owner, or writing copies it
	var smooth := s > 1.15     # a giant: ease the steps its bigger voxels would leave
	var j: int = job.j
	while j < n:
		var row := cols[n - 1 - j] * S   # image row j -> y index
		var o := j * n - 1
		var y0 := x0[n - 1 - j] * S
		var fy := fx[n - 1 - j]
		for i in range(n):
			o += 1
			var c := row + cols[i]
			var t := top[c]
			if t == 0:
				continue
			var hi := tall[t]
			var m := tmat[c]
			if smooth and m < 240:
				# height between columns, eased across small steps and left sharp at big ones
				var q := y0 + x0[i]
				var h0 := top[q]
				var h1 := top[q + 1]
				var h2 := top[q + S]
				var h3 := top[q + S + 1]
				if h0 != t or h1 != t or h2 != t or h3 != t:
					if mini(mini(h0, h1), mini(h2, h3)) >= maxi(maxi(h0, h1), maxi(h2, h3)) - 5:
						hi = maxi(1, roundi(lerpf(lerpf(h0, h1, fx[i]), lerpf(h2, h3, fx[i]), fy) * s))
			if m >= 240:
				var uh := roundi(under[c] * s)
				px[o + n * n] = uh | (interior(vd, s, n, i, j, float(uh)) if uh > 0 else 0) << 8 | clampi(roundi(foot[c] * s), uh, hi - 1) << 16 | 255 << 24
			px[o] = hi | m << 8 | aos[c] << 16 | (255 - mini(int(bot[c] * s), mini(hi - 1, 127))) << 24
		j += 1
		if j & 3 == 0 and Time.get_ticks_usec() >= until:
			break
	job.j = j
	job.px = px
	if j < n:
		return false
	job.img = Image.create_from_data(n, n * 2, false, Image.FORMAT_RGBA8, px.to_byte_array())
	job.px = null
	return true

## Where the beam has cut (rect): knock down slivers left standing between
## bites, and shade each cut column by how far its neighbours stand over it.
## Whole ones keep the shade they were made with.
func bake_ao(data: PackedByteArray, hs: PackedFloat32Array, cut: PackedByteArray, n: int, rect: Rect2i):
	for j in range(maxi(3, rect.position.y), mini(n - 3, rect.end.y)):
		for i in range(maxi(3, rect.position.x), mini(n - 3, rect.end.x)):
			var q := j * n + i
			var h := hs[q]
			if h <= 0.0:
				continue
			# up to two columns thick: lower all round, two away, but for one side
			var a2 := hs[q + 2]
			var b2 := hs[q - 2]
			var c2 := hs[q + 2 * n]
			var d2 := hs[q - 2 * n]
			var most := minf(minf(maxf(a2, b2), maxf(c2, d2)), h)
			if h > most + 4.0 and (cut[q + 1] | cut[q - 1] | cut[q + n] | cut[q - n]) != 0 and int(a2 < h - 4.0) + int(b2 < h - 4.0) + int(c2 < h - 4.0) + int(d2 < h - 4.0) >= 3:
				h = 0.0 if most <= 255 - data[q * 4 + 3] else most
				hs[q] = h
				cut[q] = 1
				data[q * 4] = int(h)
				if h <= 0.0:
					data[q * 4 + 3] = 0
					continue
				data[q * 4 + 1] = 35
			if cut[q] == 0:
				continue
			var occ := clampf(hs[q + 1] - h, 0.0, 5.0) + clampf(hs[q - 1] - h, 0.0, 5.0) + clampf(hs[q + n] - h, 0.0, 5.0) + clampf(hs[q - n] - h, 0.0, 5.0)
			occ += clampf(hs[q + 3] - h, 0.0, 8.0) + clampf(hs[q - 3] - h, 0.0, 8.0) + clampf(hs[q + 3 * n] - h, 0.0, 8.0) + clampf(hs[q - 3 * n] - h, 0.0, 8.0)
			var a := int(clampf(1.0 - occ * 0.022, 0.3, 1.0) * 255.0)
			data[q * 4 + 2] = a

var rock_img := {}    # "variant|n" -> Image, kept so mining a rock needn't build it again

## A finished image from the loader (or built here).
func keep_rock(key: String, img: Image):
	rock_img[key] = img
	rock_cache[key] = null if lean else ImageTexture.create_from_image(img)      # a phone: once it is drawn

var lean: bool = Packed.lean()

## On foot no rock is drawn: a phone lets their pictures go (the images stay).
func rest_rocks():
	if not lean:
		return
	for key in rock_cache:
		rock_cache[key] = null
	rock_info.clear()

## The image of variant k at n, or null while the loader is still building it.
func rock_tex(k: int, n: int, s: float):
	var key := str(k) + "|" + str(n)
	if not rock_cache.has(key):
		var ld = g.get("loader") if g else null
		if ld != null and n > ld.SYNC_ROCK_N:
			# big image: built off the main thread (or in slices), shown when ready
			ld.want_rock(k, s, n)
			return null
		keep_rock(key, build_rock_image(volume(k), s, n))
	if rock_cache[key] == null:
		rock_cache[key] = ImageTexture.create_from_image(rock_img[key])
	return rock_cache[key]

## Per-rock draw data that only changes with the rock's size and the zoom:
## variant, image size, scale and depth bound (saves recomputing them for every
## rock every frame, which mattered in the browser build).
var rock_info := {}   # rock id -> {size, k, low, n, s, u, zmax, tex}

func info_of(r: Dictionary, low := false) -> Dictionary:
	var id := int(r.id)
	var info = rock_info.get(id)
	var k := variant(r)
	if info != null and info.size == float(r.size) and info.k == k and info.low == low:
		return info
	var vd := volume(k)
	var fit_ := rock_fit(float(r.size), vd, low)
	var fresh := {"size": float(r.size), "k": k, "low": low, "n": fit_[0], "s": fit_[1], "u": fit_[2],
		"zmax": float(vd.top_max) * float(fit_[1]) + 1.0, "tex": null}
	if info != null and info.size == fresh.size and info.k == k and info.tex != null and rock_tex(k, fresh.n, fresh.s) == null:
		return info            # the new one is still being built: keep the old
	rock_info[id] = fresh
	return fresh

func draw_rock(v, r: Dictionary):
	var hp := float(r.hp)
	var mx := float(r.max)
	if hp < mx * 0.999:
		carve(r, clampf(hp / maxf(1.0, mx), 0.0, 1.0))
	var pos: Vector2 = r.p
	var id := int(r.id)
	if g.crack.over > 0.0 and id == g.crack.rid:
		pos += Vector2(randf_range(-1, 1), randf_range(-1, 1)) * float(r.size) * 0.05 * g.crack.over      # too hot: it shakes
	var seen = seen_rocks.get(id)
	if seen == null:
		seen_rocks[id] = [pos, float(r.size), int(r.type)]
	else:
		seen[0] = pos
		seen[1] = float(r.size)
	var st = rock_state.get(id)
	if st != null and st.size != float(r.size):
		st = null
	var info: Dictionary = info_of(r, st == null and coarse())      # a cut rock has just the fine one
	var tex: Texture2D = info.tex
	if st != null:
		tex = st.tex
	elif tex == null:
		tex = rock_tex(info.k, info.n, info.s)
		if tex == null:
			return
		info.tex = tex
	var hit := float(r.get("hit", 0.0))
	if hit > 0.0:
		r.hit = hit - 0.016
	var sec := int(r.get("sec", -1))
	var tint := Color(float(r.type) / 255.0, float(maxi(0, sec)) / 255.0, clampf(hit * 1.5, 0.0, 0.22), 1.0)
	var sc := float(info.u) / VOXEL
	if far != null and far.active():
		v.put_ground(tex, pos, float(r.spin), tint, info.zmax, sc, -float(info.n))
	else:
		v.put_tex(tex, pos, float(r.spin), sc, tint, info.zmax, 0.0, null, -float(info.n))
		rock_glint(v, r, info, st)
		g.odd.draw_rock(v, r)

## One of the rock's crystals catches the light, a different one each time.
func rock_glint(v, r: Dictionary, info: Dictionary, st):
	var vd: Dictionary = vols[info.k]
	var n: int = vd.tips.size()
	if n == 0 or glints >= MAX_GLINTS:
		return
	var sd := int(r.id) * 0.618
	var at := glint_at(sd)
	if at[1] < 0.0:
		return
	var tip: Vector3 = vd.tips[posmod(int(at[0]) * 7 + int(r.id), n)]
	if st != null:
		var c := (Vector2(tip.x, tip.y) * float(st.s) + Vector2(st.n, st.n) * 0.5).floor()
		if st.cut[int(c.y) * int(st.n) + int(c.x)] != 0:
			return
	var k := float(info.s) * float(info.u)
	glint(v, r.p + (Vector2(tip.x, tip.y) * k).rotated(float(r.spin)), tip.z * k, sd)

# ----------------------------------------------------- voxel-by-voxel mining

## Remove voxels from a damaged rock until its carved fraction matches the
## damage. Voxels go from the column tops nearest the impact point, so craters
## grow where the beam hits; each removed voxel can fly off as debris.
func carve(r: Dictionary, frac: float):
	var id := int(r.id)
	var k := variant(r)
	var vd := volume(k)
	var st = rock_state.get(id)
	if st == null or st.size != float(r.size):
		var ft := rock_fit(float(r.size), vd)
		var key := str(k) + "|" + str(ft[0])
		var n_: int = ft[0]
		var img: Image = rock_img.get(key)
		if img == null:
			img = build_rock_image(vd, ft[1], n_)
		var d0 := img.get_data()
		var h0 := PackedFloat32Array()
		h0.resize(n_ * n_)
		var total := 0.0
		for q in range(n_ * n_):
			if d0[q * 4 + 3] > 0:
				h0[q] = d0[q * 4]
				total += d0[q * 4]
		var cut0 := PackedByteArray()
		cut0.resize(n_ * n_)
		st = {"size": float(r.size), "n": n_, "s": ft[1], "u": ft[2], "v": k, "data": d0, "hs": h0, "cut": cut0,
			"total": total, "removed": 0.0, "turns": 0, "reach": 0.0, "touched": Rect2i(n_ / 2, n_ / 2, 1, 1), "tex": ImageTexture.create_from_image(img)}
		rock_state[id] = st
	# carve up to ~45% of the visible volume by the time the rock breaks
	var target: float = (1.0 - frac) * float(st.total) * 0.45
	# bites are shared out across every rock carved this frame, so a fleet
	# mining at once costs the same as one ship; rocks catch up next frame
	var budget := mini(80, carve_left)
	if budget <= 0:
		return
	if st.removed >= target:
		return
	var n: int = st.n
	var s: float = st.s
	var u: float = st.u
	var impact := impact_point(r)
	# cubes only fly off a rock that a visible beam is cutting right now. A
	# rock also carves when nothing is lasering it: catching up on damage
	# done off-screen or before its carve state was rebuilt, an excavator's
	# splash on its neighbours, charges, collisions. Spraying cubes there
	# looked like an invisible laser working on rocks nobody was mining.
	var lasered := beam_on(r)
	# rock-local texel coords of the impact (undo position, spin, scale)
	var lp: Vector2 = (impact - r.p).rotated(-float(r.spin)) / u + Vector2(n, n) * 0.5
	# a copy each: the arrays in st are shared until written
	var data: PackedByteArray = st.data
	var hs: PackedFloat32Array = st.hs
	var cut: PackedByteArray = st.cut
	st.data = null
	st.hs = null
	st.cut = null
	var c := Vector2i(int(clampf(lp.x, 0, n - 1)), int(clampf(lp.y, 0, n - 1)))
	if int(st.turns) == 0:
		st.touched = Rect2i(c, Vector2i.ONE)
	while st.removed < target and budget > 0:
		# best column: tallest within a small radius of the impact, nearest first
		var best := -1
		var best_score := -1e9
		var rad := int((2.0 + st.removed / maxf(1.0, float(st.total)) * 14.0) * VOXEL / u + float(st.reach))
		# a bite is several columns wide, so sampling a wide crater every few
		# columns misses nothing
		var stp := maxi(1, rad / 6)
		for j in range(maxi(0, c.y - rad), mini(n, c.y + rad + 1), stp):
			for i in range(maxi(0, c.x - rad), mini(n, c.x + rad + 1), stp):
				var h := hs[j * n + i]
				if h <= 0.0:
					continue
				var score := h * 0.6 - Vector2(i, j).distance_to(lp)
				if score > best_score:
					best_score = score
					best = j * n + i
		if best < 0:
			# nothing left near the impact: look wider from now on
			st.reach = float(st.reach) + maxf(3.0, rad * 0.4)
			budget -= 1
			carve_left -= 1
			if rad > n * 2:
				break
			continue
		var bi := best % n
		var bj := best / n
		var old_mat := data[best * 4 + 1]
		# the bite: a bowl two voxels deep in the middle, wider as the crater grows
		var br := 2 if rad <= 8 else (3 if rad <= 16 else 4)
		budget -= br - 1              # wider bites count for more of the budget
		carve_left -= br - 1
		var floor_h := hs[best] - 2.0
		var rim := (br * br + br) / 3
		for j in range(maxi(0, bj - br), mini(n, bj + br + 1)):
			for i in range(maxi(0, bi - br), mini(n, bi + br + 1)):
				var dd := (i - bi) * (i - bi) + (j - bj) * (j - bj)
				var q := j * n + i
				var h := hs[q]
				if dd > br * br + 1 or h <= 0.0:
					continue
				var nh := minf(h, floor_h + (0.0 if dd <= rim else 1.0))
				if nh >= h:
					continue
				nh = maxf(nh, h - 6.0)      # a crystal comes down in lengths
				if data[q * 4 + 1] >= 240 and nh <= float(data[(n * n + q) * 4 + 2]):
					nh = minf(nh, float(data[(n * n + q) * 4]))      # through the crystal: on to the rock under it
				cut[q] = 1
				st.removed += h - nh
				if nh <= float(255 - data[q * 4 + 3]) + 0.5:
					hs[q] = 0.0
					data[q * 4 + 3] = 0
					data[q * 4] = 0
				else:
					hs[q] = nh
					data[q * 4] = int(nh)
					var nm := interior(vd, s, n, i, j, nh)
					if nm >= 240 and data[q * 4 + 1] < 240:
						# ore laid bare inside the rock: solid all the way down
						data[(n * n + q) * 4] = int(nh) - 1
						data[(n * n + q) * 4 + 1] = 35
						data[(n * n + q) * 4 + 2] = maxi(1, int(nh) - 3)
						data[(n * n + q) * 4 + 3] = 255
					data[q * 4 + 1] = nm
		st.touched = (st.touched as Rect2i).merge(Rect2i(bi - br - 3, bj - br - 3, br * 2 + 7, br * 2 + 7))
		if lasered:
			spawn_debris(r, bi, bj, n, old_mat, floor_h + 2.0, u)
	st.turns = int(st.turns) + 1
	if int(st.turns) % 4 == 0 or st.removed >= target:
		bake_ao(data, hs, cut, n, st.touched)       # the shade can lag a few frames behind
		st.touched = Rect2i(c, Vector2i.ONE)
	st.tex.update(Image.create_from_data(n, n * 2, false, Image.FORMAT_RGBA8, data))
	st.data = data
	st.hs = hs
	st.cut = cut

## Material inside the rock at a column and height (from the 3D volume).
func interior(vd: Dictionary, s: float, n: int, i: int, j: int, h: float) -> int:
	var S: int = vd.s
	var cx := mini(int((float(i) + 0.5) / s), S - 1)
	var cy := mini(int((float(n - 1 - j) + 0.5) / s), S - 1)
	var z := clampi(int((h - 0.5) / s), 0, int(vd.z) - 1)
	var m: int = vd.mat[(z * S + cy) * S + cx]
	return m if m > 0 else 35

## Is a beam (the player's, a drone's or an NPC miner's) ending on rock r?
func beam_on(r: Dictionary) -> bool:
	for b in g.beams:
		var e: Vector2 = b[1]
		if b.size() > 5 and b[5]:
			e.y += float(r.size) * 0.45 * layer.view_tan
		if e.distance_squared_to(r.p) < pow(float(r.size) * 1.6, 2):
			return true
	return false

func impact_point(r: Dictionary) -> Vector2:
	var best: Vector2 = r.p
	var bd := 1e18
	for b in g.beams:
		var e: Vector2 = b[1]
		if b.size() > 5 and b[5]:
			e.y += float(r.size) * 0.45 * layer.view_tan   # the player's beam is drawn raised onto the flank
		var dd := e.distance_squared_to(r.p)
		if dd < bd and dd < pow(float(r.size) * 1.6, 2):
			bd = dd
			best = e
	if bd == 1e18:
		# no beam (drones, charges): chip the side facing the player
		best = r.p + (g.S.player - r.p).normalized() * float(r.size) * 0.7
	return best

# --------------------------------------------------------- voxel debris
# Real chips knocked off the rocks as they are lasered and ground down. Each
# tumbles away from the impact; rock cubes then burn up (glow, shrink, gone),
# coloured vein chips shrink away where they are. They are only dust: the ore
# you actually collect is the loose crystal pickups (draw_ore), so the chips no
# longer home in on the ship (before v0.34 they did, and read as a second kind
# of pickup that never reached the hold).
# Pooled and capped so a big fleet mining at once stays cheap.

const MAX_DEBRIS := 420
const M_EMBER := 49
const M_MOLTEN := 31
const CHIP := ROCK_VOX / VOXEL
var debris: Array = []      # {p, z, v, vz, a, av, m, tint, s, life, max, ore, hot}; y: it sorts no further back than this
var debris_i := 0
var cube_tex := {}          # "mat|size" -> ImageTexture
var last_t := -1.0

## A chip of rock or ore: a small broken lump, sz voxels across at ROCK_VOX.
var chip_tex := {}          # "mat|size|variant" -> ImageTexture

func chip(m: int, sz: int, i: int) -> Texture2D:
	var key := "%d|%d|%d" % [m, sz, i]
	if not chip_tex.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = sz * 97 + i * 13
		var n := sz + 2
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var a := Vector2.from_angle(rng.randf() * TAU)
		var c := (sz - 1) * 0.5
		for y in range(sz):
			for x in range(sz):
				var q := Vector2(x - c, y - c)
				# a slanted top with its corners knocked off
				var h := sz * 0.8 + q.dot(a) * 0.7 - maxf(0.0, q.length() - sz * 0.32) * 1.3
				if h >= 1.0 and q.length() < sz * 0.6:
					img.set_pixel(x + 1, y + 1, Color8(roundi(h), m, 239, 255))
		chip_tex[key] = ImageTexture.create_from_image(img)
	return chip_tex[key]

func cube(m: int, size: int) -> Texture2D:
	var key := "%d|%d" % [m, size]
	if cube_tex.has(key):
		return cube_tex[key]
	var n := size + 2
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(size):
		for x in range(size):
			# a bevelled cube: corners a voxel lower so it reads as a chunk
			var edge := (x == 0 or x == size - 1) and (y == 0 or y == size - 1) and size > 2
			img.set_pixel(x + 1, y + 1, Color8(size - (1 if edge else 0), m, 225, 255))
	cube_tex[key] = ImageTexture.create_from_image(img)
	return cube_tex[key]

func add_debris(d: Dictionary):
	d.i = randi() % 3
	d.max = d.life
	if debris.size() < MAX_DEBRIS:
		debris.append(d)
	else:
		debris[debris_i] = d
		debris_i = (debris_i + 1) % MAX_DEBRIS

## A voxel carved off rock `r` at column (i, j), height h (voxels): throw it.
func spawn_debris(r: Dictionary, i: int, j: int, n: int, m: int, h: float, u: float):
	if g.settings.get("motion", false) and randf() < 0.6:
		return
	# only some carved voxels fly: enough to read as rock breaking up without
	# a cloud that hides the ship and the rock (and fewer cubes to draw)
	if randf() < 0.65:
		return
	var local := (Vector2(i, j) + Vector2(0.5, 0.5) - Vector2(n, n) * 0.5) * u
	var p: Vector2 = r.p + local.rotated(float(r.spin))
	var out: Vector2 = (p - r.p).normalized()
	var imp := impact_point(r)
	var away: Vector2 = (p - imp).normalized() if p.distance_to(imp) > 0.5 else out
	var ore := m >= 240
	var tint := 0.0
	if ore:
		tint = float(int(r.type) if m != 242 else maxi(0, int(r.get("sec", -1)))) / 255.0
	var lasered: bool = not g.beams.is_empty() and p.distance_to(imp) < 30.0
	add_debris({"p": p, "z": h * u, "v": (away * 0.7 + out * 0.3).normalized().rotated(randf_range(-0.6, 0.6)) * randf_range(14, 42),
		"vz": randf_range(6, 28), "a": randf() * TAU, "av": randf_range(-9, 9), "m": m, "tint": tint,
		"s": 1 if randf() < 0.8 else 2, "life": randf_range(0.6, 1.2), "max": 0.0, "ore": ore,
		"hot": randf_range(0.2, 0.5) if lasered and not ore and randf() < 0.3 else 0.0})

## Step the debris (called once per redraw; dt from the game clock).
func step_debris():
	var t: float = g.time
	var dt := clampf(t - last_t, 0.0, 0.1) if last_t >= 0.0 else 0.0
	last_t = t
	if dt <= 0.0:
		return
	var keep: Array = []
	for d in debris:
		d.life -= dt
		if d.life <= 0.0:
			continue
		var drag := pow(0.35, dt)
		d.v *= drag
		d.p += d.v * dt
		d.z = maxf(0.0, d.z + d.vz * dt)
		d.vz *= drag
		d.a += d.av * dt
		d.hot = maxf(0.0, float(d.hot) - dt)
		keep.append(d)
	debris = keep
	debris_i = 0

var halo_q: Array = []   # [pos, strength] collection flashes for the fx layer

func draw_debris(v):
	var zoomed_out: bool = far != null and far.active()
	for d in debris:
		if not g.drawer.visible(d.p, 10):
			continue
		var f: float = clampf(float(d.life) / maxf(0.01, d.max), 0.0, 1.0)
		var m: int = int(d.m)
		var sc := 1.0
		if d.get("grind", false):
			# grinder chips, dust and gravel: settle and shrink away, no burn-up
			sc = 1.0 if f > 0.3 else maxf(0.25, f / 0.3)
		elif not d.ore:
			# burn-up: the last 40% of a rock cube's life it glows and shrinks away
			if f < 0.28:
				m = M_EMBER if f > 0.1 else M_MOLTEN
				sc = maxf(0.2, f / 0.28)
			if d.hot > 0.0:
				m = M_MOLTEN
		else:
			sc = 1.0 if f > 0.2 else maxf(0.3, f / 0.2)
		if zoomed_out:
			# too small to see their order: batch them with the rocks
			v.put_ground(chip(m, 1 + 2 * int(d.s), int(d.get("i", 0))), d.p - Vector2(0, d.z * v.view_tan), d.a, Color(d.tint, 0, 0, 1), 2.0 * float(d.s) + 2.0, CHIP)
		else:
			v.put_tex(chip(m, 1 + 2 * int(d.s), int(d.get("i", 0))), d.p, d.a, sc * CHIP, Color(d.tint, 0, 0, 1), 2.0 * float(d.s) + 2.0, d.z, maxf(d.p.y, float(d.get("y", -INF))) + d.z * 0.01)

## A rock that vanished since the last frame broke apart: it bursts into
## a shower of cubes from its body plus a flash and shock ring.
var shocks: Array = []   # [pos, radius, age]
func burst_destroyed(alive: Dictionary):
	for id in seen_rocks.keys():
		if alive.has(id):
			continue
		var info: Array = seen_rocks[id]
		seen_rocks.erase(id)
		rock_state.erase(id)
		rock_info.erase(id)
		var p: Vector2 = info[0]
		var size: float = info[1]
		if not g.drawer.visible(p, size):
			continue
		if not g.strikes.dust(p, size):
			shocks.append([p, size, 0.0])
		var tint := float(int(info[2])) / 255.0
		for k in range(int(clampf(size * 0.5, 6, 30))):
			var a := randf() * TAU
			var rr := sqrt(randf()) * size * 0.8
			var ore := randf() < 0.25
			add_debris({"p": p + Vector2.from_angle(a) * rr, "z": randf_range(0.0, size * 0.6), "v": Vector2.from_angle(a) * randf_range(25, 95),
				"vz": randf_range(-10, 50), "a": randf() * TAU, "av": randf_range(-12, 12), "m": 240 if ore else 33 + randi() % 4,
				"tint": tint if ore else 0.0, "s": 1 + randi() % 3, "life": randf_range(1.0, 2.2), "max": 0.0, "ore": ore,
				"hot": randf_range(0.0, 0.35) if randf() < 0.3 else 0.0})
		
## Battle damage drawn over the hull (damage.gd): soot and smoke.
## Your engines' plumes (electric blue), brighter with thrust.
func _my_plumes():
	if not ship_shown():
		return
	var ang := float(g.S.facing)
	var hsc := clampf(layer.size_of(hull_name()).x * hull_scale() / 78.0, 0.8, 2.4)
	for p in fit.parts.spots(layer, hull_name(), "engine", fit.parts.me, g.S.player, ang, hull_scale()):
		plume(g.sroll.carry(layer, p), Vector2.from_angle(ang + PI), g.strikes.burning(), Color(0.3, 0.6, 1.0), hsc)

func draw_over():
	if g.deep.inside():
		return
	if not g.S.is_empty() and g.get("damage") != null:
		g.damage.draw_over(over, self)
	if not g.S.is_empty() and g.get("landing") != null and not g.exchange.inside():
		g.landing.beacons.draw_names(over)

# ------------------------------------------------------------- additive fx

func draw_fx():
	if g.S.is_empty():
		return
	fx_drawing = true
	# plumes and beams asked for during the voxel pass (warships)
	for q in fx_q:
		callv(q[0], q[1])
	fx_q.clear()
	var pt := Time.get_ticks_usec() if g.perf else 0
	_draw_fx()
	_flush_glow()
	if g.perf: g.perf.zone("voxel_world.fx", pt)
	fx_drawing = false

## Effects asked for outside the fx layer's draw (for example warship plumes
## and beams from the voxel pass) wait here for draw_fx: CanvasItem drawing
## only works inside that item's own draw, and calling it elsewhere failed
## with an engine error per call (hundreds per frame in a battle).
var fx_q: Array = []        # [method, args]
var fx_drawing := false

func _defer_fx(method: String, args: Array) -> bool:
	if fx_drawing:
		return false
	if fx_q.size() < 1024:
		fx_q.append([method, args])
	return true

## Cruise (ship.gd): streaks of glowing dust stream past, fixed in the world so they
## slide by at the ship's real speed.
const STREAK_CELL := 260.0
func draw_streaks(v):
	var k: float = g.ship.cruise_k if g.get("ship") != null else 0.0
	if k <= 0.02 or g.exchange.inside() or g.lightspeed.jumping():
		return
	var ang := (g.S.velocity as Vector2).angle()
	var sc := clampf((g.S.velocity as Vector2).length() / 900.0, 0.3, 1.3)
	var tint: Color = v.energy(Color(0.4, 0.7, 1.0), -0.1, clampf(1.0 - k, 0.0, 0.95))
	var pc: Vector2 = g.S.player
	var cx := floori(pc.x / STREAK_CELL)
	var cy := floori(pc.y / STREAK_CELL)
	for i in range(-5, 6):
		for j in range(-4, 5):
			var h := posmod((cx + i) * 73856093 ^ (cy + j) * 19349663, 1000)
			if h > 520:
				continue
			var p := Vector2((cx + i) + (h % 37) / 37.0, (cy + j) + (h % 23) / 23.0) * STREAK_CELL
			if g.drawer.visible(p, 40.0):
				Energy.mid(v, "vx_fx_round", p, float(h % 60) - 20.0, ang, sc * (0.6 + 0.5 * (h % 7) / 6.0), tint, p.y - 200.0)

func _draw_fx():
	var t: float = g.time
	if g.deep.inside():
		_my_plumes()
		return
	_my_plumes()
	for u in g.world().units:
		if has_unit(u) and float(u.get("transit", 0.0)) <= 0.0 and g.drawer.visible(u.p, 140):
			var key := str(g.db.unit(int(u.kind)).key)
			var R: Dictionary = g.fleet.R(u)
			var nm := unit_name(key)
			var psc := clampf(layer.size_of(nm).x / 70.0, 0.45, 1.4)
			for p in layer.anchor(nm, "engine", u.p, float(u.angle)):
				plume(p, Vector2.from_angle(float(u.angle) + PI), float(R.get("th", 0.0)), Color(0.3, 0.6, 1.0), psc)
	for q in Thrusters.glowing():
		halo(q[0], q[1], q[2], q[3])
	# rock break-up: flash and an expanding dust ring; hot cubes glow
	var keep_s: Array = []
	for sh in shocks:
		sh[2] += 1.0 / 60.0
		var k: float = sh[2] / 0.6
		if k < 1.0:
			fx.draw_arc(sh[0], sh[1] * (0.6 + 1.6 * k), 0, TAU, 32, Color(1.0, 0.7, 0.4, 0.35 * (1.0 - k)), 3.0 * (1.0 - k) + 1.0)
			halo(sh[0], sh[1] * (1.0 - k) * 0.6, Color(1.0, 0.6, 0.3), 0.35 * (1.0 - k))
			keep_s.append(sh)
	shocks = keep_s
	for hq in halo_q:
		halo(hq[0], 6.0, Color(0.3, 0.95, 1.0), hq[1])
	halo_q.clear()
	for d in debris:
		if not d.ore and not d.get("grind", false) and d.hot > 0.0 and g.drawer.visible(d.p, 10):
			var lp: Vector2 = d.p - Vector2(0, d.z * layer.view_tan)
			halo(lp, 1.5 + d.s, Color(1.0, 0.5, 0.15), 0.3)
	# beam bloom
	for b in g.beams:
		var a: Vector2 = b[0] + g.drawer.beam_lift(b.size() > 5 and b[5])
		var e: Vector2 = b[1]
		var col: Color = b[2]
		var w: float = b[3]
		if b.size() > 5 and b[5] and g.mfx.beams3d():
			fx.draw_line(a, e, Color(col, 0.07 * g.mfx.spool), w * 5.0)   # soft air-glow round the voxel cubes
		else:
			fx.draw_line(a, e, Color(col, 0.1), w * 4.5)
			fx.draw_line(a, e, Color(col, 0.2), w * 2.2)
		if b.size() > 5 and b[5]:
			halo(e, 5.0 + w * 1.2 + float(int(t * 18.0) % 2) * 2.0, col, 0.28)   # voxel_beam draws its own flare
		else:
			halo(e, 10.0 + w * 2.5 + sin(t * 40.0) * 2.0, col, 0.45)
		halo(a, 8.0 + w * 2.0, col, 0.35)
	g.mfx.draw_fx(fx, halo)
	# refinery furnace and lamps
	var w: Dictionary = g.world()
	for b in w.structures:
		if has_struct(b) and g.drawer.visible(b.p, 140):
			var working := str(b.get("status", "")) in ["working", "researching"]
			var nm := struct_name(b)
			for f in layer.anchor(nm, "furnace", b.p, 0.0) + layer.anchor(nm, "core", b.p, 0.0):
				halo(f, 26.0 + sin(t * 9.0) * 2.0, Color(1.0, 0.45, 0.12), 0.5 if working else 0.2)
			if working:
				for sp in layer.anchor(nm, "sparks", b.p, 0.0):
					if randf() < 0.3:
						halo(sp, randf_range(4.0, 9.0), Color(1.0, 0.85, 0.5), 0.8)
			var i := 0
			for l in layer.anchor(nm, "lights", b.p, 0.0):
				if fmod(t + i * 0.37, 1.6) < 0.25:
					halo(l, 6.0, Color(1.0, 0.75, 0.35), 0.6)
				i += 1
	# hub docking ring chase lights and crusher hazard strips
	if has_station() and not home_hull():
		draw_settlement_fx(look(int(g.S.current)))
	if g.exchange != null:
		g.exchange.draw_fx(fx)
		if g.get("traffic") != null and not g.exchange.inside():
			g.traffic.draw_fx(fx)
		if g.get("haul") != null and not g.exchange.inside():
			g.haul.draw_fx(fx)
		if g.get("interact") != null and not g.exchange.inside():
			g.interact.draw_fx(fx)
	if g.get("ground") != null:
		g.ground.draw_fx(fx)
	if home_hull():
		g.base_hull.draw_fx(self)
	elif has_station() and g.drawer.visible(Vector2.ZERO, 260):
		var k2 := 0
		for l in layer.anchor(hub_name(), "dock_lights", Vector2.ZERO, 0.0, g.industry.HUB_SCALE):
			if int(t * 8.0) % 12 == k2:
				halo(l, 7.0, Color(1.0, 0.88, 0.5), 0.8)
			k2 += 1
		var bc: Array = layer.anchor(hub_name(), "beacon", Vector2.ZERO, 0.0, g.industry.HUB_SCALE)
		if not bc.is_empty() and fmod(t, 1.4) < 0.18:
			halo(bc[0], 10.0, Color(1, 0.3, 0.25), 0.8)
	if has_grinder():
		var ez := grind_z("emit_z", 15.0)
		for c in crushers():
			if g.drawer.visible(c, 60):
				var busy := float(g.industry.crusher_kick.get(c, 0.0)) > 0.0
				var k3 := 0
				for l in layer.anchor("vx_crusher", "strip", c, 0.0):
					if (k3 + int(t * (14.0 if busy else 3.0))) % 4 < 2:
						halo(lifted(l, 4.0 * VOXEL), 3.5, Color(1.0, 0.8, 0.3), 0.6)
					k3 += 1
				var holding := false
				for q in g.world().get("intake", []):
					if q.to == c and int(q.s) == 0:
						holding = true
						break
				for e in layer.anchor("vx_crusher", "emitters", c, 0.0):
					halo(lifted(e, ez), 7.0 if holding else 5.0, Color(0.3, 0.95, 0.85), (0.55 if holding else 0.25) + 0.15 * sin(t * 6.0))
				# the nip glows hot and throws sparks while the rolls bite
				if busy:
					var np_: Vector2 = g.industry.nip(c)
					halo(lifted(np_, grind_z("roll_z", 4.0) + 2.0), 9.0 + sin(t * 40.0) * 2.0, Color(1.0, 0.6, 0.2), 0.55)
					if randf() < 0.5:
						halo(lifted(np_ + Vector2(randf_range(-7, 7), randf_range(-3, 3)), grind_z("roll_z", 4.0) + 6.0), randf_range(2.0, 4.0), Color(1.0, 0.85, 0.5), 0.9)
				# drop zone: a slow dashed cyan ring around the grinder while you carry ore nearby
				var carry: int = g.total(g.S.cargo)
				var zr: float = g.industry.DROP_R_GRINDER
				var dpl: float = g.S.player.distance_to(c)
				if carry > 0 and dpl < zr * 2.5:
					var za := clampf((zr * 2.5 - dpl) / zr, 0.0, 1.0) * (1.0 if dpl > zr else 0.6)
					for k in range(24):
						var a0 := k * TAU / 24.0 + t * 0.15
						fx.draw_arc(c, zr, a0, a0 + TAU / 48.0, 4, Color(0.3, 0.95, 0.85, 0.35 * za), 2.0)
				for vt in layer.anchor("vx_crusher", "vent", c, 0.0):
					if busy and randf() < 0.3:
						halo(lifted(vt, 13.0 * VOXEL), 4.0, Color(1.0, 0.5, 0.2), 0.35)
	# megastructures: a finished gate ripples; unbuilt gate arc shows as scaffold
	if has_megas():
		for me in megas(int(g.S.current)):
			if me[0] == "logistics_gate" and g.drawer.visible(me[1], 300):
				var gp: Vector2 = me[1]
				fx.draw_arc(gp, 130.0, TAU * float(me[2]), TAU, 32, Color(0.4, 0.6, 0.8, 0.12), 2.0)
				if int(me[3]) >= int(me[4]):
					for k in range(6):
						var r := fmod(t * 40.0 + k * 20.0, 120.0)
						fx.draw_arc(gp, r, 0, TAU, 32, Color(0.35, 0.8, 1.0, 0.25 * (1.0 - r / 120.0)), 3.0)
	# cargo ferry plumes
	for fe in ferry_fx:
		var back := Vector2.from_angle(float(fe[1]) + PI)
		plume(fe[0] + back * 11.0, back, fe[2], Color(0.3, 0.6, 1.0), 0.35)
	ferry_fx.clear()
	# tube pylon lamps blink
	if has_station() and layer.has_sprite("vx_link_pylon"):
		for l in links(g.world()):
			if not l[3] and fmod(t + float(l[4]) * 0.7, 2.0) < 0.15:
				halo(l[1] - Vector2(0, 21.0 * layer.view_tan), 5.0, Color(1.0, 0.8, 0.4), 0.7)
	# gravity clamps: a cyan field ties each cargo pod to the hull, brighter as the hold fills
	if ship_shown():
		var ang2 := float(g.S.facing)
		var fill := clampf(float(g.total(g.S.cargo)) / maxf(1.0, float(g.ship.st.cap)), 0.0, 1.0)
		for m in pod_mounts():
			var pp: Vector2 = g.S.player + m.rotated(ang2)
			var root: Vector2 = g.S.player + Vector2(m.x, m.y * 0.45).rotated(ang2)
			var pulse := 0.5 + 0.5 * sin(t * 4.0 + m.x)
			# the effects layer draws over every voxel, so a far-side pod's
			# field would show through the hull: only near-side pods glow
			if pp.y < root.y - 2.0:
				continue
			fx.draw_line(root, pp, Color(0.25, 0.9, 1.0, 0.12 + 0.1 * pulse), 4.0)
			halo(pp, 5.0 + 3.0 * fill, Color(0.3, 0.95, 1.0), 0.25 + 0.3 * fill * pulse)
	# ship nav lamps
	if ship_shown():
		g.drops.lights.bulbs(self)
		var i2 := 0
		for lamp in fit.parts.ride(layer, hull_name(), "lights", fit.parts.me):
			var l: Vector2 = g.S.player + (lamp as Vector2).rotated(float(g.S.facing))
			var on := fmod(t + i2 * 0.45, 1.3) < 0.2
			# battle damage: lamps flicker and drop out
			var lk: float = (g.damage.lamp_k(i2) if g.get("damage") != null else 1.0) * g.drops.lights.lamp_at((lamp as Vector2).x)
			halo(l, 7.0 if on else 3.5, [Color(1.0, 0.7, 0.3), Color(1, 0.25, 0.25), Color(0.3, 1.0, 0.45)][i2 % 3], (0.7 if on else 0.25) * lk)
			i2 += 1
		if g.get("damage") != null:
			g.damage.draw_fx(self)

func plume(p: Vector2, back: Vector2, th: float, col: Color, scale: float):
	var idle := 0.5
	var k := maxf(idle, th)
	var length := (13.0 + 22.0 * th) * scale * (0.9 + 0.1 * sin(g.time * 40.0 + p.x))
	halo(p, 7.0 * scale * (0.7 + 0.5 * k), col, 0.55 * k)
	if g.strikes.on():
		return                 # the flame is a model (art/strikes.gd)
	var steps := 6
	for s in range(steps):
		var f := float(s) / steps
		var q := p + back * length * f
		var r := (3.2 - 2.2 * f) * scale * (0.6 + 0.6 * k)
		if _disc_r.size() >= GLOW_MAX:
			return
		_disc_r.append(Rect2(q - Vector2(r, r), Vector2(r, r) * 2.0))
		_disc_c.append(Color(col.lerp(Color(0.85, 0.95, 1.0), 1.0 - f), 0.5 * k * (1.0 - f)))

## A soft glow: one textured quad. Textured quads batch into a handful of
## draw calls; the three stacked circles this used to draw were three
## separate polygon draw calls each, and the effects layer drew hundreds.
func halo(p: Vector2, r: float, col: Color, a: float):
	if _halo_r.size() >= GLOW_MAX:
		return
	_halo_r.append(Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0))
	_halo_c.append(Color(col.lightened(0.15), clampf(a, 0.0, 1.0)))

## Halos and plume discs are collected over the frame and drawn at the end
## of the fx pass, all discs then all halos. Drawn as they came, the two
## textures alternated (a halo, then a plume's discs, then the next halo...)
## and every switch started a new draw call: two per engine plume. The layer
## blends additively, so the order of its quads never changes the picture.
const GLOW_MAX := 8192
var _halo_r: Array[Rect2] = []
var _halo_c := PackedColorArray()
var _disc_r: Array[Rect2] = []
var _disc_c := PackedColorArray()

func _flush_glow():
	var dt := disc_tex()
	for i in range(_disc_r.size()):
		fx.draw_texture_rect(dt, _disc_r[i], false, _disc_c[i])
	var ht := halo_tex()
	for i in range(_halo_r.size()):
		fx.draw_texture_rect(ht, _halo_r[i], false, _halo_c[i])
	_disc_r.clear()
	_disc_c.clear()
	_halo_r.clear()
	_halo_c.clear()

var _halo_tex: Texture2D
var _disc_tex: Texture2D

## Radial profile matching the old three circles (radius 1, 0.55 and 0.22
## at 18%, 30% and 60% alpha), with soft edges.
func halo_tex() -> Texture2D:
	if _halo_tex == null:
		_halo_tex = _radial(64, func(d: float) -> float:
			return 0.18 * _soft(d, 1.0) + 0.3 * _soft(d, 0.55) + 0.6 * _soft(d, 0.22))
	return _halo_tex

func disc_tex() -> Texture2D:
	if _disc_tex == null:
		_disc_tex = _radial(32, func(d: float) -> float: return _soft(d, 1.0))
	return _disc_tex

var _murk_tex: Texture2D

## A wide smooth falloff, for haze.
func disc_soft() -> Texture2D:
	if _murk_tex == null:
		_murk_tex = _radial(128, func(d: float) -> float:
			var k := clampf(1.0 - d, 0.0, 1.0)
			return k * k * (3.0 - 2.0 * k))
	return _murk_tex

static func _soft(d: float, r: float) -> float:
	return clampf((r - d) / maxf(0.04, r * 0.18), 0.0, 1.0)

static func _radial(n: int, alpha: Callable) -> Texture2D:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := float(n) / 2.0
	for y in range(n):
		for x in range(n):
			var d := Vector2(x + 0.5 - c, y + 0.5 - c).length() / c
			img.set_pixel(x, y, Color(1, 1, 1, clampf(float(alpha.call(d)), 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

# ------------------------------------------------------- faction ships & fx
# Helpers for the factions/combat code. Ships go in the voxel layer (call
# from draw_layer hooks); beams, bolts and plumes go in the additive fx layer
# (call from draw_fx hooks or queue them). Styles come from faction_style.gd.

const FStyle = preload("res://src/factions/faction_style.gd")
const Thrusters := preload("res://src/art/thrusters.gd")

## Draw a faction warship of a class; returns the model name used.
func draw_ship(v, fac: String, cls: String, pos: Vector2, ang: float, flash := 0.0, lift := 0.0, st = null, worn := "") -> String:
	var name := FStyle.ship(fac, cls)
	var tint := Color(0, 0, clampf(flash, 0.0, 1.0), 1)
	if st == null:
		v.put(name if worn == "" else worn, pos, ang, 1.0, tint, lift)
	else:
		fit.parts.put_hull(v, name, pos, ang, 1.0, tint, lift, null, st)
	return name

## Engine plumes for a faction ship (fx layer).
func ship_plumes(fac: String, name: String, pos: Vector2, ang: float, th: float, parts = null):
	crew_plumes(FStyle.fx(fac).plume, name, pos, ang, th, 1.0, parts)

## The same in any plume style (faction_style.gd CREWS), for a model drawn at k,
## its moving parts as in `parts` (ship_parts.gd state).
func crew_plumes(st: Dictionary, name: String, pos: Vector2, ang: float, th: float, k := 1.0, parts = null):
	if not fx_drawing and g.strikes.on():
		var fk := clampf(layer.size_of(name).x * k / 70.0, 0.45, 2.0) * float(st.len) * 0.8
		for p in fit.parts.spots(layer, name, "engine", parts, pos, ang, k):
			g.strikes.plume(layer, p, Vector2.from_angle(ang + PI), th, st.col, fk)
	if _defer_fx("crew_plumes", [st, name, pos, ang, th, k, parts]):
		return
	var sc := clampf(layer.size_of(name).x * k / 70.0, 0.45, 2.0) * float(st.len)
	var back := Vector2.from_angle(ang + PI)
	for p in fit.parts.spots(layer, name, "engine", parts, pos, ang, k):
		faction_plume(p, back, th, st, sc)

func faction_plume(p: Vector2, back: Vector2, th: float, st: Dictionary, sc: float):
	var col: Color = st.col
	match str(st.shape):
		"flare":
			plume(p, back, th * 0.7, col, sc * 1.35)
		"ragged":
			plume(p + back.orthogonal() * randf_range(-1.0, 1.0), back, th * randf_range(0.6, 1.1), col, sc)
		"ring":
			plume(p, back, th, col, sc * 0.8)
			fx.draw_arc(p, 4.0 * sc, 0, TAU, 12, Color(col, 0.35 * maxf(0.3, th)), 1.0)
		_:
			plume(p, back, th, col, sc)

## A continuous weapon beam from a to e (fx layer).
func faction_beam(fac: String, a: Vector2, e: Vector2, power := 1.0):
	if not fx_drawing:
		var sb: Dictionary = FStyle.fx(fac).beam
		if g.strikes.war_beam(layer, a, e, float(sb.width) * power, sb.col, str(sb.shape) == "chain"):
			return
	if _defer_fx("faction_beam", [fac, a, e, power]):
		return
	var st: Dictionary = FStyle.fx(fac).beam
	var col: Color = st.col
	var w := float(st.width) * power
	match str(st.shape):
		"pulse":
			var n := int(a.distance_to(e) / 10.0)
			for k in range(n):
				if (k + int(g.time * 30.0)) % 3 == 0:
					fx.draw_line(a.lerp(e, float(k) / n), a.lerp(e, float(k + 1) / n), Color(col, 0.8), w * 1.6)
		"twin":
			var off := (e - a).orthogonal().normalized() * w * 1.2
			for s in [-1.0, 1.0]:
				fx.draw_line(a + off * s, e + off * s * 0.3, Color(col, 0.18), w * 3.0)
				fx.draw_line(a + off * s, e + off * s * 0.3, Color(st.core, 0.85), w * 0.6)
		"lance":
			fx.draw_line(a, e, Color(col, 0.15), w * 5.0)
			fx.draw_line(a, e, Color(col, 0.45), w * 2.0)
			fx.draw_line(a, e, Color(st.core, 0.9), w * 0.8)
			var L := a.distance_to(e)
			for k in range(int(L / 40.0)):
				var f := fmod(float(k) * 40.0 + g.time * 220.0, L) / L
				fx.draw_arc(a.lerp(e, f), w * 2.2, 0, TAU, 10, Color(col, 0.5), 1.0)
		"chain":
			var pts := PackedVector2Array([a])
			var n2 := 6
			for k in range(1, n2):
				pts.append(a.lerp(e, float(k) / n2) + (e - a).orthogonal().normalized() * randf_range(-6, 6))
			pts.append(e)
			fx.draw_polyline(pts, Color(col, 0.25), w * 3.0)
			fx.draw_polyline(pts, Color(st.core, 0.9), w * 0.7)
		_:
			fx.draw_line(a, e, Color(col, 0.15), w * 4.5)
			fx.draw_line(a, e, Color(st.core, 0.9), w * 0.8)
	halo(e, 6.0 + w * 2.5, FStyle.fx(fac).hit.col, 0.5)

## A projectile at p moving along dir (fx layer).
func faction_bolt(fac: String, p: Vector2, dir: Vector2):
	if _defer_fx("faction_bolt", [fac, p, dir]):
		return
	var st: Dictionary = FStyle.fx(fac).bolt
	var col: Color = st.col
	var d := dir.normalized()
	match str(st.style):
		"plasma":
			halo(p, float(st.size) * 2.5, col, 0.8)
		"slug":
			fx.draw_line(p - d * float(st.len), p, Color(col, 0.35), float(st.size))
			fx.draw_circle(p, float(st.size) * 0.6, Color(1.0, 0.95, 0.8, 0.9))
		"needle":
			fx.draw_line(p - d * float(st.len), p, Color(col, 0.8), float(st.size))
		_:
			fx.draw_line(p - d * float(st.len), p, Color(col, 0.6), float(st.size) * 1.5)
			fx.draw_line(p - d * float(st.len) * 0.5, p, Color(1, 1, 0.9, 0.9), float(st.size) * 0.6)

## Concord shield shimmer around a ship (fx layer); hit 0..1 brightens it.
func faction_shield(fac: String, pos: Vector2, radius: float, hit := 0.0):
	if _defer_fx("faction_shield", [fac, pos, radius, hit]):
		return
	var st = FStyle.fx(fac).shield
	if st == null:
		return
	fx.draw_arc(pos, radius, 0, TAU, 32, Color(st.col, float(st.alpha) + hit * 0.5), 1.5 + hit * 2.0)

# ------------------------------------------------------------ settlements
# Every planet's station is the same hub, themed per settlement: a livery
# colour on the safety paint of the hub, buildings and connectors, a module
# mix, a connector style, decor props in the ring gaps and one landmark at the
# end of its own wing, all on one deck (base_deck.gd). The colony template (factions colonies) drives it when
# there is one; otherwise the planet's environment and seed do.

const LIVERY_SLOT := 63      # tints slot written with the current livery
const LIVERIES := {
	"orange": Color("#e0631c"), "crimson": Color("#c8303a"), "gold": Color("#d9a522"),
	"teal": Color("#1fa89a"), "sky": Color("#3a8fd8"), "violet": Color("#8a4ad0"),
	"lime": Color("#7cba2a"), "magenta": Color("#d03a8a"), "ochre": Color("#c08a3a"),
	"steel": Color("#7d8a99"), "indigo": Color("#4a5ad0"), "aqua": Color("#2ab8d0"),
}
## Colony templates: livery, landmark, connector style, decor pool, module pool.
const THEMES := {
	"foundry": ["orange", "vx_lm_forge", "pipe", ["vx_dec_tanks", "vx_dec_crates", "vx_dec_radiator", "vx_dec_hab"], ["vx_struct_depot", "vx_struct_power", "vx_struct_factory"]],
	"bazaar": ["magenta", "vx_lm_bazaar", "bridge", ["vx_dec_billboard", "vx_dec_pad", "vx_dec_crates", "vx_dec_hab"], ["vx_struct_terminal", "vx_struct_tradeport", "vx_struct_depot"]],
	"spire": ["gold", "vx_lm_elevator", "cable", ["vx_dec_antenna", "vx_dec_billboard", "vx_dec_hab", "vx_dec_pad"], ["vx_struct_terminal", "vx_struct_lab", "vx_struct_power"]],
	"bastion": ["crimson", "vx_lm_bastion", "tube", ["vx_dec_pdturret_base", "vx_dec_radiator", "vx_dec_antenna", "vx_dec_crates"], ["vx_struct_power", "vx_struct_depot", "vx_struct_shipyard"]],
	"habitat": ["teal", "vx_lm_greenhouse", "bridge", ["vx_dec_greenhouse", "vx_dec_hab", "vx_dec_pad", "vx_dec_antenna"], ["vx_struct_lab", "vx_struct_terminal", "vx_struct_power"]],
	# stage 5 template names
	"mining": ["ochre", "vx_lm_rockhold", "tube", ["vx_dec_tanks", "vx_dec_crates", "vx_dec_radiator", "vx_dec_antenna"], ["vx_struct_depot", "vx_struct_power", "vx_struct_terminal"]],
	"manufacturing": ["orange", "vx_lm_forge", "pipe", ["vx_dec_tanks", "vx_dec_crates", "vx_dec_radiator", "vx_dec_hab"], ["vx_struct_depot", "vx_struct_power", "vx_struct_factory"]],
	"commercial": ["magenta", "vx_lm_bazaar", "bridge", ["vx_dec_billboard", "vx_dec_pad", "vx_dec_crates", "vx_dec_hab"], ["vx_struct_terminal", "vx_struct_tradeport", "vx_struct_depot"]],
	"research": ["gold", "vx_lm_elevator", "cable", ["vx_dec_antenna", "vx_dec_billboard", "vx_dec_hab", "vx_dec_pad"], ["vx_struct_terminal", "vx_struct_lab", "vx_struct_power"]],
	"fortress": ["crimson", "vx_lm_bastion", "tube", ["vx_dec_pdturret_base", "vx_dec_radiator", "vx_dec_antenna", "vx_dec_crates"], ["vx_struct_power", "vx_struct_depot", "vx_struct_shipyard"]],
	"logistics": ["violet", "vx_lm_logihub", "pipe", ["vx_dec_pad", "vx_dec_crates", "vx_dec_tanks", "vx_dec_antenna"], ["vx_struct_depot", "vx_struct_terminal", "vx_struct_tradeport"]],
	"balanced": ["teal", "vx_lm_greenhouse", "bridge", ["vx_dec_greenhouse", "vx_dec_hab", "vx_dec_pad", "vx_dec_antenna"], ["vx_struct_lab", "vx_struct_terminal", "vx_struct_power"]],
	# v0.71: your lawless free port wears a raider outpost as its landmark
	"freeport": ["magenta", "vx_rust_outpost", "cable", ["vx_dec_billboard", "vx_dec_crates", "vx_dec_tanks", "vx_dec_pdturret_base"], ["vx_struct_depot", "vx_struct_tradeport", "vx_struct_terminal"]],
}
## No colony yet: the planet's environment sets the theme.
const ENV_THEMES := {
	"temperate": ["orange", "vx_lm_statue", "tube", ["vx_dec_hab", "vx_dec_pad", "vx_dec_greenhouse", "vx_dec_crates"]],
	"volcanic": ["crimson", "vx_lm_forge", "pipe", ["vx_dec_radiator", "vx_dec_tanks", "vx_dec_crates", "vx_dec_hab"]],
	"frozen": ["sky", "vx_lm_icetower", "cable", ["vx_dec_tanks", "vx_dec_radiator", "vx_dec_hab", "vx_dec_antenna"]],
	"crystalline": ["violet", "vx_lm_megadish", "bridge", ["vx_dec_antenna", "vx_dec_hab", "vx_dec_crates", "vx_dec_billboard"]],
	"gas": ["teal", "vx_lm_habring", "tube", ["vx_dec_tanks", "vx_dec_pad", "vx_dec_hab", "vx_dec_radiator"]],
	"rogue": ["steel", "vx_lm_megadish", "tube", ["vx_dec_antenna", "vx_dec_radiator", "vx_dec_hab", "vx_dec_pdturret_base"]],
	"metallic": ["gold", "vx_lm_statue", "pipe", ["vx_dec_crates", "vx_dec_tanks", "vx_dec_hab", "vx_dec_pad"]],
	"anomalous": ["magenta", "vx_lm_megadish", "cable", ["vx_dec_antenna", "vx_dec_billboard", "vx_dec_hab", "vx_dec_radiator"]],
	"desert": ["ochre", "vx_lm_solarfarm", "bridge", ["vx_dec_crates", "vx_dec_pad", "vx_dec_hab", "vx_dec_radiator"]],
	"ocean": ["aqua", "vx_lm_habring", "bridge", ["vx_dec_greenhouse", "vx_dec_pad", "vx_dec_hab", "vx_dec_tanks"]],
	"toxic": ["lime", "vx_lm_greenhouse", "pipe", ["vx_dec_greenhouse", "vx_dec_tanks", "vx_dec_hab", "vx_dec_radiator"]],
	"magnetic": ["indigo", "vx_lm_elevator", "cable", ["vx_dec_antenna", "vx_dec_hab", "vx_dec_pad", "vx_dec_radiator"]],
}
const MOD_POOL := ["vx_struct_power", "vx_struct_terminal", "vx_struct_depot"]
## Modules stand between the hub and the inner ring, in the gaps its buildings
## leave (world units); never two alike facing each other.
const MOD_SLOTS := [[Vector2(212, 124)], [Vector2(-226, 118), Vector2(8, -236)], [Vector2(-206, -132), Vector2(228, -116)]]
## Decor sits further out in the same gaps, some nearer than others.
const DECOR_SLOTS := [Vector2(318, 178), Vector2(-352, 206), Vector2(-306, -186), Vector2(342, -192)]

var liv := Color(0, 0, 0, 1)   # tint colour that selects the livery slot
var looks := {}                # cache key -> look
var livery_applied := Color(0, 0, 0, 0)
var cable_fx: Array = []       # [a, e] cable spans (ground positions) this frame
var pipe_fx: Array = []        # [a, e, speed, uid] pipelines this frame

## Colony info from the factions thread when present.
func colony_info(wi: int) -> Dictionary:
	var c = g.get("colonies")
	if c != null and c.has_method("colony_look"):
		var d = c.colony_look(wi)
		if d is Dictionary and int(d.get("stage", 0)) > 0:
			return d
	return {}

func look(wi: int) -> Dictionary:
	var col := colony_info(wi)
	var key := str(wi) + "|" + str(col.get("template", "")) + "|" + str(col.get("form", "")) + "|" + str(col.get("stage", 0))
	if looks.has(key):
		return looks[key]
	var pl: Dictionary = g.db.planets[wi]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(col.get("seed", int(pl.get("seed", wi * 977)))) * 31 + 7
	var th: Array = THEMES.get(str(col.get("template", "")), [])
	if th.is_empty():
		th = ENV_THEMES.get(str(pl.type), ENV_THEMES.temperate)
	var lk := {"livery": str(th[0]), "landmark": str(th[1]), "link": str(th[2])}
	if wi == 0 and col.is_empty():
		lk.livery = "orange"
		lk.link = "tube"
	elif col.is_empty() and g.get("galaxy") != null and g.galaxy.has_method("culture"):
		# stations without a colony wear their system's culture (v0.23)
		lk.livery = str(g.galaxy.culture(g.db.system_of(wi)).livery)
	if str(col.get("form", "")) == "ring":
		lk.landmark = "vx_lm_habring"
	elif str(col.get("form", "")) == "asteroid":
		lk.landmark = "vx_lm_rockhold"
	# the colony's own landmark is its headline piece: drawn larger
	lk["land_sc"] = 1.4 if lk.landmark in ["vx_lm_rockhold", "vx_lm_logihub"] else 1.0
	# modules: more with each level, each drawn from the theme's pool
	var pool: Array = th[4] if th.size() > 4 else MOD_POOL
	var mods: Array = []
	var off := rng.randi() % pool.size()
	var q := 0
	for slots in MOD_SLOTS:
		var row: Array = []
		for at in slots:
			var m: String = pool[(off + q) % pool.size()]
			if not layer.has_sprite(m):
				m = MOD_POOL[q % MOD_POOL.size()]
			row.append([m, at, 0.86 if m != "vx_struct_shipyard" else 0.68])
			q += 1
		mods.append(row)
	lk["mods"] = mods
	# decor: shuffled theme pool across the ring gaps, grown with station level
	var dpool: Array = (th[3] as Array).duplicate()
	for i in range(dpool.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp = dpool[i]
		dpool[i] = dpool[j]
		dpool[j] = tmp
	var decor: Array = []
	for i in range(DECOR_SLOTS.size()):
		decor.append([dpool[i % dpool.size()], DECOR_SLOTS[i], (DECOR_SLOTS[i]).angle() + PI * 0.5 + rng.randf_range(-0.2, 0.2)])
	lk["decor"] = decor
	# landmark above the hub, at the end of a wing between the outer ring's
	# buildings, on the clear planet side (the belt and the megastructures
	# lie below)
	var la := deg_to_rad([-60.0, -90.0, -120.0][rng.randi() % 3])
	lk["land_pos"] = Vector2.from_angle(la) * 580.0
	lk["land_ang"] = [0.0, PI * 0.5, PI, PI * 1.5][rng.randi() % 4]
	# a pair of small props flank the landmark
	var side := Vector2.from_angle(la).orthogonal()
	var fl := 150.0 if lk.landmark in ["vx_lm_rockhold", "vx_lm_logihub"] else 110.0
	lk["flank"] = [["vx_dec_pad" if rng.randf() < 0.5 else dpool[0], lk.land_pos + side * fl], [dpool[1 % dpool.size()], lk.land_pos - side * fl]]
	looks[key] = lk
	return lk

func apply_livery(wi: int):
	var c: Color = LIVERIES.get(str(look(wi).livery), LIVERIES.orange)
	if c != livery_applied:
		layer.set_tint(LIVERY_SLOT, c)
		livery_applied = c
	liv = Color(float(LIVERY_SLOT) / 255.0, 0, 0, 1)

func livery_color() -> Color:
	return livery_applied if livery_applied.a > 0.0 else LIVERIES.orange

func draw_settlement(v, lk: Dictionary, lvl: int):
	var nd := mini(DECOR_SLOTS.size(), 1 + lvl)
	for i in range(nd):
		var d: Array = lk.decor[i]
		if v.has_sprite(d[0]) and g.drawer.visible(d[1], 60):
			v.put(d[0], d[1], d[2], 1.5, liv)
			v.shadow(d[0], d[1], d[2], 1.5, BaseDeck.SHADE)
	var lp: Vector2 = lk.land_pos
	var lsc := float(lk.get("land_sc", 1.0))
	if v.has_sprite(lk.landmark) and g.drawer.visible(lp, 120.0 * lsc):
		v.put(lk.landmark, lp, lk.land_ang, lsc, liv)
		v.shadow(lk.landmark, lp, lk.land_ang, lsc, BaseDeck.SHADE)
		for b in v.anchor(lk.landmark, "beacon", lp, lk.land_ang, lsc):
			v.add_light(b, 40.0, 90.0, livery_color().lightened(0.3), 0.5)
	for f in lk.flank:
		if v.has_sprite(f[0]) and g.drawer.visible(f[1], 40):
			v.put(f[0], f[1], 0.0, 1.0, liv)
			v.shadow(f[0], f[1], 0.0, 1.0, BaseDeck.SHADE)

const CABLE_LIFT := 40.0     # cable height above the plane (world units)
const CAR_LIFT := 30.0       # gondola centre height

## Cable-car line: pylons at both ends, gondolas shuttling under the cable.
func draw_cableway(v, a: Vector2, e: Vector2, working: bool, uid: int):
	var dir := (e - a).normalized()
	var ang := dir.angle()
	var L := a.distance_to(e)
	var p0 := a + dir * 8.0
	v.put("vx_link_cablepylon", p0, ang, 1.0, liv, 0.0, p0.y + 0.05)
	v.put("vx_link_cablepylon", e, ang, 1.0, liv, 0.0, e.y + 0.05)
	cable_fx.append([p0, e])
	if not v.has_sprite("vx_link_cablecar"):
		return
	var cars := 2 if working else 1
	var speed := 0.22 if working else 0.11
	for c2 in range(cars):
		var ph := fmod(g.time * speed * 60.0 / maxf(L, 40.0) + float(uid) * 0.37 + c2 * 0.5, 2.0)
		var f := ph if ph < 1.0 else 2.0 - ph
		f = smoothstep(0.0, 1.0, f) * 0.84 + 0.08
		var tp := p0.lerp(e, f)
		var sag := sin(f * PI) * 4.0
		v.put("vx_link_cablecar", tp, ang, 1.0, liv, CAR_LIFT - sag, tp.y + 0.3)

## Glow for settlement pieces: cables, pipeline pulses, landmark lights.
func draw_settlement_fx(lk: Dictionary):
	var t: float = g.time
	var vt: float = layer.view_tan
	for cb in cable_fx:
		var a: Vector2 = cb[0] - Vector2(0, CABLE_LIFT * vt)
		var e: Vector2 = cb[1] - Vector2(0, CABLE_LIFT * vt)
		var prev := a
		for i in range(1, 9):
			var f := i / 8.0
			var q := a.lerp(e, f) + Vector2(0, sin(f * PI) * 4.0 * vt)
			fx.draw_line(prev, q, Color(0.55, 0.6, 0.65, 0.5), 1.0)
			prev = q
	for pf in pipe_fx:
		var a2: Vector2 = pf[0]
		var e2: Vector2 = pf[1]
		var L := a2.distance_to(e2)
		var n := maxi(1, int(L / 60.0))
		for i in range(n):
			var f := fmod(t * float(pf[2]) * 60.0 / maxf(L, 40.0) + float(i) / n + pf[3] * 0.13, 1.0)
			var q := a2.lerp(e2, f) - Vector2(0, 7.0 * vt)
			halo(q, 5.0, livery_color().lightened(0.4), 0.45)
	var lp: Vector2 = lk.land_pos
	if layer.has_sprite(lk.landmark) and g.drawer.visible(lp, 120):
		var i2 := 0
		for l in layer.anchor(lk.landmark, "lights", lp, lk.land_ang):
			if fmod(t * 0.8 + i2 * 0.61, 2.2) < 0.3:
				halo(l, 5.0, Color(1.0, 0.8, 0.45), 0.5)
			i2 += 1
		var bc: Array = layer.anchor(lk.landmark, "beacon", lp, lk.land_ang)
		if not bc.is_empty() and fmod(t + 0.7, 1.8) < 0.2:
			halo(bc[0], 11.0, livery_color().lightened(0.3), 0.8)

# ------------------------------------------------------------ UI thumbnails

## Voxel thumbnails for menus (shipyard, fleet, industry): the model is
## ray-marched once into a small SubViewport at a three-quarter view, with the
## live layer's lighting and liveries, so menu pictures match the game instead
## of the old pixel sprites. Returns null when the model is missing (Classic
## graphics or tools), and callers fall back to the pixel art.
const THUMB_TAN := 0.75          # camera tilt for the 3D look
var thumbs := {}                 # key -> SubViewport
var thumb_root: Node

## tilt: tan of the camera's angle from straight down (steeper shows more
## of the model's back, like a chase camera).
func thumb(name: String, size := Vector2i(128, 72), angle := -0.55, tint := Color(0, 0, 0, 1), tilt := THUMB_TAN, room := 0.85) -> Texture2D:
	if not layer.has_sprite(name):
		return null
	var key := "%s|%d|%d|%.2f|%s|%.2f|%.2f|%s" % [name, size.x, size.y, angle, tint.to_html(), tilt, room, paint_applied if tint.r8 % 64 == Refit.PAINT_SLOT else ""]
	if thumbs.has(key):
		return thumbs[key].get_texture()
	if thumb_root == null:
		thumb_root = Node.new()
		thumb_root.name = "VoxelThumbs"
		g.add_child(thumb_root)
	var ss := 2                  # supersampled, then shown smoothly filtered
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.size = size * ss
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var vox = Voxel.new(null)
	vox.material = layer.material.duplicate()
	vox.view_tan = tilt
	var s = layer.sprite(name)
	var fine := float(s.get("fine", 1.0))      # finer-voxel models draw smaller (voxel.gd put)
	var wpx := Vector2(float(s.w), float(s.h)) * Voxel.VOXEL * fine
	var reach := maxf(float(s.get("depth", 32)), Keepsakes.top(name)) * tilt * Voxel.VOXEL * fine
	var bw := absf(wpx.x * cos(angle)) + absf(wpx.y * sin(angle))
	var bh := absf(wpx.x * sin(angle)) + absf(wpx.y * cos(angle))
	# the model's own shape is smaller than its data map: fill a little more
	# (room 1 keeps every corner of it in the picture)
	var fit := minf(float(vp.size.x) / (bw * room), float(vp.size.y) / (bh * room + reach * 0.5))
	vox.scale = Vector2(fit, fit)
	vox.position = Vector2(vp.size) * 0.5 + Vector2(0, reach * 0.25 * fit)
	var t := tint
	var low := -float(s.get("base", 0)) * Voxel.VOXEL * fine      # a cropped model still stands on the ground here
	vox.draw_fn = func(v):
		v.lights.clear()
		v.put(name, Vector2.ZERO, angle, 1.0, t, low)
		Keepsakes.put_part(v, name, Vector2.ZERO, angle, 1.0, t, low, 0.0, 0.0)
		v.add_light(Vector2(-wpx.x, -wpx.y) * 0.6, 40.0, maxf(wpx.x, wpx.y) * 2.0, Color(0.75, 0.85, 1.0), 0.35)
	vp.add_child(vox)
	thumb_root.add_child(vp)
	thumbs[key] = vp
	return vp.get_texture()

## Forget the pictures of a model that looks different now.
func drop_thumbs(name: String):
	for k in thumbs.keys():
		if str(k).begins_with(name + "|"):
			thumbs[k].queue_free()
			thumbs.erase(k)

func hull_thumb(i: int, size := Vector2i(128, 72), angle := -0.55, tilt := THUMB_TAN) -> Texture2D:
	var t := paint_tint() if i == int(g.S.hull_id) else Color(0, 0, 0, 1)
	return thumb(Refit.model_of(g.S, i, g.db), size, angle, t, tilt)

func unit_thumb(k: int, size := Vector2i(128, 56)) -> Texture2D:
	return thumb(unit_name(str(g.db.unit(k).key)), size)

func struct_thumb(key: String, size := Vector2i(96, 64)) -> Texture2D:
	return thumb(str(STRUCT_SPRITES[key]) if STRUCT_SPRITES.has(key) else "vx_struct_" + key, size, -0.3)
