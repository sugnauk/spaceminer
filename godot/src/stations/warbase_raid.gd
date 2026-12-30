extends "res://src/stations/derelict.gd"
## Inside an enemy war base on foot (careers/war_jobs.gd kind "warbase", and
## The Hunt's fifth mission): the western part of the same harbour deck you
## walk as a guest (mother_plans.gd), with its galleries, stairs and railings,
## under battle lighting and with soldiers on their rounds.
##
##   sabotage  a charge on three things (its guns, its shells, its core), then
##             out by the way you came before they blow
##   listen    hold still by three nerve knots while the recorder copies them
##
## They don't know you are there. A guard sees what is in front of it; the
## longer it looks and the closer you are, the surer it gets (NOTICE). One
## that fights you for CALL seconds raises the alarm, and squads come in from
## the harbour. Nothing here needs a shot fired.
##
## Fights, loot, gear and the Suit HUD are derelict.gd's. Floors have heights:
## floor_rise() lifts all that is drawn, and the edges of the grid
## (deck_grid.gd) are walls outside and waist-high rails inside, which stop you
## and give cover but not sight.

const Plans := preload("res://src/stations/mother_plans.gd")
const MotherDeck := preload("res://src/stations/mother_deck.gd")
const Grid := preload("res://src/stations/deck_grid.gd")
const Items := preload("res://src/stations/shop_items.gd")

const PAD := 2                   # tiles round the piece of deck
const CONE := 1.05               # rad either side of where a guard looks
const LOOK_R := 300.0
const NEAR_R := 62.0             # this close it sees you behind it too, if it is awake
const NOTICE := 1.5              # s of looking at you from half its range before it is sure
const CALL := 4.5                # s of fighting before the alarm goes up
const SQUADS := 3
const SQUAD_GAP := 24.0
const PLANT_T := 2.4             # s on a charge
const KNOT_T := 5.0              # s beside a knot
const FUSE := 80.0
const USE_R := 40.0

## The piece of each base's deck you see (columns), where you get in, where
## squads come from, and what is worth blowing up. In deck tiles.
const BASES := {
	"vharr": {"theme": "hive", "kit": "hive", "x0": 11, "x1": 71, "y0": 7, "y1": 49, "in": Vector2(18.6, 32.4), "from": Vector2(68.5, 27.5),
		"name": "The drive glands", "hall": "#4a3458",
		"sabotage": [["gun", "the spitter's roots", Vector2(64.6, 14.4)], ["shells", "the spore magazine", Vector2(36.6, 43.6)], ["core", "the heart", Vector2(41.6, 25.0)]],
		"listen": [["knot", "the nerve knot in the hatchery", Vector2(41.0, 45.0)], ["knot", "the nerve knot on the upper shelf", Vector2(44.0, 11.0)], ["knot", "the nerve knot in the throat", Vector2(62.0, 27.4)]],
		"posts": [["Drive glands", 1], ["The Spine", 1], ["Hatchery", 2], ["Feeding cavern", 3], ["Upper shelf", 2], ["The Throat", 2], ["Spitter nest", 1]]},
	"concord": {"theme": "citadel", "kit": "white", "x0": 9, "x1": 70, "y0": 6, "y1": 46, "in": Vector2(16.0, 39.4), "from": Vector2(66.5, 28.5),
		"name": "The garden dome", "hall": "#8f98a4",
		"sabotage": [["core", "the reactor", Vector2(16.4, 28.0)], ["gun", "turret nine's loader", Vector2(24.5, 14.8)], ["shells", "the ready magazine", Vector2(44.0, 36.6)]],
		"listen": [["knot", "the signal trunk in the power hall", Vector2(19.6, 22.0)], ["knot", "the signal trunk on the gallery", Vector2(44.0, 11.4)], ["knot", "the signal trunk by the gate", Vector2(58.0, 28.5)]],
		"posts": [["Garden dome", 1], ["Power hall", 1], ["West tunnel", 1], ["The Round", 3], ["Gallery", 2], ["Ring wall", 1], ["Gatehouse", 2]]},
	"rust": {"theme": "pit", "kit": "clan", "x0": 8, "x1": 68, "y0": 5, "y1": 50, "in": Vector2(23.0, 44.0), "from": Vector2(63.0, 43.0),
		"name": "The wreckers' slip", "hall": "#6a4a36",
		"sabotage": [["core", "the furnace", Vector2(18.6, 29.6)], ["shells", "the shell sheds on the rim", Vector2(53.0, 9.6)], ["gun", "the harbour gun's feed", Vector2(60.0, 40.0)]],
		"listen": [["knot", "the switchboard in the foundry", Vector2(23.0, 28.6)], ["knot", "the switchboard on the rim", Vector2(53.0, 9.6)], ["knot", "the switchboard by the harbour", Vector2(56.0, 40.0)]],
		"posts": [["Wreckers' slip", 1], ["The Foundry", 1], ["Slag tunnel", 1], ["The Pit", 3], ["Pit rim", 2], ["Dock ramp", 1], ["Wreckers' harbour", 2]]}}
## Footprints of what stands on the deck (mother_deck.gd _place): [size, tall].
const STANDS := {"core_base": [Vector2(92, 66), true], "engine": [Vector2(64, 40), true], "gun": [Vector2(54, 52), true], "gun_s": [Vector2(54, 52), true], "column": [Vector2(20, 14), true],
	"garden": [Vector2(38, 26), false], "pod": [Vector2(36, 28), true], "stall": [Vector2(50, 22), true], "home": [Vector2(76, 30), true], "crane": [Vector2(26, 20), true], "ribs": [Vector2(236, 96), true],
	"table": [Vector2(30, 14), false], "banner": [Vector2(12, 6), true], "shells": [Vector2(20, 26), false]}
const GLOW := {"vharr": Color(1.0, 0.18, 0.28), "concord": Color(0.3, 0.9, 1.0), "rust": Color(1.0, 0.5, 0.15)}
const LAMP := {"vharr": [Color(1.0, 0.36, 0.42), Color(0.62, 0.42, 1.0)], "concord": [Color(1.0, 0.86, 0.66), Color(0.6, 0.86, 1.0)], "rust": [Color(1.0, 0.68, 0.34), Color(1.0, 0.5, 0.26)]}

const DEN := "The cradle"        # the room of a boss of onfoot/duel.gd
const DEN_POST := 3
const DEN_WAY := 3               # tiles of passage to it

var den_holes: Array = []
var side := "vharr"
var bs: Dictionary = {}
var gr                           # the deck, cropped (deck_grid.gd)
var off := Vector2.ZERO          # deck tiles to map tiles
var goals: Array = []            # {k, name, p, t, done}
var working := false             # you are on a goal this frame
var fuse := -1.0                 # s until the charges blow
var call_t := 0.0
var squads := 0
var squad_t := 0.0
var from := Vector2.ZERO
var hearts: Array = []
var bangs := 0.0

func listening() -> bool:
	return str(mission.type) == "listen"

# -------------------------------------------------------------------- build

func at_deck(q: Vector2) -> Vector2:
	return (q + off) * T

## Which deck this is and the piece of it you see. heart_raid.gd has its own.
func deck_id() -> String:
	return "base:" + side

func whole_plan() -> Dictionary:
	return Plans.plan(deck_id())

func piece() -> Dictionary:
	return BASES[side]

## Last changes to a deck before it is cropped.
func prepare(_src):
	pass

## Is this mark of the plan left out?
func skip(_m: Array) -> bool:
	return false

## Low cover in the fleet's own make, and doors between its halls (big_rows.gd).
## The Vharr have none that a boot would open.
func low_kit() -> Dictionary:
	return {"look": {"concord": "facility", "rust": "derelict"}.get(side, "nest"), "per": 90, "door": "" if side == "vharr" else "steel"}

## Where squads and bosses come in, and the ground a boss is fought on.
func low_keep() -> Array:
	var out: Array = [Rect2(from, Vector2.ZERO).grow(40.0)]
	for i in range(rooms.size()):
		if str(bs.posts[i][0]) == DEN:
			out.append(Rect2(Vector2(rooms[i].position) * T, Vector2(rooms[i].size) * T).grow(T * DEN_WAY))
	if bs.has("heart"):
		var h: Rect2 = bs.heart
		out.append(Rect2(at_deck(h.position), h.size * T).grow(T))
	return out

func generate():
	side = str(mission.get("warbase", "vharr"))
	bs = piece()
	raised = true
	var den := Duel.arena(mission)       # a boss who needs a floor of their own (onfoot/duel.gd)
	if den != Vector2i.ZERO:
		bs = bs.duplicate(true)
		bs.posts.insert(DEN_POST, [DEN, 0])
	var whole = whole_plan()
	var src = whole.floors[0].grid
	prepare(src)
	mw = int(bs.x1) - int(bs.x0) + PAD * 2
	mh = int(bs.y1) - int(bs.y0) + PAD * 2 + (den.y + DEN_WAY if den != Vector2i.ZERO else 0)
	off = Vector2(PAD - int(bs.x0), PAD - int(bs.y0))
	gr = Grid.new(mw, mh)
	for y in range(src.h):
		for x in range(int(bs.x0), int(bs.x1)):
			var q := Vector2i(x + int(off.x), y + int(off.y))
			if src.at(x, y) == Grid.VOID or q.x < 0 or q.y < 0 or q.y >= mh:
				continue
			var i: int = q.y * mw + q.x
			var j: int = y * src.w + x
			gr.kind[i] = src.kind[j]
			gr.za[i] = src.za[j]
			gr.zb[i] = src.zb[j]
			gr.tile[i] = src.tile[j]
			gr.room[i] = src.room[j]
			tiles[q] = 1
	if den != Vector2i.ZERO:
		_den(den)
	vox.set_tint(RUST_SLOT, Color(str(bs.hall)))
	plan = {"theme": str(bs.theme), "w": mw, "h": mh, "rooms": [], "dist": [], "doors": [], "tiles": tiles}
	# a room for each place: the box round its tiles
	var boxes := {}
	for q in tiles:
		var nm: String = gr.place(q.x, q.y)
		if nm != "":
			var one := Rect2i(q, Vector2i.ONE)
			boxes[nm] = one if not boxes.has(nm) else (boxes[nm] as Rect2i).merge(one)
	for i in range(bs.posts.size()):
		var nm := str(bs.posts[i][0])
		rooms.append(boxes.get(nm, Rect2i(2, 2, 3, 3)))
		plan.rooms.append({"r": rooms[i], "kind": nm})
		plan.dist.append(i)
	start_room = 0
	goal_room = rooms.size() - 1
	exit_p = at_deck(bs["in"])
	from = at_deck(bs.from)
	player.p = exit_p + Vector2(0, -T * 0.8)
	build()

## A flat room for the boss behind the place they are posted at, and a short
## way to it.
func _den(size: Vector2i):
	var low := Vector2i(0, -1)          # the southmost tile of their post, the middle one of its row
	for y in range(mh):
		var row := range(mw).filter(func(x): return gr.place(x, y) == str(mission.post))
		if not row.is_empty():
			low = Vector2i(row[row.size() / 2], y)
	var md_: String = gr.model(low.x, low.y)
	var z: float = gr.zb[low.y * mw + low.x]
	var top := low.y + 1 + DEN_WAY
	gr.rect(low.x - 1, low.y + 1, low.x + 2, top, z, md_, str(mission.post))
	gr.rect(low.x - size.x / 2, top, low.x - size.x / 2 + size.x, top + size.y, z, md_, DEN)
	for y in range(low.y + 1, top + size.y):
		for x in range(mw):
			if gr.at(x, y) != Grid.VOID:
				tiles[Vector2i(x, y)] = 1
	den_holes = range(-1, 2).map(func(k): return Vector2i(low.x + k, top - 1))

func duel_ground() -> Dictionary:
	return {"r": rooms[goal_room], "holes": den_holes}

func sk(nm: String) -> String:
	return nm + "_" + str(bs.kit) if vox.has_sprite(nm + "_" + str(bs.kit)) else nm

func md(nm: String) -> String:
	return MotherDeck.model_of(side, nm)

## A piece at height z (from the deck's zero), whatever the floor under it does.
func stand(nm: String, p: Vector2, z: float, order: float):
	props.append([nm, p, 0.0, RUST_SLOT, z - floor_rise(p), order])

func build():
	_floors()
	_edges()
	_dress()
	_goals()
	_guards()

func _floors():
	for y in range(mh):
		for x in range(mw):
			var k: int = gr.at(x, y)
			if k == Grid.VOID:
				continue
			var z: float = gr.za[y * mw + x]
			var c := Vector2(x + 0.5, y + 0.5) * T
			if k == Grid.STAIR:
				if gr.at(x, y - 1) != Grid.STAIR and _stair_col(x, y) % 2 == 0:
					stand(sk("vx_int_stairs_wide"), Vector2(x + 1, y + 1) * T, gr.zb[(y + 1) * mw + x], (y + 2) * T - 1.0)
				continue
			var nm: String = gr.model(x, y)
			if nm == "":
				nm = "vx_int_floor_dark"
			statics.append([sk(Vary.tile(nm, x, y)), c, 0.0, RUST_SLOT, z, -10000.0 + z * 10.0 + c.y])

func _stair_col(x: int, y: int) -> int:
	var n := 0
	while gr.at(x - n - 1, y) == Grid.STAIR:
		n += 1
	return n

## Walls where the deck ends, rails and the face below them where it steps down.
func _edges():
	for e in gr.edges():
		var x: int = e[0]
		var y: int = e[1]
		var z: float = e[3]
		var c := Vector2(x + 0.5, y + 0.5) * T
		var out: bool = float(e[4]) == INF
		if not out and float(e[4]) < 0.0:
			continue
		match int(e[2]):
			Grid.N:
				if out:
					stand(sk("vx_int_wall_back_window" if x % 5 == 1 and side == "concord" else Vary.tile("vx_int_wall_back", x, y, 21)), c + Vector2(0, -T * 0.5 - 4.5), z, c.y - T * 0.5 - 4.5)
				else:
					stand(sk("vx_int_rail"), c + Vector2(0, -T * 0.5 + 2.0), z, c.y - T * 0.5 + 2.0)
			Grid.S:
				var p := c + Vector2(0, T * 0.5 + 3.0)
				if out:
					stand(sk("vx_int_wall_front"), p, z, p.y)
				else:
					stand(sk(Vary.tile("vx_int_deck_front", x, y, 25)), p, z - float(e[4]), p.y)
					stand(sk("vx_int_rail"), c + Vector2(0, T * 0.5 - 2.0), z, p.y + 0.4)
			_:
				if gr.at(x, y) == Grid.STAIR:
					continue
				var s := 1.0 if int(e[2]) == Grid.E else -1.0
				var p := c + Vector2(s * (T * 0.5 + (3.0 if out else -2.0)), 0)
				stand(sk("vx_int_wall_side" if out else "vx_int_rail_side"), p, z, c.y)
	# rails stop your feet, not your eyes or a bullet
	for r: Rect2 in gr.blockers(0.34):
		var box := Rect2(r.position * T, r.size * T)
		var m := r.get_center()
		if tiles.has(Vector2i(floori(m.x - 0.3), floori(m.y - 0.3))) and tiles.has(Vector2i(floori(m.x + 0.3), floori(m.y + 0.3))):
			covers.append(box)

func _add(nm: String, kind: String, p: Vector2, lift := 0.0, off_by := Vector2.ZERO):
	props.append([nm, p + off_by, 0.0, RUST_SLOT, lift, p.y])
	var d: Array = STANDS.get(kind, [Vector2(32, 24), false])
	var box := Rect2(p - (d[0] as Vector2) * 0.5, d[0])
	if bool(d[1]):
		solids.append(box)
	else:
		covers.append(box)

func _dress():
	var whole = whole_plan()
	for m in whole.marks:
		var q := Vector2(m[2], m[3]) + off
		if skip(m) or int(m[1]) != 0 or not tiles.has(Vector2i(q)) or q.distance_to((bs["in"] as Vector2) + off) < 1.8:
			continue
		var p := q * T
		var k = m[4] if m.size() > 4 else 0
		match str(m[0]):
			"core":
				_add(md("core_base"), "core_base", p)
				hearts.append(p)
				lamps.append(p + Vector2(0, 40))
			"engine", "column", "garden", "banner", "crane", "ribs":
				var js: Array = MotherDeck.JOINS.get(m[0], [[m[0], Vector2.ZERO, 0.0]])
				_add(md(js[0][0]), str(m[0]), p, 0.0, js[0][1])
				for j in js.slice(1):
					props.append([md(j[0]), p + j[1], 0.0, RUST_SLOT, float(j[2]), p.y])
				if str(m[0]) in ["column", "engine"]:
					lamps.append(p + Vector2(0, 20))
			"rail_gun":
				_add(md("gun" if int(k) < 0 else "gun_s"), "gun", p)
				_add(md("shells"), "shells", p + Vector2(1.9 * T, 0.4 * T))
				lamps.append(p + Vector2(0, 34))
			"pod", "stall", "home":
				_add(md("%s_%d" % [m[0], int(k)]), str(m[0]), p)
				lamps.append(p + Vector2(0, 24))
			"seats":
				_add(md("table"), "table", p)
			"crates", "cart", "loader":
				_add(["vx_int_crate_2x2", "vx_int_crates", "vx_int_cargo_box"][int(p.x) % 3], "", p)
			"pad", "harbour", "fountain", "board":
				pass
	# the shops are shut and stacked with the fleet's own stores
	for id in whole.shops:
		var s: Array = whole.shops[id]
		if int(s[0]) != 0:
			continue
		var o := (Vector2(s[1], s[2]) + off)
		if not tiles.has(Vector2i(o)) or not tiles.has(Vector2i(o + Vector2(7, 4))):
			continue
		_add("vx_int_cover_cases", "", (o + Vector2(1.6, 1.4)) * T)
		_add("vx_int_crates", "", (o + Vector2(6.2, 1.6)) * T)
		var cp := (o + Vector2(4.0, 1.2)) * T
		crates.append({"p": cp, "rare": false, "open": false})
		solids.append(Rect2(cp - Vector2(10, 7), Vector2(20, 14)))
		lamps.append((o + Vector2(4.0, 2.6)) * T)
	# lamps along the open floor
	for y in range(3, mh, 6):
		for x in range(3, mw, 7):
			if tiles.has(Vector2i(x, y)):
				lamps.append(Vector2(x + 0.5, y + 0.5) * T)
	lamps.append(exit_p)
	statics.append(["vx_int_floor_grate", exit_p, 0.0, RUST_SLOT, floor_rise(exit_p) + 1.0, -9000.0])

func _goals():
	if str(mission.type) == "bounty":
		_named()
		return
	for a in bs[str(mission.type) if listening() else "sabotage"]:
		var p := at_deck(a[2])
		goals.append({"k": str(a[0]), "name": str(a[1]), "p": p, "t": 0.0, "done": false})
		var box := Rect2(p + Vector2(-12, -22), Vector2(24, 16))
		solids.append(box)
		match str(a[0]):
			"knot":
				props.append(["vx_wb_knot" if side == "vharr" else "vx_int_hangar_terminal", p + Vector2(0, -14), 0.0, RUST_SLOT, 0.0, p.y - 14.0])
			"shells":
				props.append([md("shells"), p + Vector2(0, -14), 0.0, RUST_SLOT, 0.0, p.y - 14.0])
			_:
				props.append(["vx_int_pedestal", p + Vector2(0, -14), 0.0, RUST_SLOT, 0.0, p.y - 14.0])
	objective = {"kind": "warbase", "p": goals[0].p, "done": false, "taken": false}

## A named outlaw's contract (bosses.gd): they stand at their post.
func _named():
	var i := 0
	for k in range(bs.posts.size()):
		if str(bs.posts[k][0]) == (str(mission.get("post", "")) if den_holes.is_empty() else DEN):
			i = k
	var p := _in_place(i)
	for tries in range(60):
		if not blocked(p, 12.0) and p.distance_to(player.p) > 260.0:
			break
		p = _in_place(i)
	goal_room = i
	objective = {"kind": "bounty", "p": p, "done": false, "taken": false}
	var b := spawn_enemy(p, i, "")
	b.boss = true
	b.hp = float(foe.hp) * 4.0 + 60.0 * tier_n()
	b.max_hp = b.hp
	b.dmg = float(foe.dmg) * 1.5
	b.notice = 0.0
	b.name = str(mission.get("boss", "The boss"))
	g.bosses.fit(b, mission)

## Rounds of two or three, thicker round the harbour. Nobody is by the way in.
func _guards():
	for i in range(rooms.size()):
		if str(bs.posts[i][0]) == DEN:
			continue                      # nobody else is let in there
		var n := int(bs.posts[i][1]) + (int(td().extra) if i > 0 else 0)
		if g.wjobs.quiet("base:" + side):
			n = maxi(1, n - 1)
		for k in range(n):
			for tries in range(30):
				var p := _in_place(i)
				if p.distance_to(player.p) > 200.0 and not blocked(p, 7.0):
					var e := spawn_enemy(p, i, "" if k == 0 else "?")
					e.notice = 0.0
					break

## Somewhere on the tiles that are really this place's.
func _in_place(i: int) -> Vector2:
	var r: Rect2i = rooms[i]
	var nm := str(bs.posts[i][0])
	for k in range(20):
		var q := Vector2i(r.position.x + rng.randi() % r.size.x, r.position.y + rng.randi() % r.size.y)
		if tiles.has(q) and gr.place(q.x, q.y) == nm:
			return (Vector2(q) + Vector2(0.5, 0.5)) * T
	return (Vector2(r.position) + Vector2(r.size) * 0.5) * T

# ------------------------------------------------------------------- heights

func floor_rise(p: Vector2) -> float:
	return gr.height(p / T) if gr != null else 0.0

func mouse_room() -> Vector2:
	return super() + Vector2(0, floor_rise(player.p) * vox.view_tan)

## Paths have to know a railing from open floor: the fine grid boarded ships use.
func build_nav():
	build_ship_nav()

# --------------------------------------------------------------- being seen

func visible_to(e: Dictionary) -> bool:
	var d: Vector2 = player.p - (e.p as Vector2)
	var l := d.length()
	return l < see_r() and (l < NEAR_R or (l < LOOK_R and absf(angle_difference(float(e.face), d.angle())) < CONE)) and los(e.p, player.p)

func sees(e: Dictionary) -> bool:
	if str(e.state) == "patrol" and not alarm:
		return float(e.get("notice", 0.0)) >= 1.0
	return super(e)

func step_enemy(e: Dictionary, dt: float):
	if str(e.state) == "patrol" and not alarm and not dead and t > GRACE:
		var was := float(e.get("notice", 0.0))
		if visible_to(e):
			var l: float = (e.p as Vector2).distance_to(player.p)
			e.notice = was + dt / NOTICE * clampf(LOOK_R * 0.5 / maxf(l, 20.0), 0.45, 4.0) * (0.6 if not bool(player.moving) else 1.0)
			if float(e.notice) > 0.35:
				e.wait = 1.0                  # it stops and looks
				e.to = e.p
				e.face = turn(float(e.face), (player.p - (e.p as Vector2)).angle(), dt, 4.0)
			if was < 0.35 and float(e.notice) >= 0.35:
				g.audio.play("tick", Vector2.ZERO, -4.0)
		else:
			e.notice = maxf(0.0, was - dt * 0.35)
	super(e, dt)
	if str(e.state) == "patrol" and float(e.wait) > 1.9 and not bool(e.moving):
		e.to = _in_place(int(e.room)) if rng.randf() < 0.02 else e.to

## You can see over the edge of a deck but not walk over it: whoever stands
## below you takes the stairs.
func chase(e: Dictionary, to: Vector2, sp: float, dt: float, see := false):
	e.way_t = float(e.get("way_t", 0.0)) - dt
	if float(e.way_t) <= 0.0:
		e.way_t = 0.4
		e.way = _straight(e.p, to)
	if bool(e.get("way", true)):
		super(e, to, sp, dt, see)
	else:
		walk_path(e, to, sp, dt)

func _straight(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 6.0)
	for i in range(1, n):
		if blocked(a.lerp(b, float(i) / n), 5.0):
			return false
	return true

## Someone who has been fighting you long enough calls it in.
func _step_alarm(dt: float):
	if not alarm:
		var hot := enemies.any(func(e): return not e.dead and not e.has("duel") and str(e.state) == "fight" and float(e.get("stagger", 0.0)) <= 0.0)
		call_t = call_t + dt if hot else maxf(0.0, call_t - dt)
		if call_t > CALL:
			raise_alarm()
		return
	if squads <= 0 or duel.shut_in():
		return
	squad_t -= dt
	if squad_t <= 0.0:
		squads -= 1
		squad_t = SQUAD_GAP
		for k in range(1 + int(tier_n() + 1) / 2):
			var e := spawn_enemy(from + Vector2(rng.randf_range(-40, 20), rng.randf_range(-30, 30)), rooms.size() - 1)
			e.state = "fight"
			e.hunt = true
		g.notify("A squad is coming in from the harbour", Color("#ff6b4a"))

func raise_alarm():
	if alarm:
		return
	alarm = true
	squads = SQUADS + tier_n() / 3
	squad_t = 5.0
	var near_ones: Array = enemies.filter(func(e): return not e.dead)
	near_ones.sort_custom(func(a, b): return (a.p as Vector2).distance_to(player.p) < (b.p as Vector2).distance_to(player.p))
	for i in range(near_ones.size()):
		near_ones[i].state = "fight" if i < 4 else near_ones[i].state
		near_ones[i].hunt = i < 4
	g.audio.play("alert", Vector2.ZERO)
	g.combat.alert({"vharr": "The whole base screams. It knows", "concord": "All decks: intruder aboard", "rust": "Somebody's ringing the big bell"}[side], Color("#ff6b4a"), true, "Alarm")
	relight()

func step_alarm_wave():
	pass

# ------------------------------------------------------------------ the job

## Seconds of work on one goal.
func work_t() -> float:
	return KNOT_T if listening() else PLANT_T

func left() -> int:
	return goals.filter(func(q): return not bool(q.done)).size()

func step_mission(dt: float):
	_step_alarm(dt)
	working = false
	if fuse >= 0.0:
		_step_fuse(dt)
	if not dead and not leaving:
		work_on(dt)

## What you have your hands on, or are holding still beside.
func work_on(dt: float):
	for q in goals:
		if bool(q.done) or q.get("shut", false) or (player.p as Vector2).distance_to(q.p) > USE_R:
			continue
		if listening():
			# the recorder does the work, if you stand still by it
			if not bool(player.moving) and float(player.since_hit) > 1.0:
				working = true
				q.t = float(q.t) + dt * (0.5 if alarm else 1.0)
		elif bool(q.get("on", false)):
			if bool(player.moving) or float(player.since_hit) < 0.3:
				q.on = false
			else:
				working = true
				q.t = float(q.t) + dt
		if float(q.t) >= work_t():
			_finish(q)

func _finish(q: Dictionary):
	q.done = true
	q.on = false
	sparks.append({"p": q.p, "t": 0.6, "col": Color(0.5, 1.0, 0.8) if listening() else Color(1.0, 0.35, 0.2)})
	g.audio.play("discover" if listening() else "clamp", Vector2.ZERO, -6.0)
	if listening():
		var h: Array = mission.get("hears", [])
		var i := goals.size() - left() - 1
		if i < h.size():
			g.comms.say("The Hollow Brood" if side == "vharr" else str(mission.site), "Recorder", str(h[i]), GLOW[side], true)
	if left() > 0:
		g.notify("%s: %d to go" % ["Recorded" if listening() else "Charge set", left()], Color("#ffb347"))
		return
	objective.done = true
	if listening():
		g.notify("You have it all. Get back out the way you came", Color("#8fe07a"))
		return
	fuse = FUSE
	bangs = 6.0
	raise_alarm()
	g.combat.alert("Charges running: %d seconds. Get out" % int(FUSE), Color("#ff6a5a"), true, "Get out")

## The base starts coming apart before the charges do.
func _step_fuse(dt: float):
	if leaving or dead:
		return
	fuse -= dt
	bangs -= dt
	if bangs <= 0.0:
		bangs = lerpf(1.2, 5.0, clampf(fuse / FUSE, 0.0, 1.0)) * rng.randf_range(0.7, 1.3)
		var q: Dictionary = goals[rng.randi() % goals.size()]
		var p: Vector2 = (q.p as Vector2) + Vector2(rng.randf_range(-90, 90), rng.randf_range(-60, 60))
		if rng.randf() < 0.5:
			p = player.p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(130.0, 260.0)
		if floor_at(p):
			booms.append({"p": p, "r": rng.randf_range(40.0, 70.0), "t": 0.0, "a": rng.randf() * TAU})
			blasts.append({"p": p, "t": 0.3, "r": 70.0})
			g.audio.play("explode", Vector2.ZERO, -8.0)
		shake = maxf(shake, 0.5)
	if fuse <= 0.0:
		fuse = 0.0
		for q in goals:
			booms.append({"p": q.p, "r": 150.0, "t": 0.0, "a": 0.0})
		booms.append({"p": player.p, "r": 120.0, "t": 0.0, "a": 1.0})
		g.audio.play("explode", Vector2.ZERO)
		objective.done = false
		player.hp = 0.0
		die()

func check_objective():
	if str(objective.kind) != "bounty":
		return                 # _finish() says when
	super()
	if objective.done and not alarm:
		raise_alarm()          # the whole base felt that

func update_near():
	super()
	if near is Dictionary and str(near.kind) != "exit":
		return
	for q in goals:
		if bool(q.done) or q.get("shut", false) or (player.p as Vector2).distance_to(q.p) > USE_R:
			continue
		if listening():
			near = {"kind": "warbase", "q": q}
			prompt = "Recording %s  %d%%" % [str(q.name), int(100.0 * float(q.t) / KNOT_T)] if working else "Stand still to record %s" % str(q.name)
		else:
			near = {"kind": "warbase", "q": q}
			prompt = goal_prompt(q)
		return
	if near is Dictionary:
		prompt = exit_prompt()

func exit_prompt() -> String:
	return g.controls.prompt("interact") + (" Out through %s" % str(bs.name).to_lower() if objective.done else " Leave (you'll have to start again)")

func goal_prompt(q: Dictionary) -> String:
	return "Setting the charge  %d%%" % int(100.0 * float(q.t) / work_t()) if working else g.controls.prompt("interact") + " Set a charge on %s" % str(q.name)

func interact():
	if near is Dictionary and str(near.get("kind", "")) == "warbase":
		if not listening():
			near.q.on = true
			near.q.t = 0.0
		return
	super()

func objective_text() -> String:
	if str(objective.kind) == "bounty":
		if objective.done:
			return "%s is down: back out through %s" % [str(mission.boss), str(bs.name).to_lower()]
		return "Take down %s, %s%s" % [str(mission.boss), ("in the cradle, behind the " + str(mission.post).to_lower()) if not den_holes.is_empty() else str(bs.posts[goal_room][0]).to_lower(), "" if alarm or call_t > 0.0 else ". They don't know you're here"]
	if fuse >= 0.0:
		return "The charges blow in %d s. Get back to %s" % [ceili(fuse), str(bs.name).to_lower()]
	if objective.done:
		return "You have it all: back out through %s" % str(bs.name).to_lower()
	var q: Dictionary = {}
	for x in goals:
		if not bool(x.done) and (q.is_empty() or (x.p as Vector2).distance_to(player.p) < (q.p as Vector2).distance_to(player.p)):
			q = x
	var m := int((q.p as Vector2).distance_to(player.p) / 10.0)
	var what := "Record three nerve knots" if listening() and side == "vharr" else ("Tap three signal lines" if listening() else "Set charges on its guns, shells and core")
	return "%s: %d of 3. Nearest: %s, %d m%s" % [what, 3 - left(), str(q.name), m, "" if alarm or call_t > 0.0 else ". They don't know you're here"]

func leave():
	if not leaving and objective.done and fuse >= 0.0:
		g.notify("Out, with %d seconds to spare" % ceili(fuse), Color("#8fe07a"))
	super()

# -------------------------------------------------------------------- light

func light_mood() -> String:
	if alarm:
		return "lockdown"
	return {"hive": "cave", "citadel": "facility", "pit": "outpost"}[str(bs.theme)]

func lamp_light(i: int, p: Vector2) -> Array:
	if alarm and i % 2 == 0:
		return [InteriorLight.RED, 0.9, 4.0]
	var c: Array = LAMP[side]
	return [c[0] if i % 3 != 1 else c[1], {"vharr": 1.25, "concord": 0.7, "rust": 0.95}[side], 4.0 if floor_rise(p) < 10.0 else 3.4]

func edge_light(_q: Vector2i) -> Array:
	return [GLOW[side], 0.16 if not alarm else 0.24]

func paint_light(lm):
	for p in hearts:
		lm.pool(p + Vector2(0, 20), T * 6.0, GLOW[side], 0.9)
	for q in goals:
		lm.pool(q.p, T * 2.4, Color(1.0, 0.8, 0.45), 0.8)
	lm.pool(exit_p, T * 3.0, Color(0.5, 1.0, 0.75), 0.8)

func live_lamp(_p: Vector2) -> bool:
	return false

# --------------------------------------------------------------------- draw

func draw_room(v):
	super(v)
	var gl: Color = GLOW[side]
	for p in hearts:
		if not visible_at(p, 140.0):
			continue
		var b := pow(maxf(0.0, sin(t * (3.0 if not alarm else 6.0))), 6.0)
		match side:
			"vharr":
				v.put(md("core"), p, 0.0, 1.0 + 0.07 * b, tint(RUST_SLOT), 12.0, p.y + 34.0)
			"rust":
				v.put(md("core"), p, t * 0.9, 1.0, tint(RUST_SLOT), 42.0, p.y + 34.0)
			_:
				v.put(md("core"), p, t * 0.5, 1.0, tint(RUST_SLOT), 20.0 + sin(t) * 2.0, p.y + 34.0)
		v.add_light(p + Vector2(0, 24), 40.0, 190.0, gl, 0.7 + 0.5 * b)
	for q in goals:
		if visible_at(q.p, 60.0):
			draw_goal(v, q)

func draw_goal(v, q: Dictionary):
	var z := floor_rise(q.p)
	if bool(q.done) and not listening():
		v.put("vx_bk_charge", (q.p as Vector2) + Vector2(0, -9), 0.0, 1.2, Color(0, 0, 0, 1), 4.0, q.p.y - 6.0)
		v.add_light((q.p as Vector2) + Vector2(0, -9), z + 14.0, 80.0, Color(1.0, 0.2, 0.12), 0.4 + 0.9 * float(int(t * (3.0 if fuse > 20.0 else 8.0)) % 2))
	elif not bool(q.done):
		var k := float(q.t) / work_t()
		v.add_light((q.p as Vector2) + Vector2(0, -12), z + 20.0, 90.0, Color(1.0, 0.3, 0.3).lerp(Color(0.5, 1.0, 0.8), k) if listening() else Color(1.0, 0.75, 0.35), 0.8 + 0.4 * sin(t * (3.0 + 6.0 * k)))

## Marks over the voxels are drawn at the height people stand at.
func draw_combat_fx(_lift: Callable):
	super(func(p): return Vector2(0, -(GUN_H + floor_rise(p)) * vox.view_tan))

func draw_fx():
	draw_ally_fx()
	draw_combat_fx(Callable())
	var up := func(p: Vector2, h: float) -> Vector2: return p - Vector2(0, (h + floor_rise(p)) * vox.view_tan)
	var gun_up: Vector2 = up.call(player.p, GUN_H) - player.p
	draw_cone(gun_up)
	draw_aim(gun_up)
	for e in enemies:
		if e.dead or e.has("duel") or not visible_at(e.p, 80.0):
			continue
		var top: Vector2 = up.call(e.p, 46.0)
		if float(e.hp) < float(e.max_hp):
			fx_node.draw_rect(Rect2(top + Vector2(-10, 2), Vector2(20, 2.5)), Color(0, 0, 0, 0.6))
			fx_node.draw_rect(Rect2(top + Vector2(-10, 2), Vector2(20.0 * float(e.hp) / float(e.max_hp), 2.5)), Color(1.0, 0.3, 0.2))
		var n := clampf(float(e.get("notice", 0.0)), 0.0, 1.0)
		if str(e.state) == "patrol" and not alarm and not e.get("asleep", false) and not e.has("dog") and not (life != null and life.doing(e) == "sleep"):
			# what it can see, on the floor in front of it
			var c: Vector2 = up.call(e.p, 0.0)
			var pts := PackedVector2Array([c])
			for i in range(9):
				var a2 := float(e.face) + lerpf(-CONE, CONE, i / 8.0)
				var r := 20.0
				while r < LOOK_R * (0.62 if life == null or life.doing(e) == "" else 0.36) and floor_at((e.p as Vector2) + Vector2.from_angle(a2) * r):
					r += 12.0
				pts.append(c + Vector2.from_angle(a2) * r)
			fx_node.draw_colored_polygon(pts, Color(1.0, 0.85, 0.5, 0.09).lerp(Color(1.0, 0.35, 0.2, 0.22), n))
			if n > 0.02:
				fx_node.draw_arc(top, 5.0, -PI / 2, -PI / 2 + TAU * n, 20, Color(1.0, 0.85, 0.35).lerp(Color(1.0, 0.25, 0.2), n), 2.0)
		elif str(e.state) == "fight" and not alarm:
			fx_node.draw_arc(top, 5.0, -PI / 2, -PI / 2 + TAU * clampf(call_t / CALL, 0.0, 1.0), 20, Color(1.0, 0.25, 0.2), 2.0)
	for q in goals:
		if not bool(q.done) and not q.get("shut", false):
			var m: Vector2 = up.call((q.p as Vector2) + Vector2(0, -14), 58.0 + 2.0 * sin(t * 3.0))
			fx_node.draw_colored_polygon(PackedVector2Array([m + Vector2(-4, -6), m + Vector2(4, -6), m]), Color("#ffce69"))
			if float(q.t) > 0.0:
				fx_node.draw_arc(m + Vector2(0, -14), 6.0, -PI / 2, -PI / 2 + TAU * minf(1.0, float(q.t) / work_t()), 24, Color("#8fe07a"), 2.4)

func feed_suit():
	super()
	if suit != null:
		suit.set_place(str(mission.name), "%s  ·  %s" % [str(mission.site), "ALARM" if alarm else "unseen" if call_t <= 0.0 else "they are calling it in"])
		if near is Dictionary and str(near.get("kind", "")) == "warbase":
			suit.set_prompt(prompt, world.position + (near.q.p - Vector2(0, 30.0 + floor_rise(near.q.p) * vox.view_tan)) * world.scale)
