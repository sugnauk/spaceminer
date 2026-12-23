extends "res://src/stations/shop_items.gd"
## What is sold aboard a criminal base (lair_deck.gd): the black market always
## has its fence, and the stim shop sells only what the house cooks
## (boosts.gd COOKED), which no other shop has.

var lair := "kitchens"

func stock(zone: String) -> Array:
	match zone:
		"food2":
			return g.boosts.COOKED.map(func(k): return {"kind": "boost", "key": k})
		"hidden":
			return [{"kind": "fence", "key": ""}]
	return super(zone)

func info(item: Dictionary) -> Dictionary:
	if str(item.kind) == "slake":
		var d := {"name": g.people.name_of("slake"), "desc": "", "price": 0.0, "lock": "", "owned": false, "model": "", "scale": 1.0, "verb": "Sit down", "info_only": true, "no_brand": true}
		d.desc = "%s. Work, the vats, and where you stand with the Cinder Hand." % g.people.title_of("slake")
		return d
	var out: Dictionary = super(item)
	if str(item.kind) == "fence":
		out.desc = str(out.desc) + " Its own goods fetch %d%% more here." % roundi((g.dens.OWN_K - 1.0) * 100.0)
	return out
