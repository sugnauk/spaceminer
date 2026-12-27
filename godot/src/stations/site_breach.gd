extends RefCounted
## Missions play item 6: ship breaching. Static helpers over the boarding
## scene `s` (derelict.gd in ship mode, mission.ship), like site_power.gd and
## site_bunker.gd, so the scene only carries hooks:
##
##   shape(s)            generate_ship(): the deck follows the hull you flew
##                       up to (its model's outline), every compartment
##                       rounded at its corners
##   setup(s)            after build_ship(): the pressure doors, vent panels,
##                       the crew's barricades, the hull breach points and
##                       what the captain will do when beaten
##   step(s, dt)         every frame: cutting a door, the abort, crew falling
##                       back, a section venting, suit air, the self-destruct
##   hold(s, e, dt)      step_enemy(): crew behind a sealed door hold their
##                       section; a hand falling back runs for the next door
##   stand(s, e)         hurt_enemy(): true while a beaten captain won't
##                       surrender (they've armed the self-destruct)
##   near(s) / use(s)    prompts: cut a door, vent a section, abort
##   hud(s) / air(s)     Suit HUD lines and the air readout
##   alarmed(s)          the self-destruct is counting (red lockdown light)
##   draw(s, v), paint(s, lm), save(s), quiet(s) (tests: doors open, no
##                       captain tricks)
##
## A disabled ship's crew seal every bulkhead hatch with a pressure door the
## moment you dock. You take it deck by deck: cut through a door with your
## torch (CUT_T s; the crew beyond hear it and wait behind their
## barricades), or pull the emergency vent panel beside it and blow the
## section beyond out into space. Venting kills the crew in there who aren't
## in hard suits and takes half the cargo stacks in a vented hold with them;
## venting a lawful crew is murder. A vented section stays open to space:
## your suit's air (AIR_MAX s) runs down in there and refills in a
## pressurised one. The last hand left in a section falls back through the
## next door before you can finish them. The captain can vent the section
## next to the bridge with you in it (a PA warning, then a hard pull toward
## the breach for PULL_T s). Beaten, a captain surrenders, or (outlaws only,
## some of them) arms the self-destruct and fights to the end: override it
## at the helm (ABORT_T s) or undock before it blows. Doors cut, sections
## vented and the self-destruct are kept on the ship between visits
## (o.board_breach via boarding.gd).

const SitePower := preload("res://src/stations/site_power.gd")
const InteriorLight := preload("res://src/art/interior_light.gd")
const T := 24.0
const CUT_T := 4.0                  # s to cut a pressure door
const ABORT_T := 4.0                # s at the helm to override the self-destruct
const USE_R := 30.0
const WARN_T := 2.5                 # s from the captain's PA warning to the vent
const PULL_T := 3.0                 # s the decompression pull lasts
const PULL := 150.0                 # its speed at the start (px/s)
const HOLE_R := 22.0                # this close to the breach, the debris hurts
const HOLE_DMG := 16.0              # hp a second at the breach
const LOSE := 0.5                   # chance each cargo stack in a vented hold goes
const FALL_HP := 0.5                # a last hand under this share of health falls back
const DESTRUCT := {"rust": 0.6, "bandit": 0.4}   # outlaw crews: chance the captain arms it
const CAP_VENT := 0.5               # chance the captain vents the section by the bridge
const SECTION := {"bridge": "bridge", "hab": "quarters", "crew": "crew bay", "med": "med bay", "cell": "brig", "hall": "main hall",
	"cargo": "hold", "bay": "shuttle bay", "engine": "engine room"}

static func applies(s) -> bool:
	return s.ship_mode and s.layout != null

## Seconds on the self-destruct clock: shorter on bigger ships' tougher crews.
static func destruct_t(s) -> float:
	return clampf(90.0 - 8.0 * float(s.tier_n()), 55.0, 85.0)

# ------------------------------------------------------------- the deck's shape

## generate_ship(), after the layout is built and before its rows become
## floor: trim each row to the hull's own outline (its model's silhouette
## along its length) and round every compartment's corners, so the deck is
## the ship you flew up to rather than a box. Rows with fittings against the
## hull keep them: trimming stops at the first furnished tile. The bridge,
## the nose and the two rows at the hatch stay as they are.
static func shape(s):
	var L = s.layout
	if L == null or not L.drawn.is_empty():
		return                       # a deck drawn by hand has its shape already
	var prof := profile(str(s.mission.get("model", "")), L.deck + 2)
	var r := RandomNumberGenerator.new()
	r.seed = int(s.mission.get("seed", 7)) ^ 0x5b1d
	var minw := maxi(5, int(ceil(L.cols * 0.55)))
	if minw % 2 == 0:
		minw += 1
	# where each section starts and ends, for the rounded corners
	var first := {}
	var last := {}
	var since := {}                     # rows since the section began
	var run := {}                       # and its length
	var s0 := 0
	for i in range(L.rows.size()):
		var k := str(L.rows[i][2])
		if i == 0 or str(L.rows[i - 1][2]) != k:
			first[i] = true
			s0 = i
		if i == L.rows.size() - 1 or str(L.rows[i + 1][2]) != k:
			last[i] = true
			for q in range(s0, i + 1):
				run[q] = i - s0 + 1
		since[i] = i - s0
	var cut := {}                       # Vector2i(col, row) trimmed off the deck
	for i in range(L.rows.size()):
		var kind := str(L.rows[i][2])
		if kind == "nose" or kind == "bridge" or i >= L.deck - 2:
			continue
		var c0 := int(L.rows[i][0])
		var c1 := int(L.rows[i][1])
		var w := c1 - c0 + 1
		var f: float = prof[i] if i < prof.size() else 1.0
		var want := clampi(int(round(f * float(L.cols))), minw, w)
		if want % 2 == 0:
			want += 1
		var trim := maxi(0, (w - want) / 2)
		# compartments are rounded: a corner tile off each end row
		if (first.has(i) or last.has(i)) and w - trim * 2 >= 7 and L.deck >= 12:
			trim += 1
		# a long hold or bay is ribbed: the hull frames stand in every few rows
		elif kind in ["cargo", "bay"] and int(run[i]) >= 6 and int(since[i]) % 4 == 2 and w - trim * 2 >= 9:
			trim += 1
		for side in [0, 1]:
			for k in range(trim):
				var c := c0 + k if side == 0 else c1 - k
				if _furnished(L, c, i):
					break
				cut[Vector2i(c, i)] = true
	if cut.is_empty():
		return
	# the new spans
	for i in range(L.rows.size()):
		var c0 := int(L.rows[i][0])
		var c1 := int(L.rows[i][1])
		while c0 < c1 and cut.has(Vector2i(c0, i)):
			c0 += 1
		while c1 > c0 and cut.has(Vector2i(c1, i)):
			c1 -= 1
		L.rows[i] = [c0, c1, L.rows[i][2]]
	# take away what stood on or round the trimmed tiles, then wall the new edge
	var gone := func(pt: Vector2) -> bool:
		var q: Vector2 = (pt - L.o) / T
		var t := Vector2i(floori(q.x), floori(q.y))
		for d in [Vector2i.ZERO, Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
			var tt: Vector2i = t + d
			if cut.has(tt) and Rect2(L.tile(tt.x, tt.y), Vector2(T, T)).grow(4.5).has_point(pt):
				return not _kept_inside(L, pt)
		return false
	L.props = L.props.filter(func(p): return not gone.call(p[1]))
	L.statics = L.statics.filter(func(p): return L.is_piece(str(p[0]), "nose") or not gone.call(p[1]))
	L.solids = L.solids.filter(func(rc): return not gone.call((rc as Rect2).get_center()))
	for q in cut:
		var t: Vector2i = q
		for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var n: Vector2i = t + d
			if not _on(L, n):
				continue
			if d.y == 0:
				var x := float(maxi(t.x, n.x))
				L.props.append([L.mk("side" if d.x > 0 else "side_e"), L.tile(x, n.y + 0.5), 0.0, 0.0, L.o.y + (n.y + 0.5) * T])
				L.solids.append(Rect2(L.tile(x, n.y) - Vector2(4, 0), Vector2(8, T)))
			else:
				var y := float(maxi(t.y, n.y))
				L.props.append([L.mk("wall"), L.tile(n.x + 0.5, y), 0.0, 0.0, L.o.y + y * T])
				L.solids.append(Rect2(L.tile(n.x, y) - Vector2(0, 4), Vector2(T, 8)))

## Deck tile (col, row) after trimming.
static func _on(L, t: Vector2i) -> bool:
	if t.y < 0 or t.y >= L.rows.size() or str(L.rows[t.y][2]) == "nose":
		return false
	return t.x >= int(L.rows[t.y][0]) and t.x <= int(L.rows[t.y][1])

## Strictly inside a tile still on the deck (a wall on a kept tile's own
## edge isn't).
static func _kept_inside(L, pt: Vector2) -> bool:
	var q: Vector2 = (pt - L.o) / T
	var t := Vector2i(floori(q.x), floori(q.y))
	return _on(L, t) and Rect2(L.tile(t.x, t.y), Vector2(T, T)).grow(-1.0).has_point(pt)

## A fitting, seat or anything but a wall stands in the tile.
static func _furnished(L, c: int, r: int) -> bool:
	var box := Rect2(L.tile(c, r), Vector2(T, T)).grow(-5.0)
	for rc in L.solids:
		if (rc as Rect2).intersects(box):
			return true
	for p in L.props:
		if box.has_point(p[1]):
			return true
	return false

## The hull's beam along its length, nose first, as a share of its widest:
## one value per deck row (n rows), from the model's top-down silhouette.
## Ships fly nose to +x in their sheets.
static func profile(model: String, n: int) -> Array:
	var out: Array = []
	out.resize(n)
	out.fill(1.0)
	var path := "res://assets/voxel/%s.png" % model
	var jp := "res://assets/voxel/%s.json" % model
	if model == "" or not ResourceLoader.exists(path) or not FileAccess.file_exists(jp):
		return out
	var f := FileAccess.open(jp, FileAccess.READ)
	var man = JSON.parse_string(f.get_as_text())
	f.close()
	var tex = load(path)
	if not (man is Dictionary) or tex == null:
		return out
	var img: Image = tex.get_image()
	if img == null:
		return out
	if img.is_compressed():
		img.decompress()
	var w := int(man.get("w", 0))
	var h := int(man.get("h", 0))
	if w <= 0 or h <= 0 or img.get_width() < w:
		return out
	var slices := maxi(1, img.get_width() / w)
	var lo: Array = []
	var hi: Array = []
	lo.resize(w)
	hi.resize(w)
	lo.fill(h)
	hi.fill(-1)
	for sl in range(0, slices, maxi(1, slices / 10)):
		for x in range(w):
			for y in range(0, h, 2):
				if img.get_pixel(sl * w + x, y).a > 0.0:
					lo[x] = mini(int(lo[x]), y)
					hi[x] = maxi(int(hi[x]), y)
	var widest := 1
	for x in range(w):
		widest = maxi(widest, int(hi[x]) - int(lo[x]) + 1)
	for i in range(n):
		# the band of the hull under this row: the widest point in it
		var x0 := int(float(w) * (1.0 - float(i + 1) / float(n)))
		var x1 := int(float(w) * (1.0 - float(i) / float(n)))
		var b := 0
		for x in range(clampi(x0, 0, w - 1), clampi(x1, 1, w)):
			b = maxi(b, int(hi[x]) - int(lo[x]) + 1)
		out[i] = clampf(float(b) / float(widest), 0.0, 1.0)
	return out

# ------------------------------------------------------------- setup

static func setup(s):
	s.breach = {}
	if not applies(s):
		return
	var r := RandomNumberGenerator.new()
	r.seed = int(s.mission.get("seed", 7)) ^ 0xb4ea
	var sv: Dictionary = s.mission.get("breach", {}) if s.mission.get("breach") is Dictionary else {}
	var br := {"doors": [], "holes": {}, "vac": {}, "air": SitePower.AIR_MAX, "warned": "", "cutting": {}, "abort": {},
		"pull": {}, "pa": {}, "sd": str(sv.get("sd", "")), "sd_t": float(sv.get("sd_t", 0.0)), "klaxon": 0.0, "lost": {},
		"cap_vent": r.randf() < CAP_VENT, "vented_by_cap": bool(sv.get("cap", false)), "murder": bool(sv.get("murder", false)),
		"destruct": false, "told": false}
	var outlaw: bool = bool(s.mission.get("outlaw", false))
	br.destruct = outlaw and r.randf() < float(DESTRUCT.get(str(s.mission.get("foe", "")), 0.0))
	s.breach = br
	var cut: Array = sv.get("cut", [])
	var L = s.layout
	# a pressure door on every bulkhead hatch (where the layout put one)
	for i in range(s.rooms.size() - 1):
		var fore: String = s.room_kind[i]
		var aft: String = s.room_kind[i + 1]
		if fore == "hall" or aft == "hall" or aft == "bridge":
			continue
		var y: float = float((s.rooms[i + 1] as Rect2i).position.y) * T
		var p := Vector2(L.tile(L.door_x((s.rooms[i + 1] as Rect2i).position.y - 2), 0).x, y)
		var d := {"i": br.doors.size(), "p": p, "fore": i, "aft": i + 1, "open": false, "rect": Rect2(p - Vector2(T * 0.5, 4), Vector2(T, 8)), "panel": Vector2.INF}
		d.open = cut.has(int(d.i))
		if not bool(d.open):
			s.solids.append(d.rect)
		br.doors.append(d)
		# the emergency vent panel beside it, on your side of the bulkhead
		if fore != "bridge":
			for k in [-1.5, 1.5, -2.5, 2.5]:
				var pp := p + Vector2(k * T, 5.0)
				if s.floor_at(pp + Vector2(0, 8)) and s.floor_at(pp - Vector2(0, 10)) and not s.blocked(pp + Vector2(0, 10), 7.0):
					d.panel = pp
					s.solids.append(Rect2(pp - Vector2(9, 0), Vector2(18, 6)))
					break
	# where each section would breach: on the hull, half way along it
	for i in range(s.rooms.size()):
		if i == s.goal_room or i == s.start_room:
			continue
		var rc: Rect2i = s.rooms[i]
		var ry := rc.position.y + rc.size.y / 2
		var left := r.randf() < 0.5
		var xs := range(rc.position.x, rc.end.x) if left else range(rc.end.x - 1, rc.position.x - 1, -1)
		for x in xs:
			if s.tiles.has(Vector2i(x, ry)):
				br.holes[i] = (Vector2(x, ry) + Vector2(0.5 if not left else 0.35, 0.5)) * T + Vector2(-T * 0.25 if left else T * 0.25, 0)
				break
	for v in sv.get("vent", []):
		br.vac[int(v)] = true
	_struts(s)
	_barricades(s, r)
	if str(br.sd) == "armed" and float(br.sd_t) <= 0.0:
		br.sd_t = destruct_t(s)

## The hull's frame: stanchions down either side of the aisle through a
## big hold, bay or crew deck, every few rows, so it reads as the inside of
## a hull and gives cover on the way through.
static func _struts(s):
	var aisle: float = s.layout.tile(s.layout.cc, 0).x
	for i in range(s.rooms.size()):
		var rc: Rect2i = s.rooms[i]
		if not str(s.room_kind[i]) in ["cargo", "bay", "crew", "hall"] or rc.size.x < 9 or rc.size.y < 5:
			continue
		var y := float(rc.position.y) + 2.5
		var n := 0
		while y < float(rc.end.y) - 1.5:
			# staggered: the inner pair, then the outer on a wide deck
			var offs := [2.5] if n % 2 == 0 or rc.size.x < 15 else [5.5]
			n += 1
			for o in offs:
				for side in [-1.0, 1.0]:
					var p := Vector2(aisle + side * float(o) * T, y * T)
					if not s.floor_at(p) or s.blocked(p, 12.0) or p.distance_to(s.exit_p) < T * 3.0:
						continue
					var by_door := false
					for d in s.breach.doors:
						by_door = by_door or p.distance_to(d.p) < T * 2.0
					if by_door:
						continue
					s.solids.append(Rect2(p - Vector2(5, 4), Vector2(10, 8)))
					s.props.append(["vx_br_strut", p, 0.0, s.SHIP_SLOT, s.deck_z, p.y])
			y += 4.0

## The crew dug in: a barricade or two across each section between the
## hatch you'll come through and the rooms beyond, a hand behind each.
static func _barricades(s, r: RandomNumberGenerator):
	var drawn: bool = not s.layout.drawn.is_empty()
	if drawn and s.layout.cols < 15:
		return                       # its own pieces are the cover, and there's no room to spare
	var aisle: float = s.layout.tile(s.layout.cc, 0).x
	for i in range(s.rooms.size()):
		if i == s.start_room or s.breach.vac.has(i):
			continue
		var rc: Rect2i = s.rooms[i]
		if rc.size.y < 3:
			continue
		var crew: Array = s.enemies.filter(func(e): return not e.dead and int(e.room) == i and not e.get("captain", false))
		var n := mini(2, 1 + rc.size.y / 6)
		for k in range(n):
			for tries in range(14):
				var y := (rc.end.y - 1.6 - r.randf_range(0.0, rc.size.y * 0.45)) * T
				var side := -1.0 if r.randf() < 0.5 else 1.0
				var x := aisle + side * r.randf_range(1.3, maxf(1.4, rc.size.x * 0.5 - 1.0)) * T
				var p := Vector2(x, y)
				if not s.floor_at(p) or s.blocked(p, 18.0) or absf(p.x - aisle) < T * 1.1:
					continue
				var cases := r.randf() < 0.4
				var sz := Vector2(32, 14) if not cases else Vector2(26, 20)
				if drawn and not s.layout.leaves_way(s.covers + [Rect2(p - sz * 0.5, sz)]):
					continue
				s.covers.append(Rect2(p - sz * 0.5, sz))
				s.props.append(["vx_int_cover_cases" if cases else "vx_int_cover_barricade", p, 0.0, s.RUST_SLOT, s.deck_z, p.y])
				if k < crew.size():
					var hp := p + Vector2(0, -T * 0.75)
					if s.floor_at(hp) and not s.blocked(hp, 7.0):
						crew[k].p = hp
						crew[k].face = PI * 0.5
				break

# ------------------------------------------------------------- the deck

## The section (room index) a point is in, -1 if none.
static func room_of(s, p: Vector2) -> int:
	for i in range(s.rooms.size()):
		if s.in_room(p, i):
			return i
	return -1

## A sealed door between two sections.
static func sealed(s, a: int, b: int) -> bool:
	if s.breach.is_empty() or a < 0 or b < 0 or a == b:
		return false
	for d in s.breach.doors:
		if not bool(d.open) and int(d.fore) >= mini(a, b) and int(d.aft) <= maxi(a, b):
			return true
	return false

static func vacuum(s, p: Vector2) -> bool:
	return not s.breach.is_empty() and s.breach.vac.has(room_of(s, p))

static func alarmed(s) -> bool:
	return not s.breach.is_empty() and str(s.breach.sd) == "armed"

static func section_name(s, i: int) -> String:
	return str(SECTION.get(s.room_kind[i], "section")) if i >= 0 and i < s.room_kind.size() else "section"

# ------------------------------------------------------------- play

static func step(s, dt: float):
	var br: Dictionary = s.breach
	if br.is_empty():
		return
	_cutting(s, dt)
	_aborting(s, dt)
	_pull(s, dt)
	_captain_pa(s, dt)
	_fall_back(s)
	_air(s, dt)
	_destruct(s, dt)
	if not bool(br.told) and not s.dead:
		for d in br.doors:
			if not bool(d.open) and s.player.p.distance_to(d.p) < T * 2.2:
				br.told = true
				s.g.notify("The crew have sealed the pressure doors: cut through (%s) or vent the section beyond from the panel" % s.g.controls.prompt("interact"), Color("#ffd27a"))
				break

static func _cutting(s, dt: float):
	var br: Dictionary = s.breach
	var ct: Dictionary = br.cutting
	if ct.is_empty():
		return
	var d: Dictionary = br.doors[int(ct.door)]
	if bool(d.open) or s.dead or s.player.p.distance_to(d.p) > USE_R * 1.7:
		br.cutting = {}
		if not bool(d.open):
			s.g.notify("You stepped off the door: the cut stops", Color("#ffd27a"))
		return
	ct.t = float(ct.t) + dt * s.g.kith.cut_k()
	if fmod(float(ct.t), 0.12) < dt:
		var along := Vector2(sin(float(ct.t) * 3.0) * 9.0, -6.0 - cos(float(ct.t) * 2.0) * 3.0)
		s.sparks.append({"p": d.p + Vector2(0, 4) + along, "t": 0.25, "col": Color(1.0, 0.7, 0.3)})
	if float(ct.t) >= CUT_T:
		br.cutting = {}
		open_door(s, d)

## The door's gone: the section beyond is part of the fight now.
static func open_door(s, d: Dictionary, quiet := false):
	if bool(d.open):
		return
	d.open = true
	s.solids.erase(d.rect)
	if quiet:
		return
	s.g.audio.play("break", Vector2.ZERO)
	s.sparks.append({"p": d.p, "t": 0.6, "col": Color(1.0, 0.6, 0.25)})
	# cut round, it goes in like any other door: your boot, and whoever is behind it
	s.doorways.put_boot()
	s.doorways.shock(d.p, Vector2(0, -1.0 if s.player.p.y > (d.p as Vector2).y else 1.0), T, s.doorways.STUN_T, s.player.p)
	var fore := int(d.fore)
	for e in s.enemies:
		if not e.dead and room_of(s, e.p) == fore and e.state == "patrol":
			e.state = "fight"
	var tell := "Pressure door cut: the %s is open" % section_name(s, fore)
	if s.breach.vac.has(fore):
		tell += ". It's open to space: your suit's on its own air in there"
	s.g.notify(tell, Color("#ffb347"))
	s.build_ship_nav()
	s.relight()
	s.baked_scale = Vector2.ZERO

static func _aborting(s, dt: float):
	var br: Dictionary = s.breach
	var ab: Dictionary = br.abort
	if ab.is_empty():
		return
	if str(br.sd) != "armed" or s.dead or s.player.p.distance_to(_helm(s)) > USE_R * 1.7:
		br.abort = {}
		if str(br.sd) == "armed":
			s.g.notify("You left the helm: the override stops", Color("#ff8a4a"))
		return
	ab.t = float(ab.t) + dt
	if float(ab.t) >= ABORT_T:
		br.abort = {}
		br.sd = "aborted"
		s.mission.breach = save(s)
		s.g.audio.play("contract", Vector2.ZERO)
		s.g.notify("Self-destruct overridden. The ship is yours", Color("#8fe07a"))
		s.relight()
		s.baked_scale = Vector2.ZERO

static func _helm(s) -> Vector2:
	return s.layout.helm_p + Vector2(0, 16)

## The last hand in your section, hurt, runs for the next door forward and
## slips through before it shuts.
static func _fall_back(s):
	var br: Dictionary = s.breach
	var pr := room_of(s, s.player.p)
	if pr <= 0:
		return
	var crew: Array = s.enemies.filter(func(e): return not e.dead and not e.get("surrendered", false) and not e.get("captain", false) \
		and str(e.get("role", "")) != "drone" and room_of(s, e.p) == pr)
	if crew.size() != 1:
		return
	var e: Dictionary = crew[0]
	if e.has("fall") or e.get("fell", false) or float(e.hp) > float(e.get("max_hp", e.hp)) * FALL_HP:
		return
	for d in br.doors:
		if int(d.aft) == pr and not bool(d.open) and not br.vac.has(int(d.fore)):
			e.fall = int(d.i)
			e.state = "fight"
			return

## step_enemy(): true when this hand's turn is taken here. Crew behind a
## sealed door hold their section facing the way you'll come; a hand falling
## back runs for the door and through it.
static func hold(s, e: Dictionary, dt: float) -> bool:
	var br: Dictionary = s.breach
	if br.is_empty() or e.dead:
		return false
	if e.has("spaced"):
		return true                  # the pull has them (_pull)
	if e.has("fall"):
		var d: Dictionary = br.doors[int(e.fall)]
		if bool(d.open):
			e.erase("fall")
			return false
		var at: Vector2 = d.p + Vector2(0, T * 0.55)
		s.chase(e, at, float(e.speed) * 1.25, dt)
		if e.p.distance_to(at) < 12.0:
			e.p = s.clear_spot(d.p - Vector2(0, T * 0.9))
			e.room = int(d.fore)
			e.erase("fall")
			e.fell = true
			e.erase("path")
			s.g.audio.play("clamp", Vector2.ZERO, -8.0)
			s.g.notify("A crewman fell back behind the %s door" % section_name(s, int(d.fore)), Color("#ffd27a"))
		return true
	var er := room_of(s, e.p)
	if not sealed(s, er, room_of(s, s.player.p)):
		return false
	e.moving = false
	if e.state != "patrol":
		# dug in: face the door you'll come through
		var to: Vector2 = s.player.p
		var ahead := room_of(s, s.player.p) > er
		for d in br.doors:
			if not bool(d.open) and ((ahead and int(d.fore) == er) or (not ahead and int(d.aft) == er)):
				to = d.p
				break
		e.face = s.turn(float(e.face), (to - e.p).angle(), dt)
	return true

## hurt_enemy(): a beaten captain who won't give up. Some outlaw captains
## arm the self-destruct instead of surrendering and fight on.
static func stand(s, e: Dictionary) -> bool:
	var br: Dictionary = s.breach
	if br.is_empty():
		return false
	if str(br.sd) == "armed":
		return true
	if str(br.sd) != "" or not bool(br.destruct):
		return false
	arm(s, e)
	return true

static func arm(s, e: Dictionary):
	var br: Dictionary = s.breach
	br.sd = "armed"
	br.sd_t = destruct_t(s)
	br.klaxon = 0.0
	s.mission.breach = save(s)
	e.state = "fight"
	e.hunt = true
	s.g.audio.play("alert", Vector2.ZERO)
	s.g.notify("%s has set the ship to self-destruct: %d s. Override it at the helm or get off the ship" % [str(e.name), int(br.sd_t)], Color("#ff4a4a"))
	s.relight()
	s.baked_scale = Vector2.ZERO

static func _destruct(s, dt: float):
	var br: Dictionary = s.breach
	if str(br.sd) != "armed" or s.dead or s.leaving:
		return
	br.sd_t = float(br.sd_t) - dt
	br.klaxon = float(br.klaxon) - dt
	if float(br.klaxon) <= 0.0:
		br.klaxon = 1.0 if float(br.sd_t) < 10.0 else 5.0
		s.g.audio.play("tick" if float(br.sd_t) < 10.0 else "alert", Vector2.ZERO, -6.0 if float(br.sd_t) < 10.0 else -10.0)
	if float(br.sd_t) <= 0.0:
		br.sd = "blown"
		s.mission.breach = save(s)
		s.shake = 1.0
		s.g.notify("The ship blew apart with you aboard. Your suit's beacon brought a tug out for you", Color("#ff4a4a"))
		s.die()

## The captain on the PA, then the section by the bridge opens to space
## with you in it.
static func _captain_pa(s, dt: float):
	var br: Dictionary = s.breach
	var pa: Dictionary = br.pa
	if not pa.is_empty():
		pa.t = float(pa.t) - dt
		if float(pa.t) <= 0.0:
			br.pa = {}
			vent(s, int(pa.room), false)
		return
	if not bool(br.cap_vent) or bool(br.vented_by_cap) or s.captain.is_empty() or s.captain.dead or s.captain.get("surrendered", false):
		return
	if s.dead or str(br.sd) == "armed":
		return
	var pr := room_of(s, s.player.p)
	if pr < 0 or pr == s.start_room or pr == s.goal_room or br.vac.has(pr) or not br.holes.has(pr):
		return
	if absi(pr - s.goal_room) != 1 or not sealed(s, pr, s.goal_room):
		return
	br.vented_by_cap = true
	br.pa = {"t": WARN_T, "room": pr}
	s.g.audio.play("alert", Vector2.ZERO, -2.0)
	s.g.notify("%s on the PA: \"Venting the %s. Hold on to something.\"" % [str(s.captain.name), section_name(s, pr)], Color("#ff6b4a"))

## Blow a section out into space: by you from a vent panel, or by the
## captain with you in it.
static func vent(s, ri: int, by_you: bool):
	var br: Dictionary = s.breach
	if br.vac.has(ri) or not br.holes.has(ri):
		return
	br.vac[ri] = true
	var hole: Vector2 = br.holes[ri]
	br.pull = {"room": ri, "t": PULL_T, "hole": hole}
	var killed := 0
	for e in s.enemies:
		if e.dead or e.get("captain", false) or room_of(s, e.p) != ri:
			continue
		if str(e.get("role", "")) == "heavy":
			# hard suits ride it out, battered
			e.hp = maxf(1.0, float(e.hp) - float(e.get("max_hp", e.hp)) * 0.4)
			e.stagger = PULL_T
			continue
		e.spaced = true
		e.erase("fall")
		killed += 1
	var lost := 0
	for cg in s.cargo:
		if cg.gone or cg.tagged or room_of(s, cg.p) != ri:
			continue
		if s.rng.randf() < LOSE:
			cg.gone = true
			var k := str(cg.k).substr(6)
			br.lost[k] = int(br.lost.get(k, 0)) + int(cg.n)
			lost += 1
	s.g.audio.play("explode", Vector2.ZERO)
	s.sparks.append({"p": hole, "t": 0.8, "col": Color(0.7, 0.85, 1.0)})
	var tell := ""
	if by_you:
		tell = "You vented the %s to space" % section_name(s, ri)
		if killed > 0:
			tell += ": %d of the crew went with it" % killed
		if lost > 0:
			tell += ". %d cargo stack%s blown out" % [lost, "" if lost == 1 else "s"]
		if killed > 0 and not bool(s.mission.get("outlaw", false)) and not bool(br.murder) and s.g.get("law") != null:
			br.murder = true
			s.g.law.report("murder", int(s.mission.get("wi", s.g.S.current)), s.g.S.player, {"victim": str(s.mission.get("fac", "concord"))})
			tell += ". Spacing a lawful crew is murder"
	else:
		tell = "Decompression! The %s is open to space: get to a pressurised section" % section_name(s, ri)
	s.g.notify(tell, Color("#7fd8ff") if by_you else Color("#ff6b4a"))
	s.mission.breach = save(s)
	s.relight()
	s.baked_scale = Vector2.ZERO

## The decompression: everyone loose in the section is dragged to the
## breach; the crew it caught go out through it.
static func _pull(s, dt: float):
	var br: Dictionary = s.breach
	var pl: Dictionary = br.pull
	if pl.is_empty():
		return
	pl.t = float(pl.t) - dt
	var ri := int(pl.room)
	var hole: Vector2 = pl.hole
	var k := clampf(float(pl.t) / PULL_T, 0.0, 1.0)
	if s.rng.randf() < 0.6:
		var a: float = s.rng.randf() * TAU
		s.sparks.append({"p": hole + Vector2.from_angle(a) * s.rng.randf_range(20.0, 70.0), "t": 0.2, "col": Color(0.8, 0.9, 1.0)})
	if not s.dead and room_of(s, s.player.p) == ri:
		var to: Vector2 = hole - s.player.p
		if to.length() > 8.0:
			s.player.p = s.move(s.player.p, to.normalized() * PULL * k * dt, 6.0)
		if to.length() < HOLE_R:
			s.hurt_player(HOLE_DMG * dt, hole, true)
	for e in s.enemies:
		if e.dead or not e.has("spaced"):
			continue
		var to2: Vector2 = hole - e.p
		e.p += to2.normalized() * minf(to2.length(), PULL * 1.6 * dt)
		e.moving = false
		if to2.length() < 10.0 or float(pl.t) <= 0.0:
			e.dead = true
			s.sparks.append({"p": hole, "t": 0.3, "col": Color(1.0, 0.6, 0.3)})
	for a in s.allies:
		if not a.down and room_of(s, a.p) == ri and (hole - a.p).length() > 16.0:
			a.p = s.move(a.p, (hole - a.p).normalized() * PULL * k * 0.7 * dt, 6.0)
	if float(pl.t) <= 0.0:
		br.pull = {}

## Your suit's air: it runs down in a vented section and refills outside.
static func _air(s, dt: float):
	var br: Dictionary = s.breach
	if s.dead:
		return
	if vacuum(s, s.player.p):
		if str(br.warned) == "":
			br.warned = "in"
			s.g.notify("No air in this section: your suit is on its own supply (%d s)" % int(SitePower.AIR_MAX), Color("#7fd8ff"))
		br.air = maxf(0.0, float(br.air) - dt * float(br.get("air_k", 1.0)))
		if float(br.air) < SitePower.AIR_LOW and str(br.warned) == "in":
			br.warned = "low"
			s.g.audio.play("alert", Vector2.ZERO, -4.0)
			s.g.notify("Suit air low: get to a pressurised section", Color("#ff8a4a"))
		if float(br.air) <= 0.0 and not (s.g.get("devmode") != null and s.g.devmode.god()):
			s.player.hp = float(s.player.hp) - SitePower.SUFFOCATE * dt
			s.hurt_flash = maxf(float(s.hurt_flash), 0.5)
			if float(s.player.hp) <= 0.0:
				s.die()
	else:
		br.air = minf(SitePower.AIR_MAX, float(br.air) + SitePower.AIR_REFILL * dt)
		if str(br.warned) == "low" and float(br.air) >= SitePower.AIR_MAX:
			br.warned = "in"

# ------------------------------------------------------------- use

static func near(s) -> bool:
	var br: Dictionary = s.breach
	if br.is_empty():
		return false
	var p: Vector2 = s.player.p
	var key: String = s.g.controls.prompt("interact")
	if str(br.sd) == "armed" and p.distance_to(_helm(s)) < USE_R:
		s.near = {"kind": "br_abort"}
		if not (br.abort as Dictionary).is_empty():
			s.prompt = "Overriding the self-destruct... %d%%: stay at the helm" % int(100.0 * float(br.abort.t) / ABORT_T)
		else:
			s.prompt = key + " Override the self-destruct (%d s left)" % ceili(float(br.sd_t))
		return true
	var pr := room_of(s, p)
	for d in br.doors:
		if bool(d.open):
			continue
		var side: Vector2 = d.p + Vector2(0, T * 0.5)
		if p.distance_to(side) < USE_R and pr == int(d.aft):
			s.near = {"kind": "br_door", "door": d}
			if not (br.cutting as Dictionary).is_empty() and int(br.cutting.door) == int(d.i):
				s.prompt = "Cutting the pressure door... %d%%: stay on it" % int(100.0 * float(br.cutting.t) / CUT_T)
			else:
				s.prompt = key + " Cut through the pressure door to the %s (%d s)" % [section_name(s, int(d.fore)), roundi(CUT_T / s.g.kith.cut_k())]
			return true
		if d.panel != Vector2.INF and p.distance_to(d.panel + Vector2(0, 12)) < USE_R and pr == int(d.aft):
			var fi := int(d.fore)
			if br.vac.has(fi):
				s.near = {"kind": "br_none"}
				s.prompt = "The %s beyond is already open to space" % section_name(s, fi)
			elif not br.holes.has(fi):
				s.near = {"kind": "br_none"}
				s.prompt = "The %s has its own seals: it can't be vented" % section_name(s, fi)
			else:
				s.near = {"kind": "br_vent", "door": d}
				var cargo := (s.cargo as Array).filter(func(c): return not c.gone and room_of(s, c.p) == fi).size()
				s.prompt = key + " Vent the %s to space: the crew in it go too%s" % [section_name(s, fi), (", and half its cargo" if cargo > 0 else "")]
			return true
	return false

static func use(s, nr: Dictionary):
	var br: Dictionary = s.breach
	match str(nr.kind):
		"br_door":
			if (br.cutting as Dictionary).is_empty():
				br.cutting = {"door": int(nr.door.i), "t": 0.0}
				s.g.audio.play("tick", Vector2.ZERO, -4.0)
				# the crew beyond hear the torch and get behind their barricades
				for e in s.enemies:
					if not e.dead and room_of(s, e.p) == int(nr.door.fore) and e.state == "patrol":
						e.state = "fight"
		"br_vent":
			vent(s, int(nr.door.fore), true)
		"br_abort":
			if (br.abort as Dictionary).is_empty() and str(br.sd) == "armed":
				br.abort = {"t": 0.0}
				s.g.audio.play("tick", Vector2.ZERO, -4.0)

## What stays on the ship between visits.
static func save(s) -> Dictionary:
	var br: Dictionary = s.breach
	if br.is_empty():
		return {}
	var cut: Array = []
	for d in br.doors:
		if bool(d.open):
			cut.append(int(d.i))
	return {"cut": cut, "vent": (br.vac as Dictionary).keys(), "sd": str(br.sd), "sd_t": float(br.sd_t), "cap": bool(br.vented_by_cap),
		"murder": bool(br.murder), "lost": (br.lost as Dictionary).duplicate()}

## Tests: every door open, and the captain plays it straight.
static func quiet(s):
	var br: Dictionary = s.breach
	if br.is_empty():
		return
	for d in br.doors:
		open_door(s, d, true)
	br.cap_vent = false
	br.destruct = false
	s.build_ship_nav()

# ------------------------------------------------------------- show

static func hud(s) -> Array:
	var br: Dictionary = s.breach
	var out: Array = []
	if br.is_empty():
		return out
	if str(br.sd) == "armed":
		out.append(["SELF-DESTRUCT %d s: override it at the helm or undock" % ceili(float(br.sd_t)), Color("#ff4a4a")])
	if not (br.pa as Dictionary).is_empty():
		out.append(["The captain is venting this section: brace", Color("#ff6b4a")])
	# deck by deck, stern to bridge: what's taken and what's still held
	var parts: PackedStringArray = []
	for i in range(s.rooms.size() - 1, -1, -1):
		var nm := section_name(s, i)
		var held := false
		for e in s.enemies:
			if not e.dead and not e.get("surrendered", false) and room_of(s, e.p) == i:
				held = true
				break
		var reach := not sealed(s, i, s.start_room)
		var tag := ""
		if br.vac.has(i):
			tag = " (vented)"
		elif reach and not held:
			tag = " (taken)"
		elif not reach:
			tag = " (sealed)"
		parts.append(nm + tag)
	if parts.size() > 1:
		out.append([" > ".join(parts), Color("#a7e2d6")])
	return out

static func air(s) -> Array:
	var br: Dictionary = s.breach
	if br.is_empty():
		return []
	var a: float = float(br.air)
	var out := vacuum(s, s.player.p)
	if not out and a >= SitePower.AIR_MAX - 0.01:
		return []
	if a <= 0.0:
		return ["NO AIR: SUFFOCATING", Color("#ff4a4a")]
	var col := Color("#7fd8ff") if a >= SitePower.AIR_LOW else Color("#ff8a4a")
	return ["%s %d S" % ["SUIT AIR" if out else "AIR REFILLING", int(ceilf(a))], col]

static func draw(s, v):
	var br: Dictionary = s.breach
	if br.is_empty():
		return
	var z: float = s.deck_z
	for d in br.doors:
		var p: Vector2 = d.p
		if s.visible_at(p, 40.0):
			v.put("vx_br_door_cut" if bool(d.open) else "vx_br_door", p, 0.0, 1.0, s.tint(s.SHIP_SLOT), z, p.y + 0.06)
			if not bool(d.open) and not (br.cutting as Dictionary).is_empty() and int(br.cutting.door) == int(d.i):
				v.add_light(p + Vector2(0, 5), 12.0, 40.0, Color(1.0, 0.6, 0.25), 0.9)
		if d.panel != Vector2.INF and s.visible_at(d.panel, 30.0):
			v.put("vx_br_vent", d.panel, 0.0, 1.0, s.tint(s.SHIP_SLOT), z, (d.panel as Vector2).y + 0.04)
	for ri in br.vac:
		if br.holes.has(ri):
			var hp: Vector2 = br.holes[ri]
			if s.visible_at(hp, 40.0):
				v.put("vx_br_hole", hp, 0.0, 1.0, s.tint(s.SHIP_SLOT), z - 1.0, hp.y - 30.0)
	if str(br.sd) == "armed":
		var k := 0.5 + 0.5 * sin(float(s.t) * 6.0)
		v.add_light(s.layout.helm_p + Vector2(0, 6), 16.0, 70.0, Color(1.0, 0.15, 0.1), 0.5 + 0.6 * k)

## paint_light(): starlight and a red strobe through each breach, a red
## lamp over every sealed door.
static func paint(s, lm):
	var br: Dictionary = s.breach
	if br.is_empty():
		return
	for d in br.doors:
		if not bool(d.open):
			lm.pool(d.p + Vector2(0, T * 0.4), T * 1.4, InteriorLight.RED, 0.45)
		if d.panel != Vector2.INF:
			lm.pool(d.panel + Vector2(0, 8), T * 0.9, InteriorLight.RED, 0.35)
	for ri in br.vac:
		if br.holes.has(ri):
			lm.pool(br.holes[ri], T * 3.0, InteriorLight.COLD, 1.1)
			lm.pool(s.room_centre(ri), T * 3.2, InteriorLight.RED, 0.3)
