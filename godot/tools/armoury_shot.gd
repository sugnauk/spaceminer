extends SceneTree
## Dev tool: screenshot the armoury (stations/armoury_wall.gd) with its gun
## walls and suit pods filled.
##   godot --path godot -s res://tools/armoury_shot.gd -- out.png [where] [hull] [x y] [zoom]
## where: base (your base's hall of armour) or ship (your ship's deck in its
## hangar bay); hull: a hull key for ship ("" = the Nomad); x y: where you
## stand, in room tiles for base or deck tiles for ship ("-" = a default);
## zoom: the on-foot zoom level, 0.65 to 1.6 ("-" = 1).
## Then, for the base: how many plain guns, named guns, plain suits and boss
## suits you keep there, and gun walls and pods fitted, such as 5,3,2,2,2,2.
## Then the giant beasts' heads on the wall, such as worm.
## Run under xvfb-run for a real renderer.

const FootZoom := preload("res://src/onfoot/foot_zoom.gd")
const GUNS := ["rifle", "dmr", "shotgun", "lmg", "smg", "energy", "scatterhawk", "launcher", "arc9", "leech", "caromel",
	"revolver", "machpistol", "pistol", "rifle", "dmr"]
const SUITS := ["marine", "vector", "aegis", "talon", "shade", "colossus", "courier", "bastion", "kestrel"]

var game: Node
var frame := 0
var out := "/tmp/armoury.png"
var where := "base"
var hull := "nomad"
var xy := Vector2(-1, -1)
var zoom := -1.0
var node
var keep: Array = []

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1: out = args[0]
	if args.size() >= 2: where = args[1]
	if args.size() >= 3 and args[2] != "-" and args[2] != "": hull = args[2]
	if args.size() >= 5 and args[3] != "-": xy = Vector2(float(args[3]), float(args[4]))
	if args.size() >= 6 and args[5] != "-": zoom = float(args[5])
	if args.size() >= 7: keep = Array(args[6].split(",")).map(func(s): return int(s))
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func kit(g):
	var ps: Dictionary = g.personal.st()
	if not keep.is_empty():
		var BT: Dictionary = g.bosses.TABLE
		var plain: Array = SUITS.filter(func(k): return not g.bosses.earned(k) and k != "marine")
		for sl in ["helmet", "torso", "legs"]:
			ps.owned[sl] = ["marine"] + plain.slice(0, keep[2]) + BT.values().map(func(b): return b.set).slice(0, keep[3])
			g.personal.wear(sl, "marine")
		ps.guns = [{"key": "rifle", "r": 1}, {"key": "pistol", "r": 0}]
		return
	for sl in ["helmet", "torso", "legs"]:
		var own: Array = ps.owned.get(sl, [])
		for k in SUITS:
			if not own.has(k):
				own.append(k)
		ps.owned[sl] = own
	for sl in ["helmet", "torso", "legs"]:
		g.personal.wear(sl, "marine")
	ps.guns = [{"key": "rifle", "r": 1}, {"key": "pistol", "r": 0}]

func _process(_dt: float) -> bool:
	frame += 1
	RenderingServer.render_loop_enabled = frame < 3 or frame > 150      # only what is shot is drawn
	var g = game
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		kit(g)
		if where == "ship":
			for i in range(g.db.data.HULLS.size()):
				if str(g.db.hull(i).key) == hull:
					g.S.hull_owned.append(i)
					g.S.hull_id = i
			for k in GUNS.slice(0, g.gear.capacity().guns):
				g.gear.rack().append({"key": k, "r": 1})
			g.exchange._swap(g.exchange.HANGAR, {"wi": int(g.S.current), "bay": 1, "label": "DEV HANGAR", "sub": ""})
			node = g.exchange.node
			var lay = node.ship
			var at: Vector2 = Vector2.ZERO
			for e in lay.storage:
				if str(e.kind) == "wall":
					at = e.use
					break
			node.player.seated = false
			node.player.p = (lay.o + xy * node.T) if xy.x >= 0.0 else at + Vector2(0, 12)
		else:
			var list: Array = GUNS
			if not keep.is_empty():
				var named: Array = g.bosses.TABLE.values().map(func(b): return b.gun)
				list = GUNS.filter(func(k): return not named.has(k)).slice(0, keep[0]) + named.slice(0, keep[1])
				g.home.st().arm = {"wall": keep[4], "pod": keep[5]}
			for k in list:
				g.home.guns().append({"key": k, "r": 1})
			if OS.get_cmdline_user_args().size() >= 8:
				for k in OS.get_cmdline_user_args()[7].split(","):
					g.giants.st().heads.append({"kind": k, "name": "Old Tremor", "t": 1798000000.0, "tier": 4, "wi": 0})
			var wi: int = g.base.base_wi()
			g.travel(wi)
			g.exchange._swap(g.exchange.BASE, {"wi": wi, "home": true, "bay": 1, "label": "HOME BASE", "sub": ""})
	if frame == 70 and where != "ship":
		node = g.exchange.node
		var r: Dictionary = node.first_room("armoury")
		node.player.p = node.at(r, xy.x if xy.x >= 0.0 else 11.0, xy.y if xy.x >= 0.0 else 7.0)
	if frame >= 70 and node != null:
		if zoom > 0.0:
			FootZoom.level = zoom
			FootZoom.shown = zoom
		node.cam = node.player.p
	if frame == 160:
		print("near ", node.near)
		root.get_texture().get_image().save_png(out)
		quit()
	return false
