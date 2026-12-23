extends RefCounted
## Who and what turns up in a job, so that everything in the game does.
## Reached as g.casting. Mission code asks here instead of keeping short lists
## of its own, and the lists here are read from the data (content.json HULLS,
## boosts.gd, personal.gd FOODS, suits.gd SETS, gun_data.gd HOUSES): a new ship,
## stim, throwable, dish, regional suit or shop gun is in missions by itself.
##
##   ship(part, size, n)   the yard hull that plays a part (PARTS)
##   region(si)            whose goods are sold round here (shop_items.gd)
##   kit(m)                what a client sends you in with, on foot: m.kit
##   freight(o, wi)        what a convoy carries, and what you are thanked with
##   crate_extra(room)     the region's own goods in a crate
##
## Everything is picked by the job's own number or seed, never with a roll, so
## boards and sites come out the same as before for everything else.
## Test group "casting" fails when something is in no mission.

const Bosses := preload("res://src/onfoot/bosses.gd")
const Boosts := preload("res://src/onfoot/boosts.gd")
const Guns := preload("res://src/onfoot/gun_data.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const Personal := preload("res://src/onfoot/personal.gd")
const FStyle := preload("res://src/factions/faction_style.gd")
const ShopItems := preload("res://src/stations/shop_items.gd")

## The parts ships play in jobs. fight: true warships, false everything else,
## null either (XL hulls count as both: a station-sized carrier is a prize like
## any other). all: hulls no yard sells as well (the starter, laurels).
##   suspect   stopped by a police patrol       freight   in a convoy
##   prize     brought in whole for the Shears  lift      stolen from its mooring
##   air, raid, core, dead   calls for help     trader    parked with goods
##   ace       a wanted captain's stolen ship   wreck     to be stripped
const PARTS := {
	"suspect": {"fight": false}, "freight": {"fight": false}, "prize": {"fight": false}, "lift": {"fight": null},
	"air": {"fight": null, "all": true}, "raid": {"fight": false}, "core": {"fight": false}, "dead": {"fight": null},
	"trader": {"fight": false}, "ace": {"fight": true}, "wreck": {"fight": false},
}
## Words in a hull's role that make it a warship.
const WAR_WORDS := ["fighter", "interceptor", "gunship", "bomber", "escort", "strike", "siege", "missile", "bounty", "dropship", "battlecruiser",
	"carrier", "flagship", "fortress", "assault", "war "]
## Contracts whose client sends you in with something, and how often (percent).
const KIT_JOBS := ["clear", "rescue", "bounty", "core", "vault", "raid", "defend", "hostage", "escort", "strike", "assassin", "salvage", "hunt", "survey",
	"rooftop", "afterhours", "settle", "convoy", "ride", "hulk", "refinery", "assault", "fallen"]
const KIT_ODDS := 50
const FED := ["hunt", "survey", "settle", "ride"]      # these may pack you a meal instead
## Convoy goods besides the freight every market trades: how often (percent) it
## is something only that region makes, and how many you are given of it.
const LOCAL_ODDS := 45
const THANKS := {"food": 2, "boost": 1, "suit": 1}
const SUIT_TIER := 2             # armour is worth a convoy from this board tier up
const CRATE_ODDS := 0.16         # a crate holds something of the region's own
const HOUSE_GUN := 0.25          # a gun in a crate is one the region's shop sells

var g

func _init(game):
	g = game

static func _pick(l: Array, key):
	return l[posmod(hash(key), l.size())] if not l.is_empty() else null

# ------------------------------------------------------------------- ships

static func warship(h: Dictionary) -> bool:
	var role := str(h.role).to_lower()
	return WAR_WORDS.any(func(w): return w in role)

## Every hull that can play a part, of these sizes: content.json rows.
func hulls(part: String, sizes: Array) -> Array:
	var d: Dictionary = PARTS[part]
	return g.db.data.HULLS.filter(func(h):
		if not str(h.cls) in sizes or (not d.get("all", false) and (h.has("earned") or float(h.price) <= 0.0)):
			return false
		return d.fight == null or str(h.cls) == "XL" or warship(h) == bool(d.fight))

## The model of the hull that plays `part` for job (or event) n.
func ship(part: String, sizes: Array, n) -> String:
	return "vx_ship_" + str(_pick(hulls(part, sizes), [part, n]).key)

func hull_name(model: String) -> String:
	return str(g.boarding.hull_of(model).get("name", "ship"))

## Drawn as long as the warship class it serves as, so that what you see is
## what your guns hit (faction_style.gd BOUGHT_LEN).
func dress(s: Dictionary, model: String):
	s.model = model
	if g.get("vworld") != null and FStyle.BOUGHT_LEN.has(str(s.cls)) and g.vworld.layer.has_sprite(model):
		s.sc = float(FStyle.BOUGHT_LEN[str(s.cls)]) * float(g.vworld.layer.VOXEL) / float(g.vworld.layer.size_of(model).x)

## The stolen warship a wanted captain of tier 0-4 flies.
func ace(tier: int, n) -> String:
	return ship("ace", ACE_SIZE[clampi(tier, 0, 4)], n)
const ACE_SIZE := [["S"], ["S", "M"], ["M"], ["M", "L"], ["L"]]

# ------------------------------------------------------------------- goods

## The region whose food, stims, throwables and armour are sold in system si.
func region(si: int) -> String:
	if g.get("galaxy") == null:
		return "frontier"
	if ShopItems.PORT_FOOD.has(str(g.galaxy.sys(si).get("key", ""))):
		return "traders"
	var k: String = g.galaxy.culture_key(si)
	return k if ShopItems.REGION_MENU.has(k) else "frontier"

## What nobody sells off a stall: cooked meals, garden greens, Oruun dishes.
static func home_cooking() -> Array:
	return Personal.FOODS.keys().filter(func(k): return Personal.FOODS[k].get("local", false))

static func dishes(reg: String) -> Array:
	var out: Array = []
	for z in ShopItems.REGION_MENU[reg]:
		out.append_array(ShopItems.REGION_MENU[reg][z])
	return out

## What only this region makes: pack keys (loadout.gd).
static func local_goods(reg: String, armour := true) -> Array:
	var out: Array = dishes(reg).map(func(k): return "food:" + str(k))
	out.append("boost:" + str(Boosts.LOCAL[reg].stim))
	out.append("boost:" + str(Boosts.LOCAL[reg].nade))
	var s := Bosses.local_set(reg)
	if armour and s != "":
		for sl in Suits.SLOTS:
			out.append("suit:%s:%s" % [sl, s])
	return out

func goods_name(k: String) -> String:
	return g.loadout.item_name(k)

## ground.gd extras(): half of the contracts on foot come with something to
## use on the way in. The Back Room hands out Slake's own cooking.
func kit(m: Dictionary):
	if not str(m.get("type", "")) in KIT_JOBS or posmod(hash([int(m.seed), "kit"]), 100) >= KIT_ODDS:
		return
	var reg := region(g.db.system_of(int(m.wi)))
	var key := [int(m.seed), "what"]
	var pool: Array = [Boosts.LOCAL[reg].nade, Boosts.LOCAL[reg].stim]
	pool = pool + (Boosts.COOKED if bool(m.get("illegal", false)) else Boosts.STIMS + Boosts.SUPPLIES)
	pool = pool.map(func(k): return "boost:" + str(k))
	if str(m.type) in FED:
		pool = (dishes(reg) + ShopItems.STAPLE.values() + home_cooking()).map(func(k): return "food:" + str(k))
	var k := str(_pick(pool, key))
	m.kit = {"k": k, "n": 1 if k.begins_with("food:") or Boosts.is_stim(k.get_slice(":", 1)) else 2}
	m.desc = str(m.desc).trim_suffix(".") + ". You go in with their %s." % _count(k, int(m.kit.n))

func _count(k: String, n: int) -> String:
	return ("%d x %s" % [n, goods_name(k)]) if n > 1 else goods_name(k)

## You are on site: take what the client sent, once.
func hand_kit(m: Dictionary):
	if not m.has("kit") or m.get("kitted", false):
		return
	m.kitted = true
	var k := str(m.kit.k)
	var got: int = g.loadout.take({"k": k, "n": int(m.kit.n)})
	if g.smoke:
		return
	if got > 0:
		g.notify("From your client: %s" % _count(k, got), Color("#8fe07a"))
	else:
		g.notify("Your client sent %s, but you can't carry more" % _count(k, int(m.kit.n)), Color("#ffd27a"))

## What a convoy for job o at planet wi carries: the text for its card. When it
## is something of the region's own, o.thanks is what you get of it.
func freight(o: Dictionary, wi: int) -> String:
	o.erase("thanks")
	if posmod(hash([int(o.id), "local"]), 100) < LOCAL_ODDS:
		var k := str(_pick(local_goods(region(g.db.system_of(wi)), int(o.tier) >= SUIT_TIER), [int(o.id), "goods"]))
		o.thanks = {"k": k, "n": int(THANKS[k.get_slice(":", 0)])}
		return (str(Suits.SETS[k.get_slice(":", 2)].name) + " armour") if k.begins_with("suit:") else goods_name(k)
	var ck: Array = g.merchant.ORDER
	return str(g.merchant.goods_name(str(_pick(ck, [int(o.id), "goods"])))).to_lower()

## economy.complete(): the convoy got through, and somebody opens a crate.
func thank(o: Dictionary):
	if not o.has("thanks"):
		return
	var k := str(o.thanks.k)
	var got: int = g.loadout.take({"k": k, "n": int(o.thanks.n)})
	if got > 0 and not g.smoke:
		g.notify("The freighter crews leave you %s" % _count(k, got), Color("#8fe07a"))

# ------------------------------------------------------------------ crates

## derelict.gd crate_loot(): now and then something of the region's own.
func crate_extra(room) -> Array:
	if room.rng.randf() >= CRATE_ODDS:
		return []
	var reg := region(g.db.system_of(int(room.mission.get("wi", g.S.current))))
	var l := local_goods(reg, room.tier_n() >= SUIT_TIER)
	return [{"k": str(l[room.rng.randi() % l.size()]), "n": 1}]

## The guns sold round here: the station's house, the one in the city below
## (city_shop.gd), and Umbra's round the outlaws' den.
func house_guns(si: int) -> Array:
	var up := Guns.house_of(g.galaxy.culture_key(si))
	var houses := [up]
	if g.sites.capitals.capital_planet(si) >= 0:
		houses.append(Guns.city_house(g.sites.capitals.maker(si), up))
	if si == g.universe.outlaw_si() and not houses.has(Guns.DEN):
		houses.append(Guns.DEN)
	var out: Array = []
	for h in houses:
		out.append_array(Guns.guns_of(h))
	return out
