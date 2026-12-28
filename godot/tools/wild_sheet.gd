extends SceneTree
## Dev tool: the wild sites (planets/wild_plans.gd) as flat maps, and what in
## them can't be walked to. Headless, seconds a map:
##   godot --headless --path godot -s res://tools/wild_sheet.gd -- out_dir [plan,plan ...]
##   godot --headless --path godot -s res://tools/wild_sheet.gd -- out_dir sites 1/4
## The first draws plans; the second only checks every real site (a quarter of them).
## Colours as in town_sheet.gd; yellow: bridges, purple: cover, orange: raked ground.
## Writes what it found to out_dir/log_<plans or part>.
const Gen := preload("res://src/planets/surface_gen.gd")
const Plans := preload("res://src/planets/wild_plans.gd")
const PX := 4
const COLS := {1: Color(0.75, 0.6, 0.35), 3: Color(0.6, 0.62, 0.68), 5: Color(0.3, 0.2, 0.15), 6: Color(0.85, 0.45, 0.15), 8: Color(0.2, 0.2, 0.3), 9: Color(0.5, 0.5, 0.75)}
var out: FileAccess

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = FileAccess.open("%s/log_%s" % [a[0], "_".join(a.slice(1)).replace("/", "_").replace(",", "_")], FileAccess.WRITE)
	if a.size() > 2:
		var main: Node = load("res://main.tscn").instantiate()
		root.add_child(main)
		_sites.call_deferred(main if main.get("S") != null else main.get_child(0), a[2].split("/"))
		return
	for kind in Plans.PLANS:
		for pl in Plans.PLANS[kind]:
			if a.size() > 1 and not pl in a[1].split(","):
				continue
			var site := {"key": "x_" + pl, "kind": kind, "wild": true, "plan": pl, "seed": 50021, "ore": 5, "body": "x", "planet": "x", "ground": "meadow", "ptype": "temperate", "biome": "temperate", "name": pl}
			_draw(site).save_png("%s/%s.png" % [a[0], pl])
	for k in Plans.OWN:                         # the hand-placed ones, by name; "own" draws them all
		if a.size() > 1 and not k in a[1].split(",") and a[1] != "own":
			continue
		for q in JSON.parse_string(FileAccess.get_file_as_string("res://content.json")).SITES:
			if str(q.key) == k:
				_draw(q).save_png("%s/%s.png" % [a[0], k])
				for f in Plans.LEFT.get(k, []):
					q.after = f
					_draw(q).save_png("%s/%s_%s.png" % [a[0], k, f])
	_end()

func _sites(g, part: PackedStringArray):
	for k in 4:
		await process_frame
	g.S = g.new_state(true)
	var n := 0
	for s in g.sites.all():
		if Plans.plan_of(s) != "":
			n += 1
			if n % int(part[1]) == int(part[0]) % int(part[1]):
				_say(s, Gen.generate(s))
	_end()

func _end():
	out.close()
	OS.kill(OS.get_process_id())               # quit() waits for ever on the game's threads

func _say(site: Dictionary, m: Dictionary):
	out.store_line("%s %s %s; not reached: %s; stray: %s; from the biggest ship: %s" % [site.kind, Plans.plan_of(site), site.key, str(Plans.lost(m)), str(Plans.adrift(m)), str(Plans.lost(m, Plans.BIGGEST))])
	out.flush()

func _draw(site: Dictionary) -> Image:
	var m: Dictionary = Gen.generate(site)
	_say(site, m)
	var img := Image.create(Gen.W, Gen.H, false, Image.FORMAT_RGB8)
	var seen: PackedByteArray = Gen.reach(m, Gen.tile_of(m.spawn))
	for i in range(Gen.W * Gen.H):
		var c: Color = COLS.get(int(m.surf[i]), Color(0.18, 0.22, 0.18).lerp(Color(0.75, 0.95, 0.75), m.lv[i] / 5.0))
		if m.nat[i] == 2:
			c = Color(0.1, 0.35, 0.9)
		elif m.nat[i] >= 3:
			c = Color(0.25, 0.12, 0.1)
		if m.ramp[i]:
			c = Color(1, 0.2, 0.8)
		if m.span.has(i):
			c = Color.YELLOW
		img.set_pixel(i % Gen.W, i / Gen.W, c if seen[i] else c.lerp(Color.BLACK, 0.45))
	img.resize(Gen.W * PX, Gen.H * PX, Image.INTERPOLATE_NEAREST)
	for r in m.solids:
		img.fill_rect(_px(r), Color(0.8, 0.15, 0.1))
	for r in m.covers:
		img.fill_rect(_px(r), Color(0.6, 0.1, 0.5))
	for y in m.get("yards", []):               # yards (ground_rows.gd): their doors
		img.fill_rect(_px(Rect2(y.door.p, Vector2.ZERO).grow_individual(12.0 + absf(y.door.u.x) * 12.0, 12.0 + absf(y.door.u.y) * 12.0, 12.0 + absf(y.door.u.x) * 12.0, 12.0 + absf(y.door.u.y) * 12.0)), Color(1.0, 0.9, 0.3))
	for c in m.crates:
		img.fill_rect(_px(Rect2(c.p, Vector2.ZERO).grow(8)), Color(0.2, 0.9, 0.9))
	for f in m.foes:
		img.fill_rect(_px(Rect2(f.p, Vector2.ZERO).grow(8)), Color.RED)
	return img

func _px(r: Rect2) -> Rect2i:
	return Rect2i(r.position / Gen.T * PX, r.size / Gen.T * PX)
