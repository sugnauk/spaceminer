extends RefCounted
## Endgame (factions stage 7): milestones, victory paths, the Vharr war
## arc and Concord relic sites.
##
## Galaxy share (your sectors out of every sector in the galaxy) stays the
## main measure. Milestones mark progress in eight areas. Four victory
## paths can each be won once, and play always continues afterwards.
##
## State: S.endgame = {milestones: {key: time}, victories: {path: time},
## arc: {...}, relics: {wi: {k, prog, done}}}.

var g

const CATS := ["territory", "population", "industry", "technology", "economy", "military", "diplomacy", "megastructures"]
const CAT_NAMES := {"territory": "Territory", "population": "Population", "industry": "Industry", "technology": "Technology",
	"economy": "Economy", "military": "Military", "diplomacy": "Diplomacy", "megastructures": "Megastructures"}

## Three tiers per area: [threshold, name, credits reward, bonus credits
## (pre-v0.57 research reward, paid at 5 CR a point)].
const MILESTONES := {
	"territory": [[0.05, "Frontier", 20000, 100], [0.15, "Sector power", 200000, 400], [0.35, "Galactic power", 2000000, 1500]],
	"population": [[1000, "First settlers", 20000, 100], [10000, "Thriving worlds", 200000, 400], [60000, "Star nation", 2000000, 1500]],
	"industry": [[100, "Production line", 10000, 50], [2000, "Industrial base", 150000, 300], [20000, "Industrial titan", 1500000, 1200]],
	"technology": [[8, "Engineers", 10000, 0], [20, "Innovators", 150000, 0], [30, "Masters of science", 1500000, 0]],
	"economy": [[1e6, "Solvent", 0, 100], [1e8, "Magnate", 0, 500], [1e10, "Galactic bank", 0, 2000]],
	"military": [[5, "Blooded", 20000, 50], [50, "Veteran navy", 200000, 300], [300, "Grand fleet", 2000000, 1200]],
	"diplomacy": [[1, "Friends abroad", 20000, 100], [2, "Trusted partner", 200000, 400], [3, "Peacemaker", 2000000, 1500]],
	"megastructures": [[1, "Wonder builder", 100000, 300], [2, "Architect", 500000, 800], [4, "Shaper of stars", 3000000, 2500]],
}

const PATHS := {
	"territory": {"name": "Territorial victory", "desc": "Hold half of every sector in the galaxy."},
	"economy": {"name": "Economic victory", "desc": "Earn 50 billion credits with colonies paying 2,000 CR a second in taxes."},
	"technology": {"name": "Technological victory", "desc": "Own every plan sold in the galaxy's shops and acquire every faction technology."},
	"diplomacy": {"name": "Diplomatic victory", "desc": "Be Allied with the Rustbanner Clans and the Concord while the Vharr are no longer Hostile."},
}

const ARC_ESCALATION := 5.0
const ARC_WAVES := 3
const RELIC_EXCAVATE := 20.0
const RELIC_RANGE := 140.0

func _init(game):
	g = game

func state() -> Dictionary:
	if not g.S.has("endgame"):
		g.S.endgame = {"milestones": {}, "victories": {}, "arc": {}, "relics": {}, "tick": 0.0}
	return g.S.endgame

# ---------------------------------------------------------------- measures

## Your share of every sector in the galaxy (0..1). The galaxy module
## (stage 6) provides the full count once it exists.
func galaxy_share() -> float:
	var gs = g.get("galaxy_sim")
	if gs != null and gs.has_method("share"):
		return float(gs.share("you"))
	var mine := 0
	for wi in range(g.S.worlds.size()):
		if not g.S.worlds[wi].get("stub", false):
			mine += g.claims.owned_count(wi)
	var total: int = maxi(1, g.db.planets.size() * g.claims.SECTORS)
	return float(mine) / float(total)

func population() -> float:
	var n := 0.0
	for wi in range(g.S.worlds.size()):
		if g.colonies.stage(wi) > 0:
			n += float(g.colonies.colony(wi).pop)
	return n

func colony_taxes() -> float:
	var n := 0.0
	for wi in range(g.S.worlds.size()):
		n += g.colonies.tax_rate(wi)
	return n

func foreign_tech() -> int:
	var f = g.get("ftech")
	if f != null:
		return f.owned_count()
	return g.combat.foreign_count()

func foreign_total() -> int:
	var f = g.get("ftech")
	if f != null:
		return f.DEFS.size()
	return g.combat.TECH.size()

func allies() -> int:
	var n := 0
	for k in ["rust", "concord"]:
		if g.factions.standing(k) >= 50.0:
			n += 1
	return n

func megas_done() -> int:
	var n := 0
	for key in g.S.mega:
		var def: Dictionary = g.db.mega_by_key.get(key, {})
		if not def.is_empty() and int(g.S.mega[key].stage) >= def.stages.size():
			n += 1
	return n

func measure(cat: String) -> float:
	match cat:
		"territory": return galaxy_share()
		"population": return population()
		"industry": return float(int(g.S.stats.get("manufactured", 0)) + int(g.S.stats.get("colony_made", 0)))
		"technology": return float(g.plans.owned_count() + foreign_tech())
		"economy": return float(g.S.earned)
		"military": return float(g.S.stats.get("ships_destroyed", 0))
		"diplomacy":
			var d := float(allies())
			if g.factions.standing("vharr") > -50.0 and allies() >= 2:
				d += 1.0
			return d
		"megastructures": return float(megas_done())
	return 0.0

# ---------------------------------------------------------------- milestones

func milestone_key(cat: String, tier: int) -> String:
	return "%s_%d" % [cat, tier]

func reached(cat: String, tier: int) -> bool:
	return state().milestones.has(milestone_key(cat, tier))

func tier_of(cat: String) -> int:
	var n := 0
	for t in range(3):
		if reached(cat, t):
			n = t + 1
	return n

func check_milestones():
	var st := state()
	for cat in CATS:
		var v := measure(cat)
		for t in range(3):
			var m: Array = MILESTONES[cat][t]
			if reached(cat, t) or v < float(m[0]):
				continue
			st.milestones[milestone_key(cat, t)] = float(g.S.play_time)
			if float(m[2]) > 0.0:
				g.earn(float(m[2]))
			if float(m[3]) > 0.0:
				g.earn(float(m[3]) * 5.0)
			g.notify("Milestone: %s (%s)" % [m[1], CAT_NAMES[cat]], Color("#ffd27a"))
			if g.goals:
				g.goals.on_milestone(cat, t)
			g.progress.show_banner("MILESTONE: " + str(m[1]).to_upper(), CAT_NAMES[cat] + " tier %d" % (t + 1), Color("#ffd27a"), 3)

func milestone_count() -> int:
	return state().milestones.size()

# ---------------------------------------------------------------- victory

func path_progress(p: String) -> float:
	match p:
		"territory":
			return clampf(galaxy_share() / 0.5, 0.0, 1.0)
		"economy":
			return clampf(minf(float(g.S.earned) / 5e10, colony_taxes() / 2000.0), 0.0, 1.0)
		"technology":
			var total: int = g.db.data.PLANS.size() + foreign_total()
			return clampf(float(g.plans.owned_count() + foreign_tech()) / float(total), 0.0, 1.0)
		"diplomacy":
			var v := float(allies()) / 2.0 * 0.8
			if g.factions.standing("vharr") > -50.0:
				v += 0.2
			return clampf(v, 0.0, 1.0)
	return 0.0

func won(p: String) -> bool:
	return state().victories.has(p)

func check_victory():
	var st := state()
	for p in PATHS:
		if won(p) or path_progress(p) < 1.0:
			continue
		st.victories[p] = float(g.S.play_time)
		g.notify("%s! The galaxy will remember this. Play on as long as you like." % PATHS[p].name, Color("#ffd27a"))
		g.progress.show_banner(str(PATHS[p].name).to_upper(), "You can keep playing", Color("#ffd27a"), 5)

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
		if not vharr_present(wi):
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
	var size: float = 25000.0 * pow(2.0, int(a.wave)) * (1.0 + g.combat.escalation() * 0.25)
	var e: Dictionary = g.factions.econ("vharr")
	e.credits = float(e.credits) + size  # the war chest comes from the Vharr homeworlds
	var n: int = g.combat.launch(wi, "vharr", size, g.combat.raid_origin(wi, "vharr"), true)
	a.live = n > 0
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
		check_milestones()
		check_victory()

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
	for i in range(6):
		var a := TAU * i / 6.0 + float(g.time) * 0.2
		ci.draw_line(p + Vector2.from_angle(a) * 18.0, p + Vector2.from_angle(a) * 30.0, Color(col, 0.6), 3.0)
	ci.draw_circle(p, 10.0 + pulse * 4.0, Color(col, 0.5))
	ci.draw_arc(p, RELIC_RANGE, 0.0, TAU, 48, Color(col, 0.18 + 0.1 * pulse), 1.5)
	if float(r.prog) > 0.0:
		ci.draw_arc(p, 40.0, -PI / 2.0, -PI / 2.0 + TAU * float(r.prog), 32, col, 4.0)
	d.label(p + Vector2(0, -50), "CONCORD RELIC SITE" + ("  %d%%" % int(float(r.prog) * 100.0) if float(r.prog) > 0.0 else ""), col, 8)
