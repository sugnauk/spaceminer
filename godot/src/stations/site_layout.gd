extends RefCounted
## On-foot site maps (derelicts, corporate facilities, bunkers, outposts,
## cave hideouts and the Gravelock prison). Plans the floor as data;
## derelict.gd carves, walls, furnishes and populates it.
##
## Each theme has its own shape, so no two kinds of site read alike and none
## of them is a grid of boxes:
## - cave (and the prison): caverns with wandering, uneven rims scattered
##   through the rock, joined by winding tunnels of changing width, a few dead
##   end pockets, the whole rim roughened. The prison keeps its cell block and
##   the rooms beside it as poured concrete boxes with straight tunnels.
## - derelict: a ring-and-spoke station. A hub in the middle, modules strung
##   round a ring corridor, spokes out from the hub (some through a small
##   room on the way), a docking pod with the airlock under the ring. One or
##   two ring sections are blown out: the corridor stops in torn stubs.
## - facility: a corporate floor round a big atrium. An angled loop corridor
##   runs round the atrium, offices of all sizes line the outside of it, the
##   corner suites open only through their neighbours.
## - bunker: trench lines across the ground, zigzagging with traverses,
##   blockhouses on them, dugouts behind them, zigzag communication trenches
##   between, the command bunker past the last line. Dug, not built: the
##   trench sides wander and swell, blockhouses and dugouts sit in an earth
##   bank round their floor, the rims are roughened; only the entry and the
##   command bunker are clean concrete.
## - outpost: open yards with uneven edges and prefab huts standing in and
##   round them, each with one door onto the yard, a landing pad below.
##
## Every room still has a rect (r), all of it floor, that the furnishing,
## guards and objectives use; the floor round it can be any shape. Rooms join
## along links (pairs of rooms), the start is near the bottom and the goal
## is the room furthest from it along the links.

## Base site size (tiles) by tier: Easy, Hard, then Veteran and Elite.
const SIZES := [Vector2i(63, 45), Vector2i(84, 45), Vector2i(84, 60)]

## Per theme: room kinds, the big room's kind, the start's kind, and the
## built-room shapes (cut: chance of a caved-in corner, split: a partition,
## cols: thick columns; see _shape).
const THEMES := {
	"derelict": {"cut": 0.45, "split": 0.1, "cols": 0.3,
		"kinds": ["hab", "cargo", "mess", "med", "engine", "cargo", "hab"], "hall": "hub", "start": "airlock"},
	"facility": {"cut": 0.0, "split": 0.35, "cols": 0.15,
		"kinds": ["office", "server", "lab", "security", "office", "server"], "hall": "atrium", "start": "lobby"},
	"bunker": {"cut": 0.15, "split": 0.1, "cols": 0.2,
		"kinds": ["barracks", "armory", "store", "relay", "barracks", "store"], "hall": "command", "start": "entry"},
	"outpost": {"cut": 0.0, "split": 0.0, "cols": 0.0,
		"kinds": ["store", "hab", "mess", "store", "hab"], "hall": "yard", "start": "dock"},
	# missions pass 2: an outlaw hideout dug into an asteroid (derelict.gd
	# cave_reskin() swaps in the prison kit's rock)
	"cave": {"cut": 0.0, "split": 0.0, "cols": 0.0,
		"kinds": ["store", "barracks", "mine", "mess", "store", "mine"], "hall": "command", "start": "entry"},
	# Gravelock prison (stations/prison.gd names the rooms itself)
	"prison": {"cut": 0.0, "split": 0.0, "cols": 0.0,
		"kinds": ["mine", "mine", "mess", "mine"], "hall": "mine", "start": "cellblock"},
}

## Which theme a contract type plays out in.
static func theme_of(type: String) -> String:
	match type:
		"core", "vault", "assassin":
			return "facility"
		"raid", "strike":
			return "bunker"
		"defend":
			return "outpost"
		"bounty", "hostage":
			return "cave"          # outlaws hole up in asteroid caves
		"prison":
			return "prison"
		"beam":
			return "lab"           # field engineering: a laser mirror chamber (site_beam.gd)
	return "derelict"

## Site size for a tier (tiles across, tiles down).
static func size_of(tier: int, rng: RandomNumberGenerator) -> Vector2i:
	if tier <= 2:
		return SIZES[0]
	if tier == 3:
		return SIZES[1] if rng.randf() < 0.65 else Vector2i(63, 60)
	return SIZES[2]

## The plan: {w, h, theme, rooms: [{r, kind, big}], tiles: {Vector2i: 1},
## doors: [Vector2i], start, goal, dist: [hops from the start], links,
## breaches: [Vector2] (the torn ends of a derelict's blown-out ring, tile
## units)}. arena: the size of the last room, for a boss who needs one.
static func plan(theme: String, tier: int, rng: RandomNumberGenerator, arena := Vector2i.ZERO) -> Dictionary:
	var th: Dictionary = THEMES.get(theme, THEMES.derelict)
	var sz := size_of(tier, rng)
	var b := {"w": sz.x, "h": sz.y, "theme": theme, "tier": tier, "rooms": [], "tiles": {}, "doors": [],
		"links": {}, "start": 0, "breaches": [], "calm": {}, "rough": 0.0, "rough_near": [], "pockets": [], "arena": arena}
	match theme:
		"cave", "prison":
			_cave(b, rng)
		"facility":
			_facility(b, rng)
		"bunker":
			_bunker(b, rng)
		"outpost":
			_outpost(b, rng)
		_:
			_ring(b, rng)
	if arena != Vector2i.ZERO and theme != "bunker":
		_annex(b, arena)
	return _finish(b, th, rng)

## A hall of its own above everything else, for a boss who needs one
## (onfoot/duel.gd): the rest moves down, and one way leads up to it from the
## room nearest the top.
static func _annex(b: Dictionary, arena: Vector2i):
	var by := Vector2i(0, arena.y + 5)
	var moved := {}
	for t in b.tiles:
		moved[t + by] = 1
	b.tiles = moved
	for rm in b.rooms:
		rm.r = Rect2i((rm.r as Rect2i).position + by, (rm.r as Rect2i).size)
	b.doors = b.doors.map(func(q): return q + by)
	b.breaches = b.breaches.map(func(q): return q + Vector2(by))
	b.rough_near = b.rough_near.map(func(q): return q + Vector2(by))
	for pk in b.pockets:
		pk.mouth = (pk.mouth as Vector2) + Vector2(by)
		pk.end = (pk.end as Vector2) + Vector2(by)
	b.h = int(b.h) + by.y
	var near := 0
	for i in range(b.rooms.size()):
		if i != int(b.start) and (near == int(b.start) or (b.rooms[i].r as Rect2i).position.y < (b.rooms[near].r as Rect2i).position.y):
			near = i
	var c := _c(b.rooms[near].r)
	var r := _inside(Rect2i(Vector2i(int(c.x) - arena.x / 2, 2), arena), int(b.w), int(b.h))
	b.annex = b.rooms.size()
	b.rooms.append({"r": r, "kind": "", "big": false})
	b.calm[b.annex] = true
	_carve(b.tiles, r)
	_doors(b, b.annex, near, _seg(b.tiles, Vector2(c.x, _c(r).y), c, 3))
	_link(b, b.annex, near)

# ------------------------------------------------------------- the themes

## Caverns scattered through the rock, joined by winding tunnels.
static func _cave(b: Dictionary, rng: RandomNumberGenerator):
	var w: int = b.w
	var h: int = b.h
	var tier: int = b.tier
	var prison: bool = b.theme == "prison"
	var want: int = [6, 6, 6, 7, 9, 10][clampi(tier, 0, 5)] + (2 if prison else 0)
	var nbig := 1 + (1 if tier >= 4 else 0)
	var ch: Array = []
	var s0 := 0.86 if tier <= 2 or prison else 1.0
	for scale in [s0, s0 * 0.92, s0 * 0.85, s0 * 0.78]:
		ch = []
		for k in range(want):
			var big: bool = k >= 1 and k <= nbig
			var ex: float = rng.randf_range(8.5, 10.5)
			var ey: float = rng.randf_range(6.3, 7.8)
			if k == 0 and prison:
				ex = 10.5
				ey = 6.5
			elif big:
				ex = rng.randf_range(12.0, 14.0)
				ey = rng.randf_range(8.5, 10.0)
			if k > 0:
				ex *= scale
				ey *= scale
			var best = null
			var bd := -1.0
			for attempt in range(40):
				var mx := ex * 1.2 + 2.0
				var my := ey * 1.2 + 2.0
				if mx * 2.0 >= w or my * 2.0 >= h:
					break
				var c := Vector2(rng.randf_range(mx, w - mx), h - my if k == 0 else rng.randf_range(my, h - my))
				var box := _ebox(c, ex, ey)
				var md := 1e9
				var fits := true
				for o in ch:
					if box.grow(1.5).intersects(_ebox(o.c, o.ex, o.ey)):
						fits = false
						break
					md = minf(md, c.distance_to(o.c))
				if fits and md > bd:
					best = c
					bd = md
			if best != null:
				ch.append({"c": best, "ex": ex, "ey": ey, "big": big})
		if ch.size() >= want - 1:
			break
	# rooms: the core rect of each cavern
	for o in ch:
		var half := Vector2(maxf(4.5, o.ex * 0.52), maxf(3.5, o.ey * 0.52))
		if prison and b.rooms.is_empty():
			half = Vector2(o.ex, o.ey)
		var r := Rect2i(Vector2i((o.c - half).round()), Vector2i((half * 2.0).round()))
		b.rooms.append({"r": r, "kind": "", "big": o.big})
	# links: the shortest tunnels that don't run through a third cavern,
	# as a spanning tree plus a loop or two
	var cand: Array = []
	var cross: Array = []
	# a hideout's way in is one tunnel from the entry cavern: it opens only on
	# its nearest neighbour (the prison's cell block opens on more, below)
	var hub := prison and ch.size() >= 7
	var first := 0 if hub else 1
	for i in range(first, ch.size()):
		for j in range(i + 1, ch.size()):
			var e := [i, j, (ch[i].c as Vector2).distance_to(ch[j].c)]
			var clear := true
			for k in range(ch.size()):
				if k != i and k != j and _seg_hits(ch[i].c, ch[j].c, _ebox(ch[k].c, ch[k].ex, ch[k].ey)):
					clear = false
					break
			(cand if clear else cross).append(e)
	var edges := _tree(ch.size(), cand, cross, rng, 1 + (1 if tier >= 4 else 0))
	if not hub and ch.size() > 1:
		var nb := 1
		for j in range(2, ch.size()):
			if (ch[j].c as Vector2).distance_to(ch[0].c) < (ch[nb].c as Vector2).distance_to(ch[0].c):
				nb = j
		edges.append([0, nb, (ch[nb].c as Vector2).distance_to(ch[0].c)])
	if hub:
		# the cell block opens on three rooms (commissary, mess, the tunnels)
		var deg := edges.filter(func(e): return int(e[0]) == 0 or int(e[1]) == 0).size()
		for e in cand:
			if deg >= 3:
				break
			if (int(e[0]) == 0 or int(e[1]) == 0) and not edges.has(e):
				edges.append(e)
				deg += 1
	for e in edges:
		_link(b, e[0], e[1])
	var dist := _hops(b.rooms.size(), b.links, 0)
	# the prison's cell block and the rooms beside it are poured concrete
	if prison:
		for i in range(ch.size()):
			if int(dist[i]) <= 1:
				b.calm[i] = true
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi()
	nz.frequency = 0.9
	for i in range(ch.size()):
		if b.calm.has(i):
			_carve(b.tiles, b.rooms[i].r)
			_chamfer(b.tiles, b.rooms[i].r, 2)
		else:
			_cavern(b.tiles, ch[i].c, ch[i].ex, ch[i].ey, nz)
			_carve(b.tiles, b.rooms[i].r)
	var tz := FastNoiseLite.new()
	tz.seed = rng.randi()
	tz.frequency = 0.07
	for e in edges:
		var i: int = e[0]
		var j: int = e[1]
		var calm: bool = b.calm.has(i) and b.calm.has(j)
		var pts: Array
		if calm or (prison and (b.calm.has(i) or b.calm.has(j))):
			pts = _seg(b.tiles, _c(b.rooms[i].r), _c(b.rooms[j].r), 3)
		else:
			pts = _tunnel(b.tiles, ch[i].c, ch[j].c, 1.25, 2.1, 3.5, tz, rng)
		_doors(b, i, j, pts)
	# dead-end pockets off the caverns
	for k in range(2 + (1 if tier >= 4 else 0)):
		_pocket(b, ch, tz, rng)
	b.rough = 0.42

## A ring-and-spoke station: hub, ring of modules, spokes, an airlock pod
## below, and blown-out ring sections.
static func _ring(b: Dictionary, rng: RandomNumberGenerator):
	var w: int = b.w
	var tier: int = b.tier
	b.h = int(b.h) + 6
	var h: int = b.h
	var c := Vector2(w * 0.5, (h - 6) * 0.5 + 0.5)
	var rx := w * 0.5 - 8.5
	var ry := (h - 6) * 0.5 - 6.0
	var m := 6 if tier <= 2 else (7 if tier == 3 else 8)
	# the hub
	var hs := Vector2i(13, 9) if tier <= 2 else Vector2i(15, 11)
	var hub := Rect2i(Vector2i((c - Vector2(hs) * 0.5).round()), hs)
	b.rooms.append({"r": hub, "kind": "hub", "big": true})
	_carve(b.tiles, hub)
	_chamfer(b.tiles, hub, 3)
	# modules round the ring, the first straight below the hub
	var ang: Array = []
	var mods: Array = []
	for k in range(m):
		var a := PI * 0.5 + TAU * k / m + (rng.randf_range(-0.12, 0.12) * TAU / m if k > 0 else 0.0)
		ang.append(a)
		var p := c + Vector2(cos(a) * rx, sin(a) * ry)
		var ms := Vector2i(rng.randi_range(10, 12), rng.randi_range(7, 8))
		var r := Rect2i(Vector2i((p - Vector2(ms) * 0.5).round()), ms)
		r = _inside(r, w, h)
		for o in mods:
			while r.grow(1).intersects(b.rooms[o].r) and r.size.x > 9:
				r = Rect2i(r.position + Vector2i(1, 0), r.size - Vector2i(2, 0))
		mods.append(b.rooms.size())
		b.rooms.append({"r": r, "kind": "", "big": false})
	# the airlock pod under the bottom module
	var m0: Rect2i = b.rooms[mods[0]].r
	var pod := Rect2i(Vector2i(int(c.x) - 4, h - 8), Vector2i(9, 6))
	var pi: int = b.rooms.size()
	b.rooms.append({"r": pod, "kind": "airlock", "big": false})
	b.start = pi
	_carve(b.tiles, pod)
	_chamfer(b.tiles, pod, 2)
	_doors(b, pi, mods[0], _seg(b.tiles, _c(pod), _c(m0), 3))
	_link(b, pi, mods[0])
	# blown-out ring sections (never next to the airlock's module)
	var nb := 1 if tier <= 2 else 2
	var broken := {}
	var tries := 0
	while broken.size() < nb and tries < 20:
		tries += 1
		var k := rng.randi_range(1, m - 2)
		if not broken.has(k) and not broken.has(k - 1) and not broken.has(k + 1):
			broken[k] = true
	# spokes: evenly round, never to the airlock's module
	var ns := 3 if tier <= 2 else 4
	var spoked := {}
	var off := rng.randi_range(0, m - 1)
	for s in range(ns):
		var k := (off + int(round(float(s) * m / ns))) % m
		if k == 0:
			k = 1 if not spoked.has(1) else m - 1
		spoked[k] = true
	# every module touching a breach keeps a spoke, so nothing is cut off
	for k in broken:
		spoked[k] = true
		spoked[(k + 1) % m] = true
	spoked.erase(0)
	# ring sections
	for k in range(m):
		var a0: float = ang[k]
		var a1: float = ang[(k + 1) % m] if k + 1 < m else float(ang[0]) + TAU
		var pts: Array = []
		var steps := 24
		for s in range(steps + 1):
			var a := lerpf(a0, a1, float(s) / steps)
			pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		var ia: int = mods[k]
		var ib: int = mods[(k + 1) % m]
		if broken.has(k):
			# torn stubs from each end, a breach in the middle
			var cut := rng.randi_range(6, 8)
			var line: Array = []
			for s in range(cut):
				line += _seg(b.tiles, pts[s], pts[s + 1], 3)
			_doors(b, ia, -1, line)
			line = []
			for s in range(steps, steps - cut, -1):
				line += _seg(b.tiles, pts[s], pts[s - 1], 3)
			_doors(b, ib, -1, line)
			for q in [pts[cut], pts[steps - cut]]:
				b.breaches.append(q)
				b.rough_near.append(q)
		else:
			var line: Array = []
			for s in range(steps):
				line += _seg(b.tiles, pts[s], pts[s + 1], 3)
			_doors(b, ia, ib, line)
			_link(b, ia, ib)
	# spokes, some through a small room halfway
	var mids := 0 if tier <= 2 else (1 if tier == 3 else 2)
	for k in spoked:
		var mi: int = mods[k]
		var mc := _c(b.rooms[mi].r)
		var hc := _c(hub)
		var placed := false
		if mids > 0:
			var mp := hc.lerp(mc, 0.52)
			var rr := Rect2i(Vector2i((mp - Vector2(4.5, 3.5)).round()), Vector2i(9, 7))
			var free := true
			for o in b.rooms:
				if rr.grow(1).intersects(o.r):
					free = false
					break
			if free:
				var ri: int = b.rooms.size()
				b.rooms.append({"r": rr, "kind": "", "big": false})
				_carve(b.tiles, rr)
				_doors(b, 0, ri, _seg(b.tiles, hc, _c(rr), 3))
				_doors(b, ri, mi, _seg(b.tiles, _c(rr), mc, 3))
				_link(b, 0, ri)
				_link(b, ri, mi)
				mids -= 1
				placed = true
		if not placed:
			_doors(b, 0, mi, _seg(b.tiles, hc, mc, 3))
			_link(b, 0, mi)
	for k in mods:
		_carve(b.tiles, b.rooms[k].r)
		_chamfer(b.tiles, b.rooms[k].r, 2)
	b.rough = 0.3

## A corporate floor: a big atrium, an angled loop corridor round it,
## offices of all sizes outside the loop.
static func _facility(b: Dictionary, rng: RandomNumberGenerator):
	var w: int = b.w
	var h: int = b.h
	var hf := rng.randf_range(0.21, 0.26) if h < 50 else rng.randf_range(0.27, 0.33)
	var asz := Vector2i(int(round(w * rng.randf_range(0.27, 0.33))), int(round(h * hf)))
	asz = Vector2i(asz.x | 1, asz.y | 1)
	var ac := Vector2i(w / 2 + rng.randi_range(-2, 2), h / 2 + rng.randi_range(-1, 1))
	var atr := Rect2i(ac - asz / 2, asz)
	b.rooms.append({"r": atr, "kind": "atrium", "big": true})
	if rng.randf() < 0.5:
		_cavern(b.tiles, _c(atr), asz.x * 0.62, asz.y * 0.64, null)
	_carve(b.tiles, atr)
	_chamfer(b.tiles, atr, 3)
	# the loop: three tiles wide, two tiles of wall off the atrium, corners
	# cut at 45 degrees
	var gap := 2
	var lo := atr.grow(gap + 2)          # the loop's centre line
	var k := 4
	var corners := [Vector2(lo.position.x + k, lo.position.y), Vector2(lo.end.x - k, lo.position.y),
		Vector2(lo.end.x, lo.position.y + k), Vector2(lo.end.x, lo.end.y - k),
		Vector2(lo.end.x - k, lo.end.y), Vector2(lo.position.x + k, lo.end.y),
		Vector2(lo.position.x, lo.end.y - k), Vector2(lo.position.x, lo.position.y + k)]
	for i in range(corners.size()):
		_seg(b.tiles, corners[i], corners[(i + 1) % corners.size()], 3)
	var outer := lo.grow(2)              # loop floor ends inside this
	# glass doors from the atrium out to the loop, two to four sides
	var sides := [0, 1, 2, 3]
	sides.shuffle()
	var nd := rng.randi_range(2, 4)
	var acen := _c(atr)
	for s in sides.slice(0, nd):
		var d: Vector2 = [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)][s]
		var p0 := acen + Vector2(d.x * (asz.x * 0.5 - 1.0), d.y * (asz.y * 0.5 - 1.0))
		var p1 := acen + Vector2(d.x * (lo.size.x * 0.5), d.y * (lo.size.y * 0.5))
		_seg(b.tiles, p0, p1, 3)
		b.doors.append(Vector2i((p0 + d * 2.0).floor()))
	# offices: four bands outside the loop, filled left to right (top and
	# bottom bands run the full width; their corner suites have no loop door)
	var bands := [
		{"side": 0, "r": Rect2i(2, 2, w - 4, outer.position.y - 3)},
		{"side": 1, "r": Rect2i(2, outer.end.y + 1, w - 4, h - outer.end.y - 3)},
		{"side": 2, "r": Rect2i(2, outer.position.y, outer.position.x - 3, outer.size.y)},
		{"side": 3, "r": Rect2i(outer.end.x + 1, outer.position.y, w - outer.end.x - 3, outer.size.y)}]
	var lobby := -1
	for bd in bands:
		var br: Rect2i = bd.r
		var side: int = bd.side
		var vert := side >= 2
		var along := br.size.y if vert else br.size.x
		var depth := br.size.x if vert else br.size.y
		if depth < 7 or along < 9:
			continue
		var row: Array = []
		var x := 0
		while x + 9 <= along:
			var len := mini(rng.randi_range(9, 15), along - x)
			if along - x - len < 9 and along - x - len > 0:
				len = along - x                 # the last office takes the rest
			var dep := clampi(depth - rng.randi_range(0, 3), 7, depth)
			var r: Rect2i
			if vert:
				r = Rect2i(br.end.x - dep if side == 2 else br.position.x, br.position.y + x, dep, len)
			else:
				r = Rect2i(br.position.x + x, br.end.y - dep if side == 0 else br.position.y, len, dep)
			var ri: int = b.rooms.size()
			b.rooms.append({"r": r, "kind": "", "big": false})
			_carve(b.tiles, r)
			row.append(ri)
			x += len + 1
		# doors onto the loop, from every office that faces it
		for ri in row:
			var r: Rect2i = b.rooms[ri].r
			var faces: bool
			if vert:
				faces = true
			else:
				faces = r.end.x > outer.position.x + 2 and r.position.x < outer.end.x - 2
			if not faces:
				continue
			var p: Vector2
			var q: Vector2
			if vert:
				var y := clampi(rng.randi_range(r.position.y + 2, r.end.y - 3), outer.position.y + 1, outer.end.y - 2)
				p = Vector2(r.end.x - 1 if side == 2 else r.position.x, y) + Vector2(0.5, 0.5)
				q = Vector2(lo.position.x if side == 2 else lo.end.x, y) + Vector2(0.5, 0.5)
			else:
				var xx := clampi(rng.randi_range(r.position.x + 2, r.end.x - 3), outer.position.x + k, outer.end.x - k - 1)
				p = Vector2(xx, r.end.y - 1 if side == 0 else r.position.y) + Vector2(0.5, 0.5)
				q = Vector2(xx, lo.position.y if side == 0 else lo.end.y) + Vector2(0.5, 0.5)
			var pts := _seg(b.tiles, p, q, 2)
			_doors(b, ri, -1, pts)
			_link(b, ri, 0)
			if side == 1 and (lobby < 0 or absf(_c(r).x - w * 0.5) < absf(_c(b.rooms[lobby].r).x - w * 0.5)):
				lobby = ri
		# doors between neighbours along the band: always for a suite with
		# no loop door, now and then for the rest
		for n in range(row.size() - 1):
			var ra: Rect2i = b.rooms[row[n]].r
			var rb: Rect2i = b.rooms[row[n + 1]].r
			var lone: bool = not _linked(b, row[n], 0) or not _linked(b, row[n + 1], 0)
			if not lone and rng.randf() > 0.35:
				continue
			var p: Vector2
			var q: Vector2
			if vert:
				var lo2 := maxi(ra.position.x, rb.position.x) + 1
				var hi2 := mini(ra.end.x, rb.end.x) - 3
				if hi2 < lo2:
					continue
				var xx := rng.randi_range(lo2, hi2)
				p = Vector2(xx + 1, ra.end.y - 1)
				q = Vector2(xx + 1, rb.position.y + 1)
			else:
				var lo2 := maxi(ra.position.y, rb.position.y) + 1
				var hi2 := mini(ra.end.y, rb.end.y) - 3
				if hi2 < lo2:
					continue
				var yy := rng.randi_range(lo2, hi2)
				p = Vector2(ra.end.x - 1, yy + 1)
				q = Vector2(rb.position.x + 1, yy + 1)
			var pts := _seg(b.tiles, p, q, 2)
			_doors(b, row[n], row[n + 1], pts)
			_link(b, row[n], row[n + 1])
	if lobby < 0:
		lobby = 1 if b.rooms.size() > 1 else 0
	b.start = lobby
	b.rooms[lobby].kind = "lobby"
	b.rough = 0.0

## Trench lines with blockhouses, dugouts and zigzag communication trenches.
static func _bunker(b: Dictionary, rng: RandomNumberGenerator):
	var w: int = b.w
	var h: int = b.h
	var lines := 2 if h < 60 else 3
	# dug ground, not poured walls: trench sides that wander, blockhouses and
	# dugouts in an earth bank round their floor
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi()
	nz.frequency = 0.9
	# the entry bunker at the bottom, the command bunker at the top
	var ent := Rect2i(rng.randi_range(6, w - 17), h - 9, 11, 7)
	b.rooms.append({"r": ent, "kind": "entry", "big": false})
	var cs := Vector2i(rng.randi_range(14, 17), 9)
	if b.arena != Vector2i.ZERO:
		cs = b.arena                    # a boss who needs the room (onfoot/duel.gd)
	var cmd := Rect2i(rng.randi_range(6, w - cs.x - 6), 2, cs.x, cs.y)
	b.rooms.append({"r": cmd, "kind": "command", "big": true})
	b.start = 0
	var top := cmd.end.y + 5
	var bot := ent.position.y - 5
	var line_rooms: Array = []
	var line_y: Array = []
	for li in range(lines):
		var y := int(round(lerpf(bot, top, float(li) / maxf(1.0, lines - 1)))) if lines > 1 else (top + bot) / 2
		if lines == 2:
			y = int(round(lerpf(bot - 1, top + 1, float(li))))
		line_y.append(y)
		# the line: a square wave of fire bays and traverses
		var pts: Array = [Vector2(3, y)]
		var x := 3.0
		var up := rng.randf() < 0.5
		while x < w - 4:
			var run := rng.randf_range(4.0, 7.0)
			x = minf(x + run, w - 4)
			var yy := float(y) + (-2.0 if up else 2.0)
			pts.append(Vector2(x, pts.back().y))
			if x < w - 4:
				if rng.randf() < 0.3:
					x = minf(x + 2.0, w - 4)          # a slanted traverse now and then
				pts.append(Vector2(x, yy))
			up = not up
		for i in range(pts.size() - 1):
			_tunnel(b.tiles, pts[i] + Vector2(0.5, 0.5), pts[i + 1] + Vector2(0.5, 0.5), 1.0, 1.45, 0.6, nz, rng)
		# blockhouses on the line
		var nbh := 2 if w < 80 else 3
		var row: Array = []
		for k in range(nbh):
			var cx := int(round(lerpf(w * 0.18, w * 0.82, (k + 0.5) / nbh + rng.randf_range(-0.08, 0.08))))
			var bs := Vector2i(rng.randi_range(8, 10), rng.randi_range(6, 7))
			var r := Rect2i(cx - bs.x / 2, y - bs.y / 2, bs.x, bs.y)
			row.append(b.rooms.size())
			b.rooms.append({"r": r, "kind": "", "big": false})
			_carve(b.tiles, r)
			_cavern(b.tiles, _c(r), r.size.x * 0.5 + 2.6, r.size.y * 0.5 + 2.2, nz)
			for d in [Vector2(-1, 0), Vector2(1, 0)]:
				b.doors.append(Vector2i(_c(r) + d * (bs.x * 0.5 + 0.5)))
		for k in range(row.size() - 1):
			_link(b, row[k], row[k + 1])
		line_rooms.append(row)
		# a dugout behind the line (the enemy side is up)
		if rng.randf() < 0.75:
			var bh: Rect2i = b.rooms[row[rng.randi() % row.size()]].r
			var dx := bh.position.x + rng.randi_range(-12, 12)
			var dg := _inside(Rect2i(dx, y + 6, 7, 5), w, h)
			var free := true
			for o in b.rooms:
				if dg.grow(2).intersects(o.r):
					free = false
			if free and dg.end.y < bot + 1 + (0 if li == 0 else 99):
				var di: int = b.rooms.size()
				b.rooms.append({"r": dg, "kind": "", "big": false})
				_carve(b.tiles, dg)
				_cavern(b.tiles, _c(dg), dg.size.x * 0.5 + 2.4, dg.size.y * 0.5 + 2.2, nz)
				_doors(b, di, -1, _zig(b.tiles, _c(dg), Vector2(_c(dg).x + rng.randf_range(-3, 3), y + 0.5), 2, rng, nz))
				_link(b, di, _nearest(b, row, _c(dg)))
	# communication trenches: entry -> first line, line -> line, last -> command
	var chain: Array = [[0]] + line_rooms + [[1]]
	var to_cmd: Array = []
	var ys: Array = [ent.position.y] + line_y + [cmd.end.y - 1]
	for li in range(chain.size() - 1):
		var n := 1 if li == 0 or li == chain.size() - 2 else rng.randi_range(1, 2)
		for k in range(n):
			var a_room: int
			var b_room: int
			var pa: Vector2
			var pb: Vector2
			if li == 0:
				a_room = 0
				pa = _c(ent)
				pb = Vector2(clampf(pa.x + rng.randf_range(-8, 8), 4, w - 5), float(ys[1]) + 0.5)
				b_room = _nearest(b, chain[1], pb)
			elif li == chain.size() - 2:
				b_room = 1
				pb = _c(cmd)
				pa = Vector2(clampf(pb.x + rng.randf_range(-8, 8), 4, w - 5), float(ys[li]) + 0.5)
				a_room = _nearest(b, chain[li], pa)
			else:
				var x0 := rng.randf_range(w * 0.1, w * 0.9)
				pa = Vector2(x0, float(ys[li]) + 0.5)
				pb = Vector2(clampf(x0 + rng.randf_range(-10, 10), 4, w - 5), float(ys[li + 1]) + 0.5)
				a_room = _nearest(b, chain[li], pa)
				b_room = _nearest(b, chain[li + 1], pb)
			var pts := _zig(b.tiles, pa, pb, 3 if li == 0 or li == chain.size() - 2 else 2, rng, nz)
			if b_room == 1:
				to_cmd.append(pts)
			_doors(b, a_room, b_room, pts)
			_link(b, a_room, b_room)
	_carve(b.tiles, ent)
	_chamfer(b.tiles, ent, 2)
	# the command bunker stands in a band of solid ground: the earth banks
	# stop short of it and each trench comes in through one straight cut
	var apron := cmd.grow(2)
	for y in range(apron.position.y, apron.end.y):
		for x in range(apron.position.x, apron.end.x):
			b.tiles.erase(Vector2i(x, y))
	b.doors = b.doors.filter(func(d): return not apron.has_point(d))
	for pts in to_cmd:
		var out := Vector2.INF
		for p in pts:
			if not Rect2(cmd.grow(4)).has_point(p):
				out = p
		if out != Vector2.INF:
			_doors(b, 1, -1, _seg(b.tiles, _c(cmd), out, 3))
	_carve(b.tiles, cmd)
	_chamfer(b.tiles, cmd, 2)
	# the entry and the command bunker are poured concrete: no ragged edges
	b.calm[0] = true
	b.calm[1] = true
	b.rough = 0.2

## Open yards with ragged edges, prefab huts in and round them, a pad below.
static func _outpost(b: Dictionary, rng: RandomNumberGenerator):
	var w: int = b.w
	var h: int = b.h
	var tier: int = b.tier
	var ny := 2 if w < 80 else 3
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi()
	nz.frequency = 0.9
	var yards: Array = []
	var area := Rect2i(3, 3, w - 6, h - 14)
	for k in range(ny):
		var c := Vector2(area.position.x + area.size.x * (k + 0.5) / ny + rng.randf_range(-3, 3),
			area.position.y + area.size.y * 0.5 + rng.randf_range(-3, 3))
		var ex := area.size.x * 0.5 / ny + rng.randf_range(1.0, 4.0)
		var ey := area.size.y * 0.42 + rng.randf_range(-1.0, 2.0)
		_cavern(b.tiles, c, ex, ey, nz)
		# a second lobe so no yard is a plain oval
		var lobe := c + Vector2(rng.randf_range(-ex, ex) * 0.5, rng.randf_range(-ey, ey) * 0.6)
		_cavern(b.tiles, lobe, ex * rng.randf_range(0.5, 0.7), ey * rng.randf_range(0.6, 0.8), nz)
		var r := Rect2i(Vector2i((c - Vector2(7, 4.5)).round()), Vector2i(14, 9))
		yards.append(b.rooms.size())
		b.rooms.append({"r": r, "kind": "yard", "big": true})
		if k > 0:
			_seg(b.tiles, _c(b.rooms[yards[k - 1]].r), c, 5)
			_link(b, yards[k - 1], yards[k])
	# the landing pad, joined to the nearest yard by a wide apron
	var pad := Rect2i(rng.randi_range(8, w - 22), h - 10, 14, 8)
	var pi: int = b.rooms.size()
	b.rooms.append({"r": pad, "kind": "dock", "big": false})
	b.start = pi
	var py := _nearest(b, yards, _c(pad))
	var apron := _seg(b.tiles, _c(pad), _c(b.rooms[py].r), 4)
	_doors(b, pi, py, apron)
	_link(b, pi, py)
	# huts: each one a closed box with a door on the way to its yard
	var want := 5 if tier <= 2 else (7 if tier == 3 else 9)
	var huts: Array = []
	var paths: Array = [[_c(pad), _c(b.rooms[py].r)]]
	for k in range(want):
		var best = null
		var bd := -1.0
		for attempt in range(40):
			var sz := Vector2i(rng.randi_range(9, 12), rng.randi_range(7, 9))
			var r := Rect2i(rng.randi_range(3, w - sz.x - 3), rng.randi_range(3, h - sz.y - 12), sz.x, sz.y)
			var yi := _nearest(b, yards, _c(r))
			var to := _c(b.rooms[yi].r)
			var fits := true
			for o in b.rooms:
				if r.grow(3).intersects(o.r):
					fits = false
					break
			if fits:
				for pth in paths:
					if _seg_hits(pth[0], pth[1], Rect2(r.grow(2))):
						fits = false
						break
			if fits:
				for hi in huts:
					if _seg_hits(_c(r), to, Rect2(b.rooms[hi].r.grow(2))):
						fits = false
						break
			if not fits:
				continue
			# spread out: furthest from the other huts and the yards' middles
			var md := 1e9
			for o in b.rooms:
				md = minf(md, _c(r).distance_to(_c(o.r)))
			if md > bd:
				bd = md
				best = [r, yi]
		if best == null:
			continue
		var hi: int = b.rooms.size()
		b.rooms.append({"r": best[0], "kind": "", "big": false, "yard": best[1]})
		huts.append(hi)
		paths.append([_c(best[0]), _c(b.rooms[best[1]].r)])
	# paths in, then each hut's walls (a ring of rock round it), then the huts
	for hi in huts:
		var r: Rect2i = b.rooms[hi].r
		var yi: int = b.rooms[hi].yard
		b.rooms[hi].path = _seg(b.tiles, _c(r), _c(b.rooms[yi].r), 3)
	for hi in huts:
		var r: Rect2i = b.rooms[hi].r
		var ring := r.grow(1)
		var dpts: Array = b.rooms[hi].path
		var door := {}
		for p in dpts:
			var t := Vector2i((p as Vector2).floor())
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					door[t + Vector2i(dx, dy)] = true
		for y in range(ring.position.y, ring.end.y):
			for x in range(ring.position.x, ring.end.x):
				var t := Vector2i(x, y)
				if not r.has_point(t) and not door.has(t):
					b.tiles.erase(t)
		_carve(b.tiles, r)
		_doors(b, hi, -1, dpts)
		_link(b, hi, int(b.rooms[hi].yard))
	_carve(b.tiles, pad)
	for yi in yards:
		_carve(b.tiles, b.rooms[yi].r)
	b.rough = 0.36

# ------------------------------------------------------------- finishing

static func _finish(b: Dictionary, th: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var w: int = b.w
	var h: int = b.h
	var rooms: Array = b.rooms
	var tiles: Dictionary = b.tiles
	var start: int = b.start
	# nothing outside the frame
	var inner := Rect2i(1, 1, w - 2, h - 2)
	for t in tiles.keys():
		if not inner.has_point(t):
			tiles.erase(t)
	for rm in rooms:
		_carve(tiles, rm.r)
	# stitch in anything a builder left cut off (rare): a short corridor to
	# the nearest room that is reached
	for guard in range(rooms.size()):
		var seen := _reach(tiles, Vector2i(_c(rooms[start].r)))
		var lost := -1
		for i in range(rooms.size()):
			if not seen.has(Vector2i(_c(rooms[i].r))):
				lost = i
				break
		if lost < 0:
			break
		var best := start
		for i in range(rooms.size()):
			if seen.has(Vector2i(_c(rooms[i].r))) and _c(rooms[i].r).distance_to(_c(rooms[lost].r)) < _c(rooms[best].r).distance_to(_c(rooms[lost].r)):
				best = i
		_doors(b, lost, best, _seg(tiles, _c(rooms[lost].r), _c(rooms[best].r), 3))
		_link(b, lost, best)
	# hops from the start; the goal is the furthest room (not a yard or a
	# hall unless there is nothing else)
	var dist := _hops(rooms.size(), b.links, start)
	var goal := -1
	for i in range(rooms.size()):
		if i == start or int(dist[i]) >= 999:
			continue
		if rooms[i].big and b.theme in ["outpost", "facility"]:
			continue
		if goal < 0 or int(dist[i]) > int(dist[goal]) or (int(dist[i]) == int(dist[goal]) and _c(rooms[i].r).distance_to(_c(rooms[start].r)) > _c(rooms[goal].r).distance_to(_c(rooms[start].r))):
			goal = i
	if goal < 0:
		goal = (start + 1) % rooms.size()
	if b.theme == "bunker" and int(dist[1]) < 999:
		goal = 1          # the command bunker past the last line is what you came for
	if b.has("annex"):
		goal = int(b.annex)
	# kinds
	var kinds: Array = (th.kinds as Array).duplicate()
	var ki := rng.randi() % kinds.size()
	var hall_done := false
	for rm in rooms:
		if str(rm.kind) == str(th.hall):
			hall_done = true
	for i in range(rooms.size()):
		if i == start:
			rooms[i].kind = str(th.start)
		elif str(rooms[i].kind) == "":
			if rooms[i].big and not hall_done:
				rooms[i].kind = str(th.hall)
				hall_done = true
			else:
				rooms[i].kind = str(kinds[ki % kinds.size()])
				ki += 1
	# built rooms' inner shapes: a caved-in corner, a partition, columns
	for i in range(rooms.size()):
		rooms[i].shape = "open"
		if i != start and i != goal and not b.calm.has(i):
			_shape(tiles, rooms[i], th, rng)
	# reopen every corridor mouth a shape closed
	_reopen(b)
	# ragged edges: rock everywhere in a cave, round the breaches of a
	# derelict, the yards' rims at an outpost
	if float(b.rough) > 0.0:
		var before := tiles.duplicate()
		var keep := {}
		for i in range(rooms.size()):
			var g := 2 if b.calm.has(i) else 0
			_mark(keep, (rooms[i].r as Rect2i).grow(g))
		for dc in b.doors:
			_mark(keep, Rect2i(dc - Vector2i(2, 2), Vector2i(5, 5)))
		if b.theme == "outpost":
			for i in range(rooms.size()):
				if not rooms[i].big:
					_mark(keep, (rooms[i].r as Rect2i).grow(3))
		_erode(tiles, keep, float(b.rough), rng, w, h, b.rough_near, 5.0)
		var seen2 := _reach(tiles, Vector2i(_c(rooms[start].r)))
		var fine := true
		for rm in rooms:
			if not seen2.has(Vector2i(_c(rm.r))):
				fine = false
		for dc in b.doors:
			if tiles.has(dc) and not seen2.has(dc):
				fine = false
		if not fine:
			if OS.has_environment("SITE_DEBUG"):
				print("erode undone ", b.theme)
			tiles.clear()
			tiles.merge(before)
	_prune(tiles, _c(rooms[start].r))
	var doors: Array = []
	for dc in b.doors:
		if tiles.has(dc) and not doors.has(dc):
			doors.append(dc)
	var out_rooms: Array = []
	for rm in rooms:
		out_rooms.append({"r": rm.r, "kind": rm.kind, "big": rm.big, "shape": rm.get("shape", "open"),
			"cut": rm.get("cut", Rect2i()), "cols": rm.get("cols", [])})
	return {"w": w, "h": h, "theme": b.theme, "rooms": out_rooms, "tiles": tiles, "doors": doors,
		"start": start, "goal": goal, "dist": dist, "links": b.links.values(), "breaches": b.breaches,
		"grid": Vector2i(w / 21, h / 15), "pockets": b.pockets}

## After the room shapes: dig every corridor end back in to open floor, so a
## caved-in corner or a column in front of a door can't seal it.
static func _reopen(b: Dictionary):
	for dc in b.doors:
		var ri := _in_any(b.rooms, dc)
		var near := -1
		var nd := 1e9
		for i in range(b.rooms.size()):
			var r: Rect2i = b.rooms[i].r
			var d := Vector2(dc).distance_to(_c(r))
			if r.grow(2).has_point(dc) and d < nd:
				nd = d
				near = i
		if ri < 0:
			ri = near
		if ri < 0:
			continue
		# walk from the doorway to the room's middle until open floor
		var to := Vector2i(_c(b.rooms[ri].r))
		var p := Vector2(dc) + Vector2(0.5, 0.5)
		var dir := (Vector2(to) + Vector2(0.5, 0.5) - p)
		var n := int(ceil(dir.length()))
		for s in range(n + 1):
			var q := p + dir * (float(s) / maxf(1.0, n))
			var t := Vector2i(q.floor())
			var open := true
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if not b.tiles.has(t + Vector2i(dx, dy)):
						open = false
			if open and s > 2:
				break
			for dy in range(-1, 1):
				for dx in range(-1, 1):
					b.tiles[t + Vector2i(dx, dy)] = 1
			b.tiles[t] = 1

# ------------------------------------------------------------- carving

static func _carve(tiles: Dictionary, r: Rect2i):
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			tiles[Vector2i(x, y)] = 1

static func _fill(tiles: Dictionary, r: Rect2i):
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			tiles.erase(Vector2i(x, y))

## Cut a room's four corners off at 45 degrees, k tiles along each wall.
static func _chamfer(tiles: Dictionary, r: Rect2i, k: int):
	if r.size.x < 9 or r.size.y < 7:
		k = mini(k, 1)
	for dy in range(k):
		for dx in range(k - dy):
			tiles.erase(Vector2i(r.position.x + dx, r.position.y + dy))
			tiles.erase(Vector2i(r.end.x - 1 - dx, r.position.y + dy))
			tiles.erase(Vector2i(r.position.x + dx, r.end.y - 1 - dy))
			tiles.erase(Vector2i(r.end.x - 1 - dx, r.end.y - 1 - dy))

## A cavern: an ellipse whose rim wanders in and out (by up to a fifth) with
## smooth noise round it. nz null: a clean ellipse.
static func _cavern(tiles: Dictionary, c: Vector2, ex: float, ey: float, nz):
	var off := Vector2(c.x * 13.1, c.y * 7.3)
	for y in range(int(floor(c.y - ey * 1.3)), int(ceil(c.y + ey * 1.3)) + 1):
		for x in range(int(floor(c.x - ex * 1.3)), int(ceil(c.x + ex * 1.3)) + 1):
			var d := Vector2(x + 0.5, y + 0.5) - c
			var u := Vector2(d.x / ex, d.y / ey)
			var f := 1.0
			if nz != null:
				var a := atan2(u.y, u.x)
				f = 1.0 + 0.3 * nz.get_noise_2d(off.x + cos(a) * 1.6, off.y + sin(a) * 1.6)
			if u.length_squared() < f * f:
				tiles[Vector2i(x, y)] = 1

## A straight corridor `wide` tiles across from a to b (tile units, any
## angle: a slant steps diagonally). Returns the centre line.
static func _seg(tiles: Dictionary, a: Vector2, b: Vector2, wide: int) -> Array:
	var n := int(ceil(a.distance_to(b) * 2.0)) + 1
	var pts: Array = []
	for s in range(n + 1):
		var p := a.lerp(b, float(s) / n)
		pts.append(p)
		var o := Vector2i((p - Vector2(wide, wide) * 0.5 + Vector2(0.5, 0.5)).floor())
		for dy in range(wide):
			for dx in range(wide):
				tiles[o + Vector2i(dx, dy)] = 1
	return pts

## A zigzag trench from a to b: straight legs with a jog between. With nz,
## dug legs whose sides wander (_tunnel) rather than straight cuts.
static func _zig(tiles: Dictionary, a: Vector2, b: Vector2, wide: int, rng: RandomNumberGenerator, nz = null) -> Array:
	var pts: Array = []
	var legs := maxi(2, int(absf(b.y - a.y) / 5.0))
	var prev := a
	for k in range(1, legs + 1):
		var u := float(k) / legs
		var y := lerpf(a.y, b.y, u)
		var x := lerpf(a.x, b.x, u) + (rng.randf_range(-3.0, 3.0) if k < legs else 0.0)
		var mid := Vector2(prev.x, y)
		if nz != null:
			var r0 := 1.0 if wide <= 2 else 1.3
			pts += _tunnel(tiles, prev, mid, r0, r0 + 0.45, 0.5, nz, rng)
			pts += _tunnel(tiles, mid, Vector2(x, y), r0, r0 + 0.45, 0.5, nz, rng)
		else:
			pts += _seg(tiles, prev, mid, wide)
			pts += _seg(tiles, mid, Vector2(x, y), wide)
		prev = Vector2(x, y)
	return pts

## A winding tunnel from a to b whose path drifts side to side (up to wig
## tiles, never at the ends) and whose width swells and narrows between
## r0 and r1 (brush radius). Returns the centre line.
static func _tunnel(tiles: Dictionary, a: Vector2, b: Vector2, r0: float, r1: float, wig: float, nz: FastNoiseLite, rng: RandomNumberGenerator) -> Array:
	var length := a.distance_to(b)
	var dir := (b - a) / maxf(0.01, length)
	var nrm := Vector2(-dir.y, dir.x)
	var off := rng.randf_range(0.0, 900.0)
	wig = minf(wig, length * 0.18)
	var pts: Array = []
	var s := 0.0
	while s <= length:
		var u := s / maxf(0.01, length)
		var o := clampf(nz.get_noise_1d(off + s) * 1.8, -1.0, 1.0) * wig * sin(PI * u)
		var rad := lerpf(r0, r1, clampf(0.5 + nz.get_noise_1d(off + 400.0 + s * 1.7), 0.0, 1.0))
		var p := a + dir * s + nrm * o
		pts.append(p)
		_disc(tiles, p, rad)
		s += 0.5
	_disc(tiles, b, r0)
	pts.append(b)
	return pts

static func _disc(tiles: Dictionary, p: Vector2, rad: float):
	for y in range(int(floor(p.y - rad)), int(ceil(p.y + rad)) + 1):
		for x in range(int(floor(p.x - rad)), int(ceil(p.x + rad)) + 1):
			if Vector2(x + 0.5, y + 0.5).distance_to(p) <= rad:
				tiles[Vector2i(x, y)] = 1

## A dead-end pocket off a random cavern: a short narrow tunnel into open
## rock and a little chamber at its end, if there is room.
static func _pocket(b: Dictionary, ch: Array, nz: FastNoiseLite, rng: RandomNumberGenerator):
	var w: int = b.w
	var h: int = b.h
	for attempt in range(12):
		var i := rng.randi_range(1, ch.size() - 1) if ch.size() > 1 else 0
		if b.calm.has(i):
			continue
		var o: Dictionary = ch[i]
		var a := rng.randf() * TAU
		var dirv := Vector2(cos(a), sin(a))
		var p0: Vector2 = o.c + Vector2(dirv.x * o.ex, dirv.y * o.ey) * 0.95
		var p1 := p0 + dirv * rng.randf_range(5.0, 8.0)
		var rr := rng.randf_range(2.2, 3.2)
		if p1.x < rr + 3 or p1.y < rr + 3 or p1.x > w - rr - 3 or p1.y > h - rr - 3:
			continue
		var busy := false
		for y in range(int(p1.y - rr - 3), int(p1.y + rr + 4)):
			for x in range(int(p1.x - rr - 3), int(p1.x + rr + 4)):
				if b.tiles.has(Vector2i(x, y)):
					busy = true
		var mid := p0.lerp(p1, 0.6)
		for y in range(int(mid.y - 3), int(mid.y + 4)):
			for x in range(int(mid.x - 3), int(mid.x + 4)):
				if b.tiles.has(Vector2i(x, y)) and Vector2(x, y).distance_to(o.c) > maxf(o.ex, o.ey) * 1.3:
					busy = true
		if busy:
			continue
		_tunnel(b.tiles, p0, p1, 1.1, 1.5, 1.5, nz, rng)
		_cavern(b.tiles, p1, rr * 1.2, rr, nz)
		# kept for cave ambushes and a boss's back exit (site_dark.gd)
		b.pockets.append({"mouth": p0, "end": p1, "room": i, "r": rr})
		return

## Ragged edges: smooth noise pushes each stretch of wall a tile or two in
## or out, so a rim wanders in runs rather than speckles. Floor is only
## taken from somewhere wide, rock only opened where the wall is thick, and
## nothing in keep is touched. near (tile points): only within near_r of one.
static func _erode(tiles: Dictionary, keep: Dictionary, amount: float, rng: RandomNumberGenerator, w: int, h: int, near: Array, near_r: float):
	var inner := Rect2i(2, 2, w - 4, h - 4)
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi()
	nz.frequency = 0.16
	var cut := 0.5 - amount
	for pass_n in range(2):
		var add: Array = []
		var rem: Array = []
		for p in _edge(tiles):
			if keep.has(p) or not inner.has_point(p) or (not near.is_empty() and not _close(p, near, near_r)):
				continue
			var v := nz.get_noise_2d(p.x, p.y) * (1.0 if pass_n == 0 else 0.8)
			if tiles.has(p):
				if v < -cut and _wide(tiles, p):
					rem.append(p)
			elif v > cut and not _thin(tiles, p):
				add.append(p)
		for p in rem:
			tiles.erase(p)
		for p in add:
			tiles[p] = 1
	# smooth: no one-tile spikes of floor, no pinholes of rock
	for p in _edge(tiles):
		if keep.has(p) or not inner.has_point(p):
			continue
		var nb := 0
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if (dx != 0 or dy != 0) and tiles.has(p + Vector2i(dx, dy)):
					nb += 1
		if tiles.has(p) and nb <= 2:
			tiles.erase(p)
		elif not tiles.has(p) and nb >= 6 and not _thin(tiles, p):
			tiles[p] = 1

static func _close(p: Vector2i, near: Array, r: float) -> bool:
	for q in near:
		if Vector2(p).distance_to(q) < r:
			return true
	return false

## A floor tile with at least four tiles of floor across it both ways (so
## taking it can't pinch a corridor shut).
static func _wide(tiles: Dictionary, p: Vector2i) -> bool:
	for d in [Vector2i(1, 0), Vector2i(0, 1)]:
		var n := 1
		for s in [1, -1]:
			for k in range(1, 4):
				if tiles.has(p + d * k * s):
					n += 1
				else:
					break
		if n < 5:
			return false
	return true

## A room's inner shape: a caved-in corner (an L-shaped room), a partition
## wall with gaps, or thick columns. The middle 5x3 always stays open (the
## objective, the lamp and the guards' patrol point sit there).
static func _shape(tiles: Dictionary, rm: Dictionary, th: Dictionary, rng: RandomNumberGenerator):
	var r: Rect2i = rm.r
	var mid := Rect2i(r.position + r.size / 2 - Vector2i(2, 1), Vector2i(5, 3))
	rm.shape = "open"
	if r.size.x >= 12 and r.size.y >= 9 and rng.randf() < float(th.cut):
		var cw := rng.randi_range(3, maxi(3, r.size.x / 3))
		var chh := rng.randi_range(2, maxi(2, r.size.y / 3))
		var cx := r.position.x if rng.randf() < 0.5 else r.end.x - cw
		var cy := r.position.y if rng.randf() < 0.5 else r.end.y - chh
		var cut := Rect2i(cx, cy, cw, chh)
		if not cut.intersects(mid):
			_fill(tiles, cut)
			rm.shape = "cut"
			rm.cut = cut
			return
	if r.size.x >= 15 and rng.randf() < float(th.split):
		# a partition across the room, a third of the way in, with two gaps
		var px := r.position.x + (r.size.x / 3 if rng.randf() < 0.5 else r.size.x * 2 / 3)
		if px < mid.position.x - 1 or px > mid.end.x:
			_fill(tiles, Rect2i(px, r.position.y + 1, 1, r.size.y - 2))
			var g1 := r.position.y + 1 + rng.randi_range(0, 1)
			var g2 := r.end.y - 4 - rng.randi_range(0, 1)
			_carve(tiles, Rect2i(px, g1, 1, 3))
			_carve(tiles, Rect2i(px, g2, 1, 3))
			rm.shape = "split"
			return
	if r.size.x >= 13 and r.size.y >= 9 and (rm.big or rng.randf() < float(th.cols)):
		# thick columns in two rows, clear of the walls and the middle
		var cols: Array = []
		var xs: Array = [r.position.x + 3, r.end.x - 5]
		if r.size.x >= 22:
			xs = [r.position.x + 3, r.position.x + r.size.x / 2 - 1, r.end.x - 5]
		for x in xs:
			for y in [r.position.y + 2, r.end.y - 4]:
				var col := Rect2i(x, y, 2, 2)
				if not col.grow(1).intersects(mid):
					cols.append(col)
		for col in cols:
			_fill(tiles, col)
		rm.shape = "columns"
		rm.cols = cols

# ------------------------------------------------------------- graph

static func _key(a: int, b: int) -> int:
	return mini(a, b) * 1000 + maxi(a, b)

static func _link(b: Dictionary, i: int, j: int):
	if i != j and i >= 0 and j >= 0:
		b.links[_key(i, j)] = [mini(i, j), maxi(i, j)]

static func _linked(b: Dictionary, i: int, j: int) -> bool:
	return b.links.has(_key(i, j))

## Where a corridor leaves room i and enters room j (j -1: only i's end):
## the first centre-line tile outside each room's rect.
static func _doors(b: Dictionary, i: int, j: int, pts: Array):
	if pts.is_empty():
		return
	for side in [[i, pts], [j, pts.duplicate()]]:
		var ri: int = side[0]
		if ri < 0:
			continue
		var line: Array = side[1]
		if ri == j:
			line.reverse()
		var r: Rect2i = b.rooms[ri].r
		var inside := false
		for p in line:
			var t := Vector2i((p as Vector2).floor())
			if r.has_point(t):
				inside = true
			elif inside:
				b.doors.append(t)
				break

## A spanning tree over n points from candidate edges [i, j, length]
## (shortest first), falling back on the crossing ones if it must, plus up
## to `loops` short spare edges for a second way round.
static func _tree(n: int, cand: Array, cross: Array, rng: RandomNumberGenerator, loops: int) -> Array:
	cand.sort_custom(func(x, y): return x[2] < y[2])
	cross.sort_custom(func(x, y): return x[2] < y[2])
	var parent: Array = range(n)
	var find := func(f, x):
		while parent[x] != x:
			x = parent[x]
		return x
	var out: Array = []
	var spare: Array = []
	var longest := 0.0
	for e in cand + cross:
		var a: int = find.call(find, e[0])
		var b2: int = find.call(find, e[1])
		if a != b2:
			parent[a] = b2
			out.append(e)
			longest = maxf(longest, float(e[2]))
		elif cand.has(e):
			spare.append(e)
	var near: Array = spare.filter(func(e): return float(e[2]) < longest * 1.4)
	for k in range(mini(loops, near.size())):
		out.append(near.pop_at(rng.randi() % mini(near.size(), 4)))
	return out

static func _hops(n: int, links: Dictionary, from: int) -> Array:
	var d: Array = []
	d.resize(n)
	d.fill(999)
	d[from] = 0
	var q: Array = [from]
	while not q.is_empty():
		var a: int = q.pop_front()
		for e in links.values():
			var o: int = int(e[1]) if int(e[0]) == a else (int(e[0]) if int(e[1]) == a else -1)
			if o >= 0 and int(d[o]) > int(d[a]) + 1:
				d[o] = int(d[a]) + 1
				q.append(o)
	return d

static func _nearest(b: Dictionary, among: Array, p: Vector2) -> int:
	var best: int = among[0]
	for i in among:
		if _c(b.rooms[i].r).distance_to(p) < _c(b.rooms[best].r).distance_to(p):
			best = i
	return best

# ------------------------------------------------------------- geometry

static func _c(r: Rect2i) -> Vector2:
	return Vector2(r.position) + Vector2(r.size) * 0.5

static func _ebox(c: Vector2, ex: float, ey: float) -> Rect2:
	return Rect2(c - Vector2(ex, ey) * 1.08, Vector2(ex, ey) * 2.16)

static func _seg_hits(a: Vector2, b: Vector2, r: Rect2) -> bool:
	var n := int(ceil(a.distance_to(b))) + 1
	for s in range(n + 1):
		if r.has_point(a.lerp(b, float(s) / n)):
			return true
	return false

static func _inside(r: Rect2i, w: int, h: int) -> Rect2i:
	r.position.x = clampi(r.position.x, 2, w - r.size.x - 2)
	r.position.y = clampi(r.position.y, 2, h - r.size.y - 2)
	return r

static func _in_any(rooms: Array, p: Vector2i) -> int:
	for i in range(rooms.size()):
		if (rooms[i].r as Rect2i).has_point(p):
			return i
	return -1

## A rock tile in a thin wall (floor on both sides within two tiles): never
## opened, so a ragged edge can't breach into the next room or corridor.
static func _thin(tiles: Dictionary, p: Vector2i) -> bool:
	for d in [Vector2i(1, 0), Vector2i(0, 1)]:
		var one := tiles.has(p + d) or tiles.has(p + d * 2)
		var two := tiles.has(p - d) or tiles.has(p - d * 2)
		if one and two:
			return true
	return false

static func _mark(into: Dictionary, r: Rect2i):
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			into[Vector2i(x, y)] = true

## Floor tiles with open rock beside them, and rock tiles with floor beside.
static func _edge(tiles: Dictionary) -> Array:
	var out := {}
	for t in tiles:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not tiles.has(t + d):
				out[t] = true
				out[t + d] = true
	return out.keys()

static func _reach(tiles: Dictionary, s: Vector2i) -> Dictionary:
	var seen := {}
	if not tiles.has(s):
		return seen
	seen[s] = true
	var q: Array = [s]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if tiles.has(n) and not seen.has(n):
				seen[n] = true
				q.append(n)
	return seen

## Drop floor that can't be walked to from p (tile coordinates).
static func _prune(tiles: Dictionary, p: Vector2):
	var seen := _reach(tiles, Vector2i(p))
	for k in tiles.keys():
		if not seen.has(k):
			tiles.erase(k)

## Dev: the plan as text, one character a tile.
static func ascii(p: Dictionary) -> String:
	var s := ""
	for y in range(int(p.h)):
		var line := ""
		for x in range(int(p.w)):
			var c := Vector2i(x, y)
			line += "." if p.tiles.has(c) else " "
		s += line + "\n"
	for i in range(p.rooms.size()):
		var rm: Dictionary = p.rooms[i]
		s += "%d %s %s %s hops %d%s\n" % [i, rm.kind, str(rm.r), rm.get("shape", "-"), int(p.dist[i]), " START" if i == int(p.start) else (" GOAL" if i == int(p.goal) else "")]
	return s
