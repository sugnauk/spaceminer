extends RefCounted
## Keepsakes: the one showpiece each great station sells and nobody else does.
## It stands lit at the front of HABITAT WORKS, the shop every station has open,
## and goes in your decor (decor.gd CATALOGUE takes the rows from here), so you
## place it like any other piece. A capital's city and the outposts don't sell it.
## Models: art/voxel/pipeline/keepsakes.py (vx_keep_<key>, and _m for its moving
## part). The galaxy map names each one once you have been to its station
## (win_galaxy.gd system_facts), and the base menu counts how many you have.
##
## ITEMS is keyed by the system's key. name, desc and price; glow: its light;
## part: the moving piece [height in cells, turns a second, bob in cells], and
## at: where it sits [x, y] in cells off the middle, wag: it swings this far
## (radians) instead of turning.

const ZONE := "modules"           # HABITAT WORKS
const CELL := 0.5                 # world units per model cell (three to a voxel)

const ITEMS := {
	# --- the Concord
	"kepler": {"name": "Ring Docks in miniature", "price": 9000, "glow": Color(1.0, 0.75, 0.4), "part": [32, 0.035, 0.0],
		"desc": "The old colony docks where you signed on, still turning, with a berth free."},
	"glacier": {"name": "The Thing in the Ice", "price": 11000, "glow": Color(0.5, 0.85, 1.0),
		"desc": "The cutters on the Shelf found it. The cradle keeps it frozen. Mostly."},
	"aurora": {"name": "Lightfall lamp", "price": 12000, "glow": Color(0.5, 1.0, 0.75), "part": [38, 0.02, 1.2],
		"desc": "The resort towers by night, under their own small aurora."},
	"concord_prime": {"name": "Seal of the Spires", "price": 14000, "glow": Color(0.5, 1.0, 0.95), "part": [52, 0.04, 0.8],
		"desc": "The Senate Spires in white stone and gold. The seven stars turn over them day and night."},
	"highbank": {"name": "Vault Ring door", "price": 15000, "glow": Color(1.0, 0.82, 0.4),
		"desc": "A door from the Vault Ring, rolled back a hand. The gold is real. The alarm is too."},
	# --- the free ports and the open lanes
	"free_port": {"name": "The Lucky Broker", "price": 12000, "glow": Color(1.0, 0.8, 0.4), "part": [26, 0.0, 0.0], "at": [-14, -6], "wag": 0.35,
		"desc": "Every stall on the Open Exchange has one. It beckons all day, and trade comes."},
	"crossroads": {"name": "Four Lanes sign", "price": 9500, "glow": Color(1.0, 0.5, 0.8), "part": [9, 0.06, 0.0],
		"desc": "Four ways out of anywhere, and couriers who never stop to read it."},
	"haven": {"name": "Haven Shaft", "price": 8000, "glow": Color(1.0, 0.8, 0.45), "part": [26, 0.0, 8.0], "at": [0, -3],
		"desc": "A small world with a mine sunk clean through it. The cage still runs."},
	"outlaw_port": {"name": "Lantern Market string", "price": 9000, "glow": Color(1.0, 0.45, 0.4),
		"desc": "Lamps from the Lantern Market on a post out of a wreck. Prices on the board are old."},
	"narrows": {"name": "Toll Line beacon", "price": 9500, "glow": Color(1.0, 0.3, 0.25), "part": [44, 0.3, 0.0],
		"desc": "Off the Toll Line, coins and all. It has flown four flags and charged under each."},
	"abandoned_works": {"name": "The Last Employee", "price": 10000, "glow": Color(1.0, 0.75, 0.35), "part": [30, 0.0, 0.0], "at": [-12, 5], "wag": 0.4,
		"desc": "Nobody told it the company closed. It waves at every ship."},
	# --- the Rustbanner Clans, and their claims at Ember
	"ember": {"name": "Heart of the Cut", "price": 10000, "glow": Color(1.0, 0.5, 0.2),
		"desc": "A core of the Ember Cut in a miner's claw. It split on the way up and has not gone out."},
	"clan_hold": {"name": "Warlord's Seat", "price": 13000, "glow": Color(0.4, 1.0, 0.6),
		"desc": "Hull plate, horns and banners. In Bannerhold you win one. The quartermaster sells one too."},
	"anvil": {"name": "Slagfall", "price": 12000, "glow": Color(1.0, 0.55, 0.2),
		"desc": "The Great Smelter pouring down its terraces. It never stops, and nor does this."},
	"cinder": {"name": "Caged fire devil", "price": 11000, "glow": Color(1.0, 0.6, 0.25), "part": [12, 0.55, 0.0],
		"desc": "They walk the Burning Fields at night. Somebody caught one."},
	"ironwake": {"name": "Pocket belt", "price": 9500, "glow": Color(0.5, 1.0, 0.6), "part": [22, 0.03, 0.6],
		"desc": "A piece of the Grinding Belts on a leash. Look for the hull losing its plating."},
	"foundry": {"name": "Keel on the slip", "price": 12000, "glow": Color(0.7, 0.9, 1.0), "part": [10, 0.0, 0.0], "slide": 7.0,
		"desc": "A warship half plated, and a welder that has been at it for years."},
	# --- the Vharr
	"vharr_hive": {"name": "Heart of the Crown", "price": 14000, "glow": Color(1.0, 0.25, 0.3), "part": [22, 0.05, 1.6],
		"desc": "A cutting of the Crown Hive. It hums on every band, and at night it is louder."},
	"keth": {"name": "Shell Sentinel", "price": 12000, "glow": Color(1.0, 0.25, 0.3),
		"desc": "A soldier's shell from the Resin Forges, grown round nobody. Its eyes are lit anyway."},
	"silith": {"name": "Circuit bloom", "price": 11000, "glow": Color(0.65, 0.5, 1.0),
		"desc": "A cutting from the Glass Gardens. Every leaf is a working chip."},
	"broodfall": {"name": "Sleeping pod", "price": 13000, "glow": Color(1.0, 0.5, 0.25),
		"desc": "From the Nurseries. It will not hatch, they promise. Keep it warm."},
	"vharr_gate": {"name": "Customs Eye", "price": 10500, "glow": Color(1.0, 0.65, 0.25), "part": [28, 0.0, 0.0], "at": [0, -3], "wag": 0.5,
		"desc": "It watched the one dock the Swarm opens to outsiders. Now it watches you."},
	# --- uncharted space
	"eidolon": {"name": "Knot of the Fold", "price": 14500, "glow": Color(0.75, 0.5, 1.0), "part": [16, 0.05, 1.5],
		"desc": "One band, tied through itself. The relic order has stopped trying to undo it."},
	"pale_reach": {"name": "Pale Arch shard", "price": 13500, "glow": Color(0.75, 0.8, 1.0),
		"desc": "Diggers' stone from the foot of the Pale Arch. The stars in it are not ours."},
	"farwatch": {"name": "Warden's listening set", "price": 10000, "glow": Color(0.5, 1.0, 0.6), "part": [40, 0.0, 0.0], "at": [9, 2], "wag": 0.8,
		"desc": "Valves, dials and a dish turned to the dark. Some nights the trace answers."},
}
const PREFIX := "keep_"
const MODEL := "vx_keep_"

## The decor rows of every keepsake, for decor.gd's CATALOGUE.
static func rows() -> Dictionary:
	var out := {}
	for k in ITEMS:
		var r: Dictionary = ITEMS[k].duplicate()
		r.merge({"model": MODEL + k, "cat": "keepsake", "layer": "main", "size": [1, 1], "sway": false, "system": k})
		out[PREFIX + k] = r
	return out

## Is a shop's item one of these?
static func special(item: Dictionary) -> bool:
	return str(item.get("kind", "")) == "decor" and str(item.get("key", "")).begins_with(PREFIX)

## The decor key a system's station sells, or "".
static func of(system_key: String) -> String:
	return PREFIX + system_key if ITEMS.has(system_key) else ""

## Draw a piece's moving part over a drawn piece: at p facing ang, scaled sc,
## its foot at height z. Does nothing for a model without one.
static func put_part(v, model: String, p: Vector2, ang: float, sc: float, tint: Color, z: float, order: float, t: float):
	if not model.begins_with(MODEL):
		return
	var inf: Dictionary = ITEMS.get(model.trim_prefix(MODEL), {})
	if not inf.has("part"):
		return
	var m := moved(inf, ang, t)
	v.put(model + "_m", p + (m.off as Vector2) * sc, m.ang, sc, tint, z + float(m.z) * sc, order + 0.1)

## How high a model's moving part reaches, in cells (0 without one), so a
## picture of it leaves room.
static func top(model: String) -> float:
	var inf: Dictionary = ITEMS.get(model.trim_prefix(MODEL), {}) if model.begins_with(MODEL) else {}
	return float(inf.part[0]) + 12.0 if inf.has("part") else 0.0

## Its moving part, t seconds in: where it is (world units off the piece's own
## place, turned with it), how high above its foot, and which way it faces.
static func moved(inf: Dictionary, ang: float, t: float) -> Dictionary:
	var pt: Array = inf.part
	var o: Array = inf.get("at", [0, 0])
	var off := Vector2(float(o[0]), -float(o[1]))
	off.x += sin(t * 0.35) * float(inf.get("slide", 0.0))
	var turn := t * TAU * float(pt[1]) + sin(t * 1.7) * float(inf.get("wag", 0.0))
	return {"off": off.rotated(ang) * CELL, "z": (float(pt[0]) + sin(t * 0.9) * float(pt[2])) * CELL, "ang": ang + turn}
