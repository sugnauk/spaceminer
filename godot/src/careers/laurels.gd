extends RefCounted
## Ships you earn (hulls with `earned` in content.json): no yard sells or
## rents them. Law work earns the police Outrider, work outside the law the
## pirates' Gaff. Counts come from the careers' own records (merc.gd,
## outlaws.gd, smuggling.gd), so work done in an older save counts too.
## The peaceful aliens' ships (`kith`) are a gift to their Kin (factions/kith.gd)
## and count no jobs. A hull with `earned` and no row in AWARDS is only locked,
## with its text as the reason.
## State: S.laurels (store): given, hull keys handed over (once each).

const NEED := 10               # finished jobs; the texts in tools/content.py say so too
const CHECK := 2.0             # seconds between looks
## Hull key -> who hands it over and where its jobs are counted.
const AWARDS := {
	"outrider": {"from": "System Security signs an Outrider over to you", "col": "#4f8fe0",
		"work": [["merc", "bounties"], ["merc", "escorts"], ["outlaws", "caught"], ["outlaws", "killed"]]},
	"gaff": {"from": "The pirate crews give you a Gaff of your own", "col": "#d8842c",
		"work": [["merc", "runners"], ["merc", "heists"], ["merc", "prizes"], ["smuggling", "runs"]]},
	"cantor": {"from": "The Oruun give their Kin a Cantor", "col": "#c79bff", "kith": "oruun"},
	"chorale": {"from": "The Oruun give their Kin a Chorale", "col": "#c79bff", "kith": "oruun"},
	"samara": {"from": "The Thessil give their Kin a Samara", "col": "#8fcd6e", "kith": "thessil"},
	"arbour": {"from": "The Thessil give their Kin an Arbour", "col": "#8fcd6e", "kith": "thessil"},
}

var g
var store_key := "laurels"
var wait := 0.0

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"given": []}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func earned_only(i: int) -> bool:
	return g.db.hull(i).has("earned")

func done(key: String) -> int:
	var n := 0
	for w in AWARDS.get(key, {}).get("work", []):
		n += int(g.get(w[0]).st().get(w[1], 0))
	return n

## Whether the time has come to hand it over.
func due(key: String) -> bool:
	if AWARDS[key].has("kith"):
		return g.kith.trust(str(AWARDS[key].kith)) >= 4
	return done(key) >= NEED

## Whether jobs are counted for it.
func counts(key: String) -> bool:
	return AWARDS.get(key, {}).has("work")

## "3 / 10" for a price tag.
func tag(i: int) -> String:
	if not counts(str(g.db.hull(i).key)):
		return "EARN IT"
	return "EARN IT  %d / %d" % [mini(done(str(g.db.hull(i).key)), NEED), NEED]

## Why hull i can't be bought ("" = it can).
func lock(i: int) -> String:
	if not earned_only(i):
		return ""
	var h: Dictionary = g.db.hull(i)
	if not counts(str(h.key)):
		return "%s to earn it" % str(h.earned)
	return "%s to earn it (%d of %d)" % [str(h.earned), mini(done(str(h.key)), NEED), NEED]

func step(dt: float):
	wait -= dt
	if wait > 0.0:
		return
	wait = CHECK
	for key in AWARDS:
		if not st().given.has(key) and due(key):
			give(key)

func give(key: String):
	st().given.append(key)
	var i: int = g.purchases._hull_id(key)
	if g.S.hull_owned.has(i):
		return
	g.S.hull_owned.append(i)
	var a: Dictionary = AWARDS[key]
	g.logbook.came(i, "Earned, not bought. %s." % a.from)
	g.notify("%s: it's yours, insured and waiting with your other ships" % a.from, Color(a.col))
	if not g.smoke:
		g.progress.show_banner(str(g.db.hull(i).name).to_upper(), a.from, Color(a.col), 5)
