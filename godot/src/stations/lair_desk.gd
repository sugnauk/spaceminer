extends RefCounted
## The boss's table aboard a criminal base (lair_deck.gd): work, the house's own
## trade (Slake's vats, the ships you bring Cutler) and where you stand. The
## rules are in galaxy/dens.gd and careers/chop.gd.

const Kiosk := preload("res://src/ui/kiosk.gd")
const Style := preload("res://src/ui/ui_style.gd")

## The first thing the boss says, by what they have heard of you.
static func greeting(g, id := "kitchens") -> String:
	return _cutler(g) if id == "split" else _slake(g)

static func _slake(g) -> String:
	var cb: Dictionary = g.contraband.st()
	if int(cb.get("confiscated", 0)) > 0 and int(g.dens.st().cooked) > 0:
		return "Customs had %d units off you. My units, some of them. Sit." % int(cb.confiscated)
	if g.law.wanted(-1) >= 2:
		return "You're wanted out there. In here you're only late. Sit down."
	if g.orgs.rank("cinder_hand") >= 4:
		return "There you are. I kept the good knife out for you."
	if g.orgs.value("lantern") >= 100.0:
		return "You smell of the Lantern Market, pilot. I don't mind. I just like you to know that I know."
	if int(g.S.stats.get("ships_destroyed", 0)) >= 40:
		return "%d ships, they say. We count too. Sit where I can see your hands." % int(g.S.stats.ships_destroyed)
	if float(cb.get("earned", 0.0)) > 0.0:
		return "You've sold %s CR of other people's cooking. Now try mine." % g.fmt(float(cb.earned))
	return "Nobody finds this place by accident. So. Who talked?"

static func _cutler(g) -> String:
	var yard: Array = g.chop.yard()
	if not yard.is_empty():
		return "The %s. I had the plates off before you'd shut your engines down. Sit, we'll talk money." % str(yard.back().name)
	if g.law.wanted(-1) >= 2:
		return "Your name's on a list out there. Your ship's on one in here. Mine pays better."
	if g.orgs.rank("shears") >= 4:
		return "You bring me whole ones. Do you know how rare that is? Sit."
	if int(g.chop.st().sold) > 0:
		return "%d you've brought me. I remember every one by its welds." % int(g.chop.st().sold)
	if g.orgs.value("customs") >= 100.0:
		return "The police like you. I've got four of theirs in pieces downstairs. Keep that in mind."
	if int(g.S.stats.get("ships_destroyed", 0)) >= 20:
		return "%d ships blown to scrap, I hear. Do you know what that costs me? Next time, leave me something to cut." % int(g.S.stats.ships_destroyed)
	return "That's a nice hull you came in on. Relax. I only take the ones people leave lying about."

class Table extends "res://src/stations/char_panels.gd".Base:
	const Desk := preload("res://src/stations/lair_desk.gd")
	var id := "kitchens"
	var tab := "work"

	func _init(game, r):
		id = r.lair
		super(game, r)

	func accent() -> Color:
		return Color("#8fc94a") if id == "kitchens" else Color("#d2445c")

	func icon_name() -> String:
		return "jobs"

	func standing() -> String:
		return "%s: %s" % [g.orgs.name_of(org()), g.orgs.rank_name(org())]

	func org() -> String:
		return str(g.dens.DENS[id].org)

	func boss() -> String:
		return str(g.dens.DENS[id].boss)

	func kiosk_tabs() -> Array:
		return [["work", "WORK"], ["vats", "THE VATS"] if id == "kitchens" else ["floor", "SHIPS"], ["you", "STANDING"]]

	func kiosk_tab() -> String:
		return tab

	func pick_tab(k: String):
		tab = k
		rebuild()

	func rebuild():
		clear()
		heading(str(g.people.name_of(boss())).to_upper(), "%s · %s" % [g.people.title_of(boss()), g.dens.DENS[id].name])
		match tab:
			"work":
				_work()
			"vats":
				_vats()
			"floor":
				_floor()
			_:
				_you()

	func _caps(text: String):
		box.add_child(Kiosk.caps(g, text, accent().lightened(0.35)))

	func _work():
		box.add_child(para("She pushes a slip across the table. No names on it.", Style.TEXT))
		_caps("WORK")
		for o in g.dens.offers(id):
			var lock: String = g.jobs.lock_text(o)
			box.add_child(para("%s: %s." % [str(g.jobs.KIND_NAMES[o.kind]), str(o.text)], Style.WHITE))
			var bits: Array = [g.jobs.odds_text(o), {"plunder": "Pays part in ingredients, straight into your hold", "prize": "Cripple it, never blow it up", "lift": "Quiet until the clamps are off"}.get(str(o.kind), "")].filter(func(x): return x != "")
			if not bits.is_empty():
				box.add_child(para(" · ".join(bits), Style.DIM))
			action("%s: %s" % [str(g.jobs.KIND_NAMES[o.kind]), g.ui.job_reward_text(o, true)], func():
				var why: String = g.dens.take(id, o)
				if why != "":
					g.notify(why, Style.BAD)
					return
				g.audio.play("collect", Vector2.ZERO)
				rebuild(), lock != "", lock, lock == "")
		_caps("RUNS PAST CUSTOMS")
		var runs: Array = g.dens.runs(id)
		if runs.is_empty():
			box.add_child(para("Nothing packed to go just now. Come back in a while.", Style.DIM))
		for o in runs:
			var rid := int(o.id)
			box.add_child(para("%d %s to %s. %s" % [int(o.n), str(g.contraband.GOODS[o.res].name), g.universe.station_name(int(o.to)), g.smuggling.run_text(o)], Style.WHITE))
			var why: String = g.merchant.lock_text(o)
			action("Run it to %s: %s CR" % [str(g.db.systems[int(o.to)].name), g.fmt(float(o.pay))], func():
				if g.merchant.accept(rid):
					g.audio.play("collect", Vector2.ZERO)
				rebuild(), why != "", why, false)

	func _vats():
		var left: int = g.dens.vat_left(id)
		box.add_child(para("Bring what the cooks need in your freight hold and leave with product. She keeps a share of every batch.", Style.TEXT))
		box.add_child(para("The vats will take %d more units%s." % [left, "" if left > 0 else " when this lot is off the heat, in %d min" % maxi(1, ceili(g.dens.vat_wait(id) / 60.0))], Style.DIM))
		for k in g.dens.RECIPES[id]:
			var r: Dictionary = g.dens.RECIPES[id][k]
			_caps(str(g.contraband.GOODS[k].name).to_upper())
			var need: Array = []
			for m in r.needs:
				need.append("%d %s (you carry %d)" % [int(r.needs[m]), str(g.merchant.goods_name(m)).to_lower(), int(g.merchant.st().hold.get(m, 0))])
			box.add_child(para("One unit takes %s." % " and ".join(need), Style.WHITE))
			var why: String = g.dens.cook_lock(id, k)
			var n: int = g.dens.can_cook(id, k)
			var fee: float = g.dens.cook_fee(id, k) * maxi(1, n)
			action("Cook %d %s: %s CR to the house" % [maxi(1, n), str(g.contraband.GOODS[k].name), g.fmt(fee)], func():
				var made: int = g.dens.cook(id, k)
				if made > 0:
					g.audio.play("purchase", Vector2.ZERO, -4.0)
					g.notify("%d %s, still warm. It's in the hold customs looks for" % [made, str(g.contraband.GOODS[k].name)], Color("#a6ff3a"))
				rebuild(), why != "", why, why == "")

	func _floor():
		var yard: Array = g.chop.yard()
		box.add_child(para("Cripple a ship and don't blow it up. Stay near the hulk, call the tug, and it stands on this floor by the time you dock. She'll take three at a time.", Style.TEXT))
		box.add_child(para("The tug flies %d jumps from here%s. No Swarm hulls, nobody with a price on their head." % [int(g.chop.REACH[g.chop.rank()]), "" if g.chop.rank() >= 5 else ", further for people she trusts"], Style.DIM))
		if yard.is_empty():
			box.add_child(para("Nothing of yours on the floor.", Style.DIM))
		for i in range(yard.size()):
			var y: Dictionary = yard[i]
			_caps(str(y.name).to_upper())
			box.add_child(para("%s. %s" % [str(g.combat.cls(str(y.cls)).name), "Taken from people who will look for it. She pays more for those." if y.lawful else "Nobody will come asking."], Style.WHITE))
			action("Sell it whole: %s CR" % g.fmt(g.chop.price(i)), func():
				var v: float = g.chop.sell(i)
				g.audio.play("purchase", Vector2.ZERO, -4.0)
				g.notify("Sold to the Shears: +%s CR" % g.fmt(v), Color("#ffd27a"))
				rebuild())
			action("Have it cut, keep the parts: %s" % g.crafting.apart.text(g.chop.parts(i)), func():
				g.notify("In your stores: %s" % g.crafting.apart.text(g.chop.cut_up(i)), Color("#8fe07a"))
				g.audio.play("build", Vector2.ZERO)
				rebuild(), false, "", false)

	func _you():
		var o := org()
		box.add_child(preload("res://src/ui/page_kit.gd").face(boss(), "boss", "rust", 5))
		box.add_child(para(str(g.people.def(boss()).line), Style.TEXT))
		_caps(("THE %s: %s" % [str(g.orgs.name_of(o)), str(g.orgs.rank_name(o))]).to_upper())
		box.add_child(para(g.orgs.next_text(o), Style.WHITE))
		for r in range(3, 6):
			var gains: Array = g.orgs.unlocks(o, r) + g.dens.unlocks(id, r)
			if g.orgs.rank(o) < r:
				box.add_child(para("%s: %s." % [g.reputation.RANKS[r], ", ".join(gains)], Style.DIM))
		box.add_child(para("Lose a load they gave you, fail her work or work for the law where she can hear, and it goes the other way. If they turn Hostile the dock closes and the guns don't.", Style.DIM))
