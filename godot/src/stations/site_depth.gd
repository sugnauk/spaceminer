extends RefCounted
## Depth for the on-foot mission sites (derelict.gd and the prison): what
## makes a site read as rooms cut into something instead of a flat plan on
## black. One instance per site, `s.sdepth`, built once every other site
## module has placed its pieces:
##
##   * the mass round the rooms steps up from the walls, with rock, hull
##     plating or plant standing on it, fading out into the dark (or into
##     open space round a station);
##   * raised platforms (rise() lifts whatever stands there, through the
##     voxel layer's `rise` hook) and grated channels in the floor;
##   * pillars along the back walls with lamps or cable strung between them,
##     wall dressing, and a few tall pieces that stand in the rooms (solid);
##   * cast shadows: fixed ones in one mesh over the baked floor, moving
##     ones each frame.
##
## Models: art/voxel/pipeline/site_depth.py (vx_sd_<look>_*). A boarded ship
## (look "sh", ship_depth.py) has its own floorplan: its hull plating closes in
## round the deck, frames curve in over it and big holds fill with freight; the
## channels in its deck are ship_layout.gd's. A Beam Relay
## chamber keeps its floor clear: every cell of it is part of the puzzle.

const Vary := preload("res://src/art/vx_vary.gd")
const InteriorLight := preload("res://src/art/interior_light.gd")
const SiteDark := preload("res://src/stations/site_dark.gd")
const SiteFurnish := preload("res://src/stations/site_furnish.gd")
const WallBays := preload("res://src/stations/wall_bays.gd")
const T := 24.0
const V := 1.5
const LOOKS := {"derelict": "ds", "facility": "fc", "bunker": "bk", "cave": "cv", "prison": "cv", "outpost": "op", "lab": "lb", "citadel": "fc", "hive": "cv", "pit": "cv", "dock": "ds", "range": "lb"}
const TOP := 28                 # a mass tile's top, in voxels
const RISE := {                 # height of the mass by distance from the floor (voxels)
	"ds": [13, 13, 19], "fc": [13, 17, 17, 21, 21], "bk": [13, 18, 22, 25, 26], "cv": [14, 20, 25, 27, 27], "op": [12, 16, 21, 24, 26], "lb": [13, 18, 18], "sh": [14, 17, 13]}
const EARTH := ["bk", "cv", "op"]
const SPACE := ["ds", "lb", "sh"]     # these float in the open: stars past the hull
const ISLE_Z := 6.0
const RAMP := 5.0
const CHANNEL_LIFT := -18.0
const PAD := 2                  # tiles round a boarded deck (derelict.gd generate_ship)
const PIL_STEP := 4             # tiles between two pillars
const PIL_TOP := 25.0           # a pillar's head (voxels)
const SUN := Vector2(0.28, 0.5)
const MAX_H := 46.0
const DARK := Color(0.005, 0.005, 0.012)
## Light from what is strung between the pillars: [colour, strength].
const STRUNG := {"fc": [InteriorLight.WHITE, 0.3], "bk": [InteriorLight.SODIUM, 0.5], "cv": [InteriorLight.LANTERN, 0.5],
	"op": [InteriorLight.SOFT, 0.45], "lb": [InteriorLight.WARM, 0.4]}
## Light that spills over the walls on to the mass: [colour, strength].
const SPILL := {"ds": [InteriorLight.COLD, 0.1], "fc": [InteriorLight.WHITE, 0.3], "bk": [InteriorLight.SODIUM, 0.28],
	"cv": [InteriorLight.LANTERN, 0.2], "op": [InteriorLight.SOFT, 0.32], "lb": [InteriorLight.WARM, 0.3], "sh": [InteriorLight.COLD, 0.12]}
## The mass is always this much darker than the rooms, so they stand out.
const SHADY := {"ds": 0.1, "fc": 0.5, "bk": 0.34, "cv": 0.0, "op": 0.25, "lb": 0.3, "sh": 0.12}
const FLOW := {"fc": Color(0.4, 0.9, 1.0, 0.22), "cv": Color(0.3, 1.0, 0.85, 0.16), "op": Color(1.0, 0.7, 0.35, 0.16)}

var s                           # the site scene (derelict.gd)
var look := ""
var prison := false
var rng := RandomNumberGenerator.new()
var mass: Array = []            # baked: [model, p, angle, lift, order]
var high := {}                  # mass tile -> height in voxels
var away := {}                  # mass tile -> tiles from the nearest floor
var isles: Array = []           # platform rects, world units
var chans: Array = []           # channel rects, world units
var strung: Array = []          # points under a lit span
var hulks: Array = []           # the middles of the big things on the mass
var plain := {}                 # mass tiles round them, darkened less
var bays: Array = []            # the wide pieces of back wall (wall_bays.gd)
var casts: Array = []           # [ground point, footprint, height] of what stands here
var shade: Node2D               # fixed shadows, over the baked floor
var live: Node2D                # moving shadows and channel light
var sky: Node2D                 # stars past the hull
var blob: GradientTexture2D

func _init(site):
	s = site
	look = "sh" if s.ship_mode and s.layout != null else str(LOOKS.get(str(s.plan.get("theme", "")), ""))
	rng.seed = int(s.mission.get("seed", 7)) ^ 0xdee9
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	blob = GradientTexture2D.new()
	blob.gradient = gr
	blob.fill = GradientTexture2D.FILL_RADIAL
	blob.fill_from = Vector2(0.5, 0.5)
	blob.fill_to = Vector2(1.0, 0.5)
	if look == "sh":
		_mass()
		_frames()
		_freight()
	elif look != "":
		prison = str(s.plan.theme) == "prison"
		_mass()
		if s.raised:
			_casts()
			return              # a war base brings its own decks and columns (warbase_raid.gd)
		if look != "lb":
			if not prison and s.art() == null:
				_isles()
				_stands()
			if s.art() == null:         # drawn by hand: it has its own levels and pieces
				_channels()
		_pillars()
	_casts()

func md(nm: String) -> String:
	if look == "sh" and nm in ["top", "feat"]:
		return "vx_sd_ds_" + nm        # the same plating as a station's hull
	return "vx_sd_" + look + "_" + nm

func variant(nm: String, k: int) -> String:
	return md(nm) + ("" if k == 0 else "_v%d" % (k + 1))

# ------------------------------------------------------------------- mass

func _mass():
	var steps: Array = RISE[look]
	var ring: Array = s.tiles.keys()
	for q in ring:
		away[q] = 0
	for d in range(1, steps.size() + 1):
		var next: Array = []
		for q in ring:
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = q + o
				if away.has(n) or (look == "sh" and not _hull_row(n.y)) or n.x < -1 or n.y < -2 or n.x > int(s.mw) or n.y > int(s.mh):
					continue
				away[n] = d
				next.append(n)
		ring = next
	for q: Vector2i in away:
		var d: int = away[q]
		if d == 0:
			continue
		if s.art() != null and s.art().is_open(Vector2(q) + Vector2(0.5, 0.5)):
			continue            # torn open to space
		var k := Vary.cell_hash(q.x, q.y, 5)
		if look in SPACE and d == steps.size() and k % 100 < 25:
			continue            # the hull's ragged outer edge
		var h := int(steps[d - 1])
		if look in EARTH and d > 1:
			h = mini(TOP, h + k % 4 - 1)
		# what stands south of a floor may not rise over it: each tile further
		# off lets it stand one step higher
		for u in range(1, 4):
			if s.tiles.has(q - Vector2i(0, u)):
				h = mini(h, 4 + (u - 1) * 16)
				break
		high[q] = h
		var p := (Vector2(q) + Vector2(0.5, 0.5)) * T
		mass.append([variant("top", _top_kind(q, k)), p, 0.0, float(h - TOP) * V, -12000.0 + p.y])
	# things that stand on it, where they hide no floor: the big ones first
	var taken: Array = []
	if not s.raised and str(s.plan.get("theme", "")) != "prison":
		for h in WallBays.hulks(s, look, high, away):
			var c: Vector2i = h[1]
			hulks.append(Vector2(c.x + 0.5, c.y) * T)
			mass.append([h[0], Vector2(c.x + 0.5, c.y) * T, 0.0, float(h[2]) * V, -12000.0 + (c.y + 1.5) * T])
			for y in range(-1, 1):
				for x in range(-1, 2):
					taken.append(c + Vector2i(x, y))
			for y in range(-3, 2):
				for x in range(-2, 3):
					plain[c + Vector2i(x, y)] = true
	for q: Vector2i in high:
		if away[q] < 2 or Vary.cell_hash(q.x, q.y, 9) % 100 >= 16:
			continue
		var ok := true
		var low := 99
		for y in range(-3, 2):
			for x in range(-1, 2):
				var n := q + Vector2i(x, y)
				if s.tiles.has(n) or (y >= -1 and y <= 1 and not high.has(n)):
					ok = false
				elif y >= -1:
					low = mini(low, int(high[n]))
		for t in taken:
			ok = ok and (absi(t.x - q.x) > 2 or absi(t.y - q.y) > 1)
		if ok:
			taken.append(q)
			var p := (Vector2(q) + Vector2(0.5, 0.5)) * T
			mass.append([variant("feat", Vary.cell_hash(q.x, q.y, 13) % 3), p, 0.0, float(low) * V, -12000.0 + p.y + T])

## Which top tile: rock at random, plating with its conduits in long runs.
func _top_kind(q: Vector2i, k: int) -> int:
	if look in EARTH:
		return [0, 1, 3, 4][k / 100 % 4] if prison or k % 100 < 90 else 2
	if Vary.cell_hash(q.y, 0, 23) % 3 == 0:
		return 2
	var n := k / 100 % 12         # mostly plain plates, now and then a grille, a hatch or lapped sheets
	return 1 if n < 2 else (3 if n == 2 else (4 if n < 6 else 0))

# ---------------------------------------------------------- boarded ships

## The rows of a boarded ship the hull closes in on: not past the nose glass,
## nor over the engines at the stern.
func _hull_row(y: int) -> bool:
	var nose: int = s.layout.last_row("nose") + 1
	return y >= PAD + nose and y < PAD + int(s.layout.deck) - 1

## Hull frames down both sides of the big rooms, their arms over the deck.
func _frames():
	var L = s.layout
	var feet: Array = []
	for pr in L.props:
		var nm := str(pr[0])
		if _is_wall(nm):
			if not nm.begins_with("vx_int_hull_ns"):
				feet.append(Rect2(pr[1] - Vector2(12, 6), Vector2(24, 12)))
			continue
		var sp = s.vox.sprite(nm)
		if sp != null:
			var sz: Vector2 = s.vox.dims(sp) * V
			feet.append(Rect2(pr[1] - sz * 0.5, sz))
	for b in L.bay_ships:
		feet.append(Rect2(b[1] - Vector2(b[3], b[2]) * 0.5, Vector2(b[3], b[2])))
	for l in [s.breach.get("doors", []), s.crates, s.cargo]:
		for d in l:
			feet.append(Rect2(d.p - Vector2(26, 20), Vector2(52, 40)))
	for r in range(L.rows.size()):
		var sp: Array = L.rows[r]
		if not str(sp[2]) in ["cargo", "bay", "crew", "hab", "engine"] or r % 3 != 1 or int(sp[1]) - int(sp[0]) < 6:
			continue
		for side in [0, 1]:
			var p: Vector2 = L.tile(float(sp[0]) if side == 0 else float(sp[1]) + 1.0, r + 0.5) + Vector2(27.0 if side == 0 else -27.0, 0)
			var box := Rect2(p - Vector2(25, 6), Vector2(50, 12))
			if feet.any(func(f): return (f as Rect2).intersects(box)):
				continue
			s.props.append([variant("rib", r / 3 % 2), p, 0.0 if side == 0 else PI, s.RUST_SLOT, s.deck_z, p.y + 1.0])

## Lashed freight in the big holds and bays, with room to walk all round it.
func _freight():
	if not s.layout.drawn.is_empty():
		return                       # it has its own things in it
	var keep: Array = [s.player.p, s.exit_p, s.layout.cargo_p] + _fixtures()
	for l in [s.enemies, s.crates, s.cargo, s.hostages, s.allies, s.drops]:
		for e in l:
			keep.append(e.p)
	for d in s.breach.get("doors", []):
		keep.append(d.p)
	var aisle: float = s.layout.tile(s.layout.cc, 0).x
	var sz := Vector2(52, 30)
	var put := false
	for i in range(s.rooms.size()):
		var r: Rect2i = s.rooms[i]
		if not s.room_kind[i] in ["cargo", "bay"] or r.size.x < 11 or r.size.y < 6 or i == s.goal_room:
			continue
		for k in range(clampi(r.get_area() / 26, 2, 9)):
			for a in range(30):
				var p := Vector2(rng.randf_range(r.position.x + 1.5, r.end.x - 1.5), rng.randf_range(r.position.y + 1.5, r.end.y - 1.5)) * T
				if absf(p.x - aisle) < T * 2.6 or keep.any(func(q): return (q as Vector2).distance_to(p) < 52.0) or not SiteFurnish.clear(s, p, sz, [], T * 0.8):
					continue
				s.props.append([variant("stand", rng.randi() % 2), p, 0.0, s.RUST_SLOT, s.deck_z, p.y])
				s.solids.append(Rect2(p - sz * 0.5, sz))
				put = true
				break
	if put:
		s.build_ship_nav()

# -------------------------------------------------------------- platforms

## Footprints no platform edge may run through, and wide things in a room.
func _feet() -> Array:
	var out: Array = s.solids + s.covers
	for pr in s.props:
		var nm := str(pr[0])
		if not _is_wall(nm):
			out.append(Rect2(pr[1] - Vector2(12, 9), Vector2(24, 18)))
	for c in s.cargo + s.crates:
		out.append(Rect2(c.p - Vector2(14, 12), Vector2(28, 24)))
	return out

func _is_wall(nm: String) -> bool:
	for w in ["vx_sw_", "vx_int_hull_", "vx_int_wall_", "vx_pr_rock_wall", "vx_pr_rock_low", "vx_pr_rock_side", "vx_int_bulkhead", "vx_sd_", "vx_sc_", "vx_rf_para", "vx_rf_glass", "vx_rf_wall", "vx_rf_plank", "vx_ph_", "vx_rn_"]:
		if nm.begins_with(w):
			return true
	return false

func _isles():
	var feet := _feet()
	for i in range(s.rooms.size()):
		var r: Rect2i = s.rooms[i]
		if s.duel.on() and i == s.goal_room or r.size.x < 9 or r.size.y < 8 or (i != s.goal_room and rng.randf() < 0.35):
			continue
		var best := Rect2i()
		for w in range(mini(r.size.x - 4, 14), 4, -1):
			for h in range(mini(r.size.y - 4, 8), 2, -1):
				if w * h <= best.get_area():
					break
				for k in range(4):
					var c := Rect2i(r.position + Vector2i(rng.randi_range(2, r.size.x - w - 2), rng.randi_range(2, r.size.y - h - 2)), Vector2i(w, h))
					if _isle_ok(c, feet):
						best = c
						break
		if best.get_area() >= 15:
			_isle(best)

func _isle_ok(c: Rect2i, feet: Array) -> bool:
	for y in range(c.position.y - 1, c.end.y + 1):
		for x in range(c.position.x - 1, c.end.x + 1):
			if not s.tiles.has(Vector2i(x, y)):
				return false
	for dc in s.plan.get("doors", []):
		if c.grow(2).has_point(dc):
			return false
	var out := Rect2(Vector2(c.position) * T, Vector2(c.size) * T)
	if out.grow(T).has_point(s.exit_p):
		return false
	for f: Rect2 in feet:
		if f.intersects(out.grow(3.0)) and not out.grow(-3.0).encloses(f):
			return false
	return true

func _isle(c: Rect2i):
	var r := Rect2(Vector2(c.position) * T, Vector2(c.size) * T)
	isles.append(r)
	for y in range(c.size.y):
		for x in range(c.size.x):
			var p := r.position + Vector2(x + 0.5, y + 0.5) * T
			mass.append([variant("isle", 1 if Vary.cell_hash(int(p.x), int(p.y), 41) % 5 == 0 else 0), p, 0.0, ISLE_Z, -8500.0 + p.y])
		for side in [[r.position.x, PI * 0.5], [r.end.x, -PI * 0.5]]:
			mass.append([md("kerb"), Vector2(side[0], r.position.y + (y + 0.5) * T), side[1], 0.0, -6000.0])
	for x in range(c.size.x):
		var px := r.position.x + (x + 0.5) * T
		mass.append([md("kerb"), Vector2(px, r.position.y), PI, 0.0, -9000.0])
		mass.append([md("kerb"), Vector2(px, r.end.y), 0.0, 0.0, -5900.0])

## How far a point stands above the floor (world units).
func rise(p: Vector2) -> float:
	if s.raised:
		return s.floor_rise(p)
	for r: Rect2 in isles:
		if r.grow(RAMP).has_point(p):
			var out := maxf(maxf(r.position.x - p.x, p.x - r.end.x), maxf(r.position.y - p.y, p.y - r.end.y))
			return ISLE_Z * clampf(1.0 - out / RAMP, 0.0, 1.0)
	return 0.0

# --------------------------------------------------------------- channels

func _channels():
	var at := {}                 # floor tile -> its entry in the site's statics
	for i in range(s.statics.size()):
		at[Vector2i((s.statics[i][1] as Vector2) / T)] = i
	var doors := {}
	for dc in s.plan.get("doors", []):
		for y in range(-1, 2):
			for x in range(-1, 2):
				doors[dc + Vector2i(x, y)] = true
	var used: Array = []
	var span := 9 if look in EARTH else 14
	for y in range(2, int(s.mh) - 1):
		var x := 1
		while x < int(s.mw):
			var x0 := x
			while _chan_ok(Vector2i(x, y), at, doors) and x - x0 < span:
				x += 1
			var n := x - x0
			x += 1
			if n < 5:
				continue
			var c := Rect2i(x0, y, n, 1)
			var near := false
			for u: Rect2i in used:
				near = near or u.grow_individual(3, 5, 3, 5).intersects(c)
			if near or rng.randf() < 0.6:
				continue
			used.append(c)
			chans.append(Rect2(Vector2(c.position) * T, Vector2(c.size) * T))
			for k in range(n):
				var st: Array = s.statics[at[Vector2i(x0 + k, y)]]
				var v := variant("chan", Vary.cell_hash(x0 + k, y, 3) % 2)
				st[0] = v if not prison else v.replace("_cv_", "_ds_")
				st[4] = CHANNEL_LIFT

func _chan_ok(q: Vector2i, at: Dictionary, doors: Dictionary) -> bool:
	for u in range(-1, 2):
		if not at.has(q + Vector2i(0, u)):
			return false
	if doors.has(q):
		return false
	var p := (Vector2(q) + Vector2(0.5, 0.5)) * T
	if s.duel.on() and s.duel.box.has_point(p):
		return false                # a boss's own floor (onfoot/duels/)
	if s.life != null and s.life.nooks.any(func(n): return n.has("half") and Rect2(n.p - n.half, n.half * 2.0).grow(T * 0.5).has_point(p)):
		return false                # somebody sits there (site_life.gd)
	for r: Rect2 in isles:
		if r.grow(T).has_point(p):
			return false
	return p.distance_to(s.exit_p) > T * 2.0

# ------------------------------------------------------------- back walls

## Points other modules put things on a wall at (cameras, panels, lockers).
func _fixtures() -> Array:
	var out: Array = [s.exit_p, s.pod_p]
	for k in ["cams", "terms", "panels"]:
		for c in s.sec.get(k, []):
			out.append(c.p)
	for k in ["locker", "relay"]:
		if not (s.bunker.get(k, {}) as Dictionary).is_empty():
			out.append(s.bunker[k].p)
	if s.power.has("breaker"):
		out.append(s.power.breaker)
	for q in s.plan.get("doors", []):
		out.append((Vector2(q) + Vector2(0.5, 0.5)) * T)
	return out

func _pillars():
	var fix := _fixtures()
	var things: Array = []       # what stands at a wall: [rect, height in voxels]
	for pr in s.props:
		if _is_wall(str(pr[0])):
			continue
		var sp = s.vox.sprite(str(pr[0]))
		if sp != null:
			var sz := Vector2(float(sp.w), float(sp.h)) * V * float(sp.get("fine", 1.0)) * (1.0 if pr.size() < 8 else float(pr[6]))
			things.append([Rect2(pr[1] - sz * 0.5, sz), float(sp.depth) * float(sp.get("fine", 1.0))])
	for c in s.crates:
		things.append([Rect2(c.p - Vector2(12, 9), Vector2(24, 18)), 12.0])
	if not s.beam_st.is_empty():
		for e in s.beam_st.c.emit:
			things.append([Rect2(s.SiteBeam.at(e.q) - Vector2(24, 40), Vector2(48, 80)), 40.0])
		for k in s.beam_st.c.recv:
			things.append([Rect2(s.SiteBeam.at(s.beam_st.c.recv[k].q) - Vector2(24, 40), Vector2(48, 80)), 40.0])
	for st in s.duel.b.stand if s.duel.on() else []:
		things.append([Rect2((st[1] as Vector2) - Vector2(42, 30), Vector2(84, 60)), 60.0])
	if not prison:
		bays = WallBays.site(s, look, things, fix, _free)
		things.append_array(bays)
	var odds: float = {"cv": 0.45, "ds": 0.6, "op": 0.75}.get(look, 0.9)
	for y in range(1, int(s.mh)):
		var x := 0
		while x < int(s.mw):
			var x0 := x
			while s.tiles.has(Vector2i(x, y)) and not s.tiles.has(Vector2i(x, y - 1)):
				x += 1
			var n := x - x0
			x += 1
			if n < 3:
				continue
			var wy := float(y) * T
			var last := -99.0
			var first := float(x0) + 0.6 + float(maxi(0, n - 2) % PIL_STEP) * 0.5
			var k := 0
			var stood: Array = []
			while first + k * PIL_STEP < float(x0 + n) - 0.4:
				var px := (first + k * PIL_STEP) * T
				k += 1
				if not _free(Vector2(px, wy + 6.0), Vector2(20, 22), things, fix, 99.0) or rng.randf() > odds:
					continue
				var p := Vector2(px, wy + 3.0)
				s.props.append([md("pil"), p, 0.0, s.RUST_SLOT, 0.0, wy + 1.0])
				if absf(px - last - PIL_STEP * T) < 1.0:
					var mid := Vector2(px - PIL_STEP * T * 0.5, wy + 5.0)
					var lit: bool = look != "cv" or prison or SiteDark.lit(s, mid + Vector2(0, T))
					if lit and _free(mid, Vector2(PIL_STEP * T - 16.0, 26), things, [], 14.0):
						s.props.append([md("span"), mid, 0.0, s.RUST_SLOT, (PIL_TOP - 15.0) * V, wy + 1.5])
						if STRUNG.has(look):
							strung.append(mid + Vector2(0, T * 0.8))
				last = px
				stood.append(px)
			# dressing on the wall itself, between the pillars
			var hx := float(x0) + 0.9
			while hx < float(x0 + n) - 0.8:
				var h := Vector2(hx * T, wy + 5.5)
				var by_pil := stood.any(func(q): return absf(q - h.x) < 27.0)
				if not by_pil and rng.randf() < 0.5 and _free(h, Vector2(32, 16), things, fix, 99.0):
					s.props.append([variant("hang", rng.randi() % 2), h, 0.0, s.RUST_SLOT, 0.0, wy + 0.6])
					hx += 3.0
				hx += 0.5

## Is a box clear of everything at the wall taller than `under` voxels?
func _free(p: Vector2, sz: Vector2, things: Array, fix: Array, under: float) -> bool:
	var box := Rect2(p - sz * 0.5, sz)
	for t in things:
		if (under > 90.0 or float(t[1]) > under) and (t[0] as Rect2).intersects(box):
			return false
	for f: Vector2 in fix:
		if box.grow(20.0).has_point(f):
			return false
	return true

# ----------------------------------------------------------- tall pieces

func _stands():
	var keep: Array = [s.player.p, s.exit_p, s.pod_p, s.room_centre(s.goal_room)] + _fixtures()
	for l in [s.enemies, s.crates, s.cargo, s.hostages, s.allies, s.drops, s.objective.get("charges", [])]:
		for e in l:
			keep.append(e.p)
	if not s.crew.is_empty():
		keep.append(s.crew.p)
	if not s.vip.is_empty():
		keep.append(s.vip.p)
	var tw: Dictionary = s.twist if s.get("twist") is Dictionary else {}
	if tw.get("sos") is Dictionary and tw.sos.has("p"):
		keep.append(tw.sos.p)
	var sz := Vector2(30, 22)
	var open := _reached()
	var put: Array = []          # what went up: [prop, solid]
	for i in range(s.rooms.size()):
		var r: Rect2i = s.rooms[i]
		if i == s.start_room or s.duel.on() and i == s.goal_room or r.size.x < 8 or r.size.y < 7:
			continue
		var out: Array = SiteFurnish.keep_out(s, i)
		for k in range(clampi(r.get_area() / 110, 1, 3)):
			for a in range(24):
				var p := Vector2((r.position.x + rng.randf_range(1.8, r.size.x - 1.8)) * T, (r.position.y + rng.randf_range(2.0, r.size.y - 1.8)) * T)
				if not SiteFurnish.clear(s, p, sz, out, T * 0.9) or _on_edge(Rect2(p - sz * 0.5, sz)):
					continue
				if keep.any(func(q): return (q as Vector2).distance_to(p) < 44.0):
					continue
				put.append([[variant("stand", rng.randi() % 2), p, 0.0, s.RUST_SLOT, 0.0, p.y], Rect2(p - sz * 0.5, sz)])
				s.props.append(put[-1][0])
				s.solids.append(put[-1][1])
				break
	if put.is_empty():
		return
	s.build_nav()
	if _reached() < open:        # one of them stands in the only way through
		for one in put:
			s.props.erase(one[0])
			s.solids.erase(one[1])
		s.build_nav()

## How many rooms can be walked to from the airlock.
func _reached() -> int:
	var n := 0
	for i in range(s.rooms.size()):
		if s.path_to(s.exit_p, s.clear_spot(s.room_centre(i))).size() > 1:
			n += 1
	return n

func _on_edge(b: Rect2) -> bool:
	for r: Rect2 in isles:
		if r.grow(6.0).intersects(b) and not r.grow(-4.0).encloses(b):
			return true
	return false

# ------------------------------------------------------------------ light

func paint(lm):
	if look == "":
		return
	var sp: Array = SPILL[look]
	for q: Vector2i in high:
		if int(away[q]) == 1 and (q.x + q.y) % 2 == 0:
			lm.pool((Vector2(q) + Vector2(0.5, 0.2)) * T, T * 2.4, sp[0], float(sp[1]))
	for q: Vector2 in hulks:
		if look != "cv" or SiteDark.lit(s, q):
			lm.pool(q, T * 3.4, WallBays.LAMP[look][0], float(WallBays.LAMP[look][1]))
	for b in bays:
		var q: Vector2 = b[2]
		if look != "cv" or SiteDark.lit(s, q + Vector2(0, T)):
			lm.pool(q + Vector2(0, T * 0.7), T * 2.8, WallBays.LAMP[look][0], float(WallBays.LAMP[look][1]))
	if STRUNG.has(look):
		for p in strung:
			lm.pool(p, T * 2.6, STRUNG[look][0], float(STRUNG[look][1]))

# ---------------------------------------------------------------- shadows

func _casts():
	for pr in s.props:
		var nm := str(pr[0])
		if _is_wall(nm) and not nm.ends_with("_pil") and not "_stand" in nm:
			continue
		if pr.size() < 8 or float(pr[4]) <= 1.0:        # not what hangs or drifts
			_cast(nm, pr[1])
	if s.ship_mode and s.layout != null:
		for pr in s.layout.props:
			if not _is_wall(str(pr[0])) and s.layout.on_deck(pr[1]):
				_cast(str(pr[0]), pr[1])
	for c in s.crates:
		_cast("vx_int_loot_crate_rare" if c.rare else "vx_int_loot_crate", c.p)

func _cast(nm: String, p: Vector2):
	var sp = s.vox.sprite(nm)
	if sp == null:
		return
	var f: float = V * float(sp.get("fine", 1.0))
	casts.append([p, Vector2(float(sp.w) - 2.0, float(sp.h) - 2.0) * f * 0.88, minf(float(sp.depth) * f, MAX_H)])

## The layers this draws on, under the voxels: call once both are in place.
func attach(world: Node2D, vox: Node2D, root: Node):
	vox.rise = rise if s.raised or not isles.is_empty() else Callable()
	shade = Node2D.new()
	live = Node2D.new()
	var b := _mesh()
	shade.draw.connect(func():
		if not (b[2] as PackedInt32Array).is_empty():
			RenderingServer.canvas_item_add_triangle_array(shade.get_canvas_item(), b[2], b[0], b[1]))
	live.draw.connect(_draw_live)
	for n in [shade, live]:
		n.show_behind_parent = true
		world.add_child(n)
		world.move_child(n, vox.get_index())
	if look in SPACE or s.ship_mode:
		sky = Node2D.new()
		sky.draw.connect(_draw_sky)
		root.add_child(sky)
		root.move_child(sky, world.get_index())

func _mesh() -> Array:
	var b: Array = [PackedVector2Array(), PackedColorArray(), PackedInt32Array()]
	var vt := tan(deg_to_rad(s.view_deg))
	if look != "":
		for q: Vector2i in high:
			# the mass fades out with distance
			var o := Vector2(q) * T
			var south: Vector2i = q + Vector2i(0, 1)
			var y0 := -float(high[q]) * V * vt
			var y1 := T - (float(high[south]) * V * vt if high.has(south) else 0.0)
			_quad(b, [o + Vector2(0, y0), o + Vector2(T, y0), o + Vector2(T, y1), o + Vector2(0, y1)],
				[_fade(q, 0, 0), _fade(q, 1, 0), _fade(q, 1, 1), _fade(q, 0, 1)])
		for q: Vector2i in s.tiles:
			# walls shade the floor at their foot
			var o := Vector2(q) * T - Vector2(0, float(s.deck_z) * vt)
			var n: bool = not s.tiles.has(q + Vector2i(0, -1))
			var w: bool = not s.tiles.has(q + Vector2i(-1, 0))
			if n:
				_quad(b, [o, o + Vector2(T, 0), o + Vector2(T, 20), o + Vector2(0, 20)], [0.5, 0.5, 0.0, 0.0])
			if w:
				_quad(b, [o, o + Vector2(13, 0), o + Vector2(13, T), o + Vector2(0, T)], [0.42, 0.0, 0.0, 0.42])
			elif not n and not s.tiles.has(q + Vector2i(-1, -1)):
				_quad(b, [o, o + Vector2(13, 0), o + Vector2(13, 20), o + Vector2(0, 20)], [0.4, 0.0, 0.0, 0.0])
		for r: Rect2 in isles:
			_quad(b, [Vector2(r.position.x + 3, r.end.y + 2), r.end + Vector2(3, 2), r.end + Vector2(3, 11), Vector2(r.position.x + 3, r.end.y + 11)], [0.45, 0.45, 0.0, 0.0])
			_quad(b, [Vector2(r.end.x + 2, r.position.y + 3), Vector2(r.end.x + 8, r.position.y + 3), r.end + Vector2(8, 3), r.end + Vector2(2, 3)], [0.4, 0.0, 0.0, 0.4])
	for c in casts:
		var half: Vector2 = c[1] * 0.5
		var off: Vector2 = SUN * float(c[2])
		var pts := PackedVector2Array()
		for k in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			pts.append(half * k)
			pts.append(half * k * 0.92 + off)
		var hull := Geometry2D.convex_hull(pts)
		hull.remove_at(hull.size() - 1)
		_poly(b, c[0] - Vector2(0, (rise(c[0]) + float(s.deck_z)) * vt), hull, 0.4)
	return b

## How dark a corner of a mass tile is: by its distance from the floor.
func _fade(q: Vector2i, x: int, y: int) -> float:
	var last := float((RISE[look] as Array).size())
	var d := 0.0
	var see := 0.0
	for o in [Vector2i(x - 1, y - 1), Vector2i(x, y - 1), Vector2i(x - 1, y), Vector2i(x, y)]:
		d += float(away.get(q + o, last + 1.0)) * 0.25
		see += 0.25 if plain.has(q + o) else 0.0
	var k := clampf((d - 0.6) / (last - 0.4), 0.0, 1.0)
	k *= 0.6 if look in SPACE else 1.0
	return lerpf(float(SHADY[look]), 1.0, k) * (1.0 - 0.48 * see)

func _quad(b: Array, pts: Array, a: Array):
	var i: int = b[0].size()
	for k in range(4):
		b[0].append(pts[k])
		b[1].append(Color(DARK, float(a[k])))
	b[2].append_array(PackedInt32Array([i, i + 1, i + 2, i, i + 2, i + 3]))

## A convex shape with a soft edge.
func _poly(b: Array, at: Vector2, hull: PackedVector2Array, dark: float):
	var n := hull.size()
	if n < 3:
		return
	var i0: int = b[0].size()
	var mid := Vector2.ZERO
	for q in hull:
		mid += q / float(n)
	for q in hull:
		var out := (q - mid).normalized() * 4.0
		b[0].append(at + q - out * 0.4)
		b[1].append(Color(DARK, dark))
		b[0].append(at + q + out)
		b[1].append(Color(DARK, 0.0))
	for i in range(n):
		var j := (i + 1) % n
		if i >= 2:
			b[2].append_array(PackedInt32Array([i0, i0 + (i - 1) * 2, i0 + i * 2]))
		b[2].append_array(PackedInt32Array([i0 + i * 2, i0 + i * 2 + 1, i0 + j * 2 + 1, i0 + i * 2, i0 + j * 2 + 1, i0 + j * 2]))

# ----------------------------------------------------------------- frames

## Into the baked floor (the site's draw_statics).
func draw_fixed(v):
	for m in mass:
		v.put(m[0], m[1], m[2], 1.0, s.tint(s.RUST_SLOT), m[3], m[4])

func step():
	live.queue_redraw()
	if sky != null:
		sky.queue_redraw()

func _draw_live():
	for l in [s.enemies, s.allies, s.hostages]:
		for e in l:
			if not bool(e.get("dead", false)):
				_drop(e.p, 12.0)
	if s.fauna != null:
		for a in s.fauna.beasts:
			if not a.get("deep", false):
				_drop(a.p, float(s.fauna.SPEC[a.kind][4]) * float(a.k))
	for one in [s.crew, s.vip]:
		if not one.is_empty() and not bool(one.get("dead", false)):
			_drop(one.p, 12.0)
	if not s.dead:
		_drop(s.player.p, 12.0)
	for b in s.bots:
		if s.visible_at(b.p, 30.0):
			_drop(b.p, 19.0)
	if not s.beam_st.is_empty():       # cubes are carried about
		for q in s.beam_st.st.cubes:
			_drop(s.SiteBeam.at(q) + Vector2(4, 6), 25.0)
	if prison or not FLOW.has(look):
		return
	var col: Color = FLOW[look]
	for i in range(chans.size()):
		var r: Rect2 = chans[i]
		for k in range(2):
			var u := fposmod(s.t * 0.06 + k * 0.5 + i * 0.17, 1.0)
			var p := Vector2(lerpf(r.position.x, r.end.x, u), r.get_center().y)
			if s.visible_at(p, 50.0):
				live.draw_texture_rect(blob, Rect2(p - Vector2(38, 10), Vector2(76, 20)), false, Color(col, col.a * sin(u * PI)))

func _drop(p: Vector2, r: float):
	if s.visible_at(p, 30.0):
		var c: Vector2 = p + Vector2(2.5, 2.0 - (rise(p) + float(s.deck_z)) * s.vox.view_tan)
		live.draw_texture_rect(blob, Rect2(c.x - r, c.y - r * 0.7, r * 2.0, r * 1.4), false, Color(0, 0, 0, 0.6))

## Stars a long way under the hull: they hardly move as you walk.
func _draw_sky():
	var vs: Vector2 = s.get_viewport_rect().size
	for c in [[Vector2(0.24, 0.3), 0.55, Color(0.16, 0.3, 0.55, 0.16)], [Vector2(0.8, 0.75), 0.6, Color(0.45, 0.2, 0.42, 0.12)]]:
		var r: float = vs.x * float(c[1])
		sky.draw_texture_rect(blob, Rect2((c[0] as Vector2) * vs - Vector2(r, r) * 0.5 - s.cam * 0.08, Vector2(r, r)), false, c[2])
	for i in range(190):
		var h := Vary.cell_hash(i, 7, 77)
		var deep := 0.12 + 0.1 * float(h % 3)
		var p := Vector2(fposmod(float(h % 7919) * 1.37 - s.cam.x * deep, vs.x), fposmod(float(h / 7919 % 6007) * 1.61 - s.cam.y * deep, vs.y))
		var w := 1.0 + float(h % 3) * 0.7
		sky.draw_rect(Rect2(p, Vector2(w, w)), Color(0.8, 0.88, 1.0, 0.25 + 0.5 * float(h / 13 % 10) / 10.0))
