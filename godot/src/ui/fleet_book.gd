extends RefCounted
## Ship > Collection: every ship there is, a row for each maker, dark until it
## is yours, and what each row pays (careers/harbour.gd). Last the one-off
## ships of the auctions. Its pictures are Broadside's (broadside/ship_art.gd):
## a hundred hulls in 3D would not fit in a phone's memory.

const Style := preload("res://src/ui/ui_style.gd")
const Page := preload("res://src/ui/page_kit.gd")
const PageStage := preload("res://src/ui/page_stage.gd")
const ShipArt := preload("res://src/broadside/ship_art.gd")
const Harbour := preload("res://src/careers/harbour.gd")
const Refit := preload("res://src/core/refit.gd")

const HIGH := 92.0
const DARK := Color(0.10, 0.13, 0.17)

var ui
var g
var pics := {}                   # hull key -> its picture, while the page is open

func _init(owner_ui):
	ui = owner_ui
	g = owner_ui.g

func build(body: VBoxContainer):
	var hb = g.harbour
	hb.sync()
	body = PageStage.page(ui, body)
	body.tree_exited.connect(func():
		if not ui.win.visible or ui.tab != "collection":
			pics.clear())
	var n: int = g.db.data.HULLS.size()
	var got: int = hb.total()
	var worth := 0.0
	for i in range(n):
		if hb.have(i):
			worth += float(g.db.hull(i).price)
	var paid := 0
	var pays := 0
	for m in hb.rows():
		for s in hb.steps(m):
			pays += 1
			paid += 1 if hb.reached(m, s.key) else 0
	body.add_child(Page.tiles(ui, [["YOUR SHIPS", "%d of %d" % [got, n], float(got) / n, Style.CYAN],
		["MOORED OUTSIDE", "%d of %d" % [hb.count(), hb.ROOM], float(hb.count()) / hb.ROOM, Style.GOOD],
		["MAKERS' REWARDS", "%d of %d" % [paid, pays], float(paid) / pays, Style.GOLD],
		["WORTH NEW", "₢" + g.fmt(worth), -1.0, Style.GOLD]], 190.0))
	body.add_child(Page.intro(ui, "Your first %d ships have a bay in the hangar, the rest moor in the ring outside your base. Fly up to one there to change ships. Tap a ship to choose where it goes." % hb.BAYS))
	for m in hb.rows():
		_row(body, m)
	_one_offs(body)

func _row(body: VBoxContainer, m: String):
	var hb = g.harbour
	var col := Color(Harbour.COLS[m])
	var ids: Array = hb.ships(m)
	var got: int = ids.filter(hb.have).size()
	var head: Label = ui.header("%s   %d of %d" % [m, got, ids.size()])
	head.add_theme_color_override("font_color", col)
	body.add_child(head)
	var f := Page.flow()
	for s in hb.steps(m):
		var k: int = hb.need(m, s)
		var done: bool = got >= k
		var what: String = s.text
		if s.key == "paint":
			for p in Refit.PAINTS:
				if str(p.get("maker", "")) == m:
					f.add_child(Refit.swatch(p, Vector2(16, 16)))
					what = "Their colours, %s: free at any paint shop, for any ship" % p.name
		f.add_child(Page.chip(ui, ("%s" if done else "At %d:  %%s" % k) % what, col if done else Style.DIM))
	body.add_child(f)
	var gr := Page.grid(ui, 150.0, 8)
	body.add_child(gr)
	for i in ids:
		ui.later(gr, func(): return _tile(i, Page.cell_w(gr), col))

func _tile(i: int, w: float, col: Color) -> Control:
	var hb = g.harbour
	var h: Dictionary = g.db.hull(i)
	var mine: bool = hb.have(i)
	var c := Page.card(ui, w, {"col": col if mine else Style.DIM, "title": str(h.name), "sub": where(i) if mine else hb.how(i), "dim": not mine,
		"tag": "" if mine or g.laurels.earned_only(i) else g.fmt(g.purchases.hull_cost(i)), "tag_col": Style.DIM, "tip": "%s\n%s\n%s" % [h.brand, h.role, h.get("desc", "")]})
	var words: Control = c.get_child(0)
	c.remove_child(words)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pic := TextureRect.new()
	pic.texture = picture(str(h.key))
	pic.custom_minimum_size = Vector2(0, HIGH)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not mine:
		pic.modulate = DARK
	v.add_child(PageStage.plate(pic, col, mine))
	v.add_child(words)
	c.add_child(v)
	if mine:
		c.mouse_filter = Control.MOUSE_FILTER_PASS
		c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var at := [Vector2.INF]          # a drag scrolls the page, a tap opens the ship
		c.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
				if e.pressed:
					at[0] = e.global_position
				elif e.global_position.distance_to(at[0]) < 12.0:
					ui.sel_hull = i
					ui.open("shipyard"))
	return c

## Where a ship of yours is.
func where(i: int) -> String:
	if i == int(g.S.hull_id):
		return "You fly it"
	if g.ownership.ready_copies(i) <= 0:
		return "Coming back from the insurers"
	if g.flagship.is_parked() and int(g.flagship.parked().hull) == i:
		return "Parked at %s" % str(g.db.planets[int(g.flagship.parked().wi)].name)
	if g.ownership.at_hand(i) < 1:
		return g.guards.where(i) if g.guards.count(i) > 0 else "Aboard your capital ship"
	if g.harbour.moored(i):
		return "Moored, berth %d" % (g.harbour.berth_of(i) + 1)
	return "In the vault" if g.home.hidden_ships().any(func(h): return int(h) == i) else "In the hangar"

func picture(key: String) -> Texture2D:
	if not pics.has(key):
		var im := ShipArt.read(key)
		if im != null:
			var u := im.get_used_rect()          # the ship alone, whatever its place on the card
			im = im.get_region(u) if u.has_area() else im
			im.generate_mipmaps()
		pics[key] = ImageTexture.create_from_image(im) if im != null else null
	return pics[key]

func _one_offs(body: VBoxContainer):
	var lots: Array = Refit.PAINTS.filter(func(p): return p.has("model"))
	var have := func(p: Dictionary) -> bool:
		var i: int = g.purchases._hull_id(str(p.hull))
		return g.harbour.have(i) and g.purchases.refit.paints_owned(i).has(str(p.key))
	body.add_child(ui.header("One of a kind   %d of %d" % [lots.filter(have).size(), lots.size()]))
	body.add_child(Page.intro(ui, "There is one of each in the galaxy, and it only changes hands at a ship auction."))
	var gr := Page.grid(ui, 150.0, 8)
	body.add_child(gr)
	for p in lots:
		var mine: bool = have.call(p)
		gr.add_child(Page.tile(ui, Page.cell_w(gr), HIGH, {"model": str(p.model), "spec": {"dim": 0.0 if mine else 0.93}, "col": Color(str(p.col2)) if mine else Style.DIM,
			"title": str(p.name), "sub": str(p.does) if mine else "Only at auction", "dim": not mine, "tip": str(p.from)}))
