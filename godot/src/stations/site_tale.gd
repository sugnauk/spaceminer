extends RefCounted
## Small stories left behind in places: a laid table, a child's drawings, a
## wall of marks. Static helpers over an on-foot site `s` (derelict.gd), like
## site_twist.gd:
##
##   build(s)       after the site is built and before its paths are: picks a
##                  story this site can hold and sets its things out in a side
##                  room, in place of the furniture that stood there
##   near(s)        update_near(), last of all: "Look at the table"
##   use(s, nr)     interact(): the card (ui/tale_card.gd) with the thing close
##                  up and what you see
##   step(s, dt)    puts the card away when you walk off or get shot at
##   holds(s, p)    what others set down later keeps off it; paint(s, lm) its light
##   draw(s, v)     the things, the hand lamp, a glint on what you haven't read
##
## Nothing here pays, fights or counts for the job. The words are TALES in
## content.json (tools/content_tales.py), read in any order; once you have read
## all of a story it is kept in Records and never turns up again. SETS below is
## where each thing stands. Placed with its own random numbers, so the site and
## its guards stay as they were. On the contract: `tale` the story ("" none),
## `tale_seen` which clues you have read.
##
## Models: art/voxel/pipeline/tales.py (vx_tl_* in the room, vx_tc_* close up).
## Pictures: tools/site_shot.gd <type> <seed> tale:<key>[:clue].

const TaleCard := preload("res://src/ui/tale_card.gd")
const T := 24.0
const ODDS := 0.5                # of the sites that can hold one
const USE_R := 30.0
const WALK_OFF := 62.0
const KEEP := 30.0               # this clear of what the job is about
const LAMP := Color(1.0, 0.72, 0.4)

## Measured in world units from the middle of the wall the set stands against:
## x east, y south. w, d: the floor it takes, walkway in front not counted.
##   put    [model, x, y, solid width, solid depth] (0: walk past it; wall
##          pieces hang at y 9)
##   clues  where you stand to look, in the order of the story's clues
##   lamp   the hand lamp
const SETS := {
	"late": {"w": 160.0, "d": 82.0, "lamp": Vector2(56, 58), "put": [
		["vx_tl_late_banner", -16, 9, 0, 0], ["vx_tl_late_board", 60, 9, 0, 0], ["vx_tl_late_table", -16, 60, 74, 44]],
		"clues": [Vector2(-34, 90), Vector2(60, 24), Vector2(0, 90)]},
	"biscuit": {"w": 164.0, "d": 60.0, "lamp": Vector2(-34, 34), "put": [
		["vx_tl_biscuit_wall", -5, 9, 0, 0], ["vx_tl_biscuit_bed", -63, 36, 32, 48], ["vx_tl_biscuit_food", 62, 28, 38, 18]],
		"clues": [Vector2(-10, 26), Vector2(60, 46), Vector2(-58, 68)]},
	"signal": {"w": 168.0, "d": 78.0, "lamp": Vector2(20, 66), "put": [
		["vx_tl_signal_air", -52, 20, 62, 20], ["vx_tl_signal_wall", 3, 9, 0, 0], ["vx_tl_signal_desk", 55, 26, 54, 28], ["vx_tl_signal_cups", -14, 64, 40, 24]],
		"clues": [Vector2(3, 26), Vector2(54, 54), Vector2(-52, 42), Vector2(-14, 88)]},
	"truce": {"w": 118.0, "d": 62.0, "lamp": Vector2(34, 66), "put": [
		["vx_tl_truce_helmets", -36, 9, 0, 0], ["vx_tl_truce_score", 26, 9, 0, 0], ["vx_tl_truce_crate", -4, 50, 66, 22]],
		"clues": [Vector2(-4, 72), Vector2(-36, 24), Vector2(26, 24)]},
}

static func on(s) -> bool:
	return not (s.tale as Dictionary).is_empty()

static func row(s, key: String) -> Dictionary:
	for t in s.g.db.data.get("TALES", []):
		if str(t.key) == key:
			return t
	return {}

static func hosts(s, m: Dictionary) -> bool:
	if m.is_empty() or s.plan.is_empty():
		return false
	for k in ["tutorial", "run", "named", "warbase", "story_job"]:
		if m.has(k):
			return false
	return not str(m.get("type", "")) in ["beam", "prison"]

## The stories this site could hold that you haven't finished.
static func pool(s) -> Array:
	var th: String = s.site_theme()
	return s.g.db.data.get("TALES", []).filter(func(t): return (t.where as Array).has(th) and SETS.has(str(t.key)) and not s.g.codex.is_unlocked("tale_" + str(t.key)))

# ------------------------------------------------------------------ placing

static func build(s):
	s.tale = {}
	var m: Dictionary = s.SiteTwist.contract(s)
	if not hosts(s, m):
		return
	var r := RandomNumberGenerator.new()
	r.seed = int(m.get("seed", 7)) ^ 0x7a1e5
	var roll := r.randf()
	var picks: Array = []
	if m.has("tale"):
		picks = [str(m.tale)] if str(m.tale) != "" else []
	elif roll < ODDS:
		picks = pool(s).map(func(t): return str(t.key))
		for i in range(picks.size() - 1, 0, -1):
			var j := r.randi() % (i + 1)
			var hold = picks[i]
			picks[i] = picks[j]
			picks[j] = hold
	m.tale = ""
	for k in picks:                       # a big set may not fit: the next one might
		var at := _spot(s, SETS[k], r)
		if at != Vector2.INF:
			m.tale = k
			_lay(s, k, at)
			return

## Against a side room's north wall: unbroken over the set's width, clear of
## doorways, crates and whatever the job put there.
static func _spot(s, st: Dictionary, r: RandomNumberGenerator) -> Vector2:
	var taken: Array = [s.objective.get("p", Vector2.INF), s.pod_p, s.exit_p]
	for l in [s.hostages, s.objective.get("charges", []), [s.crew], [s.vip]]:
		for o in l:
			if o.has("p"):
				taken.append(o.p)
	var tw := ceili(float(st.w) / T)
	var td := ceili((float(st.d) + 14.0) / T)
	var doors: Array = s.plan.get("doors", []).map(func(d): return (Vector2(d) + Vector2(0.5, 0.5)) * T)
	var best: Array = []
	for i in s.side_rooms():
		var rm: Rect2i = s.rooms[i]
		for x0 in range(rm.position.x, rm.end.x - tw + 1):
			for y0 in range(rm.position.y - 3, rm.position.y + 2):
				if not _open(s, x0, y0, tw, td):
					continue
				var box := Rect2(Vector2(x0, y0) * T, Vector2(tw, td) * T)
				if taken.any(func(p): return box.grow(KEEP).has_point(p)) or doors.any(func(p): return box.grow(T).has_point(p)) or s.crates.any(func(c): return box.grow(12.0).has_point(c.p)):
					continue
				best.append(Vector2(box.get_center().x, box.position.y))
	return best[r.randi() % best.size()] if not best.is_empty() else Vector2.INF

## Floor all over, and a wall along the whole of its back.
static func _open(s, x0: int, y0: int, w: int, d: int) -> bool:
	for x in range(x0, x0 + w):
		if s.tiles.has(Vector2i(x, y0 - 1)):
			return false
		for y in range(y0, y0 + d):
			if not s.tiles.has(Vector2i(x, y)):
				return false
	return true

static func _lay(s, k: String, at: Vector2):
	var st: Dictionary = SETS[k]
	var box := Rect2(at.x - float(st.w) * 0.5, at.y, float(st.w), float(st.d) + 14.0)
	# what stood here goes: furniture, its cover, loose clutter
	var loose := func(q): return not ["hull", "wall", "bulkhead", "rock"].any(func(w): return str(q[0]).contains(w))
	var gone := {}
	for q in s.props:
		if loose.call(q) and box.has_point(q[1]):
			gone[Vector2i((q[1] as Vector2).round())] = true
	for l: Array in [s.solids, s.covers]:
		for n in range(l.size() - 1, -1, -1):
			if (l[n] as Rect2).intersects(box):
				gone[Vector2i((l[n] as Rect2).get_center().round())] = true
				l.remove_at(n)
	s.props = s.props.filter(func(q): return not loose.call(q) or not gone.has(Vector2i((q[1] as Vector2).round())))
	for fl in s.statics:                    # plain floor under it: no pipe or hatch through the middle
		if box.has_point(fl[1]) and str(fl[0]).contains("_floor_"):
			fl[0] = str(fl[0]).get_slice("_v", 0)
	s.tale = {"key": k, "at": at, "box": box, "row": row(s, k), "clues": (st.clues as Array).map(func(c): return at + c)}
	for q in st.put:
		if float(q[3]) > 0.0:
			var sz := Vector2(q[3], q[4])
			s.solids.append(Rect2(at + Vector2(q[1], q[2]) - sz * 0.5, sz))
	for e in s.enemies:
		if box.has_point(e.p):
			var to: Vector2 = s.clear_spot(Vector2(e.p.x, box.end.y + T * 0.5))
			e.p = to
			if e.has("to"):
				e.to = to

## Is p on a story's own floor (or within r of it)? What is set down later asks.
static func holds(s, p: Vector2, r := 0.0) -> bool:
	return s.tale.has("box") and (s.tale.box as Rect2).grow(r).has_point(p)

## relight(): the pool of its hand lamp, over the whole of it.
static func paint(s, lm):
	if on(s):
		lm.pool(s.tale.at + Vector2(0, float(SETS[s.tale.key].d) * 0.6), T * 4.6, LAMP, 1.0)

# ------------------------------------------------------------------ looking

static func seen(s) -> Array:
	if not s.mission.has("tale_seen"):
		s.mission.tale_seen = []
	return s.mission.tale_seen

static func _seen(s, i: int) -> bool:
	return seen(s).any(func(n): return int(n) == i)       # a loaded save has them as floats

static func near(s) -> bool:
	if not on(s):
		return false
	var best := -1
	for i in range((s.tale.clues as Array).size()):
		var d: float = s.player.p.distance_to(s.tale.clues[i])
		if d < USE_R and (best < 0 or d < s.player.p.distance_to(s.tale.clues[best])):
			best = i
	if best < 0 or (s.tale.has("card") and int(s.tale.i) == best):
		return false
	s.near = {"kind": "tale", "i": best}
	var nm := str(s.tale.row.clues[best][0])
	s.prompt = s.g.controls.prompt("interact") + " Look at " + nm[0].to_lower() + nm.substr(1)
	return true

static func use(s, i: int):
	_shut(s)
	var c: Array = s.tale.row.clues[i]
	var n: int = (s.tale.row.clues as Array).size()
	if not _seen(s, i):
		seen(s).append(i)
	var whole: bool = seen(s).size() >= n
	var first: bool = whole and s.g.codex.discover("tale_" + str(s.tale.key))
	s.tale.i = i
	s.tale.card = TaleCard.new(s.g, str(c[0]), str(c[1]), str(c[2]), seen(s).size(), n, str(s.tale.row.title) if whole else "")
	s.hud.add_child(s.tale.card)
	s.g.audio.play("discover" if first else "click", Vector2.ZERO, 0.0 if first else -4.0)

static func _shut(s):
	if on(s) and s.tale.has("card"):
		if is_instance_valid(s.tale.card):
			s.tale.card.close()
		s.tale.erase("card")

static func step(s, _dt: float):
	if not on(s) or not s.tale.has("card"):
		return
	if s.dead or s.leaving or float(s.player.since_hit) < 0.5 or s.player.p.distance_to(s.tale.clues[int(s.tale.i)]) > WALK_OFF:
		_shut(s)

static func draw(s, v):
	if not on(s) or not s.visible_at(s.tale.at + Vector2(0, 50), 150.0):
		return
	var st: Dictionary = SETS[str(s.tale.key)]
	for q in st.put:
		var p: Vector2 = s.tale.at + Vector2(q[1], q[2])
		v.put(str(q[0]), p, 0.0, 1.0, Color(0, 0, 0, 1), s.floor_rise(p), p.y)
	var lp: Vector2 = s.tale.at + st.lamp
	v.put("vx_tl_lamp", lp, 0.3, 1.0, Color(0, 0, 0, 1), s.floor_rise(lp), lp.y)
	v.add_light(lp, 12.0 + s.floor_rise(lp), 150.0, LAMP, 1.0 + 0.06 * sin(s.t * 9.0) * sin(s.t * 2.3))
	for i in range((s.tale.clues as Array).size()):
		if not _seen(s, i) and s.player.p.distance_to(s.tale.clues[i]) < 140.0:
			v.add_light(s.tale.clues[i] - Vector2(0, 16), 22.0, 36.0, Color(0.75, 0.9, 1.0), 0.3 + 0.2 * sin(s.t * 2.5 + i))
