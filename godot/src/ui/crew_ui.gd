extends RefCounted
## Everything you do with your crew (onfoot/crew.gd) on a screen:
##   Haggle  asking somebody to join, and settling on a price
##   Mate    one of yours: how they are, their job, base or ship, letting go
##   Desk    the rescue desk of a station: pay to have a pod fetched
##   section(ui, body)   the list on the Wristlink's Crew & hire page
## All but the last are station counters (stations/char_panels.gd Base).

const Circle := preload("res://src/stations/circle.gd")
const Panels := preload("res://src/stations/char_panels.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Page := preload("res://src/ui/page_kit.gd")
const Rarity := preload("res://src/onfoot/rarity.gd")
const Look := preload("res://src/onfoot/crew_look.gd")
const Gen := preload("res://src/onfoot/crew_gen.gd")
const Crew := preload("res://src/onfoot/crew.gd")
const Stage3D := preload("res://src/ui/stage3d.gd")
const Bond := preload("res://src/ui/crew_bond.gd")

const BODY := {"lie": "up", "yaw": 0.4, "pitch": 0.16, "room": 0.92, "fit": true, "stand": true, "you": true}

## You asked somebody in a crowd about work.
static func talk_to(g, room, d: Dictionary):
	if d.has("captain"):
		room.open_modal(load("res://src/ui/captain_ui.gd").Talk.new(g, room, int(d.captain)))
		return
	if d.n.has("post") and room.get("roster") != null:
		room.roster.chat(d.n)
		return
	var lock: String = g.crew.hire_lock(g.crew.key_of(room, d.n))
	if lock != "":
		g.notify("%s: %s" % [str(d.c.name), lock], Crew.BAD)
		return
	room.open_modal(Haggle.new(g, room, d.c, g.crew.key_of(room, d.n), d.n))

## You walked up to one of yours: what they want to tell you, or their card.
static func talk(g, room, c: Dictionary):
	return load("res://src/ui/crew_talk.gd").new(g, room, c) if g.bonds.wants(c) else Mate.new(g, room, c)

class Card extends Panels.Base:
	var c := {}
	var gear := false

	static func stars(n: int) -> String:
		return "★".repeat(n) + "☆".repeat(maxi(0, 3 - n))

	static func col(c: Dictionary) -> Color:
		return Rarity.col(clampi(int(c.rank), 0, 3))

	static func rank_name(c: Dictionary) -> String:
		return ["Common", "Uncommon", "Rare", "One of a kind"][clampi(int(c.rank), 0, 3)]

	static func figure(stage, key: String, at: Control, c: Dictionary, gear := false, spec := {}):
		stage.show_item(key, at, "", BODY.merged({"clip": true, "room": 0.6 if str(c.get("bot", "")).begins_with("vx_rb_") else 0.92, "figure": "crew:%d:%s:%s" % [int(c.seed), str(c.name), gear], "glow": Color(col(c), 0.5), "draw": func(v): Look.draw(v, c, Vector2.ZERO, 0.0, 0.0, 0.0, {"gear": gear, "helmet": gear})}).merged(spec, true))

	func accent() -> Color:
		return Crew.COL

	func icon_name() -> String:
		return "onfoot"

	func leave_text() -> String:
		return "Leave"

	func _ready():
		panel.custom_minimum_size.x = 440.0
		super()
		rebuild()

	## Who they are: standing there, with what they do and are like beside.
	func who_box():
		var stage = list_stage()
		stage.begin()
		var h := row([])
		var pic := Control.new()
		pic.custom_minimum_size = Vector2(150, 220)
		pic.mouse_filter = Control.MOUSE_FILTER_STOP
		h.add_child(pic)
		figure(stage, "who", pic, c, gear, {"drag": true})
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 5)
		h.add_child(v)
		var j: Dictionary = Gen.JOBS[c.job]
		v.add_child(g.ui.lbl(rank_name(c), 8, col(c)))
		v.add_child(g.ui.lbl("%s  %s" % [str(j.name), stars(g.bonds.stars(c))], 12, Color.WHITE))
		v.add_child(para(g.crew.does(str(c.job), g.bonds.stars(c)), g.ui.C_TEXT))
		if g.crew.list().any(func(x): return is_same(x, c)):
			v.add_child(g.ui.lbl(g.bonds.name_of(c), 8, col(c).lightened(0.3)))
			v.add_child(Bond.new(g.bonds.level(c), g.bonds.part(c), col(c)))
		for k in c.traits:
			var tr: Dictionary = Gen.TRAITS[k]
			v.add_child(para("%s: %s" % [str(tr.name), str(tr.text)], g.ui.C_DIM))
		if not Look.is_bot(c) and not Look.shell(c) and not (c.set as Dictionary).is_empty():
			v.add_child(g.ui.btn("Clothes" if gear else "Armour", func():
				gear = not gear
				rebuild(), false, "", 8))
		stage.finish()

	func quote(text: String):
		box.add_child(plate(accent(), [para("\"%s\"" % text, Color.WHITE)]))

	## Somebody n of a room's crowd goes, for good.
	static func walk_off(room, n: Dictionary):
		n["state"] = "gone"
		for l in [room.get("npcs")] + (room.crowd.floors if room.get("crowd") != null else []):
			if l is Array:
				l.erase(n)
		if n.get("spot") is Dictionary and not (n.spot as Dictionary).is_empty():
			n.spot.taken = null
		Circle.leave(n)
		room.near = null

class Haggle extends Card:
	var h := {}
	var n = null
	var bid := 0.0

	func _init(game, r, who: Dictionary, key: String, npc = null):
		c = who
		n = npc
		h = game.crew.haggle(c, key, npc is Dictionary and npc.has("mate"))
		bid = Crew.round_to(float(h.ask) * 0.75)
		super(game, r)

	func nudge(k: float):
		bid = clampf(Crew.round_to(bid + maxf(50.0, float(h.first) * k)), 50.0, float(h.ask))
		g.audio.play("tick", Vector2.ZERO)
		rebuild()

	func offer(v: float):
		if float(g.S.credits) < v:
			return
		var r: String = g.crew.offer(h, v)
		g.audio.play("tick", Vector2.ZERO)
		if r == "deal":
			var m: Dictionary = g.crew.hire(c, float(h.price), str(h.key))
			if not m.is_empty() and n is Dictionary:
				leaves()
		elif r == "":
			bid = clampf(bid, 50.0, float(h.ask))
		rebuild()

	## They go and fetch their bag.
	func leaves():
		walk_off(room, n)

	func rebuild():
		clear()
		if c.is_empty():
			return
		heading(str(c.name).to_upper(), g.crew.pitch(c, n is Dictionary and n.has("mate")))
		who_box()
		quote(str(h.said))
		if str(h.end) == "deal":
			box.add_child(para("%s joins your crew for ₢%s. %s" % [str(c.name), g.fmt(float(h.price)), "They'll be at the table when you board." if g.crew.berths() > 0 else "This ship has no berth for crew, so they'll wait at your base."], Crew.GOOD))
			action("Welcome aboard", close)
			return
		if str(h.end) == "walk":
			box.add_child(para("They won't talk about it again for a while.", Crew.BAD))
			action("Leave", close, false, "", false)
			return
		stats([["They ask", "₢%s" % g.fmt(float(h.ask)), "", null], ["You have", "₢%s" % g.fmt(float(g.S.credits)), "", null], ["Patience", "●".repeat(int(h.left)) + "○".repeat(maxi(0, Crew.PATIENCE - int(h.left))), "", null]])
		var r := row([])
		r.alignment = BoxContainer.ALIGNMENT_CENTER
		for s in [["−10%", -0.1], ["−2%", -0.02]]:
			r.add_child(g.ui.btn(s[0], func(): nudge(s[1]), false, "", 8))
		var l: Label = g.ui.title_lbl("₢%s" % g.fmt(bid), 16, Color.WHITE)
		l.custom_minimum_size.x = 130
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		r.add_child(l)
		for s in [["+2%", 0.02], ["+10%", 0.1]]:
			r.add_child(g.ui.btn(s[0], func(): nudge(s[1]), false, "", 8))
		var poor: bool = float(g.S.credits) < bid
		action("Offer ₢%s" % g.fmt(bid), func(): offer(bid), poor, "You don't have that much" if poor else "")
		var dear: bool = float(g.S.credits) < float(h.ask)
		action("Pay what they ask: ₢%s" % g.fmt(float(h.ask)), func(): offer(float(h.ask)), dear, "", false)
		if not bool(h.drank):
			action("Buy them a drink: ₢%d" % int(Crew.DRINK), func():
				g.crew.drink(h)
				rebuild(), float(g.S.credits) < Crew.DRINK, "", false)

class Mate extends Card:
	var said := ""
	var sure := false

	func _init(game, r, who: Dictionary):
		c = who
		said = game.crew.line(c)
		super(game, r)

	func rebuild():
		clear()
		if c.is_empty():
			return
		heading(str(c.name).to_upper(), g.crew.where(c))
		who_box()
		quote(said)
		if int(c.skill) < 3:
			box.add_child(para("Next star: %d%% of the way" % int(100.0 * float(c.xp) / (Crew.LEARN * int(c.skill))), g.ui.C_DIM))
		var job: String = g.bonds.now_text(c)
		if job != "":
			box.add_child(para(job, g.bonds.COL))
			action("Call it off for now", func():
				g.bonds.drop(c)
				rebuild(), false, "", false)
		elif g.bonds.has_more(c) and g.bonds.able(c) and g.bonds.current().is_empty():
			action("About what you told me" if str(g.bonds.tale(c).state) == "ask" or float(g.bonds.tale(c).rest) > 0.0 else "Something on your mind?", func():
				if g.bonds.recall(c):
					close()
					var r = room
					var who: Dictionary = c
					(func():
						if is_instance_valid(r) and r.modal == null:
							r.near = {"kind": "mate", "c": who, "p": r.player.p}
							r.interact()).call_deferred())
		action("Talk some more", func():
			said = g.crew.line(c)
			rebuild())
		if float(c.hurt) > 0.0 and bool(c.duty):
			action("Rest until you're well" if bool(c.fly_hurt) else "Come along, hurt or not", func():
				c.fly_hurt = not bool(c.fly_hurt)
				rebuild(), false, "", false)
			if bool(c.fly_hurt) and not (c.traits as Array).has("lucky"):
				box.add_child(para("If you lose the ship while they are still hurt, their pod only holds %s. Reach it or send a rescue in time, or they die." % Crew.clock(Crew.HURT_AIR), Crew.BAD))
		action("Stay at the base" if bool(c.duty) else "Come aboard when there's room", func():
			c.duty = not bool(c.duty)
			rebuild(), false, "", false)
		action("Sure? They won't come back" if sure else "Let them go", func():
			if not sure:
				sure = true
				rebuild()
				return
			g.crew.dismiss(int(c.id))
			close(), false, "", false)

class Desk extends Card:
	func rebuild():
		clear()
		heading("RESCUE DESK", "They fly out, find the pod and bring your people home")
		var out: Array = g.crew.adrift()
		if out.is_empty():
			box.add_child(para("Nobody of yours is lost. If your ship goes down, your crew get out in escape pods. Fly there and pick them up, or come here and we'll do it for you.", g.ui.C_TEXT))
			var stage0 = list_stage()
			stage0.begin()
			stage0.finish()
			return
		var stage = list_stage()
		stage.begin()
		for x in out:
			var m: Dictionary = x
			var h := row([])
			var pic := Control.new()
			pic.custom_minimum_size = Vector2(70, 96)
			h.add_child(pic)
			figure(stage, "c%d" % int(m.id), pic, m)
			var v := VBoxContainer.new()
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(v)
			v.add_child(g.ui.lbl(str(m.name), 12, Color.WHITE))
			v.add_child(g.ui.lbl("%s  %s" % [str(Gen.JOBS[m.job].name), stars(int(m.skill))], 8, col(m)))
			v.add_child(para(g.crew.where(m), Crew.BAD if float(m.pod.air) > 0.0 else g.ui.C_TEXT))
			if float(m.pod.op) <= 0.0:
				var fee: float = g.crew.rescue_fee(m)
				v.add_child(g.ui.btn("Send a rescue: ₢%s" % g.fmt(fee), func():
					g.crew.book(int(m.id))
					rebuild(), float(g.S.credits) < fee, "You don't have that much" if float(g.S.credits) < fee else "", 8))
		stage.finish()
		box.add_child(para("A rescue takes about %d minutes. They come home to your base to rest." % int(Crew.RESCUE_TIME / 60.0), g.ui.C_DIM))

## Over the room: a sign at the rescue desk, and a small one over each person
## near you who is looking for a ship.
class Signs extends Control:
	const SEEN := 230.0
	var g
	var room
	var desk: Control
	var shelter: Control
	var them: Control
	var tags: Array = []

	func _init(game, r):
		g = game
		room = r
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		desk = _tag("RESCUE DESK", Crew.GOOD)
		shelter = _tag("ANIMAL SHELTER", Color("#e0a060"))
		them = _tag(str(room.meet.who.get("name", "")).to_upper(), Color("#ffce69"))
		for i in range(4):
			tags.append(_tag("Looking for a ship", Crew.COL))

	func _tag(text: String, tint: Color) -> Control:
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", Style.glass(Color(0.02, 0.10, 0.14, 0.8), Color(0.01, 0.05, 0.08, 0.9), tint, Color(0, 0, 0, 0), 0, 6.0, 2))
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_child(g.ui.lbl(text, 8, tint.lightened(0.4)))
		pc.visible = false
		add_child(pc)
		return pc

	func _put(c: Control, p: Vector2, h: float):
		c.visible = true
		c.position = room.to_screen(p, room.floor_z(p) + h) - Vector2(c.size.x * 0.5, c.size.y)

	func _process(_dt: float):
		var busy: bool = room.leaving or room.modal != null
		desk.visible = false
		if not busy and room.desk_p != Vector2.INF and int(room.desk_fl) == int(room.fl) and (room.desk_p as Vector2).distance_to(room.player.p) < SEEN * 1.6:
			_put(desk, room.desk_p, 34.0)
		var sh = room.get("shelter")
		shelter.visible = false
		if not busy and sh != null and int(room.fl) == 0 and (sh.p as Vector2).distance_to(room.player.p) < SEEN * 1.6 and not (room.near is Dictionary and room.near.has("shelter")):
			_put(shelter, sh.p, 34.0)
		them.visible = false
		if not busy and room.meet.here() and (room.meet.p as Vector2).distance_to(room.player.p) < SEEN * 2.0:
			_put(them, room.meet.p, 46.0)
		var i := 0
		if not busy and room.crowd != null:
			for n in room.crowd.floors[room.fl]:
				if i < tags.size() and n.has("mate") and str(n.get("state", "")) != "gone" and (n.p as Vector2).distance_to(room.player.p) < SEEN:
					_put(tags[i], n.p, 42.0)
					i += 1
		for k in range(i, tags.size()):
			tags[k].visible = false

## Your crew on the Wristlink's Crew & hire page.
static func section(ui, body: VBoxContainer):
	var g = ui.g
	var l: Array = g.crew.list()
	body.add_child(ui.header("Your crew  %d/%d" % [l.size(), Crew.MOST]))
	if l.is_empty():
		body.add_child(ui.wrap_lbl("Nobody yet. Walk up to people in stations and cities and ask them to join. A few at every station are looking for a ship.", 8, Style.DIM, 420))
		return
	var n: int = g.crew.berths()
	body.add_child(ui.wrap_lbl("This ship has berths for %d." % n if n > 0 else "This ship has no berths, so your crew are at your base.", 8, Style.DIM, 420))
	var seats: int = g.roles.seats()
	if seats > 0:
		var who: Array = g.roles.squad().map(func(c): return str(c.name))
		body.add_child(ui.wrap_lbl("Its bay seats %d for missions on foot. Landing with you: %s." % [seats, ", ".join(who) if not who.is_empty() else "nobody"], 8, Style.DIM, 420))
	var landing: Array = g.roles.squad()
	var gr := Page.grid(ui, 340.0, 3)
	var cw := Page.cell_w(gr)
	var stage := Stage3D.new(g)
	body.add_child(Stage3D.under(stage, gr, true))
	stage.begin()
	for x in l:
		var c: Dictionary = x
		var acts: Array = []
		if (c.pod as Dictionary).is_empty():
			acts = [ui.btn("Stay at base" if bool(c.duty) else "Come aboard", func():
				c.duty = not bool(c.duty)
				ui.refresh(), false, "", 8), ui.btn("First berth", func():
				g.crew.first(int(c.id))
				ui.refresh(), is_same(l[0], c), "The first in the list get the berths", 8)]
			if seats > 0:
				acts.append(ui.btn("Land with me" if c.get("stay", false) else "Stay on ship", func():
					g.roles.keep_aboard(c, not c.get("stay", false))
					ui.refresh(), false, "Who goes along on foot. The seats go to the first in the list", 8))
		var pic := Control.new()
		pic.custom_minimum_size = Vector2(66, 88)
		Card.figure(stage, "m%d" % int(c.id), pic, c)
		gr.add_child(Page.card(ui, cw, {"pic": pic, "px": Vector2(70, 92), "col": Card.col(c), "title": str(c.name), "tag": Card.stars(g.bonds.stars(c)), "sub": "%s. %s." % [str(Gen.JOBS[c.job].name), g.crew.does(str(c.job), g.bonds.stars(c))],
			"lines": [[g.bonds.name_of(c), Card.col(c).lightened(0.3)], [g.crew.where(c) + (". Lands with you" if landing.any(func(x): return is_same(x, c)) else ""), Crew.BAD if not (c.pod as Dictionary).is_empty() or float(c.hurt) > 0.0 else Style.DIM]], "acts": acts}))
	stage.finish()
