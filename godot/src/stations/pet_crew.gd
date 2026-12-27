extends RefCounted
## Your cat and dog and your crew, at home. The crew's side goes through what
## they do anyway (crew_life.gd, crew_chores.gd): getting up to stroke one, to
## fill its bowl or to roll it a ball are chores like the broom is, and at the
## table they call one over and talk about it by name. The animals' side goes
## through home_pets.gd: sitting by somebody is one more place to lie down.
##
##   friends = PetCrew.new(pets)      # home_pets.gd makes it
##   friends.step(dt)                 # before the animals move
##
## Each has a favourite among the crew (kept as `pal`, their id): it picks
## their side more often, and they get up for it more often.
##
## `job` is what somebody and an animal are doing together, one an animal:
## {b: who (crew_life.gd folk), a: the animal, kind, st, t}. It ends when the
## chore does, or when you walk off and the animal comes after you.

const Look := preload("res://src/onfoot/crew_look.gd")

const KINDS := ["stroke", "feed", "play"]
const STAY := {"stroke": [6.0, 11.0], "feed": [2.5, 4.0], "play": [22.0, 34.0]}
const EAT := 9.0                 # s at the bowl
const HUNGRY := 150.0            # s before anybody fills it again
const CALLS := [22.0, 50.0]      # s between somebody at the table calling one over
const TURNS := [30.0, 60.0]      # s between somebody getting up for one of them
const LAP := 7.5                 # how high a cat lies on one
const REACH := 14.0              # how near they kneel
const THROW := {"dog": [70.0, 130.0], "cat": [34.0, 60.0]}
const PACE := 150.0              # the ball, world units a second
## Who an animal takes to, by what they are like.
const TAKES_TO := {"cat": {"grump": 3.0, "books": 2.0, "tea": 1.0, "owl": 2.0, "easy": 1.0}, "dog": {"easy": 2.0, "brave": 2.0, "stories": 2.0, "singer": 1.0, "snorer": 1.0, "tough": 1.0}}
const SAY := {
	"stroke": ["Who's a good one? You are, {pet}.", "Hold still, {pet}. There. That's the spot.", "Yes, {pet}, I missed you too."],
	"feed": ["Dinner, {pet}!", "Here you go, {pet}. Slowly, now.", "Come on, {pet}, it's the good stuff."],
	"play": ["Go on, {pet}, get it!", "Ready, {pet}? Ready?", "One more, {pet}. Then I've got work to do."],
	"call": ["Come here, {pet}.", "{pet}! Over here.", "There's room by me, {pet}."]}
## What they say about it when you talk, and over the table.
const LINES := {
	"cat": ["{pet} slept on my jacket again. I'm not allowed to move it now.", "I turned round and {pet} was in my seat. So I stood.", "{pet} looked at me for ten minutes this morning. I think I failed."],
	"dog": ["{pet} knew you were back before the bay doors opened.", "I dropped half a sandwich. {pet} dealt with it.", "Took {pet} round the whole base twice. One of us is tired."]}
const PAL := {
	"cat": ["{pet} sits with me now. Don't tell the others I like it.", "Can't get up, captain. {pet} is comfortable."],
	"dog": ["{pet} follows me about. I've stopped tripping over it.", "{pet} and I have an understanding. I throw, and so on, for ever."]}
const TRAITS := {
	"neat": "There is hair on every console, and it isn't mine. Talk to {pet}.", "grump": "{pet} is the only one in here with any sense.", "books": "{pet} lay down on the page I was reading. Chapter's over, I suppose.",
	"plants": "Somebody has been digging round the fern. {pet} won't look at me.", "snorer": "That was {pet} snoring. Not me.", "singer": "{pet} leaves when I hum. Everyone's a critic."}
const TABLE := [["Has anybody fed {pet}?", "Twice. {pet} won't tell you that."], ["Is {pet} allowed on the sofa?", "Ask {pet}."], ["Something's got my foot.", "That's {pet}. Keep still."],
	["{pet} likes me best.", "{pet} likes your sandwich best."], ["Where's {pet} got to?", "Wherever it's warmest."]]

var pets                         # home_pets.gd
var life = null                  # crew_life.gd, once the crew are in
var jobs: Array = []
var fed := {}                    # cat | dog -> when its bowl was last filled
var full := {}                   # cat | dog -> is there anything in it
var t := 0.0
var call_t := 12.0
var pal_t := 0.0
var turn_t := 15.0

func _init(p):
	pets = p

# ---------------------------------------------------------------- favourites

## Who it likes best of these: by what they are like, and a little by chance.
static func takes_to(sort: String, name: String, crew: Array) -> int:
	var best := -1
	var bk := -INF
	for c in crew:
		var k := float(hash("%s %s %d" % [name, c.name, int(c.id)]) % 1000) * 0.0025
		for x in c.traits:
			k += float(TAKES_TO[sort].get(x, 0.0))
		if k > bk:
			bk = k
			best = int(c.id)
	return best

func _pals():
	var mine: Dictionary = pets.mine()
	var crew: Array = pets.g.crew.list()
	for k in mine:
		if crew.is_empty() or not crew.any(func(c): return int(c.id) == int(mine[k].get("pal", -1))):
			mine[k]["pal"] = takes_to(k, str(mine[k].name), crew)

static func is_pal(a: Dictionary, c: Dictionary) -> bool:
	return int(a.get("pal", -1)) == int(c.id)

## The favourite's name, "" with nobody aboard.
static func pal_name(g, a: Dictionary) -> String:
	for c in g.crew.list():
		if is_pal(a, c):
			return str(c.name)
	return ""

# --------------------------------------------------------------------- talk

## What this one of your crew has to say about your animals.
static func lines(g, c: Dictionary) -> Array:
	var out: Array = []
	var all = g.home.st().get("pets", {})
	if not all is Dictionary:
		return out
	for k in all:
		if not LINES.has(k) or not all[k] is Dictionary or str(all[k].get("name", "")) == "":
			continue
		var l: Array = PAL[k] if is_pal(all[k], c) else [LINES[k][int(c.seed) % LINES[k].size()]]
		for x in c.traits:
			if TRAITS.has(x) and l.size() < 3:
				l = l + [TRAITS[x]]
		out.append_array(l.map(func(q): return str(q).replace("{pet}", str(all[k].name))))
	return out

## Two at the table on the subject, or [].
func table(rng: RandomNumberGenerator) -> Array:
	if pets.list.is_empty():
		return []
	var nm := str(pets.list[rng.randi() % pets.list.size()].name)
	return TABLE[rng.randi() % TABLE.size()].map(func(q): return str(q).replace("{pet}", nm))

func _say(b: Dictionary, kind: String, a: Dictionary):
	if life.chat.cur.is_empty() and pets.s.modal == null and (b.p as Vector2).distance_to(pets.s.player.p) < 170.0:
		life.chat.say(b, str(SAY[kind][life.rng.randi() % SAY[kind].size()]).replace("{pet}", str(a.name)))

# ------------------------------------------------- what the crew get up to do

func job_of(a: Dictionary) -> Dictionary:
	for j in jobs:
		if is_same(j.a, a):
			return j
	return {}

func _free(a: Dictionary) -> bool:
	return str(a.mode) == "rest" and a.path.is_empty() and a.hop.is_empty() and not a.has("next") and float(a.petted) <= 0.0 and job_of(a).is_empty()

static func hands(c: Dictionary) -> bool:
	return not Look.is_bot(c) and not Look.shell(c) and not c.has("model")

## Can it be had for this? Dinner fetches one that is on its way somewhere too.
func _will(a: Dictionary, kind: String) -> bool:
	return _free(a) or (kind == "feed" and str(a.mode) == "rest" and float(a.petted) <= 0.0 and job_of(a).is_empty())

func bowl(sort: String) -> Vector2:
	return pets.beds[sort].bowl if pets.beds.has(sort) else Vector2.INF

## The stops of one of these chores (crew_chores.gd stops()), [] when it can't
## be done now. `with` on the last says which animal it is about.
func stops(b: Dictionary, kind: String) -> Array:
	if not hands(b.c):
		return []
	var l: Array = pets.list.filter(func(a): return _free(a) and (kind != "feed" or t - float(fed.get(a.sort, -INF)) > HUNGRY and bowl(a.sort) != Vector2.INF and bowl(a.sort).distance_to(pets.s.player.p) < pets.LEFT[a.sort] * 1.4))
	l.sort_custom(func(x, y): return _likes(b, x) > _likes(b, y))
	for a in l:
		match kind:
			"stroke":
				var p: Vector2 = beside(a.p, 26.0 if float(a.z) > 0.0 else REACH)
				if p != Vector2.INF:
					return [_stop(p, a.p, a)]
			"feed":
				var from: Array = life.places.filter(func(q): return str(q.kind) == "brew" and not life._taken(q, b))
				var p: Vector2 = beside(bowl(a.sort), REACH)
				if p != Vector2.INF and not from.is_empty():
					return [from[life.rng.randi() % from.size()], _stop(p, bowl(a.sort), a)]
			"play":
				if float(a.z) > 0.0 and a.sort == "dog" and life.rng.randf() < 0.5:
					continue                       # too comfortable
				var p := _pitch(a)
				if p != Vector2.INF:
					return [_stop(p, a.p, a)]
	return []

func _likes(b: Dictionary, a: Dictionary) -> float:
	return (300.0 if is_pal(pets.mine()[a.sort], b.c) else 0.0) - (a.p as Vector2).distance_to(b.p)

static func _stop(p: Vector2, to: Vector2, a: Dictionary) -> Dictionary:
	return {"kind": "chore", "p": p, "face": (to - p).angle(), "by": p, "seat": false, "with": a}

## Floor to kneel on beside something, to one side of it for preference.
func beside(q: Vector2, r: float) -> Vector2:
	for k in [1.0, 1.3, 1.7]:
		for d: Vector2 in [Vector2(-1, 0.15), Vector2(1, 0.15), Vector2(-0.7, 0.7), Vector2(0.7, 0.7), Vector2(0, 1), Vector2(0, -1)]:
			var p: Vector2 = q + d.normalized() * r * k
			if life.open(life.cell(p)) and pets.open(p, 5.0) and absf(pets.lift(p) - pets.lift(q)) < 2.0 and not life._seat_near(p):
				return p
	return Vector2.INF

## Open floor near it with room to roll a ball.
func _pitch(a: Dictionary) -> Vector2:
	for i in range(14):
		var c: Vector2 = life.nearest_free(a.p + Vector2.from_angle(life.rng.randf() * TAU) * life.rng.randf_range(20.0, 90.0))
		if c != Vector2.INF and not life._seat_near(c) and _far(c, a.sort) != Vector2.INF:
			return c
	return Vector2.INF

func _far(from: Vector2, sort: String) -> Vector2:
	for i in range(10):
		var p: Vector2 = from + Vector2.from_angle(life.rng.randf() * TAU) * life.rng.randf_range(THROW[sort][0], THROW[sort][1])
		if pets._straight(from, p, 7.0) and absf(pets.lift(p) - pets.lift(from)) < 1.0:
			return p
	return Vector2.INF

func weight(b: Dictionary) -> int:
	return 3 if pets.list.any(func(a): return is_pal(pets.mine()[a.sort], b.c)) else 1

func stay(kind: String) -> float:
	return life.rng.randf_range(STAY[kind][0], STAY[kind][1])

## crew_chores.gd pose(): how they look at it.
func pose(b: Dictionary, now: float) -> Dictionary:
	var k := str(b.chore.kind)
	if b.moving:
		return {"arms": "carry"} if k == "feed" and int(b.chore.n) > 1 else {}
	if b.place == null or not b.place.has("with"):
		return {}
	var a: Dictionary = b.place.with
	var j := job_of(a)
	if k == "play":
		return {"kneel": true, "arms": "work%d" % (1 if j.get("st", "") == "roll" and float(j.t) < 0.35 else 0)}
	if k == "stroke" and float(a.z) > 0.0:
		return {"arms": "rub%d" % (int(now * 2.4) % 2)}
	return {"kneel": true, "arms": "work%d" % (int(now * 2.0) % 2)}

# ----------------------------------------------------------------- each frame

func step(dt: float):
	life = pets.s.get("mates")
	if life == null or pets.list.is_empty():
		jobs = []
		return
	t += dt
	pal_t -= dt
	if pal_t <= 0.0:
		pal_t = 2.0
		_pals()
	for b in life.folk:
		if b.chore.is_empty() or not str(b.chore.kind) in KINDS:
			continue
		var pl = b.next if b.next != null else b.place
		if pl != null and pl.has("with") and not jobs.any(func(j): return is_same(j.b, b)) and _will(pl.with, str(b.chore.kind)):
			jobs.append({"b": b, "a": pl.with, "kind": str(b.chore.kind), "st": "", "t": 0.0, "ball": Vector2.INF, "n": 0})
	for j in jobs.duplicate():
		if not _goes_on(j):
			_end(j)
		else:
			call("_" + str(j.kind), j, dt)
	_call_over(dt)
	_get_up(dt)
	_laps(dt)

func _goes_on(j: Dictionary) -> bool:
	var b: Dictionary = j.b
	var a: Dictionary = j.a
	if not pets.list.any(func(x): return is_same(x, a)) or not life.folk.any(func(x): return is_same(x, b)):
		return false
	if j.st != "eat" and (b.chore.is_empty() or str(b.chore.kind) != str(j.kind)):
		return false
	return str(a.mode) in ["rest", "busy"] and not pets.wants_you(a)

func _end(j: Dictionary):
	jobs.erase(j)
	var a: Dictionary = j.a
	if str(a.mode) == "busy":
		a.mode = "rest"
		a.at = {"p": a.p}
		a.t = life.rng.randf_range(3.0, 6.0)
		a.pose = "_s"
		a.path = []
		a.erase("next")
	var b: Dictionary = j.b
	if not b.chore.is_empty() and str(b.chore.kind) == str(j.kind) and b.next == null:
		b.chore = {}                           # it has gone: so do they
		b.till = minf(float(b.till), life.t + 1.0)

func _there(j: Dictionary) -> bool:
	return not bool(j.b.moving) and j.b.next == null and j.b.place != null and j.b.place.has("with")

func _stroke(j: Dictionary, _dt: float):
	var a: Dictionary = j.a
	a.t = maxf(float(a.t), 1.0)                # it waits for them
	if not _there(j):
		return
	if (a.p as Vector2).distance_to(j.b.p) > 44.0:
		_end(j)                                # it had other ideas
		return
	if j.st == "":
		j.st = "on"
		_say(j.b, "stroke", a)
		if a.sort == "cat" and (a.p as Vector2).distance_to(pets.s.player.p) < 110.0:
			pets.g.audio.play("cat_purr", Vector2.ZERO, -15.0)
	a.petted = 0.3
	j.b.face = ((a.p as Vector2) - j.b.p).angle()

func _feed(j: Dictionary, dt: float):
	var a: Dictionary = j.a
	match str(j.st):
		"":
			if _there(j) and a.hop.is_empty():
				full[a.sort] = true
				fed[a.sort] = t
				_say(j.b, "feed", a)
				if _send(a, eats_at(a)):
					j.st = "come"
				else:
					_end(j)
		"come":
			if _settled(a):
				j.st = "eat"
				j.t = EAT
				a.mode = "busy"
		"eat":
			j.t = float(j.t) - dt
			a.pose = "_e"
			a.face = rotate_toward(float(a.face), (bowl(a.sort) - a.p).angle(), dt * 8.0)
			if float(j.t) <= 0.0:
				full[a.sort] = false
				_end(j)

## Where it stands with its nose over the bowl.
func eats_at(a: Dictionary) -> Vector2:
	var q := bowl(a.sort)
	var r := {"cat": 7.0, "terrier": 8.0}.get(a.kind, 11.5) as float
	for d: Vector2 in [Vector2(-1, 0.2), Vector2(1, 0.2), Vector2(0, 1), Vector2(0, -1), Vector2(0.7, 0.7), Vector2(-0.7, 0.7)]:
		var p: Vector2 = q + d.normalized() * r
		if pets.open(p, 4.0) and not life.folk.any(func(b): return (b.p as Vector2).distance_to(p) < 9.0):
			return p
	return q + Vector2(0, r)

## It walks there by itself (pets.gd _alone()), down off whatever it lies on.
func _send(a: Dictionary, p: Vector2) -> bool:
	return pets._set_off(a, {"p": p, "foot": p, "true": true})

func _settled(a: Dictionary) -> bool:
	return a.path.is_empty() and a.hop.is_empty() and not a.has("next")

func _play(j: Dictionary, dt: float):
	var a: Dictionary = j.a
	var b: Dictionary = j.b
	var hand: Vector2 = b.p + Vector2.from_angle(float(b.face)) * 9.0
	j.t = float(j.t) + dt
	if j.st == "":
		a.t = maxf(float(a.t), 1.0)
		if _there(j):
			_say(b, "play", a)
			if float(a.z) > 0.0 or (a.p as Vector2).distance_to(b.p) > 40.0:
				if not _send(a, beside(b.p, 18.0) if beside(b.p, 18.0) != Vector2.INF else a.p):
					_end(j)
					return
			j.st = "come"
		return
	match str(j.st):
		"come":
			j.ball = hand
			if _settled(a):
				a.mode = "busy"
				j.st = "wait"
				j.t = 0.0
		"wait":                                # eyes on the ball
			j.ball = hand
			a.pose = "_s"
			a.face = rotate_toward(float(a.face), ((j.ball as Vector2) - a.p).angle(), dt * 8.0)
			if float(j.t) > 1.1:
				var to := _far(b.p, a.sort)
				if to == Vector2.INF:
					_end(j)
					return
				j.merge({"st": "roll", "t": 0.0, "from": hand, "to": to, "n": int(j.n) + 1}, true)
				b.face = (to - b.p).angle()
		"roll":
			var gone := _roll(j)
			if float(j.t) > 0.25 and _run(a, j.to if gone else j.ball, dt) and gone:
				j.merge({"st": "back", "t": 0.0, "from": a.p}, true)
		"back":                                # a dog brings it, a cat bats it over
			if a.sort == "dog":
				j.ball = a.p + Vector2.from_angle(float(a.face)) * 12.0
				if _run(a, b.p + ((a.p as Vector2) - b.p).normalized() * 19.0, dt):
					j.merge({"st": "wait", "t": 0.0}, true)
			else:
				j.to = hand
				a.pose = "_g" if float(j.t) < 0.3 else "_s"
				if _roll(j) and _run(a, b.p + ((a.p as Vector2) - b.p).normalized() * 19.0, dt):
					j.merge({"st": "wait", "t": 0.0}, true)
			b.face = lerp_angle(float(b.face), ((a.p as Vector2) - b.p).angle(), minf(1.0, dt * 6.0))

## The ball on its way; true once it lies still.
func _roll(j: Dictionary) -> bool:
	var whole := maxf(0.2, (j.from as Vector2).distance_to(j.to) / PACE)
	var u := minf(1.0, float(j.t) / whole)
	j.ball = (j.from as Vector2).lerp(j.to, 1.0 - (1.0 - u) * (1.0 - u))
	return u >= 1.0

## Flat out over open floor; true when there.
func _run(a: Dictionary, to: Vector2, dt: float) -> bool:
	var d: Vector2 = to - a.p
	var go: float = pets.KINDS[a.kind][1] * dt
	if d.length() <= maxf(go, 5.0):
		return true
	var p: Vector2 = a.p + d.normalized() * go
	if not pets.open(p, 3.0):
		return true
	a.p = p
	a.going = true
	a.face = rotate_toward(float(a.face), d.angle(), dt * 12.0)
	return false

# ------------------------------------------------------------ by their side

## Who sits where this place on the furniture is, {} for nobody.
func sitter(q: Dictionary) -> Dictionary:
	if life != null and float(q.get("z", 0.0)) > 0.0 and not q.get("own", false):
		for b in life.folk:
			if bool(b.sit) and not bool(b.moving) and (b.p as Vector2).distance_to(q.p) < 13.0:
				return b
	return {}

## Room for it there? A cat takes a lap for a place, most of all its favourite's.
func fits(a: Dictionary, q: Dictionary) -> int:
	var b := sitter(q)
	if b.is_empty():
		return 1
	return 0 if a.sort == "dog" or not hands(b.c) else (6 if is_pal(pets.mine()[a.sort], b.c) else 1)

## Somebody sat down where one lay, or it jumped up to them: a cat is on their
## lap from then on, a dog makes room.
func _laps(dt: float):
	for a in pets.list:
		if float(a.z) <= 0.0 or not a.hop.is_empty() or not a.path.is_empty() or str(a.mode) != "rest":
			continue
		var b := sitter(a.at)
		if b.is_empty():
			if a.get("lap", false):
				a.lap = false
				a.p = a.at.p
				a.z = a.at.z
				a.at["front"] = a.front
		elif fits(a, a.at) > 0:
			if not a.get("lap", false):
				a["front"] = float(a.at.get("front", 6.0))
			a["lap"] = true
			var ax := Vector2.from_angle(float(b.face))
			a.p = (b.p as Vector2) + ax * 7.0
			a.z = LAP
			a.at["front"] = a.front if ax.y > -0.3 else 7.5       # their back to you: it is behind them
			if str(a.pose) in ["_g", "_t", ""]:
				a.pose = "_l"
			if str(a.pose) != "_s":
				a.face = rotate_toward(float(a.face), float(b.face) + PI * 0.5, dt * 3.0)
		else:
			var q := _side_of(a, b)
			if not q.is_empty():
				pets._set_off(a, q)


## Places on the floor by whoever is sitting about: [{p, foot, by}].
func sides(a: Dictionary) -> Array:
	var out: Array = []
	if life == null:
		return out
	for b in life.folk:
		if bool(b.moving) or b.place == null or not str(b.place.kind) in ["seat", "side"]:
			continue
		var q := _side_of(a, b)
		if q.is_empty():
			continue
		for i in range(5 if is_pal(pets.mine()[a.sort], b.c) else 1):
			out.append(q)
	return out

func _side_of(a: Dictionary, b: Dictionary) -> Dictionary:
	for r in ([24.0, 29.0, 35.0] if a.kind == "dog" else [16.0, 21.0, 27.0, 33.0]):
		for d: Vector2 in [Vector2(1, 0.3), Vector2(-1, 0.3), Vector2(0.6, 0.8), Vector2(-0.6, 0.8), Vector2(0, 1), Vector2(1, -0.4), Vector2(-1, -0.4)]:
			var p: Vector2 = b.p + d.normalized() * r
			if pets.open(p, 6.0) and life.open(life.cell(p)) and not pets.list.any(func(x): return not is_same(x, a) and (x.p as Vector2).distance_to(p) < 14.0):
				return {"p": p, "foot": p, "face": ((b.p as Vector2) - p).angle(), "by": int(b.c.id)}
	return {}

## Somebody at the table puts their cup down to see to one of them.
func _get_up(dt: float):
	turn_t -= dt
	if turn_t > 0.0:
		return
	turn_t = life.rng.randf_range(TURNS[0], TURNS[1])
	if life.alarm or not jobs.is_empty():
		return
	var l: Array = life.folk.filter(func(b): return hands(b.c) and b.next == null and b.chore.is_empty() and b.place != null and not life.game.plays(b) and not pets.g.bonds.wants(b.c))
	if l.is_empty():
		return
	var b: Dictionary = l[life.rng.randi() % l.size()]
	var from: int = life.rng.randi() % KINDS.size()
	for i in range(KINDS.size()):              # whichever of them can be done
		if life.chores.give(b, KINDS[(from + i) % KINDS.size()]):
			return

func _call_over(dt: float):
	call_t -= dt
	if call_t > 0.0:
		return
	call_t = life.rng.randf_range(CALLS[0], CALLS[1])
	var l: Array = pets.list.filter(func(a): return _free(a) and str(a.pose) != "_z")
	if l.is_empty() or life.alarm:
		return
	var a: Dictionary = l[life.rng.randi() % l.size()]
	var all := sides(a).filter(func(q): return (q.p as Vector2).distance_to(a.p) > 40.0 and (q.p as Vector2).distance_to(a.p) < 300.0)
	if all.is_empty():
		return
	var q: Dictionary = all[life.rng.randi() % all.size()]
	if pets._set_off(a, q):
		for b in life.folk:
			if int(b.c.id) == int(q.by):
				_say(b, "call", a)

# ------------------------------------------------------------------ drawing

func draw(v):
	for k in pets.beds:
		var p: Vector2 = bowl(k)
		if p != Vector2.INF and pets.s.visible_at(p, 20.0):
			v.put("vx_own_bowl_%d@%s" % [1 if full.get(k, false) else 0, pets.mine()[k].cloth], p, 0.0, 1.0, Color(0, 0, 0, 1), pets.lift(p), p.y - 2.0)
	for j in jobs:
		if j.kind == "play" and j.ball != Vector2.INF and str(j.st) != "":
			var p: Vector2 = j.ball
			var held: float = 5.0 if str(j.st) == "back" and j.a.sort == "dog" else (3.0 if str(j.st) == "wait" else absf(sin(float(j.t) * 9.0)) * 3.0 * maxf(0.0, 1.0 - float(j.t)))
			v.put("vx_own_ball", p, float(j.t) * 7.0, 1.0, Color(0, 0, 0, 1), pets.lift(p) + held, p.y + 1.0)
