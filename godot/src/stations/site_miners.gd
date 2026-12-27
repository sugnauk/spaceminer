extends "res://src/stations/site_life.gd"
## The people of the mining outpost you hold (type "defend"). They patch
## its walls until the first wave, run for something solid and keep their heads down while there is
## shooting, and go back to work between waves. Speak to one: the first MAGS
## of them have magazines for you, one a wave. Nobody shoots at them.

const MINERS := 5
const MAGS := 3
const HUSH := 1.5                # s of quiet before they get up

var gave := 0                    # how many have
var gave_wave := -1

func places() -> Dictionary:
	return {}

func plan_() -> Array:
	return []

func tell() -> String:
	return "The miners are patching the walls. They're counting on you"

func _people():
	pass

func _workers():
	var want := MINERS
	for wide in [2, 1]:
		for i in _rooms_for(["mine", "cargo", "store", "hub", "engine", "mess"]):
			if want > 0 and not nooks.any(func(n): return int(n.room) == i):
				want -= _dig(i, mini(wide, want))

func fighting() -> bool:
	return s.alive() > 0

func _worker(a: Dictionary, war: bool, dt: float):
	a.moving = false
	match str(a.mood):
		"":
			if war:
				a.mood = "hide"
				a.arms = ""
				a.quiet = 0.0
				a.rush = 0.0
				a.hole = _shelter(a.p)
			else:
				_toil(a, dt)
		"hide":
			a.rush = float(a.rush) + dt
			if not a.get("kneel", false) and float(a.rush) < 7.0 and not go(a, a.hole, 104.0, dt):
				return
			a.kneel = true
			a.moving = false
			a.quiet = 0.0 if war else float(a.quiet) + dt
			if float(a.quiet) > HUSH:
				a.kneel = false
				a.mood = ""

func _toil(a: Dictionary, dt: float):
	a.t = float(a.t) + dt
	if (a.p as Vector2).distance_to(a.at) > 10.0:
		a.arms = ""
		s.walk_path(a, a.at, 52.0, dt)
		return
	face_to(a, a.rock, dt)
	a.arms = "hammer%d" % (int(float(a.t) * 2.2) % 2) if fmod(float(a.t), 11.0) < 8.0 else "reach%d" % (int(float(a.t) * 1.6) % 2)

## Behind the nearest solid thing, away from the middle of the room.
func _shelter(p: Vector2) -> Vector2:
	var best := p
	var bd := 220.0
	for r: Rect2 in s.covers:
		var mid := r.get_center()
		for d in [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]:
			var q: Vector2 = mid + d * (r.size * 0.5 + Vector2(12, 12))
			if q.distance_to(p) < bd and s.floor_at(q) and not s.blocked(q, 7.0) and not workers.any(func(o): return o.has("hole") and (o.hole as Vector2).distance_to(q) < 18.0 and str(o.mood) == "hide"):
				bd = q.distance_to(p)
				best = q
	return best

func near() -> bool:
	for a in workers:
		if s.player.p.distance_to(a.p) < 34.0:
			s.near = {"kind": "life", "do": "worker", "ref": a}
			s.prompt = g.controls.prompt("interact") + " Speak to the miner"
			return true
	return false

func ask(_a: Dictionary):
	var w := int(s.objective.get("wave", 0))
	if gave < MAGS and gave_wave != w:
		gave += 1
		gave_wave = w
		g.loadout.restock()
		g.audio.play("clamp", Vector2.ZERO, -6.0)
		_says("Here, these were for the claim jumpers. Make them count.")
	elif fighting():
		_says("We'll stay down! Just keep them off us!")
	else:
		_says(["We've got families coming on the next ship. Hold this place.", "They come through the far shafts, mostly.", "I'm a digger, not a soldier. Tell me when it's over."][workers.find(_a) % 3])

func _says(line: String):
	g.comms.say("A miner", "The outpost", line, TEAL, false, true)
