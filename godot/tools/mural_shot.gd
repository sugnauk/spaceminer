extends SceneTree
## Dev tool: you as the blocks your own murals are given (src/art/aftermath.gd),
## in any armour, without going to look for one in a city.
##   xvfb-run -a godot --path godot -s res://tools/mural_shot.gd -- out_dir set [set ...]
## Writes out_dir/you_<n>_<set>.png for every mural in aftermath.gd YOU. The
## whole mural in its place: DEEDS=song_home tools/sign_shot.gd, stop is_you_home.
const Banners := preload("res://src/art/banners.gd")
var game: Node
var frame := 0
var jobs: Array = []

func _initialize():
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)
	var a := OS.get_cmdline_user_args()
	for y in load("res://src/art/aftermath.gd").YOU:
		for s in a.slice(1):
			jobs.append([y, s, "%s/you_%s_%s.png" % [a[0], y.n, s]])

func _process(_dt: float) -> bool:
	frame += 1
	if frame < 20 or jobs.is_empty():
		return false
	var k := frame % 24
	if k == 0:
		for slot in ["helmet", "torso", "legs"]:
			game.personal.look()[slot] = jobs[0][1]
		game.aftermath.you(jobs[0][0])
	elif k == 18 and frame > 24:
		(Banners.who["you_" + str(jobs[0][0].n)] as Texture2D).get_image().save_png(jobs[0][2])
		jobs.pop_front()
		if jobs.is_empty():
			quit()
	return false
