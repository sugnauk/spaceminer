extends RefCounted
## What each on-foot mission's map gives the moves (onfoot/vault.gd, tuck.gd,
## stations/site_doors.gd): goes to each through devmode.jump, a line a map.
##   godot --headless --path godot -- --smoke --moves [--at=foot/site:clear,foot/deep:hulk/riot] [--tier=3] [--seed=77] [--png=/tmp/plans]
## --png: a plan of each as well: low things green, tall cover orange, walls and
## furniture dark, doors yellow, people red, you blue. Without --at: every key of jump.list("foot").
## Also escape/mine_drift (any leg of a way out of prison) and story/<chain>:<chapter>.
##   low     things you can go over from at least one side; per: that by 100 tiles of floor
##   high    cover too tall for it;  bare: cover with no model of its own standing there
##   empty   rooms (where the map has any) with nothing low in them
##   doors   doors to kick in, and how many have somebody close behind them

const BIG := ["foot/land:rooftop", "foot/land:afterhours", "foot/deep:hulk/riot", "foot/deep:refinery/meltdown", "foot/deep:nest/heart",
	"place/drug_vault:shift", "place/burn_room:shift", "place/druglab:tunnels", "place/druglab:farm", "place/druglab:kitchen", "place/druglab:works",
	"vault/front", "war/vharr", "war/concord", "war/rust", "heart/vharr", "heart/concord", "heart/rust"]
const HEARTS := {"vharr": ["sixth_ship", "heart"], "concord": ["patient_light", "vault"], "rust": ["first_hands", "dock"]}

var g
var t

func _init(game, tests):
	g = game
	t = tests

func _arg(k: String, or_else: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return or_else

func run():
	var keys: Array = Array(_arg("at", "").split(",", false))
	if keys == ["big"]:
		keys = BIG
	if keys.is_empty():
		keys = g.devmode.jump.list("foot").map(func(q): return "foot/" + str(q[0]))
	for k: String in keys:
		t.fresh()
		g.settings[g.devmode.KEY] = true
		g.settings[g.saver.TEST] = true
		enter(g, k, int(_arg("tier", "3")), int(_arg("seed", "77")))
		print("MAP %-28s %s" % [k, measure(g.scenes.mode_node) if g.scenes.in_mode() else "no scene"])
		if g.scenes.in_mode():
			if _arg("png", "") != "" and g.scenes.mode_node.get("vaults") != null:
				draw(g.scenes.mode_node).save_png("%s/%s_%s.png" % [_arg("png", ""), k.replace("/", "_").replace(":", "_"), _arg("seed", "77")])
			g.scenes.exit({})

## escape/<scene mode>: a leg of the way out of a prison (careers/law.gd HOUSES;
## "surface" is the ice outside Gravelock).
static func _escape(g, mode: String):
	var by := "clans" if mode.begins_with("mine") else "swarm" if mode.begins_with("larder") else "concord"
	g.law.set_wanted(g.law.wide_systems(by)[0] if by != "concord" else 0, 3)
	g.law.imprison(1.0, "", by)
	g.law.step(0.1, false)
	if g.scenes.mode == mode:
		return
	g.law.breakout_started()
	if mode == "surface":
		g.law.run_outside()
	else:
		g.scenes.switch(mode, {})

## To the place a key names: a jump of dev_jump.gd ("cat/key"), or one that has
## none: war/<side> a war base, heart/<side> a mothership in the last battle,
## vault/<way> the casino's staff floor. rows_shot.gd uses it too.
static func enter(g, k: String, tier: int, n: int):
	seed(n)
	g.ground.rng.seed = n
	var id := k.substr(k.find("/") + 1)
	match k.get_slice("/", 0):
		"war":
			var m: Dictionary = g.mothers.by_id("base:" + id)
			var o := {"id": n, "kind": "warbase", "mother": "base:" + id, "mname": str(m.name), "cname": "Listen", "text": "Listen", "tier": tier, "planet": int(m.wi), "faction": "concord" if id != "concord" else "vharr", "foe": id, "story": "none"}
			g.ground.st().active = g.wjobs.contract(o, "listen", ["a", "b", "c"])
			g.ground.st().active.seed = n
			g.S.current = int(o.planet)
			g.ground.board()
		"heart":
			g.wfinale.dev_start(HEARTS[id][0], "door")
			g.ground.ensure_mode()
			ResourceLoader.load_threaded_request(str(g.scenes.modes[HEARTS[id][1]].scene))
			g.scenes._mount(HEARTS[id][1], {"mission": g.wfinale.mission(g.battle.cur)})
		"vault":
			g.S.current = g.casino.space.wi()
			g.bigjob.st().merge({"stage": "go", "found": g.bigjob.WAYS.keys(), "way": id, "crew": [], "tier": 2, "bags": 4}, true)
			g.ground.ensure_mode()
			ResourceLoader.load_threaded_request(str(g.scenes.modes.casinovault.scene))
			g.scenes._mount("casinovault", {"mission": g.bigjob.contract(), "way": id, "back": {}})
		"escape":
			_escape(g, id)
		_:
			g.devmode.jump.go({"cat": k.get_slice("/", 0), "key": id, "tier": tier, "kit": "late"})

func low_things(s) -> Array:
	var out: Array = []
	for r: Rect2 in s.covers:
		var h: float = s.vaults.tall(r)
		if h < s.vaults.FLAT or h > s.vaults.HIGH:
			continue
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var from: Vector2 = r.get_center() - d * (absf((r.size * 0.5).dot(d)) + 14.0)
			if s.floor_at(from) and not s.blocked(from, 7.0) and not s.vaults._over(r, from, d).is_empty():
				out.append(r)
				break
	return out

func measure(s) -> String:
	var land: bool = s.get("map") is Dictionary      # open ground: only the site itself is measured
	var file := str(s.get_script().resource_path).get_file()
	if s.get("vaults") == null:
		return "no fighting scene (%s)" % file
	var low := low_things(s)
	var floor_n: int = s.tiles.size()
	if land:
		floor_n = 0
		low = low.filter(func(r): return s.rooms.any(func(q): return Rect2(Vector2(q.position) * s.T, Vector2(q.size) * s.T).has_point(r.get_center())))
		for q: Rect2i in s.rooms:
			for y in range(q.position.y, q.end.y):
				for x in range(q.position.x, q.end.x):
					floor_n += int(s.floor_at((Vector2(x, y) + Vector2(0.5, 0.5)) * s.T))
	var hs: Array = s.covers.map(func(r): return s.vaults.tall(r))
	var rooms: Array = s.rooms if s.rooms.size() > 0 and s.rooms[0] is Rect2i else []
	var none := rooms.filter(func(q): return not low.any(func(r): return Rect2(Vector2(q.position) * s.T, Vector2(q.size) * s.T).has_point(r.get_center()))).size()
	var held: int = s.doorways.list.filter(func(d): return s.enemies.any(func(e): return (e.p as Vector2).distance_to(d.p) < s.doorways.STUN_R)).size()
	return "low %3d per %.2f  high %3d bare %3d solid %3d  floor %5d  empty %d/%d  doors %d/%d  foes %d  %s %s" % [low.size(), 100.0 * low.size() / maxf(1.0, floor_n),
		hs.filter(func(h): return h > s.vaults.HIGH).size(), hs.filter(func(h): return h < s.vaults.FLAT).size(), s.solids.size(), floor_n,
		none, rooms.size(), s.doorways.list.size(), held, s.enemies.size(), file, str(s.map.get("wild_plan", s.map.kind)) if land else str(s.plan.get("place", s.plan.get("theme", "")))]

## Where you can walk on a planet.
func _ground(s) -> Array:
	var out: Array = []
	for y in range(s.map.h):
		for x in range(s.map.w):
			if s.floor_at((Vector2(x, y) + Vector2(0.5, 0.5)) * s.T):
				out.append(Vector2i(x, y))
	return out

func draw(s) -> Image:
	var land: bool = s.get("map") is Dictionary
	var k: float = 6.0 / s.T                # 6 pixels a tile
	var img := Image.create(int((s.map.w if land else s.mw) * 6), int((s.map.h if land else s.mh) * 6), false, Image.FORMAT_RGB8)
	img.fill(Color("#0b0d12"))
	for q in (s.tiles if not s.get("map") is Dictionary else _ground(s)):
		img.fill_rect(Rect2i(q * 6, Vector2i(6, 6)), Color("#8a93a3"))
	var low := low_things(s)
	for l: Array in [s.solids, s.covers, low]:
		for r: Rect2 in l:
			img.fill_rect(Rect2i(Vector2i(r.position * k), Vector2i((r.size * k).ceil())), Color("#3a4150") if l == s.solids else (Color("#35d06a") if l == low else Color("#f08a2c")))
	for d in s.doorways.list:
		img.fill_rect(Rect2i(Vector2i((d.rect as Rect2).position * k), Vector2i(((d.rect as Rect2).size * k).ceil())), Color("#ffe14d"))
	for e in s.enemies:
		img.fill_rect(Rect2i(Vector2i(e.p * k) - Vector2i.ONE, Vector2i(3, 3)), Color("#ff3b3b"))
	img.fill_rect(Rect2i(Vector2i(s.player.p * k) - Vector2i.ONE, Vector2i(4, 4)), Color("#3b8bff"))
	return img
