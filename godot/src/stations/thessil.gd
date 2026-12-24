extends RefCounted
## The Thessil: green neighbours with leaves for hair and gold eyes set high,
## who grow what others build (docs/SYSTEMS.md "The Thessil"). Someone is what
## oruun.gd makes them out of, {head, tone, seed} and a role, folk or armour,
## with race "thessil", and oruun.gd draws them (put, pose, models).
## Models: art/voxel/pipeline/thessil_people.py.

const Oruun := preload("res://src/stations/oruun.gd")
const Folk := preload("res://src/onfoot/folk.gd")

const RACE := "thessil"
const ROLES := ["healer", "kin", "grower", "barkguard"]
## Every head, and the skin its hands match.
const TONES := {"elder": "sage", "fern": "deep", "lime": "lime", "pine": "dark", "reed": "sage", "moss": "deep", "pool": "teal", "sprout": "lime", "heron": "teal", "ember": "dark",
	"grower": "lime", "grower2": "deep", "deck": "deep", "deck2": "sage", "comms": "teal", "comms2": "lime", "guard": "dark", "guard2": "deep", "bark": "dark", "chef": "lime", "medic": "sage"}
const FACES := ["fern", "lime", "pine", "reed", "moss", "pool", "sprout", "heron", "ember"]
## The heads each role of their own may have.
const HEADS := {"healer": ["elder", "reed", "ember", "pool"], "kin": ["fern", "lime", "moss", "sprout", "heron", "pine"], "grower": ["grower", "grower2"], "barkguard": ["bark", "pine"]}
const TORSOS := ["jacket", "flannel", "overalls", "poncho", "kaftan", "coat", "hoodie", "blazer", "puffer"]
const ARMOUR := ["scav", "courier", "brace", "warden", "stag", "kestrel"]
const JOBS := {
	"guard": {"torso": "warden", "heads": ["guard", "guard2"]},
	"crew": {"torso": "dockhand", "heads": ["deck", "deck2"]},
	"cook": {"torso": "chef", "heads": ["chef"]},
	"medic": {"torso": "medic", "heads": ["medic", "reed"]},
	"fitter": {"torso": "engineer", "heads": ["grower", "grower2"]},
	"clerk": {"torso": "clerk", "heads": ["comms", "heron", "fern"]},
	"pilot": {"torso": "pilot", "heads": ["comms", "comms2"]},
}
## Shops a Thessil may keep in a human station, and what they wear there:
## what is eaten, planted or good for you.
const SHOPS := {"pharmacy": "medic", "noodles": "cook", "decor": "clerk", "cafe": "cook", "food2": "medic", "threads": "clerk"}

static func _one(l: Array, rng: RandomNumberGenerator) -> String:
	return str(l[rng.randi() % l.size()])

## Someone in the dress of this role, with a face of their own.
static func make(role: String, rng: RandomNumberGenerator) -> Dictionary:
	return in_role(role, _one(HEADS[role], rng))

static func in_role(role: String, head: String) -> Dictionary:
	return {"race": RACE, "role": role, "head": head, "seed": absi(hash([role, head])) % 100000}

## Someone dressed for this job (JOBS), in the job's colour slot.
static func worker(job: String, rng: RandomNumberGenerator, slot := 0) -> Dictionary:
	var j: Dictionary = JOBS[job]
	return dressed(str(j.torso), _one(j.heads, rng), slot, slot, job, rng.randi() % 100000)

## what: an outfit of folk.gd JOBS, or an armour set (as oruun.gd dressed()).
static func dressed(what: String, head: String, slot := 0, suit := 0, job := "", seed_ := 0) -> Dictionary:
	var who := {"race": RACE, "wear": {"torso": what, "legs": what}, "head": head, "tone": TONES[head], "col": slot, "suit": suit, "job": job}
	if what in Folk.JOBS:
		who["folk"] = Folk.make(what, seed_)
		who.folk["race"] = RACE
		who.folk["face"] = "vx_chr_thessil_head_" + head
		if what in Oruun.BARE_HANDED:
			who.folk["hands"] = who.tone
	who["seed"] = int(who.folk.seed) if who.has("folk") else seed_
	return who

## The shops Thessil keep at station wi: {shop id: job}, none that `taken` has.
static func shops(wi: int, share: float, taken := {}) -> Dictionary:
	var out := {}
	if share < Oruun.SHOP_SHARE:
		return out
	var ks: Array = SHOPS.keys().filter(func(k): return not taken.has(k))
	for i in range(mini(ks.size(), clampi(roundi(share * 22.0), 1, 2))):
		var k: String = ks[posmod(wi * 5 + 1 + i * 2, ks.size())]
		out[k] = SHOPS[k]
	return out

## A passer-by. home: in their own quarter, where most wear what they grew.
static func passer(rng: RandomNumberGenerator, cloth: Array = [0], home := false) -> Dictionary:
	var own := 0.42 if home else 0.14
	var r := rng.randf()
	if r < own:
		return make("kin" if rng.randf() < 0.65 else "healer", rng)
	if r < own + 0.08:
		return make("grower", rng)
	var col := int(cloth[rng.randi() % cloth.size()])
	var suit := int(cloth[rng.randi() % cloth.size()])
	if r < own + 0.2:
		return dressed(_one(ARMOUR, rng), _one(["bark"] + FACES, rng), col, suit)
	return dressed(_one(TORSOS, rng), _one(FACES + ["comms", "grower2"], rng), col, suit, "", rng.randi() % 100000)
