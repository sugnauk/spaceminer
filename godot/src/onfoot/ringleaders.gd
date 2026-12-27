extends RefCounted
## Mini bosses (g.leaders): who runs the gang in an ordinary bounty contract
## (ground.gd). Unlike the named outlaws (bosses.gd) you can meet them again and
## again. ROSTER has each one's armour (a set shops sell), gun, what they say, a
## `trick` and what they carry.
##
##   dark     the lights go out twice, and they come for you (indoors only; on a
##            planet they call friends instead)
##   charge   puts their head down, a breath, then runs you over; a wall stops
##            them, and they need a moment to get up
##   friends  at half health two more come running
##
## Only a contract whose `boss` is a name in ROSTER has one. bosses.gd fit()
## hands them over; derelict.gd asks act() before their usual step, and step()
## each frame for the lights. To add one: a row, with a set that has its falls
## (art/voxel/pipeline/actions.py BOSS_SETS).

const GunMods := preload("res://src/onfoot/gun_mods.gd")
const ROSTER := {
	"Hob Carrow": {"set": "slagplate", "gun": "shotgun", "trick": "charge", "speed": 58.0, "line": "Stand still, it's quicker.",
		"loot": [["parts", 1.0, 2, 4], ["grenade", 0.6, 1, 2], ["gold", 0.35, 1, 1]]},
	"Sister Lark": {"set": "shinobi", "gun": "smg", "trick": "dark", "speed": 90.0, "line": "Lights out, little one.",
		"loot": [["chip", 1.0, 1, 3], ["codes", 0.25, 1, 1], ["boost:sidestep", 0.5, 1, 1]]},
	"Old Pell": {"set": "bulwark", "gun": "lmg", "trick": "friends", "speed": 46.0, "line": "Boys! Company!",
		"loot": [["tags", 1.0, 4, 8], ["watch", 0.6, 1, 2], ["relic", 0.15, 1, 1]]},
	"Marrow Quint": {"set": "ram", "gun": "shotgun", "trick": "charge", "speed": 64.0, "line": "I'll have your bones for the door.",
		"loot": [["horn", 1.0, 2, 4], ["prime", 0.5, 1, 1], ["boost:redline", 0.5, 1, 1]]},
	"The Plumber": {"set": "brace", "gun": "smg", "trick": "dark", "speed": 62.0, "line": "I know where all the switches are.",
		"loot": [["cell", 1.0, 1, 3], ["parts", 1.0, 1, 3], ["core", 0.12, 1, 1]]},
	"Jory Sands": {"set": "courier", "gun": "pistol", "trick": "friends", "speed": 88.0, "line": "You don't think I came alone?",
		"loot": [["codes", 0.4, 1, 1], ["gold", 0.4, 1, 2], ["chip", 0.8, 1, 2]]},
	"Ada Quarrel": {"set": "marine", "gun": "rifle", "trick": "friends", "speed": 66.0, "line": "Two on the left. Now.",
		"loot": [["meds", 1.0, 1, 3], ["grenade", 0.8, 1, 3], ["boost:steady", 0.5, 1, 1]]},
	"Big Loomis": {"set": "scrapmail", "gun": "shotgun", "trick": "charge", "speed": 56.0, "line": "Coming through!",
		"loot": [["tags", 1.0, 3, 6], ["parts", 0.8, 1, 3], ["boost:ironskin", 0.5, 1, 1]]},
	"Nan Tully": {"set": "ronin", "gun": "rifle", "trick": "dark", "speed": 78.0, "line": "I don't need to see you, dear.",
		"loot": [["watch", 0.8, 1, 1], ["relic", 0.25, 1, 1], ["diamond", 0.1, 1, 1]]},
	"Cutter Voss": {"set": "wisp", "gun": "machpistol", "trick": "dark", "speed": 94.0, "line": "Blink and I'm behind you.",
		"loot": [["chip", 1.0, 1, 2], ["diamond", 0.12, 1, 1], ["boost:rush", 0.6, 1, 1]]},
}
const PIECE := 0.6               # chance of a piece of the armour they wear
const DARK_AT := [0.7, 0.35]     # of their health, when the lights go
const DARK_T := 6.0
const DARK_FAST := 1.3           # how much quicker they are in it
const HELP_AT := 0.5
const RUSH_GAP := 5.0
const RUSH_WIND := 0.6           # head down first: that is the warning
const RUSH_T := 0.62
const RUSH_V := 340.0
const RUSH_DMG := 24.0
const DOWN_T := 1.3              # s on the floor after running into something
const COL := Color("#ff6b7a")

var g

func _init(game):
	g = game

func pick(rng: RandomNumberGenerator) -> String:
	return ROSTER.keys()[rng.randi() % ROSTER.size()]

func is_one(m: Dictionary) -> bool:
	return str(m.get("type", "")) == "bounty" and not m.has("named") and ROSTER.has(str(m.get("boss", "")))

func look(nm: String) -> Dictionary:
	var d: Dictionary = ROSTER[nm]
	return {"helmet": str(d.set), "torso": str(d.set), "legs": str(d.set), "pack": "", "guns": [{"key": str(d.gun)}], "gun": 0}

## Turn a bounty's boss into the one the contract names.
func fit(e: Dictionary, m: Dictionary):
	if not is_one(m):
		return
	var nm := str(m.boss)
	e.leader = nm
	e.outfit = look(nm)
	e.gun = str(ROSTER[nm].gun)
	e.speed = float(ROSTER[nm].speed)
	e.line = str(ROSTER[nm].line)
	e.rush = RUSH_GAP * 0.5
	e.trick = str(ROSTER[nm].trick)
	if e.trick == "dark" and m.has("site_key"):
		e.trick = "friends"                 # nobody can put the sky out

# --------------------------------------------------------------- the tricks

## The lights come back, whatever became of them.
func step(s, dt: float):
	if s.blackout > 0.0:
		s.blackout = maxf(0.0, s.blackout - dt)
		if s.blackout <= 0.0:
			s.relight()

## Before their usual step. True: this frame was the trick's.
func act(s, e: Dictionary, dt: float) -> bool:
	if e.dead or str(e.state) != "fight" or e.get("surrendered", false) or e.get("runner", false):
		return false
	var k := float(e.hp) / maxf(1.0, float(e.max_hp))
	match str(e.trick):
		"charge":
			return _rush(s, e, dt)
		"dark":
			var n := int(e.get("darks", 0))
			if n < DARK_AT.size() and k < float(DARK_AT[n]):
				e.darks = n + 1
				s.blackout = DARK_T
				s.relight()
				g.audio.play("clamp", Vector2.ZERO)
				g.notify("%s has put the lights out" % str(e.name), COL)
			e.speed = float(ROSTER[e.leader].speed) * (DARK_FAST if s.blackout > 0.0 else 1.0)
		"friends":
			if k < HELP_AT and not e.get("helped", false):
				e.helped = true
				for side in [-1.0, 1.0]:
					var d: Dictionary = s.spawn_enemy((e.p as Vector2) + Vector2(side * 44.0, 0), int(e.room), "")
					d.state = "fight"
				g.audio.play("alert", Vector2.ZERO, -8.0)
				g.notify("%s has called two more in" % str(e.name), COL)
	return false

## Head down, a breath, then straight at where you were. Roll out of the way.
func _rush(s, e: Dictionary, dt: float) -> bool:
	if float(e.get("stagger", 0.0)) > 0.0 or float(e.get("shocked", 0.0)) > 0.0:
		return false
	e.rush = float(e.rush) - dt
	var left := float(e.rush)
	if left > 0.0:
		return false
	var d: Vector2 = s.player.p - (e.p as Vector2)
	e.hit = maxf(0.0, float(e.hit) - dt * 4.0)
	if left > -RUSH_WIND:
		if not e.has("rush_a"):
			if d.length() < 60.0 or d.length() > 300.0 or not s.los(e.p, s.player.p):
				e.rush = 0.6
				return false
			e.rush_a = d.angle()
			g.audio.play("alert", Vector2.ZERO, -10.0)
		e.face = s.turn(float(e.face), d.angle(), dt, 7.0)
		e.rush_a = float(e.face)
		e.moving = false
		return true
	if not e.has("rush_a"):
		e.rush = RUSH_GAP
		return false
	var go := Vector2.from_angle(float(e.rush_a)) * RUSH_V * dt
	var was: Vector2 = e.p
	e.p = s.move(e.p, go, 7.0)
	e.moving = true
	e.walk = float(e.walk) + dt * 3.0
	var hit: bool = d.length() < 26.0 and not s.rolls.dodged()
	if hit:
		s.hurt_player(RUSH_DMG * (0.7 + 0.1 * s.tier_n()), was)
		s.player.p = s.move(s.player.p, go.normalized() * 34.0, 6.0)
		s.shake = maxf(s.shake, 1.0)
	var stopped: bool = (e.p as Vector2).distance_to(was) < go.length() * 0.4
	if stopped:
		e.stagger = DOWN_T
		s.shake = maxf(s.shake, 0.7)
		g.audio.play("break", Vector2.ZERO, -6.0)
	if hit or stopped or left < -RUSH_WIND - RUSH_T:
		e.rush = RUSH_GAP
		e.erase("rush_a")
	return true

# ----------------------------------------------------------------- the loot

## Their gun, perhaps a piece of what they wear, and what they are known for.
func loot(s, e: Dictionary) -> Array:
	var d: Dictionary = ROSTER[e.leader]
	var out: Array = [{"k": GunMods.found("gun:%s:%d" % [str(d.gun), mini(2, s.roll_rarity(1))], s.rng), "n": 1}]
	if s.rng.randf() < PIECE:
		out.append({"k": "suit:%s:%s" % [["helmet", "torso", "legs"][s.rng.randi() % 3], str(d.set)], "n": 1})
	for q in d.loot:
		if s.rng.randf() < float(q[1]):
			out.append({"k": str(q[0]), "n": s.rng.randi_range(int(q[2]), int(q[3]))})
	out.append({"k": "cr", "n": s.found_cr(s.rng.randi_range(40, 90) * s.tier_n())})
	return out
