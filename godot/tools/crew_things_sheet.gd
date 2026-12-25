extends SceneTree
## Dev tool: what each hand-made member of your crew brings aboard, named; with
## "trades" as the last argument, what everybody else brings, by their job.
##   xvfb-run -a godot --path godot -s res://tools/crew_things_sheet.gd -- out.png [zoom] [columns]
const Voxel = preload("res://src/art/voxel.gd")
const Gen = preload("res://src/onfoot/crew_gen.gd")
const Look = preload("res://src/onfoot/crew_look.gd")
const WHAT := {"marlow": "His pot and half a recipe book", "sparrow": "The freighter she flew at eleven", "bartholomew": "Forty name tags, one lit", "hexley": "A certificate, facing the wall",
	"ginger": "A bent dock rail and a coin", "solenne": "A horn for listening", "fennel": "Medicine that needs watering", "tock": "A clock that runs backwards", "velvet": "The moon she sold three times",
	"gus": "Fern, in a scarf", "nightshift": "A case nobody may open",
	"pilot": "The stick of the first ship they flew", "gunner": "A target with one hole, seven shots deep", "engineer": "An engine built from spare parts", "medic": "Their first bag, mended twice",
	"cook": "Knives and eight jars without labels", "navigator": "The sky they were born under", "trader": "Honest scales and their first coin"}
var vp: SubViewport
var out := ""
var f := 0
func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var keys: Array = Gen.SPECIAL.keys()
	keys.erase("bartholomew")            # as wide as two, so last
	keys.append("bartholomew")
	var trades := a.size() > 0 and a[a.size() - 1] == "trades"
	if trades:
		keys = Gen.JOBS.keys()
		a = a.slice(0, a.size() - 1)
	var z := float(a[1]) if a.size() > 1 else 9.0
	var cols := int(a[2]) if a.size() > 2 else 4
	var cw := 46.0 * z
	var ch := 42.0 * z
	vp = SubViewport.new()
	vp.disable_3d = true
	vp.size = Vector2i(int(cw * cols), int(ch * ceilf((keys.size() + (0 if trades else 1)) / float(cols))))
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var b := ColorRect.new()
	b.color = Color(0.17, 0.175, 0.2)
	b.size = Vector2(vp.size)
	vp.add_child(b)
	for i in keys.size():
		var c: Dictionary = Gen.roll("pic" + str(keys[i])) if trades else Gen.special(keys[i])
		if trades and str(c.bot).begins_with("vx_rb_"):      # too wide for one place
			c = Gen.roll("pic2" + str(keys[i]))
		var layer = Voxel.new(null)
		layer.material = layer.material.duplicate()
		layer.material.set_shader_parameter("tints", layer.tints_tex)
		layer.view_tan = tan(deg_to_rad(42.0))
		layer.show_behind_parent = false
		var sc := Vector2(z, z * cos(deg_to_rad(42.0)))
		layer.scale = sc
		layer.material.set_shader_parameter("amb_col", Color(0.5, 0.49, 0.5))
		var big: bool = keys[i] == "bartholomew"
		var wide := cw * (2.0 if big else 1.0)
		var p := Vector2(cw * (i % cols) + wide * 0.5, ch * (i / cols) + ch * 0.66) / sc
		layer.draw_fn = func(v):
			v.put("vx_mate_" + keys[i], p + Vector2(24 if big else 8, 0), 0.0, 0.85, Color(0, 0, 0, 1), 0.0, p.y)
			Look.draw(v, c, p + Vector2(-13 if big else -12, -4 if big else 3), PI * 0.42, 0.0, p.y + 3.0)
			v.add_light(p + Vector2(-16, 26), 34.0, 100.0, Color(1.0, 0.95, 0.88), 0.9)
		vp.add_child(layer)
		for t in [[str(Gen.JOBS[keys[i]].name) if trades else str(c.name), 2.2, 0.80, Color.WHITE], [WHAT[keys[i]], 1.75, 0.87, Color("#a8dcff")]]:
			var l := Label.new()
			l.text = t[0]
			l.size = Vector2(wide, 10)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.position = Vector2(cw * (i % cols), ch * (i / cols) + ch * float(t[2]))
			l.add_theme_font_size_override("font_size", int(z * float(t[1])))
			l.add_theme_color_override("font_color", t[3])
			vp.add_child(l)
func _process(_d):
	f += 1
	if f < 8:
		return false
	vp.get_texture().get_image().save_png(out)
	return true
