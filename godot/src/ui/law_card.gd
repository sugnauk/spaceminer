extends CanvasLayer
## Law notices: the cards that pop up when the law takes an interest in you.
## A fine, a warrant, police on the way, hunters, a scan and what it found, an
## arrest. One at a time at the top centre, in flight and on foot, under the
## comms card (event_prompt.gd) when both are up. law.gd and contraband.gd
## push them:
##   g.law_card.push({"id": "fine", "icon": "ore", "col": Style.GOLD, "cap": "Kepler Reach",
##       "title": "Fined 360 CR", "body": "...", "from": 0, "to": 2, "facts": [[icon, text]],
##       "goods": {good: units}, "photo": true, "secs": 6.0, "alarm": true})
## from / to show the wanted badges and light the new ones one by one. A card
## with the id of one already waiting takes its place. Every card also goes in
## the notification log. The scan and the records hack are live: they follow
## contraband.scan_t and law.hack_t.

const Style := preload("res://src/ui/ui_style.gd")
const HudKit := preload("res://src/ui/hud_kit.gd")
const Law := preload("res://src/ui/law_kit.gd")
const Page := preload("res://src/ui/page_kit.gd")

const W := 430.0
const QUICK := 2.6            # a card's time on screen while others wait
const MAX_QUEUE := 5
const FLIGHT_LAYER := 6
const SCENE_LAYER := 63       # over the on-foot scenes (60), under the Wristlink

var g
var root: Control
var card: PanelContainer
var fuse: Control             # the bar along the bottom
var stars: HBoxContainer
var queue: Array = []
var cur := {}
var t := 0.0
var live := ""                # "scan" or "hack" while one is running

func _init(game):
	g = game
	layer = FLIGHT_LAYER
	name = "LawCard"

func _ready():
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if g.ui != null and g.ui.get("theme_res") != null:
		root.theme = g.ui.theme_res
	add_child(root)

func clear():
	queue.clear()
	cur = {}
	live = ""
	_drop()

func showing() -> String:
	return str(cur.get("id", ""))

func push(d: Dictionary):
	if g.ui != null:
		var note := str(d.get("title", "")) + (": " + str(d.body) if str(d.get("body", "")) != "" else "")
		g.ui.log_note(note, Style.cool(d.get("col", Style.CYAN)))
	for i in range(queue.size()):
		if str(queue[i].id) == str(d.id):
			queue[i] = d
			return
	queue.append(d)
	if queue.size() > MAX_QUEUE:
		queue.pop_front()

func _drop():
	if card != null:
		root.remove_child(card)
		card.queue_free()
		card = null
	stars = null

func _process(dt: float):
	if g.S.is_empty() or g.ui == null:
		return
	layer = SCENE_LAYER if g.get("scenes") != null and g.scenes.in_mode() else FLIGHT_LAYER
	var s: float = g.ui.ui_scale
	root.scale = Vector2.ONE * s
	root.size = get_viewport().get_visible_rect().size / s
	root.visible = not g.ui.blocking() and not _window_up() and not (g.get("scenes") != null and g.scenes.busy())
	if not root.visible:
		return            # nothing runs out while you can't see it
	_live()
	if live == "" and not cur.is_empty():
		t += dt
		if t >= (QUICK if not queue.is_empty() and not cur.get("hold", false) else float(cur.get("secs", 6.0))):
			cur = {}
			_drop()
	if live == "" and cur.is_empty() and not queue.is_empty():
		_show(queue.pop_front())
	if card == null:
		return
	if fuse != null and live == "":
		fuse.value = 1.0 - t / float(cur.get("secs", 6.0))
		fuse.queue_redraw()
	if stars != null:
		var a := int(cur.get("from", 0))
		var n := clampi(a + int((t - 0.35) / 0.22) + 1, a, int(cur.to)) if t > 0.35 else a
		if int(stars.get_meta("n", -1)) != n:
			Law.set_badges(stars, n, 3, cur.col)
			if n > a and g.audio != null and not g.smoke:
				g.audio.play("tick", Vector2.ZERO)
	_place()

func _window_up() -> bool:
	if g.get("wristlink") != null and g.wristlink.is_open():
		return true
	return g.ui.win != null and g.ui.win.is_visible_in_tree()

func _place():
	var y := top_y(g)
	var ev = g.get_node_or_null("EventPrompt")
	if ev != null and ev.card != null and ev.card.visible:
		y = ev.card.position.y + ev.card.size.y + 10.0
	elif g.get("scenes") != null and g.scenes.in_mode():
		y = 64.0
	card.reset_size()
	var x := (root.size.x - card.size.x) * 0.5
	# beside an open counter, not over it
	var room = g.scenes.mode_node if g.get("scenes") != null and g.scenes.in_mode() else null
	var md = room.get("modal") if room != null and is_instance_valid(room) else null
	if md != null and is_instance_valid(md) and md.get("frame") != null:
		x = maxf(8.0, minf(x, md.frame.global_position.x / root.scale.x - card.size.x - 12.0))
	if cur.get("photo", false):
		x = 16.0             # a tall card: to the left, clear of you
		y = 148.0
	card.position = Vector2(round(x), y)

## Where cards start in flight: under the location and the crime chip.
static func top_y(game) -> float:
	var y := 112.0
	var hud = game.ui.get("w_hud")
	if hud != null and hud.crime != null and hud.crime.is_visible_in_tree():
		y = maxf(y, hud.crime.get_global_rect().end.y / game.ui.ui_scale + 8.0)
	return y

func _show(d: Dictionary):
	cur = d
	t = 0.0
	_build(d)
	if d.get("alarm", false):
		if g.audio != null and not g.smoke:
			g.audio.play("alert", Vector2.ZERO)
		g.flash(d.col, 0.25)
	if not g.settings.get("motion", false):
		card.modulate.a = 0.0
		card.create_tween().tween_property(card, "modulate:a", 1.0, 0.18)

func _build(d: Dictionary):
	_drop()
	var ui = g.ui
	var c: Color = d.col
	card = PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", HudKit.Kit.card_box(c))
	root.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	card.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	var pw := 96.0 if d.get("photo", false) else 64.0
	if d.get("photo", false):
		h.add_child(Law.mugshot(g, Vector2(96, 116), str(d.get("plate", "")), c))
	else:
		h.add_child(Page.plate(Style.icon_rect(str(d.icon), 4, c), c, Vector2(64, 64)))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 1)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tv)
	var iw := W - pw - 14.0
	tv.add_child(HudKit.Kit.caps(ui, str(d.get("cap", "")).to_upper(), c.lerp(Color.WHITE, 0.3)))
	var tl: Label = ui.title_lbl(str(d.title).to_upper(), 16, Color.WHITE)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.custom_minimum_size.x = iw
	tv.add_child(tl)
	if str(d.get("body", "")) != "":
		tv.add_child(ui.wrap_lbl(str(d.body), 8, Style.TEXT, iw))
	if d.has("to"):
		stars = Law.badges(int(d.get("from", 0)), 3, c)
		tv.add_child(stars)
	if not (d.get("goods", {}) as Dictionary).is_empty():
		var gf := Law.goods(g, d.goods)
		if d.has("goods_cap"):
			var gl: Label = HudKit.Kit.caps(ui, str(d.goods_cap).to_upper(), Style.DIM)
			gf.add_child(gl)
			gf.move_child(gl, 0)
		v.add_child(gf)
	if not (d.get("crimes", []) as Array).is_empty():
		var f := Page.flow()
		f.custom_minimum_size.x = W
		f.add_theme_constant_override("h_separation", 14)
		for e in d.crimes:
			f.add_child(Law.fact(ui, Law.crime_icon(str(e.kind)), str(g.law.CRIME_NAMES.get(str(e.kind), e.kind)), c))
		v.add_child(f)
	if not (d.get("facts", []) as Array).is_empty():
		var line := ColorRect.new()
		line.color = Color(c, 0.3)
		line.custom_minimum_size.y = 1
		v.add_child(line)
		for e in d.facts:
			v.add_child(Law.fact(ui, str(e[0]), str(e[1]), c, W))
	fuse = ui.bar(W, 3, c)
	fuse.value = float(d.get("fuse", 1.0))
	v.add_child(fuse)

# ------------------------------------------------------------------ live

func _live():
	var want := ""
	var cb = g.contraband
	if cb != null and float(cb.scan_t) >= 0.0 and not g.smuggling.hailing():
		want = "scan"
	elif float(g.law.hack_t) > 0.0:
		want = "hack"
	if want != live:
		live = want
		cur = {}
		_drop()
		if live == "scan":
			_build(_scan_card())
		elif live == "hack":
			_build({"icon": "chip", "col": Style.CYAN, "cap": "Comms relay", "title": "Wiping your record",
				"body": "Stay close to the relay. This takes one wanted level off here."})
	if live == "scan":
		fuse.value = 1.0 - float(cb.scan_t) / float(cb.SCAN_TIME)
	elif live == "hack":
		fuse.value = float(g.law.hack_t) / float(g.law.HACK_TIME)
	if live != "":
		fuse.queue_redraw()

func _scan_card() -> Dictionary:
	var cb = g.contraband
	var si: int = g.law.here()
	var ban: Dictionary = g.smuggling.banned_aboard(si)
	var by := str(cb.scan_by)
	var d := {"icon": "scan", "col": Style.EXCHANGE, "cap": {"police": g.law.responder_name(si), "customs": "Station customs", "checkpoint": "Customs checkpoint"}.get(by, "Customs"),
		"title": "Scanning your cargo", "goods": ban}
	if ban.is_empty():
		d.body = "You carry nothing banned here." if by == "customs" else "You carry nothing banned here. Hold your course."
	else:
		d.col = Style.WARN
		d.body = "These are banned here." if by == "customs" else "These are banned here. Running from the scan is a crime too."
	return d
