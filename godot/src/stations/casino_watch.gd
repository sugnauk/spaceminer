extends RefCounted
## The heist on the casino, up in the hall (casino_deck.gd `watch`; the job is
## careers/casino_heist.gd). While you are a guest: the three ways downstairs
## (SPOTS), to be found and later to be used. Coming back up with the bags: the
## guards on the way to your berth, who stop you if they see you.
##
## The floor manager's pass is lifted from behind, when they look away.

const Folk := preload("res://src/onfoot/folk.gd")
const Vault := preload("res://src/stations/casino_vault.gd")
const REACH := 34.0
const LOOK := 165.0              # how far a guard in the hall sees
const CONE := 0.75
const SURE := 0.9                # s in view before one stops you
const TURN := 5.5                # s the floor manager looks one way
const SPOTS := {"front": Vector2(90.2, 29.6), "service": Vector2(101.4, 32.1), "dock": Vector2(66.4, 50.6)}      # the doors, and the crates
const BOSS := Vector2(80.4, 36.4)
const ROUNDS := [[Vector2(62.6, 47.0), Vector2(54.6, 46.6)], [Vector2(67.6, 43.4), Vector2(58.0, 42.6)], [Vector2(76.6, 41.6), Vector2(70.0, 39.6)], [Vector2(54.0, 36.6), Vector2(64.0, 37.6)]]

var d                            # the deck
var g
var boss := {}
var guards: Array = []
var cones: Node2D

func _init(deck):
	d = deck
	g = d.g
	for k in ["front", "service"]:
		d.add_prop("vx_cav_staff", _at(SPOTS[k]), d.HALL_SLOT, 0.0, Vector2(54, 8))
		d.lamp(_at(SPOTS[k]) + Vector2(0, 14))
	d.add_prop("vx_int_crates", _at(SPOTS.dock), d.HALL_SLOT, 0.0, Vector2(26, 20))
	d.add_prop("vx_int_cargo_box", _at(SPOTS.dock) + Vector2(26, 4), d.HALL_SLOT, 0.0, Vector2(22, 20))
	boss = {"p": _at(BOSS), "face": PI * 0.5, "who": Folk.make("officer", 31, 9)}
	d.solids.append(Rect2((boss.p as Vector2) - Vector2(5, 4), Vector2(10, 8)))
	var from := str(d.opts.get("from_job", ""))
	d.opts.erase("from_job")
	if SPOTS.has(from):
		d.player.p = _at(SPOTS[from]) + Vector2(0, 26)
		d.player.face = PI * 0.5
		d.cam = d.player.p
	if g.bigjob.stage() == "hall":
		_post()
		if from == "":
			d.player.p = _at(SPOTS.front) + Vector2(0, 26)      # you saved with the bags in your hands
			d.cam = d.player.p
	d._sort_cells()
	d._index_solids()

func _at(q: Vector2) -> Vector2:
	return d.at(0, q.x, q.y)

func _post():
	for i in range(ROUNDS.size()):
		var a := _at(ROUNDS[i][0])
		guards.append({"p": a, "way": [a, _at(ROUNDS[i][1])], "to": 1, "wait": i * 1.3, "face": PI * 0.5, "walk": 0.0, "moving": false, "see": 0.0, "who": Folk.armed("officer", 90 + i, 9)})
	cones = Node2D.new()
	cones.draw.connect(_draw_cones)
	d.world.add_child(cones)
	g.notify(g.bigjob.objective(), Color("#ffd27a"))

# ---------------------------------------------------------------- the guest

func near():
	var b = g.bigjob
	var p: Vector2 = d.player.p
	var st: String = b.stage()
	if st == "go":
		var k := str(b.st().way)
		if p.distance_to(_at(SPOTS[k]) + Vector2(0, 14)) < REACH:
			return _tag("in", k, _at(SPOTS[k]), str(b.WAYS[k].name).to_upper(), "Go down. You can't take it back")
		return null
	if not st in ["case", "plan"]:
		return null
	if not b.found("front") and p.distance_to(boss.p) < REACH:
		if away():
			return _tag("find", "front", boss.p, "THE FLOOR MANAGER", "Lift the pass from their pocket")
		return _tag("wait", "front", boss.p, "THE FLOOR MANAGER", "A pass in their back pocket. Not while they can see you")
	for k in ["service", "dock"]:
		if not b.found(k) and p.distance_to(_at(SPOTS[k]) + Vector2(0, 14)) < REACH:
			return _tag("find", k, _at(SPOTS[k]), "THE KITCHEN DOOR" if k == "service" else "DELIVERIES", "See where it goes" if k == "service" else "Read the label: tonight's crates go down to the loading dock")
	return null

func _tag(what: String, k: String, p: Vector2, title: String, text: String) -> Dictionary:
	return {"kind": "tram", "p": p, "job": what, "way": k, "title": title, "what": text}

## Are you behind the floor manager?
func away() -> bool:
	return absf(angle_difference(float(boss.face), ((d.player.p as Vector2) - (boss.p as Vector2)).angle())) > 1.75

func use(n: Dictionary):
	match str(n.job):
		"find":
			g.bigjob.find(str(n.way))
		"wait":
			g.notify("They're looking straight at you", Color("#ffd27a"))
		"in":
			g.bigjob.enter()

# ------------------------------------------------------- out with the bags

func step(dt: float):
	boss.face = d_turn(float(boss.face), [PI * 0.5, PI, PI * 0.5, 0.0][int(d.t / TURN) % 4], dt)
	if g.bigjob.stage() != "hall" or guards.is_empty() or d.leaving or d.modal != null or g.scenes.busy():
		return
	for e in guards:
		_walk(e, dt)
		var sees := _sees(e)
		e.see = clampf(float(e.see) + (dt / SURE if sees else -dt * 0.5), 0.0, 1.0)
		if sees:
			e.face = d_turn(float(e.face), ((d.player.p as Vector2) - (e.p as Vector2)).angle(), dt)
		if float(e.see) >= 1.0:
			_caught()
			return
	cones.queue_redraw()

static func d_turn(face: float, to: float, dt: float) -> float:
	return face + clampf(angle_difference(face, to), -3.4 * dt, 3.4 * dt)

func _walk(e: Dictionary, dt: float):
	e.moving = false
	if float(e.see) > 0.05:
		return                             # stopped, to look
	e.wait = float(e.wait) - dt
	if float(e.wait) > 0.0:
		return
	var to: Vector2 = e.way[int(e.to)]
	var v: Vector2 = to - (e.p as Vector2)
	if v.length() < 4.0:
		e.to = 1 - int(e.to)
		e.wait = 2.2
		return
	e.face = d_turn(float(e.face), v.angle(), dt)
	if absf(angle_difference(float(e.face), v.angle())) < 0.5:
		e.p = (e.p as Vector2) + v.normalized() * 34.0 * dt
		e.walk = float(e.walk) + 34.0 * dt
		e.moving = true

func _sees(e: Dictionary) -> bool:
	var v: Vector2 = (d.player.p as Vector2) - (e.p as Vector2)
	return v.length() < LOOK and absf(angle_difference(float(e.face), v.angle())) < CONE and clear(e.p, d.player.p)

## Anything that stands on the floor is something to walk behind.
func clear(a: Vector2, b: Vector2) -> bool:
	if absf(d.floor_z(a) - d.floor_z(b)) > 20.0:
		return false
	var n := ceili(a.distance_to(b) / 10.0)
	for i in range(1, n):
		var q := a.lerp(b, float(i) / n)
		if q.distance_to(a) > 14.0 and q.distance_to(b) > 12.0 and d.blocked(q, 2.0):
			return false
	return true

func _caught():
	guards.clear()
	cones.queue_redraw()
	g.bigjob.caught()
	g.audio.play("alert", Vector2.ZERO)
	g.combat.alert("Stopped on the way out. They have the bags back", Color("#ff6b4a"), true, "Caught")

## You walk out to your berth: with the bags, that is the job done.
func leaving():
	if g.bigjob.stage() == "hall" and not d.leaving and not g.exchange.busy():
		g.bigjob.settle(int(g.bigjob.st().bags))

# -------------------------------------------------------------------- draw

func draw(v):
	if d.visible_at(boss.p, 60.0):
		Folk.draw(v, boss.who, boss.p, float(boss.face), d.floor_z(boss.p), (boss.p as Vector2).y + 0.1, 0.0, false, Folk.doing(boss.who, "watch", d.t))
	for e in guards:
		if d.visible_at(e.p, 60.0):
			Folk.draw(v, e.who, e.p, float(e.face), d.floor_z(e.p), (e.p as Vector2).y + 0.1, float(e.walk), bool(e.moving))
	if g.bigjob.stage() == "hall":
		Vault.carried(v, d.player, int(g.bigjob.st().bags), d.floor_z(d.player.p))

func _draw_cones():
	for e in guards:
		if not d.visible_at(e.p, LOOK):
			continue
		var c: Vector2 = (e.p as Vector2) - Vector2(0, d.floor_z(e.p) * d.vox.view_tan)
		var pts := PackedVector2Array([c])
		for i in range(11):
			var a := float(e.face) + lerpf(-CONE, CONE, i / 10.0)
			var r := 18.0
			while r < LOOK and not d.blocked((e.p as Vector2) + Vector2.from_angle(a) * r, 2.0):
				r += 10.0
			pts.append(c + Vector2.from_angle(a) * r)
		cones.draw_colored_polygon(pts, Color(1.0, 0.85, 0.5, 0.12).lerp(Color(1.0, 0.3, 0.2, 0.3), float(e.see)))
		if float(e.see) > 0.02:
			cones.draw_arc(c - Vector2(0, 46.0 * d.vox.view_tan), 5.0, -PI / 2, -PI / 2 + TAU * float(e.see), 20, Color(1.0, 0.85, 0.35).lerp(Color(1.0, 0.25, 0.2), float(e.see)), 2.0)
