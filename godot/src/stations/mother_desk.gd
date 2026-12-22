extends RefCounted
## The counters aboard a mothership or a war base (mother_deck.gd):
##   WarTable  the front, this fleet's own jobs and the war room's contracts
##             (careers/war_jobs.gd), on the contract board
##   Admiral   who commands her, your war rank, and orders that pay more and
##             come more often the higher it is
##   Harbour   quick repair, rearm and refuel of the ship in your berth

const Kiosk := preload("res://src/ui/kiosk.gd")
const Style := preload("res://src/ui/ui_style.gd")

const ORDER_PAY := 0.10         # on an order's pay, for each war rank and one more
const HELLO := {
	"concord": ["Welcome aboard, pilot. The table will show you where we are needed.", "Good to have you on my bridge, %s."],
	"vharr": ["You smell of outside. Stand still, then. Speak.", "The brood knows your scent, %s."],
	"rust": ["Mind the cables! Have a look at the table, there's plenty needs hitting.", "There's the one! Get up here, %s!"]}

## She speaks to you when you come up to the command deck.
static func greet(g, m: Dictionary):
	var fac := str(m.fac)
	var k: String = g.people.admiral_of(fac)
	var r: int = g.wranks.rank(fac)
	g.comms.say(g.people.name_of(k), str(m.name).to_upper(), str(HELLO[fac][0]) if r < 1 else str(HELLO[fac][1]) % g.wranks.name_of(fac), g.factions.color(fac))

## How many orders an admiral has for you at a rank.
static func order_count(r: int) -> int:
	return 1 + r / 2

## The orders she would give you now (conflict jobs of her fleet, not on the
## board or in your log yet).
static func orders(g, fac: String) -> Array:
	var r: int = g.wranks.rank(fac)
	var c: Dictionary = g.S.contracts
	var taken := {}
	for o in c.active:
		if o.get("order", false):
			taken[str(o.get("cbase", ""))] = true
	var out: Array = []
	for cand in g.cjobs.candidates():
		if out.size() >= order_count(r):
			break
		if str(cand.fac) != fac or taken.has(str(cand.get("base", cand.key))):
			continue
		var o: Dictionary = g.cjobs.make(cand)
		if o.is_empty():
			continue
		o["order"] = true
		o.reward.credits = g.pay.tidy(float(o.reward.credits) * (1.0 + ORDER_PAY * (r + 1)))
		out.append(o)
	return out

## Take one: "" or why not.
static func take(g, o: Dictionary) -> String:
	if g.S.contracts.active.size() >= g.jobs.MAX_ACTIVE:
		return "You already have %d space missions" % g.jobs.MAX_ACTIVE
	if g.jobs.locked(o):
		return g.jobs.lock_text(o)
	# the same work may be on the board: this order replaces it
	for q in g.S.contracts.offers.duplicate():
		if o.has("cbase") and str(q.get("cbase", "")) == str(o.cbase):
			g.S.contracts.offers.erase(q)
	g.S.contracts.offers.append(o)
	return "" if g.economy.accept(int(o.id)) else "Not now"

# ------------------------------------------------------------------- panels

class WarTable extends "res://src/stations/contract_board.gd".Board:
	const Desk := preload("res://src/stations/mother_desk.gd")
	var fac := ""
	var war: Array = []

	func _init(game, r):
		fac = r.fac
		super(game, r)

	func accent() -> Color:
		return g.factions.color(fac)

	func icon_name() -> String:
		return "jobs"

	func kiosk_tabs() -> Array:
		return [["board", "THE FLEET'S WORK"], ["war", "WAR ROOM"], ["active", "ACTIVE"], ["front", "THE FRONT"]]

	func jobs() -> Array:
		return super().filter(func(e): return str(e.get("fac", "")) == fac)

	func war_room():
		clear()
		heading("WAR ROOM", str(room.info.name))
		box.add_child(para("Work you won't find on any board. It pays %d%% more and it is harder than it sounds." % roundi((g.wjobs.PAY - 1.0) * 100.0), Style.DIM))
		if war.is_empty():
			war = g.wjobs.offers(fac)
		if war.is_empty():
			box.add_child(para("Nothing just now. Come back when the last job has settled.", Style.DIM))
		for o in war:
			var lock: String = g.jobs.lock_text(o)
			box.add_child(section(str(o.cname).to_upper()))
			box.add_child(para(str(o.text) + ".", Style.WHITE))
			box.add_child(para(str(o.why), Style.DIM))
			var bits: Array = [g.influence.sway_text(o, str(o.foe)), g.jobs.odds_text(o)].filter(func(x): return x != "")
			if not bits.is_empty():
				box.add_child(para(" · ".join(bits), Style.DIM))
			action("Take it: %s" % g.ui.job_reward_text(o, true), func():
				var why: String = Desk.take(g, o)
				if why != "":
					g.notify(why, Style.BAD)
					return
				g.audio.play("collect", Vector2.ZERO)
				war.erase(o)
				rebuild(), lock != "", lock, lock == "")

	func rebuild():
		if tab == "war":
			war_room()
			return
		if tab != "front":
			super()
			heading("WAR TABLE", str(room.info.name))
			return
		clear()
		heading("WAR TABLE", str(room.info.name))
		var fights: Array = g.gsim.gs().contested.keys()
		box.add_child(section("SYSTEMS UNDER ATTACK"))
		var n := 0
		for k in fights:
			var c: Dictionary = g.gsim.gs().contested[k]
			var mine: bool = str(c.att) == fac or str(c.def) == fac
			box.add_child(para("%s: the %s attack the %s." % [g.conflicts.sname(int(k)), g.conflicts.who(str(c.att)), g.conflicts.who(str(c.def))], Style.WHITE if mine else Style.DIM))
			n += 1
		if n == 0:
			box.add_child(para("No fleet is on the move. It is quiet out there, for now.", Style.DIM))
		box.add_child(section("WHERE THE GREAT SHIPS ARE"))
		for m in g.mothers.all():
			if g.wjobs.hidden(str(m.id)):
				box.add_child(para("%s, %s: nobody knows. You are looking for her." % [m.name, m.sub], Style.DIM))
				continue
			box.add_child(para("%s, %s: %s" % [m.name, m.sub, g.conflicts.sname(int(m.si))], g.factions.color(str(m.fac)).lightened(0.3)))
		for id in g.mothers.st().lost:
			var f := str(id).get_slice(":", 1)
			box.add_child(para("%s: destroyed. The %s have built %d%% of %s" % [g.mothers.SUBS[id], g.conflicts.who(f), int(g.mothers.built(id) * 100.0), "the next, " + g.mothers.name_of(id) if str(id).begins_with("ship") else "it again"], Style.DIM))
		box.add_child(section("STANDING OF THE FLEETS"))
		for a in g.mothers.FLEETS:
			if a != fac and g.get("diplomacy") != null:
				box.add_child(para("With the %s: %s" % [g.conflicts.who(a), g.diplomacy.rel_name(g.diplomacy.rel_state(fac, a))], Style.TEXT))

class Admiral extends "res://src/stations/char_panels.gd".Base:
	const Desk := preload("res://src/stations/mother_desk.gd")
	var fac := ""
	var list: Array = []

	func _init(game, r):
		fac = r.fac
		list = Desk.orders(game, fac)
		super(game, r)

	func accent() -> Color:
		return g.factions.color(fac)

	func icon_name() -> String:
		return "jobs"

	func rebuild():
		clear()
		var k: String = g.people.admiral_of(fac)
		heading(str(g.people.name_of(k)).to_upper(), "%s · %s" % [g.people.title_of(k), room.info.name])
		box.add_child(preload("res://src/ui/page_kit.gd").face(k, "admiral", fac, 5))
		box.add_child(para(str(g.people.def(k).get("line", "")), Style.TEXT))
		box.add_child(para(g.people.rapport_text(k) + ".", Style.DIM))
		var r: int = g.wranks.rank(fac)
		box.add_child(Kiosk.caps(g, "YOUR WAR RANK: %s" % str(g.wranks.name_of(fac)).to_upper(), accent().lightened(0.35)))
		if r < g.wranks.TOP:
			box.add_child(para("Next: %s, %d%% of the way. It brings %s." % [g.wranks.name_of(fac, r + 1), int(g.wranks.progress(fac) * 100.0), ", ".join(g.wranks.unlocks(fac, r + 1))], Style.DIM))
		box.add_child(para("Orders from the bridge pay %d%% over the board and count towards your rank. A higher rank gets more of them." % int(roundf(Desk.ORDER_PAY * (r + 1) * 100.0)), Style.DIM))
		box.add_child(Kiosk.caps(g, "ORDERS", accent().lightened(0.35)))
		if list.is_empty():
			box.add_child(para("No orders for you just now. The war table has the fleet's other work.", Style.DIM))
		for o in list:
			var lock: String = g.jobs.lock_text(o)
			box.add_child(para(str(o.text), Style.WHITE))
			box.add_child(para(str(o.why), Style.DIM))
			action("%s: %s" % [str(o.cname), g.ui.job_reward_text(o, true)], func():
				var why: String = Desk.take(g, o)
				if why != "":
					g.notify(why, Style.BAD)
					return
				g.audio.play("collect", Vector2.ZERO)
				list.erase(o)
				rebuild(), lock != "", lock, lock == "")

class Harbour extends "res://src/stations/char_panels.gd".Base:
	const Ship := preload("res://src/stations/hangar_ops.gd")

	func accent() -> Color:
		return g.factions.color(str(room.fac))

	func icon_name() -> String:
		return "exchange"

	func standing() -> String:
		return Kiosk.standing_text(g)

	func rebuild():
		clear()
		heading("HARBOUR MASTER", str(room.info.name))
		box.add_child(para("Your %s is in her berth, clamped and powered." % str(g.db.hull(int(g.S.hull_id)).name), Style.TEXT))
		box.add_child(para("To change ships, refit, or see to her yourself, take the lift down to your berth.", Style.DIM))
		var cr := float(g.S.credits)
		var fix: float = g.pilot.repair_cost()
		_job("Repair", fix, "No damage", cr, func():
			g.S.credits = float(g.S.credits) - fix
			g.pilot.repair_now())
		_job("Rearm", Ship.rearm_price(g), "Fully armed", cr, func(): g.pilot.rearm())
		var fuel: float = Ship.fuel_price(g)
		_job("Refuel", fuel, "Tank is full" if fuel >= 0.0 else "No fuel sold in this system", cr, func():
			if g.universe.refuel_drive(1.0) > 0.0:
				g.S.fuel = g.fuel.cap())
		action("Down to your berth", func():
			close()
			room.near = {"kind": "lift", "p": room.hangar_lift().p, "to": -1}
			room.leave(), false, "", false)

	func _job(what: String, price: float, none: String, cr: float, cb: Callable):
		if price <= 0.0:
			action("%s: %s" % [what, none.to_lower()], func(): pass, true, none, false)
			return
		action("%s: %s CR" % [what, g.fmt(price)], func():
			cb.call()
			g.audio.play("purchase", Vector2.ZERO, -4.0)
			rebuild(), cr < price, "Not enough credits" if cr < price else "", cr >= price)
