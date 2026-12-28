extends RefCounted
## The people at a named outlaw's place who aren't his (scene.home_folk): the
## traders stuck outside Malo's gate while he lives, and whoever has the place
## once its outlaw is dead (careers/strongholds.gd, planets/lair_gen.gd). Three
## or four of them work there by day, a visitor comes, an animal lies about; at
## night most have gone, in a storm or a fight they take cover (job_chores.gd
## has what they do with their hands).
##
## AT, one list a place ("malo" is before, "malo:after" after): things [model,
## where, turned, how big, half the foot it stands on, light], people {job, seed,
## do, at, look, to, name, say, night}, pet [model, where, how big]. Where is in
## tiles from the middle of the outlaw's room, or with "in" of the room by the
## way in; on Malo's ground from the middle of his camp.

const Folk := preload("res://src/onfoot/folk.gd")
const Portrait := preload("res://src/ui/portrait.gd")
const Chores := preload("res://src/planets/job_chores.gd")
const T := 24.0
const TALK := 34.0
const HEAR := 150.0
const COL := Color("#d9b48a")
const WARM := Color(1.0, 0.76, 0.44)
const LIT := 1.9                  # how much better you see in there now
const STEEL := 10                 # how much of it the smelter sells at a time
const STEEL_K := 0.7              # of what it is worth
const STEEL_T := 1200.0           # s of play until there is more
const AT := {
	"ivy:after": {
		"things": [["vx_decor_flowers", -5.4, -1.0, 0.0, 0.9, null], ["vx_decor_flowers", 5.6, -1.0, 0.0, 0.9, null], ["vx_decor_flowers", -2.9, 3.6, 0.0, 0.9, null], ["vx_keep_candles_0", 4.9, 3.6, 0.0, 1.0, null, WARM], ["vx_keep_candles_1", -7.2, 0.4, 0.0, 1.0, null, WARM],
			["vx_ob_barrow_0", 8.0, -3.6, 0.5, 0.8, [12, 8]], ["vx_keep_coffin", -4.0, -1.6, 0.0, 1.0, [16, 8], null, "in"], ["vx_ivy_lantern", -2.3, -1.4, 0.0, 1.0, null, WARM, "in"], ["vx_decor_flowers", 3.8, -1.8, 0.0, 1.0, null, null, "in"]],
		"people": [{"job": "kaftan", "seed": 3311, "do": "watch", "at": Vector2(1.5, 0.6), "look": Vector2(0, -3), "name": "Brother Anselm", "night": true, "say": ["You went in there on your own. We only had to come and tidy up.", "That big pit is where she worked. We filled it last. It took four of us a day.", "I still count them. You do, after a while."]},
			{"job": "overalls", "seed": 3320, "do": "dig", "at": Vector2(-6.8, 4.6), "look": Vector2(-7.6, 4.4), "name": "the gravedigger", "say": ["She offered me double, once. I'd have been in one of these.", "The ground's soft now. She did that much for us."]},
			{"job": "clerk", "seed": 3341, "do": "talk", "at": Vector2(-3.4, 0.6), "look": Vector2(-4.4, -1.4), "door": true, "name": "the Archivist's clerk", "say": ["Every ring and every letter she took gets a line in the archive. Then it goes home.", "Forty families so far. Nine of them wrote back."]},
			{"job": "coat", "seed": 3356, "do": "watch", "at": Vector2(5.6, 0.3), "look": Vector2(5.6, -2), "name": "a visitor", "say": ["That's my father. He'd have hated the lantern.", "I bring her what's in season. It isn't much, out here."]}],
		"kid": [3361, Vector2(6.6, 0.5), Vector2(5.6, -2)]},
	"dax:after": {
		"things": [["vx_fo_desk", 0.0, -2.4, 0.0, 1.0, [22, 11], WARM], ["vx_int_crates", 8.6, -4.0, 0.2, 1.0, [11, 8]], ["vx_cl_cot", 3.6, -1.8, 0.0, 1.0, [16, 9], null, "in"], ["vx_cl_bowl", -2.0, 0.6, 0.0, 1.0, null, null, "in"]],
		"people": [{"job": "officer", "seed": 4433, "do": "type", "at": Vector2(0.0, -3.1), "look": Vector2(0, 2), "name": "Warden Ilse Brandt", "night": true, "say": ["We had this ship on a list for a year. You had it for an evening.", "He took power from everything he touched. We run the whole post on what he left in those coils.", "The dog was here when we came. Nobody can say whose it was. Ours now."]},
			{"job": "engineer", "seed": 4440, "do": "fix", "at": Vector2(-7.2, -4.4), "look": Vector2(-7.4, -6.0), "name": "the engineer", "say": ["Twelve breakers, and he'd wired every one of them to himself.", "Don't lean on that wall. Or do, once."]},
			{"job": "pilot", "seed": 4402, "do": "talk", "at": Vector2(1.6, -1.2), "look": Vector2(0.2, -3.0), "name": "Marisol Venn", "say": ["I came for my cargo. They had it counted already. He'd left them the list.", "Honest Weight flies again on Thursday. Same route."]},
			{"job": "dockhand", "seed": 4457, "do": "haul", "at": Vector2(8.0, -2.8), "to": Vector2(5.4, 4.9), "look": Vector2(5.4, 6), "name": "the loader", "say": ["Eleven ships' worth, and every box has to go back to the right one."]}],
		"pet": ["vx_an_dog_v2", Vector2(-2.8, 1.2), 0.8, true]},
	"tinman:after": {
		"things": [["vx_rn_ingots", 5.0, 3.6, 0.0, 0.9, [26, 14], Color(1.0, 0.5, 0.2)], ["vx_rn_ingots", -6.6, 3.8, 0.0, 0.9, [26, 14]], ["vx_rm_heap", 3.6, -1.6, 0.3, 0.8, [16, 9], null, "in"], ["vx_ob_barrow_1", -3.6, 0.8, 0.4, 0.8, [12, 8], null, "in"]],
		"people": [{"job": "armourer", "seed": 5171, "do": "talk", "at": Vector2(1.4, 1.2), "look": Vector2(1.4, 5), "name": "Osk Tarn", "night": true, "sells": true, "say": ["Kell's word: anyone who helped clear this place pays less. That's you, and it's a short list.", "We found his chair. Solid steel. We sat in it, then we melted it."]},
			{"job": "engineer", "seed": 5180, "do": "fix", "at": Vector2(-3.0, -2.7), "look": Vector2(-3.0, -4.6), "name": "the smith", "say": ["Good anvil. I'll give him that.", "He never cleaned the flues. Forty years of soot, and he just stood in it."]},
			{"job": "overalls", "seed": 5188, "do": "haul", "at": Vector2(3.4, 4.6), "to": Vector2(1.6, -3.0), "look": Vector2(0, -5), "name": "the stoker", "say": ["In goes a crane, out comes a crane. Smaller.", "You keep both doors open when you feed it. We learned that from you."]},
			{"job": "flannel", "seed": 5150, "do": "watch", "at": Vector2(-2.4, 0.4), "look": Vector2(-3.6, 0.8), "door": true, "name": "Juno Pratt", "say": ["I'm here for my crane. They say it's in pile four, five and six.", "Second Wind's hauling for them now. It's steady."]}],
		"pet": ["vx_an_cat_v2", Vector2(4.4, 1.6), 0.8, true]},
	"keeper:after": {
		"things": [["vx_decor_flowers", -1.9, -4.0, 0.0, 0.9, null], ["vx_decor_flowers", 2.2, -4.0, 0.0, 0.9, null], ["vx_keep_candles_1", -2.4, 0.6, 0.0, 1.0, null, WARM], ["vx_keep_candles_0", 2.4, 0.6, 0.0, 1.0, null, WARM], ["vx_keep_candles_0", -2.4, 4.0, 0.0, 1.0, null, WARM], ["vx_keep_candles_1", 2.4, 4.0, 0.0, 1.0, null, WARM], ["vx_keep_candles_0", -3.6, -1.0, 0.0, 1.0, null, WARM, "in"], ["vx_keep_candles_1", 3.6, -1.0, 0.0, 1.0, null, WARM, "in"], ["vx_ob_barrow_0", 8.4, 3.8, 0.8, 0.8, [12, 8]]],
		"people": [{"job": "overalls", "seed": 6604, "do": "watch", "at": Vector2(1.6, -2.6), "look": Vector2(0, -5.4), "name": "Ruta Holm", "night": true, "say": ["Ring it if you like. Once, for whoever got home.", "He kept a book. Every name spelled right. I don't know what to do with that.", "Anders is over there. I told him it was you."]},
			{"job": "flannel", "seed": 6611, "do": "fix", "at": Vector2(-6.6, 3.0), "look": Vector2(-7.4, 2.4), "name": "a Wreckwright", "say": ["New plate for this one. He'd scratched it out and written it again.", "We're taking the helmets down as the families come. No hurry."]},
			{"job": "dockhand", "seed": 6623, "do": "dig", "at": Vector2(6.4, 3.8), "look": Vector2(7.2, 3.6), "name": "a Wreckwright", "say": ["Moss grows in here. Nobody planted it. We're leaving it."]},
			{"job": "poncho", "seed": 6640, "do": "watch", "at": Vector2(-1.6, 0.8), "look": Vector2(0, -3), "door": true, "name": "a widow", "say": ["They gave me a lamp at the door and told me which row.", "It's a good place for him. He liked a big ship."]}],
		"pet": ["vx_an_cat", Vector2(3.0, -2.2), 0.8]},
	"vale:after": {
		"things": [["vx_sto_desk", -4.6, 0.6, 0.0, 1.0, [20, 11], WARM], ["vx_dec_crates", -6.9, -3.2, 0.1, 0.8, [12, 8]], ["vx_dec_crates", 6.0, -3.6, 1.2, 0.8, [12, 8]], ["vx_decor_flowers", 1.0, -2.6, 0.0, 0.8, null]],
		"people": [{"job": "clerk", "seed": 7741, "do": "type", "at": Vector2(-4.6, -0.2), "look": Vector2(-4.6, 4), "name": "Dilys Marr, clerk", "night": true, "say": ["Name? ... That's a thin one. You must be new. Here, take it, it's yours.", "He never threw a page away. That's what will finish the rest of them.", "I typed half of these. I start every day by saying so."]},
			{"job": "blazer", "seed": 7750, "do": "talk", "at": Vector2(3.4, -0.6), "look": Vector2(4.8, -0.4), "name": "Judge Ferro", "say": ["I'm giving the house back. I should like that written down.", "It was only ever one small favour. Then there was a drawer with my name on it."]},
			{"job": "coat", "seed": 7758, "do": "talk", "at": Vector2(4.8, -0.4), "look": Vector2(3.4, -0.6), "name": "a reporter", "say": ["Say his name for the record. Go on. Everybody does it a bit too loud.", "Front page every day for a month, and I'm on the letter C."]},
			{"job": "flannel", "seed": 7733, "do": "watch", "at": Vector2(-4.2, 3.2), "look": Vector2(-4.6, 0), "name": "Tomas Reel", "say": ["Three years without a licence, because I wouldn't carry a parcel.", "I'm going to frame it. The page, not the licence."]},
			{"job": "hoodie", "seed": 7764, "do": "watch", "at": Vector2(-3.0, 4.2), "look": Vector2(-4.2, 3.2), "name": "somebody in the queue", "say": ["I don't even know if I'm in there. I'm a bit worried that I'm not."]},
			{"job": "puffer", "seed": 7770, "do": "watch", "at": Vector2(-1.4, 0.6), "look": Vector2(0, -4), "door": true, "name": "somebody in the queue", "say": ["They let you read it standing up or sitting down. Sit down, is my advice."]}],
		"pet": ["vx_an_cat_v2", Vector2(-6.4, 1.6), 0.8, true]},
	# the carts wait between the ships and his gate, under both his flags
	"malo": {
		"things": [["vx_mu_flag_concord", -3.4, 9.6, 0.0, 1.3, [5, 4]], ["vx_mu_flag_rust", 3.4, 9.6, 0.0, 1.3, [5, 4]], ["vx_ter_scrapwall", -5.6, 9.9, 0.0, 1.0, [17, 6]], ["vx_ter_scrapwall", 5.6, 9.9, 0.0, 1.0, [17, 6]],
			["vx_mb_cart_full", -7.2, 13.2, 0.1, 1.0, [28, 13]], ["vx_mb_cart_full", -7.8, 16.2, -0.1, 1.0, [28, 13]], ["vx_mb_cart_full", 7.4, 13.6, PI - 0.1, 1.0, [28, 13]], ["vx_mb_cart", 8.2, 16.8, PI, 1.0, [28, 13]],
			["vx_mb_kettle", 4.0, 15.4, 0.0, 1.0, [10, 8], WARM], ["vx_wd_log", 2.2, 15.7, 1.35, 0.8, [7, 16]], ["vx_dec_crates", -4.2, 17.4, 0.3, 1.0, [12, 8]], ["vx_wd_tent", 11.6, 13.4, 0.0, 1.0, [28, 13]]],
		"people": [{"job": "poncho", "seed": 7340, "do": "watch", "at": Vector2(-2.6, 12.2), "look": Vector2(0, 6), "name": "Odile Farrant", "night": true, "say": ["Farrant. Those are my carts, both sides of the road, because he wants them sorted by flag.", "Red coat, that's the Clan toll. Turn round, blue coat, that's the Concord toll. Same hat.",
				"His saw comes back to him. If you've dodged it once, don't stand there looking pleased.", "We'd make a fine market here, if somebody took the gate away."], "after": []},
			{"job": "flannel", "seed": 7351, "do": "fix", "at": Vector2(-5.4, 14.8), "look": Vector2(-6.6, 14.0), "name": "a Clan trader", "say": ["Broke an axle turning round. He charged me for the turning."]},
			{"job": "jacket", "seed": 7362, "do": "talk", "at": Vector2(5.2, 16.6), "look": Vector2(6.4, 16.9), "name": "a Concord trader", "say": ["That one's Rustbanner. We've been sharing a stove for a week. He cheats at cards."]},
			{"job": "overalls", "seed": 7370, "do": "talk", "at": Vector2(6.4, 16.9), "look": Vector2(5.2, 16.6), "name": "a Clan trader", "say": ["She's Concord. Good boots, terrible coffee."]},
			{"job": "dockhand", "seed": 7381, "do": "sit", "at": Vector2(2.4, 15.5), "look": Vector2(4.0, 15.4), "name": "a carter", "say": ["I've paid twice and I'm still on the wrong side of him."]}],
		"pet": ["vx_an_woolback", Vector2(-10.4, 14.6), 0.9], "hide": Vector2(-10.0, 17.6)},
	"malo:after": {
		"things": [["vx_md_rust_stall_0", -8.6, -3.4, 0.0, 1.0, [30, 14], WARM], ["vx_md_concord_stall_0", -3.0, -4.0, 0.0, 1.0, [30, 14], WARM], ["vx_md_rust_stall_1", 4.4, -3.6, 0.0, 1.0, [30, 14], WARM], ["vx_md_concord_stall_2", 10.4, -3.2, 0.0, 1.0, [30, 14], WARM], ["vx_md_rust_stall_2", -11.6, 3.6, 0.0, 1.0, [30, 14], WARM],
			["vx_mb_cart_full", 9.4, 3.6, PI, 1.0, [28, 13]], ["vx_mb_cart", -5.4, 5.4, 0.2, 1.0, [28, 13]], ["vx_mb_kettle", 2.2, 2.6, 0.0, 1.0, [10, 8], WARM], ["vx_wd_log", 0.4, 2.9, 1.35, 0.8, [7, 16]], ["vx_wd_log", 4.2, 2.9, 1.75, 0.8, [7, 16]],
			["vx_mu_flag_concord", -1.9, 9.4, 0.0, 1.3, [5, 4]], ["vx_mu_flag_rust", 1.9, 9.4, 0.0, 1.3, [5, 4]], ["vx_dec_crates", 13.4, 0.4, 0.3, 1.0, [12, 8]]],
		"people": [{"job": "poncho", "seed": 7340, "do": "watch", "at": Vector2(0.4, -0.6), "look": Vector2(0, 8), "name": "Odile Farrant", "night": true, "say": ["No toll. No coats. Just tables. It turns out that was all anyone wanted.", "We kept both his flags. They look better as a gate.", "There's a sergeant and a Clan smith who've traded hats. I'm not asking."]},
			{"job": "vendor", "seed": 7351, "do": "talk", "at": Vector2(-8.6, -4.7), "look": Vector2(-8.6, 0), "name": "a Clan trader", "say": ["Boots, belts, blades. The blades are for bread.", "Concord money's good here. Don't tell my mother."]},
			{"job": "vendor", "seed": 7362, "do": "talk", "at": Vector2(-3.0, -5.3), "look": Vector2(-3.0, 0), "name": "a Concord trader", "say": ["Coffee, tins, real sugar. The Clans buy it by the sack."]},
			{"job": "vendor", "seed": 7370, "do": "talk", "at": Vector2(4.4, -4.9), "look": Vector2(4.4, 0), "name": "a Clan trader", "say": ["That's one of his saws, that is. It doesn't come back any more. Pity."]},
			{"job": "chef", "seed": 7381, "do": "talk", "at": Vector2(10.4, -4.5), "look": Vector2(10.4, 0), "name": "the cook", "say": ["Both sides' recipe. They each think it's the other's."]},
			{"job": "dockhand", "seed": 7390, "do": "haul", "at": Vector2(7.2, 2.2), "to": Vector2(5.8, -1.8), "look": Vector2(5, -3), "name": "a carter", "say": ["Same road, half the price. Funny how that works."]},
			{"job": "officer", "seed": 7399, "do": "sit", "at": Vector2(0.6, 2.7), "look": Vector2(2.2, 2.6), "name": "a Concord sergeant", "say": ["I'm off duty. So is he. We checked."]},
			{"job": "flannel", "seed": 7408, "do": "sit", "at": Vector2(4.0, 2.7), "look": Vector2(2.2, 2.6), "name": "a Clan smith", "say": ["He shot at me at Ember, he says. I say he missed. That's how we got talking."]}],
		"kid": [7415, Vector2(-1.8, 1.4), Vector2(-3, -2)], "pet": ["vx_an_woolback", Vector2(13.2, 4.8), 0.9]},
}

var s
var g
var of := ""
var row: Dictionary
var rng := RandomNumberGenerator.new()
var chores: Chores
var folk: Array = []             # {who, p, home, face, walk, moving, goal, arms, doing, legs, chore, i, n, st, row}
var things: Array = []           # [model, p, turned, size, light]
var pet := {}
var state := ""                  # day | night | storm | fight
var hail := false
var lit := false

func _init(scene, key: String):
	s = scene
	g = s.g
	of = key if AT.has(key) else key + ":after"
	row = AT[of]
	rng.seed = hash(of)
	for x in row.things:
		var p := _at(Vector2(x[1], x[2]), x.size() > 7)
		if x[5] != null:
			var half := Vector2(x[5][0], x[5][1])
			s.solids.append(Rect2(p - half, half * 2.0))
		var lit: Variant = x[6] if x.size() > 6 else null
		things.append([x[0], p, float(x[3]), float(x[4]), lit])
		if lit != null and s.get("lamps") is Array:
			s.lamps.append(p + Vector2(0, 10))
	if not s.has_method("duel_ground"):                # they have hung lamps up in there
		for q in [Vector2(-8, -3), Vector2(0, -3), Vector2(8, -3), Vector2(-4.5, 1), Vector2(4.5, 1), Vector2(-8, 4.5), Vector2(0, 4), Vector2(8, 4.5)]:
			s.lamps.append(_at(q))
	chores = Chores.new(self)
	for q in row.people:
		_person(Folk.make(str(q.job), int(q.seed)), q)
	if row.has("kid"):
		_person(Folk.child(int(row.kid[0])), {"do": "watch", "at": row.kid[1], "look": row.kid[2], "name": "a child", "say": ["Did you do it? Really? With what?", "I'm not scared of this place. It's just a place."]})
	if row.has("pet"):
		var p: Vector2 = s.clear_spot(_at(row.pet[1], row.pet.size() > 3))
		pet = {"m": row.pet[0], "p": p, "home": p, "sc": row.pet[2], "face": 0.4, "walk": 0.0, "moving": false, "to": Vector2.INF, "wait": 5.0}
	_change(_wants())
	for a in folk:                                     # they have been at it for a while
		if a.st == "":
			a.p = a.chore.at

func _person(who: Dictionary, q: Dictionary):
	var p: Vector2 = s.clear_spot(_at(q.at, q.get("door", false)))
	folk.append({"who": who, "p": p, "home": p, "face": PI * 0.5, "walk": 0.0, "moving": false, "goal": Vector2.INF, "arms": "", "legs": "", "n": folk.size() % 2, "i": folk.size(), "st": "", "row": q})

## Tiles from the middle of the room (of the one by the way in) to the scene's own units.
func _at(q: Vector2, door := false) -> Vector2:
	if s.has_method("duel_ground"):
		return (Vector2(s.map.camp.position) + Vector2(s.map.camp.size) * 0.5 + q) * T
	return s.room_centre(s.start_room if door else s.goal_room) + q * T

func _wants() -> String:
	if s.duel.shut_in():
		return "fight"
	if s.get("wx") is Dictionary and float(s.wx.get("strength", 0.0)) > 0.45:
		return "storm"
	var h: float = g.routines.hour()
	return "night" if h < 6.0 or h > 21.5 else "day"

func _change(x: String):
	if x == state:
		return
	state = x
	for a in folk:
		var q: Dictionary = a.row
		chores.drop(a)
		a.legs = ""
		a.st = ""
		var at: Vector2 = a.home
		var look := _at(q.get("look", Vector2.ZERO), q.get("door", false))
		if x in ["fight", "storm"] and row.has("hide"):        # behind the last cart, heads down
			chores.give(a, "watch", _at(row.hide + Vector2(int(a.i) * 0.9, 0)), _at(Vector2(0, 6)))
		elif x == "night" and not q.get("night", false) or x == "storm":
			a.st = "in"
		elif str(q.do) == "haul":
			chores.give(a, "haul", at, look, _at(q.to, q.get("door", false)))
		else:
			chores.give(a, "watch" if str(q.do) == "type" else str(q.do), at, look)

## (job_chores.gd asks for these two)
func walk(a: Dictionary, to: Vector2, pace: float, dt: float, _quiet := false) -> bool:
	var d: Vector2 = to - a.p
	var l := pace * dt
	if d.length() <= maxf(l, 2.0):
		a.moving = false
		return true
	a.p += d.normalized() * l
	a.walk = float(a.walk) + l
	a.moving = true
	a.face = rotate_toward(float(a.face), d.angle(), dt * 9.0)
	return false

func face_to(a: Dictionary, p: Vector2, dt: float):
	a.face = rotate_toward(float(a.face), (p - (a.p as Vector2)).angle(), dt * 6.0)

func step(dt: float):
	if dt <= 0.0:
		return
	if not lit and not s.has_method("duel_ground"):
		lit = true
		for k in ["amb_col", "fill_col"]:
			var c: Variant = s.vox.material.get_shader_parameter(k)
			if c is Color:
				s.vox.material.set_shader_parameter(k, (c as Color) * LIT)
	_change(_wants())
	var me: Vector2 = s.player.p
	for a in folk:
		a.moving = false
		if a.st == "in":
			continue
		var do := str(a.row.do)
		if state == "day" and me.distance_to(a.p) < 56.0 and do in ["watch", "talk"]:
			face_to(a, me, dt)
			a.arms = ""
			a.doing = "talk"
		elif str(a.chore.k) == "sit":
			face_to(a, a.chore.look, dt)
			a.legs = "sit"
			a.doing = "drink"
		else:
			chores.step(a, dt)
			if do == "type" and str(a.chore.k) == "watch":
				a.doing = ""
				a.arms = "type%d" % (int(s.t * 3.0) % 2)
	_pet(dt)
	if not hail and s.get("pfly") == null and state in ["day", "night"] and folk[0].st == "" and me.distance_to(folk[0].p) < HEAR:
		hail = true
		_speak(folk[0])

func _pet(dt: float):
	if pet.is_empty():
		return
	pet.moving = false
	pet.wait = float(pet.wait) - dt
	if float(pet.wait) > 0.0:
		return
	if pet.to == Vector2.INF:
		pet.to = s.clear_spot(pet.home + Vector2(rng.randf_range(-60, 60), rng.randf_range(-34, 34)))
	if walk(pet, pet.to, 34.0, dt):
		pet.to = Vector2.INF
		pet.wait = rng.randf_range(5.0, 13.0)

func _speak(a: Dictionary, now := false):
	var l: Array = a.row.say
	var nm := str(a.row.name)
	nm = nm.left(1).to_upper() + nm.substr(1)
	var face := {} if not a.row.has("job") else Portrait.make({"name": nm, "out": str(a.row.job), "seed": int(a.row.seed), "cloth": int(a.who.cloth)})
	g.comms.say(nm, str(g.haunts.HOMES[of.get_slice(":", 0)].name), str(l[int(a.n) % l.size()]), COL, false, now, "", face)
	a.n = int(a.n) + 1

# ----------------------------------------------------------------- the smelter's shop

## What a load of steel costs here, or 0 while there is none.
func steel_price() -> float:
	var box: Dictionary = g.haunts.st().inside.get("tinman", {})
	if float(g.S.play_time) < float(box.get("steel", 0.0)):
		return 0.0
	return g.pay.tidy(float(g.db.res(_steel()).value) * STEEL * STEEL_K)

func _steel() -> int:
	for i in range(g.db.res_count):
		if str(g.db.res(i).name) == "Steel":
			return i
	return 0

func _buy(a: Dictionary):
	var c := steel_price()
	if c <= 0.0:
		_speak(a, true)
		return
	if float(g.S.credits) < c:
		g.notify("%d steel costs ₢%s" % [STEEL, g.fmt(c)], Color("#ff8a4a"))
		return
	g.S.credits = float(g.S.credits) - c
	g.S.stock[_steel()] = int(g.S.stock[_steel()]) + STEEL
	if not g.haunts.st().inside.has("tinman"):
		g.haunts.st().inside["tinman"] = {"crates": {}}
	g.haunts.st().inside["tinman"].steel = float(g.S.play_time) + STEEL_T
	g.notify("%d steel bought for ₢%s. It is in your stores" % [STEEL, g.fmt(c)], Color("#8fe07a"))
	g.audio.play("collect", Vector2.ZERO, -4.0)

func near() -> bool:
	for a in folk:
		if a.st != "in" and state != "fight" and s.player.p.distance_to(a.p) < TALK:
			s.near = {"kind": "folk", "who": a, "at": a.p}
			var c := steel_price() if a.row.get("sells", false) else 0.0
			s.prompt = g.controls.prompt("interact") + (" Buy %d steel for ₢%s" % [STEEL, g.fmt(c)] if c > 0.0 else " Talk to %s" % str(a.row.name))
			return true
	return false

func use(n: Dictionary):
	if n.who.row.get("sells", false):
		_buy(n.who)
	else:
		_speak(n.who, true)

# ----------------------------------------------------------------- drawing

func draw(v):
	var none := Color(0, 0, 0, 1)
	for x in things:
		var p: Vector2 = x[1]
		if not s.visible_at(p, 80.0):
			continue
		var gz: float = s.ground_lift(p)
		v.put(x[0], p, x[2], x[3], none, gz, p.y)
		if x[4] != null:
			v.add_light(p + Vector2(0, 14), gz + 14.0, 110.0, x[4], 0.85 + 0.1 * sin(s.t * 8.0 + p.x))
	for a in folk:
		if a.st == "in" or not s.visible_at(a.p, 60.0):
			continue
		var arms := str(a.arms)
		if arms == "" and not a.moving and str(a.get("doing", "")) != "":
			arms = Folk.doing(a.who, str(a.doing), s.t)
		v.begin_group()
		Folk.draw(v, a.who, a.p, float(a.face), s.ground_lift(a.p), a.p.y + (8.0 if a.legs == "sit" else 0.0), float(a.walk), bool(a.moving), arms, "" if a.moving else str(a.legs))
		v.end_group()
	if not pet.is_empty() and s.visible_at(pet.p, 50.0):
		var fr := "_w%d" % posmod(int(float(pet.walk) / 6.0), 4) if pet.moving else ("_e" if fmod(float(pet.wait), 6.0) < 2.0 else "")
		v.put(str(pet.m) + fr, pet.p, float(pet.face), float(pet.sc), none, s.ground_lift(pet.p), pet.p.y)

## Shadows, out in the open (surface.gd).
func shade():
	for x in things:
		s._shadow(x[1], 20.0, 0.6)
	for a in folk:
		if a.st != "in":
			s._shadow(a.p, 11.0, 0.6)
	if not pet.is_empty():
		s._shadow(pet.p, 12.0, 0.6)
