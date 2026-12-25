extends RefCounted
## Field engineering, Beam Relay: a laser mirror chamber you walk (contract
## type "beam", onfoot/ground.gd). Static helpers over the site scene `s`
## (derelict.gd), like site_power.gd, so the scene only carries hooks:
##
##   plan(s)            generate(): the chamber's cells as a site plan
##   setup(s)           after generate(): the chamber's state
##   step(s, dt)        every frame: beams, doors, the cell you stand in
##   blocks(s, box)     blocked(): glass, housings, mirrors, cubes, shut
##                      doors and (carrying a cube) fields
##   near(s) / use(s)   E: pick up, set down, turn a fixed mirror, the reset
##                      lever, the uplink console
##   turn(s)            R: turn the cube you carry (or the one beside you)
##   hud(s), draw(s, v), draw_fx(s), paint(s, lm)
##
## The rules live in puzzles/beam.gd and the chambers in
## puzzles/beam_chambers.gd. One puzzle cell is CELL tiles square. It is a
## safe place: no one else is here, nothing hurts you, and the reset lever
## by the airlock puts every cube and mirror back.

const Beam := preload("res://src/puzzles/beam.gd")
const Chambers := preload("res://src/puzzles/beam_chambers.gd")
const T := 24.0
const CELL := 2                     # tiles per puzzle cell
const O := 2                        # tiles of frame round the chamber
const REACH := 62.0                 # how far you reach to a piece (wu)
const VIEW := 0.5                   # the camera stands back, to show the beams and the far side
const BEAM_Z := 15.0                # beam height over the deck (wu)

static func applies(s) -> bool:
	return str(s.mission.get("type", "")) == "beam" and not s.ship_mode

## The chamber for a contract.
static func chamber(m: Dictionary) -> Dictionary:
	return Chambers.get_chamber(int(m.get("chamber", 0)))

## Cell q's centre in the world.
static func at(q: Vector2i) -> Vector2:
	return (Vector2(O + q.x * CELL, O + q.y * CELL) + Vector2(CELL, CELL) * 0.5) * T

## The cell a world point is in.
static func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori((p.x / T - O) / CELL), floori((p.y / T - O) / CELL))

## A site plan (site_layout.gd's shape) for the chamber: every cell that is
## not wall is floor, one room round the lot.
static func plan(s) -> Dictionary:
	var c: Dictionary = Beam.parse(chamber(s.mission))
	var tiles := {}
	for q in c.cell:
		if str(c.cell[q]) == "#":
			continue
		for dy in range(CELL):
			for dx in range(CELL):
				tiles[Vector2i(O + q.x * CELL + dx, O + q.y * CELL + dy)] = 1
	var w := int(c.w) * CELL + O * 2
	var h := int(c.h) * CELL + O * 2
	var r := Rect2i(O + CELL, O + CELL, (int(c.w) - 2) * CELL, (int(c.h) - 2) * CELL)
	return {"w": w, "h": h, "theme": "lab", "exit": at(c.start), "tier": s.tier_n(), "tiles": tiles,
		"rooms": [{"r": r, "kind": "lab", "big": false}], "doors": [], "links": {}, "start": 0, "goal": 0, "dist": [0],
		"breaches": [], "calm": {}, "rough": 0.0, "rough_near": [], "pockets": []}

static func setup(s):
	s.beam_st = {}
	if not applies(s):
		return
	var ch: Dictionary = chamber(s.mission)
	var c: Dictionary = Beam.parse(ch)
	var st: Dictionary = Beam.new_state(c)
	var b := {"ch": ch, "c": c, "st": st, "pq": c.start, "tr": {}, "moves": 0, "par": int(ch.get("par", 0)),
		"done": false, "open": {}, "solved_t": -1.0}
	s.beam_st = b
	s.exit_p = at(c.start)
	s.player.p = s.exit_p + Vector2(0, T * 0.7)
	s.objective = {"kind": "beam", "p": at(c.console), "done": false, "taken": false}
	b.tr = Beam.settle(c, st, c.start)
	b.open = (st.doors as Dictionary).duplicate()
	# warm work lamps: one every few cells
	s.lamps.clear()
	for q in c.cell:
		if str(c.cell[q]) != "#" and (q.x * 3 + q.y * 5) % 6 == 0:
			s.lamps.append(at(q))
	s.lamps.append(at(c.console))

static func on(s) -> bool:
	return not (s.beam_st as Dictionary).is_empty()

## The camera keeps the chamber in the picture instead of the hull round it:
## centred where it fits, else as far over as its walls.
static func frame(s, focus: Vector2) -> Vector2:
	if not on(s):
		return focus
	var c: Dictionary = s.beam_st.c
	var z: float = s.ZOOM * s.FootZoom.shown * s.wide()
	var half: Vector2 = s.get_viewport_rect().size * 0.5 / Vector2(z, z * cos(deg_to_rad(s.view_deg)))
	var mid := (Vector2(O, O) + Vector2(int(c.w), int(c.h)) * CELL * 0.5) * T
	var room := (Vector2(int(c.w), int(c.h)) * CELL * T * 0.5 - half).max(Vector2.ZERO)
	var lo := mid - room
	var hi := mid + room
	if s.g.touch:
		# a phone's panels and buttons cover the edges: let the room slide out from under them
		lo.y -= 130.0 / (z * cos(deg_to_rad(s.view_deg)))
		hi.y += 60.0 / (z * cos(deg_to_rad(s.view_deg)))
		lo.x -= 40.0 / z
		hi.x += 90.0 / z
	return focus.clamp(lo, hi)

# ------------------------------------------------------------- step

static func step(s, _dt: float):
	if not on(s):
		return
	var b: Dictionary = s.beam_st
	var c: Dictionary = b.c
	var st: Dictionary = b.st
	b.pq = cell_of(s.player.p)
	if bool(b.done):
		for q in st.doors:
			st.doors[q] = true
		b.tr = Beam.trace(c, st, Vector2i(-99, -99))
		return
	b.tr = Beam.settle(c, st, b.pq)
	for q in st.doors:
		if bool(st.doors[q]) != bool(b.open.get(q, false)):
			s.g.audio.play("clamp", Vector2.ZERO)
			s.sparks.append({"p": at(q), "t": 0.4, "col": Color(1.0, 0.8, 0.45)})
	b.open = (st.doors as Dictionary).duplicate()

## Does the chamber stop a walker's box? What they already stand half in (a
## door that shut as they left it, a field beside a cube they just lifted)
## only stops them going further in, so nothing holds them fast.
static func blocks(s, box: Rect2) -> bool:
	if not on(s):
		return false
	var b: Dictionary = s.beam_st
	var c: Dictionary = b.c
	var st: Dictionary = b.st
	var holding := int(st.held) >= 0
	var here := Rect2(s.player.p - box.size * 0.5, box.size)
	var lo := cell_of(box.position)
	var hi := cell_of(box.end)
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var q := Vector2i(x, y)
			if Beam.walkable(c, st, q, holding) or str(c.cell.get(q, "#")) == "#":
				continue
			var half := CELL * T * 0.5
			var r := Rect2(at(q) - Vector2(half, half), Vector2(half, half) * 2.0)
			if st.mir.has(q) or st.cubes.has(q) or str(c.cell.get(q, "")) == "x":
				r = r.grow(-T * 0.35)          # a piece stands in its cell: walk round its corners
			if r.intersects(box) and r.intersection(box).get_area() > r.intersection(here).get_area() + 0.01:
				return true
	return false

# ------------------------------------------------------------- using it

## The cell in front of you (the way you face, snapped to the grid).
static func front(s) -> Vector2i:
	var f := Vector2.from_angle(float(s.player.face))
	var d := Vector2i(1, 0) if absf(f.x) >= absf(f.y) else Vector2i(0, 1)
	if absf(f.x) >= absf(f.y) and f.x < 0.0:
		d = Vector2i(-1, 0)
	elif absf(f.x) < absf(f.y) and f.y < 0.0:
		d = Vector2i(0, -1)
	return cell_of(s.player.p) + d

## Is the piece you'd use right in front of you? Then it beats the airlock
## and the reset lever beside it.
static func faces(s) -> bool:
	if not on(s) or bool(s.beam_st.done):
		return false
	var st: Dictionary = s.beam_st.st
	var fq := front(s)
	if int(st.held) >= 0:
		return Beam.can_place(s.beam_st.c, st, fq)
	return st.cubes.has(fq) or st.mir.has(fq)

## The first door still shut and what it waits for: {q, by: [letters]}, or {}.
static func locked(s) -> Dictionary:
	var b: Dictionary = s.beam_st
	var lv: Dictionary = b.tr.get("live", {})
	for q in b.c.door:
		if not bool(b.st.doors[q]):
			return {"q": q, "by": (b.c.door[q] as Array).filter(func(k): return not lv.has(str(k)))}
	return {}

## What opens a door, in words.
static func wants(s, d: Dictionary) -> String:
	for k in d.by:
		if (s.beam_st.c.plate as Dictionary).has(str(k)):
			return "put a cube on the ringed floor plate"
		return "send %s into the ringed crystal" % {"w": "the white beam", "r": "a red beam", "b": "a blue beam", "br": "a red and a blue beam"}[_need(s.beam_st.c, str(k))]
	return "clear the beam's way"

## The nearest of some cells within reach, the one you face first.
static func _pick_near(s, cells: Array) -> Variant:
	var best = null
	var bd := 1e9
	var fq := front(s)
	for q in cells:
		var d: float = (at(q) - s.player.p).length()
		if d > REACH:
			continue
		if q == fq:
			d -= 30.0
		if d < bd:
			bd = d
			best = q
	return best

static func near(s) -> bool:
	if not on(s):
		return false
	var b: Dictionary = s.beam_st
	var c: Dictionary = b.c
	var st: Dictionary = b.st
	var key: String = s.g.controls.prompt("interact")
	var tkey: String = s.g.controls.prompt("reload")
	if not bool(b.done) and s.player.p.distance_to(at(c.console)) < REACH and _beside_console(s):
		s.near = {"kind": "beam_console"}
		s.prompt = key + " Bring the relay online"
		return true
	if not faces(s) and c.reset != Vector2i(-1, -1) and s.player.p.distance_to(at(c.reset) + Vector2(0, -T * 0.6)) < 30.0 and not bool(b.done):
		s.near = {"kind": "beam_reset"}
		s.prompt = key + " Pull the reset lever (puts every cube and mirror back)"
		return true
	if bool(b.done):
		return false
	var fd := front(s)
	if st.doors.has(fd) and not bool(st.doors[fd]):
		s.near = {"kind": "beam_none"}
		var lk := {"by": (c.door[fd] as Array).filter(func(k): return not (b.tr.live as Dictionary).has(str(k)))}
		s.prompt = "Locked. To open this door, " + wants(s, lk)
		return true
	if int(st.held) >= 0:
		var fq := front(s)
		if Beam.can_place(c, st, fq) and fq != cell_of(s.player.p):
			s.near = {"kind": "beam_place", "q": fq}
			s.prompt = key + " Set the cube down  ·  " + tkey + " turn it"
		else:
			s.near = {"kind": "beam_none"}
			s.prompt = "Carrying a %s cube: face a clear floor cell to set it down  ·  " % ("splitter" if int(st.held) >= 2 else "mirror") + tkey + " turn it"
		return true
	var q = _pick_near(s, (st.cubes as Dictionary).keys() + (st.mir as Dictionary).keys())
	if q == null:
		return false
	if st.cubes.has(q):
		var what := "splitter" if int(st.cubes[q]) >= 2 else "mirror"
		if Beam.can_pick(c, cell_of(s.player.p)):
			s.near = {"kind": "beam_pick", "q": q}
			s.prompt = key + " Pick up the %s cube  ·  " % what + tkey + " turn it"
		else:
			s.near = {"kind": "beam_none"}
			s.prompt = "Step out of the field to pick up the %s cube" % what
	else:
		s.near = {"kind": "beam_turn", "q": q}
		s.prompt = key + " Turn the mirror"
	return true

static func _beside_console(s) -> bool:
	var c: Dictionary = s.beam_st.c
	var pq: Vector2i = cell_of(s.player.p)
	return absi(pq.x - c.console.x) + absi(pq.y - c.console.y) <= 1

static func use(s, nr: Dictionary):
	var b: Dictionary = s.beam_st
	var c: Dictionary = b.c
	var st: Dictionary = b.st
	match str(nr.kind):
		"beam_pick":
			if Beam.can_pick(c, cell_of(s.player.p)) and Beam.pick(st, nr.q):
				b.moves = int(b.moves) + 1
				s.g.audio.play("clamp", Vector2.ZERO)
		"beam_place":
			if Beam.place(c, st, nr.q):
				b.moves = int(b.moves) + 1
				s.g.audio.play("clamp", Vector2.ZERO)
		"beam_turn":
			if Beam.turn(st, nr.q):
				b.moves = int(b.moves) + 1
				s.g.audio.play("tick", Vector2.ZERO)
		"beam_reset":
			b.st = Beam.new_state(c)
			b.open = {}
			s.g.audio.play("clamp", Vector2.ZERO)
			s.g.notify("Chamber reset: every cube and mirror is back where it started", Color("#ffd27a"))
		"beam_console":
			b.done = true
			s.objective.taken = true
			s.g.audio.play("clear", Vector2.ZERO)
			var par := int(b.par)
			var tidy := par > 0 and int(b.moves) <= par + 2
			s.g.notify("Relay realigned: the uplink is live%s" % (" · a tidy job (%d moves, par %d)" % [int(b.moves), par] if tidy else ""), Color("#8fe07a"))
			s.relight()

## R: turn the cube you carry, or the cube or mirror beside you.
static func turn(s) -> bool:
	if not on(s) or bool(s.beam_st.done):
		return false
	var b: Dictionary = s.beam_st
	var st: Dictionary = b.st
	if int(st.held) >= 0:
		Beam.turn(st, null)
		s.g.audio.play("tick", Vector2.ZERO)
		return true
	var q = _pick_near(s, (st.cubes as Dictionary).keys() + (st.mir as Dictionary).keys())
	if q != null and Beam.turn(st, q):
		b.moves = int(b.moves) + 1
		s.g.audio.play("tick", Vector2.ZERO)
		return true
	return false

# ------------------------------------------------------------- show

static func objective_text(s) -> String:
	var b: Dictionary = s.beam_st
	if bool(b.get("done", false)):
		return "Relay realigned: head back to the airlock"
	var d := locked(s)
	if d.is_empty():
		return "The way is open: walk to the uplink console"
	var n := 1 + (b.c.door as Dictionary).keys().find(d.q)
	return "Door %d of %d is locked: %s" % [n, (b.c.door as Dictionary).size(), wants(s, d)]

static func hud(s) -> Array:
	var out: Array = []
	if not on(s):
		return out
	var b: Dictionary = s.beam_st
	var c: Dictionary = b.c
	if bool(b.done):
		return out
	var lv: Dictionary = b.tr.get("live", {})
	var n := 0
	for k in c.recv:
		if lv.has(k):
			n += 1
	out.append(["Crystals lit: %d of %d  ·  moves: %d%s" % [n, (c.recv as Dictionary).size(), int(b.moves), (" (par %d)" % int(b.par)) if int(b.par) > 0 else ""], Color("#ffd27a")])
	out.append([s.g.controls.fill("{interact} pick up, set down, turn mirrors  ·  {reload} turn a cube  ·  your suit blocks beams"), Color("#8d99a8")])
	if not (c.filt as Dictionary).is_empty():
		out.append(["White light takes a filter's colour", Color("#8d99a8")])
	for k in c.recv:
		if _need(c, k) == "br":
			out.append(["A two-tone crystal needs red and blue together", Color("#8d99a8")])
			break
	return out

static func _need(c: Dictionary, k: String) -> String:
	var nd := str(c.recv[k].need)
	return nd if nd in ["w", "r", "b"] else "br"

## A mirror's angle: '/' runs bottom-left to top-right. The models are
## built on the '/' diagonal. Splitter cubes (2, 3) turn the same way.
static func _ang(o: int) -> float:
	return 0.0 if o % 2 == 0 else PI * 0.5

static func _cube_model(o: int) -> String:
	return "vx_lb_cube_split" if o >= 2 else "vx_lb_cube"

static func draw(s, v):
	if not on(s):
		return
	var b: Dictionary = s.beam_st
	var c: Dictionary = b.c
	var st: Dictionary = b.st
	var none := Color(0, 0, 0, 1)
	var lv: Dictionary = b.tr.get("live", {})
	var next: Array = [] if bool(b.done) else locked(s).get("by", [])
	var beat := 0.5 + 0.5 * sin(float(s.t) * 5.0)
	var nq = s.near.get("q") if s.near is Dictionary else null
	for q in c.cell:
		var base := str(c.cell[q])
		var p := at(q)
		if not s.visible_at(p, 50.0):
			continue
		if base == "g":
			var row: bool = str(c.cell.get(q + Vector2i(-1, 0), "")) in ["#", "g"] or str(c.cell.get(q + Vector2i(1, 0), "")) in ["#", "g"]
			var col_run: bool = str(c.cell.get(q + Vector2i(0, -1), "")) in ["#", "g"] and str(c.cell.get(q + Vector2i(0, 1), "")) in ["#", "g"]
			if col_run or not row:
				v.put("vx_lb_glass_ns", p, 0.0, 1.0, none, 0.0, p.y + 0.1)
			else:
				v.put("vx_lb_glass_ew", p, 0.0, 1.0, none, 0.0, p.y + 0.1)
		elif base == "f":
			v.put("vx_lb_field", p, 0.0, 1.0, none, 0.0, -9000.0 + p.y)
			v.add_light(p, 4.0, 40.0, Color(0.25, 0.95, 0.8), 0.35)
	for e in c.emit:
		var p2 := at(e.q)
		v.put("vx_lb_emitter", p2, Vector2(e.d).angle(), 1.0, none, 0.0, p2.y)
	for k in c.recv:
		var rq: Vector2i = c.recv[k].q
		var lit := lv.has(k) or bool(b.done)
		var nd := _need(c, k)
		var nm := "vx_lb_recv_%s%s" % [nd, "_on" if lit else ""]
		v.put(nm, at(rq), 0.0, 1.0, none, 0.0, at(rq).y)
		if lit:
			v.add_light(at(rq), 26.0, 70.0, Beam.COLS.get(nd, Beam.COLS.w), 0.9)
		elif next.has(k):
			# the crystal the next door waits for glows on and off
			v.add_light(at(rq), 26.0, 70.0, Beam.COLS.get(nd, Beam.COLS.w), 0.15 + 0.85 * beat)
	for q in c.plate_at:
		var pressed: bool = lv.has(str(c.plate_at[q]))
		v.put("vx_lb_plate_on" if pressed else "vx_lb_plate", at(q), 0.0, 1.0, none, 0.0, -8000.0 + at(q).y)
		if not pressed and next.has(str(c.plate_at[q])):
			v.add_light(at(q), 8.0, 60.0, Beam.COLS.w, 0.15 + 0.85 * beat)
	for q in c.split:
		v.put("vx_lb_split", at(q), _ang(int(c.split[q])), 1.0, none, 0.0, at(q).y)
	for q in c.filt:
		v.put("vx_lb_filter_" + str(c.filt[q]), at(q), 0.0, 1.0, none, 0.0, at(q).y)
	for q in st.mir:
		var hl := 0.35 if nq == q else 0.0
		v.put("vx_lb_mirror", at(q), _ang(int(st.mir[q])), 1.0, Color(0, 0, hl, 1), 0.0, at(q).y)
	for q in st.cubes:
		var hl2 := 0.35 if nq == q else 0.0
		v.put(_cube_model(int(st.cubes[q])), at(q), _ang(int(st.cubes[q])), 1.0, Color(0, 0, hl2, 1), 0.0, at(q).y)
	if int(st.held) >= 0:
		var hp: Vector2 = s.player.p + Vector2.from_angle(float(s.player.face)) * 10.0
		v.put(_cube_model(int(st.held)), hp, _ang(int(st.held)), 0.6, none, 18.0, s.player.p.y + 0.3)
	if s.near is Dictionary and str(s.near.get("kind", "")) == "beam_place":
		var gp := at(s.near.q)
		v.add_light(gp, 4.0, 30.0, Color(1.0, 0.7, 0.3), 0.6)
	for q in st.doors:
		if bool(st.doors[q]):
			continue
		var p3 := at(q)
		var ns: bool = str(c.cell.get(q + Vector2i(0, -1), "#")) == "#" and str(c.cell.get(q + Vector2i(0, 1), "#")) == "#"
		for k2 in range(CELL):
			var off := Vector2(0, (k2 - 0.5) * T) if ns else Vector2((k2 - 0.5) * T, 0)
			v.put("vx_ds_door_ns" if ns else "vx_ds_door_ew", p3 + off, 0.0, 1.0, s.tint(s.SITE_SLOT), 0.0, p3.y + off.y + 0.05)
		v.add_light(p3, 24.0, 60.0, Color(1.0, 0.25, 0.18), 0.7)      # shut: red
	var cp := at(c.console)
	v.put("vx_lb_console", cp, 0.0, 1.0, none, 0.0, cp.y)
	v.add_light(cp, 24.0, 80.0, Color(0.3, 1.0, 0.85) if bool(b.done) else Color(1.0, 0.75, 0.4), 0.8)
	if c.reset != Vector2i(-1, -1):
		var rp := at(c.reset) + Vector2(0, -T * 0.85)
		v.put("vx_lb_reset", rp, 0.0, 1.0, none, 0.0, rp.y)
	# beams light the deck along their path
	var n := 0
	for sg in b.tr.get("segs", []):
		var a := at(sg[0])
		var e2 := at(sg[1])
		var col: Color = Beam.COLS.get(str(sg[2]), Beam.COLS.w)
		var steps := maxi(1, int(a.distance_to(e2) / (T * 2.0)))
		for i in range(steps + 1):
			if n > 90:
				break
			v.add_light(a.lerp(e2, float(i) / steps), 6.0, 34.0, col, 0.35)
			n += 1

## Beams on the fx layer, at lens height.
static func draw_fx(s):
	if not on(s):
		return
	var b: Dictionary = s.beam_st
	var lift := Vector2(0, -BEAM_Z * s.vox.view_tan)
	var flick := 0.85 + 0.15 * sin(float(s.t) * 23.0)
	# a ring closes in on what the next door waits for
	for k in ([] if bool(b.done) else locked(s).get("by", [])):
		var c: Dictionary = b.c
		var plate: bool = c.plate.has(k)
		var cc: Color = Beam.COLS.w if plate else Beam.COLS.get(_need(c, k), Beam.COLS.w)
		var beat := fposmod(float(s.t) * 0.9, 1.0)
		var o: Vector2 = at(c.plate[k]) if plate else at(c.recv[k].q) + lift
		s.fx_node.draw_arc(o, lerpf(40.0, 21.0, beat), 0, TAU, 40, Color(cc, 0.25 + 0.65 * beat), 2.5)
	for sg in b.tr.get("segs", []):
		var a := at(sg[0]) + lift
		var e := at(sg[1]) + lift
		var end := str(sg[3])
		if end in ["wall", "filter", "faded"]:
			e -= (e - a).normalized() * CELL * T * 0.5     # stops at the wall's face
		elif end == "you":
			e = s.player.p + lift
		var col: Color = Beam.COLS.get(str(sg[2]), Beam.COLS.w)
		if bool(b.done):
			col = Color(1.0, 0.85, 0.4)
		s.fx_node.draw_line(a, e, Color(col.r, col.g, col.b, 0.22 * flick), 9.0)
		s.fx_node.draw_line(a, e, Color(col.r, col.g, col.b, 0.85), 2.6)
		s.fx_node.draw_line(a, e, Color(1, 1, 1, 0.7 * flick), 1.0)
		if end == "you":
			s.fx_node.draw_circle(e, 5.0 + 2.0 * flick, Color(col.r, col.g, col.b, 0.8))

## Warm work light round the chamber, a pool at each receiver.
static func paint(s, lm):
	if not on(s):
		return
	var c: Dictionary = s.beam_st.c
	for k in c.recv:
		lm.pool(at(c.recv[k].q), T * 1.6, Beam.COLS.get(_need(c, k), Beam.COLS.w), 0.4)
	lm.pool(at(c.console), T * 2.2, Color(0.3, 1.0, 0.85), 0.5)
	for e in c.emit:
		lm.pool(at(e.q), T * 1.4, Color(1.0, 0.7, 0.4), 0.5)
