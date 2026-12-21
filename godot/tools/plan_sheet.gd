extends SceneTree
## Dev tool: draws the floor plans of on-foot contract sites (site_layout.gd)
## as one sheet, a column per theme, a row per seed. Headless, no window:
##   godot --headless --path godot -s res://tools/plan_sheet.gd -- out.png [tier] [seeds] [themes]
## Floor is grey, room rects are tinted, the start room green, the goal red,
## doorways yellow. Use it to review layout changes side by side.
const L := preload("res://src/stations/site_layout.gd")
const PX := 4

func _initialize():
	var a := OS.get_cmdline_user_args()
	var out := a[0] if a.size() > 0 else "/tmp/plans.png"
	var tier := int(a[1]) if a.size() > 1 else 3
	var seeds := int(a[2]) if a.size() > 2 else 3
	var themes: Array = (a[3].split(",") as Array) if a.size() > 3 else ["derelict", "facility", "bunker", "outpost", "cave", "prison"]
	var plans: Array = []
	var cw := 0
	var ch := 0
	for s in range(seeds):
		var row: Array = []
		for th in themes:
			var rng := RandomNumberGenerator.new()
			rng.seed = 4242 + s * 977
			var p: Dictionary = L.plan(str(th), tier, rng)
			row.append(p)
			cw = maxi(cw, int(p.w))
			ch = maxi(ch, int(p.h))
		plans.append(row)
	var gap := 4
	var img := Image.create((cw + gap) * themes.size() * PX, (ch + gap) * seeds * PX, false, Image.FORMAT_RGB8)
	img.fill(Color("#0b0d12"))
	for s in range(seeds):
		for t in range(themes.size()):
			var p: Dictionary = plans[s][t]
			var o := Vector2i(t * (cw + gap), s * (ch + gap))
			var in_room := {}
			for i in range(p.rooms.size()):
				var r: Rect2i = p.rooms[i].r
				for y in range(r.position.y, r.end.y):
					for x in range(r.position.x, r.end.x):
						in_room[Vector2i(x, y)] = i
			var doors := {}
			for dc in p.doors:
				doors[dc] = true
			for k in p.tiles:
				var c := Color("#6b7280")
				if in_room.has(k):
					var i: int = in_room[k]
					c = Color("#8e9bb0") if i != int(p.start) and i != int(p.goal) else (Color("#4caf6a") if i == int(p.start) else Color("#d0504a"))
				if doors.has(k):
					c = Color("#e8c547")
				img.fill_rect(Rect2i((o + k) * PX, Vector2i(PX, PX)), c)
			# a frame round the site's bounds
			var b := Rect2i(o * PX, Vector2i(int(p.w), int(p.h)) * PX)
			for x in range(b.position.x, b.end.x):
				img.set_pixel(x, b.position.y, Color("#2a3140"))
				img.set_pixel(x, b.end.y - 1, Color("#2a3140"))
			for y in range(b.position.y, b.end.y):
				img.set_pixel(b.position.x, y, Color("#2a3140"))
				img.set_pixel(b.end.x - 1, y, Color("#2a3140"))
	img.save_png(out)
	print("saved ", out, " ", themes)
	quit()
