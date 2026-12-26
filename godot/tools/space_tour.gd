extends SceneTree
## Dev tool: stations, bases and planets as flown past in space, several
## views in one run. Run under xvfb-run.
##   godot --path godot -s res://tools/space_tour.gd -- out_dir [names] [hud]
## names: comma list from SPOTS (default all), or tower:<system key> for any
## station's tower close by.

## name -> [system key ("" = home, "#<n>" = system n), anchor ("exchange", "dock<i>", "base", "den", "planet", a mothership's or war base's id), offset, zoom]
const SPOTS := {
	"station_wide": ["concord_prime", "exchange", Vector2.ZERO, 0.34],
	"station_core": ["concord_prime", "exchange", Vector2(0, 40), 0.9],
	"station_gate": ["concord_prime", "exchange", Vector2(420, -480), 1.1],
	"station_gate_xl": ["concord_prime", "exchange", Vector2(760, 330), 1.0],
	"station_ring": ["concord_prime", "exchange", Vector2(-300, 200), 0.9],
	"station_docks": ["concord_prime", "dock0", Vector2(-120, 0), 0.75],
	"station_hall": ["concord_prime", "dock1", Vector2.ZERO, 1.1],
	"station_pads": ["concord_prime", "dock2", Vector2.ZERO, 1.1],
	"station_arm": ["concord_prime", "dock3", Vector2.ZERO, 0.9],
	"clan_core": ["clan_hold", "exchange", Vector2(0, 40), 0.9],
	"clan_gate_xl": ["clan_hold", "exchange", Vector2(760, 330), 1.0],
	"clan_wide": ["clan_hold", "exchange", Vector2.ZERO, 0.34],
	"vharr_core": ["vharr_hive", "exchange", Vector2(0, 40), 0.9],
	"vharr_wide": ["vharr_hive", "exchange", Vector2.ZERO, 0.34],
	"free_wide": ["free_port", "exchange", Vector2.ZERO, 0.34],
	"home_wide": ["", "exchange", Vector2.ZERO, 0.34],
	"ember_wide": ["ember_cut", "exchange", Vector2.ZERO, 0.34],
	"home_core": ["", "exchange", Vector2(0, 40), 0.9],
	"free_core": ["free_port", "exchange", Vector2(0, 40), 0.9],
	"base": ["", "base", Vector2(0, 0), 1.1],
	"base_wide": ["", "base", Vector2(0, -250), 0.45],
	"base_landing": ["", "base", Vector2(0, -110), 1.6],
	"base_mid": ["", "mid", Vector2(-60, -20), 0.85],
	"base_grown": ["", "grown", Vector2(-100, -100), 0.62],
	"base_plants": ["", "grown", Vector2(-420, 150), 1.1],
	"frost": ["#2", "grown", Vector2(0, -150), 0.62],
	"forge": ["#1", "grown", Vector2(0, -150), 0.62],
	"rock": ["#20", "grown", Vector2(0, -150), 0.62],
	"frost_new": ["#2", "base", Vector2.ZERO, 1.1],
	"forge_new": ["#1", "base", Vector2.ZERO, 1.1],
	"rock_new": ["#20", "base", Vector2.ZERO, 1.1],
	"mother_concord": ["", "ship:concord", Vector2.ZERO, 0.4],
	"mother_vharr": ["", "ship:vharr", Vector2.ZERO, 0.4],
	"mother_rust": ["", "ship:rust", Vector2.ZERO, 0.4],
	"mother_dock": ["", "ship:concord", Vector2(1900, 0), 0.62],
	"warbase_concord": ["", "base:concord", Vector2.ZERO, 0.4],
	"warbase_vharr": ["", "base:vharr", Vector2.ZERO, 0.4],
	"warbase_rust": ["", "base:rust", Vector2.ZERO, 0.4],
	"den": ["", "den", Vector2.ZERO, 0.9],
	"kitchens": ["", "kitchens", Vector2(0, -60), 0.42],
	"kitchens_slip": ["", "kitchens", Vector2(900, 312), 0.7],
	"kitchens_vats": ["", "kitchens", Vector2(-150, -120), 1.0],
	"split": ["", "split", Vector2(0, 0), 0.42],
	"split_slip": ["", "split", Vector2(300, 100), 0.75],
	"split_mouth": ["", "split", Vector2(1100, 160), 0.7],
	"liner": ["", "liner", Vector2(0, 0), 0.42],
	"liner_slip": ["", "liner", Vector2(330, 200), 0.75],
	"liner_pit": ["", "liner", Vector2(-60, -60), 1.0],
	"works": ["", "works", Vector2(0, 0), 0.75],               # the old freight line, shut ("+": open again)
	"works_open": ["", "works+", Vector2(0, 0), 0.75],
	"works_mouth": ["", "works+", Vector2(760, 126), 0.8],
	"trade": ["", "trade", Vector2(0, 0), 0.75],
	"trade_open": ["", "trade+", Vector2(0, 0), 0.75],
	"gate": ["", "gate", Vector2(180, 18), 0.75],
	"gate_open": ["", "gate+", Vector2(180, 18), 0.75],
	"gate_mouth": ["", "gate+", Vector2(560, 18), 0.8],
	"trade_mouth": ["", "trade+", Vector2(660, 126), 0.8],
	"casino": ["#1", "casino", Vector2(0, -70), 0.5],            # the Perihelion
	"casino_quay": ["#1", "casino", Vector2(330, 420), 1.0],
	"run": ["", "run", Vector2(0, 170), 0.9],                    # the freight line's full run: at the edge, and coming in
	"run_home": ["", "run+", Vector2(-260, 170), 0.75],
	"job_lift": ["", "job:lift", Vector2(96, 70), 1.3],          # Splitrock's jobs (careers/side_jobs.gd)
	"job_tow": ["", "job:lift+", Vector2(-160, 170), 1.3],
	"job_prize": ["", "job:prize", Vector2(-60, 260), 0.9],
	"planet": ["", "planet", Vector2.ZERO, 0.4],
}

var game: Node
var out_dir := "/tmp"
var names: Array = []
var i := -1
var frame := 0
var wait := 0
var hud := false
var job := {}
var job_of := ""

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() >= 1: out_dir = a[0]
	names = Array(a[1].split(",")) if a.size() >= 2 and a[1] != "" else SPOTS.keys()
	hud = a.size() >= 3 and a[2] == "hud"
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func place(spot: Array) -> bool:
	var g = game
	var si: int = g.db.system_of(0)
	if str(spot[0]).begins_with("#"):
		si = int(str(spot[0]).substr(1))
	elif str(spot[0]) != "":
		si = g.db.system_by_key(str(spot[0]))
	var wi: int = g.universe.station_planet(si) if str(spot[0]) != "" else 0
	var what := str(spot[1])
	if what == "den":
		wi = int(g.universe.outlaw_wi())
		si = g.db.system_of(wi)
	var big: Dictionary = g.mothers.by_id(what)
	if not big.is_empty():
		si = int(big.si)
		wi = int(big.wi)
	if g.dens.DENS.has(what):
		si = g.dens.si_of(what)
		wi = int(g.universe.station_planet(si))
	if g.yards.PLACES.has(what.trim_suffix("+")):      # "works" shut, "works+" open again
		var id := what.trim_suffix("+")
		g.story.st().flags.erase(g.line.STATIONS[id].flags[0])
		if what.ends_with("+"):
			g.story.st().flags[g.line.STATIONS[id].flags[0]] = true
		si = g.line.si_of(id)
		wi = g.yards.wi_of(id)
	if int(g.S.current) != wi:
		g.explore.chart(si)
		g.travel(wi)
	if what in ["grown", "mid", "base"]:
		g.base.st().wi = wi
		var w: Dictionary = g.S.worlds[wi]
		if what == "mid" and not g.home.has_module("range"):
			for k in ["range", "hydro", "paint", "storage", "trophy"]:
				g.S.credits = 1.0e6
				g.home.buy(k)
			for k in range(g.db.data.HULLS.size()):          # a medium ship beside the first
				if str(g.db.hull(k).cls) == "M" and g.S.hull_owned.size() < 2:
					g.S.hull_owned.append(k)
		if what == "grown" and w.structures.is_empty():
			g.home.dev_full()                                # every room, five ships
			for k in ["power", "terminal", "factory", "lab", "dronefab", "tradeport", "power", "shipyard"]:
				var b: Dictionary = g.db.struct_by_key[k]
				w.structures.append({"key": k, "p": g.industry.place(w, b, wi), "recipe": "auto", "prog": 0.0, "busy": "", "status": "working", "built": 0.0})
	var p := Vector2.ZERO
	if what.begins_with("job:"):
		if job_of != what:                 # set up once, then only watched
			job_of = what
			job = g.dens.job("split", what.substr(4).trim_suffix("+"))
			g.S.contracts.active = [job]
			g.explore.chart(g.db.system_of(int(job.planet)))
			g.travel(int(job.planet))
			g.S.player = job.site
			g.sjobs.step(job, int(job.planet), job.site, 0.01)
			if what.ends_with("+"):
				for s in job.spots:
					s.st = "done"
				g.sjobs._hot(job, int(job.planet), job.spots.back(), "piracy")
				g.law_card.clear()
				for s in g.sjobs.ships(job):
					s.p += (s.p - job.site).normalized() * 3000.0
				wait = 44                      # the tug takes its time
		p = job.site
	elif what.begins_with("run"):
		if job_of != "run":
			job_of = "run"
			for i in range(g.db.data.HULLS.size()):
				if str(g.db.hull(i).key) in ["mule", "packhorse", "leviathan", "clydesdale"] and not g.S.hull_owned.has(i):
					g.S.hull_owned.append(i)
			job = g.story.make("line_run", 1, g.story.step_at("line_run", 1), -1)
			g.S.contracts.active = [job]
			g.S.player = job.site
			g.travel(int(job.planet))
			g.jobs.spawn_convoy(job)
			job.wave = int(job.waves)
			for s in g.jobs.convoy(job):
				s.a = ((g.jobs.CONVOY_START as Vector2) - job.site).angle()
		if what.ends_with("+"):
			var way: Vector2 = ((job.site as Vector2) - g.jobs.CONVOY_START).normalized()
			var off: Vector2 = g.jobs.CONVOY_START + way * 1150.0 - g.jobs.convoy_centre(g.jobs.convoy(job))
			for s in g.jobs.convoy(job):
				s.p += off
		p = g.jobs.convoy_centre(g.jobs.convoy(job))
	elif what in ["exchange", "tower"] or what.begins_with("dock"):
		var sp: Array = g.exchange.spots(wi)
		if sp.is_empty():
			print("no exchange at ", spot[0])
			return false
		p = sp[0]
		if what == "tower":
			var t: Array = g.exchange.Shapes.SHAPES[g.exchange.shape(wi)].tower
			p += Vector2(t[0], t[1])
		elif what != "exchange":
			p = g.exchange.dock_port(sp[0], int(what.substr(4))).piece
	elif not big.is_empty():
		p = g.mothers.pos(wi, str(big.kind)) + Vector2(0, -60)
	elif g.yards.PLACES.has(what.trim_suffix("+")):
		p = g.yards.pos(what.trim_suffix("+"))
	elif what == "casino":
		p = g.casino.space.pos()
	elif g.dens.DENS.has(what):
		p = g.dens.pos(what)
	elif what == "den":
		p = g.exchange.den_centre(wi)
	elif what == "planet":
		p = g.planet_view.ring_c
	g.S.player = p + spot[2]
	g.zoom = float(spot[3])
	g.zoom_target = g.zoom
	return true

func spot_of(nm: String) -> Array:
	return [nm.substr(6), "tower", Vector2(0, -60), 1.5] if nm.begins_with("tower:") else SPOTS.get(nm, [])

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 5:
		g.settings["ui_v192_card"] = true         # the one-time controls card
	if frame < 40:
		return false
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.ui.visible = hud
		g.S = g.new_state(true)
		g.rebuild_all()
		g.S.credits = 42000.0
	if wait <= 0:
		i += 1
		if i >= names.size():
			OS.kill(OS.get_process_id())
			return true
		var was := int(g.S.current)
		wait = 24
		if not place(spot_of(names[i])):
			wait = 0
			return false
		if (int(g.S.current) != was or i == 0) and wait <= 45:
			wait = 45                             # the planet bakes over some 20 frames
	for n in root.find_children("*", "", true, false):
		if n.get_script() != null and str(n.get_script().resource_path).ends_with("reward_layer.gd"):
			n.visible = false
	g.exchange.zoom_before = 1.0                  # hold our own zoom by a station
	place(spot_of(names[i]))
	g.camera.position = g.S.player
	if not job.is_empty():
		g.law_card.clear()                        # the police card would hide it
	wait -= 1
	if wait == 0:
		root.get_texture().get_image().save_png(out_dir + "/" + str(names[i]) + ".png")
		print("saved ", names[i], " fps ", Engine.get_frames_per_second())
	return false
