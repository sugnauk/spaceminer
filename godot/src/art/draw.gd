extends RefCounted
## World rendering. All sprites share one pixel density (PX world units per
## sprite pixel) and are drawn with nearest filtering. Only objects inside
## the camera rectangle are drawn.

const S = preload("res://src/art/sprites.gd")
const P = preload("res://src/galaxy/procgen.gd")
const Storage = preload("res://src/art/storage.gd")
const PX := 2.0

var g
var spr := {}          # key -> {tex, anchors, w, h}
var rock_tex := {}
var crack_tex := {}
var part_tex := {}
var view := Rect2()
var ci                  # canvas item being drawn (the game node)

var storage
var player_rt := {}     # towed chain of the player's hoppers

func _init(game):
	g = game
	storage = Storage.new(game)

# ------------------------------------------------------------ sprite cache

func hull_sprite(i: int) -> Dictionary:
	var h: Dictionary = g.db.hull(i)
	var key: String = "hull_" + str(h.key)
	if not spr.has(key):
		# v0.24 hulls added after the classic pixel set borrow a same-class shape
		var shape_key: String = str(h.key) if S.SHIPS.has(h.key) else str({"S": "kestrel", "M": "nomad", "L": "forge", "XL": "monarch", "X": "worldbreaker"}.get(str(h.get("cls", "S")), "kestrel"))
		spr[key] = S.build(S.SHIPS[shape_key], S.TIER_HULL[int(h.tier) - 1], Color(h.color))
	return spr[key]

const ROLE_HULL := {"miner": "#a3b8c8", "collector": "#9fb2c8", "robot": "#a99d8c", "transport": "#a49a86", "minehauler": "#8f9bb0", "capital": "#6f7d8c", "refiner": "#9a8f80", "platform": "#7c8a99", "tanker": "#a8b4a0"}

func unit_sprite(kind: int) -> Dictionary:
	var u: Dictionary = g.db.unit(kind)
	var key: String = "unit_" + str(u.key)
	if not spr.has(key):
		spr[key] = S.build(S.SHIPS[u.key], Color(ROLE_HULL.get(u.role, "#9fb2c2")), Color(u.color))
	return spr[key]

func building_sprite(key: String) -> Dictionary:
	var k := "b_" + key
	if not spr.has(k):
		var col := Color("#75d8c2")
		if g.db.struct_by_key.has(key):
			col = Color(g.db.struct_by_key[key].color)
		# the crusher grid is authored whole (asymmetric top/bottom), the rest are half-grids
		spr[k] = S.build(S.BUILDINGS[key], Color("#8b9fb3"), col, key != "crusher")
	return spr[k]

func part_sprite(key: String, accent: Color) -> Dictionary:
	var k := key + accent.to_html()
	if not part_tex.has(k):
		part_tex[k] = S.part(key, Color("#8fa3b5"), accent)
	return part_tex[k]

func anchors(key: String, ch: String) -> Array:
	var k := "hull_" + key
	if not spr.has(k):
		for i in range(g.db.data.HULLS.size()):
			if g.db.hull(i).key == key:
				hull_sprite(i)
	return spr.get(k, {"anchors": {}}).anchors.get(ch, [])

func unit_muzzle(u: Dictionary) -> Vector2:
	var sp := unit_sprite(int(u.kind))
	var w: Array = sp.anchors.W
	if w.is_empty():
		return u.p
	var a: Vector2 = w[int(u.uid) % w.size()]
	return u.p + (a * PX).rotated(float(u.angle))

func rock_texture(r: Dictionary, tone: String) -> Array:
	var sc := P.size_class(float(r.size))
	var key := str(int(r.get("shape", 0))) + "|" + str(sc) + "|" + str(int(r.type)) + "|" + str(int(r.get("sec", -1))) + "|" + tone + "|" + str(r.rare)
	if not rock_tex.has(key):
		var res: Dictionary = g.db.res(int(r.type))
		var sec := Color(0, 0, 0, 0)
		if int(r.get("sec", -1)) >= 0:
			sec = Color(g.db.res(int(r.sec)).color)
		var img := P.rock(int(r.get("shape", 0)), sc, Color(res.color), str(res.cat), sec, tone, bool(r.rare))
		rock_tex[key] = ImageTexture.create_from_image(img)
	return [rock_tex[key], sc]

func cracks(shape: int, sc: int, stage: int) -> Array:
	var key := str(shape) + "|" + str(sc) + "|" + str(stage)
	if not crack_tex.has(key):
		var c := P.cracks(shape, sc, stage)
		crack_tex[key] = [ImageTexture.create_from_image(c[0]), ImageTexture.create_from_image(c[1])]
	return crack_tex[key]

func tex(t: Texture2D, pos: Vector2, angle: float, scale: float, mod := Color.WHITE):
	ci.draw_set_transform(pos, angle, Vector2.ONE * scale)
	ci.draw_texture(t, -t.get_size() / 2.0, mod)
	ci.draw_set_transform(Vector2.ZERO)

## Orbital view: is a point on the far side of the ring, behind the planet?
var occ_on := false
var occ_c := Vector2.ZERO
var occ_r := 0.0
var occ_sy := 1.0
func behind(p: Vector2) -> bool:
	if not occ_on:
		return false
	var d := p - occ_c
	return d.y < 0.0 and Vector2(d.x, d.y * occ_sy).length() < occ_r

var vis_rocks: Array = []      # rocks on screen this frame (draw_world), for the voxel layer
var vis_frame := -1            # process frame vis_rocks was gathered in

func visible(p: Vector2, r: float) -> bool:
	return view.grow(r).has_point(p)

# ---------------------------------------------------------------- draw

func draw_world(node):
	ci = node
	storage.ci = node
	var cam: Camera2D = g.camera
	var vs: Vector2 = g.view_world()
	view = Rect2(cam.position + cam.offset - vs / 2.0, vs).grow(80)
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	var tone: String = g.db.planets[wi].type
	var vw = g.vworld
	draw_development(w, wi)
	draw_megastructures(wi)
	g.colonies.draw(self, wi)
	g.endgame.draw(self, wi)
	g.claims.draw(self, wi)
	g.factions.draw(self, wi)
	g.trade.draw(self, wi)
	draw_station(w)
	for b in w.structures:
		if visible(b.p, 80) and not (vw and vw.has_struct(b)):
			draw_structure(b, wi)
	occ_on = g.tilt > 0.01
	if occ_on:
		occ_c = g.planet_view.centre()
		occ_r = g.planet_view.radius
		occ_sy = g.tilt_sy()
	if not vw:
		for o in w.ore:
			if visible(o.p, 8) and not behind(o.p):
				draw_ore(o)
	# the rocks on screen, also handed to the voxel layer (vis_rocks) so it
	# does not test all of them again; the bounds test is inlined (this loop
	# sees every rock of the belt, a thousand or more, every frame)
	vis_rocks.clear()
	vis_frame = Engine.get_process_frames()
	var vx0 := view.position.x
	var vy0 := view.position.y
	var vx1 := view.end.x
	var vy1 := view.end.y
	for r in w.rocks:
		var rp: Vector2 = r.p
		var gr: float = float(r.size) * 1.3
		if rp.x < vx0 - gr or rp.y < vy0 - gr or rp.x >= vx1 + gr or rp.y >= vy1 + gr or behind(rp):
			continue
		vis_rocks.append(r)
		if vw:
			if float(r.hp) < float(r.max) * 0.999 or r.has("layers"):
				rock_bars(r)
		else:
			draw_rock(r, tone)
	for u in w.units:
		if float(u.get("transit", 0.0)) <= 0.0 and visible(u.p, 140) and not behind(u.p):
			if vw and vw.has_unit(u):
				# voxel units carry their hold on board; only the refuelling hose stays
				if str(g.db.unit(int(u.kind)).key) == "tanker" and g.fleet.R(u).get("hose", false):
					hose(u.p + Vector2.from_angle(float(u.angle)) * 15.0, g.S.player)
			else:
				draw_unit(u)
	draw_tractor()
	draw_grav_links()
	draw_intake(w)
	draw_transfer_links()
	draw_beams()
	draw_shots()
	g.combat_view.draw(self, wi)
	draw_player()
	draw_beacon()
	draw_rescue()
	draw_border()
	draw_effects()
	if g.tilt < 0.5:
		draw_foreground(vs)
		draw_near_rocks(vs)
	elif near_node:
		near_node.visible = false
	g.discoveries.draw(self, wi)
	g.universe.draw(self, wi)
	g.pilot.draw(self, wi)
	g.contraband.draw(self, wi)
	g.salvage.draw(self, wi)
	g.roles.draw(self, wi)
	if g.get("travel_events") != null:
		g.travel_events.draw(self, wi)
	g.explore.draw(self, wi)
	g.jobs.draw(self, wi)
	if g.get("marks") != null:
		g.marks.draw_world(self, wi)
	if g.get("landing") != null:
		g.landing.draw(self, wi)
	draw_labels(w, wi)
	if g.overlay:
		draw_overlay(w, wi)
	if g.waypoint != null:
		var wp: Vector2 = g.waypoint
		var s := 10.0 + sin(g.time * 5.0) * 2.0
		ci.draw_arc(wp, s / g.zoom * 0.6, 0, TAU, 16, Color("#ffe08a"), 2.0 / g.zoom)
		ci.draw_line(g.S.player, wp, Color(1, 0.88, 0.54, 0.25), 1.0 / g.zoom)

## Foreground dust between the camera and the ring plane: it slides past
## faster than the world, which sells the depth below it.
var motes: Array = []
func draw_foreground(vs: Vector2):
	if motes.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242
		for i in range(26):
			motes.append([Vector2(rng.randf() * 1600, rng.randf() * 1000), rng.randf()])
	var cam: Vector2 = g.camera.position
	var motion := 0.4 if g.settings.get("motion", false) else 1.0
	var tl := cam - vs / 2.0
	for m in motes:
		var depth := 1.35 + 0.4 * float(m[1])
		var sp := Vector2(fposmod(m[0].x - cam.x * depth * motion * g.zoom, 1600.0), fposmod(m[0].y - cam.y * depth * motion * g.zoom, 1000.0))
		var p: Vector2 = tl + Vector2(sp.x / 1600.0 * vs.x, sp.y / 1000.0 * vs.y)
		var sz: float = (2.0 + float(m[1]) * 3.0) / g.zoom
		ci.draw_circle(p, sz * 0.5, Color(0.75, 0.82, 0.95, 0.07 + 0.08 * float(m[1])), true, -1.0, true)

## Out-of-focus asteroids above the play plane, between camera and ring.
## They slide past faster than the world and scale up with their height,
## and fade out toward the middle of the screen so they never hide play.
var near_rocks: Array = []     # [radius fraction, angle, height, tex]
var near_planet := -1
var near_cache := {}           # planet -> near_rocks list, built by near_rock_jobs
const NEAR_ROCK_COUNT := 48

## The near rocks of a planet as small jobs (about 8 ms each to generate), so
## the loader can build them behind a loading screen or the jump tunnel instead
## of in one 400 ms frame on arrival.
func near_rock_jobs(wi: int) -> Array:
	if near_cache.has(wi):
		return []
	var p: Dictionary = g.db.planets[wi]
	var list: Array = []
	near_cache[wi] = list
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.seed) + 77
	var jobs: Array = []
	for k in range(NEAR_ROCK_COUNT):
		# [radius fraction, angle, height, texture, drawn size]
		var entry := [rng.randf(), rng.randf() * TAU, 0.45 + rng.randf() * 0.5, null, float(P.ROCK_SIZES[6 + k % 3] + 4)]
		list.append(entry)
		var shape := k % NEAR_SHAPES
		jobs.append(func():
			# HD lit rocks, shared by every planet; each is made once
			if near_tex.size() <= shape or near_tex[shape] == null:
				while near_tex.size() <= shape:
					near_tex.append(null)
				near_tex[shape] = SpaceSprites.rock(7300 + shape * 29, NEAR_PX, Color(0.55, 0.53, 0.52), Color(0.7, 0.7, 0.74), 0.0)
			entry[3] = near_tex[shape])
	return jobs

const SpaceSprites = preload("res://src/galaxy/space_sprites.gd")
const NEAR_SHAPES := 6
const NEAR_PX := 96
static var near_tex: Array = []
var near_node: Node2D        # draws the near rocks with smooth, mipmapped filtering
var near_vs := Vector2.ZERO

func draw_near_rocks(vs: Vector2):
	var wi := int(g.S.current)
	if near_planet != wi:
		near_planet = wi
		for j in near_rock_jobs(wi):
			# not prepared by the loader (tests, tools): build them now
			j.call()
		near_rocks = near_cache[wi]
	if near_node == null:
		near_node = Node2D.new()
		near_node.name = "NearRocks"
		near_node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		near_node.z_index = 20
		near_node.draw.connect(_draw_near_rocks)
		ci.add_child(near_node)
	near_node.visible = true
	near_vs = vs
	near_node.queue_redraw()

func _draw_near_rocks():
	var vs := near_vs
	var wi := int(g.S.current)
	if near_rocks.is_empty() or g.camera == null:
		return
	var rg: Dictionary = g.rocks.ring(wi)
	var cam: Vector2 = g.camera.position
	var motion := 0.4 if g.settings.get("motion", false) else 1.0
	var centre := cam
	var reach := vs.length() * 0.5
	for n in near_rocks:
		var d := lerpf(float(rg["in"]), float(rg.out), float(n[0]))
		var om := 18.0 * sqrt(1150.0 / d) / d
		var pr: Vector2 = rg.c + Vector2.from_angle(float(n[1]) + g.time * om) * d
		var k: float = float(n[2]) * motion
		var pos := cam + (pr - cam) * (1.0 + k)
		var tx: Texture2D = n[3]
		if tx == null:
			continue
		var sz: float = float(n[4]) * PX * (1.0 + k * 2.0)
		if not view.grow(sz * 0.5).has_point(pos):
			continue
		var off := clampf(((pos - centre).length() - reach * 0.35) / (reach * 0.55), 0.0, 1.0)
		if off <= 0.0:
			continue
		near_node.draw_set_transform(pos, float(n[1]) * 3.0 + g.time * 0.05, Vector2.ONE)
		near_node.draw_texture_rect(tx, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false, Color(0.1, 0.105, 0.14, 0.9 * off))
	near_node.draw_set_transform(Vector2.ZERO)

func flicker(seed_v: float) -> float:
	return 0.8 + 0.2 * sin(g.time * 37.0 + seed_v * 13.0) + 0.1 * sin(g.time * 91.0 + seed_v)

## Exhaust flames at every nozzle anchor; length follows actual thrust.
func flames(sp: Dictionary, pos: Vector2, angle: float, thrust: float, scale := 1.0, col := Color("#ffb347")):
	if thrust <= 0.02:
		return
	var back := Vector2.from_angle(angle + PI)
	var i := 0
	for a in sp.anchors.E:
		var base: Vector2 = pos + (a * PX).rotated(angle) + back * PX * 0.5
		var length := (3.0 + 9.0 * thrust) * PX * scale * flicker(i + pos.x * 0.01)
		ci.draw_line(base, base + back * length, Color(col, 0.55), PX * 1.6 * scale)
		ci.draw_line(base, base + back * length * 0.65, Color(1, 0.85, 0.4, 0.9), PX * scale)
		ci.draw_line(base, base + back * length * 0.3, Color(1, 1, 0.9, 1), PX * 0.6 * scale)
		i += 1

## Blinking navigation and industrial lights.
func lights(sp: Dictionary, pos: Vector2, angle: float, scale := 1.0):
	var i := 0
	for a in sp.anchors.l:
		var phase := fmod(g.time + i * 0.37 + pos.x * 0.001, 1.4)
		if phase < 0.18 or (g.settings.get("flash", true) == false and phase < 0.7):
			var p: Vector2 = pos + (a * PX * scale).rotated(angle)
			var col := Color("#ff5f5f") if a.y < 0 else Color("#6fff9f")
			ci.draw_circle(p, PX * 2.5 * scale, Color(col, 0.25))
			ci.draw_rect(Rect2(p - Vector2.ONE * PX * 0.5 * scale, Vector2.ONE * PX * scale), col.lightened(0.4))
		i += 1

## Glow cores pulse with activity (reactors, furnaces, crusher maws).
func glow(sp: Dictionary, pos: Vector2, angle: float, activity: float, col := Color("#ffd27a"), scale := 1.0):
	if activity <= 0.01:
		return
	var pulse := 0.6 + 0.4 * sin(g.time * 6.0)
	for a in sp.anchors.x:
		var p: Vector2 = pos + (a * PX * scale).rotated(angle)
		ci.draw_rect(Rect2(p - Vector2.ONE * PX * 0.5 * scale, Vector2.ONE * PX * scale), Color(col.lightened(0.3), activity * pulse))
	if not sp.anchors.x.is_empty():
		var c: Vector2 = pos + (sp.anchors.x[0] * PX * scale).rotated(angle)
		ci.draw_circle(c, 6.0 * scale * PX, Color(col, 0.12 * activity * pulse))

func draw_station(w: Dictionary):
	var sp := building_sprite("station")
	if not visible(Vector2.ZERO, 400) or g.base.hub_kind(int(w.get("planet", g.S.current))) == "none":
		return
	# visible expansion: modules connect to the hub with trusses
	var vox: bool = g.vworld != null and g.vworld.has_station()
	var r0 := 56.0 if vox else 34.0
	var r1 := 46.0 if vox else 22.0
	for b in w.structures:
		if not g.db.struct_by_key[b.key].has("field") and not vox:
			var d: Vector2 = b.p
			ci.draw_line(d.normalized() * r0, d - d.normalized() * r1, Color("#4d5d6e"), 5.0)
			ci.draw_line(d.normalized() * r0, d - d.normalized() * r1, Color("#7d8fa0"), 2.0)
	var hc: Vector2 = g.industry.HUB_CRUSHER
	if g.vworld and g.vworld.has_station():
		return  # the voxel hub, its modules, crusher and lamps are drawn by vworld
	ci.draw_line(Vector2(0, 20), hc - Vector2(0, 14), Color("#4d5d6e"), 6.0)
	ci.draw_line(Vector2(0, 20), hc - Vector2(0, 14), Color("#7d8fa0"), 2.0)
	var lvl := station_level(w)
	if lvl >= 1:
		for s in [-1.0, 1.0]:
			var sol := building_sprite("power")
			tex(sol.tex, Vector2(0, s * 62), 0.0, PX)
	tex(sp.tex, Vector2.ZERO, 0.0, PX * g.industry.HUB_SCALE)
	lights(sp, Vector2.ZERO, 0.0)
	glow(sp, Vector2.ZERO, 0.0, 1.0, Color("#9fe8ff"))
	if lvl >= 2:
		var ring := building_sprite("terminal")
		tex(ring.tex, Vector2(-76, 0), PI / 2, PX)
		tex(ring.tex, Vector2(76, 0), -PI / 2, PX)
	if lvl >= 3:
		var dep := building_sprite("depot")
		for k in range(4):
			tex(dep.tex, Vector2.from_angle(PI / 4 + k * PI / 2) * 70.0, 0.0, PX * 0.75)
	if g.base.has_hub(int(w.get("planet", g.S.current))):
		draw_crusher(hc)
	# docking platform chase lights
	for k in range(12):
		var on := int(g.time * 8.0) % 12 == k
		var p := Vector2.from_angle(k * TAU / 12.0) * 46.0
		ci.draw_rect(Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3)), Color("#ffe08a") if on else Color("#3a4a5a"))

func station_level(w: Dictionary) -> int:
	var ups := 0
	for k in g.S.upgrades:
		ups += int(g.S.upgrades[k])
	var n: int = w.structures.size() + ups / 8 + g.progress.units_total() / 25
	return mini(3, n / 3)

func draw_structure(b: Dictionary, wi: int):
	var sp := building_sprite(b.key)
	var working := str(b.get("status", "")) in ["working", "researching"]
	if g.db.struct_by_key[b.key].has("dropoff"):
		var cp: Vector2 = g.industry.crusher_pos(b.p)
		ci.draw_line(b.p, cp, Color("#4d5d6e"), 5.0)
		ci.draw_line(b.p, cp, Color("#7d8fa0"), 2.0)
		draw_crusher(cp)
	tex(sp.tex, b.p, 0.0, PX)
	lights(sp, b.p, 0.0)
	glow(sp, b.p, 0.0, 1.0 if working else 0.15, Color(g.db.struct_by_key[b.key].color))
	if working and b.key in ["refinery", "factory"] and randf() < 0.2:
		g.part(b.p + Vector2(randf_range(-20, 20), -sp.h), Vector2(randf_range(-6, 6), -25), 1.2, Color(0.6, 0.6, 0.65, 0.5), 3.0)

## Loose ore nuggets: small hand-shaped pixel sprites per mineral category.
var ore_tex := {}
const NUGGETS := [
	[".##.", "####", "###.", ".#.."],
	[".###.", "#####", "#####", ".####", "..#.."],
	["..##...", ".#####.", "#######", "######.", ".#####.", "..##..."],
]
const CRYSTAL := [
	["..#.", ".##.", "###.", ".#.."],
	["..#..", ".###.", "#####", ".###.", "..#.."],
	["...#...", "..###..", ".#####.", "#######", ".#####.", "..###..", "...#..."],
]

func ore_sprite(t: int, sc: int) -> Texture2D:
	var key := t * 4 + sc
	if ore_tex.has(key):
		return ore_tex[key]
	var res: Dictionary = g.db.res(t)
	var col := Color(res.color)
	var cat := str(res.get("cat", "metal"))
	var rows: Array = CRYSTAL[sc] if cat in ["crystal", "exotic", "radioactive"] else NUGGETS[sc]
	var n: int = rows.size()
	var img := Image.create(n + 2, n + 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(n):
		var row: String = rows[y]
		for x in range(row.length()):
			if row[x] == "#":
				# top-left lighting, shared with every other sprite
				var shade := 0.25 - (float(x) + float(y)) / float(2 * n) * 0.6
				var c := col.lightened(shade) if shade > 0 else col.darkened(-shade)
				if cat == "ice":
					c = c.lerp(Color("#e6f6ff"), 0.25)
				img.set_pixel(x + 1, y + 1, c)
	# one-pixel dark outline like the ships and rocks
	var out := img.duplicate()
	for y in range(n + 2):
		for x in range(n + 2):
			if img.get_pixel(x, y).a > 0:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < n + 2 and q.y < n + 2 and img.get_pixel(q.x, q.y).a > 0:
					out.set_pixel(x, y, Color(0.04, 0.05, 0.08, 0.9))
					break
	# specular glint
	out.set_pixel(2, 2 if n > 4 else 1, col.lightened(0.75))
	var tx := ImageTexture.create_from_image(out)
	ore_tex[key] = tx
	return tx

func draw_ore(o: Dictionary):
	var t := int(o.type)
	var n := int(o.n)
	var sc := 0 if n < 3 else (1 if n < 8 else 2)
	var p: Vector2 = o.p.round()
	var r: int = g.db.rarity(t)
	if r >= 3:
		ci.draw_circle(p, 6.0 + sc * 2.0, Color(g.res_color(t), 0.16 + 0.1 * sin(g.time * 5.0 + p.x)))
	var spin := fposmod(p.x * 0.37 + p.y * 0.21, 4.0)
	tex(ore_sprite(t, sc), p, floorf(spin) * PI / 2.0, PX)

func draw_rock(r: Dictionary, tone: String):
	var t := rock_texture(r, tone)
	var tx: Texture2D = t[0]
	var sc: int = t[1]
	# every rock is drawn at the shared pixel density; size classes are fine
	# enough that the sprite stays within ~12% of the collision radius
	var scale := PX
	var frac := clampf(float(r.hp) / maxf(1.0, float(r.max)), 0.0, 1.0)
	var pos: Vector2 = r.p
	if frac < 0.25 and not g.settings.get("motion", false):
		pos += Vector2(randf_range(-1.2, 1.2), randf_range(-1.2, 1.2)) * (1.0 - frac * 4.0) * 1.5
	var hit := float(r.get("hit", 0.0))
	var mod := Color.WHITE
	if hit > 0:
		r.hit = hit - 0.016
		mod = Color(1.35, 1.3, 1.25)
	tex(tx, pos, float(r.spin), scale, mod)
	var stage := 0 if frac > 0.75 else (1 if frac > 0.5 else (2 if frac > 0.25 else 3))
	if stage > 0:
		var c := cracks(int(r.get("shape", 0)), sc, stage)
		tex(c[0], pos, float(r.spin), scale)
		var vein: Color = g.res_color(int(r.type)).lightened(0.25)
		vein.a = 0.7 + 0.3 * sin(g.time * 4.0 + float(r.id))
		tex(c[1], pos, float(r.spin), scale, vein)
	rock_bars(r)

## Formation rings and integrity bars (shared by the classic and voxel looks).
func rock_bars(r: Dictionary):
	var frac := clampf(float(r.hp) / maxf(1.0, float(r.max)), 0.0, 1.0)
	if r.has("layers"):
		# formation: layer ring and integrity bar
		var total_layers = 1 + r.layers.size()
		ci.draw_arc(r.p, float(r.size) + 8.0, 0, TAU, 48, Color(g.res_color(int(r.type)), 0.25), 2.0)
		var wbar := float(r.size) * 1.6
		var y := float(r.size) + 14.0
		ci.draw_rect(Rect2(r.p + Vector2(-wbar / 2, y), Vector2(wbar, 5)), Color("#16202c"))
		ci.draw_rect(Rect2(r.p + Vector2(-wbar / 2, y), Vector2(wbar * frac, 5)), g.res_color(int(r.type)))
		for k in range(total_layers):
			ci.draw_rect(Rect2(r.p + Vector2(-wbar / 2 + k * 8, y + 7), Vector2(6, 3)), g.res_color(int(r.layers[k - 1].type) if k > 0 else int(r.type)))
	elif frac < 1.0:
		var wbar2 := float(r.size) * 1.4
		ci.draw_rect(Rect2(r.p + Vector2(-wbar2 / 2, float(r.size) + 5), Vector2(wbar2, 3)), Color("#16202c"))
		ci.draw_rect(Rect2(r.p + Vector2(-wbar2 / 2, float(r.size) + 5), Vector2(wbar2 * frac, 3)), g.res_color(int(r.type)))

func draw_unit(u: Dictionary):
	var sp := unit_sprite(int(u.kind))
	var R: Dictionary = g.fleet.R(u)
	var spec: Dictionary = g.db.unit(int(u.kind))
	var pos: Vector2 = u.p
	var ang := float(u.angle)
	var cap: int = g.fleet.capacity(u)
	if str(spec.key) == "tanker":
		# its own fuel tank, towed, with the level showing what it has left
		storage.draw(R, ["tank", 1, 0, 0], pos, ang, sp.w * PX * 0.5, [], 1, int(u.uid))
		if R.get("hose", false):
			hose(pos + Vector2.from_angle(ang) * sp.w * PX * 0.5, g.S.player)
	if cap > 0:
		if str(spec.key) == "refinery":
			# a refinery ship processes ore as it scoops, so its tank shows
			# throughput: it fills as ore goes in and drains as it refines
			var hauled := float(u.get("hauled", 0.0))
			var last := float(R.get("last_hauled", hauled))
			R.last_hauled = hauled
			R.lvl = clampf(float(R.get("lvl", 0.0)) + (hauled - last) / cap * 4.0 - 0.0015, 0.0, 1.0)
		storage.draw(R, storage.unit_style(str(spec.key), cap), pos, ang, sp.w * PX * 0.5, u.cargo, cap, int(u.uid))
	flames(sp, pos, ang, float(R.th))
	tex(sp.tex, pos, ang, PX)
	lights(sp, pos, ang)
	var active := 1.0 if int(u.get("tid", -1)) >= 0 or u.state in ["attached", "anchored"] else 0.2
	glow(sp, pos, ang, active, Color(spec.color))
	match str(spec.key):
		"robot", "deeprobot", "titan":
			# articulated drilling arms move only while attached
			if u.state == "attached":
				var arm := float(R.arm)
				for k in [-1.0, 1.0]:
					var root := pos + Vector2.from_angle(ang + k * 0.9) * 5.0
					var tip := root + Vector2.from_angle(ang + k * (0.4 + 0.3 * sin(arm + k))) * 9.0
					ci.draw_line(root, tip, Color("#7d7265"), 2.0)
					ci.draw_rect(Rect2(tip - Vector2.ONE, Vector2(2, 2)), Color("#ffd27a"))
		"crusher":
			var spin = g.time * (8.0 if active > 0.5 else 1.0) + float(R.arm) * 10.0
			R.arm = maxf(0.0, float(R.arm) - 0.02)
			var mouth: Vector2 = pos + Vector2.from_angle(ang) * 26.0
			for k in range(4):
				var d := Vector2.from_angle(spin + k * PI / 2) * 6.0
				ci.draw_line(mouth - d, mouth + d, Color("#4d463e"), 2.0)
		"carrier":
			# hangar doors open while its wing is out
			for a in sp.anchors.d:
				var p: Vector2 = pos + (a * PX).rotated(ang)
				ci.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color("#ffe08a") if active > 0.5 and fmod(g.time, 1.0) < 0.6 else Color("#1b1f27"))
		"excavator":
			var swing := sin(g.time * (2.0 if active > 0.5 else 0.3)) * 0.35
			var base: Vector2 = pos + Vector2.from_angle(ang) * 30.0
			var elbow := base + Vector2.from_angle(ang + swing) * 40.0
			var tip := elbow + Vector2.from_angle(ang - swing * 1.5) * 30.0
			ci.draw_line(base, elbow, Color("#7d7265"), 5.0)
			ci.draw_line(elbow, tip, Color("#9c8f7d"), 4.0)
			ci.draw_circle(tip, 5.0, Color("#4d463e"))
		"platform":
			var arm2 := float(R.arm)
			for k in range(4):
				var d2 := Vector2.from_angle(arm2 + k * PI / 2)
				ci.draw_line(pos + d2 * 30.0, pos + d2 * 60.0, Color("#7d8a99"), 6.0)
				ci.draw_rect(Rect2(pos + d2 * 60.0 - Vector2(4, 4), Vector2(8, 8)), Color("#b8f0ff"))
		"collector", "shuttle", "freighter", "hauler":
			if float(R.door) > 0.0:
				R.door = maxf(0.0, float(R.door) - 0.03)
				var back: Vector2 = pos - Vector2.from_angle(ang) * sp.w * 0.5
				ci.draw_rect(Rect2(back - Vector2(2, 3), Vector2(4, 6)), Color(0.6, 0.9, 1.0, float(R.door) * 0.6))
	if u.get("companion", false):
		ci.draw_arc(pos, sp.w * 1.2, 0, TAU, 12, Color(0.5, 1, 0.8, 0.25), 1.0)

## Equipment overlays: installed parts appear on the hull.
func ship_parts(h: Dictionary, sp: Dictionary) -> Array:
	var eq: Dictionary = g.S.equipment
	var out: Array = []
	var w: float = sp.w
	var hh: float = sp.h
	var accent := Color(h.color)
	# cargo holds are towed behind the ship (see storage.gd), not hull pods
	var engine := int(eq.engine)
	if engine >= 1:
		out.append(["nacelle", Vector2(-w * 0.45, -hh * 0.32), accent])
		out.append(["nacelle", Vector2(-w * 0.45, hh * 0.32), accent])
	if engine in [2, 4, 6]:
		out.append(["nacelle", Vector2(-w * 0.5, 0), accent])
	if int(eq.cooling) >= 1:
		out.append(["radiator", Vector2(-w * 0.05, -hh * 0.5 - 2), Color("#d06a4a")])
		out.append(["radiator", Vector2(-w * 0.05, hh * 0.5 + 2), Color("#d06a4a")])
	if int(eq.scanner) >= 1:
		out.append(["dish" if int(eq.scanner) >= 2 else "antenna", Vector2(w * 0.05, -hh * 0.5 - 2), accent])
	if int(eq.bay) >= 1:
		out.append(["bay", Vector2(-w * 0.25, 0), accent])
	if int(eq.tractor) >= 2:
		out.append(["ring", Vector2(w * 0.42, 0), Color("#9fe8ff")])
	if g.db.eq("aux", int(eq.aux)).has("frost"):
		out.append(["jacket", Vector2(-w * 0.35, 0), accent])
	if int(h.mounts) >= 2 or int(eq.weapon) >= 1:
		var n := maxi(1, int(h.mounts) - 1)
		for k in range(n):
			var side := -1.0 if k % 2 == 0 else 1.0
			out.append(["turret", Vector2(w * (0.18 - 0.12 * (k / 2)), side * hh * 0.28), Color(g.ship.beam_color())])
	return out

func draw_player():
	if g.get("photo") != null and g.photo.hiding_self():
		return
	var h: Dictionary = g.db.hull(int(g.S.hull_id))
	var sp := hull_sprite(int(g.S.hull_id))
	var pos: Vector2 = g.S.player
	var ang := float(g.S.facing)
	var ship = g.ship
	var cap := int(ship.st.cap)
	if g.vworld and g.vworld.has_hull():
		# the voxel hull carries its hold inside (towed pods are classic art)
		draw_player_fx(sp, pos, ang)
		return
	storage.draw(player_rt, storage.player_style(cap), pos, ang, sp.w * PX * 0.5, g.S.cargo, cap, 1)
	flames(sp, pos, ang, float(ship.thrust_vis), 1.0, Color("#7fd8ff") if ship.boost else Color("#ffb347"))
	# RCS puffs from directional thrusters
	var lat: Vector2 = ship.lateral_vis
	if lat.length() > 0.15 or absf(float(ship.turn_vis)) > 0.2:
		var side := -signf(lat.y) if absf(lat.y) > 0.1 else signf(float(ship.turn_vis))
		for fx in [0.3, -0.3]:
			var p: Vector2 = pos + Vector2(sp.w * fx * PX, side * sp.h * 0.5 * PX).rotated(ang)
			var d: Vector2 = Vector2(0, side).rotated(ang)
			ci.draw_line(p, p + d * (4.0 + randf() * 3.0), Color(0.85, 0.95, 1.0, 0.7), 2.0)
	for pt in ship_parts(h, sp):
		var ps := part_sprite(pt[0], pt[2])
		tex(ps.tex, pos + (pt[1] * PX).rotated(ang), ang, PX)
	tex(sp.tex, pos, ang, PX)
	lights(sp, pos, ang)
	glow(sp, pos, ang, 1.0 if ship.firing else 0.3, Color(h.color))
	draw_player_fx(sp, pos, ang)

## Door, charge and overheat effects drawn over either look of the player ship.
func draw_player_fx(sp: Dictionary, pos: Vector2, ang: float):
	var ship = g.ship
	# cargo door slides open while the tractor delivers ore
	if float(ship.door) > 0.05:
		var back: Vector2 = pos + Vector2(-sp.w * 0.3 * PX, 0).rotated(ang)
		var open := float(ship.door) * 5.0
		ci.draw_line(back + Vector2(0, -open).rotated(ang), back + Vector2(0, open).rotated(ang), Color(0.6, 0.9, 1.0, 0.8), 3.0)
	# weapon charge-up glow at the muzzles
	if ship.firing and float(ship.fire_time) < 0.4 or ship.charge_cd > 0.6:
		for i in range(maxi(1, int(ship.st.mounts))):
			var m: Vector2 = ship.muzzle_world(i)
			var c := clampf(float(ship.fire_time) / 0.25, 0.0, 1.0)
			ci.draw_circle(m, 2.0 + 5.0 * c, Color(ship.beam_color(), 0.35 + 0.4 * c))
	if ship.overheated:
		ci.draw_arc(pos, sp.w * 1.3, 0, TAU, 20, Color(1.0, 0.45, 0.2, 0.3 + 0.2 * sin(g.time * 10)), 2.0)
	if not ship.transfer_to.is_empty():
		g.add_transfer(pos, ship.transfer_to.p)

## Fuel hose from a refuelling drone to the ship, with fuel pulses flowing.
func hose(a: Vector2, b: Vector2):
	var mid := (a + b) * 0.5 + (b - a).orthogonal().normalized() * 6.0 * sin(g.time * 3.0)
	ci.draw_polyline(PackedVector2Array([a, mid, b]), Color("#3d4a3a"), 3.0)
	ci.draw_polyline(PackedVector2Array([a, mid, b]), Color("#6f8f5f"), 1.0)
	for k in range(3):
		var t := fmod(g.time * 1.5 + k / 3.0, 1.0)
		var p := (a.lerp(mid, t)).lerp(mid.lerp(b, t), t)
		ci.draw_rect(Rect2(p.floor() - Vector2(1, 1), Vector2(3, 3)), Color("#9be37a"))

## Zoomed out, the station is a speck at the front of the ring: a pulsing
## beacon (constant size on screen) marks it.
func draw_beacon():
	var k := clampf((0.35 - float(g.zoom)) / 0.2, 0.0, 1.0)
	if k <= 0.0:
		return
	var z := float(g.zoom)
	var pulse := fmod(g.time * 0.8, 1.0)
	var col := Color("#59d6c3")
	ci.draw_arc(Vector2.ZERO, (12.0 + 30.0 * pulse) / z, 0, TAU, 32, Color(col, (1.0 - pulse) * 0.8 * k), 2.0 / z)
	ci.draw_arc(Vector2.ZERO, 10.0 / z, 0, TAU, 24, Color(col, 0.9 * k), 2.0 / z)
	ci.draw_circle(Vector2.ZERO, 4.0 / z, Color(1, 1, 1, 0.9 * k))
	# a thin mast of light so the base reads above the ring dust
	ci.draw_line(Vector2.ZERO, Vector2(0, -40.0 / z), Color(col, 0.5 * k), 2.0 / z)

## Rescue tug: flies out from the station, latches on with a tow cable and
## hauls the ship home.
func draw_rescue():
	var rs: Dictionary = g.fuel.rescue
	if rs.is_empty():
		return
	var sp: Dictionary = tug_sprite()
	var pl: Vector2 = g.S.player
	var tp: Vector2 = rs.p
	var ang := (Vector2.ZERO - tp).angle() if rs.phase == "tow" else (pl - tp).angle()
	if rs.phase == "tow":
		var hook: Vector2 = tp - Vector2.from_angle(ang) * float(sp.w) * PX * 0.5
		ci.draw_line(hook, pl, Color("#2b2f36"), 3.0)
		ci.draw_line(hook, pl, Color("#c9b98a"), 1.0)
	if not rescue_voxel():
		# classic graphics only: the voxel layer draws the tanker itself
		flames(sp, tp, ang, 1.0)
		tex(sp.tex, tp, ang, PX)
		lights(sp, tp, ang)
	# hazard beacon
	if fmod(g.time, 0.6) < 0.3:
		ci.draw_circle(tp, 3.0, Color("#ffb347"))
		ci.draw_circle(tp, 9.0, Color(1.0, 0.7, 0.3, 0.15))

const RESCUE_MODEL := "vx_unit_tanker"

func rescue_voxel() -> bool:
	return g.vworld != null and g.vworld.layer.has_sprite(RESCUE_MODEL)

## Facing of the rescue tanker: toward you, then toward the station on the tow.
func rescue_angle(rs: Dictionary) -> float:
	var tp: Vector2 = rs.p
	return (Vector2.ZERO - tp).angle() if rs.phase == "tow" else (Vector2(g.S.player) - tp).angle()

## Voxel pass: the rescue tanker as an HD voxel ship with lit engines.
func draw_rescue_voxel(v):
	var rs: Dictionary = g.fuel.rescue
	if rs.is_empty() or not v.has_sprite(RESCUE_MODEL):
		return
	var tp: Vector2 = rs.p
	if not visible(tp, 80.0):
		return
	var a := rescue_angle(rs)
	v.put(RESCUE_MODEL, tp, a)
	for e in v.anchor(RESCUE_MODEL, "engine", tp, a):
		v.add_light(e - Vector2.from_angle(a) * 6.0, 5.0, 40.0, Color(1.0, 0.7, 0.3), 0.9)
	v.add_light(tp, 10.0, 30.0, Color(1.0, 0.7, 0.3), 0.4)

func tug_sprite() -> Dictionary:
	if not spr.has("tug"):
		spr["tug"] = S.build(S.SHIPS["tug"], Color("#a49a86"), Color("#ffb347"))
	return spr["tug"]

## The flight-control border is invisible until the ship pushes against
## it: then a short arc of field nodes shimmers around the contact point.
func draw_border():
	var hit: float = g.ship.border_hit
	if hit <= 0.01:
		return
	var R: float = g.ship.border()
	var bc: Vector2 = g.ship.border_centre()
	var a0: float = (g.S.player - bc).angle()
	var n := 15
	for k in range(n):
		var t := float(k - n / 2) / float(n / 2)
		var a := a0 + t * 0.12
		var fade := (1.0 - absf(t)) * hit
		var p := (bc + Vector2.from_angle(a) * R).floor()
		var flick := 0.6 + 0.4 * sin(g.time * 12.0 + k)
		ci.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(0.55, 0.85, 1.0, 0.7 * fade * flick))
		if k < n - 1:
			var q := (bc + Vector2.from_angle(a0 + float(k + 1 - n / 2) / float(n / 2) * 0.12) * R).floor()
			ci.draw_line(p, q, Color(0.55, 0.85, 1.0, 0.35 * fade), 1.0)

func draw_tractor():
	var ship = g.ship
	var pos: Vector2 = g.S.player
	var i := 0
	for o in ship.pulled:
		if int(o.get("n", 0)) <= 0:
			continue
		grav_beam(pos, o.p, i * 1.7, 1.0)
		i += 1
	if not ship.pulled.is_empty():
		ci.draw_arc(pos, float(ship.st.reach), 0, TAU, 48, Color(GRAV, 0.08), 1.0)

## Gravity beam from emitter `a` to a held object at `b`: a rippling graviton
## stream with pressure rings travelling back toward the emitter.
const GRAV := Color("#b58cff")
func grav_beam(a: Vector2, b: Vector2, seed_v: float, strength := 1.0):
	var d := b - a
	var L := d.length()
	if L < 3.0:
		return
	var nrm := d.orthogonal() / L
	var n := clampi(int(L / 6.0), 4, 28)
	var pts := PackedVector2Array()
	for k in range(n + 1):
		var f := float(k) / n
		var wob := sin(f * 11.0 - g.time * 16.0 + seed_v) * 2.5 * sin(f * PI) * strength
		pts.append((a + d * f + nrm * wob).round())
	ci.draw_polyline(pts, Color(GRAV, 0.18 * strength + 0.06), 5.0)
	ci.draw_polyline(pts, Color(GRAV.lightened(0.55), 0.8 * strength), 1.0)
	for k in range(3):
		var f := 1.0 - fmod(g.time * 1.8 + k / 3.0 + seed_v * 0.37, 1.0)
		var r := 1.5 + 3.5 * f
		var a_ring := (1.0 - absf(f - 0.5) * 1.6) * 0.7 * strength
		ci.draw_arc((a + d * f).round(), r, 0, TAU, 10, Color(GRAV.lightened(0.3), a_ring), 1.0)
	# grip at the held end
	ci.draw_arc(b.round(), 5.0 + sin(g.time * 12.0 + seed_v), 0, TAU, 12, Color(GRAV, 0.45 * strength), 1.0)

## Vehicles reeling in loose ore.
func draw_grav_links():
	var i := 0
	for l in g.grav_links:
		var o: Dictionary = l[1]
		if int(o.get("n", 0)) > 0 and visible(o.p, 40):
			grav_beam(l[0], o.p, i * 2.3, 0.7)
		i += 1

## Ore crusher: authored body plus procedurally animated meshing rollers,
## shake while crushing, and chasing hazard lights on the output chute.
func draw_crusher(c: Vector2):
	if not visible(c, 60) or (g.vworld and g.vworld.layer.has_sprite("vx_crusher")):
		return
	var kick := float(g.industry.crusher_kick.get(c, 0.0))
	var busy := kick > 0.0
	var off := Vector2(signf(sin(g.time * 70.0)), 0.0) if busy else Vector2.ZERO
	var sp := building_sprite("crusher")
	var o := c + off
	tex(sp.tex, o, 0.0, PX)
	var spin: float = g.time * (10.0 if busy else 1.2)
	gear(o + Vector2(-5, -4), spin)
	gear(o + Vector2(5, -4), -spin + 0.5)
	for k in range(8):
		var on := (k + int(g.time * (14.0 if busy else 3.0))) % 4 < 2
		px_rect(o + Vector2((8 + k - 11.5) * PX, 16), Color("#f2c84b") if on else Color("#2a2c33"))
	var pulse := 0.25 + 0.2 * sin(g.time * 6.0)
	for e in [Vector2(-19, -16), Vector2(19, -16)]:
		ci.draw_circle(o + e, 4.0, Color(GRAV, pulse))

func gear(cw: Vector2, a: float):
	var dark := Color("#4d463e")
	var mid := Color("#7d7265")
	var lit := Color("#c8baa4")
	for y in range(-1, 2):
		for x in range(-1, 2):
			px_rect(cw + Vector2(x, y) * PX, mid if (x + y) % 2 == 0 else dark)
	for k in range(6):
		var d := (Vector2.from_angle(a + k * TAU / 6.0) * 2.4).round()
		px_rect(cw + d * PX, lit if k % 2 == 0 else mid)
	px_rect(cw, Color("#20242c"))

func px_rect(center: Vector2, col: Color):
	ci.draw_rect(Rect2((center - Vector2.ONE * PX / 2.0).round(), Vector2.ONE * PX), col)

## Delivered ore on its way into the crushers. With the voxel grinder the
## chunks are voxel nuggets (voxel_world.gd); only the gravity beams are drawn
## here, from the grinder's mast tops to the lifted chunks.
func draw_intake(w: Dictionary):
	var vw = g.vworld
	if vw and vw.has_grinder():
		for c in w.get("intake", []):
			if int(c.s) == 0 and float(c.age) > 0.0 and visible(c.p, 60):
				var em: Array = vw.grind_emitters(c.to)
				if em.is_empty():
					continue
				var at: Vector2 = vw.intake_screen(c)
				var e: Vector2 = em[0]
				for x in em:
					if x.distance_squared_to(at) < e.distance_squared_to(at):
						e = x
				grav_beam(e, at, float(c.seed))
		return
	var i := 0
	for c in w.get("intake", []):
		var p: Vector2 = c.p
		var to: Vector2 = c.to
		i += 1
		if not visible(p, 60):
			continue
		var t := int(c.t)
		var n := int(c.n)
		var sc := 0 if n < 3 else (1 if n < 8 else 2)
		var st := int(c.s)
		if st == 0:
			if float(c.age) > 0.0:
				var e := to + Vector2(-19.0 if p.x < to.x else 19.0, -16.0)
				grav_beam(e, p, float(c.seed))
			tex(ore_sprite(t, sc), p.round(), floorf(fposmod(float(c.age) * 3.0 + float(c.seed), 4.0)) * PI / 2.0, PX)
		elif st == 1:
			tex(ore_sprite(t, mini(sc, 1)), p.round(), 0.0, PX)
		elif int(g.time * 20.0 + i) % 2 == 0:
			tex(ore_sprite(t, 0), (p + Vector2(randf_range(-2, 2), 0)).round(), 0.0, PX)

func draw_transfer_links():
	for t in g.transfers:
		var a: Vector2 = t[0]
		var b: Vector2 = t[1]
		ci.draw_line(a, b, Color(1, 0.88, 0.54, 0.35), 1.5)
		for k in range(3):
			var f := fmod(g.time * 2.0 + k / 3.0, 1.0)
			ci.draw_rect(Rect2(a.lerp(b, f) - Vector2(1.5, 1.5), Vector2(3, 3)), Color("#ffe08a"))

## Voxel hulls are solid: beams leave the emitter at hull height, not the
## ground plane, so lift the start by the camera's height projection. The
## player's beams leave the voxel laser head's barrel, a little higher.
func beam_lift(own := false) -> Vector2:
	if not g.vworld:
		return Vector2.ZERO
	var h := 10.0
	if own and g.mfx != null and g.mfx.active():
		h = g.mfx.lift()
	return Vector2(0, -h * g.vworld.layer.view_tan)

func draw_beams():
	for b in g.beams:
		var own: bool = b.size() > 5 and b[5]
		var a: Vector2 = b[0] + beam_lift(own)
		var e: Vector2 = b[1]
		var col: Color = b[2]
		var w: float = b[3]
		var kind: String = b[4]
		if own and kind in ["beam", "lance", "plasma", "pierce", "graviton"] or (own and kind == "wide" and col.a > 0.5):
			if g.mfx != null and g.mfx.beams3d():
				beam_glow(a, e, col, w, kind)   # the cubes themselves are in the voxel layer
			else:
				voxel_beam(a, e, col, w, kind)
			continue
		if kind == "chain":
			var pts := PackedVector2Array([a])
			var n := 5
			for k in range(1, n):
				var p := a.lerp(e, float(k) / n) + (e - a).orthogonal().normalized() * randf_range(-6, 6)
				pts.append(p)
			pts.append(e)
			ci.draw_polyline(pts, Color(col, 0.35), w * 2.5)
			ci.draw_polyline(pts, col.lightened(0.4), maxf(1.0, w * 0.7))
		elif kind == "graviton":
			ci.draw_line(a, e, Color(col, 0.25), w * 2.0)
			for k in range(4):
				var f := fmod(g.time * 1.5 + k * 0.25, 1.0)
				ci.draw_arc(a.lerp(e, f), 4.0 + f * 8.0, 0, TAU, 12, Color(col, 0.6 * (1.0 - f)), 1.5)
		else:
			var jitter := (e - a).orthogonal().normalized() * sin(g.time * 50.0) * w * 0.15
			ci.draw_line(a, e + jitter, Color(col, 0.22), w * 2.6)
			ci.draw_line(a, e + jitter, Color(col, 0.85), w)
			ci.draw_line(a, e + jitter, Color(1, 1, 1, 0.9), maxf(1.0, w * 0.35))
		if kind != "wide" or col.a > 0.5:
			var flare := w * (1.6 + 0.6 * sin(g.time * 30.0))
			ci.draw_circle(e, flare, Color(col.lightened(0.5), 0.6))
			ci.draw_circle(e, flare * 0.45, Color(1, 1, 1, 0.9))
	if g.mfx != null:
		g.mfx.draw_gauge(ci)

## Over the voxel-cube beam: a thin hot core line (what makes it read as a
## laser) and a small flash at the bite; no loose sparks to clutter the view.
func beam_glow(a: Vector2, e: Vector2, col: Color, w: float, kind: String):
	var L := a.distance_to(e)
	var sp: float = g.mfx.spool
	if L < 2.0:
		return
	var end := a.lerp(e, minf(1.0, 0.25 + sp))
	# crisp laser core over the voxel bar: a hot coloured line and a white centre
	var cw := 1.6 if w <= 4.5 else 2.4
	ci.draw_line(a, end, Color(col.lightened(0.45), 0.9), cw)
	ci.draw_line(a, end, Color(1, 1, 1, 0.95), maxf(1.0, cw * 0.45))
	if sp < 0.99:
		return
	var fs := 2.0 + minf(w, 6.0) * 0.5
	ci.draw_rect(Rect2(e - Vector2(fs, fs) * 0.5, Vector2(fs, fs)), Color(1, 1, 1, 0.95))
	if kind == "graviton":
		for k in range(4):
			var f := fmod(g.time * 1.5 + k * 0.25, 1.0)
			ci.draw_arc(a.lerp(e, f), 4.0 + f * 8.0, 0, TAU, 12, Color(col, 0.6 * (1.0 - f)), 1.5)

## The player's mining beam, built from square blocks to match the voxel
## world: a stepped glow sheath, a hard bright core, energy blocks pouring
## down it toward the rock, a few loose sparks at its edge, and a cross-shaped
## voxel flare where it bites. Width and brightness ramp with the spool-up.
func voxel_beam(a: Vector2, e: Vector2, col: Color, w: float, kind: String):
	var L := a.distance_to(e)
	if L < 2.0:
		return
	var sp: float = g.mfx.spool if g.mfx != null else 1.0
	var t: float = g.time
	# quantised flicker: the width steps rather than wobbles
	var flick := 1.0 + 0.12 * float(int(t * 24.0) % 3 - 1)
	var cw := maxf(1.5, w * (0.35 + 0.65 * sp) * flick)
	if kind == "plasma":
		cw *= 1.2
	ci.draw_set_transform(a, (e - a).angle())
	# sheath: two stepped glow bands
	ci.draw_rect(Rect2(0, -cw * 1.9, L, cw * 3.8), Color(col, 0.10 * sp))
	ci.draw_rect(Rect2(0, -cw * 1.2, L, cw * 2.4), Color(col, 0.28 + 0.2 * sp))
	# core
	ci.draw_rect(Rect2(0, -cw * 0.5, L, cw), Color(col.lightened(0.25), 0.95))
	ci.draw_rect(Rect2(0, -cw * 0.2, L, cw * 0.4), Color(1, 1, 1, 0.95))
	# energy blocks flowing down the beam
	var gap := maxf(14.0, cw * 5.0)
	var speed := 520.0 + 300.0 * sp
	var off := fmod(t * speed, gap)
	var bs := cw * 1.7
	var x := off
	while x < L - bs:
		var fade := clampf(x / 20.0, 0.0, 1.0)
		ci.draw_rect(Rect2(x, -bs * 0.5, bs * 1.4, bs), Color(col.lightened(0.6), 0.55 * fade * sp))
		x += gap
	# loose sparks off the beam's edge (lance: rings of force instead)
	if kind == "lance":
		var ring := 30.0
		var ro := fmod(t * 260.0, ring)
		var rx := ro
		while rx < L:
			ci.draw_rect(Rect2(rx, -cw * 2.2, 2.0, cw * 4.4), Color(col, 0.45))
			rx += ring
	else:
		for k in range(int(L / 40.0) + 1):
			if randf() < 0.5 * sp:
				var px := randf() * L
				var py := randf_range(-cw * 2.2, cw * 2.2)
				var ps := randf_range(1.0, 2.0)
				ci.draw_rect(Rect2(px, py, ps, ps), Color(col.lightened(0.7), 0.8))
	# bite: a cross-shaped voxel flare that pulses in steps
	var pulse := 1.0 + 0.3 * float(int(t * 18.0) % 2)
	var fs := cw * 1.5 * pulse * (0.5 + 0.5 * sp)
	ci.draw_rect(Rect2(L - fs, -fs, fs * 2.0, fs * 2.0), Color(col.lightened(0.4), 0.45))
	ci.draw_rect(Rect2(L - fs * 0.55, -fs * 0.55, fs * 1.1, fs * 1.1), Color(1, 1, 1, 0.95))
	ci.draw_rect(Rect2(L - fs * 2.6, -cw * 0.35, fs * 5.2, cw * 0.7), Color(col.lightened(0.6), 0.7))
	ci.draw_rect(Rect2(L - cw * 0.35, -fs * 2.6, cw * 0.7, fs * 5.2), Color(col.lightened(0.6), 0.7))
	ci.draw_set_transform(Vector2.ZERO)
	# graviton keeps its pressure rings over the core
	if kind == "graviton":
		for k in range(4):
			var f := fmod(t * 1.5 + k * 0.25, 1.0)
			ci.draw_arc(a.lerp(e, f), 4.0 + f * 8.0, 0, TAU, 12, Color(col, 0.6 * (1.0 - f)), 1.5)

func draw_shots():
	for s in g.shots:
		var col: Color = s.col
		if s.has("stuck"):
			var blink := fmod(g.time * 8.0, 1.0) < 0.5
			ci.draw_circle(s.p, 4.0, Color("#ff5f5f") if blink else Color("#ffd27a"))
			ci.draw_arc(s.p, 8.0 + (0.8 - float(s.fuse)) * 20.0, 0, TAU, 12, Color(1, 0.8, 0.4, 0.4), 1.0)
		elif s.kind == "charge":
			ci.draw_circle(s.p, 3.5, col)
		else:
			var t: Dictionary = g.rocks.by_id(int(g.S.current), int(s.t))
			var dir = Vector2.RIGHT if t.is_empty() else (t.p - s.p).normalized()
			ci.draw_line(s.p - dir * 10.0, s.p, Color(col, 0.9), 2.5 if s.get("crit", false) else 1.5)

func draw_effects():
	for p in g.parts:
		var a := clampf(float(p.life) / float(p.max), 0.0, 1.0)
		var s := float(p.s)
		match int(p.get("k", 0)):
			1:  # spark: a short glowing streak along its velocity
				var tail: Vector2 = p.v * 0.035
				ci.draw_line(p.p - tail, p.p, Color(p.col, a * 0.35), s * 2.4)
				ci.draw_line(p.p - tail, p.p, Color(p.col.lightened(0.4), a), s)
			2:  # smoke: swells as it fades
				var r := s * (1.6 - a * 0.6)
				ci.draw_circle(p.p, r, Color(p.col, a * 0.22))
				ci.draw_circle(p.p, r * 0.6, Color(p.col, a * 0.18))
			3:  # ember: hot glowing dot
				ci.draw_circle(p.p, s * (0.6 + a * 0.6), Color(p.col, a * 0.3))
				ci.draw_circle(p.p, s * 0.35, Color(1, 1, 1, a * 0.85))
			_:
				ci.draw_rect(Rect2(p.p - Vector2(s, s) * 0.5, Vector2(s, s)), Color(p.col, a))
	for r in g.rings:
		var ra := clampf(float(r.life) * 2.0, 0.0, 1.0)
		if r.get("fill", false):
			var fa := clampf(float(r.life) / 0.28, 0.0, 1.0)
			ci.draw_circle(r.p, float(r.r), Color(r.col, fa * 0.45))
			ci.draw_circle(r.p, float(r.r) * 0.55, Color(1, 0.95, 0.8, fa * 0.8))
		else:
			ci.draw_arc(r.p, float(r.r), 0, TAU, 32, Color(r.col, ra * 0.35), 6.0)
			ci.draw_arc(r.p, float(r.r), 0, TAU, 32, Color(r.col, ra), 2.0)

var world_font: Font

## Font for text drawn in the world (sector tags, rock names, labels): a
## multichannel distance-field copy of the UI font, so it stays crisp at any
## zoom instead of being a scaled-up bitmap.
func font() -> Font:
	if world_font == null and g.ui and g.ui.font:
		var f: FontFile = g.ui.font.duplicate()
		f.multichannel_signed_distance_field = true
		f.msdf_pixel_range = 14
		f.msdf_size = 64
		world_font = f
	return world_font if world_font else ThemeDB.fallback_font

func label(p: Vector2, text: String, col: Color, size := 8):
	var f := font()
	var s := maxi(8, int(roundf(size / maxf(0.5, g.zoom))))
	ci.draw_string(f, p - Vector2(text.length() * s * 0.375, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, col)

func draw_labels(w: Dictionary, wi: int):
	var st: Dictionary = g.ship.st
	var labels := int(st.get("labels", 0))
	var magnetic: bool = g.db.planets[wi].env.has("magnetic") and not st.get("shielded", false)
	var blind: bool = g.settings.get("colorblind", false)
	if g.zoom >= 0.45:
		for r in w.rocks:
			if r.has("layers") and visible(r.p, 200):
				label(r.p + Vector2(0, -float(r.size) - 14), str(r.get("name", "Formation")).to_upper() + "  " + str(1 + r.layers.size()) + " layers", Color("#ffd27a"))
			if (labels > 0 or blind) and visible(r.p, 40) and g.S.player.distance_to(r.p) < float(st.get("scan", 300)):
				var txt: String = g.db.res(int(r.type)).name if labels > 0 else ""
				if blind:
					txt = CAT_GLYPH.get(str(g.db.res(int(r.type)).cat), "?") + " " + txt
				if labels >= 2:
					txt += " " + str(int(r.amount))
				if r.rare and labels >= 1:
					txt = "★ " + txt
				var off := Vector2(randf_range(-6, 6), randf_range(-3, 3)) if magnetic else Vector2.ZERO
				label(r.p + Vector2(0, -float(r.size) - 4) + off, txt, g.db.rarity_color(g.db.rarity(int(r.type))) if not magnetic else Color(0.7, 0.7, 0.9, 0.6))
		for b in w.structures:
			if visible(b.p, 60) and g.zoom >= 0.6:
				var ly := 30.0
				if g.vworld and g.vworld.has_struct(b):
					ly = g.vworld.layer.size_of(g.vworld.struct_name(b)).y * 0.5 + 8.0
				label(b.p + Vector2(0, ly), g.db.struct_by_key[b.key].name, Color(0.8, 0.9, 1.0, 0.7))
	for f in g.floats:
		label(f.p, f.text, Color(f.col, clampf(float(f.life), 0.0, 1.0)))
	draw_grinder_readouts(w)

## Ore grinder readout: a small HUD-style panel over each working grinder
## tallying what the last loads paid (credits, units kept as stock) and the
## chunks still queued, in the HUD's own font. It replaces the per-chunk
## floating numbers and fades a few seconds after the grinder goes quiet.
var hud_font: FontFile
func draw_grinder_readouts(w: Dictionary):
	var vw = g.vworld
	if not vw or not vw.has_grinder() or g.zoom < 0.6:
		return
	if hud_font == null:
		hud_font = load("res://assets/fonts/Rajdhani-Bold.ttf")
	var ind = g.industry
	for c in ind.grind_tally.keys():
		var ty: Dictionary = ind.grind_tally[c]
		var queued := 0
		for q in w.get("intake", []):
			if q.to == c:
				queued += 1
		var age: float = g.time - float(ty.t)
		if queued > 0:
			age = 0.0
		if age > 4.0:
			ind.grind_tally.erase(c)
			continue
		if not visible(c, 80):
			continue
		var a := clampf(1.0 - (age - 2.5) / 1.5, 0.0, 1.0)
		# panel hangs just below the grinder's front kerb, pointer up to it
		var anchor_p: Vector2 = c + Vector2(0, vw.layer.size_of("vx_crusher").y * 0.5 + 4.0)
		ci.draw_set_transform(anchor_p, 0.0, Vector2(1.0 / g.zoom, 1.0 / (g.zoom * g.tilt_sy())))
		var lines: Array = []
		if float(ty.cr) > 0.0:
			lines.append(["+" + g.fmt(float(ty.cr)) + " CR", Color("#ffd27a")])
		if int(ty.stock) > 0:
			lines.append(["+" + str(int(ty.stock)) + " to stock", Color("#9fe8ff")])
		if float(ty.get("xp", 0.0)) > 0.0:
			lines.append(["+" + str(int(ty.xp)) + " XP", Color("#7fe6ff")])
		var wpx := 168.0
		var hpx := 30.0 + 20.0 * lines.size() + (14.0 if queued > 0 else 4.0)
		var r := Rect2(Vector2(-wpx * 0.5, 10.0), Vector2(wpx, hpx))
		ci.draw_line(Vector2(0, 0), Vector2(0, 10), Color(0.25, 0.75, 0.85, 0.7 * a), 1.0)
		ci.draw_rect(r, Color(0.03, 0.07, 0.11, 0.85 * a))
		ci.draw_rect(r, Color(0.25, 0.75, 0.85, 0.7 * a), false, 1.0)
		ci.draw_rect(Rect2(r.position, Vector2(3, hpx)), Color(1.0, 0.55, 0.15, 0.9 * a))
		ci.draw_string(hud_font, r.position + Vector2(12, 20), "ORE GRINDER", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.62, 0.25, a))
		var busy := float(ind.crusher_kick.get(c, 0.0)) > 0.0
		ci.draw_string(hud_font, r.position + Vector2(wpx - 80, 20), "GRINDING" if busy else ("FEEDING" if queued > 0 else "DONE"),
			HORIZONTAL_ALIGNMENT_RIGHT, 70, 12, Color(0.3, 0.95, 0.85, 0.9 * a) if queued > 0 else Color(0.7, 0.8, 0.85, 0.7 * a))
		var y := 42.0
		for ln in lines:
			ci.draw_string(hud_font, r.position + Vector2(12, y), ln[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(ln[1], a))
			y += 20.0
		# queue pips: one per chunk still in the beams or the hopper
		for k in range(mini(queued, 16)):
			ci.draw_rect(Rect2(r.position + Vector2(12 + k * 9, hpx - 12), Vector2(6, 6)), Color(0.3, 0.95, 0.85, 0.85 * a))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

const CAT_GLYPH := {"mineral": "o", "metal": "#", "precious": "$", "crystal": "*", "ice": "~", "gas": "%", "exotic": "@", "radioactive": "!", "refined": "=", "component": "&"}

## Planetary transformation driven by clearance.
func draw_development(w: Dictionary, wi: int):
	var c: float = g.rocks.clearance(wi)
	var R := float(g.db.planets[wi].radius)
	if c >= 0.25:
		for k in range(8):
			var p := Vector2.from_angle((k + 0.5) * TAU / 8.0) * R * 1.05
			if visible(p, 20):
				ci.draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color("#5a6a7a"))
				if fmod(g.time + k * 0.2, 2.0) < 0.2:
					ci.draw_circle(p, 6.0, Color(1, 0.4, 0.4, 0.6))
	if c >= 0.5:
		var lanes := 4 if c < 0.75 else 8
		var ship := unit_sprite(3)
		for k in range(lanes):
			var end := Vector2.from_angle((k + 0.5) * TAU / 8.0) * R * 1.05
			var f := fmod(g.time * 0.03 + k * 0.37, 1.0)
			var out := k % 2 == 0
			var p := end * (f if out else 1.0 - f)
			if visible(Vector2.ZERO, R * 1.2):
				ci.draw_line(Vector2.ZERO, end, Color(0.6, 0.8, 1.0, 0.05), 2.0)
			if visible(p, 30):
				tex(ship.tex, p, end.angle() + (0.0 if out else PI), PX)
	if c >= 0.75:
		var hub := Vector2(R * 0.32, -R * 0.22)
		if visible(hub, 150):
			var tp := building_sprite("tradeport")
			tex(tp.tex, hub, 0.0, PX * 2.0)
			lights(tp, hub, 0.0, 2.0)
			label(hub + Vector2(0, 50), "COMMERCIAL HUB", Color("#ffd08a"))

func draw_megastructures(wi: int):
	if g.vworld and g.vworld.has_megas():
		return  # drawn in voxel by vworld
	for key in g.S.mega:
		var m: Dictionary = g.S.mega[key]
		if int(m.planet) != wi:
			continue
		var def: Dictionary = g.db.mega_by_key[key]
		var stages: int = def.stages.size()
		var done := int(m.stage)
		var frac := (done + float(m.progress) if m.funded else float(done)) / stages
		var pos := Vector2.ZERO
		match key:
			"orbital_shipyard": pos = Vector2(-560, 420)
			"refinery_complex": pos = Vector2(560, 420)
			"logistics_gate": pos = Vector2(0, -680)
			"industrial_ring": pos = Vector2(0, 640)
		if not visible(pos, 300):
			continue
		match key:
			"logistics_gate":
				var segs := 24
				for k in range(segs):
					var built := float(k) / segs < frac
					var a0 := k * TAU / segs
					ci.draw_arc(pos, 130.0, a0, a0 + TAU / segs * 0.85, 4, Color("#9fb3c8") if built else Color(0.5, 0.6, 0.7, 0.2), 10.0 if built else 2.0)
				if done >= stages:
					for k in range(6):
						var r := fmod(g.time * 40.0 + k * 20.0, 120.0)
						ci.draw_arc(pos, r, 0, TAU, 32, Color(0.6, 0.5, 1.0, 0.3 * (1.0 - r / 120.0)), 3.0)
			"industrial_ring":
				var sp := building_sprite("factory")
				for k in range(int(frac * 8.0 + 0.999)):
					tex(sp.tex, pos + Vector2((k - 3.5) * 52.0, 0), 0.0, PX)
				ci.draw_line(pos + Vector2(-210, 0), pos + Vector2(-210 + 420 * frac, 0), Color("#ffd27a"), 3.0)
			_:
				var sp2 := building_sprite("shipyard" if key == "orbital_shipyard" else "refinery")
				var parts := maxi(1, int(frac * 4.0 + 0.999))
				for k in range(4):
					var off := Vector2((k % 2 - 0.5) * 90.0, (k / 2 - 0.5) * 70.0)
					if k < parts:
						tex(sp2.tex, pos + off, 0.0, PX * 1.4, Color(1, 1, 1, 1.0 if k < done else 0.55))
						glow(sp2, pos + off, 0.0, 1.0 if k < done else 0.0, Color("#ffd27a"), 1.4)
					else:
						ci.draw_rect(Rect2(pos + off - Vector2(40, 28), Vector2(80, 56)), Color(0.6, 0.7, 0.8, 0.25), false, 1.0)
		label(pos + Vector2(0, -150 if key == "logistics_gate" else -80), def.name.to_upper() + "  " + str(done) + "/" + str(stages), Color("#ffd27a"))

## Logistics overlay: assignments, routes, structure status and sectors.
func draw_overlay(w: Dictionary, wi: int):
	var R := float(g.db.planets[wi].radius)
	for k in range(8):
		var a := k * TAU / 8.0
		ci.draw_line(Vector2.from_angle(a) * R * 0.45, Vector2.from_angle(a) * R * 1.02, Color(0.6, 0.8, 1.0, 0.12), 2.0)
	var counts := {}
	for r in w.rocks:
		var s: int = g.sector_of(r.p)
		counts[s] = int(counts.get(s, 0)) + int(r.amount)
	for k in range(8):
		var p := Vector2.from_angle((k + 0.5) * TAU / 8.0) * R * 0.98
		label(p, "S" + str(k + 1) + ": " + str(int(counts.get(k, 0))) + " ore", Color(0.7, 0.85, 1.0, 0.8), 16)
	for u in w.units:
		var role: String = g.fleet.role(u)
		var t: Dictionary = g.rocks.by_id(wi, int(u.get("tid", -1)))
		if not t.is_empty():
			ci.draw_line(u.p, t.p, Color(0.4, 1.0, 0.6, 0.35), 1.5)
		elif u.state == "return":
			ci.draw_line(u.p, g.fleet.dropoff(w, u.p).p, Color(1.0, 0.85, 0.4, 0.4), 1.5)
		elif role in ["collector", "transport"] and not g.fleet.R(u).ore.is_empty():
			ci.draw_line(u.p, g.fleet.R(u).ore.get("p", u.p), Color(0.5, 0.8, 1.0, 0.3), 1.0)
		var cap: int = g.fleet.capacity(u)
		if cap > 0:
			var f := float(g.total(u.cargo)) / cap
			ci.draw_rect(Rect2(u.p + Vector2(-8, 10), Vector2(16, 2)), Color("#16202c"))
			ci.draw_rect(Rect2(u.p + Vector2(-8, 10), Vector2(16 * f, 2)), Color("#ffe08a") if f < 0.9 else Color("#ff8a4a"))
	ci.draw_circle(Vector2.ZERO, 80.0, Color(1, 0.85, 0.4, 0.06))
	for b in w.structures:
		var col := Color("#7be07b") if str(b.get("status", "")) in ["working", "researching"] else Color("#ff8a4a")
		if g.db.struct_by_key[b.key].has("dropoff"):
			ci.draw_arc(b.p, 55.0, 0, TAU, 24, Color(1, 0.85, 0.4, 0.4), 1.5)
		if b.key in ["refinery", "factory", "lab"]:
			label(b.p + Vector2(0, -36), str(b.get("status", "idle")), col, 8)
	for o in w.ore:
		if visible(o.p, 4):
			ci.draw_circle(o.p, 5.0, Color(1, 0.6, 0.3, 0.25))
