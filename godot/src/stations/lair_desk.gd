extends RefCounted
## The boss's table aboard a criminal base (lair_deck.gd): work, the vats and
## where you stand (galaxy/dens.gd has the rules).

const Kiosk := preload("res://src/ui/kiosk.gd")
const Style := preload("res://src/ui/ui_style.gd")

## The first thing she says, by what she has heard of you.
static func greeting(g) -> String:
	var me: String = "pilot"
	var cb: Dictionary = g.contraband.st()
	if int(cb.get("confiscated", 0)) > 0 and int(g.dens.st().cooked) > 0:
		return "Customs had %d units off you. My units, some of them. Sit." % int(cb.confiscated)
	if g.law.wanted(-1) >= 2:
		return "You're wanted out there. In here you're only late. Sit down."
	if g.orgs.rank("cinder_hand") >= 4:
		return "There you are. I kept the good knife out for you."
	if g.orgs.value("lantern") >= 100.0:
		return "You smell of the Lantern Market, %s. I don't mind. I just like you to know that I know." % me
	if int(g.S.stats.get("ships_destroyed", 0)) >= 40:
		return "%d ships, they say. We count too. Sit where I can see your hands." % int(g.S.stats.ships_destroyed)
	if float(cb.get("earned", 0.0)) > 0.0:
		return "You've sold %s CR of other people's cooking. Now try mine." % g.fmt(float(cb.earned))
	return "Nobody finds this place by accident. So. Who talked?"

class Table extends "res://src/stations/char_panels.gd".Base:
	const Desk := preload("res://src/stations/lair_desk.gd")
	var id := "kitchens"
	var tab := "work"

	func _init(game, r):
		id = r.lair
		super(game, r)

	func accent() -> Color:
		return Color("#8fc94a")

	func icon_name() -> String:
		return "jobs"

	func standing() -> String:
		return "Cinder Hand: %s" % g.orgs.rank_name("cinder_hand")

	func kiosk_tabs() -> Array:
		return [["work", "WORK"], ["vats", "THE VATS"], ["you", "STANDING"]]

	func kiosk_tab() -> String:
		return tab

	func pick_tab(k: String):
		tab = k
		rebuild()

	func rebuild():
		clear()
		heading(str(g.people.name_of("slake")).to_upper(), "%s · %s" % [g.people.title_of("slake"), g.dens.DENS[id].name])
		match tab:
			"work":
				_work()
			"vats":
				_vats()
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
			var bits: Array = [g.jobs.odds_text(o), "Pays part in ingredients, straight into your hold" if str(o.kind) == "plunder" else ""].filter(func(x): return x != "")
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

	func _you():
		var o := str(g.dens.DENS[id].org)
		box.add_child(preload("res://src/ui/page_kit.gd").face("slake", "boss", "rust", 5))
		box.add_child(para(str(g.people.def("slake").line), Style.TEXT))
		_caps("THE CINDER HAND: %s" % str(g.orgs.rank_name(o)).to_upper())
		box.add_child(para(g.orgs.next_text(o), Style.WHITE))
		for r in range(3, 6):
			var gains: Array = g.orgs.unlocks(o, r) + g.dens.unlocks(id, r)
			if g.orgs.rank(o) < r:
				box.add_child(para("%s: %s." % [g.reputation.RANKS[r], ", ".join(gains)], Style.DIM))
		box.add_child(para("Lose a load she gave you, fail her work or work for the law where she can hear, and it goes the other way. If they turn Hostile the dock closes and the guns don't.", Style.DIM))
