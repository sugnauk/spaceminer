extends RefCounted
## Endgame (factions stage 7): the Vharr war arc and Concord relic sites.
##
## v0.71: galaxy share, the eight milestone areas and the four victory paths
## are gone: the late game is an open sandbox of stations you own.
##
## State: S.endgame = {arc: {...}, relics: {wi: {k, prog, done}}}.

var g

const ARC_ESCALATION := 5.0
const ARC_WAVES := 3
const RELIC_EXCAVATE := 20.0
const RELIC_RANGE := 140.0

func _init(game):
	g = game

func state() -> Dictionary:
	if not g.S.has("endgame"):
		g.S.endgame = {"arc": {}, "relics": {}, "tick": 0.0}
	return g.S.endgame

# ---------------------------------------------------------------- war arc

## The Vharr incursion: once your territory grows large, the Vharr launch
## three escalating waves at your most valuable settled planet. Beating
## all three breaks their offensive and impresses the other factions.
func step_arc(dt: float):
	var a: Dictionary = state().arc
	if a.get("done", false):
		return
	if a.is_empty():
		if g.combat.escalation() < ARC_ESCALATION or target_world() < 0:
			return
		a.wave = 0
		a.t = 90.0
		a.wi = target_world()
		g.combat.alert("Vharr incursion: their war fleets are massing against %s" % g.db.planets[int(a.wi)].name, g.factions.color("vharr"))
		return
	if not g.combat.raids_allowed("vharr", int(a.wi)):
		return  # a truce pauses the offensive
	var wi := int(a.wi)
	if a.get("live", false):
		# a wave is a fleet battle (galaxy_events.open_arc); saves from
		# before it still have raiders to clear
		var ev: Dictionary = g.gevents.get_event(int(a.get("ev", -1)))
		if a.has("ev") and (ev.is_empty() or ev.get("done", false)):
			a.live = false
			a.erase("ev")
			if not ev.get("won", false):
				a.t = 180.0
				g.combat.alert("The Vharr hold the field at %s. They will strike again" % g.db.planets[wi].name, g.factions.color("vharr"))
				return
			a.beaten = true
		if a.get("beaten", false) or (not a.has("ev") and not vharr_present(wi)):
			a.erase("beaten")
			a.live = false
			a.wave = int(a.wave) + 1
			if int(a.wave) >= ARC_WAVES:
				a.done = true
				g.earn(500000.0)
				g.factions.change("rust", 10.0, "Broke the Vharr incursion")
				g.factions.change("concord", 10.0, "Broke the Vharr incursion")
				g.S.stats["arc_won"] = 1
				g.combat.alert("The Vharr incursion is broken: +500K CR, and the other factions take notice", Color("#7be07b"), false)
				return
			a.t = 120.0
			g.combat.alert("Wave %d of %d beaten. The Vharr regroup" % [int(a.wave), ARC_WAVES], Color("#7be07b"), false)
		return
	a.t = float(a.t) - dt
	if float(a.t) > 0.0:
		return
	# each wave is bigger; the Concord line that meets it grows less
	var size: float = (38.0 + 24.0 * int(a.wave)) * (1.0 + minf(0.4, g.combat.escalation() * 0.03))
	a.ev = int(g.gevents.open_arc(wi, size, 38.0 + 20.0 * int(a.wave)).id)
	a.live = true
	g.combat.alert("Vharr incursion wave %d of %d strikes %s" % [int(a.wave) + 1, ARC_WAVES, g.db.planets[wi].name], g.factions.color("vharr"))

func target_world() -> int:
	var best := -1
	var best_v := -1.0
	for wi in range(mini(int(g.S.unlocked), g.S.worlds.size())):
		if g.S.worlds[wi].get("stub", false):
			continue
		var v := float(g.claims.owned_count(wi)) + float(g.colonies.stage(wi)) * 10.0
		if v > best_v:
			best_v = v
			best = wi
	return best

func vharr_present(wi: int) -> bool:
	for s in g.S.worlds[wi].get("warships", []):
		if str(s.fac) == "vharr":
			return true
	return false

# ---------------------------------------------------------------- relic sites

## Concord relic sites: one ancient site appears in an unowned sector on
## each charted planet from the fourth on. Fly your ship to it and hold
## position to excavate it for credits and Concord technology.
func relic(wi: int) -> Dictionary:
	var rs: Dictionary = state().relics
	if rs.has(wi):
		return rs[wi]
	if wi < 3 or g.S.worlds[wi].get("stub", false):
		return {}
	var secs: Array = g.claims.sectors(wi)
	var k := (wi * 5 + 3) % secs.size()
	for d in range(secs.size()):
		var kk := (k + d) % secs.size()
		if not secs[kk].get("home", false):
			k = kk
			break
	rs[wi] = {"k": k, "prog": 0.0, "done": false}
	return rs[wi]

func relic_pos(wi: int) -> Vector2:
	var r := relic(wi)
	if r.is_empty():
		return Vector2.INF
	return g.claims.centre(wi, int(r.k), float(g.rocks.ring(wi).w) * 0.5 + 120.0)

func step_relic(wi: int, dt: float, ship_pos: Vector2):
	var r := relic(wi)
	if r.is_empty() or r.done:
		return
	if ship_pos.distance_to(relic_pos(wi)) > RELIC_RANGE:
		r.prog = maxf(0.0, float(r.prog) - dt * 0.25)
		return
	r.prog = float(r.prog) + dt / RELIC_EXCAVATE
	if float(r.prog) >= 1.0:
		r.done = true
		g.ffx.relic_won(relic_pos(wi))
		g.earn(2000.0 + 500.0 * wi)
		g.S.stats["relics"] = int(g.S.stats.get("relics", 0)) + 1
		var f = g.get("ftech")
		if f != null:
			f.add_salvage("concord", 2)
		else:
			var nv: Dictionary = g.combat.navy()
			nv.frag["concord"] = int(nv.frag.get("concord", 0)) + 2
			g.combat.check_fragments("concord")
		g.factions.change("concord", 3.0, "Recovered a relic")
		g.combat.alert("Concord relic recovered at %s: +%s CR and Concord fragments" % [g.db.planets[wi].name, g.fmt(2000.0 + 500.0 * wi)], Color("#7fd6ff"), false)

# ---------------------------------------------------------------- tick

func step(wi: int, dt: float, ship_pos: Vector2):
	step_relic(wi, dt, ship_pos)
	var st := state()
	st.tick = float(st.tick) + dt
	if float(st.tick) >= 1.0:
		step_arc(float(st.tick))
		st.tick = 0.0

func draw(d, wi: int):
	var r := relic(wi)
	if r.is_empty() or r.done:
		return
	var p := relic_pos(wi)
	if not d.visible(p, 120.0) or d.behind(p):
		return
	var ci: CanvasItem = d.ci
	var pulse := 0.5 + 0.5 * sin(float(g.time) * 2.5)
	var col := Color("#7fd6ff")
	var solid: bool = g.ffx.near()
	for i in range(0 if solid else 6):
		var a := TAU * i / 6.0 + float(g.time) * 0.2
		ci.draw_line(p + Vector2.from_angle(a) * 18.0, p + Vector2.from_angle(a) * 30.0, Color(col, 0.6), 3.0)
	if not solid:
		ci.draw_circle(p, 10.0 + pulse * 4.0, Color(col, 0.5))
	ci.draw_arc(p, RELIC_RANGE, 0.0, TAU, 48, Color(col, 0.18 + 0.1 * pulse), 1.5)
	if float(r.prog) > 0.0 and not solid:
		ci.draw_arc(p, 40.0, -PI / 2.0, -PI / 2.0 + TAU * float(r.prog), 32, col, 4.0)
	d.label(p + Vector2(0, -132 if solid else -50), "CONCORD RELIC SITE" + ("  %d%%" % int(float(r.prog) * 100.0) if float(r.prog) > 0.0 else ""), col, 8)
