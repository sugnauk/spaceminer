extends SceneTree
## Renders every authored sprite into a contact sheet PNG for review.
## godot --headless --path godot --script res://tools/art_sheet.gd -- out.png
const S = preload("res://src/art/sprites.gd")
func _initialize():
	var out = "user://sheet.png"
	var args = OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var items: Array = []
	for k in S.SHIPS:
		items.append(S.build(S.SHIPS[k], Color("#9fb2c2"), Color("#77e1cf")))
	for k in S.BUILDINGS:
		items.append(S.build(S.BUILDINGS[k], Color("#8b9fb3"), Color("#f0bf6f")))
	var scale = 3
	var W = 1400
	var x = 4; var y = 4; var rowh = 0
	var sheet = Image.create(W, 1400, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#0b1220"))
	for it in items:
		var img: Image = it.img.duplicate()
		img.resize(img.get_width()*scale, img.get_height()*scale, Image.INTERPOLATE_NEAREST)
		if x + img.get_width() > W:
			x = 4; y += rowh + 6; rowh = 0
		sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(x, y))
		x += img.get_width() + 8
		rowh = maxi(rowh, img.get_height())
	sheet = sheet.get_region(Rect2i(0, 0, W, mini(1400, y + rowh + 8)))
	sheet.save_png(out)
	print("saved ", out)
	quit()
