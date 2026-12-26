extends RefCounted
## Contracts app (v0.28, issue #98): every job in one list. Before v0.28 a
## pilot hunted through four boards: space missions (Industry > Missions),
## the on-foot Contract Hub / Back Room / Wristlink board, cargo contracts
## on the Trade terminal, and merc, rescue and crew work in the Pilot
## record. This app reads all of them into one shape and shows them in one
## list with filters (the Contracts app's tabs: All, Active, Combat, Cargo,
## On foot, Salvage, Black Market), a detail card, Accept, Pin to
## tracker and Route. Missions can be taken anywhere (proposal decision 2);
## cargo contracts and rescue calls still need you docked, as before.
##
## What each job is about stands on its row and large on its card as a 3D
## model (job_model.gd, all in one stage3d.gd scene).
##
## Reached as g.contracts_app; a store (S.contracts_ui) keeps the pins.

const Style := preload("res://src/ui/ui_style.gd")
const Kit := preload("res://src/ui/ui_kit.gd")
const Tiers := preload("res://src/careers/tiers.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Stage3D := preload("res://src/ui/stage3d.gd")
const JobModel := preload("res://src/ui/job_model.gd")

const MAX_PINS := 3
## Career tab -> the categories it shows ([] = every category). v0.89:
## one tab per career; mining got its own (it used to sit under Cargo).
const FILTERS := {"c_all": [], "c_active": [], "c_combat": ["combat"], "c_mining": ["mining"], "c_cargo": ["cargo"],
	"c_onfoot": ["onfoot", "crew"], "c_salvage": ["salvage"], "c_backroom": ["backroom"]}
## Category -> [chip text, colour, icon].
const RunCard := preload("res://src/ui/run_card.gd")
const HuntCard := preload("res://src/ui/hunt_card.gd")
const CATS := {
	"combat": ["COMBAT", Style.BAD, "combat"], "mining": ["MINING", Color("#d49cff"), "ore"],
	"cargo": ["CARGO", Style.CYAN, "inventory"],
	"onfoot": ["ON FOOT", Color("#f29ac9"), "onfoot"], "salvage": ["SALVAGE", Style.GOOD, "salvage"],
	"backroom": ["BLACK MARKET", Style.WARN, "backroom"],
	"crew": ["CREW", Color("#6fb4ff"), "onfoot"],
}

var g
var store_key := "contracts_ui"
var sel := ""                  # selected entry key
var show_locked := false       # locked jobs unfolded under the list
var stage                      # the 3D scene (kept across rebuilds)

func _init(game):
	g = game

func store_default() -> Dictionary:
	# track: the job the maps point at (mission_marks.gd); seen: jobs it has met
	# fac / near: the board's faction filter and Nearest first sort
	return {"pins": [], "track": "", "seen": [], "fac": "", "near": false}

func store_migrate(_s: Dictionary, _from: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

# ------------------------------------------------------------- the list

## Every job as one entry:
## {key, cat, title, sub, reward, where, desc, active, lock, accept, route, abandon,
##  tier (0 Easy .. 4 Elite, -1 none), foot (expects on-foot gear)}
## accept / route / abandon are Callables or null.
func entries() -> Array:
	var out: Array = []
	_space(out)
	_ground(out)
	_cargo(out)
	_plots(out)
	_merc(out)
	for m in ["bigjob", "records", "runs", "bhunts", "dhunts", "outlaws", "story", "war", "finale", "wfinale", "gevents"]:
		if g.get(m) != null:
			out.append_array(g.get(m).entries(self))
	_rescue(out)
	_extras(out)
	return out

## Docked at Gallows Rock, the outlaw port (exchange_dock.gd at_den)?
func at_den() -> bool:
	var ex = g.get("exchange")
	return ex != null and ex.has_method("at_den") and ex.at_den()


## A board title from a contract's one-line description: first letter up,
## the rest as written (String.capitalize() title-cased every word, split
## "T8" into "T 8" and turned "CR" into "Cr"), without the pay in brackets
## at the end, which the reward column already shows.
static func title_case(s: String) -> String:
	var re := RegEx.new()
	re.compile("\\s*\\([^()]*CR[^()]*\\)$")
	s = re.sub(s, "").strip_edges()
	return s.left(1).to_upper() + s.substr(1) if s != "" else s

func _e(key: String, cat: String, title: String, reward: String, sub: String, active: bool) -> Dictionary:
	return {"key": key, "cat": cat, "title": title, "reward": reward, "sub": sub, "where": "", "desc": "", "active": active,
		"lock": "", "accept": null, "route": null, "abandon": null, "log": "", "tier": -1, "foot": false, "expect": "", "sway": "",
		"fac": "", "jumps": -1}

func _space_cat(o: Dictionary) -> String:
	if g.bmarket.is_ours(str(o.get("kind", ""))) and g.bmarket.left() <= 0:
		return "backroom"
	match g.jobs.category(o):
		"combat", "jumpers", "escort":
			return "combat"
		"ore", "extract":
			return "mining"
	match str(o.get("kind", "")):
		"prospect":
			return "mining"
		"haul", "freight":
			return "cargo"
	return "salvage"

func _space(out: Array):
	if g.get("jobs") == null or not g.S.has("contracts"):
		return
	var c: Dictionary = g.S.contracts
	var full: bool = c.active.size() >= g.jobs.MAX_ACTIVE
	for o in c.active:
		var oo: Dictionary = o
		var e := _e("job:%d" % int(oo.id), _space_cat(oo), str(oo.text), g.ui.job_reward_text(oo), g.economy.poster_name(oo), true)
		_place(e, oo)
		e.job = oo
		e.where = g.jobs.where_text(oo)
		e.log = g.jobs.log_key(oo)
		e.tier = clampi(int(oo.get("tier", 0)), 0, 4)
		_sway(e, oo)
		if str(oo.kind) == "combat":
			e.expect = str(g.ladder.EXPECT[clampi(int(oo.get("rung", 0)), 0, 4)])
		e.desc = "%s  ·  %d%% done" % [str(oo.get("cname", g.jobs.KIND_NAMES.get(str(oo.kind), "Job"))), int(g.economy.progress_of(oo) * 100.0)]
		if g.jobs.is_field(oo):
			e.route = func(): _route_job(oo)
		e.abandon = func(): g.economy.abandon(int(oo.id))
		out.append(e)
	for o in c.offers:
		var oo: Dictionary = o
		var e := _e("job:%d" % int(oo.id), _space_cat(oo), str(oo.text), g.ui.job_reward_text(oo, true), g.economy.poster_name(oo), false)
		_place(e, oo)
		e.job = oo
		e.desc = str(g.jobs.KIND_NAMES.get(str(oo.kind), "Job"))
		if oo.has("ckey"):
			# conflict contracts (conflict_jobs.gd) say what they answer
			e.desc = "%s  ·  %s" % [str(oo.get("cname", e.desc)), str(oo.get("why", ""))]
		if oo.has("story") and g.get("story") != null:
			e.desc = g.story.card_desc(oo)    # story chains: whose story, in their words
		_sway(e, oo)
		if int(oo.get("planet", -1)) >= 0:
			var pl: String = g.jobs.place(int(oo.planet))
			e.where = ("Around " + str(g.db.planets[int(oo.planet)].name) + ", where you are") if pl == "here" else pl
		e.log = g.jobs.log_key(oo)
		e.tier = clampi(int(oo.get("tier", 0)), 0, 4)
		if str(oo.kind) == "combat":
			e.expect = str(g.ladder.EXPECT[clampi(int(oo.get("rung", 0)), 0, 4)])
		if g.jobs.locked(oo):
			e.lock = g.jobs.lock_text(oo)
		elif full:
			e.lock = "You already have %d space missions" % g.jobs.MAX_ACTIVE
		else:
			e.accept = func(): g.economy.accept(int(oo.id))
		out.append(e)

## The poster (for the faction filter) and jumps away (for Nearest first).
func _place(e: Dictionary, o: Dictionary):
	e.fac = str(o.get("faction", ""))
	if int(o.get("planet", -1)) >= 0 and g.get("jobs") != null:
		e.jumps = g.jobs.jumps(int(g.S.current), int(o.planet))

## Mission influence: who a board job helps and hurts in the galaxy.
func _sway(e: Dictionary, o: Dictionary):
	if g.get("influence") != null and g.get("reputation") != null:
		e.sway = g.influence.sway_text(o, g.reputation.rival_of(o))
		var gv: String = g.people.giver(o) if g.get("people") != null else ""
		if e.sway != "" and gv != "":
			e.sway += "  ·  For " + gv
	var od: String = g.jobs.odds_text(o) if g.get("jobs") != null else ""
	if od != "":
		e.sway += ("  ·  " if e.sway != "" else "") + od

func _ground(out: Array):
	var gr = g.get("ground")
	if gr == null:
		return
	var act: Dictionary = gr.active()
	if not act.is_empty() and not act.has("story_job"):    # a story's landing is its board job's row
		var e := _e("ground:" + str(act.id), "backroom" if bool(act.illegal) else "onfoot", str(act.name), "A clean record" if act.has("file") else g.fmt(float(act.reward)) + " CR", gr.place_name(act), true)
		e.desc = str(act.desc)
		e.where = gr.where_text(act)
		e.log = gr.log_key(act)
		e.tier = Tiers.idx_of(int(act.get("tier", 1)))
		e.foot = true
		e.gm = act
		e.sig = act.has("named")
		e.route = func(): _route(int(act.wi), gr.site_pos(act))
		e.abandon = func(): gr.abandon()
		out.append(e)
	for key in ["legal", "illegal"]:
		if key == "illegal" and gr.hidden_lock() != "":
			continue      # Black Market Contracts open after a few regular jobs (blackmarket.gd)
		for m in gr.offers(key):
			var mm: Dictionary = m
			var e := _e("ground:" + str(mm.id), "backroom" if bool(mm.illegal) else "onfoot", str(mm.name), g.fmt(float(mm.reward)) + " CR",
				gr.place_name(mm), false)
			e.desc = str(mm.desc) + (" Illegal: a crimestat if you're seen." if bool(mm.illegal) and not bool(mm.get("outlaws", false)) else "")
			e.log = gr.log_key(mm)
			e.tier = Tiers.idx_of(int(mm.get("tier", 1)))
			e.foot = true
			e.gm = mm
			e.sig = mm.has("named")      # a named boss (onfoot/bosses.gd)
			if gr.has_method("tier_lock") and gr.tier_lock(mm) != "":
				e.lock = gr.tier_lock(mm)
			elif not act.is_empty():
				e.lock = "Finish your on-foot contract first"
			else:
				e.accept = func():
					if gr.accept(str(mm.id)):
						g.notify("Contract accepted: " + str(mm.name), Style.GOOD)
			out.append(e)

func _cargo_cat(o: Dictionary) -> String:
	return "backroom" if str(o.get("twist", "")) == "smuggle" and g.bmarket.left() <= 0 else "cargo"

func _cargo(out: Array):
	var m = g.get("merchant")
	if m == null:
		return
	for j in m.st().jobs:
		var jj: Dictionary = j
		var tl: float = m.time_left(jj)
		var e := _e("cargo:%s" % str(jj.get("id", jj.res)), _cargo_cat(jj), "Haul %d %s to %s" % [int(jj.n), m.load_name(jj), g.universe.station_name(int(jj.to))],
			g.fmt(m.payout(jj)) + " CR", ("%ds left" % int(tl)) if tl < INF else "No deadline", true)
		e.src = jj
		e.desc = "Cargo contract from the trade terminal. Deliver at the station hub."
		if m.is_econ(jj):
			e.desc += "  The load fills %s's store." % g.universe.station_name(int(jj.to))
		if jj.has("sup") and g.get("sruns") != null:
			e.desc += "  " + g.sruns.text(jj)
		if str(jj.get("twist", "")) == "smuggle" and g.get("smuggling") != null:
			e.desc = "Smuggling run. Deliver at the station hub.  " + g.smuggling.run_text(jj)
		e.where = "Deliver to " + g.universe.station_name(int(jj.to))
		e.dest_si = int(jj.to)
		_sig(e, jj)
		e.log = "cargo:" + (str(jj.twist) if str(jj.get("twist", "")) != "" else "plain")
		e.tier = m.tier_of(jj)
		e.route = func(): _route_system(int(jj.to))
		if jj.has("drop"):
			_drop(e, jj)
			e.route = func(): _route(int(jj.drop.wi), jj.drop.p)
		out.append(e)
	if not m.docked():
		return
	var si: int = m.here_si()
	for o in m.offers(si):
		var oo: Dictionary = o
		var tw: String = str(m.TWIST_TEXT[oo.twist])
		var sl: String = g.sruns.label(oo) if g.get("sruns") != null else ""
		var e := _e("cargo:o%d" % int(oo.id), _cargo_cat(oo), "%s %d %s to %s" % [sl + ":" if sl != "" else "Haul", int(oo.n), m.load_name(oo), g.universe.station_name(int(oo.to))],
			g.fmt(float(oo.pay)) + " CR", "%d jump%s%s" % [int(oo.hops), "" if int(oo.hops) == 1 else "s", ("  ·  " + tw) if tw != "" else ""], false)
		e.src = oo
		e.fac = str(oo.get("fac", ""))
		e.jumps = int(oo.hops)
		if sl != "":
			# faction supply runs say whose front or colony they feed
			e.sub += "  ·  for the " + g.sruns._short(e.fac)
		e.desc = "%s posted at %s.%s" % [("%s run for the %s" % [sl, g.sruns._short(str(oo.fac))]) if sl != "" else "Cargo contract", g.universe.station_name(si), "  The drop pays a %d%% risk premium." % roundi((m.risk_premium(int(oo.to)) - 1.0) * 100.0) if m.risk_premium(int(oo.to)) > 1.0 else ""]
		var why: String = m.need_text(oo)
		if why != "":
			e.desc += "  " + why
		if str(oo.twist) == "smuggle" and g.get("smuggling") != null:
			e.desc = "Smuggling run posted at %s.  %s" % [g.universe.station_name(si), g.smuggling.run_text(oo)]
		e.log = "cargo:" + (str(oo.twist) if str(oo.twist) != "" else "plain")
		e.tier = m.tier_of(oo)
		e.where = "Deliver to " + g.universe.station_name(int(oo.to))
		e.dest_si = int(oo.to)
		_sig(e, oo)
		if oo.has("drop"):
			_drop(e, oo)
		if m.lock_text(oo) != "":
			e.lock = m.lock_text(oo)
		elif str(oo.twist) == "smuggle" and m.smuggle_room() < int(oo.n):
			e.lock = "Nowhere to stow the contraband"
		elif str(oo.twist) != "smuggle" and m.room() < int(oo.n):
			e.lock = "Not enough free freight space"
		else:
			e.accept = func(): m.accept(int(oo.id))
		out.append(e)

## A load handed over in empty space (careers/dead_drop.gd).
func _drop(e: Dictionary, o: Dictionary):
	e.title = "Drop %d %s in empty space" % [int(o.n), g.merchant.load_name(o)]
	e.desc = g.drops.text(o)
	e.where = g.merchant.drop_name(o).left(1).to_upper() + g.merchant.drop_name(o).substr(1)
	e.log = "cargo:drop"
	e.erase("dest_si")
	if not e.active:
		e.sub = "%d jump%s  ·  Lights off, no questions" % [int(o.hops), "" if int(o.hops) == 1 else "s"]

## A system's signature contract (galaxy/landmarks.gd) keeps its own title
## and story; the plain line it replaces stays in the detail text.
func _sig(e: Dictionary, o: Dictionary):
	if not o.has("sig"):
		return
	var plain := str(e.title)
	e.title = str(o.sig.title)
	e.desc = "%s\n%s.  %s" % [str(o.sig.text), plain, str(e.get("desc", ""))]
	e.sig = true

func _plots(out: Array):
	var pp = g.get("plots")
	if pp == null:
		return
	var wi := int(g.S.current)
	for j in pp.st().jobs:
		var jj: Dictionary = j
		var e := _e("plot:%d" % int(jj.id), "mining", "Mine %d units in plot %d" % [int(jj.n), int(jj.k) + 1], g.fmt(float(jj.pay)) + " CR",
			"%s  ·  %d/%d mined" % [str(g.db.planets[int(jj.wi)].name), int(jj.get("got", 0)), int(jj.n)], true)
		e.src = jj
		e.desc = "Mining contract: your drones and your ship may work this plot until it's done." + _miner_note()
		e.where = "Plot %d on %s" % [int(jj.k) + 1, str(g.db.planets[int(jj.wi)].name)]
		e.tier = pp.tier_of(jj)
		out.append(e)
	for o in pp.offers(wi):
		var oo: Dictionary = o
		var e := _e("plot:o%d" % int(oo.id), "mining", "Mine %d units in plot %d" % [int(oo.n), int(oo.k) + 1], g.fmt(float(oo.pay)) + " CR", str(g.db.planets[wi].name), false)
		e.src = oo
		e.desc = "Mining contract: comes with the rights to the plot." + ("  Claim raiders come for it once you start cutting." if pp.tier_of(oo) > 0 else "")
		e.desc += _miner_note()
		e.tier = pp.tier_of(oo)
		e.where = "Plot %d on %s" % [int(oo.k) + 1, str(g.db.planets[wi].name)]
		if pp.lock_text(oo) != "":
			e.lock = pp.lock_text(oo)
		else:
			e.accept = func(): pp.accept(int(oo.id))
		out.append(e)

func _merc(out: Array):
	var mc = g.get("merc")
	if mc == null:
		return
	for j in mc.st().jobs:
		var jj: Dictionary = j
		var e := _e("merc:%d" % int(jj.id), "backroom" if str(jj.kind) in ["heist", "prize"] else "combat", title_case(mc.describe(jj)), g.fmt(float(jj.pay)) + " CR", "Lantern Syndicate prize" if str(jj.kind) == "prize" else "Mercenary contract", true)
		e.src = jj
		e.desc = mc.blurb(jj) if mc.has_method("blurb") else "Escorts and bounties pay on completion."
		e.log = "merc:" + str(jj.kind)
		_sig(e, jj)
		if str(jj.kind) == "prize" and g.get("influence") != null:
			e.sway = g.influence.sway_text({}, str(jj.fac))
		if jj.has("tier"):
			e.tier = mc.tier_of(jj)
		if jj.has("p"):
			e.route = func(): _route(int(jj.wi), jj.p)
		elif jj.has("to"):
			e.route = func(): _route(int(jj.wi), jj.to)
		out.append(e)
	for o in mc.offers(int(g.S.current)):
		var oo: Dictionary = o
		var heist := str(oo.kind) in ["heist", "prize"]
		var e := _e("merc:o%d" % int(oo.id), "backroom" if heist else "combat", title_case(mc.describe(oo)), g.fmt(float(oo.pay)) + " CR", ("Lantern Syndicate prize" if str(oo.kind) == "prize" else "Fence's job") if heist else "Mercenary board", false)
		e.src = oo
		e.desc = mc.blurb(oo) if mc.has_method("blurb") else "Escorts and bounties pay on completion."
		e.log = "merc:" + str(oo.kind)
		_sig(e, oo)
		if str(oo.kind) == "prize" and g.get("influence") != null:
			e.sway = g.influence.sway_text({}, str(oo.fac))
		e.tier = mc.tier_of(oo)
		if mc.lock_text(oo) != "":
			e.lock = mc.lock_text(oo)
		else:
			e.accept = func(): mc.accept(int(oo.id))
		out.append(e)

func _rescue(out: Array):
	var rl = g.get("roles")
	if rl == null:
		return
	for r in rl.rescues():
		var rr: Dictionary = r
		var e := _e("rescue:%d" % int(rr.id), "salvage", title_case(rl.describe(rr)), g.fmt(rl.payout(rr)) + " CR", "Aboard: dock at any station" if rr.aboard else "Rescue call", true)
		e.desc = "Pick them up (slow down next to them), then dock at any station."
		e.tier = rl.tier_of(rr)
		if not rr.aboard:
			e.route = func(): _route(int(rr.wi), rr.p)
		out.append(e)
	if not g.fuel.at_station():
		return
	for o in rl.offers(int(g.S.current)):
		var oo: Dictionary = o
		var e := _e("rescue:o%d" % int(oo.id), "salvage", title_case(rl.describe(oo)), g.fmt(float(oo.pay)) + " CR", "Station rescue board", false)
		e.desc = "A ship with a med bay earns more." + ("  Raiders are circling it." if rl.tier_of(oo) > 0 else "")
		e.tier = rl.tier_of(oo)
		if rl.lock_text(oo) != "":
			e.lock = rl.lock_text(oo)
		else:
			e.accept = func(): rl.accept(int(oo.id))
		out.append(e)

## Work that isn't a contract you accept but belongs on the board:
## dropship crew seats.
func _extras(out: Array):
	var rl = g.get("roles")
	if rl != null and rl.seats() > 0:
		var c := _e("crew", "crew", "Dropship crew wanted", g.fmt(float(rl.SQUAD_FEE)) + " CR / seat", "Crew %d/%d seats" % [rl.squad().size(), rl.seats()], false)
		c.desc = "Hired crew join your on-foot contracts: they follow, take cover and shoot."
		c.route = func(): g.ui.open("crew")
		out.append(c)

## Jobs in progress, counted without touching the boards (reading offers
## would post new ones and move the boards' dice).
func active_count() -> int:
	var n := 0
	if g.S.has("contracts"):
		n += (g.S.contracts.active as Array).size()
	if g.get("ground") != null and not g.ground.active().is_empty():
		n += 1
	for m in ["merchant", "plots", "merc"]:
		if g.get(m) != null:
			n += (g.get(m).st().jobs as Array).size()
	if g.get("roles") != null:
		n += g.roles.rescues().size()
	if g.get("outlaws") != null:
		n += g.outlaws.hunted().size()
	if g.runs.current() != "":
		n += 1
	if g.get("gevents") != null:
		n += g.gevents.live().filter(func(e): return e.joined).size()
	return n

## The entries a filter tab shows.
func filtered(page: String) -> Array:
	var cats: Array = FILTERS.get(page, [])
	var fac := str(st().get("fac", ""))
	var near: bool = bool(st().get("near", false))
	var out: Array = []
	for e in entries():
		if page == "c_active" and not e.active:
			continue
		if not cats.is_empty() and not cats.has(e.cat):
			continue
		# the faction filter (audit, Dec 2026) hides offers, never your jobs
		if fac != "" and not e.active and str(e.get("fac", "")) != fac:
			continue
		out.append(e)
	# active first, then what you can take, then locked; Nearest first sorts
	# each group by jumps away (unknown distance last)
	out.sort_custom(func(a, b):
		var ra: int = 0 if a.active else (1 if a.accept is Callable else 2)
		var rb: int = 0 if b.active else (1 if b.accept is Callable else 2)
		if ra != rb or not near:
			return ra < rb
		var ja: int = int(a.get("jumps", -1)) if int(a.get("jumps", -1)) >= 0 else 99
		var jb: int = int(b.get("jumps", -1)) if int(b.get("jumps", -1)) >= 0 else 99
		return ja < jb)
	return out

## Filter the board to one faction's offers ("" for all).
func set_fac(f: String):
	st().fac = f
	sel = ""

func set_near(on: bool):
	st().near = on
	sel = ""

## The faction filter and Nearest first toggle above the list.
func _filter_row(body: VBoxContainer):
	var ui = g.ui
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	body.add_child(row)
	var cur := str(st().get("fac", ""))
	var opts: Array = [["", "All factions"]]
	if g.get("factions") != null:
		for f in g.factions.by_key:
			opts.append([str(f), str(g.factions.def(str(f)).short)])
	for o in opts:
		var k := str(o[0])
		var b: Button = ui.btn(("● " if cur == k else "") + str(o[1]), func():
			set_fac(k)
			ui.refresh(), false, "Show offers from %s" % ("every poster" if k == "" else str(o[1])), 8)
		b.set_meta("fac_filter", k)
		row.add_child(b)
	var near: bool = bool(st().get("near", false))
	var nb: Button = ui.btn(("● " if near else "") + "Nearest first", func():
		set_near(not near)
		ui.refresh(), false, "Sort offers by jumps away", 8)
	nb.set_meta("near_sort", near)
	row.add_child(nb)

## A job on offer that you can't take yet (ship, standing, slots, room).
static func is_locked(e: Dictionary) -> bool:
	return not e.active and not (e.accept is Callable) and str(e.lock) != ""

# ------------------------------------------------------------- pins

func pinned(key: String) -> bool:
	return st().pins.has(key)

func toggle_pin(key: String):
	_lines_ms = -100000
	var p: Array = st().pins
	if p.has(key):
		p.erase(key)
	else:
		p.append(key)
		while p.size() > MAX_PINS:
			p.pop_front()

## Pinned jobs for the HUD's objective tracker: [colour, title, reward].
## The HUD asks 10 times a second, so the answer is kept for a second.
var _lines: Array = []
var _lines_ms := -100000

func tracker_lines(fresh := false) -> Array:
	if st().pins.is_empty():
		return []
	var now := Time.get_ticks_msec()
	if not fresh and now - _lines_ms < 1000:
		return _lines
	_lines_ms = now
	_lines = _tracker_lines()
	return _lines

func _tracker_lines() -> Array:
	var out: Array = []
	var by := {}
	for e in entries():
		by[e.key] = e
	for k in st().pins.duplicate():
		if not by.has(k):
			st().pins.erase(k)      # finished or gone
			continue
		var e: Dictionary = by[k]
		out.append([CATS[e.cat][1], str(e.title), str(e.reward)])
	return out

# ------------------------------------------------------------- routing

## Waypoint to a spot in this system, or the galaxy map on that world.
func _route(wi: int, pos):
	if wi == int(g.S.current) and pos is Vector2:
		g.set_waypoint(pos)
		g.ui.close()
		return
	var ui = g.ui
	if ui.gmap.is_empty():
		ui.Galaxy.new(g).free()
	ui.gmap.sys = g.db.system_of(wi)
	ui.gmap.planet = wi
	ui.gmap.level = 1.0
	ui.open("galaxy")

func _route_system(si: int):
	var ui = g.ui
	if ui.gmap.is_empty():
		ui.Galaxy.new(g).free()
	ui.gmap.sys = clampi(si, 0, g.db.systems.size() - 1)
	ui.gmap.level = 1.0
	ui.open("galaxy")

func _route_job(o: Dictionary):
	var tg: Dictionary = g.jobs.target(o)
	if tg.is_empty():
		return
	if int(tg.planet) == int(g.S.current):
		g.jobs.track(o)
		g.ui.close()
	else:
		_route(int(tg.planet), null)

# --------------------------------------------------------------- page

func _stage():
	if stage == null or not is_instance_valid(stage):
		stage = Stage3D.new(g)
	return stage

func build(body: VBoxContainer, page: String):
	var ui = g.ui
	var gr = g.get("ground")
	var list: Array = filtered(page)
	var head := "Taken anywhere. Cargo contracts and rescue calls are posted at stations: dock to see them."
	if page == "c_backroom":
		body.add_child(ui.title_lbl("BLACK MARKET CONTRACTS", 16, Style.WARN))
		if gr != null and gr.hidden_lock() != "":
			body.add_child(ui.wrap_lbl(str(gr.hidden_lock()) + ".", 8, Style.BAD, 600))
			return
		head = "Robbery, smuggling and worse. Nobody is after you until somebody sees you."
	body.add_child(ui.wrap_lbl(head, 8, Style.DIM, 600))
	if page != "c_backroom":
		var word: String = g.dilemmas.hub_text()      # what your answers on jobs did to your name
		if word != "":
			body.add_child(ui.wrap_lbl(word, 8, Style.WARN, 600))
	_filter_row(body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_stage().begin()
	body.add_child(Stage3D.under(stage, row, true))
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 4)
	row.add_child(left)
	# v0.89: jobs you can't take yet fold away under the list, so the board
	# leads with work you can do now
	var open: Array = list.filter(func(e): return not is_locked(e))
	var locked: Array = list.filter(func(e): return is_locked(e))
	var shown: Array = open + (locked if show_locked else [])
	var keys: Array = []
	for e in shown:
		keys.append(e.key)
	if sel == "" or not keys.has(sel):
		sel = str(keys[0]) if not keys.is_empty() else ""
	if open.is_empty():
		left.add_child(ui.lbl("Nothing you can take here right now. New work is posted every few minutes.", 8, Style.DIM))
	var pick: Dictionary = {}
	for e in open:
		left.add_child(_row(e))
		if e.key == sel:
			pick = e
	if not locked.is_empty():
		var fb: Button = ui.btn(("Hide the %d locked job%s" if show_locked else "Show %d locked job%s (need a better ship, more standing or a free slot)") % [locked.size(), "" if locked.size() == 1 else "s"], func():
			show_locked = not show_locked
			ui.refresh(), false, "Jobs you can't take yet", 8)
		fb.set_meta("locked_fold", locked.size())
		left.add_child(fb)
	if show_locked:
		for e in locked:
			left.add_child(_row(e))
			if e.key == sel:
				pick = e
	var w: float = ui.content_size().x
	var detail := PanelContainer.new()
	detail.add_theme_stylebox_override("panel", Kit.sheet(false, Color(0, 0, 0, 0), 12.0))
	detail.custom_minimum_size.x = clampf(w * 0.4, 280.0, 440.0)
	detail.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(detail)
	detail.add_child(_detail(pick, detail.custom_minimum_size.x - 30.0))
	stage.finish()
	if page == "c_active":
		build_record(body)
	if page == "c_combat":
		build_ladder(body)

## The combat ladder under the Combat tab (v0.71: the old Space board tab
## is gone; its missions are in this list, its ladder rows here).
func build_ladder(body: Control):
	var ui = g.ui
	body.add_child(ui.spacer(8))
	body.add_child(ui.header("Combat ladder"))
	var hint: String = g.ladder.start_hint()
	if hint != "":
		body.add_child(ui.wrap_lbl(hint, 8, ui.C_GOLD, 640))
	for lr in g.ladder.board_rows():
		var col: Color = ui.C_TEXT if lr.open else ui.C_DIM
		var txt := "%d. %s (%s)  •  %s  •  about %s CR" % [int(lr.rung) + 1, str(lr.name), str(g.jobs.TIER_NAMES[int(lr.get("tier", lr.rung))]), str(lr.progress), g.fmt(float(lr.pay))]
		if not lr.open:
			txt += "  •  " + str(lr.lock)
		body.add_child(ui.lbl(txt, 8, col))

## "3 taken · 2 finished · 1 failed" for a mission type ("" when untried).
func record_text(key: String) -> String:
	var ml = g.get("mlog")
	if ml == null or key == "" or ml.count(key, "taken") <= 0:
		return ""
	var parts: Array = ["%d taken" % ml.count(key, "taken"), "%d finished" % ml.count(key, "done")]
	if ml.count(key, "failed") > 0:
		parts.append("%d failed" % ml.count(key, "failed"))
	if ml.count(key, "abandoned") > 0:
		parts.append("%d abandoned" % ml.count(key, "abandoned"))
	return "  ·  ".join(parts)

## v0.47 mission record: how each type has gone for you.
func build_record(body: VBoxContainer):
	var ml = g.get("mlog")
	if ml == null:
		return
	var rows: Array = ml.rows()
	body.add_child(ui_spacer(10))
	body.add_child(Kit.text(g.ui, "label", "Mission record", Style.ACCENT))
	if rows.is_empty():
		body.add_child(g.ui.lbl("No missions taken yet.", 8, Style.DIM))
		return
	var tt: Dictionary = ml.totals()
	body.add_child(g.ui.lbl("%d taken  ·  %d finished  ·  %d failed  ·  %d abandoned" % [int(tt.taken), int(tt.done), int(tt.failed), int(tt.abandoned)], 8, Style.TEXT))
	for r in rows.slice(0, 12):
		var rate := "-" if float(r[5]) < 0.0 else "%d%%" % roundi(float(r[5]) * 100.0)
		body.add_child(g.ui.lbl("%s   %d taken · %d done · %d failed · %d abandoned · %s finished" % [str(r[0]), int(r[1]), int(r[2]), int(r[3]), int(r[4]), rate], 8, Style.DIM))

func ui_spacer(h: float) -> Control:
	return g.ui.spacer(h)

## One list row: the career stripe row the station boards share.
func _row(e: Dictionary) -> Button:
	var ui = g.ui
	return stripe_row(g, e, e.key == sel, func():
		sel = e.key
		g.audio.play("tick", Vector2.ZERO)
		ui.refresh(), stage)

## v0.92 row stripe (the Contracts app and the station contract board):
## dark plate, a thin edge in the career colour, a thick left bar.
static var _rows := {}
static func row_box(col: Color, lit: bool) -> StyleBoxFlat:
	var k := col.to_html() + str(lit)
	if not _rows.has(k):
		var s := StyleBoxFlat.new()
		s.bg_color = Color(col.r, col.g, col.b, 0.14) if lit else Color(Style.GUN.r, Style.GUN.g, Style.GUN.b, 0.92)
		s.border_color = col if lit else Color(col.r, col.g, col.b, 0.35)
		s.set_border_width_all(1)
		s.border_width_left = 4
		s.content_margin_left = 10
		s.content_margin_right = 10
		s.content_margin_top = 4
		s.content_margin_bottom = 4
		_rows[k] = s
	return _rows[k]

## One stripe row (v0.204, UI overhaul stage 5): the career icon on a
## tile edged in the poster's faction colour, title over a caps line in the
## career colour (CAREER · where), difficulty pips, how far it is, a status
## chip, then the credits in gold with the other rewards small beneath.
## st: the page's 3D scene; what the job is about stands on the tile.
static func stripe_row(g, e: Dictionary, selected: bool, cb: Callable, st = null) -> Button:
	var cat: Array = CATS[e.cat]
	var col: Color = cat[1]
	var locked := is_locked(e)
	var b: Button = g.ui.btn("", cb, false, "", 8)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = Kiosk.TOUCH_ROW_H + 10.0 if g.touch else 50.0
	b.add_theme_stylebox_override("normal", row_box(col, selected))
	b.add_theme_stylebox_override("hover", row_box(col, true))
	b.add_theme_stylebox_override("pressed", row_box(col, true))
	b.add_theme_stylebox_override("focus", row_box(col, true))
	b.set_meta("contract", str(e.key))
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8
	h.offset_right = -10
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	h.add_child(type_tile(g, e, 44.0 if st != null else 38.0, locked, st))
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 0)
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.alignment = BoxContainer.ALIGNMENT_CENTER
	nv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(nv)
	var nm: Label = g.ui.lbl(str(e.title), 8, Style.DIM if locked else Style.WHITE)
	nm.add_theme_font_override("font", g.ui.ui_bold)
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.clip_text = true
	nv.add_child(nm)
	var bits: Array = [str(cat[0])]
	if bool(e.get("sig", false)):
		bits.append("SIGNATURE")
	if str(e.sub) != "":
		bits.append(str(e.sub).to_upper())
	var sl := Kiosk.caps(g, " · ".join(bits), col.lightened(0.2) if not locked else Style.DIM)
	sl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sl.clip_text = true
	nv.add_child(sl)
	var status := "ACTIVE" if e.active else ("LOCKED" if locked else ("PINNED" if g.contracts_app.pinned(str(e.key)) else ""))
	if status != "":
		var stc := Kiosk.caps(g, status, Style.GOOD if e.active else (Style.DIM if locked else Style.CYAN))
		stc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(stc)
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 3)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.custom_minimum_size.x = 64
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(mid)
	var ti := int(e.get("tier", -1))
	if ti >= 0:
		var pp := Pips.new(ti, locked)
		pp.tooltip_text = Tiers.name_of(ti)
		mid.add_child(pp)
	var dist := dist_text(e)
	if dist != "" and not str(e.sub).to_upper().contains(dist):
		mid.add_child(Kiosk.caps(g, dist, Style.DIM))
	var parts: Array = reward_parts(str(e.reward))
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 0)
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	rv.custom_minimum_size.x = 118
	rv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(rv)
	var r: Label = g.ui.title_lbl(str(parts[0]) if not parts.is_empty() else "", 12, Style.DIM if locked else Style.GOLD)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rv.add_child(r)
	if parts.size() > 1:
		var ex: Label = g.ui.lbl(" · ".join(parts.slice(1)), 8, Style.DIM if locked else Style.GOOD.lerp(Style.TEXT, 0.35))
		ex.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		ex.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ex.clip_text = true
		ex.custom_minimum_size.x = 118
		ex.add_theme_font_size_override("font_size", 11)
		rv.add_child(ex)
	for c in [nm, sl, r]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

## "2650 CR  •  +1 standing  •  6 Silicon" -> ["2650 CR", "+1 standing", "6 Silicon"]
static func reward_parts(t: String) -> Array:
	var out: Array = []
	for p in t.replace("·", "•").split("•"):
		if p.strip_edges() != "":
			out.append(p.strip_edges())
	return out

## "HERE", "1 JUMP", "3 JUMPS" or "" when unknown.
static func dist_text(e: Dictionary) -> String:
	var j := int(e.get("jumps", -1))
	if j < 0:
		return ""
	return "HERE" if j == 0 else ("%d JUMP%s" % [j, "" if j == 1 else "S"])

## The career icon on a tile in the career colour, with a bar along its
## foot in the poster's faction colour (none for unaffiliated work).
static func type_tile(g, e: Dictionary, px: float, locked := false, st = null) -> PanelContainer:
	var cat: Array = CATS[e.cat]
	var col: Color = Style.DIM if locked else cat[1]
	var t := PanelContainer.new()
	t.custom_minimum_size = Vector2(px if st == null else px * 1.45, px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.r, col.g, col.b, 0.22)
	sb.border_color = Color(col.r, col.g, col.b, 0.7)
	sb.set_border_width_all(1)
	var fac := str(e.get("fac", ""))
	if fac != "" and g.get("factions") != null and not g.factions.def(fac).is_empty():
		sb.border_color = g.factions.color(fac)
		sb.border_width_bottom = 4
		t.tooltip_text = str(g.factions.def(fac).get("name", fac))
	t.add_theme_stylebox_override("panel", sb)
	if st != null:
		sb.bg_color = Color(col.darkened(0.75), 0.9)
		JobModel.show(g, st, "row:" + str(e.key), t, e, cat[1], true, 0.55 if locked else 0.0)
		return t
	var ic := Style.icon_rect(str(cat[2]), maxi(2, int(px / 16.0)), col.lightened(0.25))
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_child(ic)
	return t

## The large picture on a job's card: what it is about, in its career's
## light. A named boss stands there in their armour, with their gun.
static func hero(g, st, e: Dictionary, px: Vector2) -> Panel:
	var col: Color = CATS[e.cat][1]
	var p := Panel.new()
	p.custom_minimum_size = px
	p.tooltip_text = "Drag to turn it"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.darkened(0.86), 0.92)
	sb.border_color = Color(col, 0.5)
	sb.set_border_width_all(1)
	sb.border_width_bottom = 3
	p.add_theme_stylebox_override("panel", sb)
	p.draw.connect(_floor.bind(p, col))
	p.set_meta("job_model", str(e.key))
	JobModel.show(g, st, "hero", p, e, col)
	return p

## The floor it stands on: a grid of light running away into the dark.
static func _floor(p: Control, col: Color):
	var far := p.size.y * 0.60
	var mid := p.size.x * 0.5
	for i in range(-14, 15):
		var x := i * p.size.x * 0.055
		var a := Vector2(mid + x, far)
		var b := Vector2(mid + x * 3.4, p.size.y - 3.0)
		if absf(x) * 3.4 > mid:         # cut off at the side of the frame
			b = a.lerp(b, clampf((mid - absf(x)) / (absf(x) * 2.4), 0.0, 1.0))
		if absf(x) < mid:
			p.draw_polyline_colors(PackedVector2Array([a, b]), PackedColorArray([Color(col, 0.0), Color(col, 0.30)]), 1.0, true)
	for i in range(1, 8):
		var y := lerpf(far, p.size.y - 3.0, pow(i / 7.0, 2.2))
		p.draw_line(Vector2(1, y), Vector2(p.size.x - 1, y), Color(col, 0.04 + 0.025 * i), 1.0, true)

## The goods a job pays in, each a model with its count (null: none).
static func reward_tiles(g, st, e: Dictionary) -> HFlowContainer:
	if not e.get("job") is Dictionary or (e.job.reward.items as Dictionary).is_empty():
		return null
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 6)
	f.add_theme_constant_override("v_separation", 4)
	for k in e.job.reward.items:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		var t := Panel.new()
		t.custom_minimum_size = Vector2(46, 46)
		t.add_theme_stylebox_override("panel", row_box(Style.GOOD, false))
		h.add_child(t)
		var d := JobModel.ware(g, int(k))
		st.show_item("pay:" + str(k), t, str(d.model), (d.spec as Dictionary).merged({"room": 0.86, "spin": 0.5, "glow": Color(Style.GOOD, 0.6)}, true))
		var l: Label = g.ui.lbl("%s x %d" % [str(g.db.res(int(k)).name), int(e.job.reward.items[k])], 8, Style.GOOD)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(l)
		f.add_child(h)
	return f

## Five slanted difficulty pips, lit up to the job's tier in its colour.
class Pips extends Control:
	var tier := 0
	var dim := false
	func _init(t: int, d := false, px := Vector2(60, 9)):
		tier = t
		dim = d
		custom_minimum_size = px
		mouse_filter = Control.MOUSE_FILTER_PASS
	func _draw():
		var n := Tiers.COUNT
		var w := (size.x - (n - 1) * 3.0) / n
		var c: Color = Style.DIM if dim else Tiers.col_of(tier)
		for i in range(n):
			var x := i * (w + 3.0)
			var pts := PackedVector2Array([Vector2(x + 2.0, 0), Vector2(x + w + 2.0, 0), Vector2(x + w, size.y), Vector2(x, size.y)])
			draw_colored_polygon(pts, c if i <= tier else Color(1, 1, 1, 0.12))

## The way there as a chain of stops: you, each jump, the job. Names come
## from the navigator's legs when the job is on the maps.
class RouteStrip extends Control:
	var stops: Array = []
	var col := Style.CYAN
	var font: Font
	func _init(f: Font, names: Array, c: Color, w: float):
		font = f
		stops = names
		col = c
		custom_minimum_size = Vector2(w, 40)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw():
		var n := stops.size()
		if n < 2:
			return
		var x0 := 10.0
		var x1 := size.x - 10.0
		var y := 10.0
		draw_line(Vector2(x0, y), Vector2(x1, y), Color(col, 0.45), 2.0)
		for i in range(n):
			var x := lerpf(x0, x1, float(i) / float(n - 1))
			var end := i == 0 or i == n - 1
			draw_circle(Vector2(x, y), 6.0 if end else 4.0, Style.GUN_DEEP)
			draw_arc(Vector2(x, y), 6.0 if end else 4.0, 0.0, TAU, 16, Style.WHITE if i == 0 else (col if end else Color(col, 0.8)), 2.0)
			if i == n - 1:
				draw_circle(Vector2(x, y), 3.0, col)
			var lab := str(stops[i])
			if lab == "" or (not end and n > 4):
				continue
			var al := HORIZONTAL_ALIGNMENT_CENTER
			var lx := x - 60.0
			if i == 0:
				al = HORIZONTAL_ALIGNMENT_LEFT
				lx = x - 6.0
			elif i == n - 1:
				al = HORIZONTAL_ALIGNMENT_RIGHT
				lx = x - 114.0
			draw_string(font, Vector2(lx, y + 24.0), lab, al, 120.0, 11, Style.TEXT if end else Style.DIM)


## Missions pass 1: the contractor's briefing and the live objective
## checklist (briefing.gd) for space board jobs.
const MARK := {"done": ["✓", Style.GOOD], "now": ["▸", Color.WHITE], "todo": ["○", Style.DIM],
	"bonus": ["★", Style.GOLD], "met": ["★", Style.GOOD], "missed": ["✗", Style.BAD]}

func _brief_block(v: VBoxContainer, e: Dictionary, w: float):
	var o = e.get("job")
	if e.get("gm") is Dictionary and g.get("brief") != null:
		# on-foot contracts: their bonus objective (missions play item 1)
		var bl: Dictionary = g.brief.foot_line(e.gm)
		if not bl.is_empty():
			v.add_child(Kit.text(g.ui, "label", "Bonus objective", Style.ACCENT))
			var mk: Array = MARK.get(str(bl.state), ["★", Style.GOLD])
			v.add_child(g.ui.wrap_lbl("%s  %s" % [mk[0], str(bl.text)], 8, mk[1], w))
		return
	if not o is Dictionary or g.get("brief") == null:
		return
	var ui = g.ui
	var b: Dictionary = g.brief.briefing(o)
	# story cards already quote the character's line in the description
	if str(b.text) != "" and not o.has("story"):
		v.add_child(Kit.text(ui, "label", "Briefing", Style.ACCENT))
		v.add_child(ui.wrap_lbl("\"%s\"" % str(b.text), 8, Style.TEXT, w))
		if str(b.sign) != "":
			v.add_child(ui.lbl("— " + str(b.sign), 8, Style.DIM))
	var obs: Array = g.brief.objectives(o)
	if obs.is_empty():
		return
	v.add_child(Kit.text(ui, "label", "Objectives", Style.ACCENT))
	for x in obs:
		var st := str(x.state)
		var m: Array = MARK.get(st, ["○", Style.DIM])
		var col: Color = m[1]
		if not e.active and st in ["done", "now"]:
			col = Style.TEXT     # not taken yet: a plain list
		var l: Label = ui.wrap_lbl("%s  %s" % [m[0], str(x.text)], 8, col, w)
		l.set_meta("objective", st)
		v.add_child(l)

## The stops on the way to a job: your system, each system on the route,
## then the job's world. Empty when the job has no place on the map.
func route_stops(e: Dictionary) -> Array:
	var wi := -1
	var o = e.get("job")
	if o is Dictionary:
		wi = int(o.get("planet", -1))
	elif e.get("gm") is Dictionary:
		wi = int(e.gm.get("wi", -1))
	var here_wi := int(g.S.current)
	var a: int = g.db.system_of(here_wi)
	var b := -1
	var end := ""
	if e.has("dest_si") and g.get("universe") != null:
		b = int(e.dest_si)
		end = g.universe.station_name(b)
	elif wi >= 0 and wi < g.db.planets.size():
		b = g.db.system_of(wi)
		end = str(g.db.planets[wi].name)
	if b < 0 or g.get("galaxy") == null or (wi == here_wi and b == a):
		return []
	var out: Array = ["You · " + str(g.db.planets[here_wi].name)]
	if a != b:
		var r = g.galaxy.route(a, b, false)
		var sys: Array = r if typeof(r) == TYPE_ARRAY else []
		for i in range(1, sys.size() - 1):
			out.append(str(g.db.systems[int(sys[i])].name))
		# uncharted on the way: unnamed stops, one per jump
		if sys.size() < 2:
			for i in range(maxi(0, int(e.get("jumps", 1)) - 1)):
				out.append("")
	out.append(end)
	return out

## The detail card for the selected job, with its action bar.
func _detail(e: Dictionary, w: float) -> VBoxContainer:
	var ui = g.ui
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	if e.is_empty():
		v.add_child(ui.lbl("Pick a job on the left.", 8, Style.DIM))
		return v
	var cat: Array = CATS[e.cat]
	var tracked: bool = e.active and g.get("marks") != null and g.marks.is_tracked(str(e.key))
	# what it is about, over a projector: drag to turn it
	var top := hero(g, _stage(), e, Vector2(w, 214))
	v.add_child(top)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 2)
	v.add_child(hv)
	var chip: Label = ui.lbl(str(cat[0]) + ("  ·  SIGNATURE" if bool(e.get("sig", false)) else "") + ("  ·  ACTIVE" if e.active else "") + ("  ·  TRACKED" if tracked else ""), 8, cat[1])
	chip.add_theme_font_override("font", ui.ui_caps)
	chip.add_theme_stylebox_override("normal", Style.chip(cat[1]))
	chip.position = Vector2(8, 8)
	top.add_child(chip)
	var tl: Label = Kit.text(ui, "title", str(e.title), Color.WHITE)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART    # a long title no longer squeezes the list
	tl.custom_minimum_size.x = w
	hv.add_child(tl)
	if str(e.sub) != "":
		hv.add_child(ui.lbl(str(e.sub), 8, Style.DIM))
	if str(e.desc) != "":
		v.add_child(ui.wrap_lbl(str(e.desc), 8, Style.TEXT, w))
	if e.has("run"):
		v.add_child(RunCard.build(g, str(e.run), w))
	if HuntCard.wants(g, e):
		v.add_child(HuntCard.build(g, e.gm, w))
	_brief_block(v, e, w)
	var ti := int(e.get("tier", -1))
	if ti >= 0:
		v.add_child(Kit.text(ui, "label", "Difficulty", Style.ACCENT))
		var dr := HBoxContainer.new()
		dr.add_theme_constant_override("separation", 10)
		var pp := Pips.new(ti, false, Vector2(90, 11))
		pp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dr.add_child(pp)
		dr.add_child(ui.lbl("%s  (tier %d of %d)" % [Tiers.name_of(ti), ti + 1, Tiers.COUNT], 8, Tiers.col_of(ti)))
		v.add_child(dr)
		var ex: String = str(e.get("expect", ""))
		if ex == "":
			ex = str(Tiers.GEAR_TEXT[ti]) if bool(e.get("foot", false)) else str(Tiers.SHIP_TEXT[ti])
		v.add_child(ui.wrap_lbl("Expects: %s" % ex.to_lower(), 8, Style.DIM, w))
	if str(e.where) != "":
		v.add_child(Kit.text(ui, "label", "Where", Style.ACCENT))
		v.add_child(ui.wrap_lbl(str(e.where), 8, Style.TEXT, w))
		var stops := route_stops(e)
		if stops.size() >= 2:
			v.add_child(RouteStrip.new(ui.ui_bold, stops, cat[1], w))
	if str(e.get("sway", "")) != "":
		v.add_child(Kit.text(ui, "label", "Faction power", Style.ACCENT))
		v.add_child(ui.wrap_lbl(str(e.sway), 8, Style.TEXT, w))
	v.add_child(Kit.text(ui, "label", "Reward", Style.ACCENT))
	var parts: Array = reward_parts(str(e.reward))
	v.add_child(ui.title_lbl(str(parts[0]) if not parts.is_empty() else str(e.reward), 16, Style.GOLD))
	var wares := reward_tiles(g, stage, e)
	if wares != null:
		v.add_child(wares)
		parts = parts.filter(func(x): return str(x) != g.db.mats_text(e.job.reward.items))
	if parts.size() > 1:
		var rf := HFlowContainer.new()
		rf.add_theme_constant_override("h_separation", 6)
		rf.add_theme_constant_override("v_separation", 4)
		for p_ in parts.slice(1):
			var rc: Label = ui.lbl(str(p_), 8, Style.GOOD)
			rc.add_theme_stylebox_override("normal", Style.chip(Style.GOOD))
			rf.add_child(rc)
		v.add_child(rf)
	var rec := record_text(str(e.get("log", "")))
	if rec != "":
		v.add_child(Kit.text(ui, "label", "Your record", Style.ACCENT))
		v.add_child(ui.wrap_lbl(rec, 8, Style.DIM, w))
	if str(e.lock) != "":
		v.add_child(ui.wrap_lbl(str(e.lock), 8, Style.BAD, w))
	var acts := HFlowContainer.new()
	if e.accept is Callable:
		var ab: Button = ui.btn("ACCEPT", e.accept, false, "Take this job", 16)
		ab.add_theme_stylebox_override("normal", ui.theme_res.get_stylebox("pressed", "Button"))
		ab.add_theme_color_override("font_color", Style.INK)
		acts.add_child(ab)
	var key: String = e.key
	acts.add_child(ui.btn("UNPIN" if pinned(key) else "PIN", func(): toggle_pin(key), false, "Show it in the HUD's objective tracker (up to %d)" % MAX_PINS, 16))
	var mark: Dictionary = g.marks.by_key(key) if e.active and g.get("marks") != null else {}
	if not mark.is_empty():
		if not tracked:
			acts.add_child(ui.btn("TRACK", func():
				g.marks.track(key)
				ui.refresh(), false, "Mark it on the galaxy map, system map and minimap, with the route there", 16))
		if g.get("nav") != null:
			var on: bool = g.nav.key() == key
			acts.add_child(ui.btn("CLEAR COURSE" if on else "SET COURSE", func():
				if on:
					g.nav.stop("Course cleared")
				else:
					var why: String = g.nav.start(key)
					if why != "":
						g.notify("No course: " + why, Color("#ff8a96"))
				ui.refresh(), false, "Autopilot there leg by leg: jumps, gates, lightspeed, then the marker. Thrust to take the stick", 16))
		v.add_child(Kit.text(ui, "label", "On the maps", Style.ACCENT))
		v.add_child(ui.wrap_lbl(("Tracked: " if tracked else "") + g.marks.where_text(mark), 8, Style.TEXT, w))
		var lg: Array = g.nav.legs(mark) if g.get("nav") != null else []
		if not lg.is_empty():
			v.add_child(ui.wrap_lbl("Course: " + " > ".join(lg), 8, Style.DIM, w))
	if e.route is Callable:
		var rt: Callable = e.route
		acts.add_child(ui.btn("ROUTE", func():
			if not mark.is_empty():
				g.marks.track(key)
			rt.call(), false, "Track it and set a waypoint, or open the map on its system", 16))
	for x in e.get("extra", []):
		acts.add_child(ui.btn(str(x[0]), x[1], false, str(x[2]) if x.size() > 2 else "", 16))
	if e.abandon is Callable:
		acts.add_child(ui.btn("Abandon", e.abandon, false, "", 8))
	v.add_child(acts)
	return v

## For mining work: what to fly, when the ship you're in can't mine.
func _miner_note() -> String:
	var hint: String = g.ship.mine_hint()
	return "" if hint == "" else "  " + hint + " Your drones can mine it either way."
