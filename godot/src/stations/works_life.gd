extends "res://src/stations/deep_life.gd"
## Life in the refinery (refinery.gd). Whoever holds it plays cards, eats and sleeps
## between the hoppers; machines do none of that. The works crew carry on in the
## heat: shovelling at the hoppers, hammering at the racks, hauling.
##
##   talk to one   the first cools a channel for you (on a meltdown it counts as one
##                 of the four), the second sends the steam over where it helps
##                 most. Then they leave by the landing arm
##   machines      where those hold it, or the melt is getting away, the crew hide

const TELL := {"late": "They sleep between the hoppers, those who aren't on watch", "supper": "Somebody is frying something on the plates up ahead", "idle": "A card game somewhere past the hoppers: nobody is expecting you"}
const FLOORS := ["The pouring floor", "The ore stage", "The tank deck", "The far tanks"]
const AT := {"vx_rn_hopper": ["dig", 24.0], "vx_rn_rack": ["reach", 18.0], "vx_rn_silo": ["hammer", 34.0]}

func machines() -> bool:
	return str(s.mission.get("foe", "")) == "machine" or not str(s.mission.get("foe", "")) in CREWS

func wants() -> Array:
	if machines():
		return []
	match watch:
		"late":
			return [["cots", FLOORS, 3], ["cards", FLOORS, 2], ["talk", FLOORS, 2]]
		"supper":
			return [["supper", FLOORS, 3], ["talk", FLOORS, 2], ["cots", FLOORS, 1], ["mend", FLOORS, 1]]
	return [["cards", FLOORS, 3], ["talk", FLOORS, 2], ["mend", FLOORS, 1], ["cots", FLOORS, 1]]

func _half(k: String) -> Vector2:
	return Vector2(26, 25) if k in ["cards", "supper"] else super(k)

## Off the vents, away from the crucible, the red tanks and the channels.
func bad(p: Vector2) -> bool:
	return p.distance_to(s.pot.p) < s.POT_R + 46.0 or s.steams.any(func(q): return q.vents.any(func(o): return p.distance_to(o) < s.STEAM_R + 16.0)) or s.tanks.any(func(q): return p.distance_to(q.p) < 48.0) \
			or s.pumps.any(func(q): return p.distance_to(q.p) < 58.0)

func may(e: Dictionary, n: Dictionary) -> bool:
	return int(e.room) == int(n.room) or s.room_centre(int(e.room)).distance_to(n.p) < 420.0 and walks(e.p)

func _people():
	roam = 260.0
	if not machines():
		super()

# ------------------------------------------------------------ the works crew

func _workers():
	var l: Array = []
	for pr in s.props:
		if AT.has(str(pr[0])):
			l.append(pr)
	var jobs := ["overalls", "engineer", "dockhand"]
	var hid: bool = machines() or s.sv() == "meltdown"
	for k in range(l.size()):
		if workers.size() >= 2:
			break
		var pr: Array = l.pop_at(rng.randi() % l.size())
		var p: Vector2 = pr[1] + Vector2(rng.randf_range(-14, 14), AT[str(pr[0])][1])
		if not s.floor_at(p) or s.blocked(p, 6.0) or bad(p) or not walks(p) or p.distance_to(s.hatch) < DOOR_R * 0.6 or s.uses.any(func(u): return (u.p as Vector2).distance_to(p) < OFF) \
				or nooks.any(func(n): return Rect2(n.p - n.half, n.half * 2.0).grow(12.0).has_point(p)) or workers.any(func(a): return (a.p as Vector2).distance_to(p) < 200.0):
			continue
		hand(p, jobs[workers.size()], "One of the works crew", {"rock": Vector2(p.x, p.y - 30.0), "does": AT[str(pr[0])][0], "face": -PI * 0.5})
	if not hid:
		for nm in FLOORS + ["The landing stage"]:
			if not hauler([nm, nm], jobs[2], "One of the works crew").is_empty():
				break
	else:
		for a in workers:                # down behind whatever they were working at
			a.merge({"mood": "hide", "hole": a.p, "stay": true, "kneel": true}, true)

func _channel(a: Dictionary) -> Dictionary:
	return handy(a, s.uses.filter(func(u): return str(u.k) == "valve" and s.can_use(u) and (s.sv() != "meltdown" or not s.chans[int(u.i)].done)))

## The wheel that would catch the most of them.
func _wheel(a: Dictionary) -> Dictionary:
	var best := {}
	var most := 0
	for u in s.uses:
		if str(u.k) == "steam" and s.can_use(u) and way(a.p, u.p) < FAR:
			var n: int = s.enemies.filter(func(e): return not e.dead and s.steams[int(u.i)].vents.any(func(q): return e.p.distance_to(q) < 170.0)).size()
			if n > most or best.is_empty():
				best = u
				most = n
	return best

func help(a: Dictionary) -> String:
	if not given.has("valve") and not _channel(a).is_empty():
		a.use = _channel(a)
		says(a, {"meltdown": "You came for the melt? Good. I'll open one of the four. You get the rest.", "sabotage": "You're here to stop it? It has taken four of us this year. I'll cool a channel for you. I never saw your face."}.get(s.sv(), "You're not with them? I'll cool the channel by %s for you. Mind the clock, it doesn't stay hard." % str(s.chans[int(a.use.i)].name).replace("The ", "the ")))
		return "valve"
	if not given.has("steam") and not _wheel(a).is_empty():
		a.use = _wheel(a)
		says(a, "Stay off the vents. I'm sending the steam over, and I'm not going to warn them.")
		return "steam"
	says(a, "I'll be at the landing arm. This place was never worth the pay.")
	return ""

func _help(a: Dictionary, dt: float):
	if not s.can_use(a.use):
		a.mood = "run"
	elif does(a, a.use.p, (a.use.p as Vector2) + Vector2(0, -18), dt):
		s.used(a.use)

func tell() -> String:
	if machines() or s.sv() == "meltdown":
		return "Some of the works crew never got out. They know the valves better than anybody"
	return str(TELL[watch])
