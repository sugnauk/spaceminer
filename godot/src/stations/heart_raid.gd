extends "res://src/stations/warbase_raid.gd"
## Aboard an enemy mothership in the last battle of a final chapter (scene mode
## "heart"; galaxy/war_finale.gd sends you in and takes the answer out). It is the
## harbour deck you could walk as a guest, from the mouth to the heart, with a
## fight on it. DECKS has one entry per mothership that has such an ending; the
## Vharr one holds the sixth ship (tools/content_act3.py "sixth_ship").
##
##   in      two bindings hold the heart shut, one up on the shelf and one in
##           the hatchery. Each you cut frees some of the singers: everyone
##           aboard is dazed for a moment, the light turns, and more come.
##           With both gone they sing a short note every SING s for you.
##   boss    the captain, at the heart. Three stages (_stage()). Roots burst
##           under your feet, and a ring runs out from the last binding: roll
##           through it. In the last stage the singers hold them still at times.
##   kneel   beaten. Cut the last binding.
##   ask     the chapter's question, on the card every decision is made on.
##   out     FUSE s to get back to your ship. `home`: she lifts out of the hall
##           and everything aboard comes after you. `lure`: they only listen, and
##           the singers walk out with you. The floor goes behind you (front()).
## What is cut stays cut if you leave or go down (the event's `inside`).
## The Concord's ship has a vault instead: vault_raid.gd, built on this.

const Oruun := preload("res://src/stations/oruun.gd")
const Finale := preload("res://src/stations/site_finale.gd")
const Scars := preload("res://src/onfoot/floor_scars.gd")

const DECKS := {
	"vharr": {"theme": "hive", "kit": "hive", "x0": 14, "x1": 108, "y0": 7, "y1": 46, "in": Vector2(100.5, 27.8), "from": Vector2(24.0, 27.0),
		"name": "The Maw", "hall": "#4a3458", "heart": Rect2(21.5, 13.5, 19.0, 17.0), "ship": Vector2(31.0, 17.0),
		"sabotage": [["root", "the roots on the upper shelf", Vector2(52.5, 17.4)], ["root", "the roots in the hatchery", Vector2(30.6, 38.8)], ["root", "the last roots", Vector2(31.0, 21.4)]],
		"posts": [["The Maw", 2], ["The Throat", 2], ["Feeding cavern", 3], ["Upper shelf", 2], ["Hatchery", 2], ["The Heart", 0]]}}
const CUTTERS := ["Dagny Brack", "Ott Rusk", "Fen Calloway"]
const CUT_T := 5.0
const CUT_FAST := 2.4            # with a scrapper's torches
const SHIP_SC := 0.66
const DAZE := 5.0                # s they stand dazed when a binding goes
const SING := [24.0, 13.0]       # s between the singers' notes: before the captain's last stage, and in it
const NOTE := 2.6                # s a note holds them
const WAVE := [5, 7]             # who comes after each binding
const HP := [1150.0, 230.0]      # the captain's health: base, per tier
const SCAR_DUST := Color("#9a7f78")
const CALM := 1.4
const SPEC := [4.2, 3.4, 2.8]    # s between the captain's strikes, by stage
const ROOT_T := 0.9
const ROOT_R := 30.0
const ROOT_DMG := 34.0
const RING_V := 185.0
const RING_W := 13.0
const RING_DMG := 30.0
const RUN_T := [80.0, 105.0]     # s to get out, by ending
const FRONT_WAIT := 14.0         # s before the floor starts to go
const FRONT_DPS := 42.0
const CHASE := 9.0               # s between those who come after you
const RED_L := Color(1.0, 0.26, 0.34)
const SONG_L := Color(0.45, 0.72, 1.0)
const FOLK := 8

var ph := "in"
var stage := 1
var sketh := {}
var calm := 0.0
var spec := 3.0
var hazards: Array = []          # {k: root|ring, p, t, r}
var sing_t := 0.0
var note_t := 0.0
var wait := 0.0
var outcome := -1
var chase_t := 4.0
var singers: Array = []          # {who, p, face, walk, moving}
var veils: Array = []            # {p, a, box}
var veil_k := 1.0
var ship_p := Vector2.ZERO
var ship_z := 0.0
var work := {}                   # what your hands are on (acts.gd _held)
var half_said := false
var ran := 0.0
var scars: Scars                 # the floor after a blow
var spikes: Array = []           # {p, t} standing for a moment after a strike

# ------------------------------------------------------------------- build

func deck_id() -> String:
	return "ship:" + side

func piece() -> Dictionary:
	return DECKS[side]

## The heart, wide enough for what is in it and the fight you have there, and a
## second way round to the hatchery.
func prepare(src):
	var h: Rect2 = bs.heart
	src.ellipse(h.get_center().x, h.get_center().y, h.size.x * 0.5, h.size.y * 0.5, 0.0, Plans.STREET, "The Heart")
	src.rect(36, 31, 47, 34, 0.0, Plans.DARK, "Hatchery")

func skip(m: Array) -> bool:
	var q := Vector2(m[2], m[3])
	if str(m[0]) == "core" or (bs.heart as Rect2).grow(0.5).has_point(q):
		return true
	return bs.sabotage.any(func(a): return q.distance_to(a[2]) < 3.0)

func build():
	ship_p = at_deck(bs.ship)
	super()
	_veils()
	_dress_heart()
	var was: Dictionary = mission.get("inside", {})
	for i in range(mini(2, int(was.get("cuts", 0)))):
		goals[i].done = true
	if bool(was.get("beaten", false)):
		ph = "kneel"
	if cuts() >= 2:
		_open_way()
	if not was.is_empty():
		_mags()               # nobody comes back in with nothing to shoot
	_shut()

## What stands in the heart: the old ship, and the light round her.
func _dress_heart():
	var box := Rect2(ship_p - Vector2(142, 36), Vector2(284, 66))
	solids.append(box)
	for q in [Vector2(-90, 60), Vector2(90, 60), Vector2(-130, 150), Vector2(130, 150), Vector2(0, 120), Vector2(-60, 220), Vector2(60, 220)]:
		lamps.append(ship_p + q)

## What the place at the end is called on the plan.
func heart_name() -> String:
	return str(bs.posts[-1][0])

func _goals():
	for a in bs.sabotage:
		var p := at_deck(a[2])
		goals.append({"k": str(a[0]), "name": str(a[1]), "p": p, "t": 0.0, "done": false, "shut": false})
		solids.append(Rect2(p + Vector2(-32, -36), Vector2(64, 22)))
	objective = {"kind": "warbase", "p": goals[0].p, "done": false, "taken": false}

## Skin grown across every way into the heart but their own.
func _veils():
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for q in tiles:
		if gr.place(q.x, q.y) != "The Heart":
			continue
		for d: Vector2i in dirs:
			var o: Vector2i = q + d
			if not tiles.has(o) or gr.place(o.x, o.y) in ["The Heart", "The Spine"]:
				continue
			var p := (Vector2(q) + Vector2(0.5, 0.5) + Vector2(d) * 0.5) * T
			var box := Rect2(p - Vector2(13, 13), Vector2(26, 26))
			veils.append({"p": p, "a": 0.0 if d.x == 0 else PI * 0.5, "box": box})
			solids.append(box)

## Which roots can be cut now.
func _shut():
	goals[2].shut = not ph in ["kneel"] or cuts() < 2

func cuts() -> int:
	return goals.filter(func(q): return bool(q.done)).size()

func _guards():
	for i in range(rooms.size()):
		if str(bs.posts[i][0]) == heart_name():
			continue
		for k in range(int(bs.posts[i][1]) + (int(td().extra) if i > 1 else 0)):
			for tries in range(30):
				var p := _in_place(i)
				if p.distance_to(player.p) > 230.0 and not blocked(p, 7.0):
					var e := spawn_enemy(p, i, "" if k == 0 else "?")
					e.notice = 0.0
					if bool(mission.get("inside", {}).get("beaten", false)):
						e.shocked = 9.0e5       # you beat their captain before you left
					break

## Whoever you chose to ride with you: {names, hp: times a hand's, folk}.
func riders() -> Dictionary:
	if g.story.flag("bench_cutters"):
		return {"names": CUTTERS, "hp": 1.15, "folk": func(i): return Folk.armed("dockhand", i + 7)}
	return {"names": Finale.MARINES, "hp": 1.7, "folk": func(i): return Folk.armed("officer", i + 7, 6)}

func spawn_allies():
	super()
	var who := riders()
	for i in range(3):
		var p: Vector2 = clear_spot(exit_p + Vector2(-40.0, -26.0 + 26.0 * i))
		var hp: float = g.roles.SQUAD_HP * float(who.hp)
		allies.append({"name": str(who.names[i]), "p": p, "hp": hp, "max_hp": hp, "face": PI, "walk": 0.0, "moving": false, "cool": 0.3 + 0.2 * i,
			"to": p, "down": false, "slot": allies.size(), "marine": true, "folk": who.folk.call(i)})
	g.wfinale.say(_event(), "land")
	if str(mission.get("at", "")) == "heart":
		for i in range(2):
			_freed(goals[i])
		player.p = clear_spot(at_deck(bs.get("near", Vector2(39.0, 26.0))))

func _event() -> Dictionary:
	return g.gevents.get_event(int(mission.ev))

func say(key: String):
	var e := _event()
	if not e.is_empty():
		g.wfinale.say(e, key)

func _keep():
	var e := _event()
	if not e.is_empty():
		e.inside = {"cuts": mini(2, cuts()), "beaten": ph in ["kneel", "ask", "out"]}

# ------------------------------------------------------------------ cutting

func work_t() -> float:
	return CUT_FAST if g.story.flag("bench_cutters") else CUT_T / g.kith.cut_k()

func work_on(dt: float):
	work = {}
	for q in goals:
		if not bool(q.get("on", false)):
			continue
		if bool(q.done) or bool(q.shut) or bool(player.moving) or float(player.roll) > 0.0 or (player.p as Vector2).distance_to(q.p) > USE_R:
			q.on = false
			continue
		working = true
		q.t = float(q.t) + dt
		work = {"kind": "cut", "at": (q.p as Vector2) + Vector2(0, -20), "u": float(q.t) / work_t(), "half": 16.0}
		if float(q.t) >= work_t():
			_finish(q)

func _finish(q: Dictionary):
	work = {}
	_freed(q)
	if goals.find(q) == 2:
		ph = "ask"
		wait = 3.4
		say("cut3")
		sketh_kneel()
	else:
		say("cut%d" % cuts())
		_mags()
		_wave(int(WAVE[cuts() - 1]) + tier_n() / 3, q.p)
	_keep()

## What closed the last room off is out of the way, for good.
func _open_way():
	for w in veils:
		solids = solids.filter(func(r): return r != w.box)
	if astar != null:
		build_nav()

## Your people hand you what they carry.
func _mags():
	if g.loadout.restock(false) > 0:
		g.notify("Your squad hands you fresh magazines", Color("#8fe07a"))

## The roots let go: a note goes through the whole ship.
func _freed(q: Dictionary):
	q.done = true
	q.on = false
	_shut()
	daze(DAZE)
	shake = maxf(shake, 0.8)
	pulses.append({"p": q.p, "t": 0.0, "r": 260.0, "kind": "shock"})
	booms.append({"p": (q.p as Vector2) + Vector2(0, -20), "r": 46.0, "t": 0.0, "a": 0.0})
	g.audio.play("discover", Vector2.ZERO, 0.0)
	g.audio.play("break_big", Vector2.ZERO, -8.0)
	if cuts() >= 2 and singers.is_empty():
		for i in range(FOLK):
			singers.append({"who": Oruun.make("singer" if i % 3 == 0 else "kin", rng), "p": ship_p + Vector2(-118.0 + 34.0 * i + (0.0 if i < 4 else 6.0), 44.0 + 7.0 * (i % 2)), "face": PI * 0.5, "walk": 0.0, "moving": false})
	if cuts() == 2:
		_open_way()
	if lmap != null:
		relight()

## The song holds everyone who is not you or yours.
func daze(secs: float):
	note_t = maxf(note_t, minf(secs, NOTE))
	for e in enemies:
		if not e.dead:
			e.shocked = maxf(float(e.get("shocked", 0.0)), secs * (0.5 if e.boss else 1.0))

func _wave(n: int, near_p: Vector2):
	for i in range(n):
		var p := Vector2.INF
		for tries in range(40):
			var r := rng.randi() % rooms.size()
			var q := _in_place(r)
			var d := q.distance_to(player.p)
			if d > 260.0 and d < 700.0 and not blocked(q, 8.0) and (cuts() >= 2 or gr.place(floori(q.x / T), floori(q.y / T)) != heart_name()):
				p = q
				break
		if p == Vector2.INF:
			continue
		var e := spawn_enemy(p, 0, "heavy" if i == n - 1 else "?")
		e.state = "fight"
		e.hunt = true

func raise_alarm():
	pass                       # the whole ship is at war already: they come as they find you

func _step_alarm(_dt: float):
	pass

# ------------------------------------------------------------------- the job

func step_player(dt: float):
	if g.ui != null and g.ui.blocking():
		player.moving = false
		return
	super(dt)

func step_mission(dt: float):
	note_t = maxf(0.0, note_t - dt)
	if cuts() >= 2 and not veils.is_empty():
		veil_k = maxf(0.0, veil_k - dt * 0.8)
	if scars == null:
		scars = Scars.on(self, SCAR_DUST, true)
	scars.step(dt)
	super(dt)
	for s in spikes:
		s.t = float(s.t) + dt
	spikes = spikes.filter(func(s): return float(s.t) < 0.9)
	if dead or leaving:
		return
	if sings() and cuts() >= 2 and ph in ["in", "boss"]:
		sing_t += dt
		if sing_t >= float(SING[1 if stage >= 3 else 0]):
			sing_t = 0.0
			daze(NOTE)
			g.audio.play("discover", Vector2.ZERO, -5.0)
	match ph:
		"in":
			if cuts() >= 2 and _heart_near(player.p):
				_boss()
		"boss":
			_fight(dt)
		"ask":
			_ask(dt)
		"out":
			_run(dt)

func sings() -> bool:
	return true

func _heart_near(p: Vector2) -> bool:
	return p.distance_to(at_deck((bs.heart as Rect2).get_center())) < (bs.heart as Rect2).size.x * 0.5 * T - 6.0

func _boss():
	ph = "boss"
	spec = 2.6
	for e in enemies:
		if not e.dead and not _heart_near(e.p):
			e.state = "patrol"          # the rest hold back: this is between you two
			e.hunt = false
	sketh = spawn_enemy(at_deck(bs.heart.get_center() + Vector2(0, 3.4)), rooms.size() - 1, "")
	brood._become(sketh, "sketh")
	sketh.boss = true
	sketh.name = g.story.speaker(str(g.wfinale.def(str(mission.last)).captain))
	sketh.hp = float(HP[0]) + float(HP[1]) * float(tier_n())
	sketh.max_hp = sketh.hp
	sketh.state = "fight"
	say("sketh")
	g.audio.play("alert", Vector2.ZERO)
	relight()

func hurt_enemy(e: Dictionary, dmg: float, from: Vector2, blast := false, mine := true):
	if not is_same(e, sketh):
		super(e, dmg, from, blast, mine)
		return
	if ph != "boss" or calm > 0.0:
		sparks.append({"p": (e.p as Vector2) + (from - (e.p as Vector2)).normalized() * 12.0, "t": 0.2, "col": SONG_L if ph != "boss" else RED_L})
		return
	e.hit = 1.0
	var gate := float(e.max_hp) * (1.0 - stage / 3.0)
	e.hp = maxf(maxf(1.0, gate), float(e.hp) - dmg)
	feel.hit(e, from, dmg, false, blast, mine)
	if float(e.hp) > maxf(1.0, gate):
		return
	if stage < 3:
		_stage(stage + 1)
	else:
		_beaten()

func _stage(n: int):
	stage = n
	calm = CALM
	_mags()
	spec = 1.8
	say("stage%d" % n)
	shake = 1.2
	booms.append({"p": sketh.p, "r": 60.0, "t": 0.0, "a": 0.0})
	g.audio.play("alert", Vector2.ZERO)
	var c: Vector2 = at_deck((bs.heart as Rect2).get_center())
	for i in range(2 + n + tier_n() / 2):
		var p := clear_spot(c + Vector2.from_angle(PI * 0.15 + i * 0.6) * Vector2(170.0, 120.0))
		var e := spawn_enemy(p, rooms.size() - 1, "heavy" if n == 3 and i == 0 else "")
		e.state = "fight"
	if n == 3:
		sing_t = float(SING[1]) - 2.0
	relight()

func _beaten():
	ph = "kneel"
	sketh.hp = 1.0
	hazards.clear()
	sketh_kneel()
	for e in enemies:
		if not e.dead and not is_same(e, sketh):
			e.shocked = 9.0e5             # their captain is down: they stand where they are
	say("beaten")
	_shut()
	_keep()

## The captain does not leave the heart, however far you run.
func chase(e: Dictionary, to: Vector2, sp: float, dt: float, see := false):
	if is_same(e, sketh) and not _heart_near(to):
		to = goals[2].p + (to - (goals[2].p as Vector2)).limit_length(150.0)
		see = false
	super(e, to, sp, dt, see)

func sketh_kneel():
	if not sketh.is_empty():
		sketh.surrendered = true
		sketh.shocked = 0.0

func _fight(dt: float):
	calm = maxf(0.0, calm - dt)
	if float(sketh.get("shocked", 0.0)) <= 0.0 and calm <= 0.0:
		spec -= dt
	if spec <= 0.0:
		spec = float(SPEC[stage - 1])
		if stage >= 2 and rng.randf() < 0.5:
			hazards.append({"k": "ring", "p": goals[2].p, "t": -0.7, "r": 24.0, "hit": false})
			g.audio.play("alert", Vector2.ZERO, -6.0)
		else:
			# where you are, and where you are going
			var v: Vector2 = player.get("v", Vector2.ZERO)
			for i in range(1 + stage):
				var p: Vector2 = (player.p as Vector2) + v * (0.35 * i) + Vector2.from_angle(rng.randf() * TAU) * (0.0 if i == 0 else 40.0 + 14.0 * i)
				if floor_at(p):
					hazards.append({"k": "root", "p": p, "t": -ROOT_T - 0.14 * i, "r": ROOT_R, "hit": false})
	for h in hazards:
		h.t = float(h.t) + dt
		var d: float = (player.p as Vector2).distance_to(h.p)
		if str(h.k) == "ring":
			if float(h.t) > 0.0:
				h.r = 24.0 + RING_V * float(h.t)
				if not bool(h.hit) and absf(d - float(h.r)) < RING_W and _heart_near(player.p):
					h.hit = true
					hurt_player(RING_DMG, h.p, true)
		elif float(h.t) >= 0.0 and not bool(h.hit):
			h.hit = true
			spikes.append({"p": h.p, "t": 0.0})
			scars.disc(h.p, ROOT_R + 6.0)
			shake = maxf(shake, 0.4)
			g.audio.play("break", Vector2.ZERO, -3.0)
			if d < ROOT_R + 6.0:
				hurt_player(ROOT_DMG, h.p, true)
			for a in allies:
				if not a.down and (a.p as Vector2).distance_to(h.p) < ROOT_R:
					hurt_ally(a, ROOT_DMG * 0.4, h.p)
	hazards = hazards.filter(func(h): return float(h.t) < (1.3 if str(h.k) == "ring" else 0.02))

# ----------------------------------------------------------------- the choice

func _ask(dt: float):
	for e in enemies:
		if not e.dead and not is_same(e, sketh):
			e.shocked = maxf(float(e.get("shocked", 0.0)), 1.0)
	if wait <= 0.0:
		return
	wait -= dt
	if wait <= 0.0:
		_card()

func _card():
	var k := str(mission.last)
	g.wfinale.ask(k, self)
	if g.smoke:
		return
	var q: Dictionary = g.story.pending(k)
	if not q.is_empty():
		g.choice.open(q)

## The card is answered (war_finale.gd chosen()).
func chose(i: int):
	if ph != "ask":
		return
	outcome = i
	ph = "out"
	ran = 0.0
	fuse = float(RUN_T[i])
	bangs = 3.0
	objective.done = true
	objective.p = exit_p
	say("out_a" if i == 0 else "out_b")
	g.combat.alert("%d seconds. Get back to your ship" % int(fuse), Color("#ff6a5a"), true, "Get out")
	if i == 0:
		for e in enemies:
			e.shocked = 1.5
		solids = solids.filter(func(r): return not r.has_point(ship_p))
	else:
		for e in enemies:
			e.shocked = 9.0e5             # they hear nothing else
	if astar != null:
		build_nav()
	relight()

func lured() -> bool:
	return outcome == 1

func _run(dt: float):
	ran += dt
	if ran > 5.0 and ran - dt <= 5.0:
		say("sketh_a" if outcome == 0 else "sketh_b")
	if not half_said and fuse < float(RUN_T[outcome]) * 0.55:
		half_said = true
		say("half")
	if outcome == 0:
		ship_z += dt * (4.0 + ship_z * 0.35)
		chase_t -= dt
		if chase_t <= 0.0 and player.p.distance_to(exit_p) > 260.0:
			chase_t = CHASE
			_wave(2 + tier_n() / 3, player.p)
	else:
		var lead: Vector2 = player.p
		for i in range(singers.size()):
			var b: Dictionary = singers[i]
			follow(b, lead, 26.0 if i > 0 else 34.0, dt)
			if (b.p as Vector2).distance_to(player.p) > 420.0:
				b.p = clear_spot(lead)           # nobody is left behind
			lead = b.p
	var x := front()
	if player.p.x < x:
		player.p.x += 40.0 * dt if not blocked(player.p + Vector2(8, 0), 6.0) else 0.0
		hurt_player(FRONT_DPS * dt, player.p + Vector2(-20, 0), true)
	for e in enemies:
		if not e.dead and (e.p as Vector2).x < x - 20.0 and not is_same(e, sketh):
			e.dead = true
	for a in allies:
		if (a.p as Vector2).x < x + 10.0:
			a.down = false
			a.hp = maxf(float(a.hp), 10.0)
			a.p = clear_spot(player.p + Vector2(20, 0))
	if rng.randf() < dt * 5.0 and x > 0.0:
		var p := Vector2(x + rng.randf_range(-60.0, 20.0), rng.randf_range(8.0, mh - 8.0) * T)
		if floor_at(p):
			booms.append({"p": p, "r": rng.randf_range(36.0, 64.0), "t": 0.0, "a": rng.randf() * TAU})

## How far the floor has gone, from the far end towards the mouth.
func front() -> float:
	if ph != "out" or ran < FRONT_WAIT:
		return -INF
	var u := clampf((ran - FRONT_WAIT) / (float(RUN_T[outcome]) - FRONT_WAIT), 0.0, 1.0)
	return lerpf(0.0, exit_p.x + 60.0, u)

func update_near():
	super()
	if ph == "ask" and wait <= 0.0 and not dead and not g.wfinale.asker == "" and (near == null or str(near.get("kind", "")) == "exit"):
		if (player.p as Vector2).distance_to(goals[2].p) < 90.0:
			near = {"kind": "answer"}
			prompt = g.controls.prompt("interact") + " Answer %s" % str(g.wfinale.def(str(mission.last)).ask.who)

func goal_prompt(q: Dictionary) -> String:
	return "Cutting  %d%%" % int(100.0 * float(q.t) / work_t()) if working else g.controls.prompt("interact") + " Cut %s (hold still)" % str(q.name)

func exit_prompt() -> String:
	return g.controls.prompt("interact") + (" Out to your ship" if ph == "out" else " Leave (what you have cut stays cut)")

func interact():
	if near is Dictionary:
		match str(near.get("kind", "")):
			"answer":
				_card()
				return
			"warbase":
				near.q.on = true
				return
	super()

func objective_text() -> String:
	match ph:
		"in":
			if cuts() >= 2:
				return "The way to the heart is open. The last roots are there"
			var q: Dictionary = {}
			for x in goals.slice(0, 2):
				if not bool(x.done) and (q.is_empty() or (x.p as Vector2).distance_to(player.p) < (q.p as Vector2).distance_to(player.p)):
					q = x
			return "Cut her loose: %d of 3. Nearest: %s, %d m" % [cuts(), str(q.name), int((q.p as Vector2).distance_to(player.p) / 10.0)]
		"boss":
			return "Beat %s%s" % [str(sketh.get("name", "their captain")), ". Slide through the rings" if stage >= 2 else ". Keep moving: the floor strikes where you stand"]
		"kneel":
			return "Cut the last roots"
		"ask":
			return "Listen to %s" % str(g.wfinale.def(str(mission.last)).ask.who)
	return "Back to your ship at %s: %d s%s" % [str(bs.name).to_lower(), ceili(fuse), ". They are right behind you" if lured() else ""]

# ---------------------------------------------------------------- the way out

func die():
	if dead or might.fall():
		return
	_keep()
	g.wfinale.on_leave(mission, -1, true)
	super()

func leave():
	if leaving:
		return
	close_loot()
	leaving = true
	g.roles.squad_back(downed(true), outcome >= 0)
	g.roles.set_injury(g.personal.max_hp() - float(player.hp))
	if outcome >= 0:
		g.notify("Out, with %d seconds to spare" % ceili(fuse), Color("#8fe07a"))
	_keep()
	g.wfinale.on_leave(mission, outcome, false)
	g.scenes.exit({"exit_label": "BACK OUT", "exit_sub": str(mission.site)})

# -------------------------------------------------------------------- music

## [piece, part, seconds in] (war_finale.gd scene()).
func score_scene() -> Array:
	match ph:
		"in":
			return ["heart", cuts()]
		"boss":
			return ["sketh", 1 if stage >= 2 else 0]
		"kneel", "ask":
			return ["held", 0]
	return ["breakaway", 0, maxf(0.0, 90.0 - float(RUN_T[outcome])) if outcome == 0 else 0.0]

# --------------------------------------------------------------------- light

func light_mood() -> String:
	return "cave"

func _song() -> float:
	return clampf(cuts() / 3.0, 0.0, 1.0)

func lamp_light(i: int, p: Vector2) -> Array:
	if ph == "out" and i % 3 == 0:
		return [InteriorLight.RED, 1.1, 4.0]
	var c: Array = LAMP[side]
	return [(c[0] if i % 3 != 1 else c[1]).lerp(SONG_L, _song() * 0.8), 1.3, 4.0 if floor_rise(p) < 10.0 else 3.4]

func edge_light(_q: Vector2i) -> Array:
	return [(GLOW[side] as Color).lerp(SONG_L, _song()), 0.2]

func paint_light(lm):
	lm.pool(ship_p + Vector2(0, 40), T * 9.0, (GLOW[side] as Color).lerp(SONG_L, 0.35 + 0.65 * _song()), 1.0)
	lm.pool(ship_p + Vector2(0, 150), T * 11.0, (LAMP[side][1] as Color).lerp(SONG_L, _song()), 0.9)
	for q in goals:
		lm.pool(q.p, T * 3.2, SONG_L if bool(q.done) else Color(1.0, 0.45, 0.4), 0.9)
	lm.pool(exit_p, T * 3.4, Color(0.5, 1.0, 0.75), 0.9)

# ---------------------------------------------------------------------- draw

func draw_room(v):
	super(v)
	draw_heart(v)
	var none := Color(0, 0, 0, 1)
	if veil_k > 0.02:
		for w in veils:
			if visible_at(w.p, 60.0):
				draw_veil(v, w)
	for i in range(singers.size()):
		var b: Dictionary = singers[i]
		if visible_at(b.p, 40.0) and not (outcome == 0 and ran > 1.5):
			Oruun.put(v, b.who, Oruun.pose(float(b.walk), bool(b.moving), false), b.p, float(b.face), floor_rise(b.p) if not raised else 0.0, (b.p as Vector2).y)
			if note_t > 0.0:
				v.add_light(b.p, 26.0, 70.0, SONG_L, note_t)
	if note_t > 0.0:
		v.add_light(player.p, 30.0, 420.0, SONG_L, note_t * 0.8)
	for h in hazards:
		if str(h.k) == "root":
			# the floor stirs: the tip of it comes through first
			var k := clampf(1.0 + float(h.t) / ROOT_T, 0.0, 1.0)
			v.add_light(h.p, 4.0, 60.0, RED_L, 0.8 + 1.2 * k)
			if k > 0.0 and visible_at(h.p, 40.0):
				var q: Vector2 = (h.p as Vector2) + Vector2(sin(t * 47.0), cos(t * 39.0)) * 1.3 * k
				v.put("vx_sixth_spike", q, fposmod((h.p as Vector2).x, TAU), 0.11 + 0.21 * k, none, 0.0, q.y + 2.0)
		elif float(h.t) > 0.0:
			for i in range(18):
				var p: Vector2 = (h.p as Vector2) + Vector2.from_angle(TAU * i / 18.0 + float(h.t)) * float(h.r)
				if floor_at(p) and visible_at(p, 20.0):
					Energy.orb(v, p, 8.0, v.energy(RED_L), t + i, 9.0, p.y + 4.0)
					if i % 3 == 0:
						v.add_light(p, 12.0, 80.0, RED_L, 1.1)
	for s in spikes:
		var u := float(s.t)
		var k := minf(1.0, u * 9.0) * clampf((0.9 - u) * 4.0, 0.0, 1.0)
		if k > 0.02:
			v.put("vx_sixth_spike", s.p, fposmod((s.p as Vector2).x, TAU), 0.75 * k, none, 0.0, (s.p as Vector2).y + 2.0)
	var x := front()
	if x > 0.0:
		for i in range(9):
			var p := Vector2(x - 10.0, (cam.y - 200.0) + 50.0 * i)
			if floor_at(p):
				v.add_light(p, 10.0, 130.0, Color(1.0, 0.45, 0.15), 1.6 + 0.5 * sin(t * 9.0 + i))
				Blasts.flame(v, p, t + i * 0.3, 1.5, i * 1.1, 2.0, p.y)

func draw_heart(v):
	var none := Color(0, 0, 0, 1)
	var beat := 0.5 + 0.5 * sin(t * 2.0)
	if visible_at(ship_p, 260.0) and ship_z < 420.0:
		var free := goals[2].done as bool
		v.put("vx_sixth_ship" if free else "vx_sixth_ship_grown", ship_p, 0.0, SHIP_SC, none, 4.0 + ship_z, ship_p.y + 28.0)
		v.add_light(ship_p + Vector2(0, 34), 46.0 + ship_z, 300.0, SONG_L.lerp(Color(0.8, 0.6, 1.0), beat), 0.5 + 0.9 * _song() + 0.3 * beat + (1.0 if ship_z > 0.0 else 0.0))
		if ship_z > 0.0:
			for i in range(5):
				var p := ship_p + Vector2(-110.0 + 55.0 * i, 20.0)
				v.add_light(p, 6.0, 90.0, SONG_L, 1.3)
				if i % 2 == 0:
					Energy.puff(v, p, fposmod(t * 0.9 + i * 0.3, 1.0), 1.6, v.energy(SONG_L), ship_z * 0.4, p.y + 40.0)

func draw_veil(v, w: Dictionary):
	v.put("vx_sixth_veil", w.p, float(w.a), 0.82 * veil_k + 0.03 * sin(t * 2.0 + (w.p as Vector2).x), Color(0, 0, 0, 1), 0.0, (w.p as Vector2).y + 3.0)

func draw_goal(v, q: Dictionary):
	var p: Vector2 = (q.p as Vector2) + Vector2(0, -25)
	var none := Color(0, 0, 0, 1)
	if bool(q.done):
		v.put("vx_sixth_binding_cut", p, 0.0, 1.0, none, 0.0, p.y + 8.0)
		v.add_light(p + Vector2(0, 16), 20.0, 120.0, SONG_L, 0.9 + 0.3 * sin(t * 2.0))
		return
	var k := float(q.t) / work_t()
	var b := pow(maxf(0.0, sin(t * (3.0 + 5.0 * k))), 4.0)
	v.put("vx_sixth_binding", p, 0.0, 1.0 + 0.03 * b, none, 0.0, p.y + 8.0)
	v.add_light(p + Vector2(0, 18), 34.0, 150.0, RED_L.lerp(SONG_L, k), 0.7 + 0.9 * b)

func feed_suit():
	super()
	if suit != null:
		suit.set_place(str(mission.name), "%s  ·  %s" % [str(mission.site), {"in": "find the way to its heart", "boss": "the heart", "kneel": "the heart", "ask": "the heart", "out": "%d s" % ceili(maxf(0.0, fuse))}[ph]])
		if near is Dictionary and str(near.get("kind", "")) == "answer":
			suit.set_prompt(prompt, world.position + ((goals[2].p as Vector2) - Vector2(0, 40.0 * vox.view_tan)) * world.scale)
