extends SceneTree
## Dev tool: adverts, posters, news screens and graffiti (src/art/adverts.gd)
## side by side, the way the on-foot camera shows them.
##   xvfb-run -a godot --path godot -s res://tools/advert_sheet.gd -- out.png [set] [zoom]
## set: goods, shops, paper, news or tags.

const Voxel := preload("res://src/art/voxel.gd")
const Adverts := preload("res://src/art/adverts.gd")
const Copy := preload("res://src/art/ad_copy.gd")
const SQUASH := 0.743

var out := "/tmp/adverts.png"
var frame := 0

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var what := a[1] if a.size() > 1 else "goods"
	var zoom := float(a[2]) if a.size() > 2 else 2.4
	root.size = Vector2i(1600, 900)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color(0.2, 0.19, 0.24)
	bg.size = Vector2(1600, 900)
	root.add_child(bg)
	var items := sets(what)
	var world := Node2D.new()
	world.scale = Vector2(zoom, zoom * SQUASH)
	root.add_child(world)
	var layer := Voxel.new(null)
	layer.view_tan = tan(acos(SQUASH))
	layer.show_behind_parent = false
	layer.material.set_shader_parameter("amb_col", Color(0.34, 0.32, 0.38))
	layer.draw_fn = func(v):
		var x := 14.0
		var y := 0.0
		var row := 0.0
		for it in items:
			var f: Dictionary = Adverts.blank(it[0]).man
			var w := float(f.w) * 0.75
			var h: float = float(f.depth) * 0.75 * layer.view_tan + float(f.h) * 0.375
			if x + w > 1420.0 / zoom:
				x = 14.0
				y += row + 14.0
				row = 0.0
			row = maxf(row, h)
			v.put(it[1], Vector2(x + w * 0.5, y + h - float(f.h) * 0.375 + 8.0), 0.0)
			x += w + 8.0
	world.add_child(layer)

func ship(k: String, nm: String, mk: String, pr: String) -> Dictionary:
	return {"t": "ship", "key": k, "name": nm, "maker": mk, "line": Copy.SHIPS.get(k, Copy.MAKER_LINES[mk][0]), "price": pr, "where": "SHIP SHOWROOM"}

func food(k: String, nm: String, z: String, pr: String) -> Dictionary:
	return {"t": "food", "key": k, "name": nm, "zone": z, "line": Copy.FOODS.get(k, Copy.FOOD_LINES[z][0]), "price": pr}

func shop(z: String, nm: String, d: Vector2, far: String) -> Dictionary:
	return {"t": "shop", "zone": z, "name": nm, "pic": "shop:" + nm.to_lower().replace(" & ", " ").replace("-", " ").replace(" ", "_"), "line": Copy.SHOPS[z][1][0], "dir": d, "far": far}

func sets(what: String) -> Array:
	var gun := {"t": "gun", "key": "cerberus", "name": "Cerberus", "maker": "WarTech", "house": "wartech", "line": "BIG. SLOW. FINAL.", "price": "9,800"}
	var l: Array = []
	match what:
		"goods":
			l = [["board", ship("nomad", "Nomad", "Helix", "48,000")], ["board", ship("dreadminer", "Dreadminer", "Optimus", "410,000")], ["board", food("noodles", "Belt noodles", "noodles", "25")], ["board", gun],
				["pillar", ship("strix", "Strix", "Umbra", "96,000")], ["pillar", food("burger", "Mass-driver burger", "grill", "45")], ["pillar", gun], ["banner", food("fizz", "Ion fizz", "bar", "18")], ["wall", ship("kestrel", "Kestrel", "WarTech", "22,000")], ["wall", food("hotpot", "Miner's hotpot", "noodles", "55")]]
		"shops":
			l = [["board", shop("cafe", "LONG HAUL ROASTERS", Vector2(1, 0), "140 M")], ["board", shop("paint", "CHROMA WORKS", Vector2(0, 1), "SHOWROOM, BY TRAIN")], ["board", shop("armour", "IRONHIDE", Vector2(-1, -1), "60 M")],
				["pillar", shop("bots", "BOLT & BEEP", Vector2(1, 1), "40 M")], ["pillar", shop("barber", "FADE & FLUX", Vector2(0, -1), "40 M")], ["wall", shop("grill", "GRAV-GRILL", Vector2(-1, 0), "35 M")], ["wall", shop("decor", "GREEN THUMB", Vector2(1, 0), "80 M")], ["banner", shop("bar", "THE SLAG PIT", Vector2(0, 1), "20 M")]]
		"paper":
			for k in ["concord", "clans", "swarm"]:
				for q in Copy.CAMPAIGNS[k]:
					l.append(["easel" if l.size() % 3 == 0 else "poster" if l.size() % 3 == 1 else "pillar", {"t": "vote", "who": q.who, "name": str(q.who), "line": q.line, "foot": q.foot, "col": q.col}])
			l.append(["wall", {"t": "vote", "who": "abara", "name": "Nell Abara", "line": "COLONIES FIRST", "foot": "ABARA FOR CHANCELLOR", "col": ["orange", "maroon", "white", "yellow"]}])
			l.append(["wall", {"t": "notice", "line": Copy.NOTICES.concord[0][0], "foot": Copy.NOTICES.concord[0][1], "col": Copy.NOTICES.concord[0][2]}])
			l.append(["poster", {"t": "wanted", "pic": "face:roake", "name": "Roake", "pay": "12,000"}])
			l.append(["easel", {"t": "wanted", "pic": "face:brack", "name": "Brack", "pay": "9,500"}])
		"news":
			l = [["news", {"t": "news", "outlet": "CONCORD NEWSNET", "tag": "SIEGE", "text": "The Vharr lay siege to Crossroads: 14 ships under Brood-Marshal Sketh", "face": "sketh", "kind": "siege"}],
				["news", {"t": "news", "outlet": "BANNER WIRE", "tag": "MARKETS", "text": "Anvil runs short of refined metals: convoys raided on the lanes", "face": "", "kind": "economy"}],
				["tv", {"t": "news", "outlet": "FREE LANES BULLETIN", "tag": "SPORT", "text": Copy.FILLER[0][1], "face": "", "kind": "filler"}],
				["tv", {"t": "news", "outlet": "CONCORD NEWSNET", "tag": "YOUR DOING", "text": "A freelancer broke the blockade at Kepler", "face": "", "kind": "you"}]]
		_:
			for k in Adverts.pics().at:
				if str(k).begins_with("tag:"):
					l.append(["tag", {"t": "tag", "pic": k}])
	return l.map(func(q): return [q[0], Adverts.slot(q[0], [q[1]])])

func _process(_dt: float) -> bool:
	frame += 1
	for c in root.get_children():
		if c is Node2D:
			c.get_child(0).queue_redraw()
	if frame < 40:
		return false
	root.get_texture().get_image().save_png(out)
	return true
