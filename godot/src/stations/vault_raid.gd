extends "res://src/stations/heart_raid.gd"
## Aboard the Steadfast Accord in the last battle of the war against the Concord
## (scene mode "vault"; tools/content_act3.py "patient_light"). In at the harbour
## mouth and up her main street, from the gatehouse to the vault at the far end,
## where the Patient Light is locked in. What it shares with the Vharr's ship
## (the waves, the card, the run out) is heart_raid.gd's.
##
##   in      two locks hold the vault shut: one in the gunnery hall, one in the
##           war room up on the gallery. Each one brings more marines.
##   boss    Fleet Admiral Holt, alone with you behind the last doors
##           (onfoot/duel.gd, duels/holt.gd). Three tries.
##   kneel   beaten, not killed. She reads the file she never opened (READ), and
##           opens the case herself: nobody else has the right.
##   ask     the chapter's question.
##   out     `carry`: you have the lamp in your hand, and the Senate's own guard
##           want it back. `beacon`: it burns where it stands, and nobody lifts
##           a gun. Either way the ship goes behind you.

const VAULT := {"theme": "citadel", "kit": "white", "x0": 5, "x1": 110, "y0": 7, "y1": 46, "in": Vector2(100.5, 27.8), "from": Vector2(32.0, 27.0),
	"name": "The harbour mouth", "hall": "#8f98a4", "heart": Rect2(7, 20, 20, 15), "ship": Vector2(11.0, 26.9), "near": Vector2(33.0, 28.0),
	"sabotage": [["lock", "the gunnery lock", Vector2(63.0, 39.6)], ["lock", "the war room lock", Vector2(43.0, 11.0)], ["case", "the case", Vector2(11.0, 26.9)]],
	"posts": [["Harbour", 2], ["Gatehouse", 2], ["The Avenue", 4], ["Gallery", 3], ["War room", 2], ["Gun room 6", 2], ["The Vault", 0]]}
const CRACKERS := ["Josie Tarn", "Pell Harrow", "Little Sim"]
const BROOD := ["Third Claw", "Ninth Claw", "Broodless"]
const OPEN_T := 5.5
const OPEN_FAST := 2.4           # with people who do this for a living
const LIGHT_L := Color(1.0, 0.80, 0.42)
const HAZE := 1.6                # s the lights are out for them when a lock goes
const READ := ["read1", "read2", "read3"]

var read_i := 0
var read_t := 0.0
var gate_said := false

# ------------------------------------------------------------------- build

func piece() -> Dictionary:
	return VAULT

## The end of the avenue is walled off, the engine hall behind it is the vault,
## and the bridge over gun room three is the war room.
func prepare(src):
	src.clear(0, 0, 30, 22)
	src.clear(0, 35, 30, src.h)
	src.clear(0, 0, 30, 25)
	src.clear(0, 30, 30, src.h)
	src.octagon(7, 20, 27, 35, 2, 0.0, Plans.PLATE, "The Vault")
	src.rect(27, 25, 30, 30, 0.0, Plans.DARK, "Blast door")
	src.rect(36, 9, 50, 14, Plans.UP, Plans.DARK, "War room")

func skip(m: Array) -> bool:
	var q := Vector2(m[2], m[3])
	return super(m) or q.x < 31.0 or q.distance_to(Vector2(43.0, 11.0)) < 5.0

func _goals():
	for a in bs.sabotage:
		var p := at_deck(a[2])
		goals.append({"k": str(a[0]), "name": str(a[1]), "p": p, "t": 0.0, "done": false, "shut": false})
		if str(a[0]) == "lock":
			solids.append(Rect2(p + Vector2(-26, -34), Vector2(52, 18)))
			lamps.append(p + Vector2(0, 26))
	objective = {"kind": "warbase", "p": goals[0].p, "done": false, "taken": false}

## The vault's own doors, two deep across the way in.
func _veils():
	for x in [28, 29]:
		for y in range(25, 30):
			var p := at_deck(Vector2(x + 0.5, y + 0.5))
			var box := Rect2(p - Vector2(T, T) * 0.5, Vector2(T, T))
			veils.append({"p": p, "a": PI * 0.5, "box": box})
			solids.append(box)

func _dress_heart():
	solids.append(Rect2(ship_p - Vector2(26, 20), Vector2(52, 36)))
	for q in [Vector2(0, 90), Vector2(0, -90), Vector2(130, -110), Vector2(130, 110), Vector2(260, -110), Vector2(260, 110), Vector2(340, 0)]:
		lamps.append(ship_p + q)
	var r: Rect2 = bs.heart
	sketh = spawn_enemy(at_deck(r.get_center()), rooms.size() - 1, "")
	sketh.boss = true
	sketh.bare = true
	sketh.notice = 0.0
	sketh.name = g.story.speaker(str(_war().captain))
	sketh.line = str(_war().lines.sketh[2])
	duel.stage("holt", sketh, Rect2(at_deck(r.position), r.size * T))
	for y in range(25, 30):
		var p := at_deck(Vector2(27.5, y + 0.5))
		duel.gates.append({"p": p, "r": Rect2(p - Vector2(T, T) * 0.5, Vector2(T, T)), "a": PI * 0.5})
	if bool(mission.get("inside", {}).get("beaten", false)):
		duel.begin("won")             # you left her on her knees
		duel.b.after = "read"
		read_i = READ.size()
		sketh.hp = 1.0
		sketh_kneel()

func _war() -> Dictionary:
	return g.wfinale.def(str(mission.last))

## The last lock is not yours to open.
func _shut():
	goals[2].shut = true

func riders() -> Dictionary:
	if g.story.flag("bench_crackers"):
		return {"names": CRACKERS, "hp": 1.15, "folk": func(i): return Folk.armed(["jacket", "coat", "hoodie"][i], i + 11)}
	return {"names": BROOD, "hp": 1.9, "folk": func(i): return Folk.armed("dockhand", i + 7)}

func _brood_ride(a: Dictionary) -> bool:
	return str(a.name) in BROOD

func sings() -> bool:
	return false

func work_t() -> float:
	return OPEN_FAST if g.story.flag("bench_crackers") else OPEN_T

# --------------------------------------------------------------- the locks

func _freed(q: Dictionary):
	q.done = true
	q.on = false
	_shut()
	shake = maxf(shake, 0.6)
	for i in range(7):
		sparks.append({"p": (q.p as Vector2) + Vector2(-24 + 8 * i, -14), "t": 0.5, "col": LIGHT_L})
	g.audio.play("hangar_door", Vector2.ZERO, -2.0)
	g.audio.play("clamp", Vector2.ZERO)
	for e in enemies:                      # the lights go out, all down the street
		if not e.dead and not is_same(e, sketh):
			e.shocked = maxf(float(e.get("shocked", 0.0)), HAZE)
	if cuts() >= 2:
		_open_way()
	if lmap != null:
		relight()

func _finish(q: Dictionary):
	work = {}
	_freed(q)
	say("cut%d" % cuts())
	_mags()
	_wave(int(WAVE[cuts() - 1]) + tier_n() / 3, q.p)
	_keep()

# ---------------------------------------------------------------- the vault

func _heart_near(p: Vector2) -> bool:
	return duel.on() and (duel.box as Rect2).grow(-14.0).has_point(p)

func step_mission(dt: float):
	super(dt)
	if dead or leaving:
		return
	if ph == "in" and cuts() >= 2 and not gate_said and player.p.distance_to(gate_at()) < 190.0:
		gate_said = true
		say("gate")
	if ph == "kneel":
		_read(dt)

## Where the last doors are.
func gate_at() -> Vector2:
	return at_deck(Vector2(28.5, 27.5))

## Their people stay outside, on their captain's orders.
func _boss():
	ph = "boss"
	for e in enemies:
		if e.dead or is_same(e, sketh):
			continue
		e.state = "patrol"
		e.hunt = false
		if (duel.box as Rect2).grow(T * 3.0).has_point(e.p):
			e.p = clear_spot(at_deck(Vector2(rng.randf_range(36.0, 44.0), rng.randf_range(26.0, 30.0))))
	bullets = bullets.filter(func(b): return bool(b.player))
	relight()

func _fight(_dt: float):
	stage = duel.phase + 1

func hurt_enemy(e: Dictionary, dmg: float, from: Vector2, blast := false, mine := true):
	if not duel.owns(e):
		super(e, dmg, from, blast, mine)
		return
	dmg = duel.hurt(dmg, from, blast)
	if dmg < 0.0 or ph != "boss":
		return
	e.hp = maxf(1.0, float(e.hp) - dmg)
	e.hit = 1.0
	feel.hit(e, from, dmg, duel.glance, blast, mine)
	if float(e.hp) <= 1.0:
		_beaten()

func _beaten():
	duel.over()
	read_i = 0
	read_t = 5.0
	super()
	relight()

func die():
	if dead or might.fall() or duel.fall():
		return
	super()

## The file, a page at a time. When it is read she opens the case.
func _read(dt: float):
	read_t -= dt
	if read_t > 0.0:
		return
	if read_i < READ.size():
		duel.b.after = "read"
		say(READ[read_i])
		read_t = 1.2 + _long(READ[read_i])
		read_i += 1
		return
	duel.b.after = "stand"
	goals[2].done = true
	shake = maxf(shake, 0.4)
	g.audio.play("light_on", Vector2.ZERO)
	pulses.append({"p": ship_p, "t": 0.0, "r": 260.0, "kind": "shock"})
	ph = "ask"
	wait = 1.4 + _long("cut3")
	say("cut3")
	_keep()
	relight()

## s it takes to say it (ui/comms.gd).
func _long(key: String) -> float:
	return g.comms.length({"text": str(_war().lines[key][2])})

## Nobody makes you listen twice: on to the next page.
func interact():
	if ph == "kneel" and near is Dictionary and str(near.get("kind", "")) == "read":
		g.comms.clear()
		read_t = 0.0
		return
	super()

func update_near():
	super()
	if ph == "kneel" and not dead and read_i > 0 and (near == null or str(near.get("kind", "")) == "exit") and player.p.distance_to(duel.at) < 260.0:
		near = {"kind": "read"}
		prompt = g.controls.prompt("interact") + (" Next page" if read_i < READ.size() else " Let her open it")

func chose(i: int):
	super(i)
	if ph != "out":
		return
	duel.b.after = "stand"
	g.audio.play("light_on", Vector2.ZERO, 0.0)
	if i == 0:
		for e in enemies:
			if not e.dead and not is_same(e, sketh):
				e.shocked = 1.5
				e.state = "fight"

func goal_prompt(q: Dictionary) -> String:
	return "Opening  %d%%" % int(100.0 * float(q.t) / work_t()) if working else g.controls.prompt("interact") + " Open %s (hold still)" % str(q.name)

func exit_prompt() -> String:
	return g.controls.prompt("interact") + (" Out to your ship" if ph == "out" else " Leave (what you have opened stays open)")

func objective_text() -> String:
	match ph:
		"in":
			if cuts() >= 2:
				return "The vault is open, at the far end of the avenue"
			var q: Dictionary = {}
			for x in goals.slice(0, 2):
				if not bool(x.done) and (q.is_empty() or (x.p as Vector2).distance_to(player.p) < (q.p as Vector2).distance_to(player.p)):
					q = x
			return "Open the vault's two locks: %d of 2. Nearest: %s, %d m" % [cuts(), str(q.name), int((q.p as Vector2).distance_to(player.p) / 10.0)]
		"boss":
			return "Beat %s. %s" % [str(sketh.name), ["Break her sword arm: shoot it while it glows", "Shoot out the wall guns that glow. A blast door stops a broadside, once", "Shoot the dial while it glows. Only a blast door stops the Light"][duel.phase]]
		"kneel", "ask":
			return "Listen to %s" % str(sketh.name)
	return "Back to your ship at the harbour mouth: %d s%s" % [ceili(fuse), "" if lured() else ". They want the Light back"]

# -------------------------------------------------------------------- music

func score_scene() -> Array:
	var m: Dictionary = _war().score
	match ph:
		"in":
			return [str(m.heart), cuts()]
		"boss":
			return [str(m.boss), duel.phase] if duel.ph != "wait" else [str(m.heart), 2]
		"kneel", "ask":
			return [str(m.held), 0]
	return [str(m.breakaway), 0, maxf(0.0, 90.0 - float(RUN_T[outcome])) if outcome == 0 else 0.0]

# --------------------------------------------------------------------- light

func light_mood() -> String:
	return "lockdown" if ph == "out" and not lured() else "facility"

func _lit() -> float:
	return 0.0 if not goals[2].done else (1.0 if outcome != 0 else 0.25)

func lamp_light(i: int, p: Vector2) -> Array:
	if p.x < at_deck(Vector2(27, 0)).x:
		return [LAMP.concord[0].lerp(LIGHT_L, _lit()), 0.55 + 0.3 * _lit(), 4.4]
	if ph == "out" and not lured() and i % 2 == 0 or ph == "in" and i % 3 == 0:
		return [InteriorLight.RED, 1.0, 4.0]
	return [LAMP.concord[0] if i % 3 != 1 else LAMP.concord[1], 0.75, 4.0 if floor_rise(p) < 10.0 else 3.4]

func edge_light(_q: Vector2i) -> Array:
	return [(GLOW.concord as Color).lerp(LIGHT_L, _lit()), 0.16]

func paint_light(lm):
	lm.pool(ship_p + Vector2(0, 20), T * (4.0 + 7.0 * _lit()), LIGHT_L, 0.5 + 0.6 * _lit())
	for q in goals.slice(0, 2):
		lm.pool(q.p, T * 3.2, Color(0.6, 0.95, 1.0) if bool(q.done) else Color(1.0, 0.45, 0.35), 0.9)
	lm.pool(exit_p, T * 3.4, Color(0.5, 1.0, 0.75), 0.9)

# ---------------------------------------------------------------------- draw

## The case, and once it is open what was in it: on its plinth, or with you.
func draw_heart(v):
	var none := Color(0, 0, 0, 1)
	var open: bool = bool(goals[2].done) or duel.phase >= 2 and ph == "boss"
	if visible_at(ship_p, 200.0):
		if outcome != 0:
			v.put("vx_light_case_1" if open else "vx_light_case_0", ship_p, 0.0, 1.0, none, 0.0, ship_p.y + 4.0)
		else:
			v.put("vx_light_case_0", ship_p, 0.0, 1.0, none, 0.0, ship_p.y + 4.0)
		v.add_light(ship_p + Vector2(0, 26), 40.0, 260.0 if open else 110.0, LIGHT_L, (1.5 if open and outcome != 0 else 0.5) + 0.2 * sin(t * 2.1))
		if open and outcome != 0:
			Energy.orb(v, ship_p, 7.0 + sin(t * 3.0), v.energy(LIGHT_L), t, 34.0, ship_p.y + 6.0)
	if outcome == 1:                           # it burns, and the whole street sees it
		for i in range(2):
			var a := t * 0.7 + PI * i
			var f := Vector2.from_angle(a)
			var far := 40.0
			while far < 640.0 and floor_at(ship_p + f * far):
				far += 16.0
			var e_ := ship_p + f * far
			Energy.beam(v, ship_p + f * 24.0, e_, v.energy(LIGHT_L), t + i, 6.0, 34.0, "beam", maxf(ship_p.y, e_.y) + 2.0)
			for j in range(4):
				v.add_light(ship_p.lerp(e_, (j + 0.6) / 4.2), 30.0, 130.0, LIGHT_L, 1.8)
	elif outcome == 0 and not dead:
		var p: Vector2 = player.p + Vector2.from_angle(float(player.face) + 2.0) * 13.0
		v.put("vx_light_lamp", p, t * 0.4, 1.0, none, floor_rise(p) * 0.0 + 14.0 + sin(t * 2.0), p.y + 1.0)
		v.add_light(p + Vector2(0, 6), 26.0 + floor_rise(p), 260.0, LIGHT_L, 1.7 + 0.2 * sin(t * 5.0))

func draw_veil(v, w: Dictionary):
	v.put("vx_light_door", w.p, float(w.a), 1.0, Color(0, 0, 0, 1), (1.0 - veil_k) * 70.0, (w.p as Vector2).y + 3.0)

func draw_goal(v, q: Dictionary):
	if str(q.k) != "lock":
		return
	var p: Vector2 = (q.p as Vector2) + Vector2(0, -24)
	var none := Color(0, 0, 0, 1)
	var k := float(q.t) / work_t()
	v.put("vx_light_lock_open" if q.done else "vx_light_lock", p, PI * 0.5, 1.0, none, 0.0, p.y + 8.0)
	v.add_light(p + Vector2(0, 22), 30.0 + floor_rise(p), 120.0, Color(0.6, 0.95, 1.0) if q.done else Color(1.0, 0.5, 0.35).lerp(LIGHT_L, k), 0.8 + 0.3 * sin(t * (3.0 + 6.0 * k)))

## The Vharr's own are drawn as what they are.
func draw_ally(v, a: Dictionary):
	if not _brood_ride(a):
		super(v, a)
		return
	var f := "_down" if a.down else ("_w%d" % posmod(int(float(a.walk) / 11.0), 4) if a.moving else "_f0")
	v.put("vx_vh_gunner" + f, a.p, float(a.face), 1.0, Color(0, 0, 0, 1), 0.0, (a.p as Vector2).y + 0.1)
	v.add_light(a.p, 24.0 + floor_rise(a.p), 60.0, Color(1.0, 0.4, 0.42), 0.8)
	if a.down:
		v.put("vx_act_cross", a.p, t * 1.6, 0.8, Color(0, 0, 0, 1), 22.0, (a.p as Vector2).y + 0.2)

## What the heart of this ship is called: on the way to it, and once you are in.
func place_word(on_the_way: bool) -> String:
	return "its vault" if on_the_way else "the vault"

func feed_suit():
	super()
	if suit != null:
		suit.set_place(str(mission.name), "%s  ·  %s" % [str(mission.site), {"in": "find the way to %s" % place_word(true), "boss": place_word(false), "kneel": place_word(false), "ask": place_word(false), "out": "%d s" % ceili(maxf(0.0, fuse))}[ph]])
