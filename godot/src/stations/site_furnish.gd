extends RefCounted
## v0.56 furniture for planned sites (site_layout.gd): each room kind gets the
## fittings that say what it was (bunks in a hab, rack rows in a server hall,
## weapon walls in an armory), then cover spread by the room's size, the
## theme's clutter and lamps. Big props go along the walls and never in front
## of a doorway, so corridors and the route through stay open.
##
## d is the derelict scene (src/stations/derelict.gd): this writes to its
## props, solids, covers, crates, statics and lamps.

const V := 1.5                    # voxel size (wu)

## Theme look: floors for rooms and corridors, clutter and lamp colour.
const LOOK := {
	"derelict": {"floor": "vx_int_floor_dark", "hall": "vx_int_floor_walk", "clutter": ["vx_int_clut_junk", "vx_int_clut_cables", "vx_int_clut_crates", "vx_int_clut_canisters"], "lamp": Color(1.0, 0.72, 0.5)},
	"facility": {"floor": "vx_int_floor_walk", "hall": "vx_int_floor_plaza", "clutter": ["vx_int_plant", "vx_int_clut_vent", "vx_int_vending"], "lamp": Color(0.75, 0.9, 1.0)},
	"bunker": {"floor": "vx_pr_conc", "hall": "vx_pr_rock_floor", "clutter": ["vx_int_clut_sacks", "vx_int_clut_barrels", "vx_int_clut_pipes", "vx_int_clut_crates"], "lamp": Color(1.0, 0.6, 0.35)},
	"prison": {"floor": "vx_pr_conc", "hall": "vx_pr_rock_floor", "clutter": ["vx_int_clut_junk", "vx_int_clut_pipes", "vx_int_clut_canisters"], "lamp": Color(0.85, 0.9, 1.0)},
	"cave": {"floor": "vx_pr_rock_floor", "hall": "vx_pr_rock_floor", "clutter": ["vx_int_clut_sacks", "vx_int_clut_barrels", "vx_int_clut_crates", "vx_int_clut_cables"], "lamp": Color(1.0, 0.66, 0.3)},
	"lab": {"floor": "vx_int_floor_walk", "hall": "vx_int_floor_walk", "clutter": [], "lamp": Color(1.0, 0.82, 0.6)},
	"outpost": {"floor": "vx_int_bay_floor", "hall": "vx_int_floor_walk", "clutter": ["vx_int_clut_barrels", "vx_int_fuel_cart", "vx_int_clut_crates"], "lamp": Color(1.0, 0.85, 0.6)},
}

## kind -> [wall pieces along the back wall, floor pieces, cover share (x1)]
## A piece: [model, footprint w, footprint h (voxels), solid?]
const KINDS := {
	"airlock": [[["vx_int_locker", 16, 10], ["vx_int_bench", 16, 8], ["vx_int_locker_tiny", 12, 9]], [], 0.0],
	"entry": [[["vx_int_locker", 16, 10], ["vx_int_weapon_wall", 34, 7]], [], 0.0],
	"lobby": [[["vx_int_counter", 34, 12], ["vx_int_plant", 10, 10], ["vx_int_screen", 66, 5]], [["vx_int_planter_big", 22, 22]], 0.0],
	"dock": [[["vx_int_rack", 18, 8], ["vx_int_locker", 16, 10]], [["vx_int_fuel_cart", 18, 12]], 0.0],
	"hab": [[["vx_int_bunk", 16, 32], ["vx_int_bunk", 16, 32], ["vx_int_locker", 16, 10], ["vx_int_bunk", 16, 32]], [["vx_int_table", 16, 12]], 0.8],
	"barracks": [[["vx_int_bunk", 16, 32], ["vx_int_bunk", 16, 32], ["vx_int_bunk", 16, 32], ["vx_int_locker", 16, 10]], [["vx_int_table", 16, 12]], 0.8],
	"cargo": [[["vx_int_rack", 18, 8], ["vx_int_rack", 18, 8], ["vx_int_crates", 16, 14]], [["vx_int_crate_2x2", 18, 18, true], ["vx_int_cargo_box", 16, 16, true], ["vx_int_crate_1x2", 10, 18, true]], 1.2],
	"store": [[["vx_int_rack", 18, 8], ["vx_int_crates", 16, 14], ["vx_int_rack", 18, 8]], [["vx_int_cargo_box", 16, 16, true], ["vx_int_crate_2x2", 18, 18, true], ["vx_int_clut_barrels", 18, 14]], 1.2],
	"yard": [[["vx_int_rack", 18, 8], ["vx_int_crates", 16, 14]], [["vx_int_cargo_box", 16, 16, true], ["vx_int_fuel_cart", 18, 12], ["vx_int_crate_2x2", 18, 18, true]], 1.3],
	"mess": [[["vx_int_galley", 34, 12], ["vx_int_vending", 14, 10]], [["vx_int_table", 16, 12], ["vx_int_table", 16, 12], ["vx_int_table", 16, 12]], 0.7],
	"med": [[["vx_int_med_bed", 16, 30], ["vx_int_med_station", 18, 9], ["vx_int_med_bed", 16, 30]], [], 0.8],
	"engine": [[["vx_int_clut_pipes", 34, 9], ["vx_int_clut_canisters", 14, 12], ["vx_int_clut_pipes", 34, 9]], [["vx_int_ship_engine", 26, 26]], 1.0],
	"hub": [[["vx_int_screen", 66, 5], ["vx_int_terminal", 8, 8], ["vx_int_bench", 16, 8]], [["vx_int_holo_globe", 24, 24], ["vx_int_bench", 16, 8]], 1.0],
	"office": [[["vx_int_screen", 66, 5], ["vx_int_locker_tiny", 12, 9], ["vx_int_plant", 10, 10]], [["vx_int_table", 16, 12], ["vx_int_terminal", 8, 8], ["vx_int_table", 16, 12]], 0.8],
	"server": [[["vx_int_terminal", 8, 8], ["vx_int_screen", 66, 5]], [], 0.4],
	"lab": [[["vx_int_craft_bench", 34, 16], ["vx_int_med_station", 18, 9]], [["vx_int_table", 16, 12], ["vx_int_terminal", 8, 8]], 0.8],
	"security": [[["vx_int_weapon_wall", 34, 7], ["vx_int_locker", 16, 10], ["vx_int_locker", 16, 10]], [], 1.3],
	"atrium": [[["vx_int_screen", 66, 5], ["vx_int_plant", 10, 10], ["vx_int_bench", 16, 8]], [["vx_int_planter_big", 22, 22], ["vx_int_planter_big", 22, 22]], 1.0],
	"vault": [[["vx_int_locker", 16, 10], ["vx_int_weapon_wall", 34, 7], ["vx_int_locker", 16, 10]], [["vx_int_cargo_box", 16, 16, true]], 1.3],
	"armory": [[["vx_int_weapon_wall", 34, 7], ["vx_int_armour_stand", 16, 14], ["vx_int_weapon_wall", 34, 7]], [["vx_int_rack", 18, 8], ["vx_int_crate_2x2", 18, 18, true]], 1.0],
	"relay": [[["vx_int_terminal", 8, 8], ["vx_int_clut_cables", 16, 14], ["vx_int_screen", 66, 5]], [["vx_int_clut_cables", 16, 14]], 1.1],
	# Gravelock prison (stations/prison.gd)
	"cellblock": [[["vx_pr_cell", 32, 24], ["vx_pr_cell", 32, 24], ["vx_int_locker_tiny", 12, 9], ["vx_pr_cell", 32, 24]], [["vx_int_bench", 16, 8]], 0.0],
	"commissary": [[["vx_int_counter", 34, 12], ["vx_int_vending", 14, 10], ["vx_int_screen", 66, 5]], [["vx_int_table", 16, 12]], 0.3],
	"mine": [[["vx_int_clut_pipes", 34, 9], ["vx_int_rack", 18, 8]], [["vx_pr_ore_cart", 18, 12], ["vx_pr_floodlight", 10, 10]], 0.5],
	"workings": [[["vx_int_clut_pipes", 34, 9], ["vx_int_clut_canisters", 14, 12]], [["vx_pr_ore_cart", 18, 12, true], ["vx_int_clut_sacks", 18, 14]], 1.4],
	"shaft": [[["vx_int_clut_pipes", 34, 9], ["vx_int_clut_cables", 16, 14], ["vx_int_clut_pipes", 34, 9]], [["vx_pr_floodlight", 10, 10]], 1.0],
	"command": [[["vx_int_screen", 66, 5], ["vx_int_terminal", 8, 8], ["vx_int_screen", 66, 5]], [["vx_int_holo_globe", 24, 24]], 1.1],
	"field": [[], [], 0.0],           # in front of a gun nest: _field()
}

## Low things to vault and tuck in behind, a long one and a square one in each
## theme's own make (low_cover.py): [footprint in world units]. The long one
## also stands north to south.
const LOW := [Vector2(36, 15), Vector2(26, 19)]
const LOW_SHARE := 0.45           # of the cover in a room
const LOW_MORE := 0.35            # and this much more of it, all low
const LOW_IN := ["derelict", "facility", "bunker", "cave", "outpost"]
## Along the ways through a site (rows()): what else stands there, already part
## of these places and as low. [model, footprint w, h (voxels)]
const ROW := 118.0                # world units from one to the next: a slide
const ROW_ROOM := 34.0            # clear before and behind each: to run up and to land
const ROW_BY := 32.0              # and past one end of it, for whoever walks (the other may touch a wall)
const ROW_FLOOR := 80             # tiles of floor for each
const ROW_ALSO := {
	"derelict": [["vx_int_crate_1x2", 10, 18], ["vx_int_crate_2x2", 18, 18], ["vx_int_bench", 16, 8], ["vx_int_fuel_cart", 18, 12]],
	"facility": [["vx_int_bench", 16, 8], ["vx_int_table", 16, 12], ["vx_int_crate_1x2", 10, 18]],
	"bunker": [["vx_int_crate_1x2", 10, 18], ["vx_int_crate_2x2", 18, 18]],
	"cave": [["vx_int_crate_1x2", 10, 18], ["vx_int_crate_2x2", 18, 18]],
	"outpost": [["vx_int_crate_2x2", 18, 18], ["vx_int_fuel_cart", 18, 12], ["vx_int_crate_1x2", 10, 18]],
	# the big places (big_rows.gd)
	"roofs": [["vx_int_crate_1x2", 10, 18], ["vx_int_crate_2x2", 18, 18]],
	"top": [["vx_at_coffee", 24, 15]],
	"prison": [["vx_int_bench", 16, 8], ["vx_int_crate_1x2", 10, 18]],
	"refinery": [["vx_int_crate_1x2", 10, 18], ["vx_int_crate_2x2", 18, 18]],
	"nest": [["vx_vn_bones", 28, 19]],
	"store": [["vx_int_crate_2x2", 18, 18], ["vx_int_crate_1x2", 10, 18]],
}

static func look(theme: String) -> Dictionary:
	return LOOK.get(theme, LOOK.derelict)

## Floors: the room floor inside rooms, the corridor floor between them, a
## hazard stripe across each doorway.
static func floors(d, theme: String):
	var lk := look(theme)
	var in_room := {}
	for i in range(d.rooms.size()):
		var r: Rect2i = d.rooms[i]
		if d.site_kind(i) == "yard":
			continue                    # an outpost yard is open ground, one floor all over
		if theme == "bunker" and i != d.start_room and i != d.goal_room:
			continue                    # a blockhouse or dugout is floored like its trench: dug ground
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				in_room[Vector2i(x, y)] = true
	var doors := {}
	for dc in d.plan.get("doors", []):
		doors[dc] = true
	var server := {}
	for i in range(d.rooms.size()):
		if d.site_kind(i) == "engine":
			var r: Rect2i = d.rooms[i]
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					server[Vector2i(x, y)] = true
	for key in d.tiles:
		var p: Vector2 = (Vector2(key) + Vector2(0.5, 0.5)) * d.T
		var nm: String = lk.floor if in_room.has(key) else lk.hall
		if server.has(key):
			nm = "vx_int_bay_floor"
		if doors.has(key):
			nm = "vx_int_floor_hazard"
		d.statics.append([d.Vary.tile(nm, key.x, key.y), p, 0.0, d.RUST_SLOT, 0.0, -10000.0 + p.y])

## Is a footprint (centre p, size in wu) clear: on floor, off other props,
## off the doorways and, in the goal room, off the objective. gap is the room
## left round it (a walkway, so props never seal off part of a room); a wall
## piece (wall true) only needs its walkway in front.
static func clear(d, p: Vector2, sz: Vector2, keep: Array, gap := -1.0, wall := false) -> bool:
	var T: float = d.T
	if gap < 0.0:
		gap = T * 1.1
	var box := Rect2(p - sz * 0.5, sz)
	if d.get("rides") != null and d.rides.crosses(box):
		return false
	for c in [box.position, box.end, Vector2(box.position.x, box.end.y), Vector2(box.end.x, box.position.y), box.get_center()]:
		if not d.floor_at(c):
			return false
	# the walkway: floor all round (or in front of a wall piece)
	var ring := box.grow(gap) if not wall else Rect2(box.position.x, box.end.y, box.size.x, gap)
	for c in [ring.position, ring.end, Vector2(ring.position.x, ring.end.y), Vector2(ring.end.x, ring.position.y),
			Vector2(ring.get_center().x, ring.position.y), Vector2(ring.get_center().x, ring.end.y), Vector2(ring.position.x, ring.get_center().y), Vector2(ring.end.x, ring.get_center().y)]:
		if wall and c.y < box.end.y:
			continue
		if not d.floor_at(c):
			return false
	var g := box.grow(4.0).merge(ring)
	for s in d.solids:
		if s.intersects(g):
			return false
	for s in d.covers:
		if s.intersects(g):
			return false
	for k in keep:
		if (k as Rect2).intersects(box):
			return false
	return true

## Areas no prop may sit on in room i: the doorways (and two tiles in from
## them) and the middle of the room.
static func keep_out(d, i: int) -> Array:
	var out: Array = []
	var r: Rect2i = d.rooms[i]
	var rr := Rect2(Vector2(r.position) * d.T, Vector2(r.size) * d.T).grow(d.T * 2.0)
	for dc in d.plan.get("doors", []):
		var p: Vector2 = (Vector2(dc) + Vector2(0.5, 0.5)) * d.T
		if rr.has_point(p):
			out.append(Rect2(p - Vector2(d.T * 3.0, d.T * 3.0), Vector2(d.T * 6.0, d.T * 6.0)))
	if true:
		# every room keeps its middle clear: objectives, charges and hostages stand there
		var c: Vector2 = d.room_centre(i)
		var big: bool = i == d.goal_room or i == d.start_room
		var hs := Vector2(2.5, 2.0) if big else Vector2(1.5, 1.0)
		out.append(Rect2(c - hs * d.T, hs * 2.0 * d.T))
	return out

## Does this model stand low enough to vault (onfoot/vault.gd)?
static func is_low(d, nm: String) -> bool:
	var m = d.vox.sprite(nm)
	return m != null and m.has("depth") and float(m.depth) * float(m.get("fine", 1.0)) * V <= d.Vault.HIGH

static func put(d, nm: String, p: Vector2, sz: Vector2, solid: int):
	d.props.append([nm, p, 0.0, d.RUST_SLOT, 0.0, p.y])
	if solid == 1 and is_low(d, nm):
		solid = 2                     # a table, a bench: shot over, and gone over
	if solid == 1:
		d.solids.append(Rect2(p - sz * 0.5, sz))
	elif solid == 2:
		d.covers.append(Rect2(p - sz * 0.5, sz))

## Furnish room i.
static func room(d, i: int, theme: String, rng: RandomNumberGenerator):
	var r: Rect2i = d.rooms[i]
	var T: float = d.T
	var kind: String = d.site_kind(i)
	var spec: Array = KINDS.get(kind, KINDS.cargo)
	var keep := keep_out(d, i)
	var lk := look(theme)
	var area := r.size.x * r.size.y
	if kind == "field":
		_field(d, r)
		return
	var rails: bool = theme == "cave" and i == tram_room(d) and _tram(d, i, keep)
	# along the back (north) wall, left to right with gaps
	var x := float(r.position.x) * T + T * rng.randf_range(0.8, 2.0)
	var wall: Array = spec[0]
	var wi := rng.randi() % maxi(1, wall.size())
	while not wall.is_empty() and x < float(r.end.x) * T - T:
		var pc: Array = wall[wi % wall.size()]
		wi += 1
		var sz := Vector2(float(pc[1]), float(pc[2])) * V
		# back against the real wall: in a cavern or a yard the floor runs
		# on past the room's rect
		var ty := r.position.y
		var tx0 := int(floor(x / T))
		var tx1 := int(floor((x + sz.x) / T))
		while ty > r.position.y - 5:
			var open := true
			for tx in range(tx0, tx1 + 1):
				if not d.tiles.has(Vector2i(tx, ty - 1)):
					open = false
					break
			if not open:
				break
			ty -= 1
		var p := Vector2(x + sz.x * 0.5, float(ty) * T + sz.y * 0.5 + 3.0)
		if clear(d, p, sz, keep, T * 1.1, true):
			put(d, str(pc[0]), p, sz, 1)
			x += sz.x + T * rng.randf_range(0.3, 1.6)
		else:
			x += T
	# kind-specific floor layouts
	match kind:
		"server":
			# rack rows with aisles between: long cover lanes
			var y := float(r.position.y) * T + T * 2.6
			while y < float(r.end.y) * T - T * 1.8:
				var xx := float(r.position.x) * T + T * 2.0
				while xx < float(r.end.x) * T - T * 2.0:
					var sz2 := Vector2(18, 8) * V
					var p2 := Vector2(xx + sz2.x * 0.5, y)
					if clear(d, p2, sz2, keep, 4.0):
						put(d, "vx_int_rack", p2, sz2, 1)
					xx += sz2.x + (T * 1.6 if rng.randf() < 0.25 else 9.0)
				y += T * 2.8
		"barracks", "hab":
			# a second row of bunks in a big room
			if r.size.y >= 10:
				var xb := float(r.position.x) * T + T * 2.0
				var yb := float(r.end.y) * T - T * 2.2
				while xb < float(r.end.x) * T - T * 2.0:
					var szb := Vector2(16, 32) * V
					var pb := Vector2(xb, yb)
					if rng.randf() < 0.6 and clear(d, pb, szb, keep):
						put(d, "vx_int_bunk", pb, szb, 1)
					xb += T * 2.4
	# floor pieces scattered (away from walls)
	var floor_pcs: Array = spec[1]
	if rails:
		floor_pcs = floor_pcs.filter(func(q): return q[0] != "vx_pr_ore_cart")
	elif kind == "office" and theme == "facility" and _desks(d, r, keep):
		floor_pcs = []
	for k in range(floor_pcs.size() + (area / 120 if not floor_pcs.is_empty() else 0)):
		var pc: Array = floor_pcs[k % floor_pcs.size()]
		var sz := Vector2(float(pc[1]), float(pc[2])) * V
		for attempt in range(8):
			var p := Vector2((r.position.x + rng.randf_range(2.5, r.size.x - 2.5)) * T, (r.position.y + rng.randf_range(3.0, r.size.y - 2.0)) * T)
			if clear(d, p, sz, keep):
				put(d, str(pc[0]), p, sz, 2 if pc.size() > 3 else 1)
				break
	# cover: barricades and cases, more in a bigger room
	var nc := int(round(float(area) / 34.0 * float(spec[2])))
	if d.ship_mode == false and i != d.start_room:
		nc = clampi(nc, 2, 9)
	cover(d, r, nc, keep, rng)
	# clutter: small and walk-through, it just dresses the floor
	var clut: Array = lk.clutter
	for k in range(area / 45):
		var p := Vector2((r.position.x + rng.randf_range(0.8, r.size.x - 0.8)) * T, (r.position.y + rng.randf_range(1.2, r.size.y - 0.8)) * T)
		if clear(d, p, Vector2(20, 16), keep, 4.0):
			d.props.append([str(clut[rng.randi() % clut.size()]), p, 0.0, d.RUST_SLOT, 0.0, p.y - 4.0])
	loot(d, i, keep, rng)
	# lamps: one per ~9 tiles across
	var nl := maxi(1, r.size.x / 9) * maxi(1, r.size.y / 9)
	var cols := maxi(1, r.size.x / 9)
	for k in range(nl):
		var cx := (k % cols + 0.5) / float(cols)
		var cy := (k / cols + 0.5) / float(maxi(1, r.size.y / 9))
		d.lamps.append(Vector2((r.position.x + r.size.x * cx) * T, (r.position.y + r.size.y * cy) * T))

# --------------------------------------- rooms you cross by going over things

## Own dice, so the rest of a site stays where it was.
static func _dice(d, what: String) -> RandomNumberGenerator:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([int(d.mission.get("seed", 0)), what])
	return dice

## A gun nest's ground: rows of sandbags a dash apart, each across the gaps of
## the one before, and a few posts tall enough to stand behind. The gun is at
## the north end, its sides left open (site_bunker.gd).
static func _field(d, r: Rect2i):
	var T: float = d.T
	var dice := _dice(d, "field")
	var mid := (r.position.x + r.size.x * 0.5) * T
	var y := (r.position.y + 2.9) * T
	var row := 0
	while y < (r.end.y - 0.9) * T:
		var x := (r.position.x + (1.6 if row % 2 == 0 else 3.3)) * T
		while x < (r.end.x - 1.4) * T:
			var p := Vector2(x + dice.randf_range(-5, 5), y + dice.randf_range(-4, 4))
			if dice.randf() < 0.2 and absf(p.x - mid) > T * 1.5:       # none in front of the gun
				put(d, "vx_vr_post", p, Vector2(18, 14), 1)
			else:
				put(d, "vx_int_low_bunker_0", p, LOW[0], 2)
			x += T * 3.4
		y += T * 2.4
		row += 1
	d.lamps.append(Vector2(r.position.x + r.size.x * 0.25, r.position.y + r.size.y * 0.6) * T)
	d.lamps.append(Vector2(r.position.x + r.size.x * 0.75, r.position.y + r.size.y * 0.6) * T)

## The room of a hideout its ore carts run through: the biggest of its
## diggings, or of the rest where it has none.
static func tram_room(d) -> int:
	var best := -1
	var most := 0
	for i in range(d.rooms.size()):
		if i == d.start_room or i == d.goal_room:
			continue
		var a: int = (d.rooms[i] as Rect2i).get_area() + (10000 if d.site_kind(i) == "mine" else 0)
		if a > most:
			most = a
			best = i
	return best

## Rails across room i where the floor runs furthest, clear of its doorways and
## its middle. One cart rolls, the others stand till somebody shoves them.
static func _tram(d, i: int, keep: Array) -> bool:
	var T: float = d.T
	var r: Rect2i = d.rooms[i]
	var best := Rect2()
	for k in range(4, r.size.y * 2 - 3):
		var y := (r.position.y + k * 0.5) * T
		var from := INF
		for x in range(r.position.x - 4, r.end.x + 5):
			var c := Vector2((x + 0.5) * T, y)
			var ok := x < r.end.x + 4
			for dy in [-1.3, 0.0, 1.3]:
				ok = ok and d.floor_at(c + Vector2(0, dy * T))
			for q in keep:
				ok = ok and not (q as Rect2).grow(-T * 0.9).intersects(Rect2(c - Vector2(T * 0.5, 14), Vector2(T, 28)))
			if ok and from == INF:
				from = x * T
			elif not ok and from != INF:
				if x * T - from > best.size.x:
					best = Rect2(from, y - 14.0, x * T - from, 28.0)
				from = INF
	if best.size.x < T * 7.0:
		return false
	if best.size.x > T * 18.0:
		best = Rect2(best.get_center().x - T * 9.0, best.position.y, T * 18.0, best.size.y)
	d.rides.track(best.position.x, best.end.x, best.get_center().y, 2 if best.size.x > T * 10.0 else 1)
	keep.append(best)
	for f in [0.2, 0.8]:                  # the way the carts go is lit
		d.lamps.append(Vector2(lerpf(best.position.x, best.end.x, f), best.get_center().y - 12.0))
	return true

## An office floor: rows of low desks in pairs with walkways between, glass on
## some, and a chair at each. False where there is no room for them.
const DESK := Vector2(37, 17)
static func _desks(d, r: Rect2i, keep: Array) -> bool:
	var T: float = d.T
	var dice := _dice(d, "desks%s" % r.position)
	var n := 0
	var y := (r.position.y + 3.3) * T
	while y < (r.end.y - 2.2) * T:
		var x := (r.position.x + 1.5) * T
		while x < (r.end.x - 1.5) * T - DESK.x:
			var two: bool = x + DESK.x * 2.0 < (r.end.x - 1.3) * T
			var sz := Vector2(DESK.x * (2.0 if two else 1.0), DESK.y)
			var p := Vector2(x + sz.x * 0.5, y)
			if not clear(d, p, sz, keep, T * 0.8):
				x += T * 0.5
				continue
			for k in range(2 if two else 1):
				var q := Vector2(x + DESK.x * (k + 0.5), y)
				put(d, "vx_vr_desk_%d" % (dice.randi() % 2), q, DESK, 2)
				if dice.randf() < 0.4:
					d.glass.add(q)
				d.props.append(["vx_sc_atl_seat", q + Vector2(dice.randf_range(-4, 4), 23), 0.0, d.RUST_SLOT, 0.0, q.y + 23.0])
				n += 1
			x += sz.x + T * 1.5
		y += T * 2.9
	return n > 0

## nc barricades and stacks of cases about room r.
static func cover(d, r: Rect2i, nc: int, keep: Array, rng: RandomNumberGenerator):
	var T: float = d.T
	var from: int = d.covers.size()
	for k in range(nc):
		var cases := rng.randf() < 0.4
		var sz := Vector2(32, 14) if not cases else Vector2(26, 20)
		for attempt in range(8):
			var p := Vector2((r.position.x + rng.randf_range(1.5, r.size.x - 1.5)) * T, (r.position.y + rng.randf_range(2.5, r.size.y - 1.5)) * T)
			if clear(d, p, sz, keep):
				d.covers.append(Rect2(p - sz * 0.5, sz))
				d.props.append(["vx_int_cover_cases" if cases else "vx_int_cover_barricade", p, 0.0, d.RUST_SLOT, 0.0, p.y])
				break
	low(d, r, from, nc, keep)

## Some of that cover (what was added since `from`) made low, and some more of
## it. Its own dice, so everything else about a site stays where it was.
static func low(d, r: Rect2i, from: int, nc: int, keep: Array):
	var theme := str(d.plan.get("theme", ""))
	if d.ship_mode or not LOW_IN.has(theme):
		return
	var T: float = d.T
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([int(d.mission.get("seed", 0)), "low", r.position])
	for k in range(from, d.covers.size()):
		if dice.randf() >= LOW_SHARE:
			continue
		var was: Rect2 = d.covers[k]
		for q in range(d.props.size() - 1, -1, -1):
			if (d.props[q][1] as Vector2).is_equal_approx(was.get_center()) and str(d.props[q][0]).begins_with("vx_int_cover_"):
				d.props.remove_at(q)
				d.covers[k] = _set_low(d, theme, was.get_center(), 0 if was.size.x > 30.0 else 1, false)
				break
	for k in range(ceili(nc * LOW_MORE)):
		var kind := 0 if dice.randf() < 0.6 else 1
		var turned: bool = kind == 0 and dice.randf() < 0.5
		var sz: Vector2 = LOW[kind] if not turned else Vector2(LOW[kind].y, LOW[kind].x)
		for attempt in range(8):
			var p := Vector2((r.position.x + dice.randf_range(1.5, r.size.x - 1.5)) * T, (r.position.y + dice.randf_range(2.5, r.size.y - 1.5)) * T)
			if clear(d, p, sz, keep):
				d.covers.append(_set_low(d, theme, p, kind, turned))
				break

## Low cover along every way through the site, once its rooms are furnished:
## broadside to where you are going, a slide apart, left and right of the way by
## turns, and in a wide place one further out for whoever goes round. The way to
## the goal gets its share first.
static func rows(d):
	var theme := str(d.plan.get("theme", ""))
	if d.plan.is_empty() or d.ship_mode or not LOW_IN.has(theme):
		return
	var T: float = d.T
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([int(d.mission.get("seed", 0)), "rows"])
	var keep: Array = []
	for q in d.plan.get("doors", []):
		keep.append(Rect2((Vector2(q) + Vector2(0.5, 0.5)) * T, Vector2.ZERO).grow(T * 2.2))
	for i in range(d.rooms.size()):
		var hs := Vector2(2.5, 2.0) if i == d.goal_room or i == d.start_room else Vector2(1.5, 1.0)
		keep.append(Rect2(d.room_centre(i) - hs * T, hs * 2.0 * T))
		if i == d.goal_room and d.Duel.arena(d.mission) != Vector2i.ZERO:
			keep.append(Rect2(Vector2(d.rooms[i].position) * T, Vector2(d.rooms[i].size) * T))      # duels/ dress their own
	keep.append(Rect2(d.exit_p, Vector2.ZERO).grow(T * 2.5))
	for e in d.enemies:
		keep.append(Rect2(e.p, Vector2.ZERO).grow(12.0))
	var order: Array = range(d.rooms.size())
	order.erase(d.start_room)
	order.erase(d.goal_room)
	order.push_front(d.goal_room)
	along(d, theme, order.map(func(i): return d.room_centre(i)), keep, dice, int(d.tiles.size() / ROW_FLOOR))

## The ways from where you come in to each of these points, the first one first,
## with `left` pieces to lay along them, clear of what is in `keep`.
static func along(d, theme: String, stops: Array, keep: Array, dice: RandomNumberGenerator, left: int):
	var T: float = d.T
	var way := AStarGrid2D.new()
	way.region = Rect2i(0, 0, d.mw, d.mh)
	way.cell_size = Vector2(T, T)
	way.offset = Vector2(T, T) * 0.5
	way.update()
	for x in range(d.mw):
		for y in range(d.mh):
			var c := Vector2i(x, y)
			if not d.tiles.has(c):
				way.set_point_solid(c, true)
			elif not (d.tiles.has(c + Vector2i.LEFT) and d.tiles.has(c + Vector2i.RIGHT) and d.tiles.has(c + Vector2i.UP) and d.tiles.has(c + Vector2i.DOWN)):
				way.set_point_weight_scale(c, 3.0)          # down the middle, not along the walls
	for w: Rect2 in d.solids:
		for x in range(maxi(0, floori(w.position.x / T)), mini(d.mw, floori(w.end.x / T) + 1)):
			for y in range(maxi(0, floori(w.position.y / T)), mini(d.mh, floori(w.end.y / T) + 1)):
				way.set_point_weight_scale(Vector2i(x, y), 12.0)
	var laid: Array = []
	for q in d.plan.get("low", []):           # a deck drawn by hand has a few of its own (line_dead.gd)
		for k in range(8):
			if _row(d, theme, Vector2(q[0], q[1]) * T, not q[2], keep, dice):
				laid.append(Vector2(q[0], q[1]) * T)
				break
	var from := Vector2i((d.exit_p / T).floor())
	for stop: Vector2 in stops:
		var to := Vector2i((stop / T).floor())
		if not way.is_in_boundsv(from) or not way.is_in_boundsv(to) or way.is_point_solid(from) or way.is_point_solid(to):
			continue
		var pts := way.get_point_path(from, to)
		var sg := 1.0 if dice.randf() < 0.5 else -1.0
		for k in range(3, pts.size() - 2):
			if left <= 0:
				return
			var at := pts[k]
			if laid.any(func(q): return at.distance_to(q) < ROW):
				continue
			var u := pts[mini(k + 2, pts.size() - 1)] - pts[k - 2]
			var tall := absf(u.y) >= absf(u.x)
			var side := Vector2(1, 0) if tall else Vector2(0, 1)
			for off in [sg * 38.0, -sg * 38.0, sg * 56.0, -sg * 56.0, sg * 20.0, -sg * 20.0]:
				if _row(d, theme, at + side * float(off), tall, keep, dice):
					laid.append(at)
					left -= 1
					sg = -signf(off)
					if left > 0 and dice.randf() < 0.6 and _row(d, theme, at + side * -signf(off) * dice.randf_range(100, 150), tall, keep, dice):
						left -= 1
					break

## Room for it: floor under it, a run up and a landing, a way past one end, and
## nothing else close.
static func _fits(d, p: Vector2, sz: Vector2, keep: Array, tall: bool) -> bool:
	if not clear(d, p, sz, keep, 2.0):
		return false
	var u := Vector2(0, 1) if tall else Vector2(1, 0)
	var side := Vector2(u.y, u.x)
	if d.raised:                          # all of it on one level, and off the stairs
		var z: float = d.floor_rise(p)
		for q in [sz * 0.5, sz * -0.5, u * (sz.dot(u) * 0.5 + ROW_ROOM), u * -(sz.dot(u) * 0.5 + ROW_ROOM)]:
			if absf(d.floor_rise(p + q) - z) > 1.0:
				return false
	var near := Rect2(p - sz * 0.5, sz).grow(14.0)
	near = near.expand(p + u * (sz.dot(u) * 0.5 + ROW_ROOM)).expand(p - u * (sz.dot(u) * 0.5 + ROW_ROOM))
	if (d.solids + d.covers).any(func(q): return (q as Rect2).intersects(near)):
		return false
	for sg in [-1.0, 1.0]:
		if d.blocked(p + u * sg * (sz.dot(u) * 0.5 + ROW_ROOM), 7.0):
			return false
	for sg in [-1.0, 1.0]:
		var open := true
		for f in [0.3, 0.65, 1.0]:
			open = open and not d.blocked(p + side * sg * (sz.dot(side) * 0.5 + ROW_BY * f - 4.0), 4.0)
		if open:
			return true
	return false

## One low thing at p, broadside to who goes north or south (`tall`) or across.
static func _row(d, theme: String, p: Vector2, tall: bool, keep: Array, dice: RandomNumberGenerator) -> bool:
	if dice.randf() < 0.4:
		var some: Array = ROW_ALSO[theme]
		var pc: Array = some[dice.randi() % some.size()]
		var sz := Vector2(float(pc[1]), float(pc[2])) * V
		if _fits(d, p, sz, keep, tall):
			put(d, str(pc[0]), p, sz, 2)
			d.rows.append([d.covers.back(), d.props.back()])
			return true
		return false
	var kind := 0 if dice.randf() < 0.7 else 1
	var turned: bool = kind == 0 and not tall
	var sz: Vector2 = LOW[kind] if not turned else Vector2(LOW[kind].y, LOW[kind].x)
	if not _fits(d, p, sz, keep, tall):
		return false
	d.covers.append(_set_low(d, theme, p, kind, turned))
	d.rows.append([d.covers.back(), d.props.back()])
	return true

static func _set_low(d, theme: String, p: Vector2, kind: int, turned: bool) -> Rect2:
	var sz: Vector2 = LOW[kind] if not turned else Vector2(LOW[kind].y, LOW[kind].x)
	d.props.append(["vx_int_low_%s_%d" % [theme, kind], p, PI * 0.5 if turned else 0.0, d.RUST_SLOT, 0.0, p.y])
	return Rect2(p - sz * 0.5, sz)

## The loot crates of room i.
static func loot(d, i: int, keep: Array, rng: RandomNumberGenerator, tries := 10):
	var r: Rect2i = d.rooms[i]
	var T: float = d.T
	var area := r.size.x * r.size.y
	# loot crate in most rooms, two in a big one
	var n_loot := (1 if rng.randf() < 0.65 or i == d.goal_room else 0) + (1 if area > 220 and rng.randf() < 0.5 else 0)
	for k in range(n_loot):
		for attempt in range(tries):
			var side := rng.randf_range(1.2, 3.0) if attempt < 10 else rng.randf_range(1.2, r.size.x - 1.2)
			var lp := Vector2((r.end.x - side) * T if k == 0 else (r.position.x + side) * T,
				(r.position.y + rng.randf_range(1.0, r.size.y - 1.0)) * T)
			if clear(d, lp, Vector2(20, 14), keep):
				d.crates.append({"p": lp, "rare": i == d.goal_room and str(d.mission.type) == "vault" and k == 0, "open": false})
				d.solids.append(Rect2(lp - Vector2(10, 7), Vector2(20, 14)))
				break

## A room drawn by hand (site_art.gd) has its furniture: it gets some cover
## where there is space, and its loot.
static func supply(d, i: int, rng: RandomNumberGenerator):
	var r: Rect2i = d.rooms[i]
	var keep := keep_out(d, i)
	if i != d.start_room:
		cover(d, r, clampi(r.get_area() / 80, 1, 5), keep, rng)
	loot(d, i, keep, rng, 60)

## Corridor lamps every ~10 tiles of corridor floor (outside rooms).
static func corridor_lamps(d, rng: RandomNumberGenerator):
	var in_room := {}
	for r in d.rooms:
		for y in range(r.position.y - 1, r.end.y + 1):
			for x in range(r.position.x - 1, r.end.x + 1):
				in_room[Vector2i(x, y)] = true
	var taken: Array = []
	for key in d.tiles:
		if in_room.has(key) or (key.x + key.y * 3) % 7 != 0:
			continue
		var p: Vector2 = (Vector2(key) + Vector2(0.5, 0.5)) * d.T
		var near := false
		for q in taken:
			if (q as Vector2).distance_to(p) < d.T * 9.0:
				near = true
				break
		if not near:
			taken.append(p)
			d.lamps.append(p)

## Every room can be walked to from the airlock: what was set down in the only
## way through goes again (a cave's back wall runs on into its tunnels, so a row
## of lockers could close one). Before any door is sealed, site_power.gd.
static func open_up(d):
	if d.plan.is_empty() or d.ship_mode:
		return
	var T: float = d.T
	var body := Vector2(8.0, 5.0)                 # half a walker's box, derelict.gd blocked()
	var owner := {}                               # middle of a piece -> its prop
	for q in d.props:
		if str(q[0]).begins_with("vx_int_") and q.size() < 8:      # a piece placed by hand stays
			owner[Vector2i((q[1] as Vector2).round())] = q
	var way := AStarGrid2D.new()
	way.region = Rect2i(0, 0, d.mw, d.mh)
	way.cell_size = Vector2(T, T)
	way.offset = Vector2(T, T) * 0.5
	way.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	way.update()
	for x in range(d.mw):
		for y in range(d.mh):
			if not d.tiles.has(Vector2i(x, y)):
				way.set_point_solid(Vector2i(x, y), true)
	for r: Rect2 in d.solids + d.covers:          # round the furniture where there is a way round
		var w := 40.0 if owner.has(Vector2i(r.get_center().round())) else 400.0
		var box := Rect2(r.position - body, r.size + body * 2.0)
		for x in range(maxi(0, floori(box.position.x / T)), mini(d.mw, floori(box.end.x / T) + 1)):
			for y in range(maxi(0, floori(box.position.y / T)), mini(d.mh, floori(box.end.y / T) + 1)):
				if box.has_point((Vector2(x, y) + Vector2(0.5, 0.5)) * T):
					way.set_point_weight_scale(Vector2i(x, y), maxf(w, way.get_point_weight_scale(Vector2i(x, y))))
	var from := Vector2i((d.exit_p / T).floor())
	for i in range(d.rooms.size()):
		var to := Vector2i((d.room_centre(i) / T).floor())
		if not way.is_in_boundsv(from) or not way.is_in_boundsv(to) or way.is_point_solid(from) or way.is_point_solid(to):
			continue
		var pts := way.get_point_path(from, to)
		for k in range(1, pts.size()):
			for f in [0.25, 0.5, 0.75, 1.0]:
				var at := pts[k - 1].lerp(pts[k], f)
				var box := Rect2(at - body, body * 2.0)
				for l: Array in [d.solids, d.covers]:
					for n in range(l.size() - 1, -1, -1):
						var key := Vector2i((l[n] as Rect2).get_center().round())
						if (l[n] as Rect2).intersects(box) and owner.has(key):
							d.props.erase(owner[key])
							l.remove_at(n)
