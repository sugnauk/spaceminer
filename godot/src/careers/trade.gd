extends RefCounted
## Trade routes (factions stage 4).
##
## Freighters run between one of your stations and a faction port (one of
## their outposts on a planet you have charted). Each trip they carry goods
## out of your stock, sell them at the faction's price, and bring back goods
## only that faction sells (Rustbanner contraband, Concord relic shards), which
## feed foreign technology reverse-engineering. Nothing is created: the stock that leaves
## is exactly what is sold or stolen.
##
##  * Prices: what the faction wants pays best (the Clans want common raw ore,
##    the Concord refined goods). Standing raises prices; open trade removes
##    the tariff. Selling here does not saturate your home market.
##  * Trips: a port on the same planet is a short hop; other planets and
##    systems take longer. Each trip raises standing a little, and a share of
##    the value strengthens the partner's own economy.
##  * Raids: a route into or across Vharr space, or to a Clan port while the
##    Clans are hostile, can be raided. Risk grows with how much territory you
##    hold, so a new operation is left alone. Mercenaries, a Vharr truce, an
##    alliance, Concord shields and an escort fleet all cut it. A raid steals
##    one freighter's cargo (never credits) and puts that freighter in repair;
##    freighters are never destroyed.
##  * v0.47, income from play: an unescorted trip's sale is held in your
##    station account at the route's home planet (accounts.gd) and paid when
##    you dock there. After HOLD_TRIPS unclaimed trips the freighters wait at
##    port. Escort a convoy yourself (a merc escort contract on your own
##    freighter, merc.gd) and the trip can't be raided, pays CONVOY_BONUS
##    more, straight to you on arrival, and earns double standing.
##  * Offline: routes stand still. Nothing ships or sells while you are away.
##
## State: S.trade {freighters, bought, next, routes: [...]}, created on first
## use. Freighters are built from credits plus refined iron and copper wire.

const CAP := 40                 # units one freighter carries per trip
const MAX_PER_ROUTE := 6
const MAX_ROUTES := 6
const TARIFF := 0.12
const REPAIR := 180.0
const MERC_SHARE := 0.06        # of a trip's sale value
const HOLD_TRIPS := 3           # unclaimed trips before the freighters wait at port
const CONVOY_BONUS := 0.3       # escorted trips pay this much more
const JUMP := Vector2(260, 900) # where freighters leave the system, below the station
const FREIGHTER_MATS := {"32": 10, "34": 6}

var g
var hold := false               # dev renders: freeze the route clocks

func _init(game):
	g = game

func st() -> Dictionary:
	if not g.S.has("trade"):
		g.S.trade = {"freighters": 0, "bought": 0, "next": 1, "routes": []}
	return g.S.trade

func routes() -> Array:
	return st().routes

func route(id: int) -> Dictionary:
	for r in routes():
		if int(r.id) == id:
			return r
	return {}

# ------------------------------------------------------------ freighters

func freighter_cost() -> float:
	return float(g.price(2500.0, 1.18, int(st().bought)))

func freighter_lock() -> String:
	if float(g.S.credits) < freighter_cost():
		return "Not enough credits"
	for k in FREIGHTER_MATS:
		if int(g.S.stock[int(k)]) < int(FREIGHTER_MATS[k]):
			return "Needs " + g.db.mats_text(FREIGHTER_MATS)
	return ""

func buy_freighter() -> bool:
	if freighter_lock() != "":
		return false
	if not g.industry.pay(freighter_cost(), FREIGHTER_MATS):
		return false
	st().freighters = int(st().freighters) + 1
	st().bought = int(st().bought) + 1
	g.audio.play("build", Vector2.ZERO)
	return true

func assigned() -> int:
	var n := 0
	for r in routes():
		n += int(r.freighters)
	return n

func idle() -> int:
	return int(st().freighters) - assigned()

# ----------------------------------------------------------------- ports

## Faction ports on planets you can reach: one per faction per planet.
func ports() -> Array:
	var out: Array = []
	for wi in range(mini(int(g.S.unlocked), g.S.worlds.size())):
		if g.S.worlds[wi].get("stub", false) or not g.progress.planet_open(wi):
			continue
		var seen := {}
		var secs: Array = g.claims.sectors(wi)
		for k in range(secs.size()):
			var o := str(secs[k].owner)
			if g.factions.is_ai(o) and o != "vharr" and not seen.has(o):
				seen[o] = true
				out.append({"wi": wi, "k": k, "fac": o})
	return out

func port_name(wi: int, k: int) -> String:
	return "%s port, %s sector %d" % [g.factions.def(g.claims.owner(wi, k)).short, g.db.planets[wi].name, k + 1]

func open_lock(from: int, wi: int, k: int) -> String:
	if routes().size() >= MAX_ROUTES:
		return "Route limit (%d)" % MAX_ROUTES
	var fac: String = g.claims.owner(wi, k)
	if not g.factions.is_ai(fac) or fac == "vharr":
		return "Not a trading port"
	if g.factions.standing(fac) < -50.0:
		return "They will not trade while hostile"
	for r in routes():
		if int(r.from) == from and int(r.to) == wi and str(r.fac) == fac:
			return "Route already open"
	if idle() < 1:
		return "Build a freighter first"
	return ""

func open_route(from: int, wi: int, k: int) -> Dictionary:
	if open_lock(from, wi, k) != "":
		return {}
	var r := {"id": int(st().next), "from": from, "to": wi, "sec": k, "fac": g.claims.owner(wi, k), "freighters": 1,
		"export": -1, "mercs": false, "t": 0.0, "trips": 0, "earned": 0.0, "goods": 0, "stolen": 0, "raids": 0,
		"down": 0, "repair": 0.0, "acc": 0.0, "last": ""}
	st().next = int(st().next) + 1
	routes().append(r)
	g.notify("Trade route opened: %s to the %s" % [g.db.planets[from].name, port_name(wi, k)], g.factions.color(str(r.fac)))
	return r

func close_route(id: int):
	var r := route(id)
	if not r.is_empty():
		routes().erase(r)

func set_freighters(id: int, n: int) -> bool:
	var r := route(id)
	if r.is_empty():
		return false
	n = clampi(n, 1, MAX_PER_ROUTE)
	if n - int(r.freighters) > idle():
		return false
	r.freighters = n
	r.down = mini(int(r.down), n)
	return true

# ---------------------------------------------------------------- prices

## How much a faction wants a resource (multiplier on its base value).
func want(fac: String, i: int) -> float:
	var raw := i < 32
	var rar: int = g.db.rarity(i)
	match fac:
		"rust":
			return 1.25 if raw and rar <= 1 else (1.0 if raw else 0.85)
		"concord":
			return 1.4 if not raw else (1.1 if rar >= 2 else 0.75)
	return 0.0

func tariff(fac: String) -> float:
	return 0.0 if g.diplomacy.has_treaty(fac, "trade") else TARIFF

func unit_price(fac: String, i: int) -> float:
	var s: float = g.factions.standing(fac)
	return float(g.db.res(i).value) * want(fac, i) * (1.0 + s / 250.0) * (1.0 - tariff(fac))

## Resources a route may take from stock, best paying first. "keep" stock and
## anything your own industry consumes stay at home.
func export_list(r: Dictionary) -> Array:
	var out: Array = []
	if int(r.export) >= 0:
		return [int(r.export)]
	for i in range(g.db.res_count):
		if int(g.S.stock[i]) <= 0 or str(g.S.policy[i]) == "keep" or g.industry.needed.has(i):
			continue
		out.append(i)
	var fac := str(r.fac)
	# what they want most first (the premium over base value), then the dearest
	out.sort_custom(func(a, b):
		var wa := want(fac, a)
		var wb := want(fac, b)
		return wa > wb if wa != wb else float(g.db.res(a).value) > float(g.db.res(b).value))
	return out

# ------------------------------------------------------------------ trips

func hops(from: int, to: int) -> int:
	return absi(g.db.system_of(from) - g.db.system_of(to))

func trip_time(r: Dictionary) -> float:
	var from := int(r.from)
	var to := int(r.to)
	if from == to:
		return 60.0
	var h := hops(from, to)
	return 150.0 + 120.0 * h

## Systems a route passes through: the jump route between its ends on the
## atlas (galaxy.gd route()), or just the two ends when no route is charted.
func systems_on(r: Dictionary) -> Array:
	var a: int = g.db.system_of(int(r.from))
	var b: int = g.db.system_of(int(r.to))
	var path: Array = g.galaxy.route(a, b, false) if g.get("galaxy") != null else []
	if path.is_empty():
		return [a] if a == b else [a, b]
	return path

## The Vharr live in a system they hold (their eastern territory) or where
## their broods hold ring sectors (Eidolon Rift); a lane away they still hunt.
func vharr_in(si: int) -> bool:
	if g.galaxy.owner(si) == "vharr":
		return true
	if si < g.factions.HOLDINGS.size():
		for h in g.factions.HOLDINGS[si]:
			if str(h[0]) == "vharr":
				return true
	return false

func vharr_presence(si: int) -> float:
	if vharr_in(si):
		return 0.22
	for n in g.db.systems[si].get("lanes", []):
		if vharr_in(int(n)):
			return 0.06
	return 0.01

## Threats grow with your territory, so early play stays safe.
func escalation() -> float:
	# v0.77: your stations stand in for the sectors you used to claim
	var n: int = g.colonies.count(1) * 3 if g.get("colonies") != null else 0
	return clampf(0.25 + n / 12.0, 0.25, 1.0)

## Chance that one trip is raided, and by whom: {risk, by, parts}.
func risk(r: Dictionary) -> Dictionary:
	var vh := 0.0
	for si in systems_on(r):
		vh = maxf(vh, vharr_presence(si))
	var cb = g.get("combat")
	if cb != null and cb.has_method("threat"):
		# the combat module names who is actively raiding each planet
		if "vharr" in cb.threat(int(r.from)) or "vharr" in cb.threat(int(r.to)):
			vh = maxf(vh, 0.15)
	if not g.diplomacy.raids_allowed("vharr", int(r.to)):
		vh = 0.0
	var rs := 0.0
	if g.factions.standing("rust") < -15.0 and g.diplomacy.raids_allowed("rust", int(r.to)):
		rs = 0.12 if str(r.fac) == "rust" or g.db.system_of(int(r.to)) == 1 else 0.04
	var p := (1.0 - (1.0 - vh) * (1.0 - rs)) * escalation()
	var why: Array = []
	if bool(r.mercs) and merc_ok():
		p *= 0.35
		why.append("mercenaries")
	if g.diplomacy.has_treaty("concord", "alliance"):
		p *= 0.5
		why.append("Concord escorts")
	p *= maxf(0.0, 1.0 + g.ftech.mod("route_risk"))
	if int(r.get("escort", -1)) >= 0 and cb != null and cb.has_method("fleet_power"):
		var pw := float(cb.fleet_power(int(r.escort)))
		if pw > 0.0:
			p /= 1.0 + pw / 50.0
			why.append("escort fleet")
	return {"risk": clampf(p, 0.0, 0.6), "by": "vharr" if vh >= rs else "rust", "why": why}

func merc_ok() -> bool:
	return g.factions.standing("rust") >= 0.0 or g.ftech.owned("rust_mercs")

func merc_share() -> float:
	return MERC_SHARE * (1.0 - g.ftech.mod("merc_discount"))

func active_freighters(r: Dictionary) -> int:
	return maxi(0, int(r.freighters) - int(r.down))

## Load the active freighters from stock: returns {i: n} and its sale value.
func load_cargo(r: Dictionary) -> Array:
	var room := active_freighters(r) * CAP
	var cargo := {}
	var value := 0.0
	for i in export_list(r):
		if room <= 0:
			break
		var n := mini(int(g.S.stock[i]), room)
		if n <= 0:
			continue
		cargo[i] = n
		room -= n
		value += n * unit_price(str(r.fac), i)
	return [cargo, value]

## One completed round trip. convoy = you escorted it: no raid, CONVOY_BONUS
## more, paid at once. Otherwise the sale waits in the station account at
## the route's home planet. Returns a summary for reports and tests.
func trip(r: Dictionary, convoy := false) -> Dictionary:
	var fac := str(r.fac)
	var out := {"sold": 0, "credits": 0.0, "goods": 0, "stolen": 0, "raided": false}
	var lv: Array = load_cargo(r)
	var cargo: Dictionary = lv[0]
	var value: float = lv[1]
	var units := 0
	for i in cargo:
		units += int(cargo[i])
	if units <= 0:
		r.last = "Nothing to export"
		return out
	var rk := risk(r)
	var lost_frac := 0.0
	if convoy:
		pass
	elif randf() < float(rk.risk):
		lost_frac = 1.0 / maxf(1.0, float(active_freighters(r)))
		out.raided = true
	# take the cargo out of stock; part of it may be stolen on the way
	var stolen := 0
	var stolen_value := 0.0
	for i in cargo:
		var n := int(cargo[i])
		g.S.stock[i] = int(g.S.stock[i]) - n
		var s := int(floor(n * lost_frac + 0.5)) if out.raided else 0
		s = mini(s, n)
		stolen += s
		stolen_value += s * float(g.db.res(i).value)
		var sold := n - s
		out.sold = int(out.sold) + sold
		out.credits = float(out.credits) + sold * unit_price(fac, i)
	out.stolen = stolen
	var credits: float = out.credits
	if bool(r.mercs) and merc_ok():
		var fee := credits * merc_share()
		credits -= fee
		var me: Dictionary = g.factions.econ("rust")
		me.credits = float(me.credits) + fee
	if convoy:
		credits *= 1.0 + CONVOY_BONUS
		g.earn(credits)
	else:
		# held at your station until you dock there; the route caps itself
		g.accounts.deposit(int(r.from), "trade", credits, 0.0, 1e12)
		r.unclaimed = int(r.get("unclaimed", 0)) + 1
	out.credits = credits
	out.convoy = convoy
	# the partner's economy grows with the trade; raiders keep what they took
	var e: Dictionary = g.factions.econ(fac)
	e.credits = float(e.credits) + float(out.sold) * 0.2 * value / maxf(1.0, float(units))
	if stolen > 0:
		var re: Dictionary = g.factions.econ(str(rk.by))
		re.credits = float(re.credits) + stolen_value
	# goods only this faction sells
	r.acc = float(r.acc) + active_freighters(r) * (1.0 + maxf(0.0, g.factions.standing(fac)) / 100.0) * (1.0 - lost_frac)
	var got := int(floor(float(r.acc)))
	r.acc = float(r.acc) - got
	g.ftech.add_goods(fac, got)
	out.goods = got
	r.trips = int(r.trips) + 1
	r.earned = float(r.earned) + credits
	if g.get("goals") != null:
		g.goals.on_trade_trip(credits)
	r.goods = int(r.goods) + got
	r.stolen = int(r.stolen) + stolen
	g.factions.change(fac, 0.6 if convoy else 0.3, "")
	if out.raided:
		r.raids = int(r.raids) + 1
		r.down = mini(int(r.freighters), int(r.down) + 1)
		r.repair = REPAIR / (1.0 + g.ftech.mod("freighter_repair"))
		var by: String = g.factions.def(str(rk.by)).name
		var msg := "%s raided a freighter on the %s run and stole %d units" % [by, g.db.planets[int(r.to)].name, stolen]
		var cb2 = g.get("combat")
		if cb2 != null and cb2.has_method("alert"):
			cb2.alert(msg, g.factions.color(str(rk.by)))
		else:
			g.notify(msg, Color("#ff4a3a"))
		g.audio.play("explode", Vector2.ZERO)
		# v0.47: the port that lost the load runs short
		if g.get("merchant") != null and g.universe.has_station(int(r.to)):
			g.merchant.raid_shortage(g.db.system_of(int(r.to)))
	r.last = "%s %d for %s CR, +%d %s%s" % ["Convoy sold" if convoy else "Sold", int(out.sold), g.fmt(credits), got, g.ftech.GOODS[fac].name, ", %d stolen" % stolen if stolen > 0 else ""]
	return out

## Freighters wait at port once this many trips are unclaimed.
func waiting(r: Dictionary) -> bool:
	return int(r.get("unclaimed", 0)) >= HOLD_TRIPS

## Docking at a planet's station claims every route that sells from it.
func on_collected(wi: int):
	for r in routes():
		if int(r.from) == wi:
			r.unclaimed = 0

# ---------------------------------------------------------------- convoys

## Why you can't escort this route's next convoy right now ("" = you can).
func convoy_lock(r: Dictionary) -> String:
	if int(g.S.current) != int(r.from):
		return "Fly to %s to escort its convoys" % g.db.planets[int(r.from)].name
	if active_freighters(r) <= 0:
		return "Every freighter is in repair"
	if convoy_active(r):
		return "A convoy is already under way"
	if float(load_cargo(r)[1]) <= 0.0:
		return "Nothing in stock to export"
	return ""

func convoy_active(r: Dictionary) -> bool:
	if g.get("merc") == null:
		return false
	for j in g.merc.st().jobs:
		if int(j.get("route", -1)) == int(r.id):
			return true
	return false

## The value of the next convoy, with the escort bonus.
func convoy_value(r: Dictionary) -> float:
	var v: float = float(load_cargo(r)[1])
	if bool(r.mercs) and merc_ok():
		v *= 1.0 - merc_share()
	return v * (1.0 + CONVOY_BONUS)

## Where an escorted convoy leaves your space: the port's sector for a
## route inside this planet's ring, the jump point for any other.
func convoy_dest(r: Dictionary) -> Vector2:
	if int(r.from) == int(r.to):
		return lane_point(int(r.to), int(r.sec), 0.92, 0.0)
	return JUMP

## Start escorting the route's next convoy (a merc escort contract on your
## own freighter). The route's clock waits until it arrives or is lost.
func start_convoy(id: int) -> bool:
	var r := route(id)
	if r.is_empty() or convoy_lock(r) != "":
		return false
	return g.merc.start_convoy(r)

## The escorted freighter arrived (ok) or was destroyed.
func convoy_done(id: int, ok: bool) -> Dictionary:
	var r := route(id)
	if r.is_empty():
		return {}
	r.t = 0.0
	if not ok:
		# the cargo never left the hold; the freighter goes in for repair
		r.down = mini(int(r.freighters), int(r.down) + 1)
		r.repair = REPAIR / (1.0 + g.ftech.mod("freighter_repair"))
		r.last = "Convoy lost, the freighter is in repair"
		return {}
	return trip(r, true)

func step(dt: float):
	if hold:
		return
	for r in routes():
		if int(r.down) > 0:
			r.repair = float(r.repair) - dt
			if float(r.repair) <= 0.0:
				r.down = int(r.down) - 1
				r.repair = REPAIR / (1.0 + g.ftech.mod("freighter_repair")) if int(r.down) > 0 else 0.0
		if waiting(r) or convoy_active(r):
			if waiting(r):
				r.last = "Waiting at port: dock at %s to collect" % g.db.planets[int(r.from)].name
			continue
		r.t = float(r.t) + dt
		var tt := trip_time(r)
		if float(r.t) >= tt:
			r.t = float(r.t) - tt
			trip(r)

func income_rate() -> float:
	var n := 0.0
	for r in routes():
		if int(r.trips) > 0 and not waiting(r):
			n += float(r.earned) / float(r.trips) / trip_time(r)
	return n

# ---------------------------------------------------------------- drawing

## Where a route's freighter is, in the world being drawn: [pos, angle, show].
## Within one planet they fly out to the inner edge of the ring and follow it
## round to the port; routes to other planets leave through the jump point
## below the station.
func freighter_pos(r: Dictionary, wi: int, j: int) -> Array:
	var tt := trip_time(r)
	var n := maxi(1, int(r.freighters))
	var ph := fposmod(float(r.t) / tt + float(j) / n * 0.5, 1.0)
	var out := ph < 0.5
	var f := ph / 0.5 if out else (ph - 0.5) / 0.5
	f = f * f * (3.0 - 2.0 * f)
	var lane := 50.0 if out else -50.0
	if int(r.from) == wi and int(r.to) == wi:
		var pa := lane_point(wi, int(r.sec), f if out else 1.0 - f, lane)
		var pb := lane_point(wi, int(r.sec), minf(1.0, f + 0.01) if out else maxf(0.0, 1.0 - f - 0.01), lane)
		return [pa, (pb - pa).angle(), true]
	if int(r.from) != wi and int(r.to) != wi:
		return [Vector2.ZERO, 0.0, false]
	var home: Vector2 = HOME if int(r.from) == wi else g.claims.centre(wi, int(r.sec))
	var a: Vector2 = home if out == (int(r.from) == wi) else JUMP
	var b: Vector2 = JUMP if a == home else home
	var mid: Vector2 = (a + b) * 0.5 + (b - a).orthogonal().normalized() * lane
	var p := a.lerp(mid, f).lerp(mid.lerp(b, f), f)
	var f2 := minf(1.0, f + 0.01)
	var p2 := a.lerp(mid, f2).lerp(mid.lerp(b, f2), f2)
	var gone := (b == JUMP and f > 0.92) or (a == JUMP and f < 0.08)
	return [p, (p2 - p).angle(), not gone]

const HOME := Vector2(0, 40)

## A point on the in-ring lane from the station (u = 0) to a port (u = 1):
## out to just inside the ring's inner edge, round the ring, then in to the
## port in the middle of its sector.
func lane_point(wi: int, k: int, u: float, side: float) -> Vector2:
	var rg: Dictionary = g.rocks.ring(wi)
	var c: Vector2 = rg.c
	var a0 := (HOME - c).angle()
	var a1: float = g.claims.mid_angle(k)
	var da := wrapf(a1 - a0, -PI, PI)
	var r0 := (HOME - c).length()
	var rl := float(rg["in"]) - 90.0 + side * 0.6
	var r1 := float(rg.r)
	var u1 := clampf(u / 0.12, 0.0, 1.0)
	var u3 := clampf((u - 0.9) / 0.1, 0.0, 1.0)
	var u2 := clampf((u - 0.12) / 0.78, 0.0, 1.0)
	var rad := lerpf(r0, rl, u1) if u < 0.12 else (lerpf(rl, r1, u3) if u > 0.9 else rl)
	return c + Vector2.from_angle(a0 + da * u2) * rad

func draw(d, wi: int):
	var ci: CanvasItem = d.ci
	var px := 1.0 / maxf(0.05, float(g.zoom))
	for r in routes():
		if int(r.from) != wi and int(r.to) != wi:
			continue
		var col: Color = g.factions.color(str(r.fac))
		# dashed trade lane
		var n := 120
		for i in range(0, n, 2):
			var p0: Vector2
			var p1: Vector2
			if int(r.from) == wi and int(r.to) == wi:
				p0 = lane_point(wi, int(r.sec), float(i) / n, 0.0)
				p1 = lane_point(wi, int(r.sec), float(i + 1) / n, 0.0)
			else:
				var a: Vector2 = HOME if int(r.from) == wi else g.claims.centre(wi, int(r.sec))
				p0 = a.lerp(JUMP, float(i) / n)
				p1 = a.lerp(JUMP, float(i + 1) / n)
			if d.visible(p0, 20.0) and not d.behind(p0):
				ci.draw_line(p0, p1, Color(col, 0.3), 2.0 * px)
		if g.vworld == null or not g.vworld.layer.has_sprite("vx_unit_freighter"):
			for j in range(active_freighters(r)):
				var fp := freighter_pos(r, wi, j)
				if fp[2] and d.visible(fp[0], 40.0) and not d.behind(fp[0]):
					draw_freighter(ci, fp[0], fp[1], col)

func draw_freighter(ci: CanvasItem, p: Vector2, a: float, col: Color):
	var f := Vector2.from_angle(a)
	var s := f.orthogonal()
	var pts := PackedVector2Array([p + f * 16, p + s * 6 + f * 6, p + s * 6 - f * 14, p - s * 6 - f * 14, p - s * 6 + f * 6])
	ci.draw_colored_polygon(pts, Color("#3a4250"))
	pts.append(pts[0])
	ci.draw_polyline(pts, Color("#ff9a3c"), 1.5)
	ci.draw_rect(Rect2(p - f * 10 - s * 4 - Vector2(2, 2), Vector2(8, 8)), col)
	ci.draw_circle(p - f * 15, 2.5, Color(0.4, 0.7, 1.0))

func draw_voxel(v, wi: int):
	if not v.has_sprite("vx_unit_freighter"):
		return
	for r in routes():
		if int(r.from) != wi and int(r.to) != wi:
			continue
		for j in range(active_freighters(r)):
			var fp := freighter_pos(r, wi, j)
			if not fp[2] or not g.drawer.visible(fp[0], 80.0) or g.drawer.behind(fp[0]):
				continue
			v.put("vx_unit_freighter", fp[0], fp[1])
			for e in v.anchor("vx_unit_freighter", "engine", fp[0], fp[1]):
				v.add_light(e - Vector2.from_angle(float(fp[1])) * 6.0, 5.0, 40.0, Color(0.35, 0.65, 1.0), 0.9)
			v.add_light(fp[0], 10.0, 26.0, g.factions.def(str(r.fac)).glow, 0.35)

# ------------------------------------------------------------- shop items

## Shared purchase entry points for physical shops (station interiors) and
## the remote windows alike. An item is {kind, key}; a vendor is "you" (your
## own outfitter) or a faction key. Kinds handled here:
##   "ftech": a foreign technology, sold only by its own faction's vendor;
##   "freighter": a trade freighter, sold at your own hubs.
## Other kinds return "" / -1 / false so the caller can fall back.
func item_price(item: Dictionary, _wi := -1, vendor := "") -> float:
	match str(item.get("kind", "")):
		"ftech":
			return g.ftech.price(str(item.key)) if g.ftech.by_key.has(str(item.key)) else -1.0
		"freighter":
			return freighter_cost()
	return -1.0

func item_lock(item: Dictionary, _wi := -1, vendor := "") -> String:
	match str(item.get("kind", "")):
		"ftech":
			var d: Dictionary = g.ftech.def(str(item.key))
			if d.is_empty():
				return "Unknown item"
			if vendor != "" and vendor != str(d.fac):
				return "Sold only by the " + str(g.factions.def(str(d.fac)).name)
			return g.ftech.buy_lock(str(item.key))
		"freighter":
			if vendor != "" and vendor != "you":
				return "Built only at your own stations"
			return freighter_lock()
	return "Not sold here"

func item_buy(item: Dictionary, wi := -1, vendor := "") -> bool:
	if item_lock(item, wi, vendor) != "":
		return false
	match str(item.get("kind", "")):
		"ftech":
			return g.ftech.buy(str(item.key))
		"freighter":
			return buy_freighter()
	return false
