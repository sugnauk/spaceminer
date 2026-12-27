extends RefCounted
## Everyday things you use yourself, in stations and in the streets
## (scene.everyday): a can out of a vending machine, a bite at a food stall or
## cart, and a seat on any bench or chair. They are the props and the crowd's
## seats that stand there anyway: scan() finds them by model, seats in a station
## are its "sit" spots (exchange.gd add_spot()).
##
## A machine and a stall sell one thing each, always the same one there: a dish
## of personal.gd FOODS at its own price, taken on the spot. You hold it for
## HAVE s, and can walk or sit down with it. Moving gets you up from a seat.
##
## Models in your hands: art/voxel/pipeline/actions.py vx_act_<can|cup|snack>.

const Items := preload("res://src/stations/shop_items.gd")

const DRINKS := ["fizz", "fizz", "coffee", "tea"]        # what machines hold, besides the region's own
const VENDING := ["vx_int_vending", "vx_hh_feeder"]
## Stalls that cook or pour: model -> what they sell ([] the region's dishes).
const STALLS := {"vx_city_foodcart": [], "vx_hh_cart": [], "vx_hh_stall": [], "vx_cd_stall": ["noodles"], "vx_cd_stall_v2": ["skewers"],
	"vx_ls_ember": ["ribs"], "vx_ls_foundry": ["furnace_sausage"], "vx_ls_concord_prime": ["reef_fish"], "vx_ls_outlaw_port": ["sour"]}
## Seats in the streets: model -> [where on it (world units), how high, and
## which way you face if not south].
const SEATS := {
	"vx_city_bench": [[Vector2(-10, 4), Vector2(10, 4)], 3.0],
	"vx_cd_seats": [[Vector2(-33, 8), Vector2(-16.5, 8), Vector2(0, 8), Vector2(16.5, 8), Vector2(33, 8)], 4.0],
	"vx_decor_bench": [[Vector2(-10.5, 3), Vector2(10.5, 3)], 0.0],
	"vx_int_bench": [[Vector2(-4.5, 1.5), Vector2(4.5, 1.5)], 0.0],
	"vx_cd_stall": [[Vector2(-22.5, 18), Vector2(-7.5, 18), Vector2(7.5, 18), Vector2(22.5, 18)], 3.0, -PI * 0.5]}
const CUPS := ["coffee", "tea", "orbit_tea", "boiler_tea", "gilded_mocha"]      # out of a cup, not a can
const NEAR := 20.0
const SIT_NEAR := 30.0
const DROP_T := 1.3              # s before the can is in your hand
const HAVE := 13.0               # s you have it for
const BEAT := 3.4                # s from one sip or bite to the next
const SIP := 1.2                 # and how long it takes

var g
var room
var things: Array = []           # {what: "vend" | "stall", p, at: where you stand, dish}
var benches: Array = []          # {p, face, up}: those that are no crowd's spots
var seat := {}                   # what you sit on: {p, was, up, spot}
var have := ""                   # vx_act_ model of what you hold, "" for nothing
var have_t := 0.0
var looked := false
var paid = null                  # the machine you bought at, until you walk off

func _init(game, scene):
	g = game
	room = scene

## props: [model, p, angle] first in each row. Seats only where asked: a
## station's are its crowd's spots. dish_from: [] or the region's menu key.
func scan(props: Array, region: String, seats := false):
	things.clear()
	benches.clear()
	var menu: Array = Items.menu("noodles", region) + Items.menu("grill", region)
	var tap: Array = DRINKS + [Items.REGION_MENU[region].cafe[0]]
	for pr in props:
		var m := str(pr[0])
		var p: Vector2 = pr[1]
		var south := Vector2(0, 1).rotated(float(pr[2]))
		var pick := absi(hash(Vector2i(p)))
		if m in VENDING:
			things.append({"what": "vend", "p": p, "at": p + south * 14.0, "dish": tap[pick % tap.size()]})
		if STALLS.has(m):
			var l: Array = STALLS[m] if not (STALLS[m] as Array).is_empty() else menu
			things.append({"what": "stall", "p": p, "at": p + south * 24.0, "dish": l[pick % l.size()]})
		if seats and SEATS.has(m) and absf(south.x) < 0.1 and south.y > 0.0:
			for o in SEATS[m][0]:
				benches.append({"p": p + o, "face": SEATS[m][2] if (SEATS[m] as Array).size() > 2 else PI * 0.5, "up": SEATS[m][1]})

func _look():
	if room.has_method("floor_z"):
		var all: Array = []
		for l in room.props:
			all.append_array(l)
		scan(all, room.items.region())
	else:
		scan(room.props, g.casting.region(g.db.system_of(int(g.S.current))), true)

# ------------------------------------------------------------------ what is in reach

func _level(p: Vector2) -> bool:
	return absf(_z(p) - _z(room.player.p)) < 8.0

func _z(p: Vector2) -> float:
	return room.floor_z(p) if room.has_method("floor_z") else room.ground_lift(p)

func dish(a: Dictionary) -> Dictionary:
	return g.personal.FOODS[a.dish]

## The machine or stall you stand at, or {}; with your hands full it is a seat you want.
func near() -> Dictionary:
	if sat() or have != "":
		return {}
	var p: Vector2 = room.player.p
	var best := {}
	var bd := INF
	for a in things:
		var d := p.distance_to(a.at)
		if d < (NEAR if a.what == "vend" else NEAR + 12.0) and d < bd and _level(a.at):
			best = a
			bd = d
	return best

## The nearest free seat in reach, or {}. people: where others are.
func near_seat(spots: Array, people: Array) -> Dictionary:
	if sat():
		return {}
	var p: Vector2 = room.player.p
	var best := {}
	var bd := SIT_NEAR
	for s in spots:
		var d := p.distance_to(s.p)
		if d < bd and str(s.kind) == "sit" and s.taken == null and not s.has("play") and _level(s.p):
			best = {"p": s.p, "face": s.face, "up": float(s.get("up", 0.0)), "spot": s}
			bd = d
	for s in benches:
		var d := p.distance_to(s.p)
		if d < bd and _level(s.p) and not people.any(func(q): return (q as Vector2).distance_to(s.p) < 12.0):
			best = s
			bd = d
	return best

func title(a: Dictionary) -> String:
	return "%s  ₢%s" % [str(dish(a).name), g.fmt(dish(a).price)]

func what(a: Dictionary) -> String:
	return ("Drink: " if g.personal.is_drink(a.dish) else "Eat: ") + g.personal.food_text(dish(a))

# ------------------------------------------------------------------ using it

func use(a: Dictionary) -> bool:
	if have != "" and have_t < HAVE - 1.5:
		return false                 # your hands are full; a moment ago
	if not g.personal.eat(a.dish):
		g.notify("Not enough credits for %s" % str(dish(a).name), Color("#ff8a4a"))
		g.audio.play("tick", Vector2.ZERO)
		return false
	g.audio.play("purchase", Vector2.ZERO, -6.0)
	var way: Vector2 = a.p - room.player.p
	room.player.face = way.angle()
	have = "vx_act_" + ("snack" if not g.personal.is_drink(a.dish) else "cup" if a.dish in CUPS else "can")
	have_t = 0.0
	if a.what == "vend":
		have_t = -DROP_T
		paid = a.p
		room.moves.sell(a.p)
	return true

func sat() -> bool:
	return not seat.is_empty()

func sit(s: Dictionary):
	var pl: Dictionary = room.player
	seat = {"was": pl.p, "up": s.up, "spot": s.get("spot"), "p": s.p}
	pl.p = s.p + Vector2(0, 0.5)
	pl.face = s.face
	pl.moving = false
	if seat.spot != null:
		seat.spot.taken = pl
		seat.spot.kind = "yours"     # nobody's opposite number, and not free
	g.audio.play("tick", Vector2.ZERO, -8.0)

func rise():
	if not sat():
		return
	room.player.p = seat.was
	if seat.spot != null:
		seat.spot.taken = null
		seat.spot.kind = "sit"
	seat = {}

## Instead of a step while you sit; false once you are up again.
func hold(dir: Vector2) -> bool:
	if not sat():
		return false
	if dir.length() > 0.3:
		rise()
		return false
	room.player.moving = false
	return true

func step(dt: float):
	if not looked:
		looked = true
		_look()
	if have != "":
		have_t += dt
		if have_t > HAVE:
			have = ""
	if paid != null and (room.player.p as Vector2).distance_to(paid) > 40.0:
		room.moves.sold.erase(paid)
		paid = null

# ------------------------------------------------------------------ how it looks

func _sipping() -> bool:
	return have != "" and have_t >= 0.0 and fmod(have_t, BEAT) > BEAT - SIP

## Your pose, or "" to leave it to the walk. legs: what they do now.
func pose(legs: String) -> String:
	if sat():
		legs = "sit"
	if _sipping() and (legs in ["idle", "sit"] or legs.begins_with("walk")):
		return "act:heal:%s:%s" % [legs, have.trim_prefix("vx_act_")]
	return "sit" if sat() else ""

func up() -> float:
	return float(seat.up) if sat() else 0.0

## What hangs in your hand between sips. lift, order: yours.
func draw(v, lift: float, order: float):
	if have == "" or have_t < 0.0 or _sipping():
		return
	var pl: Dictionary = room.player
	v.put(have + ("_lap" if sat() else "_low"), pl.p, float(pl.face), 1.0, Color(0, 0, 0, 1), lift, order + 0.0036)
