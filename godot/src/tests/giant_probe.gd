extends RefCounted
## Dev probe: a bot hunts a giant beast from its bait to its end, and says how
## it went. Run:
##   godot --headless --path godot -- --smoke --giant-bot [--gb-kind worm|hill|kraken|ray|stilt|crab|stag] [--gb-tier 3-5] [--gb-kit mid|late|elite] [--gb-reps 3] [--gb-care 0..1] [--gb-trace]
## care: how well it plays (0 stands about, 1 heeds every warning in time).

const G := preload("res://src/planets/giants/giants.gd")
const DT := 1.0 / 60.0

var g
var t
var sc
var h
var w
var aim_dir := Vector2.RIGHT
var move_dir := Vector2.ZERO
var ads := false
var sprint := false
var nade_to := Vector2.INF
var care := 0.8
var rng := RandomNumberGenerator.new()
var react := {}                    # mark: when the bot noticed it
var shots := 0
var pens := 0
var nades := 0
var hits: Array = []
var last_hp := 0.0
var nade_t := -9.0
var swap_t := -9.0
var camps := 0
var kind := "worm"
var form := ""                    # a cousin of it (giants.gd FORMS)

func _init(game, tests):
	g = game
	t = tests

func arg(k: String, d: String) -> String:
	var a := OS.get_cmdline_user_args()
	var i := a.find(k)
	return a[i + 1] if i >= 0 and i + 1 < a.size() else d

func run():
	kind = arg("--gb-kind", "worm")
	form = arg("--gb-form", "")
	var tier := int(arg("--gb-tier", "4"))
	var kit := arg("--gb-kit", ["mid", "late", "elite"][tier - 3])
	care = float(arg("--gb-care", "0.8"))
	for i in range(int(arg("--gb-reps", "2"))):
		print(one(tier, kit, 11 + i * 37 + int(arg("--gb-seed", "0"))))

func board(tier: int, seed_v: int):
	var lands: Array = g.sites.all().filter(func(q): return bool(q.get("wild", false)) and G.Biomes.key_of(q) in G.KINDS[kind].biomes)
	var homes := lands.filter(func(q): return str(G.KINDS[kind].get("forms", {}).get(G.Biomes.key_of(q), "")) == form)
	var st: Dictionary = lands[0] if homes.is_empty() else homes[0]
	if not g.ground.active().is_empty():
		g.ground.abandon()
	if g.scenes.in_mode():
		g.scenes.exit({})
	var m: Dictionary = g.giants.make(kind, g.db.system_of(g.sites.planet_of(st)), st)
	if homes.is_empty():                             # the Storm ray its cousins are built on lives nowhere any more
		m.hunt.erase("form")
	m.tier = tier
	m.seed = seed_v
	g.ground.st().active = m
	g.S.current = g.sites.planet_of(st)
	g.sites.enter(str(st.key), 0, {})
	sc = g.sites.scene()
	h = sc.giant if sc != null else null
	w = h.beast if h != null else null
	if sc != null:
		sc.pfly = null
	return m

func one(tier: int, kit: String, seed_v: int) -> String:
	t.fresh()
	g.settings[g.devmode.KEY] = false
	preload("res://src/onfoot/foot_bot.gd").dev_kit(g, kit)
	g.giants.rng.seed = seed_v
	rng.seed = seed_v
	var m: Dictionary = board(tier, seed_v)
	sc.bot = self
	w.rng.seed = seed_v
	m.hunt.read = G.KINDS[kind].signs.map(func(x): return x.key)
	h.phase = "bait"
	sc.player.p = h.baits[0].p + Vector2(0, 90)
	g.personal.st().grenades = 3
	h._baited(h.baits[0])
	shots = 0
	pens = 0
	nades = 0
	camps = 0
	hits = []
	last_hp = float(sc.player.hp) + float(sc.player.shield)
	var time := 0.0
	var marks := {}
	var trace := "--gb-trace" in OS.get_cmdline_user_args()
	var ph := ""
	up_n = 0
	up_t = 0.0
	over_n = 0
	while time < 480.0 and not sc.dead and h.phase != "dead":
		var before := int(sc.player.ammo)
		var gun0 := int(g.personal.st().gun)
		think()
		sc._process(DT)
		if int(sc.player.ammo) < before and int(g.personal.st().gun) == gun0:
			shots += before - int(sc.player.ammo)
		var now: float = float(sc.player.hp) + float(sc.player.shield)
		if now < last_hp - 1.0:
			hits.append(["ride" if kind == "hill" and w.holds() else "held" if w.has_method("holds") and w.holds() else w.st if kind in ["ray", "stilt", "crab", "stag"] else (w.move if w.move != "" else w.st) if kind in ["hill", "kraken"] else "swallowed" if kind == "worm" and not w.swallow.is_empty() else w.move if kind == "worm" and w.st != "path" else w.st, int(last_hp - now)])
			if trace:
				print("   %5.1f hit %d by %s, left %d+%d" % [time, int(last_hp - now), w.st, int(sc.player.hp), int(sc.player.shield)] + (" arms %s wet %s" % [str(w.arms.map(func(a): return a.st + "%.1f" % a.t)), str(h.lake.wet.get("t", -1.0)).left(4)] if kind == "kraken" else ""))
		last_hp = now
		time += DT
		if kind == "hill":
			up_n += 1 if w.ride.going() and not was_up else 0
			up_t += DT if w.ride.on() else 0.0
			over_n += 1 if w.lies and not was_over else 0
			was_up = w.ride.going()
			was_over = w.lies
		if h.phase != ph:
			ph = h.phase
			marks[ph] = int(time)
		if trace and fmod(time, 10.0) < DT:
			print("  %5.1f %s/%s hp %.0f%% you %d+%d ammo %d mags %d broken %s" % [time, h.phase, w.st, w.frac() * 100.0, int(sc.player.hp), int(sc.player.shield), int(sc.player.ammo), sc.spare_mags(), str(w.broken_parts())] + (" at %s you %s" % [Vector2i(w.p), Vector2i(sc.player.p)] if kind == "kraken" else ""))
	var by := {}
	for x in hits:
		by[x[0]] = [int(by.get(x[0], [0, 0])[0]) + 1, int(by.get(x[0], [0, 0])[1]) + int(x[1])]
	if kind == "hill":
		print("  up on it %d times, %d s in all, scutes left %d, thrown over %d times" % [up_n, int(up_t), w.ride.whole(), over_n])
	return "tier %d %s: %s after %d s, beast %.0f%%, you %d of %d, %d shots, %d grenades, %d pens, %d camp, %d falls, broken %s, hits %s, phases %s" % [tier, kit, "KILLED IT" if h.phase == "dead" else ("died" if sc.dead else "ran out of time"), int(time), w.frac() * 100.0,
		int(sc.player.hp), int(g.personal.max_hp()), shots, nades, pens, camps, int(h.terms.get("tries", 0)), str(w.broken_parts()), str(by), str(marks)]

func think():
	var pl: Dictionary = sc.player
	var p: Vector2 = pl.p
	move_dir = Vector2.ZERO
	sprint = false
	ads = false
	if sc.loot_ui != null:
		sc.close_loot()
	if kind == "worm" and not w.swallow.is_empty() or kind != "hill" and w.has_method("holds") and w.holds():
		fire(Vector2.RIGHT)
		return
	if float(pl.hp) < g.personal.max_hp() * 0.5 and int(g.personal.st().medpens) > 0:
		var was := int(g.personal.st().medpens)
		sc.medpen()
		pens += was - int(g.personal.st().medpens)
	# a dry gun: draw the other, and then there is the old hunter's camp
	var ps: Dictionary = g.personal.st()
	var dry: bool = int(pl.ammo) <= 0 and float(pl.reload) <= 0.0 and sc.spare_mags() <= 0
	if dry and ps.guns.size() > 1 and sc.t - swap_t > 2.0:
		swap_t = sc.t
		ps.gun = (int(ps.gun) + 1) % ps.guns.size()
		sc.swapped()
		return
	if dry and not h.refilled and w.st in ["deep", "swim", "arms", "spent", "slump", "beach", "slide", "hunt", "path", "run", "last", "prowl", "stun", "pant", "roar", "close", "wind", "stuck", "tofeed", "rise", "spent", "feed", "march", "grab", "stuck", "lunge", "drained", "open", "jammed", "burst"]:
		go(h.camp, 20.0)
		if p.distance_to(h.camp) < 30.0:
			sc.interact()
			camps += 1
		if kind in ["kraken", "crab"]:
			_keep_dry(p)
		return
	call("_think_" + kind, p)
	if kind in ["hill", "kraken"] and h.phase != "wake" and float(pl.stam) < 55.0 and float(pl.roll) <= 0.0:
		sprint = false                                    # breath for the next roll
	if kind in ["kraken", "crab"]:
		_keep_dry(p)

## The Great worm, the Hillback and the Ice kraken: every blow has its own way out.
func _dodge_moves(p: Vector2) -> bool:
	var to := Vector2.ZERO
	for m in w.marks():
		var id := "%s%d" % [w.move, w.brain.si]
		var c: Vector2 = m.p
		var l := p.distance_to(c)
		if m.has("ring"):
			var gap: float = l - float(m.r)
			if gap > 0.0 and gap < 30.0 and h.rock(p).is_empty() and _seen(id + "r") and _knows(id + "r"):
				_roll_to((c - p).normalized())
				return true
		elif m.has("wait"):
			_seen(id + "r")
		elif m.has("a0"):
			id += str(m.get("id", ""))
			if l > float(m.r) + 8.0 or not _seen(id):
				continue
			var tang: Vector2 = (p - c).normalized().orthogonal() * float(m.way)      # the way it comes round
			var arc: float = angle_difference(float(m.a0), (p - c).angle()) * float(m.way) * l
			if float(m.k) >= 1.0 and arc > 0.0 and arc < 105.0 and _knows(id):
				_roll_to(-tang)
				return true
			to += (p - c).normalized()
		elif m.has("to"):
			var q := Geometry2D.get_closest_point_to_segment(p, m.p, m.to)
			id += str(m.get("id", ""))
			if p.distance_to(q) < float(m.r) + 13.0 and _seen(id + "l"):
				var n: Vector2 = (Vector2(m.to) - Vector2(m.p)).normalized().orthogonal()
				to = n * (1.0 if (p - q).dot(n) >= 0.0 else -1.0)
				if m.has("front") and (float(m.front) < 1.0 or p.distance_to(m.p) > 130.0):
					continue                                  # a crack: roll when it gets here
				if float(m.k) > 0.86 and _knows(id + "l"):
					_roll_to(to)
					return true
		elif l < float(m.r) + 13.0:
			var at := "%d,%d" % [int(c.x) / 40, int(c.y) / 40] if not m.has("id") else id + str(m.id)
			if not _seen(at):
				continue
			to += (p - c).normalized() if l > 2.0 else Vector2(1, 0.3).normalized()
			if float(m.k) > 0.85 and _knows(at):
				_roll_to(to.normalized())
				return true
	if to.length() > 0.1:
		move_dir = to.normalized()
		sprint = true
		return true
	return false

func _think_worm(p: Vector2):
	var pl: Dictionary = sc.player
	if h.phase == "wake":
		go(near_rock(p))
		return
	if h.phase == "run":
		if int(pl.ammo) < int(sc.stats().mag):
			sc.reload()
		go(w.p, 150.0)
		return
	var busy := _dodge_moves(p)
	if float(pl.roll) > 0.0:
		return
	var soft := soft_spot()
	var on: bool = w.st in w.OPENS
	if not busy:
		if w.st == "coil":
			_through_coil(p)
		elif w.st == "pit":
			move_dir = (p - Vector2(w.ring.p)).normalized() if p.distance_to(w.ring.p) > 4.0 else Vector2.RIGHT
			sprint = p.distance_to(w.ring.p) < 200.0
		elif on:
			var off: float = p.distance_to(soft)
			if soft != Vector2.INF and off > 240.0:
				go(soft, 180.0)
			elif off < 60.0:
				move_dir = (p - soft).normalized()
		elif w.st in ["stand", "last"]:
			if p.distance_to(w.base) < 250.0:
				move_dir = (p - Vector2(w.base)).normalized()
				sprint = w.move == "inhale"
			elif p.distance_to(w.base) > 310.0:
				go(w.base, 270.0)
		elif w.st == "hunt" and not w.wary and h.rock(p).is_empty() and near_rock(p).distance_to(p) < 260.0:
			go(near_rock(p))
	if w.st in ["stand", "last", "gasp"] and w.gape > 0.55 and w.mouth != Vector2.INF and p.distance_to(w.mouth) < 290.0 and int(g.personal.st().grenades) > 0 and sc.t - nade_t > 3.0 and rng.randf() < 0.02 * care:
		nade_to = w.mouth
		if sc.grenade():
			nades += 1
			nade_t = sc.t
	shoot()
	if not on and w.gape < 0.5 and int(pl.ammo) < int(sc.stats().mag) * 0.6 and float(pl.reload) <= 0.0:
		sc.reload()

## Out through a gap, while there is one.
func _through_coil(p: Vector2):
	var best := Vector2.ZERO
	var bs := -INF
	for k in range(24):
		var a := k * TAU / 24.0
		var q: Vector2 = Vector2(w.ring.p) + Vector2.from_angle(a) * float(w.ring.r)
		var lo := INF
		for c in w.line:
			if Vector2(c.x, c.y).distance_to(q) < 62.0:
				lo = minf(lo, absf(c.z - h.ground(q) - 10.0))
		var sc_ := minf(lo, 90.0) - p.distance_to(q) * 0.25
		if sc_ > bs:
			bs = sc_
			best = q
	if p.distance_to(w.ring.p) < float(w.ring.r) + 40.0:
		move_dir = (best - p).normalized() if p.distance_to(best) > 14.0 else (best - Vector2(w.ring.p)).normalized()
		sprint = true

## The Hillback: keep rock at your back, and shoot whatever is soft.
func _think_hill(p: Vector2):
	var pl: Dictionary = sc.player
	if h.phase == "wake":
		if p.distance_to(h.bait_at) < 260.0:
			move_dir = (p - Vector2(h.bait_at)).normalized()
			sprint = true
		return
	if h.phase == "run":
		if int(pl.ammo) < int(sc.stats().mag):
			sc.reload()
		go(w.p, 260.0)
		return
	if w.ride.going():
		_on_the_hill()
		return
	if climbs and w.ride.can():
		var q: Vector2 = w.ride.leg_near(p)
		if p.distance_to(q) < 44.0:
			w.use("climb")
			return
		if p.distance_to(q) < 260.0:
			go(q, 10.0)
			return
	var busy := _dodge_moves(p)
	if float(pl.roll) > 0.0:
		return
	for x in w.pools:
		if not busy and p.distance_to(x.p) < w.POOL_R + 10.0:
			move_dir = (p - Vector2(x.p)).normalized() if p.distance_to(x.p) > 2.0 else Vector2.RIGHT
			busy = true
	if busy:
		pass
	elif w.st == "roar" and w.t > 0.0 and w.reel <= 0.0 and not w.sheltered(p):
		var a := angle_difference(Vector2(w.look.x, w.look.y).angle(), (p - w._mouth_p()).angle())
		if absf(a) < w.CONE + 0.1 and _seen("roar"):
			move_dir = (p - w.p).normalized().orthogonal() * (1.0 if a > 0.0 else -1.0)
			sprint = true
	elif w.st in w.OPENS and p.distance_to(w.look_at()) > 300.0:
		go(w.p, 220.0)
	elif h.phase == "last" and p.distance_to(w.p) > 330.0:
		go(w.p, 260.0)
	elif h.phase == "fight" and w.st in ["prowl", "close", "skid"]:
		# rock between it and beyond you: stand on its near side
		var best := INF
		var at := p
		var list: Array = h.slabs.filter(func(s): return int(s.state) < 2).map(func(s): return s.p)
		list.append(Vector2(clampf(p.x, h.field.position.x + 200.0, h.field.end.x - 200.0), h.field.position.y - 10.0))
		for q in list:
			var d: Vector2 = (w.p - Vector2(q)).normalized()
			var c: Vector2 = Vector2(q) + d * 74.0
			var far: float = p.distance_to(c) + maxf(0.0, 330.0 - w.p.distance_to(c)) * 2.0
			if far < best:
				best = far
				at = c
		go(at, 24.0)
	var x := _hill_spot(p)
	if x != Vector2.INF:
		if w.st == "roar" and w.t > -0.2 and w.reel <= 0.0 and w.mouth != Vector2.INF and p.distance_to(w._mouth_p()) < 255.0 and int(g.personal.st().grenades) > 0 and sc.t - nade_t > 3.0 and rng.randf() < 0.03 * care:
			nade_to = w._mouth_p()
			if sc.grenade():
				nades += 1
				nade_t = sc.t
		fire((x - p).normalized().rotated(rng.randfn(0.0, 0.04)))
	if int(pl.ammo) < int(sc.stats().mag) * 0.4 and float(pl.reload) <= 0.0 and w.st in ["prowl", "skid", "close"]:
		sc.reload()

var climbs := true
var up_n := 0                      # how often it got up there, and for how long
var up_t := 0.0
var over_n := 0
var was_up := false
var was_over := false

## On its back: shoot what glows, keep near the spine, and get off in time.
func _on_the_hill():
	var r = w.ride
	if not r.on():
		return
	var to := Vector2(0, -r.seat.y) if absf(r.seat.y) > 8.0 else Vector2.ZERO      # in its own directions
	var id: String = r.act_ + str(r.acts_done)
	match r.act_:
		"shake", "shake_two":
			var left: float = r.FLAT_T + r.AGAIN_T * r.struck - r.at
			if left < 0.16 and left > 0.0 and _seen(id) and _knows(id + str(r.struck)):
				_roll_to(Vector2(0, -signf(r.seat.y)).rotated(w.yaw))
				return
		"lean":
			if r.at > r.DIP_T and _seen(id):
				to = Vector2(0, -r.side)
		"tip":
			if _seen(id):
				w.use("leap")
				return
	for x in r.blobs + r.pools:
		if r.seat.distance_to(x.q) < r.SAP_R + 6.0:
			to = r.seat - x.q if r.seat.distance_to(x.q) > 1.0 else Vector2(1, 0)
	if to != Vector2.ZERO:
		move_dir = to.rotated(w.yaw).normalized()
	var best := INF
	var at := Vector2.INF
	for x in w.spots:
		var d: float = (x[0] as Vector2).distance_to(sc.player.p)
		if d < best:
			best = d
			at = x[0]
	if at != Vector2.INF:
		fire((at - sc.player.p).normalized().rotated(rng.randfn(0.0, 0.04)))
	if int(sc.player.ammo) <= 0 and float(sc.player.reload) <= 0.0:
		sc.reload()

## When the bot has taken this in: a moment after it could first be seen.
func _seen(id: String) -> bool:
	if not react.has(id) or sc.t - float(react[id][0]) > 4.0:
		react[id] = [sc.t, rng.randf_range(0.22, 0.45) + (1.0 - care) * rng.randf_range(0.0, 1.1), rng.randf() < 0.35 + 0.62 * care]
	return sc.t - float(react[id][0]) > float(react[id][1])

## A roll it has learned to time, or not this time.
func _knows(id: String) -> bool:
	return react.has(id) and bool(react[id][2])

func _roll_to(d: Vector2):
	if kind == "kraken":                                 # not into a hole, if there is another way
		for a in [0.0, PI, 0.5, -0.5, 0.9, -0.9]:
			if h.lake.firm(sc.player.p + d.rotated(a) * 80.0, 14.0):
				d = d.rotated(a)
				break
	move_dir = d
	if float(sc.player.roll) <= 0.0:
		sc.roll()

## The Storm ray: every blow has its own way out.
func _dodge_ray(p: Vector2) -> bool:
	var thin: Array = w.marks().filter(func(m): return m.has("thin"))
	var to := Vector2.ZERO
	for m in w.marks():
		var c: Vector2 = m.p
		var id := "%s%d" % [w.st, w.brain.si]
		if m.has("ring"):
			var gap: float = p.distance_to(c) - float(m.r)
			if gap > 0.0 and gap < 34.0 and _seen(id + "r") and _knows(id + "r"):
				_roll_to((c - p).normalized())
				return true
		elif m.has("nova"):
			if _seen(id):
				if (1.0 - float(m.k)) * (1.9 + w.warn() * 0.5) < 0.16 and _knows(id) and not w.covered(p):
					_roll_to(Vector2.RIGHT)
					return true
				var s := near_rock(p)
				if s.distance_to(p) < 260.0 and s.distance_to(p) > 1.0 and not w.covered(p):
					go(s + (s - c).normalized() * 78.0, 12.0)
					return true
		elif m.has("gap"):
			if not _seen("cage"):
				continue
			var g_: Vector2 = c + Vector2.from_angle(float(m.gap)) * (float(m.r) + 50.0)
			if p.distance_to(c) < float(m.r) + 24.0:
				var a := absf(angle_difference(float(m.gap), (p - c).angle()))
				go(g_ if a < 0.9 else c + Vector2.from_angle(float(m.gap)) * float(m.r) * 0.5, 6.0)
				sprint = true
				return true
		elif m.has("orb"):
			if p.distance_to(c) < 85.0:
				to += (p - c).normalized() * 2.0
		elif m.has("beam"):
			if p.distance_to(c) > float(w.BEAM_L) or not _seen("spin"):
				continue
			var a := angle_difference((c - Vector2(w.p)).angle(), (p - Vector2(w.p)).angle()) * float(m.way)
			var arc := absf(a) * p.distance_to(w.p)
			if arc < 34.0 and float(m.k) >= 1.0 and _knows("spin"):
				_roll_to((p - Vector2(w.p)).normalized().orthogonal() * float(m.way) * -signf(a))
				return true
			if arc < 90.0:
				to += (p - Vector2(w.p)).normalized().orthogonal() * float(m.way) * signf(a)
		elif m.has("a0"):
			for q in w._tail():
				var d: Vector2 = Vector2(q[0].x, q[0].y) - p
				if float(m.k) >= 1.0 and d.length() < 78.0 and _knows(id):
					_roll_to(d.normalized())
					return true
			if p.distance_to(c) < float(m.r) + 16.0 and _seen(id):
				to += (p - c).normalized()
		elif m.has("wait"):
			_seen(id + "r")
		elif m.has("to"):
			var q := Geometry2D.get_closest_point_to_segment(p, m.p, m.to)
			if p.distance_to(q) < float(m.r) + 13.0 and _seen(id):
				var n: Vector2 = (Vector2(m.to) - Vector2(m.p)).normalized().orthogonal()
				var s := 1.0 if (p - q).dot(n) >= 0.0 else -1.0
				to = n * s
				if float(m.k) >= 1.0 and p.distance_to(w.p) < 190.0 and _knows(id):
					_roll_to(n * s)
					return true
		elif p.distance_to(c) < float(m.r) + 13.0 and _seen("%d,%d" % [int(c.x) / 40, int(c.y) / 40]):
			to += (p - c).normalized() if p.distance_to(c) > 2.0 else Vector2(1, 0.3).normalized()
			if float(m.k) > 0.8 and rng.randf() < 0.3 * care:
				_roll_to(to.normalized())
				return true
	if to.length() > 0.1:
		move_dir = to.normalized()
		sprint = thin.is_empty()
		return true
	return false

func _think_ray(p: Vector2):
	var pl: Dictionary = sc.player
	if h.phase == "wake":
		if p.distance_to(h.bait_at) < 260.0:
			move_dir = (p - Vector2(h.bait_at)).normalized()
			sprint = true
		return
	if h.phase == "run":
		if int(pl.ammo) < int(sc.stats().mag):
			sc.reload()
		go(h.lair, 260.0)
		return
	var busy := _dodge_ray(p)
	if float(pl.roll) > 0.0:
		return
	var best := 0.0
	var at := Vector2.INF
	for x in w.orbs:
		if (x.p as Vector2).distance_to(p) < 210.0 and float(x.z) < 45.0:
			fire((Vector2(x.p) - p).normalized().rotated(rng.randfn(0.0, 0.05)))
			return
	for x in w.spots:
		var d: float = (x[0] as Vector2).distance_to(p)
		var k: float = w.soft(str(x[1])) - d * 0.0006
		if d < 430.0 and k > best:
			best = k
			at = x[0]
	var down: bool = w.st in w.OPENS
	if not busy:
		if down and (at == Vector2.INF or p.distance_to(at) > 280.0):
			go(w.p, 200.0)
		elif w.st == "nova" or w.st == "tofeed":
			go(near_rock(p), 200.0)
		elif p.distance_to(w.p) > 460.0:
			go(w.p, 330.0)
	if at != Vector2.INF and best > 0.05:
		fire((at - p).normalized().rotated(rng.randfn(0.0, 0.04)))
	if int(pl.ammo) < int(sc.stats().mag) * 0.5 and float(pl.reload) <= 0.0 and not down:
		sc.reload()

## The Stiltwalker: stay under it, off its spears, and shoot the joints.
func _dodge_stilt(p: Vector2) -> bool:
	var to := Vector2.ZERO
	for m in w.marks():
		var c: Vector2 = m.p
		var id := "%s%d" % [w.st, w.brain.si]
		if m.has("ring"):
			var gap: float = p.distance_to(c) - float(m.r)
			if gap > 0.0 and gap < 36.0 and _seen(id + "r") and _knows(id + "r"):
				_roll_to((c - p).normalized())
				return true
		elif m.has("a0"):
			var d := p.distance_to(w.p)
			if d > float(m.r) + 10.0 or d < float(m["in"]) - 8.0 or not _seen(id) or w.arc.is_empty():
				continue
			if float(m.k) >= 1.0:
				var a := angle_difference(float(w.arc.a), (p - w.p).angle())
				if absf(a) * d < 90.0 and _knows(id):
					_roll_to(Vector2.from_angle((p - w.p).angle()).orthogonal() * signf(-a))
					return true
			elif h.phase != "last" and d < 190.0:       # in under its belly
				to += (w.p - p).normalized()
		elif m.has("to"):
			var q := Geometry2D.get_closest_point_to_segment(p, m.p, m.to)
			var root: bool = m.has("root")
			if p.distance_to(q) < float(m.r) + (11.0 if root else 14.0) and _seen(id + ("%d" % int(float(m.k) * 0.0 + c.angle_to_point(m.to) * 10.0) if root else "")):
				var n: Vector2 = (Vector2(m.to) - c).normalized().orthogonal()
				var s := 1.0 if (p - q).dot(n) >= 0.0 else -1.0
				to += n * s
				if float(m.k) >= 1.0 and not root and _knows(id):
					_roll_to(n * s)
					return true
		elif p.distance_to(c) < float(m.r) + 13.0 and _seen("%d,%d" % [int(c.x) / 60, int(c.y) / 60] if m.has("foot") else id + str(m.has("leg"))):
			var out: Vector2 = (p - c).normalized() if p.distance_to(c) > 3.0 else (w.p - p).normalized()
			to += out
			if float(m.k) > 0.86 and _knows(id + str(m.has("leg"))):
				_roll_to(out)
				return true
	if to.length() > 0.1:
		move_dir = to.normalized()
		sprint = true
		return true
	return false

func _think_stilt(p: Vector2):
	var pl: Dictionary = sc.player
	if h.phase == "wake":
		if p.distance_to(h.bait_at) < 260.0:
			move_dir = (p - Vector2(h.bait_at)).normalized()
			sprint = true
		return
	if h.phase == "run":
		if int(pl.ammo) < int(sc.stats().mag):
			sc.reload()
		go(h.lair, 260.0)
		return
	var busy := _dodge_stilt(p)
	if float(pl.roll) > 0.0:
		return
	var best := 0.0
	var at := Vector2.INF
	for x in w.spots:
		var d: float = (x[0] as Vector2).distance_to(p)
		var k: float = w.soft(str(x[1])) - d * 0.0008
		if str(x[1]).length() == 2:                      # finish one leg before the next
			k += 0.25 * (1.0 - float(w.legs[int(str(x[1])[1])]) / (w.top * w.JOINT))
		if d < 400.0 and k > best:
			best = k
			at = x[0]
	var down: bool = w.st in w.OPENS
	if not busy:
		if down and at != Vector2.INF and p.distance_to(at) > 170.0:
			go(at, 130.0)
		elif h.phase == "last" and p.distance_to(w.p) < 230.0 and not down:
			move_dir = (p - w.p).normalized().rotated(0.6)
		elif p.distance_to(w.p) > (320.0 if h.phase == "last" else 190.0):
			go(w.p, 120.0)
	if at != Vector2.INF and best > 0.05:
		fire((at - p).normalized().rotated(rng.randfn(0.0, 0.04)))
	if int(pl.ammo) < int(sc.stats().mag) * 0.5 and float(pl.reload) <= 0.0 and not down:
		sc.reload()

## The Lantern stag: a great tree at your back when it runs, and round to its bare side at the end.
func _think_stag(p: Vector2):
	var pl: Dictionary = sc.player
	if h.phase == "wake":
		if p.distance_to(h.bait_at) < 260.0:
			move_dir = (p - Vector2(h.bait_at)).normalized()
			sprint = true
		return
	if h.phase == "run":
		if int(pl.ammo) < int(sc.stats().mag):
			sc.reload()
		go(w.p, 300.0)
		return
	var busy := _dodge_moves(p)
	if float(pl.roll) > 0.0:
		return
	var on: bool = w.st in w.OPENS
	if not busy:
		if on and p.distance_to(w.p) > 230.0:
			go(w.p, 170.0)
		elif not on and p.distance_to(w.p) < 200.0:
			move_dir = (p - w.p).normalized()
		elif w.st in ["stalk", "run", "run_late", "dark", "dark_late"]:
			var best := INF
			var at := p
			for s in h.slabs:
				if int(s.state) < 2:
					var c: Vector2 = (s.p as Vector2) + ((w.p as Vector2) - (s.p as Vector2)).normalized() * 60.0
					if p.distance_to(c) < best:
						best = p.distance_to(c)
						at = c
			if best < 420.0 and best > 18.0:
				go(at, 10.0)
	var far := INF
	var to := Vector2.INF
	for x in w.spots:
		var c: Vector2 = Geometry2D.get_closest_point_to_segment(p, x[0], x[1])
		var d := p.distance_to(c) - (200.0 if w.brain.left().has(x[2]) else 0.0)
		if d < far:
			far = d
			to = c
	if to != Vector2.INF and p.distance_to(to) < 420.0:
		fire((to - p).normalized().rotated(rng.randfn(0.0, 0.04)))
	if int(pl.ammo) < int(sc.stats().mag) * 0.5 and float(pl.reload) <= 0.0 and not on:
		sc.reload()

## The Volcano crab: off the marks, off the lava, and into its back when it opens.
func _dodge_crab(p: Vector2) -> bool:
	var to := Vector2.ZERO
	for m in w.marks():
		var c: Vector2 = m.p
		var id := "%s%d%s" % [w.st, w.brain.si, m.get("id", "")]
		var d := p.distance_to(c)
		if m.has("ring"):
			if d > float(m.r) and d - float(m.r) < 36.0 and _seen("ring") and _knows("ring"):
				_roll_to((c - p).normalized())
				return true
		elif m.has("band"):
			if d > float(m["in"]) - 4.0 and d < float(m.r) + 4.0 and _seen(id):
				var out: bool = d > (float(m["in"]) + float(m.r)) * 0.5 or float(m["in"]) < 100.0
				to += (p - c).normalized() * (1.0 if out else -1.0)
		elif m.has("surge"):
			var ahead: float = (p - c).dot(m.d) - float(m.x)
			var off: float = (p - c).dot((m.d as Vector2).orthogonal())
			if ahead > -10.0 and absf(off) < float(m.r) + 6.0 and not w.sheltered(p, c, m.d) and _seen(id):
				if ahead < 38.0 and _knows(id):
					_roll_to(-(m.d as Vector2))
					return true
				if float(m.r) - absf(off) < 100.0:
					to += (m.d as Vector2).orthogonal() * signf(off)
		elif m.has("spin"):
			if d > float(m.r) + 26.0 or not _seen(id):
				continue
			for i in range(2):
				var a := angle_difference(float(w.yaw) + 1.24 * (1.0 if i == 0 else -1.0), (p - c).angle())
				if w.spun > 0.0 and absf(a) * d < 80.0 and _knows(id):
					_roll_to((p - c).normalized().orthogonal() * -float(w.spin_way))
					return true
			to += (p - c).normalized()
		elif m.has("a0"):
			if d > float(m.r) + 12.0 or d < float(m["in"]) or not _seen(id):
				continue
			if float(m.k) >= 1.0:
				var a := angle_difference(float(m.at), (p - c).angle())
				if absf(a) * d < 84.0 and _knows(id):
					_roll_to((p - c).normalized().orthogonal() * signf(-a))
					return true
			elif float(m.r) - d < 90.0:
				to += (p - c).normalized()
		elif m.has("to"):
			var q := Geometry2D.get_closest_point_to_segment(p, c, m.to)
			if p.distance_to(q) < float(m.r) + 14.0 and _seen(id):
				var n: Vector2 = (Vector2(m.to) - c).normalized().orthogonal()
				var s := 1.0 if (p - q).dot(n) >= 0.0 else -1.0
				to += n * s
				if float(m.k) > 0.9 and _knows(id):
					_roll_to(n * s)
					return true
		elif d < float(m.r) + 12.0 and _seen(id):
			to += ((p - c) if d > 3.0 else (p - w.p)).normalized()
			if float(m.k) > 0.88 and _knows(id):
				_roll_to(to.normalized())
				return true
	if to.length() > 0.1:
		move_dir = to.normalized()
		sprint = float(sc.player.get("stam", 99.0)) > 30.0
		return true
	return false

func _think_crab(p: Vector2):
	var pl: Dictionary = sc.player
	if h.phase == "wake":
		if p.distance_to(h.bait_at) < 260.0:
			move_dir = (p - Vector2(h.bait_at)).normalized()
			sprint = true
		return
	if h.phase == "run":
		if int(pl.ammo) < int(sc.stats().mag):
			sc.reload()
		go(h.lake.edge(h.lair), 160.0)
		return
	var busy := _dodge_crab(p)
	if float(pl.roll) > 0.0:
		return
	var best := 0.0
	var at := Vector2.INF
	for x in w.spots:
		var d: float = (x[0] as Vector2).distance_to(p)
		var k: float = w.soft(str(x[1])) - d * 0.0006
		if d < 430.0 and k > best:
			best = k
			at = x[0]
	var down: bool = w.st in w.OPENS
	if not busy:
		if down and (at == Vector2.INF or p.distance_to(at) > 300.0):
			go(w.p, 210.0)
		elif not down and p.distance_to(w.p) < 170.0:
			move_dir = (p - Vector2(w.p)).normalized()
		elif p.distance_to(w.p) > 400.0:
			go(w.p, 300.0)
	if at != Vector2.INF and best > 0.05:
		fire((at - p).normalized().rotated(rng.randfn(0.0, 0.04)))
	if int(pl.ammo) < int(sc.stats().mag) * 0.5 and float(pl.reload) <= 0.0 and not down:
		sc.reload()

## Round the holes, not through them.
func _keep_dry(p: Vector2):
	if move_dir.length() < 0.1 or not h.lake.wet.is_empty():
		return
	for a in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3]:
		var d := move_dir.rotated(a)
		if not h.lake.hole(p + d * 26.0) and not h.lake.hole(p + d * 50.0):
			move_dir = d
			return
	if kind == "kraken" and move_dir.length() > 0.1 and float(sc.player.roll) <= 0.0:      # an island: jump for it
		sc.roll()

## The Ice kraken: a thick floe between you and it, and shoot whatever is down.
func _think_kraken(p: Vector2):
	var pl: Dictionary = sc.player
	if h.phase == "wake":
		if p.distance_to(h.bait_at) < 300.0:
			move_dir = (p - Vector2(h.bait_at)).normalized()
			sprint = true
		return
	if h.phase == "run":
		if int(pl.ammo) < int(sc.stats().mag):
			sc.reload()
		go(w.p, 240.0)
		return
	var busy := _dodge_moves(p)
	if float(pl.roll) > 0.0:
		return
	var best := 0.0
	var at := Vector2.INF
	for x in w.spots:
		var d: float = (x[0] as Vector2).distance_to(p)
		var k: float = w.soft(str(x[1]), x[4]) - d * 0.0006
		if d < 430.0 and k > best:
			best = k
			at = x[0]
	var down: bool = w.st in w.OPENS
	if not busy:
		if down and (at == Vector2.INF or p.distance_to(at) > 270.0):
			go(at if at != Vector2.INF else w.p, 200.0)
		elif w.shown and h.phase == "last" and not down:
			var d: float = p.distance_to(w.p)
			if d < 230.0:
				move_dir = (p - w.p).normalized().rotated(0.7)
				sprint = d < 170.0
			elif d > 380.0:
				go(w.p, 300.0)
		elif not down and h.phase == "fight" and w.st in ["deep", "swim", "close"]:
			var f := near_rock(p)
			if p.distance_to(f) > 200.0:
				go(f, 170.0)
			elif w.changed and w.move.begins_with("ram"):      # the floe between it and me
				go(f + (f - w.p).normalized() * 135.0, 20.0)
	if at != Vector2.INF:
		if w.st in ["spit", "frost"] and w.gape > 0.5 and p.distance_to(Vector2(w.hp3.x, w.hp3.y)) < 270.0 and int(g.personal.st().grenades) > 0 and sc.t - nade_t > 3.0 and rng.randf() < 0.03 * care:
			nade_to = Vector2(w.hp3.x, w.hp3.y) + w.fwd() * 60.0
			if sc.grenade():
				nades += 1
				nade_t = sc.t
		if best > 0.15:
			fire((at - p).normalized().rotated(rng.randfn(0.0, 0.04)))
	if int(pl.ammo) < int(sc.stats().mag) * 0.5 and float(pl.reload) <= 0.0 and not down:
		sc.reload()

func _hill_spot(p: Vector2) -> Vector2:
	if w.gape > 0.5 and w.mouth != Vector2.INF and w.st == "roar" and w.mouth.distance_to(p) < 420.0:
		return w.mouth
	var best := 0.0
	var at := Vector2.INF
	for x in w.spots:
		var d: float = (x[0] as Vector2).distance_to(p)
		var k: float = w.soft(str(x[1])) * (1.0 if d < 330.0 else 0.4) - d * 0.0004
		if d < 430.0 and k > best:
			best = k
			at = x[0]
	return at

func near_rock(p: Vector2) -> Vector2:
	var best := INF
	var at := p
	for s in h.slabs:
		if int(s.state) < 2 and p.distance_to(s.p) < best:
			best = p.distance_to(s.p)
			at = s.p
	return at

func go(to: Vector2, near := 14.0):
	var d: Vector2 = to - sc.player.p
	if d.length() > near:
		move_dir = d.normalized()
		sprint = true

func soft_spot() -> Vector2:
	var best := INF
	var at := Vector2.INF
	for x in w.spots:
		if int(x[1]) < 0:
			continue
		var d: float = (x[0] as Vector2).distance_to(sc.player.p)
		if w.broken(w._piece(int(x[1]))) and w.open() < 0.5:
			d -= 200.0
		if d < best:
			best = d
			at = x[0]
	return at

func shoot():
	var at := Vector2.INF
	if w.gape > 0.5 and w.mouth != Vector2.INF:
		at = w.mouth
	elif w.open() > 0.3 or not w.broken_parts().is_empty():
		at = soft_spot()
	if at != Vector2.INF and at.distance_to(sc.player.p) < 330.0:
		fire((at - sc.player.p).normalized().rotated(rng.randfn(0.0, 0.035)))

func fire(d: Vector2):
	aim_dir = d
	sc.aim = d
	ads = true                       # from the hip it would go wide
	var pl: Dictionary = sc.player
	if int(pl.ammo) <= 0:
		if float(pl.reload) <= 0.0:
			sc.reload()
		return
	if float(pl.cool) <= 0.0 and float(pl.reload) <= 0.0:
		sc.fire()
