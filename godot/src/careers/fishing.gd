extends RefCounted
## Space fishing (g.fishing). Fish live in the space round every planet, and in
## every debris field. Fly slowly into a shoal, use, and a boom folds out of the
## hull; you see the fish, throw a lure among them and fight what takes it.
##
##  * Five waters (fishing_data.gd WATERS), by the kind of planet, four kinds of
##    fish in each: three to fish for and a legend that shows itself as a shadow
##    under the shoal once you have caught the others there.
##  * A cast: `drift` the lure lies among them and the nearest that likes the
##    look of it comes over; `nibble`, then `bite`: strike then, not before.
##    `fight`: hold to wind in, let go to give line. Keep the strain in the
##    green; when it runs, let it; when it breaks to one side, steer to the
##    other. `landed`: keep it, keep it alive for the tank, or let it go.
##  * Caught fish go in the box: S.fishing.box, whatever ship you fly. Sold
##    whole at any food counter, cut into fish for the galley, or wanted by a
##    cook who pays more (orders).
##
## State: S.fishing {box, log: {fish: [caught, best kg, first time]}, lures,
## lure, line, room, gone: {shoal id: [play time, taken]}, free, orders...}.
## Models space_fish.py, drawn by art/fish_body.gd. On screen: ui/fish_card.gd,
## ui/win_fishing.gd.

const Data := preload("res://src/careers/fishing_data.gd")
const FishBody := preload("res://src/art/fish_body.gd")

const SHOAL_R := 210.0
const NEAR := 330.0                 # cast from this close to a shoal's middle
const SLOW := 70.0                  # and no faster than this
const SEE_R := 1100.0               # and this close you spot one
const RESTOCK := 900.0              # seconds of play before a taken fish is replaced
const TAKE := 0.85                  # s to strike in
const LAND := 52.0                  # a fish this near is aboard
const SNAP := 0.6                   # s over the top before the line parts
const SLIP := 1.7                   # s slack before the hook drops out
const GOOD := Color("#7fe3b4")
const GREEN := Vector2(0.28, 0.80)  # where the strain should be

var g
var store_key := "fishing"
var shoals_of := {}                 # wi -> [{id, p, water, seed}]
var seed_was := -1
var here: Dictionary = {}           # the shoal whose fish are swimming
var fish: Array = []                # {k, p, a, v, beat, bend, i, wary}
var shadow := {}                    # the legend under it
var phase := ""                     # "", throw, drift, nibble, bite, fight, landed, lost
var t := 0.0                        # in this phase
var lure := Vector2.ZERO
var lure_to := Vector2.ZERO
var strain := 0.0
var over := 0.0
var slack := 0.0
var stam := 1.0                     # of the fish on the line
var run_t := 0.0                    # until it runs (over 0) or how long it still will (under 0)
var side := 0.0                     # the way it breaks, -1..1
var side_t := 0.0
var on := {}                        # the fish on the line, or landed
var held := false                   # the trigger last step
var steer := Vector2.ZERO
var good := 0.0                     # share of the fight in the green
var fought := 0.0
var boom := 0.0                     # 0 folded .. 1 out
var click := 0.0                    # the winch's next tooth
var why := ""                       # what went wrong
var rng := RandomNumberGenerator.new()
var see_t := 0.0
var told := {}

func _init(game):
	g = game
	rng.seed = 90210

func store_default() -> Dictionary:
	return {"box": [], "log": {}, "lures": ["spoon"], "lure": "spoon", "line": 0, "room": 0, "gone": {}, "seen": {}, "free": 0, "live": {}, "legends": {}, "sold": 0,
		"orders": [], "order_n": 0, "filled": 0}

func st() -> Dictionary:
	return g.stores.section(self)

func fishing() -> bool:
	return phase != ""

# ----------------------------------------------------------------- where

func water_of(wi: int) -> String:
	var type := str(g.db.planets[wi].type)
	for w in Data.WATERS:
		if type in Data.WATERS[w].types:
			return w
	return "ice"

## The shoals at a planet: two of its own water in and about the ring, one
## in its first debris field.
func shoals(wi: int) -> Array:
	if seed_was != int(g.db.galaxy_seed):
		seed_was = int(g.db.galaxy_seed)
		shoals_of.clear()
	if not shoals_of.has(wi):
		var r := RandomNumberGenerator.new()
		r.seed = wi * 7877 + 4021
		var out: Array = []
		var taken: Array = g.junk._taken(wi)
		var f: Array = g.junk.fields(wi)
		for q in f:
			taken.append(q.p)
		for i in range(2):
			var p: Vector2 = g.junk._spot(wi, r, taken, i == 0)
			taken.append(p)
			out.append({"id": "%d:%d" % [wi, i], "p": p, "water": water_of(wi)})
		if not f.is_empty():
			out.append({"id": "%d:w" % wi, "p": (f[0].p as Vector2) + Vector2(0, 40), "water": "wreck"})
		shoals_of[wi] = out
	return shoals_of[wi]

## The ones you know of, for the maps.
func marks(wi: int) -> Array:
	return shoals(wi).filter(func(s): return st().seen.has(s.id)).map(func(s):
		return {"p": s.p, "name": "Shoal: " + str(Data.WATERS[s.water].name), "col": Color(Data.WATERS[s.water].col)})

## A scanner ping finds them. Gives how many were new.
func chart(wi: int, from: Vector2, reach_: float) -> int:
	var n := 0
	for s in shoals(wi):
		if not st().seen.has(s.id) and from.distance_to(s.p) < reach_:
			st().seen[s.id] = true
			n += 1
	return n

func nearest(wi: int, p: Vector2) -> Dictionary:
	var best := {}
	for s in shoals(wi):
		if best.is_empty() or p.distance_to(s.p) < p.distance_to(best.p):
			best = s
	return best

## Fish of this water you have caught, legends left out.
func known(water: String) -> int:
	return Data.FISH.keys().filter(func(k): return Data.FISH[k].water == water and int(Data.FISH[k].rank) < 3 and caught(k) > 0).size()

func caught(k: String) -> int:
	return int((st().log.get(k, [0]) as Array)[0])

func legend_of(water: String) -> String:
	for k in Data.FISH:
		if Data.FISH[k].water == water and int(Data.FISH[k].rank) == 3:
			return k
	return ""

## Is it down there? Not once you have kept it, and not for a while after you let it go.
func legend_about(water: String) -> bool:
	var l: Array = st().legends.get(legend_of(water), [])
	return l.is_empty() or (str(l[0]) == "free" and float(g.S.play_time) - float(l[1]) > 3600.0)

## Is it the legend that has come to the lure?
func is_same_legend() -> bool:
	return not on.is_empty() and is_same(on, shadow)

## You let this water's legend go: more rare fish come up.
func blessed(water: String) -> bool:
	return str((st().legends.get(legend_of(water), [""]) as Array)[0]) == "free"

func _kinds(water: String) -> Array:
	var out: Array = Data.FISH.keys().filter(func(k): return Data.FISH[k].water == water and int(Data.FISH[k].rank) < 3)
	out.sort_custom(func(a, b): return int(Data.FISH[a].rank) < int(Data.FISH[b].rank))
	return out

## Who swims in a shoal now: the same ones until some are caught or time goes by.
func stock(s: Dictionary) -> Array:
	var gone: Array = st().gone.get(s.id, [0.0, 0])
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s|%d" % [s.id, int(float(g.S.play_time) / RESTOCK)])
	var kinds := _kinds(s.water)
	var lure_key := str(st().lure)
	var odds: Array = Data.ODDS_LURE if str(Data.LURES[lure_key].get("water", "")) == str(s.water) else Data.ODDS
	if blessed(s.water):
		odds = [odds[0] - 0.12, odds[1], odds[2] + 0.12]
	var out: Array = []
	for i in range(4):
		var u := r.randf()
		var k: String = kinds[0] if i == 0 or u < odds[0] else (kinds[1] if u < odds[0] + odds[1] else kinds[2])
		for j in range(int(Data.FISH[k].shoal)):
			if out.size() < 11:
				out.append(k)
	var left := int(gone[1]) if float(g.S.play_time) - float(gone[0]) < RESTOCK else 0
	return out.slice(0, maxi(3, out.size() - left))

# ------------------------------------------------------------ the shoal lives

func _fill(s: Dictionary):
	here = s
	fish.clear()
	var ks := stock(s)
	for i in range(ks.size()):
		var a := rng.randf() * TAU
		fish.append({"k": ks[i], "p": (s.p as Vector2) + Vector2.from_angle(a) * SHOAL_R * sqrt(rng.randf()) * 0.9, "a": rng.randf() * TAU, "goal": s.p, "t": 0.0,
			"beat": rng.randf() * TAU, "bend": 0.0, "wary": 0.0, "z": rng.randf_range(-26.0, -4.0), "size": rng.randf(), "fast": 1.0})
	shadow = {}
	if known(s.water) >= 3 and legend_about(s.water):
		shadow = {"k": legend_of(s.water), "p": (s.p as Vector2) + Vector2(260, 60), "a": 0.0, "beat": 0.0, "bend": 0.0, "z": -130.0, "size": rng.randf()}

func _swim(f: Dictionary, to: Vector2, pace: float, dt: float):
	var d: Dictionary = Data.FISH[f.k]
	var want: float = (to - (f.p as Vector2)).angle()
	var off := angle_difference(float(f.a), want)
	var turn := clampf(off * 2.2, -1.9, 1.9)
	f.a = float(f.a) + turn * dt
	f.bend = lerpf(float(f.bend), -turn * 0.34, minf(1.0, dt * 5.0))
	f.p = (f.p as Vector2) + Vector2.from_angle(f.a) * float(d.speed) * pace * dt
	f.beat = float(f.beat) + dt * (3.0 + float(d.speed) * 0.10 * pace) * (1.0 + absf(turn) * 0.2)

func _school(dt: float):
	for f in fish:
		if is_same(f, on):
			continue
		f.t = float(f.t) - dt
		f.wary = maxf(0.0, float(f.wary) - dt)
		if float(f.t) <= 0.0:
			f.t = rng.randf_range(2.0, 6.0)
			f.goal = (here.p as Vector2) + Vector2.from_angle(rng.randf() * TAU) * SHOAL_R * sqrt(rng.randf())
			# a shoal goes where its first one goes
			for q in fish:
				if q.k == f.k:
					if not is_same(q, f) and int(Data.FISH[f.k].shoal) > 1:
						f.goal = (q.goal as Vector2) + Vector2.from_angle(rng.randf() * TAU) * 46.0
					break
		var pace := 1.0
		if float(f.wary) > 0.0:
			pace = 2.4
			f.goal = (f.p as Vector2) + ((f.p as Vector2) - lure).normalized() * 120.0
		_swim(f, f.goal, pace, dt)
	if not shadow.is_empty() and not is_same(shadow, on):
		var a := float(g.time) * 0.10
		_swim(shadow, (here.p as Vector2) + Vector2(cos(a) * 250.0, sin(a) * 150.0), 1.0, dt)

# ----------------------------------------------------------------- a cast

func reach() -> float:
	return float(Data.LINES[int(st().line)].reach)

func room() -> int:
	return int(Data.BOXES[int(st().room)].room)

func full() -> bool:
	return st().box.size() >= room()

## Why you can't cast here now, or "".
func held_reason() -> String:
	if (g.S.velocity as Vector2).length() > SLOW:
		return "Slow down to cast"
	if g.combat.flag_down():
		return "Not now"
	if full():
		return "Your %s is full: sell or cook your catch" % str(Data.BOXES[int(st().room)].name).to_lower()
	return ""

## For interact.gd.
func prompt() -> Dictionary:
	if fishing():
		return {"kind": "fish", "text": "Cut the line" if phase == "fight" else ("Keep it" if phase == "landed" else "Pack up the line"), "short": "KEEP" if phase == "landed" else "STOP", "pos": null, "held": "", "run": func(): stop()}
	if here.is_empty() or (g.S.player as Vector2).distance_to(here.p) > NEAR:
		return {}
	return {"kind": "fish", "text": "Cast a line  ·  " + str(Data.WATERS[here.water].name), "short": "FISH", "pos": here.p, "held": held_reason(), "run": func(): return cast()}

func cast(at = null) -> bool:
	if held_reason() != "":
		return false
	_to("throw")
	on = {}
	why = ""
	held = true                        # the press that cast it doesn't strike
	var me: Vector2 = g.S.player
	var to: Vector2 = at if at != null else here.p
	if at == null:
		# among the ones ahead of you, if there are any in reach
		var best := INF
		for f in fish:
			var w: float = me.distance_to(f.p) + 160.0 * absf(angle_difference(float(g.S.facing), (f.p - me).angle())) - 60.0 * int(Data.FISH[f.k].rank)
			if me.distance_to(f.p) < reach() and w < best:
				best = w
				to = f.p
	lure_to = me + (to - me).limit_length(reach())
	lure = me
	g.audio.play("fish_cast", Vector2.ZERO)
	return true

## The camera leans toward the lure.
func look() -> Vector2:
	return (lure - (g.S.player as Vector2)) * 0.45 if phase in ["drift", "nibble", "bite", "fight"] else Vector2.ZERO

func stop():
	if phase == "landed":
		settle("keep")
		return
	if phase == "fight":
		_lose("You cut the line")
		return
	_to("")
	on = {}

func _to(p: String):
	phase = p
	t = 0.0

func _lose(text: String):
	why = text
	if not on.is_empty():
		on.wary = 5.0
		on.fast = 1.0
	_to("lost")
	g.audio.play("fish_snap", Vector2.ZERO)

## How much of itself a fish throws into the fight: big ones more.
func pull() -> float:
	return float(Data.FISH[on.k].pull) * lerpf(0.85, 1.2, float(on.size))

func running() -> bool:
	return phase == "fight" and run_t < 0.0

func weight(f: Dictionary) -> float:
	var kg: Array = Data.FISH[f.k].kg
	return snappedf(lerpf(kg[0], kg[1], pow(float(f.size), 1.8)), 0.1)

func centimetres(f: Dictionary) -> int:
	return roundi(float(Data.FISH[f.k].cm) * lerpf(0.72, 1.28, float(f.size)))

## What a counter gives for it whole.
func price(k: String, kg: float) -> int:
	var d: Dictionary = Data.FISH[k]
	var u: float = inverse_lerp(d.kg[0], d.kg[1], kg)
	return int(roundf(float(d.price) * lerpf(0.65, 1.7, u) / 5.0) * 5)

## One step of it. Gives back whether the ship is held still.
func step(dt: float, dir: Vector2, trigger: bool) -> bool:
	var wi := int(g.S.current)
	var me: Vector2 = g.S.player
	var s := nearest(wi, me)
	if s.is_empty() or me.distance_to(s.p) > SEE_R:
		here = {}
		fish.clear()
		shadow = {}
		if fishing():
			_to("")
	else:
		if here.is_empty() or here.id != s.id:
			_fill(s)
			if not st().seen.has(s.id):
				st().seen[s.id] = true
				g.notify("Fish on the scope: %s. Fly in slowly to cast a line" % str(Data.WATERS[s.water].name), Color(Data.WATERS[s.water].col))
		_school(dt)
	boom = move_toward(boom, 1.0 if fishing() else 0.0, dt * 2.4)
	if not fishing():
		return false
	t += dt
	if float(g.pilot.st().calm) < 0.2 and not phase in ["landed", "lost"]:
		_lose("Under fire: line cut")
		return false
	steer = dir
	g.S.velocity = (g.S.velocity as Vector2) * maxf(0.0, 1.0 - dt * 3.0)
	var press := trigger and not held
	held = trigger
	match phase:
		"throw":
			var k := clampf(t / 0.7, 0.0, 1.0)
			lure = me.lerp(lure_to, 1.0 - pow(1.0 - k, 2.0))
			if k >= 1.0:
				_to("drift")
		"drift":
			if press:
				_wind_in(dt)
				_drift(dt * 0.4)
			elif trigger:
				_wind_in(dt)
			else:
				_drift(dt)
		"nibble":
			_come(dt)
			if press:
				on.wary = 4.0
				g.notify("Too soon: it let go", Color("#ffb347"))
				on = {}
				_to("drift")
			elif t > float(on.get("nib", 1.2)):
				_to("bite")
				g.audio.play("fish_bite", Vector2.ZERO)
		"bite":
			on.p = lure
			lure += Vector2.from_angle(on.a) * 30.0 * dt
			if press:
				_hook()
			elif t > TAKE:
				on.wary = 4.0
				on = {}
				_to("drift")
		"fight":
			_fight(dt, trigger)
		"lost":
			if t > 2.2:
				_to("")
	return true

func _wind_in(dt: float):
	var me: Vector2 = g.S.player
	lure = lure.move_toward(me, 60.0 * dt)
	if lure.distance_to(me) < LAND:
		_to("")

## The lure lies there; sooner or later one comes for it.
func _drift(dt: float):
	lure += Vector2(sin(g.time * 0.8), cos(g.time * 0.6)) * 4.0 * dt
	if t < 0.8:
		return
	var likes := str(Data.LURES[str(st().lure)].get("water", "")) == str(here.water)
	if not shadow.is_empty() and likes and rng.randf() < dt * 0.10:
		on = shadow
	else:
		for f in fish:
			var d: float = (f.p as Vector2).distance_to(lure)
			if float(f.wary) <= 0.0 and d < 150.0 and rng.randf() < dt * (0.55 if likes else 0.35) * (1.0 - d / 190.0):
				on = f
				break
	if not on.is_empty():
		on.nib = rng.randf_range(0.8, 2.4)
		_to("nibble")
		if is_same(on, shadow):
			g.audio.play("fish_deep", Vector2.ZERO)
			g.notify("Something very big is coming up", Color(Data.RANK_COL[3]))

func _come(dt: float):
	var d: float = (on.p as Vector2).distance_to(lure)
	on.z = move_toward(float(on.z), 0.0, dt * 60.0)
	if d > _nose(on) + 6.0:
		_swim(on, lure, 1.5, dt)
		t = minf(t, 0.05)
	else:
		on.a = lerp_angle(float(on.a), (lure - (on.p as Vector2)).angle(), dt * 4.0)
		on.beat = float(on.beat) + dt * 4.0
		if fmod(t, 0.75) < dt:
			g.audio.play("fish_nibble", Vector2.ZERO, 0.0, rng.randf_range(-0.1, 0.1))

func _nose(f: Dictionary) -> float:
	return FishBody.length(g.vworld.layer, f.k) * 0.5 * look_scale(f) if g.get("vworld") != null else 20.0

func _hook():
	stam = 1.0
	strain = 0.45
	over = 0.0
	slack = 0.0
	good = 0.0
	fought = 0.0
	run_t = 1.2
	side_t = 1.0
	side = 0.0
	for f in fish:
		if not is_same(f, on):
			f.wary = 2.5                     # the rest clear off
	_to("fight")

func _fight(dt: float, winding: bool):
	var d: Dictionary = Data.FISH[on.k]
	var me: Vector2 = g.S.player
	var line: Dictionary = Data.LINES[int(st().line)]
	var p := pull() / float(line.hold)
	var fresh := 0.35 + 0.65 * stam
	fought += dt
	# it runs, and gives warning: it turns away first
	if run_t >= 0.0 and run_t - dt < 0.0:
		g.audio.play("fish_run", Vector2.ZERO, 0.0, rng.randf_range(-0.08, 0.08))
	run_t -= dt
	if run_t < -(0.9 + 0.9 * stam):
		run_t = float(d.runs) * rng.randf_range(0.7, 1.25) / fresh
	side_t -= dt
	if side_t <= 0.0:
		side_t = rng.randf_range(1.4, 3.0)
		side = 0.0 if rng.randf() > float(d.dart) else (1.0 if rng.randf() < 0.5 else -1.0)
	var runs := run_t < 0.0
	var out := (lure - me).normalized()
	var across := out.orthogonal()
	var lean := clampf(steer.dot(across), -1.0, 1.0)
	var against := clampf(-lean * side, 0.0, 1.0)
	# the strain
	if winding:
		strain += dt * (0.34 + p * (1.15 if runs else 0.42) * fresh)
	else:
		strain -= dt * (0.62 - (p * fresh * 1.05 if runs else 0.0))      # a strong one pulls it up by itself
	strain = clampf(strain, 0.0, 1.15)
	var green := strain > GREEN.x and strain < GREEN.y
	if green:
		good += dt
		stam = maxf(0.0, stam - dt / float(d.stam) * (1.0 + 0.6 * against) * (1.25 if runs else 1.0))
	# the line
	var way := 0.0
	if winding:
		click += dt * (9.0 + 9.0 * (1.0 - stam))
		if click >= 1.0:
			click = 0.0
			g.audio.play("fish_click", Vector2.ZERO, 0.0, strain * 0.3)
	if winding and not runs:
		way = -(34.0 + 62.0 * (1.0 - stam)) * (1.0 if green else 0.5)
	elif runs:
		way = (60.0 if not winding else 22.0) * p * fresh
	else:
		way = 14.0 * p * fresh
	var far := clampf(lure.distance_to(me) + way * dt, 0.0, float(line.reach) * 1.25)
	var a := (lure - me).angle() + side * fresh * 0.42 * dt * (1.0 - 0.8 * against)
	lure = me + Vector2.from_angle(a) * far
	var face := (lure - me).angle() + side * 0.9 if runs or stam > 0.25 else (me - lure).angle()
	var turn := angle_difference(float(on.a), face)
	on.a = float(on.a) + clampf(turn * 4.0, -4.0, 4.0) * dt
	on.bend = lerpf(float(on.bend), clampf(-turn, -1.0, 1.0) * 0.35 - side * 0.2, dt * 5.0)
	on.p = lure - Vector2.from_angle(on.a) * _nose(on) * 0.9
	on.beat = float(on.beat) + dt * ((17.0 if runs else 8.0) * fresh + 3.0)
	on.z = 0.0
	g.S.velocity = (g.S.velocity as Vector2) + out * p * 9.0 * dt * (2.0 if runs else 1.0)
	over = over + dt if strain >= 1.0 else maxf(0.0, over - dt)
	slack = slack + dt if strain <= 0.03 else maxf(0.0, slack - dt)
	if over > SNAP:
		_lose("The line parted")
	elif slack > SLIP:
		_lose("Too slack: it threw the hook")
	elif far <= LAND + _nose(on) * 0.3 and stam < 0.5:
		_land()

func _land():
	on.kg = weight(on)
	on.cm = centimetres(on)
	on.best = float((st().log.get(on.k, [0, 0.0]) as Array)[1])
	on.first = caught(on.k) == 0
	var l: Array = st().log.get(on.k, [0, 0.0, float(g.S.play_time)])
	l[0] = int(l[0]) + 1
	l[1] = maxf(float(l[1]), float(on.kg))
	st().log[on.k] = l
	var gone: Array = st().gone.get(here.id, [0.0, 0])
	st().gone[here.id] = [float(g.S.play_time), (int(gone[1]) if float(g.S.play_time) - float(gone[0]) < RESTOCK else 0) + 1]
	fish.erase(on)
	if is_same(on, shadow):
		shadow = {}
	_to("landed")
	if g.get("codex") != null:
		g.codex.discover("guide_fishing")
	g.audio.play("fish_land", Vector2.ZERO)

## What you do with it: keep it, take it home alive for the tank, or let it go.
## There is one legend a water. Kept, it is gone for good; let go, the fish
## there are bolder from then on, and it can be met again.
func settle(what: String):
	if phase != "landed":
		return
	var legend := int(Data.FISH[on.k].rank) == 3
	if what == "keep":
		st().box.append([on.k, on.kg])
	elif what == "tank" and can_tank(on.k):
		st().live[on.k] = int(st().live.get(on.k, 0)) + 1
		g.notify("%s goes home alive. Put it in the tank at your base" % str(Data.FISH[on.k].name), GOOD)
	else:
		st().free = int(st().free) + 1
		if legend:
			g.notify("%s goes back down. The fish here will be bolder from now on" % str(Data.FISH[on.k].name), GOOD)
	if legend:
		st().legends[on.k] = [what, float(g.S.play_time)]
	on = {}
	_to("")

## Does it live in a tank, and have you one?
func can_tank(k: String) -> bool:
	return Data.FISH[k].get("tank", false) and g.base.chosen()

# ------------------------------------------------------------- the box

func docked() -> bool:
	return g.exchange != null and g.exchange.inside() and g.universe.has_station(int(g.S.current))

## What a station's kitchens pay now, against the usual price: each fancies
## something else, and changes its mind every 40 minutes. You sell a Turbot's
## catch already fried.
func demand(wi: int, water: String) -> float:
	var u := fmod(absf(float(hash("%d|%s|%d" % [wi, water, int(float(g.S.play_time) / 2400.0)]))) * 0.000127, 1.0)
	return snappedf(0.8 + 0.55 * u, 0.05) * (FRYER if fryer() else 1.0)

const FRYER := 1.25
func fryer() -> bool:
	return str(g.db.hull(int(g.S.hull_id)).key) == "turbot"

func worth(e: Array) -> int:
	var k := str(e[0])
	return roundi(price(k, float(e[1])) * (demand(int(g.S.current), str(Data.FISH[k].water)) if docked() else 1.0))

func sell(i: int) -> bool:
	if not docked() or i < 0 or i >= st().box.size():
		return false
	var cr := worth(st().box[i])
	st().box.remove_at(i)
	st().sold = int(st().sold) + cr
	g.S.credits = float(g.S.credits) + cr
	g.audio.play("deliver", Vector2.ZERO)
	return true

func sell_all() -> int:
	var was := float(g.S.credits)
	for i in range(st().box.size() - 1, -1, -1):
		if int(Data.FISH[str(st().box[i][0])].rank) < 3:       # a legend you sell by itself
			sell(i)
	return int(float(g.S.credits) - was)

## Pieces for the galley a fish cuts into.
func fillets(e: Array) -> int:
	var d: Dictionary = Data.FISH[str(e[0])]
	return [1, 2, 3, 8][int(d.rank)] + (1 if float(e[1]) > lerpf(d.kg[0], d.kg[1], 0.5) else 0)

func fillet(i: int) -> bool:
	if i < 0 or i >= st().box.size():
		return false
	var e: Array = st().box[i]
	var part := str(Data.WATERS[Data.FISH[str(e[0])].water].part)
	var n := fillets(e)
	if int(g.loadout.room_for(part)) < n:
		g.notify("No room in your pack for %d fillets" % n, Color("#ffb347"))
		return false
	st().box.remove_at(i)
	g.loadout.pack_add(part, n)
	g.audio.play("collect", Vector2.ZERO)
	return true

# -------------------------------------------------------------- the tackle

func buy(what: String, key) -> bool:
	var row: Dictionary = Data.LURES[key] if what == "lure" else (Data.LINES[key] if what == "line" else Data.BOXES[key])
	if what == "lure" and key in st().lures or (what != "lure" and int(key) != int(st()[what]) + 1) or float(g.S.credits) < float(row.price):
		return false
	g.S.credits = float(g.S.credits) - float(row.price)
	if what == "lure":
		st().lures.append(key)
		st().lure = key
	else:
		st()[what] = int(key)
	g.audio.play("equip", Vector2.ZERO)
	return true

func use_lure(key: String):
	if key in st().lures:
		st().lure = key
		if not here.is_empty() and not fishing():
			_fill(here)

# -------------------------------------------------------------- the orders

const ORDERS := 3
const ORDER_T := 1800.0
const COOKS := ["Mama Oduya", "The Turbot's owner", "Chef Bracken", "Old Pell", "The Concord mess", "Sister Amaranth", "Big Tam", "A hotel that won't say which"]
const WANTS := ["for a wedding", "for the late shift", "and does not want to know where from", "for a customer who remembers the taste", "before the critics come", "for a soup that takes two days"]

## Cooks who want a fish of a kind, at a station near you, and pay well over
## the counter price for it.
func orders() -> Array:
	var l: Array = st().orders
	for i in range(l.size() - 1, -1, -1):
		if float(g.S.play_time) > float(l[i].till):
			l.remove_at(i)
	var r := RandomNumberGenerator.new()
	while l.size() < ORDERS:
		st().order_n = int(st().order_n) + 1
		r.seed = hash("%d|%d" % [int(g.db.galaxy_seed), int(st().order_n)])
		var near: Array = [g.db.system_of(int(g.S.current))] + g.merchant.destinations(g.db.system_of(int(g.S.current))).slice(0, 5)
		var ks: Array = Data.FISH.keys().filter(func(k): return int(Data.FISH[k].rank) == l.size() % 3)
		var k: String = ks[r.randi() % ks.size()]
		var d: Dictionary = Data.FISH[k]
		var n := [3, 2, 1][int(d.rank)] as int
		l.append({"k": k, "n": n, "wi": g.universe.station_planet(int(near[r.randi() % near.size()])), "who": COOKS[r.randi() % COOKS.size()], "why": WANTS[r.randi() % WANTS.size()],
			"pay": int(roundf(float(d.price) * n * r.randf_range(2.1, 2.9) / 50.0) * 50), "till": float(g.S.play_time) + ORDER_T * (1.0 + 0.5 * int(d.rank))})
	return l

func have(k: String) -> int:
	return st().box.filter(func(e): return str(e[0]) == k).size()

func deliver(i: int) -> bool:
	var o: Dictionary = st().orders[i]
	if not docked() or int(g.S.current) != int(o.wi) or have(str(o.k)) < int(o.n):
		return false
	# the smallest that will do: keep your big ones
	var mine: Array = st().box.filter(func(e): return str(e[0]) == str(o.k))
	mine.sort_custom(func(a, b): return float(a[1]) < float(b[1]))
	for e in mine.slice(0, int(o.n)):
		st().box.erase(e)
	g.S.credits = float(g.S.credits) + int(o.pay)
	st().filled = int(st().filled) + 1
	st().orders.remove_at(i)
	g.audio.play("deliver", Vector2.ZERO)
	return true

# ------------------------------------------------------------------ drawing

func look_scale(f: Dictionary) -> float:
	return lerpf(0.85, 1.15, float(f.size))

func rod_foot() -> Vector2:
	return g.S.player

func rod_tip() -> Vector2:
	var a := (lure - (g.S.player as Vector2)).angle() if fishing() else float(g.S.facing)
	return rod_foot() + Vector2.from_angle(a) * 80.0 * rod_scale() * ease(boom, 0.5)

func rod_scale() -> float:
	return {"S": 0.62, "M": 0.8, "L": 1.05, "XL": 1.4}.get(str(g.db.hull(int(g.S.hull_id)).get("cls", "S")), 1.0)

func draw_voxel(v):
	var d = g.drawer
	if here.is_empty() or float(g.zoom) < 0.22:
		return
	if not shadow.is_empty() and not is_same(shadow, on):
		FishBody.put(v, shadow.k, shadow.p, shadow.a, {"beat": shadow.beat, "bend": shadow.bend, "lift": -130.0, "order": -1.0e6, "scale": 0.9, "tint": v.energy(Color(Data.WATERS[here.water].col).darkened(0.45), -0.4, 0.45)})
	for f in fish:
		if d.visible(f.p, 90.0):
			FishBody.put(v, f.k, f.p, f.a, {"beat": f.beat, "bend": f.bend, "lift": f.z, "scale": look_scale(f), "sway": 1.7 if float(f.wary) > 0.0 or (is_same(f, on) and phase == "fight") else 1.0})
	if is_same(shadow, on) and not on.is_empty():
		FishBody.put(v, on.k, on.p, on.a, {"beat": on.beat, "bend": on.bend, "scale": look_scale(on), "sway": 1.4})
	if boom <= 0.0:
		return
	var me: Vector2 = g.S.player
	var a := (lure - me).angle() if fishing() else float(g.S.facing)
	var sc := rod_scale()
	v.put("vx_fish_boom_foot", me, a, sc * minf(1.0, boom * 2.0), Color(0, 0, 0, 1), 26.0, me.y + 200.0)
	if boom > 0.4:
		var k := ease(boom, 0.5)
		v.put("vx_fish_boom_rod", me + Vector2.from_angle(a) * 40.0 * sc * k, a, sc * k, Color(0, 0, 0, 1), 34.0, me.y + 201.0)
	if phase in ["throw", "drift", "nibble", "bite", "fight"]:
		if phase != "fight":
			v.put("vx_fish_lure_" + str(st().lure), lure, a + PI + sin(g.time * 2.0) * 0.2, 1.0, Color(0, 0, 0, 1), 4.0, lure.y + 60.0)
		v.add_light(lure, 12.0, 90.0, Color(Data.LURES[str(st().lure)].col), 1.1)

## The line, the motes of the water and what the fish is up to, over everything.
func draw(dr):
	if here.is_empty():
		return
	var ci = dr.ci
	var z := maxf(0.2, float(g.zoom))
	var col := Color(Data.WATERS[here.water].col)
	var c: Vector2 = here.p
	if dr.visible(c, SHOAL_R + 160.0):
		for i in range(90):
			var h := fmod(float(i) * 0.61803, 1.0)
			var a := h * TAU + float(g.time) * (0.016 + 0.02 * fmod(float(i) * 0.37, 1.0))
			var q := c + Vector2.from_angle(a) * (SHOAL_R + 90.0) * sqrt(fmod(float(i) * 0.7548, 1.0))
			var tw := 0.5 + 0.5 * sin(float(g.time) * (0.7 + h) + float(i))
			ci.draw_circle(q, (0.9 + 1.4 * fmod(float(i) * 0.29, 1.0)) / sqrt(z), Color(col, 0.10 + 0.34 * tw))
	if not phase in ["throw", "drift", "nibble", "bite", "fight"]:
		return
	var tan_v: float = g.vworld.layer.view_tan
	var tip := rod_tip() - Vector2(0, 38.0 * tan_v)
	var to := lure - Vector2(0, 4.0 * tan_v)
	var n := 18
	var pts := PackedVector2Array()
	var sag := (1.0 - strain) * 20.0 if phase == "fight" else 24.0
	var shake := sin(float(g.time) * 60.0) * 1.6 * maxf(0.0, strain - 0.7) if phase == "fight" else 0.0
	for i in range(n + 1):
		var u := float(i) / n
		pts.append(tip.lerp(to, u) + Vector2(0, sag * 4.0 * u * (1.0 - u)) + (to - tip).orthogonal().normalized() * shake * sin(u * PI * 3.0))
	var lc := strain_colour() if phase == "fight" else Color("#dff6ff")
	ci.draw_polyline(pts, Color(lc, 0.18), 5.0 / z, true)
	ci.draw_polyline(pts, Color(lc, 0.95), 1.4 / z, true)
	if phase in ["nibble", "bite"]:
		var big := phase == "bite"
		for k in range(2):
			var u := fmod(float(g.time) * (2.4 if big else 1.1) + 0.5 * k, 1.0)
			ci.draw_arc(to, lerpf(6.0, 42.0 if big else 22.0, u), 0.0, TAU, 40, Color(Color("#ffe27a") if big else col, 0.9 * (1.0 - u)), (3.0 if big else 1.5) / z, true)
	elif phase == "fight" and running():
		var back := Vector2.from_angle(float(on.a) + PI)
		for k in range(7):
			var u := fmod(float(g.time) * 2.2 + k * 0.143, 1.0)
			var q: Vector2 = (on.p as Vector2) + back * (20.0 + 74.0 * u) + back.orthogonal() * sin(k * 2.4) * (8.0 + 16.0 * u)
			ci.draw_line(q, q + back * 10.0, Color(col, 0.7 * (1.0 - u)), 1.6 / z)

func strain_colour() -> Color:
	if strain >= GREEN.y:
		return Color("#ff5468")
	return Color("#8fd8ff") if strain <= GREEN.x else Color("#7fe3b4")
