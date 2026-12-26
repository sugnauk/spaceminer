extends RefCounted
## The boss's table aboard a criminal base (lair_deck.gd): work, selling a whole
## load at once (black_trade.gd bulk()), the house's own
## trade (Slake's vats, the ships you bring Cutler, the break-ins Fairweather
## plans) and where you stand. Pit is the doorman at the fights. The rules are in
## galaxy/dens.gd and careers/chop.gd, heists.gd, pit.gd.

const Kiosk := preload("res://src/ui/kiosk.gd")
const Style := preload("res://src/ui/ui_style.gd")

## The first thing the boss says, by what they have heard of you.
static func greeting(g, id := "kitchens") -> String:
	match id:
		"split":
			return _cutler(g)
		"liner":
			return _fairweather(g)
	return _slake(g)

static func _fairweather(g) -> String:
	if g.pit.champion():
		return "Champion. They still talk about it upstairs. Sit, please, before somebody asks you to sign something."
	if int(g.pit.st().wins) > 0 and int(g.heists.st().done) == 0:
		return "I watched you downstairs. Quick hands. It would be a pity to only hit people with them."
	if g.law.wanted(-1) >= 2:
		return "You're wanted in this system. How flattering for you. We don't discuss it at the table."
	if int(g.heists.st().done) > 0:
		return "%d for %d, and nobody saw your face. I do so enjoy a professional." % [int(g.heists.st().done), int(g.heists.st().done)]
	if g.orgs.value("customs") >= 100.0:
		return "You have friends in uniform. So do I. Mine are paid more."
	if int(g.ground.st().done) >= 10:
		return "%d jobs on foot, I'm told, and all of them so loud. Let me show you how it's done." % int(g.ground.st().done)
	return "You've come through the front door, which tells me nobody has taught you anything. Sit down."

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

## A crew's ladder on its boss's page (careers/crew_work.gd): how far you are, the
## job it is now and, for a big one, the way in. Vesna Crowe's page
## (fence_desk.gd) shows it too, so it is given the panel.
static func ladder(p):
	var g = p.g
	var cw = g.crewwork
	var c: String = p.crew_key()
	p.box.add_child(Kiosk.caps(g, "WORKING YOUR WAY UP", p.accent().lightened(0.35)))
	var n := 0
	for r in cw.rows(c):
		n += 1
		p.box.add_child(p.para("%d. %s%s" % [n, r[0], {"done": "  ·  done", "now": "", "later": ""}[r[1]]], {"done": Color("#8fe07a"), "now": Style.WHITE, "later": Style.DIM}[r[1]]))
	if c == "evening_set":
		return
	var job: Dictionary = cw.job(c)
	p.box.add_child(p.para(str(job.text), Style.TEXT))
	var k := str(job.k)
	if cw.BIG.has(k):
		p.box.add_child(p.para(str(cw.BIG[k].desc), Style.WHITE))
		if not cw.way.has(k):
			cw.way[k] = str(cw.WAYS[k].keys()[0])
		p.box.add_child(Kiosk.caps(g, "YOUR WAY IN", p.accent().lightened(0.35)))
		for w in cw.WAYS[k]:
			p.box.add_child(Kiosk.list_row(g, str(cw.WAYS[k][w].name), "", Style.DIM, p.accent(), cw.way[k] == w, func():
				cw.way[k] = w
				g.audio.play("tick", Vector2.ZERO)
				p.rebuild()))
		p.box.add_child(p.para(str(cw.WAYS[k][cw.way[k]].text), Style.TEXT))
	var why: String = cw.lock(c)
	p.action("Take it: %s" % str(job.name), func():
		var no: String = cw.take(c, str(cw.way.get(k, "")))
		if no != "":
			g.notify(no, Style.BAD)
			return
		g.audio.play("collect", Vector2.ZERO)
		g.notify("%s. The way is on your map" % str(job.name), cw.COL)
		p.rebuild(), why != "", why)

class Table extends "res://src/stations/char_panels.gd".Base:
	const Desk := preload("res://src/stations/lair_desk.gd")
	const Fence := preload("res://src/stations/fence_desk.gd")
	var id := "kitchens"
	var tab := "work"
	var pick := 0                # the break-in on the table, and the plan for it
	var way := "roof"
	var crew: Array = []

	func _init(game, r):
		id = r.lair
		super(game, r)

	func accent() -> Color:
		return {"kitchens": Color("#8fc94a"), "liner": Color("#e07aa8")}.get(id, Color("#d2445c"))

	func icon_name() -> String:
		return "jobs"

	func standing() -> String:
		return "%s: %s" % [g.orgs.name_of(org()), g.orgs.rank_name(org())]

	func org() -> String:
		return str(g.dens.DENS[id].org)

	func crew_key() -> String:
		return org()

	func boss() -> String:
		return str(g.dens.DENS[id].boss)

	func kiosk_tabs() -> Array:
		if id == "liner":
			return [["work", "BREAK-INS"], ["lot", "THE LOT"], ["you", "STANDING"]]
		return [["work", "WORK"], ["vats", "THE VATS"] if id == "kitchens" else ["floor", "SHIPS"], ["lot", "THE LOT"], ["you", "STANDING"]]

	func kiosk_tab() -> String:
		return tab

	func pick_tab(k: String):
		tab = k
		rebuild()

	func rebuild():
		clear()
		if row_stage != null:
			row_stage.begin()
			row_stage.finish()
		heading(str(g.people.name_of(boss())).to_upper(), "%s · %s" % [g.people.title_of(boss()), g.dens.DENS[id].name])
		match tab:
			"work" when id == "liner":
				_heists()
			"work":
				_work()
			"vats":
				_vats()
			"lot":
				Fence.lot(self)
			"floor":
				_floor()
			_:
				_you()

	func _caps(text: String):
		box.add_child(Kiosk.caps(g, text, accent().lightened(0.35)))

	func _work():
		box.add_child(para("She pushes a slip across the table. No names on it.", Style.TEXT))
		Desk.ladder(self)
		_caps("OTHER WORK")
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

	## Which one, how you go in, who comes along; what is left for you.
	func _heists():
		var h = g.heists
		if _big():
			return
		Desk.ladder(self)
		var list: Array = h.offers()
		box.add_child(para("He turns the model on the table until your side is the way in.", Style.TEXT))
		if list.is_empty():
			box.add_child(para("Nothing worth opening just now. Come back in a while.", Style.DIM))
			return
		pick = clampi(pick, 0, list.size() - 1)
		_caps("THE JOB")
		for i in range(list.size()):
			var o: Dictionary = list[i]
			_row(str(o.name), "%s · %s CR" % [g.db.systems[g.db.system_of(int(o.wi))].name, g.fmt(float(o.full))], i == pick, func(): pick = i)
		var m: Dictionary = list[pick]
		box.add_child(para(str(m.desc), Style.WHITE))
		_caps("YOUR WAY IN")
		for k in h.WAYS:
			_row(str(h.WAYS[k].name) + (" · %d%%" % roundi(h.PASS_CUT * 100.0) if k == "front" else ""), str(h.WAYS[k].text), way == k, func(): way = k)
		_crew_rows({})
		var why: String = h.lock(m, crew)
		action("Take it: %s CR for you, %d%%" % [g.fmt(h.pay(m, way, crew)), roundi(h.share(way, crew) * 100.0)], func():
			if h.take(m, way, crew):
				g.audio.play("collect", Vector2.ZERO)
				g.notify("%s. The way is on your map" % str(m.name), Color("#e07aa8"))
				crew = []
			rebuild(), why != "", why)

	func _crew_rows(says: Dictionary):
		var h = g.heists
		_caps("WHO COMES ALONG (%d OF %d)" % [crew.size(), h.hands()])
		for k in h.CREW:
			var c: Dictionary = h.CREW[k]
			_row("%s, %s · %d%%" % [c.name, str(c.job).to_lower(), roundi(float(c.cut) * 100.0)], str(says.get(k, c.text)), crew.has(k), func():
				if crew.has(k):
					crew.erase(k)
				else:
					crew.append(k)
					if crew.size() > h.hands():
						crew.pop_front())

	## The casino (careers/casino_heist.gd). True while its plan has the table to itself.
	func _big() -> bool:
		var b = g.bigjob
		if not b.open():
			return false
		_caps("THE BIG ONE")
		match b.stage():
			"":
				var left: float = b.wait()
				box.add_child(para(b.TEXT if left <= 0.0 else ("They have your face on every door up there. Stay away for %d minutes, and watch who follows you." if b.banned() else "They're counting what's left and changing every lock. Give it %d minutes.") % ceili(left / 60.0), Style.TEXT if left <= 0.0 else Style.DIM))
				if left <= 0.0:
					box.add_child(para("The house's money: %s CR, less your crew's shares.%s" % [g.fmt(b.house()), " And %s CR you've lost at its tables, all yours again." % g.fmt(b.owed()) if b.owed() > 0.0 else " Whatever you lose at its tables goes in there too, and comes back with you."], Style.WHITE))
					action("The Perihelion: go and look round", func():
						if b.take():
							g.audio.play("collect", Vector2.ZERO)
							g.notify("%s: %s" % [b.NAME, b.objective()], b.COL)
						rebuild())
				return false
			"case":
				box.add_child(para("\"You've not been yet. Go in as a guest, and find me one way downstairs. Three, if you want to choose.\"", Style.TEXT))
				return false
		box.add_child(para("He has built the whole casino out of cards and sugar.", Style.TEXT))
		if not b.found(way):
			way = str(b.st().found[0])
		_caps("YOUR WAY IN")
		for k in b.WAYS:
			if b.found(k):
				_row(str(b.WAYS[k].name), str(b.WAYS[k].text), way == k, func(): way = k)
			else:
				box.add_child(para("%s: you haven't found this one." % str(b.WAYS[k].name), Style.DIM))
		_crew_rows(b.CREW_TEXT)
		var why: String = b.lock(way, crew)
		var mine: float = b.house(int(b.st().tier)) * b.share(crew)
		action("Settle it: up to %s CR%s" % [g.fmt(mine), " and your own %s back" % g.fmt(b.owed()) if b.owed() > 0.0 else ""], func():
			if b.plan(way, crew):
				g.audio.play("collect", Vector2.ZERO)
				g.notify("%s: %s" % [b.NAME, b.objective()], b.COL)
			rebuild(), why != "", why)
		if b.stage() == "go":
			box.add_child(para("It's settled. You can still change your mind here.", Style.DIM))
		return true

	func _row(title: String, sub: String, on: bool, cb: Callable):
		box.add_child(Kiosk.list_row(g, title, sub, Style.DIM, accent(), on, func():
			cb.call()
			g.audio.play("tick", Vector2.ZERO)
			var y := scroll.scroll_vertical
			rebuild()
			scroll.set_deferred("scroll_vertical", y)))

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
		box.add_child(para("Lose a load they gave you, fail their work or work for the law where they can hear, and it goes the other way. If they turn Hostile the dock closes and the guns don't.", Style.DIM))

## The doorman at the fighters' gate (careers/pit.gd).
class Pit extends "res://src/stations/char_panels.gd".Base:
	const Doll := preload("res://src/ui/inv_doll.gd")
	var who := -1

	func leave_text() -> String:
		return "Leave"

	func accent() -> Color:
		return Color("#d2445c")

	func icon_name() -> String:
		return "combat"

	func standing() -> String:
		return g.pit.title()

	func rebuild():
		clear()
		var p = g.pit
		heading("THE FIGHT PIT", "In what you're wearing, until somebody can't stand up")
		var card: Array = p.card()
		if not card.has(who):
			who = card[0]
		var f: Dictionary = p.FIGHTERS[who]
		var dolls := HBoxContainer.new()
		dolls.alignment = BoxContainer.ALIGNMENT_CENTER
		for w in f.who:
			var d = Doll.new(g, Vector2(170, 190))
			d.look = {"helmet": w[1], "torso": w[1], "legs": w[1], "pack": "", "guns": [{"key": w[2]}], "gun": 0}
			d.pose = "aim"
			d.face = PI * 0.5 - 0.35
			dolls.add_child(d)
		box.add_child(dolls)
		box.add_child(Kiosk.caps(g, "%d. %s" % [who + 1, str(f.name).to_upper()], accent().lightened(0.35), 16))
		box.add_child(para(str(f.about), Style.TEXT))
		box.add_child(para("Carries %s. %s" % [" and ".join(f.who.map(func(w): return "a " + str(g.personal.WEAPONS[w[2]].name))), "You have beaten them: a rematch pays less" if p.again(who) else "Beat them and the next name comes down"], Style.DIM))
		box.add_child(para("No medpens, no grenades. Lose and you lose your stake, nothing else.", Style.DIM))
		var pay: float = p.purse(who)
		for b in range(p.BACK.size()):
			var stake: float = p.stake_of(who, b)
			var why: String = p.lock(who, stake)
			var text := "Fight: %s CR if you win" % g.fmt(pay) if b == 0 else "Put %s CR on yourself: %s CR if you win" % [g.fmt(stake), g.fmt(pay + stake)]
			action(text, func():
				if p.enter(who, stake):
					g.audio.play("clamp", Vector2.ZERO)
					close(), why != "", why if b == 0 or why != p.lock(who) else "", b == 0)
		if card.size() > 1:
			box.add_child(Kiosk.caps(g, "ON THE CARD", accent().lightened(0.35)))
		for i in card if card.size() > 1 else []:
			var left: float = p.rest_left(i)
			box.add_child(Kiosk.list_row(g, "%d. %s" % [i + 1, str(p.FIGHTERS[i].name)], "Next" if not p.again(i) else ("Beaten · back in %d min" % maxi(1, ceili(left / 60.0)) if left > 0.0 else "Beaten · %s CR for a rematch" % g.fmt(p.purse(i))), Style.DIM, accent(), i == who, func():
				who = i
				rebuild()))
