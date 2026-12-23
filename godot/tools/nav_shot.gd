extends "res://tools/space_tour.gd"
## Dev tool: the planet and its landing sites as you fly to them. Run under
## xvfb-run.  godot --path godot -s res://tools/nav_shot.gd -- out_dir [views]
## views: comma list of name:along:zoom[:system] (a name starting with "map" opens the Landing map), zoom auto = the game's own approach camera, where along runs from the
## station (0) to the body's landing zone (1).

var views: Array = []

func _initialize():
	super()
	hud = true
	var a := OS.get_cmdline_user_args()
	views = Array((a[1] if a.size() >= 2 and a[1] != "" else "far:0.2:0.85,near:0.75:0.85,on:1:0.85,past:1.3:0.85,out:0.4:0.2,orbit:0:0.05").split(","))
	names = views.map(func(v): return str(v).split(":")[0])
	for v in views:
		SPOT[str(v).split(":")[0]] = str(v).split(":")

static var SPOT := {}

func place(_spot: Array) -> bool:
	var v = SPOT[names[i]]
	var g = game
	g.planet_view.places.budget = 1000000          # no waiting for the city to be painted
	if v.size() > 3:
		var si: int = g.db.system_by_key(str(v[3]))
		var wi: int = g.universe.station_planet(si)
		if int(g.S.current) != wi:
			g.explore.chart(si)
			g.travel(wi)
	var key: String = g.landing.st().target if g.landing.st().target != "" else "greenfall"
	if g.landing.body_wi(str(g.landing.site(key).get("body", ""))) != int(g.S.current):
		for b in g.landing.bodies(int(g.S.current)):
			if b.kind != "moon":
				key = str(g.landing.default_site(b.key))      # this system's own port
	g.landing.st().target = key
	g.S.player = Vector2.ZERO.lerp(g.landing.site_pos(key), float(v[1]))
	g.S.fuel = 60.0
	if float(v[1]) < 0.99:
		g.waypoint = g.landing.site_pos(key)
		g.ship.autopilot = true
	else:
		g.waypoint = null
	if v[2] != "auto":
		g.zoom = float(v[2])
		g.zoom_target = g.zoom
		g.landing.beacons.cam_was = 1.0
		g.landing.beacons.cam_set = -5.0
	elif wait > 30:
		g.zoom = 0.4
		g.zoom_target = 0.85
		g.landing.beacons.cam_was = -1.0
	if str(names[i]).begins_with("map") and wait == 8:
		g.ui.open("landing")
	return true
