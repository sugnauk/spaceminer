extends SceneTree
func _initialize():
	var im := Image.create(3*92*6, 2*61*6, false, Image.FORMAT_RGB8)
	var i := 0
	for n in ["farm","yard","homes","tram","scope","core"]:
		var s = load("res://src/stations/sk_dead.gd").make(n)
		var o := Vector2i(i%3*92, i/3*61)
		var c := Color("#6b7280")
		for t in s.tiles: im.fill_rect(Rect2i((o+t)*6, Vector2i(6,6)), Color.from_hsv(fmod(hash(s.fl[t])*0.001,1.0),0.35,0.6))
		for r in s.b.rooms:
			for q in [r.r]:
				im.fill_rect(Rect2i((o+q.position)*6, Vector2i(q.size.x*6,1)), Color.WHITE)
		var seen := {}; var st: Array = [Vector2i(s.b.rooms[s.b.start].r.get_center())]
		while not st.is_empty():
			var q: Vector2i = st.pop_back()
			if seen.has(q) or not s.tiles.has(q): continue
			seen[q]=1
			for d in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]: st.append(q+d)
		print(n," tiles ",s.tiles.size()," reached ",seen.size()," of ", s.b.w,"x",s.b.h)
		for q in s.pcs:
			var at := Vector2i(int((q[1]+o.x)*6), int((q[2]+o.y)*6))
			im.fill_rect(Rect2i(at-Vector2i(3,3),Vector2i(6,6)), Color.YELLOW if s.tiles.has(Vector2i(q[1],q[2])) else Color.RED)
		i+=1
	im.save_png("/tmp/sk/plans.png"); quit()
