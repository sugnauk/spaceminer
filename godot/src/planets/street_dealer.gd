extends RefCounted
## A city dealer (scene.dealer, surface.gd): one person in a back street of
## each capital whose law forbids what they buy. They pay the best price in the
## galaxy for a few units (careers/black_trade.gd wants(), dealer_price()).
## The hand-over takes HAND seconds of standing beside them. Two guards have
## their beat round that corner: what a guard can see is drawn on the ground,
## and one who sees the hand-over for SEEN seconds takes the goods and reports
## you (black_trade.gd caught()). Nobody can tell what you carry otherwise.
##
## They are not alone: a few of their customers are in the lane (onfoot/users.gd),
## and will buy a single dose off you the same way, in a moment and at the same
## risk. A lookout leans at the corner and whistles when a guard comes near.
##
## The spot is found from the city's own plan, so it is the same on every visit.

const Folk := preload("res://src/onfoot/folk.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Users := preload("res://src/onfoot/users.gd")
const T := 24.0
const LANE := 3                 # customers about
const PASS := 1.2               # s a single dose takes to change hands
const WARN := 300.0             # how near a guard is when the lookout whistles
const NEAR := 36.0
const STAY := 60.0              # walk further than this and the deal is off
const HAND := 2.4
const LOOK_R := 200.0
const CONE := 0.62              # half of what a guard sees, radians
const SEEN := 0.5
const BEAT := Vector2(620, 380)

var s                           # the scene
var g
var si := 0
var p := Vector2.INF            # INF: nobody here today
var face := PI * 0.5
var folk := {}
var deal := {}                  # {k, n, t}
var seen := 0.0
var guards: Array = []
var users
var lookout := Vector2.INF
var eyes := {}                  # the lookout (folk.gd)
var warned := false
var coat := 0.0                 # how far it is open, 0 to 1

func _init(scene):
	s = scene
	g = s.g
	si = int(g.db.system_of(int(g.sites.planet_of(s.site))))
	if g.btrade.wants(si).is_empty() or g.btrade.shy(si) > 0.0 or g.bmarket.left() > 0:
		return
	p = _find()
	if p == Vector2.INF:
		return
	folk = Folk.make("hoodie", si * 37 + 11)
	folk.cloth = Folk.near(Color("#26232e"))      # nothing you would remember
	_company()
	var z := Rect2(p - BEAT * 0.5, BEAT)
	for i in range(2):
		var n: Dictionary = s.day._worker("guard", 300 + i, z)
		if i == 1:
			n.rt["lead"] = guards[0]
		guards.append(n)
		s.day.staff.append(n)
		s.day._show(n)

## Who hangs about: customers close by, and the lookout further along, all in
## sight of the dealer and none in the way of another.
func _company():
	users = Users.new(s, "city:%d" % si)
	var taken := [p]
	var free := func(q: Vector2) -> bool:
		return not s.blocked(q, 9.0) and not s._behind(q) and s.los(p, q) and taken.all(func(o): return (o as Vector2).distance_to(q) > 34.0)
	var ks: Array = g.bmarket.DRUGS
	for d in [Vector2(-52, 6), Vector2(56, 10), Vector2(-88, 26), Vector2(92, 4), Vector2(-34, 20), Vector2(38, 20), Vector2(-124, 10), Vector2(128, 12)]:
		if users.list.size() >= LANE:
			break
		var q: Vector2 = p + d
		if free.call(q):
			taken.append(q)
			var n: int = users.list.size()
			users.add(str(ks[(si + n) % ks.size()]), ["ease", "kneel", "down"][n % 3], q, (p - q).angle())
	for r in [170.0, 140.0, 110.0, 200.0]:
		for side in [1.0, -1.0]:
			for y in [0.0, 12.0, 22.0]:
				var q: Vector2 = p + Vector2(r * side, y)
				if lookout == Vector2.INF and free.call(q):
					lookout = q
	eyes = Folk.make("jacket", si * 13 + 5)
	eyes.cloth = Folk.near(Color("#3a2f2a"))

## The nearest guard to the corner, or {}.
func _guard() -> Dictionary:
	var best := {}
	for n in s.npcs:
		if n.has("rt") and str(n.rt.kind) == "guard" and (best.is_empty() or (n.p as Vector2).distance_to(p) < (best.p as Vector2).distance_to(p)):
			best = n
	return best

func _look_out():
	if lookout == Vector2.INF:
		return
	var n := _guard()
	var d: float = INF if n.is_empty() else (n.p as Vector2).distance_to(p)
	if warned and d > WARN * 1.25:
		warned = false
	if not warned and d < WARN and (s.player.p as Vector2).distance_to(p) < 240.0:
		warned = true
		g.audio.play("tin_whistle", Vector2.ZERO, -9.0)
		g.notify("The lookout whistles: a guard is coming", Color("#ffb347"))

static func here(scene) -> bool:
	return scene.day != null and scene.street == null and scene.contract.is_empty() and scene.g.get("btrade") != null

## In a back lane between two rows of houses (city_plan.gd `alleys`): under the
## upper row, by a corner, clear of what stands lower down the lane.
func _find() -> Vector2:
	var m: Dictionary = s.map
	var w := int(m.w)
	var best := Vector2.INF
	var top := -INF
	for r: Rect2i in m.get("alleys", []):
		for y in range(r.position.y + 1, r.end.y):
			for x in range(r.position.x, r.end.x):
				var i := y * w + x
				if m.reached[i] != 1 or m.block[i] != 0 or m.block[i - w] == 0:
					continue
				var q := (Vector2(x, y) + Vector2(0.5, 0.6)) * T
				var room := 0             # open floor below, before the next wall
				while room < 8 and m.block[i + room * w] == 0:
					room += 1
				var mark := room * 40.0 - absf(x - r.get_center().x) * 3.0 + float(absi(hash([si, x, y])) % 30)
				if mark <= top or room < 3 or s.blocked(q, 9.0) or s.blocked(q + Vector2(0, 26), 9.0) or s._behind(q) or (s.fun != null and s.fun.taken(q)):
					continue
				if s.kiosks.any(func(k): return (k.p as Vector2).distance_to(q) < 90.0):
					continue
				top = mark
				best = q
	return best

func on() -> bool:
	return p != Vector2.INF

func who() -> String:
	return g.btrade.dealer_name(si)

func near() -> bool:
	if not on():
		return false
	if not deal.is_empty() and (s.player.p as Vector2).distance_to(p) <= STAY + 90.0:
		s.near = {"kind": "wait", "at": p}
		s.prompt = "Handing it over: stay close"
		return true
	if (s.player.p as Vector2).distance_to(p) > NEAR:
		var u: Dictionary = users.near()
		if u.is_empty():
			return false
		s.near = {"kind": "dealer", "at": u.p, "user": u}
		s.prompt = (g.controls.prompt("interact") + " " if g.btrade.spare(str(u.k)) > 0 else "") + users.ask(u)
		return true
	s.near = {"kind": "dealer", "at": p}
	s.prompt = g.controls.prompt("interact") + " Talk to %s" % who()
	return true

func use():
	if s.near is Dictionary and s.near.has("user"):
		if g.btrade.spare(str(s.near.user.k)) > 0:
			deal = {"k": str(s.near.user.k), "n": 1, "t": 0.0, "user": s.near.user}
			seen = 0.0
		return
	s.open_modal(Panel_.new(g, s, self))

func start(k: String, n: int):
	n = mini(n, mini(g.btrade.spare(k), g.btrade.room(si, k)))
	if n <= 0 or not on():
		return
	deal = {"k": k, "n": n, "t": 0.0}
	seen = 0.0

## Where it changes hands.
func spot() -> Vector2:
	return deal.user.p if deal.has("user") else p

func long() -> float:
	return PASS if deal.has("user") else HAND

## Does this guard have you and the hand-over in view?
func sees(n: Dictionary) -> bool:
	var d: Vector2 = spot() - (n.p as Vector2)
	return d.length() < LOOK_R and absf(angle_difference(float(n.face), d.angle())) < CONE and s.los(n.p, s.player.p)

func _watching() -> bool:
	return s.npcs.any(func(n): return n.has("rt") and str(n.rt.kind) == "guard" and sees(n))

func step(dt: float):
	if not on():
		return
	var d: Vector2 = s.player.p - p
	face = lerp_angle(face, d.angle() if d.length() < 90.0 else PI * 0.5 + 0.7 * sin(s.t * 0.4), minf(1.0, dt * 4.0))
	# the coat opens for you, and shuts the moment a guard could look in
	coat = move_toward(coat, 1.0 if d.length() < 74.0 and not _watching() else 0.0, dt * 4.0)
	users.step(dt)
	_look_out()
	if deal.is_empty():
		return
	if (s.player.p as Vector2).distance_to(spot()) > STAY:
		deal = {}
		g.notify("You walked off: no deal, nothing lost", Style.DIM)
		return
	seen = seen + dt if _watching() else maxf(0.0, seen - dt * 0.5)
	if seen >= SEEN:
		_caught()
		return
	deal.t = float(deal.t) + dt
	if float(deal.t) >= long() and deal.has("user"):
		var u: Dictionary = deal.user
		deal = {}
		users.sell(u)
	elif float(deal.t) >= HAND:
		var got: float = g.btrade.dealt(si, str(deal.k), int(deal.n))
		g.audio.play("purchase", Vector2.ZERO, -4.0)
		g.notify("%s pays for %d %s: +%s CR" % [who(), int(deal.n), str(g.btrade.goods()[str(deal.k)].name), g.fmt(got)], Color("#ffd27a"))
		deal = {}

func _caught():
	var n := int(deal.n)
	g.btrade.caught(si, str(deal.k), n)
	g.notify("A guard saw it: %d %s taken and you are reported. %s is gone for a while." % [n, str(g.btrade.goods()[str(deal.k)].name), who()], Color("#ff6a55"))
	g.audio.play("alert", Vector2.ZERO)
	deal = {}
	p = Vector2.INF

func draw(v):
	if not on():
		return
	users.draw(v, s.t)
	if lookout != Vector2.INF and s.visible_at(lookout, 60.0):
		var n := _guard() if warned else {}
		var to: float = ((n.p if not n.is_empty() else p + Vector2(signf(lookout.x - p.x) * 400.0, 60.0)) - lookout).angle()
		Folk.draw(v, eyes, lookout, to, s.ground_lift(lookout), lookout.y + 0.1, 0.0, false, "wave%d" % (int(s.t * 5.0) % 2) if warned else "lean")
	if not s.visible_at(p, 60.0):
		return
	var z: float = s.ground_lift(p)
	Folk.draw(v, folk, p, face, z, p.y + 0.1, 0.0, false, "carry" if not deal.is_empty() else "hips" if coat > 0.3 else Folk.doing(folk, "idle", s.t), "", 0.0)
	v.add_light(p + Vector2(0, 14), z + 30.0, 80.0, Color(1.0, 0.72, 0.42), 0.6 - 0.35 * coat)
	v.put("vx_coat_open_%d" % clampi(int(coat * 2.99), 0, 2), p, face, 1.0, Color(0, 0, 0, 1), z, p.y + 0.2)
	if coat > 0.05:              # what's for sale hangs in the lining, by a red light sewn into it
		v.add_light(p + Vector2.from_angle(face) * 14.0, z + 18.0, 52.0, Color(1.0, 0.25, 0.3), 1.5 * coat)

func shade():
	if not on():
		return
	for q in [p, lookout] + users.list.map(func(u): return u.p):
		if q != Vector2.INF and s.visible_at(q, 20.0):
			s._shadow(q, 11.0)

## What the guards can see while you are at the dealer's corner, and how far
## the hand-over is.
func fx():
	if not on() or (s.player.p as Vector2).distance_to(p) > 260.0:
		return
	var vt: float = s.vox.view_tan
	var k := clampf(seen / SEEN, 0.0, 1.0)
	for n in s.npcs:
		if not n.has("rt") or str(n.rt.kind) != "guard" or not s.visible_at(n.p, 120.0):
			continue
		var c: Vector2 = n.p - Vector2(0, s.ground_lift(n.p) * vt)
		var pts := PackedVector2Array([c])
		for i in range(13):
			var a := float(n.face) + lerpf(-CONE, CONE, i / 12.0)
			var r := 18.0
			while r < LOOK_R and s.los(n.p, (n.p as Vector2) + Vector2.from_angle(a) * r):
				r += 14.0
			pts.append(c + Vector2.from_angle(a) * r)
		s.fx_node.draw_colored_polygon(pts, Color(1.0, 0.85, 0.5, 0.17).lerp(Color(1.0, 0.35, 0.2, 0.26), k if sees(n) else 0.0))
	if not deal.is_empty():
		var you: Vector2 = s.player.p      # beside your head, clear of the prompt
		var top := you + Vector2(28, -(30.0 + s.ground_lift(you)) * vt)
		s.fx_node.draw_arc(top, 7.0, 0.0, TAU, 28, Color(0, 0, 0, 0.45), 3.0)
		s.fx_node.draw_arc(top, 7.0, -PI / 2, -PI / 2 + TAU * minf(1.0, float(deal.t) / long()), 28, Color("#8fe07a").lerp(Color("#ff6a55"), k), 3.0)

class Panel_ extends "res://src/stations/char_panels.gd".Base:
	const Fence := preload("res://src/stations/fence_desk.gd")
	var dl

	func _init(game, r, d):
		dl = d
		super(game, r)

	func accent() -> Color:
		return Color("#8a6cc8")

	func icon_name() -> String:
		return "coin"

	func leave_text() -> String:
		return "Walk away"

	func rebuild():
		clear()
		heading(str(dl.who()).to_upper(), "Buys a little, pays the most")
		var bt = g.btrade
		var stage = list_stage()
		stage.begin()
		box.add_child(para("Show me what you have. Not while a guard is looking.", Style.WHITE))
		for k in bt.wants(dl.si):
			var room_: int = bt.room(dl.si, k)
			var have: int = bt.spare(k)
			var n := mini(room_, have)
			var b: Button = g.ui.btn("Hand over %d: %s CR" % [n, g.fmt(bt.dealer_price(k) * n)] if n > 0 else "Nothing to hand over" if have <= 0 else "Come back later", _hand.bind(k, n), n <= 0, "", 8)
			Fence.ware(self, stage, k, ["%s CR each. Wants %d, you carry %d." % [g.fmt(bt.dealer_price(k)), room_, have]], [b])
		stage.finish()
		box.add_child(para("It takes a moment to change hands. If a guard sees it you lose the goods and are reported, so watch which way they face.", Style.DIM))
		build_footer()

	func _hand(k: String, n: int):
		dl.start(k, n)
		close()
