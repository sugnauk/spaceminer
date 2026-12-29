extends "res://src/stations/deep_life.gd"
## Life on the prison ship (prison_ship.gd). Guards on their shift: a card game and
## bunks, a meal at the mess table, a dog on the spine. When its breakers are
## pulled one of them walks over to see. In a riot the prisoners have the run of the
## place instead: they sit round the drum fires in what they were wearing.
##
##   trusties   prisoners who are let out to work. Talk to one: the first pulls the
##              watch post's breakers, the second has the cell key (or knows which
##              wing), then they wait by the hatch
##   officers   tied up in a riot. Cut loose, the first shuts a wing for you, or
##              has the key in his boot; the second blinds the watch post
##   the cells  asleep on the bunk, sitting, pacing; they call to you when you pass,
##              and stand at the bars once the alarm has gone

const LOOKS_T := 3.0
const SPINE := ["The spine, amidships", "The spine, forward", "The aft hall", "The forward hall", "The spine, aft"]
const TELL := {"late": "Night on the ship: half the watch is asleep", "supper": "Trays and spoons further up: the watch is eating", "idle": "Cards and voices up ahead: nobody is expecting you"}
const RIOT_TELL := "Fires in the halls, and singing. They think they've won"
const PASS := ["Psst. You're not a guard.", "Hey! Over here! I'm innocent!", "Got anything to eat?", "Take me with you!", "Keep your voice down. They've a dog.", "Third week without a lamp."]
const LOUD_PASS := ["Let us out!", "Open the doors!", "Get them!"]

var seeing := {}                 # {e, t}: whoever has gone to see about the breakers
var looked := false

func riot() -> bool:
	return s.riot()

func wants() -> Array:
	var post := ["The watch post", "The spine, forward", "The forward hall"]
	if riot():
		return [["cards", SPINE, 3], ["cots", ["The spine, aft", "The aft hall", "The spine, forward", "The forward hall"], 2], ["talk", SPINE, 2]]
	match watch:
		"late":
			return [["cots", post, 3], ["cards", post, 2], ["talk", SPINE, 2]]
		"supper":
			return [["supper", post, 3], ["talk", SPINE, 2], ["cots", post, 1]]
	return [["cards", post, 4], ["talk", SPINE, 2], ["cots", post, 1]]

func _place_all():
	if riot():
		extra = 2
		for p in s.fires:
			_by_fire(p)
	else:
		for pr in s.props:
			if str(pr[0]) == "vx_ph_mess":
				_mess(pr[1])
				break
	super()

func _room_of(p: Vector2) -> int:
	return s.names.find(s.gr.place(floori(p.x / T), floori(p.y / T)))

func _seats_at(k: String, p: Vector2, l: Array, most: int) -> bool:
	var ok := l.filter(func(q): return s.floor_at(p + q[0] * 1.3) and not s.blocked(p + q[0] * 1.3, 5.0) and s.uses.all(func(u): return (u.p as Vector2).distance_to(p + q[0]) > 30.0))
	if ok.size() < 2 or _room_of(p) < 0:
		return false
	var n := nook(k, p, ok)
	n.half = Vector2(44, 34)
	n.room = _room_of(p)
	n.most = most
	return true

func _by_fire(p: Vector2):
	if _seats_at("fire", p, [[Vector2(-25, 3), 0.0, "eat"], [Vector2(25, 3), PI, "warm"], [Vector2(-10, -23), PI * 0.4, "talk"], [Vector2(13, -22), PI * 0.6, "talk"]], 3):
		for q in nooks[-1].seats:
			if str(q.do) != "talk":
				_put("vx_pt_stool", q.p, 0.0, Vector2.ZERO, -0.3)

func _mess(p: Vector2):
	_seats_at("mess", p, [[Vector2(-22, -20), PI * 0.5, "eat"], [Vector2(22, -20), PI * 0.5, "eat"], [Vector2(0, 20), -PI * 0.5, "eat"]], 3 if watch == "supper" else 1)

func wing(e: Dictionary) -> bool:
	return s.wings.any(func(w): return int(w.i) == int(e.room))

func may(e: Dictionary, n: Dictionary) -> bool:
	return int(e.room) == int(n.room) or not wing(e) and not s.wings.any(func(w): return int(w.i) == int(n.room)) and int(e.room) != s.goal_room and s.room_centre(int(e.room)).distance_to(n.p) < 620.0

func _spare_rooms() -> Array:
	return range(s.names.size()).filter(func(i): return not s.wings.any(func(w): return int(w.i) == i))

func dress(e: Dictionary):
	if riot():
		s._rioter(e)

func _people():
	super()
	if not riot():
		dog(["The spine, amidships", "The spine, forward", "The spine, aft", "The aft hall", "The forward hall"])

# ------------------------------------------------- trusties, and tied officers

func _workers():
	if riot():
		for nm in SPINE:
			if s.names.has(nm) and workers.size() < 2:
				var p := spot(s.names.find(nm), Vector2(13, 12))
				if p != Vector2.INF:
					nooks.append({"k": "tied", "p": p, "half": Vector2(16, 14), "seats": [], "room": s.names.find(nm)})
					hand(p, "officer", "An officer", {"tied": true, "face": PI * 0.5})
		return
	hauler(["The spine, forward", "The spine, amidships", "The spine, aft"] if not s.second() else ["The forward hall", "The forward hall"], "inmate", "A trusty", "vx_ph_laundry")
	for pr in s.props:                   # at the laundry, sorting
		if str(pr[0]) == "vx_ph_laundry" and workers.size() < 3:
			var p: Vector2 = pr[1] + Vector2(0, 21)
			if not s.blocked(p, 6.0) and s.floor_at(p) and walks(p) and p.distance_to(s.hatch) > DOOR_R and s.uses.all(func(u): return (u.p as Vector2).distance_to(p) > OFF) \
					and not workers.any(func(a): return a.has("ends") and a.ends.any(func(q): return q.distance_to(p) < 50.0)):
				hand(p, "inmate", "A trusty", {"rock": pr[1], "does": "type"})

func _use(k: String) -> Dictionary:
	for u in s.uses:
		if str(u.k) == k and not bool(u.shut):
			return u
	return {}

func _wing_left(a: Dictionary) -> Dictionary:
	return handy(a, s.uses.filter(func(u): return str(u.k) == "mouth" and not bool(u.shut) and not s.quiet(int(u.i)) and not s.in_wing(s.player.p, int(u.i))))

func help(a: Dictionary) -> String:
	var officer: bool = str(a.folk.job) == "officer"
	if str(s.sv()) == "riot" and not given.has("wing") and not _wing_left(a).is_empty():
		a.use = _wing_left(a)
		says(a, "They took my gun, not my hands. I'll shut %s on them. You see to the one on the bridge." % str(s.wings[int(a.use.i)].name).replace("Wing", "wing"))
		return "wing"
	var dark: bool = s.watch_on and not given.has("dark") and not _use("breaker").is_empty() and way(a.p, _use("breaker").p) < FAR
	if dark and not (officer and _knows()):
		says(a, "I know where the breakers are. Without that light they see nothing. Give me a minute." if officer else "I mop round those breakers every day. Nobody looks at me. Give me a minute, and the light goes out.")
		return "dark"
	if _knows():
		_tell_it(a, officer)
		return ""
	says(a, "I'll wait by the hatch. Don't be long." if officer else "Then I was never here. I'll be by your hatch, if there's a seat.")
	return ""

## Is there a key to give, or a wing to name?
func _knows() -> bool:
	return not _use("key").is_empty() and not s.key or not _use("log").is_empty()

func _tell_it(a: Dictionary, officer: bool):
	if not _use("key").is_empty():
		says(a, "They searched my pockets. Nobody ever searches the boots. Here, the cell key." if officer else "Here. The cell key. It fell in the laundry, as far as anybody knows.")
		s.used(_use("key"))
		return
	says(a, "The one they whisper about? I bring the trays. I'll tell you which wing.")
	s.used(_use("log"))

func _help(a: Dictionary, dt: float):
	if str(a.job) == "wing":
		if bool(a.use.shut):
			a.mood = "run"
		elif does(a, a.use.p, (a.use.p as Vector2) + Vector2(0, -16), dt):
			s.used(a.use)
		return
	var u := _use("breaker")
	if u.is_empty() or not s.watch_on:
		a.mood = "run"
	elif does(a, u.p, u.at, dt):
		s.used(u)

# ---------------------------------------------------------------- each frame

func tell() -> String:
	return RIOT_TELL if riot() else str(TELL[watch])

func step(dt: float):
	super(dt)
	if looked or s.watch_on or not s.lights or s.alarm or riot() or dt <= 0.0:
		return
	looked = true
	var l: Array = s.enemies.filter(func(e): return not e.dead and str(e.state) == "patrol" and str(e.role) == "" and not e.has("dog") and not wing(e) and not e.boss and doing(e) != "sleep" and int(e.room) != s.goal_room)
	var at: Vector2 = s.uses.filter(func(u): return str(u.k) == "breaker")[0].p
	l.sort_custom(func(a, b): return a.p.distance_to(at) < b.p.distance_to(at))
	if not l.is_empty():
		leave(l[0])
		seeing = {"e": l[0], "p": at, "t": 0.0}
		say(l[0], "Who's been at the breakers?")
		g.notify("One of them is coming to see about the light", Color("#ffb347"))

func idle(e: Dictionary, sp: float, dt: float) -> bool:
	if not is_same(e, seeing.get("e")):
		return super(e, sp, dt)
	e.moving = false
	if e.p.distance_to(seeing.p) > 24.0 and float(seeing.t) <= 0.0:
		s.walk_path(e, seeing.p, sp * 0.6, dt)
		return true
	seeing.t = float(seeing.t) + dt
	e.face = s.turn(float(e.face), -PI * 0.5 + (0.0 if float(seeing.t) < 1.6 else 2.4), dt, 4.0)
	if float(seeing.t) > LOOKS_T:
		say(e, "Burnt out. That's a job for the morning.")
		seeing = {}
	return true

func _calls() -> bool:
	if super():
		return true
	for c in s.cells:
		if str(c.kind) != "" and not c.open and not c.has("said") and not c.get("asleep", false) and s.player.p.distance_to(c.at) < 120.0 and called.size() < 6:
			c.said = true
			called[c] = true
			var l: Array = LOUD_PASS if s.alarm or riot() else PASS
			g.notify("From a cell: \"%s\"" % str(l[called.size() % l.size()]), TEAL)
			return true
	return false

# ---------------------------------------------------------------- the cells

## What the one in this cell is up to: "bars", "bunk" (asleep), "sit" or "pace".
func cell_does(c: Dictionary) -> String:
	if s.alarm or s.player.p.distance_to(c.at) < 110.0 or str(c.kind) == "crew":
		return "bars"
	return ["bunk", "sit", "bars", "pace", "sit", "bunk" if watch == "late" else "pace"][int(c.who.seed) % 6]

## Draws them. False: standing at the bars, as before.
func draw_cell(v, c: Dictionary) -> bool:
	var who: Dictionary = c.who
	var side: float = 1.0 if s.flip else -1.0
	var bed: Vector2 = (c.p as Vector2) + Vector2(24.0 * side, -4 if c.north else 0)
	match cell_does(c):
		"bunk":
			v.put("vx_folk_%s_down" % str(who.job), bed + Vector2(0, -2), PI * 0.5, 1.0, Folk.Wardrobe.cloth(int(who.cloth)), 10.0, bed.y + 19.0)
		"sit":
			Folk.draw(v, who, bed + Vector2(-13.0 * side, 4), PI if side > 0.0 else 0.0, 0.0, bed.y + 19.0, 0.0, false, "slate0" if int(who.seed) % 2 else "sit", "sit", 0.35 * sin(s.t * 0.4 + float(int(who.seed) % 9)))
		"pace":
			var u: float = s.t * 0.22 + float(int(who.seed) % 13)
			var k := pingpong(u, 1.0)
			var p: Vector2 = (c.at as Vector2) + Vector2(lerpf(-13.0, 15.0, k) * -side, 0)
			Folk.draw(v, who, p, (0.0 if (fmod(u, 2.0) < 1.0) == (side < 0.0) else PI), 0.0, p.y + 0.1, u * 28.0, true)
		_:
			return false
	return true
