extends SceneTree
## Dev tool: every energy model (art/voxel/pipeline/energy.py) on one sheet, a
## row each, frame by frame, in its own fire colours or recoloured.
##   godot --path godot -s res://tools/energy_sheet.gd -- out.png [colour] [kinds] [scale]
## Run under xvfb-run.

const Voxel := preload("res://src/art/voxel.gd")
const E := preload("res://src/art/energy.gd")
const ROWS := {"bolt": 6, "beam": 4, "jet": 6, "orb": 8, "hole": 8, "dome": 8, "crown": 8, "shell": 6, "impact": 6, "flash": 3, "spear": 4, "vortex": 8,
	"halo": 6, "comet": 3, "exhaust": 4, "puff": 5}
const ONES := ["round", "star", "reticle", "link", "claw", "rocket", "hunter", "wing", "welder", "mine", "mine_on"]

var out := "/tmp/energy.png"
var col := ""
var kinds: Array = []
var sc := 1.0
var frame := 0
var vox

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: col = a[1]
	if a.size() > 2 and a[2] != "": kinds = Array(a[2].split(","))
	if a.size() > 3: sc = float(a[3])
	root.size = Vector2i(1800, 1500)
	vox = Voxel.new(null)
	vox.view_tan = 0.75
	vox.scale = Vector2(1.0, 0.8)
	vox.draw_fn = _sheet
	RenderingServer.set_default_clear_color(Color("#0a0d16"))
	root.add_child(vox)

func _sheet(v):
	var y := 20.0
	var tint: Color = v.energy(Color(col)) if col != "" else E.NONE
	for k in (ROWS.keys() + ["ones"] if kinds.is_empty() else kinds):
		var names: Array = ONES.map(func(n): return "vx_fx_" + n) if k == "ones" else range(int(ROWS[k])).map(func(i): return "vx_fx_%s_%d" % [k, i])
		if y > 1500.0 / vox.scale.y:
			break
		var x := 20.0
		var tall := 0.0
		for n in names:
			var s: Vector2 = v.size_of(n) * sc
			var dp: float = float(v.sprite(n).depth) * 1.5 * sc * v.view_tan
			v.put(n, Vector2(x + s.x * 0.5, y + dp + s.y * 0.5), 0.0, sc, tint)
			x += s.x + 14.0
			tall = maxf(tall, s.y + dp)
		y += tall + 12.0

func _process(_dt: float) -> bool:
	frame += 1
	vox.queue_redraw()
	if frame == 6:
		root.get_texture().get_image().save_png(out)
		quit()
	return false
