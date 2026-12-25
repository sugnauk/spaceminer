extends "res://src/stations/sales_hall.gd"
## The two rooms where ships are auctioned (careers/auctions.gd): The Round at
## the Central Free Port, wood and brass with seats round a turning stage, and
## The Drop at Gallows Rock, a dock where the ship hangs over open space and the
## crowd stands. You walk in from the station (exchange.gd house()), look the
## lots over at a desk, and bid from your place by the stage.
##
## The lot you are looking at is the one on the stage (show_lot()). While one is
## under the hammer (begin()) the view holds the stage, the three rivals stand
## where you can watch them, and the crowd lifts its paddles. Panels:
## ui/auction_ui.gd. Models: art/voxel/pipeline/auction.py (vx_au_*).
##
## Everything stands round C, the middle of the stage; walking, doors, the
## camera and the layers are the Sales Hall's.

const AuctionUI := preload("res://src/ui/auction_ui.gd")
const Cast := preload("res://src/onfoot/cast.gd")

const C := Vector2(528.0, 268.0)         # the stage's middle
const OUT := Vector2(528.0, 640.0)       # the way back to the station
const LOT_SLOT := 46                     # tint slot of the lot's colours
const LOT_LEN := 290.0                   # the longest a lot is drawn (world units)
const LOT_K := 1.72                      # and the most a small one is blown up
const LAND := 1.1                        # seconds a new lot takes to come down
const PIT := Rect2(-216, -120, 432, 264) # the open doors of The Drop
const RINGS := [112.0, 138.0, 164.0]     # the rows of The Round, voxels from the middle
const SEAT := 20.0                       # degrees one piece of a row covers
const TOWN := {"round": ["blazer", "coat", "kaftan", "pilot", "bomber", "officer", "jacket", "poncho", "engineer", "racer"],
	"drop": ["jacket", "dockhand", "hoodie", "poncho", "engineer", "bomber", "coat", "pilot", "overalls"]}
## Where the rivals and you stand to bid, and the desks with the catalogue.
const PLACES := {"round": [Vector2(-196, -140), Vector2(-104, -186), Vector2(104, -186), Vector2(196, -140)],
	"drop": [Vector2(-196, -152), Vector2(-98, -152), Vector2(98, -152), Vector2(196, -152)]}
const DESKS := {"round": [Vector2(-312, -96), Vector2(312, -96), Vector2(-150, 338), Vector2(150, 338)],
	"drop": [Vector2(-318, 40), Vector2(318, 40), Vector2(-150, 316), Vector2(150, 316)]}

var house := "round"
var people: Array = []          # the crowd: {who, p, face, z, order, legs, arms, n}
var paddles := {}               # index in people -> seconds their paddle stays up
var lot := {}                   # what is on the stage: {hull, paint, model, k, t}
var spin := -0.42
var held := false               # a panel holds the view on the stage
var side := 0.0                 # share of the screen a panel covers on the right
var walk_zoom := 0.0            # the zoom to go back to
var stars: PackedVector3Array = []
var call_t := 9.0               # since the auctioneer last called something

func setup(game, o := {}):
	g = game
	house = str(o.get("house", "round"))
	W = 44
	H = 28
	DECK_D = 0
	STAIRS = []
	STAGE_LIFTS = []
	LIFT_P = Vector2(OUT.x / T, OUT.y / T + 1.6)
	zoom_min = 0.7
	if g.touch:
		zoom = 0.95                  # a small screen steps back, to see the ship
		zoom_to = zoom
	g.auctions.finish()              # a sale you left in the middle of is off
	super(game, o)
	holo_group.visible = false
	cap_group.visible = false
	out_vox.visible = false
	var rough := house == "drop"
	vox.material.set_shader_parameter("sun_power", 0.62 if rough else 0.72)
	vox.material.set_shader_parameter("amb_col", Color(0.26, 0.3, 0.38) if rough else Color(0.36, 0.32, 0.32))
	vox.set_tint(HALL_SLOT, Color("#c8642a") if rough else Color("#d99a3a"))
	baked_zoom = 0.0
	bake_tiles()
	var c: Dictionary = g.auctions.sale(house)
	show_lot(0 if c.is_empty() else int(range(c.lots.size()).filter(func(i): return str(c.lots[i].to) == "").front() if c.lots.any(func(l): return str(l.to) == "") else 0))
	lot["t"] = LAND
	opts.erase("house")              # for this visit only

func new_depth():
	return SalesDepth.new(self, true)

func new_overlay():
	return AuctionUI.Overlay.new(g, self)

func air_mood() -> Dictionary:
	return {"haze": 0.12, "motes": 0.4, "edge": 0.26, "wet": 0.0 if house == "drop" else 0.12}

func map_rooms() -> Array:
	return []

func refresh_paints():
	pass

# --------------------------------------------------------------- building

static func pol(deg: float, r: float) -> Vector2:
	return Vector2.from_angle(deg_to_rad(deg)) * r

## A prop at q from the middle of the stage.
func put(nm: String, q: Vector2, ang := 0.0, solid := Vector2.ZERO, lift := 0.0, order = null, sc := 1.0):
	add_prop(nm, C + q, HALL_SLOT, ang, sc, solid, lift, null if order == null else C.y + float(order))

func person(job: String, q: Vector2, face: float, z := 0.0, order = null, arms := "watch", legs := ""):
	var n := people.size()
	people.append({"who": Folk.make(job, 17 + n * 13 + int(g.auctions.st().sales.get(house, {}).get("n", 0)) * 7), "p": C + q, "face": face, "z": z,
		"order": C.y + (q.y if order == null else float(order)), "arms": arms, "legs": legs, "n": n})

func build():
	var rw := W * T
	var rh := H * T
	solids.append(Rect2(-40, -40, rw + 80, 58))
	solids.append(Rect2(-40, -40, 44, rh + 80))
	solids.append(Rect2(rw - 4, -40, 44, rh + 80))
	solids.append(Rect2(-40, rh - 4, rw + 80, 44))
	if house == "drop":
		_drop()
	else:
		_round()
	for q in DESKS[house]:
		put("vx_sl_term", q, 0.0, Vector2(20, 12))
		add_lamp(C + q + Vector2(0, 14), 50.0, 90.0, AMBER, 0.7)
	for s in [-1.0, 1.0]:
		add_prop("vx_sl_post", OUT + Vector2(s * 40.0, 18), HALL_SLOT, 0.0, 1.3, Vector2(10, 8))
	pools.append([OUT, 80.0, COOL, 0.3])

func _round():
	put("vx_au_stage", Vector2.ZERO, 0.0, Vector2.ZERO, 0.0, -5000.0)
	ovals.append([C, 160.0, 160.0, 0.0])
	var full := 0.40 if g.touch else 0.68      # of the seats: a phone draws fewer people
	var n := 0
	for r in range(RINGS.size()):
		for k in range(11):
			var a := -10.0 + SEAT * k
			var steps: bool = k in [2, 8]
			var m := "vx_au_tier%d%s" % [r, "_aisle" if steps else ""]
			var q := pol(a, (RINGS[r] + 13.0) * V)
			var o := q.y - 14.0
			put(m, q, deg_to_rad(a), Vector2.ZERO, 0.0, o)
			put(m + "b", q, deg_to_rad(a), Vector2.ZERO, 0.0, o + (9.0 if a > 35.0 and a < 145.0 else 0.2))
			for i in range(5):
				var aa := a + (i + 0.5) * 4.0 - 10.0
				n += 1
				if (steps and absf(aa - a) < 7.0) or float((n * 7919) % 100) >= full * 100.0:
					continue
				var p := pol(aa, (RINGS[r] + 14.5) * V)
				person(TOWN.round[(n * 3) % 10], p, deg_to_rad(aa) + PI, (5.0 + 6.0 * r) * V, o + 1.0 + p.y * 0.001, "sit", "sit")
	for x in range(-7, 8):
		put("vx_au_wall", Vector2(x * 72.0, -250.0 - (1.0 if absi(x) < 2 else 0.0)), 0.0, Vector2.ZERO, 0.0, -700.0)
	put("vx_au_board", Vector2(0, -242), 0.0, Vector2.ZERO, 26.0, -650.0)
	put("vx_au_rostrum", Vector2(0, -186), 0.0, Vector2(76, 40))
	for s in [-1.0, 1.0]:
		person("attendant", Vector2(s * 54, -214), PI * 0.5, 0.0, null, "clasp")
		put("vx_int_planter_big", Vector2(s * 262, -205), 0.0, Vector2(44, 30))
		put("vx_int_planter_big", Vector2(s * 160, -214), 0.0, Vector2(44, 30))
		put("vx_int_planter_big", Vector2(s * 430, 300), 0.0, Vector2(44, 30), 0.0, null, 1.1)
		put("vx_decor_sofa", Vector2(s * 420, -150), 0.0, Vector2(48, 18))
		put("vx_int_table", Vector2(s * 420, -118), 0.0, Vector2(24, 14))
		put("vx_decor_sofa", Vector2(s * 420, -84), PI, Vector2(48, 18))
		person("blazer", Vector2(s * 420 - 10, -146), PI * 0.5, 7.0, -145.0, "sit", "sit")
		person("coat", Vector2(s * 420 + 9, -88), -PI * 0.5, 7.0, -87.0, "sit", "sit")
		put("vx_decor_chair_lounge", Vector2(s * 440, 40), PI * 0.5 + s * 1.2, Vector2(24, 18))
		person("town", Vector2(s * 392, 128), PI * (0.5 - 0.4 * s), 0.0, null, "talk")
		person("pilot", Vector2(s * 366, 142), -PI * 0.5 + s * 1.2, 0.0, null, "talk")
		for k in range(4):
			put("vx_sl_post", pol(90.0 - s * (38.0 + k * 17.0), 318.0), 0.0, Vector2(8, 6), 0.0, null, 1.3)
		add_lamp(C + Vector2(s * 270, 60), 90.0, 220.0, Color(1.0, 0.72, 0.42), 0.8)
		add_lamp(C + Vector2(s * 300, -210), 80.0, 170.0, Color(0.55, 0.75, 1.0), 0.8)
		add_lamp(C + Vector2(s * 180, 190), 80.0, 160.0, Color(1.0, 0.75, 0.5), 0.6)
		pools.append([C + Vector2(s * 420, -110), 90.0, Color(1.0, 0.7, 0.35), 0.3])
	add_lamp(C + Vector2(0, 20), 150.0, 260.0, Color(1.0, 0.93, 0.8), 1.5)
	add_lamp(C + Vector2(0, -170), 60.0, 130.0, Color(1.0, 0.75, 0.4), 1.2)
	add_lamp(C + Vector2(0, 260), 90.0, 240.0, Color(1.0, 0.72, 0.42), 0.8)
	pools.append([C + Vector2(0, -150), 190.0, Color(1.0, 0.75, 0.4), 0.3])
	pools.append([C + Vector2(0, 330), 260.0, Color(1.0, 0.7, 0.35), 0.16])

func _drop():
	var srng := RandomNumberGenerator.new()
	srng.seed = 4
	for i in range(420):
		stars.append(Vector3(srng.randf_range(PIT.position.x, PIT.end.x), srng.randf_range(PIT.position.y, PIT.end.y), srng.randf_range(0.2, 1.0)))
	for x in range(-9, 9):
		put("vx_au_edge", Vector2((x + 0.5) * T, PIT.end.y + 12.0), -PI * 0.5, Vector2.ZERO, 0.0, -4000.0)
		put("vx_au_edge", Vector2((x + 0.5) * T, PIT.position.y - 12.0), PI * 0.5, Vector2.ZERO, 0.0, -4000.0)
	for k in range(int(PIT.size.y / T) + 2):
		var y := PIT.position.y + (k - 0.5) * T
		put("vx_au_edge", Vector2(PIT.position.x - 12.0, y), 0.0, Vector2.ZERO, 0.0, -4000.0)
		put("vx_au_edge", Vector2(PIT.end.x + 12.0, y), PI, Vector2.ZERO, 0.0, -4000.0)
	solids.append(Rect2(PIT.position + C, PIT.size).grow(6.0))
	for x in range(W):
		var q := Vector2((x + 0.5) * T - C.x, -262.0)
		for z in range(3):
			put("vx_int_wall_back_window" if z == 0 and x % 3 == 1 else "vx_int_wall_back", q, 0.0, Vector2.ZERO, z * 36.0, -720.0 - z)
	put("vx_au_board_b", Vector2(0, -238), 0.0, Vector2.ZERO, 22.0, -650.0)
	put("vx_au_cab", Vector2(0, -172), 0.0, Vector2(60, 44), 10.0, -172.0, 1.05)
	var jobs: Array = TOWN.drop
	var n := 0
	for s in [-1.0, 1.0]:
		put("vx_cd_stack", Vector2(s * 420, -196), 0.1 * s, Vector2(90, 40))
		put("vx_cd_stack_v2", Vector2(s * 440, 130), PI * 0.5, Vector2(50, 90))
		put("vx_au_flood", Vector2(s * 268, -196), 0.0, Vector2(20, 14))
		put("vx_int_crate_2x2", Vector2(s * 436, 10), 0.0, Vector2(48, 40))
		put("vx_int_crate_1x2", Vector2(s * 424, -46), 0.0, Vector2(24, 40))
		put("vx_int_loader_bot_00", Vector2(s * 420, 290), 0.4, Vector2(26, 20))
		put("vx_int_clut_barrels", Vector2(s * 330, -190), 0.0, Vector2(30, 20))
		for k in range(3):
			var p := Vector2(s * 276.0, -84.0 + k * 96.0)
			put("vx_au_gantry", p, -s * PI * 0.5, Vector2(36, 96), 0.0, p.y + 40.0)
			for i in range(5):
				n += 1
				if g.touch and n % 2 == 0:
					continue
				person(jobs[(n * 5) % jobs.size()], p + Vector2(-s * (2.0 + 6.0 * (n % 2)), -38.0 + i * 19.0), PI if s > 0.0 else 0.0, 24.0, p.y + 41.0 + i * 0.1, ["watch", "lean", "talk"][n % 3])
		add_lamp(C + Vector2(s * 120, 60), 170.0, 260.0, Color(0.85, 0.93, 1.0), 1.4)
		add_lamp(C + Vector2(s * 280, 20), 90.0, 220.0, Color(1.0, 0.6, 0.3), 0.8)
		add_lamp(C + Vector2(s * 370, -190), 80.0, 180.0, Color(1.0, 0.55, 0.3), 0.8)
		add_lamp(C + Vector2(s * 220, 240), 70.0, 180.0, Color(1.0, 0.6, 0.35), 0.6)
	for i in range(13 if g.touch else 26):
		n += 1
		var q2 := Vector2(-290.0 + (i % 13) * 48.0 + 9.0 * sin(i * 3.1), 196.0 + 40.0 * (i / 13) + 6.0 * sin(i * 1.7))
		person(jobs[(n * 5) % jobs.size()], q2, -PI * 0.5 + 0.2 * sin(i * 2.0), 0.0, null, ["watch", "talk", "queue"][i % 3])
	add_lamp(C + Vector2(0, -150), 60.0, 130.0, Color(1.0, 0.8, 0.35), 1.2)
	add_lamp(C + Vector2(0, 260), 80.0, 240.0, Color(1.0, 0.6, 0.32), 0.7)

func build_tiles():
	var tl: Array = []
	var pit := Rect2(PIT.position + C, PIT.size)
	for y in range(H):
		for x in range(W):
			var p := Vector2((x + 0.5) * T, (y + 0.5) * T)
			if house != "drop":
				tl.append([["vx_sl_nave", "vx_sl_nave_v2", "vx_sl_nave_v3"][absi(x * 7 + y * 5) % 3], p, 0.0, -9000.0 + p.y])
			elif not pit.has_point(p):
				tl.append(["vx_int_hangar_deck" if posmod(x * 7 + y * 5, 11) == 0 else ["vx_int_hangar_deck_v2", "vx_int_hangar_deck_v3"][absi(x * 3 + y) % 2], p, 0.0, -9000.0 + p.y])
	var ch := {"rect": Rect2(-8, -30, W * T + 16, H * T + 40), "tiles": tl}
	var at := floor_layer.get_index() + 1
	var b = Voxel.Baked.new(vox, ch.rect, func(v): _draw_tiles(v, ch))
	b.calm = true
	b.thin = true
	world.add_child(b)
	world.move_child(b, at)
	ch["layer"] = b
	tile_chunks.append(ch)
	marks_layer = Layer.new(self, "draw_marks")
	world.add_child(marks_layer)
	world.move_child(marks_layer, at + 1)
	shade_layer = Node2D.new()
	shade_layer.draw.connect(_draw_shade)
	world.add_child(shade_layer)
	world.move_child(shade_layer, at + 2)

## The seats stand between the stage and the floor behind them.
func blocked(p: Vector2, r: float) -> bool:
	if house == "round":
		var q := p - C
		var d := q.length()
		var a := rad_to_deg(q.angle())
		if d > 160.0 and d < (RINGS[2] + 26.0) * V + r and (a > -24.0 or a < -156.0):
			return true
	return super(p, r)

# --------------------------------------------------------------- the lot

func sale() -> Dictionary:
	return g.auctions.sale(house)

## Put lot n of the sale on the stage.
func show_lot(n: int):
	var c := sale()
	if n < 0 or n >= c.lots.size():
		return
	var l: Dictionary = c.lots[n]
	if not lot.is_empty() and int(lot.n) == n and int(lot.hull) == int(l.hull) and int(lot.sale) == int(c.n):
		return
	var i := int(l.hull)
	var p := Refit.paint_def(str(l.paint))
	var m := hull_model(i)
	var d: Vector2 = Voxel.dims(vox.sprite(m)) * V
	vox.lots.erase(LOT_SLOT)
	if not p.is_empty():
		Refit.coat(vox, LOT_SLOT, p, i)
	lot = {"n": n, "sale": int(c.n), "hull": i, "model": m, "slot": LOT_SLOT if not p.is_empty() else 0, "t": 0.0,
		"k": minf(LOT_K, minf(LOT_LEN / d.x, LOT_LEN * 0.92 / d.y))}
	if g.audio != null and t > 0.5:
		g.audio.play("hangar_door" if house == "drop" else "tick", Vector2.ZERO, -8.0)

func lot_p() -> Vector2:
	return C + (Vector2(0, -4) if house == "round" else PIT.get_center() + Vector2(0, 22))

## Start the bidding on lot n: you take your place by the stage.
func begin(n: int) -> bool:
	if not g.auctions.begin(house, n):
		return false
	show_lot(n)
	player.p = C + (PLACES[house][3] as Vector2)
	player.face = (C - player.p).angle()
	player.moving = false
	if buddy != null and buddy.has_method("place_near"):
		buddy.place_near()
	call_t = 0.0
	open_modal(AuctionUI.Bidding.new(g, self))
	return true

## Something happened in the bidding (auctions.gd step_bid()).
func react(what: String):
	call_t = 0.0
	match what:
		"bid":
			for i in range(2):
				paddles[rng.randi() % people.size()] = 1.2
			g.audio.play("tick", Vector2.ZERO, -4.0)
		"going":
			g.audio.play("clamp", Vector2.ZERO, -10.0)
		"sold", "unsold":
			g.audio.play("clamp", Vector2.ZERO, 0.0)
			flash = 1.0
			for i in range(people.size() / 5):
				paddles[rng.randi() % people.size()] = rng.randf_range(1.0, 2.2)

## A panel takes or gives back the view. share: how much of the right it covers.
func hold(on: bool, share := 0.0):
	if on and not held:
		walk_zoom = zoom_to
	elif not on and held:
		zoom_to = walk_zoom
	held = on
	side = share

func open_modal(m):
	super(m)
	m.closed.connect(func():
		if modal == null:
			hold(false))

# ------------------------------------------------------------------- step

func focus() -> Vector2:
	if not held:
		return super().lerp(lot_p(), 0.3)      # the ship stays in sight as you walk
	var vs := get_viewport_rect().size
	return lot_p() + Vector2(vs.x * side * 0.5 / zoom, 8.0 if side > 0.0 else 22.0)

func clamp_cam(hw: float, hh: float):
	if held:
		return
	super(hw, hh)
	# the whole room fits a wide screen; a little more wall, for the board
	if hw * 2.0 > W * T - 120.0:
		cam.x = W * T * 0.5
	cam.y = minf(cam.y, maxf(H * T - hh + (44.0 if g.touch else 14.0), hh - 100.0))

func _process(dt: float):
	if g == null:
		return
	if held:
		var vs := get_viewport_rect().size
		zoom_to = minf(vs.x * (1.0 - side) * (0.92 if side > 0.0 else 0.5) / 330.0, vs.y * (0.9 if side > 0.0 else 0.6) / (330.0 * sy))
	call_t += dt
	if not lot.is_empty():
		lot.t = float(lot.t) + dt
	spin += dt * (0.16 if held else 0.1)
	for k in paddles.keys():
		paddles[k] = float(paddles[k]) - dt
		if float(paddles[k]) <= 0.0:
			paddles.erase(k)
	super(dt)

func step_npcs(_dt: float):
	pass

func update_near():
	near = null
	if player.p.distance_to(OUT) < 40.0:
		near = {"kind": "lift", "p": OUT}
		return
	for q in DESKS[house]:
		if player.p.distance_to(C + q + Vector2(0, 14)) < 40.0:
			near = {"kind": "lots", "p": C + q}
			return
	for q in PLACES[house]:
		if player.p.distance_to(C + q) < 34.0:
			near = {"kind": "lots", "p": C + q}
			return

func interact():
	if near == null:
		return
	if str(near.kind) == "lift":
		leave()
	else:
		open_modal(AuctionUI.Lots.new(g, self))

func shop_here() -> Array:
	return []

func open_terminal() -> bool:
	return false

func lift_dests() -> Array:
	return []

func leave():
	if leaving:
		return
	var ex = g.get("exchange")
	if ex != null and ex.get("node") == self:
		opts.erase("title")
		leaving = ex.to_concourse({"zone": "", "arrive": false, "from_lift": false, "from_auction": true, "by": "door"})
		return
	super()

# ------------------------------------------------------------------- draw

## Someone the bidding calls by name, where they stand.
func _rivals(v):
	var b: Dictionary = g.auctions.bid
	var seats: Array = b.get("seats", [])
	for i in range(seats.size()):
		var s: Dictionary = seats[i]
		var p: Vector2 = C + (PLACES[house][i] as Vector2)
		var lead: bool = str(b.lead) == str(s.who)
		var face := (lot_p() - p).angle()
		var arms := "fold" if s.out else Folk.doing(Cast.person(str(s.who)), "talk", t) if lead else "hips" if i % 2 == 0 else ""
		Cast.draw(v, str(s.who), p, face, 0.0, p.y, arms, 0.0 if not s.out else 0.7)
		if lead:
			_paddle(v, p + Vector2(9, 0), 28.0 + 2.0 * sin(t * 5.0), p.y + 0.3, true)
	if str(b.get("lead", "")) == "you":
		_paddle(v, player.p + Vector2(9, 0), 28.0 + 2.0 * sin(t * 5.0), player.p.y + 0.3, true)

func _paddle(v, p: Vector2, z: float, order: float, hot: bool):
	v.put("vx_au_paddle_hot" if hot else "vx_au_paddle", p, 0.0, 1.35, Color(0, 0, 0, 1), z, order)

func _crowd(v):
	for n in people:
		if not visible_at(n.p, 30.0, float(n.z)):
			continue
		var who: Dictionary = n.who
		var up: bool = paddles.has(int(n.n))
		var arms: String = "wave0" if up else "clasp" if str(n.arms) == "clasp" else Folk.doing(who, str(n.arms), t)
		var look := Folk.glance(who, t) * 0.4
		Folk.draw(v, who, n.p, float(n.face), float(n.z), float(n.order), 0.0, false, arms, str(n.legs), look)
		if up:
			_paddle(v, n.p + Vector2(7, 0), float(n.z) + (27.0 if str(n.legs) == "sit" else 31.0), float(n.order) + 0.3, false)

func draw_room(v):
	super(v)
	_crowd(v)
	_rivals(v)
	# whoever calls the sale
	var caller := "point" if call_t < 1.4 else ("talk%d" % (int(t * 1.7) % 2) if not g.auctions.bid.is_empty() else "clasp")
	if house == "round":
		Folk.draw(v, Folk.make("blazer", 5), C + Vector2(0, -186), PI * 0.5, 19.0, C.y - 185.0, 0.0, false, caller)
	else:
		Folk.draw(v, Folk.make("vendor", 9), C + Vector2(0, -174), PI * 0.5, 18.0, C.y - 171.9, 0.0, false, caller)
	if lot.is_empty():
		return
	var up := 1.0 - minf(1.0, float(lot.t) / LAND)
	var z := 12.0 if house == "round" else 40.0 + 3.0 * sin(t * 0.9)
	v.put(lot.model, lot_p(), spin, float(lot.k), v.engines(tint(int(lot.slot)), v.ENGINES_IDLE), z + 260.0 * up * up, lot_p().y + 8.0)

func draw_space(ci: CanvasItem):
	ci.draw_rect(Rect2(-900, -900, W * T + 1800, H * T + 1800), Color("#07080d"))

func draw_frame(_ci: CanvasItem):
	pass

func draw_out(_v):
	pass

func draw_floor(_ci: CanvasItem):
	pass

## Over the floor: the carpet of The Round; space under the doors of The Drop,
## a planet going by, and the field that keeps the air in.
func draw_marks(ci: CanvasItem):
	if house == "round":
		ci.draw_circle(C, 338.0, Color("#1a2140"), true, -1.0, true)
		ci.draw_arc(C, 332.0, 0.0, TAU, 160, Color("#b58a3a"), 3.0, true)
		ci.draw_rect(Rect2(C + Vector2(-22, -236), Vector2(44, 100)), Color("#4a1420"))
		depth.draw_fixed(ci)
		return
	depth.draw_fixed(ci)
	var r := Rect2(PIT.position + C, PIT.size)
	ci.draw_rect(r.grow(2.0), Color("#060a16"))
	for s in stars:
		ci.draw_rect(Rect2(C + Vector2(s.x, s.y), Vector2.ONE * (0.6 + s.z * 1.1)), Color(0.8, 0.88, 1.0, s.z))
	# the planet, cut off at the door's edge
	var mid := C + Vector2(150, 210)
	for k in range(14):
		var rr := 190.0 - k * 4.0
		var pts := PackedVector2Array()
		for i in range(64):
			pts.append(mid + Vector2.from_angle(TAU * i / 64.0) * Vector2(rr, rr / sy))
		for cut in Geometry2D.intersect_polygons(pts, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])):
			ci.draw_colored_polygon(cut, Color(0.45, 0.8, 1.0) if k == 0 else Color(0.16, 0.36, 0.62).lerp(Color(0.05, 0.1, 0.24), k / 13.0))
	for y in range(1, 6):
		var yy := r.position.y + y * r.size.y / 6.0
		ci.draw_line(Vector2(r.position.x, yy), Vector2(r.end.x, yy), Color(0.4, 0.85, 1.0, 0.10), 1.0)

## The lot's shadow on the stage, and yours.
func _draw_shade():
	if house == "round" and not lot.is_empty():
		var up := 1.0 - minf(1.0, float(lot.t) / LAND)
		var d: Vector2 = Voxel.dims(vox.sprite(str(lot.model))) * V * float(lot.k)
		shade_layer.draw_set_transform(lot_p() + Vector2(8, 12), spin, Vector2(d.x, d.y) * 0.5 / 64.0)
		shade_layer.draw_texture_rect(pool_tex(), Rect2(-80, -80, 160, 160), false, Color(0, 0, 0, 0.75 * (1.0 - up)))
		shade_layer.draw_set_transform(Vector2.ZERO)
	depth.draw_live(shade_layer)

## The board over the stage, and the beams on the ship.
func draw_fx(ci: CanvasItem):
	var rough := house == "drop"
	var c := Color(0.8, 0.9, 1.0) if rough else Color(1.0, 0.9, 0.7)
	for s in [-1.0, 1.0]:
		var a := C + Vector2(s * (268.0 if rough else 300.0), -300.0 if rough else -420.0)
		var b := lot_p() + Vector2(s * 40.0, 10.0)
		ci.draw_polygon(PackedVector2Array([a + Vector2(-8, 0), a + Vector2(8, 0), b + Vector2(110, 0), b + Vector2(-110, 0)]),
			PackedColorArray([Color(c, 0.16), Color(c, 0.16), Color(c, 0.0), Color(c, 0.0)]))
	var sl := sale()
	if lot.is_empty() or int(lot.n) >= sl.lots.size():
		return
	var l: Dictionary = sl.lots[int(lot.n)]
	var bid: Dictionary = g.auctions.bid
	var live: bool = not bid.is_empty() and int(bid.n) == int(lot.n)
	wall(ci, C + Vector2(0, -235.0 if rough else -239.0), 22.0 if rough else 26.0)
	var bw := 204.0
	var hot := Color("#ff6a48") if rough else Color("#ffd25a")
	var ink := Color("#dfe8f0")
	ci.draw_string(font, Vector2(-bw / 2, -hw(72.0)), "LOT %d OF %d" % [int(lot.n) + 1, sl.lots.size()], HORIZONTAL_ALIGNMENT_LEFT, bw, 11, ink)
	var who := str(bid.lead) if live else str(l.to)
	ci.draw_string(font, Vector2(-bw / 2, -hw(72.0)), AuctionUI.who_name(who).to_upper() if who != "" else "", HORIZONTAL_ALIGNMENT_RIGHT, bw, 11, Color("#6fe0ff"))
	var nm: String = g.auctions.title(l, g.db).to_upper()
	var px := 18
	while px > 11 and font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > bw:
		px -= 1
	ci.draw_string(font, Vector2(-bw / 2, -hw(45.0)), nm, HORIZONTAL_ALIGNMENT_CENTER, bw, px, ink)
	var line: String = "SOLD" if str(l.to) not in ["", "none", "back"] else "NOT SOLD" if str(l.to) != "" else g.fmt(float(bid.price) if live else g.auctions.open_price(l)) + " CR"
	ci.draw_string(font, Vector2(-bw / 2, -hw(13.0)), line, HORIZONTAL_ALIGNMENT_CENTER, bw, 28, Color(hot, 0.7 + 0.3 * absf(sin(t * 6.0))) if live and call_t < 0.5 else hot)
	ci.draw_set_transform(Vector2.ZERO)
