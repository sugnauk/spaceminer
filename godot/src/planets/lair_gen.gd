extends RefCounted
## The ground of a named boss on a planet who has to be learned
## (onfoot/duel.gd): a kind of landing site ("lair") that is only there while
## their contract is on. surface.gd setup() swaps the site's own kind for it,
## as it does for a giant's den; surface_gen.gd calls plan() and content().
##
## Under the back cliffs lies the arena, flat and walled in, with one way in at
## its south side. Before it is a camp with the guards, then the slope down to
## where you land. Facts for the scene:
##   m.arena   Rect2i, its floor (duel.gd ARENAS says how big)
##   m.holes   [Vector2i], the tiles of the way in: they shut
##   m.camp    Rect2i, the guards' ground

const Gen := preload("res://src/planets/surface_gen.gd")
const Duel := preload("res://src/onfoot/duel.gd")
const DuelPlace := preload("res://src/onfoot/duel_place.gd")
const T := 24.0
const TOP := 14                  # the arena's first row
const LEVEL := 3
const GAP := 3                   # tiles of the way in
const SEG := 48.0                # length of a piece of wall

## wall: [models] round the arena, two tiles each; floor: what the arena is
## paved with; camp: [model, x, y, solid, cover] from the middle of the camp in
## tiles; lamp: what lights it.
const LAIRS := {
	"malo": {"wall": ["vx_rm_wall_0", "vx_rm_wall_1"], "floor": Gen.SURF_FIELD,
		"camp": [["vx_wd_tent", -11, -3, Vector2(56, 34), false], ["vx_wd_tent_v2", 11, -4, Vector2(56, 34), false], ["vx_wd_fire", -4, 2.5, Vector2(26, 22), true],
			["vx_rm_heap", 6, 1, Vector2(44, 24), true], ["vx_rm_heap", -9, 4, Vector2(44, 24), true], ["vx_ter_scrapwall", 0, 5, Vector2(34, 12), true], ["vx_ter_scrapwall", 10, 4, Vector2(34, 12), true],
			["vx_ter_scrap_crate", -5, -3, Vector2(22, 18), true], ["vx_ter_scrap_crate", 5, -4, Vector2(22, 18), true], ["vx_wd_tower", 15, 1, Vector2(40, 34), false]]},
	"vesna": {"wall": ["vx_vk_wall_0", "vx_vk_wall_1"], "floor": Gen.SURF_PLAZA,
		"camp": [["vx_wd_tent", 10, -4, Vector2(56, 34), false], ["vx_wd_guard", -13, -3, Vector2(46, 38), false], ["vx_wd_guard", 14, 3, Vector2(46, 38), false],
			["vx_wd_bags", -6, 1, Vector2(48, 16), true], ["vx_wd_bags", 5, 2, Vector2(48, 16), true], ["vx_wd_bags", 0, 5, Vector2(48, 16), true], ["vx_wd_bags", -11, 4, Vector2(48, 16), true],
			["vx_int_crates", -5, -4, Vector2(22, 18), true], ["vx_int_crates", 5, -3, Vector2(22, 18), true], ["vx_wd_fire", 9, 5, Vector2(26, 22), true]]},
	"thorn": {"wall": ["vx_tt_wall_0", "vx_tt_wall_1"], "floor": Gen.SURF_GROUND,
		"camp": [["vx_tt_briar", -7, -2, Vector2(40, 24), true], ["vx_tt_briar", 8, -3, Vector2(40, 24), true], ["vx_tt_briar", 3, 3, Vector2(40, 24), true], ["vx_tt_briar", -11, 4, Vector2(40, 24), true],
			["vx_tt_trophy", -4, 0, Vector2(18, 12), true], ["vx_tt_trophy", 5, 0, Vector2(18, 12), true], ["vx_dn_bones_0", -2, 4, Vector2.ZERO, false], ["vx_dn_bones_1", 9, 1, Vector2.ZERO, false], ["vx_dn_bones_2", -13, 0, Vector2.ZERO, false],
			["vx_tt_briar", 13, 5, Vector2(40, 24), true]]}}

## The light those pictures were made in (art/voxel/pipeline/lairs): where from, its colour, what fills the shadows.
const SUNS := {
	"malo": [Vector3(-0.75, -0.2, 0.6), Color(1.0, 0.72, 0.55), Color(0.34, 0.32, 0.38), Color(0.30, 0.26, 0.28)],
	"vesna": [Vector3(-0.6, -0.35, 0.65), Color(0.70, 0.82, 1.0), Color(0.26, 0.30, 0.42), Color(0.24, 0.27, 0.36)],
	"thorn": [Vector3(-0.4, -0.35, 0.8), Color(0.74, 0.88, 1.0), Color(0.27, 0.29, 0.37), Color(0.24, 0.27, 0.32)]}

static func plan(m: Dictionary, site: Dictionary):
	var cx: int = Gen.W / 2
	m.lair = str(site.lair)
	var size: Vector2i = Duel.ARENAS[m.lair]
	m.arena = Rect2i(cx - size.x / 2, TOP, size.x, size.y)
	m.camp = Rect2i(cx - 18, m.arena.end.y + 3, 36, 15)
	# one floor for the arena, the way in and the camp, so nothing is a step
	Gen._stamp(m, Rect2i(cx - 20, TOP - 2, 40, m.camp.end.y - TOP + 2), LEVEL, Gen.SURF_GROUND)
	if site.has("lair"):                                 # a home (haunts.gd): room for the traders at his gate
		Gen._stamp(m, Rect2i(cx - 20, m.camp.end.y - 1, 40, 14), LEVEL, Gen.SURF_GROUND)
		m.bare_gate = Rect2i(cx - 14, m.camp.end.y - 1, 28, 13)
		m.after = bool(site.get("after", false))
	Gen._landing_patch(m, Rect2i(cx - 12, 66, 24, 22), 1)
	m.bare = [(m.arena as Rect2i).grow(1), m.camp]       # no pools, crags or trees
	if m.has("bare_gate"):
		m.bare.append(m.bare_gate)
	if DuelPlace.has(m.lair):
		m.bare[0] = (m.arena as Rect2i).grow_individual(6, 10, 6, 3)      # nor on its picture

static func content(m: Dictionary, rng: RandomNumberGenerator):
	var d: Dictionary = LAIRS[m.lair]
	var a: Rect2i = m.arena
	var mid: int = a.position.x + a.size.x / 2
	if int(d.floor) != Gen.SURF_GROUND:
		Gen._fill_surf(m, a, d.floor)
	m.holes = range(GAP).map(func(k): return Vector2i(mid - GAP / 2 + k, a.end.y))
	_walls(m, d, rng)
	# what lights the fight, and the camp
	var c := Vector2(a.position) * T + Vector2(a.size) * T * 0.5
	var half := Vector2(a.size) * T * 0.5
	for f in [Vector2(-0.62, -0.5), Vector2(0.0, -0.6), Vector2(0.62, -0.5), Vector2(-0.62, 0.55), Vector2(0.0, 0.5), Vector2(0.62, 0.55)]:
		m.lamps.append(c + half * f)
	var r: Rect2i = m.camp
	var cc := Vector2(r.get_center()) * T
	for x in d.camp if not m.get("after", false) else []:      # (then it is a market: onfoot/home_folk.gd)
		var p := cc + Vector2(float(x[1]), float(x[2])) * T
		Gen._prop(m, str(x[0]), p, 0.0, 1.0, x[3], 0, bool(x[4]))
		if str(x[0]) == "vx_wd_fire":
			m.lamps.append(p)
	for x in [-12.0, 0.0, 12.0]:
		m.lamps.append(cc + Vector2(x, 0.5) * T)
	m.rooms.append(r)
	m.boss_p = c
	Gen._path(m, Vector2i(mid - 1, a.end.y + 1), Vector2i(m.pads[0].r.get_center().x, m.pads[0].r.position.y), 3)
	if m.get("after", false):
		return
	for i in range(5):
		m.foes.append({"p": cc + Vector2(rng.randf_range(-12, 12), rng.randf_range(-5, 5)) * T, "room": 0})
	m.crates.append({"p": cc + Vector2(-14.0, 1.0) * T, "rare": true})
	m.crates.append({"p": cc + Vector2(12.0, -1.0) * T, "rare": false})

## Round the arena, a tile thick outside its floor. Solid all the way: nobody
## shoots in or out.
static func _walls(m: Dictionary, d: Dictionary, rng: RandomNumberGenerator):
	var a := Rect2(Vector2(m.arena.position) * T, Vector2(m.arena.size) * T)
	var gx0 := float(m.holes[0].x) * T
	var gx1 := float(m.holes[-1].x + 1) * T
	m.solids.append(Rect2(a.position - Vector2(T, T), Vector2(a.size.x + 2.0 * T, T)))
	m.solids.append(Rect2(a.position - Vector2(T, 0), Vector2(T, a.size.y + T)))
	m.solids.append(Rect2(Vector2(a.end.x, a.position.y), Vector2(T, a.size.y + T)))
	m.solids.append(Rect2(Vector2(a.position.x, a.end.y), Vector2(gx0 - a.position.x, T)))
	m.solids.append(Rect2(Vector2(gx1, a.end.y), Vector2(a.end.x - gx1, T)))
	if DuelPlace.has(str(m.lair)):         # its picture has the walls in it
		return
	var put := func(p: Vector2, ang: float):
		Gen._prop(m, str(d.wall[rng.randi() % d.wall.size()]), p, ang)
	_row(a.position.x - T, a.end.x + T, func(x): put.call(Vector2(x, a.position.y - T * 0.5), 0.0))
	_row(a.position.y, a.end.y + T, func(y): put.call(Vector2(a.position.x - T * 0.5, y), PI * 0.5))
	_row(a.position.y, a.end.y + T, func(y): put.call(Vector2(a.end.x + T * 0.5, y), PI * 0.5))
	_row(a.position.x, gx0, func(x): put.call(Vector2(x, a.end.y + T * 0.5), 0.0))
	_row(gx1, a.end.x, func(x): put.call(Vector2(x, a.end.y + T * 0.5), 0.0))

## Pieces of wall from x0 to x1, overlapping a little where it doesn't divide.
static func _row(x0: float, x1: float, put: Callable):
	var n := ceili((x1 - x0) / SEG)
	for i in range(n):
		put.call(lerpf(x0 + SEG * 0.5, x1 - SEG * 0.5, float(i) / maxf(1.0, n - 1)))

## A little more moon than other night jobs get: every wind-up has to be read.
static func look(lk: Dictionary):
	lk.sun_power = maxf(float(lk.sun_power), 0.42)
	lk.amb_col = (lk.amb_col as Color).lerp(Color(0.13, 0.14, 0.2), 0.6)
	lk.fill_col = (lk.fill_col as Color).lerp(Color(0.2, 0.22, 0.3), 0.6)
	lk.lamp_k = maxf(1.1, float(lk.get("lamp_k", 1.1)))
	lk.lamp_r = maxf(190.0, float(lk.get("lamp_r", 190.0)))

## Where the place is a picture (duel_place.gd), people in it are lit as that is.
static func lit(lk: Dictionary, of: String) -> Dictionary:
	return lk if not DuelPlace.has(of) or not SUNS.has(of) else lk.merged({"sun_dir": SUNS[of][0], "sun_col": SUNS[of][1], "sun_power": 0.95, "amb_col": SUNS[of][2], "fill_col": SUNS[of][3]}, true)
