extends RefCounted
## A boss you have to learn (scene.duel, derelict.gd): attacks with their own
## wind-ups, played in set orders, and a weak spot that only shows once an
## order is over. This is the part every such boss shares; what one of them
## looks like and does is its own file in duels/, named in MOVESETS by the key
## the boss has in bosses.gd.
##
## The fight (ph):
##   wait   the boss is at work and can't be hurt; the last guards in the room
##          are yours to deal with first
##   intro  the doors drop shut, the camera goes to the boss, the name comes up
##   fight  see below
##   turn   health down to the next CUTS: a new phase, a word, a changed room
##   fell   you went down, but have a try left: back at the door, all new
##   won    it is over
##
## In a fight the boss picks an order (the moveset's SEQS) that suits how far
## off you are, never the same one twice running, walks into reach, plays its
## moves one after the other and ends in an opening (OPENS): that is when to
## shoot. Between openings plate stops most of it.
##
## A move (the moveset's MOVES):
##   t        s it takes; link: when the next one may cut in
##   keys     [[s, pose, ease]]: smooth, "in" (a blow) or "out"
##   hits     [{at, to, k: arc|disc|ring, r, a: [from, to], d: how far in
##            front, dmg, push, safe: this near it goes over you}]: where it lands and when. Rolling through one
##            is a dodge, and a dodge pays (EDGE_T)
##   track    s it goes on turning to you; rate: how fast (rad/s)
##   go       [from s, to s, how far] a lunge
##   do       [[s, name]]: told to the moveset's event()
##   cue      the sound that says which one is coming
##
## A moveset has: HP, HARD, POSES, MOVES, SEQS, OPENS, SAY, setup(), reset(), event(),
## tick() (true: it runs this move itself), pose(), step(), draw(), draw_fx(),
## turned(phase), over(), gate (the model that shuts you in), col (its voice)
## and, if it likes, away() (nowhere to be hit) and light() (the lamps in its
## arena). duels/fighter.gd has most of that for bosses built like people.

const MOVESETS := {"tinman": "res://src/onfoot/duels/tinman.gd", "ivy": "res://src/onfoot/duels/ivy.gd",
	"dax": "res://src/onfoot/duels/dax.gd", "keeper": "res://src/onfoot/duels/keeper.gd",
	"vale": "res://src/onfoot/duels/vale.gd", "greenwing": "res://src/onfoot/duels/greenwing.gd",
	"marshal": "res://src/onfoot/duels/marshal.gd", "king": "res://src/onfoot/duels/king.gd",
	"malo": "res://src/onfoot/duels/malo.gd", "vesna": "res://src/onfoot/duels/vesna.gd",
	"thorn": "res://src/onfoot/duels/thorn.gd", "warden": "res://src/onfoot/duels/warden.gd",
	"holt": "res://src/onfoot/duels/holt.gd", "kell": "res://src/onfoot/duels/kell.gd"}
## Rooms these bosses need, in tiles (site_layout.gd; on a planet lair_gen.gd,
## in the war base warbase_raid.gd). Holt and Kell have theirs already: they
## are no contracts, vault_raid.gd and dock_raid.gd put them on (stage()).
const ARENAS := {"tinman": Vector2i(20, 13), "ivy": Vector2i(20, 13), "dax": Vector2i(22, 13), "keeper": Vector2i(20, 14),
	"vale": Vector2i(20, 13), "greenwing": Vector2i(21, 14), "marshal": Vector2i(22, 14), "king": Vector2i(22, 15),
	"malo": Vector2i(21, 14), "vesna": Vector2i(22, 14), "thorn": Vector2i(21, 14), "warden": Vector2i(22, 14)}

const CUTS := [0.66, 0.33]       # share of health where a new phase starts
const PLATE := 0.12              # of a shot gets through between openings
const BEHIND := 0.35             # ... from behind, where most of them are softer
const OPEN_K := 1.5              # a weak spot, showing
const EDGE_T := 2.0              # s after a dodge that your shots bite harder
const EDGE_K := 1.35
const EDGE_PLATE := 0.4
const SLOW_T := 0.28             # s time holds back after one
const SLOW_K := 0.35
const ROLL_CD := 0.45            # derelict.gd ROLL_CD, quicker in here
const ROLL_KEEP := 0.25          # a roll asked for this much too early still comes
const TRIES := 3
const SPOIL_T := 3.2             # s a move that went wrong leaves them open
const INTRO := 2.6
const AGAIN := 1.0               # the same, on a second try
const TURN_T := 2.3
const FELL_T := 1.9
const REST := [1.0, 0.8, 0.65]   # s of walking between orders, a phase
const NEAR := 38.0               # a lunge stops this short of you
const GOLD := Color("#ffd27a")
const NAP_T := 4.0               # s it takes one you found asleep to be a danger
const PROVOKE := 12               # hits on his plate and he won't wait for his guards
const FONT := preload("res://assets/fonts/Rajdhani-Bold.ttf")

var s
var g
var e := {}                      # the boss, one of scene.enemies
var b = null                     # its moveset
var key := ""
var ph := "off"
var pt := 0.0                    # s in this ph
var phase := 0
var tries := TRIES
var box := Rect2()               # the arena, world units
var door := Vector2.ZERO         # where you start again
var gates: Array = []            # {p, r: Rect2, a}
var ways: Array = []             # tiles to keep clear: the ways in
var up := 0.0                    # how high its floor is, on a planet
var at := Vector2.ZERO           # the boss, whatever else tries to move it
var yaw := 0.0
var seq: Array = []
var last_seq := ""
var ending := ""
var si := 0
var mv := ""
var mt := 0.0
var landed := {}
var told := {}
var opened := {}                 # {k, t, spot} while a weak spot shows
var rest := 0.0
var spoil := ""                  # a move that will go wrong for them, and when in it
var spoil_at := 0.0
var near_t := 0.0                # s left to walk into reach
var pick := {}                   # the order it has in mind
var edge := 0.0
var slow_t := 0.0
var keep_roll := 0.0
var glance := false              # the last shot of yours only met plate
var falls := 0
var dodges := 0
var cleared := false
var provoked := 0                # hits he took before the fight
var rng := RandomNumberGenerator.new()

func _init(scene):
	s = scene

static func fits(m: Dictionary) -> bool:
	return MOVESETS.has(str(m.get("named", ""))) and str(m.get("type", "")) == "bounty"

static func arena(m: Dictionary) -> Vector2i:
	return ARENAS.get(str(m.get("named", "")), Vector2i.ZERO) if fits(m) else Vector2i.ZERO

func on() -> bool:
	return b != null

func live() -> bool:
	return ph == "fight"

## Nobody can be hurt just now, you or the boss.
func calm() -> bool:
	return ph in ["intro", "turn", "fell"]

## You can't do anything just now.
func holds() -> bool:
	return ph == "intro" or ph == "fell"

## The doors are shut: whoever is coming from outside waits.
func shut_in() -> bool:
	return ph in ["intro", "fight", "turn", "fell"]

func owns(x: Dictionary) -> bool:
	return b != null and is_same(x, e)

func setup():
	g = s.g
	if not fits(s.mission) or s.ship_mode:
		return
	for x in s.enemies:
		if str(x.get("named", "")) == str(s.mission.named):
			e = x
	if e.is_empty():
		return
	# a planet or a war base says where its arena is: {r, holes: the tiles that
	# shut, up}. A derelict's is its goal room.
	var own: Dictionary = s.duel_ground() if s.has_method("duel_ground") else {}
	var r: Rect2i = own.get("r", s.rooms[s.goal_room])
	ways = own.holes if own.has("holes") else s.plan.doors
	up = float(own.get("up", 0.0))
	stage(str(e.named), e, Rect2(Vector2(r.position) * s.T, Vector2(r.size) * s.T))
	_make_safe(r)
	for q in own.holes if own.has("holes") else s.SitePower._seal_tiles(s, s.goal_room):
		var side: bool = q.x < r.position.x or q.x >= r.end.x
		var sq := Rect2(Vector2(q) * s.T, Vector2(s.T, s.T))
		gates.append({"p": sq.get_center(), "r": sq, "a": PI * 0.5 if side else 0.0})

## Puts a fight on: which one, who it is (one of scene.enemies), and where.
## Whoever calls it says what shuts you in (gates).
func stage(k: String, who: Dictionary, room: Rect2):
	g = s.g
	key = k
	e = who
	rng.seed = int(s.mission.get("seed", 7)) ^ 0xd0e1
	b = load(MOVESETS[key]).new(self)
	box = room
	at = b.setup()
	e.p = at
	e.duel = true
	e.r = b.WIDE
	e.max_hp = float(b.HP) * (0.7 + 0.1 * float(s.tier_n()))
	e.hp = e.max_hp
	e.state = "fight"
	ph = "wait"
	spoil = str(s.mission.get("run_fx", {}).get("spoil", ""))
	if spoil != "":
		spoil_at = float(g.runs.RUNS[str(s.mission.run)].spoil.get("at", float(b.MOVES[spoil].do[0][0]) - 0.02))

## A dead station's holes and sentry guns stay out of the arena, and so do a
## facility's cameras and alarm panels.
func _make_safe(r: Rect2i):
	if not (s.sec as Dictionary).is_empty():
		s.sec.cams = s.sec.cams.filter(func(x): return not box.has_point(x.p))
		for x in s.sec.panels.duplicate():
			if box.has_point(x.p):
				s.sec.panels.erase(x)
				s.solids.erase(Rect2(x.p - Vector2(8, 5), Vector2(16, 10)))
	if s.power.is_empty():
		return
	for k in ["vac", "vent"]:
		for q in (s.power[k] as Dictionary).keys():
			if r.has_point(Vector2i(q)):
				s.power[k].erase(q)
	for x in s.power.turrets.duplicate():
		if box.has_point(x.p):
			s.power.turrets.erase(x)
			s.enemies.erase(x)

## What a blow of `dmg` is worth here: harder contracts hit harder.
func bite(dmg: float) -> float:
	return dmg * float(b.HARD) * (0.7 + 0.1 * float(s.tier_n()))

# ------------------------------------------------------------------- phases

func step(dt: float):
	if b == null or s.dead:
		return
	pt += dt
	edge = maxf(0.0, edge - dt)
	keep_roll = maxf(0.0, keep_roll - dt)
	if keep_roll > 0.0 and float(s.player.roll) <= 0.0 and float(s.player.roll_cd) <= 0.0:
		keep_roll = 0.0
		s.roll()
	match ph:
		"wait":
			if not cleared:
				_clear_out()
			if _alone() or provoked >= PROVOKE:
				_shut()
				begin("intro")
		"intro":
			if pt >= (INTRO if falls == 0 else AGAIN):
				begin("fight")
				rest = 0.5
				if e.get("asleep", false):       # a run's quiet job: the first seconds are yours (site_run.gd)
					e.erase("asleep")
					s.mission.run_awake = true
					open_up(b.NAP, NAP_T)
		"turn":
			if pt >= TURN_T:
				begin("fight")
				rest = 0.35
		"fell":
			if pt >= FELL_T:
				_again()
	if ph in ["fight", "intro", "turn", "fell"]:
		s.music_heat = 3.0
	b.step(dt)
	_shove()

func begin(to: String):
	ph = to
	pt = 0.0
	if to == "intro":
		s.player.moving = false
		s.player.roll = 0.0
		stop()
		b.met(falls == 0)
		if falls == 0:
			g.comms.say(str(e.name), str(s.mission.get("site", "")), str(e.get("line", "")), b.col, true, true)

## Only you and the boss are left in here.
## Nobody starts inside a pillar or an anvil: his floor is dressed after
## everyone has been given a place.
func _clear_out():
	cleared = true
	for x in s.enemies + s.drops:
		if not owns(x) and box.has_point(x.p):
			x.p = s.clear_spot(x.p)

func _alone() -> bool:
	if not box.grow(-14.0).has_point(s.player.p):
		return false
	for x in s.enemies:
		if not x.dead and not x.get("surrendered", false) and not is_same(x, e) and box.grow(s.T).has_point(x.p):
			return false
	return true

func _shut():
	door = s.player.p
	for q in gates:
		s.solids.append(q.r)
	for a in s.allies:
		if not a.down and not box.has_point(a.p):
			a.p = s.clear_spot(door + Vector2(rng.randf_range(-26.0, 26.0), 14.0))
	_ways()
	g.audio.play("hangar_door", Vector2.ZERO, -4.0)

func _ways():
	if s.astar != null:              # nobody plans a way across open ground
		s.build_nav()
	if s.bot != null:
		s.bot.new_ways()

func shut() -> float:
	return clampf(pt / 0.5, 0.0, 1.0) if ph == "intro" and falls == 0 else (0.0 if ph in ["wait", "off"] else (1.0 - clampf(pt - 1.2, 0.0, 1.0) if ph == "won" else 1.0))

func stop():
	seq = []
	si = 0
	pick = {}
	mv = ""
	mt = 0.0
	opened = {}

## You are down. True: there is a try left, so it isn't the end of the job.
func fall() -> bool:
	if b == null or not ph in ["fight", "turn"] or tries <= 1:
		return false
	tries -= 1
	falls += 1
	s.player.hp = 1.0
	s.player.roll = 0.0
	s.player.moving = false
	stop()
	begin("fell")
	g.audio.play("foot_kill", Vector2.ZERO)
	return true

func _again():
	s.player.p = door
	s.player.hp = g.personal.max_hp()
	s.player.shield = g.personal.max_shield()
	s.player.stam = g.personal.stamina_cap()
	s.player.reload = 0.0
	s.player.ammo = int(s.stats().mag)
	s.player.loaded = {}
	if g.get("loadout") != null:
		g.loadout.restock(false)
	var ps: Dictionary = g.personal.st()
	ps.grenades = maxi(int(ps.get("grenades", 0)), 2)
	ps.medpens = maxi(int(ps.get("medpens", 0)), 2)
	for x in s.allies:
		if x.down:
			x.down = false
			x.hp = float(x.max_hp) * 0.5
	s.bullets = s.bullets.filter(func(q): return bool(q.player))
	s.nades = []
	phase = 0
	e.hp = e.max_hp
	last_seq = ""
	b.reset()
	_ways()
	s.cam = s.player.p
	begin("intro")
	g.notify("Try %d of %d. Full health, magazines and medpens" % [TRIES - tries + 1, TRIES], Color("#8fe07a"))

# ---------------------------------------------------------------- the fight

## The boss's turn (step_enemy()).
func act(dt: float):
	e.p = at
	e.stagger = 0.0
	e.shocked = 0.0
	e.moving = false
	if ph == "fight":
		_fight(dt)
	b.live(dt)
	e.p = at
	e.face = yaw

func to_you() -> Vector2:
	return s.player.p - at

func turn_to(a: float, rate: float, dt: float):
	yaw = wrapf(yaw + clampf(angle_difference(yaw, a), -rate * dt, rate * dt), -PI, PI)

func walk(step: Vector2):
	at = s.move(at, step, float(b.BODY))

func _fight(dt: float):
	if not opened.is_empty():
		opened.t = float(opened.t) - dt
		if float(opened.t) <= 0.0:
			var was := str(opened.k)
			opened = {}
			b.closed(was)
			rest = REST[phase]
		return
	if mv != "":
		_play(dt)
		return
	if si < seq.size():
		_begin(str(seq[si]))
		return
	if not seq.is_empty():
		seq = []
		if ending != "":
			open_up(ending)
		else:
			rest = REST[phase]
		return
	# between orders: turn, walk, choose
	rest -= dt
	var d := to_you()
	turn_to(d.angle(), 2.6, dt)
	if d.length() > float(b.REACH) * 0.8:
		walk(Vector2.from_angle(yaw) * float(b.SPEED) * (1.0 + 0.15 * phase) * (1.0 if d.length() < 130.0 else 1.5) * dt)
		e.moving = true
	if rest > 0.0:
		return
	if pick.is_empty():
		pick = _choose(60.0)
		near_t = 1.8
	near_t -= dt
	if near_t <= 0.0 and d.length() >= float(pick.get("far", 999.0)):
		pick = _choose(0.0)                # you kept away: something that reaches
	elif near_t > 0.0 and (d.length() >= float(pick.get("far", 999.0)) or absf(angle_difference(yaw, d.angle())) > 0.7):
		return
	seq = (pick.moves as Array).duplicate()
	ending = str(pick.get("end", ""))
	last_seq = str(pick.k)
	pick = {}
	si = 0

## An order that suits how far off you are, give or take a few steps.
func _choose(give: float) -> Dictionary:
	var d := to_you().length()
	var orders := _orders()
	if spoil != "" and not s.mission.get("run_spoiled", false):
		for q in orders:                 # the one you ruined: that is what they reach for
			if (q.moves as Array).has(spoil):
				return q
	var all: Array = orders.filter(func(q): return str(q.k) != last_seq)
	var fit: Array = all.filter(func(q): return d < float(q.get("far", 999.0)) + give and d >= float(q.get("near", 0.0)))
	if fit.is_empty():
		fit = all
	return fit[rng.randi() % fit.size()]

## This phase's orders, without a move that has gone wrong for good.
func _orders() -> Array:
	if spoil == "" or not s.mission.get("run_spoiled", false):
		return b.SEQS[phase]
	var out: Array = []
	for q in b.SEQS[phase]:
		var ms: Array = (q.moves as Array).filter(func(x): return str(x) != spoil)
		if not ms.is_empty():
			out.append((q as Dictionary).merged({"moves": ms}, true))
	return out

## A move your run ruined (careers/runs.gd `spoil`) fails in front of you.
func _misfire():
	var d: Dictionary = g.runs.RUNS[str(s.mission.run)].spoil
	s.mission.run_spoiled = true
	stop()
	open_up(str(b.CRACKED), SPOIL_T)
	e.hit = 1.0
	g.audio.play("foot_ricochet", Vector2.ZERO)
	g.comms.say(str(e.name), str(s.mission.get("site", "")), str(d.say), b.col, true, true)
	g.notify(str(d.note), Color("#8fe07a"))

func _begin(n: String):
	mv = n
	mt = 0.0
	landed = {}
	told = {}
	b.begin(n)
	var cue := str(b.MOVES[n].get("cue", ""))
	if cue != "":
		g.audio.play(cue, Vector2.ZERO, float(b.MOVES[n].get("db", -2.0)))

func _play(dt: float):
	var m: Dictionary = b.MOVES[mv]
	var was := mt
	mt += dt
	if mv == spoil and mt >= spoil_at and not s.mission.get("run_spoiled", false):
		_misfire()
		return
	if mt < float(m.get("track", 0.0)):
		turn_to(to_you().angle(), float(m.get("rate", 4.0)), dt)
	if m.has("go") and mt > float(m.go[0]) and was < float(m.go[1]) and to_you().length() > NEAR:
		walk(Vector2.from_angle(yaw) * float(m.go[2]) * dt / (float(m.go[1]) - float(m.go[0])))
	for i in range((m.get("do", []) as Array).size()):
		if mt >= float(m.do[i][0]) and not told.has(i):
			told[i] = true
			b.event(str(m.do[i][1]))
			if mv == "":
				return
	for i in range((m.get("hits", []) as Array).size()):
		var h: Dictionary = m.hits[i]
		if mt >= float(h.at) and was <= float(h.to) and not landed.has(i):
			if inside(h, s.player.p):
				landed[i] = true
				strike(float(h.dmg), float(h.get("push", 60.0)))
			for a in s.allies:
				if not a.down and not landed.has([i, a.slot]) and inside(h, a.p):
					landed[[i, a.slot]] = true
					s.hurt_ally(a, bite(float(h.dmg)), at)
	if b.tick(mv, mt, dt):
		return
	if mv != "" and mt >= float(m.t if si + 1 >= seq.size() else m.get("link", m.t)):
		mv = ""
		si += 1

## Where the lunge it is in will have taken it.
func ahead() -> Vector2:
	var m: Dictionary = b.MOVES.get(mv, {})
	if not m.has("go") or mt >= float(m.go[1]):
		return at
	var left := float(m.go[2]) * minf(1.0, (float(m.go[1]) - mt) / (float(m.go[1]) - float(m.go[0])))
	return at + Vector2.from_angle(yaw) * minf(left, maxf(0.0, to_you().length() - NEAR))

## Is p where this blow lands? from: where it is struck, if not from here.
func inside(h: Dictionary, p: Vector2, from := Vector2.INF) -> bool:
	var c := (at if from == Vector2.INF else from) + Vector2.from_angle(yaw) * float(h.get("d", 0.0))
	var d := p - c
	if d.length() > float(h.r) + 6.0:
		return false
	if d.length() < float(h.get("safe", 0.0)):
		return false
	if h.has("a"):
		var a := angle_difference(yaw, d.angle())
		if a < float(h.a[0]) or a > float(h.a[1]):
			return d.length() < 12.0
	return true

## A blow lands on you, unless you are rolling through it.
func strike(dmg: float, push := 60.0, from := Vector2.INF):
	if float(s.player.roll) > 0.0:
		dodged()
		return
	var p: Vector2 = at if from == Vector2.INF else from
	s.hurt_player(bite(dmg), p, true)
	if ph == "fight":
		shove(p, push)

func shove(from: Vector2, push: float):
	var d: Vector2 = s.player.p - from
	b.pushed = (d.normalized() if d.length() > 1.0 else Vector2.DOWN) * push * 6.0

func dodged():
	if edge > EDGE_T - 0.3:
		return
	dodges += 1
	edge = EDGE_T
	slow_t = SLOW_T
	g.audio.play("foot_whizz", Vector2.ZERO, -2.0)
	s.acts.glitter(s.player.p, "spark", 6, 12.0)

## derelict.gd _process(): time holds back for a moment after a close dodge.
func slow(dt: float) -> float:
	if slow_t <= 0.0:
		return dt
	slow_t -= dt
	if g.smoke or s.bot != null or g.settings.get("motion", false):
		return dt
	return dt * SLOW_K

func open_up(k: String, t := -1.0):
	var o: Dictionary = b.OPENS[k]
	stop()
	opened = {"k": k, "t": float(o.t) if t < 0.0 else t, "t0": float(o.t) if t < 0.0 else t, "spot": str(o.spot)}
	b.opening(k)
	if s.spare_mags() <= 0 and int(s.player.ammo) < int(s.stats().mag) / 2:
		_mags("A guard's magazines, in the rubble")

## A fight this long takes more than you carried in: full magazines with every
## new phase, and when you are down to nothing.
func _mags(why: String):
	if g.get("loadout") == null:
		return
	g.loadout.restock(false)
	if s.bot == null:
		g.notify(why, Color("#8fe07a"))

## Which of its weak spots can be hit from here: "" when it is all plate.
func bare(from: Vector2) -> bool:
	var spot := str(opened.get("spot", "")) if not opened.is_empty() else str(b.showing())
	if spot == "":
		return false
	if spot == "front":
		return absf(angle_difference(yaw, (from - at).angle())) < 1.35
	if spot == "back":
		return absf(angle_difference(yaw, (from - at).angle())) > 1.25
	return true

## It is somewhere no shot can reach (Ivy, under the floor).
func away() -> bool:
	return b != null and b.has_method("away") and b.away()

## What a lamp in the arena gives, [colour, strength, tiles], as the fight has it.
func light(lc: Array, p: Vector2) -> Array:
	return b.light(lc, p) if b != null and b.has_method("light") and box.grow(20.0).has_point(p) else lc

## hurt_enemy(): what gets through. Negative: nothing at all.
func hurt(dmg: float, from: Vector2, blast: bool) -> float:
	glance = false
	if away():
		return -1.0
	if ph != "fight":
		glance = true
		if ph == "wait" and box.has_point(s.player.p):
			provoked += 1
		s.sparks.append({"p": at + (from - at).normalized() * 14.0, "t": 0.15, "col": Color(1.0, 0.85, 0.5)})
		return -1.0
	var k := PLATE
	if bare(from):
		k = OPEN_K * (EDGE_K if edge > 0.0 else 1.0)
	else:
		if absf(angle_difference(yaw, (from - at).angle())) > 2.0:
			k = BEHIND
		if edge > 0.0:
			k = maxf(k, EDGE_PLATE)
		if blast:
			k = maxf(k, 0.3)
		glance = k < 0.3
	return take(dmg * k)

## Counts it against the phase it is in: one never runs into the next.
func take(dmg: float) -> float:
	b.took(dmg)
	if phase < CUTS.size():
		var low := float(e.max_hp) * float(CUTS[phase])
		if float(e.hp) - dmg <= low:
			dmg = float(e.hp) - low
			phase += 1
			stop()
			begin("turn")
			b.turned(phase)
			_mags("What shook loose had magazines in it")
	return dmg

## A cutting charge on its plate (site_run.gd): a share of its health, and it reels.
func crack(share: float, t: float):
	if ph != "fight":
		return
	var d := take(float(e.max_hp) * share)
	e.hp = float(e.hp) - d
	e.hit = 1.0
	if ph == "fight":
		open_up(str(b.CRACKED), t)

## It has no health left (hurt_enemy()).
func over():
	stop()
	begin("won")
	for q in gates:
		s.solids.erase(q.r)
	b.over()
	s.SiteStealth.open(s)            # a facility: whatever way you came in, you can go
	_ways()
	s.music_heat = 0.0
	s.feel.hold = 0.45
	for d in s.drops:
		if int(d.get("wreck", -2)) == int(e.get("n", -1)):
			d.p = s.clear_spot(at + Vector2(0, 40))

## You can't stand in it, and a blow throws you.
func _shove():
	var p: Vector2 = s.player.p
	if (b.pushed as Vector2).length() > 4.0:
		p = s.move(p, b.pushed * minf(s.get_process_delta_time(), 0.05), 7.0)
		b.pushed = (b.pushed as Vector2) * 0.82
	if ph != "won" and float(s.player.roll) <= 0.0 and not away():
		var d: Vector2 = p - at
		var r := float(b.WIDE) + 2.0
		if d.length() < r:
			p = s.move(p, (d.normalized() if d.length() > 0.5 else Vector2.DOWN) * (r - d.length()), 7.0)
	s.player.p = p

# ---------------------------------------------------------------- for the bot

## s until something lands on p, or INF. Rolling is for the last moment.
func due(p: Vector2) -> float:
	if ph != "fight":
		return INF
	var best := INF
	if mv != "":
		for h in b.MOVES[mv].get("hits", []):
			if float(h.to) >= mt and inside(h, p, ahead()):
				best = minf(best, maxf(0.0, float(h.at) - mt))
	return minf(best, b.due(p))

# -------------------------------------------------------------------- draw

func draw(v):
	if b == null:
		return
	v.up = up
	if e.get("asleep", false) and ph == "wait":
		s.SiteRun.draw_asleep(s, v, e, 0.0, Color(0, 0, 0, 1))
	else:
		b.draw(v)
	var k := shut()
	if k > 0.0:
		for q in gates:
			if up == 0.0:
				v.put(b.gate, q.p, q.a, 1.0, Color(0, 0, 0, 1), (1.0 - k) * 60.0, (q.p as Vector2).y + 2.0)
			else:                      # out in the open there is nothing to drop from: up out of the ground
				v.put_limb(b.gate, Vector3(q.p.x, q.p.y, (k - 1.0) * 48.0), Basis(Vector3(0, 0, 1), q.a), Vector3.ZERO, 1.0, 0.0, (q.p as Vector2).y + 2.0, 0.0)
	v.up = 0.0

## Marks on the floor under what is coming, and round what to shoot.
func draw_fx(ci: CanvasItem, tan_v: float):
	if b == null:
		return
	ci.draw_set_transform(Vector2(0, -up * tan_v))
	_fx(ci, tan_v)
	ci.draw_set_transform(Vector2.ZERO)

func _fx(ci: CanvasItem, tan_v: float):
	if ph == "fight" and mv != "":
		for h in b.MOVES[mv].get("hits", []):
			if h.get("hide", false) or mt > float(h.to):
				continue
			var u := clampf(mt / maxf(0.05, float(h.at)), 0.0, 1.0)
			var c := ahead() + Vector2.from_angle(yaw) * float(h.get("d", 0.0))
			fan(ci, c, float(h.r), yaw + float(h.a[0]) if h.has("a") else 0.0, yaw + float(h.a[1]) if h.has("a") else TAU, u)
	b.draw_fx(ci, tan_v)
	if ph == "fight":
		var spot := str(opened.get("spot", "")) if not opened.is_empty() else str(b.showing())
		if spot != "":
			for w: Vector3 in b.spots():
				var q := Vector2(w.x, w.y - w.z * tan_v)
				var r := 11.0 + 1.6 * sin(float(s.t) * 9.0)
				var sq := 1.0 / maxf(0.2, cos(atan(tan_v)))
				for i in range(4):
					var a := PI * 0.25 + PI * 0.5 * i + float(s.t) * 0.8
					var pts := PackedVector2Array()
					for j in range(5):
						var o := Vector2.from_angle(a - 0.32 + 0.16 * j) * r
						pts.append(q + Vector2(o.x, o.y * sq))
					ci.draw_polyline(pts, Color(0.1, 0.05, 0.0, 0.7), 3.0)
					ci.draw_polyline(pts, Color(GOLD, 1.0), 1.8)

## A faint patch that fills as the blow comes.
static func fan(ci: CanvasItem, c: Vector2, r: float, a0: float, a1: float, u: float):
	var pts := PackedVector2Array()
	var full := a1 - a0 > TAU - 0.01
	if not full:
		pts.append(c)
	for i in range(29):
		pts.append(c + Vector2.from_angle(lerpf(a0, a1, i / (29.0 if full else 28.0))) * r)
	ci.draw_colored_polygon(pts, Color(1.0, 0.35, 0.15, 0.05 + 0.13 * u * u))
	if full:
		pts.append(pts[0])
	else:
		pts.append(c)
	ci.draw_polyline(pts, Color(1.0, 0.45, 0.2, 0.12 + 0.35 * u * u), 0.8)

## Its name and health along the foot of the screen.
func draw_hud(ci: CanvasItem, vs: Vector2):
	if b == null or ph == "wait":
		return
	if ph == "fell":
		var k := clampf((pt - 0.5) / 0.6, 0.0, 1.0)
		ci.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.02, 0.01, 0.01, k))
		var f: Font = FONT
		if k > 0.3:
			_word(ci, f, vs, vs.y * 0.5, "%d %s left" % [tries, "tries" if tries > 1 else "try"], 26, Color(GOLD, k))
		return
	if ph == "intro" and falls > 0:
		ci.draw_rect(Rect2(Vector2.ZERO, vs), Color(0.02, 0.01, 0.01, 1.0 - clampf(pt / 0.6, 0.0, 1.0)))
	var show := clampf((pt - 0.9) / 0.6, 0.0, 1.0) if ph == "intro" and falls == 0 else (1.0 - clampf(pt - 1.0, 0.0, 1.0) if ph == "won" else 1.0)
	if show <= 0.0:
		return
	var f: Font = FONT
	var w := minf(620.0, vs.x * 0.46)
	var x := (vs.x - w) * 0.5
	var y := vs.y - 142.0
	if ph != "intro" or falls > 0:
		_word(ci, f, vs, y - 10.0, str(e.name).to_upper(), 19, Color(0.93, 0.97, 1.0, show))
	ci.draw_rect(Rect2(x - 2, y - 2, w + 4, 14), Color(0.02, 0.05, 0.08, 0.8 * show))
	var hp := clampf(float(e.hp) / float(e.max_hp), 0.0, 1.0)
	ghost = maxf(hp, ghost - 0.004) if hp <= ghost else hp
	ci.draw_rect(Rect2(x, y, w * ghost, 10), Color(1.0, 0.85, 0.6, 0.55 * show))
	ci.draw_rect(Rect2(x, y, w * hp, 10), Color(GOLD if not opened.is_empty() or str(b.showing()) != "" else Color("#d8432f"), show))
	for c in CUTS:
		ci.draw_rect(Rect2(x + w * float(c) - 1, y - 2, 2, 14), Color(0.02, 0.05, 0.08, show))
	for i in range(TRIES):
		ci.draw_circle(Vector2(x + w + 14 + i * 12, y + 5), 3.6, Color(0.87, 0.95, 0.98, show * (0.95 if i < tries else 0.2)))
	if ph == "intro" and falls == 0:
		_word(ci, f, vs, vs.y * 0.76, str(e.name), 44, Color(1, 1, 1, sin(clampf((pt - 0.8) / 1.7, 0.0, 1.0) * PI)))

var ghost := 1.0

static func _word(ci: CanvasItem, f: Font, vs: Vector2, y: float, text: String, size: int, col: Color):
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	ci.draw_string_outline(f, Vector2((vs.x - w) * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, 0.6 * col.a))
	ci.draw_string(f, Vector2((vs.x - w) * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

## The camera keeps you both in the picture (derelict.gd frame_on(), wide()).
func frame(focus: Vector2) -> Vector2:
	if b == null or ph in ["off", "wait", "won"]:
		return focus
	var c := at - Vector2(0, 40.0 + up * float(s.vox.view_tan))
	if ph == "intro" and falls == 0 or ph == "turn":
		return focus.lerp(c, 0.85 if pt < (INTRO if ph == "intro" else TURN_T) - 0.5 else 0.3)
	return focus.lerp(c, 0.3)

func wide() -> float:
	if b == null or ph in ["off", "wait"]:
		return 1.0
	return 0.84 if ph != "won" else 1.0
