extends RefCounted
## Taking things apart at a crafting bench: spare guns, spare armour and
## fitted ship mods give part of their materials back. Reached as
## g.crafting.apart; the page is in ui/win_crafting.gd.
##
##  * Spare means not on you: guns in your pack, on the ship's weapon wall
##    or (at home) in the base armoury; armour you own but don't wear.
##    What a named boss carried and one-of-a-kind guns never go in.
##  * A gun or a piece of armour gives SHARE of its shop price in the
##    materials of its kind, counted at base value, so buying gear to take
##    it apart always loses. Gear sewn from hides gives half its hides back.
##  * A mod gives half of what went into it: every grade it was built up
##    through and its finish. One from before finishes was made in one go,
##    so only its own grade counts.

const SHARE := 0.3
const HALF := 0.5
const UNSOLD := 3000.0           # what a gun no shop sells counts as
const GUN_MATS := [["Steel", 0.3], ["Machinery", 0.35], ["Electronics", 0.35]]
const SUIT_MATS := [["Steel", 0.3], ["Titanium alloy", 0.4], ["Electronics", 0.3]]
const PACK_MATS := [["Steel", 1.0]]

const Suits := preload("res://src/onfoot/suits.gd")
const GunMods := preload("res://src/onfoot/gun_mods.gd")

var g
var cr

func _init(game, crafting):
	g = game
	cr = crafting

## What can go in at this spot: [{id, name, where, model, suit, back: {res
## index: n}, loot: {part: n}}].
func items(ctx: String) -> Array:
	var out: Array = []
	var lists := {"pack": [g.loadout.stowed(), "In your pack"], "ship": [g.gear.rack(), "On your ship's weapon wall"]}
	if ctx == "workshop":
		lists["base"] = [g.home.guns(), "In your armoury"]
	for w in lists:
		var guns: Array = lists[w][0]
		for i in range(guns.size()):
			if gun_ok(guns[i]):
				var key := str(guns[i].get("key", "pistol"))
				out.append({"id": "gun:%s:%d" % [w, i], "name": g.personal.gun_name(guns[i]), "where": str(lists[w][1]),
					"model": "vx_gun_" + key + GunMods.tag(guns[i]), "suit": {}, "back": gun_yield(guns[i]), "loot": {}})
	for pc in g.gear.stored_pieces():
		var slot := str(pc[0])
		var k := str(pc[1])
		var parts := hides(slot, k)
		if g.bosses.earned(k) or (parts.is_empty() and not Suits.is_set(k) and not Suits.is_pack(k)):
			continue                      # clothes and the plain helmets you start with stay whole
		var it := {"id": "suit:%s:%s" % [slot, k], "name": str(g.personal.info(slot, k).get("name", k)), "where": "In your wardrobe",
			"model": "", "suit": {slot: k}, "back": {}, "loot": parts}
		if it.loot.is_empty():
			it.back = yield_of(float(g.personal.catalogue(slot).get(k, {}).get("price", 0.0)) * SHARE, PACK_MATS if slot == "pack" else SUIT_MATS)
		out.append(it)
	return out

func item(id: String, ctx: String) -> Dictionary:
	for it in items(ctx):
		if str(it.id) == id:
			return it
	return {}

func gun_ok(gd: Dictionary) -> bool:
	return str(gd.get("name", "")) == "" and not g.bosses.earned_gun(str(gd.get("key", "pistol")))

func gun_yield(gd: Dictionary) -> Dictionary:
	var p := float(g.personal.WEAPONS.get(str(gd.get("key", "pistol")), {}).get("price", 0.0))
	if p <= 0.0:
		p = UNSOLD
	return yield_of(p * float(g.personal.RARITY_MULT[clampi(int(gd.get("r", 0)), 0, 3)]) * SHARE, GUN_MATS)

## A value in credits as whole units of some materials; at least one of the
## first.
func yield_of(value: float, mix: Array) -> Dictionary:
	var out := {}
	var left := value
	var dear := mix.duplicate()
	dear.sort_custom(func(a, b): return g.db.res(cr.res_index(str(a[0]))).value > g.db.res(cr.res_index(str(b[0]))).value)
	for m in mix:
		var r: int = cr.res_index(str(m[0]))
		var n := int(value * float(m[1]) / float(g.db.res(r).value))
		if n > 0:
			out[r] = n
		left -= n * float(g.db.res(r).value)
	for m in dear:                      # what rounding left over goes to the dearest that fits
		var r: int = cr.res_index(str(m[0]))
		var n := int(maxf(0.0, left) / float(g.db.res(r).value))
		if n > 0:
			out[r] = int(out.get(r, 0)) + n
			left -= n * float(g.db.res(r).value)
	if out.is_empty():
		out[cr.res_index(str(mix[0][0]))] = 1
	return out

## Half the animal parts of a piece made from hides ({} for any other).
func hides(slot: String, key: String) -> Dictionary:
	for b in cr.bps():
		if str(b.get("item", "")) == "suit:%s:%s" % [slot, key]:
			var out := {}
			for k in b.loot:
				if int(int(b.loot[k]) * HALF) > 0:
					out[str(k)] = int(int(b.loot[k]) * HALF)
			return out
	return {}

func mod_yield(hid: int, stat: String) -> Dictionary:
	var mk: int = cr.mod_mk(hid, stat)
	var fin: String = cr.mod_fin(hid, stat)
	var sum := {}
	for n in range(1 if fin != "" else mk, mk + 1):
		var m: Dictionary = cr.grade_mats(cr.bp("mod_%s_%d" % [stat, n]), cr.mat_scale(hid))
		for r in m:
			sum[r] = int(sum.get(r, 0)) + int(m[r])
	if fin != "":
		var r2: int = cr.res_index(str(cr.Refit.FINISHES[fin].res))
		sum[r2] = int(sum.get(r2, 0)) + cr.finish_n(fin, mk, hid)
	var out := {}
	for r in sum:
		if int(int(sum[r]) * HALF) > 0:
			out[r] = int(int(sum[r]) * HALF)
	return out

func pay_out(back: Dictionary):
	for r in back:
		g.S.stock[int(r)] = int(g.S.stock[int(r)]) + int(back[r])

## Take one thing apart for good. Hides go in your pack, the rest of them
## in the ship's lockers.
func take(id: String, ctx: String) -> bool:
	var it := item(id, ctx)
	if it.is_empty():
		return false
	var p := id.split(":")
	if p[0] == "gun":
		var guns: Array = {"pack": g.loadout.stowed(), "ship": g.gear.rack(), "base": g.home.guns()}[p[1]]
		g.gmods.strip(guns[int(p[2])])         # what was fitted to it stays whole
		guns.remove_at(int(p[2]))
	else:
		g.personal.ungrant(p[1], p[2])
	pay_out(it.back)
	for k in it.loot:
		var left: int = int(it.loot[k]) - g.loadout.pack_add(k, int(it.loot[k]))
		if left > 0:
			g.gear._add(g.losses.safe() if g.losses.at_base() else g.loadout.locker(), k, left)
	g.notify("Taken apart: %s. You got %s" % [str(it.name), text(it.back, it.loot)], Color("#8fe07a"))
	if g.get("audio") != null and not g.smoke:
		g.audio.play("build", Vector2.ZERO)
	return true

## "3 Steel, 1 Electronics".
func text(back: Dictionary, loot := {}) -> String:
	var parts: Array = []
	for r in back:
		parts.append("%d %s" % [int(back[r]), str(g.db.res(int(r)).name)])
	for k in loot:
		parts.append("%d %s" % [int(loot[k]), g.loadout.item_name(str(k))])
	return ", ".join(parts) if not parts.is_empty() else "nothing"
