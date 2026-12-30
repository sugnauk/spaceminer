extends Control
## Decorate mode for your ship interior in the hangar (v0.25). While you
## walk aboard, a "Decorate" button shows bottom right, beside the Wristlink's. In the mode:
##  * pick a piece you own from the list on the right: a ghost follows the
##    tile under the cursor (outlined green where it fits, red where it
##    doesn't); click to place it, R to turn it;
##  * with nothing picked, click a placed piece to pick it up and move it
##    (R turns it, click puts it down, Esc puts it back where it was);
##  * X or Delete takes the piece under the cursor (or the one you carry)
##    back into your inventory;
##  * Esc or Done leaves the mode.
## Pieces stand on the deck's side tiles: never on the bridge or the centre
## aisle (rugs may cover the aisle), never on fittings, crates or you.
## Placed decor is drawn by draw() (the hangar calls it after the ship) and
## blocks walking (blocks()). base_decor.gd is the same mode in your home base.

const Decor := preload("res://src/stations/decor.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Air := preload("res://src/art/air.gd")

var room                         # hangar.gd
var g
var active := false
var sel_key := ""                # piece picked from the inventory
var carry := -1                  # id of a placed piece being moved
var carry_from := {}             # {x, y, rot} to put it back
var rot := 0
var hover := Vector2i(-99, -99)  # tile under the cursor
var hover_lock := false          # dev renders: keep hover where it was set
var t := 0.0
var solids: Array = []           # blockers of the placed pieces
var solids_sig := ""
var shuts := false                # _shuts()'s last answer, and what it was asked
var shuts_sig := ""
var solids_dirty := true
var deco_btn: Button
var panel: PanelContainer
var list: VBoxContainer

func _init(r):
	room = r
	g = r.g
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if g != null and g.get("ui") != null and g.ui.get("theme_res") != null:
		theme = g.ui.theme_res
	deco_btn = Button.new()
	deco_btn.text = "Decorate"
	deco_btn.tooltip_text = "Place plants, furniture and decor here"
	deco_btn.custom_minimum_size = Vector2(120, 34)
	deco_btn.pressed.connect(enter)
	add_child(deco_btn)
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.panel(Color("#5fae4a"), 10.0, Color("#8fe07a")))
	panel.custom_minimum_size = Vector2(260, 0)
	panel.visible = false
	panel.add_to_group("pad_surface")        # a pad works the piece list (controls.gd)
	panel.set_meta("pad_own_stick", true)    # the left stick moves the tile cursor
	add_child(panel)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(260, 380)
	panel.add_child(sc)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	sc.add_child(list)
	if OS.get_cmdline_user_args().has("--decor-demo") and here():
		demo.call_deferred()

func decor():
	return g.get("decor") if g != null else null

func space() -> String:
	return Decor.ship_space(str(room.hull_key))

func ship():
	return room.ship

# What the home base answers in its own way (base_decor.gd):

## More to put up than what you own as decor, over the list of it.
func extras():
	pass

## Drawn onto a piece once it stands: a photo in its frame.
func onto(_v, _e: Dictionary, _p: Vector2):
	pass

## There is somewhere to decorate.
func here() -> bool:
	return ship() != null

## A placed piece is in this place.
func mine(e: Dictionary) -> bool:
	return str(e.space) == space()

## The tile grid a piece stands on.
func tiles_of(_e: Dictionary) -> Callable:
	return tile_fn()

## Floor height at a point.
func lift(_p: Vector2) -> float:
	return float(ship().DECK_Z)

## Something that ends the mode has begun.
func busy() -> bool:
	return room.launch >= 0.0 or bool(room.player.seated)

## Step the tile cursor (a pad's stick).
func nudge(d: Vector2i):
	hover = Vector2i(clampi(hover.x + d.x, -2, 64), clampi(hover.y + d.y, -1, int(ship().deck)))

## The Decorate button shows while you walk aboard your ship.
func can_decorate() -> bool:
	return decor() != null and ship() != null and not bool(room.player.seated) and room.arrive < 0.0 and room.launch < 0.0 \
		and room.modal == null and ship().on_deck(room.player.p)

# ------------------------------------------------------------------ mode

func enter():
	if not can_decorate() and not active:
		return
	active = true
	sel_key = ""
	carry = -1
	rot = 0
	if here():
		hover = player_tile()
	rebuild()

func leave():
	if carry >= 0:
		put_back()
	active = false
	sel_key = ""
	panel.visible = false

func pick(key: String):
	if carry >= 0:
		put_back()
	sel_key = key if sel_key != key else ""
	rot = 0
	rebuild()

func rebuild():
	panel.visible = active
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	if not active:
		return
	list.add_child(_lbl("DECORATE", 14, Color.WHITE))
	if g != null and g.get("controls") != null and g.controls.shown_device() == "pad":
		list.add_child(_wrap(g.controls.fill("Pick a piece with the d-pad and [A], move the cursor with {move}, {decor_place} places it. {decor_turn} turns it. {decor_place} on a placed piece moves it, {decor_remove} takes it back. {decor_done} to finish.")))
	else:
		list.add_child(_wrap(g.controls.fill("Pick a piece, click a tile to place it. {decor_turn} turns it. Click a placed piece to move it, {decor_remove} takes it back. Esc to finish.") if g != null and g.get("controls") != null else "Pick a piece, click a tile to place it. R turns it. Click a placed piece to move it, X takes it back. Esc to finish."))
	extras()
	var inv: Array = decor().inventory()
	if inv.is_empty():
		list.add_child(_wrap("You have nothing left to place. Buy plants and furniture at GREEN THUMB on Industrial Row, and each station's own special at HABITAT WORKS."))
	for it in inv:
		var k: String = it[0]
		var b := Button.new()
		b.text = ("> " if k == sel_key else "") + "%s  x%d" % [str(Decor.info(k).name), int(it[1])]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(pick.bind(k))
		list.add_child(b)
	var done := Button.new()
	done.text = "Done"
	done.pressed.connect(leave)
	list.add_child(done)

func _lbl(text: String, size: int, col: Color) -> Label:
	if g != null and g.get("ui") != null:
		return g.ui.lbl(text, size, col)
	var l := Label.new()
	l.text = text
	return l

func _wrap(text: String) -> Label:
	if g != null and g.get("ui") != null:
		return g.ui.wrap_lbl(text, 8, Color("#8d99a8"), 230)
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	return l

# ------------------------------------------------------------- tiles

func tile_fn() -> Callable:
	return func(c: float, r: float) -> Vector2: return ship().tile(c, r)

## Whether a tile of your ship can hold a piece on this layer.
func ok_tile(tl: Vector2i, layer: String) -> bool:
	var s = ship()
	if s == null or tl.y < 0 or tl.y >= int(s.deck):
		return false
	var sp: Array = s.row_span(tl.y)
	if sp.is_empty() or tl.x < int(sp[0]) or tl.x > int(sp[1]):
		return false
	if str(sp[2]) in ["nose", "bridge"]:
		return false
	if layer == "wall":
		return true
	if layer == "main" and s.drawn.is_empty() and absf(tl.x + 0.5 - float(s.cc)) < 0.6:
		return false                                # keep the aisle clear (rugs may cover it)
	var c: Vector2 = s.tile(tl.x + 0.5, tl.y + 0.5)
	var box := Rect2(c - Vector2(T() * 0.3, T() * 0.3), Vector2(T() * 0.6, T() * 0.6))
	for so in s.solids:
		if (so as Rect2).intersects(box):
			return false
	for so in s.crate_solids:
		if (so as Rect2).intersects(box):
			return false
	var pb := Rect2(room.player.p - Vector2(6, 4), Vector2(12, 8))
	if layer == "main" and pb.intersects(box):
		return false
	return layer != "main" or s.drawn.is_empty() or not _shuts(tl)

## On a deck drawn by hand the way through winds between its pieces: whether
## what you hold (or a piece on this tile) would shut you out of part of it.
func _shuts(tl: Vector2i) -> bool:
	var e := {"key": held_key(), "x": tl.x, "y": tl.y, "rot": rot}
	if e.key != "":
		var a := anchor_for(e.key, rot)
		if Decor.tiles(e.key, a.x, a.y, rot).has(tl):
			e.x = a.x
			e.y = a.y
	var sig := "%s:%d" % [str(e), (decor().st().placed as Array).size()]
	if sig != shuts_sig:
		shuts_sig = sig
		var s = ship()
		var it := Decor.solid(e, tile_fn()) if e.key != "" else Rect2(s.tile(tl.x, tl.y), Vector2(T(), T()))
		shuts = it.size != Vector2.ZERO and not s.leaves_way(_placed_solids() + [it])
	return shuts

## What the placed pieces block.
func _placed_solids() -> Array:
	var out: Array = []
	for e in decor().st().placed:
		if mine(e) and int(e.id) != carry:
			var r := Decor.solid(e, tiles_of(e))
			if r.size != Vector2.ZERO:
				out.append(r)
	return out

## A ship whose deck was redrawn since you furnished it: pieces that now stand
## in something, or in the way, go back to your store.
func settle():
	var s = ship()
	if s == null or s.drawn.is_empty():
		return
	var kept: Array = []
	for e in decor().st().placed.duplicate():
		if not mine(e) or int(e.id) == carry:
			continue
		var r := Decor.solid(e, tiles_of(e))
		if r.size == Vector2.ZERO:
			continue
		if s.solids.any(func(q): return (q as Rect2).intersects(r)) or not s.leaves_way(kept + [r]):
			decor().remove(int(e.id))
		else:
			kept.append(r)

func T() -> float:
	return Decor.T

## The ship tile under a screen point.
func tile_at(sp: Vector2) -> Vector2i:
	var s = ship()
	var p: Vector2 = (sp - room.world.position) / room.world.scale + Vector2(0, float(s.DECK_Z) * float(room.vox.view_tan))
	var q: Vector2 = (p - s.o) / T()
	return Vector2i(int(floor(q.x)), int(floor(q.y)))

## The anchor tile for a piece under the cursor (big pieces centre on it).
func anchor_for(key: String, r: int) -> Vector2i:
	var f := Decor.footprint(key, r)
	return hover - Vector2i((f.x - 1) / 2, (f.y - 1) / 2)

func held_key() -> String:
	if carry >= 0:
		return str(decor().entry(carry).get("key", ""))
	return sel_key

func ghost_fits() -> bool:
	var k := held_key()
	if k == "":
		return false
	var a := anchor_for(k, rot)
	return decor().fits(space(), k, a.x, a.y, rot, carry, ok_tile)

# ------------------------------------------------------------- actions

func click():
	var d = decor()
	var k := held_key()
	if k != "":
		var a := anchor_for(k, rot)
		if carry >= 0:
			if d.move(carry, a.x, a.y, rot, ok_tile, space()):
				carry = -1
				_changed()
				_tick()
		else:
			if d.place(k, space(), a.x, a.y, rot, ok_tile) >= 0:
				Air.pulse(room, tile_fn().call(hover.x + 0.5, hover.y + 0.5), Color(1.0, 0.82, 0.55), 80.0)     # the room notices
				if d.owned(k) <= 0:
					sel_key = ""
				_changed()
				_tick()
				rebuild()
		return
	var e: Dictionary = d.at(space(), hover.x, hover.y)
	if not e.is_empty():
		carry = int(e.id)
		carry_from = {"x": int(e.x), "y": int(e.y), "rot": int(e.rot)}
		rot = int(e.rot)
		_changed()

func put_back():
	carry = -1
	carry_from = {}
	_changed()

func take_back():
	var d = decor()
	var id := carry
	if id < 0:
		var e: Dictionary = d.at(space(), hover.x, hover.y)
		id = int(e.get("id", -1))
	if id >= 0 and d.remove(id):
		carry = -1
		_changed()
		_tick()
		rebuild()

func turn():
	var k := held_key()
	if k != "" and Decor.turns(k):
		rot = (rot + 1) % 4

func _tick():
	if g != null and g.get("audio") != null:
		g.audio.play("tick", Vector2.ZERO)

func _changed():
	solids_dirty = true

func _unhandled_input(e: InputEvent):
	if not active or g == null or g.get("controls") == null:
		return
	var c = g.controls
	if c.hit(e, "decor_turn"):
		turn()
	elif c.hit(e, "decor_remove"):
		take_back()
	elif c.hit(e, "decor_done") or c.hit(e, "menu"):
		if carry >= 0:
			put_back()
		elif sel_key != "":
			sel_key = ""
			rebuild()
		else:
			leave()
	elif c.hit(e, "decor_place"):
		if e is InputEventMouse:
			hover = tile_at(e.position)
		click()
	elif c.hit(e, "decor_cancel"):
		if carry >= 0:
			put_back()
		else:
			sel_key = ""
			rebuild()
	else:
		return
	get_viewport().set_input_as_handled()

## With a pad the left stick steps the tile cursor (the d-pad and A work the
## piece list on the right).
var pad_dir := Vector2i.ZERO
var pad_t := 0.0

func pad_cursor(dt: float):
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down", 0.5)
	var d := Vector2i.ZERO
	if v.length() > 0.5:
		d = Vector2i(signi(roundi(v.x)), signi(roundi(v.y)))
	if d == Vector2i.ZERO:
		pad_dir = d
		return
	if d != pad_dir:
		pad_dir = d
		pad_t = 0.3
	else:
		pad_t -= dt
		if pad_t > 0.0:
			return
		pad_t = 0.14
	nudge(d)

func player_tile() -> Vector2i:
	var s = ship()
	var q: Vector2 = ((room.player.p as Vector2) - s.o) / T()
	return Vector2i(int(floor(q.x)), int(floor(q.y)))

# ----------------------------------------------------------------- step

func _process(dt: float):
	t += dt
	var vs := get_viewport_rect().size
	var show := can_decorate() and not active
	deco_btn.visible = show
	deco_btn.position = Vector2(vs.x - deco_btn.size.x - 168.0, vs.y - 54.0)      # left of the Wristlink button
	panel.position = Vector2(vs.x - panel.size.x - 18.0, 70.0)
	if active and (not here() or busy()):
		leave()
	if active and not hover_lock and here():
		if g != null and g.get("controls") != null and g.controls.device == "pad":
			pad_cursor(dt)
		else:
			hover = tile_at(get_viewport().get_mouse_position())
	queue_redraw()

## Blockers of the placed pieces (rebuilt when they change).
func blocks(box: Rect2) -> bool:
	if decor() == null or not here():
		return false
	var st: Dictionary = decor().st()
	var sig := "%d:%d:%d" % [(st.placed as Array).size(), int(st.next), carry]
	if solids_dirty or sig != solids_sig:
		if solids_sig == "":
			settle()
		solids = _placed_solids()
		solids_sig = sig
		solids_dirty = false
	for r in solids:
		if (r as Rect2).intersects(box):
			return true
	return false

# ----------------------------------------------------------------- draw

## Placed decor and the ghost (into the hangar's voxel layer).
func draw(v):
	var d = decor()
	if d == null or not here():
		return
	var lit := 0
	for e in d.st().placed:
		if not mine(e) or int(e.id) == carry:
			continue
		var p := Decor.centre(e, tiles_of(e))
		if not room.visible_at(p, 80.0, lift(p)):
			continue
		if Decor.draw_entry(v, e, p, lift(p), room.t, Color(0, 0, 0, 1), 0.0, lit < 4):
			lit += 1
		onto(v, e, p)
	if not active:
		return
	var k := held_key()
	if k == "":
		return
	var a := anchor_for(k, rot)
	var ge := {"key": k, "x": a.x, "y": a.y, "rot": rot}
	var gp := Decor.centre(ge, tiles_of(ge))
	Decor.draw_entry(v, ge, gp, lift(gp), room.t, Color(0, 0, 0, 1), 0.5, false)
	onto(v, ge, gp)

## Tile outlines under the ghost (screen space).
func _draw():
	if not active or not here():
		return
	var k := held_key()
	var tl: Array = []
	var col := Color(0.55, 1.0, 0.55, 0.9)
	if k != "":
		var a := anchor_for(k, rot)
		tl = Decor.tiles(k, a.x, a.y, rot)
		if not ghost_fits():
			col = Color(1.0, 0.35, 0.3, 0.9)
	else:
		tl = [hover]
		col = Color(0.5, 0.9, 1.0, 0.6)
	var grid := tiles_of({})
	for c in tl:
		var cv: Vector2i = c
		var pts := PackedVector2Array()
		for o in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(0, 0)]:
			var q: Vector2 = grid.call(cv.x + o.x, cv.y + o.y)
			pts.append(room.to_screen(q, lift(q)))
		draw_polyline(pts, col, 2.0)

# ------------------------------------------------------------------ dev

## --decor-demo: a furnished ship for renders, with the mode open and a
## glowing bloom on the cursor.
func demo():
	var d = decor()
	if d == null or ship() == null:
		return
	var s = ship()
	room.player.seated = false
	for k in ["rug", "sofa", "palm", "bloom", "shelf", "lamp_floor", "fern", "table_coffee", "poster_belt", "neon_planet", "bonsai", "chair_lounge", "tree_small", "screen", "bloom"]:
		d.grant(k)
	var want := ["rug", "sofa", "palm", "shelf", "lamp_floor", "fern", "table_coffee", "poster_belt", "neon_planet", "bonsai", "chair_lounge", "tree_small", "screen"]
	for k in want:
		var done := false
		for r in range(int(s.deck)):
			for c in range(int(s.cols)):
				if done:
					break
				for rr in [0, 1]:
					if not done and d.fits(space(), k, c, r, rr, -1, ok_tile):
						done = d.place(k, space(), c, r, rr, ok_tile) >= 0
	_changed()
	var hb: int = s.first_row("hab")
	if hb < 0:
		hb = s.first_row("hall")
	room.player.p = s.tile(float(s.cc), float(maxi(hb, 0)) + 1.2)
	room.player.face = PI * 0.5
	room.zoom = 4.6
	active = true
	sel_key = "bloom"
	hover_lock = true
	for r in range(int(s.deck) - 1, -1, -1):
		for c in range(int(s.cols)):
			if ok_tile(Vector2i(c, r), "main") and d.at(space(), c, r, "main").is_empty():
				hover = Vector2i(c, r)
	rebuild()
