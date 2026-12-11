extends RefCounted
## Voxel presentation of the world: which objects are drawn as voxel models,
## voxel asteroids that are carved away voxel by voxel as they are mined, and
## the additive effects layer (engine plumes, beam glow, lamp halos).
## Visual only: reads game state, never changes it (saves are unaffected).

const Voxel = preload("res://src/voxel.gd")
const VOXEL := 1.5
const ROCK_VARIANTS := 10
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
var layer             # Voxel node (lit voxel objects, behind the game node's own drawing)
var fx: Node2D        # additive glow on top of the world

# rock volumes: variant -> {s, z, mat: PackedByteArray, top: PackedByteArray, bot: PackedByteArray, r}
var vols := {}
var rock_cache := {}  # "variant|N" -> ImageTexture (pristine)
var rock_state := {}  # rock id -> {img, tex, n, s, v, removed, last_p, ...}
var seen_rocks := {}  # id -> last position (for break-up bursts)

func _init(game):
	g = game
	layer = Voxel.new(game)
	layer.draw_fn = draw_layer
	fx = Node2D.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fx.material = m
	fx.draw.connect(draw_fx)

func attach(parent: Node):
	parent.add_child(layer)
	parent.add_child(fx)

func redraw():
	layer.queue_redraw()
	fx.queue_redraw()

func unit_name(key: String) -> String:
	return str(UNIT_SPRITES.get(key, "vx_unit_" + key))

func has_unit(u: Dictionary) -> bool:
	return layer.has_sprite(unit_name(str(g.db.unit(int(u.kind)).key)))

func has_hull() -> bool:
	return layer.has_sprite(hull_name())

func hull_name() -> String:
	return "vx_ship_" + str(g.db.hull(int(g.S.hull_id)).key)

func struct_name(b: Dictionary) -> String:
	if b.has("outpost"):
		return "vx_struct_outpost"
	var key := str(b.key)
	return str(STRUCT_SPRITES[key]) if STRUCT_SPRITES.has(key) else "vx_struct_" + key

func has_struct(b: Dictionary) -> bool:
	return layer.has_sprite(struct_name(b))

func has_station() -> bool:
	return layer.has_sprite("vx_station")

## Crusher positions: the hub's and one per drop-off structure.
func crushers() -> Array:
	var out: Array = [g.industry.HUB_CRUSHER]
	for b in g.world().structures:
		if g.db.struct_by_key[b.key].has("dropoff"):
			out.append(g.industry.crusher_pos(b.p))
	return out

# ------------------------------------------------------------ voxel layer

func draw_layer(v):
	if g.S.is_empty():
		return
	var d = g.drawer
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	v.material.set_shader_parameter("rock_tint", rock_tone(str(g.db.planets[wi].type)))
	if has_station() and d.visible(Vector2.ZERO, 260):
		draw_station(v, w)
	if has_megas():
		draw_megas(v, wi)
	for b in w.structures:
		if has_struct(b) and d.visible(b.p, 140):
			if str(b.key) == "refinery":
				draw_refinery(v, b)
			else:
				draw_struct(v, b)
	g.claims.draw_voxel(v, wi)
	g.factions.draw_voxel(v, wi)
	g.combat_view.draw_voxel(v, wi)
	if layer.has_sprite("vx_crusher"):
		for c in crushers():
			if d.visible(c, 60):
				draw_crusher(v, c)
	for o in w.ore:
		if d.visible(o.p, 8) and not d.behind(o.p):
			draw_ore(v, o)
	var alive := {}
	for r in w.rocks:
		if d.visible(r.p, float(r.size) * 1.3) and not d.behind(r.p):
			draw_rock(v, r)
			alive[int(r.id)] = true
	burst_destroyed(alive)
	step_debris()
	draw_debris(v)
	for u in w.units:
		if float(u.get("transit", 0.0)) <= 0.0 and has_unit(u) and d.visible(u.p, 140) and not d.behind(u.p):
			draw_unit(v, u)
	if has_hull():
		v.put(hull_name(), g.S.player, float(g.S.facing))
		draw_cargo_pods(v)
	# local lights: mining impacts and laser flares light nearby voxels
	for b in g.beams:
		v.add_light(b[1], 10.0, 70.0 + float(b[3]) * 10.0, b[2], 1.4)
	if has_hull() and float(g.ship.thrust_vis) > 0.05:
		for p in v.anchor(hull_name(), "engine", g.S.player, float(g.S.facing)):
			v.add_light(p - Vector2.from_angle(float(g.S.facing)) * 8.0, 6.0, 45.0, Color(0.35, 0.65, 1.0), float(g.ship.thrust_vis))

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
	var name := unit_name(key)
	var ang := float(u.angle)
	v.put(name, u.p, ang)
	if key == "robot":
		var R: Dictionary = g.fleet.R(u)
		var mounts: Array = v.anchor(name, "arm", u.p, ang)
		var k := 0
		for m in mounts:
			var side := -1.0 if k == 0 else 1.0
			var swing := 0.0
			if u.state == "attached":
				swing = sin(float(R.get("arm", 0.0)) * 3.0 + k) * 0.5
			var a := ang + side * (0.35 + swing)
			# the arm sprite's pivot is at its root; offset so the root sits on the mount
			var piv: Vector2 = Vector2(10.5, 0).rotated(a)
			v.put("vx_drone_robot_arm", m + piv, a, 1.0, Color(0, 0, 0, 1), 3.0, u.p.y + 0.1)
			k += 1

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
	v.put(name, p, 0.0)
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
		v.put(str(pt.sprite), at, a, sc, Color(0, 0, 0, 1), lift, o + 0.1)

## The hub station, its rotating radar and the modules it grows with level.
func draw_station(v, w: Dictionary):
	v.put("vx_station", Vector2.ZERO, 0.0)
	draw_parts(v, v.sprite("vx_station"), Vector2.ZERO, 1.0, true)
	draw_links(v, w)
	var lvl: int = g.drawer.station_level(w)
	for i in range(mini(lvl, HUB_MODULES.size())):
		for m in HUB_MODULES[i]:
			if v.has_sprite(m[0]):
				v.put(m[0], m[1], 0.0, m[2])
	for b in v.anchor("vx_station", "beacon", Vector2.ZERO, 0.0):
		v.add_light(b, 30.0, 60.0, Color(1.0, 0.85, 0.6), 0.6)

# ------------------------------------------------- connectors and transport
# Ring buildings hang off the hub on open glass transit tubes with trams
# running in them; outlying field structures (depots, refineries, terminals)
# are served by cargo ferries. Both run faster and busier while the building
# they serve is working, so the traffic shows the station's activity.

const LINK_SEG := 24.0       # tube segment length (16 voxels)
const LINK_Z := 6.0          # tube floor height (4 voxels)
const HUB_R := 56.0          # tube start on the hub's deck rim

func links(w: Dictionary) -> Array:
	var out: Array = []   # [from, to, working, field, uid]
	var k := 0
	for b in w.structures:
		var working := str(b.get("status", "")) in ["working", "researching"]
		var field: bool = g.db.struct_by_key[b.key].has("field")
		var d: Vector2 = b.p
		if field:
			out.append([d.normalized() * HUB_R, d, working, true, k])
		else:
			var half: Vector2 = layer.size_of(struct_name(b)) * 0.5 if has_struct(b) else Vector2(40, 40)
			var reach := minf(half.x, half.y) * 0.85
			out.append([d.normalized() * HUB_R, d - d.normalized() * reach, working, false, k])
		k += 1
	return out

func draw_links(v, w: Dictionary):
	if not v.has_sprite("vx_link_tube"):
		return
	var t: float = g.time
	for l in links(w):
		var a: Vector2 = l[0]
		var e: Vector2 = l[1]
		var dir := (e - a).normalized()
		var ang := dir.angle()
		var L := a.distance_to(e)
		if l[3]:
			draw_ferries(v, a, e, l[2], int(l[4]))
			continue
		if not g.drawer.visible((a + e) * 0.5, L * 0.5 + 40.0):
			continue
		var n := maxi(1, int(ceil(L / LINK_SEG)))
		var step := L / n
		for i in range(n):
			var c := a + dir * (step * (i + 0.5))
			v.put("vx_link_tube", c, ang, 1.0, Color(0, 0, 0, 1), 0.0, c.y)
		v.put("vx_link_pylon", e, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, e.y + 0.05)
		# trams shuttle back and forth; a working building gets a second car
		var cars := 2 if l[2] else 1
		var speed := 0.32 if l[2] else 0.16
		for c2 in range(cars):
			var ph := fmod(t * speed + float(l[4]) * 0.37 + c2 * 0.5, 2.0)
			var f := ph if ph < 1.0 else 2.0 - ph
			f = smoothstep(0.0, 1.0, f) * 0.9 + 0.05
			var tp := a + dir * L * f
			v.put("vx_link_tram", tp, ang if ph < 1.0 else ang + PI, 1.0, Color(0, 0, 0, 1), LINK_Z, tp.y + 0.3)

## Cargo ferries fly ore between the hub and an outlying structure.
func draw_ferries(v, a: Vector2, e: Vector2, working: bool, uid: int):
	if not v.has_sprite("vx_link_ferry"):
		return
	var t: float = g.time
	var n := 2 if working else 1
	var L := a.distance_to(e)
	var dur := maxf(6.0, L / 70.0)
	for i in range(n):
		var ph := fmod(t / dur + uid * 0.29 + i * 0.5, 2.0)
		var out := ph < 1.0
		var f := smoothstep(0.0, 1.0, ph if out else 2.0 - ph)
		var side := (e - a).orthogonal().normalized() * (10.0 if out else -10.0)
		var p := a.lerp(e, f) + side * sin(f * PI)
		if not g.drawer.visible(p, 30):
			continue
		var heading := (e - a).angle() if out else (a - e).angle()
		var h := 18.0 + 14.0 * sin(f * PI)
		v.put("vx_link_ferry", p, heading, 1.0, Color(0, 0, 0, 1), h, p.y + h * 0.01)
		ferry_fx.append([p - Vector2(0, h * layer.view_tan), heading, clampf(sin(f * PI) * 2.0, 0.3, 1.0)])

var ferry_fx: Array = []   # [screen pos, heading, thrust] for this frame's plumes

func draw_crusher(v, c: Vector2):
	var kick := float(g.industry.crusher_kick.get(c, 0.0))
	var busy := kick > 0.0
	var o := c + (Vector2(signf(sin(g.time * 70.0)), 0.0) if busy else Vector2.ZERO)
	var s = v.sprite("vx_crusher")
	v.put("vx_crusher", o, 0.0)
	for key in s.parts:
		var pt: Dictionary = s.parts[key]
		var a: float = g.time * (10.0 if busy else 1.2) * float(pt.get("dir", 1.0))
		v.put(str(pt.sprite), o + Vector2(pt.pos[0], pt.pos[1]), a, 1.0, Color(0, 0, 0, 1), float(pt.get("z", 0)) * VOXEL, o.y + 0.1)

## The hold rides in cargo pods clamped to the hull by gravity (one per
## ~30 units of capacity, at least two, up to the hull's six mounts).
func pod_count() -> int:
	return clampi(int(ceil(float(g.ship.st.cap) / 30.0)), 2, 6)

func pod_mounts() -> Array:
	var s = layer.sprite(hull_name())
	var out: Array = []
	if s == null or not layer.has_sprite("vx_cargo_pod"):
		return out
	var mounts: Array = s.anchors.get("cargo", [])
	for i in range(mini(pod_count(), mounts.size())):
		out.append(Vector2(mounts[i][0], mounts[i][1]))
	return out

func draw_cargo_pods(v):
	var ang := float(g.S.facing)
	var bob := sin(g.time * 2.2) * 0.6
	for m in pod_mounts():
		var local: Vector2 = m + Vector2(0, signf(m.y) * bob)
		# the pod's clamp lugs face +y (port mounts are flipped to face the hull)
		var a := ang + (PI if m.y < 0.0 else 0.0)
		v.put("vx_cargo_pod", g.S.player + local.rotated(ang), a, 1.0, Color(0, 0, 0, 1), 0.0, g.S.player.y + 0.2)

# ------------------------------------------------------------ megastructures

const MEGA_POS := {"orbital_shipyard": Vector2(-560, 420), "refinery_complex": Vector2(560, 420),
	"logistics_gate": Vector2(0, -680), "industrial_ring": Vector2(0, 640)}

func has_megas() -> bool:
	return layer.has_sprite("vx_mega_gate_seg")

## [key, position, built fraction, finished stages, stage count] for this planet.
func megas(wi: int) -> Array:
	var out: Array = []
	for key in g.S.mega:
		var m: Dictionary = g.S.mega[key]
		if int(m.planet) != wi or not MEGA_POS.has(key):
			continue
		var stages: int = g.db.mega_by_key[key].stages.size()
		var done := int(m.stage)
		var frac := (done + float(m.progress) if m.funded else float(done)) / stages
		out.append([key, MEGA_POS[key], frac, done, stages])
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
	return layer.size_of(hull_name()).x * 0.56

# --------------------------------------------------------------- loose ore
# Small voxel nuggets (2-4 voxels across), tinted by the ore's resource
# colour; crystal-type ores glow.

var nugget_tex: Array = []

func nugget(sc: int) -> Texture2D:
	if nugget_tex.is_empty():
		var shapes := [
			[[0, 2, 2, 0], [2, 3, 2, 1], [1, 2, 2, 0], [0, 1, 0, 0]],
			[[0, 2, 2, 1, 0], [2, 3, 4, 2, 1], [2, 4, 3, 3, 1], [1, 2, 3, 2, 0], [0, 1, 1, 0, 0]],
			[[0, 0, 2, 2, 1, 0], [0, 2, 4, 4, 2, 1], [2, 3, 5, 4, 3, 1], [1, 3, 4, 5, 3, 2], [0, 2, 3, 3, 2, 0], [0, 0, 1, 2, 0, 0]],
		]
		for sh in shapes:
			var n: int = sh.size() + 2
			var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			for y in range(sh.size()):
				for x in range(sh[y].size()):
					var h: int = sh[y][x]
					if h > 0:
						var m := 240 if (x + y) % 3 else 241
						img.set_pixel(x + 1, y + 1, Color8(h, m, 230, 255))
			nugget_tex.append(ImageTexture.create_from_image(img))
	return nugget_tex[sc]

func draw_ore(v, o: Dictionary):
	var n := int(o.n)
	var sc := 0 if n < 3 else (1 if n < 8 else 2)
	var spin := fposmod(o.p.x * 0.037 + o.p.y * 0.021 + g.time * 0.6, TAU)
	v.put_tex(nugget(sc), o.p, spin, 1.3, Color(float(o.type) / 255.0, 0, 0, 1))

# ------------------------------------------------------------- asteroids

func volume(k: int) -> Dictionary:
	if vols.has(k):
		return vols[k]
	var name := "vx_rock_%02d" % k
	var man = layer.sprite(name)
	var img: Image = load("res://assets/voxel/" + name + "_vol.png").get_image()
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
	var W := S * Z
	for y in range(S):
		var row := S - 1 - y
		for x in range(S):
			var t := 0
			var b := 255
			var tm := 0
			for z in range(Z):
				var o := (row * W + z * S + x) * 4
				if raw[o + 3] > 127:
					var m := raw[o]
					mat[(z * S + y) * S + x] = m
					t = z + 1
					tm = m
					if b == 255:
						b = z
			top[y * S + x] = t
			bot[y * S + x] = 0 if b == 255 else b
			tmat[y * S + x] = tm
	var tm := 0
	for q in range(S * S):
		tm = maxi(tm, top[q])
	var vd := {"s": S, "z": Z, "mat": mat, "top": top, "bot": bot, "tmat": tmat, "r": float(man.radius), "top_max": tm}
	vols[k] = vd
	return vd

func variant(r: Dictionary) -> int:
	return (int(r.get("shape", 0)) * 7 + int(r.id)) % ROCK_VARIANTS

## Scale from canonical volume voxels to this rock's voxels.
func rock_scale(r: Dictionary, vd: Dictionary) -> float:
	return (float(r.size) / VOXEL) / float(vd.r)

## Data map (R height, G material, B AO, A solid) of a rock at N x N.
func build_rock_image(vd: Dictionary, s: float, n: int) -> Image:
	var S: int = vd.s
	var data := PackedByteArray()
	data.resize(n * n * 4)
	var top: PackedByteArray = vd.top
	var tmat: PackedByteArray = vd.tmat
	var off := (float(S) - float(n) / s) * 0.5
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	for j in range(n):
		var cy := int(floor((float(n - 1 - j) + 0.5) / s + off))   # image row j -> y index
		for i in range(n):
			var cx := int(floor((float(i) + 0.5) / s + off))
			var o := (j * n + i) * 4
			if cx < 0 or cy < 0 or cx >= S or cy >= S or top[cy * S + cx] == 0:
				continue
			var h := maxf(1.0, round(float(top[cy * S + cx]) * s))
			var b := clampf(floor(float(vd.bot[cy * S + cx]) * s), 0.0, minf(h - 1.0, 127.0))
			hs[j * n + i] = h
			data[o] = int(minf(h, 255.0))
			data[o + 1] = tmat[cy * S + cx]
			data[o + 3] = 255 - int(b)           # bottom of the column, for the angled camera
	bake_ao(data, hs, n)
	return Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, data)

## Cheap AO: columns lower than their neighbours sit in shade.
func bake_ao(data: PackedByteArray, hs: PackedFloat32Array, n: int, rect := Rect2i()):
	var x0 := 0
	var y0 := 0
	var x1 := n
	var y1 := n
	if rect.size.x > 0:
		x0 = maxi(0, rect.position.x)
		y0 = maxi(0, rect.position.y)
		x1 = mini(n, rect.end.x)
		y1 = mini(n, rect.end.y)
	for j in range(y0, y1):
		for i in range(x0, x1):
			var h := hs[j * n + i]
			if h <= 0.0:
				continue
			var occ := 0.0
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
				var x: int = i + d.x
				var y: int = j + d.y
				if x >= 0 and y >= 0 and x < n and y < n:
					occ += clampf((hs[y * n + x] - h) * 0.18, 0.0, 1.0)
			data[(j * n + i) * 4 + 2] = int(clampf(1.0 - occ * 0.22, 0.25, 1.0) * 255.0)

func rock_tex(r: Dictionary) -> Array:
	var k := variant(r)
	var vd := volume(k)
	var s := rock_scale(r, vd)
	var n := int(ceil(float(vd.s) * s)) + 2
	var st = rock_state.get(int(r.id))
	if st != null and st.n == n:
		return [st.tex, st]
	var key := str(k) + "|" + str(n)
	if not rock_cache.has(key):
		rock_cache[key] = ImageTexture.create_from_image(build_rock_image(vd, s, n))
	return [rock_cache[key], null]

func draw_rock(v, r: Dictionary):
	var frac := clampf(float(r.hp) / maxf(1.0, float(r.max)), 0.0, 1.0)
	if frac < 0.999:
		carve(r, frac)
	var t := rock_tex(r)
	var pos: Vector2 = r.p
	var hit := float(r.get("hit", 0.0))
	if hit > 0.0:
		r.hit = hit - 0.016
	var tint := Color(float(r.type) / 255.0, float(maxi(0, int(r.get("sec", -1)))) / 255.0, clampf(hit * 3.0, 0.0, 0.5), 1.0)
	var vd := volume(variant(r))
	v.put_tex(t[0], pos, float(r.spin), 1.0, tint, float(vd.top_max) * rock_scale(r, vd) + 1.0)
	seen_rocks[int(r.id)] = [pos, float(r.size), int(r.type)]

# ----------------------------------------------------- voxel-by-voxel mining

## Remove voxels from a damaged rock until its carved fraction matches the
## damage. Voxels go from the column tops nearest the impact point, so craters
## grow where the beam hits; each removed voxel can fly off as debris.
func carve(r: Dictionary, frac: float):
	var id := int(r.id)
	var k := variant(r)
	var vd := volume(k)
	var s := rock_scale(r, vd)
	var n := int(ceil(float(vd.s) * s)) + 2
	var st = rock_state.get(id)
	if st == null or st.n != n:
		var img := build_rock_image(vd, s, n)
		var data := img.get_data()
		var hs := PackedFloat32Array()
		hs.resize(n * n)
		var total := 0.0
		for q in range(n * n):
			hs[q] = float(data[q * 4]) if data[q * 4 + 3] > 0 else 0.0
			total += hs[q]
		st = {"n": n, "s": s, "v": k, "data": data, "hs": hs, "total": total, "removed": 0.0,
			"tex": ImageTexture.create_from_image(img), "dirty": false}
		rock_state[id] = st
	# carve up to ~45% of the visible volume by the time the rock breaks
	var target: float = (1.0 - frac) * float(st.total) * 0.45
	var budget := 60
	if st.removed >= target:
		return
	var impact := impact_point(r)
	# rock-local texel coords of the impact (undo position, spin, scale)
	var lp: Vector2 = (impact - r.p).rotated(-float(r.spin)) / VOXEL + Vector2(n, n) * 0.5
	var data: PackedByteArray = st.data
	var hs: PackedFloat32Array = st.hs
	var touched := Rect2i(int(lp.x) - 4, int(lp.y) - 4, 9, 9)
	while st.removed < target and budget > 0:
		budget -= 1
		# best column: tallest within a small radius of the impact, nearest first
		var best := -1
		var best_score := -1e9
		var c := Vector2i(int(clampf(lp.x, 0, n - 1)), int(clampf(lp.y, 0, n - 1)))
		var rad := 2 + int(st.removed / maxf(1.0, float(st.total)) * 14.0)
		for j in range(c.y - rad, c.y + rad + 1):
			if j < 0 or j >= n:
				continue
			for i in range(c.x - rad, c.x + rad + 1):
				if i < 0 or i >= n:
					continue
				var h := hs[j * n + i]
				if h <= 0.0:
					continue
				var dd := Vector2(i, j).distance_to(lp)
				var score := h * 0.6 - dd * 1.0
				if score > best_score:
					best_score = score
					best = j * n + i
		if best < 0:
			# nothing near the impact: take from the nearest solid column anywhere
			var bd := 1e9
			for q in range(n * n):
				if hs[q] > 0.0:
					var dd2 := Vector2(q % n, q / n).distance_squared_to(lp)
					if dd2 < bd:
						bd = dd2
						best = q
			if best < 0:
				break
		var bi := best % n
		var bj := best / n
		var nh := hs[best] - 1.0
		var old_mat := data[best * 4 + 1]
		var bottom := float(vd.bot[canon(vd, s, n, bi, bj)]) * s
		if nh <= bottom + 0.5:
			hs[best] = 0.0
			data[best * 4 + 3] = 0
			data[best * 4] = 0
		else:
			hs[best] = nh
			data[best * 4] = int(nh)
			data[best * 4 + 1] = interior(vd, s, n, bi, bj, nh)
		st.removed += 1.0
		touched = touched.merge(Rect2i(bi - 2, bj - 2, 5, 5))
		spawn_debris(r, bi, bj, n, old_mat, nh + 1.0)
	bake_ao(data, hs, n, touched)
	st.tex.update(Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, data))

func canon(vd: Dictionary, s: float, n: int, i: int, j: int) -> int:
	var S: int = vd.s
	var off := (float(S) - float(n) / s) * 0.5
	var cx := clampi(int(floor((float(i) + 0.5) / s + off)), 0, S - 1)
	var cy := clampi(int(floor((float(n - 1 - j) + 0.5) / s + off)), 0, S - 1)
	return cy * S + cx

## Material inside the rock at a column and height (from the 3D volume).
func interior(vd: Dictionary, s: float, n: int, i: int, j: int, h: float) -> int:
	var S: int = vd.s
	var ci := canon(vd, s, n, i, j)
	var z := clampi(int(floor((h - 0.5) / s)), 0, int(vd.z) - 1)
	var m: int = vd.mat[z * S * S + ci]
	if m == 0:
		m = 35
	return m

func impact_point(r: Dictionary) -> Vector2:
	var best: Vector2 = r.p
	var bd := 1e18
	for b in g.beams:
		var e: Vector2 = b[1]
		var dd := e.distance_squared_to(r.p)
		if dd < bd and dd < pow(float(r.size) * 1.6, 2):
			bd = dd
			best = e
	if bd == 1e18:
		# no beam (drones, charges): chip the side facing the player
		best = r.p + (g.S.player - r.p).normalized() * float(r.size) * 0.7
	return best

# --------------------------------------------------------- voxel debris
# Real cubes knocked off the rocks as they are lasered and ground down. Each
# tumbles away from the impact; rock cubes then burn up (glow, shrink, gone),
# ore cubes near the player are tractored into the hull as collected ore.
# Pooled and capped so a big fleet mining at once stays cheap.

const MAX_DEBRIS := 420
const M_EMBER := 49
const M_MOLTEN := 31
var debris: Array = []      # {p, z, v, vz, a, av, m, tint, s, life, max, ore, hot}
var debris_i := 0
var cube_tex := {}          # "mat|size" -> ImageTexture
var last_t := -1.0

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
	d.max = d.life
	if debris.size() < MAX_DEBRIS:
		debris.append(d)
	else:
		debris[debris_i] = d
		debris_i = (debris_i + 1) % MAX_DEBRIS

## A voxel carved off rock `r` at column (i, j), height h (voxels): throw it.
func spawn_debris(r: Dictionary, i: int, j: int, n: int, m: int, h := 4.0):
	if g.settings.get("motion", false) and randf() < 0.6:
		return
	var local := (Vector2(i, j) + Vector2(0.5, 0.5) - Vector2(n, n) * 0.5) * VOXEL
	var p: Vector2 = r.p + local.rotated(float(r.spin))
	var out: Vector2 = (p - r.p).normalized()
	var imp := impact_point(r)
	var away: Vector2 = (p - imp).normalized() if p.distance_to(imp) > 0.5 else out
	var ore := m >= 240
	var tint := 0.0
	if ore:
		tint = float(int(r.type) if m != 242 else maxi(0, int(r.get("sec", -1)))) / 255.0
	var lasered: bool = not g.beams.is_empty() and p.distance_to(imp) < 30.0
	add_debris({"p": p, "z": h * VOXEL, "v": (away * 0.7 + out * 0.3).normalized().rotated(randf_range(-0.6, 0.6)) * randf_range(18, 60),
		"vz": randf_range(8, 40), "a": randf() * TAU, "av": randf_range(-9, 9), "m": m, "tint": tint,
		"s": 1 if randf() < 0.7 else 2, "life": randf_range(0.9, 1.8), "max": 0.0, "ore": ore,
		"hot": randf_range(0.2, 0.5) if lasered and not ore and randf() < 0.3 else 0.0})

## Step the debris (called once per redraw; dt from the game clock).
func step_debris():
	var t: float = g.time
	var dt := clampf(t - last_t, 0.0, 0.1) if last_t >= 0.0 else 0.0
	last_t = t
	if dt <= 0.0:
		return
	var pl: Vector2 = g.S.player
	var keep: Array = []
	for d in debris:
		d.life -= dt
		if d.life <= 0.0:
			if d.ore and d.get("pulled", false):
				halo_q.append([d.p, 0.3])
			continue
		var drag := pow(0.35, dt)
		d.v *= drag
		d.p += d.v * dt
		d.z = maxf(0.0, d.z + d.vz * dt)
		d.vz *= drag
		d.a += d.av * dt
		d.hot = maxf(0.0, float(d.hot) - dt)
		if d.ore:
			# ore cubes drift to the player's ship when it's close and pull them in
			var to: Vector2 = pl - d.p
			if to.length() < 240.0 and has_hull():
				d.pulled = true
				d.v += to.normalized() * 420.0 * dt
				d.vz -= d.z * 3.0 * dt
				if to.length() < 14.0:
					halo_q.append([d.p, 0.5])
					continue
				d.life = maxf(d.life, 0.2)
		keep.append(d)
	debris = keep
	debris_i = 0

var halo_q: Array = []   # [pos, strength] collection flashes for the fx layer

func draw_debris(v):
	for d in debris:
		if not g.drawer.visible(d.p, 10):
			continue
		var f: float = clampf(float(d.life) / maxf(0.01, d.max), 0.0, 1.0)
		var m: int = int(d.m)
		var sc := 1.0
		if not d.ore:
			# burn-up: the last 40% of a rock cube's life it glows and shrinks away
			if f < 0.28:
				m = M_EMBER if f > 0.1 else M_MOLTEN
				sc = maxf(0.2, f / 0.28)
			if d.hot > 0.0:
				m = M_MOLTEN
		else:
			sc = 1.0 if f > 0.2 else maxf(0.3, f / 0.2)
		v.put_tex(cube(m, int(d.s)), d.p, d.a, sc, Color(d.tint, 0, 0, 1), float(d.s) + 1.0, d.z, d.p.y + d.z * 0.01)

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
		var p: Vector2 = info[0]
		var size: float = info[1]
		if not g.drawer.visible(p, size):
			continue
		shocks.append([p, size, 0.0])
		var tint := float(int(info[2])) / 255.0
		for k in range(int(clampf(size * 1.1, 14, 70))):
			var a := randf() * TAU
			var rr := sqrt(randf()) * size * 0.8
			var ore := randf() < 0.25
			add_debris({"p": p + Vector2.from_angle(a) * rr, "z": randf_range(0.0, size * 0.6), "v": Vector2.from_angle(a) * randf_range(25, 95),
				"vz": randf_range(-10, 50), "a": randf() * TAU, "av": randf_range(-12, 12), "m": 240 if ore else 33 + randi() % 4,
				"tint": tint if ore else 0.0, "s": 1 + randi() % 3, "life": randf_range(1.0, 2.2), "max": 0.0, "ore": ore,
				"hot": randf_range(0.0, 0.35) if randf() < 0.3 else 0.0})
		
# ------------------------------------------------------------- additive fx

func draw_fx():
	if g.S.is_empty():
		return
	var t: float = g.time
	# engine plumes (electric blue), brighter with thrust
	if has_hull():
		var th := float(g.ship.thrust_vis)
		var ang := float(g.S.facing)
		var back := Vector2.from_angle(ang + PI)
		var hsc := clampf(layer.size_of(hull_name()).x / 78.0, 0.8, 1.8)
		for p in layer.anchor(hull_name(), "engine", g.S.player, ang):
			plume(p, back, th, Color(0.3, 0.6, 1.0), hsc)
	for u in g.world().units:
		if has_unit(u) and float(u.get("transit", 0.0)) <= 0.0 and g.drawer.visible(u.p, 140):
			var key := str(g.db.unit(int(u.kind)).key)
			var R: Dictionary = g.fleet.R(u)
			var nm := unit_name(key)
			var psc := clampf(layer.size_of(nm).x / 70.0, 0.45, 1.4)
			for p in layer.anchor(nm, "engine", u.p, float(u.angle)):
				plume(p, Vector2.from_angle(float(u.angle) + PI), float(R.get("th", 0.0)), Color(0.3, 0.6, 1.0), psc)
	# rock break-up: flash and an expanding dust ring; hot cubes glow
	var keep_s: Array = []
	for sh in shocks:
		sh[2] += 1.0 / 60.0
		var k: float = sh[2] / 0.6
		if k < 1.0:
			fx.draw_arc(sh[0], sh[1] * (0.6 + 1.6 * k), 0, TAU, 32, Color(1.0, 0.7, 0.4, 0.35 * (1.0 - k)), 3.0 * (1.0 - k) + 1.0)
			halo(sh[0], sh[1] * (1.0 - k) * 0.9, Color(1.0, 0.6, 0.3), 0.5 * (1.0 - k))
			keep_s.append(sh)
	shocks = keep_s
	for hq in halo_q:
		halo(hq[0], 6.0, Color(0.3, 0.95, 1.0), hq[1])
	halo_q.clear()
	for d in debris:
		if not d.ore and (d.hot > 0.0 or d.life / maxf(0.01, d.max) < 0.28) and g.drawer.visible(d.p, 10):
			var lp: Vector2 = d.p - Vector2(0, d.z * layer.view_tan)
			halo(lp, 2.5 + d.s, Color(1.0, 0.5, 0.15), 0.35)
	# beam bloom
	var lift: Vector2 = g.drawer.beam_lift()
	for b in g.beams:
		var a: Vector2 = b[0] + lift
		var e: Vector2 = b[1]
		var col: Color = b[2]
		var w: float = b[3]
		fx.draw_line(a, e, Color(col, 0.1), w * 4.5)
		fx.draw_line(a, e, Color(col, 0.2), w * 2.2)
		halo(e, 10.0 + w * 2.5 + sin(t * 40.0) * 2.0, col, 0.45)
		halo(a, 8.0 + w * 2.0, col, 0.35)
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
	if has_station() and g.drawer.visible(Vector2.ZERO, 260):
		var k2 := 0
		for l in layer.anchor("vx_station", "dock_lights", Vector2.ZERO, 0.0):
			if int(t * 8.0) % 12 == k2:
				halo(l, 7.0, Color(1.0, 0.88, 0.5), 0.8)
			k2 += 1
		var bc: Array = layer.anchor("vx_station", "beacon", Vector2.ZERO, 0.0)
		if not bc.is_empty() and fmod(t, 1.4) < 0.18:
			halo(bc[0], 10.0, Color(1, 0.3, 0.25), 0.8)
	if layer.has_sprite("vx_crusher"):
		for c in crushers():
			if g.drawer.visible(c, 60):
				var busy := float(g.industry.crusher_kick.get(c, 0.0)) > 0.0
				var k3 := 0
				for l in layer.anchor("vx_crusher", "strip", c, 0.0):
					if (k3 + int(t * (14.0 if busy else 3.0))) % 4 < 2:
						halo(l, 3.5, Color(1.0, 0.8, 0.3), 0.6)
					k3 += 1
				for e in layer.anchor("vx_crusher", "emitters", c, 0.0):
					halo(e, 6.0, Color(0.3, 0.95, 0.85), 0.25 + 0.2 * sin(t * 6.0))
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
	if has_hull():
		var ang2 := float(g.S.facing)
		var fill := clampf(float(g.total(g.S.cargo)) / maxf(1.0, float(g.ship.st.cap)), 0.0, 1.0)
		for m in pod_mounts():
			var pp: Vector2 = g.S.player + m.rotated(ang2)
			var root: Vector2 = g.S.player + Vector2(m.x, m.y * 0.45).rotated(ang2)
			var pulse := 0.5 + 0.5 * sin(t * 4.0 + m.x)
			fx.draw_line(root, pp, Color(0.25, 0.9, 1.0, 0.12 + 0.1 * pulse), 4.0)
			halo(pp, 5.0 + 3.0 * fill, Color(0.3, 0.95, 1.0), 0.25 + 0.3 * fill * pulse)
	# ship nav lamps
	if has_hull():
		var i2 := 0
		for l in layer.anchor(hull_name(), "lights", g.S.player, float(g.S.facing)):
			var on := fmod(t + i2 * 0.45, 1.3) < 0.2
			halo(l, 7.0 if on else 3.5, [Color(1.0, 0.7, 0.3), Color(1, 0.25, 0.25), Color(0.3, 1.0, 0.45)][i2 % 3], 0.7 if on else 0.25)
			i2 += 1

func plume(p: Vector2, back: Vector2, th: float, col: Color, scale: float):
	var idle := 0.25
	var k := maxf(idle, th)
	var length := (6.0 + 26.0 * th) * scale * (0.9 + 0.1 * sin(g.time * 40.0 + p.x))
	halo(p, 7.0 * scale * (0.7 + 0.5 * k), col, 0.55 * k)
	var steps := 6
	for s in range(steps):
		var f := float(s) / steps
		var q := p + back * length * f
		var r := (3.2 - 2.2 * f) * scale * (0.6 + 0.6 * k)
		fx.draw_circle(q, r, Color(col.lerp(Color(0.85, 0.95, 1.0), 1.0 - f), 0.5 * k * (1.0 - f)))

func halo(p: Vector2, r: float, col: Color, a: float):
	fx.draw_circle(p, r, Color(col, a * 0.18))
	fx.draw_circle(p, r * 0.55, Color(col, a * 0.3))
	fx.draw_circle(p, r * 0.22, Color(col.lightened(0.5), a * 0.6))

# ------------------------------------------------------- faction ships & fx
# Helpers for the factions/combat code. Ships go in the voxel layer (call
# from draw_layer hooks); beams, bolts and plumes go in the additive fx layer
# (call from draw_fx hooks or queue them). Styles come from faction_style.gd.

const FStyle = preload("res://src/faction_style.gd")

## Draw a faction warship of a class; returns the model name used.
func draw_ship(v, fac: String, cls: String, pos: Vector2, ang: float, flash := 0.0) -> String:
	var name := FStyle.ship(fac, cls)
	v.put(name, pos, ang, 1.0, Color(0, 0, clampf(flash, 0.0, 1.0), 1))
	return name

## Engine plumes for a faction ship (fx layer).
func ship_plumes(fac: String, name: String, pos: Vector2, ang: float, th: float):
	var st: Dictionary = FStyle.fx(fac).plume
	var sc := clampf(layer.size_of(name).x / 70.0, 0.45, 2.0) * float(st.len)
	var back := Vector2.from_angle(ang + PI)
	for p in layer.anchor(name, "engine", pos, ang):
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
	var st = FStyle.fx(fac).shield
	if st == null:
		return
	fx.draw_arc(pos, radius, 0, TAU, 32, Color(st.col, float(st.alpha) + hit * 0.5), 1.5 + hit * 2.0)
