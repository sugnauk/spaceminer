extends "res://src/stations/shop_items.gd"
## What a fleet sells aboard its mothership or war base (mother_deck.gd): the
## guns its soldiers carry, its own armour first on the stands and its own
## dish first on the menu. The rest, and all the prices, are the stations'.

const StoryStops := preload("res://src/stations/story_stops.gd")
const WarRanks := preload("res://src/factions/war_ranks.gd")
const GUNS := {
	"concord": GunData.HOUSES.atlas.guns,
	"rust": GunData.HOUSES.rust.guns,
	"vharr": GunData.HOUSES.vharr.guns}
const DISH := {"concord": "orbit_tea", "rust": "scrap_stew", "vharr": "hive_jelly"}
## The one food place on its decks that cooks it.
const MESS := {"concord": "cafe", "rust": "noodles", "vharr": "grill"}

var fleet := "concord"
var open: Array = []             # the shops on this deck (mother_deck.gd)

func house() -> String:
	return {"concord": "atlas"}.get(fleet, fleet)

func stock(zone: String) -> Array:
	var out: Array = super(zone)
	if zone == "guns":
		var mags: Array = out.filter(func(i): return str(i.kind) == "mag")
		out = GUNS[fleet].map(func(k): return {"kind": "gun", "key": k})
		return out + mags
	if zone == "pharmacy" and not open.has("rations"):
		out.append({"kind": "grenade", "key": "grenade"})     # no field supplies shop on this deck
	if zone == "armour":
		var own := {"kind": "suitset", "key": str(WarRanks.ARMOUR[fleet])}
		out = out.filter(func(i): return i != own)
		if not WarRanks.given(fleet):
			out.insert(mini(1, out.size()), own)
		return out.slice(0, 6)
	if MENU.has(zone):
		out = out.filter(func(i): return not (g.personal.FOODS[str(i.key)] as Dictionary).get("local", false))
		if zone == MESS[fleet]:
			out.push_front({"kind": "food", "key": DISH[fleet]})
		return out.slice(0, 4)
	return out

func info(item: Dictionary) -> Dictionary:
	var d := {"name": "", "desc": "", "price": 0.0, "lock": "", "owned": false, "model": "", "scale": 1.0, "verb": "Use", "info_only": true, "no_brand": true}
	match str(item.kind):
		"war_table":
			d.name = "War table"
			d.desc = "The front as this fleet sees it, and the work it has for pilots like you."
		"harbour":
			d.name = "Harbour master"
			d.desc = "Repairs, munitions and fuel for the ship in your berth."
		"admiral":
			var k: String = g.people.admiral_of(fleet)
			d.name = g.people.name_of(k)
			d.desc = "%s. Your rank with this fleet: %s." % [g.people.title_of(k), g.wranks.name_of(fleet)]
			d.verb = "Talk"
		"story_stop":
			d.merge(StoryStops.info(g, item.sp), true)
		_:
			return super(item)
	return d
