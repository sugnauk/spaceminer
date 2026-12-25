extends RefCounted
## World rendering on top of the voxel layer (voxel_world.gd): beams, gravity
## links, bars, labels, overlays and effects. Ships, drones, rocks, ore and
## buildings are voxel models drawn by the voxel layer. Only objects inside
## the camera rectangle are drawn.

const P = preload("res://src/galaxy/planet_palettes.gd")
const Storage = preload("res://src/art/storage.gd")
const PX := 2.0

var g
var view := Rect2()
var ci                  # canvas item being drawn (the game node)

var storage

func _init(game):
	g = game
	storage = Storage.new(game)

# ------------------------------------------------------------ voxel anchors

## Where a fleet unit's weapon fires from: its voxel model's muzzle (or
## tractor / arm) anchor, else a little ahead of the hull.
func unit_muzzle(u: Dictionary) -> Vector2:
	var vw = g.vworld
	if vw != null:
		var nm: String = vw.unit_name(str(g.db.unit(int(u.kind)).key))
		for key in ["muzzle", "tractor", "arm"]:
			var a: Array = vw.layer.anchor(nm, key, u.p, float(u.angle))
			if not a.is_empty():
				return a[int(u.uid) % a.size()]
	return u.p + Vector2.from_angle(float(u.angle)) * 8.0

## Half the length of the player's hull in world units, for effects drawn
## around it.
func hull_half() -> float:
	var vw = g.vworld
	if vw != null and vw.has_hull():
		return float(vw.layer.size_of(vw.hull_name()).x) * float(vw.hull_scale()) * 0.5
	return 14.0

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
	if g.deep.inside():
		occ_on = false
		if near_node:
			near_node.visible = false
		g.deep.draw_world(self)
		return
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	var vw = g.vworld
	draw_development(w, wi)
	g.colonies.draw(self, wi)
	g.endgame.draw(self, wi)
	g.claims.draw(self, wi)
	g.factions.draw(self, wi)
	g.trade.draw(self, wi)
	occ_on = g.tilt > 0.01
	if occ_on:
		occ_c = g.planet_view.centre()
		occ_r = g.planet_view.radius
		occ_sy = g.tilt_sy()
	# the rocks on screen, also handed to the voxel layer (vis_rocks) so it
	# does not test all of them again. Close in they come from the belt's grid;
	# zoomed out this loop sees every rock, so the bounds test is inlined
	vis_rocks.clear()
	vis_frame = Engine.get_process_frames()
	var vx0 := view.position.x
	var vy0 := view.position.y
	var vx1 := view.end.x
	var vy1 := view.end.y
	var some = g.rocks.in_view(wi, view)
	for r in (some if some != null else w.rocks):
		var rp: Vector2 = r.p
		var gr: float = float(r.size) * 1.3
		if rp.x < vx0 - gr or rp.y < vy0 - gr or rp.x >= vx1 + gr or rp.y >= vy1 + gr or behind(rp):
			continue
		vis_rocks.append(r)
		if (float(r.hp) < float(r.max) * 0.999 or r.has("layers")) and int(r.id) != g.crack.rid:
			rock_bars(r)
	for u in w.units:
		if float(u.get("transit", 0.0)) <= 0.0 and visible(u.p, 140) and not behind(u.p):
			# voxel units carry their hold on board; only the refuelling hose is drawn
			if str(g.db.unit(int(u.kind)).key) == "tanker" and g.fleet.R(u).get("hose", false):
				hose(u.p + Vector2.from_angle(float(u.angle)) * 15.0, g.S.player)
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
	if g.get("dogfight") != null:
		g.dogfight.draw(self, wi)
	g.contraband.draw(self, wi)
	g.watch.draw(self, wi)
	g.salvage.draw(self, wi)
	g.life.draw(self)
	g.roles.draw(self, wi)
	g.crew.draw(self, wi)
	if g.get("travel_events") != null:
		g.travel_events.draw(self, wi)
	g.explore.draw(self, wi)
	g.jobs.draw(self, wi)
	if g.get("marks") != null:
		g.marks.draw_world(self, wi)
	draw_labels(w, wi)
	if g.overlay:
		draw_overlay(w, wi)
	if g.waypoint != null:
		var wp: Vector2 = g.waypoint
		var s := 10.0 + sin(g.time * 5.0) * 2.0
		ci.draw_arc(wp, s / g.zoom * 0.6, 0, TAU, 16, Color("#ffe08a"), 2.0 / g.zoom)
		_course(g.S.player, wp)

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

func station_level(w: Dictionary) -> int:
	var ups := 0
	for k in g.S.upgrades:
		ups += int(g.S.upgrades[k])
	var marks: Dictionary = g.S.get("ship_ups", {}).get("marks", {})
	for hid in marks:
		for k in marks[hid]:
			ups += int(marks[hid][k]) * 2
	var n: int = w.structures.size() + ups / 8 + g.progress.units_total() / 25
	return mini(3, n / 3)

## Formation rings and integrity bars.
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

func draw_player():
	if g.get("photo") != null and g.photo.hiding_self():
		return
	draw_player_fx(g.S.player, float(g.S.facing))

## Door, charge and overheat effects drawn over the player's voxel hull.
func draw_player_fx(pos: Vector2, ang: float):
	var ship = g.ship
	var half := hull_half()
	# cargo door slides open while the tractor delivers ore
	if float(ship.door) > 0.05 and not g.strikes.on():
		var back: Vector2 = pos + Vector2(-half * 0.6, 0).rotated(ang)
		var open := float(ship.door) * 5.0
		ci.draw_line(back + Vector2(0, -open).rotated(ang), back + Vector2(0, open).rotated(ang), Color(0.6, 0.9, 1.0, 0.8), 3.0)
	# weapon charge-up glow at the muzzles
	var solid: bool = g.strikes.on()       # models (art/strikes.gd _around)
	if not solid and ship.firing and float(ship.fire_time) < 0.4 or not solid and ship.charge_cd > 0.6:
		for i in range(maxi(1, int(ship.st.mounts))):
			var m: Vector2 = ship.muzzle_world(i)
			var c := clampf(float(ship.fire_time) / 0.25, 0.0, 1.0)
			ci.draw_circle(m, 2.0 + 5.0 * c, Color(ship.beam_color(), 0.35 + 0.4 * c))
	if ship.overheated and not solid:
		ci.draw_arc(pos, half * 1.3, 0, TAU, 20, Color(1.0, 0.45, 0.2, 0.3 + 0.2 * sin(g.time * 10)), 2.0)
	if not ship.transfer_to.is_empty():
		g.add_transfer(pos, ship.transfer_to.p)

## Fuel hose from a refuelling drone to the ship, with fuel pulses flowing.
func hose(a: Vector2, b: Vector2):
	if g.strikes.on():
		return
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
	var pl: Vector2 = g.S.player
	var tp: Vector2 = rs.p
	var ang := (Vector2.ZERO - tp).angle() if rs.phase == "tow" else (pl - tp).angle()
	if rs.phase == "tow" and not g.strikes.on():
		var hook: Vector2 = tp - Vector2.from_angle(ang) * 18.0
		ci.draw_line(hook, pl, Color("#2b2f36"), 3.0)
		ci.draw_line(hook, pl, Color("#c9b98a"), 1.0)
	# the voxel layer draws the tanker itself (draw_rescue_voxel)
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

## The flight-control border is invisible until the ship pushes against
## it: then a short arc of field nodes shimmers around the contact point.
func draw_border():
	var hit: float = g.ship.border_hit
	if hit <= 0.01 or g.strikes.on():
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
	if g.strikes.on():
		# the rings are models (art/strikes.gd); this is the haze they run in
		ci.draw_line(a, b, Color(GRAV, 0.14 * strength), 6.0)
		ci.draw_line(a, b, Color(GRAV.lightened(0.4), 0.3 * strength), 1.0)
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
				grav_beam(vw.mast_near(c), at, float(c.seed))

func draw_transfer_links():
	for t in g.transfers:
		var a: Vector2 = t[0]
		var b: Vector2 = t[1]
		ci.draw_line(a, b, Color(1, 0.88, 0.54, 0.35), 1.5)
		if g.strikes.on():
			continue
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
		if g.strikes.takes(b):
			continue               # models (art/strikes.gd)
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
		g.odd.draw_marks(ci)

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
	if g.strikes.on():
		return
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
	# the newest are cubes and puffs in the voxel layer (art/strikes.gd)
	var solid: bool = g.strikes.on()
	for i in range(g.parts.size()):
		if solid and g.strikes.part_on(i):
			break
		var p: Dictionary = g.parts[i]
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
## multichannel distance-field copy of the UI typeface, so it stays crisp at
## any zoom.
func font() -> Font:
	if world_font == null and g.ui and g.ui.ui_font:
		var f: FontFile = g.ui.ui_font.duplicate()
		f.multichannel_signed_distance_field = true
		f.msdf_pixel_range = 14
		f.msdf_size = 64
		world_font = f
	return world_font if world_font else ThemeDB.fallback_font

## The way to the waypoint: a faint line with chevrons running along it,
## the same size on screen at any zoom.
func _course(from: Vector2, to: Vector2):
	var px: float = 1.0 / g.zoom
	var d := from.distance_to(to)
	var gap := 46.0 * px
	var start := 95.0 * px
	if d < start:
		return
	var dir := (to - from) / d
	var n := dir.orthogonal()
	var col := Color("#ffe08a")
	ci.draw_line(from + dir * start, to, Color(col, 0.16), px)
	for i in 14:
		var k := start + (float(i) + fposmod(g.time * 1.4, 1.0)) * gap
		if k > d - 12.0 * px:
			break
		var p := from + dir * k
		var a := 0.85 * (1.0 - float(i) / 14.0) * clampf((k - start) / gap, 0.0, 1.0)
		ci.draw_polyline(PackedVector2Array([p - dir * 6.0 * px + n * 7.0 * px, p, p - dir * 6.0 * px - n * 7.0 * px]), Color(col, a), 2.5 * px)

func label(p: Vector2, text: String, col: Color, size := 8):
	var f := font()
	var s := maxi(8, int(roundf(size / maxf(0.5, g.zoom))))
	ci.draw_string(f, p - Vector2(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, col)

func draw_labels(w: Dictionary, wi: int):
	var st: Dictionary = g.ship.st
	var labels := int(st.get("labels", 0))
	var magnetic: bool = g.db.planets[wi].env.has("magnetic") and not st.get("shielded", false)
	var blind: bool = g.settings.get("colorblind", false)
	if g.zoom >= 0.45:
		for r in vis_rocks:            # those on screen (draw_world)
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

## A planet's built-up look: its fixed default (rocks.development).
func draw_development(w: Dictionary, wi: int):
	var c: float = g.rocks.development(wi)
	var R := float(g.db.planets[wi].radius)
	if c >= 0.25:
		for k in range(8):
			var p := Vector2.from_angle((k + 0.5) * TAU / 8.0) * R * 1.05
			if visible(p, 20):
				ci.draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color("#5a6a7a"))
				if fmod(g.time + k * 0.2, 2.0) < 0.2:
					ci.draw_circle(p, 6.0, Color(1, 0.4, 0.4, 0.6))
	if c >= 0.75:
		var hub := dev_hub(wi)
		if visible(hub, 150):
			label(hub + Vector2(0, 50), "COMMERCIAL HUB", Color("#ffd08a"))

func dev_hub(wi: int) -> Vector2:
	var R := float(g.db.planets[wi].radius)
	if g.base_hull.on(wi):
		if g.harbour.sections() > 0:       # between the base and its harbour
			var l: Dictionary = g.harbour.view.layout()
			return l.c + Vector2.from_angle(-PI / 3.0) * (l.r - 150.0)
		return Vector2(720, 340)           # clear of your base as it grows
	return Vector2(R * 0.32, -R * 0.22)

## Voxel pass of the planetary transformation: the commercial hub's trade
## port. (The decorative shuttles that flew in and out of the world's centre,
## right through your home base, were removed: real traffic covers this.)
func draw_development_voxel(v):
	var wi := int(g.S.current)
	var c: float = g.rocks.development(wi)
	if c >= 0.75 and v.has_sprite("vx_struct_tradeport"):
		var hub := dev_hub(wi)
		if visible(hub, 150):
			v.put("vx_struct_tradeport", hub, 0.0, 1.6)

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
