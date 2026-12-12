extends RefCounted
## Domain stores: each system added by the rework owns one top-level section
## of the save (S.law, S.universe, S.careers, ...). A store creates its own
## section, fills in anything missing and converts older saves, so no other
## code has to know its layout.
##
## A store is any object with:
##   var store_key: String              # its section in S
##   func store_default() -> Dictionary # a fresh section
##   func store_migrate(s: Dictionary, from_version: int) -> void   (optional)
## Stores register in order; migration runs them in that order.

var g
var list: Array = []

func _init(game):
	g = game

func register(store):
	list.append(store)

## The store's section, created on first use (older saves load unchanged).
func section(store) -> Dictionary:
	var k: String = store.store_key
	if not g.S.has(k) or not g.S[k] is Dictionary:
		g.S[k] = store.store_default()
	return g.S[k]

## Fill every store's defaults into a save and convert it from an older
## version. Missing keys inside a section are filled from the default, so a
## store can grow new fields without a version bump.
func migrate(s: Dictionary, from_version: int):
	for st in list:
		var k: String = st.store_key
		var d: Dictionary = st.store_default()
		if not s.has(k) or not s[k] is Dictionary:
			s[k] = d
		else:
			for f in d:
				if not s[k].has(f):
					s[k][f] = d[f]
		if st.has_method("store_migrate"):
			st.store_migrate(s, from_version)

## Fresh sections for a new game.
func fill_new(s: Dictionary):
	for st in list:
		s[st.store_key] = st.store_default()
