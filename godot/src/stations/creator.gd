extends "res://src/stations/char_panels.gd".Base
## The character select screen: you stand on a lit stage on the left, every
## option is a picture of itself on the right, and picking one puts it on.
## One screen for every place that changes how you look; what it sells and
## the tab it opens on depend on where you are (MODES):
##   barber   the chair at the barber's: sells hair
##   threads  a rack at the clothes shop: sells clothes, trousers and hats
##   armour   the armour shop's catalogue: sells suits (but no loose helmets)
##   helmets  the helmet shop's: sells only helmets
##   bench    the base's armour bench (armour_bench.gd extends this)
##   mirror   the wardrobe mirror at home: what you own
## Armour leads: it is the first tab everywhere, as whole sets, then piece
## by piece. Faces, beards, marks and colours are free anywhere. Something
## you don't own is tried on first (try_on) and bought with the action bar.
##
## The pictures: one Voxel layer in one SubViewport draws every tile's look
## in a grid (the sheet) and each tile shows its cell of it.

const Style := preload("res://src/ui/ui_style.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Doll := preload("res://src/ui/inv_doll.gd")
const Voxel := preload("res://src/art/voxel.gd")
const Personal := preload("res://src/onfoot/personal.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const Bosses := preload("res://src/onfoot/bosses.gd")

const MODES := {
	"barber": {"title": "FADE & FLUX", "sub": "Sit back. Change as much as you like.", "tab": "hair", "col": "#d03a8a", "sells": ["hair"]},
	"threads": {"title": "NEBULA THREADS", "sub": "Try anything on before you buy it.", "tab": "clothes", "col": "#d03a8a", "sells": ["clothes"]},
	"armour": {"title": "SUIT CATALOGUE", "sub": "Whole sets, cores, legs and packs. Your core decides the pack you can carry. The helmet shop sells helmets.", "tab": "armour", "col": "#c8303a", "sells": ["armour"]},
	"helmets": {"title": "HELMET CATALOGUE", "sub": "Every helmet we stock. Cores, legs, packs and whole sets are at the armour shop.", "tab": "armour", "col": "#c8303a", "sells": ["helmets"]},
	"bench": {"title": "ARMOUR BENCH", "sub": "Raise any helmet, core or legs you own to Mk III. Put a piece on to work on it; its look never changes.", "tab": "armour", "col": "#c8303a", "sells": []},
	"mirror": {"title": "WARDROBE", "sub": "Everything you own. Shops sell more.", "tab": "armour", "col": "#d03a8a", "sells": []},
}
const TABS := [["armour", "Armour"], ["clothes", "Clothes"], ["heads", "Heads"], ["hair", "Hair"], ["face", "Face"], ["detail", "Details"], ["colours", "Colours"], ["saved", "Saved"]]
## Tab -> its sections: [what it lists, label]. What it lists is a look
## field, "sets", or "clothes:<slot>".
const SECTIONS := {
	"armour": [["sets", "Sets"], ["helmet", "Helmets"], ["torso", "Cores"], ["legs", "Legs"], ["pack", "Packs"]],
	"clothes": [["clothes:torso", "Tops"], ["clothes:legs", "Trousers"], ["clothes:helmet", "Hats"]],
	"heads": [["heads", "Ready-made heads"]],
	"hair": [["hair", "Style"], ["beard", "Beard"], ["brow", "Brows"]],
	"face": [["head", "Shape"], ["lid", "Eye shape"], ["eyes", "Eye colour"], ["eyes2", "Second eye"], ["nose", "Nose"], ["mouth", "Mouth"], ["ear", "Ears"]],
	"detail": [["detail", "Skin"], ["paint", "Make-up"], ["mark", "Marks"], ["jewel", "Jewellery"], ["extra", "Extras"]],
	"colours": [],
	"saved": [["saved", "Saved looks"]],
}
## Colour strips under a tab's pictures: [look field, label].
const COLOURS := {
	"armour": [["torso_col", "Armour colour"], ["helmet_col", "Helmet colour"]],
	"clothes": [["torso_col", "Clothes colour"], ["helmet_col", "Hat colour"]],
	"heads": [["skin", "Skin"], ["hair_col", "Hair colour"]],
	"hair": [["hair_col", "Hair colour"], ["hair_col2", "Second colour"]],
	"face": [["skin", "Skin"]],
	"detail": [["helmet_col", "Extras colour"]],
	"colours": [["torso_col", "Armour and clothes"], ["helmet_col", "Helmet and extras"], ["suit_col", "Flight suit"], ["hair_col", "Hair"], ["hair_col2", "Hair, second colour"], ["skin", "Skin"]],
	"saved": [],
}
const HEAD_TABS := ["heads", "hair", "face", "detail", "saved"]      # the view closes in on your face
const HEAD_SLOT := 1           # first of the colour slots (of 64) the ready-made heads' pictures borrow on the sheet
const UPGRADES := ["armour", "helmets"]      # where your armour can be raised a Mk
const CELL := 128              # sheet pixels a tile
const HEAD_ROW := 1.6         # rows of heads stand this far apart, so long hair doesn't hang into the next tile

var mode := "mirror"
var tab := "armour"
var sect := {}                 # tab -> chosen section
var cat := ""                  # the one armour category shown ("" for all)
var try_on := {}               # slot -> key you don't own, shown on the stage
var sel := {}                  # the item try_on came from {kind, key}
var before := {}               # your look when you sat down (Undo)
var stage                      # the character
var back: ColorRect
var tools: HBoxContainer
var sheet: SubViewport
var sheet_vox
var cells: Array = []          # looks on the sheet
var cell_cols := 1
var cell_body := true
var tiles: Array = []

func _init(game, r, m := "mirror", start := "", section := ""):
	mode = m
	tab = start if start != "" else str(MODES[m].tab)
	if section != "":
		sect[tab] = section
	before = game.personal.look().duplicate(true)
	super(game, r)
	panel.custom_minimum_size = Vector2(610, 0)
	mouse_filter = Control.MOUSE_FILTER_STOP     # the room behind is out of reach

func accent() -> Color:
	return Color(str(MODES[mode].col))

func icon_name() -> String:
	return "records"

func kiosk_tabs() -> Array:
	return TABS

func kiosk_tab() -> String:
	return tab

func pick_tab(id: String):
	tab = id
	drop_try()
	rebuild()
	scroll.scroll_vertical = 0

func section() -> String:
	var ss: Array = SECTIONS[tab]
	return str(sect.get(tab, ss[0][0])) if not ss.is_empty() else ""

# ------------------------------------------------------------------ stage

func _build_stage():
	back = ColorRect.new()
	back.color = Color(0.035, 0.045, 0.07, 0.97)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	move_child(back, 0)
	stage = Doll.new(g, Vector2(200, 300))
	stage.hold = true
	add_child(stage)
	move_child(stage, 1)
	tools = HBoxContainer.new()
	tools.alignment = BoxContainer.ALIGNMENT_CENTER
	tools.add_theme_constant_override("separation", 4 if g.touch else 8)
	for t in [["◄", func(): stage.spin -= PI / 4.0, "Turn left"], ["►", func(): stage.spin += PI / 4.0, "Turn right"],
			["Zoom" if g.touch else "Face / body", func(): stage.close = 0.0 if stage.close > 0.5 else 1.0, "Move the view in or out"],
			["Undo", undo, "Go back to how you looked when you came in"], ["Random" if g.touch else "Surprise me", surprise, "A random face, hair and colours from what you own"]]:
		var b: Button = g.ui.btn(str(t[0]), t[1], false, str(t[2]), 8)
		tools.add_child(b)
	add_child(tools)

func layout():
	super()
	if frame == null or not is_inside_tree() or stage == null:
		return
	var vs := get_viewport_rect().size
	back.size = vs
	stage.position = Vector2(8, 8)
	stage.size = Vector2(maxf(120.0, frame.position.x - 16.0), vs.y - 52.0)
	tools.reset_size()
	tools.position = Vector2(maxf(4.0, 8.0 + (stage.size.x - tools.size.x) * 0.5), vs.y - tools.size.y - 8.0)

## Your look with what you're trying on.
func shown() -> Dictionary:
	var d: Dictionary = g.personal.look().duplicate()
	d.merge(try_on, true)
	if tab in HEAD_TABS:
		d.helmet = ""             # nothing hides your face while you work on it
		d.pack = ""
	if tab == "clothes":
		d.pack = ""
		if not try_on.has("helmet") and not g.personal.is_clothes("helmet", str(d.helmet)):
			d.helmet = ""
	if (tab == "armour" and section() != "pack") or tab == "colours":      # slung guns would hide a backpack
		d["guns"] = g.personal.st().guns
		d["gun"] = -1
	return d

func dress():
	stage.look = shown()
	stage.chair = mode == "barber" and tab in HEAD_TABS
	stage.close = 1.0 if tab in HEAD_TABS else 0.0
	# trying backpacks on, you stand with your back half turned
	stage.face = -PI * 0.5 + 0.5 if tab == "armour" and section() == "pack" else PI * 0.5

# ---------------------------------------------------------------- options

func sells(kind: String) -> bool:
	return (MODES[mode].sells as Array).has(kind) and shop() != null

## The shop's stock code (prices, discounts, buying), or null at home.
func shop():
	if room == null:
		return null
	if room.get("items") is RefCounted:
		return room.get("items")
	return room.get("stand_items")

## The options a section shows: [{slot, key, name, item ({} when free), owned}].
func options(sc: String) -> Array:
	var p = g.personal
	var out: Array = []
	if sc == "sets":
		for k in Suits.SET_ORDER:
			var have: bool = Suits.SLOTS.all(func(sl): return p.owns(sl, k))
			if have or (sells("armour") and Bosses.sold(k, shop().region())):
				out.append({"slot": "sets", "key": k, "name": str(Suits.SETS[k].name), "item": {"kind": "suitset", "key": k}, "owned": have})
		return out
	if sc == "heads":
		for k in Personal.HEADS:
			out.append({"slot": "heads", "key": k, "name": str(Personal.HEADS[k].name), "item": {}, "owned": true})
		return out
	if sc == "saved":
		for i in range(p.saved_looks().size()):
			out.append({"slot": "saved", "key": str(i), "name": "Look %d" % (i + 1), "item": {}, "owned": true})
		return out
	if Personal.FACE.has(sc):
		for k in Personal.FACE[sc]:
			out.append({"slot": sc, "key": k, "name": str(Personal.FACE[sc][k]), "item": {}, "owned": true})
		return out
	var clothes := sc.begins_with("clothes:")
	var slot := sc.trim_prefix("clothes:")
	var kind := "hair" if slot == "hair" else ("clothes" if clothes else ("helmets" if slot == "helmet" else "armour"))
	var cat: Dictionary = p.catalogue(slot)
	for k in cat:
		if k != "" and slot != "hair" and p.is_clothes(slot, k) != clothes:
			continue
		var own: bool = p.owns(slot, k)
		# old and cosmetic pieces outside the suit range only show once owned
		if not own and (not sells(kind) or Bosses.earned(k) or bool(cat[k].get("rare", false)) or bool(cat[k].get("starter", false)) or (kind == "armour" and not cat[k].get("suit", false) and slot != "helmet")
				or (kind == "armour" and slot == "torso" and Suits.LEGACY_TORSO.has(k))):
			continue
		if not own and cat[k].has("region") and str(cat[k].region) != shop().region():
			continue          # another region's armour
		var nm := str(p.info(slot, k).name)
		if k == "" and slot != "hair":
			nm = "Take off"
		out.append({"slot": slot, "key": k, "name": nm, "item": {"kind": slot, "key": k}, "owned": own})
	return out

func worn(o: Dictionary) -> bool:
	var lk: Dictionary = g.personal.look()
	if str(o.slot) == "sets":
		return Suits.SLOTS.all(func(sl): return str(lk.get(sl, "")) == str(o.key))
	if str(o.slot) == "heads":
		return g.personal.worn_head() == str(o.key)
	if str(o.slot) == "hair":
		return Personal.hair_of(lk) == str(o.key)
	if str(o.slot) == "saved":
		return g.personal.wears_look(int(o.key))
	if Personal.FACE.has(o.slot):
		return Personal.face_of(lk, str(o.slot)) == str(o.key)
	return str(lk.get(o.slot, "")) == str(o.key)

## The line under an option's name: [text, colour].
func state_of(o: Dictionary) -> Array:
	if worn(o):
		return ["On", Style.GOOD]
	if not bool(o.owned):
		return ["%s CR" % g.fmt(float(shop().info(o.item).price)), Style.GOLD]
	return ["Yours" if not (o.item as Dictionary).is_empty() and str(o.key) != "" else "", g.ui.C_DIM]

func picked(o: Dictionary) -> bool:
	return not sel.is_empty() and not (o.item as Dictionary).is_empty() and str(sel.kind) == str(o.item.kind) and str(sel.key) == str(o.key)

## Put an option on, or try it on when it isn't yours yet.
func pick(o: Dictionary):
	var p = g.personal
	drop_try()
	g.audio.play("tick", Vector2.ZERO)
	if str(o.slot) == "saved":
		p.wear_look(int(o.key))
	elif str(o.slot) == "heads":
		p.wear_head(str(o.key))
	elif Personal.FACE.has(o.slot):
		p.look()[o.slot] = str(o.key)
	elif bool(o.owned):
		if str(o.slot) == "sets":
			for sl in ["torso", "legs", "helmet"]:
				p.wear(sl, str(o.key))
		else:
			p.wear(str(o.slot), str(o.key))
	else:
		sel = (o.item as Dictionary).duplicate()
		if str(o.slot) == "sets":
			for sl in Suits.SLOTS:
				try_on[sl] = str(o.key)
		else:
			try_on[str(o.slot)] = str(o.key)
	rebuild()

func drop_try():
	try_on = {}
	sel = {}

## Buy what you're trying on and wear it. It always goes on you here,
## whatever the shop card's delivery choice says.
func buy():
	var it = shop()
	if it == null or sel.is_empty():
		return
	var d: Dictionary = sel
	var pref: String = it.dest_pref()
	it.set_dest("you")
	var ok: bool = it.buy(d)
	it.set_dest(pref)
	if not ok:
		g.audio.play("tick", Vector2.ZERO)
		return
	g.audio.play("purchase", Vector2.ZERO, -4.0)
	drop_try()
	rebuild()

## Back to the look you came in with. Things you bought stay yours.
func undo():
	drop_try()
	var p = g.personal
	var lk: Dictionary = p.look()
	for k in Personal.LOOK_FIELDS:
		if not before.has(k):
			lk.erase(k)               # a part you had never set
	for k in before:
		if not k in ["torso", "legs", "pack", "helmet"]:
			lk[k] = before[k]
	for sl in ["torso", "legs", "helmet", "pack"]:
		p.wear(sl, str(before.get(sl, "")))
	g.audio.play("tick", Vector2.ZERO)
	rebuild()

## How often Surprise me picks something other than the plain option.
const RARE := {"eyes2": 0.1, "detail": 0.35, "paint": 0.2, "mark": 0.3, "jewel": 0.35, "extra": 0.2, "ear": 0.3}

func surprise():
	drop_try()
	var lk: Dictionary = g.personal.look()
	for f in Personal.FACE:
		var ks: Array = Personal.FACE[f].keys()
		# what most people don't have stays the exception
		lk[f] = ks[randi() % ks.size()] if not RARE.has(f) or randf() < float(RARE[f]) else str(Personal.FACE_DEFAULT[f])
	var hs: Array = g.personal.st().owned.get("hair", [""])
	lk.hair = str(hs[randi() % hs.size()])
	lk.skin = randi() % Personal.SKINS.size()
	lk.hair_col = randi() % Personal.HAIR_COLOURS.size()
	lk.hair_col2 = randi() % Personal.HAIR_COLOURS.size() if randf() < 0.25 else -1
	g.audio.play("tick", Vector2.ZERO)
	rebuild()

# ------------------------------------------------------------------ build

func rebuild():
	if stage == null:
		_build_stage()
	clear()
	heading(str(MODES[mode].title), str(MODES[mode].sub))
	g.personal.apply_tints(room.vox if room != null and room.get("vox") != null else stage.vox)
	dress()
	tiles = []
	cells = []
	var ss: Array = SECTIONS[tab]
	if ss.size() > 1:
		var h := HFlowContainer.new()
		h.add_theme_constant_override("h_separation", 4)
		h.add_theme_constant_override("v_separation", 4)
		for s in ss:
			var id: String = str(s[0])
			var b: Button = g.ui.btn(str(s[1]), func():
				sect[tab] = id
				drop_try()
				rebuild(), false, "", 8)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var on := id == section()
			b.add_theme_stylebox_override("normal", Kiosk.bar("sel" if on else "line", accent()))
			b.add_theme_stylebox_override("hover", Kiosk.bar("sel", accent()))
			h.add_child(b)
		box.add_child(h)
	if tab == "saved":
		_saved()
	elif section() != "":
		var os := options(section())
		if os.filter(func(o): return str(o.key) != "").is_empty():
			box.add_child(para("You don't own any suits yet. The armour shop sells them, and people you beat drop them." if tab == "armour" else "Nothing here yet. The clothes shop sells these.", g.ui.C_DIM))
		elif tab == "armour" and section() != "pack":
			_by_category(os)
		else:
			_tiles(os)
	for c in COLOURS[tab]:
		_swatches(str(c[0]), str(c[1]))
	if tab in ["armour", "colours"]:
		var bare: bool = bool(g.personal.look().get("bare", false))
		box.add_child(g.ui.btn("Helmet indoors: %s" % ("off" if bare else "on"), func():
			g.personal.look()["bare"] = not bare
			rebuild(), false, "Off: you go bareheaded on stations, at home and aboard your ship. It still counts, and it goes back on outside.", 8))
	if tab == "armour":
		stats(stat_rows(), "WITH THIS ON" if not try_on.is_empty() else "WEARING")
	_buy_bar()
	_upgrade_bar()

## Armour in its categories (Suits.CATS): a button for each, then a heading and
## pictures per category. What belongs to none (take off, older pieces) leads.
func _by_category(os: Array):
	var groups := {}
	for o in os:
		var c := Suits.cat_of(str(o.key))
		if not groups.has(c):
			groups[c] = []
		groups[c].append(o)
	if cat != "" and not groups.has(cat):
		cat = ""                  # none of these here
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 4)
	h.add_theme_constant_override("v_separation", 4)
	for id in [""] + Suits.CATS.keys():
		if id != "" and not groups.has(id):
			continue
		var b: Button = g.ui.btn("All" if id == "" else "%s  %d" % [Suits.CATS[id], groups[id].size()], func():
			cat = id
			rebuild(), false, "", 8)
		b.add_theme_stylebox_override("normal", Kiosk.bar("sel" if id == cat else "line", accent()))
		b.add_theme_stylebox_override("hover", Kiosk.bar("sel", accent()))
		h.add_child(b)
	box.add_child(h)
	for id in [""] + Suits.CATS.keys():
		if groups.has(id) and (cat == "" or id == cat):
			if id != "" and cat == "":
				box.add_child(Kiosk.caps(g, str(Suits.CATS[id]).to_upper(), accent().lightened(0.35)))
			_grid(groups[id])
	_draw_sheet()

## Looks you keep: your face, hair and colours, to switch between.
func _saved():
	var p = g.personal
	var os := options("saved")
	box.add_child(para("Keep a face, hair and colours, and switch back to them at any barber or mirror. Clothes and armour stay as they are.", g.ui.C_DIM))
	if not os.is_empty():
		_tiles(os)
	var on := -1
	for i in range(os.size()):
		if p.wears_look(i):
			on = i
	if on < 0:
		var full: bool = os.size() >= Personal.LOOKS_MAX
		action("Save this look", func():
			p.save_look()
			g.audio.play("tick", Vector2.ZERO)
			rebuild(), full, "All %d places are full. Pick one and delete it first." % Personal.LOOKS_MAX if full else "")
	else:
		action("Delete look %d" % (on + 1), func():
			p.saved_looks().remove_at(on)
			g.audio.play("tick", Vector2.ZERO)
			rebuild())

func _buy_bar():
	if sel.is_empty():
		return
	var it = shop()
	var inf: Dictionary = it.info(sel)
	var kids: Array = [Kiosk.caps(g, str(inf.name).to_upper(), Style.WHITE), para(str(inf.desc), g.ui.C_TEXT)]
	actions.add_child(plate(accent(), kids))
	var price := float(inf.price)
	var lock := str(inf.lock)
	if lock == "" and float(g.S.credits) < price:
		lock = "You have %s CR" % g.fmt(float(g.S.credits))
	action("Buy and wear: %s CR" % g.fmt(price), buy, lock != "", lock)

## What your core's perk does, and where armour can be raised a Mk, a button
## for each piece you wear that can go higher.
func _upgrade_bar():
	if not sel.is_empty() or tab != "armour":
		return
	var p = g.personal
	var kids: Array = []
	var pk := Suits.perk_text(str(p.look().get("torso", "")))
	if pk != "":
		kids.append(para("Perk, from your core. %s." % pk, Style.WHITE))
	var whole: String = Suits.whole_text(str(p.look().get("torso", "")))
	if whole != "":
		kids.append(para(whole.strip_edges(), Style.WHITE))
	for sl in Suits.SLOTS if UPGRADES.has(mode) else []:
		var key := str(p.look().get(sl, ""))
		var price: float = p.upgrade_price(sl, key)
		if price <= 0.0:
			continue
		var to: Dictionary = Suits.piece(sl, key, p.mk_of(sl, key) + 1)
		var short := float(g.S.credits) < price
		var b: Button = g.ui.btn("%s: %s CR" % [str(to.name), g.fmt(price)], func(): upgrade(sl), short,
			"You have %s CR" % g.fmt(float(g.S.credits)) if short else "It becomes: %s" % Suits.piece_text(sl, key, int(to.tier)), 8)
		b.set_meta("upgrade", sl)
		kids.append(b)
	if not kids.is_empty():
		actions.add_child(plate(accent(), [Kiosk.caps(g, "UPGRADE WHAT YOU WEAR" if UPGRADES.has(mode) else "WHAT YOU WEAR", Style.WHITE)] + kids))

func upgrade(sl: String):
	if g.personal.upgrade(sl, str(g.personal.look().get(sl, ""))):
		g.audio.play("purchase", Vector2.ZERO, -4.0)
	rebuild()

## Your on-foot numbers with what's on the stage, against what you wear.
func stat_rows() -> Array:
	var now := _numbers(g.personal.look())
	var then := _numbers(shown())
	var rows: Array = []
	for i in range(now.size()):
		var d: float = float(then[i][1]) - float(now[i][1])
		var u: String = str(now[i][2])
		rows.append([now[i][0], "%d%s" % [int(round(then[i][1])), u], "" if absf(d) < 0.5 else "%+d%s" % [int(round(d)), u], d > 0.0])
	return rows

func _numbers(lk: Dictionary) -> Array:
	var p = g.personal
	var real: Dictionary = p.st().look
	p.st().look = lk
	var out := [["Health", p.max_hp(), ""], ["Armour", p.armour_cut() * 100.0, "%"], ["Shield", p.max_shield(), ""],
		["Speed", p.suit_speed() * 100.0, "%"], ["Pack slots", float(p.pack_slots()), ""]]
	p.st().look = real
	return out

# ----------------------------------------------------------------- colour

static func palette(field: String) -> Array:
	return {"skin": Personal.SKINS, "hair_col": Personal.HAIR_COLOURS, "hair_col2": Personal.HAIR_COLOURS}.get(field, Personal.COLOURS)

func _swatches(field: String, label: String):
	box.add_child(Kiosk.caps(g, label.to_upper(), accent().lightened(0.35)))
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 4)
	h.add_theme_constant_override("v_separation", 4)
	var cols := palette(field)
	var cur := posmod(int(g.personal.look().get(field, 0)), cols.size())
	if field == "hair_col2":
		cur = int(g.personal.look().get(field, -1))
		var no: Button = g.ui.btn("None", func():
			g.personal.look()[field] = -1
			g.audio.play("tick", Vector2.ZERO)
			rebuild(), false, "One hair colour", 8)
		no.add_theme_stylebox_override("normal", Kiosk.bar("sel" if cur < 0 else "line", accent()))
		h.add_child(no)
	for i in range(cols.size()):
		var idx := i
		var b := Button.new()
		b.custom_minimum_size = Vector2(38, 34) if g.touch else Vector2(30, 24)
		b.tooltip_text = "%s %d" % [label, i + 1]
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(str(cols[i]))
			sb.set_border_width_all(3 if i == cur else 1)
			sb.border_color = Style.WHITE if i == cur or st != "normal" else Color(0, 0, 0, 0.6)
			b.add_theme_stylebox_override(st, sb)
		b.pressed.connect(func():
			g.personal.look()[field] = idx
			g.audio.play("tick", Vector2.ZERO)
			rebuild())
		h.add_child(b)
	box.add_child(h)

# --------------------------------------------------------------- pictures

func _tiles(os: Array):
	_grid(os)
	_draw_sheet()

## A grid of pictures. Several can share the sheet: draw it after the last.
func _grid(os: Array):
	var w := clampf(g.get_viewport().get_visible_rect().size.x * Kiosk.TOUCH_SHARE - 60.0, 260.0, 610.0) if g.touch else 610.0
	cell_body = not (Personal.FACE.has(section()) or section() in ["hair", "helmet", "clothes:helmet", "saved", "heads"])
	var cols := clampi(int(w / (0.8 if g.touch else 1.0) / (118.0 if cell_body else 98.0)), 3, 6)
	var gr := GridContainer.new()
	gr.columns = cols
	gr.add_theme_constant_override("h_separation", 5)
	gr.add_theme_constant_override("v_separation", 5)
	var tw := (w - 5.0 * (cols - 1)) / cols
	for i in range(os.size()):
		var o: Dictionary = os[i]
		var t := Tile.new(self, o, cells.size(), Vector2(tw, tw * (1.3 if cell_body else 1.05) + 38.0))
		cells.append(_cell_look(o))
		gr.add_child(t)
		tiles.append(t)
	box.add_child(gr)

## What a tile's picture wears: you, bare of anything that would hide it.
func _cell_look(o: Dictionary) -> Dictionary:
	var lk: Dictionary = g.personal.look().duplicate()
	var slot := str(o.slot)
	if slot == "sets":
		for sl in Suits.SLOTS:
			lk[sl] = o.key
		lk.pack = ""
		return lk
	if slot != "helmet":
		lk.helmet = ""
	if slot == "heads":
		for f in Personal.FACE:
			lk[f] = Personal.FACE_DEFAULT[f]
		lk.merge(Personal.HEADS[o.key], true)
		lk.skin_slot = HEAD_SLOT + 2 * cells.size()          # each in its own colours
		lk.hair_slot = lk.skin_slot + 1
		return lk
	if slot == "saved":
		lk.merge(g.personal.saved_looks()[int(o.key)], true)
		return lk
	if slot in ["torso", "legs"]:
		lk.pack = ""
		if section().begins_with("clothes"):
			# plain clothes are pictured without armour round them
			for sl in ["torso", "legs"]:
				if not g.personal.is_clothes(sl, str(lk.get(sl, ""))):
					lk[sl] = ""
	if Personal.FACE.has(slot) and slot != "extra":
		lk["extra"] = ""
	if slot in ["nose", "mouth", "head"]:
		lk["beard"] = ""
	if slot == "ear" or (slot == "jewel" and str(o.key) in ["hoops", "stud"]):
		lk["hair"] = "buzz" if str(lk.get("hair", "")) != "" else ""
	lk[slot] = o.key
	return lk

func _draw_sheet():
	if sheet == null:
		sheet = SubViewport.new()
		sheet.transparent_bg = true
		sheet.disable_3d = true
		add_child(sheet)
		sheet_vox = Voxel.new(null)
		sheet_vox.material = stage.vox.material.duplicate()
		sheet_vox.material.set_shader_parameter("tints", sheet_vox.tints_tex)
		sheet_vox.view_tan = Doll.VIEW_TAN
		sheet_vox.draw_fn = _draw_cells
		sheet.add_child(sheet_vox)
	g.personal.apply_tints(sheet_vox)
	sheet_vox.material.set_shader_parameter("livery_from", HEAD_SLOT if section() == "heads" else 48)
	for lk in cells:
		if lk.has("skin_slot"):
			var sk := Color(Personal.SKINS[int(lk.skin)])
			sheet_vox.set_tint(int(lk.skin_slot), sk, Personal.skin_shade(sk))
			sheet_vox.set_tint(int(lk.hair_slot), Color(Personal.HAIR_COLOURS[int(lk.hair_col)]), Color(0, 0, 0, 0))
	cell_cols = mini(6, maxi(1, cells.size()))
	var rows := ceili(float(cells.size()) / cell_cols)
	sheet.size = Vector2i(cell_cols * CELL, rows * int(CELL * (1.3 if cell_body else HEAD_ROW)))
	sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
	sheet_vox.queue_redraw()

func cell_rect(i: int) -> Rect2:
	var sz := Vector2(CELL, int(CELL * (1.3 if cell_body else 1.05)))
	var pitch := Vector2(CELL, sz.y if cell_body else float(int(CELL * HEAD_ROW)))
	return Rect2(Vector2(i % cell_cols, i / cell_cols) * pitch + Vector2(0, floorf((pitch.y - sz.y) * 0.4)), sz)

func _draw_cells(v):
	var sq := cos(atan(Doll.VIEW_TAN))
	var up: float = sq * Doll.VIEW_TAN
	var ch := cell_rect(0).size.y
	var near: bool = Personal.FACE.has(section()) and section() != "beard"
	var turn: float = {"ear": 0.95, "jewel": 0.6, "nose": 0.6}.get(section(), 0.2 if near else 0.45)
	var span := 12.5 if near and not section() in ["ear", "jewel", "extra", "head"] else (15.0 if near else 22.0)      # how much of the head's height a tile shows
	var z: float = ch * 0.86 / (Doll.BODY_H * up) if cell_body else ch * 0.92 / (span * up)
	v.scale = Vector2(z, z * sq)
	for i in range(cells.size()):
		var r := cell_rect(i)
		var foot := r.end.y - ch * 0.07 if cell_body else r.position.y + ch * 0.5 + 26.0 * up * z
		var p := Vector2(r.get_center().x / z, foot / (z * sq))
		if cell_body:
			# a pack is worn on the back: show that side
			g.personal.draw(v, p, (-PI * 0.5 + 0.5) if section() == "pack" else PI * 0.5 + 0.35, 0.0, float(i), "idle", cells[i])
		else:
			Personal.draw_head(v, p, PI * 0.5 + turn, 0.0, float(i), cells[i])

## One option: its picture, name and what it costs or whether it's on you.
class Tile extends Button:
	var own
	var i := 0
	var o: Dictionary

	func _init(c, opt: Dictionary, idx: int, sz: Vector2):
		own = c
		o = opt
		i = idx
		custom_minimum_size = sz
		tooltip_text = str(o.name)
		clip_contents = true
		var on: bool = own.picked(o) or (own.sel.is_empty() and own.worn(o))
		var tint: Color = own.accent()
		add_theme_stylebox_override("normal", Kiosk.bar("sel" if on else "line", tint))
		add_theme_stylebox_override("hover", Kiosk.bar("sel", tint))
		add_theme_stylebox_override("pressed", Kiosk.bar("sel", tint))
		var g = own.g
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		v.offset_top = -40
		v.offset_bottom = -4
		v.add_theme_constant_override("separation", -2)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for row in [[str(o.name), Style.WHITE], own.state_of(o)]:
			var l: Label = g.ui.lbl(str(row[0]), 7, row[1])
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.clip_text = true
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(l)
		add_child(v)
		pressed.connect(func(): own.pick(o))

	func _draw():
		if own.sheet == null:
			return
		var src: Rect2 = own.cell_rect(i)
		var room_h := size.y - 40.0
		var k := minf((size.x - 6.0) / src.size.x, room_h / src.size.y)
		var sz := src.size * k
		draw_texture_rect_region(own.sheet.get_texture(), Rect2(Vector2((size.x - sz.x) * 0.5, 3.0 + (room_h - sz.y) * 0.5), sz), src)
