extends "res://src/stations/derelict.gd"
## An on-foot place where everything stands where it was put: no dice for
## rooms, cover or guards. The tutorial's two are built on it: the firing range
## (training_range.gd) and the loading dock (loading_dock.gd).
##
## A subclass hands over its drawing (a site_art.gd with `fence` pieces and
## `swing` doors of its own), puts people in it with cast() and says what to do
## next with lesson(). Glim comes along, floats ahead to mark() and speaks with
## tell(). The tutorial's card shows lesson() while the tutorial runs
## (guided_start.gd); afterwards the Suit HUD does.
##
## opts.back (the base's own opts) brings you back there when you leave, with
## the ammo and medpens you went in with: that is practice, and practice is free.

const GuideBot := preload("res://src/progression/guide_bot.gd")
const GLIM := Color("#ffd98a")

var glim
var told := {}
var kept := {}                   # what you came with, where nothing is used up

func drawing():
	return null

func cast():
	pass

## [what to do, how, how far along] in plain words.
func lesson() -> Array:
	return ["", "", ""]

## Where Glim floats to (Vector2.INF: it stays by you).
func mark() -> Vector2:
	return Vector2.INF

func practice() -> bool:
	return opts.has("back")

# -------------------------------------------------------------------- build

func setup(game, o := {}):
	glim = GuideBot.new(game)
	super(game, o)
	if practice():
		for k in ["char", "loadout"]:
			kept[k] = (g.S[k] as Dictionary).duplicate(true) if g.S.has(k) else {}

func generate():
	var a = drawing()
	plan = a.plan(str(mission.theme), tier_n())
	plan.swing = a.swing
	plan.only_swing = true
	mw = int(plan.w)
	mh = int(plan.h)
	for rm in plan.rooms:
		rooms.append(rm.r)
	tiles = plan.tiles
	start_room = int(plan.start)
	goal_room = int(plan.goal)
	exit_p = a.door * T
	player.p = a.stand * T
	shell()
	a.furnish(self)
	for q in a.fence:                # over these you shoot, whatever their size
		var at := Vector2(q[1], q[2]) * T
		var sz: Vector2 = vox.size_of("vx_" + str(q[0]))
		if absf(sin(deg_to_rad(q[3]))) > 0.7:
			sz = Vector2(sz.y, sz.x)
		props.append(["vx_" + str(q[0]), at, deg_to_rad(q[3]), RUST_SLOT, 0.0, at.y, 1.0, 80.0])
		covers.append(Rect2(at - sz * 0.5, sz))
	cast()
	build_nav()

## A hatch against the back wall.
func hatch(p: Vector2):
	props.append(["vx_int_bulkhead", p + Vector2(0, -T * 1.2), 0.0, SITE_SLOT, 0.0, p.y - T])
	lamps.append(p)

## Never a stranger's trade: these people are only what they look like.
func plain(e: Dictionary) -> Dictionary:
	e.merge({"brood": "", "bot": "", "wr": "", "co": ""}, true)
	return e

# --------------------------------------------------------------------- Glim

func tell(k: String, line: String):
	if told.has(k):
		return
	told[k] = true
	glim.cheer = 1.0
	g.comms.say("Glim", "YOUR GUIDE", line, GLIM, false, true, GuideBot.MODEL)

func floor_z(_p: Vector2) -> float:
	return 0.0

func visible_at(p: Vector2, r: float, _z := 0.0) -> bool:
	return super(p, r)

func to_screen(p: Vector2, z := 0.0) -> Vector2:
	return world.position + (p - Vector2(0, z * vox.view_tan)) * world.scale

func step_mission(dt: float):
	super(dt)
	if dt <= 0.0 or dead:
		return
	var to := mark()
	glim.lead(self, to if to != Vector2.INF else player.p + Vector2(-26, 14), dt)

func draw_room(v):
	super(v)
	glim.draw(v)

## A key's name in brackets.
func key(action: String) -> String:
	return g.controls.prompt(action)

func in_tutorial() -> bool:
	return g.guided.active()

func objective_text() -> String:
	var l := lesson()
	return str(l[2]) if in_tutorial() and str(l[2]) != "" else str(l[0])

# ------------------------------------------------------------------- leaving

func leave():
	if not practice():
		super()
		return
	if leaving:
		return
	leaving = true
	close_loot()
	g.dropped.areas.erase(floor_area())      # nothing put down in there is lost, or there twice
	for k in kept:
		g.S[k] = kept[k]
	var back: Dictionary = opts.back
	var ok: bool = g.scenes.transition("fade", "HOME BASE", func():
		g.scenes._unmount()
		g.exchange.back_in(back))
	if not ok:
		leaving = false
