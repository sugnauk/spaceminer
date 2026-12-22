extends RefCounted
## The outside of a base is one solid body: a hub of its own shape and a deck
## that joins the hub, its modules, the landmark and every building, and
## grows a new wing with each one. Models: art/voxel/pipeline/homeport.py.
## Drawn by voxel_world.draw_station.

var g
const CELL := 64.0           # a deck tile, world units
const THICK := 26.0          # its top is level with the flight plane
const ORDER := -1.0e6        # under everything else at the base
const SHADE := ORDER + 2.5e5 # shadows: over the deck, under all that stands on it
const DIRS := [Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 1)]   # east, north, west, south: the bits of a mask
## The hub at each home system (base.gd OPTIONS), and the deck kit it wears.
const HOMES := {0: "yard", 2: "frost", 1: "forge", 20: "rock"}
const OTHERS := ["yard", "frost", "forge"]
const KIT := {"yard": "colony", "frost": "concord", "forge": "clans", "rock": "clans"}
## mask -> [shape, quarter turns anticlockwise as seen in the game]
const SHAPES := {
	0: ["lone", 0], 1: ["end", 0], 2: ["end", 1], 4: ["end", 2], 8: ["end", 3],
	5: ["run", 0], 10: ["run", 1], 3: ["corner", 0], 6: ["corner", 1], 12: ["corner", 2], 9: ["corner", 3],
	7: ["tee", 0], 14: ["tee", 1], 13: ["tee", 2], 11: ["tee", 3], 15: ["full", 0],
}
const LOTS := 13
const BITS := 6              # small things for the gaps beside buildings
const STEP := 10.0           # world units a plinth raises a plot
const COUNT := {"full": 7, "tee": 3, "corner": 2, "run": 3, "end": 2, "lone": 1}

var cache := {}              # planet -> [key, tiles]

func _init(game):
	g = game

func hub_key(wi: int) -> String:
	var si: int = g.db.system_of(wi)
	if HOMES.has(si) and wi == int(g.universe.station_planet(si)):
		return HOMES[si]
	return OTHERS[posmod(hash([wi, "hub"]), OTHERS.size())]

## The hub model at a planet.
func hub_name(wi: int) -> String:
	return "vx_base_" + hub_key(wi)

## Everything that stands on the deck: [centre, half size].
func footing(w: Dictionary, lk: Dictionary, lvl: int) -> Array:
	var vw = g.vworld
	var out: Array = [[Vector2.ZERO, Vector2(125, 125)]]
	if g.vworld.centre_kind() == "hub":
		out.append([g.industry.HUB_CRUSHER, Vector2(44, 40)])
	for b in w.structures:
		if not g.db.struct_by_key[b.key].has("field"):
			var s: Vector2 = vw.layer.size_of(vw.struct_name(b)) if vw.has_struct(b) else Vector2(90, 90)
			out.append([b.p, s * 0.5 + Vector2(10, 10)])
	for i in range(mini(lvl, lk.mods.size())):
		for m in lk.mods[i]:
			out.append([m[1], Vector2(48, 44)])
	for i in range(mini(lk.decor.size(), 1 + lvl)):
		out.append([lk.decor[i][1], Vector2(30, 30)])
	out.append([lk.land_pos, Vector2(88, 72) * float(lk.get("land_sc", 1.0))])
	for f in lk.flank:
		out.append([f[1], Vector2(24, 24)])
	return out

## The deck's tiles and the blocks on them: [centre, model, angle, sort offset,
## height].
func tiles(wi: int, w: Dictionary, lk: Dictionary, lvl: int) -> Array:
	var foot := footing(w, lk, lvl)
	var key := hash([foot, lk.land_pos, hub_key(wi)])
	if cache.has(wi) and cache[wi][0] == key:
		return cache[wi][1]
	var lines: Array = []                        # tubes and tramways, hub to building
	for b in w.structures:
		if not g.db.struct_by_key[b.key].has("field"):
			lines.append(b.p)
	var on := {}
	for f in foot:
		_mark(on, f[0], f[1])
		# a wing from the hub, wide enough to look built rather than hung
		var L: float = (f[0] as Vector2).length()
		for k in range(int(L / 24.0)):
			_mark(on, (f[0] as Vector2) * (k * 24.0 / L), Vector2(38, 38))
	_close(on)
	# no two bases have quite the same edge
	var add: Array = []
	for c in on:
		for d in DIRS:
			var q: Vector2i = c + d
			if not on.has(q) and posmod(hash([wi, q.x, q.y]), 7) == 0:
				add.append(q)
	for q in add:
		on[q] = true
	_close(on)
	var kit: String = KIT[hub_key(wi)]
	var out: Array = []
	for c in on:
		var mask := 0
		for i in range(4):
			if on.has(c + DIRS[i]):
				mask |= 1 << i
		var sh: Array = SHAPES[mask]
		var p := Vector2(c) * CELL
		var h := posmod(hash([wi, c.x, c.y, "tile"]), 1000)
		var n: int = h % int(COUNT[sh[0]])
		var a := -float(sh[1]) * PI * 0.5
		if str(sh[0]) == "full":
			a = float(h / 10 % 4) * PI * 0.5
			if h % 5 == 0:
				n = 0
		# a free plot carries a small block, kept off buildings and their tubes
		var lot := (str(sh[0]) == "full" and h % 9 != 0) or (str(sh[0]) == "tee" and h % 4 != 0)
		for f in foot:
			var r := (p - (f[0] as Vector2)).abs() - (f[1] as Vector2)
			var tall: float = CELL * 0.4 + (18.0 if p.y > (f[0] as Vector2).y else 0.0)
			if maxf(r.x - CELL * 0.4, r.y - tall) < 0.0:
				lot = false
				if r.x < CELL * 0.4 and r.y < CELL * 0.4:
					n = 0
		for l in lines:
			if Geometry2D.get_closest_point_to_segment(p, Vector2.ZERO, l).distance_to(p) < CELL * 0.6:
				lot = false
		if lot:
			n = 0
			# neighbouring plots share a level, so they step up as terraces
			var up := posmod(hash([wi, floori(c.x / 2.0), floori(c.y / 2.0), "level"]), 3) if str(sh[0]) == "full" else 0
			if up > 0:
				out.append([p, "vx_base_plinth_%s_%d" % [kit, up], 0.0, 4.9e5, 0.0])
			out.append([p, "vx_base_lot_%s_%d" % [kit, posmod(h / 9 + c.x * 2 + c.y * 5, LOTS)], float(h / 7 % 4) * PI * 0.5, 5.0e5, up * STEP])
		elif n == 0 or str(sh[0]) != "full":
			for q in range(4):
				var at := p + Vector2(15 if q % 2 == 0 else -15, 15 if q < 2 else -15)
				var hq := posmod(hash([wi, c.x, c.y, q]), 997)
				if hq % 6 != 0 and _clear(at, foot, lines):
					out.append([at, "vx_base_bit_%s_%d" % [kit, hq % BITS if hq % 7 else 1], float(hq / 6 % 4) * PI * 0.5, 5.0e5, 0.0])
		out.append([p, "vx_base_deck_%s_%s%d" % [kit, sh[0], n], a, 0.0, -THICK])
	cache[wi] = [key, out, on]
	return out

## Room for something small here, clear of buildings, their fronts and tubes.
func _clear(p: Vector2, foot: Array, lines: Array) -> bool:
	for f in foot:
		var r := (p - (f[0] as Vector2)).abs() - (f[1] as Vector2)
		if r.x < 6.0 and r.y < (20.0 if p.y > (f[0] as Vector2).y else 4.0):
			return false
	for l in lines:
		if Geometry2D.get_closest_point_to_segment(p, Vector2.ZERO, l).distance_to(p) < 28.0:
			return false
	return true

func _mark(on: Dictionary, c: Vector2, half: Vector2):
	var a := ((c - half) / CELL + Vector2(0.2, 0.2)).round()
	var b := ((c + half) / CELL - Vector2(0.2, 0.2)).round()
	for x in range(int(a.x), int(b.x) + 1):
		for y in range(int(a.y), int(b.y) + 1):
			on[Vector2i(x, y)] = true

## Close slits, notches and courtyards, so the body reads as one shape.
func _close(on: Dictionary):
	var lo := Vector2i(999, 999)
	var hi := -lo
	for c in on:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	var more := true
	while more:
		more = false
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				var c := Vector2i(x, y)
				if on.has(c):
					continue
				var e: bool = on.has(c + DIRS[0])
				var n: bool = on.has(c + DIRS[1])
				var w: bool = on.has(c + DIRS[2])
				var s: bool = on.has(c + DIRS[3])
				if (e and w) or (n and s):
					on[c] = true
					more = true
	# courtyards: whatever open space cannot reach from outside
	var out := {}
	var todo: Array = [lo - Vector2i.ONE]
	out[todo[0]] = true
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in DIRS:
			var q: Vector2i = c + d
			if q.x < lo.x - 1 or q.y < lo.y - 1 or q.x > hi.x + 1 or q.y > hi.y + 1 or on.has(q) or out.has(q):
				continue
			out[q] = true
			todo.append(q)
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			if not out.has(Vector2i(x, y)):
				on[Vector2i(x, y)] = true

## Is this spot over the deck?
func under(wi: int, p: Vector2) -> bool:
	return cache.has(wi) and cache[wi][2].has(Vector2i((p / CELL).round()))

func draw(v, wi: int, w: Dictionary, lk: Dictionary, lvl: int):
	for t in tiles(wi, w, lk, lvl):
		var p: Vector2 = t[0]
		if g.drawer.visible(p, 80.0):
			v.put(t[1], p, t[2], 1.0, g.vworld.liv, t[4], ORDER + t[3] + p.y)
			if t[3] > 0.0:
				v.shadow(t[1], p, t[2], 1.0, SHADE, 0.0, t[4])
