extends SceneTree
## Dev tool: every city's paving side by side, plain colours and no light, in a
## few seconds (shaders/paving.gdshaderinc). Left of each: open ground, right:
## the finer pattern of its terraces.
##   xvfb-run -a godot --path godot -s res://tools/paving_sheet.gd -- out.png [first kind]

const Paving := preload("res://src/planets/city_paving.gd")
const COLS := 3
const CELL := Vector2i(640, 400)

const CODE := """shader_type canvas_item;
render_mode unshaded;
uniform float seed = 7.0;
uniform int paving = 1;
uniform sampler2D pal : filter_nearest;
float h21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031 + seed * 0.0137);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), u.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float s = 0.0, a = 0.5;
	for (int i = 0; i < 4; i++) { s += vnoise(p) * a; p = p * 2.03 + vec2(17.1, 9.3); a *= 0.5; }
	return s;
}
#include "res://shaders/paving.gdshaderinc"
void fragment() {
	vec2 q = floor(UV * vec2(640.0, 400.0) / 1.5) * 0.5 + 0.25;
	float h; float up;
	bool fine = UV.x > 0.75;
	vec2 at = q * 1.5 + 900.0;
	int m = pave(paving, at, fine, h);
	pave(paving, at + vec2(-0.5, -0.5), fine, up);
	COLOR = vec4(texelFetch(pal, ivec2(m, 0), 0).rgb * (1.0 + clamp(h - up, -0.5, 0.5) * 0.7), 1.0);
}"""

var n := 0
var view: SubViewport

func _initialize():
	var args := OS.get_cmdline_user_args()
	var first := int(args[1]) if args.size() > 1 else 1
	var names: Array = Paving.OF_CITY.keys()
	var rows := ceili((names.size() - first + 1) / float(COLS))
	view = SubViewport.new()
	view.size = Vector2i(COLS * CELL.x, mini(rows, 5) * CELL.y)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var rows_py := FileAccess.get_file_as_string("res://../art/voxel/pipeline/voxlib.py").get_slice("MATERIALS = [", 1)
	var re := RegEx.create_from_string("\\(\\s*['\"](\\w+)['\"],\\s*['\"](#[0-9a-fA-F]{6})['\"]")
	var im := Image.create_empty(256, 1, false, Image.FORMAT_RGB8)
	var i := 0
	for hit in re.search_all(rows_py):
		if i < 224:
			im.set_pixel(i, 0, Color(hit.get_string(2)))
		i += 1
	var sh := Shader.new()
	sh.code = CODE
	for k in range(first, names.size() + 1):
		var c := k - first
		var r := ColorRect.new()
		r.size = Vector2(CELL) - Vector2(4, 4)
		r.position = Vector2(c % COLS * CELL.x, c / COLS * CELL.y)
		var mt := ShaderMaterial.new()
		mt.shader = sh
		mt.set_shader_parameter("paving", int(Paving.OF_CITY[names[k - 1]]))
		mt.set_shader_parameter("pal", ImageTexture.create_from_image(im))
		r.material = mt
		view.add_child(r)
		var l := Label.new()
		l.text = "%d %s" % [k, str(names[k - 1]).trim_prefix("city_")]
		l.position = r.position + Vector2(8, 4)
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		view.add_child(l)

func _process(_dt: float) -> bool:
	n += 1
	if n < 4:
		return false
	view.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	return true
