extends RefCounted
## What ships carry, for anyone who robs them: merchants (merc.gd), station
## traffic and its convoys (traffic.gd) and the ships of set jobs (side_jobs.gd).
## A load is {hold item id: units}, the shape haul.ship_items() reads. It fits
## the ship that carries it and who owns it: most are decent, one in twenty
## (RARE) is several times the size with something precious in it.
## Static, no save. Add an owner: a row in POOLS.

const BAND := {"S": [6, 16], "M": [20, 50], "L": [50, 120], "XL": [100, 260]}
const SIZE_OF := {"fighter": "S", "interceptor": "S", "gunship": "S", "corvette": "M", "frigate": "L", "destroyer": "XL", "cruiser": "XL", "dreadnought": "XL"}
const RARE := 0.05
const RARE_MULT := [2.5, 4.0]
const POOLS := {
	"trade": ["goods:parts", "goods:meds", "goods:textiles", "goods:cores", "goods:food", "goods:coolant"],
	"yard": ["goods:parts", "goods:plating", "goods:alloys", "goods:cores"],
	"mine": ["ore:3", "ore:4", "ore:5", "ore:8", "ore:14", "ore:19"],
}
## Gold, silver, platinum and cut stones: what a rare load has in its strongbox.
const PRECIOUS := {"ore:11": [10, 30], "ore:18": [12, 40], "ore:19": [20, 60], "ore:28": [3, 10]}
const DRUGS := ["starsalt", "driftmoss", "burnrush"]
const RUN := [20, 60]          # what a runner carries (contraband units)
const STASH := [80, 200]       # and one run in ten
const STASH_ODDS := 0.1

## A lawful ship's load by the size of its hull: one main cargo, one or two beside it.
static func roll(r: RandomNumberGenerator, size: String, who := "trade") -> Dictionary:
	var band: Array = BAND[size]
	# two rolls, the lower one: a full hold is worth finding
	var n := float(mini(r.randi_range(int(band[0]), int(band[1])), r.randi_range(int(band[0]), int(band[1]))))
	var out := {}
	if r.randf() < RARE:
		n *= r.randf_range(float(RARE_MULT[0]), float(RARE_MULT[1]))
		var ks: Array = PRECIOUS.keys()
		var k: String = ks[r.randi() % ks.size()]
		out[k] = r.randi_range(int(PRECIOUS[k][0]), int(PRECIOUS[k][1]))
	var pool: Array = (POOLS[who] as Array).duplicate()
	var share := r.randf_range(0.55, 0.85)
	for i in range(r.randi_range(2, 3)):
		var k: String = pool.pop_at(r.randi() % pool.size())
		out[k] = int(out.get(k, 0)) + maxi(1, int(n * share))
		n *= 1.0 - share
	return out

static func by_class(r: RandomNumberGenerator, cls: String, who := "trade") -> Dictionary:
	return roll(r, str(SIZE_OF.get(cls, "M")), who)

## A drug run: one kind, sometimes a second. {goods key: units}, no "illicit:".
static func drugs(r: RandomNumberGenerator) -> Dictionary:
	var band: Array = STASH if r.randf() < STASH_ODDS else RUN
	var n := r.randi_range(int(band[0]), int(band[1]))
	var a: String = DRUGS[r.randi() % DRUGS.size()]
	var b: String = DRUGS[r.randi() % DRUGS.size()]
	if a == b:
		return {a: n}
	var most := int(n * r.randf_range(0.65, 0.9))
	return {a: most, b: n - most}
