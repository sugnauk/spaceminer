extends SceneTree
## Dev tool: draws the ships on durak's picture cards (stations/card_table.gd
## SHIPS) into assets/ui/durak_ships.png: a column a suit, a row a rank.
##   xvfb-run -a godot --path godot -s res://tools/deck_sheet.gd -- godot/assets/ui/durak_ships.png
const Voxel := preload("res://src/art/voxel.gd")
const SHIPS := preload("res://src/stations/card_table.gd").SHIPS
const CELL := preload("res://src/stations/card_table.gd").CELL
var vp: SubViewport
var f := 0

func _initialize():
	vp = SubViewport.new()
	vp.disable_3d = true
	vp.transparent_bg = true
	vp.size = Vector2i(CELL * 4, CELL * 3)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	for s in range(4):
		for r in range(3):
			var nm := "vx_ship_" + str(SHIPS[s][r])
			var lay = Voxel.new(null)
			lay.material = lay.material.duplicate()
			lay.material.set_shader_parameter("tints", lay.tints_tex)
			lay.material.set_shader_parameter("amb_col", Color(0.72, 0.72, 0.76))
			lay.view_tan = 0.0
			var sp: Dictionary = lay.sprite(nm)
			var u: float = Voxel.VOXEL * float(sp.get("fine", 1.0))
			var z := CELL * 0.94 / (maxf(float(sp.w), float(sp.h)) * u)
			lay.scale = Vector2(z, z)
			var p := Vector2(s + 0.5, r + 0.5) * CELL / z
			lay.draw_fn = func(v):
				v.put(nm, p, -PI * 0.5)
				v.add_light(p + Vector2(-40, -60), 90.0, 400.0, Color(1.0, 0.96, 0.9), 0.9)
			vp.add_child(lay)

func _process(_dt: float) -> bool:
	f += 1
	if f < 8:
		return false
	vp.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	return true
