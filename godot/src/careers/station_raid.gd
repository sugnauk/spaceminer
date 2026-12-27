extends RefCounted
## Robbing the storage deck of a lawful station (crime release 2, Dec 2026).
## Reached as g.sraid. The deck itself is stations/store_deck.gd.
##
##  * Two ways in, on the station's hull away from its docks: the maintenance
##    hatch (quiet) and the freight lock (by force). port(wi, way) is where.
##    Fly slowly up to either and press the interact key: with a Black Market
##    contract for this station, or on your own once Black Market Contracts are
##    open. On your own there is no pay: what you carry out is yours.
##  * What is in store (roll()) is the station's own market stock, food and
##    medicine in the cold store, and in the cage what customs has seized. What
##    you take is gone from the market.
##  * Nobody saw you: no crime, and you can dock as if nothing happened. They
##    find out later and change the locks (LOCKS seconds before another try).
##  * The alarm went up: one crime (crimestat 2 at least, so patrols come for
##    you), standing lost with whoever runs the place, and the station shuts
##    you out for SHUT seconds of play, longer each time, never for good.
##    damages() pays that off at the dock.

const COL := Color("#c79bff")
const REACH := 240.0             # how near the hatch or the lock you have to be
const SLOW := 120.0
const SHUT := 1200.0
const SHUT_MAX := 3600.0
const LOCKS := 2400.0
const DAMAGES := 2200.0
const CALM := 7200.0             # s without trouble after which they forget the last time
## The owner's colour: racks, walls, the crane.
const PAINT := {"concord": "#47708f", "rust": "#9a4a2c", "clans": "#a8642c", "traders": "#a87a34", "frontier": "#4f7a62", "vharr": "#7a2f42"}
const COLD := ["biomass", "meds", "food"]
const BULK := ["bulkore", "water", "alloys", "plating", "volatiles", "coolant"]

var g
var store_key := "sraid"

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"shut": {}, "locks": {}, "times": {}, "last": {}, "done": 0, "quiet": 0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func now() -> float:
	return float(g.S.get("play_time", 0.0))

func _left(k: String, si: int) -> float:
	return maxf(0.0, float((st()[k] as Dictionary).get(str(si), 0.0)) - now())

# ------------------------------------------------------------- the station

## Is there a lawful station here with a storage deck to rob?
func here(wi: int) -> bool:
	return not g.watch.ring(wi).is_empty()

## Where this way in is on the hull: {p, a (the way it looks)}.
var _ports := {}

func port(wi: int, way: String) -> Dictionary:
	var c: Vector2 = g.exchange.spots(wi)[0]
	var key := "%d:%s" % [wi, c]
	if not _ports.has(key):
		_ports[key] = _find_ports(wi, c)
	return _ports[key][way]

## The two widest stretches of hull between the docks.
func _find_ports(wi: int, c: Vector2) -> Dictionary:
	var busy: Array = g.exchange.all_ports(wi).map(func(pt): return ((pt.entry as Vector2) - c).angle())
	var free := func(a: float, more: Array) -> float:
		var d := PI
		for b in busy + more:
			d = minf(d, absf(angle_difference(a, b)))
		return d
	var got: Array = []
	# a station with walls (station_walls.py) hides its far side: keep to the near one
	var walls: bool = g.exchange.Shapes.SHAPES[g.exchange.shape(wi)].has("keel")
	for i in range(2):
		var best := 0.0
		for k in range(72):
			if walls and sin(k * TAU / 72.0) < -0.05:
				continue
			if free.call(k * TAU / 72.0, got) > free.call(best, got) + 0.001:
				best = k * TAU / 72.0
		got.append(best)
	var at := func(a: float, out: float) -> Dictionary:
		var dir := Vector2.from_angle(a)
		var r := 0.0
		for b in g.exchange.bodies(wi):          # where this line leaves the station's body
			var q: Vector2 = (b[0] as Vector2) - c
			var along := q.dot(dir)
			var off := absf(q.dot(dir.orthogonal()))
			if off < float(b[1]):
				r = maxf(r, along + sqrt(float(b[1]) * float(b[1]) - off * off))
		return {"p": c + dir * (r + out), "a": snappedf(a, PI * 0.5)}      # built square to the hull
	return {"lock": at.call(got[0], 34.0), "hatch": at.call(got[1], 8.0)}

## Seconds until the first patrol, by how well the station is watched.
func eta(si: int) -> float:
	return roundf(lerpf(110.0, 60.0, clampf(g.authority.coverage(si) / 100.0, 0.0, 1.0)))

# -------------------------------------------------------------- what's there

func site(wi: int) -> String:
	return str(g.db.systems[g.db.system_of(wi)].name) + " Exchange"

func offer_at(wi: int, seed_: int, tier := -1) -> Dictionary:
	var si: int = g.db.system_of(wi)
	if tier < 0:
		tier = clampi(g.ground.top_tier(), 1, g.ground.MAX_TIER)
	var m := {"id": "sr%d" % absi(seed_ % 1000000), "type": "store", "scene": "store", "illegal": true, "foe": "guard", "tier": tier, "wi": wi, "reward": 0.0, "seed": seed_,
		"site": site(wi), "name": "The storage deck: " + str(g.db.systems[si].name), "way": "hatch", "own": true,
		"desc": "The storage deck of %s Exchange. What you carry out is yours." % str(g.db.systems[si].name)}
	fit(m)
	return m

## Makes any job of type "store" one for the station at m.wi.
func fit(m: Dictionary):
	var wi := int(m.wi)
	var si: int = g.db.system_of(wi)
	m.scene = "store"
	m.lay = absi(hash(["store", wi, si])) % 1000003
	m.map = int(m.lay / 7) % 2
	if not m.has("way"):
		m.way = "hatch"
	roll(m)

func roll(m: Dictionary):
	var r := RandomNumberGenerator.new()
	r.seed = hash([int(m.seed), "store"])
	var si: int = g.db.system_of(int(m.wi))
	var has: Array = g.merchant.GOODS.keys().filter(func(k): return g.market.stock(si, k) >= 12.0)
	for k in ["parts", "textiles", "cores"]:
		if has.size() < 3 and not k in has:
			has.append(k)
	_mix(has, r)
	var dry: Array = has.filter(func(k): return not k in COLD)
	var share := func(k: String, n: int) -> int:
		var s: float = g.market.stock(si, k)
		return n if s <= 0.0 else maxi(4, mini(n, int(s * 0.6)))
	var t := clampi(int(m.tier), 1, 5)
	# most stations hold a decent load, now and then one is packed
	var big := 1.0 if r.randf() > 0.12 else 1.9
	var floor_l := {}
	var total := int(r.randf_range(46.0, 84.0) * (0.85 + 0.15 * t) * big)
	for i in range(mini(4, dry.size())):
		var n := int(total * [0.4, 0.28, 0.2, 0.12][i])
		floor_l["goods:" + str(dry[i])] = share.call(str(dry[i]), n)
	var cold := {}
	for k in COLD:
		if k in has or k == "meds":
			cold["goods:" + k] = share.call(k, r.randi_range(6, 18))
	var cage := {}
	var drugs: Array = g.bmarket.DRUGS
	var band: Array = g.bmarket.SIZES.stash if r.randf() < 0.18 + 0.05 * t else g.bmarket.SIZES.load
	cage["illicit:" + str(drugs[r.randi() % drugs.size()])] = r.randi_range(int(band[0]), int(band[1]))
	cage["goods:cores"] = r.randi_range(4, 10 + 2 * t)
	var boxes: Array = []
	var bulk: Array = BULK.filter(func(k): return k in has)
	for i in range(3):
		var k: String = bulk[r.randi() % bulk.size()] if not bulk.is_empty() else "parts"
		boxes.append(["goods:" + k, share.call(k, r.randi_range(14, 26 + 6 * t))])
	var full := 0.0
	for k in dry:
		full += clampf(g.market.stock(si, str(k)) / maxf(1.0, g.market.target(si, str(k))), 0.0, 1.0) / dry.size()
	m.store = {"floor": floor_l, "cold": cold, "cage": cage, "boxes": boxes, "eta": eta(si), "guards": int(t / 2), "full": clampf(full, 0.25, 1.0),
		"hall": str(PAINT.get(g.galaxy.culture_key(si), g.galaxy.culture(si).hall))}
	m.stash = {}
	for part in [floor_l, cold, cage]:
		for k in part:
			m.stash[k] = int(m.stash.get(k, 0)) + int(part[k])
	for b in boxes:
		m.stash[b[0]] = int(m.stash.get(b[0], 0)) + int(b[1])
	m.erase("stash_n")
	m.haul = "load"
	m.had = m.stash.duplicate()

static func _mix(l: Array, r: RandomNumberGenerator):
	for i in range(l.size() - 1, 0, -1):
		var j := r.randi() % (i + 1)
		var o = l[i]
		l[i] = l[j]
		l[j] = o

# ------------------------------------------------------------- getting in

## Why nobody gets in here now ("" when you can).
func why(wi: int) -> String:
	var si: int = g.db.system_of(wi)
	if _left("locks", si) > 0.0:
		return "They changed the locks after last time. Try again in %s" % _mins(_left("locks", si))
	return ""

func job(wi: int) -> Dictionary:
	var m: Dictionary = g.ground.active()
	return m if str(m.get("type", "")) == "store" and int(m.wi) == wi else {}

## The way in you are at: "hatch", "lock" or "".
func near() -> String:
	var wi := int(g.S.current)
	if not here(wi):
		return ""
	for way in ["hatch", "lock"]:
		if (g.S.player as Vector2).distance_to(port(wi, way).p) < REACH:
			return way
	return ""

## For flight/interact.gd.
func prompt() -> Dictionary:
	var wi := int(g.S.current)
	var m: Dictionary = g.ground.active()
	if m.is_empty() and g.bmarket.left() > 0:
		return {}
	var way := near()
	if way == "" or not m.is_empty() and job(wi).is_empty():
		return {}
	var held := why(wi) if m.is_empty() else ""
	if held == "" and (g.S.velocity as Vector2).length() > SLOW:
		held = "Slow down first"
	return {"kind": "board", "text": "Slip in by the maintenance hatch" if way == "hatch" else "Blow the freight lock (the alarm goes up at once)", "short": "SNEAK IN" if way == "hatch" else "BREAK IN",
		"pos": port(wi, way).p, "held": held, "run": func(): return go_in(way)}

func go_in(way: String) -> bool:
	var wi := int(g.S.current)
	var m := job(wi)
	if m.is_empty():
		m = offer_at(wi, randi())
		if not g.ground.give(m):
			return false
	m.way = way
	g.ground.armed = false
	if not g.ground.board():
		if bool(m.get("own", false)):
			g.ground.st().active = {}
		return false
	return true

# --------------------------------------------------------------- the price

## The alarm went up in the store of m (ground.crime(), once).
func crime(m: Dictionary):
	var si: int = g.db.system_of(int(m.wi))
	var was: int = g.law.wanted(si)
	var lvl: int = mini(g.law.MAX_WANTED, maxi(2, was + 1))
	g.law.set_wanted(si, lvl)
	g.reputation.on_crime("trespass", si, "police", maxi(1, lvl - was))
	shut_out(si)

func shut_out(si: int):
	var k := str(si)
	var s := st()
	if now() - float(s.last.get(k, -CALM)) >= CALM:
		s.times[k] = 0
	s.times[k] = int(s.times.get(k, 0)) + 1
	s.last[k] = now()
	s.shut[k] = now() + minf(SHUT_MAX, SHUT * int(s.times[k]))

## You are on your way out of the deck (store_deck.gd leave()).
func left(sc):
	var m: Dictionary = sc.mission
	var si: int = g.db.system_of(int(m.wi))
	var n := 0
	for k in m.get("had", {}):
		var took := int(m.had[k]) - int(m.stash.get(k, 0))
		n += maxi(0, took)
		if str(k).begins_with("goods:") and took > 0:
			g.market.rob(si, str(k).substr(6), took)
	m.had = m.stash.duplicate()
	if n > 0 or sc.alarm:
		st().locks[str(si)] = now() + LOCKS
	if n > 0:
		st().done = int(st().done) + 1
		if not sc.alarm:
			st().quiet = int(st().quiet) + 1
	if bool(m.get("own", false)):
		sc.objective.done = false
		g.ground.st().active = {}
		if n > 0:
			g.notify("%d units, and %s" % [n, "nobody knows it was you" if not sc.alarm else "every patrol in the system knows your ship"], COL if not sc.alarm else Color("#ff8a4a"))
	elif not sc.objective.done and (sc.alarm or n > 0):
		g.ground.fail("not enough of it got out")

## Text for a dock that won't have you ("" when it will).
func refusal(si: int) -> String:
	var t := _left("shut", si)
	return "" if t <= 0.0 else "Docking refused: you robbed their store. %s to go, or pay ₢%s damages" % [_mins(t), _money(damages(si))]

func damages(si: int) -> float:
	return DAMAGES * float(maxi(1, int(st().times.get(str(si), 1)))) * (1.0 + 0.5 * float(g.ground.top_tier() - 1))

func can_pay(si: int) -> bool:
	return float(g.S.credits) >= damages(si)

func settle(si: int) -> bool:
	var c := damages(si)
	if _left("shut", si) <= 0.0 or float(g.S.credits) < c:
		return false
	g.S.credits = float(g.S.credits) - c
	st().shut.erase(str(si))
	g.audio.play("contract", Vector2.ZERO)
	g.notify("Damages paid: ₢%s. You may dock again" % _money(c), Color("#8fe07a"))
	return true

static func _mins(s: float) -> String:
	return "%d min" % ceili(s / 60.0) if s >= 60.0 else "%d s" % ceili(s)

static func _money(c: float) -> String:
	var s := str(int(c))
	return s if s.length() < 4 else s.left(-3) + "," + s.right(3)

# ------------------------------------------------------------------- draw

func draw_voxel(v, wi: int):
	if not here(wi):
		return
	for way in ["hatch", "lock"]:
		var q := port(wi, way)
		if not g.drawer.visible(q.p, 200.0) or g.drawer.behind(q.p):
			continue
		v.put("vx_sto_out_" + way, q.p, float(q.a), 1.0, Color(float(g.exchange.SLOT) / 255.0, 0, 0, 1), 6.0)
		v.add_light(q.p, 24.0, 90.0, Color(1.0, 0.75, 0.4), 0.7)
