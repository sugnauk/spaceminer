extends RefCounted
## The Contract Hub (exchange.gd shop "contracts"): where crews pick up work.
## A back wall of live screens, a hologram of the job turning in the middle of
## the floor, and the people who live off it: a fixer, crews planning, bounty
## hunters in full armour. Models: art/voxel/pipeline/contract_hub.py.
##
## Three looks, one per kind of station (LOOKS): a war room round a hologram
## table, a fixer's den, a bounty hunters' ready room. back_room() puts the
## same sort of company in the Back Room.
## The people here are its own (they are not station_crowd.gd's), drawn by
## folk.gd or, in armour, from the armour sets (suits.gd).

const Routines := preload("res://src/stations/routines.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Personal := preload("res://src/onfoot/personal.gd")
const Suits := preload("res://src/onfoot/suits.gd")

const V := 1.5
const TABLE_BED := 9.0          # contract_hub.py: the table's lens
const HOLO_TIME := 9.0          # how long each hologram stays up
const LOOKS := {"concord": "war", "colony": "war", "free_port": "den", "syndicate": "den", "clans": "ready", "swarm": "ready", "none": "ready"}
## Vharr stations are full of Vharr plate.
const HIVE := {"kestrel": "talon", "ram": "carapace", "oni": "dread", "stag": "talon"}
const JOBS := ["world", "mark", "ship", "base"]
const CYAN := Color(0.3, 0.9, 1.0)
const PINK := Color(1.0, 0.3, 0.65)
const RED := Color(1.0, 0.28, 0.2)
const AMBER := Color(1.0, 0.7, 0.3)

var room
var people: Array = []          # {p, face, look, act, who} or {.., set, slot, guns}
var holos: Array = []           # {p, models, h, scale}
var lights: Array = []          # [p, height, reach, colour, strength]

func _init(r):
	room = r

func build(z: int, items: Array):
	var look := str(LOOKS.get(str(room.region), "war"))
	var fz: float = room.shop_z(z)
	var slot: int = room.ZONE_SLOT + int(room.Items.ZONES[z].sector)
	var r: Rect2 = room.shop_rect(z)
	# with more room, what stands on the floor moves out from the wall together
	var out := Vector2(room.shop_size(z) - Vector2i(room.SHOP_W, room.SHOP_D)) * 0.5
	var at := func(lx: float, ly: float) -> Vector2: return r.position + Vector2(lx + out.x, ly if ly < 2.0 else ly + out.y) * room.T
	var prop := func(nm: String, lx: float, ly: float, solid: Vector2):
		var p: Vector2 = at.call(lx, ly)
		room.add_prop("vx_ch_" + nm, p, slot, 0.0, solid, fz, p.y)
	prop.call("wall_" + str({"den": "den", "ready": "wanted"}.get(look, "map")), 4.0, 0.3, Vector2(180, 14))
	match look:
		"den":
			_fixer(z, at.call(4.0, 0.98), "coat", fz)
			_board(z, items, at.call(4.0, 1.95), "vx_ch_desk", Vector2(74, 20), Vector2(0, 26))
			prop.call("servers", 0.95, 1.05, Vector2(18, 12))
			prop.call("servers", 7.05, 1.05, Vector2(18, 12))
			prop.call("stand", 1.5, 3.05, Vector2(20, 16))
			prop.call("stand", 6.5, 3.05, Vector2(20, 16))
			suit("bastion", at.call(1.95, 1.3), 1.4, 1, ["lmg"])
			suit("oni", at.call(6.05, 1.3), 1.8, 0, ["rifle"])
			suit("stag", at.call(0.75, 3.1), 0.1, 3, ["dmr"])
			folk("racer", at.call(2.3, 2.95), PI, "talk", 5)
			folk("poncho", at.call(5.75, 3.0), 0.0, "talk", 9)
			folk("pilot", at.call(7.25, 2.95), PI, "lean", 12)
			for q in [[1.5, 3.0, PINK], [6.5, 3.0, PINK], [4.0, 2.4, CYAN], [4.0, 0.8, PINK]]:
				_shine(at.call(q[0], q[1]), q[2], 100.0)
		"ready":
			_fixer(z, at.call(6.55, 2.35), "officer", fz)
			_board(z, items, at.call(6.5, 1.6), "vx_ch_desk_low", Vector2(38, 18), Vector2(-24, 22))
			prop.call("guns", 0.95, 1.0, Vector2(36, 14))
			prop.call("bench", 3.5, 2.2, Vector2(60, 20))
			prop.call("bike", 1.85, 3.45, Vector2(60, 18))
			folk("engineer", at.call(3.0, 1.55), PI * 0.5, "work", 3)
			suit("kestrel", at.call(4.4, 1.55), PI * 0.55, 1, ["dmr"])
			suit("ram", at.call(2.2, 1.35), 0.4, 6, ["shotgun"])
			suit("oni", at.call(4.95, 2.7), PI * 0.9, 0, ["rifle"])
			suit("stag", at.call(3.4, 3.35), PI * 0.8, 3, ["energy"])
			folk("bomber", at.call(5.4, 3.5), -PI * 0.6, "watch", 8)
			for q in [[2.0, 1.0, RED], [5.2, 1.0, AMBER], [3.5, 2.6, AMBER], [1.8, 3.6, CYAN]]:
				_shine(at.call(q[0], q[1]), q[2], 100.0)
		_:
			_fixer(z, at.call(4.0, 1.18), "coat", fz)
			var c: Vector2 = at.call(4.0, 2.72)
			_board(z, items, c, "vx_ch_table", Vector2(58, 46), Vector2(0, 38))
			holos.append({"p": c, "h": TABLE_BED})
			prop.call("desk_low", 1.15, 0.95, Vector2(38, 16))
			prop.call("guns", 6.95, 0.95, Vector2(36, 14))
			prop.call("stand", 7.1, 3.0, Vector2(20, 16))
			folk("clerk", at.call(1.15, 1.6), -PI * 0.5, "work", 4)
			suit("vector", at.call(2.45, 2.35), 0.25, 1, ["rifle"])
			folk("engineer", at.call(2.65, 3.35), -0.6, "browse", 6)
			folk("racer", at.call(5.5, 2.2), PI - 0.25, "talk", 5)
			suit("ram", at.call(5.45, 3.25), PI + 0.45, 6, ["shotgun"])
			suit("oni", at.call(7.35, 2.35), PI * 0.6, 0, ["dmr"])
			for q in [[4.0, 2.7, CYAN], [1.2, 1.3, CYAN], [6.6, 1.2, AMBER]]:
				_shine(at.call(q[0], q[1]), q[2], 110.0)

## The Back Room (its counter, table and shelves are showroom.gd's): deals at
## the tall tables, and muscle by the wall.
func back_room(z: int):
	var r: Rect2 = room.shop_rect(z)
	# with more room, what stands on the floor moves out from the wall together
	var out := Vector2(room.shop_size(z) - Vector2i(room.SHOP_W, room.SHOP_D)) * 0.5
	var at := func(lx: float, ly: float) -> Vector2: return r.position + Vector2(lx + out.x, ly if ly < 2.0 else ly + out.y) * room.T
	for lx in [1.45, 6.55]:
		var p: Vector2 = at.call(lx, 2.75)
		room.add_prop("vx_ch_stand", p, room.ZONE_SLOT + int(room.Items.ZONES[z].sector), 0.0, Vector2(20, 16), room.shop_z(z), p.y)
		_shine(p, PINK, 90.0)
	folk("coat", at.call(0.65, 2.8), 0.0, "talk", 21)
	suit("shade", at.call(2.3, 2.7), PI, 0, ["smg"])
	suit("scav", at.call(5.7, 2.7), 0.2, 6, ["rifle"])
	folk("hoodie", at.call(7.35, 2.8), PI, "talk", 23)

## Whoever hands out the work: a keeper like any shop's, dressed for it.
func _fixer(z: int, p: Vector2, job: String, fz: float):
	room.keepers.append({"p": p, "zone": z, "fl": room.zone_floor(z), "room": room.shop_rect(z).grow(-2.0), "face": PI * 0.5, "state": "idle", "st": 0.0, "inside": false, "z": fz,
		"folk": Folk.make(job, 11 + int(p.x), 9)})
	room.solids.append(Rect2(p - Vector2(8, 5), Vector2(16, 10)))

## The contract board itself; you stand `by` from its middle.
func _board(z: int, items: Array, p: Vector2, model: String, solid: Vector2, by: Vector2):
	for it in items:
		var d: Dictionary = room.add_display(p, it, z, "desk", 0.0, 0.0, false, solid)
		d.ap = p + by
		d["model"] = model
		room.add_spot("browse", p + by + Vector2(16, 6), -PI * 0.5 - 0.4, 0, p.x + by.x + 16)

func _shine(p: Vector2, c: Color, reach: float):
	room.glow(p, reach, Color(c.r, c.g, c.b, 0.13))
	lights.append([p, 34.0, reach, c, 0.55])

func folk(job: String, p: Vector2, face: float, act: String, seed_: int):
	people.append({"p": p, "face": face, "act": act, "who": Folk.make(job, seed_)})
	room.solids.append(Rect2(p - Vector2(6, 4), Vector2(12, 8)))

## Someone in armour. paint: the shop sector whose colour their plate is in.
func suit(set_: String, p: Vector2, face: float, paint: int, guns: Array):
	if str(room.region) == "swarm":
		set_ = HIVE.get(set_, set_)
	people.append({"p": p, "face": face, "set": set_, "slot": room.ZONE_SLOT + paint, "guns": guns.map(func(k): return {"key": k}), "seed": int(p.x) % 97})
	room.solids.append(Rect2(p - Vector2(7, 4), Vector2(14, 8)))

# ---------------------------------------------------------------- drawing

func draw(v):
	var t: float = room.t
	for n in people:
		var p: Vector2 = n.p
		var lift: float = room.floor_z(p)
		if not room.visible_at(p, 40.0, lift) or n.has("zone") and _shut(int(n.zone)):
			continue
		var you: Vector2 = room.player.p
		var near := p.distance_to(you) < 46.0
		if n.has("who"):
			Folk.draw(v, n.who, p, n.face, lift, p.y + 0.1, 0.0, false, Folk.doing(n.who, n.act, t), "", Folk.toward(p, n.face, you) if near else Folk.glance(n.who, t))
		else:
			_draw_suit(v, n, lift, Folk.toward(p, n.face, you) if near else 0.5 * sin(t * 0.37 + n.seed) * sin(t * 0.23 + n.seed * 2.0))
	for h in holos:
		var lift: float = room.floor_z(h.p)
		if room.visible_at(h.p, 80.0, lift):
			var k := int(t / HOLO_TIME)
			var u := fmod(t, HOLO_TIME)
			var pop := smoothstep(0.0, 0.5, u) * smoothstep(0.0, 0.4, HOLO_TIME - u)
			v.put("vx_ch_holo_" + JOBS[k % JOBS.size()], h.p, t * 0.45, maxf(0.05, pop), Color(0, 0, 0.12 * absf(sin(t * 7.0)), 1), lift + (float(h.h) + 2.0) * V + sin(t * 1.4), h.p.y + 0.3)
	for l in lights:
		if room.visible_at(l[0], 60.0):
			v.add_light(l[0], room.floor_z(l[0]) + float(l[1]), l[2], l[3], float(l[4]) * (0.94 + 0.06 * sin(t * 9.0 + l[0].x)))

## Nobody works on in a shop that is shut for the night.
func _shut(z: int) -> bool:
	return room.day != null and room.day.has_method("hour") and Routines.duty(str(room.Items.ZONES[z].id), room.day.hour()) == -1

func _draw_suit(v, n: Dictionary, lift: float, turn: float):
	var p: Vector2 = n.p
	var face: float = n.face
	var tn := Color(float(n.slot) / 255.0, 0, 0, 1)
	var o := p.y + 0.1
	var up := lift + 0.3 * sin(room.t * 1.8 + n.seed)
	v.begin_group()
	v.put("vx_chr_body_idle", p, face, 1.0, tn, lift, o)
	v.put("vx_chr_legs_%s_idle" % n.set, p, face, 1.0, tn, lift, o + 0.0005)
	Suits.put_torso(v, n.set, p, face, tn, up, o + 0.001)
	Personal.put_arms(v, n.set, "idle", p, face, tn, up, o + 0.0012)
	Personal.Carry.put_guns(v, p, face, up, o, n.guns, -1, n.set)
	v.put("vx_chr_helmet_" + n.set, p, face + turn, 1.0, tn, up, o + 0.003)
	v.end_group()
