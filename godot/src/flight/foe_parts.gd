extends RefCounted
## Taking big ships apart: every gun, engine and the shield emitter of a
## frigate or anything bigger is a part of its own that comes off when you
## have shot it enough. Reached as g.fparts.
##
##  * defs() lists a hull's parts where its model has them: its turrets
##    (ship_parts.gd "aim" works) or its muzzles, its engines, its emitter.
##    Marks close together are one part.
##  * What is left of each is s.bits (0..1, in defs' order), saved with the
##    ship. The ship's own "weapons", "engines" and "shields" (combat.esub)
##    are the average of theirs, so slowing down, disabling and everything
##    else that reads esub works as before. step() follows whatever else
##    changes those (distortion guns, repairs); a part that is off stays off.
##  * mark() finds the part a shot is on, combat.aimed_hit() wears it.
##  * aim() is where your guns lead to: the part you point at, or the nearest
##    gun when you leave the aiming to the ship.
##  * A gun that is off leaves its side of the ship silent (guns_of) and she
##    turns the other side to you (side).
##  * The hull tears and the piece flies off in foe_wounds.gd shear().

const SIZES := ["medium", "heavy", "capital"]
const KINDS := ["weapons", "engines", "shields"]
const NAMES := {"weapons": "GUN", "engines": "ENGINE", "shields": "SHIELD EMITTER"}
const NEAR := 0.2                 # marks this close (share of the hull's length) are one part
const MAX_GUNS := 7
const EMITTER := Vector2(-0.3, 0.0)
const EASE := {"weapons": 2.0, "engines": 1.0, "shields": 2.5}      # how much sooner one comes off than its share of the ship's hull (combat.AIM_WEAR)
const BURST := 0.06               # of her hull goes with it: it blows up on its way out
const HOLE := {"weapons": 0.085, "engines": 0.13, "shields": 0.1}
const REACH := {"weapons": 0.3, "engines": 0.4, "shields": 0.22}    # how near a shot has to pass, x its half beam
const STICK := 0.5
const AIM_IN := 0.85
const POINT_R := 1.6              # and your pointer, x that

var g
var known := {}                   # model@scale -> its parts
var now := {}                     # the same by ship id, this frame
var on := {}                      # the part the shot being dealt with is on: {id, i}
var picked := {}                  # the part your guns are on: {id, i}
var burst := 0.0                  # what that has to cost her still (combat.aimed_hit)
var stats := {"off": 0}

func _init(game):
	g = game

func clear():
	on = {}
	picked = {}
	now.clear()

func has(s: Dictionary) -> bool:
	return not s.has("deep") and not s.has("hit_as") and not s.has("wild") and s.has("cls") and str(g.dogfight.size_of(s)) in SIZES \
		and not g.combat.cls(str(s.cls)).get("static", false)

# ------------------------------------------------------------ what it has

## [{k, x, y, works, marks, z}]: x, y in half lengths and beams of the hull, z px up.
func defs(s: Dictionary) -> Array:
	var id := int(s.get("id", -1))
	if not now.has(id):
		now[id] = _defs(s)
	return now[id]

func _defs(s: Dictionary) -> Array:
	var m: Array = g.combat_view.hull_of(g.vworld.layer, s) if g.dogfight._models() else ["", 1.0]
	var key := "%s@%s" % [m[0] if str(m[0]) != "" else str(s.cls), m[1]]
	if not known.has(key):
		known[key] = _list(s, str(m[0]), float(m[1]))
	return known[key]

func _list(s: Dictionary, model: String, sc: float) -> Array:
	var h: Vector2 = g.dogfight.half(s) / maxf(0.01, sc)
	var out: Array = []
	var m = g.vworld.layer.sprite(model) if model != "" else null
	var guns: Array = []
	if m != null:
		var w: Array = m.get("works", [])
		for i in range(w.size()):
			if str(w[i].get("move", "")) == "aim":
				guns.append([Vector2(w[i].at[0], w[i].at[1]), i, [], float(w[i].at[2])])
		if guns.is_empty():
			guns = _marks(m.anchors.get("muzzle", []), h, 0.15, NEAR * 2.0)
	var tall := float(m.depth) * float(m.get("fine", 1.0)) * 1.5 if m != null else 0.0      # px
	for q in guns:
		if out.size() < MAX_GUNS:
			out.append({"k": "weapons", "x": q[0].x / h.x, "y": q[0].y / h.y, "works": q[1], "marks": [], "z": (float(q[3]) if int(q[1]) >= 0 else tall * 0.55) * sc})
	if out.is_empty():
		for hp in g.dogfight.hardpoints(s):
			out.append({"k": "weapons", "x": float(hp[0]), "y": float(hp[1]), "works": -1, "marks": [], "z": 0.0})
	var jets: Array = _marks(m.anchors.get("engine", []), h, 0.2, 9.0) if m != null else []
	if jets.is_empty():
		jets = [[Vector2(-0.88 * h.x, 0), -1, []]]
	for q in jets:
		out.append({"k": "engines", "x": q[0].x / h.x, "y": q[0].y / h.y, "works": -1, "marks": q[2], "z": tall * 0.4 * sc})
	out.append({"k": "shields", "x": EMITTER.x, "y": EMITTER.y, "works": -1, "marks": [], "z": tall * 0.6 * sc})
	return out

## Anchors gathered into parts, the same on both sides of the ship: those on
## the middle line (within `mid` of it), to port and to starboard, each along
## `run` of its half length. [middle, -1, the anchors' numbers].
func _marks(list: Array, h: Vector2, mid: float, run: float) -> Array:
	var out: Array = []
	for i in range(list.size()):
		var p := Vector2(list[i][0], list[i][1])
		var row := 0 if absf(p.y) <= mid * h.y else int(signf(p.y))
		var into = null
		for q in out:
			if int(q[3]) == row and absf((q[0] as Vector2).x - p.x) < run * h.x:
				into = q
				break
		if into == null:
			out.append([p, -1, [i], row])
		else:
			into[2].append(i)
			into[0] += (p - (into[0] as Vector2)) / float(into[2].size())
	return out

## What is left of each part of s, 0..1.
func bits(s: Dictionary) -> Array:
	var d := defs(s)
	if not s.has("bits") or s.bits.size() != d.size():
		var all: Array = []
		for p in d:
			all.append(g.combat.esub(s, str(p.k)))
		s.bits = all
	return s.bits

func share(s: Dictionary, k: String) -> float:
	var d := defs(s)
	var b := bits(s)
	var n := 0
	var t := 0.0
	for i in range(d.size()):
		if str(d[i].k) == k:
			n += 1
			t += float(b[i])
	return t / maxf(1.0, n)

func pos(s: Dictionary, p: Dictionary) -> Vector2:
	return s.p + (Vector2(p.x, p.y) * g.dogfight.half(s)).rotated(float(s.get("a", 0.0)))

## How far up the screen from there it is drawn: it sits on top of her.
func rise(p: Dictionary) -> Vector2:
	return Vector2(0, -float(p.z) * float(g.vworld.layer.view_tan)) if g.dogfight._models() else Vector2.ZERO

## The same for the part your guns are on, for the marker.
func aim_rise(t: Dictionary) -> Vector2:
	return rise(defs(t)[int(picked.i)]) if int(picked.get("id", -1)) == int(t.get("id", -2)) and has(t) else Vector2.ZERO

# ------------------------------------------------------------- shot by shot

## A shot flying along dir struck s at `at`: the part it is on, "" for bare
## hull. With a kind in `only` (what you chose to aim at) the nearest of those.
func mark(s: Dictionary, at: Vector2, dir: Vector2, only := "") -> String:
	on = {}
	if not has(s) or s.get("disabled", false):
		return ""
	var i := _along(s, at, dir, only)
	if i < 0:
		return ""
	on = {"id": int(s.id), "i": i}
	return str(defs(s)[i].k)

func _along(s: Dictionary, at: Vector2, dir: Vector2, only := "") -> int:
	var d := defs(s)
	var b := bits(s)
	var h: Vector2 = g.dogfight.half(s)
	var best := -1
	var bd := INF
	var led: String = g.sboss.wants(s)      # the only parts that count on a boss, for now
	dir = dir.normalized()
	for i in range(d.size()):
		if float(b[i]) <= 0.0 or (only != "" and str(d[i].k) != only) or (only == "" and led != "" and str(d[i].k) != led):
			continue
		var q := pos(s, d[i])
		var off := absf((q - at).cross(dir))
		if only == "":
			if off > h.y * float(REACH[d[i].k]) or (str(d[i].k) != "shields" and not _near_side(s, q, dir)):
				continue
		off *= lerpf(0.4, 1.0, float(b[i]))      # finish what is half off
		if off < bd:
			bd = off
			best = i
	return best

## Not on the far side of the ship, looking along dir.
func _near_side(s: Dictionary, q: Vector2, dir: Vector2) -> bool:
	var h: Vector2 = g.dogfight.half(s)      # as if she were round: along her, fore and aft are both near
	var a := -float(s.get("a", 0.0))
	return ((q - (s.p as Vector2)).rotated(a) / h).dot((dir.rotated(a) / h).normalized()) < 0.35

## Wear part kind k of s by w (1 is all of that kind). Returns what is left
## of the kind. The part the shot is on takes it, or the nearest one.
func wear(s: Dictionary, k: String, w: float) -> float:
	var d := defs(s)
	var b := bits(s)
	var i := int(on.i) if int(on.get("id", -1)) == int(s.id) else -1
	if i < 0 or i >= d.size() or str(d[i].k) != k or float(b[i]) <= 0.0:
		i = _along(s, g.S.player, (s.p as Vector2) - g.S.player, k)
	if i >= 0:
		var n := d.filter(func(p): return str(p.k) == k).size()
		b[i] = maxf(0.0, float(b[i]) - w * n * float(EASE[k]))
		if float(b[i]) <= 0.0:
			burst += g.combat.hp_cap(s) * BURST
			_off(s, i)
	return share(s, k)

func _off(s: Dictionary, i: int):
	var p: Dictionary = defs(s)[i]
	stats.off = int(stats.off) + 1
	if int(picked.get("i", -1)) == i:
		picked = {}
	var at := pos(s, p) + rise(p)
	g.fwounds.shear(s, p, float(HOLE[p.k]))
	g.float_text(at + Vector2(0, -22), "%s SHOT OFF" % NAMES[p.k], Color("#dfe9f2"))

## Other things wear and mend the kinds as a whole (combat.esub).
func _follow(s: Dictionary):
	var d := defs(s)
	var b := bits(s)
	for k in KINDS:
		var want: float = g.combat.esub(s, k)
		var is_: float = share(s, k)
		if absf(want - is_) < 0.002:
			continue
		var n := d.filter(func(p): return str(p.k) == k).size()
		var left := (want - is_) * n
		for i in range(d.size()):
			if str(d[i].k) != k or float(b[i]) <= 0.0 or absf(left) < 0.0001:
				continue
			var to := clampf(float(b[i]) + left, 0.0, 1.0)
			left -= to - float(b[i])
			b[i] = to
			if to <= 0.0:
				_off(s, i)
		s.sub[k] = share(s, k)

func step(_dt: float):
	on = {}
	now.clear()
	for s in g.S.worlds[int(g.S.current)].get("warships", []):
		if s.has("bits") and s.has("sub") and has(s):
			_follow(s)
	_pick()

# ------------------------------------------------------------- your aim

func _pick():
	var t: Dictionary = g.combat.find(g.S.worlds[int(g.S.current)], g.dogfight.target_id)
	var was := picked
	picked = {}
	if t.is_empty() or not has(t) or t.get("disabled", false):
		return
	var d := defs(t)
	var b := bits(t)
	var only: String = g.combat.pilot_aim()
	var led: String = g.sboss.wants(t) if only == "" else ""      # what a boss's phase is about (space_boss.gd)
	if led == "":
		led = "weapons"
	var h: Vector2 = g.dogfight.half(t)
	var to: Vector2 = ((t.p as Vector2) - g.S.player).normalized()
	var hand: bool = g.dogfight.face_at != null
	if not hand and int(was.get("id", -1)) == int(t.id) and float(b[int(was.i)]) > 0.0 and str(d[int(was.i)].k) == (only if only != "" else led) \
			and _near_side(t, pos(t, d[int(was.i)]), to):
		picked = was                # stay on it until it is off or out of sight
		return
	var bd := INF
	for i in range(d.size()):
		var k := str(d[i].k)
		if float(b[i]) <= 0.0 or (only != "" and k != only) or (only == "" and not hand and k != led):
			continue
		var q := pos(t, d[i])
		if only == "" and k != "shields" and not _near_side(t, q, to):
			continue
		var r: float
		if hand:
			r = absf(((g.dogfight.face_at as Vector2) - g.S.player).normalized().cross(q + rise(d[i]) - g.S.player))
			if only == "" and r > h.y * float(REACH[k]) * POINT_R:
				continue
			if int(was.get("id", -1)) == int(t.id) and int(was.i) == i:
				r *= STICK      # a shaky hand stays on it
		else:
			r = q.distance_to(g.S.player)
		r *= lerpf(0.4, 1.0, float(b[i]))
		if r < bd:
			bd = r
			picked = {"id": int(t.id), "i": i}

## Where on ship t your guns lead to.
func aim(t: Dictionary) -> Vector2:
	if int(picked.get("id", -1)) != int(t.get("id", -2)) or not has(t):
		return t.p
	# a barrel at the very end of her: a little further in, or half your shots go by
	var p: Dictionary = defs(t)[int(picked.i)]
	return pos(t, {"x": clampf(float(p.x), -AIM_IN, AIM_IN), "y": clampf(float(p.y), -AIM_IN, AIM_IN)})

# ------------------------------------------------------------- her guns

## The guns behind turret arc n of s (dogfight.HARDPOINTS) that still fire,
## or null for a ship whose arcs all do.
var full := 1                     # how many the arc last asked about had when whole

func guns_of(s: Dictionary, hps: Array, n: int):
	if not s.has("bits") or not has(s):
		return null
	var d := defs(s)
	var mine: Array = []
	var close := -1
	var cd := INF
	for i in range(d.size()):
		if str(d[i].k) != "weapons":
			continue
		var q := Vector2(d[i].x, d[i].y)
		var of := 0
		for j in range(hps.size()):
			if q.distance_squared_to(Vector2(hps[j][0], hps[j][1])) < q.distance_squared_to(Vector2(hps[of][0], hps[of][1])):
				of = j
		if of == n:
			mine.append(i)
		var r := q.distance_squared_to(Vector2(hps[n][0], hps[n][1]))
		if r < cd:
			cd = r
			close = i
	if mine.is_empty() and close >= 0:
		mine = [close]
	full = mine.size()
	return mine.filter(func(i): return float(s.bits[i]) > 0.0)

## Which side has the guns: 1 to starboard, -1 to port, 0 as good as each other.
func side(s: Dictionary) -> int:
	if not s.has("bits") or not has(s):
		return 0
	var hps: Array = g.dogfight.hardpoints(s)
	var n := 0
	for j in range(hps.size()):
		if absf(float(hps[j][1])) > 0.2 and not (guns_of(s, hps, j) as Array).is_empty():
			n += int(signf(float(hps[j][1])))
	return signi(n)

# -------------------------------------------------------------- drawing

## What is missing, for ship_parts.gd: {works: [...], engine: [anchors]}, null for nothing.
func gone(s: Dictionary):
	if not s.has("bits"):
		return null
	var d := defs(s)
	if s.bits.size() != d.size():
		return null
	var w: Array = []
	var e: Array = []
	for i in range(d.size()):
		if float(s.bits[i]) <= 0.0:
			if int(d[i].works) >= 0:
				w.append(int(d[i].works))
			e.append_array(d[i].marks if str(d[i].k) == "engines" else [])
	return null if w.is_empty() and e.is_empty() else {"works": w, "engine": e}

## On the ship your guns are on: a thin ring round each part she still has,
## as much of it as is left, the one you are aiming at brighter.
func draw(ci: CanvasItem, t: Dictionary, lw: float) -> bool:
	if not has(t):
		return false
	var d := defs(t)
	var b := bits(t)
	var r := clampf(g.dogfight.half(t).y * 0.24, 6.0, 13.0)
	var led: String = g.sboss.wants(t)
	for i in range(d.size()):
		if float(b[i]) <= 0.0 or (led != "" and str(d[i].k) != led and int(picked.get("i", -1)) != i):
			continue
		var mine: bool = int(picked.get("id", -1)) == int(t.id) and int(picked.i) == i
		var q := pos(t, d[i]) + rise(d[i])
		var col := Color(0.87, 0.94, 1.0, 0.95 if mine else 0.38)
		ci.draw_arc(q, r, -PI * 0.5, -PI * 0.5 + TAU * float(b[i]), 20, col, lw * (2.4 if mine else 1.0))
		if mine:
			ci.draw_arc(q, r, 0.0, TAU, 20, Color(col, 0.22), lw)
	return true
