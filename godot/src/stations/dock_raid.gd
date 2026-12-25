extends "res://src/stations/vault_raid.gd"
## Aboard Old Thunder in the last battle of the war against the Clans (scene
## mode "dock"; tools/content_first_hands.py). In at the harbour, along the dry
## dock where the old Oruun ship lies chained, up through the scrap town and back
## down into the foundry. What it shares with the Steadfast Accord (a duel behind
## the last door, a thing that is read a page at a time) is vault_raid.gd's.
##
##   in      the cranes are swinging with nobody at them: containers come down
##           round you (_drops()), on you or on whoever you lead under one. The
##           first chain is made fast up in the container yard; with it off, the
##           crane by the ship can be worked, and lifts the stacked containers
##           away from the foundry's door.
##   boss    Forgemistress Kell in her loader suit (duels/kell.gd). Three tries.
##   kneel   beaten, not killed. The last chain is on the winch behind her.
##   helm    the ship is loose. Go to her: Marune has found the wheel (READ).
##   ask     the chapter's question.
##   out     `chains`: she lifts out through the roof with Marune at the helm,
##           and the Clans come after you. `moot`: Kell has every channel, and
##           nobody lifts a gun. Either way Old Thunder goes behind you.

const DOCK := {"theme": "pit", "kit": "clan", "x0": 9, "x1": 87, "y0": 7, "y1": 48, "in": Vector2(82.4, 41.6), "from": Vector2(38.0, 27.0),
	"name": "The harbour", "hall": "#6a4a36", "heart": Rect2(11, 22, 22, 11), "ship": Vector2(36.4, 42.0), "near": Vector2(38.0, 27.0),
	"sabotage": [["chain", "the yard chain", Vector2(44.4, 11.6)], ["lever", "the crane by the ship", Vector2(46.8, 38.6)], ["chain", "the last chain", Vector2(12.6, 27.6)]],
	"posts": [["Dry dock", 4], ["Dock ramp", 1], ["Scrap Row", 4], ["Upper Row", 3], ["Container yard", 3], ["The Foundry", 0]]}
const DOOR_X := 33               # the foundry's door, two tiles deep
const DOOR_Y := [25, 29]
const DROP_GAP := 5.2            # s between containers
const DROP_T := 1.15             # s its shadow is on the floor first
const DROP_STAY := 5.0
const DROP_BOX := Vector2(66, 28)
const DROP_DMG := 40.0
const OPEN_AIR := ["Dry dock", "Container yard", "Scrap Row", "Dock ramp"]
const FORGE_L := Color(1.0, 0.62, 0.28)
const HELM_UP := 50.0            # how high her back is, over the dock

var boxes: Array = []            # {p, t, k, box, down}: containers, falling and fallen
var drop_t := 7.0
var helm_i := 0                  # pages of it said

# ------------------------------------------------------------------- build

func piece() -> Dictionary:
	return DOCK

func prepare(_src):
	pass

func skip(m: Array) -> bool:
	var q := Vector2(m[2], m[3])
	return str(m[0]) in ["ribs", "core"] or (bs.heart as Rect2).grow(0.5).has_point(q) or Rect2(28.5, 38.0, 16.0, 7.0).has_point(q) or bs.sabotage.any(func(a): return q.distance_to(a[2]) < 3.4)

func _goals():
	for a in bs.sabotage:
		var p := at_deck(a[2])
		goals.append({"k": str(a[0]), "name": str(a[1]), "p": p, "t": 0.0, "done": false, "shut": false})
		solids.append(Rect2(p + (Vector2(-24, -34) if goals.size() < 3 else Vector2(-36, -44)), Vector2(48, 20) if goals.size() < 3 else Vector2(26, 88)))
		lamps.append(p + Vector2(0, 26))
	objective = {"kind": "warbase", "p": goals[0].p, "done": false, "taken": false}

## Containers stacked two high across the foundry's door.
func _veils():
	for x in [DOOR_X, DOOR_X + 1]:
		for y in range(DOOR_Y[0], DOOR_Y[1]):
			var p := at_deck(Vector2(x + 0.5, y + 0.5))
			var box := Rect2(p - Vector2(T, T) * 0.5, Vector2(T, T))
			veils.append({"p": p, "a": 0.0, "box": box})
			solids.append(box)

func _dress_heart():
	solids.append(Rect2(ship_p - Vector2(142, 30), Vector2(284, 58)))
	for q in [Vector2(-90, 70), Vector2(20, 70), Vector2(120, 60), Vector2(-40, -80), Vector2(80, -80)]:
		lamps.append(ship_p + q)
	var r: Rect2 = bs.heart
	for q in [Vector2(0.14, 0.5), Vector2(0.38, 0.8), Vector2(0.62, 0.8), Vector2(0.86, 0.5), Vector2(0.5, 0.42)]:
		lamps.append(at_deck(r.position + r.size * q))
	sketh = spawn_enemy(at_deck(r.get_center()), rooms.size() - 1, "")
	sketh.boss = true
	sketh.bare = true
	sketh.notice = 0.0
	sketh.name = g.story.speaker(str(_war().captain))
	sketh.line = str(_war().lines.sketh[2])
	duel.stage("kell", sketh, Rect2(at_deck(r.position), r.size * T))
	for y in range(DOOR_Y[0], DOOR_Y[1]):
		var p := at_deck(Vector2(DOOR_X + 0.5, y + 0.5))
		duel.gates.append({"p": p, "r": Rect2(p - Vector2(T, T) * 0.5, Vector2(T, T)), "a": PI * 0.5})
	if bool(mission.get("inside", {}).get("beaten", false)):
		duel.begin("won")             # you left her on her knees
		duel.b.after = "kneel"
		sketh.hp = 1.0
		sketh_kneel()

## The crane is no use until the yard has let go, and the winch is hers.
func _shut():
	goals[1].shut = not bool(goals[0].done)
	goals[2].shut = ph != "kneel" or cuts() < 2

func riders() -> Dictionary:
	if g.story.flag("bench_torches"):
		return {"names": CRACKERS, "hp": 1.15, "folk": func(i): return Folk.armed(["jacket", "coat", "hoodie"][i], i + 11)}
	return {"names": BROOD, "hp": 1.9, "folk": func(i): return Folk.armed("dockhand", i + 7)}

func work_t() -> float:
	return OPEN_FAST if g.story.flag("bench_torches") else OPEN_T

# ------------------------------------------------- chains, crane, containers

func _freed(q: Dictionary):
	q.done = true
	q.on = false
	_shut()
	shake = maxf(shake, 0.8)
	for i in range(9):
		sparks.append({"p": (q.p as Vector2) + Vector2(-28 + 7 * i, -14), "t": 0.6, "col": FORGE_L})
	g.audio.play("kell_chain" if str(q.k) == "chain" else "kell_ladle", Vector2.ZERO)
	g.audio.play("clamp", Vector2.ZERO)
	if cuts() >= 2 and not veils.is_empty():
		_open_way()
	if lmap != null:
		relight()

func _finish(q: Dictionary):
	work = {}
	_freed(q)
	if is_same(q, goals[2]):
		ph = "helm"
		read_i = 0
		read_t = 0.0
		duel.b.after = "out"           # she climbs down out of it
		say("cut3")
		_keep()
		return
	say("cut%d" % (goals.find(q) + 1))
	_mags()
	_wave(int(WAVE[cuts() - 1]) + tier_n() / 3, q.p)
	_keep()

func _keep():
	var e := _event()
	if not e.is_empty():
		e.inside = {"cuts": mini(2, cuts()), "beaten": ph in ["kneel", "helm", "ask", "out"]}

## Somewhere under the cranes, near you, that a container can land on.
func _drop_at() -> Vector2:
	for tries in range(14):
		var p: Vector2 = player.p + (player.get("v", Vector2.ZERO) as Vector2) * 0.7 + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0 if tries < 5 else 30.0, 34.0 + 12.0 * tries)
		var box := Rect2(p - DROP_BOX * 0.5, DROP_BOX)
		if not gr.place(floori(p.x / T), floori(p.y / T)) in OPEN_AIR or box.grow(30.0).has_point(exit_p):
			continue
		if [box.position, box.end, Vector2(box.end.x, box.position.y), Vector2(box.position.x, box.end.y)].any(func(c): return not floor_at(c) or absf(floor_rise(c) - floor_rise(p)) > 1.0):
			continue
		if solids.any(func(s): return (s as Rect2).grow(24.0).intersects(box)) or goals.any(func(q): return box.grow(26.0).has_point(q.p)):
			continue
		return p
	return Vector2.INF

func _drops(dt: float):
	drop_t -= dt
	if drop_t <= 0.0 and (ph == "in" or ph == "out"):
		drop_t = DROP_GAP * rng.randf_range(0.8, 1.3) * (0.6 if ph == "out" else 1.0)
		var p := _drop_at()
		if p != Vector2.INF:
			boxes.append({"p": p, "t": 0.0, "k": rng.randi() % 3, "box": Rect2(p - DROP_BOX * 0.5, DROP_BOX), "down": false})
			g.audio.play("kell_ladle", Vector2.ZERO, -8.0)
	for b in boxes:
		b.t = float(b.t) + dt
		if not b.down and float(b.t) >= DROP_T:
			b.down = true
			_crash(b)
		elif b.down and not b.get("up", false) and float(b.t) > DROP_T + DROP_STAY:
			b.up = true
			solids.erase(b.box)
	boxes = boxes.filter(func(b): return float(b.t) < DROP_T + DROP_STAY + 1.6)

func _crash(b: Dictionary):
	var hit := (b.box as Rect2).grow(5.0)
	g.audio.play("kell_stamp", Vector2.ZERO, -1.0)
	shake = maxf(shake, 0.7)
	for i in range(8):
		acts.smoke((b.p as Vector2) + Vector2.from_angle(TAU * i / 8.0) * 36.0, 3.0, 0.8, true)
	solids.append(b.box)
	if hit.has_point(player.p):
		if not rolls.dodged():
			hurt_player(DROP_DMG, b.p, true)
		player.p = clear_spot(player.p)
	for e in enemies:
		if not e.dead and hit.has_point(e.p) and not is_same(e, sketh):
			hurt_enemy(e, 160.0, b.p, true, false)
			e.p = clear_spot(e.p)
	for a in allies:
		if hit.has_point(a.p):
			hurt_ally(a, 14.0, b.p)
			a.p = clear_spot(a.p)

# --------------------------------------------------------------- the foundry

func step_mission(dt: float):
	super(dt)
	if dead or leaving:
		return
	_drops(dt)
	if ph == "helm":
		_helm(dt)

func gate_at() -> Vector2:
	return at_deck(Vector2(DOOR_X + 1.0, 27.0))

## Beaten: nothing is read here. The last chain is yours to cut.
func _read(_dt: float):
	pass

func helm_at() -> Vector2:
	return ship_p + Vector2(40, 64)

## At her side, with the lamp on the wheel.
func _helm(dt: float):
	read_t -= dt
	if read_i == 0 and player.p.distance_to(helm_at()) > 120.0:
		return
	if read_t > 0.0:
		return
	if read_i < READ.size():
		say(READ[read_i])
		read_t = 1.2 + _long(READ[read_i])
		read_i += 1
		return
	ph = "ask"
	wait = 0.4
	_keep()
	relight()

func interact():
	if ph == "helm" and near is Dictionary and str(near.get("kind", "")) == "read":
		g.comms.clear()
		read_t = 0.0
		return
	super()

func update_near():
	super()
	if dead:
		return
	var free: bool = near == null or str(near.get("kind", "")) == "exit"
	if ph == "kneel" and near is Dictionary and str(near.get("kind", "")) == "read":
		near = null
		prompt = ""
	elif ph == "helm" and read_i > 0 and free and player.p.distance_to(helm_at()) < 200.0:
		near = {"kind": "read"}
		prompt = g.controls.prompt("interact") + (" Listen on" if read_i < READ.size() else " What now?")
	elif ph == "ask" and wait <= 0.0 and free and g.wfinale.asker != "" and player.p.distance_to(helm_at()) < 200.0:
		near = {"kind": "answer"}
		prompt = g.controls.prompt("interact") + " Answer %s" % str(_war().ask.who)

func goal_prompt(q: Dictionary) -> String:
	if working:
		return "%s  %d%%" % ["Cutting" if str(q.k) == "chain" else "Swinging it round", int(100.0 * float(q.t) / work_t())]
	return g.controls.prompt("interact") + (" Cut %s (hold still)" if str(q.k) == "chain" else " Work %s (hold still)") % str(q.name)

func exit_prompt() -> String:
	return g.controls.prompt("interact") + (" Out to your ship" if ph == "out" else " Leave (what you have cut stays cut)")

func objective_text() -> String:
	var far := func(q): return int((q.p as Vector2).distance_to(player.p) / 10.0)
	match ph:
		"in":
			if not bool(goals[0].done):
				return "Cut the chain made fast up in the container yard: %d m. Mind the shadows, the cranes are dropping things" % far.call(goals[0])
			if not bool(goals[1].done):
				return "Work the crane beside the old ship, and clear the foundry's door: %d m" % far.call(goals[1])
			return "The foundry is open, at the far end of Scrap Row"
		"boss":
			return "Beat %s. %s" % [str(sketh.name), ["Shoot the gold rings on her claw and hammer", "Shoot the steam vents on her back, and keep off the plates", "Get her to charge into a water tower"][duel.phase]]
		"kneel":
			return "Cut the last chain, at the winch"
		"helm":
			return "Go to the old ship in the dry dock" if read_i == 0 else "Look at the wheel"
		"ask":
			return "Listen to %s" % str(_war().ask.who)
	return "Back to your ship at the harbour: %d s%s" % [ceili(fuse), "" if lured() else ". They want her back"]

func score_scene() -> Array:
	if ph == "helm":
		return [str(_war().score.held), 0]
	return super()

# --------------------------------------------------------------------- light

func light_mood() -> String:
	return "lockdown" if ph == "out" and not lured() else "cave"

func _lit() -> float:
	return 0.0 if not bool(goals[2].done) else 1.0

func lamp_light(i: int, p: Vector2) -> Array:
	if ph == "out" and not lured() and i % 2 == 0:
		return [InteriorLight.RED, 1.0, 4.0]
	var c: Array = LAMP.rust
	return [c[0] if i % 3 != 1 else c[1], 1.15, 4.0 if floor_rise(p) < 10.0 else 3.4]

func edge_light(_q: Vector2i) -> Array:
	return [GLOW.rust, 0.16]

func paint_light(lm):
	lm.pool(ship_p + Vector2(0, 30), T * (6.0 + 5.0 * _lit()), SONG_L.lerp(Color(1.0, 0.86, 0.6), 0.5 * _lit()), 0.45 + 0.6 * _lit())
	for q in goals:
		lm.pool(q.p, T * 3.2, Color(0.6, 0.95, 1.0) if bool(q.done) else FORGE_L, 0.9)
	lm.pool(at_deck((bs.heart as Rect2).get_center()), T * 9.0, FORGE_L, 0.5)
	lm.pool(exit_p, T * 3.4, Color(0.5, 1.0, 0.75), 0.9)

# ---------------------------------------------------------------------- draw

func draw_room(v):
	super(v)
	var none := Color(0, 0, 0, 1)
	for b in boxes:
		var p: Vector2 = b.p
		var u := float(b.t)
		var h := 0.0
		if u < DROP_T:
			h = 150.0 + 10.0 * sin(u * 7.0) if u < DROP_T - 0.28 else 150.0 * pow((DROP_T - u) / 0.28, 0.6)
		elif b.get("up", false):
			h = 130.0 * pow(u - DROP_T - DROP_STAY, 1.6)
		if visible_at(p, 90.0) and h < 190.0:
			v.put("vx_hands_box_%d" % int(b.k), p, 0.0, 1.0, none, h, p.y + 12.0)

func draw_heart(v):
	var none := Color(0, 0, 0, 1)
	var beat := 0.5 + 0.5 * sin(t * 2.0)
	var free: bool = goals[2].done
	if visible_at(ship_p, 260.0) and ship_z < 420.0:
		v.put("vx_sixth_ship", ship_p, PI, SHIP_SC, none, 4.0 + ship_z, ship_p.y + 24.0)
		v.add_light(ship_p + Vector2(0, 34), 46.0 + ship_z, 300.0, SONG_L.lerp(Color(1.0, 0.8, 0.55), beat * 0.5), 0.3 + (1.0 + 0.3 * beat if free else 0.12 * beat) + (1.0 if ship_z > 0.0 else 0.0))
		for i in range(4):
			var p := ship_p + Vector2(-96.0 + 62.0 * i, 0.0)
			var off_: bool = free or bool(goals[0].done) and i % 2 == 1
			if off_:
				v.put("vx_hands_lash_cut", p, 0.0, 0.9, none, 0.0, ship_p.y - 60.0)
			else:
				v.put("vx_hands_lash", p, 0.0, 0.9, none, 0.0, ship_p.y + 25.0 + i * 0.1)
		if ship_z > 0.0:
			for i in range(5):
				var p := ship_p + Vector2(-110.0 + 55.0 * i, 20.0)
				v.add_light(p, 6.0, 90.0, SONG_L, 1.3)
				if i % 2 == 0:
					Energy.puff(v, p, fposmod(t * 0.9 + i * 0.3, 1.0), 1.6, v.energy(SONG_L), ship_z * 0.4, p.y + 40.0)
		if free:                       # who is up there, by the wheel
			var w := ship_p + Vector2(40, 6)
			var z := HELM_UP + ship_z
			v.put("vx_hands_helm", w, PI, 0.9, none, z, ship_p.y + 26.0)
			Oruun.put(v, Oruun.in_role("singer", "elder"), Oruun.pose(0.0, false, false), w + Vector2(-26, -2), 0.3, z, ship_p.y + 26.1)
			if outcome != 0:
				Cast.draw(v, "kell", w + Vector2(24, 0), PI - 0.3, z, ship_p.y + 26.2)
			v.add_light(w + Vector2(0, 12), z + 24.0, 90.0, Color(1.0, 0.82, 0.5), 1.4)

func draw_veil(v, w: Dictionary):
	if veil_k > 0.05:
		v.put("vx_hands_stack", w.p, float(w.a), 1.0, Color(0, 0, 0, 1), (1.0 - veil_k) * 190.0, (w.p as Vector2).y + 3.0)

func draw_goal(v, q: Dictionary):
	var last := is_same(q, goals[2])
	var p: Vector2 = (q.p as Vector2) + (Vector2(-22, 0) if last else Vector2(0, -24))
	var none := Color(0, 0, 0, 1)
	var m := ("vx_hands_winch_%d" if str(q.k) == "chain" else "vx_hands_lever_%d") % int(bool(q.done))
	v.put(m, p, 0.0 if last else PI * 0.5, 1.0, none, 0.0, p.y + 8.0)
	var k := float(q.t) / work_t()
	v.add_light(p + Vector2(0, 22), 30.0 + floor_rise(p), 120.0, Color(0.6, 0.95, 1.0) if q.done else FORGE_L, 0.8 + 0.3 * sin(t * (3.0 + 6.0 * k)))

func draw_fx():
	super()
	for b in boxes:
		if float(b.t) >= DROP_T:
			continue
		var u := float(b.t) / DROP_T
		var c: Vector2 = (b.p as Vector2) - Vector2(0, floor_rise(b.p) * vox.view_tan)
		var r := Rect2(c - DROP_BOX * 0.5 * (0.5 + 0.5 * u), DROP_BOX * (0.5 + 0.5 * u))
		fx_node.draw_rect(r, Color(0.02, 0.01, 0.0, 0.25 + 0.4 * u))
		fx_node.draw_rect(Rect2(c - DROP_BOX * 0.5, DROP_BOX), Color(1.0, 0.45, 0.2, 0.25 + 0.5 * u), false, 1.4)

func place_word(on_the_way: bool) -> String:
	return "the chained ship" if on_the_way else "the foundry"

func feed_suit():
	if ph != "helm":
		super()
		return
	ph = "kneel"
	super()
	ph = "helm"
	if suit != null:
		suit.set_place(str(mission.name), "%s  ·  the old ship" % str(mission.site))
