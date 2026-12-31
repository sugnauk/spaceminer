extends RefCounted
## Everyone on foot who isn't you or an enemy: how they are dressed, what
## their hands are doing and where they look. Drawing only: scenes keep moving
## their own people and pass them here.
##
##   var who := Folk.of(n, "vendor", 12)      # made once, kept on n as n.folk
##   Folk.draw(v, who, p, face, lift, order, walked, moving, arms, legs, turn)
##
## Someone is {job, cloth, skin, head, seed}. Models are vx_folk_* from
## art/voxel/pipeline/folk.py: body and legs, arms (any arm pose goes with any
## legs), and a head that turns by itself. JOBS, HATTED and BARE match it
## (test_folk). Colours are wardrobe.gd's, so no scene tint slots are used.
##
## doing() picks the hands for an activity from the clock and the person's
## seed: people talk with their hands, sip, read a slate, fold their arms.
## who.gun (a personal.gd WEAPONS key) puts a long gun in the hands of the
## jobs in ARMED; FALLERS have models for lying hurt on the floor.

const Cloth := preload("res://src/onfoot/cloth.gd")
const Wardrobe := preload("res://src/art/wardrobe.gd")

const TOWN := ["jacket", "coat", "hoodie", "bomber", "puffer", "flannel", "blazer", "racer", "poncho", "overalls", "kaftan"]
const JOBS := TOWN + ["dockhand", "engineer", "medic", "chef", "barkeep", "vendor", "armourer", "clerk", "officer", "pilot", "inmate", "cleaner", "attendant"]
const BARE := 40                   # heads without a hat
## Work headgear, how many faces wear it, and who has it on (the rest of the
## time they are bareheaded): job -> [headgear, share].
const HATTED := {"hardhat": 6, "toque": 4, "peak": 5, "scrub": 4, "goggle": 5, "headset": 5, "cap": 4, "beanie": 3, "bandana": 3, "stetson": 2}
const HATS := {"dockhand": ["hardhat", 0.8], "chef": ["toque", 1.0], "officer": ["peak", 0.8], "medic": ["scrub", 0.5], "engineer": ["goggle", 0.7],
	"armourer": ["goggle", 0.6], "clerk": ["headset", 0.6], "pilot": ["headset", 0.6], "vendor": ["cap", 0.4], "barkeep": ["bandana", 0.3],
	"hoodie": ["beanie", 0.3], "puffer": ["beanie", 0.3], "flannel": ["cap", 0.3], "racer": ["cap", 0.3], "poncho": ["stetson", 0.5], "cleaner": ["bandana", 0.6], "attendant": ["headset", 1.0], "jacket": ["bandana", 0.2]}
## Cloth some jobs always wear.
const UNIFORM := {"inmate": [Wardrobe.ORANGE], "engineer": [18, 6, 13, 1], "pilot": [4, 13, 14, 3], "chef": [0, 5, 7], "cleaner": [5, 6, 9], "attendant": [18]}
const GANG := ["jacket", "hoodie", "coat", "bomber", "racer"]       # what a city's gangs wear
const FALLERS := ["dockhand", "engineer", "medic", "officer", "pilot"] + GANG + ["inmate"]
const ARMED := ["officer", "pilot", "dockhand"] + GANG + ["inmate"]
## Children (kids.py): only ever in a city's streets (planets/street_play.gd).
const KIDS := ["kidhood", "kiddung", "kidcoat"]
const KID_HEADS := 8
const LOW := ["sit", "work0", "work1", "bound", "up"]    # arm poses made low already
const DROP := 4.5                  # seated or kneeling: arms and head this much lower (world units)
const TURN_MAX := 1.0              # how far a head turns on its shoulders

## A keeper's own work by outfit (folk.py CRAFT; the armourer has "polish" too), and beats a second.
const CRAFTS := {"armourer": "clean", "chef": "stir", "barkeep": "wipe", "engineer": "tinker", "medic": "mix"}
const WORKED := ["clean", "polish", "stir", "wipe", "tinker", "mix"]
const PACE := {"clean": 1.5, "polish": 2.4, "stir": 1.6, "wipe": 2.2, "tinker": 1.3, "mix": 4.0}
## Arms for people who have no model of a keeper's pose: the nearest they do have.
const STAND_IN := {"cheer": "wave0", "hup": "wave1", "clap0": "clasp", "clap1": "talk0", "pump0": "clasp", "pump1": "wave0", "thump": "talk0", "shrug": "talk1",
	"salute": "wave0", "clean0": "type0", "clean1": "type1", "polish0": "type0", "polish1": "type1", "stir0": "type0", "stir1": "type1", "wipe0": "type0", "wipe1": "type1",
	"tinker0": "type0", "tinker1": "type1", "mix0": "type0", "mix1": "type1"}

## Shopkeepers by shop (shop_items.gd ZONES id); anyone else is a vendor.
const KEEPERS := {"contracts": "coat", "hidden": "coat", "yard": "clerk", "law": "officer", "cafe": "barkeep", "noodles": "chef", "grill": "chef", "bar": "barkeep",
	"food2": "medic", "rations": "armourer", "barber": "barkeep", "threads": "clerk", "helmets": "armourer", "armour": "armourer", "guns": "armourer", "pharmacy": "medic",
	"outfit": "engineer", "outfit2": "engineer", "gear": "engineer", "systems": "engineer", "ordnance": "armourer", "haulers": "clerk", "paint": "engineer"}

static func make(job: String, seed_: int, cloth := -1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([job, seed_])
	if job == "town":
		job = TOWN[rng.randi() % TOWN.size()]
	var c := cloth
	if c < 0:
		var own: Array = UNIFORM.get(job, [])
		c = int(own[rng.randi() % own.size()]) if not own.is_empty() else rng.randi() % 18
	var head := str(rng.randi() % BARE)
	if HATS.has(job) and rng.randf() < float(HATS[job][1]):
		head = str(HATS[job][0]) + str(rng.randi() % int(HATTED[HATS[job][0]]))
	return {"job": job, "cloth": c, "skin": rng.randi() % Wardrobe.SKIN.size(), "head": head, "seed": rng.randi() % 100000}

## nr: children who play together get a coat and a face each.
static func child(seed_: int, nr := 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["kid", seed_])
	return {"job": KIDS[(seed_ + nr) % KIDS.size()], "cloth": rng.randi() % 18, "skin": rng.randi() % Wardrobe.SKIN.size(), "head": "kid%d" % ((seed_ / 3 + nr * 3) % KID_HEADS), "seed": rng.randi() % 100000, "kid": true}

## The person kept on n (made the first time they are asked for).
static func of(n: Dictionary, job := "dockhand", seed_ := 0) -> Dictionary:
	if not n.has("folk"):
		n["folk"] = make(job, seed_)
	return n.folk

## The same with a rifle in their hands (ARMED jobs).
static func armed(job: String, seed_: int, cloth := -1) -> Dictionary:
	var who := make(job, seed_, cloth)
	who["gun"] = "rifle"
	return who

## The wardrobe cloth nearest a colour (a shop's or a maker's own).
static func near(c: Color) -> int:
	var best := 0
	var bd := INF
	for i in range(Wardrobe.CLOTH.size()):
		var w := Color(str(Wardrobe.CLOTH[i][0]))
		var d := absf(angle_difference(w.h * TAU, c.h * TAU)) * minf(w.s, c.s) * 2.0 + absf(w.s - c.s) * 0.5 + absf(w.v - c.v) * 0.4
		if d < bd:
			bd = d
			best = i
	return best

static func keeper_job(shop: String) -> String:
	return str(KEEPERS.get(shop, "vendor"))

# --------------------------------------------------------------- what they do

## A steady random number 0..1 for a person at beat k.
static func dice(who: Dictionary, k: int) -> float:
	return float(posmod(hash([who.seed, k]), 10007)) / 10007.0

## The arms for an activity at time t ("" leaves them at their sides).
static func doing(who: Dictionary, what: String, t: float) -> String:
	var tt := t + float(who.seed % 977) * 0.37
	var spell := int(tt / 7.0)                       # they change their mind every 7 s
	var r := dice(who, spell)
	match what:
		"talk":
			# take turns: a spell of talking, a spell of listening
			var beat := int(tt * 1.7)
			if dice(who, int(tt / 3.5) + 500) < 0.55:
				return "talk%d" % (int(dice(who, beat + 900) * 2.0))
			return "fold" if r < 0.35 else ("hips" if r < 0.55 else "")
		"sit":
			if dice(who, int(tt / 28.0) + 700) < 0.4:
				return _bite(tt)
			if r < 0.4:
				return _sip(tt)
			return "talk%d" % (int(tt * 1.5) % 2) if r < 0.6 else ("slate%d" % (int(tt * 2.2) % 2) if r < 0.75 else "")
		"eat":
			return _bite(tt) if dice(who, int(tt / 28.0) + 700) < 0.6 else _sip(tt) if r < 0.6 else doing(who, "talk", t)
		"sweep":
			return "sweep%d" % (int(tt * 1.6) % 2)
		"lean":
			return "lean" if r < 0.7 else _sip(tt)
		"browse":
			return "fold" if r < 0.3 else ("slate%d" % (int(tt * 2.2) % 2) if r < 0.5 else ("hips" if r < 0.65 else ""))
		"watch":
			return "fold" if r < 0.45 else ("hips" if r < 0.6 else (_sip(tt) if r < 0.75 else ""))
		"queue":
			return "slate%d" % (int(tt * 2.2) % 2) if r < 0.35 else ("fold" if r < 0.6 else "")
		"serve":
			return "type%d" % (int(tt * 4.0) % 2) if r < 0.35 else ("fold" if r < 0.55 else ("slate%d" % (int(tt * 2.2) % 2) if r < 0.75 else "clasp"))
		"mind":                      # a customer is looking round
			return "lean" if r < 0.45 else ("fold" if r < 0.65 else ("hips" if r < 0.8 else "clasp"))
		"guard":
			return "hips" if r < 0.4 else ("fold" if r < 0.6 else "")
		"work":
			return "type%d" % (int(tt * 5.0) % 2)
		"strum":                     # a hoodie or a poncho, who have the thing with them
			return "strum%d" % (int(tt * 3.4) % 2)
		"clap":
			return "clap%d" % (int(tt * 6.0) % 2) if fmod(tt, 20.0) < 4.0 else ""
		"idle":
			return "hips" if r < 0.2 else ("fold" if r < 0.4 else ("slate%d" % (int(tt * 2.2) % 2) if r < 0.5 else ""))
	return ""

static func _bite(tt: float) -> String:
	return "eat1" if fmod(tt, 3.1) < 0.9 else "eat0"

static func _sip(tt: float) -> String:
	return "drink1" if fmod(tt, 5.0) < 1.1 else "drink0"

## Looking about: a head angle that drifts from one thing to the next.
static func glance(who: Dictionary, t: float) -> float:
	var tt := t / 2.6 + float(who.seed % 613)
	var k := int(tt)
	return lerpf(_look(who, k), _look(who, k + 1), smoothstep(0.75, 1.0, tt - k))

static func _look(who: Dictionary, k: int) -> float:
	var r := dice(who, k + 3000)
	return 0.0 if r < 0.45 else (r - 0.725) * 2.8

## The head angle that looks at a place, as far as a neck goes.
static func toward(p: Vector2, face: float, at: Vector2) -> float:
	var a := angle_difference(face, (at - p).angle())
	return clampf(a, -TURN_MAX, TURN_MAX) if absf(a) < 2.3 else 0.0

# ------------------------------------------------------------------- drawing

## dist and moving drive the walk; arms: a pose, or "" for the walk's own;
## legs: "sit", "kneel", or "" to stand and walk; turn: the head's own angle.
static func draw(v, who: Dictionary, p: Vector2, face: float, lift: float, order: float, dist := 0.0, moving := false, arms := "", legs := "", turn := 0.0, flash := 0.0, dip := 0.0):
	var ps := legs if legs != "" else Gait.pose(dist, moving)
	var z := lift + (Gait.bounce(dist, moving) if legs == "" else 0.0)
	stand(v, who, p, face, ps, z, order, moving, arms, turn, flash, dip)

## The same for a caller that has worked out the body's pose (idle, a walk
## frame, sit, kneel) and height already (oruun.gd).
## who.size: how big they stand, 1.0 unless they say.
static func stand(v, who: Dictionary, p: Vector2, face: float, ps: String, z: float, order: float, moving := false, arms := "", turn := 0.0, flash := 0.0, dip := 0.0):
	var base := "vx_folk_%s_" % who.job
	var k := float(who.get("size", 1.0))
	var tn := Wardrobe.cloth(int(who.cloth), flash)
	var low := ps == "sit" or ps == "kneel"
	if low:
		v.put(base + ps, p, face, k, tn, z, order)
	else:                            # coat tails swing by themselves
		var own := "folk_" + str(who.job)
		v.put(Cloth.bare(v, base + ps, own), p, face, k, tn, z, order)
		Cloth.wear(v, who, own, p, face, k, tn, z, order, ps)
	var gun := str(who.get("gun", "")) if not low else ""
	if gun != "" and arms == "":
		arms = "rifle"
		v.put("vx_chr_gun_" + gun, p, face, k, Color(0, 0, flash, 1), z, order + (0.0036 if sin(face) > -0.3 else 0.00145))
	var am := arms if arms != "" else ("sit" if low else ps)
	if STAND_IN.has(am) and not v.has_sprite(base + "a_" + am):
		am = STAND_IN[am]
	if not v.has_sprite(base + "a_" + am):
		am = "sit" if low else ps
	# standing still, the shoulders rise and fall
	var up := 0.0 if moving or gun != "" else 0.28 * sin(Time.get_ticks_msec() * 0.0019 + float(who.seed % 628) * 0.01)
	var top := z + up - (DROP * k if low else 0.0)
	v.put(base + "a_" + am, p, face, k, tn, z + up if am in LOW else top, order + 0.0012)
	if who.has("hands"):             # bare hands of another people, over the gloves
		var hm := "vx_chr_%s_hands_%s_%s" % [who.get("race", "oruun"), who.hands, am]
		if v.has_sprite(hm):
			v.put(hm, p, face, k, Color(0, 0, flash, 1), z + up if am in LOW else top, order + 0.0014)
	if who.has("face"):              # a head with colours of its own
		v.put(str(who.face), p, face + turn, k, Color(0, 0, flash, 1), top - dip, order + 0.002)
	elif who.get("top") is Callable: # a face and hair put together (crew_look.gd)
		who.top.call(v, p, face + turn, top - dip, order)
	else:
		v.put("vx_folk_head_" + str(who.head), p, face + turn, k, Wardrobe.skin(int(who.skin), flash), top - dip, order + 0.002)

## Someone in a whole armour set, the player's own (suits.gd SETS), helmet on:
## station guards, spacers who never take it off. who: {set, cloth}.
static func armoured(v, who: Dictionary, p: Vector2, face: float, ps: String, z: float, order: float):
	var tn := Wardrobe.cloth(int(who.cloth))
	var top := z - (DROP if ps == "sit" else 0.0)
	var k := str(who.set)
	v.begin_group()
	v.put("vx_chr_body_" + ps, p, face, 1.0, tn, z, order)
	v.put("vx_chr_legs_%s_%s" % [k, ps], p, face, 1.0, tn, z, order + 0.0005)
	Cloth.torso(v, who, k, p, face, tn, top, order, ps, Cloth.FREE, z)
	v.put("vx_chr_arms_%s_%s" % [k, ps], p, face, 1.0, tn, z, order + 0.0012)
	Cloth.topped(v, who, "vx_chr_helmet_" + k, "helm_" + k, p, face, tn, top, order + 0.003)
	v.end_group()

## Someone behind a counter or by a ship they are selling: k has the state
## stations/shopkeep.gd steps, st (how long) and inside; one with no state just
## minds the counter and talks to you when you are near.
static func keeper(v, k: Dictionary, lift: float, order: float, t: float, you: Vector2):
	var who: Dictionary = k.folk
	var c := carriage(k, who, t, you)
	draw(v, who, k.p, float(k.get("face", PI * 0.5)), lift + float(c.hop), order, 0.0, false, str(c.arms), "", float(c.turn), 0.0, float(c.dip))

## How a keeper holds themselves: {arms, hop (their feet leave the floor), dip
## (their head goes down), turn (of the head)}.
static func carriage(k: Dictionary, who: Dictionary, t: float, you: Vector2, sit := false) -> Dictionary:
	var here: bool = k.get("inside", false) or (not k.has("state") and (k.p as Vector2).distance_to(you) < 70.0)
	var close: bool = (k.p as Vector2).distance_to(you) < 70.0
	var st := float(k.get("st", 0.0))
	var face := float(k.get("face", PI * 0.5))
	var c := {"arms": "", "hop": 0.0, "dip": 0.0, "turn": toward(k.p, face, you) if here else glance(who, t)}
	match str(k.get("state", "idle")):
		"wave":
			c.arms = "wave%d" % (int(st * 5.0) % 2)
		"open":                          # a regular: both arms out, then in
			c.arms = "cheer" if st < 0.55 else "clap1"
			c.hop = 1.2 * absf(sin(minf(st, 0.55) / 0.55 * PI))
		"salute":
			c.arms = "salute"
		"thump":                         # up, and down twice
			var b := fmod(st, 0.55)
			c.arms = "pump0" if b < 0.25 else "thump"
			c.dip = 0.0 if b < 0.25 else 0.8
		"nod":
			c.arms = doing(who, "serve", t) if not close else "clasp"
			c.dip = 1.7 * absf(sin(clampf(st / 0.9, 0.0, 1.0) * TAU))
		"bow":
			c.arms = "clasp"
			c.dip = 1.6 * sin(clampf(st / 0.9, 0.0, 1.0) * PI)
		"clap":
			c.arms = "clap%d" % (int(st * 9.0) % 2)
		"pump":
			var b := fmod(st, 0.5)
			c.arms = "pump1" if b < 0.28 else "pump0"
			c.hop = 1.0 * sin(b / 0.28 * PI) if b < 0.28 else 0.0
		"cheer":
			c.arms = "cheer" if fmod(st, 0.44) < 0.3 else "hup"
			c.hop = 2.6 * absf(sin(st / 0.44 * PI))
		"shrug":
			c.arms = "shrug" if st < 1.1 else ""
			c.turn = float(c.turn) + 0.35 * sin(st * 7.0)
			c.dip = 0.5
		"sigh":
			c.dip = 2.0 * sin(clampf(st / 1.7, 0.0, 1.0) * PI)
			c.arms = "hips" if st < 1.2 else ""
		"hup":
			c.arms = "hup"
			c.dip = 0.7 + 0.25 * sin(t * 23.0)
		"point":
			c.arms = "point"
			if st > 0.9:
				c.turn = toward(k.p, face, you)
			else:
				c.turn = 0.0
		"lean":
			c.arms = "lean" if fmod(st, 6.0) < 4.0 else doing(who, "talk", t)
			if k.has("eye") and fmod(st, 4.0) > 2.4:
				c.turn = toward(k.p, face, k.eye)
		_:
			if here and k.get("scared", false):      # hands wrung, eyes to the door and back
				c.arms = "clasp" if fmod(t, 3.2) < 2.3 else "hips"
				if fmod(t + float(who.seed % 7), 2.6) > 1.7:
					c.turn = 0.8 if fmod(t, 5.2) < 2.6 else -0.8
				c.dip = 0.5
			elif here and close:
				c.arms = doing(who, "talk", t)
			elif here:
				c.arms = doing(who, "mind", t)
			else:
				c.arms = craft(k, who, t)
				if str(c.arms).left(-1) in WORKED:
					c.turn = 0.0
					c.dip = 0.8              # eyes on the work
	if sit:
		c.hop = 0.0
	return c

## What they are busy with while nobody needs them.
static func craft(k: Dictionary, who: Dictionary, t: float) -> String:
	var tt := t + float(who.seed % 977) * 0.37
	if dice(who, int(tt / 14.0) + 1300) < 0.3:
		return doing(who, "serve", t)
	var what := str(CRAFTS.get(who.get("job", ""), ""))
	var shop := str(k.get("shop", ""))
	if what == "clean" and shop in ["armour", "helmets"]:
		what = "polish"
	if what == "wipe" and shop == "barber" or what == "":
		return doing(who, "serve", t)
	# a while at it, a short stop to look at it
	return "%s%d" % [what, int(tt * float(PACE.get(what, 2.0))) % 2 if fmod(tt, 5.0) < 4.0 else 0]
