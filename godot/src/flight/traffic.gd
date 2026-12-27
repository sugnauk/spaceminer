extends RefCounted
## NPC ship traffic (v0.28). Every station runs its own little fleet of
## persistent NPC ships, and each ship always has a job: a hauler carries a
## real cargo to another station and back, a courier ferries passengers, a
## mining team flies out to the belt and works it, a police pair patrols the
## approach, and bandit runners slip between Outer Rim freeports and their
## hideouts. Ships request the lane, hold if it is busy, fly in through the
## hangar door and sit docked while they load, then fly out along the corridor
## that leads to where they are going and jump out of the system. They travel
## between systems for as long as the lane hops take, and arrive at the far
## station the same way. Volume comes from each station's size and type.
##
## Every ship is a plain dictionary with its own id, role, faction, cargo and
## value, so missions, scans and attacks can find and use them later
## (agents_in(wi), agent(id)). Only ships in the system you are flying in
## move every frame; the rest tick a few times a second on timers. Ships are
## rebuilt from the galaxy when a game loads (nothing is saved yet).
##
## Task 8.3: a hauler flies real freight. Docked at home it claims a lot in
## transit from its system (careers/market.gd claim()) and carries it to
## the buyer's station; the lot is delivered when it docks there, and it
## brings a lot back home if one is waiting. Ambushed or destroyed, its lot
## is lost to the economy (market.lose()). With no lot to fly it hauls ore,
## which is not a traded commodity. A rebuilt fleet starts unbound.

var g
var agents: Array = []          # every NPC ship
var by_id := {}
var stations: Array = []        # [{wi, si, kind, cap, cul}] every world with an exchange
var st_by_wi := {}
var lane_in := {}               # wi -> agent id flying the inbound lane
var lane_out := {}              # wi -> agent id flying the outbound lane
var flashes: Array = []         # [pos, dir, t0, arriving] quantum flashes this system
var built_for = null            # the game state the fleet was built for
var built_wi := -1
var slow_t := 0.0
var rng := RandomNumberGenerator.new()
var guests := RandomNumberGenerator.new()   # which ships are the peaceful aliens' (kith_ships.gd)
var next_id := 1
var _building := false          # spawning a fleet: claim no freight
var purpose                     # task 10.4: ships the sim's events call up (flight/purpose.gd)
var departures                  # ships that left the hangar you were in (flight/departures.gd)
var reactions                   # what they do about you and each other (flight/reactions.gd)
var dockside                    # ships that come and go at a station's docks, tugs, fuel boats (flight/dockside.gd)

const Loads := preload("res://src/careers/ship_loads.gd")
const Energy = preload("res://src/art/energy.gd")
const Blasts = preload("res://src/art/blasts.gd")
const Thrusters := preload("res://src/art/thrusters.gd")
const KithShips := preload("res://src/factions/kith_ships.gd")
const JUMP_R := 8000.0          # how far out ships enter and leave quantum
const CORRIDOR := 70.0          # half the gap between the in and out corridors
const LANE_X := 16.0            # inbound flies the lane's left, outbound its right
const LANE_SPD := 85.0
const CRUISE := 520.0
const HOP_T := 35.0             # seconds of quantum travel per lane hop
const SLOW_DT := 0.25           # how often ships in other systems tick
const HOLD_R := 120.0
const FLASH_T := 0.7
const ROLES := ["hauler", "courier", "miner", "police", "bandit"]
## Task 10.4: roles only events call up (purpose.gd), never in a home fleet's mix.
const EVENT_ROLES := ["patrol", "refugee", "salvager"]

## Ship pools per role. Faction pools join in where that faction's culture runs
## the system; models a build lacks are skipped.
const POOL := {
	"hauler": ["vx_ship_mule", "vx_ship_packhorse", "vx_ship_mule", "vx_ship_packhorse", "vx_ship_lodestar"],
	"hauler_big": ["vx_ship_leviathan"],
	"courier": ["vx_ship_sparrow", "vx_ship_pilgrim", "vx_ship_nomad", "vx_ship_swift", "vx_ship_lifeline", "vx_ship_seeker", "vx_ship_prospector"],
	"miner": ["vx_ship_cutter", "vx_ship_prospector", "vx_ship_cutter", "vx_ship_forge"],
	"miner_big": ["vx_ship_dreadminer", "vx_ship_bastion"],
	"miner_wing": ["vx_ship_lodestar", "vx_ship_cutter", "vx_ship_prospector"],
	"police": ["vx_police_outrider", "vx_police_outrider", "vx_police_exciseman"],
	"bandit": ["vx_pirate_grapnel", "vx_pirate_marlinspike", "vx_ship_ghostrunner"],
	"bandit_wing": ["vx_pirate_gaff", "vx_pirate_flenser"],
	"patrol": ["vx_ship_halberd", "vx_ship_lancer"],
	"refugee": ["vx_ship_pilgrim", "vx_ship_nomad", "vx_ship_mule", "vx_ship_lifeline", "vx_ship_packhorse"],
	"salvager": ["vx_ship_cutter", "vx_ship_forge", "vx_ship_mule"],
	"salvager_wing": ["vx_ship_cutter", "vx_ship_prospector"],
}
const FACTION_POOL := {
	"concord": {"hauler": ["vx_concord_hauler"],
		"patrol": ["vx_concord_interceptor", "vx_concord_fighter", "vx_concord_raider"]},
	"rust": {"hauler": ["vx_rust_hauler"], "bandit": ["vx_rust_hauler", "vx_rust_raider"], "bandit_wing": ["vx_rust_fighter", "vx_rust_interceptor"],
		"patrol": ["vx_rust_fighter", "vx_rust_raider", "vx_rust_interceptor"]},
	"vharr": {"hauler": ["vx_vharr_hauler"], "bandit": ["vx_vharr_hauler", "vx_vharr_raider"], "bandit_wing": ["vx_vharr_sliver", "vx_vharr_fighter", "vx_vharr_interceptor"],
		"patrol": ["vx_vharr_fighter", "vx_vharr_raider", "vx_vharr_interceptor"]},
}
## Hull classes for the scale of faction models (rework hulls use HULLS).
const FACTION_CLS := {"hauler": "M", "raider": "M", "fighter": "S", "interceptor": "S",
	"outrider": "S", "exciseman": "S", "gaff": "S", "flenser": "S", "grapnel": "M", "marlinspike": "M", "sliver": "S"}
const SCALE := {"S": 0.7, "M": 0.9, "L": 1.15, "XL": 1.5, "X": 1.9}
const TAGS := {"hauler": "Cargo haul", "courier": "Passenger run", "miner": "Mining team", "police": "Security patrol", "bandit": "Unregistered",
	"patrol": "War patrol", "refugee": "Refugee ship", "salvager": "Salvage crew"}
const MAKERS := ["ATL", "OHI", "HLX", "CRV", "WTA", "UMB", "FRP", "KSA"]

func _init(game):
	g = game
	purpose = preload("res://src/flight/purpose.gd").new(game, self)
	departures = preload("res://src/flight/departures.gd").new(game, self)
	reactions = preload("res://src/flight/reactions.gd").new(game, self)
	dockside = preload("res://src/flight/dockside.gd").new(game, self)

# ------------------------------------------------------------------ API

## NPC ships flying (or holding, or working) in a world right now.
func agents_in(wi: int) -> Array:
	var out: Array = []
	for a in agents:
		var lg: Dictionary = by_id.get(int(a.get("lead", a.id)), a).leg
		if int(lg.get("wi", -1)) == wi and str(lg.k) != "dock" and str(lg.k) != "jump":
			out.append(a)
	return out

func agent(id: int) -> Dictionary:
	return by_id.get(id, {})

## Where an NPC ship is now: [pos, heading] (pos is null while docked or in quantum).
func where(a: Dictionary) -> Array:
	var w := line(a)
	if a.has("dodge") and w[0] != null:
		return [w[0] + a.dodge, float(w[1]) + float(a.get("lean", 0.0))]      # making way (reactions.gd)
	return w

## Where its plan has it, before it makes way for anybody.
func line(a: Dictionary) -> Array:
	if a.has("lead"):
		var l: Dictionary = by_id.get(int(a.lead), {})
		if l.is_empty():
			return [null, 0.0]
		var lp: Array = where(l)
		if lp[0] == null:
			return lp
		var o: Vector2 = a.off
		return [lp[0] + o.rotated(float(lp[1])), lp[1]]
	var lg: Dictionary = a.leg
	match str(lg.k):
		"fly":
			var at := sample(lg, float(lg.t))
			return [at[0], float(at[1]) + PI] if lg.has("astern") else at
		"free":
			return [lg.p, lg.a]
		"hold":
			var ph := float(lg.t) * 0.35 + float(lg.get("ph0", 0.0))
			var p: Vector2 = lg.c + Vector2.from_angle(ph) * HOLD_R
			return [p, ph + PI * 0.5]
		"work":
			var drift := Vector2(sin(float(lg.t) * 0.3 + a.id) - sin(float(a.id)), cos(float(lg.t) * 0.23 + a.id) - cos(float(a.id))) * 10.0
			if lg.has("still"):
				drift = Vector2.ZERO
			var face := float(lg.face)
			if lg.has("from"):
				face = lerp_angle(float(lg.from), face, smoothstep(0.0, departures.TURN_T, float(lg.t)))
			return [lg.c + drift, face]
	return [null, 0.0]

func count_in(wi: int) -> int:
	return agents_in(wi).size()

## The closest NPC police ship within r of p in the system you're in: {p, id} or {}.
func police_near(p: Vector2, r: float) -> Dictionary:
	var best := {}
	var bd := r
	for a in agents_in(int(g.S.current)):
		if str(a.role) != "police" or str(a.leg.get("mode", "")) in ["come", "chase"]:      # (busy: reactions.gd)
			continue
		var w := where(a)
		if w[0] == null:
			continue
		var d := (w[0] as Vector2).distance_to(p)
		if d < bd:
			bd = d
			best = {"p": w[0], "id": int(a.id)}
	return best

# --------------------------------------------------------------- police
## Patrols scan ships that pass close (contraband.gd asks police_near), and
## when you are wanted (level 2+) in a lawful system any patrol that sees you
## breaks off its route and turns into an intercepting police wing in combat.
## It goes back to its station once the chase is over.
const INTERCEPT_R := 1600.0
const ENGAGED_T := 150.0

func step_police(cur: int):
	if g.get("law") == null or g.get("combat") == null or g.get("universe") == null:
		return
	var si: int = g.db.system_of(cur)
	if not g.universe.lawful(si) or g.law.wanted(si) < 2 or g.law.in_prison():
		return
	if g.get("pilot") != null and g.pilot.claim_pending():
		return
	var pl: Vector2 = g.S.player
	for a in agents_in(cur):
		if str(a.role) != "police" or a.has("lead"):
			continue
		var w := where(a)
		if w[0] == null or (w[0] as Vector2).distance_to(pl) > INTERCEPT_R:
			continue
		engage(a, cur)

func engage(a: Dictionary, wi: int):
	var crew: Array = [a]
	for wid in a.get("wings", []):
		if by_id.has(int(wid)):
			crew.append(by_id[int(wid)])
	for c in crew:
		var w := where(c)
		if w[0] == null:
			continue
		var o: Dictionary = g.combat.spawn(wi, "concord", "interceptor", w[0])
		o.police = true
		o.aggro = true
		o.home = o.p
		o.a = float(w[1])
		o.model = str(c.model)      # the same ship that was flying its beat
		o.sc = float(c.sc)
		o["npc"] = int(c.id)
	for k in [lane_in, lane_out]:
		if k.get(wi, -1) == int(a.id):
			k.erase(wi)
	a.leg = {"k": "engaged", "wi": wi, "t": 0.0, "dur": ENGAGED_T}
	a.plan = []
	a.task = "Intercepting a wanted pilot"
	g.combat.alert("Patrol %s: you are wanted here. Intercepting" % str(a.call), Color("#7fd3ff"))

# ---------------------------------------------------------------- build

## Every world with an exchange becomes a station with a home fleet sized by
## its kind: capitals and free ports busiest, Outer Rim freeports quietest.
func build():
	agents.clear()
	by_id.clear()
	stations.clear()
	st_by_wi.clear()
	lane_in.clear()
	lane_out.clear()
	flashes.clear()
	next_id = 1
	purpose.reset()
	reactions.clear()
	dockside.clear()
	built_for = g.S
	built_wi = int(g.S.current)
	rng.seed = 7741 + int(g.db.systems.size()) * 131
	guests.seed = 4187 + int(g.db.systems.size()) * 131
	if g.get("exchange") == null:
		return
	for wi in range(g.db.planets.size()):
		if g.exchange.spots(wi).is_empty():
			continue
		var si: int = g.db.system_of(wi)
		var st := {"wi": wi, "si": si, "kind": kind_of(si), "cul": culture_of(si),
			"main": g.universe.station_planet(si) == wi or wi == 0}
		st["cap"] = capacity(st)
		stations.append(st)
		st_by_wi[wi] = st
	# v0.71: your own stations see their own traffic; a lawless free port
	# draws smugglers instead of patrols (colonies.gd)
	var co = g.get("colonies")
	if co != null:
		for wi in range(mini(g.db.planets.size(), g.S.worlds.size())):
			if st_by_wi.has(wi) or co.stage(wi) < 1:
				continue
			var si2: int = g.db.system_of(wi)
			var own := {"wi": wi, "si": si2, "kind": "outer" if co.lawless(wi) else "frontier", "cul": culture_of(si2),
				"main": false, "own": true, "cap": 2 + 2 * co.stage(wi)}
			stations.append(own)
			st_by_wi[wi] = own
	if g.get("market") != null:
		g.market.unbind_all()
	_building = true
	for st in stations:
		spawn_fleet(st)
	# where the peaceful aliens live, one of each of their ships always works
	for st in stations.filter(func(s): return bool(s.main) and system_key(int(s.si)) == KithShips.HOME):
		for m in KithShips.SHIPS:
			set_going(make(str(KithShips.SHIPS[m].role), st, m), st)
	_building = false

func kind_of(si: int) -> String:
	return str(g.universe.station_kind(si)) if g.get("universe") != null else "frontier"

func culture_of(si: int) -> String:
	return str(g.galaxy.culture_key(si)) if g.get("galaxy") != null else "frontier"

func system_key(si: int) -> String:
	return str(g.galaxy.sys(si).get("key", "")) if g.get("galaxy") != null else ""

func capital(si: int) -> bool:
	return g.get("galaxy") != null and bool(g.galaxy.is_capital(si))

## Home fleet size by station type.
func capacity(st: Dictionary) -> int:
	var n := 4
	match str(st.kind):
		"core": n = 6
		"outer": n = 3
	if capital(int(st.si)) and bool(st.main):
		n += 3
	if not bool(st.main):
		n = maxi(2, n - 2)
	return n

## Which roles a station's fleet holds, in order (the first are always there).
## Task 5.1: an atlas system's identity sets the mix (identity_roles).
func roles_for(st: Dictionary) -> Array:
	var out: Array = []
	var lawful: bool = str(st.kind) != "outer"
	var mix: Dictionary = g.galaxy.identity(int(st.si)).get("traffic", {}) if g.get("galaxy") != null else {}
	if not mix.is_empty() and not bool(st.get("own", false)):
		return identity_roles(mix, lawful, bool(st.main))
	out.append("hauler")
	out.append("miner")
	if lawful and bool(st.main) and str(st.cul) != "rust":
		out.append("police")
	elif not lawful:
		out.append("bandit")
	out.append("courier")
	out.append("hauler")
	out.append("miner" if lawful else "bandit")
	out.append("courier")
	out.append("hauler")
	return out

## The fleet's roles from an identity's traffic weights, dealt round by round
## so the biggest weights come first and every role with a weight shows up
## in a big enough fleet. Police only fly from a lawful main station; in
## lawless space their slots go to bandits.
const MIX_ORDER := ["hauler", "miner", "police", "bandit", "courier"]
func identity_roles(mix: Dictionary, lawful: bool, main: bool) -> Array:
	var w := {}
	for r in MIX_ORDER:
		w[r] = int(mix.get(r, 0))
	if not lawful or not main:
		if not lawful:
			w.bandit += w.police
		w.police = 0
	var out: Array = []
	var top := 0
	for r in w:
		top = maxi(top, int(w[r]))
	for round_i in range(top):
		for r in MIX_ORDER:
			if int(w[r]) > round_i:
				out.append(r)
	if out.is_empty():
		out.append("hauler")
	return out

func spawn_fleet(st: Dictionary):
	var roles := roles_for(st)
	for i in range(int(st.cap)):
		var role: String = roles[i % roles.size()]
		set_going(make(role, st), st)

## Start a ship somewhere in its routine so the system is busy from the first frame.
func set_going(a: Dictionary, st: Dictionary):
	var r := rng.randf()
	if r < 0.45:
		a.leg = {"k": "dock", "wi": int(st.wi), "t": rng.randf_range(0.0, 80.0), "dur": 90.0}
	elif r < 0.7:
		plan(a)
		a.plan.pop_front()      # already out of the hangar
		next_leg(a)
		skip_into(a, rng.randf())
	else:
		plan(a)
		# fast-forward to the end of the job: flying back home
		while a.plan.size() > 4:
			a.plan.pop_front()
		next_leg(a)
		skip_into(a, rng.randf() * 0.8)

## A new ship of this role; own: the hull it must be (one of kith_ships.gd's).
func make(role: String, st: Dictionary, own := "") -> Dictionary:
	var big: bool = own == "" and capital(int(st.si)) and bool(st.main) and rng.randf() < 0.35
	var model := pick_model(role, str(st.cul), big)
	var code: String = MAKERS[next_id % MAKERS.size()]
	if not big:
		var guest := own if own != "" else KithShips.guest(role, str(st.cul), system_key(int(st.si)), guests)
		if guest != "":
			model = guest
			code = str(KithShips.SHIPS.get(guest, {"code": code}).code)
	var a := {"id": next_id, "role": role, "home": int(st.wi), "model": model, "sc": scale_of(model),
		"fac": faction_for(role, str(st.cul)), "call": "%s-%03d" % [code, 100 + (next_id * 37) % 900],
		"cargo": {}, "value": 0, "task": "", "dest": -1, "plan": [], "leg": {"k": "dock", "wi": int(st.wi), "t": 0.0, "dur": 60.0},
		"wings": []}
	next_id += 1
	agents.append(a)
	by_id[int(a.id)] = a
	# mining teams, police patrols and bandit runs fly in pairs
	var wing_pool: String = {"miner": "miner_wing", "police": "police", "bandit": "bandit_wing", "patrol": "patrol", "salvager": "salvager_wing"}.get(role, "")
	if wing_pool != "":
		_wingman(a, role, pick_model(wing_pool, str(st.cul), false), Vector2(-46.0, 30.0))
	return a

func faction_for(role: String, cul: String) -> String:
	match role:
		"police":
			return "concord" if cul == "concord" else "security"
		"bandit":
			return "vharr" if cul == "vharr" else "bandits"
	return "civilian"

func pick_model(pool_key: String, cul: String, big: bool) -> String:
	var pool: Array = []
	if big and POOL.has(pool_key + "_big"):
		pool += POOL[pool_key + "_big"]
	else:
		pool += POOL.get(pool_key, POOL.courier)
		var fp: Dictionary = FACTION_POOL.get(cul, {})
		pool += fp.get(pool_key, [])
		pool += fp.get(pool_key, [])     # faction ships twice as likely at home
	return str(pool[rng.randi() % pool.size()])

func scale_of(m: String) -> float:
	if m.begins_with("vx_ship_"):
		var key := m.trim_prefix("vx_ship_")
		for h in g.db.data.HULLS:
			if str(h.key) == key:
				return float(SCALE.get(str(h.get("cls", "S")), 0.8))
		return 0.8
	for k in FACTION_CLS:
		if m.ends_with(k):
			return float(SCALE[FACTION_CLS[k]])
	return 0.8

# ------------------------------------------------------------- planning

## A fresh job for a ship docked at its home station: a list of legs out and back.
func plan(a: Dictionary):
	var home: int = int(a.home)
	var legs: Array = []
	a.cargo = {}
	a.items = {}
	a.value = 0
	if str(a.role) in EVENT_ROLES:
		a.plan = purpose.plan(a)
		return
	match str(a.role):
		"miner":
			var spot := belt_spot(home)
			a.task = "Mining the belt"
			legs.append({"k": "lane_out", "wi": home})
			legs.append({"k": "fly", "wi": home, "pts": depart_pts(home, spot), "spd": CRUISE})
			legs.append({"k": "work", "wi": home, "c": spot, "dur": rng.randf_range(70.0, 150.0), "face": rng.randf() * TAU, "mine": true})
			legs.append({"k": "fly", "wi": home, "pts": [spot, hold_c(home)], "spd": CRUISE, "load": true})
			legs.append({"k": "hold", "wi": home})
			legs.append({"k": "lane_in", "wi": home})
			legs.append({"k": "dock", "wi": home, "dur": rng.randf_range(40.0, 90.0), "sell": true})
		"police":
			a.task = "Patrolling the lanes"
			var pts: Array = patrol_pts(home)
			legs.append({"k": "lane_out", "wi": home})
			legs.append({"k": "fly", "wi": home, "pts": pts, "spd": CRUISE * 0.8})
			legs.append({"k": "hold", "wi": home})
			legs.append({"k": "lane_in", "wi": home})
			legs.append({"k": "dock", "wi": home, "dur": rng.randf_range(30.0, 70.0)})
		"bandit":
			var den := hideout(home)
			if not den.is_empty() and rng.randf() < 0.5:
				a.task = "Running goods to " + str(den.name)
				load_cargo(a, "contraband")
				legs.append({"k": "lane_out", "wi": home})
				legs.append({"k": "fly", "wi": home, "pts": depart_pts(home, den.p + Vector2(0, 90)), "spd": CRUISE})
				legs.append({"k": "work", "wi": home, "c": den.p + Vector2(0, 90), "dur": rng.randf_range(40.0, 80.0), "face": -PI * 0.5, "unload": true})
				legs.append({"k": "fly", "wi": home, "pts": [den.p + Vector2(0, 90), hold_c(home)], "spd": CRUISE})
				legs.append({"k": "hold", "wi": home})
				legs.append({"k": "lane_in", "wi": home})
				legs.append({"k": "dock", "wi": home, "dur": rng.randf_range(50.0, 100.0)})
			else:
				legs = trip(a, home, pick_dest(a, home, true), "contraband")
		_:
			var convoy := _wants_convoy(a)
			var fr := claim_freight(a, home)
			if not fr.is_empty():
				legs = trip(a, home, int(fr.wi), "freight", fr.lot)
			else:
				legs = trip(a, home, pick_dest(a, home, false), "passengers" if str(a.role) == "courier" else "goods")
			if convoy and int(a.dest) >= 0 and not (a.items as Dictionary).is_empty():
				form_convoy(a)
	a.plan = legs

## Convoys you come across: now and then a hauler from a lawful main station
## leaves with a second hauler and a police escort, more often where you are.
## They fly as its wingmen, each hauler with its own load, and go home with it.
## merc.raid() turns the lot into combat ships: beat the guards, take what you
## can. One at a time in a system.
const CONVOY_ODDS := 0.08
const CONVOY_ODDS_HERE := 0.3
const CONVOY_OFF := [Vector2(-105, 0), Vector2(-20, 62), Vector2(-80, -62)]

func _wants_convoy(a: Dictionary) -> bool:
	disband(a)
	if _building or str(a.role) != "hauler" or a.has("ev"):
		return false
	var st: Dictionary = st_by_wi.get(int(a.home), {})
	if st.is_empty() or not bool(st.main) or not g.universe.lawful(int(st.si)):
		return false
	for x in agents:
		if x.get("convoy", false) and int(x.home) == int(a.home):
			return false
	return rng.randf() < (CONVOY_ODDS_HERE if int(a.home) == int(g.S.current) else CONVOY_ODDS)

func form_convoy(a: Dictionary):
	var st: Dictionary = st_by_wi[int(a.home)]
	a.convoy = true
	a.task = "Convoy: " + str(a.task).to_lower().left(1) + str(a.task).substr(1)
	for i in range(CONVOY_OFF.size()):
		var role := "hauler" if i == 0 else "police"
		var wm := pick_model(role, str(st.cul), false)
		var off: Vector2 = CONVOY_OFF[i]
		if float(a.sc) > 1.0:
			off *= 1.6
		var w := _wingman(a, role, wm, off)
		w.fac = faction_for(role, str(st.cul))
		if i == 0:
			w.items = Loads.roll(rng, "M", ["trade", "yard", "mine"][rng.randi() % 3])

## The escort goes its own way once the hauler is home.
func disband(a: Dictionary):
	if not a.get("convoy", false):
		return
	for wid in a.wings:
		agents.erase(by_id.get(int(wid), {}))
		by_id.erase(int(wid))
	a.wings = []
	a.erase("convoy")

func _wingman(a: Dictionary, role: String, model: String, off: Vector2) -> Dictionary:
	var w := {"id": next_id, "role": role, "home": int(a.home), "model": model, "sc": scale_of(model), "fac": a.fac,
		"call": "%s-%03d" % [MAKERS[next_id % MAKERS.size()], 100 + (next_id * 37) % 900], "cargo": {}, "value": 0,
		"lead": int(a.id), "off": off, "leg": {"k": "dock", "wi": int(a.home)}, "task": "Wingman"}
	next_id += 1
	agents.append(w)
	by_id[int(w.id)] = w
	a.wings.append(int(w.id))
	return w

## Task 8.3: a lot in transit out of a hauler's system (to system `to` when
## given), with the station it goes to: {lot, wi}, or {} when none.
func claim_freight(a: Dictionary, at_wi: int, to := -1) -> Dictionary:
	if _building or str(a.get("role", "")) != "hauler" or g.get("market") == null:
		return {}
	var lot: Dictionary = g.market.claim(g.db.system_of(at_wi), int(a.id), to)
	if lot.is_empty():
		return {}
	var wi := station_in(int(lot.to))
	if wi < 0 or wi == at_wi:
		lot.hauler = -1
		return {}
	return {"lot": lot, "wi": wi}

## The station a system's freight docks at (its main station first).
func station_in(si: int) -> int:
	var wi: int = g.universe.station_planet(si) if g.get("universe") != null else -1
	if st_by_wi.has(wi) and not bool(st_by_wi[wi].get("own", false)):
		return wi
	for st in stations:
		if int(st.si) == si and not bool(st.get("own", false)):
			return int(st.wi)
	return -1

## A lot is no longer this hauler's (delivered without it): drop the load.
func freight_gone(aid: int, fid: int):
	var a: Dictionary = by_id.get(aid, {})
	if a.is_empty() or int(a.get("fid", -1)) != fid:
		return
	a.fid = -1
	a.cargo = {}
	a.items = {}
	a.value = 0

## Hand a hauler's lot to its buyer (it docked there).
func _drop_freight(a: Dictionary):
	var fid := int(a.get("fid", -1))
	if fid >= 0 and g.get("market") != null:
		g.market.deliver(fid)
	a.fid = -1
	a.cargo = {}
	a.items = {}
	a.value = 0

## Out to another station, dock, and back home.
func trip(a: Dictionary, home: int, dest: int, what: String, lot := {}) -> Array:
	if dest < 0:
		a.task = "Waiting for a contract"
		return [{"k": "dock", "wi": home, "dur": rng.randf_range(60.0, 120.0)}]
	a.dest = dest
	load_cargo(a, what, -1, lot)
	var dn := station_label(dest)
	a.task = ("Hauling %s to %s" if what in ["goods", "freight"] else ("Flying passengers to %s" if what == "passengers" else "Smuggling %s to %s")) % ([cargo_text(a), dn] if what != "passengers" else [dn])
	var hops := maxi(0, lane_hops(g.db.system_of(home), g.db.system_of(dest)))
	var dur := HOP_T * hops + 25.0
	var legs: Array = []
	legs.append({"k": "lane_out", "wi": home})
	legs.append({"k": "fly", "wi": home, "pts": exit_pts(home, dest), "spd": CRUISE, "flash_out": true})
	legs.append({"k": "jump", "from": home, "to": dest, "dur": dur})
	legs.append({"k": "fly", "wi": dest, "pts": arrive_pts(dest, home), "spd": CRUISE, "flash_in": true})
	legs.append({"k": "hold", "wi": dest})
	legs.append({"k": "lane_in", "wi": dest})
	legs.append({"k": "dock", "wi": dest, "dur": rng.randf_range(40.0, 90.0), "swap": true})
	legs.append({"k": "lane_out", "wi": dest})
	legs.append({"k": "fly", "wi": dest, "pts": exit_pts(dest, home), "spd": CRUISE, "flash_out": true})
	legs.append({"k": "jump", "from": dest, "to": home, "dur": dur})
	legs.append({"k": "fly", "wi": home, "pts": arrive_pts(home, dest), "spd": CRUISE, "flash_in": true})
	legs.append({"k": "hold", "wi": home})
	legs.append({"k": "lane_in", "wi": home})
	legs.append({"k": "dock", "wi": home, "dur": rng.randf_range(25.0, 60.0), "sell": true})
	return legs

## A destination station: haulers follow the trade lanes to stations one or
## two jumps away (sometimes another planet in the same system); bandits only
## run between Outer Rim freeports.
func pick_dest(a: Dictionary, home: int, outer_only: bool) -> int:
	var hs: int = g.db.system_of(home)
	var near: Array = []
	var weights: Array = []
	for st in stations:
		var wi: int = int(st.wi)
		if wi == home:
			continue
		if outer_only and str(st.kind) != "outer":
			continue
		var h := lane_hops(hs, int(st.si))
		if h < 0 or h > 2:
			continue
		var w := 3.0 if h == 1 else (1.0 if h == 2 else 1.5)
		if capital(int(st.si)):
			w *= 1.6
		near.append(wi)
		weights.append(w)
	if near.is_empty():
		return -1
	var tot := 0.0
	for w in weights:
		tot += w
	var r := rng.randf() * tot
	for i in range(near.size()):
		r -= weights[i]
		if r <= 0.0:
			return near[i]
	return near[0]

var hop_cache := {}
## Lane jumps between systems over every lane (cached).
func lane_hops(a: int, b: int) -> int:
	if a == b:
		return 0
	var key := a * 100003 + b
	if hop_cache.has(key):
		return hop_cache[key]
	var prev := {a: 0}
	var q: Array = [a]
	var head := 0
	var found := -1
	while head < q.size() and found < 0:
		var u: int = q[head]
		head += 1
		if int(prev[u]) >= 3:
			continue
		for v in g.db.systems[u].get("lanes", []):
			v = int(v)
			if prev.has(v):
				continue
			prev[v] = int(prev[u]) + 1
			if v == b:
				found = int(prev[v])
				break
			q.append(v)
	hop_cache[key] = found
	return found

func station_label(wi: int) -> String:
	if bool(st_by_wi.get(wi, {}).get("own", false)):
		return "your %s station" % str(g.db.planets[wi].get("name", ""))
	if g.get("universe") != null and g.universe.has_station(wi):
		return str(g.universe.station_name(g.db.system_of(wi)))
	return str(g.db.planets[wi].get("name", "the")) + " Exchange"

## Real cargo from the game's resources, with a credit value for later loot.
## from_wi: the station the load is taken on (default: the ship's home).
func load_cargo(a: Dictionary, what: String, from_wi := -1, lot := {}):
	var res: Array = g.db.data.RES
	a.cargo = {}
	a.items = {}            # the same load as hold item ids (raids spill these)
	a.fid = -1
	if what == "freight" and not lot.is_empty() and g.get("merchant") != null:
		# task 8.3: a real lot from the market, delivered or lost by its id
		var gk := str(lot.k)
		var u := int(floorf(float(lot.n)))
		a.fid = int(lot.id)
		a.cargo[str(g.merchant.GOODS[gk].name)] = u
		a.items["goods:" + gk] = u
		a.value = int(u * float(g.merchant.GOODS[gk].price))
		return
	if what == "refugees":
		a.cargo["Refugees"] = rng.randi_range(30, 180)
		a.value = 0
		return
	if what == "salvage":
		# task 10.4: plating and frames stripped off battle wrecks
		for ri in [1, 3, 16]:
			if rng.randf() < 0.7 and ri < res.size():
				var u := rng.randi_range(8, 30)
				a.cargo[str(res[ri].name)] = u
				a.items["ore:%d" % ri] = u
		a.cargo["Machine parts"] = rng.randi_range(2, 8)
		a.items["goods:parts"] = int(a.cargo["Machine parts"])
		a.value = 0
		for k in a.cargo:
			a.value += int(a.cargo[k]) * 55
		return
	if what == "passengers":
		a.cargo["Passengers"] = rng.randi_range(2, 14)
		a.value = int(a.cargo.Passengers) * 220
		return
	if what == "contraband":
		var run: Dictionary = Loads.drugs(rng)
		a.value = 0
		for k in run:
			var info: Dictionary = g.contraband.GOODS[k]
			a.cargo[str(info.name)] = int(run[k])
			a.items["illicit:" + str(k)] = int(run[k])
			a.value += int(int(run[k]) * float(info.price))
		return
	# task 8.3: market goods move only as real lots (above); a hauler with
	# no lot, like a mining team, carries ore, which is not a commodity
	var n := rng.randi_range(1, 2)
	for _i in range(n):
		var ri := rng.randi_range(1, mini(res.size() - 1, 19))
		var u := rng.randi_range(10, 60) * (3 if float(a.sc) > 1.0 else 1)
		a.cargo[str(res[ri].name)] = int(a.cargo.get(str(res[ri].name), 0)) + u
		a.items["ore:%d" % ri] = int(a.items.get("ore:%d" % ri, 0)) + u
	a.value = 0
	for k in a.cargo:
		a.value += int(a.cargo[k]) * 40

func cargo_text(a: Dictionary) -> String:
	var parts: Array = []
	for k in a.cargo:
		parts.append(str(k).to_lower())
	return " and ".join(parts) if not parts.is_empty() else "cargo"

# ------------------------------------------------------------- geometry

func station_c(wi: int) -> Vector2:
	var sp: Array = g.exchange.spots(wi)
	return sp[0] if not sp.is_empty() else Vector2.ZERO

## The station's traffic hangar faces south, so its lane runs down +y.
func door(wi: int) -> Vector2:
	var pt: Dictionary = g.exchange.traffic_port(wi)
	return pt.door if not pt.is_empty() else station_c(wi)

func entry(wi: int) -> Vector2:
	return door(wi) + Vector2(0, g.exchange.LANE)

## Where ships wait their turn for the inbound lane (off the lane's right
## side, toward your hub and away from the belt).
func hold_c(wi: int) -> Vector2:
	return entry(wi) + Vector2(320.0, -160.0)

## Direction of the corridor from a world toward another: toward the other
## system on the galaxy map, or for a planet in the same system a fixed bearing.
func bearing(from_wi: int, to_wi: int) -> float:
	var a: int = g.db.system_of(from_wi)
	var b: int = g.db.system_of(to_wi)
	if a != b:
		var pa = g.db.systems[a].get("pos", null)
		var pb = g.db.systems[b].get("pos", null)
		if pa is Vector2 and pb is Vector2 and pa != pb:
			# the map's south is the station's lane side; keep corridors off the station's back
			return (pb - pa).angle()
		return float((a * 7 + b * 13) % 360) * PI / 180.0
	return PI * 0.5 + (0.9 if to_wi > from_wi else -0.9)

## v0.191: between neighbouring systems joined by a gated route, haulers
## leave and arrive through the jump gate's portal (gates.gd) instead of a
## bare corridor point. null when there is no such gate in wi's space.
func gate_end(wi: int, other_wi: int):
	var gs = g.get("gates")
	if gs == null:
		return null
	var a: int = g.db.system_of(wi)
	var b: int = g.db.system_of(other_wi)
	if a == b:
		return null
	var gt: Dictionary = gs.toward(a, b)
	if gt.is_empty() or int(gt.wi) != wi:
		return null
	return Vector2(gt.p)

## A point out at quantum distance along the corridor (right-hand traffic).
func corridor(wi: int, ang: float, outbound: bool) -> Vector2:
	var d := Vector2.from_angle(ang)
	var side := d.orthogonal() * (CORRIDOR if outbound else -CORRIDOR)
	return station_c(wi) + d * JUMP_R + side

## Leaving: straight out of the lane, then bend onto the corridor.
func exit_pts(wi: int, to_wi: int) -> Array:
	var ang := bearing(wi, to_wi)
	var e := entry(wi) + Vector2(LANE_X, 0)
	var out := e + Vector2(0, 220)
	var far = gate_end(wi, to_wi)
	if far == null:
		far = corridor(wi, ang, true)
	var mid := out + (far - out).normalized() * 500.0
	return [e, out, mid, far]

## Arriving: drop out of quantum on the corridor and fly in to the holding point.
func arrive_pts(wi: int, from_wi: int) -> Array:
	var ang := bearing(wi, from_wi)
	var far = gate_end(wi, from_wi)
	if far == null:
		far = corridor(wi, ang, false)
	var hc := hold_c(wi)
	var mid := hc + (far - hc).normalized() * 500.0
	return [far, mid, hc + (far - hc).normalized() * HOLD_R]

func depart_pts(wi: int, to: Vector2) -> Array:
	var e := entry(wi) + Vector2(LANE_X, 0)
	var out := e + Vector2(0, 200)
	return [e, out, out + (to - out) * 0.5, to]

## Somewhere along the asteroid ring away from your hub's own patch.
func belt_spot(wi: int) -> Vector2:
	if g.get("rocks") == null:
		return station_c(wi) + Vector2(600, 900)
	var rg: Dictionary = g.rocks.ring(wi)
	var a: float = g.rocks.base_angle() + (rng.randf_range(0.35, 1.2) * (1.0 if rng.randf() < 0.5 else -1.0))
	return (rg.c + Vector2.from_angle(a) * float(rg.r)).round()

## A loop past the lane, the holding area and the system's police sites.
func patrol_pts(wi: int) -> Array:
	var c := station_c(wi)
	var e := entry(wi) + Vector2(LANE_X, 0)
	var pts: Array = [e, e + Vector2(0, 240), e + Vector2(420, 520)]
	if g.get("universe") != null:
		for s in g.universe.sites(wi):
			if str(s.get("fac", "")) == "police":
				pts.append(s.p + Vector2(0, 120))
	pts.append(c + Vector2(-g.exchange.BODY_R - 300.0, 300.0))
	pts.append(hold_c(wi) + Vector2(-260, 260))
	pts.append(hold_c(wi) + Vector2(-HOLD_R, 0))
	return pts

func hideout(wi: int) -> Dictionary:
	if g.get("universe") == null:
		return {}
	for s in g.universe.sites(wi):
		if str(s.kind) == "hideout":
			return s
	return {}

## Rounded path with cumulative lengths for sampling.
func make_path(pts: Array) -> Dictionary:
	var p: Array = pts.duplicate()
	for _r in range(2):
		if p.size() < 3:
			break
		var q: Array = [p[0]]
		for i in range(p.size() - 1):
			var a: Vector2 = p[i]
			var b: Vector2 = p[i + 1]
			if i > 0:
				q.append(a.lerp(b, 0.25))
			if i < p.size() - 2:
				q.append(a.lerp(b, 0.75))
		q.append(p[p.size() - 1])
		p = q
	var cum: Array = [0.0]
	for i in range(1, p.size()):
		cum.append(float(cum[i - 1]) + (p[i] as Vector2).distance_to(p[i - 1]))
	return {"p": p, "cum": cum, "len": float(cum[cum.size() - 1])}

## Position and heading along a fly leg after t seconds (eased at both ends).
func sample(lg: Dictionary, t: float) -> Array:
	var path: Dictionary = lg.path
	var f := clampf(t / maxf(0.01, float(lg.dur)), 0.0, 1.0)
	var e := lerpf(f, f * f * (3.0 - 2.0 * f), float(lg.get("ease", 0.5)))
	var s := e * float(path.len)
	var pp: Array = path.p
	var cum: Array = path.cum
	var i := 1
	while i < pp.size() - 1 and float(cum[i]) < s:
		i += 1
	var a: Vector2 = pp[i - 1]
	var b: Vector2 = pp[i]
	var seg := maxf(0.001, float(cum[i]) - float(cum[i - 1]))
	var k := clampf((s - float(cum[i - 1])) / seg, 0.0, 1.0)
	return [a.lerp(b, k), (b - a).angle()]

# ------------------------------------------------------------------ sim

## Start the next leg of a ship's plan (or plan a new job at home).
func next_leg(a: Dictionary):
	if a.plan.is_empty():
		plan(a)
	var prev = where(a)[0]
	var lg: Dictionary = a.plan.pop_front()
	lg["t"] = 0.0
	match str(lg.k):
		"lane_out":
			# wait in the hangar until the outbound lane is clear
			var wi := int(lg.wi)
			var busy: int = lane_out.get(wi, -1)
			if busy != -1 and busy != int(a.id):
				a.plan.push_front(lg)
				a.leg = {"k": "dock", "wi": wi, "t": 0.0, "dur": 1.5}
				return
			lane_out[wi] = int(a.id)
			lg.k = "fly"
			lg["lane"] = "out"
			lg["pts"] = [door(int(lg.wi)) + Vector2(LANE_X, 0), entry(int(lg.wi)) + Vector2(LANE_X, 0)]
			lg["spd"] = LANE_SPD
			lg["ease"] = 0.8
		"lane_in":
			lg.k = "fly"
			lg["lane"] = "in"
			var en := entry(int(lg.wi)) - Vector2(LANE_X, 0)
			lg["pts"] = [hold_c(int(lg.wi)) + Vector2(HOLD_R, 0), en + Vector2(0, 120), en, door(int(lg.wi)) - Vector2(LANE_X, 0)]
			lg["spd"] = LANE_SPD * 1.3
			lg["ease"] = 0.8
		"hold":
			lg["c"] = hold_c(int(lg.wi))
			if prev != null:
				lg["ph0"] = ((prev as Vector2) - lg.c).angle()
	if str(lg.k) == "fly":
		reactions._drop_dodge(a)      # the new leg starts from where it is
		if prev != null:
			lg.pts = lg.pts.duplicate()
			lg.pts[0] = prev
		lg["path"] = make_path(lg.pts)
		lg["dur"] = maxf(2.0, float(lg.path.len) / float(lg.spd))
		if lg.has("flash_in"):
			flash(int(lg.wi), lg.pts[0], (lg.pts[1] - lg.pts[0]).normalized(), true)
	a.leg = lg

## Jump a just-planned ship part way into its current leg (initial spread).
func skip_into(a: Dictionary, f: float):
	var lg: Dictionary = a.leg
	if lg.has("dur"):
		lg.t = float(lg.dur) * f
	if str(lg.k) == "fly" and lg.has("lane"):
		# never start inside a lane: finish it
		lg.t = float(lg.dur)

func flash(wi: int, p: Vector2, d: Vector2, arriving: bool):
	if wi == int(g.S.current):
		flashes.append([p, d, g.time, arriving])
		if g.get("gates") != null:
			g.gates.through(p)

func step(dt: float):
	if g.S.is_empty() or g.get("exchange") == null:
		return
	if not is_same(built_for, g.S) or (agents.is_empty() and stations.is_empty()):
		build()
	var cur := int(g.S.current)
	if cur != built_wi:
		built_wi = cur
		flashes.clear()
	slow_t += dt
	var slow := slow_t >= SLOW_DT
	for a in agents:
		if a.has("lead"):
			continue
		if int(a.leg.get("wi", -1)) == cur:
			tick(a, dt, cur)
		elif slow:
			tick(a, slow_t, cur)
	dockside.step(dt, cur)
	reactions.step(dt, cur)
	if slow:
		purpose.step(slow_t)
		departures.sweep()
		slow_t = 0.0
		step_police(cur)
	var now: float = g.time
	while not flashes.is_empty() and now - float(flashes[0][2]) > FLASH_T:
		flashes.pop_front()

func tick(a: Dictionary, dt: float, cur: int):
	var lg: Dictionary = a.leg
	var wi := int(lg.get("wi", -1))
	match str(lg.k):
		"dock":
			lg.t = float(lg.get("t", 0.0)) + dt
			if float(lg.t) >= float(lg.get("dur", 60.0)):
				if lg.has("settle"):
					purpose.settle(a, wi)
					return
				if lg.has("sell"):
					_drop_freight(a)
				if lg.has("swap") and str(a.role) == "hauler":
					_drop_freight(a)
					var back := claim_freight(a, wi, g.db.system_of(int(a.home)))
					if not back.is_empty() and int(back.wi) == int(a.home):
						load_cargo(a, "freight", wi, back.lot)
					else:
						if not back.is_empty():
							back.lot.hauler = -1
						load_cargo(a, "goods", wi)
					a.task = "Hauling %s home to %s" % [cargo_text(a), station_label(int(a.home))]
				elif lg.has("swap") and str(a.role) == "courier":
					load_cargo(a, "passengers")
					a.task = "Flying passengers home to " + station_label(int(a.home))
				next_leg(a)
		"hold":
			lg.t = float(lg.t) + dt
			var busy: int = lane_in.get(wi, -1)
			if busy == -1 or busy == int(a.id):
				lane_in[wi] = int(a.id)
				next_leg(a)
		"work":
			lg.t = float(lg.t) + dt
			if float(lg.t) >= float(lg.dur):
				if lg.has("mine"):
					load_cargo(a, "goods")
					a.task = "Bringing %s back to %s" % [cargo_text(a), station_label(int(a.home))]
				if lg.has("salvage"):
					load_cargo(a, "salvage")
					a.task = "Bringing salvage back to %s" % station_label(int(a.home))
				if lg.has("unload"):
					a.cargo = {}
					a.items = {}
					a.value = 0
					a.task = "Heading home to " + station_label(int(a.home))
				next_leg(a)
		"free":
			reactions.fly(a, dt)
		"engaged":
			lg.t = float(lg.t) + dt
			if float(lg.t) >= float(lg.dur):
				a.task = ""
				next_leg(a)
		"jump":
			lg.t = float(lg.t) + dt
			if float(lg.t) >= float(lg.dur):
				next_leg(a)
		"fly":
			lg.t = float(lg.t) + dt
			if float(lg.t) >= float(lg.dur):
				var lane := str(lg.get("lane", ""))
				if lane == "out" and lane_out.get(wi, -1) == int(a.id):
					lane_out.erase(wi)
				if lane == "in" and lane_in.get(wi, -1) == int(a.id):
					lane_in.erase(wi)
				if lg.has("flash_out"):
					var pts: Array = lg.pts
					flash(wi, pts[pts.size() - 1], (pts[pts.size() - 1] - pts[pts.size() - 2]).normalized(), false)
				next_leg(a)
		_:
			next_leg(a)

# ---------------------------------------------------------------- raids

## v0.38 cargo raids: haulers and mining teams carrying a load, and bandit
## runners carrying contraband, can be pulled out of their run (interdiction
## or a raid contract). The ship becomes a combat ship (combat.gd) flying its
## own hull, with its load as hold items: disable it and fly over to crack
## its hold, or blow it apart and pick through what's left (haul.gd).
const RAID_ROLES := ["hauler", "miner", "bandit", "salvager"]
const RAID_CLS := {"hauler": "corvette", "miner": "gunship", "bandit": "corvette", "salvager": "gunship"}

func raidable(a: Dictionary) -> bool:
	if a.is_empty() or a.has("lead") or a.get("raided", false) or not RAID_ROLES.has(str(a.role)):
		return false
	if (a.get("items", {}) as Dictionary).is_empty():
		return false
	return str(a.leg.get("k", "")) in ["fly", "hold", "work", "free"]

## Raidable ships in a system within r of p, nearest first.
func raid_targets(wi: int, p: Vector2, r: float) -> Array:
	var out: Array = []
	for a in agents_in(wi):
		if not raidable(a):
			continue
		var w := where(a)
		if w[0] == null:
			continue
		var d: float = (w[0] as Vector2).distance_to(p)
		if d <= r:
			out.append([d, a])
	out.sort_custom(func(x, y): return float(x[0]) < float(y[0]))
	return out.map(func(x): return x[1])

## Turn a traffic ship (and its wingmen) into combat ships in the current
## system. Returns the lead combat ship, or {}.
func ambush(a: Dictionary, wi: int, job := -1) -> Dictionary:
	if not raidable(a) or g.get("combat") == null:
		return {}
	var w := where(a)
	if w[0] == null:
		return {}
	var bandit := str(a.role) == "bandit"
	var o: Dictionary = _raided(wi, bandit, str(RAID_CLS.get(str(a.role), "corvette")), w[0])
	o.a = float(w[1])
	o.model = str(a.model)
	o.sc = float(a.sc)
	o.items = (a.items as Dictionary).duplicate()
	o.trader = true
	o.interdicted = true
	o.raid = int(a.id)
	o.call = str(a.call)
	o.tid = -1
	if job >= 0:
		o.job = job
	if bandit:
		o.outlaw = true
		o.aggro = true
	for wid in a.get("wings", []):
		var wa: Dictionary = by_id.get(int(wid), {})
		var ww := where(wa) if not wa.is_empty() else [null, 0.0]
		if ww[0] == null:
			continue
		var hauls: bool = not (wa.get("items", {}) as Dictionary).is_empty()
		var guard: bool = a.get("convoy", false) and not hauls
		var e: Dictionary = _raided(wi, bandit, "corvette" if hauls else ("gunship" if guard else "fighter"), ww[0])
		e.a = float(ww[1])
		e.model = str(wa.model)
		e.sc = float(wa.sc)
		e.home = ww[0]
		e.call = str(wa.call)
		if hauls:                  # a second prize: crack it like the first
			e.items = (wa.items as Dictionary).duplicate()
			e.trader = true
			e.interdicted = true
			e.pirated = true
			e.tid = -1
			continue
		e.escort_of = int(o.id)
		if guard:
			e.police = true
			e.aggro = true
		if bandit:
			e.outlaw = true
			e.aggro = true
	remove(a)
	if a.has("captain"):
		g.captains.attacked(int(a.captain), o)
	return o

func _raided(wi: int, bandit: bool, k: String, p: Vector2) -> Dictionary:
	return g.combat.spawn_pirate(wi, k, p) if bandit else g.combat.spawn(wi, "concord", k, p)

## Take a ship and its wingmen out of the traffic for good. Its lot of
## freight (task 8.3) is lost to the economy: a raid holds it now, or nothing.
func remove(a: Dictionary):
	if int(a.get("fid", -1)) >= 0 and g.get("market") != null:
		g.market.lose(int(a.fid))
		a.fid = -1
	for wid in a.get("wings", []):
		var wa: Dictionary = by_id.get(int(wid), {})
		agents.erase(wa)
		by_id.erase(int(wid))
	for k in [lane_in, lane_out]:
		for wi2 in k.keys():
			if int(k[wi2]) == int(a.id):
				k.erase(wi2)
	a.raided = true
	agents.erase(a)
	by_id.erase(int(a.id))

# -------------------------------------------------------------- drawing

func draw_voxel(v, wi: int):
	_draw_flashes(v)
	dockside.draw_voxel(v, wi)
	var d = g.drawer
	var dc := door(wi) if st_by_wi.has(wi) else Vector2(0, -1e9)
	for a in agents:
		var lg: Dictionary = by_id.get(int(a.get("lead", a.id)), a).leg
		if int(lg.get("wi", -1)) != wi:
			continue
		var w := where(a)
		if w[0] == null:
			continue
		var p: Vector2 = w[0]
		if not d.visible(p, 120):
			continue
		var m := str(a.model)
		if not v.has_sprite(m):
			continue
		var ang: float = float(w[1]) + reactions.rock(a)
		# inside the door the hull slips behind the station's face
		var inside := absf(p.x - dc.x) < 60.0 and p.y < dc.y + 30.0 and p.y > dc.y - 80.0
		var order := (dc.y - 30.0) if inside else p.y + 40.0
		var up: float = dockside.lift(a, p)
		v.put(m, p, ang, float(a.sc), g.combat_view.coat_of(v, a), up, order)
		Thrusters.other(v, "t%d" % int(a.id), m, p, ang, float(a.sc), up, order, float(g.time), float(g.zoom))
		reactions.draw(v, a, p, ang, order)
		var fire := KithShips.flame(m, g.strikes.ENGINE)
		var col := fire
		if str(a.role) == "police":
			col = Color(0.4, 0.6, 1.0) if int(g.time * 2.0 + a.id) % 2 == 0 else Color(1.0, 0.3, 0.3)
		elif str(a.role) == "patrol":
			col = Color(1.0, 0.85, 0.4)
		v.add_light(p - Vector2.from_angle(ang) * 22.0 * float(a.sc), 10.0, 60.0, col, 0.7)
		var burn := 0.12 if str(lg.k) == "work" else 0.6
		if dockside.towed(a):
			continue                      # the tugs do the work
		for e in v.anchor(m, "engine", p, ang, float(a.sc)):
			g.strikes.plume(v, e, Vector2.from_angle(ang + PI), burn, fire, clampf(v.size_of(m).x * float(a.sc) / 70.0, 0.5, 2.0))

## The beams local ships are using: [from, to, width, colour, kind]. A patrol
## scanning you, salvage crews' torches and mining teams' cutters.
func beams_now(now: float) -> Array:
	var out: Array = reactions.beams(now) + g.haunts.beams(now)
	var wi := int(g.S.current)
	var cb = g.get("contraband")
	if cb != null and float(cb.scan_t) >= 0.0 and str(cb.scan_by) == "police":
		var sc := police_near(cb.scan_from, 120.0)
		if not sc.is_empty():
			out.append([sc.p, g.S.player, 4.0 + 2.0 * sin(now * 8.0), Color(0.45, 0.8, 1.0), "beam"])
	for a in agents:
		var lg: Dictionary = by_id.get(int(a.get("lead", a.id)), a).leg
		if int(lg.get("wi", -1)) != wi or str(lg.k) != "work" or not (lg.has("salvage") or lg.has("mine")):
			continue
		var w := where(a)
		if w[0] == null or not g.drawer.visible(w[0], 60):
			continue
		var dir := Vector2.from_angle(float(w[1]))
		var L = g.vworld.layer
		var nose: float = L.size_of(str(a.model)).x * float(a.sc) * 0.42 if L != null and L.has_sprite(str(a.model)) else 12.0
		var p: Vector2 = w[0] + dir * nose
		if lg.has("salvage") and fmod(now * 0.8 + a.id * 0.27, 1.0) < 0.6:
			out.append([p, p + dir * 40.0 + Vector2(sin(now * 0.9 + a.id), cos(now * 0.6)) * 10.0, 3.0, Color(0.6, 0.85, 1.0), "jet"])
		if lg.has("mine") and fmod(now * 0.6 + a.id * 0.31, 1.0) < 0.7:
			out.append([p, p + dir * 46.0 + Vector2(sin(now * 0.7 + a.id), cos(now * 0.5)) * 8.0, 3.0, Color(1.0, 0.55, 0.2), "jet"])
	return out

func draw_fx(fx: Node2D):
	var wi := int(g.S.current)
	var font := ThemeDB.fallback_font
	var now: float = g.time
	var pl: Vector2 = g.S.player
	if not g.strikes.on():                 # else the beams are models (art/strikes.gd)
		for x in beams_now(now):
			fx.draw_line(x[0], x[1], Color(x[3], 0.55), 2.0)
			fx.draw_circle(x[1], 4.0, Color((x[3] as Color).lightened(0.5), 0.7))
	for a in agents:
		var lead: Dictionary = by_id.get(int(a.get("lead", a.id)), a)
		var lg: Dictionary = lead.leg
		if int(lg.get("wi", -1)) != wi:
			continue
		var w := where(a)
		if w[0] == null:
			continue
		var p: Vector2 = w[0]
		if not g.drawer.visible(p, 60):
			continue
		# a raid contract's target wears red brackets wherever it is on screen
		if a.has("mark"):
			var k := 0.6 + 0.4 * sin(now * 5.0)
			var r := 30.0 * float(a.sc) + 6.0 * k
			for q in range(4):
				var c := p + Vector2(r if q % 2 == 0 else -r, r if q < 2 else -r)
				var sx := -signf(c.x - p.x) * 10.0
				var sy := -signf(c.y - p.y) * 10.0
				fx.draw_line(c, c + Vector2(sx, 0), Color(1.0, 0.35, 0.3, 0.85), 2.0)
				fx.draw_line(c, c + Vector2(0, sy), Color(1.0, 0.35, 0.3, 0.85), 2.0)
		# a tag on ships near you says who they are and what they're doing
		if a.has("lead"):
			continue
		var dist := pl.distance_to(p)
		if dist < 300.0:
			var al := clampf((300.0 - dist) / 120.0, 0.0, 1.0)
			var col := Color(0.55, 0.75, 1.0) if str(a.role) == "police" else (Color(1.0, 0.45, 0.4) if str(a.role) == "bandit" else Color(0.85, 0.9, 1.0))
			match str(a.role):
				"patrol": col = Color(1.0, 0.85, 0.45)
				"refugee": col = Color(0.75, 1.0, 0.8)
				"salvager": col = Color(0.65, 0.85, 1.0)
			fx.draw_string(font, p + Vector2(-90, -36), "%s  ·  %s" % [str(a.call), a.get("tag", TAGS.get(str(a.role), ""))], HORIZONTAL_ALIGNMENT_CENTER, 180, 11, Color(col, al))
			fx.draw_string(font, p + Vector2(-130, -22), str(a.task), HORIZONTAL_ALIGNMENT_CENTER, 260, 9, Color(0.8, 0.85, 0.9, al * 0.8))

## Where ships enter and leave the system: a clap of plasma, and the comet of
## the hull going out or coming in.
func _draw_flashes(v):
	for f in flashes:
		var u := clampf((float(g.time) - float(f[2])) / FLASH_T, 0.0, 1.0)
		var p: Vector2 = f[0]
		if not g.drawer.visible(p, 200.0):
			continue
		var dir: Vector2 = f[1]
		var tint: Color = v.energy(Color(0.35, 0.65, 1.0))
		Blasts.burn(v, "ring", p, u, 70.0, p.x, 0.0, p.y - 30.0, tint)
		g.blasts.wave(p, 110.0, u, Color(0.35, 0.65, 1.0), p.x)
		# arriving it runs in to p; leaving it runs away along dir
		var x := -240.0 * (1.0 - u) if f[3] else 320.0 * u
		Energy.loop(v, "comet", p + dir * x, 10.0, dir.angle(), 2.6 * (1.0 - 0.5 * u), float(g.time), tint, p.y + 2.0)
		v.add_light(p, 16.0, 160.0, Color(0.4, 0.7, 1.0), 1.6 * (1.0 - u))
