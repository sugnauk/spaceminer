extends "res://src/stations/char_panels.gd".Base
## The Envoy's desk: work for one of the peaceful races, how far they trust you
## and what they have left for you there. The rules are factions/kith.gd.

const Kiosk := preload("res://src/ui/kiosk.gd")
const Page := preload("res://src/ui/page_kit.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Ware := preload("res://src/ui/item_view.gd")
const HINT := {"bells": "Pays by how many arrive whole", "choir": "Stay in their song and your shields come back", "hush": "No marker: listen for it", "tune": "Flying, not fighting, mostly",
	"sow": "Extra pay if you never stop", "rounds": "Pays by how many you reach in time", "herd": "Flying, not fighting, mostly", "blight": "Pays by how much of the garden is left",
	"cradle": "A fight, then steady hands", "pitch": "Flying, mostly", "verse": "The prototype is on your ship for this one",
	"iron": "No marker: three contacts, one tug", "feed": "Slow and steady", "proof": "A fight, in three waves"}
## What each envoy says: when they have nothing for you, when a gift waits, and
## to a stranger, a guest, a friend and a partner. busy: your first job isn't done yet.
const SAY := {
	"oruun": {"shut": "I will not ask you to leave. But I have nothing for you while things are as they are. %s.",
		"gift": "Before we talk about work. Look what they have left here for you.",
		"hello": ["You have come up five decks to ask if we need help. Most people ask what we sell. Sit. There is one small thing.",
			"Our guest. Glimmer is behaving, I hope. If it hums at night, hum back.",
			"Friend. The kitchen has kept you a bowl. Work first, or soup first?",
			"Partner. They still hum your approach in the workshop, a little flat. Sit. The bowl is already warm.",
			"Kin. You do not need a reason to come up here, you know. But I have three."],
		"first": "THE FIRST DELIVERY", "busy": "The bells are in your hold already. Bring them home whole and come back."},
	"thessil": {"shut": "Sit, have some water, it's a long way up. But I can't give you work while things are as they are. %s.",
		"gift": "Work can wait a minute. This has been leaning towards the door since you docked.",
		"hello": ["Mind the pots. You're the pilot who asked? Good. I have a bag of seeds and a line of dead rocks, and nobody here who flies fast enough.",
			"There you are. Is Sprig eating? It'll tell you it isn't. Don't believe it.",
			"Friend. Sit in the warm corner, it's yours. I've got sick crews, lost pods and a garden in trouble. Pick one.",
			"Partner. Mind the new shoots by your chair, they grow towards you now. So. Who needs us today?",
			"Kin! Sit, sit. Have you eaten? You haven't eaten. The work can wait until you've eaten."],
		"first": "THE FIRST SOWING", "busy": "You have the seeds already. Fly close, fly fast, and come back and tell me."}}

var race := "oruun"
var tab := "work"

func _init(game, r, who := "oruun"):
	race = who
	tab = "gifts" if not game.kith.waiting(who).is_empty() and game.kith.shut(who) == "" else "work"
	super(game, r)

## The card on the desk (shop_items.gd kind "kith").
static func fill_info(g, d: Dictionary, item: Dictionary):
	var k: Dictionary = g.kith.RACES[str(item.key)]
	d.name = "%s's desk" % str(k.envoy)
	d.desc = "Work for the %s, and where you stand with them: %s." % [str(k.short), g.kith.rank_name(str(item.key))]
	if not g.kith.waiting(str(item.key)).is_empty():
		d.desc = "Something is waiting here for you."
	d.verb = "Sit down"
	d.model = ""
	d.info_only = true

func leave_text() -> String:
	return "Leave the desk"

func accent() -> Color:
	return g.kith.RACES[race].col if g != null else Color("#c79bff")

func icon_name() -> String:
	return "jobs"

func standing() -> String:
	return "%s: %s" % [str(g.kith.RACES[race].short), g.kith.rank_name(race)]

func kiosk_tabs() -> Array:
	return [["work", "WORK"], ["gifts", "THEIR GIFTS"], ["you", "TRUST"]]

func kiosk_tab() -> String:
	return tab

func pick_tab(k: String):
	tab = k
	rebuild()

func _caps(text: String):
	box.add_child(Kiosk.caps(g, text, accent().lightened(0.25)))

func rebuild():
	clear()
	var r: Dictionary = g.kith.RACES[race]
	heading(str(r.envoy).to_upper(), "Speaks for %s" % str(r.name))
	match tab:
		"gifts":
			_gifts()
		"you":
			_you()
		_:
			_work()

func _greeting() -> String:
	var why: String = g.kith.shut(race)
	if why != "":
		return str(SAY[race].shut) % why
	if not g.kith.waiting(race).is_empty():
		return str(SAY[race].gift)
	return str(SAY[race].hello[g.kith.trust(race)])

func _work():
	box.add_child(para(_greeting(), Style.TEXT))
	if g.kith.shut(race) != "":
		return
	_project()
	_story()
	var list: Array = g.kith.offers(race)
	_caps(str(SAY[race].first) if g.kith.trust(race) == 0 else "WORK")
	if list.is_empty():
		box.add_child(para(str(SAY[race].busy) if g.kith.trust(race) == 0 else "Nothing just now. Come back in a while.", Style.DIM))
	for o in list:
		_slip(o)

## One mission on the desk, with the button that takes it.
func _slip(o: Dictionary):
	var lock: String = g.jobs.lock_text(o)
	var nm := str(g.jobs.KIND_NAMES[o.kind])
	box.add_child(para("%s: %s." % [nm, str(o.text)], Style.WHITE))
	var bits: Array = [str(g.jobs.TIER_NAMES[int(o.tier)]), str(HINT.get(str(o.kind), "")), g.jobs.odds_text(o)].filter(func(x): return x != "")
	box.add_child(para(" · ".join(bits), Style.DIM))
	action("%s: %s" % [nm, g.ui.job_reward_text(o, true)], func():
		var why: String = g.kith.take(race, o)
		if why != "":
			g.notify(why, Style.BAD)
			return
		g.audio.play("or_bell", Vector2.ZERO, -4.0)
		rebuild(), lock != "", lock, lock == "").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

## The joint project with a human ship maker, while it runs.
func _project():
	var i: int = g.kith.project(race)
	if i < 0:
		return
	g.kith.news.erase(race)      # you have heard it now
	var pr: Dictionary = g.kith.PROJECT[race]
	_caps("THE JOINT PROJECT · %d OF 3" % (i + 1))
	box.add_child(para("%s, with %s of %s." % [str(pr.title), str(pr.who), str(pr.maker)], Style.DIM))
	box.add_child(para(str(pr.steps[i].say), Style.TEXT))
	var o: Dictionary = g.kith.plan(race)
	if o.is_empty():
		box.add_child(para("You have this one already. They are waiting for you out there.", Style.DIM))
	else:
		_slip(o)

## Their story aboard the Fermata, once you are a Partner (careers/story.gd).
func _story():
	var k := str(g.kith.RACES[race].chain)
	if not g.story.is_open(k):
		return
	_caps("%s · %d OF %d" % [str(g.story.def(k).name).to_upper(), mini(int(g.story.rec(k).step) + 1, g.story.length(k)), g.story.length(k)])
	if not g.story.pending(k).is_empty():
		box.add_child(para("They are waiting for your answer. It is in your Contracts.", Style.DIM))
		return
	for o in g.S.contracts.offers:
		if str(o.get("story", "")) == k:
			_story_slip(o)
			return
	box.add_child(para("You have this one already. They are waiting for you out there.", Style.DIM))

func _story_slip(o: Dictionary):
	var lock: String = g.jobs.lock_text(o)
	if lock == "":
		lock = g.story.offer_lock(o)
	box.add_child(para(str(o.brief), Style.TEXT))
	box.add_child(para("%s." % str(o.text), Style.WHITE))
	action("%s: %s" % [str(g.story.step_def(o).name), g.ui.job_reward_text(o, true)], func():
		if g.economy.accept(int(o.id)):
			g.audio.play("or_bell", Vector2.ZERO, -4.0)
		rebuild(), lock != "", lock, lock == "").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _gifts():
	box.add_child(para("They sell none of this. It goes to people they trust, and they don't ask for it back.", Style.TEXT))
	var r: Dictionary = g.kith.RACES[race]
	var wait: Array = g.kith.waiting(race)
	var order: Array = r.gifts.keys()      # what waits for you first
	order.sort_custom(func(a, b): return a < b if wait.has(str(r.gifts[a])) == wait.has(str(r.gifts[b])) else wait.has(str(r.gifts[a])))
	for t in order:
		var k := str(r.gifts[t])
		var it: Dictionary = g.kith.GIFTS[k]
		var mine: bool = g.kith.has(k)
		_caps("%s · %s" % [str(it.name).to_upper(), "YOURS" if mine else ("FOR YOU" if wait.has(k) else "FOR A %s" % str(g.kith.NAMES[int(t)]).to_upper())])
		var pic = Ware.new(g, str(it.model), {}, Vector2(300, 130))
		pic.modulate = Color.WHITE if mine or wait.has(k) else Color(0.55, 0.5, 0.65)
		box.add_child(pic)
		box.add_child(para(str(it.text), Style.WHITE if mine or wait.has(k) else Style.DIM))
		if wait.has(k):
			var why: String = g.kith.shut(race)
			action(str(it.how), func():
				if g.kith.give(race, k):
					g.audio.play("or_ring", Vector2.ZERO, -2.0)
					g.notify("%s is yours" % str(it.name), accent())
				rebuild(), why != "", why)

func _you():
	var r: Dictionary = g.kith.RACES[race]
	box.add_child(Page.face(str(r.envoy), "singer", "concord", 12))
	var t: int = g.kith.trust(race)
	_caps("%s: %s" % [str(r.name).to_upper(), g.kith.rank_name(race).to_upper()])
	box.add_child(para(g.kith.next_text(race) + ".", Style.WHITE))
	for i in range(1, 5):
		var gift := str(r.gifts.get(i, ""))
		var what: String = ("they give you the %s" % str(g.kith.GIFTS[gift].name)) if gift != "" else "one of the family, with %s of your own" % str(r.ships)
		if i == 3:
			what = "%s, and %s" % [str(r.partner), what]
		box.add_child(para("%s%s: %s." % ["✓  " if t >= i else "", str(g.kith.NAMES[i]), what], Style.GOOD if t >= i else Style.DIM))
	box.add_child(para("Friends also get %s ships beside them on some jobs. Failing their work costs trust, firing on one of their ships costs a great deal more, and nobody at war with the Concord sits at this desk." % str(r.short), Style.DIM))
