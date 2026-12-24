extends SceneTree
## Dev tool: the 3D pictures of things for sale (src/ui/ware_model.gd).
##   xvfb-run -a godot --path godot -s res://tools/ware_shot.gd -- out_dir what [what ...]
## what: "sheet[:<page>]" (one of everything the shops sell, 84 a page),
## "shop:<zone id>[:<n>]" (a shop's counter with thing n picked), "card:<zone
## id>[:<n>]" (the card at a display), "deal:<hull>" (the Sales Hall's sheet
## of a ship), "desk", "paint[:<scheme>]", "decor". Saves <what>.png and prints
## the time a frame takes.

const Ware := preload("res://src/ui/ware_model.gd")
const Stage3D := preload("res://src/ui/stage3d.gd")
const Card := preload("res://src/stations/shop_card.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Items := preload("res://src/stations/shop_items.gd")
const CityShop := preload("res://src/planets/city_shop.gd")
const Sales := preload("res://src/stations/sales_ui.gd")

var game: Node
var frame := 0
var out := "/tmp/ware_shots"
var what: Array = []
var step := 0
var last := 0
var wait := 0
var open: Control

## The Sales Hall, as far as its panels ask for it.
class Hall extends RefCounted:
	var g
	func desk_groups() -> Array:
		var by := {}
		for i in range(g.db.data.HULLS.size()):
			var h: Dictionary = g.db.hull(i)
			if int(h.get("price", 0)) > 0:
				by.get_or_add(str(h.get("brand", "")), []).append(i)
		return by.keys().map(func(k): return {"name": k, "hulls": by[k], "col": Color("#57b8ff")})

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else out
	what = a.slice(1) if a.size() > 1 else ["sheet", "shop:guns", "card:guns"]
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	if wait in [1, 2, 3]:
		print("  frame ", Time.get_ticks_msec() - last, " ms")
	last = Time.get_ticks_msec()
	RenderingServer.render_loop_enabled = wait > 0 and wait <= 4
	if frame == 40:
		var g = game
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.S.credits = 480200.0
	if frame <= 40:
		return false
	if wait > 0:
		wait -= 1
		if wait == 0:
			root.get_texture().get_image().save_png("%s/%s.png" % [out, str(what[step]).replace(":", "_")])
			print("saved ", what[step])
			step += 1
			if step >= what.size():
				OS.kill(OS.get_process_id())
				return true
		return false
	if root.has_node("LoadingScreen"):
		root.get_node("LoadingScreen").free()
	if open != null and is_instance_valid(open):
		open.free()
	open = _open(str(what[step]).split(":"))
	game.ui.root.add_child(open)
	wait = 12
	return false

func _open(a: PackedStringArray) -> Control:
	var g = game
	var n := int(a[2]) if a.size() > 2 else 0
	match a[0]:
		"shop":
			var s = CityShop.new(g, null, a[1])
			s.sel = n
			s.rebuild()
			return s
		"card":
			var items = Items.new(g)
			var l: Array = items.plain(items.stock(a[1]))
			var zi := Items.zone_index(a[1])
			var p := PanelContainer.new()
			p.add_theme_stylebox_override("panel", Kiosk.frame(Items.livery(zi), 10.0))
			p.position = Vector2(900, 76)
			var b := VBoxContainer.new()
			p.add_child(b)
			var it: Dictionary = l[mini(n, l.size() - 1)]
			Card.build(g, b, it, items.info(it), zi, func(t, c): return Kiosk.action_bar(g, t, func(): pass, c, "E", true), {"stage": Stage3D.new(g), "width": 340.0})
			return p
		"deal":
			return Sales.Deal.new(g, Hall.new(), {"kind": "ship", "hull": int(a[1])}, "custom" if a.size() > 2 else "buy")
		"desk":
			var h := Hall.new()
			h.g = g
			return Sales.Desk.new(g, h)
		"paint":
			var c = preload("res://src/stations/paint_shop.gd").Counter.new(g, null)
			if a.size() > 1:
				Ware.repaint(c.ship_stage, a[1])
			return c
		"decor":
			return preload("res://src/stations/decor_shop.gd").new(g, null)
	return sheet(g, int(a[1]) if a.size() > 1 else 0)

## One of everything the shops here sell: [[item, info]].
static func wares(g) -> Array:
	var items = Items.new(g)
	items.city = true
	var got := {}
	for z in Items.ZONES:
		for it in items.plain(items.stock(str(z.id))) + (items.catalogue(str(z.id)) if items.CATALOGUE.has(str(z.id)) else []):
			got[str(it.kind) + ":" + str(it.key)] = it
	return got.values().map(func(it): return [it, items.info(it)])

static func sheet(g, page: int) -> Control:
	var grid := GridContainer.new()
	grid.columns = 12
	grid.custom_minimum_size = Vector2(1570, 860)
	var st := Stage3D.new(g)
	st.begin()
	var i := 0
	for w in wares(g).slice(page * 84, page * 84 + 84):
		var p := Panel.new()
		p.custom_minimum_size = Vector2(126, 116)
		p.clip_contents = true
		p.add_child(g.ui.lbl(str(w[0].kind) + " " + str(w[1].name), 8, Color.WHITE))
		grid.add_child(p)
		Ware.show(g, st, "s%d" % i, p, w[0], w[1], Color("#57b8ff"))
		i += 1
	st.finish()
	return Stage3D.under(st, grid, true)
