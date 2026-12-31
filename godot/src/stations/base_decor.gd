extends "res://src/stations/decor_mode.gd"
## Decorate mode in your home base (and in stations you own): the same mode as
## aboard your ship (decor_mode.gd), on the base's rooms.
##  * A piece belongs to a room: space "base:<site>:<room id>", its tile counted
##    from the room's own corner, so it stays put when the base grows round it.
##  * It stands on open floor: not in a doorway or the tile inside it, not on
##    anything the room has, nor where you stand to use something. Bays, the
##    cargo bay, the firing range and corridors stay clear (CLEAR).
##  * Your photos (pictures.gd) hang here too: pick one under "Your photos", R
##    changes its frame, and it goes back to your album when you take it down.
##  * tidy() runs when the base opens: a piece whose room is gone, or whose tile
##    has since been built on, goes back into your inventory.

const CLEAR := ["corridor", "cargo", "range", "hangar_s", "hangar_m", "hangar_l", "hangar_xl", "ore"]
const Pictures := preload("res://src/stations/pictures.gd")
const Voxel := preload("res://src/art/voxel.gd")
const ART := "vx_at_art"          # the painting a room starts with
const USE_GAP := 0.75             # tiles kept free round where you use things

var hroom := -1                  # the room under the cursor

var shot := -1                   # the photo you picked, while sel_key is a frame
var look := 0                    # its frame and size, kept for the next
var large := true

func prefix() -> String:
	return "base:%d:" % int(g.home.site)

func space() -> String:
	return prefix() + str(hroom)

func mine(e: Dictionary) -> bool:
	return str(e.space).begins_with(prefix())

func room_of(e: Dictionary) -> int:
	return int(str(e.space).trim_prefix(prefix())) if e.has("space") else hroom

func corner(id: int) -> Vector2i:
	var r: Dictionary = room.room_by_id.get(id, {})
	return (r.rect as Rect2i).position if not r.is_empty() else Vector2i.ZERO

func here() -> bool:
	return room != null and not room.tiles.is_empty()

func tiles_of(e: Dictionary) -> Callable:
	var o := Vector2(corner(room_of(e)))
	return func(c: float, r: float) -> Vector2: return (o + Vector2(c, r)) * T()

func lift(p: Vector2) -> float:
	return room.depth.rise(p) if room.depth != null else 0.0

func can_decorate() -> bool:
	return decor() != null and here() and not bool(room.player.seated) and room.arrive < 0.0 and room.launch < 0.0 \
		and room.sleep_t < 0.0 and not room.leaving and room.modal == null and not room.in_ship()

func busy() -> bool:
	return room.launch >= 0.0 or bool(room.player.seated) or room.leaving or room.modal != null

func ok_tile(tl: Vector2i, layer: String) -> bool:
	return free_tile(hroom, tl, layer)

## Whether a room's tile can hold a piece on this layer. `stand`: you may be
## standing on it (checking pieces that are already down).
func free_tile(id: int, tl: Vector2i, layer: String, stand := false) -> bool:
	var r: Dictionary = room.room_by_id.get(id, {})
	if r.is_empty() or CLEAR.has(str(r.key)):
		return false
	var q := tl + (r.rect as Rect2i).position
	if int(room.tiles.get(q, -1)) != id or not (r.rect as Rect2i).has_point(q):
		return false
	if layer == "wall":
		return not room.tiles.has(q + Vector2i.UP)      # it needs a wall behind it
	var c := (Vector2(q) + Vector2(0.5, 0.5)) * T()
	var box := Rect2(c - Vector2.ONE * T() * 0.3, Vector2.ONE * T() * 0.6)
	if not bare(box):
		return false
	if layer != "main":
		return true
	# doorways, and the tile inside one
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if room.tiles.has(q + d) and int(room.tiles[q + d]) != id:
			return false
	for s in room.stations:
		if (s.p as Vector2).distance_to(c) < T() * USE_GAP:
			return false
	if not room.bed.is_empty() and (room.bed[1] as Vector2).distance_to(c) < T() * USE_GAP:
		return false
	return stand or not Rect2(room.player.p - Vector2(6, 4), Vector2(12, 8)).intersects(box)

## Nothing of the room's own fills this box (decor.fits() looks after your pieces).
func bare(box: Rect2) -> bool:
	for s in room.solids:
		if (s as Rect2).intersects(box):
			return false
	return room.ship == null or not room.ship.blocked(box, box.get_center())

func tile_at(sp: Vector2) -> Vector2i:
	var p: Vector2 = (sp - room.world.position) / room.world.scale
	var q := p
	for i in range(3):
		q = p + Vector2(0, lift(q) * float(room.vox.view_tan))      # raised floors
	return local(Vector2i((q / T()).floor()))

## A base tile as the room it is in counts it; that room becomes the cursor's.
func local(q: Vector2i) -> Vector2i:
	var id := int(room.tiles.get(q, -1))
	if id >= 0:
		hroom = id
	return q - corner(hroom)

func nudge(d: Vector2i):
	var q := hover + corner(hroom) + d
	if room.tiles.has(q):
		hover = local(q)

func player_tile() -> Vector2i:
	return local(Vector2i(((room.player.p as Vector2) / T()).floor()))

## Pieces that no longer have a place go back into your inventory.
func tidy() -> int:
	var gone: Array = []
	for e in decor().st().placed:
		if not mine(e):
			continue
		var k := str(e.key)
		for tl in Decor.tiles(k, int(e.x), int(e.y), int(e.rot)):
			if not free_tile(room_of(e), tl, Decor.layer_of(k), true):
				gone.append(int(e.id))
				break
	for id in gone:
		decor().remove(id)
	if not gone.is_empty():
		_changed()
	return gone.size()

# ------------------------------------------------------------- your photos

## The photo in your hand (picked, or taken off the wall to move), or -1.
func in_hand() -> int:
	if carry >= 0:
		return int(decor().entry(carry).get("shot", -1))
	return shot if Pictures.is_key(sel_key) else -1

func _frame_key(id: int) -> String:
	return Pictures.key(Pictures.LOOKS[look][0], str(g.pictures.shot(id).get("shape", "wide")), large)

func pick_photo(id: int):
	if carry >= 0:
		put_back()
	if shot == id and Pictures.is_key(sel_key):
		sel_key = ""
	else:
		shot = id
		sel_key = _frame_key(id)
	rot = 0
	rebuild()

## Another frame, or the other size, for the photo in your hand.
func reframe(next_look: int, big: bool):
	look = posmod(next_look, Pictures.LOOKS.size())
	large = big
	var id := in_hand()
	if carry >= 0 and id >= 0:
		decor().entry(carry).key = _frame_key(id)
	elif id >= 0:
		sel_key = _frame_key(id)
	_tick()
	rebuild()

func turn():
	if in_hand() >= 0:
		reframe(look + 1, large)
	else:
		super()

func click():
	var id := in_hand()
	if id >= 0 and not ghost_fits():
		return
	if carry < 0 and id >= 0:
		var a := anchor_for(sel_key, 0)
		if decor().hang(id, sel_key, space(), a.x, a.y, ok_tile) >= 0:
			Air.pulse(room, tile_fn().call(hover.x + 0.5, hover.y + 0.5), Color(1.0, 0.82, 0.55), 80.0)
			sel_key = ""
			_changed()
			_tick()
			rebuild()
		return
	super()
	id = in_hand()
	if carry >= 0 and id >= 0:             # off the wall: its frame is the one R changes
		var part := str(decor().entry(carry).key).split("_")
		carry_from["key"] = str(decor().entry(carry).key)
		large = part[3] == "l"
		for i in range(Pictures.LOOKS.size()):
			if Pictures.LOOKS[i][0] == part[1]:
				look = i
	if id >= 0 or carry < 0:
		rebuild()

func put_back():
	if carry >= 0 and carry_from.has("key"):
		decor().entry(carry).key = carry_from.key
	super()

## A photo needs a wall you can see: not one behind a bookshelf, or with a
## screen on it.
## Low things (a planter, a sofa) may stand under it.
func ghost_fits() -> bool:
	if not super():
		return false
	if in_hand() < 0:
		return true
	var a := anchor_for(held_key(), 0)
	return in_sight(held_key(), a.x, a.y)

func in_sight(k: String, x: int, y: int) -> bool:
	var p: Vector2 = Decor.centre({"key": k, "x": x, "y": y, "rot": 0}, tiles_of({}))
	var o: Vector2 = Pictures.opening(k) * Pictures.CELL
	var tan_ := float(room.vox.view_tan)
	var foot: float = p.y - Decor.WALL_Z * tan_
	var head: float = foot - o.y * tan_
	for q in room.arm_walls + room.arm_boards:                     # guns hang there
		if absf(q[0].x - p.x) < 33.0 + o.x * 0.5 and absf(q[0].y - p.y) < T() * 1.5:
			return false
	for q in room.props:
		var at: Vector2 = q[1]
		if str(q[0]) == ART or at.y < p.y - T() * 0.5 or at.y > p.y + T() * 2.5:
			continue
		var sc: float = Decor.V * float(q[6])
		var size := Voxel.dims_of(q[0]) * sc
		if minf(p.x + o.x * 0.5, at.x + size.x * 0.5) - maxf(p.x - o.x * 0.5, at.x - size.x * 0.5) < o.x * 0.12:
			continue
		var bottom: float = at.y + size.y * 0.3 - float(q[4]) * tan_
		var top: float = at.y - size.y * 0.3 - (float(q[4]) + Voxel.tall_of(q[0]) * sc) * tan_
		if minf(foot, bottom) - maxf(head, top) > (foot - head) * 0.3:      # a little of it may be hidden
			return false
	return true

## The room's own painting at p makes way for a photo hung over it.
func in_place_of_art(p: Vector2) -> bool:
	var up: Array = decor().st().placed.filter(func(e): return e.has("shot") and mine(e) and int(e.id) != carry)
	if active and in_hand() >= 0:
		var a := anchor_for(held_key(), 0)
		up.append({"key": held_key(), "x": a.x, "y": a.y, "rot": 0, "space": space()})
	for e in up:
		var c: Vector2 = Decor.centre(e, tiles_of(e))
		if absf(c.y - p.y) < T() and absf(c.x - p.x) < 20.0 + Pictures.opening(str(e.key)).x * Pictures.CELL * 0.5:
			return true
	return false

func tile_fn() -> Callable:
	return tiles_of({})

func onto(v, e: Dictionary, p: Vector2):
	var id := int(e.get("shot", in_hand() if Pictures.is_key(str(e.key)) else -1))
	if id >= 0:
		g.pictures.paint(v, {"key": e.key, "shot": id}, p, lift(p) + Decor.WALL_Z, p.y - T() * 0.4)

func extras():
	var loose: Array = g.pictures.loose()
	var up: int = (g.pictures.st().shots as Array).size() - loose.size()
	list.add_child(_lbl("YOUR PHOTOS", 9, Pictures.COL))
	if in_hand() >= 0:
		list.add_child(_wrap("Tap a wall to hang it." if g.touch else "Click a wall to hang it."))
		_button("Frame: " + str(Pictures.LOOKS[look][1]), func(): reframe(look + 1, large))
		_button("Size: " + ("large" if large else "small"), func(): reframe(look, not large))
		if carry >= 0:
			_button("Take it down", take_back)
	if loose.is_empty() and up == 0:
		list.add_child(_wrap("Take a picture in photo mode and it waits here, ready to hang."))
		return
	if not loose.is_empty():
		var grid := GridContainer.new()
		grid.columns = 3
		list.add_child(grid)
		for s in loose:
			var b := Button.new()
			b.icon = g.pictures.hung(int(s.id))
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.custom_minimum_size = Vector2(76, 56)
			b.tooltip_text = g.pictures.caption(s)
			if in_hand() >= 0 and (carry >= 0 or in_hand() != int(s.id)):
				b.modulate = Color(1, 1, 1, 0.45)
			b.pressed.connect(pick_photo.bind(int(s.id)))
			grid.add_child(b)
	list.add_child(_wrap("%d in your album, %d on your walls. There is room for %d in all; a new one replaces the oldest that isn't hanging." % [loose.size(), up, Pictures.MOST]))

func _button(text: String, cb: Callable):
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(cb)
	list.add_child(b)

func _exit_tree():
	if g != null and g.get("pictures") != null:
		g.pictures.rest()
