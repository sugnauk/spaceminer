extends RefCounted
## The Oruun: purple neighbours with a crest and four gold eyes, who live
## among humans and share what they know with people they trust
## (docs/SYSTEMS.md "The Oruun"). This file draws them, dresses them and says
## where they work; their quarter at Crossroads is oruun_quarter.gd.
## Someone is {head, tone, seed} and one of: a role (the robes and work dress
## of their own, one model a pose); folk, a person of onfoot/folk.gd (the same
## outfits and gestures as the humans round them) with an Oruun head and bare
## hands; or armour, wear {torso, legs}, a set of suits.py over the shared
## body. Models: art/voxel/pipeline/oruun_people.py. race: whose head, hands
## and robes they are ("oruun" when it says nothing; thessil.gd draws with this).

const Cloth := preload("res://src/onfoot/cloth.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const Gait := preload("res://src/onfoot/gait.gd")

const ROLES := ["singer", "kin", "tuner", "warden"]
const POSES := ["idle", "walk0", "walk0h", "walk1", "walk1h", "sit", "aim"]
## Every head, and the skin its hands match.
const TONES := {"elder": "lilac", "dusk": "plum", "orchid": "orchid", "pale": "pale", "violet": "violet", "ember": "plum", "mauve": "lilac",
	"young": "orchid", "deep": "plum", "lilac": "violet", "tuner": "plum", "tuner2": "lilac", "deck": "violet", "deck2": "orchid",
	"comms": "plum", "comms2": "pale", "guard": "violet", "guard2": "plum", "warden": "lilac", "chef": "orchid"}
const FACES := ["dusk", "orchid", "pale", "violet", "ember", "mauve", "young", "deep", "lilac"]
## The heads each role of their own may have.
const HEADS := {"singer": ["elder", "orchid", "pale", "lilac"], "kin": ["dusk", "orchid", "pale", "mauve", "deep", "young"], "tuner": ["tuner", "tuner2"], "warden": ["warden", "ember"]}
## What they buy in the same shops as everyone else (folk.gd TOWN).
const TORSOS := ["jacket", "coat", "hoodie", "bomber", "puffer", "flannel", "overalls", "blazer", "racer", "poncho", "kaftan"]
const ARMOUR := ["scav", "wisp", "courier", "kestrel", "shade", "brace", "warden", "vector", "aegis", "stag"]
## Outfits whose gloves come off: at work the gloves stay on.
const BARE_HANDED := TORSOS
## Dressed for a job: what they wear (a folk.gd job or an armour set) and whose head wears the right hat.
const JOBS := {
	"guard": {"torso": "warden", "heads": ["guard", "guard2"]},
	"crew": {"torso": "dockhand", "heads": ["deck", "deck2"]},
	"cook": {"torso": "chef", "heads": ["chef"]},
	"medic": {"torso": "medic", "heads": ["comms2", "comms"]},
	"fitter": {"torso": "engineer", "heads": ["tuner", "tuner2"]},
	"clerk": {"torso": "clerk", "heads": ["comms", "mauve", "lilac"]},
	"pilot": {"torso": "pilot", "heads": ["comms", "comms2", "violet"]},
}
## Shops an Oruun may keep in a human station, and what they wear there.
const SHOPS := {"cafe": "cook", "decor": "clerk", "pharmacy": "medic", "food2": "medic", "helmets": "clerk", "noodles": "cook", "outfit2": "fitter", "bots": "fitter", "threads": "clerk", "systems": "fitter"}
const SHOP_SHARE := 0.05        # stations with fewer Oruun than this in the crowd have none behind a counter
const SHOP_MOST := 3

static func _one(l: Array, rng: RandomNumberGenerator) -> String:
	return str(l[rng.randi() % l.size()])

## Someone in the dress of this role, with a face of their own.
static func make(role: String, rng: RandomNumberGenerator) -> Dictionary:
	return in_role(role, _one(HEADS[role], rng))

static func in_role(role: String, head: String) -> Dictionary:
	return {"role": role, "head": head, "seed": absi(hash([role, head])) % 100000}

## Someone dressed for this job (JOBS), in the job's colour slot.
static func worker(job: String, rng: RandomNumberGenerator, slot := 0) -> Dictionary:
	var j: Dictionary = JOBS[job]
	return dressed(str(j.torso), _one(j.heads, rng), slot, slot, job, rng.randi() % 100000)

## what: an outfit of folk.gd JOBS, or an armour set (slot and suit: the tint
## slots of its colour and of the undersuit).
static func dressed(what: String, head: String, slot := 0, suit := 0, job := "", seed_ := 0) -> Dictionary:
	var who := {"wear": {"torso": what, "legs": what}, "head": head, "tone": TONES[head], "col": slot, "suit": suit, "job": job}
	if what in Folk.JOBS:
		who["folk"] = Folk.make(what, seed_)
		who.folk["face"] = "vx_chr_oruun_head_" + head
		if what in BARE_HANDED:
			who.folk["hands"] = who.tone
	who["seed"] = int(who.folk.seed) if who.has("folk") else seed_
	return who

## A passer-by. Out among humans most wear what the shops sell and some an
## armour set; robes are what they wear at home (home: their own quarter).
static func passer(rng: RandomNumberGenerator, cloth: Array = [0], home := false) -> Dictionary:
	var robes := 0.42 if home else 0.14
	var r := rng.randf()
	if r < robes:
		return make("kin" if rng.randf() < 0.65 else "singer", rng)
	if r < robes + 0.08:
		return make("tuner", rng)
	var col := int(cloth[rng.randi() % cloth.size()])
	var suit := int(cloth[rng.randi() % cloth.size()])
	if r < robes + 0.26:
		var s := _one(ARMOUR, rng)
		return dressed(s, _one(["warden"] + FACES, rng), col, suit)
	return dressed(_one(TORSOS, rng), _one(FACES + ["comms", "tuner2"], rng), col, suit, "", rng.randi() % 100000)

## The shops Oruun keep at station wi: {shop id: job} (share: their part of
## its crowd).
static func shops(wi: int, share: float) -> Dictionary:
	var out := {}
	if share < SHOP_SHARE:
		return out
	var ks: Array = SHOPS.keys()
	for i in range(clampi(roundi(share * 30.0), 1, SHOP_MOST)):
		var k: String = ks[posmod(wi * 7 + 3 + i * 3, ks.size())]
		out[k] = SHOPS[k]
	return out

## One in so many of a station's hands is Oruun: rolled per person.
static func roll(share: float, rng: RandomNumberGenerator) -> bool:
	return rng.randf() < share

## arms: a gesture (folk.gd doing()), or "" for the pose's own; turn: the head's.
static func put(v, who: Dictionary, pose_: String, p: Vector2, face: float, z: float, order: float, sit_drop := 0.0, arms := "", turn := 0.0):
	if who.has("folk"):
		Folk.stand(v, who.folk, p, face, pose_, z, order, pose_ != "idle" and pose_ != "sit", arms, turn)
		return
	var none := Color(0, 0, 0, 1)
	var own := "vx_chr_%s_" % str(who.get("race", "oruun"))
	var up := z - (sit_drop if pose_ == "sit" else 0.0)
	v.begin_group()
	if who.has("wear"):
		var w: Dictionary = who.wear
		var col := Color(float(who.col) / 255.0, 0, 0, 1)
		v.put("vx_chr_body_" + pose_, p, face, 1.0, Color(float(who.suit) / 255.0, 0, 0, 1), z, order)
		v.put("vx_chr_legs_%s_%s" % [w.legs, pose_], p, face, 1.0, col, z, order + 0.0005)
		Cloth.torso(v, who, str(w.torso), p, face, col, up, order, pose_, Cloth.FREE, z)
		v.put("vx_chr_arms_%s_%s" % [w.torso, pose_], p, face, 1.0, col, z, order + 0.0012)
		v.put(own + "hands_%s_%s" % [who.tone, pose_], p, face, 1.0, none, z, order + 0.0014)
	else:
		if Folk.STAND_IN.has(arms) and not v.has_sprite(own + "%s_%s" % [who.role, arms]):
			arms = Folk.STAND_IN[arms]
		var robe := own + "%s_%s" % [who.role, arms if pose_ == "idle" and arms != "" else pose_]
		v.put(robe if v.has_sprite(robe) else own + "%s_%s" % [who.role, pose_], p, face, 1.0, none, z, order)
	v.put(own + "head_" + str(who.head), p, face + turn, 1.0, none, up, order + 0.002)
	v.end_group()

## The pose for someone walking (or not) or sitting.
static func pose(walk: float, moving: bool, sitting: bool) -> String:
	if sitting:
		return "sit"
	return Gait.pose(walk, true) if moving else "idle"

## Every model someone dressed this way needs (tests).
static func models(who: Dictionary) -> Array:
	var own := "vx_chr_%s_" % str(who.get("race", "oruun"))
	var out: Array = [own + "head_" + str(who.head)]
	for ps in POSES.slice(0, 6):
		if who.has("folk"):
			out += ["vx_folk_%s_%s" % [who.folk.job, ps], "vx_folk_%s_a_%s" % [who.folk.job, ps]]
			if who.folk.has("hands"):
				out.append(own + "hands_%s_%s" % [who.tone, ps])
		elif who.has("wear"):
			out += ["vx_chr_legs_%s_%s" % [who.wear.legs, ps], "vx_chr_arms_%s_%s" % [who.wear.torso, ps], own + "hands_%s_%s" % [who.tone, ps]]
		else:
			out.append(own + "%s_%s" % [who.role, ps])
	if who.has("wear") and not who.has("folk"):
		out.append("vx_chr_torso_" + str(who.wear.torso))
		for part in Suits.HANGING.get(str(who.wear.torso), []):
			out.append("vx_chr_%s_%s" % [part, who.wear.torso])
	return out
