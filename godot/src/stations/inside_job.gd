extends "res://src/planets/after_hours.gd"
## A robbery of a place inside a hull, with people at work in it: what the
## casino's staff floor (casino_vault.gd) and the pallet jobs (pallet_job.gd:
## the drug vault, the customs burn room) share. Over after_hours.gd:
##
##   the plan      drawn by hand, one per place. A corridor's fifth entry is the
##                 rooms it joins: with a pass for all of them you may be in it.
##                 fix() puts a piece where it is drawn
##   the pass      passes_of(): the rooms you may be in by each way in, gun away,
##                 until you have touched something
##   the staff     staff_of(): they run for an alarm panel when they see somebody
##                 who shouldn't be there. Point a gun at one and they put their
##                 hands up. Nobody can hurt them

const HELD := 30.0               # s someone keeps their hands up after the gun is gone
const STAFF_R := 170.0           # how far the staff see

var staff: Array = []            # {p, face, who, sit, room, st: "work", "held" or "run", see, till, home}
var touched := false             # you have been at it: no pass is good now
var hand: Dictionary = {}        # the goal you are working on

# ------------------------------------------------------------- what a place says

## {way in: [rooms you may be in]}.
func passes_of() -> Dictionary:
	return {}

## Who works here: [room, x, y, job, which way they face, whether they sit].
func staff_of() -> Array:
	return []

## Is a room behind a door that is still shut?
func shut_off(_room: int) -> bool:
	return false

## Something else than you that one of them would run for.
func odd(_s: Dictionary) -> bool:
	return false

func called(s: Dictionary) -> String:
	return {"chef": "cook", "medic": "packer", "dockhand": "stoker"}.get(str(s.who.job), "clerk")

# -------------------------------------------------------------------- build

func read_city():
	super()
	weather = "clear"

func generate():
	super()
	public.clear()
	for n in passes_of().get(way, []):
		public[n] = true
	_staff()

## No city, no roof and no street under it: this is inside a hull.
func _below():
	pass

func _haze_mesh() -> Array:
	return [PackedVector2Array(), PackedColorArray(), PackedInt32Array()]

func hang(_q: Vector2i, _z: float, _f: String):
	pass

func _roof_gear():
	pass

func lay_edges(_neon_of: Callable):
	pass

## Where it stands is drawn, not dealt out: a piece with its middle at a tile.
func fix(nm: String, x: float, y: float, sz := Vector2.ZERO, tall := true) -> Vector2:
	var p := Vector2(x, y) * T
	props.append([nm, p, 0.0, RUST_SLOT, 0.0, p.y + sz.y * 0.5 - 3.0])
	if sz != Vector2.ZERO:
		(solids if tall else covers).append(Rect2(p - sz * 0.5, sz))
	return p

func _staff():
	for s in staff_of():
		var p := Vector2(s[1], s[2]) * T
		staff.append({"p": p, "home": p, "face": float(s[4]), "base": float(s[4]), "who": Folk.make(str(s[3]), 60 + staff.size() * 7, 9 if s[3] == "clerk" else -1), "sit": bool(s[5]),
			"room": int(s[0]), "st": "work", "see": 0.0, "till": 0.0, "walk": 0.0, "moving": false})

# -------------------------------------------------------------- being there

func passes() -> bool:
	return not touched and super()

## A corridor is open when both its ends are.
func _by_public() -> bool:
	var q := Vector2i(floori(player.p.x / T), floori(player.p.y / T))
	for w in pd.ways:
		if Rect2i(w[0], w[1], w[2], w[3]).has_point(q) and not (w[4] as Array).is_empty():
			return (w[4] as Array).all(func(i): return public.has(str(pd.rooms[i][0])))
	return false

func step_mission(dt: float):
	super(dt)
	if not dead and not leaving:
		for s in staff:
			_step_staff(s, dt)

## They work, until they see someone who shouldn't be there.
func _step_staff(s: Dictionary, dt: float):
	s.moving = false
	var d: Vector2 = player.p - (s.p as Vector2)
	var l := d.length()
	var here: bool = l < STAFF_R * 1.2 and los(s.p, player.p)
	if here and bool(player.aim) and absf(angle_difference(aim.angle(), (-d).angle())) < 0.35 and str(s.st) != "held":
		s.st = "held"
		s.sit = false
		g.audio.play("tick", Vector2.ZERO, -4.0)
	match str(s.st):
		"held":
			if here and bool(player.aim):
				s.till = t + HELD
			s.face = turn(float(s.face), d.angle(), dt, 6.0)
			if t > float(s.till):
				s.st = "run"
		"run":
			_run_for_it(s, dt)
		"work":
			if alarm:
				if l < STAFF_R:
					s.st = "held"          # they keep out of a gunfight
					s.sit = false
					s.till = INF
				return
			var seen: bool = t > GRACE and not Heists.has(mission, "inside") and (here and not passes() and l < STAFF_R and (l < 50.0 or absf(angle_difference(float(s.face), d.angle())) < 1.2) or odd(s))
			s.see = clampf(float(s.see) + (dt / 1.3 if seen else -dt * 0.4), 0.0, 1.0)
			if float(s.see) >= 1.0:
				s.st = "run"
				s.sit = false
				g.audio.play("alert", Vector2.ZERO, -6.0)
				g.notify("The %s has seen %s and is running for the alarm. Point a gun at them and they'll stop" % [called(s), "your robots" if odd(s) else "you"], Color("#ff6b4a"))

## walk_path() round what stands on the floor, not only round the walls.
func stride(s: Dictionary, to: Vector2, sp: float, dt: float):
	if s.get("to") != to:
		s.to = to
		s.path = foot_path(s.p, to)
	s.path_t = INF
	walk_path(s, to, sp, dt)

func _run_for_it(s: Dictionary, dt: float):
	if alarm:
		s.st = "held"
		s.till = INF
		return
	var best := Vector2.INF
	if not sec.is_empty() and not bool(sec.looped):
		for pn in sec.panels:
			var to: Vector2 = SiteStealth._front(pn.p)
			if not shut_off(int(pn.room)) and to.distance_to(s.p) < best.distance_to(s.p):
				best = to
	if best == Vector2.INF:
		s.st = "held"                      # no panel answers: they give up
		s.till = INF
		return
	stride(s, best, 88.0, dt)
	if (s.p as Vector2).distance_to(best) < 24.0:
		SiteStealth.alarm(self, "clerk")

func work_on(dt: float):
	for q in goals:
		if q.get("on", false):
			hand = q
			touched = true
	super(dt)
	for q in goals:
		if not q.get("on", false) and not q.done:
			q.t = 0.0

# --------------------------------------------------------------------- draw

func draw_staff(v):
	for s in staff:
		if visible_at(s.p, 60.0):
			_draw_staff(v, s)

func _draw_staff(v, s: Dictionary):
	var o: float = (s.p as Vector2).y + 0.1
	match str(s.st):
		"work":
			if s.sit:
				Folk.draw(v, s.who, s.p, float(s.face), 5.0, o, 0.0, false, "type%d" % (int(t * 3.0 + float(s.p.x)) % 2), "sit")
			else:
				Folk.draw(v, s.who, s.p, float(s.face), 0.0, o, 0.0, false, "work%d" % (int(t * 2.0 + float(s.p.x)) % 2))
		"run":
			Folk.draw(v, s.who, s.p, float(s.face), 0.0, o, float(s.walk), bool(s.moving))
		_:
			Folk.draw(v, s.who, s.p, float(s.face), 0.0, o, 0.0, false, "hup")
