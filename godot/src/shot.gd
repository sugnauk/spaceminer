extends Node
## Developer screenshot capture for the visual review loop:
##   -- --shot out.png [--shot-delay 3.0] [--shot-zooms 0.5,1,2]
## Waits, saves one PNG per zoom (suffix _z<zoom>) and quits.

var g
var path := ""
var delay := 3.0
var zooms: Array = []

func _init(game, p: String):
	g = game
	path = p
	var args := OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == "--shot-delay":
			delay = float(args[i + 1])
		if args[i] == "--shot-zooms":
			for z in args[i + 1].split(","):
				zooms.append(float(z))

func _ready():
	if "--nohud" in OS.get_cmdline_user_args():
		g.ui.visible = false
		g.rewards.visible = false
	await get_tree().create_timer(delay).timeout
	var args := OS.get_cmdline_user_args()
	for i in range(args.size() - 1):
		if args[i] == "--shot-near":
			# dev: stand at display N inside the exchange (or "door")
			for room in _rooms(g):
				if args[i + 1] == "door":
					room.player.p = room.door + Vector2(0, 12)
				else:
					var d: Dictionary = room.displays[int(args[i + 1]) % room.displays.size()]
					room.player.p = d.p + Vector2(0, 14)
			await get_tree().create_timer(1.0).timeout
	if zooms.is_empty():
		await _grab(path)
	else:
		for z in zooms:
			g.zoom = z
			g.zoom_target = z
			await get_tree().create_timer(1.2).timeout
			await _grab(path.get_basename() + "_z" + str(z) + ".png")
	get_tree().quit()

func _grab(p: String):
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(p)
	print("shot: ", p)

func _rooms(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		if "displays" in c and "player" in c:
			out.append(c)
		out.append_array(_rooms(c))
	return out
