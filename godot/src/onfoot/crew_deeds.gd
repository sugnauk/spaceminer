extends RefCounted
## What the endings of the big crew stories change (crew_tales_own.gd `choice`).
## Reached as g.bonds.deeds. The picks are in S.crew.deeds {who: 0 or 1}, so they
## stand whoever is aboard, or in your crew at all.
##
##   marlow   0 his meals count a star more, 1 his friend's kitchen hand joins
##   tock     0 free mending at the Abandoned Works, 1 the vault's money
##   sparrow  0 she leaves and her freighter pays you now and then, 1 the money
##            for the ship, and she stays
##   gus      0 half the ambushes are called off and Vharr see you late, 1 people
##            settle in twice as fast

const Own := preload("res://src/onfoot/crew_tales_own.gd")

const VAULT := 45.0              # minutes of your best pay that Tock's vault holds
const SALE := 30.0               # and what the Little Auk sells for
const HAUL := 5.0                # and one of her runs brings in
const HAUL_EVERY := 2400.0       # s of play between two of them
const WARNED := 0.5              # share of ambushes Hessil hears about first
const UNHEARD := 0.75            # times the distance Vharr ships notice you from
const HOMELY := 2.0
const AUK := ["Tinned peaches, all the way from the Verge. Nobody shot at us. Bit dull, honestly.", "Took on a cat at Free Port. It's in the manifest as ballast. Your cut's in.",
	"Haddon's man waved at me today. I kicked the box and waved back.", "Good run. She pulled to port the whole way and I didn't mind once.", "Your share, captain. I kept enough back for a new kettle."]

var g

func _init(game):
	g = game

func st() -> Dictionary:
	var s: Dictionary = g.crew.st()
	if not s.has("deeds"):
		s.deeds = {}
	return s.deeds

## How somebody's story ended: 0 or 1, -1 while it hasn't.
func of(key: String) -> int:
	return int(st().get(key, -1))

func _pay(minutes: float) -> float:
	return g.pay.job_pay(clampi(g.pay.rank(), 0, g.jobs.TOP), minutes)

## The figures in a choice's `does`.
func fill(text: String) -> String:
	for k in {"vault": VAULT, "sale": SALE, "haul": HAUL}:
		if text.contains("{%s}" % k):
			text = text.replace("{%s}" % k, g.fmt(_pay({"vault": VAULT, "sale": SALE, "haul": HAUL}[k])))
	return text.replace("{every}", str(int(HAUL_EVERY / 60.0)))

## Why an ending can't be picked now ("" when it can).
func lock(key: String, i: int) -> String:
	if key == "marlow" and i == 1 and g.crew.list().size() >= g.crew.MOST:
		return "You have %d crew, and Tansy needs a place" % g.crew.MOST
	return ""

## You picked. c is whose story it was; true if they are leaving.
func pick(c: Dictionary, i: int) -> bool:
	var key := str(c.special)
	if st().has(key):
		return false
	st()[key] = i
	match "%s%d" % [key, i]:
		"marlow1":
			g.crew.hire(Own.person("tansy"), 0.0, "tale:tansy")
		"tock1":
			_paid(_pay(VAULT))
		"sparrow0":
			g.crew.st().auk = {"at": float(g.crew.st().clock) + HAUL_EVERY, "n": 0}
			return true
		"sparrow1":
			_paid(_pay(SALE))
	return false

func _paid(n: float):
	g.S.credits = float(g.S.credits) + n
	g.notify("+%s CR" % g.fmt(n), g.crew.GOOD)

## crew.gd step(): the Little Auk comes in with your share.
func step():
	var a: Dictionary = g.crew.st().get("auk", {})
	if a.is_empty() or float(g.crew.st().clock) < float(a.at) or g.scenes.in_mode():
		return
	a.at = float(g.crew.st().clock) + HAUL_EVERY
	_paid(_pay(HAUL))
	g.comms.say("Sparrow", "The Little Auk", str(AUK[int(a.n) % AUK.size()]), g.bonds.COL)
	a.n = int(a.n) + 1

# ------------------------------------------------------------- what they change

func star(c: Dictionary) -> int:
	return 1 if str(c.get("special", "")) == "marlow" and of("marlow") == 0 else 0

## The families of Lights-On look after your ship.
func mended(wi: int) -> bool:
	return of("tock") == 0 and str(g.db.systems[g.db.system_of(wi)].key) == "abandoned_works"

## Hessil heard them first: this ambush doesn't happen.
func warned() -> bool:
	if of("gus") != 0 or g.crew.rng.randf() >= WARNED:
		return false
	g.notify("Fern is leaning. Hessil says somebody was waiting for you, and isn't now", g.bonds.COL)
	return true

func sight_k(fac: String) -> float:
	return UNHEARD if fac == "vharr" and of("gus") == 0 else 1.0

func homely() -> float:
	return HOMELY if of("gus") == 1 else 1.0
