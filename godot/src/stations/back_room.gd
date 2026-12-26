extends RefCounted
## The back room of a criminal base (lair_deck.gd `back`, plans in
## lair_plans.gd: p.back, p.users): where what you smuggle gets used. Red
## light, speakers you hear through the wall before you find the door, people
## who will pay for a single dose (onfoot/users.gd), crew hanging about, and
## the house's own dealer, who sells you one to pocket or to take where you
## stand. Nobody in here calls a guard.

const Users := preload("res://src/onfoot/users.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const BPS := 1.9                # beats a second
const HEAR := 760.0             # how far off you hear it
const REACH := 36.0

var s                           # the deck
var g
var name := ""
var users
var house := Vector2.INF        # the dealer
var face := 0.0
var folk := {}
var stacks: Array = []          # speakers
var fires: Array = []           # burning drums
var last := 1.0
var said := false

func _init(deck_room, lair: String):
	s = deck_room
	g = s.g
	users = Users.new(s, "den:" + lair)

func fill(plan: Dictionary):
	name = str(plan.back.name)
	house = s.at(0, plan.back.house[0], plan.back.house[1])
	face = float(plan.back.house[2])
	folk = Folk.make("hoodie", absi(hash(name)) % 900)
	folk.cloth = Folk.near(Color("#26232e"))
	s.solids.append(Rect2(house - Vector2(8, 6), Vector2(16, 12)))
	for q in plan.users:
		users.add(str(q[0]), str(q[1]), s.at(0, q[2], q[3]), float(q[4]))

func inside() -> bool:
	var gr = s.FLOORS[0].grid
	var x := int(s.player.p.x / s.T)
	var y := int((s.player.p.y - s.oy(0)) / s.T)
	return gr.at(x, y) != 0 and str(gr.room[y * gr.w + x]) == name

func goods() -> Array:
	return g.boosts.DRUGS.filter(func(k): return k != "cindrite")

func beat() -> float:
	return fposmod(float(s.t) * BPS, 1.0)

func step(dt: float):
	users.step(dt)
	var b := beat()
	if b < last and not stacks.is_empty():       # the kick, dull through the walls
		var d := INF
		for p in stacks:
			d = minf(d, (p as Vector2).distance_to(s.player.p))
		if d < HEAR and s.modal == null:
			g.audio.play("nest_beat", Vector2.ZERO, lerpf(-7.0, -26.0, d / HEAR) - (0.0 if inside() else 6.0), 0.8)
	last = b
	if not said and inside():
		said = true
		g.notify("%s. Nobody in here calls a guard" % name, Color("#c79bff"))

## What the use key does here ({} for nothing).
func near() -> Dictionary:
	if (s.player.p as Vector2).distance_to(house) < REACH:
		return {"kind": "house", "p": house, "title": "THE HOUSE", "what": "One for your pocket, or one for now", "verb": "Talk"}
	var u: Dictionary = users.near()
	return {} if u.is_empty() else {"kind": "user", "p": u.p, "title": "SELL ONE", "what": users.ask(u), "verb": "Sell", "user": u}

func use(n: Dictionary):
	if str(n.kind) == "house":
		s.open_modal(House.new(g, s, self))
	else:
		users.sell(n.user)

func draw(v):
	var b := beat()
	for p in stacks:
		if s.visible_at(p, 90.0):
			v.put("vx_ld_stack_%d" % int(b < 0.22), p, 0.0, 1.0, s.tint(s.HALL_SLOT), s.base_z(p), p.y + 14.0)
			v.add_light(p + Vector2(0, 30), s.base_z(p) + 40.0, 130.0, Color(1.0, 0.05, 0.12), 1.5 * pow(1.0 - b, 3.0))
	for i in range(fires.size()):
		var p: Vector2 = fires[i]
		if s.visible_at(p, 140.0):
			v.add_light(p, s.base_z(p) + 40.0, 150.0, Color(1.0, 0.45, 0.14), 1.3 + 0.3 * sin(s.t * 9.0 + i) * sin(s.t * 23.0))
	users.draw(v, s.t, b)
	if not s.visible_at(house, 70.0):
		return
	var d: Vector2 = s.player.p - house
	var a := d.angle() if d.length() < 90.0 else face
	var z: float = s.base_z(house)
	Folk.draw(v, folk, house, a, z, house.y + 0.1, 0.0, false, "hips")
	v.put("vx_coat_open_%d" % (2 if d.length() < 90.0 else 0), house, a, 1.0, Color(0, 0, 0, 1), z, house.y + 0.2)
	v.add_light(house + Vector2.from_angle(a) * 14.0, z + 18.0, 52.0, Color(1.0, 0.25, 0.3), 1.3)

class House extends "res://src/stations/char_panels.gd".Base:
	const Fence := preload("res://src/stations/fence_desk.gd")
	var back

	func _init(game, r, b):
		back = b
		super(game, r)

	func accent() -> Color:
		return Color("#8a6cc8")

	func icon_name() -> String:
		return "coin"

	func leave_text() -> String:
		return "Walk away"

	func rebuild():
		clear()
		heading("THE HOUSE", str(back.name))
		var stage = list_stage()
		stage.begin()
		box.add_child(para("Take it here if you like. Nobody's counting, and nobody's looking.", Style.WHITE))
		for k in back.goods():
			var why: String = g.btrade.house_lock(k)
			var now_: String = g.highs.lock(k)
			var cost := "%s CR" % g.fmt(g.btrade.house_price(k))
			var a: Button = g.ui.btn("Pocket one: %s" % cost if why == "" else why, _buy.bind(k, false), why != "", "", 8)
			var b: Button = g.ui.btn("Take it here" if now_ == "" else now_, _buy.bind(k, true), why != "" or now_ != "", "", 8)
			Fence.ware(self, stage, k, [str(g.boosts.ITEMS[k].desc)], [a, b])
		stage.finish()
		box.add_child(para("You have %d of %d doses on you." % [g.boosts.doses(), g.boosts.DOSE_MAX], Style.DIM))
		build_footer()

	func _buy(k: String, here: bool):
		if g.btrade.house_buy(k):
			g.audio.play("purchase", Vector2.ZERO, -4.0)
			if here:
				close()
				g.highs.take_now(k)
				return
		rebuild()
