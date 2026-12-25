extends SceneTree
## Dev tool: the outposts with a plan of their own (planets/towns.gd) as flat
## maps, one picture each, and what can't be walked to. Headless, seconds:
##   godot --headless --path godot -s res://tools/town_sheet.gd -- out_dir [name,name ...]
## Lighter ground is higher. Blue: water, lava, ice. Brown: rock. Pink: ramps.
## Tan and grey: roads and paving. Orange: ore. Red: houses. White: counters.
## Bright red: paving nobody can reach. Also lists roads that meet a ledge without steps.
const Gen := preload("res://src/planets/surface_gen.gd")
const Towns := preload("res://src/planets/towns.gd")
const PX := 5
const WALK := 112.0              # world units a second; you sprint at 162

func _initialize():
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred(main if main.get("S") != null else main.get_child(0))

func _run(g):
	var a := OS.get_cmdline_user_args()
	for k in 4:
		await process_frame
	g.S = g.new_state(true)
	g.rebuild_all()
	var cols := {1: Color(0.75, 0.6, 0.35), 2: Color(0.9, 0.8, 0.1), 3: Color(0.6, 0.62, 0.68), 6: Color(0.85, 0.45, 0.15), 8: Color(0.2, 0.2, 0.3), 9: Color(0.5, 0.5, 0.75)}
	for key in Towns.TOWNS.keys() + (["outpost_scoria"] if a.size() > 1 and "scoria" in a[1] else []):
		var nm: String = str(key).trim_prefix("outpost_")
		if a.size() > 1 and not nm in a[1].split(","):
			continue
		var site: Dictionary = g.sites.site(key)
		if site.is_empty():
			print(nm, ": no such outpost")
			continue
		var t := Time.get_ticks_msec()
		var m: Dictionary = Gen.generate(site)
		t = Time.get_ticks_msec() - t
		var img := Image.create(Gen.W, Gen.H, false, Image.FORMAT_RGB8)
		var seen: PackedByteArray = Gen.reach(m, Gen.tile_of(m.spawn))
		var bad := 0
		for i in range(Gen.W * Gen.H):
			var c: Color = cols.get(int(m.surf[i]), Color(0.18, 0.22, 0.18).lerp(Color(0.75, 0.95, 0.75), m.lv[i] / 5.0))
			if m.nat[i] == 2:
				c = Color(0.1, 0.35, 0.9)
			elif m.nat[i] >= 3:
				c = Color(0.25, 0.12, 0.1)
			if m.ramp[i]:
				c = Color(1, 0.2, 0.8)
			if int(m.surf[i]) in [1, 3] and m.block[i] == 0 and seen[i] == 0:
				bad += 1
				c = Color.RED
			img.set_pixel(i % Gen.W, i / Gen.W, c)
		img.resize(Gen.W * PX, Gen.H * PX, Image.INTERPOLATE_NEAREST)
		var homes := 0
		for p in m.props:
			if str(p[0]).begins_with("vx_oh_") or str(p[0]).begins_with("vx_om_"):
				homes += 1
				img.fill_rect(_px(Rect2(p[1] - p[5] * 0.5, p[5])), Color(0.8, 0.15, 0.1))
		for k in m.get("marks", []):
			if k.has("model"):
				img.fill_rect(_px(Rect2(k.p - Vector2(30, 20) * k.sc, Vector2(60, 40) * k.sc)), Color(1, 0.4, 0.3))
		for k in m.kiosks:
			img.fill_rect(_px(Rect2(k.p - Vector2(10, 10), Vector2(20, 20))), Color.WHITE)
		for k in m.ads:
			img.fill_rect(_px(Rect2(k.p - Vector2(30, 6), Vector2(60, 12))), Color(0.1, 1, 0.9))
		img.save_png("%s/%s.png" % [a[0] if a.size() > 0 else "/tmp", nm])
		var lost: Array = (m.kiosks as Array).filter(func(k): return not _walks(m, seen, k.p)).map(func(k): return str(k.label))
		lost.append_array((m.ore as Array).filter(func(k): return not _walks(m, seen, k.p)).map(func(_k): return "ore"))
		for q in gaps(m):
			print("%s: a road meets a ledge without steps at %s" % [nm, str(q)])
		var far := Towns.steps(m)
		var walk: Array = (m.kiosks as Array).filter(func(k): return str(k.get("zone", "")) in ["", "guns", "armour", "yard", "grill"]).map(func(k): return "%s %ds" % [str(k.get("zone", k.kind)).trim_prefix("sf_"), roundi(Towns.away(far, k.p) * Gen.T / WALK)])
		print("%s: walks from the ship: %s" % [nm, ", ".join(walk)])
		print("%s: %d houses, %d ore, %d adverts, %d paved tiles cut off, not reached %s, %d ms" % [nm, homes, m.ore.size(), m.ads.size(), bad, str(lost), t])
	await create_timer(6.0).timeout      # the game is still loading its models; quitting then hangs
	quit()

## Where paving carries on over a ledge and nobody can climb it: one tile for each such place.
static func gaps(m: Dictionary) -> Array:
	var bad: Array = []
	var good: Array = []
	for y in range(10, Gen.H - 3):
		for x in range(3, Gen.W - 3):
			var i := Gen.idx(x, y)
			if m.ramp[i] != 0:
				good.append(Vector2i(x, y))
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var j := Gen.idx(x + d.x, y + d.y)
				if m.surf[i] in [1, 3] and m.surf[j] in [1, 3] and m.lv[i] != m.lv[j] and m.ramp[i] == 0 and m.ramp[j] == 0 and not m.span.has(i) and not m.span.has(j) and m.nat[i] < 2 and m.nat[j] < 2:
					bad.append(Vector2i(x, y))
	var out: Array = []
	for b in bad:
		if not good.any(func(q): return Vector2(q - b).length() < 4.5) and not out.any(func(q): return Vector2(q - b).length() < 6.0):
			out.append(b)
	return out

func _px(r: Rect2) -> Rect2i:
	return Rect2i(r.position / Gen.T * PX, r.size / Gen.T * PX)

func _walks(m: Dictionary, seen: PackedByteArray, p: Vector2) -> bool:
	for d in [Vector2(0, 24), Vector2(0, -24), Vector2(30, 0), Vector2(-30, 0)]:
		var t := Gen.tile_of(p + d)
		if seen[Gen.idx(t.x, t.y)] != 0:
			return true
	return false
