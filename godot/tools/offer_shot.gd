extends SceneTree
## Screenshots of the choices during a job (src/stations/site_offer.gd).
##   xvfb-run -a godot --path . --rendering-driver opengl3 -s tools/offer_shot.gd -- <out dir> <kind> [seed] [answer]
## kind: a key of dilemmas.gd TABLE (station jobs; "insurer" and "hush" show
## their card at a core job). answer: keep or take, for a second picture a
## moment after it is given (carrying someone, cuffs, the fuse).

var frame := 0
var g
var out := "/tmp"
var kind := "payoff"
var seed_n := 4242
var ans := ""
const JOB := {"payoff": "bounty", "yield": "clear", "hurt": "rescue", "poison": "core", "split": "vault", "client": "assassin", "prisoners": "raid", "friend": "escort", "ammo": "defend"}

func _init():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	if a.size() > 1:
		kind = a[1]
	if a.size() > 2:
		seed_n = int(a[2])
	if a.size() > 3:
		ans = a[3]
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	g = main if main.get("S") != null else main.get_child(0)

func snap(nm: String):
	root.get_texture().get_image().save_png("%s/offer_%s%s.png" % [out, kind, nm])

func _process(_dt: float) -> bool:
	frame += 1
	# only draw round the pictures: software rendering takes most of a second a frame
	RenderingServer.render_loop_enabled = frame < 3 or (frame > 316 and frame <= 330) or frame > 418
	var room = g.scenes.mode_node if g.get("scenes") != null else null
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.settings[g.devmode.KEY] = true
		g.settings[g.devmode.GOD] = true
		g.S.credits = 48200.0
		g.settings[g.ui.hub.SET_CARD] = true
		var gr = g.ground
		var ty: String = JOB.get(kind, "core")
		var m: Dictionary = gr.make_offer(not bool(gr.TYPES[ty].legal))
		m.erase("mtwist")
		m.erase("bonus")
		m.type = ty
		m.site = "Mire Depot"
		m.name = "%s: Mire Depot" % str(gr.TYPES[ty].name)
		m.foe = str(gr.TYPES[ty].foes[0])
		m.tier = 2
		m.seed = seed_n
		m.boss = "Mirela Voss"
		m.wi = int(g.S.current)
		m.dil = kind
		g.personal.st().guns = [{"key": "rifle", "r": 1}, {"key": "pistol", "r": 0}]
		g.personal.st().medpens = 2
		for sl in [["torso", "medium"], ["helmet", "combat"]]:
			g.personal.grant(sl[0], sl[1])
			g.personal.wear(sl[0], sl[1])
		g.loadout.restock(false)
		gr.st().active = m
		gr.board()
	if frame == 170 and room != null:
		var SO = room.SiteOffer
		var left: Array = room.enemies.filter(func(e): return not e.boss and str(e.role) != "drone" and str(e.role) != "turret")
		for e in room.enemies:
			if kind == "yield" and left.slice(0, 3).any(func(x): return is_same(x, e)):
				continue
			if not e.boss:
				e.dead = true
		var at: Vector2 = room.objective.p
		match kind:
			"payoff", "client":
				for e in room.enemies:
					if e.boss:
						room.hurt_enemy(e, 9999.0, e.p)
						at = e.p
			"yield":
				at = left[0].p
				for i in range(3):
					left[i].p = room.clear_spot(at + Vector2(-34.0 + 34.0 * i, 4.0 * (i % 2)))
					left[i].face = PI * 0.4
					SO._kneel(room, left[i])
				room.offer.gave = left.slice(0, 3)
			"hurt":
				room.crew.following = true
				at = room.crew.p
			"friend":
				room.objective.stage = "return"
				room.vip.p = room.clear_spot(at + Vector2(20, 26))
			"prisoners":
				for c in room.objective.charges:
					c.set = true
				at = room.offer.cell_p + Vector2(0, 40)
			"ammo":
				at = room.exit_p + Vector2(0, 40)
				room.objective.wave = int(room.objective.waves) - 1
		room.player.p = room.clear_spot(at + Vector2(-46, 40))
		room.player.face = -PI * 0.3
		room.cam = room.player.p
		if kind == "poison":
			room.objective.taken = true
		if room.offer.get("k", "") != "" and str(room.offer.stage) == "wait":
			room.offer.calm = true
	if frame > 175 and frame < 420 and room != null and room.get("offer") is Dictionary and str(room.offer.get("stage", "")) == "wait" and frame > 200 and not room.offer.has("shot"):
		room.offer.quiet = 9.0
	if frame == 330 and room != null:
		snap("")
		if ans == "":
			quit()
			return true
		room.SiteOffer.answer(room, ans == "take")
	if frame == 430 and room != null:
		if kind == "hurt" and ans == "keep":
			room.player.face = 0.3
		snap("_" + ans)
		quit()
		return true
	return false
