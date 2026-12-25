extends RefCounted
## Pit fights at the Last Call (galaxy/dens.gd "liner"). Reached as g.pit. The
## Evening Set took the floor out of the liner's ballroom and put sand in it:
## one of theirs against you, on foot, in the gear you walked in with, until
## somebody can't stand up. You take the doorman's names in order (FIGHTERS)
## and the last one is their champion.
##
##  * The house pays a purse for a win. You can back yourself as well, for half
##    the purse or all of it (BACK): double or nothing.
##  * Lose and the stake is gone. That is all: their doctor sees to you and
##    your gear stays yours. Nobody dies in the pit, it upsets the guests.
##  * No medpens and no grenades. What you wear, carry and shoot is up to you.
##  * Anyone you have beaten will fight again, for less, REST seconds later.
##
## The fight itself is stations/pit_fight.gd, on the same sand you walk past.
## What they wear and shoot is all in the shops: rare gear is won elsewhere
## (bosses.gd).
##
## Save (stores "pit"): {beaten, wins, losses, won (CR), rest {i: play time}}.

const DEN := "liner"
const TIER := [1, 1, 2, 2, 3, 3, 4, 5]
const PURSE_K := 0.5             # of what a whole on-foot job of that tier pays
const AGAIN_K := 0.35            # a rematch
const REST := 900.0
const STAND := 9.0               # standing with the Evening Set for a new name
const STAND_AGAIN := 2.0
const BACK := [0.0, 0.5, 1.0]    # what you can put on yourself, in purses

## who: [name, armour set, gun, tint] for each of them; hp, dmg: times a boss of
## that tier's; rate, range, speed: their own. trick: dark (puts the lights
## out), charge, friends.
const FIGHTERS := [
	{"key": "pock", "name": "Pock Dunmore", "who": [["Pock Dunmore", "scrapmail", "pistol"]], "hp": 0.7, "dmg": 0.8, "rate": 1.3, "range": 230.0, "speed": 58.0,
		"about": "Washes glasses here. Wants to stop washing glasses.", "line": "Mind the teeth. I've only got the four."},
	{"key": "vanes", "name": "The Sisters Vane", "who": [["Tilly Vane", "wisp", "machpistol"], ["Dot Vane", "courier", "pistol"]], "hp": 0.55, "dmg": 0.6, "rate": 1.4, "range": 240.0, "speed": 84.0,
		"about": "Two of them. Nobody has ever got the house to call that unfair.", "line": "I'll take the left one, Dot."},
	{"key": "gut", "name": "Gut Larsen", "who": [["Gut Larsen", "slagplate", "shotgun"]], "hp": 1.0, "dmg": 1.0, "rate": 0.75, "range": 150.0, "speed": 52.0,
		"about": "A stoker off an ore ship, in plate he cut himself. Don't let him get close.", "line": "Come here. No? I'll come there."},
	{"key": "halma", "name": "Halma Reed", "who": [["Halma Reed", "shinobi", "smg"]], "hp": 0.85, "dmg": 0.8, "rate": 1.5, "range": 250.0, "speed": 92.0, "trick": "dark",
		"about": "Knows somebody on the light board. Everybody knows. Nobody says so.", "line": "You'll want to remember where I'm standing."},
	{"key": "tace", "name": "Corporal Tace", "who": [["Corporal Tace", "marine", "rifle"]], "hp": 1.1, "dmg": 0.95, "rate": 1.2, "range": 330.0, "speed": 66.0,
		"about": "Four years a Concord marine, two in Gravelock. Shoots the way they teach it.", "line": "Rules of engagement: none. Good."},
	{"key": "ram", "name": "The Ram", "who": [["The Ram", "ram", "shotgun"]], "hp": 1.2, "dmg": 1.0, "rate": 0.8, "range": 150.0, "speed": 62.0, "trick": "charge",
		"about": "Puts his head down and runs at people. Get a block between you, or get out of the way.", "line": "Hold still."},
	{"key": "odile", "name": "Odile Crane", "who": [["Odile Crane", "ronin", "rifle"]], "hp": 1.15, "dmg": 1.15, "rate": 1.1, "range": 320.0, "speed": 86.0,
		"about": "Fights twice a year. The good seats go in a minute.", "line": "I read about you. It was a short piece."},
	{"key": "moll", "name": "Cassius Moll", "who": [["Cassius Moll", "bulwark", "lmg"]], "hp": 1.5, "dmg": 0.8, "rate": 1.2, "range": 280.0, "speed": 44.0, "trick": "friends",
		"about": "The Landlord. Champion for six years. When it goes badly his doormen come over the rail.", "line": "Rent's due."}]

var g
var store_key := "pit"

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"beaten": 0, "wins": 0, "losses": 0, "won": 0.0, "rest": {}}

func store_migrate(_s: Dictionary, _from: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func beaten() -> int:
	return clampi(int(st().beaten), 0, FIGHTERS.size())

func champion() -> bool:
	return beaten() >= FIGHTERS.size()

## What you are called round here.
func title() -> String:
	return "Champion of the pit" if champion() else ("Nobody yet" if beaten() == 0 else "%d of %d beaten" % [beaten(), FIGHTERS.size()])

## Who you can fight now, the next name first.
func card() -> Array:
	var out: Array = range(beaten() - 1, -1, -1)
	if not champion():
		out.push_front(beaten())
	return out

func again(i: int) -> bool:
	return i < beaten()

func purse(i: int) -> float:
	return g.pay.tidy(g.ground.pay_for(int(TIER[i])) * PURSE_K * (AGAIN_K if again(i) else 1.0) * g.orgs.pay_mult(str(g.dens.DENS[DEN].org)) * g.bonds.deeds.purse_k())

func rest_left(i: int) -> float:
	return maxf(0.0, float(st().rest.get(str(i), 0.0)) - g.dens.clock())

## "" or why not.
func lock(i: int, stake := 0.0) -> String:
	if i > beaten():
		return "Beat %s first" % str(FIGHTERS[beaten()].name)
	if g.dens.hostile(DEN):
		return "They won't have you on the sand"
	if rest_left(i) > 0.0:
		return "Still being stitched up: %d min" % maxi(1, ceili(rest_left(i) / 60.0))
	if float(g.S.credits) < stake:
		return "You don't have %s CR" % g.fmt(stake)
	return ""

func stake_of(i: int, b: int) -> float:
	return g.pay.tidy(purse(i) * float(BACK[b])) if float(BACK[b]) > 0.0 else 0.0

## Through the gate. The stake is on the doorman's table before it opens.
func enter(i: int, stake := 0.0) -> bool:
	if lock(i, stake) != "" or g.exchange.busy() or g.exchange.node == null or not "opts" in g.exchange.node:
		return false
	var back: Dictionary = g.exchange.node.opts.duplicate()
	var f: Dictionary = FIGHTERS[i]
	g.S.credits = float(g.S.credits) - stake
	var m := {"type": "pit", "foe": "bandit", "tier": int(TIER[i]), "seed": 41 + i, "illegal": false, "name": "The pit", "site": "The Last Call", "wi": int(g.S.current), "reward": 0}
	g.ground.ensure_mode()
	var path := str(g.scenes.modes.pit.scene)
	ResourceLoader.load_threaded_request(path)
	var ready := func() -> bool: return ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS
	var ok: bool = g.scenes.transition("fade", "THE PIT", func():
		g.exchange.step_out()
		g.scenes._mount("pit", {"mission": m, "fighter": i, "stake": stake, "purse": purse(i), "back": back}), ready, str(f.name))
	if not ok:
		g.S.credits = float(g.S.credits) + stake
	return ok

## It is over. Pays, remembers, and says what you got: {cr, first}.
func settle(i: int, won: bool, purse_: float, stake: float) -> Dictionary:
	var s := st()
	var first := i >= beaten()
	if not won:
		s.losses = int(s.losses) + 1
		return {"cr": -stake, "first": first}
	var cr := purse_ + stake * 2.0
	s.wins = int(s.wins) + 1
	s.won = float(s.won) + purse_ + stake
	s.rest[str(i)] = g.dens.clock() + REST
	if first:
		s.beaten = i + 1
	g.S.credits = float(g.S.credits) + cr
	g.mjobs.pit_won()
	g.orgs.change(str(g.dens.DENS[DEN].org), STAND if first else STAND_AGAIN, "a win in the pit")
	return {"cr": purse_ + stake, "first": first}
