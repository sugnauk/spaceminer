extends "res://src/stations/shop_items.gd"
## What you can use aboard a station of the old freight line (line_deck.gd):
## the desk of whoever runs it.

var line := "works"

## Station specials are a station's own.
func keepsake() -> String:
	return ""

func info(item: Dictionary) -> Dictionary:
	if str(item.kind) == "yard":
		var s: Dictionary = g.line.STATIONS[line]
		return {"name": str(s.runs), "desc": "Runs %s. %s, and what the line brings in." % [s.name, s.does], "price": 0.0, "lock": "", "owned": false, "model": "", "scale": 1.0, "verb": "Talk", "info_only": true, "no_brand": true}
	return super(item)
