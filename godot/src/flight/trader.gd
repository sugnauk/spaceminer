extends RefCounted
## A trader parked by a station for a few minutes (g.travel_events.trader).
## Nothing about it is rolled at you: who is where follows the clock (at()),
## the ship is on the radar with the time it has left, and it talks only when
## you pull up alongside. Then the comms card (ui/event_prompt.gd) shows what it
## has, one thing at a time: buy, or see the next. Goods under the station's
## price, a service on the spot, a stim or grenade, or a sealed crate. Never
## guns or armour: the rare ones are only won (onfoot/bosses.gd).
##
## Bought deals are remembered for the visit (travel_events store "trader").

var g
var te

const SLOT := 900.0              # a new round of traders every quarter of an hour of play
const STAY := 480.0              # and they stay this long into it
const ODDS := {"core": 0.5, "frontier": 0.4, "outer": 0.25}   # that a system has one
const OUT := Vector2(1900.0, 2600.0)   # how far from the station they park
const USE_R := 170.0
const SLOW := 150.0
const COL := Color("#8fe0b8")
const NEXT_T := 7.0              # a pad has no key to page with: the list turns by itself
const MODELS := ["vx_ship_packhorse", "vx_ship_tender"]
const NAMES := ["Odds and Ends", "The Kettle", "Aunt Pilar's", "Fair Enough", "Two for One", "The Loose Change", "Sundries", "Open Late"]
const HELLO := ["Kettle's on. Have a look, no hurry. Well, some hurry.", "Pull up, pull up! Everything must go before I do.", "Fell off the back of a hauler, all of it. Mostly legally."]
const GOODS := ["parts", "meds", "food", "electronics", "alloys"]
const CHEAP := 0.6               # of a good's base price
const SERVICE := 0.75            # of the station's repair price
const TANK := 120.0              # for filling the tank, times the going rate
const BOOST := 0.8
const CRATE_MIN := 1.2           # payscale minutes for a sealed crate
const CRATE_BP := 0.35           # chance of a blueprint in it

var now := {}                    # parked here: {key, wi, p, name, until, deals, s (the ship)}
var page := 0
var page_t := 0.0
var greeted := ""

func _init(game, events):
	g = game
	te = events

## Who is parked where in system si right now: {key, wi, p, name, until} or {}.
func at(si: int) -> Dictionary:
	var t := float(g.S.get("play_time", 0.0))
	var slot := int(t / SLOT)
	if fmod(t, SLOT) > STAY or slot < 1:
		return {}
	var r := RandomNumberGenerator.new()
	r.seed = hash([si, slot, "trader"])
	var worlds: Array = range(g.db.planets.size()).filter(func(wi): return g.db.system_of(wi) == si and g.universe.has_station(wi))
	if worlds.is_empty():
		return {}
	var wi: int = worlds[r.randi() % worlds.size()]
	if r.randf() >= float(ODDS.get(te._danger(wi), 0.3)):
		return {}
	# on the station's side of the planet, clear of its lane
	var c: Vector2 = g.traffic.station_c(wi)
	var rg: Dictionary = g.rocks.ring(wi)
	var away: float = (c - (rg.c as Vector2)).angle()
	var p := c + Vector2.from_angle(away + (0.8 if r.randf() < 0.5 else -0.8)) * r.randf_range(OUT.x, OUT.y)
	var deals: Array = []
	var gk := GOODS.filter(func(k): return g.merchant.GOODS.has(k))
	var k: String = gk[r.randi() % gk.size()]
	deals.append({"kind": "goods", "k": k, "n": r.randi_range(6, 14)})
	deals.append({"kind": "service"})
	var bk: Array = g.boosts.STIMS + g.boosts.SUPPLIES
	deals.append({"kind": "boost", "k": bk[r.randi() % bk.size()]})
	deals.append({"kind": "crate", "bp": r.randf() < CRATE_BP})
	return {"key": "%d:%d" % [si, slot], "wi": wi, "p": p.round(), "name": NAMES[r.randi() % NAMES.size()], "until": (slot * SLOT) + STAY,
		"model": MODELS[r.randi() % MODELS.size()], "deals": deals}

func left() -> float:
	return maxf(0.0, float(now.until) - float(g.S.play_time)) if not now.is_empty() else 0.0

func step(dt: float):
	var wi := int(g.S.current)
	if not now.is_empty() and (int(now.wi) != wi or not (g.S.worlds[wi].warships as Array).has(now.s)):
		_gone()
	if now.is_empty():
		if te.docked() or g.guided.active():
			return
		var a := at(g.db.system_of(wi))
		if a.is_empty() or int(a.wi) != wi or float(a.until) - float(g.S.play_time) < 30.0:
			return
		park(a)
		return
	if left() <= 0.0 and not near():
		te.amb.send_off(now.s, 5.0, wi)
		now = {}
		return
	if near():
		if greeted != str(now.key):
			greeted = str(now.key)
			page = 0
			g.comms.say(str(now.name), "PARKED TRADER", HELLO[hash(now.key) % HELLO.size()], COL)
		page_t += dt
	else:
		page_t = 0.0

func park(a: Dictionary):
	now = a
	var o: Dictionary = g.combat.spawn(int(a.wi), "concord", "corvette", a.p)
	o.scripted = true
	o.pact = true
	o.tev = true
	o.model = str(a.model)
	o.call = "\"%s\"" % str(a.name)
	o.a = 0.6
	now.s = o

func _gone():
	if not now.is_empty():
		(g.S.worlds[int(now.wi)].warships as Array).erase(now.s)
	now = {}

func clear():
	now = {}
	greeted = ""

## Alongside, slow, and nobody shooting.
func near() -> bool:
	return not now.is_empty() and int(now.wi) == int(g.S.current) and (g.S.player as Vector2).distance_to(now.p) < USE_R \
		and (g.S.velocity as Vector2).length() < SLOW and not g.pilot.engaged()

# --------------------------------------------------------------------- deals

func _sold() -> Array:
	var s: Dictionary = te.st()
	if str(s.get("trader", {}).get("key", "")) != str(now.key):
		s.trader = {"key": str(now.key), "sold": []}
	return s.trader.sold

## What is still for sale: indices into the deals.
func open() -> Array:
	return range((now.deals as Array).size()).filter(func(i): return not _sold().has(i) and not (str(now.deals[i].kind) == "service" and not _worn()))

func _worn() -> bool:
	return g.pilot.repair_cost() > 0.0 or g.fuel.frac() < 0.9

func price(d: Dictionary) -> float:
	match str(d.kind):
		"goods":
			return roundf(float(g.merchant.GOODS[d.k].price) * CHEAP * int(d.n))
		"service":
			return roundf(g.pilot.repair_cost() * SERVICE + TANK * g.pay.cost_mult() * (1.0 - g.fuel.frac()))
		"boost":
			return roundf(float(g.boosts.ITEMS[d.k].price) * BOOST)
	return g.pay.tidy(g.pay.job_pay(g.pay.flying_rank(), CRATE_MIN))

func text(d: Dictionary) -> String:
	match str(d.kind):
		"goods":
			return "%d %s, %d%% under the going rate." % [int(d.n), g.merchant.goods_name(d.k), roundi((1.0 - CHEAP) * 100.0)]
		"service":
			return "Hull patched and tank filled, right here."
		"boost":
			return "%s. %s" % [str(g.boosts.ITEMS[d.k].name), g.boosts.text(d.k)]
	return "A sealed crate off a wreck. No looking first: a ship component for certain, and sometimes a blueprint."

## Why you can't take it ("" = you can).
func lock(d: Dictionary) -> String:
	if float(g.S.credits) < price(d):
		return "You can't afford it."
	if str(d.kind) == "goods" and g.hold.open_room("goods:" + str(d.k)) < int(d.n):
		return "Your hold has no room for it."
	if str(d.kind) == "boost" and g.boosts.room(d.k) <= 0:
		return "You carry all of those you can."
	return ""

func _cur() -> int:
	var l := open()
	return -1 if l.is_empty() else int(l[posmod(page, l.size())])

## The comms card while you are alongside ({} otherwise).
func prompt() -> Dictionary:
	if not near():
		return {}
	var l := open()
	var secs := int(left())
	var out := {"src": "trader", "title": str(now.name).to_upper(), "col": COL, "left": -1.0, "yes": "", "no": "",
		"body": "All out! Safe flying." if l.is_empty() else ""}
	if l.is_empty():
		return out
	if g.controls.shown_device() == "pad" and page_t > NEXT_T:
		page_t = 0.0
		page += 1
	var d: Dictionary = now.deals[_cur()]
	var why := lock(d)
	out.title = "%s  ·  %d of %d" % [str(now.name).to_upper(), posmod(page, l.size()) + 1, l.size()]
	out.left = 1.0
	out.yes = "Buy  %s CR" % g.fmt(price(d))
	out.no = "Next"
	out.body = "%s%s  Leaving in %d:%02d." % [text(d), " " + why if why != "" else "", secs / 60, secs % 60]
	return out

func answer(yes: bool) -> bool:
	var i := _cur()
	if not near() or i < 0:
		return false
	page_t = 0.0
	if not yes:
		page += 1
		return true
	var d: Dictionary = now.deals[i]
	var why := lock(d)
	if why != "":
		g.notify(why, Color("#ff8a4a"))
		return false
	var p := price(d)
	g.S.credits = float(g.S.credits) - p
	_sold().append(i)
	match str(d.kind):
		"goods":
			g.hold.load_units("goods:" + str(d.k), int(d.n))
			var m: Dictionary = g.merchant.st()
			m.paid[d.k] = float(m.paid.get(d.k, 0.0)) + p
			g.notify("Loaded %d %s: -%s CR" % [int(d.n), g.merchant.goods_name(d.k), g.fmt(p)], COL)
		"service":
			g.pilot.repair_now()
			g.S.fuel = g.fuel.cap()
			g.notify("Patched and fuelled: -%s CR" % g.fmt(p), COL)
		"boost":
			g.boosts.add(d.k, 1)
			g.notify("%s aboard: -%s CR" % [str(g.boosts.ITEMS[d.k].name), g.fmt(p)], COL)
		"crate":
			var got: String = g.salvage.add_component()
			g.notify("In the crate: %s" % got, COL)
			if bool(d.bp):
				g.salvage.grant_bp()
	return true

func draw(dr, lw: float):
	if now.is_empty() or int(now.wi) != int(g.S.current):
		return
	var secs := int(left())
	dr.ci.draw_arc(now.p, USE_R, 0, TAU, 40, Color(COL, 0.22), lw)
	dr.label((now.p as Vector2) + Vector2(0, -58), "%s  ·  TRADER  %d:%02d" % [str(now.name).to_upper(), secs / 60, secs % 60], COL, 9)
