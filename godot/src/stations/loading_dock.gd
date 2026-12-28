extends "res://src/stations/set_piece.gd"
## The old loading dock (scene mode "loaddock"): the fight among the five
## opening jobs (progression/first_job.gd "dock"), and a run you can do again
## from your firing range. Scavengers moved in and kept one of the dockhands.
##
##   yard    a lookout, and sandbags to go over or duck behind
##   floor   two of them, crates to lean out from
##   door    three at cards behind it with the fire going and a dog asleep:
##           kick it in and those near it are stunned
##   last    one more, and the dockhand. Cut them loose and they open the bay
##           hatch beside you: that is the way out, and the job done
##
## Falling here costs nothing: Glim drags you back to the yard and whoever you
## beat stays beaten (die()).

const Art := preload("res://src/stations/training_art.gd")
const DockLife := preload("res://src/stations/dock_life.gd")
const OUT := Vector2(44.4, 4.4)
const HAND := Vector2(45.0, 7.8)
## [x, y, facing, room, look, on their feet]
const GUARDS := [[14.6, 12.6, PI, 0, "", true], [28.8, 13.8, PI, 1, "", true], [29.0, 6.8, PI, 1, "bandit", true], [45.0, 14.4, PI, 2, "", true]]
const FLOOR_X := 17.5
const MESS_X := 31.0
const WAKE_T := 1.6

var down_t := -1.0               # s since you went down
var falls := 0

func drawing():
	return Art.new().dock()

func cast():
	for q in GUARDS:
		post(Vector2(q[0], q[1]) * T, float(q[2]), int(q[3]), str(q[4]))
	hostages.append({"p": HAND * T, "following": false, "face": PI, "walk": 0.0, "moving": false, "folk": Folk.make("dockhand", 11), "name": "Tam Osei"})
	objective = {"kind": "hostage", "p": HAND * T, "done": false, "taken": false}
	crates.append({"p": Vector2(22.6, 18.4) * T + Vector2(-34, 0), "rare": false, "open": false})
	crates.append({"p": Vector2(37.6, 18.4) * T, "rare": false, "open": false})
	for c in crates:
		solids.append(Rect2(c.p - Vector2(10, 7), Vector2(20, 14)))
	hatch(OUT * T)
	life = DockLife.new(self, int(mission.get("seed", 7)))
	for e in enemies:
		if practice():
			e.bare = true
		e.post = {"p": e.p, "face": e.face}

func post(p: Vector2, face: float, room: int, look := "") -> Dictionary:
	var e := plain(spawn_enemy(p, room, ""))
	e.face = face
	if look != "":
		e.model = str(g.ground.FOES[look].model)
	return e

# ----------------------------------------------------------------- the fight

## Nobody behind the shut door hears the yard: the walls are thick and they are
## busy. Once it is open they hear it all.
func alert_near(p: Vector2, r: float, room := -1):
	var deaf: Array = []
	if shut_in() and p.x < MESS_X * T:
		deaf = enemies.filter(func(e): return e.state == "patrol" and e.p.x > MESS_X * T)
	super(p, r, room)
	for e in deaf:
		e.state = "patrol"

func shut_in() -> bool:
	return not doorways.list.is_empty() and doorways.shut(doorways.list[0])

func left_in(room: int) -> int:
	return enemies.filter(func(e): return not e.dead and int(e.room) == room and not e.has("dog")).size()

func step_mission(dt: float):
	super(dt)
	if down_t >= 0.0:
		down_t += dt
		if down_t > WAKE_T:
			get_up()
		return
	var x: float = player.p.x / T
	if t > 1.0:
		tell("yard", "Scavengers. Real ones, so they do shoot back. Stay behind those sandbags and you'll be fine.")
	if left_in(0) == 0:
		tell("yard_done", "Got one! Two more through that gap. Slide in behind the crates and lean out.")
	if left_in(1) == 0 and x > FLOOR_X:
		tell("door", "Shh. I hear cards behind that door. Kick it in and they won't know what hit them.")
	if doorways.bursts > 0:
		tell("burst", "Go, go, while they're dizzy!")
	if x > MESS_X + 1.0 and left_in(2) == 0 and not hostages[0].following:
		tell("free", "That's all of them. Now cut that poor dockhand loose.")

## The hatch is theirs to open, so cut loose is the job done.
func check_objective():
	if objective.done or not hostages[0].following:
		return
	objective.done = true
	exit_p = OUT * T
	g.audio.play("contract", Vector2.ZERO)
	tell("done", "You did it! And you've got the hatch open, haven't you? Clever dockhand.")

func die():
	if dead:
		return
	dead = true
	down_t = 0.0
	falls += 1
	player.hp = 0.0
	close_loot()
	g.audio.play("break_big", Vector2.ZERO, -4.0)

func draw_hud():
	super()
	if down_t >= 0.0:
		hud.draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0, 0, 0, clampf(down_t / WAKE_T, 0.0, 1.0)))

## Back on your feet in the yard, whole; they go back to what they were doing.
func get_up():
	down_t = -1.0
	dead = false
	bullets.clear()
	nades.clear()
	player.roll = 0.0
	tuck.leave()
	player.p = (plan.art.stand as Vector2) * T
	player.hp = g.personal.max_hp()
	player.shield = g.personal.max_shield()
	player.stam = g.personal.stamina_cap()
	player.reload = 0.0
	player.ammo = int(stats().mag)
	cam = player.p
	for e in enemies:
		if not e.dead:
			e.p = e.post.p
			e.to = e.p
			e.face = e.post.face
			e.state = "patrol"
			e.hp = e.max_hp
			e.erase("notice")
	tell("fell_%d" % falls, "I've got you, pilot! Back on your feet. Whoever you beat stays beaten, so take it slower.")

# -------------------------------------------------------------------- words

func mark() -> Vector2:
	if objective.done:
		return exit_p + Vector2(-26, 20)
	if left_in(0) > 0:
		return Vector2.INF
	if left_in(1) > 0 and player.p.x < FLOOR_X * T:
		return Vector2(16.0, 12.4) * T
	if left_in(1) == 0 and shut_in() and player.p.x < MESS_X * T:
		return Vector2(29.6, 8.2) * T
	if left_in(2) == 0:
		return (hostages[0].p as Vector2) + Vector2(-34, 16)
	return Vector2.INF

func lesson() -> Array:
	var part := "The loading dock"
	if down_t >= 0.0:
		return ["You're down. Glim has you.", "It costs you nothing here.", part]
	if objective.done:
		return ["Done! Leave by the hatch with %s." % key("interact"), "Tam opened it from the inside. Your ship is waiting on the other end.", part + ": done"]
	if left_in(0) > 0:
		return ["Take out the lookout.", "Vault the sandbags at a run %s, or slide in behind them %s and shoot over." % [key("sprint"), key("roll")], part + ": the yard"]
	if left_in(1) > 0:
		return ["Two on the loading floor. Go from cover to cover.", "Slide into the crates %s, then aim %s to lean out. %s reloads." % [key("roll"), key("ads"), key("reload")], part + ": %d on the floor" % left_in(1)]
	if doorways.bursts == 0 and shut_in() and left_in(2) > 1:
		return ["Kick the door in with %s." % key("melee"), "They are at cards behind it. A kicked door stuns whoever is close.", part + ": the door"]
	if left_in(2) > 0:
		return ["Clear the room and get to the dockhand.", "%s uses a medpen if you need one." % key("medpen"), part + ": %d left" % left_in(2)]
	return ["Free the dockhand: %s." % key("interact"), "At the back of the room, by the hatch.", part + ": free the dockhand"]

func update_near():
	super()
	if near is Dictionary and str(near.kind) == "exit":
		var to := "to your base" if practice() else "to your ship"
		prompt = key("interact") + (" Out by the hatch, back %s" % to if objective.done else " Back %s (the job waits for you)" % to)
	elif near is Dictionary and str(near.kind) == "hostage" and left_in(2) > 0:
		near = null
		prompt = "Not while they're still shooting"
