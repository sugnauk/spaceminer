extends "res://src/stations/shop_items.gd"
## What is sold aboard a criminal base (lair_deck.gd): the black market always
## has its fence, and the stim shop sells only what the house cooks
## (boosts.gd COOKED), which no other shop has. At Splitrock ship parts have no
## papers and cost less (dens.gd shop_cut).

var lair := "kitchens"

func stock(zone: String) -> Array:
	match zone:
		"food2" when lair == "kitchens":
			return g.boosts.COOKED.map(func(k): return {"kind": "boost", "key": k})
		"hidden":
			return [{"kind": "fence", "key": ""}]
	return super(zone)

func info(item: Dictionary) -> Dictionary:
	if str(item.kind) == "boss":
		var b := str(g.dens.DENS[lair].boss)
		var d := {"name": g.people.name_of(b), "desc": "", "price": 0.0, "lock": "", "owned": false, "model": "", "scale": 1.0, "verb": "Sit down", "info_only": true, "no_brand": true}
		d.desc = "%s. %s, and where you stand with the %s." % [g.people.title_of(b), {"kitchens": "Work, the vats", "split": "Work, the ships you bring"}[lair], g.orgs.name_of(str(g.dens.DENS[lair].org))]
		return d
	var out: Dictionary = super(item)
	if str(item.kind) == "fence":
		out.desc = str(out.desc) + " Its own goods fetch %d%% more here." % roundi((g.dens.OWN_K - 1.0) * 100.0)
	return out
