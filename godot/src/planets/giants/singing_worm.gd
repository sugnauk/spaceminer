extends "res://src/planets/giants/great_worm.gd"
## The Great worm of the story (relay_hunt.gd): the same animal and the same
## fight, but before that a song has it. Until you fight it, it circles under
## the relay, comes up where it hears steps or shots close by, and always goes
## to the shard you carry. It can't be hurt then, and it swallows only Vharr.

const NEARBY := 230.0            # steps it hears while the relay sings over them
const SHOTS := 420.0             # ... and gunfire
const CALLED := 1.55             # how much faster it comes to the shard

var home := Vector2.ZERO          # what it circles

func _init(hunt):
	super(hunt)
	if h.story():
		home = h.home_p()
		p = home + Vector2(330, 60)
		_to("hunt")
		cd = 2.0

func _listen():
	if not h.story():
		super()
		return
	if sc.dead:
		return
	if h.phase == "lead":
		if h.heard_song():
			hear(h.song_p(), 0.0, true)
		return
	var pl: Dictionary = sc.player
	if sc.t - float(pl.get("last_shot", -99.0)) < 0.1 and h.on_field(pl.p):
		hear(pl.p, SHOTS)
	elif bool(pl.moving) and h.rock(pl.p).is_empty() and h.on_field(pl.p):
		hear(pl.p, NEARBY * (1.5 if bool(pl.get("sprint", false)) else 0.6 if pl.aim else 1.0))
	for n in sc.blasts:
		if float(n.t) > 0.42 and h.on_field(n.p):
			hear(n.p, SHOTS * 1.6)

func _st_hunt(dt: float):
	if not h.story():
		super(dt)
		return
	line = PackedVector3Array()
	stretch = move_toward(stretch, 1.0, dt)
	want_gape = 0.0
	cd -= dt
	if h.phase == "over":                              # it has what it came for
		var was := show_wake
		_swim(dt, home + Vector2(0, -900), 90.0)
		show_wake = maxf(0.0, was - dt * 0.25)
		return
	var meal: Vector2 = h.meal()
	var after: bool = sc.t - heard_t < 2.5
	var a: float = sc.t * 0.42
	var goal: Vector2 = meal if meal != Vector2.INF else heard if after else home + Vector2(cos(a) * 390.0, sin(a) * 170.0)
	goal = h.sand_near(h.inside(goal, 20.0), 14.0)
	var called: bool = h.phase == "lead" and after or meal != Vector2.INF
	var l := _swim(dt, goal, PACE[0] * (CALLED if called else 1.0 if after else 0.72))
	if cd <= 0.0 and l < 60.0 and (after or meal != Vector2.INF) and (meal != Vector2.INF or h.rock(heard).is_empty()):
		_breach(goal)

func _st_heave(dt: float):
	if h.story() and h.phase == "lead" and not h.held:
		heard_t = -99.0                                # its mind is made up: the shard lies still
	super(dt)

func _under():
	super()
	if h.story():
		cd = 1.6

func _bite_at(at: Vector2, r: float):
	if h.story():
		h.blow(at, r, bite())
	else:
		super(at, r)

func graze() -> float:
	return super() * (h.GRACE_K if h.story() else 1.0)

func _strike(i: int, dmg: float) -> float:
	return 0.05 if h.story() else super(i, dmg)

func blast(at: Vector2, r: float, dmg: float):
	if not h.story():
		super(at, r, dmg)

## Called up to be fought: from where it is, not from far off.
func wake(b: Dictionary):
	var was := p
	super(b)
	if h.on_field(was) and was.distance_to(b.p) > 200.0:
		p = was
