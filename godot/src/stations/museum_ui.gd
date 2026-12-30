extends RefCounted
## Reading in your museum (careers/museum.gd): Exhibit, what a display holds
## and where each thing came from, with what is still missing and how to get
## it; Desk, the curator: what you are closest to, how full the hall is, the
## hall's looks, the guest book and what the visitors paid.

const CharPanels := preload("res://src/stations/char_panels.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Stage3D := preload("res://src/ui/stage3d.gd")
const Data := preload("res://src/careers/museum.gd")
const THING := {"lie": "up", "yaw": 0.6, "pitch": 0.38, "room": 0.9, "fit": true, "clip": true}
const LINES := {"stories": "A lamp for every mission. When a story is over, something of it stands here.", "works": "What you do for a living: a bronze plaque for the first, silver at 10, gold at 50.",
	"ships": "One model for every hull you have owned, small to large.", "ores": "A specimen of everything that comes out of rock.",
	"giants": "The last of each kind you beat, as a figure.", "cards": "You keep the card of everyone you beat at Broadside.", "places": "One thing from the casino, a prison and the freight line.",
	"specials": "Each is sold at one great station and nowhere else.", "deep": "One thing from each giant you killed in space.", "relics": "Things nobody has fully explained.",
	"outlaws": "One stand for each of the twelve with a name.", "captains": "Who led the other side when your war ended.", "oruun": "Given, not bought.", "thessil": "Given, not bought. Some of it is alive.", "flags": "From motherships you helped to bring down."}

class Exhibit extends CharPanels.Base:
	var wing := ""                 # "ships:2" and "stories:line": one shelf or group
	var kind := ""

	func _init(game, r, w: String):
		wing = w
		kind = w.get_slice(":", 0)
		super(game, r)

	func accent() -> Color:
		return Data.COL

	func icon_name() -> String:
		return str({"stories": "contracts", "works": "contracts", "thessil": "leaf", "oruun": "leaf", "ores": "ore", "deep": "gem", "ships": "ship", "cards": "play", "flags": "factions", "relics": "gem", "specials": "gem"}.get(kind, "trophy"))

	func leave_text() -> String:
		return "Back to the hall"

	func rebuild():
		var mu = g.museum
		clear()
		var got: Array = mu.mine(wing)
		var all: Array = mu.ids(wing)
		heading(str(mu.title(wing)).to_upper(), "%d of %d" % [got.size(), all.size()])
		box.add_child(para(str(LINES.get(kind, "")), g.ui.C_DIM))
		var st = list_stage()
		st.begin()
		for k in got:
			_have(mu, st, str(k))
		var missing: Array = all.filter(func(k): return not got.has(k))
		if not missing.is_empty():
			box.add_child(Kiosk.caps(g, "Still to come" if kind == "stories" else "Still missing", accent().lightened(0.35)))
			for k in missing:
				_miss(mu, str(k))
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
		var a: Dictionary = mu.about(kind, k)
		var pic := Control.new()
		pic.custom_minimum_size = Vector2(78, 64)
		row([pic, _words([g.ui.lbl(str(a.name), 8, Color.WHITE), para(str(a.text), g.ui.C_TEXT), para(mu.when(kind, k), accent().lightened(0.2))])])
		st.show_item("%s:%s" % [kind, k], pic, str(a.model), THING)

	func _miss(mu, k: String):
		var a: Dictionary = mu.about(kind, k)
		box.add_child(_words([g.ui.lbl(str(a.name), 8, g.ui.C_DIM), para(str(a.how), Color(g.ui.C_DIM, 0.75))]))

class Desk extends CharPanels.Base:
	var tab := "next"

	func accent() -> Color:
		return Data.COL

	func icon_name() -> String:
		return "trophy"

	func leave_text() -> String:
		return "Back to the hall"

	func kiosk_tabs() -> Array:
		return [["next", "What next"], ["hall", "Collection"], ["grow", "Expand"], ["looks", "The hall"], ["book", "Guest book"]]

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
			"next":
				_next(mu)
			"hall":
				_wings(mu)
			"grow":
				_grow(mu)
			"looks":
				_looks(mu)
			"book":
				_book(mu)
		if row_stage != null:
			row_stage.finish()

	func say(text: String):
		box.add_child(para("\"%s\"" % text, g.ui.C_TEXT))

	## What you are closest to: a maker's shelf, a story, a giant.
	func _next(mu):
		say("People ask me about the empty places first. Shall we fill one?")
		var shelf: Array = mu.next_shelf()
		if not shelf.is_empty():
			var w := "ships:%d" % shelf[0]
			var gone: Array = mu.ids(w).filter(func(k): return not mu.has("ships", k))
			_goal("Nearest full shelf: %s, %d of %d" % [mu.title(w), mu.mine(w).size(), mu.ids(w).size()], "vx_ship_" + str(gone[0]), "Next: %s. %s" % [mu.name_of("ships", str(gone[0])), str(mu.about("ships", str(gone[0])).how)])
		var tale: String = mu.next_story()
		if tale != "":
			var c: Array = mu.chapters(tale)
			_goal("Story: %s, %d of %d missions" % [mu.name_of("stories", tale), c[0], c[1]], str(Data.STORY_MODEL[tale]), str(mu.about("stories", tale).text))
		var beast: String = mu.next_giant()
		if shelf.is_empty() and tale == "" and beast == "":
			box.add_child(para("I can't, as it happens. Every ship, story and giant I know the way to is in its place.", g.ui.C_TEXT))
		if beast != "":
			var why: String = mu.hunt_lock()
			_goal("Empty stand: %s" % mu.name_of("giants", beast), str(Data.DEEP[beast].model), "Hedda knows where to find it.")
			action("Ask Hedda for the hunt" if why == "" else why, func():
				if mu.ask_hedda():
					g.audio.play("contract", Vector2.ZERO)
					g.notify("Hedda has the %s for you. See Contracts" % mu.name_of("giants", beast), accent())
				rebuild(), why != "")

	func _goal(head: String, model: String, text: String):
		var pic := Control.new()
		pic.custom_minimum_size = Vector2(78, 64)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		v.add_child(g.ui.lbl(head, 8, Color.WHITE))
		v.add_child(para(text, g.ui.C_TEXT))
		row([pic, v])
		list_stage().show_item(head, pic, model, THING)

	func _wings(mu):
		for w in mu.wings():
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
		box.add_child(para("%d visitors in the hall. They pay ₢%s an hour, more as it fills, and the till holds two hours of it." % [mu.visitors(), g.fmt(mu.rate())], g.ui.C_DIM))
		action("Collect ₢%s" % g.fmt(n) if n >= 1.0 else "The till is empty", func():
			if mu.collect() >= 1.0:
				g.audio.play("purchase", Vector2.ZERO)
			rebuild(), n < 1.0)

	## The hall's expansions, in the order they are bought.
	func _grow(mu):
		var n: int = mu.size()
		say("There is nothing left to build. I walk round it in the evenings." if n >= Data.STEPS.size() else "The builders say nothing on the shelves gets broken. I have asked them twice.")
		for i in range(Data.STEPS.size()):
			var e: Dictionary = Data.STEPS[i]
			_goal("%s, %s" % [str(e.name), "built" if i < n else "₢%s" % g.fmt(float(e.cost))], str(e.model), "%s Visitors pay %d%% more than in the first hall." % [str(e.text), roundi((float(e.pay) - 1.0) * 100.0)])
			if i == n:
				var fee: float = mu.price(i) - float(e.cost)
				if fee > 0.0:
					box.add_child(para("The hall moves to the middle of the base and your other rooms move round it. The builders charge ₢%s for that, once." % g.fmt(fee), accent()))
				var why: String = mu.grow_lock()
				action("Build it for ₢%s" % g.fmt(mu.price(i)) if why == "" else why, func():
					if mu.grow():
						g.audio.play("upgrade", Vector2.ZERO)
						g.notify("Your museum has grown: %s" % str(e.name), accent())
						close()
						room.museum_grown.call_deferred(), why != "")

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
