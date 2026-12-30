extends "res://tools/trophy_pose.gd"
## Dev tool: like trophy_pose.gd, for the bosses built like people (onfoot/duels/*.gd):
## stands each in a pose of its fight, with what it carries and its cloth hanging.
##   godot --headless --path godot -s res://tools/outlaw_pose.gd -- out_dir [name,name...]

const Tin := preload("res://src/onfoot/duels/tinman_body.gd")
const Body := preload("res://src/onfoot/duels/body.gd")
## Who, in which pose, which way they face (degrees, 90: at you).
const WHO := {"king": ["rest", 74.0], "ivy": ["rest", 65.0], "dax": ["rest", 65.0], "keeper": ["rest", 70.0], "vale": ["rest", 70.0], "greenwing": ["rest", 65.0],
	"marshal": ["rest", 68.0], "malo": ["rest", 70.0], "thorn": ["rest", 60.0], "vesna": ["rest", 68.0], "warden": ["rest", 66.0], "doukas": ["rest", 62.0], "holt": ["rest", 72.0], "kell": ["rest", 75.0]}

class Hand extends Notes:
	func put_limb(nm: String, at: Vector3, b: Basis, pivot: Vector3, k := 1.0, f := 0.0, o = null, low := -INF, upto := INF, x = 0, bent = [], _pat = [], _gold = 0.0):
		super(nm, at, b, pivot, k, f, o, low, upto, x, bent)

class Duel:
	var s
	var g = null
	var e := {}
	var rng := RandomNumberGenerator.new()
	var at := Vector2.ZERO
	var box := Rect2(-300, -300, 600, 600)
	var yaw := 0.0
	var phase := 0
	var ph := "fight"
	var mv := ""
	var mt := 0.0
	var pt := 5.0
	var falls := 0
	var glance := false
	var opened := {}
	func aim_of(_a = null, _b = null, _c = null):
		return {}
	func to_you() -> Vector2:
		return Vector2(0, 100)
	func glows() -> Dictionary:
		return {}

class Room:
	var t := 1.0
	var T := 24.0
	var solids: Array = []
	var shake := 0.0
	var player := {"p": Vector2(0, 100)}
	func visible_at(_p, _r = 0.0) -> bool:
		return true

func _initialize():
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[0])
	var who := a[1].split(",") if a.size() > 1 else PackedStringArray(WHO.keys() + ["tinman"])
	if "tinman" in who:                                    # his body is his own
		var v := Hand.new()
		var yaw := deg_to_rad(66.0)
		var q: Dictionary = Tin.mix({"lean": 0.10, "turn": 0.10, "open": 0.8}, {}, 0.0)
		var o: Dictionary = Tin.rig(Vector3.ZERO, yaw, q, Tin.home(Vector2.ZERO, yaw, q, 0.0))
		o.merge({"order": 0.0, "ground": -INF, "toes": [yaw - 0.18, yaw + 0.18]})
		Tin.draw(v, o)
		save(a[0], "tinman", v)
		who.remove_at(who.find("tinman"))
	for k in who:
		var v := Hand.new()
		var d := Duel.new()
		d.s = Room.new()
		d.yaw = deg_to_rad(WHO[k][1])
		var f = load("res://src/onfoot/duels/%s.gd" % k).new(d)
		var q: Dictionary = Body.mix(f.book.POSES[WHO[k][0]], {}, 0.0)
		f.q = q
		f.o = Body.rig(f.spec, Vector3.ZERO, d.yaw, q, Body.home(Vector2.ZERO, d.yaw, q))
		for i in range(90):
			f._cloth(0.033)
		f.o.merge({"order": 0.0, "ground": -INF, "toes": [d.yaw - 0.18, d.yaw + 0.18], "torso": f.torso(), "head": f.head(), "sleeves": f.sleeves(), "gold": {}}, true)
		Body.draw(v, f.spec, f.o, f.parts() + f._cloth_parts())
		save(a[0], k, v)
	quit()

func save(dir: String, k: String, v):
	var out := FileAccess.open(dir.path_join(k + ".json"), FileAccess.WRITE)
	out.store_string(JSON.stringify({"parts": v.parts}))
	print(k, " ", v.parts.size(), " parts")
