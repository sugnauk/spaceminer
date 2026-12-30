extends RefCounted
## Developer mode's jumps (devmode.gd, `g.devmode.jump`): straight to a boss,
## a giant beast, a mission, a story chapter or a place, from wherever you are,
## with gear that suits it. Only ever in the test game (devmode.start_test()),
## a copy of your save, so what a jump skips or breaks never reaches the real one.
##
## CATS lists the pickers, list(cat) what each offers ([key, name], read from
## the game's own tables, so a new boss, beast, mission or story step turns up
## by itself) and go(spec) does it. spec: {cat, key, tier (0: as designed), kit}.
## From space it happens at once; from anywhere else (docked, landed, on a site)
## the test game is saved and reloaded first, and `pending` carries the jump over.

const Tiers := preload("res://src/careers/tiers.gd")

const CATS := [
	["boss", "Bosses", "A named boss's contract, at the door"],
	["giant", "Giant beasts", "On the ground where one lives, hunt under way"],
	["wild", "Giants met by chance", "The same grounds with no contract: it leaves you alone until you shoot it"],
	["foot", "On-foot missions", "Any contract type, on a site in space or on a planet"],
	["run", "Linked runs", "Any job of a run, or its boss"],
	["story", "Story chapters", "Any step of any story, its job taken"],
	["event", "Things that happen in space", "A giant fought in your ship, trouble on the way, a ship to board"],
	["place", "Stations and bases", "Straight aboard: stations, motherships, war bases, criminal bases, your own"],
	["ground", "Cities and planets", "Down on the ground beside your ship"],
]
const KITS := {
	"auto": "Gear to suit it",
	"own": "My own gear",
	"starter": "Starter gear",
	"mid": "Mid-game gear",
	"late": "Late-game gear",
	"elite": "Best gear",
}
## set: a whole armour set, guns: [key, grade] in order.
const GEAR := {
	"starter": {"set": "", "pack": "", "guns": [["pistol", 0]], "pens": 2, "nades": 2},
	"mid": {"set": "marine", "pack": "fieldpack", "guns": [["rifle", 1], ["pistol", 0]], "pens": 4, "nades": 2},
	"late": {"set": "bastion", "pack": "mule", "guns": [["rifle", 2], ["shotgun", 2], ["revolver", 1]], "pens": 5, "nades": 3},
	"elite": {"set": "aegis", "pack": "mule", "guns": [["energy", 3], ["arc9", 3], ["revolver", 3]], "pens": 5, "nades": 4},
}
const HIGH := ["rooftop", "afterhours"]          # played over a city, reached by a lift

static var pending := {}                         # a jump waiting for the game to reload

var g

func _init(game):
	g = game

# ------------------------------------------------------------- what there is

func list(cat: String) -> Array:
	var out: Array = []
	match cat:
		"boss":
			for k in g.bosses.TABLE:
				out.append([k, str(g.bosses.TABLE[k].name)])
		"giant", "wild":
			for k in g.giants.KINDS:
				var forms: Dictionary = g.giants.KINDS[k].get("forms", {})
				if forms.size() < (g.giants.KINDS[k].biomes as Array).size():
					out.append([k, str(g.giants.KINDS[k].name)])
				for f in g.giants.FORMS:
					if f in forms.values():
						out.append([k + ":" + str(f), str(g.giants.FORMS[f].name)])
		"foot":
			for k in g.ground.TYPES:
				out.append(["site:" + k, "%s  (in space)" % str(g.ground.TYPES[k].name)])
			for k in g.ground.DEEP_TYPES:
				var td: Dictionary = g.ground.DEEP_TYPES[k]
				for sv in td.legal + td.illegal:
					out.append(["deep:%s/%s" % [k, sv], "%s: %s  (in space)" % [str(td.name), str(sv)]])
			for k in g.ground.SURFACE_TYPES:
				out.append(["land:" + k, "%s  (%s)" % [str(g.ground.SURFACE_TYPES[k].name), "city" if _city(k) else "planet"]])
		"run":
			for k in g.runs.RUNS:
				var nm := str(g.runs.RUNS[k].name)
				for i in range(g.runs.STEPS):
					out.append(["%s:%d" % [k, i], "%s, %d: %s" % [nm, i + 1, str(g.runs.step_def(k, i).name)]])
				out.append(["%s:%d" % [k, g.runs.STEPS], "%s, last: %s" % [nm, str(g.runs.boss(k).name)]])
		"story":
			for k in g.story.keys():
				var d: Dictionary = g.story.def(k)
				var n: int = g.story.steps(k).size()
				for i in range(n):
					out.append(["%s:%d" % [k, i], "%s, chapter %d" % [str(d.name), i + 1]])
				if d.has("flagship") or d.has("lastwar"):
					out.append(["%s:%d" % [k, n], "%s, the last battle" % str(d.name)])
				elif not d.has("ending"):
					out.append(["%s:%d" % [k, n], "%s, finale" % str(d.name)])
		"event":
			for k in g.deep.PLACES:
				out.append(["deep:" + k, "Giant in space: %s" % str(g.deep.PLACES[k].name)])
			out.append(["board", "A disabled pirate ship to board"])
			for k in g.travel_events.KINDS:
				out.append([k, {"distress": "A distress call", "ambush": "A pirate ambush", "derelict": "A dead ship", "storm": "A storm"}.get(k, str(k).capitalize())])
		"place":
			out.append(["home", "Your home base"])
			for si in range(g.db.systems.size()):
				if not g.exchange.spots(g.universe.station_planet(si)).is_empty():
					out.append(["station:%d" % si, "Station: %s" % str(g.db.systems[si].name)])
			out.append(["gallows", "Criminal base: Gallows Rock"])
			for m in g.mothers.all():
				out.append(["mother:" + str(m.id), "%s: %s" % ["Mothership" if str(m.kind) == "ship" else "War base", str(m.name)]])
			if g.fermata.wi() >= 0:
				out.append(["fermata", "Home ship: the Fermata"])
			for k in g.haunts.HOMES:
				out.append(["boss_home:" + k, "Where a boss lives: %s" % str(g.haunts.HOMES[k].name)])
				out.append(["boss_home:%s:after" % k, "... and once it is dead: %s" % str(g.haunts.HOMES[k].name)])
			out.append(["casino", "Casino: the Perihelion"])
			for w in g.bigjob.WAYS:
				out.append(["bigjob:" + w, "The heist on the casino: %s" % str(g.bigjob.WAYS[w].name).to_lower()])
			for c in ["cinder_hand", "lantern"]:
				var job: Dictionary = g.crewwork.LADDER[c].jobs[3]
				for w in g.crewwork.WAYS[job.k]:
					out.append(["%s:%s" % [job.k, w], "%s: %s" % [job.name, str(g.crewwork.WAYS[job.k][w].name).to_lower()]])
			for k in g.bmarket.LABS:
				out.append(["druglab:" + k, "Hit the lab: %s" % str(g.bmarket.LABS[k][0])])
			for id in g.yards.PLACES:
				out.append(["line:" + id, "Old freight line: %s" % str(g.line.STATIONS[id].name)])
			for id in g.dens.DENS:
				if g.dens.si_of(id) >= 0:
					out.append(["den:" + id, "Criminal base: %s" % str(g.dens.DENS[id].name)])
		"ground":
			# cities, then the outposts and their stores, then open ground
			var ranks: Array = [[], [], []]
			for s in g.sites.all():
				if not s.get("story", false):
					var wild: bool = str(s.get("foe", "")) != ""
					ranks[0 if str(s.kind) == "city" else (2 if wild else 1)].append([str(s.key), ("City: %s, %s" if str(s.kind) == "city" else "%s, %s") % [str(s.name), g.sites.body_name(s)]])
			for x in ranks:
				out.append_array(x)
	return out

func _city(type: String) -> bool:
	return type in ["tail", "chase", "witness"] or type in HIGH

# --------------------------------------------------------------------- going

## Go there, starting the test game first if this is the real one. False when
## it can't be done; the player has been told why.
func go(spec: Dictionary) -> bool:
	if not g.devmode.start_test():
		return false
	if g.devmode.jump_lock() != "" or not g.battle.pod.is_empty() or g.ui.front.title_active():
		if g.smoke:
			return false
		g.save_now()
		pending = spec.duplicate()
		g.devmode.reload()
		return true
	return _go(spec)

## After a reload (game.gd): the jump that was waiting, if any.
func resume():
	if pending.is_empty():
		return
	var spec := pending
	pending = {}
	# the jump goes instead of back to where the save had you set down
	g.landing.st().site = ""
	g.landing.st().pad = 0
	g.landing.resumed = true
	_go(spec)

func _go(spec: Dictionary) -> bool:
	g.ui.close()
	g.devmode.open_galaxy()
	var key := str(spec.key)
	var tier := int(spec.get("tier", 0))
	var kit := str(spec.get("kit", "auto"))
	var ok := false
	match str(spec.cat):
		"boss":
			ok = _mission(_boss(key), tier, kit)
		"giant":
			ok = _mission(_giant(key), tier, kit)
		"wild":
			ok = _wild(key, tier, kit)
		"foot":
			if key.begins_with("deep:"):
				ok = _mission(g.ground.deep_offer(g.ground.system_here(), randi() % 100000, key.get_slice(":", 1).get_slice("/", 0), false, key.get_slice("/", 1)), tier, kit)
			else:
				var m := _foot(key.get_slice(":", 0) == "site", key.get_slice(":", 1), tier)
				if spec.get("by_day", false) and not m.is_empty():       # for stills (tools/rows_shot.gd)
					m.merge({"night": false, "storm": false}, true)
				ok = _mission(m, tier, kit)
		"run":
			ok = _run(key.get_slice(":", 0), int(key.get_slice(":", 1)), tier, kit)
		"story":
			ok = _story(key.get_slice(":", 0), int(key.get_slice(":", 1)), kit)
		"event":
			gear(kit, 3)
			ok = _deep(key.get_slice(":", 1), tier) if key.begins_with("deep:") else _event(key)
		"place":
			gear(kit, 0)
			ok = _place(key)
		"ground":
			gear(kit, 0)
			ok = _land(key)
	if not ok:
		g.notify("Dev: couldn't set that up here. Try it again, or another", g.devmode.WARN)
	return ok

func _travel(wi: int):
	if wi >= 0 and wi != int(g.S.current):
		g.travel(wi)

func _stand(p: Vector2):
	g.S.player = p
	g.S.velocity = Vector2.ZERO
	if g.camera != null:
		g.camera.position = p

## Whatever you had taken on foot makes room.
func _drop():
	if not g.ground.active().is_empty():
		g.ground.abandon()

# ------------------------------------------------------------------ missions

func _boss(key: String) -> Dictionary:
	var homes: Array = g.bosses.homes(key)
	homes.shuffle()
	for si in homes:
		var m: Dictionary = g.bosses.make(key, si)
		if not m.is_empty():
			return m
	return {}

## "ray", or "ray:stone" for a cousin of it, where that one lives.
func _den(key: String) -> Dictionary:
	var kind := key.get_slice(":", 0)
	var forms: Dictionary = g.giants.KINDS[kind].get("forms", {})
	var lands: Array = g.sites.all().filter(func(s): return bool(s.get("wild", false)) and not s.get("story", false) and g.giants.Biomes.key_of(s) in g.giants.KINDS[kind].biomes \
		and str(forms.get(g.giants.Biomes.key_of(s), "")) == (key.get_slice(":", 1) if key.contains(":") else ""))
	if lands.is_empty():
		return {}
	return lands[randi() % lands.size()]

func _giant(kind: String) -> Dictionary:
	var s := _den(kind)
	return {} if s.is_empty() else g.giants.make(kind.get_slice(":", 0), g.db.system_of(g.sites.planet_of(s)), s)

## Somewhere wild, and one of these is about.
func _wild(kind: String, tier: int, kit: String) -> bool:
	var s := _den(kind)
	if s.is_empty():
		return false
	_drop()
	gear(kit, tier if tier > 0 else 3)
	var m: Dictionary = g.bhunts.put_stray(s, kind.get_slice(":", 0))
	if tier > 0:
		m.tier = tier
	return _land(str(s.key))

## Beside the way in to where it lives.
func _deep(key: String, tier: int) -> bool:
	if key == "chain":                 # no hunt: it is met in open space
		_stand(Vector2(2600, 300))
		g.drifter.st().gone = ""
		g.drifter.come("%d:dev" % int(g.S.current), Vector2(2600, -300))
		return true
	for o in g.S.contracts.active.duplicate():
		if g.dhunts.mine(o) or g.S.contracts.active.size() >= g.jobs.MAX_ACTIVE:
			g.economy.abandon(int(o.id))
	var o: Dictionary = g.dhunts.make(tier - 1 if tier > 0 else -1, key)
	g.dhunts.st().open = o
	return g.dhunts.take() and _to_job(o)

## type: "clear", or "clear/ford" for one plan of wild site (planets/wild_plans.gd).
func _foot(in_space: bool, type: String, tier: int) -> Dictionary:
	var want := type.get_slice("/", 1) if "/" in type else ""
	type = type.get_slice("/", 0)
	var Plans = load("res://src/planets/wild_plans.gd")
	if type == "store":                # only at a station with a storage deck to rob
		var at: Array = [int(g.S.current)] + range(g.db.systems.size()).map(func(si): return g.universe.station_planet(si))
		at = at.filter(func(wi): return wi >= 0 and not g.exchange.spots(wi).is_empty() and g.sraid.here(wi))
		return {} if at.is_empty() else g.sraid.offer_at(at[0], randi())
	if in_space:
		return g.ground.make_offer(not bool(g.ground.TYPES[type].legal), type)
	var kinds: Array = ["city"] if _city(type) else g.ground.SURFACE_TYPES[type].kinds
	var field: bool = type in ["settle", "convoy", "ride", "assault", "fallen"]
	if field:
		kinds = ["camp", "crash", "ore", "cave", "bunker"]
	var systems := {}
	for s in g.sites.all():
		if not s.get("story", false) and str(s.kind) in kinds and (_city(type) or field or str(s.get("foe", "")) != "") and (want == "" or Plans.plan_of(s) == want):
			systems[g.db.system_of(g.sites.planet_of(s))] = true
	var order: Array = systems.keys()
	order.shuffle()
	for si in order:
		var m: Dictionary
		if _city(type):
			m = g.ground.street_offer(si, randi() % 100000, type)
		elif field:
			m = g.ground.field_offer(si, randi() % 100000, type)
		else:
			for i in range(1 if want == "" else 40):
				m = g.ground.surface_offer(si, type)
				if want == "" or Plans.plan_of(g.sites.site(str(m.get("site_key", "")))) == want:
					break
		if not m.is_empty():
			return m
	return {}

## Take contract m and stand at its door.
func _mission(m: Dictionary, tier: int, kit: String) -> bool:
	if m.is_empty():
		return false
	_drop()
	if tier > 0:
		m.tier = tier
	gear(kit, int(m.get("tier", 1)))
	g.ground.st().active = m
	g.ground.armed = true
	return _enter(m)

func _enter(m: Dictionary) -> bool:
	_travel(int(m.wi))
	if str(m.get("type", "")) in HIGH:
		g.ground.ensure_mode()
		var o := {"mission": m, "way": "front" if str(m.type) == "afterhours" else "lift", "label": str(m.site).to_upper()}
		return g.scenes.enter("roofs" if str(m.type) == "rooftop" else "afterhours", o)
	if m.has("site_key"):
		return _land(str(m.site_key))
	if g.ground.board_lock(m) != "":
		# a strike: its picket has to be broken first, so you start short of it
		_stand(g.ground.site_pos(m) + Vector2(0, g.ground.PICKET_R * 0.8))
		return true
	return g.ground.board()

## Down on a site beside your ship, as if you had landed, so that leaving
## lifts off from it the usual way.
func _land(key: String, extra := {}) -> bool:
	var s: Dictionary = g.sites.site(key)
	if s.is_empty():
		return false
	_travel(g.sites.planet_of(s))
	var ld = g.landing
	var x: Dictionary = ld.st()
	x.shuttle = ld.needs_shuttle()
	x.hull = int(g.S.hull_id)
	x.site = key
	x.body = str(s.body)
	x.pad = ld.assign_pad(key)
	if g.sites.enter(key, int(x.pad), extra):
		return true
	x.site = ""
	x.pad = 0
	return false

func _run(key: String, i: int, tier: int, kit: String) -> bool:
	var r = g.runs
	var homes: Array = g.bosses.homes(key)
	if homes.is_empty():
		return false
	_drop()
	var was := str(r.current())
	if was != "":
		r.drop(was)
	r.st().runs[key] = {"state": "on", "step": i, "home": int(homes[0]), "seed": randi() & 0x7fffffff, "at": [], "res": [], "job": {}, "paid": 0.0}
	var rec: Dictionary = r.rec(key)
	for j in range(mini(i + 1, r.STEPS)):
		rec.step = j
		r._reveal(key)
		if j < i:
			rec.res.append({"ok": true, "heat": 0, "alive": false, "letgo": ""})     # as if the jobs before it were done
	rec.step = i
	gear(kit, tier if tier > 0 else int(r.tier(key, i)))
	if i < r.STEPS and (rec.at[i] as Dictionary).is_empty():
		return false
	if i < r.STEPS and str(r.step_def(key, i).at) == "space":
		var o: Dictionary = r.make_space(key, i)
		rec.job = {"kind": "space", "id": int(o.id)}
		g.S.contracts.active.append(o)
		g.jobs.on_accept(o)
		return _to_job(o)
	var m: Dictionary = r.finale(key) if i >= r.STEPS else r.make_ground(key, i)
	if m.is_empty():
		return false
	if tier > 0:
		m.tier = tier
	r._take_ground(key, m)
	return _enter(m)

func _story(k: String, i: int, kit: String) -> bool:
	var s = g.story
	var d: Dictionary = s.def(k)
	_drop()
	for o in g.S.contracts.active.duplicate():
		if str(o.get("story", "")) == k or g.S.contracts.active.size() >= g.jobs.MAX_ACTIVE:
			g.economy.abandon(int(o.id))
	for o in g.S.contracts.offers.duplicate():
		if str(o.get("story", "")) == k:
			g.S.contracts.offers.erase(o)
	var steps: Array = s.steps(k)
	gear(kit, clampi(int(steps[mini(i, steps.size() - 1)].get("tier", 3)) + 1, 1, 5))
	if d.has("war"):
		g.war.declare(str(d.war))
	if i >= steps.size() and d.has("lastwar"):
		g.wfinale.dev_start(k, "battle")
		return true
	if i >= steps.size() and d.has("flagship"):
		g.finale.dev_start(k, "")
		return true
	var r: Dictionary = s.rec(k)
	r.opened = true
	r.closed = false
	r.step = i
	var offers: Array = s.offers_for(k)
	if offers.is_empty():
		return false
	# taken without asking whether you have the standing or the ship for it
	var o: Dictionary = offers[0]
	g.S.contracts.active.append(o)
	g.jobs.on_accept(o)
	s.on_accept(o)
	return _to_job(o)

## To where a job of the contract board begins.
func _to_job(o: Dictionary) -> bool:
	var m: Dictionary = g.ground.active()
	if str(o.get("kind", "")) in ["land", "aboard", "warbase"] and not m.is_empty():
		return _enter(m)
	_travel(int(o.planet))
	var at: Dictionary = g.jobs.target(o)
	if at.has("p"):
		_stand(at.p + Vector2(0, 500))
	return true

func _event(key: String) -> bool:
	_stand(Vector2(1600, 0))
	if key == "board":
		g.boarding.dev_board("corvette")
		return true
	g.travel_events.queue(key, int(g.S.current))
	return true

# -------------------------------------------------------------------- places

func _place(key: String) -> bool:
	var kind := key.get_slice(":", 0)
	var id := key.substr(kind.length() + 1)
	var ex = g.exchange
	match kind:
		"gallows":
			var gw: int = g.universe.outlaw_wi()
			_travel(gw)
			return _inside(ex.DEN, {"wi": gw, "label": "GALLOWS ROCK", "style": "den"}, "den")
		"home":
			var hw: int = g.base.base_wi()
			if hw < 0:
				return false
			_travel(hw)
			return _inside(ex.BASE, {"wi": hw, "home": true, "bay": 1, "label": "HOME BASE", "sub": ""}, "base")
		"boss_home":
			var k := id.get_slice(":", 0)
			g.haunts.st().beaten.erase(k)
			g.once.st().dead.erase(k)
			if id.ends_with(":after"):
				g.haunts.beat(k)
			if g.haunts.on_ground(k):
				_drop()
				return _land(str(g.haunts.HOMES[k].site))
			_travel(g.haunts.planet(k))
			_stand(g.haunts.spot(k) + Vector2(0, 260))
			return true
		"station":
			var wi: int = g.universe.station_planet(int(id))
			if wi < 0:
				return false
			_travel(wi)
			var o := {"wi": wi, "label": ex.label(wi).to_upper(), "region": ex.FStyle.station_key(g, int(id))}
			return _inside(ex.hall_scene(o), o, "exchange")
		"fermata":
			_travel(g.fermata.wi())
			return _inside(ex.FERMATA, (g.fermata.dock_opts() as Dictionary).merged({"wi": g.fermata.wi()}), "fermata")
		"casino":
			_travel(g.casino.space.wi())
			return _inside(ex.CASINO, (g.casino.space.dock_opts() as Dictionary).merged({"wi": g.casino.space.wi()}), "casino")
		"bigjob":                                # at the door downstairs, the job settled
			g.bigjob.st().merge({"stage": "go", "found": g.bigjob.WAYS.keys(), "way": id, "crew": [], "tier": g.bigjob.tier()}, true)
			return _place("casino")
		"drug_vault", "burn_room":
			g.ground.st().active = {}
			var c := "cinder_hand" if kind == "drug_vault" else "lantern"
			g.crewwork.st().step[c] = maxi(3, g.crewwork.step(c))
			var m: Dictionary = g.crewwork.make(c, id)
			g.ground.st().active = m
			_travel(int(m.wi))
			return g.ground.board()
		"druglab":
			var r := RandomNumberGenerator.new()
			r.seed = randi()       # the game's own dice, so a seeded test gets the same lab every time
			var m: Dictionary = g.bmarket.offer(r, "hit_lab", true, {"lab": id})
			g.ground.st().active = m
			_travel(int(m.wi))
			return g.ground.board()
		"line":                                  # opens it, if it was still shut
			if not g.line.open(id):
				g.story.st().flags[g.line.STATIONS[id].flags[0]] = true
			_travel(g.yards.wi_of(id))
			return _inside(ex.LINE, (g.yards.dock_opts(id) as Dictionary).merged({"wi": g.yards.wi_of(id)}), "line")
		"mother", "den":
			var den := kind == "den"
			var m: Dictionary = g.dens.one(id) if den else g.mothers.by_id(id)
			if m.is_empty():
				return false
			if den:
				g.dens.find(id)
			_travel(int(m.wi))
			var o: Dictionary = (g.dens if den else g.mothers).dock_opts(id)
			o["wi"] = int(m.wi)
			return _inside(ex.LAIR if den else ex.MOTHER, o, "lair" if den else "mother")
	return false

## Straight aboard, past the hangar. The dock you would have used is
## remembered, so the lift down and the launch are the usual ones.
func _inside(scene: String, o: Dictionary, port: String) -> bool:
	for p in g.exchange.ports(int(o.wi)):
		if str(p.get("kind", "")) == port:
			g.exchange.last_port = p
			_stand(p.entry)
			break
	g.exchange.last_home = port == "base"
	g.exchange._swap(scene, o)
	return true

# ---------------------------------------------------------------------- gear

## Kit you out: "own" leaves you as you are, "auto" goes by the job's tier
## (none for a place, 0).
func gear(kit: String, tier: int):
	if kit == "auto":
		kit = "own" if tier <= 0 else ["mid", "mid", "late", "elite", "elite"][clampi(tier, 1, 5) - 1]
	if not GEAR.has(kit):
		return
	var d: Dictionary = GEAR[kit]
	var ps: Dictionary = g.personal.st()
	wear_set(str(d.set))
	g.personal.grant("pack", str(d.pack))
	g.personal.wear("pack", str(d.pack))
	ps.guns = (d.guns as Array).map(func(x): return {"key": x[0], "r": x[1]})
	ps.gun = 0
	g.loadout.fit_guns()
	ps.medpens = int(d.pens)
	ps.grenades = int(d.nades)
	g.loadout.restock(false)

func wear_set(set_key: String):
	for sl in ["torso", "legs", "helmet"]:
		if set_key != "":
			g.personal.grant(sl, set_key)
		g.personal.wear(sl, set_key)

## A gun into your hands, in place of the one you hold of its size.
func take_gun(key: String, grade: int):
	var ps: Dictionary = g.personal.st()
	var gd := {"key": key, "r": grade}
	var cls: String = g.personal.gun_cls(key)
	var at := -1
	for i in range(ps.guns.size()):
		if g.personal.gun_cls(str(ps.guns[i].key)) == cls:
			at = i
			break
	if at >= 0:
		g.loadout.stowed().append(ps.guns[at])
		ps.guns[at] = gd
	else:
		ps.guns.append(gd)
	ps.gun = ps.guns.find(gd)
	g.loadout.restock(false)
