extends RefCounted
## What a job is about, as a 3D model: the ship you are after, the crates you
## carry, the ore, the animal, the person. The Contracts app (app_contracts.gd)
## and the station boards (contract_board.gd) show it large over a projector
## and small on every row, in one scene (stage3d.gd).
##
##   of(g, e)     e: an entry of the Contracts app; its job is in e.job, e.gm
##                (on foot) or e.src (everything else). Gives {model, spec,
##                extra}: show_item()'s model and spec, and what stands
##                beside it in the large picture
##   ware(g, t)   a piece of resource t, for rewards
##
## A new kind of job needs a row in KINDS (space) or SITES (on foot); without
## one it shows who is in the way. test_job_models fails on a missing model.

const Stage3D := preload("res://src/ui/stage3d.gd")
const FStyle := preload("res://src/factions/faction_style.gd")
const FoeLook := preload("res://src/onfoot/foe_look.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Cast := preload("res://src/onfoot/cast.gd")
const CrewOwn := preload("res://src/onfoot/crew_tales_own.gd")
const CrewLook := preload("res://src/onfoot/crew_look.gd")
const Hunts := preload("res://src/careers/big_hunts.gd")
const Hunting := preload("res://src/planets/hunting.gd")
const World := preload("res://src/art/voxel_world.gd")
const CargoFx := preload("res://src/art/cargo_fx.gd")

const SHIP := {"lie": "up", "yaw": 0.95, "pitch": 0.42, "room": 0.98, "fit": true}
const THING := {"lie": "up", "yaw": 0.6, "pitch": 0.38, "room": 0.72, "fit": true}
const BEAST := {"lie": "up", "yaw": 0.75, "pitch": 0.22, "room": 0.86, "fit": true}
const BODY := {"lie": "up", "yaw": 0.4, "pitch": 0.16, "room": 0.92, "fit": true, "stand": true}

## Space jobs that are always about the same thing.
const KINDS := {
	"deep": ["vx_dp_worm_head", BEAST], "build": ["vx_struct_outpost", THING], "clear": ["vx_crusher", THING], "rivallab": ["vx_den_lab", THING],
	"patrol": ["vx_police_outrider", SHIP], "supply": ["vx_unit_freighter", SHIP], "land": ["vx_sf_buoy", THING],
	"satheft": ["vx_junk_sat_eye", THING], "repair": ["vx_junk_sat_comms", THING], "haul": ["vx_int_crate_2x2", THING],
	"bells": ["vx_or_bells", THING], "hush": ["vx_oruun_skiff", SHIP], "tune": ["vx_or_buoy_on", THING],
	"sow": ["vx_th_rock2", THING], "rounds": ["vx_thessil_boat", SHIP], "herd": ["vx_th_wander0", THING], "blight": ["vx_th_blight0", THING],
	"cradle": ["vx_jt_core", THING], "pitch": ["vx_jt_drone_on", SHIP], "verse": ["vx_or_chorus", THING],
	"iron": ["vx_jt_tug_cold", SHIP], "feed": ["vx_jt_tug1", SHIP], "proof": ["vx_jt_tug2", SHIP],
	"shadow": ["vx_unit_freighter", SHIP], "attune": ["vx_bot_glimmer", THING], "vigil": ["vx_oruun_skiff", SHIP]}
## Work for a festival (festival_jobs.gd): what it is about, on Song Night and in The Bloom.
const FEST := {"fguests": [["vx_oruun_skiff", SHIP], ["vx_thessil_boat", SHIP]], "ffetch": [["vx_or_bells", THING], ["vx_th_seed", THING]],
	"flights": [["vx_fest_or_float0", THING], ["vx_fest_th_lamp", THING]], "farrive": [["vx_oruun_skiff", SHIP], ["vx_thessil_boat", SHIP]]}
## Jobs on foot about a thing or a place, not whoever holds it.
const SITES := {
	"core": ["vx_find_core", THING], "vault": ["vx_rf_vault", THING], "afterhours": ["vx_rf_safe", THING], "salvage": ["vx_dw_recorder", THING],
	"beam": ["vx_lb_emitter", THING], "raid": ["vx_dw_reactor", THING], "assault": ["vx_fo_guns", THING], "fallen": ["vx_wreck_large", SHIP],
	"ride": ["vx_cv_corp_haul", SHIP], "survey": ["vx_an_antler", BEAST]}
## Jobs on foot about somebody: their work clothes (folk.gd JOBS).
const PEOPLE := {"rescue": "pilot", "hostage": "medic", "escort": "engineer", "tail": "coat", "chase": "racer", "witness": "clerk", "assassin": "blazer"}
const GIANTS := {"worm": "vx_gb_worm_head", "hill": "vx_gb_hill_head", "kraken": "vx_gb_krak_carcass", "ray": "vx_gb_ray_bust", "stone": "vx_gb_ray_st_bust", "spotted": "vx_gb_ray_sp_bust"}
const SATS := ["vx_junk_sat_comms", "vx_junk_sat_eye", "vx_junk_sat_weather", "vx_junk_sat_probe", "vx_junk_sat_power"]
const ESCORT := ["fighter", "interceptor"]

static func of(g, e: Dictionary) -> Dictionary:
	if e.get("gm") is Dictionary:
		return _foot(g, e.gm)
	if e.get("job") is Dictionary:
		return _space(g, e.job)
	var o: Dictionary = e.get("src", {})
	var tier := clampi(int(e.get("tier", 0)), 0, 4)
	match str(e.key).get_slice(":", 0):
		"cargo":
			if g.special.is_kind(str(o.get("twist", ""))):
				return _thing("vx_cb_%s_2x2" % str(o.twist))
			return _crates(str(o.get("res", "")), int(o.get("n", 1)))
		"plot":
			return _ore(g, _plot_ore(g, o), 9)
		"merc":
			match str(o.get("kind", "")):
				"escort", "heist", "prize":
					return _ship("vx_unit_hauler" if str(o.get("role", "")) == "miner" else "vx_unit_freighter")
			return _wing(_crew("pirate", g.jobs.JUMPER_CLASS[tier], int(o.get("id", 0))), "pirate", tier)
		"rescue":
			return _thing("vx_sf_pod_on")
		"outlaw":
			return _wing(g.outlaws.hull(o), "pirate", tier)
		"crew":
			return _folk(g, "pilot", 7, "rifle")
		"choice":
			return _someone(g, str(e.sub))
	# fleet battles, finales and wars: the ship of the line you would fight for
	var fac := str(e.get("fac", ""))
	if fac == "" and str(e.key).begins_with("war:"):
		fac = str(e.key).get_slice(":", 1)
	if fac == "" and str(e.key).begins_with("lastwar:"):
		fac = "vharr"
	return _wing(FStyle.ship(fac, "cruiser"), fac, 4)

# ----------------------------------------------------------------- in space

static func _space(g, o: Dictionary) -> Dictionary:
	var kind := str(o.get("kind", ""))
	var tier := clampi(int(o.get("tier", 0)), 0, 4)
	var id := int(o.get("id", 0))
	if kind == "shadow" and o.has("prey"):
		return _ship(str(o.prey.model)) if str(o.prey.model) != "" else _wing(FStyle.ship("vharr", str(o.prey.cls)), "vharr", 0)
	if o.has("lone"):
		return _ship(str(o.lone.model))
	if kind == "talk" and o.has("npc") and o.has("mate"):
		var them := CrewOwn.person(str(o.npc))
		return _figure("tale:" + str(o.npc), func(v): CrewLook.draw(v, them, Vector2.ZERO, 0.0, 0.0, 0.0))
	match kind:
		"deliver", "rare", "extract", "prospect":
			var t := int(o.get("res", -1))
			return _ore(g, t if t >= 0 else 5, int(o.get("n", 9)))
		"salvage":
			if o.has("sweep"):
				return _thing(SATS[id % SATS.size()], ["vx_junk_panel", "vx_junk_plate_a"])
			return _ship(g.casting.ship("wreck", ["S", "M"] if tier < 2 else ["M", "L"], id))
		"prize", "lift":
			return _ship(str(o.hull))
		"convoy", "plunder":
			var c := _ship("vx_unit_freighter")
			c.extra = [["vx_unit_freighter", Vector3(-70, -48, 0), 0.8], ["vx_unit_freighter", Vector3(-70, 48, 0), 0.8]]
			return c
		"choir":
			var h := _ship("vx_oruun_skiff")
			h.extra = [["vx_oruun_skiff", Vector3(-46, -34, 0), 0.9], ["vx_oruun_skiff", Vector3(-46, 34, 0), 0.9]]
			return h
		"freight":
			var box := "vx_fr_box_" + str(o.get("box", "dry"))
			return _thing(box, [box])
		"repair", "satheft":
			return _thing(SATS[id % SATS.size()])
		"combat":
			return _wing(_crew("pirate", str(o.get("lead", "fighter")), id), "pirate", (o.get("escorts", []) as Array).size())
		"jumpers":
			return _wing(_crew("pirate", str(o.get("cls", "fighter")), id), "pirate", int(o.get("escorts", 0)))
		"bounty", "blockade":
			var f := str(o.get("foe", "pirates"))
			return _wing(_crew("pirate", g.jobs.JUMPER_CLASS[tier], id) if f == "pirates" else FStyle.ship(f, g.jobs.JUMPER_CLASS[tier]), "pirate" if f == "pirates" else f, tier)
		"aboard" when o.has("starter"):
			return _thing("vx_int_crate_2x2", ["vx_int_crate_2x2"])
		"aboard", "scout", "warbase", "muster":
			return _wing(FStyle.ship(str(o.get("foe", "vharr")), "dreadnought"), str(o.get("foe", "vharr")), 2)
		"talk":
			return _someone(g, str(o.get("who", o.get("target", ""))))
	if FEST.has(kind):
		var e: Array = FEST[kind][0 if str(o.get("fkind", "song")) == "song" else 1]
		var fd := {"model": e[0], "spec": e[1].duplicate(), "extra": []}
		if kind == "farrive":
			fd.extra = [[e[0], Vector3(-46, -34, 0), 0.9], [e[0], Vector3(-46, 34, 0), 0.9]]
		return fd
	if KINDS.has(kind):
		var what: String = KINDS[kind][0] if kind != "deep" else str(g.dhunts.about(o).model)
		return {"model": what, "spec": KINDS[kind][1].duplicate(), "extra": []}
	return _thing("vx_int_crate_2x2")

## A crew's own ship of a class, else the pirates' nearest.
static func _crew(crew: String, cls: String, id: int) -> String:
	var l: Array = FStyle.crew_ship(crew, cls, id)
	return str(l[0]) if not l.is_empty() else FStyle.ship("rust", cls)

static func _ship(m: String) -> Dictionary:
	return {"model": m, "spec": SHIP.duplicate(), "extra": []}

## A leader, with up to two of the crew's small ships behind it.
static func _wing(m: String, crew: String, n: int) -> Dictionary:
	var d := _ship(m)
	for i in range(clampi(n, 0, 2)):
		var w := _crew(crew, ESCORT[i], i) if FStyle.CREWS.has(crew) else FStyle.ship(crew, ESCORT[i])
		d.extra.append([w, "wing%d" % i, 0.0])
	return d

static func _thing(m: String, beside := []) -> Dictionary:
	var d := {"model": m, "spec": THING.duplicate(), "extra": []}
	for i in range(beside.size()):
		d.extra.append([beside[i], "side%d" % i, 0.0])
	return d

static func _crates(res: String, n: int) -> Dictionary:
	var id := res if ":" in res else "goods:" + res
	var d := _thing(CargoFx.hold_crate(id, "2x2"))
	d.spec.li = int(CargoFx.tint(id).r * 255.0 + 0.5)
	if n > 4:
		d.extra.append([CargoFx.hold_crate(id, "1x2"), "side0", 0.0, d.spec.li])
	if n > 12:
		d.extra.append([CargoFx.hold_crate(id, "1x1"), "top", 0.0, d.spec.li])
	return d

## The model of a piece of n units of ore t.
static func _ore_piece(g, t: int, n: int) -> String:
	return "vx_ore_%s_%d_%d" % [World.ore_look(str(g.db.res(t).get("cat", "metal"))), 0 if n < 3 else (1 if n < 8 else 2), (t + n) % 2]

static func ware(g, t: int, n := 9) -> Dictionary:
	if t >= int(g.db.res_count) or t < 0:
		return _thing("vx_find_parts")
	match str(g.db.res(t).cat):
		"refined":
			return _thing("vx_rn_ingots")
		"component":
			return _thing("vx_find_parts")
	var d := _thing(_ore_piece(g, t, n))
	d.spec.li = t
	return d

static func _ore(g, t: int, n: int) -> Dictionary:
	var d := ware(g, t, maxi(n, 9))
	if d.spec.has("li"):
		d.extra = [[_ore_piece(g, t, 1), "side0", 0.0, t], [_ore_piece(g, t, 5), "side1", 0.0, t]]
	return d

## What a mining plot is worth working for: its planet's dearest ore.
static func _plot_ore(g, o: Dictionary) -> int:
	var best := 1
	for r in g.db.planets[int(o.get("wi", g.S.current))].resources:
		if float(g.db.res(int(r)).value) > float(g.db.res(best).value):
			best = int(r)
	return best

# ------------------------------------------------------------------ on foot

static func _foot(g, m: Dictionary) -> Dictionary:
	var ty := str(m.get("type", ""))
	var foe := str(m.get("foe", "bandit"))
	if g.bosses.TABLE.has(str(m.get("named", ""))):
		return {"model": "", "spec": BODY.merged({"you": true, "look": g.bosses.look(str(m.named))}), "extra": []}
	if m.get("hunt") is Dictionary and not (m.hunt as Dictionary).is_empty():
		# a big hunt whose giant you have never met: an empty stand, no more
		if str(m.hunt.get("mode", "")) == "giant" and Hunts.hers(m) and not g.bhunts.knows(str(m.hunt.kind)):
			return _thing("vx_gb_trophy_stand")
		return _beast(m.hunt)
	if g.leaders.is_one(m):
		return {"model": "", "spec": BODY.merged({"you": true, "look": g.leaders.look(str(m.boss))}), "extra": []}
	if g.ground.DEEP_TYPES.has(ty):
		var d := _ship(g.ground.deep_model(m))
		return d
	if ty in ["rob", "store"]:
		var best := ""
		for k in m.get("stash", {}):
			if best == "" or int(m.stash[k]) > int(m.stash[best]):
				best = str(k)
		return _crates(best, 40) if best != "" else _thing("vx_rf_vault")
	if ty == "convoy":
		return _ship("vx_cv_corp_haul" if foe == "guard" else "vx_cv_pir_haul")
	if ty == "rooftop" and str(m.get("sv", "")) == "jammers":
		return _thing("vx_rf_mast")
	if SITES.has(ty):
		return {"model": SITES[ty][0], "spec": SITES[ty][1].duplicate(), "extra": []}
	if PEOPLE.has(ty):
		return _folk(g, PEOPLE[ty], int(m.get("seed", 0)))
	return _foe(foe, "boss" if ty in ["bounty", "rooftop"] else "")

static func _beast(h: Dictionary) -> Dictionary:
	var kind := str(h.get("kind", "stalker"))
	var nm := "vx_an_" + kind
	if str(h.get("mode", "")) == "giant":
		nm = str(GIANTS.get(str(h.get("form", kind)), GIANTS.get(kind, GIANTS.worm)))
	elif str(h.get("mode", "")) == "alpha":
		nm = "vx_an_" + kind.trim_suffix("_v2") + str(Hunting.ALPHA_SKIN.get(kind.trim_suffix("_v2"), ""))
	return {"model": nm, "spec": BEAST.duplicate(), "extra": []}

## A person built of many models: how to draw them, and a name to keep the
## finished figure under (stage3d.gd _lay()).
static func _figure(key: String, draw: Callable) -> Dictionary:
	return {"model": "", "spec": BODY.merged({"you": true, "figure": key, "draw": draw}), "extra": []}

static func _foe(crew: String, look := "") -> Dictionary:
	if crew == "machine":
		return {"model": "vx_rb_warden_a", "spec": BEAST.duplicate(), "extra": []}
	var e := {"p": Vector2.ZERO, "face": 0.0, "walk": 0.0, "moving": false, "state": "fight", "boss": look == "boss", "n": 0}
	return _figure("foe:%s:%s" % [crew, look], func(v): FoeLook.draw(v, e, crew, 1.0, Color(0, 0, 0, 1), 0.0, 0.0))

static func _folk(_g, job: String, sd: int, gun := "") -> Dictionary:
	var who := Folk.armed(job, sd % 4) if gun != "" else Folk.make(job, sd % 4)
	return _figure("folk:%s:%d%s" % [job, sd % 4, gun], func(v): Folk.stand(v, who, Vector2.ZERO, 0.0, "idle", 0.0, 0.0))

## Somebody the stories know, by name; a stranger in a coat when they don't.
static func _someone(g, name: String) -> Dictionary:
	var k: String = name if Cast.has(name) else Cast.key_of(name)
	if not Cast.has(k):
		return _folk(g, "coat", hash(name) & 0xff)
	return _figure("cast:" + k, func(v): Cast.draw(v, k, Vector2.ZERO, 0.0, 0.0, 0.0))

## One of everything a job can be about: [name, entry].
static func every(g) -> Array:
	var out_: Array = []
	for f in g.jobs.KIND_NAMES:
		var o := {"id": 3, "kind": f, "tier": 2, "res": 5, "n": 20, "cls": "corvette", "lead": "corvette", "escorts": ["fighter", "fighter"] if f == "combat" else 2, "foe": "pirates" if f in ["bounty", "blockade"] else "vharr", "hull": "vx_ship_tern", "reward": {"items": {}}}
		out_.append([f, {"key": "job:3", "cat": "combat", "job": o}])
	for l in [g.ground.TYPES, g.ground.SURFACE_TYPES, g.ground.DEEP_TYPES]:
		for t in l:
			for foe in ["bandit", "rust", "husk", "guard", "wrecker", "machine"] if t == "clear" else ["rust"]:
				if t != "hunt":
					out_.append([t + " " + foe, {"key": "ground:1", "cat": "onfoot", "gm": {"type": t, "foe": foe, "seed": 5}}])
	for h in [["alpha", "stalker"], ["alpha", "ravager"], ["hides", "antler"], ["giant", "worm"], ["giant", "hill"], ["giant", "kraken"], ["giant", "ray"]]:
		out_.append(["hunt " + h[1], {"key": "ground:1", "cat": "onfoot", "gm": {"type": "hunt", "hunt": {"mode": h[0], "kind": h[1]}}}])
	out_.append(["hunt unknown", {"key": "ground:1", "cat": "onfoot", "gm": {"type": "hunt", "from": Hunts.WHO, "hunt": {"mode": "giant", "kind": "worm"}}}])
	for b in g.bosses.TABLE:
		out_.append([b, {"key": "run:" + b, "cat": "onfoot", "gm": {"named": b}}])
	for s in [["cargo", {"res": "ore:5", "n": 20}], ["cargo", {"res": "food", "n": 9}], ["plot", {"wi": 0}], ["merc", {"kind": "escort"}], ["merc", {"kind": "bounty", "id": 2}], ["rescue", {}], ["outlaw", {"tier": 2, "id": 4}], ["crew", {}], ["choice", {}]]:
		out_.append([s[0], {"key": s[0] + ":1", "cat": "cargo", "src": s[1], "tier": 2, "sub": ""}])
	for f in ["concord", "rust", "vharr"]:
		out_.append(["battle " + f, {"key": "event:1", "cat": "combat", "fac": f}])
	return out_

# ------------------------------------------------------------------ showing

## Put job e on a stage. small: a row's picture, the thing alone, quite still.
static func show(g, stage, key: String, at: Control, e: Dictionary, col: Color, small := false, dim := 0.0) -> Dictionary:
	var d := of(g, e)
	var s: Dictionary = d.spec
	s.glow = Color(col, 0.55 if small else 0.8)
	s.dim = dim
	if small:
		s.stand = false
		s.room = float(s.room) * (1.18 if s.has("fit") else 1.06)
		s.life = false
	else:
		s.merge({"base": true, "drag": true, "clip": true}, true)
		s.extra = beside(stage, d)
	return stage.show_item(key, at, str(d.model), s)

## Where the rest of the picture stands, from the sizes of the models.
static func beside(stage, d: Dictionary) -> Array:
	var out: Array = []
	var v: Dictionary = stage.volume(str(d.model))
	if v.is_empty():
		return out
	var b := Vector3(v.size) * float(v.unit)
	for x in d.extra:
		var w: Dictionary = stage.volume(str(x[0]))
		if w.is_empty():
			continue
		var c := Vector3(w.size) * float(w.unit)
		var k := float(x[2])
		var p: Vector3
		if x[1] is Vector3:
			p = x[1]
		else:
			match str(x[1]):
				"wing0", "wing1":            # astern on either side, no bigger than a third of it
					k = minf(1.0, b.x * 0.36 / c.x)
					p = Vector3(-b.x * 0.42, (b.y * 0.5 + c.y * k * 0.5) * (-1.0 if x[1] == "wing0" else 1.0) * 1.1, b.z * 0.15)
				"side0":
					p = Vector3(b.x * 0.1, -(b.y * 0.5 + c.y * 0.5) - 1.5, (c.z - b.z) * 0.5)
				"side1":
					p = Vector3(b.x * 0.2, b.y * 0.5 + c.y * 0.5 + 1.5, (c.z - b.z) * 0.5)
				"top":
					p = Vector3(-b.x * 0.12, 0, (c.z + b.z) * 0.5)
		if k <= 0.0:
			k = 1.0
		out.append({"model": str(x[0]), "p": p, "k": k, "li": int(x[3]) if x.size() > 3 else 0, "fit": not str(x[1]).begins_with("wing")})
	return out
