extends "res://src/art/voxel.gd"
## A voxel layer that draws nothing: what is put on it is listed, with its place
## in space, for a camera that isn't overhead (art/place_view.gd). Everything
## that draws itself on the space layer draws on this just the same.

var names: Array = []            # which model each of `queue` is
var _now := ""

func _init(game = null):
	super(game)
	view_tan = 0.0               # nothing is pushed up the picture: heights stay heights

func begin():
	queue.clear()
	names.clear()
	lights.clear()
	halos.clear()

func put(name: String, pos: Vector2, angle: float, scale := 1.0, tint := Color(0, 0, 0, 1), lift := 0.0, order = null):
	var was := _now
	_now = name
	super(name, pos, angle, scale, tint, lift, order)
	_now = was

func put_tex(t: Texture2D, pos: Vector2, angle: float, scale := 1.0, tint := Color(0, 0, 0, 1), zmax := 32.0, lift := 0.0, order = null, map_w := -1.0, disc = null):
	var n := queue.size()
	super(t, pos, angle, scale, tint, zmax, lift, order, map_w, disc)
	if queue.size() > n:
		names.append(_now)

func shadow(_name: String, _pos: Vector2, _angle: float, _scale: float, _order: float, _lift := 0.0, _drop := 0.0, _between := false):
	pass

func put_limb(_name: String, _at: Vector3, _way: Basis, _pivot := Vector3.ZERO, _scale := 1.0, _flash := 0.0, _order = null, _ground := -INF, _upto := INF, _livery := 0.0, _bent := [], _on := [], _gold := 0.0):
	pass

func put_cloth(_name: String, _pos: Vector2, _angle: float, _scale: float, _tint: Color, _lift: float, _order: float, _slot: int, _box: Rect2):
	pass

func put_picture(_t: Texture2D, _rect: Rect2, _src: Rect2, _order: float, _front := false, _turn := 0.0, _bend: Variant = null):
	pass

func put_ground(_t: Texture2D, _pos: Vector2, _angle: float, _tint: Color, _zmax: float, _scale := 1.0, _map_w := -1.0):
	pass

func add_light(pos: Vector2, height: float, radius: float, col: Color, intensity := 1.0):
	if lights.size() < 96:
		lights.append([pos, height + up, radius, col, intensity])

func _draw():
	pass
