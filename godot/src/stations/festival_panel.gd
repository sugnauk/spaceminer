extends "res://src/stations/char_panels.gd".Base
## The host and the stalls of a festival (stations/festivals.gd): the work it
## needs, what the stalls sell, how big it has grown and what that brings. tab
## "wish" is the lantern stand's own page, without the others.

const Kiosk := preload("res://src/ui/kiosk.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Ware := preload("res://src/ui/item_view.gd")
const Personal := preload("res://src/onfoot/personal.gd")
const HINT := {"fguests": "Flying, not fighting, mostly", "ffetch": "Pays by how much arrives whole", "flights": "Flying: no stops, no fighting", "farrive": "A fight, in waves"}
const HELLO := {
	"song": ["You came in on the beat. That is a good sign. Everything here is carried by somebody, and we are short of somebodies.",
		"Listen to them. An hour ago half of them would not stand next to each other.", "I have stopped conducting. They do not need me. Do not tell them that I know.",
		"There you are. Put your hand on the rail. That is them, all the way down to the docks."],
	"bloom": ["Hello! Mind the bucket. She's in, she's watered, and she won't look at anybody. We need more hands and a great many more guests.",
		"She's moving! It's the company, you know. A bloom like this opens for people.", "Look up. No, higher. Isn't she something? Sorry about your boots.",
		"All the way open. I've run out of things to fuss about. Sit down with me for a minute."]}

var kind := "song"
var tab := "work"
var play

func _init(game, r, k: String, t := "work", p = null):
	kind = k
	tab = t
	play = p
	super(game, r)

func leave_text() -> String:
	return "Leave"

func accent() -> Color:
	return g.festivals.COL[kind] if g != null else Style.NEON

func icon_name() -> String:
	return "jobs"

func standing() -> String:
	var race: String = g.festivals.RACE[kind]
	return "%s: %s" % [str(g.kith.RACES[race].short), g.kith.rank_name(race)]

func kiosk_tabs() -> Array:
	return [] if tab == "wish" else [["work", "WORK"], ["stall", "STALLS"], ["you", "THE FESTIVAL"]]

func kiosk_tab() -> String:
	return tab

func pick_tab(k: String):
	tab = k
	rebuild()

func _caps(text: String):
	box.add_child(Kiosk.caps(g, text, accent().lightened(0.25)))

func live() -> bool:
	return g.festivals.at_world(int(g.S.current)) == kind

func rebuild():
	clear()
	var f = g.festivals
	if tab == "wish":
		heading("A LANTERN", str(f.NAMES[kind]))
		_wish()
		return
	heading(str(f.HOST[kind]).to_upper() if tab != "stall" else "FESTIVAL STALLS", "%s, %s" % [str(f.NAMES[kind]), f.when_text() if live() else "over"])
	if not live():
		box.add_child(para("It is over. They are packing up, slowly, so that they don't have to stop talking.", Style.TEXT))
		return
	match tab:
		"stall":
			_stall()
		"you":
			_you()
		_:
			_work()

func _bar():
	var f = g.festivals
	var l: int = f.level()
	_caps("%s · %s" % [str(f.LEVEL_NAMES[l]).to_upper(), f.to_next().to_upper() if f.to_next() != "" else "AS BIG AS IT GETS"])
	var b := ProgressBar.new()
	b.max_value = float(f.LEVELS[-1])
	b.value = minf(b.max_value, float(f.cur().help))
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, 10)
	b.modulate = accent().lightened(0.2)
	box.add_child(b)

func _work():
	var f = g.festivals
	var race: String = f.RACE[kind]
	box.add_child(para(str(HELLO[kind][f.level()]), Style.TEXT))
	var own: String = f.story_line(kind)
	if own != "":
		box.add_child(para(own, Style.TEXT))
	_bar()
	if f.prize_waits():
		_caps("FOR YOU")
		_piece(str(f.PRIZE[kind]), true)
		return
	_caps("WORK")
	var why: String = g.kith.shut(race)
	if why != "":
		box.add_child(para("They are glad you came, but they have no work for you. %s." % why, Style.DIM))
		return
	var list: Array = g.fjobs.offers()
	if list.is_empty():
		box.add_child(para("You have all of it already. They are waiting for you out there.", Style.DIM))
	for o in list:
		_slip(o)

## A bar right under what it is for, in the list.
func _bar_in(text: String, cb: Callable, why := ""):
	var b := Kiosk.action_bar(g, text, cb, accent(), "", why == "", why != "", why)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(b)
	if why != "":
		box.add_child(para(why, Style.BAD))

func _slip(o: Dictionary):
	var lock: String = g.jobs.lock_text(o)
	var nm: String = g.fjobs.title(o)
	box.add_child(para("%s: %s." % [nm, str(o.text)], Style.WHITE))
	var bits: Array = [str(g.jobs.TIER_NAMES[int(o.tier)]), str(HINT[str(o.kind)]), g.jobs.odds_text(o)].filter(func(x): return x != "")
	box.add_child(para(" · ".join(bits), Style.DIM))
	_bar_in("Take it: %s" % g.ui.job_reward_text(o, true), func():
		var why: String = g.fjobs.take(o)
		if why != "":
			g.notify(why, Style.BAD)
			return
		g.audio.play("or_bell", Vector2.ZERO, -4.0)
		rebuild(), lock)

func _stall():
	var f = g.festivals
	box.add_child(para("Only here, and only while it lasts.", Style.TEXT))
	_caps("TO EAT, ON THE HOUSE" if f.level() >= 1 else "TO EAT")
	for k in f.DISHES[kind]:
		var d: Dictionary = g.personal.FOODS[k]
		var pic = Ware.new(g, "vx_int_food_" + str(k), {}, Vector2(300, 92))
		box.add_child(pic)
		var p: float = f.dish_price(k)
		box.add_child(para("%s: %s, for %d minutes on foot." % [str(d.name), Personal.food_text(d), int(d.mins)], Style.WHITE))
		var short: bool = float(g.S.credits) < p
		_bar_in("Eat it: %s" % ("on the house" if p <= 0.0 else g.fmt(p) + " CR"), func():
			if f.eat(k):
				g.audio.play("purchase", Vector2.ZERO, -4.0)
				g.notify("%s: %s" % [str(d.name), Personal.food_text(d)], accent())
			rebuild(), "You can't pay for it" if short else "")
	_caps("TO TAKE HOME, AT HALF PRICE" if f.level() >= 2 else "TO TAKE HOME")
	for k in f.PIECES[kind]:
		_piece(k, false)

func _piece(k: String, prize: bool):
	var f = g.festivals
	var d: Dictionary = f.DECOR[k]
	box.add_child(Ware.new(g, "vx_" + k, {}, Vector2(300, 130)))
	var n: int = g.decor.total(k)
	box.add_child(para("%s. %s%s" % [str(d.name), str(d.desc), " You have %s." % ("one" if n == 1 else str(n)) if n > 0 else ""], Style.WHITE))
	if prize:
		action("Take it home", func():
			if f.take_prize():
				g.audio.play("or_ring", Vector2.ZERO, -2.0)
			rebuild())
		return
	var p: float = f.piece_price(k)
	var short: bool = float(g.S.credits) < p
	_bar_in("Buy it: %s CR" % g.fmt(p), func():
		if g.decor.buy(k):
			g.audio.play("purchase", Vector2.ZERO, -4.0)
			g.notify("%s is yours. Place it in your ship or your base" % str(d.name), accent())
		rebuild(), "You can't pay for it" if short else "")

func _you():
	var f = g.festivals
	box.add_child(para({"song": "The Oruun carry their choir from station to station, two days at each. Anybody may sing. Nobody has ever been asked to stop.",
		"bloom": "The Great Bloom only opens in company, so the Thessil take her where the people are, two days at each station."}[kind], Style.TEXT))
	_bar()
	for i in range(1, 4):
		var what: String = ["", "Dishes are on the house", "The stalls sell to you at half price", "They give you %s" % str(f.DECOR[f.PRIZE[kind]].name)][i]
		box.add_child(para("%s%s: %s." % ["✓  " if f.level() >= i else "", str(f.LEVEL_NAMES[i]), what], Style.GOOD if f.level() >= i else Style.DIM))
	_caps("WHAT HELPS")
	var rows: Array = [["Being here", "visit"], ["Singing a line back to the choir", "song"] if kind == "song" else ["Bringing her the pollen", "bloom"]]
	if kind == "song":
		rows.append(["Letting a lantern go", "lantern"])
	rows.append(["Work for the festival", "job"])
	for r in rows:
		var n: int = f.times(r[1])
		var top: int = f.MOST[r[1]]
		box.add_child(para("%s%s, %d each: %d of %d." % ["✓  " if n >= top else "", r[0], int(f.HELP[r[1]]), n, top], Style.GOOD if n >= top else Style.WHITE))
	box.add_child(Ware.new(g, "vx_" + str(f.PRIZE[kind]), {}, Vector2(300, 150)))

func _wish():
	box.add_child(para("They are blown on the last night before the journey, one for everybody they hope will come. Hold it until it pulls. What is it for?", Style.TEXT))
	for i in range(play.WISHES.size()):
		var w: Array = play.WISHES[i]
		action(str(w[0]), func():
			play.let_go(i)
			g.notify(str(w[1]), accent())
			closed.emit()
			queue_free(), false, "", true)
