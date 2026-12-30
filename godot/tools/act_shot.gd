extends SceneTree
## Dev tool: on-foot actions (src/onfoot/acts.gd) frame by frame. Boards a
## site, sets the action up and saves a strip of moments, zoomed in on you.
## Run under xvfb-run with --fixed-fps 60:
##   godot --path godot --fixed-fps 60 -s res://tools/act_shot.gd -- out.png <what> [armour set] [zoom]
## what: hostage, crate, body, hack, cut, relay, breaker, revive, heal, eat,
## strike, throw, reload, slide, sprint, armedrun (with the blade or power of the set out: dread, colossus), slideshot (firing back the way you came), barge (one in heavy armour into two guards: colossus), clean (one a round goes through), dash (the blade and shield's charge or lunge: give a set that has them, dread or mantis), plant, prisoner, fight, foes, tag,
## tackle (a slide into two guards), kick, slidein (a door, with two guards behind it), door (pushed open), quickload (the ring, and the tap),
## shock, smoke, flash, foam, nail, resin, decoy, stim, salvage, drill (every pose in a row, no site)

const KIND := {"hostage": "hostage", "hack": "vault", "relay": "raid", "plant": "raid", "breaker": "clear", "crate": "vault"}
const TIMES := {
	"hostage": [0.1, 0.35, 0.6, 1.3], "crate": [0.04, 0.12, 0.3, 0.42], "body": [0.1, 0.3, 0.6, 0.8], "hack": [0.5, 2.0, 4.0, 5.4], "cut": [0.6, 2.0, 3.5, 4.2], "relay": [0.4, 1.4, 2.6, 3.2],
	"breaker": [0.1, 0.3, 0.6, 1.0], "revive": [0.1, 0.3, 0.6, 1.1], "heal": [0.05, 0.2, 0.4, 0.7], "eat": [0.05, 0.2, 0.5, 0.9], "strike": [0.03, 0.1, 0.16, 0.28], "throw": [0.08, 0.2, 0.3, 0.6],
	"reload": [0.1, 0.5, 1.0, 1.4], "slide": [0.03, 0.14, 0.26, 0.42], "slideshot": [0.03, 0.1, 0.18, 0.3], "sprint": [0.25, 0.32, 0.39, 0.46], "armedrun": [0.25, 0.32, 0.39, 0.46], "clean": [0.04, 0.12, 0.2, 0.5], "barge": [0.04, 0.16, 0.34, 0.9], "tackle": [0.05, 0.16, 0.3, 0.8], "kick": [0.04, 0.085, 0.15, 0.3], "slidein": [0.03, 0.12, 0.26, 0.7], "door": [0.02, 0.1, 0.2, 0.4], "quickload": [0.5, 0.85, 1.0, 1.1], "dash": [0.03, 0.1, 0.16, 0.21], "plant": [0.1, 0.4, 1.0, 3.2], "prisoner": [0.0, 0.2, 0.5, 1.2], "fight": [0.1, 0.25, 0.3, 0.8], "foes": [0.05, 0.2, 0.4, 1.2], "tag": [0.1, 0.3, 0.6, 1.0],
	"shock": [0.3, 1.25, 1.4, 2.2], "smoke": [0.3, 1.4, 2.4, 5.0], "flash": [0.3, 1.24, 1.34, 2.4], "foam": [0.3, 1.3, 1.7, 3.0], "nail": [0.3, 1.25, 1.4, 2.6], "resin": [0.3, 1.3, 1.8, 3.0], "decoy": [0.3, 1.4, 2.4, 3.6], "stim": [0.05, 0.2, 0.4, 0.7],
	"salvage": [0.5, 1.5, 2.5, 4.2], "drill": [0.3, 0.6, 1.0, 1.5]}

var game: Node
var frame := 0
var out := "/tmp/act.png"
var what := "hostage"
var armour := "marine"
var zoom := 3.0
var strip: Array = []
var room
var t0 := 0.0
var next := 0

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	what = a[1]
	if a.size() > 2:
		armour = a[2]
	if a.size() > 3:
		zoom = float(a[3])
	root.size = Vector2i(1280, 800)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func board():
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.settings[g.devmode.KEY] = true
	g.settings[g.devmode.GOD] = true
	for sl in ["torso", "legs", "helmet"]:
		g.personal.look()[sl] = armour
	g.personal.look()["pack"] = ""
	g.personal.st().guns = [{"key": "rifle", "r": 0}, {"key": "pistol", "r": 0}]
	g.personal.st().gun = 0
	if what in ["salvage", "drill"]:
		for q in g.sites.all():
			if str(q.kind) == ("crash" if what == "salvage" else "ore"):
				g.S.current = g.sites.planet_of(q)
				g.sites.enter(str(q.key), 0, {})
				return
		print("no such site")
		return
	if what in ["cut", "prisoner"]:
		g.S.player = Vector2(1600, 0)
		var o: Dictionary = g.combat.spawn(int(g.S.current), "rust", "corvette", g.S.player + Vector2(40, 0))
		o.merge({"model": "vx_ship_leviathan", "trader": true, "call": "KX-1", "outlaw": true, "drugs": {"starsalt": 10}, "goods": {"parts": 12}, "disabled": true}, true)
		o.hp = 1.0
		g.boarding.board(o)
		return
	var gr = g.ground
	var m: Dictionary = gr.make_offer(false)
	m.type = str(KIND.get(what, "clear"))
	m.foe = "guard" if what in ["hack", "crate"] else "bandit"
	m.tier = 3
	m.seed = 4242
	m.wi = int(g.S.current)
	if what in ["kick", "slidein", "door", "tackle", "quickload", "slide", "sprint", "armedrun"]:
		m.theme = "facility"          # the lamps are on there
	gr.st().active = m
	gr.board()

## How many spots around p, out to r, you could stand on.
func _open(p: Vector2, r: float) -> float:
	var n := 0.0
	for i in range(48):
		if not room.blocked(p + Vector2.from_angle(i * TAU / 16.0) * r * (1.0 + i / 16) / 3.0, 8.0):
			n += 1.0
	return n

func start():
	var s = room
	var p: Vector2 = s.player.p
	for e in s.enemies:
		if what not in ["foes", "fight", "barge", "clean", "tackle", "kick", "slidein", "door"]:
			e.p = Vector2(-900, -900)
			e.state = "patrol"
	match what:
		"hostage":
			at(s.hostages[0].p)
		"crate":
			at(s.crates[0].p)
		"hack":
			at(s.sec.terms[0].p, 26.0)
		"relay":
			at(s.bunker.relay.p, 26.0)
		"breaker":
			at(s.power.breaker, 24.0)
		"cut":
			var d: Dictionary = s.breach.doors[s.breach.doors.size() - 1]
			s.player.p = d.p + Vector2(8, 34)
			s.SiteBreach.use(s, {"kind": "br_door", "door": d})
			return
		"salvage":
			at(s.salvage_pts[0].p)
		"drill":
			at(s.ore_nodes[0].p, 26.0)
		"heal":
			s.player.hp = 20.0
			s.medpen()
			return
		"eat":
			s.acts.healed(true)
			return
		"reload":
			s.player.ammo = 1
			s.reload()
			return
		"kick", "slidein", "door":
			var d: Dictionary = s.doorways.list[0]
			var most := -1.0
			for q in s.doorways.list:            # one across the screen with room around it shows best
				var free: float = _open(q.p, 90.0) + (25.0 if absf((q.n as Vector2).x) > 0.5 else 0.0)
				if free > most:
					most = free
					d = q
			var n: Vector2 = d.n
			var k := 0
			for e in s.enemies:
				e.p = Vector2(-900, -900)
				if str(e.role) in ["drone", "turret"] or k > 1:
					continue
				e.p = d.p + n * (16.0 + 34.0 * k) + n.orthogonal() * (4.0 - 14.0 * k)
				e.face = (-n).angle()
				e.hp = 500.0
				e.stagger = 0.2
				k += 1
			s.player.p = d.p - n * (26.0 if what != "slidein" else 34.0)
			s.cam = s.player.p
			s.aim = n
			s.player.face = n.angle()
			if what == "kick":
				s.doorways.kick()
			elif what == "slidein":
				s.rolls.begin(n)
			else:
				s.player.p = d.p - n * 12.0
			return
		"quickload":
			var most := -1.0
			for i in range(s.rooms.size()):
				var c: Vector2 = s.room_centre(i)
				if not s.blocked(c, 12.0) and _open(c, 90.0) > most:
					most = _open(c, 90.0)
					s.player.p = c
			s.cam = s.player.p
			s.player.ammo = 1
			s.reload()
			return
		"barge", "clean", "tackle":
			if what == "tackle":
				var most := -1.0
				for i in range(s.rooms.size()):
					var c: Vector2 = s.room_centre(i)
					if not s.blocked(c, 12.0) and _open(c + Vector2(50, 0), 90.0) > most:
						most = _open(c + Vector2(50, 0), 90.0)
						p = c
				s.player.p = p
				s.cam = p
			var k := 0
			for e in s.enemies:
				if str(e.role) in ["drone", "turret"] or k > 1 or what == "clean" and k > 0:
					continue
				e.p = p + (Vector2(44 + 16 * k, 12 * k - 4) if what != "clean" else Vector2(120, 0))
				e.face = PI
				e.stagger = 0.3 if what != "clean" else 9.0
				e.hp = 500.0
				k += 1
			s.rolls.begin(Vector2.RIGHT if what != "clean" else Vector2.LEFT)
			if what == "clean":
				s.g.settings[s.g.devmode.GOD] = false
				s.bullets.append({"p": p + Vector2(60, 6), "v": Vector2(-900, 0), "dmg": 10.0, "player": false, "life": 0.4, "col": Color(1.0, 0.6, 0.25), "shot": "tracer"})
			return
		"slide":
			s.roll()
			return
		"sprint":                    # and into a slide
			Input.action_press("sprint")
			Input.action_press("move_right")
			return
		"armedrun":
			if s.pair.key != "":
				s.pair.toggle()
				s.pair.wake = 1.0
			else:
				s.might.press()
			Input.action_press("sprint")
			Input.action_press("move_right")
			return
		"slideshot":                 # shooting back the way you came
			s.rolls.begin(Vector2.RIGHT)
			s.player.ammo = 9
			s.g.smoke = true          # or the mouse has the aim back
			s.shoot_at(p + Vector2(-90, 50))
			return
		"dash":
			s.pair.toggle()
			s.pair.wake = 1.0
			s.pair.open = 1.0
			s.pair._rush()
			return
		"throw":
			s.g.personal.st().grenades = 3
			s.grenade()
			return
		"shock", "smoke", "flash", "foam", "nail", "resin", "decoy":
			s.g.boosts.add(what, 2)
			s.g.personal.st()["nade"] = what
			for i in range(3):
				var e: Dictionary = s.enemies[i]
				e.p = p + Vector2(90 + 16 * i, -26 + 26 * i)
				e.state = "fight"
				e.cool = 9.0
			s.throw_nade(p, p + Vector2(75, 0), true, what)
			return
		"stim":
			s.g.boosts.add("rush", 1)
			s.g.boosts.add("cell", 1)
			s.player.shield = 0.0
			s.stim()
			s.shield_cell()
			return
		"revive":
			s.allies.append({"name": "Mara", "p": p + Vector2(20, 0), "hp": 0.0, "max_hp": 60.0, "face": 0.4, "walk": 0.0, "moving": false, "cool": 9.0, "to": p, "down": true, "slot": 0})
		"plant":
			at(s.objective.charges[0].p)
		"body":
			at(s.crates[0].p + Vector2(0, 60))
			p = s.player.p
			s.drops.append({"p": p + Vector2(18, 4), "items": [{"k": "cr", "n": 5}], "kind": "body", "name": "Body"})
		"tag":
			if not s.cargo.is_empty():
				at(s.cargo[0].p)
		"prisoner":
			var e: Dictionary = s.enemies[0]
			e.p = p + Vector2(26, 0)
			e.face = PI * 0.8
			e.boss = true
			s.captain = e
			s.surrender(e, false)
			s.acts.used({"kind": "captain"})
			return
		"strike", "fight", "foes":
			var k := 0
			for e in s.enemies:
				if str(e.role) in ["drone", "turret"]:
					continue
				e.p = p + (Vector2(30, 0) if what != "foes" else Vector2(34 - 80 * (k % 2), -26 + 26 * (k / 2)))
				e.hp = 5.0 if what != "fight" or k > 0 else 900.0
				e.stagger = 9.0
				k += 1
				if k >= (1 if what == "strike" else 5):
					break
			s.aim = Vector2.RIGHT
			if what == "strike":
				s.melee()
			return
	s.update_near()
	print(what, " near: ", s.near.kind if s.near != null else "nothing")
	s.interact()

func at(q: Vector2, d := 22.0):
	room.player.p = q + Vector2(-6, d)
	room.cam = room.player.p

func _process(_dt: float) -> bool:
	frame += 1
	# only the moments kept are drawn: software rendering is the slow part
	RenderingServer.render_loop_enabled = false
	if frame == 40:
		board()
	if frame < 260:
		return false
	if frame == 260:
		room = game.scenes.mode_node
		if room == null or not "acts" in room:
			print("no on-foot scene")
			OS.kill(OS.get_process_id())
			return true
		root.warp_mouse(Vector2(900, 380))
		start()
		t0 = room.t
	room.FootZoom.level = 1.6
	if what in ["fight", "foes"] and frame > 262:
		room.aim = Vector2.RIGHT
		room.player.stance = true
		if what == "fight" and frame < 290:
			room.player.ammo = 30
			room.fire()
		elif what == "foes" and frame == 264:
			for e in room.enemies:
				if e.hp <= 5.0 and str(e.role) != "turret":
					room.hurt_enemy(e, 99.0, room.player.p, true)
	if what == "quickload":
		room.hud.visible = true
		room.g.controls.device = "pad"       # over your head, not at a mouse nobody holds
	if what == "quickload" and next == 2 and room.loader.now():
		room.reload()
	var ts: Array = TIMES[what]
	if next < ts.size() and room.t - t0 >= float(ts[next]):
		RenderingServer.render_loop_enabled = true
		room.hud.visible = room.loot_ui != null or what == "quickload"
		RenderingServer.force_draw(false)
		var im := root.get_texture().get_image()
		var w := int(1280 / zoom)
		var h := int(800 / zoom)
		var c: Vector2 = room.world.position + (room.player.p - Vector2(0, 14)) * room.world.scale
		im = im.get_region(Rect2i(clampi(int(c.x) - w / 2, 0, 1280 - w), clampi(int(c.y) - h / 2, 0, 800 - h), w, h))
		im.resize(w * 2, h * 2, Image.INTERPOLATE_NEAREST)
		strip.append(im)
		next += 1
	if next >= ts.size():
		var w: int = strip[0].get_width()
		var h: int = strip[0].get_height()
		var sheet := Image.create(w * strip.size(), h, false, strip[0].get_format())
		for i in range(strip.size()):
			sheet.blit_rect(strip[i], Rect2i(0, 0, w, h), Vector2i(w * i, 0))
		sheet.save_png(out)
		OS.kill(OS.get_process_id())
		return true
	return false
