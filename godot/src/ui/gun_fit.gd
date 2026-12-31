extends RefCounted
## The attachments page, a workbench in 3D (stage3d.gd): your gun large over a
## projector, in the glow of its rarity. Drag to turn it any way round; a tag
## on each place it has (sight, muzzle, under the barrel) swings it round to
## look at that place. Under it every attachment that fits, as models too:
## pointing at one shows it on the gun as a hologram with what it would
## change, and fitting it flies it into place. Fit and take off are free and
## work anywhere; a gun shop's bench (Bench) also sells what you don't have.
## Opened from a gun's card in the inventory (inv_screen.gd open_fit()) and
## at the bench in gun shops. The rules are in src/onfoot/gun_mods.gd.

const GunMods := preload("res://src/onfoot/gun_mods.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Stage3D := preload("res://src/ui/stage3d.gd")
const Voxel := preload("res://src/art/voxel.gd")
const CharPanels := preload("res://src/stations/char_panels.gd")

## [label, stat, higher is better, format]
const ROWS := [["Damage", "dmg", true], ["Range (m)", "range", true], ["Spread, hipfire", "hip", false], ["Spread, aimed", "sight", false],
	["Kick", "kick", false], ["Reload (s)", "reload", false], ["Noise", "quiet", false]]

var g
var gd := {}                     # the gun on the page
var back := Callable()
var price_k := 0.0               # what a shop charges, times the list price; 0: nothing is sold here
var redraw := Callable()
var stage                        # the 3D scene (kept across rebuilds)
var flying: Array = []           # attachments on their way: {mod, on, t}
var sparks: Array = []           # {slot, t}
var peek := ""                   # the attachment pointed at
var looking := ""                # the place the view is swung to
var zoom := 1.0
var off := Vector2.ZERO
var tags := {}                   # slot -> its tag on the page
var side: VBoxContainer
var hero: Control

const FLY := 0.42                # s an attachment takes to its place
const AWAY := {"sight": Vector3(0, -1, 0), "muzzle": Vector3(1, 0, 0), "under": Vector3(0, 1, 0)}       # the way each comes off, along the gun's model
## How the gun is turned to show a place, and where that place's tag hangs
## (share of the view).
const LOOK := {"sight": Vector2(-0.55, 0.5), "muzzle": Vector2(-0.75, 0.12), "under": Vector2(-0.3, -0.6)}
const TAG_AT := {"sight": Vector2(0.10, 0.06), "muzzle": Vector2(0.98, 0.20), "under": Vector2(0.98, 0.80)}
const GHOST := Color(0.35, 0.92, 1.0)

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
	return {"dmg": float(s.dmg) * float(s.get("pellets", 1)), "range": float(s.range) / 10.0, "hip": rad_to_deg(GunMods.scatter(s, {}, 0.0)),
		"sight": rad_to_deg(GunMods.scatter(s, still, 0.0)), "kick": float(s.get("kick", 0.1)) * 100.0, "reload": float(s.reload), "quiet": float(s.get("quiet", 1.0)) * 100.0}

## What the gun does against the same gun bare; pointing at an attachment:
## what it would do with that on, against now.
func sheet() -> Control:
	var now := gd
	var was := gd.duplicate(true)
	if peek != "" and not GunMods.on(gd).has(peek):
		now = gd.duplicate(true)
		GunMods.put_on(now, peek)
	else:
		was.erase("mods")
	var a := numbers(now)
	var b := numbers(was)
	var rows: Array = []
	for r in ROWS:
		var d: float = a[r[1]] - b[r[1]]
		var small := absf(d) < 0.005 * maxf(1.0, absf(b[r[1]]))
		rows.append([r[0], ("%.1f" if a[r[1]] < 10.0 else "%.0f") % a[r[1]], "" if small else ("%+.1f" if absf(d) < 10.0 else "%+.0f") % d, null if small else (d > 0.0) == bool(r[2])])
	return Kiosk.stat_sheet(g, rows)

func _fill_side():
	if side == null or not is_instance_valid(side):
		return
	for c in side.get_children():
		side.remove_child(c)
		c.queue_free()
	var ui = g.ui
	var r := clampi(int(gd.get("r", 0)), 0, 3)
	side.add_child(ui.wrap_lbl(g.personal.gun_name(gd), 16, Style.WHITE, 250.0))
	side.add_child(ui.lbl("%s  ·  %s" % [str(g.personal.WEAPONS.get(str(gd.key), {}).get("maker", "")), str(g.personal.RARITY[r]).capitalize()], 8, Color(g.personal.RARITY_COL[r])))
	side.add_child(sheet())
	if back.is_valid():
		var lb: Button = ui.btn("Logbook", func(): ui.apps.log_page().show_gun(gd), false, "Its jobs, its fights and where you got it", 8)
		lb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		side.add_child(lb)
	if peek != "":
		var d: Dictionary = GunMods.MODS[peek]
		side.add_child(ui.lbl(str(d.name), 8, Style.CYAN))
		side.add_child(ui.wrap_lbl("%s. %s" % [str(d.short), str(d.desc)], 8, Style.TEXT, 250.0))
		if price_k <= 0.0 and g.gmods.loose(peek) <= 0 and not GunMods.on(gd).has(peek):
			side.add_child(ui.wrap_lbl("Gun shops sell it, benches make it.", 8, Style.DIM, 250.0))

func _point(m: String, on: bool):
	if on and peek != m:
		peek = m
		_fill_side()
	elif not on and peek == m:
		peek = ""
		_fill_side()

## high: the height the page has for itself, 0 to work it out.
func build(box: VBoxContainer, after: Callable, width: float, high := 0.0):
	redraw = after
	peek = ""
	var ui = g.ui
	var p = g.personal
	var all := guns(g)
	if not all.any(func(d): return is_same(d, gd)):
		gd = g.personal.gun() if all.is_empty() else all[0]
	var key := str(gd.get("key", "pistol"))
	if stage == null or not is_instance_valid(stage):
		stage = Stage3D.new(g)
		stage.step = _step
		stage.over = _lines
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 6)
	page.custom_minimum_size = Vector2(width, 0)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
			looking = ""
			flying.clear()
			_again(), false, "", 8)
		bt.add_theme_stylebox_override("normal", Style.tab_line(Style.ACCENT, on))
		bt.add_theme_color_override("font_color", Style.ink_on(Style.ACCENT) if on else Color(p.RARITY_COL[clampi(int(d.get("r", 0)), 0, 3)]))
		tabs.add_child(bt)
	top.add_child(tabs)
	page.add_child(top)
	var slots := GunMods.places(key)
	if high <= 0.0:
		high = ui.content_size().y
	var tall := clampf(high - (90.0 if slots.is_empty() else 290.0), 190.0 if g.touch else 240.0, 520.0)
	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 12)
	hero = Control.new()
	hero.custom_minimum_size = Vector2(width - 280.0, tall)
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.tooltip_text = "Drag to turn it"
	mid.add_child(hero)
	side = VBoxContainer.new()
	side.custom_minimum_size = Vector2(260, 0)
	mid.add_child(side)
	_fill_side()
	page.add_child(mid)
	stage.begin()
	var bare = stage.vox.sprite("vx_gun_" + key)
	stage.show_item("gun", hero, _model(), {"drag": true, "clip": true, "base": true, "room": 0.8, "yaw": -0.32, "pitch": 0.16, "glow": Color(p.RARITY_COL[clampi(int(gd.get("r", 0)), 0, 3)]),
		"big": Vector3(maxf(float(bare.w) + 6.0, 40.0), float(bare.h) + 12.0, float(bare.depth)) * Voxel.VOXEL * float(bare.get("fine", 1.0)) if bare != null else Vector3(40, 20, 10),
		"deep": float(bare.depth) * 0.5 * Voxel.VOXEL * float(bare.get("fine", 1.0)) if bare != null else 6.0})
	tags.clear()
	if slots.is_empty():
		var why := "Vharr guns are grown, not built. Nothing can be fitted to them." if str(p.WEAPONS.get(key, {}).get("maker", "")).contains("Vharr") or not GunMods.data().guns.has(key) else "This gun has no place for attachments."
		page.add_child(ui.wrap_lbl(why, 8, Style.DIM, width))
	else:
		for s in slots:
			hero.add_child(_tag(s))
		page.add_child(_shelf(slots, width))
	stage.finish()
	box.add_child(Stage3D.under(stage, page))

## The tag of a place: what is on it; click to look at it.
func _tag(s: String) -> Button:
	var had := GunMods.on(gd).filter(func(m): return GunMods.MODS[m].slot == s)
	var b: Button = Button.new()
	b.text = "%s\n%s" % [str(GunMods.SLOT_NAMES[s]).to_upper(), str(GunMods.MODS[had[0]].name) if not had.is_empty() else "Empty"]
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", g.ui.fs(8))
	b.add_theme_stylebox_override("normal", Style.tab_line(Style.ACCENT, looking == s))
	b.add_theme_color_override("font_color", Style.ink_on(Style.ACCENT) if looking == s else (Style.WHITE if not had.is_empty() else Style.DIM))
	b.tooltip_text = "Look at it"
	b.set_meta("look", s)
	b.pressed.connect(func():
		looking = "" if looking == s else s
		if stage.items.has("gun"):
			stage.items.gun.turn = Vector2.ZERO
		_sound("tick"))
	var at: Vector2 = TAG_AT[s]
	b.anchor_left = at.x
	b.anchor_right = at.x
	b.anchor_top = at.y
	b.anchor_bottom = at.y
	b.grow_horizontal = Control.GROW_DIRECTION_BEGIN if at.x > 0.5 else Control.GROW_DIRECTION_END
	b.grow_vertical = Control.GROW_DIRECTION_BEGIN if at.y > 0.5 else Control.GROW_DIRECTION_END
	tags[s] = b
	return b

## Every attachment that fits, by place.
func _shelf(slots: Array, width: float) -> Control:
	var ui = g.ui
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	var cw := (width - 28.0) / 3.0
	for s in GunMods.SLOTS:
		var v := VBoxContainer.new()
		v.custom_minimum_size = Vector2(cw, 0)
		v.add_theme_constant_override("separation", 5)
		v.add_child(ui.header(str(GunMods.SLOT_NAMES[s])))
		if slots.has(s):
			var gr := GridContainer.new()
			gr.columns = 2
			gr.add_theme_constant_override("h_separation", 6)
			gr.add_theme_constant_override("v_separation", 6)
			for m in GunMods.MODS:
				if str(GunMods.MODS[m].slot) == s:
					gr.add_child(card(str(m), (cw - 6.0) * 0.5))
			v.add_child(gr)
		else:
			v.add_child(ui.wrap_lbl({"muzzle": "Its barrel takes nothing more.", "under": "No room under this one."}.get(s, "No rail for a sight."), 8, Style.DIM, cw - 10.0))
		cols.add_child(v)
	return cols

func _again():
	if redraw.is_valid():
		redraw.call_deferred()

func card(m: String, w: float) -> Control:
	var ui = g.ui
	var d: Dictionary = GunMods.MODS[m]
	var on: bool = GunMods.on(gd).has(m)
	var n: int = g.gmods.loose(m)
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.3, 0.85, 1.0, 0.10) if on else Color(0.063, 0.161, 0.227, 0.35)
	sb.border_color = Style.ACCENT if on else Color(Style.NEON, 0.6 if n > 0 else 0.25)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(6)
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(w, 82)
	pc.tooltip_text = "%s. %s" % [str(d.short), str(d.desc)]
	pc.mouse_filter = Control.MOUSE_FILTER_STOP
	pc.mouse_entered.connect(func(): _point(m, true))
	pc.mouse_exited.connect(func():
		if not is_instance_valid(pc) or not pc.is_inside_tree() or not pc.get_global_rect().has_point(pc.get_global_mouse_position()):
			_point(m, false))
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 6)
	var spot := Control.new()          # where its model stands
	spot.custom_minimum_size = Vector2(w * 0.42, 0)
	spot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(spot)
	stage.show_item("mod_" + m, spot, "vx_gmod_%s@%s" % [m, str(gd.key)], {"yaw": -0.45, "pitch": 0.3, "room": 0.84, "glow": Color(Style.NEON if n > 0 or on else Color(0.5, 0.6, 0.7), 1.0)})
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 3)
	v.add_child(ui.wrap_lbl(str(d.name) + ("  x%d" % n if n > 0 else ""), 8, Style.WHITE if on or n > 0 else Style.TEXT, w * 0.5 - 16.0))
	var cost := roundf(float(d.price) * price_k)
	var bt: Button
	if on:
		bt = ui.btn("Take off", func():
			g.gmods.strip(gd, str(d.slot))
			_fly(m, false)
			_sound("unequip"), false, "", 8)
	elif n > 0:
		bt = ui.btn("Fit", func(): _fit(m, "equip"), false, "", 8)
	elif price_k > 0.0:
		bt = ui.btn("Buy ₢%s" % g.fmt(cost), func():
			if g.gmods.buy(m, cost):
				_fit(m, "purchase"), float(g.S.credits) < cost, "Not enough credits" if float(g.S.credits) < cost else "Buy it and fit it", 8)
	if bt != null:
		bt.set_meta("mod", m)
		bt.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		bt.mouse_filter = Control.MOUSE_FILTER_PASS
		v.add_child(bt)
	else:
		v.add_child(ui.wrap_lbl("Not yours yet", 8, Style.DIM, w * 0.5 - 16.0))
	h.add_child(v)
	pc.add_child(h)
	return pc

func _fit(m: String, sound: String):
	var slot := str(GunMods.MODS[m].slot)
	for o in GunMods.on(gd):
		if GunMods.MODS[o].slot == slot:
			_fly(o, false)
	if g.gmods.fit(gd, m):
		_fly(m, true)
	_sound(sound)

func _fly(m: String, on: bool):
	flying = flying.filter(func(f): return f.mod != m)
	flying.append({"mod": m, "on": on, "t": 0.0})

# ---------------------------------------------------------------- the 3D side

## The gun as it is drawn now: without what is still in the air, and without
## what the attachment pointed at would push off.
func _model() -> String:
	var l := GunMods.on(gd).filter(func(m): return not flying.any(func(f): return f.on and f.mod == m))
	if peek != "" and not GunMods.on(gd).has(peek):
		l = l.filter(func(m): return GunMods.MODS[m].slot != GunMods.MODS[peek].slot)
	return "vx_gun_" + str(gd.key) + ("" if l.is_empty() else "+" + "+".join(l))

## A gun cell (length, thickness, height) as a point of its model, world units from
## the model's middle (stage3d.gd pin()).
func _cell(c: Vector3) -> Vector3:
	var gun: Dictionary = GunMods.data().guns[str(gd.key)]
	var way: Array = gun.poses.gun
	var q := GunMods._vec(way[0]) + GunMods._vec(way[1]) * c.x + GunMods._vec(way[2]) * (c.y - float(GunMods.data().mid) - 0.5) + GunMods._vec(way[3]) * c.z
	var s = stage.vox.sprite("vx_gun_" + str(gd.key))
	return Vector3(q.x, -q.y, q.z - float(s.depth) * 0.5) * Voxel.VOXEL * float(s.get("fine", 1.0))

## The middle of an attachment where it sits on this gun.
func _seat(m: String) -> Vector3:
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for c: Vector3i in GunMods.cells(GunMods.data().guns[str(gd.key)], m):
		lo = lo.min(Vector3(c))
		hi = hi.max(Vector3(c) + Vector3.ONE)
	return _cell((lo + hi) * 0.5)

## Where the line from a place's tag ends.
func _mount(s: String) -> Vector3:
	for m in GunMods.on(gd):
		if GunMods.MODS[m].slot == s:
			return _seat(m)
	var at: Array = GunMods.data().guns[str(gd.key)].mounts[s]
	return _cell(Vector3(float(at[0]) + 0.5, float(GunMods.data().mid) + 0.5, float(at[1])))

func _step(dt: float):
	if not stage.items.has("gun"):
		return
	var it: Dictionary = stage.items.gun
	for f in flying:
		f.t += dt / FLY
		if f.t >= 1.0 and f.on:
			sparks.append({"slot": str(GunMods.MODS[f.mod].slot), "t": 0.0})
			it.flash = 0.35
	flying = flying.filter(func(f): return f.t < 1.0)
	for s in sparks:
		s.t += dt * 2.4
	sparks = sparks.filter(func(s): return s.t < 1.0)
	it.flash = maxf(0.0, float(it.get("flash", 0.0)) - dt * 1.6)
	it.model = _model()
	it.extra = []
	for f in flying:
		var u: float = f.t if f.on else 1.0 - f.t
		var far := pow(1.0 - u, 2.0) * 22.0
		it.extra.append({"model": "vx_gmod_%s@%s" % [f.mod, str(gd.key)], "p": _seat(f.mod) + AWAY[GunMods.MODS[f.mod].slot] * far, "k": clampf(u * 3.0, 0.05, 1.0)})
	if peek != "" and not GunMods.on(gd).has(peek) and not flying.any(func(f): return f.mod == peek):
		it.extra.append({"model": "vx_gmod_%s@%s" % [peek, str(gd.key)], "p": _seat(peek) + AWAY[GunMods.MODS[peek].slot] * (1.0 + sin(stage.t * 3.0)) * 0.7, "ghost": Color(GHOST, 0.85 + 0.1 * sin(stage.t * 9.0))})
	# swung round to the place looked at
	var e := clampf(dt * 6.0, 0.0, 1.0)
	var want := Vector2(-0.32, 0.16)
	var to := Vector2.ZERO
	if looking != "" and it.has("way") and it.has("k"):
		want = LOOK[looking]
		to = -Stage3D.seen(it.way * _mount(looking), 1e6) * it.k * Vector2(0.75, 0.0 if looking == "muzzle" else 0.6)
	zoom = lerpf(zoom, 1.4 if looking != "" else 1.0, e)
	off = off.lerp(to, e)
	it.yaw = lerpf(it.yaw, want.x, e)
	it.pitch = lerpf(it.pitch, want.y, e)
	it.zoom = zoom
	it.off = off

## Lines from the tags to their places, and the sparks of a good fit.
func _lines(ci: Control):
	var inv := ci.get_global_transform().affine_inverse()
	for s in tags:
		var b = tags[s]
		if not is_instance_valid(b) or not b.is_inside_tree():
			continue
		var r := Rect2(inv * b.global_position, b.size)
		var p: Vector2 = stage.pin("gun", _mount(s))
		var a := Vector2(clampf(p.x, r.position.x, r.end.x), r.end.y if p.y > r.get_center().y else r.position.y)
		var elbow := Vector2(a.x + (p.x - a.x) * 0.35, a.y + signf(p.y - a.y) * minf(absf(p.y - a.y), 14.0))
		var col := Color(Style.NEON, 0.95 if looking == s else 0.6)
		ci.draw_polyline(PackedVector2Array([a, elbow, p]), col, 1.5, true)
		ci.draw_circle(p, 3.0, col)
		ci.draw_arc(p, 6.5 + sin(stage.t * 3.0), 0.0, TAU, 24, Color(col, 0.6), 1.2, true)
	for s in sparks:
		var p: Vector2 = stage.pin("gun", _mount(s.slot))
		for i in range(14):
			var d := Vector2.from_angle(i * 2.39996) * (10.0 + 46.0 * sqrt(s.t)) * (0.6 + 0.4 * fposmod(i * 0.618, 1.0)) + Vector2(0, 40.0 * s.t * s.t)
			var z: float = 5.0 * (1.0 - s.t)
			ci.draw_rect(Rect2(p + d - Vector2(z, z) * 0.5, Vector2(z, z)), Color(1.0, 0.95, 0.75, 1.0 - s.t))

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
		heading("ATTACHMENTS", "₢%s" % g.fmt(float(g.S.credits)))
		var vs: Vector2 = g.get_viewport().get_visible_rect().size
		page.build(box, rebuild, minf(1300.0, vs.x - 32.0) - 50.0, minf(860.0, vs.y - 28.0) - 130.0)
