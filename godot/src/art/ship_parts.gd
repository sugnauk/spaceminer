extends RefCounted
## Moving parts of ships: drills that spin, claws that snap, dishes that turn,
## missiles that leave their rails, mining lasers that swing onto the rock.
## A hull's manifest lists its parts under "works" (art/voxel/pipeline/
## ship_parts.py cuts them out of the hull and says what each field means), so
## a new ship brings its own and nothing here knows a ship by name.
##
## put_hull() draws a hull with its parts, still or at work: pass the state()
## of a ship whose parts move, or nothing for a parked one (wings folded). Your own ship's is
## `me`, moved by step() from what the ship is doing. Visual only: it reads
## the game and never changes it. Reached as g.vworld.fit.parts.

const Thrusters := preload("res://src/art/thrusters.gd")
const VOXEL := 1.5
const AXES := {"x": Vector3(1, 0, 0), "y": Vector3(0, 1, 0), "z": Vector3(0, 0, 1)}
const SNAP := {"fire": 9.0, "recoil": 3.5, "charge": 9.0, "steer": 5.0, "mine": 4.0, "missile": 5.0, "launch": 3.0, "heat": 0.7, "thrust": 2.5, "scan": 2.0, "fold": 2.2, "fight": 3.0}   # how fast a drive follows, 1/s
const REEL := 14.0                 # px a fresh missile slides in along its rail
const LAUNCH_T := 1.1              # seconds a catapult or a drone drum works for one launch
const LOAD := 1.4                  # rails loaded a second
const MAX_TURNED := 110            # parts turned about any axis in a frame (limbs.gd ROWS is shared with the giants)
const HEAD_Z := 6.3                # px a mining head's barrel stands over its foot (ship_parts.py ZH)
const COLLAR_X := 7.2              # and how far out its collar turns

var g
var me := state()
var foes := {}                     # warship id -> its state
var last_t := -1.0
var shots := 0
var was_a := 0.0
static var turned := 0
static var turned_at := -1

func _init(game):
	g = game
	me.skin = _skin

## Your own hull shows the holes in it (hull_marks.gd).
func _skin(v, body: String) -> String:
	return g.damage.marks.of(v, body) if g.get("damage") != null else body

## A ship's moving parts: d the drives now, want where they are going, ph a
## phase per part, fold 1 for wings folded, aim where its guns point (world angle, null: ahead).
static func state(fold := 0.0) -> Dictionary:
	return {"d": {"idle": 1.0, "fold": fold}, "want": {}, "ph": [], "aims": [], "aim": null, "yaw": 0.0, "missiles": 99, "load": [], "out": 0.0, "head": "lens", "kick": 0.0, "t": -1.0, "skin": null}

static func works(v, hull: String) -> Array:
	var s = v.sprite(hull)
	return s.get("works", []) if s != null else []

## Ease the drives and turn everything on by dt.
static func run(v, hull: String, st: Dictionary, dt: float):
	for k in st.want:
		var now := float(st.d.get(k, 0.0))
		st.d[k] = lerpf(now, float(st.want[k]), 1.0 - exp(-dt * float(SNAP.get(k, 4.0))))
	var w := works(v, hull)
	if st.ph.size() != w.size():
		st.ph.resize(w.size())
		st.ph.fill(0.0)
		st.aims.resize(w.size())
		st.aims.fill(0.0)
		st.load.clear()
	var racks := 0
	for i in range(w.size()):
		var p: Dictionary = w[i]
		var dr := drive(p, st)
		var step := 0.0
		if str(p.get("move", "")) == "spin":
			var base := float(p.get("base", 0.0))
			step = float(p.get("slow", 0.0)) + float(p.get("rate", 6.0)) * (base + (1.0 - base) * dr)
		elif p.has("wave"):
			step = float(p.wave) * clampf(dr * 1.5, 0.0, 1.0)
		elif str(p.model) == "@mine":
			step = 1.0 + 17.0 * dr
		st.ph[i] = fposmod(float(st.ph[i]) + step * dt, TAU)
		if str(p.get("move", "")) == "aim":
			# guns swing onto their mark, and back to rest when it is out of their arc
			var arc := float(p.get("arc", 1.2))
			var off := 0.0
			if st.aim != null:
				off = wrapf(float(st.aim) - float(st.yaw) - float(p.get("face", 0.0)), -PI, PI)
				off = 0.0 if absf(off) > arc + 0.7 else clampf(off, -arc, arc)
			var ease_in := 1.0 - exp(-dt * (16.0 if str(p.model) == "@mine" else 5.0))
			st.aims[i] = lerpf(float(st.aims[i]), off, ease_in)
		racks = maxi(racks, maxi(int(p.get("round", -1)) + 1, p.get("slots", []).size()))
	while st.load.size() < racks:
		st.load.append(1.0 if st.load.size() < int(st.missiles) else 0.0)
	for i in range(st.load.size()):
		if i >= int(st.missiles):
			st.load[i] = 0.0
		elif float(st.load[i]) < 1.0:
			st.load[i] = minf(1.0, float(st.load[i]) + dt * LOAD)
			break                          # one rail at a time
	st.kick = maxf(0.0, float(st.kick) - dt * 6.0)

static func drive(p: Dictionary, st: Dictionary) -> float:
	var t := 0.0
	var by = p.get("drive", [])
	for k in by if by is Array else [by]:
		t += float(st.d.get(k, 0.0))
	return clampf(t, -1.0, 1.0)

## How a part's own joint stands: [turn, shift].
static func joint(p: Dictionary, i: int, st: Dictionary) -> Array:
	var dr := drive(p, st)
	var s := float(p.get("s", 1.0))
	var ph := float(st.ph[i]) if i < st.ph.size() else 0.0
	var ax: Vector3 = AXES[str(p.get("axis", "z"))]
	match str(p.get("move", "")):
		"wing":
			# folded up or laid back when parked, swept or drooped on boost (wings.py)
			var shut := smoothstep(0.0, 1.0, float(st.d.get("fold", 0.0)))
			var fast := 0.0
			for k in p.drive:
				fast += float(st.d.get(k, 0.0)) if k != "fold" else 0.0
			fast = clampf(fast, 0.0, 1.0) * (1.0 - shut)
			return [Basis(AXES.z, s * (float(p.get("sweep", 0.0)) * fast + float(p.get("stow", 0.0)) * shut))
				* Basis(AXES.x, s * (float(p.get("fold", 0.0)) * shut - float(p.get("droop", 0.0)) * fast)), Vector3.ZERO]
		"spin":
			return [Basis(ax, ph * s), Vector3.ZERO]
		"turn":
			return [Basis(ax, s * dr * (float(p.get("sweep", 0.0)) + float(p.get("amp", 0.0)) * sin(ph))), Vector3.ZERO]
		"slide":
			var o: Array = p.get("out", [0, 0, 0])
			var a: Array = p.get("amp", [0, 0, 0])
			return [Basis.IDENTITY, (Vector3(o[0], o[1], o[2]) + Vector3(a[0], a[1], a[2]) * sin(ph)) * dr]
		"aim":
			return [Basis(ax, float(st.aims[i]) if i < st.aims.size() else 0.0), Vector3.ZERO]
	return [Basis.IDENTITY, Vector3.ZERO]

## Every part of a hull as it stands, in the hull's own px: [part, index,
## turn, where its turning point is, which missile it is or -1].
static func pose(v, hull: String, st: Dictionary) -> Array:
	var out: Array = []
	var named := {}
	var w := works(v, hull)
	for i in range(w.size()):
		var p: Dictionary = w[i]
		var at := Vector3(p.at[0], p.at[1], p.at[2])
		var up: Array = named.get(str(p.get("of", "")), [Basis.IDENTITY, Vector3.ZERO])
		var j := joint(p, i, st)
		var b: Basis = up[0] * j[0]
		var o: Vector3 = up[0] * (at + j[1]) + up[1]
		if p.has("name"):
			named[str(p.name)] = [b, o - b * at]
		if p.has("slots"):                 # one entry for a whole rack; the first slot empties first
			var many: int = p.slots.size()
			for n in range(many):
				var full := _loaded(st, many - 1 - n)
				if full > 0.0:
					var sl: Array = p.slots[n]
					var spot := Vector3(float(sl[0]) - REEL * (1.0 - full), sl[1], sl[2])
					var held: Array = named.get(str(p.on[n]) if p.has("on") else "", [Basis.IDENTITY, Vector3.ZERO])
					out.append([p, i, held[0] * b, held[0] * (o + b * spot) + held[1], many - 1 - n])
			continue
		if p.has("round"):
			var full := _loaded(st, int(p.round))
			if full <= 0.0:
				continue
			o -= b.x * REEL * (1.0 - full)
		if p.has("drone") and int(p.drone) < int(st.out):
			continue
		out.append([p, i, b, o, int(p.get("round", -1))])
	return out

## How far round n is up its rail: 0 gone, 1 ready.
static func _loaded(st: Dictionary, n: int) -> float:
	var full := float(st.load[n]) if n < st.load.size() else (1.0 if n < int(st.missiles) else 0.0)
	return smoothstep(0.0, 1.0, full)

static func model_of(p: Dictionary, st: Dictionary) -> String:
	var m := str(p.model)
	return "vx_wk_head_" + str(st.head) if m == "@mine" else m

## A hull and its parts. The numbers are those of voxel.gd put(). A hull that
## is drawn as anything but itself (cut open, a hologram, cloaked) stays whole.
static func put_hull(v, hull: String, pos: Vector2, ang: float, sc := 1.0, tint := Color(0, 0, 0, 1), lift := 0.0, order = null, st = null):
	hull = v.worn(hull, tint)
	tint = v.bare(tint)
	var s = v.sprite(hull)
	if s == null:
		return
	var o := float(order) if order != null else pos.y
	var whole := tint.a >= 0.999 and tint.r8 < 192       # not cloaked, cut or a hologram
	if whole:
		Thrusters.fit(v, hull, pos, ang, sc, Color(float(tint.r8 % 64) / 255.0, 0, tint.b, 1), lift, o)
	if s.get("works", []).is_empty() or not whole:
		v.put(st.skin.call(v, hull) if whole and st != null and st.skin != null else hull, pos, ang, sc, tint, lift, o)
		return
	if st == null:
		st = state(1.0)
	if Engine.get_process_frames() != turned_at:
		turned_at = Engine.get_process_frames()
		turned = 0
	var body := body_of(v, hull)
	v.put(st.skin.call(v, body) if st.skin != null else body, pos, ang, sc, tint, lift, o)
	put_parts(v, hull, pos, ang, sc, tint, lift, o, st)

## The model of a hull without the parts that move.
static func body_of(v, hull: String) -> String:
	return hull + "_bare" if v.sprite(hull).get("bare", false) and v.has_sprite(hull + "_bare") else hull

static func has_wings(v, hull: String) -> bool:
	return works(v, hull).any(func(p): return str(p.get("move", "")) == "wing")

## The parts alone. keep_off: a deck laid open, over which nothing hangs.
static func put_parts(v, hull: String, pos: Vector2, ang: float, sc: float, tint: Color, lift: float, o: float, st: Dictionary, keep_off := Rect2()):
	hull = v.worn(hull, tint)
	tint = v.bare(tint)
	var paint := tint
	paint.r = float(int(round(tint.r * 255.0)) % 64) / 255.0       # no engines on a part
	for q in pose(v, hull, st):
		var p: Dictionary = q[0]
		var b: Basis = q[2]
		var at: Vector3 = q[3] * sc
		var spot := pos + Vector2(at.x, at.y).rotated(ang)
		var z := lift + at.z
		var name := model_of(p, st)
		if str(p.get("move", "")) != "wing" and keep_off.has_point(spot):
			continue
		if str(p.get("move", "")) == "wing" and st.get("whole", false):       # still on the hull it was cut from
			continue
		if not v.has_sprite(name) or missing(st, "works", int(q[1])):
			continue
		var pv: Array = p.get("pivot", [])
		if pv.is_empty():                   # about its own middle
			var ps: Dictionary = v.sprite(name)
			pv = [0.0, 0.0, float(ps.depth) * float(ps.get("fine", 1.0)) * VOXEL * 0.5]
		var k := sc * float(p.get("scale", 1.0))
		var ord := o + 0.5 + int(q[1]) * 0.002
		var wing: bool = str(p.get("move", "")) == "wing"
		if wing and keep_off.has_area():        # its root steps out to the edge of the open deck
			var ws: Dictionary = v.sprite(name)
			var side := signf(at.y)
			var root := absf(at.y)
			if b.z.z <= 0.5:                 # (one folded up leans in over the rooms)
				root -= maxf(0.0, -b.z.z) * float(ws.h) * float(ws.get("fine", 1.0)) * VOXEL * sc + (8.0 if b.z.z < -0.03 else 0.0)
			elif p.has("pivot"):             # (one cut off the hull reaches in past its joint)
				root -= (side * float(pv[1]) + float(ws.h) * float(ws.get("fine", 1.0)) * VOXEL * 0.5) * sc
			spot += Vector2(0, side * maxf(keep_off.size.x * 0.5 - root, 0.0) * float(st.get("open", 1.0))).rotated(ang)
		if p.get("under", false) or wing and b.z.z > 0.5:       # a wing that turns back slides in under the hull
			ord = o - 0.5 - int(q[1]) * 0.002
		elif p.get("side", false) or wing:
			var mid := spot - (Vector2(pv[0], pv[1]) * sc).rotated(ang + atan2(b.x.y, b.x.x))
			ord = o + clampf((mid.y - pos.y) * 0.02, -0.45, 0.45) + int(q[1]) * 0.002
		var fill := str(p.get("move", "")) == "fill"
		var dr := drive(p, st) if fill else 1.0
		if fill and dr < 0.02:
			continue
		if p.get("shut", false) and drive(p, st) < 0.04:      # behind closed doors
			continue
		# (beside an open deck a wing is drawn as a turned part even when it lies flat: its box has no margin, and shows as a thin line)
		var on := _on_hull(v, hull, p, name, pv, int(round(tint.r * 255.0)) % 64) if wing or p.has("hold") else []
		if b.z.z > 0.9999 and not fill and not p.has("ground") and not (wing and keep_off.has_area()) and (on.is_empty() or turned >= MAX_TURNED):
			var a := ang + atan2(b.x.y, b.x.x)
			var back := Vector2.ZERO
			if name.begins_with("vx_wk_head_"):
				back = Vector2.from_angle(a) * 3.0 * float(st.kick) * k
				_collar(v, name, spot - back, a, k, z, ord, float(st.ph[int(q[1])]) if int(q[1]) < st.ph.size() else 0.0)
			v.put(name, spot - (Vector2(pv[0], pv[1]) * sc).rotated(a) - back, a, k, paint, z - float(pv[2]) * sc, ord)
			continue
		if turned >= MAX_TURNED:
			continue
		turned += 1
		var way := Basis(Vector3(0, 0, 1), ang) * b
		var upto := INF
		if fill:
			var L := float(v.sprite(name).w) * float(v.sprite(name).get("fine", 1.0))
			upto = L * (dr - 0.5)
		v.put_limb(name, Vector3(spot.x, spot.y, z), way, Vector3(pv[0], pv[1], pv[2]) / VOXEL, k, 0.0, ord,
			lift + float(p.ground) * sc if p.has("ground") else -INF, upto, paint.r, [], on)

## Where a wing sits on its hull at rest, for a paint with a pattern (tint slot
## li) to run on over it: art/limbs.gd keep(). [] when the paint is plain.
static func _on_hull(v, hull: String, p: Dictionary, name: String, pv: Array, li: int) -> Array:
	if li < 48 or v.tints_img.get_pixel(li, 1).a8 == 255:
		return []
	var h: Dictionary = v.sprite(hull)
	var s: Dictionary = v.sprite(name)
	var uh := float(h.get("fine", 1.0)) * VOXEL
	var k := float(p.get("scale", 1.0))
	var us := float(s.get("fine", 1.0)) * VOXEL * k
	var at := Vector3(p.at[0], p.at[1], p.at[2]) - Vector3(pv[0], pv[1], pv[2]) * k - Vector3(float(s.w), float(s.h), 0.0) * 0.5 * us
	return [at / uh + Vector3(float(h.w), float(h.h), 0.0) * 0.5, us / uh, Vector3(float(h.w), float(h.h), float(h.depth))]

static func _collar(v, head: String, spot: Vector2, a: float, k: float, z: float, ord: float, ph: float):
	if turned >= MAX_TURNED:
		return
	turned += 1
	var d := Vector2.from_angle(a)
	var c := spot + d * COLLAR_X * k
	var nm := head.replace("vx_wk_head_", "vx_wk_collar_")
	var s = v.sprite(nm)
	if s == null:
		return
	v.put_limb(nm, Vector3(c.x, c.y, z + HEAD_Z * k), Basis(Vector3(0, 0, 1), a) * Basis(Vector3(1, 0, 0), ph),
		Vector3(0, 0, float(s.depth) * float(s.get("fine", 1.0)) * 0.5), k, 0.0, ord + 0.001)

# ------------------------------------------------------------- your ship

## Where a hull's marks of one kind are now (its lamps, its engines, its cargo pods): those
## on a wing (a part with `hold`) go where the wing goes. Hull px, as in the manifest.
static func ride(v, hull: String, key: String, st) -> Array:
	var s = v.sprite(hull)
	var out: Array = []
	if s == null:
		return out
	var wings := works(v, hull).filter(func(p): return p.has("hold"))
	var n := -1
	for a in s.anchors.get(key, []):
		n += 1
		if missing(st, key, n):
			continue
		var spot := Vector2(a[0], a[1])
		for p in wings:
			var h: Array = p.hold
			if st != null and spot.x >= float(h[0]) and spot.x <= float(h[1]) and spot.y * float(p.s) > float(h[2]):
				var at := Vector3(p.at[0], p.at[1], p.at[2])
				var j := joint(p, 0, st)
				var q: Vector3 = at + (j[1] as Vector3) + (j[0] as Basis) * (Vector3(spot.x, spot.y, float(a[2]) if a.size() > 2 else at.z) - at)
				spot = Vector2(q.x, q.y)
				break
		out.append(spot)
	return out

## Shot off (flight/foe_parts.gd gone())?
static func missing(st, what: String, i: int) -> bool:
	return st != null and st.get("gone") != null and i in st.gone.get(what, [])

## The same marks out in the world, on a hull drawn at sc.
static func spots(v, hull: String, key: String, st, pos: Vector2, ang: float, sc: float) -> Array:
	return ride(v, hull, key, st).map(func(q): return pos + (q * sc).rotated(ang))

## Once a frame: what your ship is doing, as drives.
func step():
	var now: float = g.time
	var dt := clampf(now - last_t, 0.0, 0.1) if last_t >= 0.0 else 0.0
	last_t = now
	var face := float(g.S.facing)
	var w: Dictionary = me.want
	var ship = g.ship
	w.thrust = clampf(float(ship.thrust_vis), 0.0, 1.0)
	w.boost = maxf(clampf((float(ship.thrust_vis) - 1.0) * 2.0, 0.0, 1.0), float(g.dogfight.dash_vis))
	if dt > 0.0:
		w.steer = clampf(wrapf(face - was_a, -PI, PI) / dt / 2.2, -1.0, 1.0)
		was_a = face
		w.brake = 1.0 if float(ship.thrust_vis) < 0.1 and (g.S.velocity as Vector2).length() > 60.0 else 0.0
	w.mine = float(g.mfx.spool)
	w.salvage = float(g.salvage.jet.spool)
	w.tractor = clampf(float(ship.door), 0.0, 1.0)
	w.scan = 1.0 if float(g.explore.ping_fx) > 0.0 else 0.0
	w.heat = g.gheat.frac()
	if int(g.sguns.shots) != shots:
		shots = int(g.sguns.shots)
		me.d.fire = 1.0
		me.d.recoil = 1.0
	w.fire = 0.0
	w.fold = 1.0 if g.get("base_hull") != null and g.base_hull.landed() > 0.35 else 0.0
	w.fight = 1.0 if float(w.fold) <= 0.0 and g.dogfight.in_fight() else 0.0      # wings that open for a fight
	w.charge = g.sguns.charge_frac()
	for ab in [g.abilities, g.get("ults")]:
		if ab != null and ab.get("charging") is Dictionary and not ab.charging.is_empty():
			w.charge = maxf(float(w.charge), 1.0 - float(ab.charging.t) / maxf(0.01, float(ab.charging.max)))
	var pl = g.pilot
	w.missile = 1.0 if int(pl.lock_id) >= 0 and float(pl.lock_t) > 0.0 or now - fired_t < 0.9 else 0.0
	me.missiles = on_rails()
	var out: int = g.fleet.wing().size()
	var berths := 0
	for p in works(g.vworld.layer, g.vworld.hull_name()):
		berths = maxi(berths, int(p.get("drone", -1)) + 1)
	var gone := ceilf(berths * minf(1.0, float(out) / maxf(1.0, float(g.fleet.wing_size()))))
	if out > wing_was and wing_was >= 0:
		launched_t = now
	wing_was = out
	w.launch = 1.0 if now - launched_t < LAUNCH_T else 0.0
	if gone < float(me.out) or now - launched_t >= LAUNCH_T * 0.8:      # a drone rides its catapult out before it is gone
		me.out = gone
	me.head = g.mfx.style()
	me.aim = float(g.mfx.aim) if g.ship.firing or float(g.mfx.spool) > 0.0 or g.vworld.fit.foe_p == null else ((g.vworld.fit.foe_p as Vector2) - g.S.player).angle()
	me.yaw = face
	me.kick = maxf(float(me.kick), float(g.mfx.recoil))
	var swung: Array = me.aims.duplicate()
	var racked: Array = me.load.duplicate()
	run(g.vworld.layer, g.vworld.hull_name(), me, dt)
	if dt > 0.0:
		_heard(swung, racked, dt)

## What of it you hear: wings swinging, guns turning on to a mark, a missile
## sliding on to an empty rail, the steering jets (core/ship_sound.gd).
func _heard(swung: Array, racked: Array, dt: float):
	if g.get("audio") == null or g.audio.ship == null or not g.audio.flying():
		wings_out = -1.0
		return
	var snd = g.audio.ship
	snd.steer(float(me.want.steer))
	var w := works(g.vworld.layer, g.vworld.hull_name())
	var folds := has_wings(g.vworld.layer, g.vworld.hull_name())
	var opens := w.any(func(p): return "fight" in (p.get("drive", []) if p.get("drive", []) is Array else [p.drive]))
	var out := (0.0 if float(me.want.fold) > 0.5 else 1.0 if folds else 0.0) + (float(me.want.fight) if opens else 0.0)
	if wings_out >= 0.0 and not is_equal_approx(out, wings_out):
		snd.part("wings", -3.0, 1.5)
	wings_out = out
	for i in range(mini(swung.size(), w.size())):
		if str(w[i].get("move", "")) == "aim" and str(w[i].model) != "@mine" and absf(angle_difference(float(swung[i]), float(me.aims[i]))) / dt > 1.2:
			snd.part("turret", 0.0, 5.0)
			break
	for i in range(racked.size()):
		if float(racked[i]) < 0.35 and i < me.load.size() and float(me.load[i]) >= 0.35:
			snd.part("missile", 0.0, 0.8)

var wings_out := -1.0             # how the wings stood last frame (-1: not in flight)
var fired_t := -9.0
var launched_t := -9.0
var wing_was := -1

## How many of the hull's rails are full: all of them with a full load, even on
## a hull with more rails than it may carry missiles.
func on_rails() -> int:
	var n := int(g.pilot.st().missiles)
	var rails := 0
	for p in works(g.vworld.layer, g.vworld.hull_name()):
		rails = maxi(rails, maxi(int(p.get("round", -1)) + 1, p.get("slots", []).size()))
	var most: int = maxi(1, int(g.pilot.missiles_max()))
	return n if most >= rails else ceili(float(n * rails) / most)

## Your hull parked in a bay or on the bench: nothing at work, the missiles
## you carry on their rails.
func parked(fold := 1.0) -> Dictionary:
	var st := state(fold)
	st.missiles = on_rails()
	st.head = g.mfx.style()
	st.skin = _skin
	return st

## Where the next missile leaves the ship: [place, height], or [] when the
## hull shows none. Its rail stands empty until the next one slides in.
func launch_from() -> Array:
	var vw = g.vworld
	if vw == null or not vw.ship_shown():
		return []
	var best: Array = []
	for q in pose(vw.layer, vw.hull_name(), me):
		var r := int(q[4])
		if r >= 0 and (best.is_empty() or r > int(best[0])):
			best = [r, q[3]]
	if best.is_empty():
		return []
	if int(best[0]) < me.load.size():
		me.load[int(best[0])] = 0.0
	var at: Vector3 = best[1] * vw.hull_scale()
	return [g.S.player + Vector2(at.x, at.y).rotated(float(g.S.facing)), at.z]

## The mouths of a turning ring's guns ("tips" on a part), in the hull's own
## px. Whoever fires them takes the one nearest its target, so a ring never
## shoots every way at once.
static func tips_of(v, hull: String, st: Dictionary) -> Array:
	var out: Array = []
	for q in pose(v, hull, st):
		for t in q[0].get("tips", []):
			var at: Vector3 = q[3] + q[2] * Vector3(t[0], t[1], t[2])
			out.append(Vector2(at.x, at.y))
	return out

## Your ship's, on the plane.
func ring_tips() -> Array:
	var vw = g.vworld
	if vw == null or not vw.ship_shown():
		return []
	return tips_of(vw.layer, vw.hull_name(), me).map(func(p): return g.S.player + (p as Vector2).rotated(float(g.S.facing)) * vw.hull_scale())

var heads_key: Array = []
var heads_at: Array = []

## The mouths of your mining lasers: [place on the plane, height over it].
func heads() -> Array:
	var vw = g.vworld
	if vw == null or g.S.is_empty() or not vw.ship_shown():
		return []
	var face := float(g.S.facing)
	var key := [Engine.get_process_frames(), g.S.player, face, g.S.hull_id, me.aim]
	if key == heads_key:
		return heads_at
	heads_key = key
	heads_at = []
	var out: Array = heads_at
	var sc: float = vw.hull_scale()
	for q in pose(vw.layer, vw.hull_name(), me):
		if q[0].has("mouth"):                  # a laser that is a piece of the hull itself
			for m in q[0].mouth:
				var mp: Vector3 = (q[3] + q[2] * Vector3(m[0], m[1], m[2])) * sc
				out.append([g.S.player + Vector2(mp.x, mp.y).rotated(face), mp.z])
			continue
		if str(q[0].model) != "@mine":
			continue
		var b: Basis = q[2]
		var a := face + atan2(b.x.y, b.x.x)
		var k := sc * float(q[0].get("scale", 1.0))
		var at: Vector3 = q[3] * sc
		for tp in vw.layer.anchor(model_of(q[0], me), "tip", g.S.player + Vector2(at.x, at.y).rotated(face), a, k):
			out.append([tp - Vector2.from_angle(a) * 3.0 * float(me.kick) * k, at.z + HEAD_Z * k])
	return out

# ------------------------------------------------------------ other ships

## The moving parts of another ship: its guns on the world angle `at` (null:
## ahead) and whether it is firing. id keeps its state from frame to frame.
func of_ship(v, hull: String, id: int, yaw: float, at, firing: bool, moving: float) -> Dictionary:
	var st = foes.get(id)
	if st == null:
		if foes.size() > 300:
			foes.clear()
		st = state()
		foes[id] = st
	var now: float = g.time
	var dt := clampf(now - float(st.t), 0.0, 0.1) if float(st.t) >= 0.0 else 0.0
	st.t = now
	st.want.fire = 1.0 if firing else 0.0
	st.want.fight = 0.0 if at == null else 1.0
	st.want.thrust = moving
	st.aim = at
	st.yaw = yaw
	if dt > 0.0:
		run(v, hull, st, dt)
	return st

## Where a warship's shot leaves from: the mouth of a turret that bears on its
## mark, in turn, or its middle when it has none.
func foe_muzzle(v, hull: String, id: int, at: Vector2, yaw: float, turn: int) -> Vector2:
	var st = foes.get(id)
	if st == null or st.aim == null:
		return at
	var out: Array = []
	for q in pose(v, hull, st):
		if q[0].has("tip"):
			var a := yaw + atan2((q[2] as Basis).x.y, (q[2] as Basis).x.x) + float(q[0].get("face", 0.0))
			if absf(wrapf(a - float(st.aim), -PI, PI)) < 0.35:
				out.append(at + Vector2(q[3].x, q[3].y).rotated(yaw) + Vector2.from_angle(a) * float(q[0].tip))
	return out[turn % out.size()] if not out.is_empty() else at
