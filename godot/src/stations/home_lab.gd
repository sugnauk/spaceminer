extends RefCounted
## Your own drug lab, under the workshop of your home base (careers/own_lab.gd,
## g.ownlab). home_base.gd builds it as one more room, a long way south of the
## rest so that neither is ever seen from the other: a hatch in the workshop's
## floor and a ladder here lead from one to the other (dive()).
##
##   north wall    a corner for each line: the grow racks, the salt still, the
##                 rush press. One you haven't bought is under a sheet
##   the middle    the packing table, where you start batches (Book)
##   west wall     a pallet for each line: it fills as a batch gets on, and you
##                 take the finished one from there
##   south east    a stove, a card table and bunks for the hands
##
## The hands: one to a line. While it runs they go between the machines and the
## packing table; when it doesn't, or on a break, they sit by the stove.
## Models: art/voxel/pipeline/lab_rooms.py, heist_rooms.py, own_lab.py.

const Folk := preload("res://src/onfoot/folk.gd")
const CharPanels := preload("res://src/stations/char_panels.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Style := preload("res://src/ui/ui_style.gd")
const T := 24.0
const ID := -50                  # its room's id: no cell of the base's plan
const SIZE := Vector2i(22, 13)
const APART := 30                # tiles between it and the base's last row
const WALL_HI := 34.5
const DIVE_T := 0.9
const WALK := 46.0
const AISLE := 5.7               # the row they walk along, tiles
const PINK := Color(1.0, 0.38, 0.75)
const UV := Color(0.78, 0.36, 1.0)
const ICE := Color(0.5, 0.86, 1.0)
const LIME := Color(0.4, 1.0, 0.6)
const MELT := Color(1.0, 0.6, 0.2)
const WARM := Color(1.0, 0.75, 0.46)
const WHITE := Color(0.88, 0.95, 1.0)
const LADDER := Vector2(14.9, 0.2)
const TABLE := Vector2(10.2, 7.4)
const PACK := {"driftmoss": "moss", "starsalt": "salt", "burnrush": "tins"}
## Each line: the middle of its corner, its lamps [x, y, colour, strength,
## tiles], where its hand works [x, y], their seat, what they wear.
const BAYS := {
	"driftmoss": {"mid": 3.4, "lamps": [[1.8, 2.6, PINK, 1.0, 3.6], [4.8, 2.6, UV, 0.9, 3.6], [1.8, 5.4, UV, 0.8, 3.2], [4.8, 5.4, PINK, 0.8, 3.2]],
		"work": [[2.0, 2.7, -PI * 0.5], [4.8, 2.7, -PI * 0.5], [3.2, 2.7, -PI * 0.5]], "seat": [16.5, 10.5, 0.0], "wear": "overalls", "seed": 911},
	"starsalt": {"mid": 10.6, "lamps": [[8.4, 2.6, ICE, 0.9, 3.0], [11.0, 2.4, PINK, 0.7, 2.8], [12.4, 2.6, LIME, 0.6, 2.6], [10.4, 3.6, WHITE, 0.7, 3.6]],
		"work": [[8.4, 3.2, -PI * 0.5], [10.6, 2.6, -PI * 0.5], [12.8, 2.4, -PI * 0.5]], "seat": [18.7, 10.5, PI], "wear": "medic", "seed": 947},
	"burnrush": {"mid": 18.6, "lamps": [[17.6, 3.2, MELT, 1.1, 3.6], [20.4, 3.2, MELT, 0.9, 3.0]],
		"work": [[17.4, 3.4, -PI * 0.5], [20.2, 3.0, -PI * 0.5]], "seat": [17.6, 9.4, PI * 0.5], "wear": "dockhand", "seed": 983},
}
const PALLET := {"driftmoss": Vector2(1.5, 7.9), "starsalt": Vector2(1.5, 9.8), "burnrush": Vector2(1.5, 11.7)}

var room                         # home_base.gd
var g
var r: Dictionary = {}           # its room, {} until it is opened up
var hands: Array = []            # {k, who, p, face, walk, moving, to: [points], stay, i}
var gone := -1.0                 # 0 to 1: through the hatch
var to := Vector2.ZERO
var top := Vector2.ZERO          # the hatch in the workshop

func _init(base):
	room = base
	g = base.g

func at(x: float, y: float) -> Vector2:
	return room.at(r, x, y)

func below() -> bool:
	return not r.is_empty() and rect().grow(T * 2.0).has_point(room.player.p)

func rect() -> Rect2:
	return Rect2(Vector2(r.rect.position) * T, Vector2(r.rect.size) * T)

# -------------------------------------------------------------------- build

## The hatch, in the workshop: from when the black market opens.
func hatch(ws: Dictionary):
	if not g.ownlab.open():
		return
	top = room.at(ws, 16.4, 6.4)
	room.add_prop("vx_ol_hatch_open" if g.ownlab.built() else "vx_ol_hatch", top, int(ws.slot), 0.0, Vector2.ZERO, 0.0, top.y - 14.0 if g.ownlab.built() else top.y - 40.0)
	room.add_station("lab_hatch", top + Vector2(0, 4), ws, "Down to your lab" if g.ownlab.built() else "Loose floor plate: there is room under here")

func build():
	if not g.ownlab.built() or top == Vector2.ZERO:
		return
	var low := 0
	for q in room.tiles:
		low = maxi(low, q.y)
	var c := {"id": ID, "key": "lab", "x": 0, "y": 0}
	r = {"id": ID, "key": "lab", "c": c, "idx": -1, "slot": room.slot_of("workshop"), "statics": [], "rect": Rect2i(Vector2i(0, low + APART), SIZE), "name": "Your lab"}
	room.rooms.append(r)
	room.room_by_id[ID] = r
	room.carve(r.rect, ID)
	var was: int = room.props.size()
	_shell()
	for k in g.ownlab.ORDER:
		_bay(k)
		if g.ownlab.has(k):
			_hand(k)
	_middle()
	room.depth.layer = ID
	for i in range(was, room.props.size()):
		var pr: Array = room.props[i]
		if not str(pr[0]).begins_with("vx_lab_beam") and not str(pr[0]).begins_with("vx_lab_face"):
			room.depth.cast(pr[0], pr[1], pr[2], float(pr[6]), float(pr[4]))

func _put(nm: String, x: float, y: float, box := Vector2.ZERO, ang := 0.0, lift := 0.0, order = null):
	room.add_prop(nm, at(x, y), int(r.slot), ang, box, lift, order)

## A model cut in n strips, w tiles across in all.
func _strip(nm: String, n: int, x: float, y: float, w: float, box: Vector2):
	for i in range(n):
		var p := at(x + (i - (n - 1) * 0.5) * w / n, y)
		room.add_prop("%s_%d" % [nm, i], p, int(r.slot), 0.0, Vector2.ZERO, 0.0, p.y + box.y * 0.5 - 3.0)
	room.solids.append(Rect2(at(x, y) - box * 0.5, box))

## Floors and walls, as drug_lab.gd's: long panels under one coloured edge.
func _shell():
	for y in range(SIZE.y):
		for x in range(SIZE.x):
			var nm := "vx_lab_boards" if x >= 15 and y >= 8 else "vx_lab_floor_works_%d" % ((x + y) % 2)
			r.statics.append([nm, at(x + 0.5, y + 0.5), 0.0, int(r.slot), -1.5, -10000.0 + y])
	for x in range(SIZE.x):
		_put("vx_lab_face_works_%d" % (x % 3), x + 0.5, -0.5, Vector2.ZERO, 0.0, 0.0, at(0, -0.1).y)
	for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		var along := SIZE.x if d.x == 0 else SIZE.y
		var i := 0
		while i < along:
			var w := 4 if along - i >= 4 else 2 if along - i >= 2 else 1
			var m := i + w * 0.5
			var q := Vector2(m, -0.5 if d.y < 0 else SIZE.y + 0.5) if d.x == 0 else Vector2(-0.5 if d.x < 0 else SIZE.x + 0.5, m)
			var p := at(q.x, q.y) - Vector2(d) * 7.5
			room.add_prop("vx_lab_beam_works_" + ("h%d" % w if d.x == 0 else "v%d" % w), p, int(r.slot), 0.0, Vector2.ZERO, WALL_HI - 9.0 if d.y < 0 else 0.0, p.y + (4.6 if d.x == 0 else w * T * 0.5 + 0.1))
			i += w
	for x in [-1, 1]:
		for y in [-1, 1]:
			var p := at(-0.5 if x < 0 else SIZE.x + 0.5, -0.5 if y < 0 else SIZE.y + 0.5) - Vector2(x, y) * 7.5
			room.add_prop("vx_lab_beam_works_c" + ("" if y < 0 else "_low"), p, int(r.slot), 0.0, Vector2.ZERO, 0.0, p.y + 4.6)

func _bay(k: String):
	if not g.ownlab.has(k):
		_put("vx_rf_tarp", float(BAYS[k].mid), 2.0, Vector2(88, 54))
		return
	match k:
		"driftmoss":
			for y in [1.3, 4.3]:
				_strip("vx_lab_rack", 2, 3.3, y, 5.75, Vector2(132, 26))
			_put("vx_lab_feed", 6.8, 0.9, Vector2(20, 16))
		"starsalt":
			_put("vx_lab_tank", 8.4, 1.6, Vector2(38, 34))
			_strip("vx_lab_still", 2, 11.0, 1.2, 4.4, Vector2(98, 28))
			_put("vx_lab_coil", 13.6, 1.1, Vector2(26, 24))
		"burnrush":
			_put("vx_lab_press", 17.4, 1.6, Vector2(78, 48))
			_put("vx_lab_filler", 20.4, 1.6, Vector2(40, 32))
			_put("vx_lab_heap", 20.4, 4.6, Vector2(62, 40))

func _middle():
	_put("vx_ol_ladder", LADDER.x, LADDER.y, Vector2(26, 8))
	_put("vx_lab_weigh", TABLE.x, TABLE.y, Vector2(146, 28))
	room.add_station("lab_book", at(TABLE.x, TABLE.y + 1.2), r, "Lab book: start a batch")
	room.add_station("lab_up", at(LADDER.x, LADDER.y + 1.2), r, "Up to the workshop")
	for k in g.ownlab.ORDER:
		if g.ownlab.has(k):
			room.solids.append(Rect2(at(PALLET[k].x, PALLET[k].y) - Vector2(26, 18), Vector2(52, 36)))
			room.add_station("lab_pallet", at(PALLET[k].x + 1.5, PALLET[k].y), r, "", g.ownlab.ORDER.find(k))
	_put("vx_sto_sacks", 6.4, 11.9, Vector2(44, 28))
	_put("vx_sto_drums", 8.9, 11.9, Vector2(44, 28))
	_put("vx_dw_stove", 20.9, 9.0, Vector2(26, 22))
	_put("vx_pt_table", 17.6, 10.5, Vector2(18, 16))
	for k in BAYS:
		_put("vx_pt_stool", float(BAYS[k].seat[0]), float(BAYS[k].seat[1]))
	_put("vx_dw_bunks", 20.4, 11.9, Vector2(60, 26))

func _hand(k: String):
	var b: Dictionary = BAYS[k]
	var p := at(b.work[0][0], b.work[0][1]) if g.ownlab.running(k) else at(b.seat[0], b.seat[1])
	hands.append({"k": k, "who": Folk.make(str(b.wear), int(b.seed)), "p": p, "face": -PI * 0.5 if g.ownlab.running(k) else float(b.seat[2]), "walk": 0.0, "moving": false, "to": [], "stay": 5.0 + hands.size() * 2.0, "i": 0, "sit": not g.ownlab.running(k)})

## The light on the room, for home_base.gd relight().
func light(lm):
	for k in BAYS:
		if g.ownlab.has(k):
			for q in BAYS[k].lamps:
				lm.pool(at(q[0], q[1]), T * float(q[4]), q[2], float(q[3]) * (1.0 if g.ownlab.running(k) else 0.45))
		else:
			lm.pool(at(BAYS[k].mid, 3.4), T * 3.4, WARM, 0.35)
	for q in [[10.2, 6.8, WHITE, 1.0, 4.8], [7.4, 9.8, WHITE, 0.6, 5.0], [2.4, 9.8, WARM, 0.8, 4.0], [18.0, 10.4, WARM, 1.15, 4.6], [14.9, 1.6, WARM, 0.9, 2.6], [12.8, 10.6, WARM, 0.5, 4.4], [20.4, 9.6, MELT, 0.6, 2.4]]:
		lm.pool(at(q[0], q[1]), T * float(q[4]), q[2], float(q[3]))

# ------------------------------------------------------------ up and down

func dive(down: bool):
	to = at(LADDER.x, LADDER.y + 1.7) if down else top + Vector2(0, 26)
	gone = 0.0
	g.audio.play("tick", Vector2.ZERO)

func busy() -> bool:
	return gone >= 0.0

func dark() -> float:
	return clampf(1.4 - absf(gone - 0.5) * 2.8, 0.0, 1.0) if gone >= 0.0 else 0.0

# --------------------------------------------------------------------- step

func step(dt: float):
	if gone >= 0.0:
		var was := gone
		gone += dt / DIVE_T
		if was < 0.5 and gone >= 0.5:
			room.player.p = to
			room.player.face = PI * 0.5
			room.cam = to
		if gone >= 1.0:
			gone = -1.0
	if r.is_empty() or not below():
		return
	for h in hands:
		_step(h, minf(dt, 0.1))

func _step(h: Dictionary, dt: float):
	h.moving = false
	if not (h.to as Array).is_empty():
		var d: Vector2 = h.to[0] - h.p
		if d.length() < 2.0:
			h.to.pop_front()
			return
		h.sit = false
		h.moving = true
		h.face = lerp_angle(float(h.face), d.angle(), minf(1.0, dt * 10.0))
		h.p += d.limit_length(WALK * dt)
		h.walk = float(h.walk) + WALK * dt
		return
	h.stay = float(h.stay) - dt
	var b: Dictionary = BAYS[h.k]
	var runs: bool = g.ownlab.running(h.k)
	h.face = lerp_angle(float(h.face), float(b.seat[2]) if h.sit else -PI * 0.5, minf(1.0, dt * 8.0))
	if float(h.stay) > 0.0 and not (h.sit and runs and float(h.stay) > 20.0):
		return
	h.i = int(h.i) + 1
	h.stay = 7.0 + Folk.dice(h.who, int(h.i)) * 8.0
	if not runs or int(h.i) % 9 == 8:                 # nothing on, or a break
		if (h.p as Vector2).distance_to(at(b.seat[0], b.seat[1])) > 4.0:
			_go(h, Vector2(b.seat[0], b.seat[1]))
		h.sit = true
	elif int(h.i) % 3 == 2:                           # to the packing table with it
		_go(h, Vector2(TABLE.x - 2.2 + 2.2 * g.ownlab.ORDER.find(h.k), TABLE.y + 1.0))
	else:
		var w: Array = b.work[int(h.i) % (b.work as Array).size()]
		_go(h, Vector2(w[0], w[1]))

## Round the furniture by the one open row across the room and the open
## columns down from it.
func _go(h: Dictionary, q: Vector2):
	var p: Vector2 = (h.p - at(0, 0)) / T
	var way: Array = []
	for e in [p, q]:
		var side := []
		var x := float(e.x)
		if e.y < AISLE:                                # out of a corner by its open side
			x = 7.0 if e.x < 7.0 else 14.6 if e.x < 14.9 else 15.6
		elif e.x > 14.0:
			x = 15.0
		elif e.y > TABLE.y:
			x = 13.6
		side = [Vector2(x, e.y), Vector2(x, AISLE)]
		if e == q:
			side.reverse()
		way.append_array(side)
	way.append(q)
	h.to = way.map(func(c): return at(c.x, c.y))

# --------------------------------------------------------------------- draw

func draw(v):
	if r.is_empty() or not room.visible_at(rect().get_center(), 460.0):
		return
	for k in g.ownlab.ORDER:
		if not g.ownlab.has(k):
			continue
		var p := at(PALLET[k].x, PALLET[k].y)
		var n := 0
		if g.ownlab.on(k) > 0:
			n = clampi(ceili(3.0 * (1.0 - g.ownlab.left(k) / g.ownlab.BATCH_T) * g.ownlab.on(k) / float(g.ownlab.LINES[k].cap)), 0, 3)
		v.put("vx_hr_pallet" if n == 0 else "vx_hr_%s_%d" % [PACK[k], n], p, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, p.y)
		if g.ownlab.ready(k):
			v.add_light(p + Vector2(10, 0), 30.0, 80.0, LIME, 0.6 + 0.2 * sin(room.t * 3.0))
		if g.ownlab.running(k):
			for q in BAYS[k].lamps.slice(0, 2):
				v.add_light(at(q[0], q[1]), 44.0, 90.0, q[2], 0.55 + (0.12 * sin(room.t * 5.0 + q[0]) if k != "driftmoss" else 0.0))
	for h in hands:
		var o: float = (h.p as Vector2).y + 0.1
		if h.sit and (h.to as Array).is_empty():
			Folk.draw(v, h.who, h.p, float(h.face), 5.0, o + 2.0, 0.0, false, Folk.doing(h.who, "sit", room.t), "sit", Folk.glance(h.who, room.t))
		elif h.moving:
			Folk.draw(v, h.who, h.p, float(h.face), 0.0, o, float(h.walk), true)
		else:
			Folk.draw(v, h.who, h.p, float(h.face), 0.0, o, 0.0, false, "work%d" % (int(room.t * 2.0 + float(h.p.x)) % 2))

# --------------------------------------------------------------- what it says

func label(s: Dictionary) -> String:
	var k: String = g.ownlab.ORDER[int(s.i)]
	var what := str(g.contraband.GOODS[k].name)
	if g.ownlab.ready(k):
		return "Store %d %s in your cargo bay" % [g.ownlab.on(k), what]
	return "%s: %s to go" % [what, clock(g.ownlab.left(k))] if g.ownlab.running(k) else "%s: nothing on" % what

static func clock(s: float) -> String:
	return "%d min" % ceili(s / 60.0) if s > 60.0 else "%d s" % ceili(s)

func use(s: Dictionary):
	match str(s.kind):
		"lab_hatch":
			if g.ownlab.built():
				dive(true)
			else:
				room.open_modal(Book.new(g, room))
		"lab_up":
			dive(false)
		"lab_book":
			room.open_modal(Book.new(g, room))
		"lab_pallet":
			var k: String = g.ownlab.ORDER[int(s.i)]
			if not g.ownlab.ready(k):
				g.notify(label(s), Style.DIM)
				return
			take(g, k)

static func take(g, k: String):
	var n: int = g.ownlab.collect(k)
	if n <= 0:
		g.notify("Your cargo bay is full", Style.BAD)
		return
	g.audio.play("collect", Vector2.ZERO)
	g.notify("%d %s in your cargo bay" % [n, str(g.contraband.GOODS[k].name)], g.ownlab.COL)

## The lab book: what each line is doing, what it needs, and the ones to buy.
class Book extends CharPanels.Base:
	const Lab := preload("res://src/stations/home_lab.gd")
	const PIC := {"lie": "up", "yaw": 0.6, "pitch": 0.38, "room": 0.9, "fit": true, "clip": true}

	func accent() -> Color:
		return g.ownlab.COL

	func icon_name() -> String:
		return "leaf"

	func leave_text() -> String:
		return "Close the book"

	func rebuild():
		var ol = g.ownlab
		clear()
		heading("YOUR LAB", "Nobody takes a cut, and nobody knows it is here." if ol.built() else "There is a dry cellar under the workshop. Nobody would look for it.")
		var pics = list_stage()
		pics.begin()
		for k in ol.ORDER:
			if k != ol.ORDER[0] and not ol.built():
				continue
			_line(ol, k, pics)
		pics.finish()

	func _line(ol, k: String, pics):
		var l: Dictionary = ol.LINES[k]
		var good := str(g.contraband.GOODS[k].name)
		var pic := Control.new()
		pic.custom_minimum_size = Vector2(78, 64)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var needs: Array = []
		for m in l.needs:
			needs.append("%d %s (you have %d)" % [int(l.needs[m]), str(g.merchant.goods_name(m)).to_lower(), ol.stock(m)])
		words.add_child(g.ui.lbl("%s: %s" % [l.name, good], 8, Color.WHITE))
		if ol.has(k):
			words.add_child(para("Each unit takes %s" % " and ".join(needs), g.ui.C_TEXT))
			words.add_child(para(_state(ol, k), accent() if ol.on(k) > 0 else g.ui.C_DIM))
		else:
			words.add_child(para("%s Comes with %s." % [l.desc, l.who], g.ui.C_TEXT))
			words.add_child(para("Makes up to %d units in %s" % [int(l.cap), Lab.clock(ol.BATCH_T)], g.ui.C_DIM))
		row([pic, words])
		pics.show_item(k, pic, "vx_hr_%s_2" % Lab.PACK[k], PIC)
		if not ol.has(k):
			var why: String = ol.buy_lock(k)
			action("%s: ₢%s" % ["Open up the cellar" if k == ol.ORDER[0] else "Set up the " + str(l.name).to_lower(), g.fmt(float(l.cost))], func():
				if ol.buy(k):
					g.audio.play("collect", Vector2.ZERO)
					room.lab_grown(), why != "", why)
		elif ol.ready(k):
			action("Store %d %s" % [ol.on(k), good], func():
				Lab.take(g, k)
				rebuild())
		elif not ol.running(k):
			var no: String = ol.start_lock(k)
			action("Start %d %s" % [ol.can_make(k), good] if no == "" else "%s: %s" % [good, no], func():
				if ol.start(k) > 0:
					g.audio.play("contract", Vector2.ZERO)
					room.relight(room.mood)
					rebuild(), no != "", no)

	func _state(ol, k: String) -> String:
		if ol.running(k):
			return "%d units on, %s to go" % [ol.on(k), Lab.clock(ol.left(k))]
		return "%d units ready on the pallet" % ol.on(k) if ol.ready(k) else "Nothing on. Up to %d units a batch" % int(ol.LINES[k].cap)
