extends RefCounted
## Reading in your museum (careers/museum.gd): Exhibit, what a display holds
## and where each thing came from, with what is still missing and how to get
## it; Desk, the curator: how full the hall is, the next bone to dig for, the
## hall's looks, the guest book and what the visitors paid.

const CharPanels := preload("res://src/stations/char_panels.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Stage3D := preload("res://src/ui/stage3d.gd")
const Data := preload("res://src/careers/museum.gd")
const THING := {"lie": "up", "yaw": 0.6, "pitch": 0.38, "room": 0.9, "fit": true, "clip": true}
const LINES := {"bones": "It swam in seas that dried up before anybody was there to name them. Parts drawn in light are still in the ground.",
	"ships": "One model for every hull you have owned.", "ores": "A specimen of everything that comes out of rock.",
	"giants": "The last of each kind you beat, as a figure.", "cards": "You keep the card of everyone you beat at Broadside.",
	"specials": "Each is sold at one great station and nowhere else.", "fossils": "Small finds from the digs.", "relics": "Things nobody has fully explained.",
	"oruun": "Given, not bought.", "thessil": "Given, not bought. Some of it is alive.", "flags": "From motherships you helped to bring down."}

class Exhibit extends CharPanels.Base:
	var wing := ""

	func _init(game, r, w: String):
		wing = w
		super(game, r)

	func accent() -> Color:
		return Data.COL

	func icon_name() -> String:
		return str({"thessil": "leaf", "oruun": "leaf", "ores": "ore", "fossils": "ore", "ships": "ship", "cards": "play", "flags": "factions", "relics": "gem", "specials": "gem"}.get(wing, "trophy"))

	func leave_text() -> String:
		return "Back to the hall"

	func rebuild():
		var mu = g.museum
		clear()
		var got: Array = mu.mine(wing)
		var all: Array = mu.ids(wing)
		heading(str(Data.WINGS[wing]).to_upper(), "%d of %d" % [got.size(), all.size()])
		box.add_child(para(str(LINES.get(wing, "")), g.ui.C_DIM))
		var st = list_stage()
		st.begin()
		for k in got:
			_have(mu, st, str(k))
		var missing: Array = all.filter(func(k): return not got.has(k))
		if not missing.is_empty():
			box.add_child(Kiosk.caps(g, "Still missing", accent().lightened(0.35)))
			# a hundred hulls is a long list: the rest is a number
			for k in missing.slice(0, 8 if wing == "ships" else missing.size()):
				_miss(mu, str(k))
			if wing == "ships" and missing.size() > 8:
				box.add_child(para("And %d more hulls" % (missing.size() - 8), g.ui.C_DIM))
		st.finish()

	func _words(parts: Array) -> VBoxContainer:
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		v.add_theme_constant_override("separation", 1)
		for p in parts:
			v.add_child(p)
		return v

	func _have(mu, st, k: String):
		var a: Dictionary = mu.about(wing, k)
		var pic := Control.new()
		pic.custom_minimum_size = Vector2(78, 64)
		row([pic, _words([g.ui.lbl(str(a.name), 8, Color.WHITE), para(str(a.text), g.ui.C_TEXT), para(mu.when(wing, k), accent().lightened(0.2))])])
		st.show_item("%s:%s" % [wing, k], pic, str(a.model), THING)

	func _miss(mu, k: String):
		var a: Dictionary = mu.about(wing, k)
		box.add_child(_words([g.ui.lbl(str(a.name), 8, g.ui.C_DIM), para(str(a.how), Color(g.ui.C_DIM, 0.75))]))

class Desk extends CharPanels.Base:
	var tab := "dig"

	func accent() -> Color:
		return Data.COL

	func icon_name() -> String:
		return "trophy"

	func leave_text() -> String:
		return "Back to the hall"

	func kiosk_tabs() -> Array:
		return [["dig", "The leviathan"], ["hall", "Collection"], ["looks", "The hall"], ["book", "Guest book"]]

	func kiosk_tab() -> String:
		return tab

	func pick_tab(id: String):
		tab = id
		rebuild()

	func rebuild():
		var mu = g.museum
		clear()
		heading(Data.CURATOR.to_upper(), "Curator. %d%% of the hall is filled" % roundi(100.0 * mu.share()))
		if row_stage != null:
			row_stage.begin()
		match tab:
			"dig":
				_dig(mu)
			"hall":
				_wings(mu)
			"looks":
				_looks(mu)
			"book":
				_book(mu)
		if row_stage != null:
			row_stage.finish()

	func say(text: String):
		box.add_child(para("\"%s\"" % text, g.ui.C_TEXT))

	func _dig(mu):
		var got: int = mu.mine("bones").size()
		var k: String = mu.next_bone()
		if k == "":
			say("Nine parts, and not one missing. I have worked here a long time for a robot, and I still come in early to look at it.")
			return
		var m: Dictionary = mu.digging()
		var pic := Control.new()
		pic.custom_minimum_size = Vector2(0, 150)
		pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var st = list_stage()
		box.add_child(pic)
		st.show_item("bone", pic, "vx_mu_bone_" + k, THING.merged({"base": true, "spin": 0.25}, true))
		box.add_child(Kiosk.caps(g, "Next: %s" % str(Data.BONES[k].name), accent().lightened(0.35)))
		if not m.is_empty():
			say("The radar will show three echoes in the ground. One is ours. Dig at each until you find it, and mind the animals.")
			box.add_child(para("Land at %s on %s" % [str(m.site), g.sites.body_name(g.sites.site(str(m.site_key)))], accent().lightened(0.2)))
		else:
			say(str(Data.BONES[k].lead))
			var s: Dictionary = mu.place(k)
			if not s.is_empty():
				box.add_child(para("%s, %s" % [str(s.name), g.sites.body_name(s)], accent().lightened(0.2)))
		box.add_child(para("%d of %d parts are on the stage" % [got, Data.BONES.size()], g.ui.C_DIM))
		var why: String = mu.dig_lock()
		action("Take the job" if why == "" else why, func():
			if mu.start_dig():
				g.audio.play("contract", Vector2.ZERO)
				g.notify("New job: dig for the %s" % str(Data.BONES[k].name).to_lower(), accent())
			else:
				g.notify("There is nowhere to land for that yet", g.ui.C_DIM)
			rebuild(), why != "")

	func _wings(mu):
		for w in Data.WINGS:
			var n: int = mu.mine(w).size()
			var goal: int = mu.goal(w)
			var full: bool = n >= goal
			var name_: Label = g.ui.lbl(str(Data.WINGS[w]), 8, Color.WHITE if n > 0 else g.ui.C_DIM)
			name_.custom_minimum_size.x = 130
			var b = g.ui.bar(80, 6, accent() if full else accent().darkened(0.25))
			b.value = clampf(n / float(goal), 0.0, 1.0)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var num: Label = g.ui.lbl("%d / %d" % [n, goal], 8, accent().lightened(0.3) if full else g.ui.C_DIM)
			num.custom_minimum_size.x = 44
			num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row([name_, b, num])
		_till(mu)

	func _till(mu):
		var n: float = floorf(float(mu.st().till))
		box.add_child(HSeparator.new())
		box.add_child(para("%d visitors in the hall. They pay %s CR an hour, more as it fills, and the till holds two hours of it." % [mu.visitors(), g.fmt(mu.rate())], g.ui.C_DIM))
		action("Collect %s CR" % g.fmt(n) if n >= 1.0 else "The till is empty", func():
			if mu.collect() >= 1.0:
				g.audio.play("purchase", Vector2.ZERO)
			rebuild(), n < 1.0)

	func _looks(mu):
		say("I can have the painters in and out before the next group arrives.")
		for k in Data.LOOKS:
			var on: bool = str(mu.st().look) == k
			var b: Button = Kiosk.list_row(g, str(Data.LOOKS[k]), "On the walls now" if on else "Free", g.ui.C_DIM, accent(), on, func():
				if mu.set_look(k):
					g.audio.play("tick", Vector2.ZERO)
					if room.get("museum") != null:
						room.museum.wear(k)
				rebuild())
			if g.touch:
				b.custom_minimum_size.y = 48
			box.add_child(b)

	func _book(mu):
		for e in mu.guest_book():
			box.add_child(para("\"%s\"" % str(e[0]), g.ui.C_TEXT))
			box.add_child(para(str(e[1]), accent().lightened(0.2)))
			box.add_child(HSeparator.new())
