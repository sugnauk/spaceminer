extends RefCounted
## Aboard a dead ship (flight/calls.gd "dead", mission.dead on a boarded ship):
## the doors stand open, the lights are out, and three log terminals from the
## hatch to the bridge say what happened. The hull gives way when the clock runs
## out: read what you can, take what you can, and get off.
## mission.dead: {story, tier, left (s), read [indices]}. Static hooks called by
## derelict.gd in ship mode.

const LOGS := 3
const TIME := 210.0
const PAY_MIN := 2.5            # payscale minutes for the whole story
const USE_R := 34.0
const WARN := [60, 30, 10]
const COL := Color("#9fc4d8")

## foe: who is aboard now ("" nobody), n: how many more than the tier brings.
const STORIES := {
	"crates": {"foe": "husk", "n": 3, "who": ["Purser", "Medic", "Captain"], "logs": [
		"Took on six sealed crates at the rim. Double rate, no questions. Cook says one of them is warm.",
		"Three crew in the sick bay, all of them helped with the crates. They won't look at the light any more.",
		"I've locked myself on the bridge. They're not knocking. They're just standing there. Don't open the crates."]},
	"strippers": {"foe": "bandit", "n": 2, "who": ["Engineer", "Mate", "Captain"], "logs": [
		"Drive's cracked. Captain put the beacon on. First ship to answer says they're an hour out. Lucky us.",
		"They didn't bring a tow line. They brought cutters. We're giving them the hold and taking the pods.",
		"All nine of us away safe. If you're reading this, whoever answered our call is probably still aboard."]},
	"leak": {"foe": "", "n": 0, "who": ["Engineer", "Medic", "Captain"], "logs": [
		"Coolant alarm again. Third time this week. I've asked for the part. I've asked for the part for a year.",
		"It's in the air. I have nine doses and fourteen people. I'm not writing down how I chose.",
		"The owners knew about the pump. It's all in here, every message. Get this to somebody who'll read it out."]},
	"mutiny": {"foe": "rust", "n": 2, "who": ["Deckhand", "Gunner", "Captain"], "logs": [
		"Eight months without pay. Tonight we take a vote. Tomorrow we take the ship.",
		"Vote was eleven to three. The three have the armoury. This is going to be a long night.",
		"I'd have paid them. The money was in my cabin the whole time. I only wanted to finish the run."]},
	"quiet": {"foe": "", "n": 0, "who": ["Cook", "Pilot", "Captain"], "logs": [
		"Soup tonight. Real carrots! Everyone in the mess by six, or there'll be none left.",
		"Something ahead that isn't on the chart. It's very pretty. Captain says we can stop and look.",
		"We're all going out to see it. The table's laid, we'll be back before the soup goes cold."]},
	"passenger": {"foe": "guard", "n": 2, "who": ["Steward", "Mate", "Captain"], "logs": [
		"New passenger in cabin four. Paid in cash, no name. Keeps asking who else is aboard.",
		"Ship behind us since yesterday, no lights. Cabin four says it's nothing. Cabin four is packing.",
		"They took the passenger and left their guards to clean up. Tell them cabin four said thank you for the soup."]},
}

static func applies(s) -> bool:
	return s.ship_mode and s.mission.has("dead")

static func _d(s) -> Dictionary:
	return s.mission.dead

static func story(s) -> Dictionary:
	return STORIES[str(_d(s).story)]

## build_ship(): who is left aboard, a few stashes, and the terminals.
static func build(s):
	var st := story(s)
	var fore: Array = range(s.rooms.size()).filter(func(i): return i != s.start_room)
	if fore.is_empty():
		fore = [s.start_room]
	if str(st.foe) != "":
		for k in range(int(st.n) + int(_d(s).tier)):
			var i: int = fore[k % fore.size()]
			var p: Vector2 = s.room_spot(i, true)
			if p != Vector2.INF:
				s.spawn_enemy(p, i)
	for i in fore:
		var p: Vector2 = s.room_spot(i, true)
		if p != Vector2.INF and not s.blocked(p, 12.0) and s.room_kind[i] in ["bridge", "hab", "crew", "med", "cell", "bay"]:
			s.crates.append({"p": p, "rare": false, "open": false})
			s.solids.append(Rect2(p - Vector2(10, 7), Vector2(20, 14)))
	s.objective = {"kind": "dead", "p": s.exit_p, "done": false, "taken": false, "logs": []}
	s.trim_crew()

## Somewhere to stand a terminal: free, clear of the others, and somewhere you
## can walk to from the hatch.
static func _wall_spot(s, i: int, others: Array) -> Vector2:
	var best := Vector2.INF
	for k in range(40):
		var p: Vector2 = s.room_spot(i, false)
		if p == Vector2.INF or s.blocked(p, 13.0) or s.blocked(p + Vector2(0, 20), 7.0) or not s.floor_at(p + Vector2(0, 20)) or p.distance_to(s.exit_p) < 60.0:
			continue
		if others.any(func(q): return p.distance_to(q) < 60.0):
			continue
		if (best == Vector2.INF or p.y < best.y) and reach(s, p):
			best = p
	return best

## Can you walk from the hatch to a terminal at p?
static func reach(s, p: Vector2) -> bool:
	var way: Array = s.foot_path(s.player.p, p + Vector2(0, 20))
	var at: Vector2 = s.player.p
	for i in range(way.size()):
		if (i < way.size() - 1 and s.blocked(way[i], 3.0)) or at.distance_to(way[i]) > 60.0:
			return false
		at = way[i]
	return not way.is_empty() and at.distance_to(p) < USE_R

## Every bulkhead stands open. One terminal by the hatch, one half way, one on
## the bridge.
static func setup(s):
	if not applies(s):
		return
	s.SiteBreach.quiet(s)
	s.build_ship_nav()
	var logs: Array = s.objective.logs
	var last: int = s.rooms.size() - 1
	for n in range(LOGS):
		var first: int = s.goal_room if n == LOGS - 1 else last - n * last / (LOGS - 1)
		for k in range(s.rooms.size()):          # no room for it there: the next one along
			var p := _wall_spot(s, posmod(first - k, s.rooms.size()), logs)
			if p != Vector2.INF:
				logs.append(p)
				break
	for p in logs:
		var box := Rect2(p - Vector2(9, 6), Vector2(18, 12))
		s.solids.append(box)
		s.build_ship_nav()
		if not logs.all(func(q): return reach(s, q)):
			s.solids.erase(box)         # it would shut the way through
	s.build_ship_nav()
	if not logs.is_empty():
		s.objective.p = logs[-1]

static func step(s, dt: float):
	if not applies(s) or s.dead or s.leaving:
		return
	var d := _d(s)
	var was := float(d.left)
	d.left = was - dt
	for w in WARN:
		if was > w and float(d.left) <= w:
			s.shake = 0.6
			s.g.audio.play("alert", Vector2.ZERO, -6.0)
			s.g.notify("The hull is giving way: %d s. Get off the ship" % w, Color("#ff8a4a"))
	if float(d.left) <= 0.0:
		s.shake = 1.0
		s.g.notify("The hull gave way with you aboard. Your suit's beacon brought a tug out for you", Color("#ff4a4a"))
		s.die()

static func near(s) -> bool:
	if not applies(s):
		return false
	for i in range((s.objective.logs as Array).size()):
		if s.player.p.distance_to(s.objective.logs[i]) < USE_R:
			s.near = {"kind": "dead_log", "i": i}
			s.prompt = s.g.controls.prompt("interact") + (" Play it again" if (_d(s).read as Array).has(i) else " Play the log")
			return true
	return false

static func use(s, i: int):
	var d := _d(s)
	var st := story(s)
	s.g.comms.say("%s of the %s" % [st.who[i], d.name], "SHIP'S LOG %d OF %d" % [i + 1, LOGS], str(st.logs[i]), COL, true, true)
	if (d.read as Array).has(i):
		return
	d.read.append(i)
	s.g.audio.play("discover", Vector2.ZERO)
	if (d.read as Array).size() >= (s.objective.logs as Array).size():
		s.objective.done = true
		s.g.notify("You have the whole story. Take it to somebody who'll care", Color("#8fe07a"))

static func text(s) -> String:
	if s.objective.done:
		return "You know what happened: get back to the hatch"
	return "Find out what happened: %d of %d logs" % [(_d(s).read as Array).size(), (s.objective.logs as Array).size()]

static func hud(s) -> Array:
	if not applies(s):
		return []
	var t := maxf(0.0, float(_d(s).left))
	return [["Hull gives way in %d:%02d" % [int(t) / 60, int(t) % 60], Color("#ff4a4a") if t < 30.0 else (Color("#ff8a4a") if t < 60.0 else COL)]]

static func draw(s, v):
	if not applies(s):
		return
	for i in range((s.objective.logs as Array).size()):
		var p: Vector2 = s.objective.logs[i]
		if not s.visible_at(p, 40.0):
			continue
		var read: bool = (_d(s).read as Array).has(i)
		v.put("vx_fc_terminal_done" if read else "vx_fc_terminal", p, 0.0, 1.0, s.tint(s.SHIP_SLOT), s.deck_z, p.y + 0.05)
		if not read:
			v.add_light(p + Vector2(0, 8), 22.0, 64.0, Color(0.55, 0.85, 1.0), 0.55 + 0.25 * sin(float(s.t) * 3.0 + i))
