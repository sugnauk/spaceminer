extends RefCounted
## Shopkeepers who notice you. One of these per scene (scene.shopkeep on
## exchange.gd and what is built on it, sales_hall.gd and surface.gd) steps
## everyone behind a counter; folk.gd carriage() turns a keeper's state into
## arms, a nod, a hop and a look, for people and for Oruun and Thessil.
##
##   shopkeep = Shopkeep.new(self, "clans")     # whose place it is
##   shopkeep.step(dt, keepers)
##   shopkeep.sold(zone, credits)               # something went over the counter
##   shopkeep.refused(zone)                     # you can't have it
##
## What they do, in order of what matters most:
##   a gun in your hand   hands up until it is away
##   you walk in          a wave; a salute first in the Concord, a thump on the
##                        counter in the Clans; a regular (REGULAR visits on
##                        which you bought) gets open arms; the wanted get none
##   a sale               by its size (TIERS): nod, clap, fist pump, cheering
##   no sale              a shrug, and a sigh if you go after a long look round
##   you look at goods    they point at it, then lean on the counter and watch
##   nobody about         their work: folk.gd craft()
## Buying in a menu (modal) is seen by your credits going down, so new shop
## screens need nothing. The show is repeated as the menu closes.
##
## A keeper is {p, state, st}, may have {zone, room, z, face, rest, d}, and
## gets {inside, shop, play: [[state, seconds]], eye: where they point, scared}.

const Items := preload("res://src/stations/shop_items.gd")

const NEAR := 95.0               # a keeper with no room of their own sees you this close
const GUN_R := 190.0             # and a gun from here
const TIERS := [200.0, 2500.0, 25000.0]      # credits from which they clap, pump a fist, cheer
const REGULAR := 3
const LONG_LOOK := 7.0           # seconds in a shop before leaving with nothing is a pity
const WANTED := 2                # the wanted level that makes them nervous
const POINT := 1.8
const AGAIN := 8.0               # and points once more after so long at the same thing
const LAST := {"wave": 1.6, "salute": 1.1, "thump": 1.1, "open": 1.0, "nod": 0.9, "bow": 0.9, "clap": 1.5, "pump": 1.5, "cheer": 2.2, "shrug": 1.4, "sigh": 1.7}

var s
var g
var manner := ""                 # "salute", "thump" or none
var crooked := false             # nobody here minds the wanted
var purse := 0.0
var spent := 0.0                 # in the menu that is open
var was_modal := false
var visits := {}                 # shops where this visit has been counted

func _init(scene, whose := "", crooked_ := false):
	s = scene
	g = s.g
	manner = str({"concord": "salute", "clans": "thump", "rust": "thump"}.get(whose, ""))
	crooked = crooked_
	purse = float(g.S.credits)

static func tier(credits: float) -> int:
	var n := 0
	for c in TIERS:
		n += int(credits >= float(c))
	return n

## What a sale of this size gets out of them.
func joy(credits: float, k := {}) -> Array:
	if shop_of(k) == "law":
		return ["nod"]            # it was a fine
	var own := manner if not k.has("oruun") else ""
	match tier(credits):
		0: return ["nod"]
		1: return ["thump", "nod"] if own == "thump" else ["clap", "bow"]
		2: return ["pump", "salute"] if own == "salute" else ["pump", "thump" if own == "thump" else "clap"]
	return ["cheer", "clap", "salute" if own == "salute" else "bow"]

func hello(k: Dictionary) -> Array:
	var out: Array = []
	if manner != "" and not k.has("oruun"):
		out.append(manner)
	if regular(k):
		out.append("open")
	return out + ["wave"]

## The shop's id, "" for a stall or a rep.
static func shop_of(k: Dictionary) -> String:
	var z = k.get("zone", "")
	if z is String:
		return z
	return str(Items.ZONES[int(z)].id) if int(z) >= 0 and int(z) < Items.ZONES.size() else ""

func _id(k: Dictionary) -> String:
	var id := shop_of(k)
	return "shop:%d:%s" % [int(g.S.current), id] if id != "" else ""

func regular(k: Dictionary) -> bool:
	var id := _id(k)
	return id != "" and g.get("routines") != null and g.routines.met(id) >= REGULAR

func play(k: Dictionary, what: Array):
	k["play"] = what.duplicate()
	k.state = str(k.play.pop_front())
	k.st = 0.0

func _sees(k: Dictionary) -> bool:
	var p: Vector2 = s.player.p
	if k.has("z") and s.has_method("floor_z") and absf(float(s.floor_z(p)) - float(k.z)) > 20.0:
		return false
	return (k.room as Rect2).has_point(p) if k.has("room") else p.distance_to(k.p) < NEAR

func _armed(k: Dictionary) -> bool:
	return s.has_method("in_stance") and s.in_stance() and (s.player.p as Vector2).distance_to(k.p) < GUN_R

func _afraid(k: Dictionary) -> bool:
	return not crooked and not shop_of(k) in ["law", "hidden"] and g.get("law") != null and int(g.law.wanted()) >= WANTED

## Where the thing you are looking at in their shop stands, or INF.
func _goods(k: Dictionary) -> Vector2:
	var n = s.near
	if not n is Dictionary:
		return Vector2.INF
	if k.has("d"):
		return n.p if is_same(n, k.d) else Vector2.INF
	if n.get("s") is Dictionary and str(n.get("kind", "")) == "sf_stand":
		return n.s.p if k.has("zone") and str(n.s.get("zone", "")) == str(k.zone) else Vector2.INF
	if n.has("item") and n.has("zone") and k.has("zone") and typeof(n.zone) == typeof(k.zone) and n.zone == k.zone:
		return n.p
	return Vector2.INF

func step(dt: float, keepers: Array):
	_till(keepers)
	for k in keepers:
		if not k.has("away"):
			_one(k, dt)
		elif k.get("inside", false):
			k.inside = false

## Watches your credits while a menu is open.
func _till(keepers: Array):
	var now := float(g.S.credits)
	var modal: bool = s.get("modal") != null
	if modal:
		if now < purse - 0.5:
			spent += purse - now
			_deal(keepers, purse - now)
	elif was_modal:
		if spent > 0.0:
			_deal(keepers, spent)
		spent = 0.0
	was_modal = modal
	purse = now

func sold(zone, credits: float, keepers: Array):
	purse = float(g.S.credits)
	_deal(keepers.filter(func(k): return typeof(k.get("zone")) == typeof(zone) and k.zone == zone), credits)

func refused(zone, keepers: Array):
	for k in keepers:
		if k.get("inside", false) and typeof(k.get("zone")) == typeof(zone) and k.zone == zone and not k.has("away"):
			play(k, ["shrug"])

## The keeper nearest to you served you; the others there clap for a big sale.
func _deal(keepers: Array, credits: float):
	keepers = keepers.filter(func(k): return shop_of(k) != "" or k.has("desk") or k.has("d"))      # not the one dealing cards
	var first = null
	for k in keepers:
		if k.get("inside", false) and not k.has("away") and (first == null or _far(k) < _far(first)):
			first = k
	if first == null:
		return
	if s.get("roster") != null:
		s.roster.bought(first, credits)
	for k in keepers:
		if not k.get("inside", false) or k.has("away"):
			continue
		k["bought"] = true
		if is_same(k, first):
			play(k, joy(credits, k))
		elif tier(credits) >= 2:
			play(k, ["clap"])
	var id := _id(first)
	if id != "" and not visits.has(id) and g.get("routines") != null:
		visits[id] = true
		g.routines.meet(id)

func _far(k: Dictionary) -> float:
	return (s.player.p as Vector2).distance_squared_to(k.p)

func _one(k: Dictionary, dt: float):
	if not k.has("state"):
		k["state"] = "idle"
		k["st"] = 0.0
	if not k.has("shop"):
		k["shop"] = shop_of(k)
	if not k.has("face"):
		k["face"] = PI * 0.5
	if not k.has("rest"):
		k["rest"] = k.face
	k.st = float(k.st) + dt
	var inside := _sees(k)
	var before: bool = k.get("inside", false)
	k["inside"] = inside
	if inside and not before:
		k["since"] = 0.0
		k["bought"] = false
		k["scared"] = _afraid(k)
		k.erase("eye")
		if str(k.state) == "idle" or str(k.state) == "sigh":
			if k.scared:
				k.state = "idle"
			else:
				play(k, hello(k))
	elif before and not inside:
		k.erase("eye")
		if k.get("scared", false):
			k.scared = false
			play(k, ["sigh"])        # that went well
		elif k.get("bought", false):
			play(k, ["wave"])
		elif float(k.get("since", 0.0)) > LONG_LOOK:
			play(k, ["sigh"])
			if s.get("roster") != null and not k.has("away"):
				s.roster.looked(k)
	if inside:
		k.since = float(k.get("since", 0.0)) + dt
	# a gun: everything else waits
	if _armed(k):
		k["play"] = []
		k["calm"] = 1.5
		if str(k.state) != "hup":
			k.state = "hup"
			k.st = 0.0
	elif str(k.state) == "hup":
		k["calm"] = float(k.get("calm", 0.0)) - dt
		if float(k.calm) <= 0.0:
			play(k, ["sigh"])
	elif LAST.has(str(k.state)):
		if float(k.st) >= float(LAST[str(k.state)]):
			var l: Array = k.get("play", [])
			k.state = str(l.pop_front()) if not l.is_empty() else "idle"
			k.st = 0.0
	else:
		_watch(k, inside)
	var want := float(k.rest)
	if str(k.state) == "point" and k.has("eye"):
		want = ((k.eye as Vector2) - (k.p as Vector2)).angle()
	elif inside or str(k.state) in ["hup", "sigh"] or (str(k.state) == "wave" and _far(k) < 40000.0):
		want = ((s.player.p as Vector2) - (k.p as Vector2)).angle()
	k.face = lerp_angle(float(k.face), want, minf(1.0, dt * 6.0))

## Between greetings: pointing at the goods, or just minding you.
func _watch(k: Dictionary, inside: bool):
	var at := _goods(k) if inside and not k.get("scared", false) else Vector2.INF
	if at == Vector2.INF:
		k.erase("eye")
		k.state = "idle"
		return
	if not k.has("eye") or k.eye != at:
		k["eye"] = at
		k.state = "point"
		k.st = 0.0
	elif str(k.state) == "point" and float(k.st) > POINT:
		k.state = "lean"
		k.st = 0.0
	elif str(k.state) == "lean" and float(k.st) > AGAIN:
		k.state = "point"
		k.st = 0.0
