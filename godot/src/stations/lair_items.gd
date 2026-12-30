extends "res://src/stations/shop_items.gd"
## What is sold aboard a criminal base (lair_deck.gd): the black market always
## has its fence, and the stim shop sells only what the house cooks
## (boosts.gd COOKED), which no other shop has. At Splitrock ship parts have no
## papers and cost less (dens.gd shop_cut).

var lair := "kitchens"

func house() -> String:
	return "umbra" if lair == "liner" else super()

## Station specials are a station's own.
func keepsake() -> String:
	return ""

func stock(zone: String) -> Array:
	match zone:
		"armour" when lair == "liner":
			var sets: Array = Suits.sets_in("stealth").filter(func(k): return Bosses.sold(k))
			var day := int(g.dens.clock() / 1800.0)
			return [{"kind": "suitshop", "key": "all"}] + range(5).map(func(i): return {"kind": "suitset", "key": str(sets[(day + i * 3) % sets.size()])})
		"food2" when lair == "kitchens":
			return g.boosts.COOKED.map(func(k): return {"kind": "boost", "key": k})
		"hidden":
			return [{"kind": "fence", "key": ""}]
	return super(zone)

func info(item: Dictionary) -> Dictionary:
	if str(item.kind) == "boss":
		var b := str(g.dens.DENS[lair].boss)
		var d := {"name": g.people.name_of(b), "desc": "", "price": 0.0, "lock": "", "owned": false, "model": "", "scale": 1.0, "verb": "Sit down", "info_only": true, "no_brand": true}
		d.desc = "%s. %s, and where you stand with the %s." % [g.people.title_of(b), {"kitchens": "Work, the vats, a buyer for a whole load", "split": "Work, the ships you bring, a buyer for a whole load", "liner": "Break-ins, the crew to do them with, a buyer for a whole load"}[lair], g.orgs.name_of(str(g.dens.DENS[lair].org))]
		return d
	if str(item.kind) == "store":
		var place := "den:" + lair
		return {"name": "Your store", "desc": "The %s keep it for you, and nobody asks what it is. %d units in it, room for %d. Bigger as they come to rate you." % [g.orgs.name_of(str(g.dens.DENS[lair].org)), g.cbay.units_at(place), g.cbay.cells(place) * g.cbay.unit()],
			"price": 0.0, "lock": "", "owned": false, "model": "", "scale": 1.0, "verb": "Open", "info_only": true, "no_brand": true}
	if str(item.kind) == "pit":
		return {"name": "The pit", "desc": "One of theirs against you, for money, until somebody can't stand up.", "price": 0.0, "lock": "", "owned": false, "model": "", "scale": 1.0, "verb": "Talk to the doorman", "info_only": true, "no_brand": true}
	var out: Dictionary = super(item)
	if str(item.kind) == "fence":
		out.desc = str(out.desc) + " Its own goods fetch %d%% more here." % roundi((g.dens.OWN_K - 1.0) * 100.0)
	return out
