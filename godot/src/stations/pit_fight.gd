extends "res://src/stations/warbase_raid.gd"
## A fight in the pit of the Last Call (careers/pit.gd, scene mode "pit"): the
## ballroom amidships of the deck you walk aboard (lair_plans.gd "liner"), the
## gate shut behind you, blocks on the sand to stand behind and the gallery
## full. One name off the ladder against you, then back to the doorman.
##
##   call   the bell hasn't gone: nobody moves (CALL_T)
##   fight  until one side is down
##   won, lost   the crowd has its say, then the gate opens (OVER_T)
##
## Losing here is not dying: die() ends the fight and nothing else. A fighter
## can have a trick (pit.gd FIGHTERS): "dark" the lights go out twice,
## "charge" runs you down, "friends" two doormen come over the rail.

const Lair := preload("res://src/stations/lair_plans.gd")
const PIECE := {"theme": "pit", "kit": "den", "x0": 53, "x1": 74, "y0": 13, "y1": 32, "in": Vector2(63.0, 27.0), "from": Vector2(63.0, 18.6), "name": "The gate", "hall": "#3a3040",
	"posts": [["The Pit", 0]]}
const MID := Vector2(63.0, 22.6)
const CALL_T := 3.4
const OVER_T := 3.6
const DARK_AT := [0.72, 0.36]    # of her health, when the lights go
const DARK_T := 6.5
const RUSH_GAP := 4.6
const RUSH_WIND := 0.55          # he puts his head down first
const RUSH_T := 0.62
const RUSH_V := 360.0
const RUSH_DMG := 26.0
const SEATS := 26
const LIGHT := Color(1.0, 0.88, 0.72)
const RED_L := Color(1.0, 0.16, 0.2)

var bout := "call"
var bout_t := 0.0
var fi := 0
var fd: Dictionary = {}
var rivals: Array = []
var crowd: Array = []            # {who, p, face, seed}
var cheer := 0.0
var dark_t := 0.0
var darks := 0
var helped := false
var paid := {}
var mid := Vector2.ZERO

func deck_id() -> String:
	return "liner"

func whole_plan() -> Dictionary:
	return Lair.plan(deck_id())

func piece() -> Dictionary:
	return PIECE

## Only the ballroom: the sand, the way in and the gallery over them.
func prepare(src):
	for y in range(src.h):
		for x in range(src.w):
			if not src.place(x, y) in ["The Pit", "The Fighters' Gate", "The Gallery"] or (src.place(x, y) == "The Gallery" and Vector2(x + 0.5, y + 0.5).distance_to(MID) > 9.6):
				src.clear(x, y, x + 1, y + 1)

func build():
	fi = int(opts.get("fighter", 0))
	fd = g.pit.FIGHTERS[fi]
	mid = at_deck(MID)
	alarm = true                 # nobody here is hiding from anybody
	super()
	player.p = exit_p
	player.face = -PI * 0.5
	aim = Vector2.UP

func _dress():
	# the gate, down behind you
	var gp := at_deck(Vector2(63.0, 31.4))
	props.append(["vx_ld_gate", gp, 0.0, RUST_SLOT, 0.0, gp.y])
	var rp := at_deck(Vector2(63.0, 28.7))
	props.append(["vx_ld_rope", rp, 0.0, RUST_SLOT, 0.0, rp.y])
	solids.append(Rect2(at_deck(Vector2(60.5, 28.5)), Vector2(5.0, 3.5) * T))
	for q in [[-3.1, -1.5, 0], [3.0, 0.2, 1], [-1.9, 2.3, 1], [1.5, -2.9, 0]]:
		var p := at_deck(MID + Vector2(q[0], q[1]))
		props.append(["vx_ld_block_%d" % q[2], p, 0.0, RUST_SLOT, 0.0, p.y])
		covers.append(Rect2(p - Vector2(28, 11), Vector2(56, 22)))
	for q in [Vector2(56.6, 17.2), Vector2(69.6, 17.2), Vector2(56.6, 27.2), Vector2(69.4, 27.2)]:
		var p := at_deck(q)
		if tiles.has(Vector2i(p / T)):
			props.append(["vx_ld_mast", p, 0.0, RUST_SLOT, 0.0, p.y])
	# everyone who paid to get in: at the rail, and on the seats behind it
	var r := RandomNumberGenerator.new()
	r.seed = 90 + fi
	for i in range(SEATS):
		var a := i * TAU / SEATS + 0.1
		var p := at_deck(MID + Vector2.from_angle(a) * Vector2(7.0, 6.5))
		if tiles.has(Vector2i(p / T)) and floor_rise(p) > 20.0 and r.randf() < 0.9:
			crowd.append({"who": Folk.make(["blazer", "town", "jacket", "coat", "town"][r.randi() % 5], r.randi() % 9999), "p": p, "face": (mid - p).angle(), "seed": r.randf() * TAU})
	for i in range(8):
		var a := i * TAU / 8 + 0.4
		var p := at_deck(MID + Vector2.from_angle(a) * Vector2(8.2, 7.9))
		if tiles.has(Vector2i(p / T)) and sin(a) < 0.5:
			props.append(["vx_ld_stand_%d" % (i % 2), p, 0.0, RUST_SLOT, 0.0, p.y])
	lamps.append(mid)

func _goals():
	objective = {"kind": "pit", "p": mid, "done": false, "taken": false}

func _guards():
	var n: int = fd.who.size()
	for i in range(n):
		var w: Array = fd.who[i]
		var e := _fighter(at_deck(Vector2(63.0 + (i - (n - 1) * 0.5) * 2.6, 18.6)), str(w[0]), str(w[1]), str(w[2]))
		var k: float = float(fd.hp)
		e.hp = (float(foe.hp) * 4.0 + 60.0 * tier_n()) * k
		e.max_hp = e.hp
		e.dmg = float(foe.dmg) * float(td().dmg) * 1.8 * float(fd.dmg)
		for q in ["rate", "range", "speed"]:
			e[q] = float(fd[q])
		rivals.append(e)

func _fighter(p: Vector2, nm: String, set_: String, gun: String) -> Dictionary:
	var e := spawn_enemy(p, 0, "")
	e.name = nm
	e.outfit = {"helmet": set_, "torso": set_, "legs": set_, "pack": "", "guns": [{"key": gun}], "gun": 0}
	e.gun = gun
	e.notice = 1.0
	e.face = PI * 0.5
	e.rush = RUSH_GAP
	return e

func spawn_allies():
	if not dark.is_empty():
		dark.on = false          # the sand is lit; L puts your own light on

# --------------------------------------------------------------- the fight

func step_player(dt: float):
	if bout == "fight":
		super(dt)
		return
	player.moving = false
	player.aim = false

func step_enemy(e: Dictionary, dt: float):
	if bout != "fight":
		e.moving = false
		return
	if str(fd.get("trick", "")) == "charge" and is_same(e, rivals[0]) and _rush(e, dt):
		return
	_circle(e, dt)
	super(e, dt)

## Nobody holds a corner in here: they keep the distance their gun likes and
## keep going round you, with a block to duck behind while they load.
func _circle(e: Dictionary, dt: float):
	e.flank = 99.0               # foe_tactics.gd leaves where they stand to this
	e.ran = true
	e.hunt = true
	e.go_t = float(e.get("go_t", 0.0)) - dt
	var loading := float(e.get("load", 0.0)) > 0.0
	if float(e.go_t) > 0.0 and loading == bool(e.get("ducked", false)):
		return
	e.ducked = loading
	e.go_t = rng.randf_range(1.0, 2.2)
	if loading:
		e.to = cover_spot(e)
		return
	var want := clampf(float(e.range) * 0.55, 70.0, 150.0)
	var a: float = ((e.p as Vector2) - (player.p as Vector2)).angle()
	var best: Vector2 = e.p
	var bv := -INF
	for k in range(14):
		var q: Vector2 = player.p + Vector2.from_angle(a + rng.randf_range(-1.3, 1.3)) * want * rng.randf_range(0.8, 1.25)
		if not on_sand(q) or blocked(q, 8.0):
			continue
		var v := -absf(q.distance_to(e.p) - 60.0) * 0.01 + (1.0 if los(q, player.p) else 0.0) + rng.randf() * 0.3
		for o in enemies:
			if not is_same(o, e) and not o.dead and q.distance_to(o.p) < 50.0:
				v -= 0.6
		if v > bv:
			bv = v
			best = q
	e.to = best if bv > -INF else mid

func on_sand(p: Vector2) -> bool:
	return gr.place(floori(p.x / T), floori(p.y / T)) in ["The Pit", "The Fighters' Gate"]

## Head down, a breath, then across the sand in a straight line. A block or
## the wall stops him, and he has to get up again.
func _rush(e: Dictionary, dt: float) -> bool:
	e.rush = float(e.rush) - dt
	var left := float(e.rush)
	if left > 0.0 or float(e.get("stagger", 0.0)) > 0.0:
		return false
	var d: Vector2 = player.p - (e.p as Vector2)
	if left > -RUSH_WIND:
		if not e.has("rush_a"):
			if d.length() < 60.0 or d.length() > 330.0:
				e.rush = 0.8
				return false
			e.rush_a = d.angle()
			g.audio.play("alert", Vector2.ZERO, -10.0)
		e.face = turn(float(e.face), d.angle(), dt, 7.0)
		e.rush_a = float(e.face)
		e.moving = false
		return true
	var step := Vector2.from_angle(float(e.rush_a)) * RUSH_V * dt
	var was: Vector2 = e.p
	e.p = move(e.p, step, 7.0)
	e.moving = true
	e.walk = float(e.walk) + dt * 3.0
	var hit := d.length() < 26.0 and float(player.roll) <= 0.0
	if hit:
		hurt_player(RUSH_DMG, was)
		player.p = move(player.p, step.normalized() * 34.0, 6.0)
		shake = maxf(shake, 1.0)
		cheer = 1.6
	var stopped: bool = (e.p as Vector2).distance_to(was) < step.length() * 0.4
	if stopped:
		e.stagger = 1.3
		shake = maxf(shake, 0.7)
		g.audio.play("break", Vector2.ZERO, -6.0)
	if hit or stopped or left < -RUSH_WIND - RUSH_T:
		e.rush = RUSH_GAP
		e.erase("rush_a")
	return true

func hurt_enemy(e: Dictionary, dmg: float, from: Vector2, blast := false, mine := true):
	if bout != "fight":
		return
	super(e, dmg, from, blast, mine)
	cheer = maxf(cheer, 0.5)
	if not is_same(e, rivals[0]) or bool(e.dead):
		return
	var k := float(e.hp) / float(e.max_hp)
	match str(fd.get("trick", "")):
		"dark":
			if darks < DARK_AT.size() and k < float(DARK_AT[darks]):
				darks += 1
				dark_t = DARK_T
				g.audio.play("clamp", Vector2.ZERO)
				g.notify("Somebody has put the lights out", Color("#ff6b7a"))
				_lights()
		"friends":
			if not helped and k < 0.5:
				helped = true
				for s in [-1.0, 1.0]:
					var d := _fighter(at_deck(MID + Vector2(s * 4.6, -1.6)), "Doorman", "brace", "pistol")
					d.hp = float(foe.hp) * 1.5 + 20.0
					d.max_hp = d.hp
					d.state = "fight"
				g.notify("Two of his doormen have come over the rail", Color("#ff6b7a"))
				cheer = 2.0

## Nobody searches anybody on the sand.
func leave_body(e: Dictionary):
	sparks.append({"p": e.p, "t": 0.6, "col": Color(1.0, 0.6, 0.3)})
	cheer = 2.4

## Down, not dead.
func die():
	if dead:
		return
	dead = true
	player.hp = 0.0
	close_loot()
	_over("lost")

func medpen() -> bool:
	g.notify("No pens in the pit. Their doctor is good", Color("#ffcf4a"))
	return false

func grenade() -> bool:
	g.notify("No grenades. It upsets the front row", Color("#ffcf4a"))
	return false

func _step_alarm(_dt: float):
	pass

func raise_alarm():
	pass

func step_mission(dt: float):
	bout_t += dt
	cheer = maxf(0.0, cheer - dt)
	if dark_t > 0.0:
		dark_t -= dt
		if dark_t <= 0.0:
			_lights()
	match bout:
		"call":
			if bout_t >= CALL_T:
				bout = "fight"
				bout_t = 0.0
				for e in enemies:
					e.state = "fight"
				g.audio.play("contract", Vector2.ZERO)
				cheer = 1.2
				g.comms.say(str(rivals[0].name), "The pit", str(fd.line), RED_L, true)
		"fight":
			if not dead and rivals.all(func(e): return e.dead):
				_over("won")
	music_heat = 3.0 if bout == "fight" else 1.0

func _process(dt: float):
	super(dt)
	if bout in ["won", "lost"] and bout_t >= OVER_T:
		leave()

## You and whoever is nearest you, both in the picture.
func frame_on(focus: Vector2) -> Vector2:
	var best := Vector2.INF
	for e in enemies:
		if not e.dead and (best == Vector2.INF or (e.p as Vector2).distance_to(player.p) < best.distance_to(player.p)):
			best = e.p
	return focus.lerp(best - Vector2(0, floor_rise(best) * vox.view_tan), 0.42) if best != Vector2.INF else focus.lerp(mid, 0.25)

func wide() -> float:
	return 0.8

func _over(how: String):
	bout = how
	bout_t = 0.0
	dark_t = 0.0
	bullets.clear()
	objective.done = how == "won"
	paid = g.pit.settle(fi, how == "won", float(opts.get("purse", 0.0)), float(opts.get("stake", 0.0)))
	for e in enemies:
		if not e.dead:
			e.state = "patrol"
	cheer = OVER_T
	_lights()
	g.audio.play("discover" if how == "won" else "break_big", Vector2.ZERO, -4.0)

func check_objective():
	pass

func update_near():
	near = null
	prompt = ""

func interact():
	if bout in ["won", "lost"] and bout_t > 0.8:
		leave()

## Back up the tunnel to the doorman. Their doctor has had a look at you.
func leave():
	if leaving:
		return
	leaving = true
	close_loot()
	var back: Dictionary = opts.get("back", {})
	var ok: bool = g.scenes.transition("fade", "THE LAST CALL", func():
		g.scenes._unmount()
		if not back.is_empty():
			back["at_pit"] = true
			g.exchange.step_in(back))
	if not ok:
		leaving = false

func objective_text() -> String:
	match bout:
		"call":
			return "Wait for the bell"
		"won":
			return "%s can't stand up. That's the fight" % str(fd.name)
		"lost":
			return "You can't stand up. That's the fight"
	return "Put %s down" % str(fd.name)

# -------------------------------------------------------------------- light

## The floor is a picture with its light in it: a new one when that changes.
func _lights():
	if lmap == null:
		return
	relight()
	if floor_layer != null and baked_scale != Vector2.ZERO:
		floor_layer.bake(baked_scale, vox.view_tan)

func light_mood() -> String:
	return "cave"

func lamp_light(_i: int, _p: Vector2) -> Array:
	return [RED_L, 0.5, 5.0] if dark_t > 0.0 else [LIGHT, 0.95, 6.8]

func edge_light(q: Vector2i) -> Array:
	return [RED_L, 0.3] if floor_rise((Vector2(q) + Vector2(0.5, 0.5)) * T) < 10.0 else []

func paint_light(lm):
	for i in range(8):
		lm.pool(mid + Vector2.from_angle(i * TAU / 8) * Vector2(7.6, 7.2) * T, T * 3.0, RED_L, 0.55)
	if dark_t <= 0.0:
		for s in [Vector2(-60, -40), Vector2(60, -40), Vector2(-60, 50), Vector2(60, 50)]:
			lm.pool(mid + s, T * 3.4, LIGHT, 0.22)

# --------------------------------------------------------------------- draw

func draw_room(v):
	super(v)
	var up := cheer > 0.0
	for c in crowd:
		if not visible_at(c.p, 40.0):
			continue
		var b := 0.0
		if up:
			b = maxf(0.0, sin(t * 9.0 + float(c.seed))) * 3.0
		Folk.draw(v, c.who, c.p, c.face, b, (c.p as Vector2).y + 0.1, 0.0, false, "talk%d" % (int(t * 5.0 + float(c.seed)) % 2) if up else Folk.doing(c.who, "watch", t))
	if dark_t <= 0.0:
		v.add_light(mid, 120.0, 210.0, LIGHT, 1.0)

func draw_fx():
	super()
	for e in rivals:
		if e.has("rush_a") and not e.dead:
			var a: Vector2 = (e.p as Vector2) - Vector2(0, floor_rise(e.p) * vox.view_tan)
			fx_node.draw_line(a, a + Vector2.from_angle(float(e.rush_a)) * 190.0, Color(1.0, 0.2, 0.2, 0.35), 14.0)

func draw_hud():
	super()
	var f: Font = g.ui.ui_bold if g.get("ui") != null and g.ui.get("ui_bold") != null else ThemeDB.fallback_font
	var vs := get_viewport_rect().size
	var w := vs.x
	var k := clampf(minf(w / 1600.0, vs.y / 900.0), 0.6, 2.0)
	var y := 64.0 * k
	for e in rivals:
		var bw := 420.0 * k / rivals.size() - (10.0 if rivals.size() > 1 else 0.0)
		var i: int = rivals.find(e)
		var x := w * 0.5 + (i - rivals.size() * 0.5) * (bw + 14.0 * k) + 7.0 * k
		hud.draw_string_outline(f, Vector2(x, y), str(e.name).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, int(19 * k), 6, Color(0, 0, 0, 0.8))
		hud.draw_string(f, Vector2(x, y), str(e.name).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, int(19 * k), Color("#e8f6ff"))
		hud.draw_rect(Rect2(x, y + 8 * k, bw, 8 * k), Color(0.02, 0.03, 0.05, 0.85))
		hud.draw_rect(Rect2(x, y + 8 * k, bw * clampf(float(e.hp) / float(e.max_hp), 0.0, 1.0), 8 * k), Color("#d2445c"))
	var big := ""
	var small := ""
	var col := Color("#e8f6ff")
	match bout:
		"call":
			big = str(fd.name).to_upper() if bout_t < CALL_T - 1.0 else "FIGHT"
			small = "Fight %d of %d" % [fi + 1, g.pit.FIGHTERS.size()] if bout_t < CALL_T - 1.0 else ""
		"won":
			big = "CHAMPION OF THE PIT" if bool(paid.get("first", false)) and g.pit.champion() else "YOU WIN"
			small = "+%s CR" % g.fmt(float(paid.get("cr", 0.0)))
			col = Color("#8fe0c0")
		"lost":
			big = "YOU LOSE"
			small = "Their doctor will see you now" + ("" if float(opts.get("stake", 0.0)) <= 0.0 else ". %s CR to the house" % g.fmt(float(opts.stake)))
			col = Color("#ff8a96")
	if big == "":
		return
	var h := vs.y * 0.3
	for q in [[big, 58, h, col], [small, 22, h + 36 * k, Color("#c4d4e0")]]:
		var sz := int(float(q[1]) * k)
		var tw := f.get_string_size(q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		hud.draw_string_outline(f, Vector2((w - tw) * 0.5, q[2]), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 12, Color(0, 0, 0, 0.7))
		hud.draw_string(f, Vector2((w - tw) * 0.5, q[2]), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, sz, q[3])

func feed_suit():
	super()
	if suit != null:
		suit.set_place("The pit", "The Last Call  ·  no pens, no grenades")
