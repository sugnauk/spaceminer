extends RefCounted
## How rare a thing is, for the whole game: Common, Rare, Epic or Relic (0-3).
## of() answers for any item key (loadout.gd): guns by the copy, armour by its
## set's tier (what only a boss or a giant gives is Relic), backpacks by their
## class, valuables by what they sell for. Colours and a gun's strength per
## tier are personal.gd RARITY_COL and RARITY_MULT; PRICE is what a shop asks
## for a better copy of a gun, the same steps armour costs by tier.
##
## Epic and Relic things glow in their colour wherever they lie or stand
## (light()); cards glow for every tier (card()).

const Bosses := preload("res://src/onfoot/bosses.gd")
const Boosts := preload("res://src/onfoot/boosts.gd")
const Loadout := preload("res://src/onfoot/loadout.gd")
const Personal := preload("res://src/onfoot/personal.gd")
const Suits := preload("res://src/onfoot/suits.gd")

const EPIC := 2
const PRICE := [1.0, 2.4, 5.5, 12.0]
const VALUE := [400.0, 1300.0, 5000.0]      # a valuable's worth from which it is Rare, Epic, Relic

static func of(k: String) -> int:
	k = k.trim_prefix("cargo:")
	if Loadout.LOOT.has(k):
		var v := float(Loadout.LOOT[k].value)
		return VALUE.filter(func(x): return v >= x).size()
	var p := k.split(":")
	match p[0]:
		"gun":
			if p.size() < 2:
				return 0
			return 3 if Bosses.earned_gun(p[1]) else clampi(int(p[2]) if p.size() > 2 else 0, 0, 3)
		"suit":
			if p.size() < 3 or p[2] == "":
				return 0
			if p[1] == "pack":
				return clampi(int(Suits.PACKS.get(p[2], {}).get("cls", 0)), 0, 3)
			if not Suits.is_set(p[2]):      # clothes and hats, and the old relic gear
				return 3 if Personal.HELMETS.get(p[2], {}).get("rare", false) or Personal.TORSO.get(p[2], {}).get("rare", false) else 0
			return 3 if Bosses.earned(p[2]) else clampi(int(Suits.SETS[p[2]].tier) - 1, 0, 3)
		"boost":
			return 2 if p[1] in Boosts.COOKED else 0 if p[1] in Boosts.SUPPLIES else 1
	return 0

## The tier of something for sale (shop_items.gd refs), -1 for what has none.
static func of_item(it: Dictionary) -> int:
	var k := str(it.get("key", ""))
	match str(it.get("kind", "")):
		"gun":
			return of("gun:%s:%d" % [k, int(it.get("r", 0))])
		"suitset":
			return of("suit:torso:" + k)
		"helmet", "torso", "legs", "pack":
			return of("suit:%s:%s" % [it.kind, k]) if str(it.kind) == "pack" or Suits.is_set(k) else -1
		"boost":
			return of("boost:" + k)
	return -1

static func col(r: int) -> Color:
	return Color(Personal.RARITY_COL[clampi(r, 0, 3)])

static func title(r: int) -> String:
	return str(Personal.RARITY[clampi(r, 0, 3)]).capitalize()

## The halo of a card: every tier has one, better ones wider and brighter.
static func card(sb: StyleBoxFlat, r: int, k := 1.0) -> StyleBoxFlat:
	var c := col(r)
	sb.border_color = Color(c, [0.4, 0.75, 0.9, 1.0][r])
	sb.set_border_width_all(1 if r < EPIC else 2)
	sb.bg_color = Color(0.05, 0.1, 0.15, 0.92).lerp(Color(c, 0.92), [0.02, 0.08, 0.13, 0.16][r])
	sb.shadow_color = Color(c, [0.10, 0.28, 0.42, 0.5][r] * k)
	sb.shadow_size = int([4, 8, 12, 16][r] * k)
	return sb

## The glow of an Epic or Relic thing at p, h up, in a voxel scene. t: seconds.
static func light(v, p: Vector2, h: float, r: int, t: float, k := 1.0):
	if r < EPIC:
		return
	var pulse := 0.85 + 0.15 * sin(t * 2.2 + p.x * 0.05)
	v.add_halo(p, h, (24.0 if r == EPIC else 30.0) * k, Color(col(r), (0.6 if r == EPIC else 0.75) * pulse), t)
	v.add_light(p + Vector2(0, 5), h, 34.0 if r == EPIC else 42.0, col(r), 1.5 * pulse)
