extends "res://src/stations/oruun_quarter.gd"
## Inside the Fermata (galaxy/home_ship.gd): one great floor under her glass,
## which home_deck.gd builds as exchange.gd builds the Oruun quarter, in the
## same look. Along the gallery are homes of both peoples, the lampkeeper's
## stair, the seed room and the choir loft. Below them are the shared kitchen,
## the lamp in its pool, the nursery, and garden beds everywhere between.
##
## What the two stories change (g.fermata.lamp() and garden()) shows here too:
## the lamp burns, and every bed and trellis flowers pink or gold.
## Models: art/voxel/pipeline/home_ship_rooms.py (vx_fm_*).

const Talk := preload("res://src/stations/home_talk.gd")

const DECK := {"id": ID, "name": "THE GARDEN DECK", "lv": 1, "w": 48, "stairs": [12, 27, 42], "crowd": 38, "sub": "Garden · kitchen · choir loft", "isles": [], "bays": []}
const LIT := {"bg": "#0a0710", "amb": "#75648a", "lamp": "#ffdf9c", "lamp_k": 1.2, "pool": "#ffc45a44", "hall": "#8562bb"}
const ROOMS := {
	"kitchen": {"zone": -2, "name": "The Shared Table", "sub": "Oruun and Thessil dishes", "r": [12.0, 14.0, 8.0, 5.0], "entry": [16.0, 19.4]},
	"lampkeeper": {"zone": -4, "name": "Lampkeeper's Stair", "sub": "Osha, and the lamp's own tools", "r": [14.0, 0.0, 6.0, 4.0], "entry": [17.0, 4.6]},
	"seeds": {"zone": -9, "name": "The Seed Room", "sub": "Brindle's cuttings, one to anyone who asks", "r": [20.4, 0.0, 6.2, 4.0], "entry": [23.5, 4.6]},
	"listening": {"zone": -5, "name": "Choir Loft", "sub": "Practice at six, at noon, and when it's needed", "r": [34.0, 0.0, 7.0, 4.0], "entry": [37.5, 4.6]},
	"lamp": {"zone": -7, "name": "The Lamp", "sub": "The heart of the light under her arch", "r": [22.0, 14.0, 12.0, 11.0], "entry": [28.0, 24.4]},
	"nursery": {"zone": -3, "name": "The Nursery", "sub": "Seedlings, and beds that need looking after", "r": [36.0, 14.0, 8.0, 7.0], "entry": [40.0, 22.0]},
}

var lit := false
var bloom := "green"

func _init(r, floor_i: int):
	super(r, floor_i)
	if r.g != null and r.g.get("fermata") != null:
		lit = r.g.fermata.lamp()
		if r.g.fermata.garden() != "":
			bloom = r.g.fermata.garden()
	look = LIT if lit else LOOK
	places = ROOMS
	share = 0.48
	green = 0.8

func build():
	_gallery()
	_kitchen()
	_lamp()
	_nursery()
	_beds()

## A bed of what grows here. half: how much of it stands in your way, in tiles.
func bed(x: float, y: float, nm := ""):
	prop(nm if nm != "" else "vx_fm_bed_" + bloom + ["", "_v2", "_v3"][rng.randi() % 3], x, y, Vector2(112, 26))
	if bloom != "green":
		room.glow(at(x, y), 62.0, Color(1.0, 0.8, 0.35, 0.15) if bloom == "gold" else Color(1.0, 0.45, 0.75, 0.15))

func _gallery():
	var n := 0
	for x in [4.4, 10.4, 30.0, 44.5]:
		prop("vx_or_home" + ["", "_v2", "_v3"][n % 3], x, 1.9, Vector2(128, 66))
		var door: float = x + [-17.0, 15.0, 0.0][n % 3] / 16.0
		room.lamp(at(door, 4.0))
		prop("vx_th_pot" + ("_v2" if n % 2 == 0 else ""), x + 2.5, 3.6, Vector2(14, 10))
		n += 1
	for x in [7.4, 26.7, 33.2]:
		lantern(x, 4.0, x > 30.0)
	# the lampkeeper's stair
	var z := int(places.lampkeeper.zone)
	prop("vx_or_alcove", 17.0, 0.6, Vector2(136, 14))
	prop("vx_or_desk", 17.0, 2.7, Vector2(84, 20))
	keeper(z, "warden", "warden", 17.0, 1.75, PI * 0.5, places.lampkeeper.r)
	show(z, {"kind": "oruun", "key": "osha_lit" if lit else "osha"}, 17.0, 2.7, 17.0, 3.9)
	room.lamp(at(17.0, 3.4))
	sign_over("lampkeeper", 17.0, 0.6, room.DECK_Z + 46.0 * room.V)
	# the seed room
	z = int(places.seeds.zone)
	prop("vx_th_glasshouse", 23.5, 0.6, Vector2(100, 14))
	prop("vx_th_desk", 23.5, 2.7, Vector2(70, 20))
	keeper(z, "grower", "grower", 23.5, 1.75, PI * 0.5, places.seeds.r)
	room.keepers.back()["oruun"] = Thessil.in_role("grower", "grower")
	show(z, {"kind": "oruun", "key": "brindle" if bloom == "green" else "brindle_bloom"}, 23.5, 2.7, 23.5, 3.9)
	for p in [[20.9, 2.1, ""], [26.1, 1.9, "_v2"], [21.1, 3.5, "_v2"]]:
		prop("vx_th_pot" + str(p[2]), p[0], p[1], Vector2(14, 10))
	room.lamp(at(23.5, 3.4))
	room.glow(at(23.5, 1.6), 90.0, Color(0.6, 1.0, 0.45, 0.16))
	sign_over("seeds", 23.5, 0.6, room.DECK_Z + 42.0 * room.V)
	# the choir loft, on its terrace (shop_depth.gd LOUNGES)
	z = int(places.listening.zone)
	prop("vx_or_alcove", 37.5, 0.6, Vector2(136, 14))
	for i in range(4):
		var x: float = [35.3, 36.8, 38.3, 39.8][i]
		keeper(z, "singer" if i % 2 == 0 else "kin", ["pale", "orchid", "lilac", "dusk"][i], x, 1.5 + 0.25 * (i % 2), PI * 0.5, places.listening.r)
	show(z, {"kind": "oruun", "key": "choir"}, 37.5, 2.6, 37.5, 3.3)
	room.lamp(at(37.5, 2.8))
	room.glow(at(37.5, 2.2), 90.0, Color(0.7, 0.45, 1.0, 0.16))
	sign_over("listening", 37.5, 0.6, room.DECK_Z + 47.0 * room.V)
	for x in [15.2, 25.2, 35.6, 39.4]:
		room.add_spot("watch", at(x, 4.4), -PI * 0.5, 0)

## The lamp's heart in its pool, dark or burning.
func _lamp():
	var c := at(28.0, 19.3)
	room.add_static("vx_or_basin", c, room.HALL_SLOT, 0.0, room.floor_z(c), -7500.0)
	room.add_prop("vx_fm_lamp_on" if lit else "vx_fm_lamp", c, room.HALL_SLOT, 0.0, Vector2.ZERO, room.floor_z(c) + 3.0 * room.V, c.y + 6.0)
	room.depth.cast(f, "vx_fm_lamp", c, Vector2(48, 20), room.floor_z(c))
	block(23.2, 17.3, 32.8, 21.3)
	block(24.8, 16.3, 31.2, 22.3)
	block(26.3, 15.9, 29.7, 22.7)
	if lit:
		room.lamp(c + Vector2(0, room.T))
		room.lamp(c + Vector2(0, -room.T))
		room.glow(c, 260.0, Color(1.0, 0.8, 0.4, 0.4))
	room.glow(c, 210.0, Color(0.55, 0.3, 0.95, 0.14))
	show(int(places.lamp.zone), {"kind": "oruun", "key": "lamp_lit" if lit else "lamp"}, 28.0, 22.3, 28.0, 23.3)
	for x in [23.4, 24.9, 31.1, 32.6]:
		seat(x, 23.7, -PI * 0.5 + (0.4 if x < 28.0 else -0.4), 3)
	for x in [26.4, 29.6]:
		room.add_spot("watch", at(x, 23.6), -PI * 0.5, 3)
	for x in [23.6, 32.4]:
		prop("vx_fm_trellis_" + bloom, x, 14.9, Vector2(130, 16))
	floor_signs.append([str(places.lamp.name).to_upper(), at(28.0, 24.5)])

## East terrace: seedlings, and the beds nothing would grow in.
func _nursery():
	var z := int(places.nursery.zone)
	prop("vx_fm_trellis_" + bloom, 40.0, 14.9, Vector2(130, 16))
	for y in [17.2, 20.2]:
		bed(40.0, y, "vx_fm_sick" if bloom == "green" and y > 20.0 else "")
	keeper(z, "grower", "grower2", 37.0, 18.6, 0.3, places.nursery.r)
	room.keepers.back()["oruun"] = Thessil.in_role("grower", "grower2")
	for x in [36.4, 43.6]:
		prop("vx_th_pot" + ("_v2" if x > 40.0 else ""), x, 15.6, Vector2(14, 10))
	if bloom == "gold":
		prop("vx_fm_shoot", 40.0, 22.8, Vector2(30, 18))
		show(z, {"kind": "oruun", "key": "shoot"}, 40.0, 22.8, 40.0, 23.8)
		room.glow(at(40.0, 22.8), 70.0, Color(1.0, 0.85, 0.4, 0.3))
	else:
		table(40.0, 23.4, 3)
	room.lamp(at(40.0, 18.8))
	room.lamp(at(40.0, 22.2))
	for x in [38.0, 42.0]:
		room.add_spot("watch", at(x, 21.6), -PI * 0.5, 3)
	sign_over("nursery", 40.0, 14.9, 6.0 + 66.0 * room.V)

## The south side, along the stream, and by the lift.
func _beds():
	for x in range(int(STREAM[0]), int(STREAM[1])):
		for y in range(STREAM_ROW + 1, room.H):
			room.add_static("vx_or_moss" + ["", "_v3", "_v2", "_v2", "_v2"][Vary.cell_hash(x, y, 43) % 5], at(x + 0.5, y + 0.5), room.HALL_SLOT, 0.0, 0.0, -8500.0 + y)
	for x in [12.0, 20.6, 29.4, 38.2]:
		bed(x, 30.9)
		bed(x + 1.2, 32.9)
	for x in [16.3, 25.0, 33.8, 42.6]:
		table(x, 31.8, 3, INF, 0.95)
		lantern(x, 33.3, int(x) % 2 == 0)
	for y in [13.1, 27.0]:
		lantern(20.9, y)
		lantern(35.0, y)
	bed(3.0, 19.5)
	bed(3.0, 23.6)
	bed(4.2, 31.6)
	for x in [8.4, 9.6]:
		prop("vx_or_banner" + ("_v2" if x > 9.0 else ""), x, 9.6)

func use(d: Dictionary):
	if str(d.item.key) == "choir":
		rung = room.t
		room.g.audio.play("discover", Vector2.ZERO, -10.0)
	super(d)
