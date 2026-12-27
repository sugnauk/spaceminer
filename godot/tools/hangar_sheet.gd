extends SceneTree
## Dev tool: models side by side on a plain floor, a row for each group, drawn
## as the game draws them. For the hangar kits (vx_hg_*, vx_bd_*), but any will do.
##   xvfb-run -a godot --path godot -s res://tools/hangar_sheet.gd -- out.png ZOOM NAME[,NAME...] [NAME...]
## A name is a model without its vx_; name:LIFT raises it, name:door is that
## style's whole space door, shut (hg_white_:door), name:roof the roof door N tenths open (3:roof).

const Voxel := preload("res://src/art/voxel.gd")
const Door := preload("res://src/stations/bay_door.gd")
const SQ := 0.72
const GAP := 16.0
var out := ""
var frame := 0
var want := Vector2i.ZERO
var puts: Array = []

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var zoom := float(a[1])
	var layer := Voxel.new(null)
	layer.view_tan = tan(acos(SQ))
	var y := 0.0
	var wide := 0.0
	for r in range(2, a.size()):
		var x := GAP
		var row: Array = []
		var up := 0.0
		var down := 0.0
		for n: String in a[r].split(","):
			var kind := n.get_slice(":", 1) if n.contains(":") else ""
			var nm := "vx_" + n.get_slice(":", 0)
			var probe: String = nm + "frame" if kind == "door" else "vx_bd_roof_" + ("rim" if layer.sprite("vx_bd_roof_rim") != null else "0") if kind == "roof" else nm
			if layer.sprite(probe) == null:
				push_error("no model " + probe)
				continue
			var s = layer.sprite(probe)
			var sz: Vector2 = layer.size_of(probe) * 1.5
			var tall: float = 135.0 if kind == "door" else float(s.depth) * float(s.get("fine", 1.0)) * 1.5
			for c in s.get("cuts", []):          # one that comes in parts is as high as its highest
				var q = layer.sprite(str(c[0]))
				tall = maxf(tall, float(c[3]) + float(q.depth) * float(q.get("fine", 1.0)) * 1.5)
			up = maxf(up, sz.y * 0.5 + tall * layer.view_tan)
			down = maxf(down, sz.y * 0.5)
			row.append([nm, n.get_slice(":", 0), kind, x + sz.x * 0.5])
			x += sz.x + GAP
		for e in row:
			puts.append(e + [y + GAP + up])
		y += up + down + GAP
		wide = maxf(wide, x)
	want = Vector2i(Vector2(wide, (y + GAP) * SQ) * zoom)
	root.size = want
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color(0.24, 0.25, 0.27)
	bg.size = want
	root.add_child(bg)
	layer.scale = Vector2(zoom, zoom * SQ)
	layer.show_behind_parent = false
	layer.material.set_shader_parameter("amb_col", Color(0.5, 0.49, 0.5))
	layer.draw_fn = func(v):
		var none := Color(0, 0, 0, 1)
		for e in puts:
			var p := Vector2(e[3], e[4])
			if e[2] == "door":
				var d := Door.new()
				d.kit = e[0]
				d.draw(v, p.x, p.y, 1.0, none, true)
			elif e[2] == "roof":
				v.put("vx_bd_roof_" + e[1], p, 0.0, 1.0, none, 0.0, p.y - 1.0)
				if v.sprite("vx_bd_roof_rim") != null:
					v.put("vx_bd_roof_rim", p, 0.0, 1.0, none, 0.0, p.y)
			else:
				v.put(e[0], p, 0.0, 1.0, none, float(e[2]) if e[2] != "" else 0.0, p.y)
	root.add_child(layer)

func _process(_dt: float) -> bool:
	frame += 1
	if frame == 1:
		root.size = want             # (the project's own size comes back after _initialize)
	if frame == 8:
		root.get_texture().get_image().save_png(out)
		return true
	return false
