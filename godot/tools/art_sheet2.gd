extends SceneTree
## Contact sheet for generated art (rocks, damage stages, planets, nebula).
const P = preload("res://src/galaxy/procgen.gd")
func _initialize():
	var out = OS.get_cmdline_user_args()[0]
	var sheet = Image.create(1400, 1000, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#070b14"))
	var cats = [["metal","#b8d0db"],["precious","#ffc94a"],["crystal","#db86f7"],["ice","#b5edff"],["exotic","#ff829f"],["radioactive","#9df25c"],["mineral","#a4a5ae"],["gas","#79e8e8"]]
	var tones = ["temperate","volcanic","frozen","crystalline","gas","rogue","metallic","anomalous"]
	var x = 4; var y = 4
	for s in range(8):
		x = 4
		for sc in range(6):
			var cat = cats[(s+sc)%8]
			var img = P.rock(s, sc, Color(cat[1]), cat[0], Color("#dc915e") if sc==3 else Color(0,0,0,0), tones[s], sc==4)
			img.resize(img.get_width()*2, img.get_height()*2, Image.INTERPOLATE_NEAREST)
			sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(x, y))
			x += img.get_width() + 4
		# damage stages on size class 4
		for st in range(1,4):
			var base = P.rock(s, 4, Color(cats[s][1]), cats[s][0], Color(0,0,0,0), tones[s], false)
			var cr = P.cracks(s, 4, st)
			var gl: Image = cr[1]
			for yy in range(gl.get_height()):
				for xx in range(gl.get_width()):
					var g = gl.get_pixel(xx,yy)
					if g.a > 0:
						gl.set_pixel(xx,yy,Color(Color(cats[s][1]).lightened(0.3), g.a))
			base.blend_rect(cr[0], Rect2i(Vector2i.ZERO, base.get_size()), Vector2i.ZERO)
			base.blend_rect(gl, Rect2i(Vector2i.ZERO, base.get_size()), Vector2i.ZERO)
			base.resize(base.get_width()*2, base.get_height()*2, Image.INTERPOLATE_NEAREST)
			sheet.blend_rect(base, Rect2i(Vector2i.ZERO, base.get_size()), Vector2i(x, y))
			x += base.get_width() + 4
		y += 128
		if y > 600: break
	var kinds = ["temperate","volcanic","frozen","crystalline","gas","rogue","metallic","anomalous","desert","ocean","toxic","magnetic"]
	x = 4; y = 640
	for i in range(kinds.size()):
		var pl = P.planet(kinds[i], 100+i, 110)
		var b: Image = pl.base
		b.blend_rect(pl.glow, Rect2i(Vector2i.ZERO, b.get_size()), Vector2i.ZERO)
		sheet.blend_rect(b, Rect2i(Vector2i.ZERO, b.get_size()), Vector2i(x, y))
		x += 114
	var ring = P.ring(110, 3, Color("#ead9a6"))
	sheet.blend_rect(ring, Rect2i(Vector2i.ZERO, ring.get_size()), Vector2i(4, 760))
	var neb = P.nebula([Color("#1b2d4f"),Color("#3a2f6b"),Color("#16485a")], 5, 400, 200)
	sheet.blend_rect(neb, Rect2i(Vector2i.ZERO, neb.get_size()), Vector2i(240, 760))
	var gal = P.galaxy(4, 48, Color("#a8c0ff"))
	gal.resize(96,96,Image.INTERPOLATE_NEAREST)
	sheet.blend_rect(gal, Rect2i(Vector2i.ZERO, gal.get_size()), Vector2i(660, 760))
	sheet.save_png(out)
	print("saved")
	quit()
