extends RefCounted
## Drawing for the combat simulation (combat.gd holds no drawing code).
## Voxel models where the voxel layer has them, hand-drawn silhouettes
## otherwise; health bars, wrecks and raid warnings on top.

const PLAYER_MODEL := {"fighter": ["fighter", 1.0], "interceptor": ["fighter", 0.85], "gunship": ["gunship", 1.0], "corvette": ["gunship", 1.15],
	"frigate": ["frigate", 1.0], "destroyer": ["frigate", 1.15], "cruiser": ["battleship", 0.75], "battleship": ["battleship", 1.0],
	"carrier": ["carrier", 1.0], "dreadnought": ["battleship", 1.35], "pdturret": ["pdturret", 1.0]}
const AI_MODEL := {"fighter": ["fighter", 1.0], "interceptor": ["fighter", 0.85], "gunship": ["raider", 1.0], "corvette": ["raider", 1.15],
	"frigate": ["frigate", 1.0], "destroyer": ["frigate", 1.15], "cruiser": ["capital", 0.7], "battleship": ["capital", 1.0],
	"carrier": ["capital", 1.05], "dreadnought": ["capital", 1.3], "pdturret": ["frigate", 0.6]}

var g

func _init(game):
	g = game

func model(s: Dictionary) -> Array:
	var fac := str(s.fac)
	if fac == "you":
		var m: Array = PLAYER_MODEL.get(str(s.cls), ["fighter", 1.0])
		return ["vx_war_" + str(m[0]), float(m[1])]
	var m2: Array = AI_MODEL.get(str(s.cls), ["fighter", 1.0])
	return ["vx_%s_%s" % [fac, str(m2[0])], float(m2[1])]

func has_model(s: Dictionary) -> bool:
	if g.vworld == null:
		return false
	var c := str(s.cls)
	return g.vworld.layer.has_sprite(FStyle.ship(str(s.fac), "turret" if c == "pdturret" else c)) or g.vworld.layer.has_sprite(str(model(s)[0]))

func wreck_model(x: Dictionary) -> String:
	var sz := str(g.combat.SIZE.get(str(x.cls), "small"))
	var k := "small" if sz in ["small", "light"] else ("medium" if sz == "medium" else "large")
	return str(FStyle.WRECKS[k])

## Voxel wreck for a job board salvage site, bigger on harder jobs.
func salvage_model(o: Dictionary) -> String:
	return str(FStyle.WRECKS[["small", "medium", "large"][clampi(int(o.get("tier", 0)), 0, 2)]])

func glow(fac: String) -> Color:
	return Color("#56d8ff") if fac == "you" else Color(g.factions.def(fac).glow)

const FStyle = preload("res://src/factions/faction_style.gd")
const KithShips := preload("res://src/factions/kith_ships.gd")
const Thrusters := preload("res://src/art/thrusters.gd")
const Refit := preload("res://src/core/refit.gd")

## Faction-styled model for a warship ("" when the layer lacks it).
func styled(v, s: Dictionary) -> String:
	var c := str(s.cls)
	var name := FStyle.ship(str(s.fac), "turret" if c == "pdturret" else c)
	if c == "pdturret" and str(s.fac) != "you":
		name = FStyle.ship(str(s.fac), "frigate")
	return name if v.has_sprite(name) else ""

## [model, scale] that draw_voxel() shows ship s with, ["", 1.0] for none
## (foe_tells.gd puts its lights on it).
func hull_of(v, s: Dictionary) -> Array:
	if s.has("model") and v.has_sprite(str(s.model)):
		return [str(s.model), float(s.get("sc", 1.0))]
	var cs := crew_ship(v, s)
	if not cs.is_empty():
		return [str(cs[0]), float(cs[1])]
	var nm := styled(v, s)
	if nm != "":
		return [nm, 1.0]
	var m := model(s)
	return [str(m[0]), float(m[1])] if v.has_sprite(str(m[0])) else ["", 1.0]

## Whose ship this is: "police", "pirate", "hunter", "vharr" (the Swarm's newer
## broods) or "" for a fleet's.
func crew(s: Dictionary) -> String:
	if s.get("hunter", false):
		return "hunter"
	if s.get("police", false) and str(s.fac) == "concord":
		return "police"          # the Clans and the Swarm police with their own ships
	return "vharr" if str(s.fac) == "vharr" else str(s.get("crew", ""))

## [model, scale] of a crew's own ship, or [] when it flies a fleet's.
func crew_ship(v, s: Dictionary) -> Array:
	var cs: Array = FStyle.crew_ship(crew(s), str(s.cls), int(s.get("id", 0)))
	if not cs.is_empty() and v.has_sprite(str(cs[0])):
		return cs
	var b := bought(s)
	if b == "" or not v.has_sprite(b):
		return []
	return [b, float(FStyle.BOUGHT_LEN[str(s.cls)]) * float(v.VOXEL) / float(v.size_of(b).x)]

## The yard-built hull a fleet's warship flies (faction_style.gd BOUGHT), "" for
## the fleet's own design or anyone outside the fleets.
func bought(s: Dictionary) -> String:
	if crew(s) != "" or s.has("model"):
		return ""
	return FStyle.bought(str(s.fac), str(s.cls), int(s.get("id", 0)))

const COAT_SLOT := 52           # tint slot of the one ship here in auction colours

## The tint of a ship in colours of its own (careers/auctions.gd wear()).
func coat_of(v, s: Dictionary) -> Color:
	if not s.has("coat"):
		return Color(0, 0, 0, 1)
	if str(v.get_meta("coat", "")) != str(s.coat):
		v.set_meta("coat", str(s.coat))
		v.lots.erase(COAT_SLOT)
		Refit.coat(v, COAT_SLOT, Refit.paint_def(str(s.coat)), int(s.coat_hull))
	return Color(COAT_SLOT / 255.0, 0, 0, 1)

## What to call a ship: a crew's by its own name ("Grapnel"), else "".
func crew_ship_name(s: Dictionary) -> String:
	var cs: Array = FStyle.crew_ship(crew(s), str(s.cls), int(s.get("id", 0)))
	return str(cs[0]).get_slice("_", 2).capitalize() if not cs.is_empty() else ""

## Red and blue beacons on a police ship, one side then the other.
func beacons(v, p: Vector2, a: float, r: float):
	var port := fmod(float(g.time) * 2.2, 1.0) < 0.5
	v.add_light(p + Vector2(0, r * (-0.3 if port else 0.3)).rotated(a), 16.0, 60.0, Color("#ff3b3b") if port else Color("#4aa8ff"), 1.1)

const TURRET_ZOOM := 0.3       # further out than this a warship's turrets stay still

## A warship's turrets: on what it last shot at, ahead when that was a while
## ago. null: too small on screen to tell, so it is drawn in one piece.
func war_parts(v, s: Dictionary, model: String, a: float):
	if float(g.zoom) < TURRET_ZOOM or g.vworld.fit.Parts.works(v, model).is_empty():
		return null
	var at = null
	var since: float = float(g.time) - float(s.get("fx_t", -99.0))
	if since < 2.5 and s.has("fx_to"):
		at = ((s.fx_to as Vector2) - (s.p as Vector2)).angle()
	return g.vworld.fit.parts.of_ship(v, model, int(s.id), a, at, since < 0.15, 1.0)

## Voxel pass (called from the voxel layer).
func draw_voxel(v, wi: int):
	var d = g.drawer
	var w: Dictionary = g.S.worlds[wi]
	var ab = g.get("abilities")
	for s in w.get("warships", []):
		if not d.visible(s.p, 160.0) or d.behind(s.p):
			continue
		if g.get("foeab") != null and g.foeab.hidden(s):
			# cloaked (foe_abilities.gd): only a few flecks of its hull show
			var hid := styled(v, s)
			if hid != "":
				v.put(hid, s.p, float(s.a), 1.0, v.energy(g.foeab.def("cloak").col, -0.35, 0.95))
			continue
		var fac := str(s.fac)
		var nm := styled(v, s)
		var cs := crew_ship(v, s)
		# a ship stunned by an ability rocks, spins and is knocked up off the
		# plane (abilities.gd wobble, lift)
		var sa: float = float(s.a) + (ab.wobble(s) if ab != null else 0.0)
		var up: float = ab.lift(s) if ab != null else 0.0
		if s.has("model") and v.has_sprite(str(s.model)):
			# a raided traffic ship keeps its own hull (traffic.gd ambush)
			v.put(str(s.model), s.p, sa, float(s.get("sc", 1.0)), coat_of(v, s), up)
			if not s.get("disabled", false):
				var fire := KithShips.flame(str(s.model), g.strikes.ENGINE)
				for e in v.anchor(str(s.model), "engine", s.p, sa, float(s.get("sc", 1.0))):
					v.add_light(e - Vector2.from_angle(sa) * 6.0, 5.0, 40.0, fire, 0.8)
					g.strikes.plume(v, e, Vector2.from_angle(sa + PI), 0.7, fire, clampf(v.size_of(str(s.model)).x * float(s.get("sc", 1.0)) / 70.0, 0.5, 2.0))
		elif not cs.is_empty():
			v.put(str(cs[0]), s.p, sa, float(cs[1]), Color(0, 0, clampf(float(s.get("hit_t", 0.0)), 0.0, 1.0), 1), up)
			var cd: Dictionary = FStyle.CREWS.get(crew(s), FStyle.fx(fac))
			if not s.get("disabled", false):
				g.vworld.crew_plumes(cd.plume, str(cs[0]), s.p, sa, 0.8, float(cs[1]))
				if cd.get("beacons", false):
					beacons(v, s.p, sa, v.size_of(str(cs[0])).y * float(cs[1]))
		elif nm != "" and g.vworld.has_method("draw_ship"):
			var hitf := clampf(float(s.get("hit_t", 0.0)), 0.0, 1.0)
			g.vworld.draw_ship(v, fac, "turret" if str(s.cls) == "pdturret" else str(s.cls), s.p, sa, hitf, up, war_parts(v, s, nm, sa))
			if str(s.cls) != "pdturret" and (str(s.state) != "idle" or fac != "you"):
				g.vworld.ship_plumes(fac, nm, s.p, sa, 0.8, g.vworld.fit.parts.foes.get(int(s.id)))
		else:
			var m := model(s)
			if not v.has_sprite(str(m[0])):
				continue
			v.put(str(m[0]), s.p, sa, float(m[1]), Color(0, 0, 0, 1), up)
			if str(s.state) != "idle" or fac != "you":
				for e in v.anchor(str(m[0]), "engine", s.p, sa, float(m[1])):
					v.add_light(e - Vector2.from_angle(sa) * 6.0, 5.0, 40.0, glow(fac), 0.8)
		var tm := str(s.model) if s.has("model") and v.has_sprite(str(s.model)) else str(cs[0]) if not cs.is_empty() else nm
		if tm != "" and not s.get("disabled", false):
			Thrusters.other(v, "w%d" % int(s.id), tm, s.p, sa, float(s.get("sc", 1.0)) if s.has("model") else float(cs[1]) if not cs.is_empty() else 1.0, up, (s.p as Vector2).y, float(g.time), float(g.zoom),
				Thrusters.BLUE if s.has("model") else FStyle.CREWS.get(crew(s), FStyle.fx(fac)).plume.col)
		if s.has("fx_t") and float(g.time) - float(s.fx_t) < 0.15:
			g.vworld.faction_beam(fac, g.vworld.fit.parts.foe_muzzle(v, nm, int(s.id), s.p, sa, int(float(s.fx_t) * 7.0)) if nm != "" and cs.is_empty() else s.p, s.fx_to, clampf(sqrt(g.combat.dps(s)) * 0.25, 0.6, 3.0))
	if g.get("battle") != null:
		g.battle.draw_voxel(v)
		g.bfields.draw_voxel(v)
	g.epod.draw_voxel(v)
	for x in w.get("wrecks", []):
		var wm := wreck_model(x)
		if d.visible(x.p, 80.0) and not d.behind(x.p) and v.has_sprite(wm) and not g.blasts.hulk_at(x.p):
			v.put(wm, x.p, float(x.p.x) * 0.013, 1.0)
	# job board salvage wrecks
	for o in g.S.contracts.active:
		if str(o.kind) == "salvage" and int(o.planet) == wi and not o.has("sweep"):
			var jm := salvage_model(o)
			if d.visible(o.site, 80.0) and not d.behind(o.site) and v.has_sprite(jm):
				v.put(jm, o.site, float(o.id) * 0.7, 1.4)
	# the hull taking shape in each shipyard
	var q: Dictionary = g.combat.building(wi)
	var yard: Dictionary = g.combat.shipyard(wi)
	if not q.is_empty() and not yard.is_empty() and str(q.cls) != "pdturret":
		var c0: Vector2 = yard.p + Vector2(0, -70)
		if v.has_sprite(FStyle.BUILD_SCAFFOLD):
			v.put(FStyle.BUILD_SCAFFOLD, c0, 0.0, 1.0)
			var stage := clampi(int(float(q.prog) * 3.0), 0, 2)
			if float(q.prog) < 0.85 and v.has_sprite(FStyle.BUILD_STAGES[stage]):
				v.put(FStyle.BUILD_STAGES[stage], c0, 0.0, 1.0)
			elif v.has_sprite(FStyle.ship("you", str(q.cls))):
				v.put(FStyle.ship("you", str(q.cls)), c0, 0.0, 1.0)
			return
		var nm: String = "vx_war_" + str(PLAYER_MODEL.get(str(q.cls), ["fighter"])[0])
		if v.has_sprite(nm):
			v.put(nm, yard.p + Vector2(0, -70), 0.0, float(PLAYER_MODEL[str(q.cls)][1]) * (0.55 + 0.45 * float(q.prog)))

## 2D pass: fallback silhouettes, bars, wrecks and warnings.
func draw(d, wi: int):
	var ci: CanvasItem = d.ci
	var w: Dictionary = g.S.worlds[wi]
	var px := 1.0 / maxf(0.05, float(g.zoom))
	for x in w.get("wrecks", []):
		if d.visible(x.p, 40.0) and not d.behind(x.p):
			if g.vworld != null and g.vworld.layer.has_sprite(wreck_model(x)):
				if str(x.fac) != "you" and not g.blasts.hulk_at(x.p):
					d.label(x.p + Vector2(0, -22), "WRECK", Color(0.8, 0.8, 0.7, 0.8), 8)
				continue
			var c := Color(0.45, 0.42, 0.4)
			for i in range(5):
				var a := float(i) * 1.3 + float(x.p.x) * 0.01
				ci.draw_line(x.p + Vector2.from_angle(a) * 4.0, x.p + Vector2.from_angle(a) * (10.0 + i * 2.0), c, 3.0)
			ci.draw_circle(x.p, 3.0, glow(str(x.fac)) * Color(1, 1, 1, 0.5 + 0.5 * sin(float(g.time) * 4.0)))
			if str(x.fac) != "you":
				d.label(x.p + Vector2(0, -22), "WRECK", Color(0.8, 0.8, 0.7, 0.8), 8)
	for s in w.get("warships", []):
		if not d.visible(s.p, 80.0) or d.behind(s.p):
			continue
		var size := sqrt(float(g.combat.cls(str(s.cls)).hp)) / 8.0
		if not has_model(s):
			if str(s.fac) == "you":
				draw_player_ship(ci, s, size)
			else:
				g.factions.draw_ship(ci, s.p, float(s.a), str(s.fac), clampf(size, 0.8, 6.0))
		var mh: float = g.combat.hp_cap(s)
		if float(s.hp) < mh * 0.999 or str(s.state) == "engage":
			var wbar := 18.0 + size * 6.0
			var at: Vector2 = s.p + Vector2(-wbar * 0.5, -14.0 - size * 6.0)
			ci.draw_rect(Rect2(at, Vector2(wbar, 3.0 * px * 0.5 + 2.0)), Color(0, 0, 0, 0.6))
			ci.draw_rect(Rect2(at, Vector2(wbar * clampf(float(s.hp) / mh, 0.0, 1.0), 2.0 * px * 0.5 + 1.5)), Color("#8fe07a") if str(s.fac) == "you" else glow(str(s.fac)))
		if str(s.fac) != "you" and s.get("raid", false):
			ci.draw_arc(s.p, 16.0 + size * 5.0, 0, TAU, 16, Color(glow(str(s.fac)), 0.5), 1.5 * px * 0.5 + 1.0)
	if g.get("battle") != null:
		g.battle.draw(d)
	# shipyard scaffold around the hull being built
	var q: Dictionary = g.combat.building(wi)
	var yard: Dictionary = g.combat.shipyard(wi)
	if not q.is_empty() and not yard.is_empty() and str(q.cls) != "pdturret":
		var c0: Vector2 = yard.p + Vector2(0, -70)
		var r := 26.0 + sqrt(float(g.combat.cls(str(q.cls)).hp)) * 0.8
		var sc := Color(0.35, 0.75, 1.0, 0.55)
		for i in range(4):
			var a := PI / 4.0 + i * PI / 2.0
			ci.draw_line(c0 + Vector2.from_angle(a) * r, c0 + Vector2.from_angle(a) * r * 0.6, sc, 2.0)
		ci.draw_rect(Rect2(c0 - Vector2(r, r * 0.6), Vector2(r * 2.0, r * 1.2)), sc, false, 1.5)
		if not has_model({"fac": "you", "cls": str(q.cls)}):
			draw_player_ship(ci, {"p": c0, "a": 0.0}, (sqrt(float(g.combat.cls(str(q.cls)).hp)) / 8.0) * (0.5 + 0.5 * float(q.prog)))
		ci.draw_rect(Rect2(c0 + Vector2(-r, r * 0.6 + 4.0), Vector2(r * 2.0 * float(q.prog), 3.0)), Color("#ffc457"))
		d.label(c0 + Vector2(0, r * 0.6 + 18.0), "BUILDING %s %d%%" % [str(g.combat.cls(str(q.cls)).name).to_upper(), int(float(q.prog) * 100.0)], Color("#ffc457"), 8)
	# raid warning: where the attack will come from
	var rd: Dictionary = w.get("raid", {})
	if rd.get("warned", false) and rd.has("at"):
		var p2: Vector2 = rd.at
		var pulse := 0.5 + 0.5 * sin(float(g.time) * 6.0)
		ci.draw_arc(p2, 60.0 + pulse * 30.0, 0, TAU, 24, Color(g.factions.color(str(rd.fac)), 0.6), 3.0 * px * 0.5 + 1.0)
		d.label(p2 + Vector2(0, -110), "RAID INBOUND  %ds" % int(maxf(0.0, float(rd.t))), g.factions.color(str(rd.fac)), 16)

func draw_player_ship(ci: CanvasItem, s: Dictionary, size: float):
	var f := Vector2.from_angle(float(s.a))
	var r := f.orthogonal()
	var k := clampf(size, 0.8, 6.0)
	var p: Vector2 = s.p
	var pts := PackedVector2Array([p + f * 13 * k, p + r * 6 * k, p - f * 9 * k + r * 7 * k, p - f * 9 * k - r * 7 * k, p - r * 6 * k])
	ci.draw_colored_polygon(pts, Color("#d8d4ca"))
	pts.append(pts[0])
	ci.draw_polyline(pts, Color("#3d4859"), 1.2 * k)
	ci.draw_line(p - f * 2 * k + r * 4 * k, p - f * 2 * k - r * 4 * k, Color("#f39a2b"), 2.5 * k)
	ci.draw_circle(p - f * 9 * k, 2.2 * k, Color("#56d8ff"))
