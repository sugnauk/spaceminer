extends RefCounted
## What the endings of the big crew stories change (crew_tales_own.gd `choice`).
## Reached as g.bonds.deeds. The picks are in S.crew.deeds {who: 0 or 1}, so they
## stand whoever is aboard, or in your crew at all.
##
##   marlow   0 his meals count a star more, 1 his friend's kitchen hand joins
##   tock     0 free mending at the Abandoned Works, 1 the vault's money
##   sparrow  0 she leaves and her freighter pays you now and then, 1 the money
##            for the ship, and she stays
##   bartholomew  0 rescue boats for your crew's pods cost nothing, 1 hurt crew are
##            well as soon as they are at your base
##   hexley   0 health shots at half price, 1 fines halved
##   ginger   0 two dockers join you when you defend an outpost on foot, 1 a story
##            in every bar, and bigger purses in the pit
##   solenne  0 the Bride leaves you be and Veil hunters don't start it, 1 giants
##            are always on your map
##   fennel   0 hurt crew mend twice as fast, 1 Meridian pays you now and then
##   velvet   0 costs you, and all you sell fetches more, 1 the moon's price
##   nightshift  0 half the scans, 1 a new name, and people on foot see you late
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
const LICENCE := 4.0             # Meridian's share for the pots, as HAUL
const REPAY := 25.0              # what Velvet still owes for one moon
const FOURTH := 40.0             # and what Haddon gives for it
const SALE_K := 0.04
const NEW_NAME := "Daybreak"
const SUMS := {"vault": VAULT, "sale": SALE, "haul": HAUL, "licence": LICENCE, "repay": REPAY, "fourth": FOURTH}
const POTS := ["Your share of this quarter's pots. We are talking to them, as agreed.", "Sales are up. Somebody in accounts has started calling them all by name.", "One flowered in the warehouse. The whole shift stopped to look. Your share is in.",
	"We had a complaint that ours are too cheerful. We have framed it. Payment follows."]
const LEGEND := [["Did you hear about the one with the beard? Held a dock on his own. Twice.", "There were tigers, the second time."], ["They say the captain came in through the skylight. At Keelyard, this was.", "Keelyard hasn't got a skylight. It has now."],
	["Ginger Rask held that dock for a whole day.", "I heard a week."]]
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
	for k in SUMS:
		if text.contains("{%s}" % k):
			text = text.replace("{%s}" % k, g.fmt(_pay(SUMS[k])))
	return text.replace("{every}", str(int(HAUL_EVERY / 60.0)))

## Why an ending can't be picked now ("" when it can).
func lock(key: String, i: int) -> String:
	if key == "marlow" and i == 1 and g.crew.list().size() >= g.crew.MOST:
		return "You have %d crew, and Tansy needs a place" % g.crew.MOST
	if key == "velvet" and i == 0 and float(g.S.credits) < _pay(REPAY):
		return "You don't have %s CR" % g.fmt(_pay(REPAY))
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
		"fennel1":
			g.crew.st().licence = {"at": float(g.crew.st().clock) + HAUL_EVERY, "n": 0}
		"velvet0":
			g.S.credits = float(g.S.credits) - _pay(REPAY)
		"velvet1":
			_paid(_pay(FOURTH))
		"nightshift1":
			c.name = NEW_NAME
	return false

func _paid(n: float):
	g.S.credits = float(g.S.credits) + n
	g.notify("+%s CR" % g.fmt(n), g.crew.GOOD)

## crew.gd step(): what comes in now and then, for good.
func step():
	_share("auk", HAUL, "Sparrow", "The Little Auk", AUK)
	_share("licence", LICENCE, "Meridian Growers", "Accounts", POTS)

func _share(key: String, minutes: float, who: String, from: String, says: Array):
	var a: Dictionary = g.crew.st().get(key, {})
	if a.is_empty() or float(g.crew.st().clock) < float(a.at) or g.scenes.in_mode():
		return
	a.at = float(g.crew.st().clock) + HAUL_EVERY
	_paid(_pay(minutes))
	g.comms.say(who, from, str(says[int(a.n) % says.size()]), g.bonds.COL)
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

## Haven's miners fetch your crew's pods, and send no bill.
func boats() -> bool:
	return of("bartholomew") == 0

func sickbay() -> bool:
	return of("bartholomew") == 1

func medpen_k() -> float:
	return 0.5 if of("hexley") == 0 else 1.0

func fine_k() -> float:
	return 0.5 if of("hexley") == 1 else 1.0

## Nan and Pell of Keelyard (stations/crew_site.gd).
func dockers() -> bool:
	return of("ginger") == 0

func purse_k() -> float:
	return 1.5 if of("ginger") == 1 else 1.0

## What they say in bars, as galaxy/legacy.gd gossip() has it.
func gossip() -> Array:
	return LEGEND.map(func(l): return {"line": l[0], "back": l[1], "tone": "any", "k": "legend", "v": 0.5}) if of("ginger") == 1 else []

func sung() -> bool:
	return of("solenne") == 0

func charted() -> bool:
	return of("solenne") == 1

func mend_k() -> float:
	return 2.0 if of("fennel") == 0 else 1.0

func sale() -> float:
	return SALE_K if of("velvet") == 0 else 0.0

func scan_k() -> float:
	return 0.5 if of("nightshift") == 0 else 1.0

## Times the distance somebody on foot sees you from.
func unseen() -> float:
	return 0.75 if of("nightshift") == 1 else 1.0
