extends RefCounted
## Captains (galaxy/captains.gd) on a screen:
##   Talk     one you walked up to at a station
##   Captive  one in a pod aboard your ship, at the outlaw port: let go, or sold
##   section(ui, body)   the ones you know, on the Wristlink's People page
## The first two are station counters (stations/char_panels.gd Base).

const CrewUI := preload("res://src/ui/crew_ui.gd")
const Look := preload("res://src/onfoot/crew_look.gd")
const Page := preload("res://src/ui/page_kit.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Stage3D := preload("res://src/ui/stage3d.gd")
const DRINK := 45.0
const SHOWN := 24               # captains on the People page

## What they hold against you or thank you for, newest first.
static func deeds(g, i: int) -> Array:
	var cp = g.captains
	if not cp.has(i):
		return []
	var l: Array = cp.rec(i).deeds.duplicate()
	l.reverse()
	return l.map(func(d): return [str(cp.DEED_TEXT[str(d[0])]), cp.GOOD if int(cp.DEEDS[str(d[0])]) > 0 else cp.BAD])

class Card extends CrewUI.Card:
	var i := -1
	var said := ""

	func _init(game, r, captain: int):
		i = captain
		c = game.captains.who(i).who
		super(game, r)

	func accent() -> Color:
		return g.captains.COL if g != null else Color("#8fd8ff")

	## Who plays them in this station's crowd, or {}.
	func npc() -> Dictionary:
		var rg = room.get("regulars") if room != null else null
		var l: Array = rg.captains.filter(func(n): return int(n.regular.captain) == i) if rg != null else []
		return l[0] if not l.is_empty() else {}

	## What you see them doing here (stations/regulars.gd), "" anywhere else.
	func errand() -> String:
		return str(npc().get("errand", ""))

	## Them, their ship, and what is between you.
	func them():
		var cp = g.captains
		var stage = list_stage()
		stage.begin()
		var h := row([])
		var pic := Control.new()
		pic.custom_minimum_size = Vector2(150, 220)
		pic.mouse_filter = Control.MOUSE_FILTER_STOP
		h.add_child(pic)
		figure(stage, "who", pic, c, false, {"drag": true})
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 5)
		h.add_child(v)
		var ship := Control.new()
		ship.custom_minimum_size = Vector2(0, 96)
		v.add_child(ship)
		stage.show_item("ship", ship, cp.model(i), {"glow": Color(accent(), 0.4)})
		v.add_child(g.ui.lbl("The %s" % str(cp.who(i).ship), 12, Color.WHITE))
		v.add_child(para(cp.title(i), g.ui.C_TEXT))
		var does := errand()
		if does != "":
			v.add_child(para(str(cp.DOING[does]), g.ui.C_DIM))
		v.add_child(g.ui.lbl(cp.mood(i), 8, cp.mood_col(i)))
		for d in CaptainUI.deeds(g, i):
			v.add_child(para(d[0], d[1]))
		stage.finish()

class Talk extends Card:
	var n := 0
	var job := {}

	func _init(game, r, captain: int):
		said = game.captains.hail(captain)
		super(game, r, captain)

	func rebuild():
		clear()
		if i < 0:
			return
		var cp = g.captains
		heading(str(cp.who(i).name).to_upper(), "Captain of the %s" % str(cp.who(i).ship))
		them()
		quote(said)
		if not job.is_empty():
			box.add_child(para(str(job.text), Color.WHITE))
			box.add_child(para("Pays %s" % g.ui.job_reward_text(job, true), cp.GOOD))
			var full: bool = g.S.contracts.active.size() >= g.jobs.MAX_ACTIVE
			action("Take the job", func():
				if g.economy.accept(int(job.id)):
					said = "Thank you. I knew I could ask you."
				job = {}
				rebuild(), full, "Your contract list is full" if full else "")
			action("Not now", func():
				job = {}
				said = "It'll be on your contract list if you change your mind."
				rebuild(), false, "", false)
			return
		if cp.feel(i) >= cp.FRIEND and not g.S.contracts.active.any(func(o): return int(o.get("captain", -1)) == i):
			action("Any work going?", func():
				job = cp.offer(i)
				said = "As it happens, yes. I'd rather it was you." if not job.is_empty() else "Not today. Ask me next time."
				rebuild())
		action("Talk some more", func():
			said = cp.chat(i, n, errand())
			n += 1
			rebuild(), false, "", cp.feel(i) < cp.FRIEND)
		if cp.feel(i) >= 0 and cp.now() - float(cp.rec(i).drink) > 1.0:
			action("Buy them a drink: ₢%d" % int(DRINK), func():
				if cp.drink(i, DRINK):
					said = "That's kind of you. To clear skies."
				rebuild(), float(g.S.credits) < DRINK, "", false)

		action("Fly with me: ₢%s a minute" % g.fmt(g.merc.wing_wage()), func():
			said = g.merc.wing_refusal(i)
			var them_: Dictionary = npc()
			if said == "" and g.merc.join_wing(i):
				cp.say(i, "Right behind you. The %s is warming up." % str(cp.who(i).ship))
				if not them_.is_empty():
					walk_off(room, them_)
				close()
				return
			rebuild(), false, "", false)
		action("Ask them to join your crew", func():
			var key := "cap:%d" % i
			said = cp.refusal(i)
			if said == "" and g.crew.hire_lock(key) == "":
				var r = room
				var them_c: Dictionary = cp.hand(i)
				var them_: Dictionary = npc()
				close()
				r.open_modal(CrewUI.Haggle.new(g, r, them_c, key, them_ if not them_.is_empty() else null))
				return
			if said == "":
				said = "Let me think about it. Ask me another time." if g.crew.list().size() < g.crew.MOST else "You've no room for me. Let somebody go first."
			rebuild(), false, "", false)

class Captive extends Card:
	func rebuild():
		clear()
		if i < 0:
			return
		var cp = g.captains
		heading(str(cp.who(i).name).to_upper(), "In a pod in your hold")
		them()
		box.add_child(para("Somebody at this port pays for captains, and doesn't say what for. They would never forgive you.", g.ui.C_TEXT))
		action("Let them go here: +₢%s" % g.fmt(cp.thanks()), func():
			cp.set_down(i)
			close())
		action("Sell them: +₢%s" % g.fmt(cp.price()), func():
			cp.sell(i)
			close(), false, "", false)

	func leave_text() -> String:
		return "Decide later"

const CaptainUI := preload("res://src/ui/captain_ui.gd")

## The first captive aboard, once a visit to the outlaw port (exchange.gd).
static func offer(g, room):
	var cp = g.captains
	var l: Array = cp.captives()
	if l.is_empty() or not cp.at_outlaws() or cp.asked:
		return
	cp.asked = true
	room.open_modal(Captive.new(g, room, int(l[0].i)))

static func section(ui, body: VBoxContainer):
	var g = ui.g
	var cp = g.captains
	var l: Array = cp.known()
	body.add_child(ui.header("Captains you know  %d" % l.size()))
	if l.is_empty():
		body.add_child(ui.wrap_lbl("Nobody yet. Two hundred captains fly these systems. Meet them at station bars, answer their calls, and they'll know you next time.", 8, Style.DIM, 420))
		return
	var gr := Page.grid(ui, 340.0, 3)
	var cw := Page.cell_w(gr)
	var stage := Stage3D.new(g)
	body.add_child(Stage3D.under(stage, gr, true))
	stage.begin()
	for x in l.slice(0, SHOWN):
		var i: int = x
		var c: Dictionary = cp.who(i)
		var pic := Control.new()
		pic.custom_minimum_size = Vector2(66, 88)
		CrewUI.Card.figure(stage, "cap%d" % i, pic, c.who)
		var lines: Array = deeds(g, i).slice(0, 2)
		lines.append([cp.whereabouts(i), Style.DIM])
		gr.add_child(Page.card(ui, cw, {"pic": pic, "px": Vector2(70, 92), "col": cp.mood_col(i), "title": str(c.name), "tag": cp.mood(i), "tag_col": cp.mood_col(i),
			"sub": "The %s. %s." % [str(c.ship), cp.title(i)], "lines": lines}))
	stage.finish()
