extends "res://src/tests/giant_probe.gd"
## Dev probe: a bot plays "The desert that sings" from its landing to its end,
## guards and all, and says how it went. Run:
##   godot --headless --path godot -- --smoke --relay-bot --gb-way cut|lead [--gb-kit light|mid|late] [--gb-reps 2] [--gb-seed 0] [--gb-care 0..1] [--gb-trace]

const LIMIT := 480.0
var flows := {}
var room := 5.0                 # how wide a way it wants

func run():
	care = float(arg("--gb-care", "0.8"))
	for i in range(int(arg("--gb-reps", "2"))):
		print(play(arg("--gb-way", "lead"), arg("--gb-kit", "mid"), 11 + i * 37 + int(arg("--gb-seed", "0"))))

func play(way: String, kit: String, seed_v: int) -> String:
	if g.scenes.in_mode():
		g.scenes.exit({})
	t.fresh()
	g.settings[g.devmode.KEY] = false
	preload("res://src/onfoot/foot_bot.gd").dev_kit(g, kit)
	var o := {"id": 900, "planet": g.sites.planet_of(g.sites.site("singing_relay")), "cname": "The desert that sings"}
	var m: Dictionary = g.story.land_contract(o, g.story.steps("the_hunt")[3])
	m.seed = seed_v
	g.ground.st().active = m
	g.S.current = int(o.planet)
	g.sites.enter("singing_relay", 0, {})
	sc = g.sites.scene()
	sc.pfly = null
	h = sc.giant
	w = h.beast
	sc.bot = self
	flows = {}
	rng.seed = seed_v
	last_hp = float(sc.player.hp) + float(sc.player.shield)
	var time := 0.0
	var marks := {}
	var ph := ""
	var lost := {}
	var trace := "--gb-trace" in OS.get_cmdline_user_args()
	while time < LIMIT and not sc.dead and not h.phase in ["dead", "over"]:
		if h.phase == "reach":
			_reach(way)
		elif h.phase == "lead":
			_lead()
		else:
			think()
		sc._process(DT)
		time += DT
		var now: float = float(sc.player.hp) + float(sc.player.shield)
		if now < last_hp - 1.0:
			lost[h.phase] = int(lost.get(h.phase, 0)) + int(last_hp - now)
		last_hp = now
		if h.phase != ph:
			ph = h.phase
			marks[ph] = int(time)
		if trace and fmod(time, 5.0) < DT:
			print("  %5.1f %s/%s you %d+%d at %s worm %s foes %d ammo %d mags %d held %s" % [time, h.phase, w.st, int(sc.player.hp), int(sc.player.shield), Vector2i(sc.player.p - h.field.position), Vector2i(w.p - h.field.position),
				sc.alive(), int(sc.player.ammo), sc.spare_mags(), str(h.held)])
	return "%s %s: %s after %d s, you %d of %d, worm %.0f%%, %d Vharr left, pens %d, lost by phase %s, phases %s" % [way, kit, "DONE" if h.phase in ["dead", "over"] else "died" if sc.dead else "ran out of time",
		int(time), int(sc.player.hp), int(g.personal.max_hp()), w.frac() * 100.0, sc.alive(), pens, str(lost), str(marks)]

func _start():
	move_dir = Vector2.ZERO
	sprint = false
	ads = false
	if sc.loot_ui != null:
		sc.close_loot()
	if float(sc.player.hp) < g.personal.max_hp() * 0.5 and int(g.personal.st().medpens) > 0:
		var was := int(g.personal.st().medpens)
		sc.medpen()
		pens += was - int(g.personal.st().medpens)

func _walk(to: Vector2):
	var c := Vector2i(to / 24.0)
	if not flows.has(c):
		flows[c] = _flow(c)
	var f: Dictionary = flows[c]
	var here := Vector2i(sc.player.p / 24.0)
	var at: Vector2 = to
	if here != c and f.has(here):
		at = (Vector2(f[here]) + Vector2(0.5, 0.5)) * 24.0
	move_dir = (at - Vector2(sc.player.p)).normalized() if sc.player.p.distance_to(at) > 5.0 else Vector2.ZERO

## The way to tile c from everywhere it can be walked to: {tile: next tile}.
func _flow(c: Vector2i) -> Dictionary:
	var out := {c: c}
	var todo: Array = [c]
	var i := 0
	while i < todo.size():
		var q: Vector2i = todo[i]
		i += 1
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n: Vector2i = q + d
			if out.has(n):
				continue
			var a := (Vector2(n) + Vector2(0.5, 0.5)) * 24.0
			var ok := true
			for k in range(8):
				var p := a - Vector2(d) * 3.0 * k
				ok = ok and not sc.blocked(p, room) and sc.step_ok(p, p - Vector2(d) * 3.0, 5.0)
			if ok:
				out[n] = q
				todo.append(n)
	return out

## Shoot whoever is nearest and in sight. True while there is someone.
func _shoot_foe(reach := 330.0) -> bool:
	var best := reach
	var at := {}
	for e in sc.enemies:
		var d: float = e.p.distance_to(sc.player.p)
		if not e.dead and not e.get("bolt", false) and d < best and sc.los(sc.player.p, e.p):
			best = d
			at = e
	if at.is_empty():
		if int(sc.player.ammo) < int(sc.stats().mag) * 0.5 and float(sc.player.reload) <= 0.0:
			sc.reload()
		return false
	fire((at.p - sc.player.p).normalized().rotated(rng.randfn(0.0, 0.05)))
	return true

func _dodge() -> bool:
	for m in w.marks():
		if sc.player.p.distance_to(m.p) < float(m.r) + 14.0 and float(m.k) > 1.0 - care * 0.8:
			move_dir = (sc.player.p - Vector2(m.p)).normalized() if sc.player.p.distance_to(m.p) > 2.0 else Vector2.RIGHT
			sprint = true
			return true
	return false

func _reach(way: String):
	_start()
	var foe := _shoot_foe()
	if _dodge():
		return
	if foe and float(sc.player.shield) <= 0.0 and rng.randf() < 0.7:
		move_dir = Vector2.from_angle(sc.t * 1.7)               # keeps moving, buys time
		return
	var at: Vector2 = h.stash if h.stash_left else h.breaker if way == "cut" else h.cradle
	_walk(at)
	if sc.player.p.distance_to(at) < (18.0 if h.stash_left else 26.0):
		move_dir = Vector2.ZERO
		sc.interact()

func _lead():
	_start()
	var foe := _shoot_foe(260.0)
	if _dodge():
		return
	if not h.held:
		if h.shard.is_empty() or float(h.shard.t) < 1.0:
			return
		if w.st == "hunt" and w.cd > 0.4 and w.p.distance_to(h.shard.p) > 60.0 or w.st == "path" and w.s > 1300.0:
			_walk(h.shard.p)
			if sc.player.p.distance_to(h.shard.p) < 34.0 and sc.near is Dictionary and sc.near.has("shard"):
				sc.interact()
		elif sc.player.p.distance_to(h.shard.p) < 200.0:
			move_dir = (sc.player.p - Vector2(h.shard.p)).normalized()
		return
	var best := INF
	var at := {}
	for x in h.throats:
		if x.on and sc.player.p.distance_to(x.p) < best:
			best = sc.player.p.distance_to(x.p)
			at = x
	if at.is_empty():
		return
	if best > 235.0:
		_walk(at.p)
		sprint = not foe
	else:
		aim_dir = (at.p - sc.player.p).normalized()
		sc.aim = aim_dir
		if sc.near is Dictionary and sc.near.has("throw"):
			sc.interact()
