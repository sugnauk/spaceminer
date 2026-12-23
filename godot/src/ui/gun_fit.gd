extends RefCounted
## The attachments page: one of your guns turning in the middle, how it
## shoots with what is on it against how it shoots bare, and under it a
## column for each place it has (sight, muzzle, under the barrel) with every
## attachment that goes there. Fit and take off are free and work anywhere;
## a gun shop's bench (Bench) also sells what you don't have.
## Opened from a gun's card in the inventory (inv_screen.gd open_fit()) and
## at the bench in gun shops. The rules are in src/onfoot/gun_mods.gd.

const GunMods := preload("res://src/onfoot/gun_mods.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const ItemView := preload("res://src/ui/item_view.gd")
const CharPanels := preload("res://src/stations/char_panels.gd")

## [label, stat, higher is better, format]
const ROWS := [["Damage", "dmg", true], ["Range (m)", "range", true], ["Spread, hip", "hip", false], ["Spread, aimed", "sight", false],
	["Kick", "kick", false], ["Reload (s)", "reload", false], ["Noise", "quiet", false]]

var g
var gd := {}                     # the gun on the page
var back := Callable()
var price_k := 0.0               # what a shop charges, times the list price; 0: nothing is sold here
var redraw := Callable()

func _init(game, gun: Dictionary, on_back := Callable(), shop_k := 0.0):
	g = game
	gd = gun
	back = on_back
	price_k = shop_k

## Every gun you can work on here: carried, and on the wall while you are at
## your ship.
static func guns(game) -> Array:
	var lo = game.loadout
	var l: Array = lo.equipped() + lo.stowed()
	if lo.at_ship():
		l += game.gear.rack()
	return l

func numbers(d: Dictionary) -> Dictionary:
	var s: Dictionary = g.personal.gun_stats(d)
	var still := {"aim": true, "aim_t0": -99.0}
	return {"dmg": float(s.dmg) * float(s.get("pellets", 1)), "range": float(s.range) / 10.0, "hip": rad_to_deg(float(s.spread) * GunMods.steady(s, {}, 0.0)),
		"sight": rad_to_deg(float(s.spread) * GunMods.steady(s, still, 0.0)), "kick": float(s.get("kick", 0.1)) * 100.0, "reload": float(s.reload), "quiet": float(s.get("quiet", 1.0)) * 100.0}

func sheet() -> Control:
	var bare := gd.duplicate()
	bare.erase("mods")
	var a := numbers(gd)
	var b := numbers(bare)
	var rows: Array = []
	for r in ROWS:
		var d: float = a[r[1]] - b[r[1]]
		var small := absf(d) < 0.005 * maxf(1.0, absf(b[r[1]]))
		rows.append([r[0], ("%.1f" if a[r[1]] < 10.0 else "%.0f") % a[r[1]], "" if small else ("%+.1f" if absf(d) < 10.0 else "%+.0f") % d, null if small else (d > 0.0) == bool(r[2])])
	return Kiosk.stat_sheet(g, rows)

func build(box: VBoxContainer, after: Callable, width: float):
	redraw = after
	var ui = g.ui
	var p = g.personal
	var all := guns(g)
	if not all.any(func(d): return is_same(d, gd)):
		gd = g.personal.gun() if all.is_empty() else all[0]
	var key := str(gd.get("key", "pistol"))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	if back.is_valid():
		var bb: Button = ui.btn("Back to your gear", func(): back.call(), false, "", 8)
		bb.set_meta("back", true)
		top.add_child(bb)
	var tabs := HFlowContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for d in all:
		var on := is_same(d, gd)
		var bt: Button = ui.btn(p.gun_name(d), func():
			gd = d
			_again(), false, "", 8)
		bt.add_theme_stylebox_override("normal", Style.tab_line(Style.ACCENT, on))
		bt.add_theme_color_override("font_color", Style.ink_on(Style.ACCENT) if on else Style.TEXT)
		tabs.add_child(bt)
	top.add_child(tabs)
	box.add_child(top)
	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 12)
	var view := ItemView.new(g, "vx_gun_" + key + GunMods.tag(gd), {}, Vector2(maxf(220.0, width - 300.0), 190 if not g.touch else 120))
	view.turn = 0.0
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(view)
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(260, 0)
	side.add_child(ui.lbl(p.gun_name(gd), 16, Style.WHITE))
	side.add_child(sheet())
	mid.add_child(side)
	box.add_child(mid)
	var slots := GunMods.places(key)
	if slots.is_empty():
		var why := "Vharr guns are grown, not built. Nothing can be fitted to them." if str(p.WEAPONS.get(key, {}).get("maker", "")).contains("Vharr") or not GunMods.data().guns.has(key) else "This gun has no place for attachments."
		box.add_child(ui.wrap_lbl(why, 8, Style.DIM, width))
		return
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 10)
	var cw := (width - 20.0) / 3.0
	for s in GunMods.SLOTS:
		var v := VBoxContainer.new()
		v.custom_minimum_size = Vector2(cw, 0)
		v.add_theme_constant_override("separation", 5)
		v.add_child(ui.header(str(GunMods.SLOT_NAMES[s])))
		if slots.has(s):
			for m in GunMods.MODS:
				if str(GunMods.MODS[m].slot) == s:
					v.add_child(card(str(m), cw))
		else:
			v.add_child(ui.wrap_lbl({"muzzle": "Its barrel takes nothing more.", "under": "No room under this one."}.get(s, "No rail for a sight."), 8, Style.DIM, cw - 10.0))
		cols.add_child(v)
	box.add_child(cols)

func _again():
	if redraw.is_valid():
		redraw.call_deferred()

func card(m: String, w: float) -> Control:
	var ui = g.ui
	var d: Dictionary = GunMods.MODS[m]
	var on: bool = GunMods.on(gd).has(m)
	var n: int = g.gmods.loose(m)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Kiosk.bar("sel" if on else "line", Style.ACCENT if on else Style.NEON))
	pc.custom_minimum_size = Vector2(w, 0)
	pc.tooltip_text = str(d.desc)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	if g.get("vworld") != null and g.vworld != null:
		var pic: Control = ui.vicon(g.vworld.thumb("vx_gmod_%s@%s" % [m, str(gd.key)], Vector2i(60, 44), 0.0, Color(0, 0, 0, 1), 0.35, 0.8), Vector2(60, 44))
		pic.modulate.a = 1.0 if on or n > 0 else 0.8
		h.add_child(pic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 1)
	v.add_child(ui.lbl(str(d.name) + ("  x%d" % n if n > 0 else ""), 8, Style.WHITE if on or n > 0 else Style.TEXT))
	v.add_child(ui.wrap_lbl(str(d.short), 8, Style.CYAN if on else Style.DIM, w - 100.0))
	var cost := roundf(float(d.price) * price_k)
	var bt: Button
	if on:
		bt = ui.btn("Take off", func():
			g.gmods.strip(gd, str(d.slot))
			_sound("unequip"), false, "", 8)
	elif n > 0:
		bt = ui.btn("Fit", func():
			g.gmods.fit(gd, m)
			_sound("equip"), false, "", 8)
	elif price_k > 0.0:
		bt = ui.btn("Buy and fit  %s CR" % g.fmt(cost), func():
			if g.gmods.buy(m, cost):
				g.gmods.fit(gd, m)
			_sound("purchase"), float(g.S.credits) < cost, "Not enough credits" if float(g.S.credits) < cost else "", 8)
	if bt != null:
		bt.set_meta("mod", m)
		bt.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		v.add_child(bt)
	else:
		v.add_child(ui.lbl("Gun shops sell it, benches make it", 8, Style.DIM))
	h.add_child(v)
	pc.add_child(h)
	return pc

func _sound(k: String):
	if g.get("audio") != null and not g.smoke:
		g.audio.play(k if g.audio.streams.has(k) else "tick", Vector2.ZERO, -4.0)
	_again()

## The bench in a gun shop.
class Bench extends CharPanels.Base:
	var page

	func _init(game, r):
		page = load("res://src/ui/gun_fit.gd").new(game, game.personal.gun(), Callable(), r.items.markup("gun") if r.get("items") != null else 1.0)
		super(game, r)
		add_to_group("full_panel")

	func icon_name() -> String:
		return "gun"

	func accent() -> Color:
		return Style.ACCENT

	## Nearly the whole screen, in the middle (win_crafting.gd).
	func layout():
		if frame == null or not is_inside_tree():
			return
		var vs := get_viewport_rect().size
		var m := Vector2(8, 8) if g.touch else Vector2(maxf(16.0, (vs.x - 1300.0) * 0.5), maxf(14.0, (vs.y - 860.0) * 0.5))
		if frame.size != vs - m * 2.0 or frame.position != m:
			frame.size = vs - m * 2.0
			frame.position = m
		if foot_dev != dev_key():
			build_footer()

	func rebuild():
		clear()
		heading("ATTACHMENTS", "%s CR" % g.fmt(float(g.S.credits)))
		var vs: Vector2 = g.get_viewport().get_visible_rect().size
		page.build(box, rebuild, minf(1300.0, vs.x - 32.0) - 50.0)
