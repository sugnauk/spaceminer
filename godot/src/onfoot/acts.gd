extends RefCounted
## What people do on foot, acted out with voxel models. One per on-foot scene
## (derelict.gd, and surface.gd and prison.gd through it) as scene.acts.
## Visual only: it reads the scene and never changes what happens or when,
## and it has its own dice, so the site's seed is untouched.
##
##  * your pose: play() for a quick action (search, cut loose, inject, throw),
##    hold() for one that goes on (a cut, a hack, a drill). Moving breaks a
##    kneeling one; an upper-body one carries on over your walk;
##  * other people: hostages tied up on their knees who get up when cut loose,
##    your crew falling and helped back up, captains with their hands on their
##    heads, enemies who go over backwards and stay down;
##  * effects: puffs, flames, arcs and holograms (seq()), and bits of metal,
##    ore, casings and magazines that fall and bounce (bit()).
##
## Models: art/voxel/pipeline/actions.py (vx_act_*). A pose is named
## "act:<arms>:<legs>[:<what is in the hands>]"; personal.gd draw() and
## gait.gd crew() put it on whatever the person is wearing.

const Energy := preload("res://src/art/energy.gd")
const Cast := preload("res://src/onfoot/cast.gd")
const Gait := preload("res://src/onfoot/gait.gd")
const FoeLook := preload("res://src/onfoot/foe_look.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const CrewLook := preload("res://src/onfoot/crew_look.gd")
const Blasts := preload("res://src/art/blasts.gd")
const GunFx := preload("res://src/onfoot/gun_fx.gd")
const Tumble := preload("res://src/onfoot/tumble.gd")

const PX := 0.75                 # a fine voxel in world units
const SIT_DROP := 4.5            # on your knees, everything above the hips is this much lower
const LOW := ["work0", "work1", "bound", "up"]
## A quick action: how long it takes, and whether it is done on one knee.
const QUICK := {
	"search": [0.9, true], "take": [0.35, true], "free": [0.75, true], "patch": [0.9, true], "plant": [0.7, true], "cuff": [0.7, true],
	"use": [0.6, false], "tag": [0.6, false], "breaker": [0.9, false], "heal": [0.6, false], "eat": [0.8, false],
	"swing": [0.3, false], "kick": [0.34, false], "throw": [0.34, false],
}
const RISE_T := 0.55             # s to get up off the floor
const MAX_BITS := 150
const MAX_SEQ := 60
const MAX_FALLEN := 40
const FALL := [0.13, 0.3]        # s: when the first and second frames of a fall end
const CUT_W := 11.0              # the hole a cutter traces in a door: half width, height
const CUT_H := 26.0

var s                            # the scene
var g
var rng := RandomNumberGenerator.new()
var cur := {}                    # your quick action: {kind, t0, dur, at}
var held := {}                   # what you are holding on to: {kind, at, u, t, col, res}
var fallen: Array = []           # {p, a, n, sc, t0, v, lift}
var prisoners: Array = []        # {p, a, n, sc}
var walkers: Array = []          # patched-up people on their way to your ship
var bits: Array = []             # {n, p, z, v, vz, a, av, t, sc, tint, g, home}
var seqs: Array = []             # {n, k, p, z, a, sc, t0, dur, vz, loop, order}
var beads: Array = []            # molten metal along a cut: {p, z, t0}
var acc := 0.0
var beat := 0.0
var rolling := false             # a dodge roll was under way at the last beat
var cut_to := {}                 # the door being cut, to see it give way
var was_reload := 0.0
var later := {}                  # what follows once the lid is up: {t, p, what}

func _init(scene):
	s = scene

func t() -> float:
	return float(s.t)

func calm() -> bool:
	return g != null and g.settings.get("motion", false)

## Ask for the models a fight and a job need before they are first drawn.
func preload_models():
	g = s.g
	rng.seed = 5
	if g == null or g.smoke or g.get("loader") == null:
		return
	var tor := "_%s_" % str(g.personal.look().get("torso", ""))
	var lg := "_%s_" % str(g.personal.look().get("legs", ""))
	for q in g.personal.st().guns:
		s.gfx.want(str(q.get("key", "")))
	if str(s.mission.get("foe", "")) == "husk":
		s.gfx.want("vh_spine")
		for n in g.loader.names_with(["vx_vh_"]):
			want(n)
	for n in g.loader.names_with(["vx_act_"]):
		var worn: bool = n.begins_with("vx_act_arms_") or n.begins_with("vx_act_legs_")
		if not worn or (n.begins_with("vx_act_arms_") and tor in n) or (n.begins_with("vx_act_legs_") and lg in n):
			want(n)

func want(n: String):
	if s.vox.sprites.has(n):
		return
	var path := "res://assets/voxel/" + n + ".png"
	if g.loader.threads and ResourceLoader.exists(path):
		ResourceLoader.load_threaded_request(path)

# ------------------------------------------------------------- your action

## Start a quick action at a place.
func play(kind: String, at: Vector2):
	g = s.g
	cur = {"kind": kind, "t0": t(), "dur": float(QUICK[kind][0]), "at": at}

func busy() -> bool:
	return not cur.is_empty() or not held.is_empty()

## What you are doing now ("" for nothing).
func doing() -> String:
	return str(held.kind) if not held.is_empty() else str(cur.get("kind", ""))

func at() -> Vector2:
	return held.at if not held.is_empty() else cur.get("at", s.player.p)

## Which way you face while you do it.
func face(was: float) -> float:
	if s.vaults.going():
		return was
	if s.rolls.busy():
		return s.rolls.face
	var k := doing()
	if k == "" or k in ["heal", "eat"]:
		return was
	var d: Vector2 = at() - s.player.p
	return d.angle() if d.length() > 2.0 else was

## How far through a slide you are, 0..1.
func rolled() -> float:
	return s.rolls.through()

## How far back you lean in one, radians: personal.gd draw() turns you.
func spin() -> float:
	if s.vaults.going():
		return 0.0                             # rig.gd has you
	return Tumble.angle(rolled(), s.rolls.on) if s.rolls.busy() and not s.rolls.motion.on() else 0.0

## In cover, with nothing else in your hands.
func tucked() -> bool:
	return s.tuck.on and held.is_empty() and cur.is_empty()

## Where every joint of you is (rig.gd), or {} to go by the pose: over
## something, in cover, or running and sliding (motion.gd).
func joints(like: String) -> Dictionary:
	var held_: Dictionary = held_joints()
	if held_.is_empty():
		return s.rolls.joints(like)
	return s.loader.over(held_) if s.loader.shows() and not s.vaults.going() else held_

func held_joints() -> Dictionary:
	if s.vaults.going():
		return s.vaults.joints()
	return s.lug.joints() if s.lug.on() else s.tuck.joints() if tucked() else {}

## Your pose, or "" to leave it to the walk and the aim.
func pose() -> String:
	if s.vaults.going():
		return "low" if s.slide_arms() != "" else "idle"
	if s.lug.on():
		return "idle"
	if tucked() and not s.loader.shows():      # a fresh magazine goes in down there too
		return s.tuck.pose()
	var pl: Dictionary = s.player
	var legs := "idle"
	if pl.moving:
		legs = Gait.pose(float(pl.walk), true)
	if s.rolls.busy():
		return s.rolls.Motion.arms(s.slide_arms()) if s.rolls.motion.on() else Tumble.pose(rolled(), s.slide_arms(), s.rolls.on)
	var hand := int(t() * 6.0) % 2
	if not held.is_empty():
		match str(held.kind):
			"cut":
				return "act:rifle:%s:tool_cutter" % legs
			"drill":
				return "act:rifle:%s:tool_drill_%d" % [legs, int(t() * 24.0) % 2]
			"weld":
				return "act:work%d:kneel:low_torch_%d" % [hand, hand]
			_:
				return "act:type%d:%s" % [int(t() * 7.0) % 2, legs]
	if not cur.is_empty():
		var u := (t() - float(cur.t0)) / float(cur.dur)
		match str(cur.kind):
			"search", "take", "patch", "plant", "cuff":
				return "act:work%d:kneel" % hand
			"free":
				return "act:work%d:kneel:low_blade_%d" % [hand, hand]
			"use":
				return "act:type%d:%s" % [int(t() * 7.0) % 2, legs]
			"breaker":
				return "act:type%d:%s" % [0 if u < 0.45 else 1, legs]
			"tag":
				return "act:type1:%s:slate" % legs
			"heal":
				return "act:heal:%s:medpen" % legs
			"eat":
				return "act:heal:%s:snack" % legs
			"kick":                    # a boot at a door: your legs are motion.gd's
				return ""
			"swing":
				var k := 0 if u < 0.3 else 1
				return "act:swing%d:%s:baton_%d" % [k, legs, k]
			"throw":
				return "act:swing%d:%s" % [0 if u < 0.45 else 1, legs]
	if float(pl.reload) > 0.0 and not (s.get("rolls") != null and s.rolls.loads()):
		var full := maxf(0.05, float(s.stats().reload))
		var r := 1.0 - float(pl.reload) / full
		if (r > 0.12 and r < 0.55) or (r > 0.7 and r < 0.82):
			return "act:%s:%s:gun" % ["load" if str(s.stats().get("hold", "rifle")) == "rifle" else "loadp", legs]
	return ""

## On one knee, in a slide: how pose() is worn. {} if it isn't one of ours.
static func parse(ps: String) -> Dictionary:
	if not ps.begins_with("act:"):
		return {}
	var w := ps.split(":")
	return {"arms": w[1], "legs": w[2], "tool": w[3] if w.size() > 3 else "", "low": w[2] in ["kneel", "slide"]}

## Arms made for somebody standing: they come down with you (figure.py LOW_ARMS
## are made for one knee).
static func standing(a: Dictionary) -> bool:
	return bool(a.low) and not str(a.arms) in ["work0", "work1", "bound", "up"]

static func body_model(a: Dictionary) -> String:
	var n := str(a.arms) + ("" if str(a.legs) == "idle" else "_" + str(a.legs))
	return ("vx_chr_body_" if str(a.arms) in ["rifle", "aim"] and not a.low else "vx_act_body_") + n

static func legs_model(a: Dictionary, lg: String) -> String:
	return ("vx_act_legs_%s_%s" if bool(a.low) else "vx_chr_legs_%s_%s") % [lg, str(a.legs)]

static func arms_model(a: Dictionary, tor: String) -> String:
	return ("vx_chr_arms_%s_%s" if str(a.arms) in ["rifle", "aim", "low", "lowp", "sit", "idle"] else "vx_act_arms_%s_%s") % [tor, str(a.arms)]

## What is in the hands of someone at p, drawn like the gun would be.
static func put_tool(v, a: Dictionary, p: Vector2, fc: float, lift: float, order: float):
	if str(a.tool) in ["", "gun"]:
		return
	v.put("vx_act_" + str(a.tool), p, fc, 1.0, Color(0, 0, 0, 1), lift, order + (0.0036 if sin(fc) > -0.3 else -0.0005))

## Let the hands do their part first: run what in wait seconds, if you are
## still there and nothing else came up. At once in the tests.
func then(wait: float, what: Callable):
	if s.g.smoke or s.bot != null:
		what.call()
		return
	later = {"t": t() + wait, "p": s.player.p, "what": what}

# ------------------------------------------------------------ what happened

## You pressed the use key on something (before it does its work).
func used(nr):
	if not nr is Dictionary:
		return
	g = s.g
	var here: Vector2 = s.player.p + s.aim * 14.0
	match str(nr.get("kind", "")):
		"crate", "sf_crate":
			var c: Dictionary = nr.c
			play("search", c.p)
			if not c.open:
				c["lid_t"] = t()
				glitter(c.p, "bit", 7, 14.0)
		"drop":
			play("search", nr.d.p)
		"floor":
			play("take", nr.get("at", here))
		"cargo":
			play("tag", nr.cg.p)
		"objective":
			play("search" if str(s.objective.kind) == "vault" else "use", s.objective.p)
			glitter(s.objective.p, "bit", 10, 18.0)
		"charge":
			play("plant", nr.c.p)
		"breach":
			play("plant", nr.gun.p if nr.get("gun") != null else here)
		"hatch":
			play("plant", s.objective.p)
		"hostage":
			play("free", nr.h.p)
			loose(nr.h)
		"crew":
			play("free", s.crew.p)
			loose(s.crew)
		"sf_survivor":
			play("patch", s.crew.p)
			s.crew["up_t"] = t() + 0.3
			glitter(s.crew.p, "plus", 6, 10.0)
		"revive", "sf_revive":
			play("patch", nr.a.p)
			nr.a["up_t"] = t() + 0.35
			glitter(nr.a.p, "plus", 6, 10.0)
		"sos":
			var so: Dictionary = s.SiteTwist._sos(s)
			if not so.is_empty():
				play("patch", so.p)
				glitter(so.p, "plus", 6, 10.0)
				walkers.append({"p": so.p, "name": so.name, "face": PI * 0.5, "walk": 0.0, "moving": false, "up_t": t() + 0.35, "t0": t()})
		"captain", "fin_take":
			if not s.captain.is_empty() and s.captain.get("surrendered", false) and not s.captain.dead:
				play("cuff", s.captain.p)
		"breaker":
			play("breaker", s.power.breaker)
			for i in range(3):
				seq("arc_", 4, s.power.breaker + Vector2(rng.randf_range(-9, 9), 8.0), 0.3 + 0.2 * i, 6.0 + 6.0 * i, 0.0, 0.4, 0.0, 3.0)
			chips(s.power.breaker + Vector2(0, 10), Vector2.DOWN, 10, 18.0, "vx_act_spark_cold")
		"bk_locker", "beam_pick", "beam_place", "beam_turn", "beam_reset", "beam_console", "br_vent", "counter", "sf_kiosk", "sf_stand":
			play("use", nr.get("at", here))

## Cut loose: the binders fall off and they get to their feet.
func loose(b: Dictionary):
	b["up_t"] = t() + 0.4
	for k in range(2):
		bit("cuff", b.p - Vector2.from_angle(float(b.face)) * 5.0, 9.0, Vector2.from_angle(rng.randf() * TAU) * 26.0, 34.0, 1.6)
	chips(b.p, Vector2.UP, 5, 8.0, "vx_act_spark_cold")

## Still getting up: they don't set off yet.
func rising(b: Dictionary) -> bool:
	return t() < float(b.get("up_t", -9.0)) + RISE_T

func healed(food := false):
	g = s.g
	play("eat" if food else "heal", s.player.p)
	if not food:
		glitter(s.player.p, "plus", 6, 12.0)

func thrown(to: Vector2):
	play("throw", to)
	bit("pin", s.player.p, 18.0, Vector2.from_angle(rng.randf() * TAU) * 30.0, 40.0, 1.2, 0.6)

## A strike in front of you.
func struck(a: float, hit: bool):
	g = s.g
	play("swing", s.player.p + Vector2.from_angle(a) * 30.0)
	seqs.append({"n": "vx_act_slash_", "k": 3, "p": s.player.p + Vector2.from_angle(a) * 23.0, "z": 10.0, "a": a, "sc": 1.05, "t0": t(), "dur": 0.17, "vz": 0.0, "loop": 0.0, "order": 8.0})
	if hit:
		splash(s.player.p + Vector2.from_angle(a) * 24.0, a, 14.0)

## Which models show this enemy on the floor (_fall0, _fall1, _down), and in what
## colours: [name, tint].
func fallen_model(e: Dictionary) -> Array:
	var crew := FoeLook.crew_of(str(e.get("model", s.foe.model)))
	var look := FoeLook.look_of(e, crew)
	var n := "vx_act_foe_" + crew + ("" if look == "" else "_" + look)
	if e.has("outfit"):
		n = "vx_act_set_" + str(e.outfit.torso)      # a named boss (bosses.gd)
	if str(e.get("brood", "")) != "":
		n = "vx_vh_" + str(e.brood)      # a Vharr soldier (brood.gd)
	if Cast.foe(e) != "":
		n = "vx_folk_c_" + Cast.foe(e)      # someone out of the stories (cast.gd)
	if str(e.get("bot", "")) != "":
		n = "vx_rb_" + str(e.bot)        # a security machine (foe_robots.gd)
	if str(e.get("wr", "")) != "":
		n = "vx_wr_" + str(e.wr)         # a Wrecker with a trade (foe_wreckers.gd)
	if str(e.get("co", "")) != "":
		n = "vx_co_" + str(e.co)         # one of the company's (foe_company.gd)
	var tn := Color(0, 0, 0, 1)
	if e.has("street"):
		n = "vx_folk_" + str(e.street.job)     # a gang in its own clothes (planets/street_jobs.gd)
		tn = Folk.Wardrobe.cloth(int(e.street.cloth))
	return [n, tn]

## Someone goes down, knocked away from where it came from.
## A hard hit throws them further.
func fell(e: Dictionary, from: Vector2, dmg := 0.0):
	g = s.g
	if e.has("duel"):
		return                       # they have a fall of their own (onfoot/duel.gd)
	var role := str(e.get("role", ""))
	var d: Vector2 = from - e.p
	var a: float = d.angle() if d.length() > 1.0 else float(e.face)
	if role == "turret":
		return
	if role == "drone":
		if s.booms.size() < 12:
			s.booms.append({"p": e.p, "r": 26.0, "t": 0.0, "a": rng.randf() * TAU})
		for k in range(4):
			bit("", e.p, 22.0, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20.0, 70.0), rng.randf_range(20.0, 70.0), 2.2, 0.45, "vx_fx_plate_%d" % k)
		smoke(e.p, 14.0, 1.0)
		return
	var m := fallen_model(e)
	var n := str(m[0])
	var tn: Color = m[1]
	if not s.vox.has_sprite(n + "_down"):
		return
	if fallen.size() >= MAX_FALLEN:
		fallen.pop_front()
	fallen.append({"p": e.p, "a": a, "n": n, "sc": size_of(e), "t0": t(), "tn": tn, "v": -d.normalized() * (28.0 + 60.0 * clampf(dmg / 90.0, 0.0, 1.0)), "land": false})
	s.wits.fell(e, fallen.back())
	chips(e.p, -d.normalized(), 4, 16.0, "vx_act_spark")

static func size_of(e: Dictionary) -> float:
	if str(e.get("brood", "")) != "":
		return 0.8 if e.brood == "broodling" else 1.0
	if str(e.get("bot", "")) != "" or str(e.get("wr", "")) != "" or str(e.get("co", "")) != "":
		return 1.0
	return 1.25 if e.boss else (1.15 if str(e.get("role", "")) == "heavy" else 1.0)

## A captain in irons stays where they were taken.
func bind(e: Dictionary):
	if Cast.foe(e) != "":
		prisoners.append({"p": e.p, "a": float(e.face), "cast": Cast.foe(e)})
		return
	var crew := FoeLook.crew_of(str(e.get("model", s.foe.model)))
	var n := "vx_act_foe_" + crew + "_boss_bound"
	if s.vox.has_sprite(n):
		prisoners.append({"p": e.p, "a": float(e.face), "n": n, "sc": size_of(e)})

## A round strikes at p, flying at angle a.
func splash(p: Vector2, a: float, z: float, sc := 0.6):
	seqs.append({"n": "vx_act_hit_", "k": 3, "p": p, "z": z - 13.0 * PX * sc, "a": a, "sc": sc, "t0": t(), "dur": 0.13, "vz": 0.0, "loop": 0.0, "order": 10.0})
	_trim()

## A shield takes one, on the side facing a.
func ward(p: Vector2, a: float):
	for q in seqs:
		if str(q.n) == "vx_act_ward_" and (q.p as Vector2).distance_to(p) < 24.0 and t() - float(q.t0) < 0.08:
			return
	seqs.append({"n": "vx_act_ward_", "k": 3, "p": p + Vector2.from_angle(a) * 9.0, "z": 3.0, "a": a, "sc": 1.0, "t0": t(), "dur": 0.24, "vz": 0.0, "loop": 0.0, "order": 9.0})
	_trim()

## One of the scene's own sparks {p, t, col}: a little star of glowing
## slivers that opens out and dies.
func spark(v, sp: Dictionary):
	var k := clampf(float(sp.t), 0.0, 1.0)
	var c: Color = sp.col
	var gl: float = s.ground_lift(sp.p)
	var n := "vx_act_spark" if c.r >= c.b else "vx_act_spark_cold"
	for i in range(5):
		var a := i * 1.257 + float((sp.p as Vector2).x)
		var out := Vector2.from_angle(a) * (2.0 + 12.0 * maxf(0.0, 0.35 - k * 0.6))
		v.put(n, (sp.p as Vector2) + out, a, 0.5 + minf(0.8, k * 3.0), Color(0, 0, 0, 1), gl + 16.0 + sin(a * 3.0) * 4.0, (sp.p as Vector2).y + 8.0)

func smoke(p: Vector2, z: float, sc := 0.7, dust := false):
	if calm() and rng.randf() < 0.6:
		return
	seq("dust_" if dust else "smoke_", 5, p, rng.randf_range(0.6, 1.0), z, 0.0 if dust else 14.0, sc)

## A run of model frames in place. loop: times a second (0: once through).
func seq(n: String, k: int, p: Vector2, dur: float, z: float, vz := 0.0, sc := 1.0, a := INF, loop := 0.0):
	seqs.append({"n": "vx_act_" + n, "k": k, "p": p, "z": z, "a": a if a != INF else rng.randf() * TAU, "sc": sc, "t0": t(), "dur": dur, "vz": vz, "loop": loop, "order": 6.0})
	_trim()

func _trim():
	while seqs.size() > MAX_SEQ:
		seqs.pop_front()

## A loose piece: thrown up, falls, bounces, settles.
func bit(n: String, p: Vector2, z: float, v: Vector2, vz: float, life: float, sc := 1.0, model := "", tint := Color(0, 0, 0, 1)):
	if bits.size() >= MAX_BITS or (calm() and rng.randf() < 0.6):
		return
	bits.append({"n": model if model != "" else "vx_act_" + n, "p": p, "z": z, "v": v, "vz": vz, "a": rng.randf() * TAU, "av": rng.randf_range(-12.0, 12.0), "t": life, "sc": sc, "tint": tint, "g": 300.0})

## A spray of small pieces thrown out along dir.
func chips(p: Vector2, dir: Vector2, n: int, z: float, model: String, sc := 0.8, tint := Color(0, 0, 0, 1)):
	for i in range(n):
		var v := dir.rotated(rng.randf_range(-1.1, 1.1)) * rng.randf_range(18.0, 80.0)
		bit("", p, z, v, rng.randf_range(20.0, 95.0), rng.randf_range(0.3, 0.8), sc * rng.randf_range(0.7, 1.2), model, tint)

## Light things that drift up: heal crosses, data.
func glitter(p: Vector2, n: String, count: int, z: float):
	for i in range(count):
		if bits.size() >= MAX_BITS:
			return
		bits.append({"n": "vx_act_" + n, "p": p + Vector2(rng.randf_range(-9, 9), rng.randf_range(-5, 7)), "z": z + rng.randf_range(-6.0, 6.0), "v": Vector2.ZERO, "vz": rng.randf_range(12.0, 30.0),
			"a": 0.0, "av": 2.5, "t": rng.randf_range(0.5, 1.2), "sc": rng.randf_range(0.4, 0.65), "tint": Color(0, 0, 0, 1), "g": 0.0})

# ------------------------------------------------------------------- step

func step(dt: float):
	g = s.g
	if g == null or dt <= 0.0:
		return
	_held()
	var pl: Dictionary = s.player
	if not later.is_empty() and (s.dead or s.leaving or (pl.p as Vector2).distance_to(later.p) > 26.0):
		later = {}
	elif not later.is_empty() and t() >= float(later.t):
		var what: Callable = later.what
		later = {}
		what.call()
	if not cur.is_empty():
		var over: bool = t() - float(cur.t0) >= float(cur.dur)
		# you stay down while you go through a crate
		if over and str(cur.kind) == "search" and (s.loot_ui != null or not later.is_empty()) and not pl.moving:
			over = false
		if over or (bool(QUICK[str(cur.kind)][1]) and pl.moving) or float(pl.roll) > 0.0:
			cur = {}
	if s.dead:
		held = {}
		cur = {}
	acc += dt
	while acc >= 0.05:
		acc -= 0.05
		_work()
	if float(pl.reload) > 0.0 and was_reload <= 0.0 and not GunFx.has(str(s.g.personal.gun().get("key", ""))):
		var side := Vector2.from_angle(float(pl.face) + PI * 0.5)
		bit("mag", pl.p + Vector2.from_angle(float(pl.face)) * 7.0 + side * 2.0, 14.0, side * 16.0, 6.0, 2.4)
	was_reload = float(pl.reload)
	for f in fallen:
		var age: float = t() - float(f.t0)
		if age < FALL[1] and not f.land:
			f.p = s.move(f.p, (f.v as Vector2) * dt, 6.0)
		elif not f.land:
			f.land = true
			for k in range(2):
				smoke(f.p + Vector2.from_angle(rng.randf() * TAU) * 9.0, s.ground_lift(f.p) - 4.0, 0.55, true)
	var keep: Array = []
	for b in bits:
		b.t = float(b.t) - dt
		if float(b.t) <= 0.0:
			continue
		if b.has("home"):
			b.p = (b.p as Vector2).lerp(pl.p, minf(1.0, dt * 6.0))
			b.z = lerpf(float(b.z), 14.0 + 10.0 * float(b.t), minf(1.0, dt * 6.0))
			b.a = float(b.a) + dt * 7.0
			keep.append(b)
			continue
		b.p = (b.p as Vector2) + (b.v as Vector2) * dt
		b.vz = float(b.vz) - float(b.g) * dt
		b.z = float(b.z) + float(b.vz) * dt
		b.a = float(b.a) + float(b.av) * dt
		if float(b.z) < 0.0:
			b.z = 0.0
			b.vz = -float(b.vz) * 0.35 if float(b.vz) < -40.0 else 0.0
			b.v = (b.v as Vector2) * 0.45
			b.av = float(b.av) * 0.4
		keep.append(b)
	bits = keep
	seqs = seqs.filter(func(q): return t() - float(q.t0) < float(q.dur))
	beads = beads.filter(func(b): return t() - float(b.t0) < 4.5)
	for w in walkers:
		if rising(w):
			continue
		var out: Vector2 = s.get("ramp_p") if s.get("ramp_p") != null else s.exit_p
		s.follow(w, out, 16.0, dt)
		if (w.p as Vector2).distance_to(out) < 26.0 or t() - float(w.t0) > 40.0:
			w["gone"] = true
	walkers = walkers.filter(func(w): return not w.has("gone"))

## What goes on for as long as you stay at it, read from the scene.
func _held():
	var was := held
	held = {}
	if s.dead or float(s.player.roll) > 0.0:
		return
	var hk: Dictionary = s.sec.get("hack", {})
	var wk = s.get("work")
	if not hk.is_empty():
		held = {"kind": "hack", "at": hk.term.p, "u": float(hk.t) / s.SiteStealth.HACK_T}
	elif not (s.bunker.get("cutting", {}) as Dictionary).is_empty():
		held = {"kind": "cut", "at": s.bunker.relay.p, "u": float(s.bunker.cutting.t) / s.SiteBunker.CUT_T, "half": 7.0}
	elif not (s.breach.get("cutting", {}) as Dictionary).is_empty():
		var ct: Dictionary = s.breach.cutting
		held = {"kind": "cut", "at": s.breach.doors[int(ct.door)].p, "u": float(ct.t) / s.SiteBreach.CUT_T, "half": CUT_W}
		cut_to = s.breach.doors[int(ct.door)]
	elif not (s.breach.get("abort", {}) as Dictionary).is_empty():
		held = {"kind": "hack", "at": s.SiteBreach._helm(s) + Vector2(0, -12.0), "u": float(s.breach.abort.t) / s.SiteBreach.ABORT_T}
	elif wk is Dictionary and not wk.is_empty():
		if str(wk.get("kind", "ore")) == "ore":
			held = {"kind": "drill", "at": wk.ref.p, "u": 0.0, "res": int(wk.ref.res)}
		elif str(wk.kind) == "cut":
			held = {"kind": "cut", "at": wk.at, "u": float(wk.u), "half": float(wk.half)}      # heart_raid.gd
		else:
			held = {"kind": "weld", "at": wk.ref.p, "u": float(wk.ref.t) / s.cut_time(), "ref": wk.ref}
	if held.is_empty() and not was.is_empty():
		_done(was)
	if not held.is_empty():
		cur = {}

## A held action has just stopped: show what came of it, if it finished.
func _done(was: Dictionary):
	var p: Vector2 = was.at
	match str(was.kind):
		"hack":
			if float(was.u) > 0.95:
				seqs.append({"n": "vx_act_holo_4", "k": 0, "p": p + Vector2(0, 9), "z": 24.0, "a": 0.0, "sc": 1.0, "t0": t(), "dur": 1.1, "vz": 5.0, "loop": 0.0, "order": 9.0})
				glitter(p + Vector2(0, 8), "bit_ok", 12, 24.0)
		"cut":
			if float(was.u) > 0.95:
				var q := p + Vector2(0, 8)
				for k in range(4):
					bit("", q + Vector2(rng.randf_range(-8, 8), 2), rng.randf_range(6.0, 22.0), Vector2(rng.randf_range(-40, 40), rng.randf_range(20, 70)), rng.randf_range(10.0, 60.0), 2.6, 0.5, "vx_fx_plate_%d" % k)
				chips(q, Vector2.DOWN, 14, 14.0, "vx_act_spark")
				for k in range(3):
					smoke(q + Vector2(rng.randf_range(-10, 10), 3), rng.randf_range(0.0, 12.0), 0.9)
			cut_to = {}
		"weld":
			if bool(was.ref.get("done", false)):
				bit("part", p, 8.0, Vector2.ZERO, 0.0, 0.7)
				if not bits.is_empty():
					bits[-1]["home"] = true
				chips(p, Vector2.UP, 10, 8.0, "vx_act_spark")
				smoke(p, 4.0, 0.8)

## Twenty times a second: the sparks, slag, chips and smoke of the work.
func _work():
	beat += 0.05
	var pl: Dictionary = s.player
	var over: bool = float(pl.roll) > 0.0
	if over != rolling:             # you push off, and your boots come down again
		rolling = over
		smoke(pl.p, s.ground_lift(pl.p) - 5.0, 0.75, true)
	if over or not s.pair.rush.is_empty():
		smoke(pl.p, s.ground_lift(pl.p) - 5.0, 0.45, true)
		return
	if held.is_empty():
		return
	var p: Vector2 = held.at
	var tick := int(round(beat / 0.05))
	match str(held.kind):
		"cut":
			var c := cut_point(float(held.u), float(held.half))
			var q := p + Vector2(c.x, 7.0)
			if beads.size() < 90:
				beads.append({"p": q, "z": c.y, "t0": t()})
			chips(q, Vector2.DOWN, 2, c.y, "vx_act_spark", 0.7)
			if tick % 5 == 0:
				smoke(q, c.y, 0.4)
		"weld":
			var q := p + Vector2(sin(beat * 2.0) * 6.0, 3.0)
			if tick % 3 == 0 and beads.size() < 90:
				beads.append({"p": q, "z": 7.0, "t0": t()})
			chips(q, (pl.p - p).normalized(), 1, 8.0, "vx_act_spark", 0.7)
			if tick % 8 == 0:
				smoke(q, 5.0, 0.4)
		"drill":
			var tn := Color(float(held.res) / 255.0, 0, 0, 1)
			var away: Vector2 = (pl.p - p).normalized()
			if tick % 2 == 0:
				chips(p + away * 8.0, away, 1, 11.0, "vx_act_chip", 0.8, tn)
			if tick % 3 == 0:
				chips(p + away * 8.0, away, 1, 9.0, "vx_act_stone", 0.8)
			if tick % 6 == 0:
				smoke(p + away * 9.0, 1.0, 0.45, true)
		"hack":
			if tick % 3 == 0:
				glitter(p + Vector2(0, 8), "bit", 1, 20.0)

## Where the flame is at u (0 to 1) of a cut: up one side, across, down.
static func cut_point(u: float, half: float) -> Vector2:
	var all := CUT_H * 2.0 + half * 2.0
	var d := clampf(u, 0.0, 1.0) * all
	if d < CUT_H:
		return Vector2(-half, d)
	d -= CUT_H
	if d < half * 2.0:
		return Vector2(-half + d, CUT_H)
	return Vector2(half, CUT_H - (d - half * 2.0))

# ------------------------------------------------------------------- draw

## Somebody of your own crew (crew_bonds.gd ally()), in the armour they own, gun
## in hand: down when they are hurt, and at work when they have work to do.
func mate(v, b: Dictionary, lift: float, order: float):
	var c: Dictionary = b.mate
	var p: Vector2 = b.p
	if b.get("down", false) or b.get("dead", false):
		var n := "vx_folk_dockhand_down"
		if CrewLook.is_bot(c) or CrewLook.shell(c):
			CrewLook.draw(v, c, p, float(b.face), lift, order, {"gear": true, "helmet": true})
		else:
			var who: Dictionary = c.folk
			if Folk.FALLERS.has(who.get("job", "")):
				n = "vx_folk_%s_down" % who.job
			lying(v, n, p, float(b.face), 1.0, lift, order - 4.0, Folk.Wardrobe.cloth(int(c.cloth)))
		v.put("vx_act_cross", p, t() * 1.6, 0.8 + 0.1 * sin(t() * 6.0), Color(0, 0, 0, 1), lift + 22.0 + sin(t() * 3.0) * 2.0, order + 0.1)
		v.add_light(p, lift + 20.0, 46.0, Color(1.0, 0.25, 0.25), 0.6 + 0.3 * sin(t() * 6.0))
		return
	var act := str(b.get("act", ""))
	CrewLook.draw(v, c, p, float(b.face), lift, order, {"walk": float(b.get("walk", 0.0)), "moving": bool(b.get("moving", false)), "gear": true, "helmet": true, "act": act, "work": act != "", "t": t(),
		"gun": str(b.get("gun", "")) if act == "" else "", "aim": t() - float(b.get("aim_t", -9.0)) < 1.6})

## A crew member, hostage or engineer b in whatever state they are in.
## tied: they are held here on their knees. hurt: on their knees, waiting.
func person(v, b: Dictionary, lift: float, order: float, tied := false, tint := Color(0, 0, 0, 1), hurt := false):
	if b.has("mate"):
		mate(v, b, lift, order)
		return
	var p: Vector2 = b.p
	var fc := float(b.face)
	var up := float(b.get("up_t", -9.0))
	var who := Folk.of(b, "dockhand", hash(str(b.get("name", ""))))
	var lies := "vx_folk_%s_" % (who.job if Folk.FALLERS.has(who.job) or str(who.job).begins_with("c_") else "dockhand")
	var cloth := Folk.Wardrobe.cloth(int(who.cloth))
	var look := Folk.glance(who, t()) if not b.get("moving", false) else 0.0
	if s.player != null and p.distance_to(s.player.p) < 70.0 and not who.has("gun"):
		look = Folk.toward(p, fc, s.player.p)      # they watch the one who came for them
	if b.get("down", false):
		if not b.has("down_t"):
			b["down_t"] = t()
		var n := lies + ("fall1" if t() - float(b.down_t) < 0.22 else "down")
		if v.has_sprite(n):
			lying(v, n, p, fc, 1.0, lift, order - 4.0, cloth)
			v.put("vx_act_cross", p, t() * 1.6, 0.8 + 0.1 * sin(t() * 6.0), Color(0, 0, 0, 1), lift + 22.0 + sin(t() * 3.0) * 2.0, order + 0.1)
			v.add_light(p, lift + 20.0, 46.0, Color(1.0, 0.25, 0.25), 0.6 + 0.3 * sin(t() * 6.0))
			return
	elif b.has("down_t"):
		if t() < up:
			lying(v, lies + "down", p, fc, 1.0, lift, order - 4.0, cloth)
			return
		b.erase("down_t")
	var walk := float(b.get("walk", 0.0))
	if tied and t() >= up:
		Gait.crew(v, p, fc, tint, lift, order, 0.0, false, "act:bound:kneel", who, look)
		v.put("vx_act_cuffs", p, fc, 1.0, Color(0, 0, 0, 1), lift, order + (0.004 if sin(fc) <= 0.2 else -0.0005))
		return
	if rising(b) or hurt:
		Gait.crew(v, p, fc, tint, lift, order, 0.0, false, "act:bound:kneel" if tied else "act:work1:kneel", who)
		return
	Gait.crew(v, p, fc, tint, lift, order, walk, bool(b.get("moving", false)), str(b.get("act", "")), who, look)

## A model lying on the floor behind heels at p.
func lying(v, n: String, p: Vector2, fc: float, sc: float, lift: float, order: float, tint := Color(0, 0, 0, 1)):
	var sp = v.sprite(n)
	if sp != null:
		v.put(n, p - Vector2.from_angle(fc) * float(sp.get("off", 0.0)) * sc, fc, sc, tint, lift, order)

## An enemy who has given up. True if drawn.
func gave_up(v, e: Dictionary, tint: Color, lift: float) -> bool:
	if not e.get("surrendered", false) or e.has("pact") or str(e.get("brood", "")) == "sketh":      # (one you let go walks away)
		return false
	var n := "vx_act_foe_" + FoeLook.crew_of(str(e.get("model", s.foe.model))) + "_boss_up"
	if not v.has_sprite(n):
		return false
	v.put(n, e.p, float(e.face), size_of(e), tint, lift, e.p.y + 0.1)
	return true

func crate_model(c: Dictionary) -> String:
	var r := "rare_" if c.rare else ""
	if not c.open:
		return "vx_int_loot_crate_rare" if c.rare else "vx_int_loot_crate"
	return "vx_act_crate_%s%s" % [r, "half" if t() - float(c.get("lid_t", -9.0)) < 0.14 else "open"]

## Everything but the people in the scene's own lists.
func draw(v):
	var tint := Color(0, 0, 0, 1)
	for f in fallen:
		if not s.visible_at(f.p, 40.0):
			continue
		var age: float = t() - float(f.t0)
		var n := str(f.n) + ("_fall0" if age < FALL[0] and v.has_sprite(str(f.n) + "_fall0") else ("_fall1" if age < FALL[1] else "_down"))
		var gl: float = s.ground_lift(f.p)
		lying(v, n, f.p, float(f.a), float(f.sc), gl, (f.p as Vector2).y + (0.1 if age < FALL[1] else -8.0), Color(f.tn.r, f.tn.g, 0.6 * maxf(0.0, 1.0 - age * 5.0), 1))
	for q in prisoners:
		if s.visible_at(q.p, 30.0) and q.has("cast"):
			Cast.bound(v, str(q.cast), q.p, float(q.a), s.ground_lift(q.p), (q.p as Vector2).y + 0.1)
		elif s.visible_at(q.p, 30.0):
			v.put(str(q.n), q.p, float(q.a), float(q.sc), tint, s.ground_lift(q.p), (q.p as Vector2).y + 0.1)
	for w in walkers:
		if s.visible_at(w.p, 30.0):
			person(v, w, s.ground_lift(w.p), (w.p as Vector2).y + 0.1)
	for b in beads:
		var age: float = t() - float(b.t0)
		v.put("vx_act_slag_%d" % (0 if age < 0.5 else (1 if age < 2.2 else 2)), b.p, 0.0, 0.55, tint, s.ground_lift(b.p) + float(b.z), (b.p as Vector2).y + 0.2)
	for q in seqs:
		if not s.visible_at(q.p, 40.0):
			continue
		var age: float = t() - float(q.t0)
		var n := str(q.n)
		if int(q.k) > 0:
			var u := age * float(q.loop) if float(q.loop) > 0.0 else age / float(q.dur)
			n += str(posmod(int(u * int(q.k)), int(q.k)))
		v.put(n, q.p, float(q.a), float(q.sc), tint, s.ground_lift(q.p) + float(q.z) + float(q.vz) * age, (q.p as Vector2).y + float(q.order))
	for b in bits:
		if s.visible_at(b.p, 20.0):
			v.put(str(b.n), b.p, float(b.a), float(b.sc) * clampf(float(b.t) * 5.0, 0.2, 1.0), b.tint, s.ground_lift(b.p) + float(b.z), (b.p as Vector2).y + 5.0)
	_draw_held(v)

func _draw_held(v):
	if held.is_empty():
		return
	var p: Vector2 = held.at
	var pl: Vector2 = s.player.p
	var gl: float = s.ground_lift(pl)
	var d := Vector2.from_angle(face(float(s.player.face)))
	var side := d.orthogonal() * -1.5
	var fr := int(t() * 22.0) % 4
	match str(held.kind):
		"cut":
			var c := cut_point(float(held.u), float(held.half))
			var q := p + Vector2(c.x, 8.0)
			var a := pl + d * 17.0 + side
			var way := q - a
			var sc := clampf(way.length() / 19.5, 0.45, 1.3)
			if s.g.kith.has("cutter"):
				_note(v, a, q, gl + lerpf(17.0, c.y, 0.5) - 6.0, maxf(a.y, q.y) + 0.4)
				return
			v.put("vx_act_torch_%d" % fr, a + way.normalized() * 9.75 * sc, way.angle(), sc, Color(0, 0, 0, 1), gl + lerpf(17.0, c.y, 0.5) - 6.0 * sc, maxf(a.y, q.y) + 0.4)
			v.add_light(q + Vector2(0, 4), s.ground_lift(p) + c.y, 70.0, Color(1.0, 0.68, 0.32), 1.3 + 0.4 * sin(t() * 41.0))
		"weld":
			var q := p + Vector2(sin(beat * 2.0) * 6.0, 3.0)
			var a := pl + d * 11.0
			var way := q - a
			var sc := clampf(way.length() / 19.5, 0.3, 0.6)
			if s.g.kith.has("cutter"):
				_note(v, a, q, gl + 6.0, maxf(a.y, q.y) + 0.4)
				return
			v.put("vx_act_torch_%d" % fr, a + d * 9.75 * sc, d.angle(), sc, Color(0, 0, 0, 1), gl + 6.0, maxf(a.y, q.y) + 0.4)
			v.add_light(q, s.ground_lift(p) + 10.0, 60.0, Color(1.0, 0.7, 0.35), 1.2 + 0.4 * sin(t() * 37.0))
		"hack":
			v.put("vx_act_holo_%d" % (int(t() * 5.0) % 4), p + Vector2(0, 9), 0.0, 1.0, Color(0, 0, 0, 1), s.ground_lift(p) + 24.0 + sin(t() * 2.0), p.y + 9.0)
			v.add_light(p + Vector2(0, 10), s.ground_lift(p) + 26.0, 60.0, Color(0.35, 0.85, 1.0), 0.8 + 0.15 * sin(t() * 9.0))
		"drill":
			v.add_light(p, s.ground_lift(p) + 10.0, 44.0, g.db.res(int(held.res)).color if g.db.res(int(held.res)).color is Color else Color(str(g.db.res(int(held.res)).color)), 0.7 + 0.3 * sin(t() * 31.0))

# -------------------------------------------------------- shots and flashes

## The nearest of the four colours the rounds come in.
static func hue(c: Color) -> String:
	if c.s < 0.12:
		return "gold"
	if c.h < 0.045 or c.h > 0.9:
		return "red"
	if c.h < 0.2:
		return "gold"
	return "cyan" if c.h < 0.64 else "violet"

const ROUND_LEN := {"tracer": 40, "needle": 30, "slug": 26, "pellet": 14, "beam": 40, "bolt": 34, "plasma": 18}

## Where a gun in the hands really is: rounds and flashes leave from there
## and climb to gun_h, the height everything is aimed at.
const MUZZLE_Z := 14.5
const CLIMB := 80.0

func draw_shots(v, gun_h: float):
	s.tricks.draw(v)
	for b in s.bullets:
		if s.tricks.OWN.has(str(b.get("shot", ""))) or not s.visible_at(b.p, 30.0):
			continue
		if s.gfx.draw_round(v, b, gun_h):
			continue
		var kind := str(b.get("shot", "tracer"))
		if not ROUND_LEN.has(kind):
			kind = "tracer"
		var sc := 0.9
		if not b.has("o"):
			b["o"] = b.p
		var h := lerpf(MUZZLE_Z, gun_h, clampf((b.p as Vector2).distance_to(b.o) / CLIMB, 0.0, 1.0))
		var dir: Vector2 = (b.v as Vector2).normalized()
		var p: Vector2 = (b.p as Vector2) - dir * float(ROUND_LEN[kind]) * 0.5 * PX * sc
		v.put("vx_act_rnd_%s_%s" % [kind, hue(b.col)], p, dir.angle() if kind != "plasma" else t() * 9.0, sc, Color(0, 0, 0, 1), h + s.ground_lift(b.p) - 6.0 * PX * sc, p.y + 8.0)
	# what a beam leaves in the air, coming apart as it fades
	for tr in s.trails:
		if s.gfx.draw_trail(v, tr, gun_h):
			continue
		var k: float = float(tr.t) / 0.3
		var ab: Vector2 = (tr.b as Vector2) - (tr.a as Vector2)
		var n := mini(26, int(ab.length() / 30.0))
		for i in range(n):
			var p: Vector2 = (tr.a as Vector2) + ab * ((i + 0.5) / n)
			if s.visible_at(p, 20.0):
				v.put("vx_act_rnd_beam_" + hue(tr.col), p, ab.angle(), 0.35 + 0.65 * k, Color(0, 0, 0, 1), gun_h + s.ground_lift(p) - 4.0, p.y + 7.0)
	s.gfx.draw(v)
	for f in s.flashes:
		if s.gfx.draw_blast(v, f):
			continue
		var u := 1.0 - float(f.t) / float(f.t0)
		var sc := clampf(float(f.size) / 11.0, 0.4, 1.35)
		var p: Vector2 = (f.p as Vector2) + Vector2.from_angle(float(f.a)) * 19.0 * PX * sc
		v.put("vx_act_flash_%s_%d" % [hue(f.col), clampi(int(u * 3.0), 0, 2)], p, float(f.a), sc, Color(0, 0, 0, 1), MUZZLE_Z + s.ground_lift(f.p) - 16.0 * PX * sc, p.y + 8.5)
	for c in s.casings:
		if s.visible_at(c.p, 10.0):
			v.put("vx_act_shell" if c.big else "vx_act_casing", c.p, float(c.spin), clampf(float(c.t) * 4.0, 0.2, 1.0), Color(0, 0, 0, 1), s.ground_lift(c.p) + float(c.z), (c.p as Vector2).y + 1.0)

## The resonance cutter in your hands (factions/kith.gd): no flame, a note held
## on one spot, seen as rings running down to it.
func _note(v, a: Vector2, q: Vector2, z: float, order: float):
	var way := q - a
	v.put("vx_or_cutter", a + way.normalized() * 6.0, way.angle(), 0.8, Color(0, 0, 0, 1), z, order)
	v.add_light(q, z + 4.0, 80.0, Color(0.78, 0.55, 1.0), 1.4 + 0.3 * sin(t() * 23.0))
	for i in range(3):
		var u := fposmod(t() * 1.8 + i / 3.0, 1.0)
		Energy.orb(v, a.lerp(q, 0.4 + 0.6 * u), 0.9 + 1.5 * u, v.energy(Color(1.0, 0.72, 0.3).lerp(Color(0.72, 0.4, 1.0), u), 0.0, 0.3 * u), t() + i, z + 2.0, order + 0.1)
