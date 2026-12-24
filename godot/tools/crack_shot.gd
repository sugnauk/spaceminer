extends SceneTree
## Dev tool: breaking a big rock by hand (src/flight/fracture.gd), with the scan
## and the charge on screen.
##   xvfb-run -a godot --path godot -s res://tools/crack_shot.gd -- outdir scan,cold,green,hot,clean,blown [zoom] [hull key] [rock size]
## A name out of galaxy/odd_rocks.gd KINDS shows that rock being worked, with "!"
## after it what is left when it has broken clean ("storm!" its strike) and "?" the rock as you find it, no HUD.

const AT := {"scan": 0.0, "cold": 0.4, "green": 0.0, "hot": 0.96}

var game: Node
var args: PackedStringArray
var todo: PackedStringArray
var frame := 0
var at := 0
var rock := {}

func _initialize():
	args = OS.get_cmdline_user_args()
	todo = args[1].split(",")
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _stage(what: String):
	var g = game
	var w: Dictionary = g.world()
	w.rocks.clear()
	w.ore.clear()
	g.crack.clear()
	g.S.player = Vector2(-2600, 2200)
	g.S.velocity = Vector2.ZERO
	g.S.facing = -0.2
	var size := float(args[4]) if args.size() > 4 else 62.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	w.next_id = 9005 + 8 * (100 - todo.size())
	rock = g.rocks.add_rock(w, g.S.player + Vector2.from_angle(-0.2) * (size + 105.0), size, 18, 1, 44, int(g.S.current), rng, false)
	rock.shape = 0
	rock.odd = what.trim_suffix("!").trim_suffix("?") if g.odd.KINDS.has(what.trim_suffix("!").trim_suffix("?")) else ""
	g.odd.clear()
	rock.spin_w = 0.0
	rock.spin = float(args[6]) if args.size() > 6 else rock.spin
	rock.speed = 0.0
	rock.hp = float(rock.max) * (1.0 if what == "scan" or what.ends_with("?") else 0.45)
	g.rocks.rebuild(int(g.S.current))

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame < 40:
		return false
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.rewards.visible = false
		g.S = g.new_state(true)
		if args.size() > 3:
			g.S.hull_id = g.db.data.HULLS.find_custom(func(h): return str(h.key) == args[3])
			g.S.hull_owned.append(g.S.hull_id)
		g.rebuild_all()
		g.ship.compute()
	if todo.is_empty():
		quit()
		return false
	var what := todo[0]
	if at == 0:
		_stage(what)
		at = frame
	g.zoom = float(args[2]) if args.size() > 2 else 1.6
	g.zoom_target = g.zoom
	g.S.fuel = 100.0
	if what.ends_with("?"):
		for l in g.find_children("*", "CanvasLayer", true, false):      # the rock alone
			l.visible = l.layer < 0
	for it in g.ui.note_items:          # no messages over the rock
		if is_instance_valid(it[0]):
			it[0].modulate.a = 0.0
	g.S.heat = 0.0
	g.S.energy = 1e4
	var n := frame - at
	var c = g.crack
	g.bot_fire = false
	if what in ["cold", "green", "hot"] and n > 8:
		if c.rid != int(rock.id):
			c.take(rock)
		c.charge = AT[what] if what != "green" else c.mid + 0.03
		c.over = 0.6 if what == "hot" else 0.0
		c.idle = 0.0
		c.surge_t = 3.0
		g.mfx.spool = 1.0
		rock.hp = float(rock.max) * 0.45
		Input.action_press("mine")
	if g.odd.KINDS.has(what) or what == "storm!":
		if n > 8:
			if c.rid != int(rock.id):
				c.take(rock)
			var b: Vector2 = c.band(rock)
			c.charge = lerpf(b.x, b.y, 0.6)
			c.idle = 0.0
			c.surge_t = 3.0
			rock.gas = 0.55
			g.odd.strike = 0.1 if what == "storm!" else 3.0
			if what == "storm!" and n > 40:
				g.odd.strike = -0.1
			g.mfx.spool = 1.0
			rock.hp = float(rock.max) * 0.7
			Input.action_press("mine")
	elif what.ends_with("!") and n == 26:
		c.take(rock)
		c.charge = c.mid
		g.rocks.damage(int(g.S.current), rock, 1e9, g.S.player, true, 0, true)
	if what in ["clean", "blown"] and n == 30:
		c.take(rock)
		c.charge = c.mid
		c.work = 1.0
		c.good = 1.0
		if what == "clean":
			g.rocks.damage(int(g.S.current), rock, 1e9, g.S.player, true, 0, true)
		else:
			c.blow(rock)
	if n >= (38 if what in ["clean", "blown"] else (int(args[5]) if args.size() > 5 else 45)):
		root.get_texture().get_image().save_png("%s/crack_%s.png" % [args[0], what])
		Input.action_release("mine")
		todo.remove_at(0)
		at = 0
	return false
