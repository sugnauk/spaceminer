extends RefCounted
## Research, discoveries, rare cores and unique blueprints, ship mastery,
## achievements, tutorial, planetary clearance and system permits.

var g
var tick := 0.0
var banner := {}     # current discovery banner for the HUD {text, sub, color, time}

const TUTORIAL := [
	{"text": "Fly with W A S D (or the arrow keys).", "touch": "Drag your left thumb anywhere on the left to fly.", "key": "move",
		"tpl": "Fly with {move_up} {move_left} {move_down} {move_right}.", "pad": "Fly with the left stick {move}."},
	{"text": "Hold SPACE near an asteroid to mine it, or hold the left mouse button over one.", "touch": "Fly close to an asteroid and hold MINE.", "key": "mine",
		"tpl": "Hold {mine} near an asteroid to mine it, or hold {fire_pointer} over one.", "pad": "Hold {mine} near an asteroid to mine it, or push the right stick {aim} towards one."},
	{"text": "Fly over the loose ore: your tractor beam pulls it into the hold.", "key": "collect"},
	{"text": "Return to the station (press R for autopilot) to sell your cargo.", "touch": "Tap HOME to fly back to the station and sell your cargo.", "key": "sell",
		"tpl": "Return to the station (press {return} for autopilot) to sell your cargo.", "pad": "Return to the station (Return to drop-off in the quick menu {quick_menu}) to sell your cargo."},
	{"text": "Press U and buy an upgrade.", "touch": "Tap CMD, open Upgrades and buy one.", "key": "upgrade",
		"tpl": "Press {win_upgrades} and buy an upgrade.", "pad": "Open Ship and upgrades from the quick menu {quick_menu} and buy an upgrade."},
	{"text": "Press N (Fleet) and build your first mining drone.", "touch": "In CMD, open Fleet and build your first mining drone.", "key": "drone",
		"tpl": "Press {win_fleet} (Fleet) and build your first mining drone.", "pad": "Open Fleet command from the quick menu {quick_menu} and build your first mining drone."},
	{"text": "Build a collector drone too: drones cut, collectors haul.", "key": "collector"},
	{"text": "Tutorial complete. Clear the belt, research (T) and grow your industry (I).", "touch": "Tutorial complete. Clear the belt, then research and grow your industry from CMD.", "key": "done",
		"tpl": "Tutorial complete. Clear the belt, research ({win_research}) and grow your industry ({win_industry}).", "pad": "Tutorial complete. Clear the belt, then research and grow your industry from the quick menu {quick_menu}."},
]

func _init(game):
	g = game

func has(key: String) -> bool:
	return g.S.research.get(key, false)

func tech_state(t: Dictionary) -> String:
	if has(t.key):
		return "done"
	for q in t.req:
		if not has(q):
			return "locked"
	if t.has("blueprint") and not g.S.uniques.get(t.blueprint, false):
		return "blueprint"
	return "available"

func can_research(t: Dictionary) -> bool:
	return tech_state(t) == "available" and float(g.S.rp) >= float(t.rp) and int(g.S.blueprints) >= int(t.get("bp", 0))

func research(key: String) -> bool:
	var t: Dictionary = g.db.tech_by_key[key]
	if not can_research(t):
		return false
	g.S.rp = float(g.S.rp) - float(t.rp)
	g.S.blueprints = int(g.S.blueprints) - int(t.get("bp", 0))
	g.S.research[key] = true
	g.notify("Research complete: " + t.name, Color("#a6c8ff"))
	g.audio.play("research", Vector2.ZERO)
	g.ship.compute()
	g.industry.refresh_needed()
	if g.S.research.size() >= 20:
		unlock_achievement("research20")
	if g.goals:
		g.goals.add_xp(float(t.rp) * 0.5)
		g.goals.toast("research", "Research complete", str(t.name), Color("#a6c8ff"))
	return true

## First-time discoveries grant research points; rare+ finds get a banner.
func discover(i: int, pos: Vector2):
	var r: int = g.db.rarity(i)
	if not g.S.discovered.get(str(i), false):
		g.S.discovered[str(i)] = true
		var rp := 10.0 * pow(r + 1, 2)
		g.S.rp = float(g.S.rp) + rp
		if r >= 2:
			show_banner("NEW DISCOVERY: " + g.db.res(i).name.to_upper(), g.db.rarity_name(i).to_upper() + " mineral  +" + str(int(rp)) + " research", g.db.rarity_color(r), r)
		else:
			g.notify("New resource catalogued: " + g.db.res(i).name + " (+" + str(int(rp)) + " RP)", g.db.rarity_color(r))
		if g.goals:
			g.goals.add_xp(20.0 * (r + 1), pos if not g.smoke else null)
		var ach := ["", "", "rare", "epic", "legendary", "mythic"]
		if ach[r] != "":
			unlock_achievement(ach[r])

## Called whenever ore enters the player's hold.
func collected(i: int, n: int, pos: Vector2):
	var r: int = g.db.rarity(i)
	discover(i, pos)
	if r >= 3:
		show_banner(g.db.rarity_name(i).to_upper() + " FIND", str(n) + " " + g.db.res(i).name, g.db.rarity_color(r), r)
	mastery_xp(n * (1.0 + r))

func show_banner(text: String, sub: String, col: Color, r: int):
	banner = {"text": text, "sub": sub, "color": col, "time": 4.0, "r": r}
	g.audio.play("discover_big" if r >= 4 else "discover", g.S.player)
	if r >= 3:
		g.flash(col, 0.35)
		g.shake(4.0)

## A rare core: blueprints, research and a chance at a unique schematic.
func rare_core(w: Dictionary, r: Dictionary, vis: bool):
	g.S.blueprints = int(g.S.blueprints) + 1
	g.S.rp = float(g.S.rp) + 15.0
	g.earn(80.0)
	var luck: float = (1.0 + float(g.ship.st.get("rare", 0.0)) if int(w.planet) == int(g.S.current) else 1.0) * g.galaxy.relic_luck(int(w.planet))
	if randf() < 0.18 * luck:
		var t := 13 if randf() < 0.05 * luck else 12
		g.rocks.spawn_ore(w, r.p, t, 1, Vector2.ZERO)
	var pi := int(w.planet)
	for u in g.db.data.UNIQUE:
		if g.S.uniques.get(u.key, false) or g.db.rank(pi) < float(u.min_planet):
			continue
		if randf() < 0.12 * luck:
			g.S.uniques[u.key] = true
			show_banner("UNIQUE BLUEPRINT", u.name, Color("#ffb340"), 4)
			break
	if vis:
		g.notify("Rare core recovered: +1 blueprint, +15 RP", Color("#ffce69"))

# ---------------------------------------------------------------- mastery

func mastery() -> Dictionary:
	var key := str(int(g.S.hull_id))
	if not g.S.mastery.has(key):
		g.S.mastery[key] = {"xp": 0.0, "spec": ""}
	return g.S.mastery[key]

func thresholds() -> Array:
	var t := int(g.db.hull(int(g.S.hull_id)).tier)
	var base := [150.0, 600.0, 1800.0, 4500.0, 10000.0]
	var out: Array = []
	for b in base:
		out.append(b * (0.6 + 0.4 * t))
	return out

func mastery_level() -> int:
	var xp := float(mastery().xp)
	var lvl := 0
	for th in thresholds():
		if xp >= th:
			lvl += 1
	return lvl

func mastery_xp(n: float):
	var m := mastery()
	var before := mastery_level()
	m.xp = float(m.xp) + n
	var after := mastery_level()
	if after > before:
		g.notify(g.db.hull(int(g.S.hull_id)).name + " mastery " + str(after) + (": choose a specialisation in the Shipyard" if str(m.spec) == "" else ""), Color("#9ff7ff"))
		g.audio.play("upgrade", g.S.player)
		g.ship.compute()
		if after >= 5:
			unlock_achievement("mastery")

func choose_spec(key: String):
	var m := mastery()
	if mastery_level() >= 1:
		m.spec = key
		g.ship.compute()

# ----------------------------------------------------------- achievements

func unlock_achievement(key: String):
	if g.S.achievements.get(key, false):
		return
	g.S.achievements[key] = true
	for a in g.db.data.ACHIEVEMENTS:
		if a.key == key:
			g.notify("Achievement: " + a.name, Color("#ffb340"))
			if g.goals:
				g.goals.add_xp(60.0)
				g.goals.toast("achievement", "Achievement: " + str(a.name), str(a.desc) + " · +60 XP", Color("#ffb340"))
			g.audio.play("achievement", Vector2.ZERO)

func units_total() -> int:
	var n := 0
	for w in g.S.worlds:
		n += w.units.size()
	return n

func check_achievements():
	var n := units_total()
	if n >= 1: unlock_achievement("first_drone")
	if n >= 25: unlock_achievement("fleet25")
	if n >= 100: unlock_achievement("fleet100")
	if n >= 300: unlock_achievement("fleet300")
	if int(g.S.stats.get("rocks", 0)) >= 1: unlock_achievement("first_rock")
	if int(g.S.stats.get("sold", 0)) + int(g.S.stats.get("delivered", 0)) >= 1: unlock_achievement("first_sale")
	if int(g.S.stats.get("refined", 0)) >= 1: unlock_achievement("refine")
	if int(g.S.stats.get("manufactured", 0)) >= 1: unlock_achievement("component")
	if float(g.S.earned) >= 1e6: unlock_achievement("million")
	if float(g.S.earned) >= 1e9: unlock_achievement("billion")
	if int(g.S.stats.get("transferred", 0)) >= 1000: unlock_achievement("logistics")
	for h in g.S.hull_owned:
		if int(g.db.hull(int(h)).tier) >= 5:
			unlock_achievement("tier5")
	for w in g.S.worlds:
		if w.done:
			unlock_achievement("clear1")
	for s in g.db.systems:
		var all := true
		for k in range(int(s.first), int(s.first) + int(s.count)):
			if not g.S.worlds[k].done:
				all = false
		if all:
			unlock_achievement("clear_system")
	if g.db.system_of(int(g.S.current)) >= 1:
		unlock_achievement("system2")

# --------------------------------------------------------------- tutorial

func tutorial_text() -> String:
	var i := int(g.S.tutorial)
	if i < 0 or i >= TUTORIAL.size() or not g.settings.get("tutorial", true):
		return ""
	var t: Dictionary = TUTORIAL[i]
	if g.touch:
		return str(t.get("touch", t.text))
	# keys and buttons follow the bindings and the device in use (controls.gd)
	var c = g.get("controls")
	if c != null and c.shown_device() == "pad" and t.has("pad"):
		return c.fill(str(t.pad))
	if c != null and t.has("tpl"):
		for a in ["move_up", "move_left", "move_down", "move_right", "mine", "fire_pointer", "return", "win_upgrades", "win_fleet", "win_research", "win_industry"]:
			if c.customised(a, "kb") and str(t.tpl).contains("{" + a + "}"):
				return c.fill(str(t.tpl))
	return str(t.text)

func tutorial_step():
	var i := int(g.S.tutorial)
	if i < 0 or i >= TUTORIAL.size() - 1:
		return
	var ok := false
	match str(TUTORIAL[i].key):
		"move": ok = g.S.player.length() > 150.0
		"mine": ok = int(g.S.stats.get("rocks", 0)) >= 1 or g.ship.firing and g.ship.fire_time > 0.6
		"collect": ok = g.total(g.S.cargo) > 0 or int(g.S.stats.get("sold", 0)) + int(g.S.stats.get("delivered", 0)) > 0
		"sell": ok = int(g.S.stats.get("sold", 0)) + int(g.S.stats.get("delivered", 0)) > 0
		"upgrade":
			for k in g.S.upgrades:
				if int(g.S.upgrades[k]) > 0:
					ok = true
		"drone":
			for w in g.S.worlds:
				for u in w.units:
					if int(u.kind) == 0:
						ok = true
		"collector":
			for w in g.S.worlds:
				for u in w.units:
					if int(u.kind) == 1:
						ok = true
	if ok:
		g.S.tutorial = i + 1
		g.audio.play("tick", Vector2.ZERO)

# ------------------------------------------------------- clearance/permits

func system_open(si: int) -> bool:
	return si == 0 or g.S.permits.get(str(si), false)

## Home cluster planets open one after another as rings are cleared; every
## planet of a generated system opens with its jump permit.
func planet_open(pi: int) -> bool:
	var si: int = g.db.system_of(pi)
	if not g.db.is_home(si):
		return system_open(si)
	# the whole home cluster is open from the start (rework); S.unlocked only
	# tracks how far you have flown
	return system_open(si)

func buy_permit(si: int) -> bool:
	if si < 0 or si >= g.db.systems.size():
		return false
	return g.galaxy.buy_permit(si)

## Clearance that charts the next planet. Rings are large and take a long
## time to clear completely, so the campaign opens up well before that.
const UNLOCK_AT := 0.4

func check_planets():
	var home_n: int = g.db.home_planets
	for i in range(g.S.worlds.size()):
		var w: Dictionary = g.S.worlds[i]
		# the rework opens the whole home cluster from the start: rings are
		# generated when first visited, and clearing one no longer gates the
		# next planet (it still pays and starts royalties)
		if w.get("stub", false) or not planet_open(i):
			continue
		if w.done or w.get("no_belt", false) or not w.rocks.is_empty() or not w.ore.is_empty():
			continue
		if i == int(g.S.current) and g.total(g.S.cargo) > 0:
			continue
		var busy := false
		for u in w.units:
			if g.total(u.cargo) > 0:
				busy = true
		if busy:
			continue
		w.done = true
		var rk: float = g.db.rank(i)
		var reward := 500.0 * pow(rk + 1.0, 2)
		g.earn(reward)
		g.S.rp = float(g.S.rp) + 100.0 * (rk + 1.0)
		show_banner("BELT CLEARED: " + g.db.planets[i].name.to_upper(), "+" + g.fmt(reward) + " CR, royalties now flow", Color("#7be07b"), 3)
		g.audio.play("clear", Vector2.ZERO)
		g.save_now()

func check_contracts():
	for o in g.S.contracts.active.duplicate():
		if str(o.kind) in ["clear", "build"]:
			g.economy.try_complete(o)

func step(dt: float):
	tick += dt
	if banner.has("time"):
		banner.time = float(banner.time) - dt
		if float(banner.time) <= 0:
			banner = {}
	if tick >= 1.0:
		tick = 0.0
		check_achievements()
		tutorial_step()
		check_planets()
		check_contracts()
