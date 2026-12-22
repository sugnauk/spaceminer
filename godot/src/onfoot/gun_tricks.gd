extends RefCounted
## What makes each gun its own: its ability and how it feels to use. One per
## on-foot scene (derelict.gd, and everything built on it) as scene.tricks.
## A gun names its trick in gun_data.gd; none of them needs a button: they
## come from holding the trigger, aiming, standing still or landing hits.
## Enemies carry the same guns without the tricks.
##
## Hooks, in the order a shot meets them:
##   pull(gs)      fire() was called: may this pull shoot? works out held
##   rate(gs, r)   how fast it fires now
##   ready(gs)     shoot(): the round about to leave; changes its numbers
##   arm(b, gs)    each bullet as it is made
##   after(gs)     it has gone
##   steer(b, dt)  every step of its flight
##   through(b, a, to)  does it pass what is in the way?
##   hit(b, e)     it met someone: returns what its damage is multiplied by
##   landed(b)     its flight is over
##   burst(b, p)   a lobbed one went off
##   killed(e, mine)
## and pace(e), hidden(), noise(gs), guard() for the scene to ask.

const Blasts := preload("res://src/art/blasts.gd")
const Energy := preload("res://src/art/energy.gd")

## One line each for the shop card and the inventory.
const TRICKS := {
	"last": "Last round hits x3", "fan": "Hold to fan the hammer", "frenzy": "Hits make it fire faster", "bayonet": "Sprint into people to stab",
	"refill": "Kills load a round", "wounded": "Stronger when you are hurt", "mark": "Marks targets", "rail": "Goes through everyone",
	"choke": "Tightens as you hold fire", "siege": "Throws everyone near it", "shove": "Shoves you back", "cripple": "Slows people down",
	"double": "Hold for two shells", "burn": "Fire that spreads", "saw": "Blades come back", "acid": "Pools of acid", "needles": "Homing needles that burst",
	"spikes": "Spikes burst later", "grubs": "Chases your target", "feed": "Kills speed it up", "lucky": "One chamber hits x4", "all": "Hold for every barrel",
	"streak": "Hits in a row do more", "distance": "Stronger from far away", "embers": "Burns the floor", "quiet": "Unseen shots stay secret",
	"fade": "Kills hide you", "hex": "Death hurts the others", "pin": "Pins them in place", "phase": "Shoots through cover",
	"triple": "Three hits, free burst", "skip": "Skips off walls", "still": "Stand still to double it", "dig": "Stand still to dig in",
	"drag": "Drags people in", "ping": "Bounces hit harder", "reload2": "Kills load two shells",
	"stagger": "Staggers up close", "eighth": "Every eighth round explodes", "plate": "Aim to raise the shield", "pack": "Rockets close on your aim",
	"melt": "Does more the longer it burns", "ram": "Hold to charge, smashes shields", "sticky": "Reload to set them off",
	"tenth": "The tenth hit stuns", "echo": "Every hit lands twice", "freeze": "Slows, then freezes", "split": "Splits in three", "chain": "Jumps between people",
	"duel": "Aim and fire at once for x2", "third": "Two hits double the third", "order": "Knocks shields aside", "ambush": "Hits the unaware x3"}

const STREAK_T := 0.9            # s between hits before a run of them is lost
const FAN_T := 0.28              # s of held fire before the hammer is fanned
const KINGS_T := 0.32            # ... and before every barrel goes
const STILL_T := 1.0
const DIG_T := 0.7
const DIG_CUT := 0.7             # damage you still take, dug in
const STAB := {"dmg": 48.0, "r": 22.0, "cd": 1.1, "knock": 16.0}
const MARK_T := 5.0
const MARK_K := 1.12             # what you do to someone marked
const SLOW_T := 2.0
const SLOW_K := 0.5
const PIN_T := 2.6
const BURN_T := 3.0
const BURN_K := 2.4              # a second of burning, in rounds of the gun that lit it
const CATCH_R := 30.0
const NEEDLES := 6
const NEEDLE_K := 4.5
const SPIKE_T := 0.9
const SPIKE_K := 0.55
const HEX_T := 7.0
const HEX_R := 78.0
const HEX_K := 1.8
const FADE_T := 2.0
const FEED_T := 7.0
const POOL := {"acid": {"r": 20.0, "t": 3.2, "k": 0.7}, "embers": {"r": 22.0, "t": 3.6, "k": 1.4}}     # k: damage a second, in rounds
const POOLS := 14
const TURN := {"needles": 3.6, "grubs": 5.0}                   # radians a second a round can turn
const SEEK := 0.55               # how far off your aim it still picks someone
const CATCH := 18.0              # you take a blade or a bolt back this close
const BOLT_T := 45.0
const TICK := 0.25
const CLOSE := 110.0             # "up close"
const PLATE_CUT := 0.25          # what still gets round the raised plate
const PLATE_ARC := 1.0
const RAM_T := 0.65              # s to load the ram
const MELT_K := 2.0              # what a beam gains at its hottest
const STICKY_T := 9.0            # a charge goes off by itself after this
const STICKIES := 8
const CHARGE_N := 10
const CHARGE_T := 4.0
const ECHO_T := 0.5
const ECHO_K := 0.55
const FROST := 0.075             # a hit's worth of cold; 1 freezes
const FROZEN_T := 2.2
const CHAIN_R := 95.0
const CHAIN_N := 3
const CHAIN_K := 0.6
const DUEL_T := 0.5
const RAY_T := 0.11              # s a beam is drawn after its last round
## Shots drawn here; the rest are acts.gd draw_shots().
const OWN := ["flame", "saw", "quarrel", "grub", "glob", "spine", "rivet", "ember", "shell", "grenade", "rocket", "charge", "stake", "ray"]

var s                            # the scene
var g
var rng := RandomNumberGenerator.new()
var held := 0.0                  # s the trigger has been down
var shots := 0                   # shots since it went down
var since := 0.0
var streak := 0
var streak_t := -9.0
var streak_on = null             # who the run of hits is on
var stood := 0.0                 # s you have stood still
var chamber := 0                 # the lucky one, counted as rounds left
var volley := 0
var landed_n := 0                # rounds of the last burst that hit
var fed := 0.0                   # 0..1, how well fed it is
var fade := 0.0
var fade_t := -9.0
var push := Vector2.ZERO         # the gun moving you
var pack := 0                    # which of three rockets is next
var stab_cd := 0.0
var grow := 0.0
var tick := 0.0
var pools: Array = []            # {kind, p, t, dps, a}
var bolts: Array = []            # crossbow bolts lying about: {p, a, t}
var wounds: Array = []           # spikes about to burst: {e, t, dmg}
var sticky: Array = []           # charges stuck to things: {p, e, t, dmg, r}
var extra: Array = []            # rounds made in flight, added after the loop over them
var arcs: Array = []             # lightning between people: {a, b, t}
var ray := {}                    # the beam from the gun in your hands: {b, t, kind}
var aimed := 0.0                 # s you have been aiming
var fired := 0                   # rounds since the last one that explodes

func _init(scene):
	s = scene
	rng.seed = 91

func gun() -> Dictionary:
	return s.stats()

func trick(gs: Dictionary) -> String:
	return str(gs.get("trick", ""))

## An ability's strength on this gun: 1 for one off the shelf.
func power(gs: Dictionary) -> float:
	return float(gs.get("power", 1.0))

func sound(n: String, db := -6.0, pitch := 0.0):
	s.feel.sound(n, db, pitch)

# ------------------------------------------------------------- the trigger

func swapped():
	shots = 0
	since = float(s.t)
	streak = 0
	streak_on = null
	fed = 0.0
	chamber = 0
	grow = 0.0
	landed_n = 0
	fired = 0
	ray = {}

func pull(gs: Dictionary) -> bool:
	var now := float(s.t)
	if now - float(s.player.get("pull_t", -99.0)) > 0.12 or float(s.player.reload) > 0.0:
		since = now
		shots = 0
	held = now - since
	if trick(gs) == "all" and shots > 0:
		return shots == 1 and held >= KINGS_T
	if trick(gs) == "ram":
		if int(s.player.ammo) <= 0:
			return true
		if held <= 0.0 and float(s.player.cool) <= 0.0:
			sound("gun_wind", -8.0)
		if held < RAM_T:
			return false
		since = now                       # and load it again
	return true

## You asked for a reload: charges out there go off.
func reload():
	if sticky.is_empty():
		return
	var all := sticky
	sticky = []
	for c in all:
		_blow(c)

func _blow(c: Dictionary):
	s.explode(_at(c), true, float(c.r), float(c.dmg), "sapper")

func _at(c: Dictionary) -> Vector2:
	return (c.e.p as Vector2) + (c.p as Vector2) if c.e != null else c.p

func rate(gs: Dictionary, r: float) -> float:
	match trick(gs):
		"frenzy":
			return r * (1.0 + 0.5 * power(gs) * _run(12.0))
		"fan":
			return r * (2.6 if shots > 0 and held > FAN_T else 1.0)
		"double":
			return r * (0.62 if shots > 0 else 1.0)
		"feed":
			return r * (1.0 + 1.0 * power(gs) * fed)
	return r

## Hits in a row, 0..1 of full.
func _run(full: float) -> float:
	return clampf(streak / full, 0.0, 1.0) if float(s.t) - streak_t < STREAK_T else 0.0

func ready(gs: Dictionary):
	var pw := power(gs)
	var ammo := int(s.player.ammo)
	if str(gs.get("fire", "")) != "burst" or int(s.player.get("burst_left", 0)) == int(gs.get("burst_n", 3)) - 1:
		volley += 1
		landed_n = 0
	match trick(gs):
		"last":
			if ammo == 1:
				_strong(gs, 1.0 + 2.0 * pw)
		"fan":
			if shots > 0 and held > FAN_T:
				gs.spread = float(gs.spread) + 0.08
		"double":
			if shots > 0 and ammo >= 2:
				gs.pellets = int(gs.pellets) * 2
				gs.spread = float(gs.spread) * 1.2
				gs.shake = float(gs.shake) * 1.4
				gs.flash = float(gs.flash) * 1.3
				s.player.ammo = ammo - 1
		"all":
			if shots == 1 and ammo > 1:
				gs.pellets = ammo
				gs.spread = 0.13
				gs.shake = 0.42
				gs.flash = 17.0
				gs.sfx = "gun_kings"
				s.player.ammo = 1
		"wounded":
			gs.dmg = float(gs.dmg) * (1.0 + 0.8 * pw * (1.0 - clampf(float(s.player.hp) / maxf(1.0, s.g.personal.max_hp()), 0.0, 1.0)))
		"choke":
			gs.spread = float(gs.spread) * lerpf(1.0, 0.32, clampf(held / 1.5, 0.0, 1.0))
		"lucky":
			if chamber <= 0 or ammo >= int(gs.mag):
				chamber = rng.randi_range(1, int(gs.mag))
			if ammo == chamber:
				_strong(gs, 1.0 + 3.0 * pw)
		"still":
			if s.player.aim and stood >= STILL_T:
				_strong(gs, 1.0 + pw)
				stood = 0.0
		"dig":
			if dug():
				gs.spread = float(gs.spread) * 0.35
		"eighth":
			fired += 1
			if fired % 8 == 0:
				gs.boom = 42.0
				gs.flash = float(gs.flash) * 1.6
				gs.shake = float(gs.shake) * 2.2
				gs.sfx = "gun_thump"
		"duel":
			if s.player.aim and aimed <= DUEL_T:
				_strong(gs, 1.0 + pw)
				aimed = DUEL_T + 1.0
		"ambush":
			for e in s.enemies:
				if not e.dead and str(e.state) == "patrol":
					e.calm_t = float(s.t)

func _strong(gs: Dictionary, k: float):
	gs.dmg = float(gs.dmg) * k
	gs.flash = float(gs.flash) * 1.7
	gs.shake = float(gs.shake) * 1.8
	gs.strong = true
	sound("gun_lucky", -7.0)

func arm(b: Dictionary, gs: Dictionary):
	var tr := trick(gs)
	b.trick = tr
	b.pw = power(gs)
	b.vol = volley
	if gs.get("strong", false):
		b.strong = true
	match tr:
		"saw":
			b.home = false
		"grubs":
			b.life = float(gs.range) / (b.v as Vector2).length()
			b.life0 = b.life
		"skip":
			b.bounce = 2
		"eighth":
			if gs.has("boom"):
				b.boom = float(gs.boom)
				b.col = Color("#ff6a2a")
		"third":
			b.n = int(gs.get("burst_n", 3)) - 1 - int(s.player.get("burst_left", 0))
		"pack":
			# out to the sides, then in on the crosshair
			var n := pack % 3 - 1
			pack += 1
			b.to = (b.p as Vector2) + (b.v as Vector2) * float(b.life)
			b.v = (b.v as Vector2).rotated(n * 0.62)
			b.life = float(b.life) * (1.0 + 0.06 * absi(n))
			b.life0 = b.life

func after(gs: Dictionary):
	shots += 1
	match trick(gs):
		"shove":
			push -= (s.aim as Vector2) * 300.0
		"choke":
			push -= (s.aim as Vector2) * 46.0
	if gs.has("regrow"):
		grow = 0.0

# ------------------------------------------------------------- in the air

func steer(b: Dictionary, dt: float):
	match str(b.get("trick", "")):
		"needles", "grubs":
			var e = target(b.p, (b.v as Vector2).angle() if str(b.trick) == "needles" else (s.aim as Vector2).angle(), b)
			if e != null:
				var v: Vector2 = b.v
				b.v = v.rotated(clampf(angle_difference(v.angle(), ((e.p as Vector2) - (b.p as Vector2)).angle()), -float(TURN[b.trick]) * dt, float(TURN[b.trick]) * dt))
		"pack":
			var d: Vector2 = (b.to as Vector2) - (b.p as Vector2)
			var v: Vector2 = b.v
			if float(b.life) < float(b.life0) * 0.72:
				b.v = v.rotated(clampf(angle_difference(v.angle(), d.angle()), -7.0 * dt, 7.0 * dt))
			if d.length() < v.length() * dt * 1.5:
				b.life = 0.0
		"saw":
			if not bool(b.home) and float(b.life) < float(b.life0) * 0.45:
				b.home = true
				b.hits = []
				b.life = 4.0
			if bool(b.home):
				var d: Vector2 = (s.player.p as Vector2) - (b.p as Vector2)
				b.v = d.normalized() * (b.v as Vector2).length()
				if d.length() < CATCH and not s.dead:
					b.life = -1.0
					b.caught = true
					_give_back(1)
					sound("gun_catch", -6.0)

## Rounds back into the gun in your hands.
func _give_back(n: int):
	var gs := gun()
	if float(s.player.reload) > 0.0 and int(gs.mag) == 1:
		s.player.reload = 0.0
	s.player.ammo = mini(int(gs.mag), int(s.player.ammo) + n)

## Who a round flying from p would go for: nearest your line of aim.
func target(p: Vector2, a: float, b := {}):
	var best = null
	var bd := SEEK
	var reach: float = maxf(120.0, (b.get("v", Vector2.ZERO) as Vector2).length() * float(b.get("life", 1.0)))
	for e in s.enemies:
		if e.dead or e.get("surrendered", false):
			continue
		var d: Vector2 = (e.p as Vector2) - p
		var off := absf(angle_difference(a, d.angle())) + d.length() / reach * 0.2
		if d.length() < reach and off < bd and s.los(p, e.p):
			bd = off
			best = e
	return best

func through(b: Dictionary, a: Vector2, to: Vector2) -> bool:
	match str(b.get("trick", "")):
		"phase":
			return s.floor_at(to) and s.floor_at((a + to) * 0.5)
		"saw":
			return bool(b.get("home", false))
	return false

## It came off a wall.
func bounced(b: Dictionary):
	match str(b.get("trick", "")):
		"ping":
			b.dmg = float(b.dmg) * (1.0 + 0.35 * float(b.pw))
			sound("foot_ricochet", -8.0)
		"saw":
			b.hits = []
			sound("gun_clang", -10.0)
		"skip":
			sound("clamp", -14.0)

func hit(b: Dictionary, e: Dictionary) -> float:
	if not b.has("trick"):
		return 1.0
	var k := 1.0
	var pw := float(b.pw)
	var now := float(s.t)
	if float(e.get("marked", 0.0)) > 0.0:
		k *= MARK_K
	if now - streak_t > STREAK_T:
		streak = 0
	match str(b.trick):
		"frenzy":
			streak += 1
		"streak":
			if streak_on == null or not is_same(streak_on, e):
				streak = 0
				streak_on = e
			k *= 1.0 + pw * _run(8.0)
			streak += 1
			if streak % 4 == 0 and streak <= 8:
				sound("gun_lucky", -16.0, 0.9 + 0.05 * streak)
		"distance":
			k *= 1.0 + 1.5 * pw * clampf(((b.o as Vector2).distance_to(e.p) - 80.0) / 620.0, 0.0, 1.0)
		"phase":
			k /= s.cover_mult(e.p, s.player.p)      # cover is no cover
		"mark":
			if float(e.get("marked", 0.0)) <= 0.0:
				sound("gun_mark", -10.0)
			e.marked = MARK_T * pw
		"cripple":
			e.slowed = SLOW_T * pw
		"burn":
			light(e, float(b.dmg) * BURN_K * pw)
		"embers":
			light(e, float(b.dmg) * 1.2 * pw)
		"hex":
			if float(e.get("hexed", 0.0)) <= 0.0:
				sound("gun_mark", -8.0, 0.7)
			e.hexed = HEX_T
			e.hex_dmg = float(b.dmg) * HEX_K * pw
		"pin":
			e.pinned = PIN_T * pw * (0.4 if e.boss else 1.0)
			sound("gun_nail", -8.0)
		"needles":
			e.needles = int(e.get("needles", 0)) + 1
			e.needle_t = 1.6
			if int(e.needles) >= NEEDLES:
				e.needles = 0
				_pop(e, float(b.dmg) * NEEDLE_K * pw)
		"spikes":
			var got := false
			for w in wounds:
				if is_same(w.e, e) and int(w.vol) == int(b.vol):
					w.dmg = float(w.dmg) + float(b.dmg) * SPIKE_K * pw
					got = true
			if not got:
				wounds.append({"e": e, "t": SPIKE_T, "vol": int(b.vol), "dmg": float(b.dmg) * SPIKE_K * pw})
		"triple":
			if int(b.vol) == volley:
				landed_n += 1
				if landed_n == int(gun().get("burst_n", 3)):
					_give_back(landed_n)
					sound("gun_lucky", -14.0)
		"rail":
			_sparkle(e.p, b.col)
			b.dmg = float(b.dmg) * (1.0 + 0.5 * maxf(0.0, pw - 1.0))      # Clear Day: harder with every body
		"stagger":
			if (b.o as Vector2).distance_to(e.p) < CLOSE:
				e.stagger = maxf(float(e.get("stagger", 0.0)), 0.55 * pw * (0.5 if e.boss else 1.0))
		"melt":
			if streak_on == null or not is_same(streak_on, e):
				streak = 0
				streak_on = e
			k *= 1.0 + MELT_K * pw * _run(30.0)
			streak += 1
		"ram", "order":
			e.shield_down = maxf(float(e.get("shield_down", 0.0)), float(s.SHIELD_DOWN))
			sound("gun_nail", -5.0, 0.8)
		"sticky":
			_stick(b, e)
			k = 0.08
		"tenth":
			e.volts = int(e.get("volts", 0)) + 1
			e.volts_t = CHARGE_T
			if int(e.volts) >= CHARGE_N:
				e.volts = 0
				e.shocked = maxf(float(e.get("shocked", 0.0)), 1.6 * pw * (0.4 if e.boss else 1.0))
				sound("gun_mark", -6.0, 1.3)
		"echo":
			wounds.append({"e": e, "t": ECHO_T, "vol": int(b.vol), "dmg": float(b.dmg) * ECHO_K * pw, "echo": true})
		"freeze":
			e.cold = minf(1.0, float(e.get("cold", 0.0)) + FROST * pw * (0.4 if e.boss else 1.0))
			if float(e.cold) >= 1.0 and float(e.get("frozen", 0.0)) <= 0.0:
				e.cold = 0.0
				e.frozen = FROZEN_T * (0.4 if e.boss else 1.0)
				sound("gun_ice", -6.0)
		"split":
			if not b.has("shard"):
				_split(b, e)
		"chain":
			_chain(b, e)
		"third":
			if int(b.vol) == volley:
				if int(b.n) == 2 and landed_n >= 2:
					k *= 1.0 + pw
					sound("gun_lucky", -12.0, 0.8)
				landed_n += 1
		"ambush":
			if now - float(e.get("calm_t", -99.0)) < 1.0:
				e.calm_t = -99.0
				k *= 1.0 + 2.0 * pw
				sound("gun_lucky", -12.0, 0.7)
	if str(b.get("shot", "")) == "ray":
		b.met = true
		ray = {"b": e.p, "t": now, "kind": str(b.trick)}
	streak_t = now
	if b.get("strong", false):
		_sparkle(e.p, b.col)
	return k

## Leave a charge on someone, or on the wall it met.
func _stick(b: Dictionary, e = null):
	b.stuck = true
	sticky.append({"p": (Vector2(b.p) - (e.p as Vector2)).limit_length(7.0) if e != null else b.p, "e": e, "t": 0.0,
		"dmg": float(b.dmg) * float(b.pw), "r": float(gun().get("blast", 58.0)), "a": rng.randf() * TAU})
	sound("gun_catch", -12.0, 0.8)
	if sticky.size() > STICKIES:
		_blow(sticky.pop_front())

func _split(b: Dictionary, e: Dictionary):
	for i in [-1, 0, 1]:
		var c := b.duplicate()
		c.shard = true
		c.v = (b.v as Vector2).rotated(i * 0.34)
		c.p = (e.p as Vector2) + (c.v as Vector2).normalized() * 6.0
		c.o = c.p
		c.dmg = float(b.dmg) * 0.6
		c.life = 0.12
		c.life0 = 0.12
		c.hits = range(s.enemies.size()).filter(func(k): return is_same(s.enemies[k], e))
		c.pierce = 0
		extra.append(c)

## The arc goes on to whoever stands near.
func _chain(b: Dictionary, e: Dictionary):
	var from: Dictionary = e
	var done: Array = [e]
	var dmg := float(b.dmg) * float(b.pw)
	for i in range(CHAIN_N):
		var next = null
		var bd := CHAIN_R
		for o in s.enemies:
			var d: float = (o.p as Vector2).distance_to(from.p)
			if not o.dead and not o.get("surrendered", false) and d < bd and not done.any(func(q): return is_same(q, o)) and s.los(from.p, o.p):
				bd = d
				next = o
		if next == null:
			return
		dmg *= CHAIN_K
		arcs.append({"a": from.p, "b": next.p, "t": 0.0})
		done.append(next)
		s.hurt_enemy(next, dmg, from.p, true, false)
		from = next

func light(e: Dictionary, dps: float):
	if e.get("surrendered", false):
		return
	e.burn = BURN_T
	e.burn_dps = maxf(dps, float(e.get("burn_dps", 0.0)) if float(e.get("burn", 0.0)) > 0.0 else 0.0)

func _sparkle(p: Vector2, col: Color):
	for i in range(5):
		s.sparks.append({"p": p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.0, 12.0), "t": rng.randf_range(0.2, 0.45), "col": col})

## Something inside them goes off.
func _pop(e: Dictionary, dmg: float):
	sound("gun_pop", -6.0)
	_sparkle(e.p, Color("#7dff6a"))
	s.acts.smoke(e.p, 14.0, 0.5)
	if not e.dead and not e.get("surrendered", false):
		s.hurt_enemy(e, dmg, e.p, true, true)

func landed(b: Dictionary):
	if b.get("caught", false) or b.has("done"):
		return
	b.done = true
	if str(b.get("shot", "")) == "ray" and not b.has("met"):
		ray = {"b": b.p, "t": float(s.t), "kind": str(b.trick)}
	if b.has("boom"):
		s.explode(b.p, true, float(b.boom), float(b.dmg) * 1.4)
	match str(b.get("trick", "")):
		"sticky":
			if not b.get("stuck", false):
				_stick(b)
		"acid":
			pool("acid", b.p, float(b.dmg) * float(POOL.acid.k) * float(b.pw))
		"embers":
			pool("embers", b.p, float(b.dmg) * float(POOL.embers.k) * float(b.pw))
		"drag":
			_drag(b.p, float(b.pw))
		"pin":
			bolts.append({"p": s.move(b.p, -(b.v as Vector2).normalized() * 6.0, 3.0), "a": (b.v as Vector2).angle(), "t": 0.0})
			if bolts.size() > 12:
				bolts.pop_front()

## Something on the floor that hurts whoever stands in it (never you).
func pool(kind: String, p: Vector2, dps: float):
	if not s.floor_at(p):
		return
	for q in pools:
		if str(q.kind) == kind and (q.p as Vector2).distance_to(p) < float(POOL[kind].r) * 0.7:
			q.t = 0.0
			q.dps = maxf(float(q.dps), dps)
			return
	pools.append({"kind": kind, "p": p, "t": 0.0, "dps": dps, "a": rng.randf() * TAU})
	if pools.size() > POOLS:
		pools.pop_front()

func _drag(p: Vector2, pw: float):
	for e in s.enemies:
		var d: Vector2 = p - (e.p as Vector2)
		if not e.dead and str(e.get("role", "")) != "turret" and d.length() < 92.0 * pw and d.length() > 6.0 and s.los(p, e.p):
			e.tug = d.normalized() * minf(d.length(), 54.0) / 0.22
			e.tug_t = 0.22
	s.pulses.append({"p": p, "t": 0.0, "r": 60.0, "kind": "shock"})

## A lobbed one went off: the siege shell throws people clear.
func burst(b: Dictionary, p: Vector2):
	if str(b.get("trick", "")) == "siege":
		for e in s.enemies:
			var d: Vector2 = (e.p as Vector2) - p
			if not e.dead and d.length() < float(b.blast) and str(e.get("role", "")) != "turret":
				e.tug = d.normalized() * 210.0 * float(b.pw) * (0.4 if e.boss else 1.0)
				e.tug_t = 0.24
	elif str(b.get("trick", "")) == "grubs":
		sound("gun_pop", -8.0)

func killed(e: Dictionary, mine: bool):
	if float(e.get("hexed", 0.0)) > 0.0:
		e.hexed = 0.0
		_curse(e)
	if not mine:
		return
	var gs := gun()
	match trick(gs):
		"refill":
			_give_back(maxi(1, roundi(power(gs))))
			sound("mag_in", -8.0)
		"reload2":
			_give_back(2)
			sound("mag_in", -8.0)
		"feed":
			fed = minf(1.0, fed + 0.5)
			sound("gun_gulp", -5.0)
		"fade":
			fade = FADE_T * power(gs)
			fade_t = float(s.t)
			sound("gun_fade", -8.0)

## The cursed one is dead: everyone near feels it.
func _curse(e: Dictionary):
	s.pulses.append({"p": e.p, "t": 0.0, "r": HEX_R, "kind": "hex"})
	sound("gun_curse", -3.0)
	for o in s.enemies:
		if not o.dead and not is_same(o, e) and not o.get("surrendered", false) and (o.p as Vector2).distance_to(e.p) < HEX_R and s.los(e.p, o.p):
			o.stagger = maxf(float(o.get("stagger", 0.0)), 0.35)
			s.hurt_enemy(o, float(e.get("hex_dmg", 40.0)), e.p, true, false)

# ------------------------------------------------------------- the scene asks

## How fast someone can still walk.
func pace(e: Dictionary) -> float:
	if float(e.get("pinned", 0.0)) > 0.0:
		return 0.0
	return (SLOW_K if float(e.get("slowed", 0.0)) > 0.0 else 1.0) * (1.0 - 0.65 * float(e.get("cold", 0.0)))

func frozen(e: Dictionary) -> bool:
	return float(e.get("frozen", 0.0)) > 0.0

## Has a kill hidden you?
func hidden() -> bool:
	return fade > 0.0

## How far this shot is heard, as a share of the usual.
func noise(gs: Dictionary) -> float:
	if trick(gs) == "quiet":
		for e in s.enemies:
			if not e.dead and str(e.state) != "patrol" and s.sees(e):
				return float(gs.get("quiet", 1.0))
		return 0.0
	return float(gs.get("quiet", 1.0))

func dug() -> bool:
	return stood >= DIG_T

## Is the plate up?
func shielded() -> bool:
	return bool(s.player.aim) and trick(s.g.personal.WEAPONS.get(str(s.g.personal.gun().get("key", "")), {})) == "plate"

## What is left of damage to you from there.
func guard(from: Vector2) -> float:
	if shielded() and absf(angle_difference((s.aim as Vector2).angle(), (from - (s.player.p as Vector2)).angle())) < PLATE_ARC:
		sound("gun_clang", -9.0)
		return PLATE_CUT
	return DIG_CUT if dug() and trick(s.g.personal.WEAPONS.get(str(s.g.personal.gun().get("key", "")), {})) == "dig" else 1.0

# ------------------------------------------------------------- every frame

func step(dt: float):
	g = s.g
	var gs := gun()
	var pl: Dictionary = s.player
	if not extra.is_empty():
		s.bullets.append_array(extra)
		extra = []
	fade = maxf(0.0, fade - dt)
	stab_cd = maxf(0.0, stab_cd - dt)
	fed = maxf(0.0, fed - dt / FEED_T)
	aimed = aimed + dt if pl.aim else 0.0
	stood = 0.0 if pl.moving or float(pl.roll) > 0.0 else stood + dt
	if push.length() > 4.0 and not s.dead:
		pl.p = s.move(pl.p, push * dt, 7.0)
		push = push.lerp(Vector2.ZERO, minf(1.0, dt * 9.0))
	else:
		push = Vector2.ZERO
	if gs.has("regrow") and int(pl.ammo) < int(gs.mag) and float(s.t) - float(pl.get("last_shot", -99.0)) > 0.5:
		grow += dt * float(gs.regrow)
		if grow >= 1.0:
			pl.ammo = mini(int(gs.mag), int(pl.ammo) + int(grow))
			grow -= floorf(grow)
	if trick(gs) == "bayonet":
		_bayonet(gs)
	for w in wounds:
		w.t = float(w.t) - dt
		if float(w.t) <= 0.0 and not w.e.dead:
			if w.has("echo"):
				_sparkle(w.e.p, Color("#7ff3ff"))
				if not w.e.get("surrendered", false):
					s.hurt_enemy(w.e, float(w.dmg), w.e.p, true, true)
			else:
				_pop(w.e, float(w.dmg))
	wounds = wounds.filter(func(w): return float(w.t) > 0.0 and not w.e.dead)
	for b in bolts:
		b.t = float(b.t) + dt
		if float(b.t) > 0.25 and not s.dead and (b.p as Vector2).distance_to(pl.p) < CATCH:
			b.t = BOLT_T
			_bolt_back()
	bolts = bolts.filter(func(b): return float(b.t) < BOLT_T)
	for c in sticky:
		c.t = float(c.t) + dt
		if c.e != null and c.e.dead:
			c.p = _at(c)                      # it drops with them
			c.e = null
		if float(c.t) >= STICKY_T:
			_blow(c)
	sticky = sticky.filter(func(c): return float(c.t) < STICKY_T)
	for a in arcs:
		a.t = float(a.t) + dt
	arcs = arcs.filter(func(a): return float(a.t) < RAY_T)
	for q in pools:
		q.t = float(q.t) + dt
	pools = pools.filter(func(q): return float(q.t) < float(POOL[q.kind].t))
	tick += dt
	var due := tick >= TICK
	if due:
		tick = 0.0
	for e in s.enemies:
		if not e.dead:
			_ails(e, dt, due)

func _bolt_back():
	sound("gun_catch", -9.0, 1.2)
	var gs := gun()
	if trick(gs) == "pin" and int(s.player.ammo) < int(gs.mag):
		_give_back(1)
	elif g.get("loadout") != null:
		g.loadout.add_loose("harrow", 1)

## What the tricks left on someone.
func _ails(e: Dictionary, dt: float, due: bool):
	for k in ["marked", "slowed", "pinned", "hexed", "burn", "needle_t", "frozen", "volts_t"]:
		if e.has(k) and float(e[k]) > 0.0:
			e[k] = float(e[k]) - dt
	if float(e.get("needle_t", 0.0)) <= 0.0 and int(e.get("needles", 0)) > 0:
		e.needles = 0
	if float(e.get("volts_t", 0.0)) <= 0.0 and int(e.get("volts", 0)) > 0:
		e.volts = 0
	if float(e.get("cold", 0.0)) > 0.0:
		e.cold = maxf(0.0, float(e.cold) - dt * 0.22)
	if float(e.get("tug_t", 0.0)) > 0.0:
		e.tug_t = float(e.tug_t) - dt
		if not s.flies(e):
			e.p = s.move(e.p, (e.tug as Vector2) * dt, 6.0)
	if not due or e.get("surrendered", false):
		return
	var hurt := 0.0
	if float(e.get("burn", 0.0)) > 0.0:
		hurt += float(e.burn_dps) * TICK
		for o in s.enemies:
			if not o.dead and not is_same(o, e) and float(o.get("burn", 0.0)) <= 0.0 and (o.p as Vector2).distance_to(e.p) < CATCH_R and s.t - float(o.get("lit_t", -99.0)) > 4.0:
				o.lit_t = s.t
				light(o, float(e.burn_dps) * 0.8)
	if not s.flies(e):
		for q in pools:
			if (q.p as Vector2).distance_to(e.p) < float(POOL[q.kind].r) + 4.0:
				hurt += float(q.dps) * TICK
				if str(q.kind) == "embers" and float(e.get("burn", 0.0)) <= 0.0:
					light(e, float(q.dps) * 0.4)
	if hurt > 0.0:
		s.hurt_enemy(e, hurt, e.p, true, false)

func _bayonet(gs: Dictionary):
	if stab_cd > 0.0 or not bool(s.player.get("sprint", false)) or not bool(s.player.moving) or s.dead:
		return
	for e in s.enemies:
		var d: Vector2 = (e.p as Vector2) - (s.player.p as Vector2)
		if e.dead or e.get("surrendered", false) or d.length() > float(STAB.r) or absf(angle_difference(d.angle(), (s.aim as Vector2).angle())) > 1.0:
			continue
		stab_cd = float(STAB.cd)
		s.acts.struck((s.aim as Vector2).angle(), true)
		e.stagger = maxf(float(e.get("stagger", 0.0)), 0.5)
		if not s.flies(e):
			e.p = s.move(e.p, d.normalized() * float(STAB.knock), 7.0)
		sound("gun_nail", -4.0)
		s.hurt_enemy(e, float(STAB.dmg) * power(gs) * s.g.personal.dmg_mult(), s.player.p, false, true)
		return

# ------------------------------------------------------------- how it looks

func draw(v):
	for q in pools:
		if s.visible_at(q.p, 40.0):
			_draw_pool(v, q)
	for b in bolts:
		if s.visible_at(b.p, 20.0):
			v.put("vx_act_quarrel", b.p, float(b.a), 1.0, Color(0, 0, 0, 1), s.ground_lift(b.p) + 1.0, (b.p as Vector2).y)
	for c in sticky:
		var p := _at(c)
		var lit: bool = fmod(float(c.t), 0.5) < 0.25
		v.put("vx_act_charge", p, float(c.a), 0.8, Color(0, 0, 0, 1), s.ground_lift(p) + (14.0 if c.e != null else 5.0), p.y + 7.0)
		v.add_light(p, s.ground_lift(p) + 14.0, 30.0, Color(1.0, 0.3, 0.15), 1.1 if lit else 0.2)
	_draw_ray(v)
	for e in s.enemies:
		if not e.dead and s.visible_at(e.p, 30.0):
			_draw_ails(v, e)
	for b in s.bullets:
		if b.has("shot") and OWN.has(str(b.shot)) and s.visible_at(b.p, 30.0):
			_draw_shot(v, b)

## The beam guns: one line from the muzzle to whatever it is on.
func _draw_ray(v):
	for a in arcs:
		_bolt(v, a.a, a.b, 0.55)
	if ray.is_empty() or float(s.t) - float(ray.t) > RAY_T or s.dead:
		return
	var a: Vector2 = (s.player.p as Vector2) + (s.aim as Vector2) * 21.0
	var b: Vector2 = ray.b
	var z: float = s.ground_lift(a) + float(s.GUN_H) - 4.0
	s.gfx.draw_end(v, b, (b - a).angle(), z)
	match str(ray.kind):
		"chain":
			_bolt(v, a, b, 0.8)
			_bolt(v, a, b, 0.45)
		"freeze":
			Energy.beam(v, a, b, v.energy(Color("#7fc4ff"), 0.1), float(s.t), 3.4, z, "beam", b.y + 8.0)
			v.add_light(b, z, 60.0, Color(0.6, 0.85, 1.0), 1.2)
		_:
			Energy.beam(v, a, b, v.energy(Color("#3fb0ff"), 0.05), float(s.t), 1.9, z, "beam", b.y + 8.0)
			v.add_light(b, z, 80.0, Color(0.6, 0.85, 1.0), 1.8)
			if rng.randf() < 0.6:
				s.sparks.append({"p": b + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.0, 9.0), "t": 0.25, "col": Color("#ffd27a")})

func _bolt(v, a: Vector2, b: Vector2, w: float):
	var z: float = s.ground_lift(a) + float(s.GUN_H) - 4.0
	Energy.bolt(v, a, b, v.energy(Color("#6fd8ff"), 0.15), rng.randi() % 997, w, z, 0.0, maxf(a.y, b.y) + 8.0, s.ground_lift(b) + 16.0)
	v.add_light(b, z, 60.0, Color(0.5, 0.85, 1.0), 1.3)

func _draw_pool(v, q: Dictionary):
	var K: Dictionary = POOL[q.kind]
	var z: float = s.ground_lift(q.p)
	var u := clampf(float(q.t) / 0.25, 0.3, 1.0) * clampf((float(K.t) - float(q.t)) / 0.6, 0.0, 1.0)
	if str(q.kind) == "acid":
		v.put("vx_act_acid_%d" % (int(float(s.t) * 5.0 + float(q.a)) % 3), q.p, float(q.a), 1.15 * u, Color(0, 0, 0, 1), z + 0.3, (q.p as Vector2).y - 12.0)
		v.add_light(q.p, z + 6.0, 40.0, Color(0.4, 1.0, 0.35), 0.35 * u)
		return
	for i in range(5):
		var a := float(q.a) + i * TAU / 5.0
		var p: Vector2 = (q.p as Vector2) + (Vector2.from_angle(a) * float(K.r) * 0.6 if i > 0 else Vector2.ZERO)
		Blasts.flame(v, p, float(s.t) + i * 0.37, (0.34 + 0.08 * sin(float(s.t) * 5.0 + i)) * u, 0.0, z, p.y + 2.0)
	v.add_light(q.p, z + 10.0, 70.0, Color(1.0, 0.55, 0.2), 1.1 * u)

func _draw_ails(v, e: Dictionary):
	var z: float = s.ground_lift(e.p)
	var p: Vector2 = e.p
	if float(e.get("burn", 0.0)) > 0.0:
		var u := clampf(float(e.burn) / 0.5, 0.3, 1.0)
		Blasts.flame(v, p + Vector2(3, 2), float(s.t) + float(e.get("n", 0)), 0.5 * u, 0.0, z + 2.0, p.y + 3.0)
		Blasts.flame(v, p - Vector2(4, 1), float(s.t) + 0.4, 0.38 * u, 0.0, z + 10.0, p.y + 3.1)
		v.add_light(p, z + 16.0, 60.0, Color(1.0, 0.55, 0.2), 1.0 * u)
	var over := z + 46.0
	if float(e.get("hexed", 0.0)) > 0.0:
		v.put("vx_act_sign_hex", p, float(s.t) * 2.2, 1.0, Color(0, 0, 0, 1), over, p.y + 8.0)
		v.add_light(p, over, 34.0, Color(0.6, 0.35, 1.0), 0.7)
	if float(e.get("marked", 0.0)) > 0.0:
		v.put("vx_act_sign_mark", p, 0.0, 1.0, Color(0, 0, 0, 1), over + 2.0 * absf(sin(float(s.t) * 5.0)), p.y + 8.0)
	if float(e.get("pinned", 0.0)) > 0.0:
		v.put("vx_act_quarrel", p + Vector2(4, 3), 0.8, 1.0, Color(0, 0, 0, 1), z + 14.0, p.y + 4.0)
	if frozen(e):
		v.put("vx_act_ice", p, float(e.get("n", 0)), 1.0, Color(0, 0, 0, 1), z, p.y + 4.0)
	elif float(e.get("cold", 0.0)) > 0.25:
		v.put("vx_act_rime", p, float(e.get("n", 0)), 0.6 + 0.4 * float(e.cold), Color(0, 0, 0, 1), z, p.y + 4.0)
	var n := int(e.get("needles", 0))
	for i in range(n):
		var a := i * 2.4 + 0.5
		v.put("vx_act_spine", p + Vector2.from_angle(a) * 5.0, a, 0.8, Color(0, 0, 0, 1), z + 10.0 + i * 3.0, p.y + (3.0 if sin(a) > 0.0 else -1.0))
	for w in wounds:
		if is_same(w.e, e) and not w.has("echo"):
			var hot := 0.5 + 0.5 * sin(float(s.t) * 30.0)
			v.add_light(p, z + 16.0, 40.0, Color(1.0, 0.3, 0.2), hot)

func _draw_shot(v, b: Dictionary):
	var kind := str(b.shot)
	var p: Vector2 = b.p
	var a: float = (b.v as Vector2).angle()
	var gh: float = float(s.GUN_H) - 4.0 + s.ground_lift(p)
	var none := Color(0, 0, 0, 1)
	var u: float = 1.0 - clampf(float(b.life) / maxf(0.01, float(b.get("life0", b.life))), 0.0, 1.0)
	match kind:
		"flame":
			v.put("vx_fx_flame_%d" % posmod(int(float(s.t) * 13.0 + p.x), Blasts.FLAMES), p, 0.0, 0.16 + 0.5 * u, none, gh - 6.0 - 8.0 * u, p.y + 8.0)
		"ember":
			v.put("vx_act_ember", p, float(s.t) * 9.0, 1.0 - 0.4 * u, none, gh, p.y + 8.0)
		"saw":
			v.put("vx_act_saw", p, float(s.t) * 26.0, 1.0, none, gh, p.y + 8.0)
		"glob":
			v.put("vx_act_glob_red" if (b.col as Color).r > (b.col as Color).g else "vx_act_glob", p, a, 1.0, none, gh, p.y + 8.0)
		"grub":
			v.put("vx_act_grub_%d" % (int(float(s.t) * 9.0) % 2), p, a, 1.0, none, s.ground_lift(p) + 1.0 + maxf(0.0, 1.0 - u * 6.0) * 12.0 + absf(sin(float(s.t) * 11.0)) * 3.0, p.y + 1.0)
			v.add_light(p, s.ground_lift(p) + 6.0, 28.0, b.col, 0.7)
		"shell", "grenade":
			var z: float = float(s.GUN_H) * (1.0 - u) + sin(u * PI) * (34.0 if kind == "grenade" else 22.0)
			v.put("vx_act_siege" if kind == "shell" else "vx_foot_grenade", p, a if kind == "shell" else float(s.t) * 14.0, 1.0, none, s.ground_lift(p) + z, p.y + 0.2)
			v.add_light(p, s.ground_lift(p) + z, 26.0, b.col, 0.6)
		"ray":
			pass
		"rocket":
			v.put("vx_act_rocket", p, a, 1.0, none, gh, p.y + 8.0)
			v.put("vx_act_smoke_1", p - (b.v as Vector2).normalized() * 13.0, a, 0.45, none, gh, p.y + 7.0)
			v.add_light(p, gh, 50.0, Color(1.0, 0.6, 0.25), 1.2)
		_:
			v.put("vx_act_" + kind, p, a, 1.0, none, gh, p.y + 8.0)
