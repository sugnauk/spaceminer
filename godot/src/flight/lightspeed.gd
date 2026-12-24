extends RefCounted
## v0.71: every lightspeed trip (these hops, planet to planet and system
## jumps) shares one recharge (universe.gd LIGHTSPEED_COOLDOWN, 20 s since 4.6).
##
## Lightspeed hops (v0.68): the third travel tier inside a planet's space,
## after regular flight and cruise (ship.gd). Pick a far target (the key
## takes your waypoint, else the marker nearest your nose; the pilot console
## lists them all), the drive spools for SPOOL seconds while the ship swings
## onto the line, then it jumps there in a few seconds. Between planets the
## galaxy map's lightspeed (universe.go, the scenes.jump tunnel) is unchanged.
##
## Rules: targets at least MIN_D away, inside the flight border. It burns
## drive fuel (DRIVE_BASE + DRIVE_PER_KM a km). It will not spool with
## hostiles near, while docking, close to rocks or a station, or without
## fuel. No weapons, mining or tractor while spooling or jumping; the ship
## can't be hit mid-jump. Each hop is a trip for the travel event director
## (travel_events.gd): an ambush rolled on departure interdicts the hop and
## drops you out partway along the line, next to the pirates.
##
## Targets (targets()): your waypoint, the exchange's hangar lane for your
## ship class, your base or the local station, the three densest belt fields
## (worked out from the rocks every few seconds, since the belt orbits), and
## the landing corridors of the planet and its moons. The HUD draws them as
## far markers with distances (visor.gd FarMarkers) and the minimap pins the
## ones past its edge.
##
## Look (draw_voxel, called by art/voxel_world.gd): while the drive spools,
## plasma closes in on the hull and lightning crawls over it; it leaves in a
## burst with its own ghosts strung out behind; in the jump a bow wave of
## plasma rides ahead of the ship and comets stream past; it comes out in
## another burst (red if it was interdicted). Models: art/energy.gd.
##
## State is runtime only: a save made mid-hop loads with the ship where the
## hop had got to.

var g

const SPOOL := 3.0              # seconds to wind up the drive
const MIN_D := 4000.0           # nearer than this, cruise is the way
const AUTO_D := 9000.0          # autopilot legs longer than this hop on their own
const DRIVE_BASE := 0.5         # drive fuel per hop...
const DRIVE_PER_KM := 0.08      # ...plus this a km
const ARRIVE_SPEED := 0.6       # share of top speed you come out at
const FIELDS := 3               # belt fields offered as targets
const FIELD_SECTORS := 24
const FIELD_REFRESH := 5.0      # seconds between field surveys
const COL := Color(0.3, 0.62, 1.0)
const COL2 := Color(0.62, 0.36, 1.0)
const RED := Color(1.0, 0.25, 0.15)
const Energy = preload("res://src/art/energy.gd")
const Blasts = preload("res://src/art/blasts.gd")
const TURN := 2.4               # radians a second the ship swings while spooling

var phase := ""                 # "" | "spool" | "jump"
var target := {}                # {key, name, p, gap, kind}
var spool := 0.0
var why := ""                   # why the last try was refused ("" = none)
var from := Vector2.ZERO
var to := Vector2.ZERO
var t := 0.0
var dur := 0.0
var stop_at := 1.0              # 0..1 along the line where the hop ends (< 1: interdicted)
var auto_hop := true            # the autopilot hops long legs (off in smoke tests unless a test turns it on)
var auto_tried = null           # the waypoint the autopilot last tried to hop to
var hops := 0                   # hops made this session
var marks: Array = []           # bursts left where a hop began or ended: {p, a, t0, dur, col, r}
var _fields: Array = []
var _fields_t := -99.0
var _fields_wi := -1

func _init(game):
	g = game
	auto_hop = not g.smoke

func busy() -> bool:
	return phase != ""

func jumping() -> bool:
	return phase == "jump"

func spool_frac() -> float:
	return clampf(spool / SPOOL, 0.0, 1.0) if phase == "spool" else 0.0

## Drive fuel a hop of `d` world units costs.
func cost(d: float) -> float:
	return snappedf(DRIVE_BASE + DRIVE_PER_KM * d / 1000.0, 0.1)

## Seconds a hop of `d` takes once the drive has spooled.
func hop_time(d: float) -> float:
	return clampf(2.0 + d / 9000.0, 2.5, 6.0)

# ---------------------------------------------------------------- targets

func _inside_border(p: Vector2) -> bool:
	return p.distance_to(g.ship.border_centre()) < g.ship.border() - 200.0

## Everything you can hop to here, nearest first:
## [{key, name, p, gap, kind, d}] (gap = how far short of p you come out).
func targets() -> Array:
	var out: Array = []
	var wi := int(g.S.current)
	if g.get("law") != null and g.law.in_prison():
		return out
	var pl: Vector2 = g.S.player
	if g.waypoint != null:
		out.append({"key": "waypoint", "name": _wp_name(), "p": Vector2(g.waypoint), "gap": 0.0, "kind": "waypoint"})
	if g.get("exchange") != null:
		for c in g.exchange.spots(wi):
			out.append({"key": "exchange", "name": g.exchange.label(wi), "p": g.exchange.entry_of(c, wi), "gap": 0.0, "kind": "exchange"})
		var dp: Dictionary = g.exchange.den_port(wi) if g.exchange.has_method("den_port") else {}
		if not dp.is_empty():
			out.append({"key": "den", "name": g.exchange.port_label(dp), "p": dp.entry, "gap": 0.0, "kind": "exchange"})
		for pt in g.fermata.ports(wi):
			out.append({"key": "fermata", "name": g.exchange.port_label(pt).capitalize(), "p": pt.entry, "gap": 0.0, "kind": "exchange"})
		for pt in g.mothers.ports(wi):
			out.append({"key": str(pt.mother), "name": g.exchange.port_label(pt), "p": pt.entry, "gap": 0.0, "kind": "exchange"})
		for pt in g.dens.ports(wi):
			if g.dens.found(str(pt.lair)):
				out.append({"key": "den:" + str(pt.lair), "name": g.exchange.port_label(pt), "p": pt.entry, "gap": 0.0, "kind": "exchange"})
	var hub: String = g.base.hub_kind(wi) if g.get("base") != null else "station"
	if hub != "none":
		out.append({"key": "home", "name": "Your base" if hub == "hub" else "Station", "p": Vector2.ZERO, "gap": maxf(450.0, g.base_hull.reach() + 200.0) if g.base_hull.on(wi) else 450.0, "kind": "home"})
	if g.get("gates") != null:
		for gt in g.gates.here_list():
			out.append({"key": "gate_" + str(gt.id), "name": str(gt.name), "p": gt.p, "gap": 600.0, "kind": "gate"})
	var n := 0
	for f in fields(wi):
		n += 1
		out.append({"key": "field%d" % n, "name": "Belt field %d" % n, "p": f, "gap": 350.0, "kind": "field"})
	if g.get("landing") != null:
		for b in g.landing.bodies(wi):
			var key := str(b.key)
			if g.waypoint != null and g.landing.corridor(key, wi).distance_to(g.waypoint) < 2.0:
				continue                      # the waypoint already says so
			out.append({"key": "land_" + key, "name": "Landing: " + str(b.name), "p": g.landing.corridor(key, wi),
				"gap": g.landing.corridor_r(key) * 0.6, "kind": "land"})
	var keep: Array = []
	for o in out:
		if _inside_border(o.p) or o.kind == "waypoint":
			o.d = pl.distance_to(o.p)
			keep.append(o)
	keep.sort_custom(func(a, b): return float(a.d) < float(b.d))
	return keep

## The waypoint goes by the landing site it stands on.
func _wp_name() -> String:
	var k: String = g.landing.beacons.aim() if g.get("landing") != null else ""
	return str(g.landing.site(k).get("name", "Waypoint")) if k != "" else "Waypoint"

func target_by_key(key: String) -> Dictionary:
	for o in targets():
		if str(o.key) == key:
			return o
	return {}

## The densest stretches of the belt: rocks binned by bearing round the
## ring, the busiest sectors (not side by side), each at its rocks' mean.
func fields(wi: int) -> Array:
	if wi == _fields_wi and float(g.time) - _fields_t < FIELD_REFRESH:
		return _fields
	_fields_wi = wi
	_fields_t = float(g.time)
	_fields = []
	var w: Dictionary = g.S.worlds[wi]
	if w.get("stub", false) or w.get("no_belt", false):
		return _fields
	var c: Vector2 = g.rocks.ring(wi).c
	var cnt: Array = []
	var sum: Array = []
	for i in range(FIELD_SECTORS):
		cnt.append(0)
		sum.append(Vector2.ZERO)
	for r in w.rocks:
		var k := posmod(int(floor(((r.p as Vector2) - c).angle() / TAU * FIELD_SECTORS)), FIELD_SECTORS)
		cnt[k] += 1
		sum[k] += r.p
	var used: Array = []
	for n in range(FIELDS):
		var best := -1
		for i in range(FIELD_SECTORS):
			if int(cnt[i]) < 6 or used.has(i) or used.has((i + 1) % FIELD_SECTORS) or used.has(posmod(i - 1, FIELD_SECTORS)):
				continue
			if best < 0 or int(cnt[i]) > int(cnt[best]):
				best = i
		if best < 0:
			break
		used.append(best)
		_fields.append(((sum[best] as Vector2) / float(cnt[best])).round())
	return _fields

## The key's pick: the waypoint when it is far enough, else the far target
## nearest the ship's nose.
func pick() -> Dictionary:
	var all := targets()
	for o in all:
		if o.kind == "waypoint" and float(o.d) >= MIN_D:
			return o
	var fwd := Vector2.from_angle(float(g.S.facing))
	var best := {}
	var bs := -INF
	for o in all:
		if float(o.d) < MIN_D or o.kind == "waypoint":
			continue
		var s := fwd.dot(((o.p as Vector2) - g.S.player).normalized())
		if s > bs:
			bs = s
			best = o
	return best

# ------------------------------------------------------------------ rules

## Why a hop to `o` can't spool now ("" = it can).
func block(o: Dictionary) -> String:
	if o.is_empty():
		return "no target 4 km or more away"
	if g.get("law") != null and g.law.in_prison():
		return "not from the prison yard"
	if g.pilot.claim_pending() or g.combat.flag_down():
		return "no ship"
	if g.get("exchange") != null and g.exchange.inside():
		return "docked"
	if g.get("landing") != null and (g.landing.landed() or g.landing.busy()):
		return "landing"
	if g.travel_events.amb.snared():
		return "a snare ship is holding your drive"
	if g.universe.cooldown() > 0.0:
		return "recharging (%ds)" % int(ceil(g.universe.cooldown()))
	var d: float = g.S.player.distance_to(o.p)
	if d < MIN_D:
		return "too close (%d km minimum)" % int(MIN_D / 1000.0)
	if g.universe.drive() + 0.001 < cost(d):
		return "drive fuel low (%.1f needed)" % cost(d)
	var cb: String = g.ship.cruise_block(Vector2.ZERO)
	if cb != "" and not (cb == "hostiles near" and g.travel_events.amb.drive_free()):
		return cb
	return ""

## Start spooling toward `o` (a targets() entry). Returns "" or why not.
func engage(o: Dictionary) -> String:
	why = block(o)
	if why != "":
		return why
	target = o
	phase = "spool"
	spool = 0.0
	g.ship.autopilot = false
	return ""

func cancel(msg := ""):
	if phase == "spool":
		phase = ""
		spool = 0.0
		if msg != "":
			g.notify("Lightspeed cancelled: " + msg, Color("#ff8a4a"))

## The lightspeed key: spool to the pick, or cancel a spool.
func press():
	if phase == "spool":
		cancel("drive spun down")
		return
	if phase == "jump":
		return
	var o := pick()
	var r := engage(o)
	if r != "":
		g.notify("No lightspeed: " + r, Color("#ff8a4a"))
	else:
		g.notify("Lightspeed spooling: %s, %s" % [str(o.name), _km(float(o.d))], Color("#9fe8ff"))

## Hop to a target from the pilot console.
func go(key: String):
	var o := target_by_key(key)
	var r := engage(o)
	if r != "":
		g.notify("No lightspeed: " + r, Color("#ff8a4a"))

# --------------------------------------------------------------- stepping

## Each frame in flight (before the ship flies). Returns true while a jump
## moves the ship, so game.gd skips normal flight.
func step(dt: float) -> bool:
	if phase == "spool":
		_step_spool(dt)
	if phase == "jump":
		_step_jump(dt)
		return true
	return false

func _step_spool(dt: float):
	# moving targets (belt fields orbit) keep their latest spot
	var fresh := target_by_key(str(target.key))
	if not fresh.is_empty():
		target = fresh
	var r := block(target)
	if r != "":
		cancel(r)
		return
	var p: Vector2 = g.S.player
	var want := ((target.p as Vector2) - p).angle()
	var f := float(g.S.facing)
	g.S.facing = f + clampf(wrapf(want - f, -PI, PI), -TURN * dt, TURN * dt)
	spool += dt
	if spool >= SPOOL and absf(wrapf(want - float(g.S.facing), -PI, PI)) < 0.25:
		_depart()

func _depart():
	var p: Vector2 = g.S.player
	var dir := ((target.p as Vector2) - p).normalized()
	to = _arrival(p, target.p, float(target.gap))
	from = p
	var d := from.distance_to(to)
	g.universe.st().drive = maxf(0.0, g.universe.drive() - cost(d))
	g.universe.start_cooldown()
	dur = hop_time(d)
	t = 0.0
	stop_at = 1.0
	phase = "jump"
	hops += 1
	g.S.stats["lightspeed_hops"] = int(g.S.stats.get("lightspeed_hops", 0)) + 1
	g.S.facing = dir.angle()
	g.ship.autopilot = false
	g.ship.cruise_k = 1.0
	_mark(p, dir.angle(), COL, 1.0)
	if g.get("audio") != null and not g.smoke:
		g.audio.play("warp", p)
	# the hop is a trip: an ambush interdicts it partway, anything else
	# waits for you at the far end
	var te = g.get("travel_events")
	if te != null:
		var kind: String = te.roll_hop(int(g.S.current))
		if kind == "ambush":
			stop_at = te.rng.randf_range(0.35, 0.75)
			dur *= stop_at
	if g.bus:
		g.bus.emit_event("lightspeed", {"wi": int(g.S.current), "from": from, "to": to, "interdicted": stop_at < 1.0})

## Where a hop toward `goal` comes out: `gap` short of it, backed off along
## the line until clear of solid stations and rocks.
func _arrival(p: Vector2, goal: Vector2, gap: float) -> Vector2:
	var dir := (goal - p).normalized()
	var a := goal - dir * gap
	var wi := int(g.S.current)
	for i in range(40):
		var clear: bool = g.rocks.query(wi, a, 140.0).is_empty()
		if clear:
			for b in g.ship.bodies(wi):
				if a.distance_to(b[0]) < float(b[1]) + 120.0:
					clear = false
					break
		if clear:
			break
		a -= dir * 150.0
	return a.round()

func _step_jump(dt: float):
	t += dt
	var k := clampf(t / maxf(0.01, dur), 0.0, 1.0)
	# ease in and out along the stretch actually flown
	var e := k * k * (3.0 - 2.0 * k)
	var end := from.lerp(to, stop_at)
	var prev: Vector2 = g.S.player
	g.S.player = from.lerp(end, e)
	g.S.velocity = (g.S.player - prev) / maxf(dt, 0.001)
	g.ship.cruise_k = 1.0
	if k >= 1.0:
		_arrive()

func _arrive():
	var dir := (to - from).normalized()
	var top := float(g.ship.st.get("top", 200.0))
	g.S.player = from.lerp(to, stop_at).round()
	g.S.velocity = dir * top * ARRIVE_SPEED
	g.ship.cruise_k = 0.0
	g.ship.cruise_spool = 0.0
	phase = ""
	spool = 0.0
	var interdicted := stop_at < 1.0
	_mark(g.S.player, dir.angle(), RED if interdicted else COL, 1.35 if interdicted else 1.0)
	if interdicted:
		g.S.velocity = dir * top * 0.2
		g.notify("Interdicted! Pirates pulled you out of lightspeed", Color("#ff5a4a"))
		var te = g.get("travel_events")
		if te != null:
			te.queue("ambush", int(g.S.current))
			te.ev.wait = te.START_DELAY
	elif str(target.get("kind", "")) == "waypoint":
		g.waypoint = null
	if not g.smoke:
		g.notify(("Dropped out short of " if interdicted else "Arrived: ") + str(target.get("name", "target")), Color("#9fe8ff"))
	target = {}

## Autopilot hook (game.gd): very long legs to a waypoint hop on their own,
## once per waypoint.
func autopilot(dest: Vector2, d: float):
	if not auto_hop or phase != "" or g.waypoint == null or d < AUTO_D:
		return
	if auto_tried != null and (auto_tried as Vector2).distance_to(g.waypoint) < 1.0:
		return
	auto_tried = Vector2(g.waypoint)
	var o := target_by_key("waypoint")
	if engage(o) == "":
		g.notify("Autopilot: lightspeed to the waypoint, %s" % _km(float(o.d)), Color("#9fe8ff"))

## Pilot console entries: [label, key, distance, ok].
func console() -> Array:
	var out: Array = []
	for o in targets():
		var d := float(o.d)
		if d < MIN_D:
			continue
		out.append(["Lightspeed: %s  ·  %s  ·  %.1f drive" % [str(o.name), _km(d), cost(d)], str(o.key)])
	return out

func _km(d: float) -> String:
	return "%.1f km" % (d / 1000.0) if d >= 1000.0 else "%d m" % int(d)

# --------------------------------------------------------------- the look

func _mark(p: Vector2, a: float, col: Color, k: float):
	if g.smoke:
		return
	marks.append({"p": p, "a": a, "t0": float(g.time), "dur": 0.9 * k, "col": col, "r": 190.0 * k})
	g.shake(7.0 * k)
	g.flash(col.lightened(0.5), 0.3)

func draw_voxel(v):
	var now := float(g.time)
	for i in range(marks.size() - 1, -1, -1):
		var m: Dictionary = marks[i]
		var u := (now - float(m.t0)) / float(m.dur)
		if u >= 1.0 or u < 0.0:
			marks.remove_at(i)
			continue
		var p: Vector2 = m.p
		var r := float(m.r)
		if not g.drawer.visible(p, r * 1.6):
			continue
		Blasts.burn(v, "crown", p, u, r, m.a, 0.0, p.y - r * 0.4, v.energy(m.col))
		Blasts.burn(v, "nova", p, minf(1.0, u * 1.4), r * 0.45, m.a, 0.0, p.y - 3.0, v.energy(m.col, 0.1))
		g.blasts.wave(p, r * 1.7, u, m.col, float(m.t0))
		v.add_light(p, 30.0, r * 3.0, m.col, 2.4 * (1.0 - u))
	if phase == "" or not g.vworld.ship_shown():
		return
	var me: Vector2 = g.S.player
	var face := float(g.S.facing)
	var nose := Vector2.from_angle(face)
	var hull: String = g.vworld.hull_name()
	var hsc: float = g.vworld.hull_scale()
	var half := maxf(30.0, float(g.vworld.hull_half_length()))
	var ports: Array = v.anchor(hull, "engine", me, face, hsc)
	if phase == "spool":
		_draw_spool(v, me, nose, half, ports, now)
	else:
		_draw_jump(v, me, nose, half, ports, hull, hsc, now)

## The drive winding up round the hull.
func _draw_spool(v, me: Vector2, nose: Vector2, half: float, ports: Array, now: float):
	var f := spool_frac()
	var a := nose.angle()
	Energy.loop(v, "halo", me, 6.0, now * (0.8 + 4.0 * f), half * (3.4 - 2.0 * f) / Energy.HALO_R, now, v.energy(COL2, 0.0, 0.8 - 0.7 * f), me.y - half)
	Energy.shell(v, me, half * (1.75 - 0.6 * f), v.energy(COL, 0.0, 0.85 - 0.6 * f), now * (1.0 + 2.0 * f), 6.0, me.y + 2.0)
	# the light it is folding: it falls in from ahead
	var tip := me + nose * half * 1.05
	for i in range(12):
		var k := fposmod(now * (0.6 + 1.2 * f) + i / 12.0, 1.0)
		var b := a + (float(i % 6) - 2.5) * 0.42 * (1.0 - 0.6 * k)
		var q := tip + Vector2.from_angle(b) * lerpf(half * 4.5, 0.0, k)
		Energy.loop(v, "comet", q, 9.0, b + PI, 1.2 - 0.6 * k, now + i, v.energy(COL if i % 2 else COL2, 0.0, clampf(1.0 - f * 1.4 - k * 0.3, 0.0, 0.9)), q.y - 2.0)
	Energy.orb(v, tip, 4.0 + half * 0.3 * f, v.energy(COL, 0.2 * f), now, 9.0, tip.y + 4.0)
	var sd := int(now * 16.0)
	for i in range(int(f * 5.0)):
		var o := Vector2.from_angle(float(hash(sd * 7 + i) % 628) * 0.01) * half * 1.25
		Energy.bolt(v, me + o, me + o.rotated(1.1) * 0.8, v.energy(COL2, 0.15), sd + i, 0.5 + 0.4 * f, 8.0, 18.0, me.y + 4.0)
	for i in range(mini(4, ports.size())):
		Energy.exhaust(v, ports[i], a, 0.9 + 1.6 * f + 0.15 * sin(now * 40.0 + i), now + i * 0.1, v.energy(COL, 0.1), 8.0, me.y - 1.0)
	v.add_light(tip, 16.0, half * (2.0 + 4.0 * f), COL, 0.6 + 1.8 * f)

## At lightspeed: the ship behind its bow wave.
func _draw_jump(v, me: Vector2, nose: Vector2, half: float, ports: Array, hull: String, hsc: float, now: float):
	var a := nose.angle()
	var side := nose.orthogonal()
	var k := clampf(t / maxf(0.01, dur), 0.0, 1.0)
	var full := clampf(minf(t, dur - t) / 0.5, 0.0, 1.0)         # in and out of speed
	Energy.loop(v, "spear", me + nose * half * 0.5, 8.0, a, half / 21.0, now, v.energy(COL, 0.05, 0.95 - 0.8 * full), me.y + 3.0)
	# its own image, strung out behind
	for i in range(1, 5):
		v.put(hull, me - nose * half * 0.9 * i * full, a, hsc, v.energy(COL if i % 2 else COL2, -0.1, 0.4 + 0.13 * i), 0.0, me.y - 3.0 - i)
	for i in range(mini(4, ports.size())):
		var p: Vector2 = ports[i]
		Energy.exhaust(v, p, a, 2.4 + 0.3 * sin(now * 40.0 + i), now + i * 0.1, v.energy(COL, 0.15), 8.0, me.y - 1.0)
		Energy.beam(v, p - nose * 24.0, p - nose * (60.0 + 520.0 * full), v.energy(COL2, -0.05, 0.25), now + i, 7.0, 8.0, "jet", me.y - 9.0)
	# what it flies past
	for i in range(34):
		var lane := (float((i * 53) % 34) / 33.0 - 0.5) * 2.0
		var away := absf(lane)
		var x := lerpf(1100.0, -1100.0, fposmod(now * (1.5 + 0.8 * float(i % 5) / 4.0) + i * 0.618, 1.0))
		var q := me + nose * x + side * (lane * 620.0 + signf(lane) * half * 1.6)
		if g.drawer.visible(q, 90.0):
			Energy.loop(v, "comet", q, float((i * 37) % 80) - 30.0, a, 1.6 + 1.8 * away, now + i, v.energy(COL if i % 3 else COL2, -0.05, 0.95 - 0.9 * full), q.y - 300.0)
	var sd := int(now * 16.0)
	for i in range(2):
		var s := 1.0 if i else -1.0
		Energy.bolt(v, me + nose * half * 1.3, me - nose * half * (1.0 + float(hash(sd + i) % 100) * 0.01) + side * s * half * 1.1, v.energy(COL2, 0.15), sd + i, 0.6, 9.0, 12.0, me.y + 4.0)
	v.add_light(me + nose * half, 20.0, half * 6.0, COL, 1.6 * full)
	v.add_light(me - nose * half, 20.0, half * 5.0, COL2, 1.2 * full * (1.0 - 0.3 * k))
