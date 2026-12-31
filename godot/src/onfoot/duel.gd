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
##            is a dodge, and a close one pays (rolls.gd clean())
##   track    s it goes on turning to you; rate: how fast (rad/s)
##   go       [from s, to s, how far] a lunge
##   do       [[s, name]]: told to the moveset's event()
##   cue      the sound that says which one is coming
##
##   held     the one it makes you wait for: always the same last sign, TELL s
##            before it falls (the moveset's sign())
##
## What they do with their body is the first warning of a blow. The line round
## them (edge()) goes from pale to red as it comes, and a faint patch shows the
## ground it will hurt; the dust afterwards (scar()) fills just that. A blow the
## tables have fall early gets a little longer to come (extra()): it is the
## clock of the move that slows, so poses, sounds and events keep in step.
##
## So that you can see them at all, the room steps back while a fight is on
## (hush: duel_place.gd's picture goes grey and dim, a planet's storm holds off,
## planets/surface.gd) and you have a line round you as well (mine()).
## Movesets without TARGETS are still to be redone and keep their faint marks.
##
## TARGETS (one list a phase) are what glows gold on them: {k, hp: share of
## their health, in: {move: [from s, to s]}, open: [openings it shows in],
## side: "front" or "back", world: it isn't on them, r: how big it is then,
## lure: no shot breaks it}. The moveset's spot_of(k) says where it is, shown(k)
## has the last word on when, broke(k) what happens. Break the whole list and
## they stagger: STAG_T s in which every shot does its worst. Then the list is
## new (aim_set()). touched() and blown() tell it of a shot or a blast of yours
## at anything else it put in the room (doubles, mirrors, eggs, lamps), and
## decoys() is what a thumb's aim must not tell apart from the boss.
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
	"holt": "res://src/onfoot/duels/holt.gd", "kell": "res://src/onfoot/duels/kell.gd",
	"doukas": "res://src/onfoot/duels/doukas.gd"}
## Rooms these bosses need, in tiles (site_layout.gd; on a planet lair_gen.gd,
## in the war base warbase_raid.gd). Holt and Kell have theirs already: they
## are no contracts, vault_raid.gd and dock_raid.gd put them on (stage()).
const ARENAS := {"tinman": Vector2i(22, 13), "ivy": Vector2i(22, 13), "dax": Vector2i(22, 13), "keeper": Vector2i(22, 14),
	"vale": Vector2i(22, 13), "greenwing": Vector2i(21, 14), "marshal": Vector2i(22, 14), "king": Vector2i(22, 15),
	"malo": Vector2i(22, 14), "vesna": Vector2i(22, 14), "thorn": Vector2i(22, 14), "warden": Vector2i(22, 14),
	"doukas": Vector2i(26, 16)}      # (canyon_gen.gd: on a cliff top)

const CUTS := [0.66, 0.33]       # share of health where a new phase starts
const PLATE := 0.12              # of a shot gets through between openings
const BEHIND := 0.35             # ... from behind, where most of them are softer
const OPEN_K := 1.5              # a weak spot, showing
const EDGE_PLATE := 0.4
const TRIES := 3
const SPOIL_T := 3.2             # s a move that went wrong leaves them open
const INTRO := 2.6
const AGAIN := 1.0               # the same, on a second try
const TURN_T := 2.3
const FELL_T := 1.9
const REST := [1.0, 0.8, 0.65]   # s of walking between orders, a phase
const STAG_K := 2.2              # ... with every target broken
const TELL := 0.24               # s before a held blow that it gives itself away
const LATE_BY := 1.45             # a first blow sooner than this waits longer: half of what it is short ...
const LATE_MOST := 0.30          # ... and no more than so many s
const LATE_NEXT := 0.6           # the share of that for the later moves of an order
const SWING := 0.30              # s before a blow from which it comes at its own speed
const PALE := Color(1.0, 0.86, 0.66)
const HOT := Color(1.0, 0.16, 0.08)
const MINE := Color(0.55, 0.93, 1.0)
const LOCK := 0.25               # s before a blow they stop turning to you
const END_POSE := 0.25           # s the last pose of an order stands before the opening
const FAR_OFF := 220.0           # further than this for FAR_T s and they come to you
const FAR_T := 3.0
const FREEZE := [0.05, 0.08]     # s both of you stop when a blow lands: light, heavy
const FREEZE_BREAK := 0.12
const HEAVY := 44.0              # dmg from which a blow is a heavy one
const SCAR_T := 1.3              # s the dust shows where a blow went
const NEAR := 38.0               # a lunge stops this short of you
const GOLD := Color("#ffd27a")
const NAP_T := 4.0               # s it takes one you found asleep to be a danger
const PROVOKE := 12               # hits on his plate and he won't wait for his guards
const Place := preload("res://src/onfoot/duel_place.gd")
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
var glance := false              # the last shot of yours only met plate
var falls := 0
var dodges := 0
var cleared := false
var provoked := 0                # hits he took before the fight
var rng := RandomNumberGenerator.new()
var learn := false               # nothing marked before a blow; targets, staggers
var book := {}                   # the moveset's constants
var aims: Array = []             # this phase's targets: {k, x: its row, hp, left, lit: s since a shot}
var far_t := 0.0                 # s you have kept well away
var scars: Array = []            # where blows went: {pts, t, bits: [[p, size, from]], tone}
var staggers := 0
const TAKEN := {"king": "vx_king_husk", "greenwing": "vx_green_cocoon", "thorn": "vx_tt_trophy"}
var hush := 0.0                  # 0..1: how far the room has stepped back
var quiet := false               # nobody is left to fight in it
var place = null                 # what the room looks like (duel_place.gd), for the outlaws

func _init(scene):
	s = scene

static func fits(m: Dictionary) -> bool:
	return MOVESETS.has(str(m.get("named", ""))) and str(m.get("type", "")) == "bounty"

static func arena(m: Dictionary) -> Vector2i:
	return ARENAS.get(str(m.get("named", m.get("after_of", ""))), Vector2i.ZERO) if fits(m) or m.has("after_of") else Vector2i.ZERO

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
	if s.mission.has("after_of"):
		_over_with(str(s.mission.after_of))
		return
	if not fits(s.mission) or s.ship_mode:
		return
	for x in s.enemies:
		if str(x.get("named", "")) == str(s.mission.named):
			e = x
	if e.is_empty():
		return
	if s.mission.has("spoils"):              # dead already, and you went down before you got out
		s.enemies.erase(e)
		e = {}
		s.objective.done = true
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

## Their room, and they are long dead (careers/strongholds.gd).
func _over_with(k: String):
	var own: Dictionary = s.duel_ground() if s.has_method("duel_ground") else {}
	var r: Rect2i = own.get("r", s.rooms[s.goal_room])
	ways = own.holes if own.has("holes") else s.plan.doors
	up = float(own.get("up", 0.0))
	quiet = true
	key = k
	rng.seed = hash(k)
	b = load(MOVESETS[key]).new(self)
	book = (b.get_script() as Script).get_script_constant_map()
	box = Rect2(Vector2(r.position) * s.T, Vector2(r.size) * s.T)
	b.setup()
	b.gone = 99.0
	at = box.get_center() - Vector2(0, 9000)
	ph = "wait"
	for x in b.get("holes") if b.get("holes") is Array else []:      # Ivy's graves are filled in
		x.shut = true
	for x in b.get("decals") if b.get("decals") is Array else []:      # ... and so is the pit she worked at
		if str(x[0]) == "vx_ivy_pit":
			x[0] = "vx_ivy_shut"
	if TAKEN.has(k):                    # the people they kept in there have been taken down
		b.stand = (b.stand as Array).filter(func(x): return not str(x[0]).begins_with(TAKEN[k]))
	place = Place.new(self, up) if Place.has(k) else null
	if k == "vale":                    # his papers are being filed
		place.sweep()

## Puts a fight on: which one, who it is (one of scene.enemies), and where.
## Whoever calls it says what shuts you in (gates).
func stage(k: String, who: Dictionary, room: Rect2):
	g = s.g
	key = k
	e = who
	rng.seed = int(s.mission.get("seed", 7)) ^ 0xd0e1
	b = load(MOVESETS[key]).new(self)
	book = (b.get_script() as Script).get_script_constant_map()
	learn = book.has("TARGETS")
	box = room
	at = b.setup()
	place = Place.new(self, up) if Place.has(k) else null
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
	if quiet:
		if place != null:
			place.step(dt)
		return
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
			if pt >= TURN_T and b.ready():
				begin("fight")
				rest = 0.35
		"fell":
			if pt >= FELL_T:
				_again()
	if ph in ["fight", "intro", "turn", "fell"]:
		s.music_heat = heat()
	for x in scars:
		x.t = float(x.t) + dt
	scars = scars.filter(func(x): return float(x.t) < SCAR_T)
	for a in aims:
		a.lit = float(a.lit) + dt
	hush = move_toward(hush, 1.0 if shut_in() else 0.0, dt * 0.8)
	b.step(dt)
	if place != null:
		place.step(dt)
	_shove()

## How loud the music is: it has somewhere to go.
func heat() -> float:
	if ph == "fell":
		return 0.6
	if ph == "intro":
		return 1.0
	if ph == "turn" or str(opened.get("k", "")) == "stagger":
		return 3.0
	return [1.6, 2.2, 3.0][phase]

func begin(to: String):
	ph = to
	pt = 0.0
	if to == "fight":
		far_t = 0.0
		new_aims()
	if to == "intro":
		s.player.moving = false
		s.player.roll = 0.0
		s.player.roll_cd = 0.0
		stop()
		b.met(falls == 0)
		if falls == 0:
			g.comms.say(str(e.name), str(s.mission.get("site", "")), str(e.get("line", "")), b.col, true, true)
		elif book.has("AGAIN"):
			g.comms.say(str(e.name), "", str(book.AGAIN[(falls - 1) % book.AGAIN.size()]), b.col, true, true)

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
	s.player.roll_cd = 0.0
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
	scars = []
	b.reset()
	if place != null:
		place.reset()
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
			if was == "stagger":
				new_aims()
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
	far_t = far_t + dt if d.length() > FAR_OFF else 0.0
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
	if learn and (far_t >= FAR_T or give == 0.0 and d > 130.0):      # you kept away: they come to you
		var cross: Array = orders.filter(func(q): return q.get("reach", false))
		if not cross.is_empty():
			far_t = 0.0
			return cross[rng.randi() % cross.size()]
	var all: Array = orders.filter(func(q): return str(q.k) != last_seq)
	var fit: Array = all.filter(func(q): return d < float(q.get("far", 999.0)) + give and d >= float(q.get("near", 0.0)))
	if fit.is_empty():
		fit = all
	return fit[rng.randi() % fit.size()]

## This phase's orders, without a move that has gone wrong for good.
func _orders() -> Array:
	var fit: Array = b.SEQS[phase].filter(func(q): return b.may(q)) if learn else b.SEQS[phase]
	if spoil == "" or not s.mission.get("run_spoiled", false):
		return fit
	var out: Array = []
	for q in fit:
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
	dt *= pace()
	mt += dt
	if mv == spoil and mt >= spoil_at and not s.mission.get("run_spoiled", false):
		_misfire()
		return
	if learn and m.has("held"):
		var w := first(m) - TELL
		if was < w and mt >= w:
			b.sign_()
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
		if learn and mt >= float(h.at) and was <= float(h.to):
			var gone_: Vector2 = landed.get(["scar", i], Vector2.INF)
			if gone_.distance_to(at) > 24.0:           # a blow that runs leaves its dust all the way
				landed[["scar", i]] = at
				scar_blow(h)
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
	if mv != "" and mt >= (last(m) if si + 1 >= seq.size() else float(m.get("link", m.t))):
		mv = ""
		si += 1

## When the first blow of a move falls.
static func first(m: Dictionary) -> float:
	var t := INF
	for h in m.get("hits", []):
		t = minf(t, float(h.at))
	return float(m.get("held", t)) if t == INF else t

## When a move is first a danger: its first blow, or the first thing it does if
## that takes a while (a shot, a charge, a leap).
static func comes(m: Dictionary) -> float:
	var t := first(m)
	if t != INF:
		return t
	for x in m.get("do", []):
		if float(x[0]) >= 0.7:
			return float(x[0])
	return INF

## How many s longer than its table says this one takes to come.
static func extra(m: Dictionary, later := false) -> float:
	return clampf((LATE_BY - comes(m)) * 0.5, 0.0, LATE_MOST) * (LATE_NEXT if later else 1.0)

## The stretch of a move's clock that extra() is spread over.
static func _slow(m: Dictionary) -> Vector2:
	var t := comes(m)
	return Vector2(t * 0.3, maxf(t * 0.3 + 0.1, t - SWING))

## How fast the clock of the move they are in runs just now.
func pace() -> float:
	var m: Dictionary = b.MOVES[mv]
	var more := extra(m, si > 0) if learn else 0.0
	if more <= 0.0:
		return 1.0
	var w := _slow(m)
	return (w.y - w.x) / (w.y - w.x + more) if mt >= w.x and mt < w.y else 1.0

## Real s until the clock of this move says `to`.
func until(to: float) -> float:
	var m: Dictionary = b.MOVES[mv]
	var w := _slow(m)
	var more := extra(m, si > 0) if learn else 0.0
	if more <= 0.0 or w.x >= INF:
		return to - mt
	return to - mt + more * clampf((minf(to, w.y) - maxf(mt, w.x)) / (w.y - w.x), 0.0, 1.0)

## 0..1: how near the first blow of this move is.
func threat() -> float:
	if ph != "fight" or mv == "":
		return 0.0
	var t := comes(b.MOVES[mv])
	return smoothstep(t * 0.3, t, mt) if t != INF and mt <= t + 0.12 else 0.0

## The line round them, for whatever was put since `from`; and yours.
func edge(v, from: int):
	if ph in ["intro", "fight", "turn"]:
		var k := threat()
		v.edge(from, PALE.lerp(HOT, k), 0.75 + 0.4 * k)

func mine(v, from: int):
	var beast = s.get("giant")
	if ph in ["intro", "fight", "turn"] or beast != null and beast.fighting():
		v.edge(from, MINE, 0.8)

## When a move that ends an order is over: they stand in its last pose a moment
## and go straight into the opening.
func last(m: Dictionary) -> float:
	if not learn or ending == "" or (m.get("hits", []) as Array).is_empty():
		return float(m.t)
	var t := 0.0
	for h in m.hits:
		t = maxf(t, float(h.to))
	for x in m.get("do", []):
		t = maxf(t, float(x[0]))
	return minf(float(m.t), t + END_POSE)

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
		if learn and dmg >= 20.0:
			s.feel.hold = maxf(s.feel.hold, FREEZE[int(dmg >= HEAVY)])
		shove(p, push)

func shove(from: Vector2, push: float):
	var d: Vector2 = s.player.p - from
	b.pushed = (d.normalized() if d.length() > 1.0 else Vector2.DOWN) * push * 6.0

func dodged():
	if s.rolls.clean():
		dodges += 1
		if learn and ph == "fight":
			b.slipped()

# ------------------------------------------------------------------ targets

func new_aims():
	aims = []
	for x in b.aim_set(phase) if learn else []:
		var hp := float(e.max_hp) * float(x.hp)
		aims.append({"k": str(x.k), "x": x, "hp": hp, "left": hp, "lit": 9.0})

func left() -> int:
	return aims.filter(func(a): return float(a.left) > 0.0).size()

## Can this one be shot just now?
func shown(a: Dictionary) -> bool:
	if ph != "fight" or float(a.left) <= 0.0 or str(opened.get("k", "")) == "stagger" or away():
		return false
	var x: Dictionary = a.x
	if x.has("own"):
		return b.bared(str(a.k))
	if mv != "":
		var w: Array = (x.get("in", {}) as Dictionary).get(mv, [])
		return not w.is_empty() and mt >= float(w[0]) and mt <= float(w[1])
	return (x.get("open", []) as Array).has(str(opened.get("k", "")))

func showing() -> Array:
	return aims.filter(func(a): return shown(a) and not a.x.get("lure", false))

## How strongly the target k glows, 0..1: a pulse that quickens as it wears
## down, and white for a moment when a shot of yours meets it.
func glow(k: String) -> float:
	for a in showing():
		if str(a.k) == k:
			var worn := 1.0 - float(a.left) / float(a.hp)
			return maxf(0.62 + 0.14 * sin(float(s.t) * lerpf(6.0, 17.0, worn)), 1.0 - float(a.lit) / 0.12)
	return 0.0

## What of theirs glows just now: {the start of a part's name: how strongly}.
## Their script says which parts a target is (GLOWS); a row "stagger" is where
## to put the damage while they are down.
func glows() -> Dictionary:
	var out := {}
	if not learn or ph != "fight":
		return out
	for a in showing():
		for n in b.GLOWS.get(str(a.k), []):
			out[n] = glow(str(a.k))
	var also := "stagger" if str(opened.get("k", "")) == "stagger" else str(b.showing())
	for n in b.GLOWS.get(also, []) if also != "" else []:
		out[n] = 0.42 + 0.12 * sin(float(s.t) * 9.0)
	return out

## The light that comes off them, so the floor and their own body show it too.
func shine(v):
	for a in showing():
		var w: Vector3 = b.spot_of(str(a.k))
		v.add_light(Vector2(w.x, w.y + 6.0), w.z, 46.0, GOLD, 0.6 * glow(str(a.k)))

## Places on the floor to help a thumb aim at (ui/touch.gd).
func lures() -> Array:
	var out: Array = b.decoys() if learn and ph == "fight" and b.has_method("decoys") else []
	for a in showing():
		var w: Vector3 = b.spot_of(str(a.k))
		var p := Vector2(w.x, w.y)
		if not a.x.get("world", false):
			p = at + (p - at).limit_length(float(b.WIDE) * 0.5)
		out.append({"p": p})
	return out

## The target on them that a shot from here meets: the nearest to its line.
func _met(from: Vector2) -> Dictionary:
	var best := {}
	var near := INF
	var face := absf(angle_difference(yaw, (from - at).angle()))
	for a in showing():
		var side := str(a.x.get("side", ""))
		if a.x.get("world", false) or side == "front" and face > 1.35 or side == "back" and face < 1.25:
			continue
		var w: Vector3 = b.spot_of(str(a.k))
		var off := absf((Vector2(w.x, w.y) - from).dot((s.aim as Vector2).orthogonal()))
		if off < near:
			near = off
			best = a
	return best

func _wear(a: Dictionary, dmg: float):
	a.left = float(a.left) - dmg
	a.lit = 0.0
	if float(a.left) <= 0.0:
		snap(a)

func aim_of(k: String) -> Dictionary:
	for a in aims:
		if str(a.k) == k:
			return a
	return {}

## One of them gives. The last one takes them off their feet.
func snap(a: Dictionary):
	if ph != "fight" or a.get("gone", false):
		return
	a.gone = true
	a.left = 0.0
	var w: Vector3 = b.spot_of(str(a.k))
	s.feel.hold = maxf(s.feel.hold, FREEZE_BREAK)
	s.shake = maxf(s.shake, 0.6)
	for i in range(8):
		s.acts.chips(Vector2(w.x, w.y), Vector2.from_angle(TAU * i / 8.0), 2, w.z, "vx_act_spark", 1.3)
	g.audio.play("break_big", Vector2.ZERO, -4.0)
	b.broke(str(a.k))
	if left() == 0:
		staggers += 1
		open_up("stagger")

## A shot of yours at something of theirs that isn't on them. True: it met it.
func shot(q: Dictionary, np: Vector2) -> bool:
	if not learn or ph != "fight":
		return false
	for a in showing():
		if not a.x.get("world", false):
			continue
		var w: Vector3 = b.spot_of(str(a.k))
		var c := Vector2(w.x, w.y)
		var p := Geometry2D.get_closest_point_to_segment(c, q.p, np)
		if p.distance_to(c) < float(a.x.r) and s.los(q.p, p):
			chip(a, float(q.dmg))
			s.sparks.append({"p": p, "t": 0.15, "col": GOLD})
			return true
	return b.has_method("touched") and b.touched(q, np)

func burst(p: Vector2, r: float, dmg: float):
	if place != null:
		place.blown(p, r)
	if not learn or ph != "fight":
		return
	for a in showing():
		var w: Vector3 = b.spot_of(str(a.k))
		if a.x.get("world", false) and Vector2(w.x, w.y).distance_to(p) < r + float(a.x.r):
			chip(a, dmg * 0.7)
	if b.has_method("blown"):
		b.blown(p, r, dmg)

## It costs them as if it had been part of them.
func chip(a: Dictionary, dmg: float):
	dmg *= s.rolls.bonus()
	_wear(a, dmg)
	if ph == "fight":
		e.hp = maxf(1.0, float(e.hp) - take(dmg))
		e.hit = 1.0

# ------------------------------------------------------------ what a blow leaves

func scar_blow(h: Dictionary):
	var c := at + Vector2.from_angle(yaw) * float(h.get("d", 0.0))
	if h.has("safe"):
		scar_disc(c, float(h.safe), true)
	elif h.has("a"):
		scar_fan(c, float(h.r), yaw + float(h.a[0]), yaw + float(h.a[1]))
	else:
		scar_disc(c, float(h.r))

func scar_disc(c: Vector2, r: float, hollow := false):
	var pts := PackedVector2Array()
	for i in range(28):
		pts.append(c + Vector2.from_angle(TAU * i / 28.0) * r)
	scar(pts, c, hollow)

func scar_fan(c: Vector2, r: float, a0: float, a1: float):
	var pts := PackedVector2Array([c])
	for i in range(17):
		pts.append(c + Vector2.from_angle(lerpf(a0, a1, i / 16.0)) * r)
	scar(pts, c)

func scar_line(p: Vector2, a: float, far: float, w: float):
	var f := Vector2.from_angle(a)
	var n := f.orthogonal() * w
	scar(PackedVector2Array([p + n, p + f * far + n, p + f * far - n, p - n]), p + f * far * 0.5)
	if learn:                                  # one long crack down the middle of it
		var line := PackedVector2Array()
		for i in range(int(far / 16.0) + 1):
			line.append(p + f * minf(far, 16.0 * i) + n * rng.randf_range(-0.35, 0.35))
		scars[-1].cracks = [line] if line.size() > 1 else []

## Dust over just the ground a blow reached: thick along its edge, thinner
## inside, thrown out from c, over cracks that run as far as it did.
## hollow: only its edge (the ground inside was safe).
func scar(pts: PackedVector2Array, c: Vector2, hollow := false):
	if place != null and not hollow:
		var wide := 0.0
		for x in pts:
			wide += x.distance_to(c) / pts.size()
		if pts.size() == 4:            # a line: all along it
			var ends := [(pts[0] + pts[3]) * 0.5, (pts[1] + pts[2]) * 0.5]
			for i in range(9):
				place.blown(ends[0].lerp(ends[1], i / 8.0), maxf(pts[0].distance_to(pts[3]) * 0.6, 10.0))
		else:
			place.blown(c, wide * 1.1)
	if not learn:
		return
	var out: Array = []
	var n := pts.size()
	var long := 0.0
	for i in range(n):
		long += pts[i].distance_to(pts[(i + 1) % n])
	var gap := maxf(2.2, long / 220.0)
	var puff := 0.0
	var big := maxf(13.0, long / 26.0)
	for i in range(n):
		var a := pts[i]
		var z := pts[(i + 1) % n]
		var l := a.distance_to(z)
		var x := 0.0
		while x < l:
			var p := a.lerp(z, x / l)
			var far := maxf(8.0, p.distance_to(c))
			var deep := rng.randf()
			out.append([p.lerp(c, 12.0 * deep * deep / far), rng.randf_range(1.4, 3.4), 0.95 - 0.55 * deep])
			x += gap
			puff += gap
			if puff > big:
				puff = 0.0
				_puff(p.lerp(c, 7.0 / far), 0.62)
	var cracks: Array = []
	if not hollow:
		var box_ := Rect2(pts[0], Vector2.ZERO)
		for p in pts:
			box_ = box_.expand(p)
		var room := box_.get_area()
		for i in range(clampi(int(room / 60.0), 30, 170)):
			var p := box_.position + box_.size * Vector2(rng.randf(), rng.randf())
			if Geometry2D.is_point_in_polygon(p, pts):
				out.append([p, rng.randf_range(1.2, 3.0), rng.randf_range(0.2, 0.6)])
				if i % maxi(5, int(room / 1500.0)) == 0:
					_puff(p, 0.8)
		var last_ := Vector2.INF
		for i in range(n):                      # cracks, from the middle nearly to the edge
			var to := c.lerp(pts[i], 0.94)
			if to.distance_to(c) < 10.0 or to.distance_to(last_) < maxf(20.0, long / 8.0):
				continue
			last_ = to
			var line := PackedVector2Array([c])
			for k in range(1, 6):
				line.append(c.lerp(to, k / 5.0) + (to - c).orthogonal().normalized() * rng.randf_range(-4.0, 4.0) * (1.0 - k / 6.0))
			cracks.append(line)
	scars.append({"pts": pts, "c": c, "t": 0.0, "bits": out, "hollow": hollow, "cracks": cracks})
	if scars.size() > 9:
		scars.pop_front()

func _puff(p: Vector2, sc: float):
	if s.floor_at(p):
		s.acts.smoke(p, 2.0, sc * rng.randf_range(0.8, 1.2), true)

## Dust in squares the size of everything else here, over ground gone dark.
func _draw_scars(ci: CanvasItem):
	var tone: Color = b.dust_col()
	for x in scars:
		var u := float(x.t) / SCAR_T
		var k := minf(1.0, (1.0 - u) * 1.7)
		var go := 1.0 - pow(1.0 - clampf(float(x.t) / 0.12, 0.0, 1.0), 2.0)
		if not x.hollow and go >= 1.0:
			ci.draw_colored_polygon(x.pts, Color(tone.darkened(0.85), 0.42 * k))
			ci.draw_colored_polygon(x.pts, Color(tone, 0.10 * k))
		for line in x.cracks if go >= 1.0 else []:
			ci.draw_polyline(line, Color(0.03, 0.02, 0.02, 0.75 * k), 2.0)
		for q in x.bits:
			var p: Vector2 = (x.c as Vector2).lerp(q[0], go)
			var z: float = float(q[1]) * (0.8 + 0.5 * u)
			ci.draw_rect(Rect2((p - Vector2(z, z) * 0.5).snappedf(0.75), Vector2(z, z)), Color(tone.darkened(0.35 * float(int(p.x * 7.0) % 3) * 0.5), float(q[2]) * k * 0.8))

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
	return quiet or b != null and b.has_method("away") and b.away()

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
	var met := _met(from) if learn else {}
	if str(opened.get("k", "")) == "stagger":
		k = STAG_K * s.rolls.bonus()
	elif bare(from):
		k = OPEN_K * s.rolls.bonus()
	elif not met.is_empty():
		k = s.rolls.bonus()
	else:
		if absf(angle_difference(yaw, (from - at).angle())) > 2.0:
			k = BEHIND
		if s.rolls.edge > 0.0 and not learn:
			k = maxf(k, EDGE_PLATE)
		if blast:
			k = maxf(k, 0.3)
		glance = k < 0.3
	if not met.is_empty():
		_wear(met, dmg * k)
	return take(dmg * k) if ph == "fight" else -1.0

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
				best = minf(best, maxf(0.0, until(float(h.at))))
	return minf(best, b.due(p))

## Somewhere worth standing in this fight, or INF.
func post() -> Vector2:
	return b.post() if learn and ph == "fight" and opened.is_empty() else Vector2.INF

# -------------------------------------------------------------------- draw

func draw(v):
	if b == null:
		return
	v.up = up
	if e.get("asleep", false) and ph == "wait":
		s.SiteRun.draw_asleep(s, v, e, 0.0, Color(0, 0, 0, 1))
	else:
		b.draw(v)
	shine(v)
	var k := shut()
	if k > 0.0:
		for q in gates:
			if up == 0.0:
				v.put(b.gate, q.p, q.a, 1.0, Color(0, 0, 0, 1), (1.0 - k) * 60.0, (q.p as Vector2).y + 2.0)
			else:                      # out in the open there is nothing to drop from: up out of the ground
				v.put_limb(b.gate, Vector3(q.p.x, q.p.y, (k - 1.0) * 48.0), Basis(Vector3(0, 0, 1), q.a), Vector3.ZERO, 1.0, 0.0, (q.p as Vector2).y + 2.0, 0.0)
	v.up = 0.0
	if place != null:
		place.draw(v)

## Marks on the floor under what is coming, and round what to shoot.
func draw_fx(ci: CanvasItem, tan_v: float):
	if b == null:
		return
	if place != null:
		place.light(s.vox)
	ci.draw_set_transform(Vector2(0, -up * tan_v))
	if learn:
		_draw_scars(ci)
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
	if ph == "fight" and not learn:           # the redone ones glow instead: glows()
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
	ci.draw_colored_polygon(pts, Color(1.0, 0.35, 0.15, 0.03 + 0.09 * u * u))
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
	for i in range(aims.size()):           # what is left to break before they stagger
		var c := Vector2(x - 16 - i * 17, y + 5)
		var dia := PackedVector2Array([c + Vector2(0, -7), c + Vector2(7, 0), c + Vector2(0, 7), c + Vector2(-7, 0)])
		var on: bool = float(aims[i].left) > 0.0
		ci.draw_colored_polygon(dia, Color(GOLD, show) if on else Color(0.02, 0.05, 0.08, 0.7 * show))
		dia.append(dia[0])
		ci.draw_polyline(dia, Color(GOLD, show * (1.0 if on else 0.45)), 1.5)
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
