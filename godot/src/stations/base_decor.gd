extends "res://src/stations/decor_mode.gd"
## Decorate mode in your home base (and in stations you own): the same mode as
## aboard your ship (decor_mode.gd), on the base's rooms.
##  * A piece belongs to a room: space "base:<site>:<room id>", its tile counted
##    from the room's own corner, so it stays put when the base grows round it.
##  * It stands on open floor: not in a doorway or the tile inside it, not on
##    anything the room has, nor where you stand to use something. Bays, the
##    cargo bay, the firing range and corridors stay clear (CLEAR).
##  * tidy() runs when the base opens: a piece whose room is gone, or whose tile
##    has since been built on, goes back into your inventory.

const CLEAR := ["corridor", "cargo", "range", "hangar_s", "hangar_m", "hangar_l", "hangar_xl", "ore"]
const USE_GAP := 0.75             # tiles kept free round where you use things

var hroom := -1                  # the room under the cursor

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
	if id >= 0:                     # (the lab, home_lab.gd, is under 0: nothing goes there)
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
