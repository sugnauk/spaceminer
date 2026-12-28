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
## way in; on an outlaw's own ground from the middle of the camp. `lit`: how much
## brighter, where it isn't LIT. A person with `vharr` instead of a job is one of
## the Swarm (vx_vh_*: gunner, worker, tender, officer). `sells` is "fuel" or true
## (the smelter's steel). `pack`: so many of Thornmother's animals, who walk
## behind you out there and never touch you.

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
const FUEL_K := 0.8               # drive fuel at Last Marker, of what a fair station asks (fuel.gd), and it always has some
const PACK := {"near": 150.0, "far": 215.0, "pace": 118.0, "gap": 46.0, "back": 96.0}     # how close they come, when they get up, how fast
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
	"greenwing:after": {
		"things": [["vx_cl_cot", -3.9, -4.0, 0.0, 1.0, [16, 9]], ["vx_cl_cot", -1.9, -4.0, 0.0, 1.0, [16, 9]], ["vx_mb_kettle", 3.4, -3.2, 0.0, 1.0, [10, 8], WARM], ["vx_wd_log", 1.7, -2.9, 1.35, 0.8, [7, 16]], ["vx_dec_crates", 9.2, -3.6, 0.2, 0.9, [12, 8]], ["vx_hm_buoy_ok", -7.4, 1.4, 0.0, 0.8, [12, 10], WARM], ["vx_hm_buoy", -8.8, 2.0, 0.4, 0.8, [12, 10]],
			["vx_ob_barrow_0", 3.6, -1.0, 0.4, 0.8, [12, 8], null, "in"], ["vx_decor_flowers", -3.4, -1.6, 0.0, 0.9, null, null, "in"]],
		"people": [{"job": "flannel", "seed": 8230, "do": "watch", "at": Vector2(0.6, -0.8), "look": Vector2(0, 4), "name": "Hester Lune", "night": true, "say": ["Lune Harbour. It says so on the chart now. I made them print it twice.", "We found forty lamps in here. She'd polished every one of them.", "Somebody has to keep the light. We take it in turns, and nobody has missed one yet."]},
			{"job": "engineer", "seed": 8241, "do": "fix", "at": Vector2(-6.2, 1.2), "look": Vector2(-7.4, 1.4), "name": "the lamp keeper", "say": ["Same drum, same lamp. You change the glass, you tell the truth about where it is, and it's a different thing.", "Green out, white in. Eleven down, twenty-nine to go."]},
			{"job": "chef", "seed": 8252, "do": "sit", "at": Vector2(2.0, -3.1), "look": Vector2(3.4, -3.2), "name": "a settler", "say": ["We steered for this place when it was hers. Then we ran out of air to argue with, and there you were.", "Beans. It's always beans. Sit down."]},
			{"job": "overalls", "seed": 8263, "do": "haul", "at": Vector2(8.7, -2.0), "to": Vector2(6.2, 4.6), "look": Vector2(6, 6), "name": "a settler", "say": ["All of this came off ships that followed her light. If there's a name on it, it goes home."]},
			{"job": "poncho", "seed": 8274, "do": "watch", "at": Vector2(2.2, 0.8), "look": Vector2(3.4, 0), "door": true, "name": "a new arrival", "say": ["Is this really a harbour? You'd say if it wasn't?"]}],
		"kid": [8285, Vector2(-1.5, 0.4), Vector2(0.6, -0.8)], "pet": ["vx_an_cat", Vector2(1.6, 1.8), 0.8]},
	"marshal:after": {
		"things": [["vx_fo_desk", -2.4, -3.6, 0.0, 1.0, [22, 11], WARM], ["vx_fo_desk", 2.4, -3.6, 0.0, 1.0, [22, 11], WARM], ["vx_int_crates", 8.6, 4.4, 0.2, 1.0, [11, 8]], ["vx_dec_crates", -8.6, 4.4, 0.1, 0.9, [12, 8]], ["vx_decor_flowers", 0.0, -4.6, 0.0, 0.9, null],
			["vx_int_crates", -3.6, -1.0, 0.0, 1.0, [11, 8], null, "in"]],
		"people": [{"job": "officer", "seed": 8351, "do": "type", "at": Vector2(-2.4, -4.3), "look": Vector2(-2.4, 2), "name": "Inspector Bram Sole", "night": true, "say": ["Papers. Thank you. Anything to declare, apart from having made my job possible?", "She trained me. She'd say, look at the person first, and the papers second. I still do it.", "Average wait, ten minutes. Shots fired, none. I put both on the board every morning."]},
			{"job": "officer", "seed": 8362, "do": "talk", "at": Vector2(2.4, -4.3), "look": Vector2(2.4, 1), "name": "Sergeant Amory", "say": ["I carried her orders for two years. Now I carry a stamp. It's lighter.", "I told Okafor all of it. She told me to be here at eight."]},
			{"job": "pilot", "seed": 8344, "do": "watch", "at": Vector2(2.8, -2.0), "look": Vector2(2.4, -4), "name": "Dov Anselmi", "say": ["Patience, and yes, that's the tug's name. Four of her ships towed in, and I've cried over every one.", "You can see right through the freighter outside. My lad wants to keep it."]},
			{"job": "engineer", "seed": 8373, "do": "fix", "at": Vector2(-7.4, -4.0), "look": Vector2(-7.6, -6), "name": "the glazier", "say": ["Finest glass I've ever handled. I'm making windows out of it.", "Mind your feet. I've swept four times, and I still find her in the corners."]},
			{"job": "dockhand", "seed": 8384, "do": "haul", "at": Vector2(7.4, 4.5), "to": Vector2(-7.2, 4.5), "look": Vector2(-8, 1), "name": "the porter", "say": ["This one's socks. Forty crates of socks. She'd stopped it for a month."]},
			{"job": "coat", "seed": 8395, "do": "watch", "at": Vector2(-1.4, 0.8), "look": Vector2(0, -4), "door": true, "name": "somebody in the queue", "say": ["They said sorry for the wait. Customs did. I nearly fell over."]}],
		"pet": ["vx_own_shep", Vector2(-2.0, 0.6), 0.8]},
	"king:after": {"lit": 3.4,
		"things": [["vx_cl_cot", -8.0, 4.4, 0.0, 1.0, [16, 9]], ["vx_cl_cot", -6.0, 4.4, 0.0, 1.0, [16, 9]], ["vx_cl_cot", 8.0, 4.4, 0.0, 1.0, [16, 9]], ["vx_mb_kettle", 7.4, -3.0, 0.0, 1.0, [10, 8], WARM], ["vx_wd_log", 6.0, -2.7, 1.35, 0.8, [7, 16]], ["vx_md_concord_garden", -7.0, -3.4, 0.0, 0.8, [26, 14]], ["vx_decor_flowers", 1.6, -4.4, 0.0, 0.9, null], ["vx_dec_crates", 9.6, 3.0, 0.2, 0.9, [12, 8]], ["vx_os_lamp", -2.6, -1.6, 0.0, 1.0, [4, 4], WARM], ["vx_os_lamp", 2.6, -1.6, 0.0, 1.0, [4, 4], WARM], ["vx_os_lamp", -2.6, 4.2, 0.0, 1.0, [4, 4], WARM], ["vx_os_lamp", 2.6, 4.2, 0.0, 1.0, [4, 4], WARM], ["vx_os_lamp", -6.6, 1.6, 0.0, 1.0, [4, 4], WARM], ["vx_os_lamp", 6.6, 1.6, 0.0, 1.0, [4, 4], WARM],
			["vx_cl_bowl", 2.4, -0.8, 0.0, 1.0, null, null, "in"], ["vx_dec_crates", -3.8, -1.2, 0.1, 0.8, [12, 8], null, "in"]],
		"people": [{"job": "officer", "seed": 8560, "do": "watch", "at": Vector2(1.4, -0.4), "look": Vector2(0, -5), "name": "Corporal Edda Voss", "night": true, "say": ["We drew lots for who gets to sit in it. Nobody's collected yet.", "My crew are in the beds along the wall. They wake up and ask what day it is. I love telling them.", "If you ever hear that voice again, anywhere, you call me first."]},
			{"job": "medic", "seed": 8571, "do": "talk", "at": Vector2(-7.0, 3.2), "look": Vector2(-7.4, 4.6), "name": "the medic", "say": ["Knees, mostly. Weeks on a steel floor. They'll walk.", "They don't dream about him. I asked. They dream about soup."]},
			{"job": "overalls", "seed": 8582, "do": "dig", "at": Vector2(-7.0, -2.2), "look": Vector2(-7.0, -3.4), "name": "the gardener", "say": ["Tomatoes. In front of a throne. I'd like to see him stop me.", "The light's bad and the soil's from a filter. They don't seem to mind."]},
			{"job": "puffer", "seed": 8593, "do": "sit", "at": Vector2(6.2, -2.9), "look": Vector2(7.4, -3.0), "name": "a survivor", "say": ["I don't remember kneeling. I remember getting up.", "Somebody shot the fires out, and it was dark, and I could hear myself again."]},
			{"job": "hoodie", "seed": 8604, "do": "watch", "at": Vector2(8.4, -2.2), "look": Vector2(7.4, -3.0), "name": "a survivor", "say": ["She hums. Edda. All the time. We asked her not to stop."]},
			{"job": "dockhand", "seed": 8615, "do": "haul", "at": Vector2(8.6, 2.6), "to": Vector2(-3.4, 1.2), "look": Vector2(-4, 0), "name": "a survivor", "say": ["Horns go out, beds come in. That's the whole plan so far."]}],
		"kid": [8626, Vector2(-1.8, -2.6), Vector2(0, -5)], "pet": ["vx_an_cat", Vector2(2.8, 2.6), 0.8, true]},
	# the road ends at her gate, and so did they
	"vesna": {
		"things": [["vx_hm_sign_0", -3.6, 9.4, 0.0, 1.0, [5, 4]], ["vx_hm_sign_2", 3.8, 9.6, 0.5, 1.0, [5, 4]], ["vx_hm_sign_1", -2.6, 14.6, 0.2, 1.0, [5, 4]], ["vx_hm_sign_3", 3.0, 18.0, -0.3, 1.0, [5, 4]],
			["vx_cv_wreck_lead", -9.0, 11.2, 0.35, 1.0, [58, 22]], ["vx_cv_wreck_haul", 9.8, 11.4, -0.5, 1.0, [48, 26]], ["vx_dec_crates", 6.2, 13.6, 0.7, 1.0, [12, 8]], ["vx_hm_sign_1", 12.6, 14.8, 2.2, 1.0, [5, 4]],
			["vx_wd_tent", -10.6, 16.0, 0.0, 1.0, [28, 13]], ["vx_mb_kettle", -6.2, 16.6, 0.0, 1.0, [10, 8], WARM], ["vx_wd_log", -7.9, 16.9, 1.35, 0.8, [7, 16]]],
		"people": [{"job": "puffer", "seed": 8120, "do": "fix", "at": Vector2(-1.6, 15.0), "look": Vector2(-2.6, 14.6), "name": "Arlo Penhale", "night": true, "say": ["Penhale. That's my sign. That one's mine as well. She's bent them so they all agree with each other, which is clever, and I hate it.", "She's up past those posts. She goes high, and then she comes down on you. Watch for the shadow, not for her.", "She lights this place when she wants to see you. If a lamp's on, it's hers. Put it out."]},
			{"job": "dockhand", "seed": 8131, "do": "sit", "at": Vector2(-7.6, 16.7), "look": Vector2(-6.2, 16.6), "name": "a driver", "say": ["That's my crawler, on its side. I followed the sign to town. I even said thank you to it."]},
			{"job": "jacket", "seed": 8142, "do": "watch", "at": Vector2(-5.4, 13.2), "look": Vector2(-8, 11.4), "name": "a driver", "say": ["She didn't shoot at us. She waited until we got out, and took the maps.", "It's the quiet. You look up and there's nobody there, and you know she's there."]},
			{"job": "medic", "seed": 8153, "do": "talk", "at": Vector2(-8.8, 17.6), "look": Vector2(-7.6, 16.7), "name": "the medic", "say": ["Two broken wrists and one broken heart. He really liked that crawler."]}],
		"pet": ["vx_own_shep", Vector2(-4.6, 17.6), 0.8], "hide": Vector2(-12.4, 18.2)},
	"vesna:after": {
		"things": [["vx_hm_sign_ok", -4.6, 9.4, 0.0, 1.0, [16, 5], WARM], ["vx_hm_pump", 5.6, 0.6, 0.0, 1.0, [21, 11], WARM], ["vx_rn_fuel", 11.6, -3.6, 0.0, 0.7, [38, 30]], ["vx_int_fuel_cart", 9.6, 3.4, 0.2, 1.2, [18, 9]], ["vx_md_concord_stall_1", -7.6, -2.6, 0.0, 1.0, [30, 14], WARM], ["vx_wd_tent", -12.4, 2.2, 0.0, 1.0, [28, 13]],
			["vx_mb_kettle", -5.0, 2.6, 0.0, 1.0, [10, 8], WARM], ["vx_wd_log", -6.7, 2.9, 1.35, 0.8, [7, 16]], ["vx_wd_log", -3.1, 2.9, 1.75, 0.8, [7, 16]], ["vx_os_lamp", 3.4, 9.2, 0.0, 1.0, [4, 4], WARM], ["vx_os_lamp", 1.6, -3.0, 0.0, 1.0, [4, 4], WARM], ["vx_dec_crates", -10.8, -3.6, 0.3, 1.0, [12, 8]]],
		"people": [{"job": "attendant", "seed": 8164, "do": "watch", "at": Vector2(4.0, 2.0), "look": Vector2(5, 6), "name": "Tamsin Rooke", "night": true, "sells": "fuel", "say": ["You're full. That's the nicest thing I get to say all day.", "Gulf Pact fuel, at cost. Joss Merriweather's orders. She says a road needs somewhere to stop."]},
			{"job": "puffer", "seed": 8120, "do": "talk", "at": Vector2(-2.4, 7.6), "look": Vector2(-4.4, 8.8), "name": "Arlo Penhale", "say": ["Go on, read it. It says where you are, and you are there. Beautiful.", "Twenty-two signs, all put right. I kept one bent. It's on my wall."]},
			{"job": "chef", "seed": 8175, "do": "talk", "at": Vector2(-7.6, -3.9), "look": Vector2(-7.6, 0), "name": "the cook", "say": ["Soup, bread, more soup. It's minus thirty. Nobody asks for salad.", "Her old lamps light the kitchen. I like that they're good for something."]},
			{"job": "dockhand", "seed": 8131, "do": "sit", "at": Vector2(-6.4, 2.7), "look": Vector2(-5.0, 2.6), "name": "a driver", "say": ["New crawler. Same road. I check the signs twice, and then I ask Arlo."]},
			{"job": "coat", "seed": 8186, "do": "sit", "at": Vector2(-3.4, 2.7), "look": Vector2(-5.0, 2.6), "name": "a traveller", "say": ["First fuel I've seen in four jumps. I nearly kissed the pump."]},
			{"job": "engineer", "seed": 8197, "do": "haul", "at": Vector2(9.4, 1.8), "to": Vector2(7.4, 1.8), "look": Vector2(6, 1), "name": "the fuel hand", "say": ["She'd dug a hide under the ice, right there. We keep the milk in it."]}],
		"kid": [8208, Vector2(-1.0, 4.6), Vector2(-4, 2)], "pet": ["vx_own_shep", Vector2(1.0, 5.6), 0.8]},
	# the Swarm's own hunters lie at her gate, and her pack walks behind you
	"thorn": {
		"things": [["vx_vh_gunner_down", -5.8, 10.0, 0.4, 1.0, null], ["vx_vh_gunner_down", 5.6, 10.6, 2.6, 1.0, null], ["vx_vh_worker_down", -3.4, 11.8, -0.8, 1.0, null], ["vx_vh_gunner_down", 8.8, 12.2, 1.2, 1.0, null], ["vx_tt_trophy", -2.8, 9.4, 0.1, 1.0, [6, 5]], ["vx_tt_trophy", 3.0, 9.4, -0.1, 1.0, [6, 5]], ["vx_tt_briar", -8.6, 9.6, 0.0, 1.0, [20, 12]], ["vx_tt_briar", 9.0, 9.6, 0.4, 1.0, [20, 12]],
			["vx_dn_bones_1", 2.0, 12.8, 0.6, 1.0, null], ["vx_ter_tree_0_v3", -5.6, 12.9, 0.4, 1.0, [6, 5]], ["vx_ter_tree_1", 7.0, 18.4, 2.0, 1.0, [6, 5]], ["vx_ter_tree_0", 4.4, 12.2, 1.1, 1.0, [6, 5]], ["vx_ter_tree_1", -12.4, 10.2, 0.0, 1.0, [6, 5]], ["vx_ter_tree_0_v3", 12.6, 10.8, 0.7, 1.0, [6, 5]], ["vx_ter_tree_0", 11.8, 17.6, 1.6, 1.0, [6, 5]], ["vx_ter_tree_0_v2", -4.6, 19.4, 2.4, 1.0, [6, 5]], ["vx_wd_tent_v2", -11.4, 15.4, 0.0, 1.0, [28, 13]], ["vx_cl_bowl", -8.2, 16.4, 0.0, 1.0, null], ["vx_vh_pod", 7.4, 15.4, 0.0, 1.2, [9, 8], Color(1.0, 0.36, 0.28)]],
		"people": [{"job": "poncho", "seed": 8451, "do": "watch", "at": Vector2(-7.0, 15.4), "look": Vector2(0, 10), "name": "Wren Adeyi", "night": true, "say": ["Don't run. They like it when you run. Walk, and they walk. I've been doing it all day.", "She whistles and they come. She points and they jump. When she's cross the thorns come up, so don't stand near the hedge.", "Those two over there are Vharr. We've been sharing my tea. It's been a strange week."]},
			{"job": "engineer", "seed": 8462, "do": "talk", "at": Vector2(-9.2, 16.6), "look": Vector2(-8.2, 16.4), "name": "Wren's pilot", "say": ["I said, let's go home. She said, but the seeds. So here we are."]},
			{"vharr": "gunner", "do": "watch", "at": Vector2(6.0, 14.6), "look": Vector2(0, 9), "name": "Ilith's hunter", "night": true, "say": ["We were eleven. We went in to bring our own back. They did not know us.", "You do not carry the scent. To them you are only meat, or only noise. That is better than what we are.", "Whatever your war is, it is not in this wood."]},
			{"vharr": "tender", "do": "talk", "at": Vector2(8.2, 16.2), "look": Vector2(7.4, 15.4), "name": "a Vharr tender", "say": ["I have three who may live. I would like there to be no more to carry."]}],
		"pack": 6, "hide": Vector2(-12.0, 18.0)},
	"thorn:after": {
		"things": [["vx_vh_pod", -7.4, -2.6, 0.0, 1.6, [11, 9], Color(1.0, 0.36, 0.28)], ["vx_vh_pod", -5.6, -3.4, 0.6, 1.3, [9, 8], Color(1.0, 0.36, 0.28)], ["vx_vh_pod", -8.8, -3.8, 1.4, 1.2, [9, 8], Color(1.0, 0.36, 0.28)], ["vx_md_rust_garden", 7.6, -2.8, 0.0, 1.0, [30, 16]], ["vx_wd_tent_v2", 12.0, 2.4, 0.0, 1.0, [28, 13]], ["vx_mb_kettle", 4.6, 3.4, 0.0, 1.0, [10, 8], WARM], ["vx_wd_log", 2.8, 3.7, 1.35, 0.8, [7, 16]],
			["vx_dn_bones_0", -12.6, 3.0, 0.0, 1.0, null], ["vx_ter_tree_0_v3", -6.4, 2.2, 0.4, 1.0, [6, 5]], ["vx_ter_tree_1", 8.6, 6.2, 2.0, 1.0, [6, 5]], ["vx_ter_tree_0", 4.2, -4.6, 1.1, 1.0, [6, 5]], ["vx_ter_tree_1", -14.0, -4.0, 0.0, 1.0, [6, 5]], ["vx_ter_tree_0_v3", 14.6, -4.4, 0.7, 1.0, [6, 5]], ["vx_ter_tree_0", -12.4, 10.2, 1.6, 1.0, [6, 5]], ["vx_ter_tree_0_v2", 12.6, 10.8, 2.4, 1.0, [6, 5]],  ["vx_os_lamp", -3.2, 9.0, 0.0, 1.0, [4, 4], WARM], ["vx_os_lamp", -9.6, 0.4, 0.0, 1.0, [4, 4], WARM], ["vx_ob_barrow_0", 10.6, -1.0, 0.4, 0.8, [12, 8]]],
		"people": [{"vharr": "officer", "do": "watch", "at": Vector2(-1.8, 0.4), "look": Vector2(0, 8), "name": "the eldest hunter", "night": true, "say": ["You came out. She did not. We smelled it before you reached the gate.", "They have a new scent now. It is quieter. It asks, and they may say no.", "These woods are ours, and you may walk in them. I have told the pack. It agreed."]},
			{"vharr": "tender", "do": "dig", "at": Vector2(-6.6, -1.4), "look": Vector2(-7.4, -2.6), "name": "a Vharr tender", "say": ["Three lived. Two walk already. One sings, badly.", "She kept trophies. We have given each of them back to somebody."]},
			{"vharr": "worker", "do": "haul", "at": Vector2(9.0, 0.6), "to": Vector2(-4.4, -1.6), "look": Vector2(-5, -3), "name": "a Vharr worker", "say": ["Seeds. She said they are seeds. I carry them. I do not eat them now."]},
			{"job": "poncho", "seed": 8451, "do": "fix", "at": Vector2(6.8, -1.0), "look": Vector2(7.6, -2.6), "name": "Wren Adeyi", "night": true, "say": ["Forty-one kinds of seed, and nine that nobody has named. I'm letting the big one name them. It takes it very seriously.", "They still follow me about, the pack. Now they bring things. Mostly sticks."]},
			{"job": "engineer", "seed": 8462, "do": "sit", "at": Vector2(3.2, 3.5), "look": Vector2(4.6, 3.4), "name": "Wren's pilot", "say": ["I've been told we're staying a season. I've been told that by a Vharr."]},
			{"vharr": "gunner", "do": "watch", "at": Vector2(3.4, 7.8), "look": Vector2(0, 14), "name": "a Vharr hunter", "say": ["I stand here so that nobody is afraid of the gate. Is it working?"]}],
		"kid": [8473, Vector2(1.6, 5.2), Vector2(0, 2)], "pack": 4},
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
var pack: Array = []             # {p, face, walk, moving, up}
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
		_person({"vharr": str(q.vharr)} if q.has("vharr") else Folk.make(str(q.job), int(q.seed)), q)
	if row.has("kid"):
		_person(Folk.child(int(row.kid[0])), {"do": "watch", "at": row.kid[1], "look": row.kid[2], "name": "a child", "say": ["Did you do it? Really? With what?", "I'm not scared of this place. It's just a place."]})
	if row.has("pet"):
		var p: Vector2 = s.clear_spot(_at(row.pet[1], row.pet.size() > 3))
		pet = {"m": row.pet[0], "p": p, "home": p, "sc": row.pet[2], "face": 0.4, "walk": 0.0, "moving": false, "to": Vector2.INF, "wait": 5.0}
	for i in range(int(row.get("pack", 0))):
		var q: Vector2 = s.clear_spot(_at(Vector2(-6.0 + 2.6 * i, 5.0 if of.ends_with(":after") else 21.0 + (i % 2) * 1.2)))
		pack.append({"p": q, "face": -PI * 0.5, "walk": 0.0, "moving": false, "up": false})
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
				s.vox.material.set_shader_parameter(k, (c as Color) * float(row.get("lit", LIT)))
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
	_pack(dt)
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

## They keep to a ring round you: they come when you go, sit down when you stop,
## and give ground when you walk at them. In a fight, or up at her gate, they wait.
func _pack(dt: float):
	var me: Vector2 = s.player.p
	var line: float = _at(Vector2(0, 8.6)).y                # none of them goes through the gate with you
	for i in range(pack.size()):
		var a: Dictionary = pack[i]
		a.moving = false
		if state == "fight":
			continue
		var out: Vector2 = ((a.p as Vector2) - me).normalized()
		var d: float = me.distance_to(a.p)
		if d < float(PACK.back):
			walk(a, s.clear_spot(a.p + out * 40.0), float(PACK.pace) * 1.1, dt)
			continue
		if d > float(PACK.far) + i * 9.0:
			a.up = true
		elif d < float(PACK.near) + i * 14.0:
			a.up = false
		if not a.up:
			face_to(a, me, dt)
			continue
		var ang := PI * 0.5 + (i - (pack.size() - 1) * 0.5) * 0.42                      # spread out on the side you came from
		var to: Vector2 = me + Vector2.from_angle(ang) * (float(PACK.near) + i * 6.0)
		to.y = maxf(to.y, line)
		for b in pack:
			if b != a and (b.p as Vector2).distance_to(a.p) < float(PACK.gap):
				to += ((a.p as Vector2) - (b.p as Vector2)).normalized() * 40.0
		to = s.clear_spot(to)
		if walk(a, to, float(PACK.pace), dt):
			a.up = false

func _speak(a: Dictionary, now := false):
	var l: Array = a.row.say
	var nm := str(a.row.name)
	nm = nm.left(1).to_upper() + nm.substr(1)
	var face := Portrait.make({"name": nm, "model": "vx_vh_" + str(a.row.vharr), "frame": Vector2(50.0, 2.2)}) if a.row.has("vharr") else {} if not a.row.has("job") else Portrait.make({"name": nm, "out": str(a.row.job), "seed": int(a.row.seed), "cloth": int(a.who.cloth)})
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

# ------------------------------------------------------------- the fuel at Last Marker

## What filling your drive tank costs here, or 0 when it is full.
func fuel_price() -> float:
	var u = g.universe
	var need: float = u.DRIVE_TANK - u.drive()
	return 0.0 if need < 1.0 else ceilf(need * u.DRIVE_PRICE * FUEL_K * g.pay.cost_mult())

func _fill(a: Dictionary):
	var c := fuel_price()
	if c <= 0.0:
		_speak(a, true)
		return
	if float(g.S.credits) < c:
		g.notify("Filling up costs ₢%s" % g.fmt(c), Color("#ff8a4a"))
		return
	g.S.credits = float(g.S.credits) - c
	g.universe.st().drive = g.universe.DRIVE_TANK
	g.notify("Drive tank full, for ₢%s" % g.fmt(c), Color("#8fe07a"))
	g.audio.play("collect", Vector2.ZERO, -4.0)

func near() -> bool:
	for a in folk:
		if a.st != "in" and state != "fight" and s.player.p.distance_to(a.p) < TALK:
			s.near = {"kind": "folk", "who": a, "at": a.p}
			var fuel: bool = str(a.row.get("sells", "")) == "fuel"
			var c := fuel_price() if fuel else steel_price() if a.row.has("sells") else 0.0
			s.prompt = g.controls.prompt("interact") + (" Fill your drive tank for ₢%s" % g.fmt(c) if c > 0.0 and fuel else " Buy %d steel for ₢%s" % [STEEL, g.fmt(c)] if c > 0.0 else " Talk to %s" % str(a.row.name))
			return true
	return false

func use(n: Dictionary):
	if str(n.who.row.get("sells", "")) == "fuel":
		_fill(n.who)
	elif n.who.row.has("sells"):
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
		if a.who.has("vharr"):
			_swarm(v, a)
			continue
		var arms := str(a.arms)
		if arms == "" and not a.moving and str(a.get("doing", "")) != "":
			arms = Folk.doing(a.who, str(a.doing), s.t)
		v.begin_group()
		Folk.draw(v, a.who, a.p, float(a.face), s.ground_lift(a.p), a.p.y + (8.0 if a.legs == "sit" else 0.0), float(a.walk), bool(a.moving), arms, "" if a.moving else str(a.legs))
		v.end_group()
	for a in pack:
		if s.visible_at(a.p, 50.0):
			v.put("vx_tt_hound_%d" % posmod(int(float(a.walk) / 11.0), 4) if a.moving else "vx_tt_hound_sit", a.p, float(a.face), 0.9, none, s.ground_lift(a.p), a.p.y)
	if not pet.is_empty() and s.visible_at(pet.p, 50.0):
		var fr := "_w%d" % posmod(int(float(pet.walk) / 6.0), 4) if pet.moving else ("_e" if fmod(float(pet.wait), 6.0) < 2.0 else "")
		v.put(str(pet.m) + fr, pet.p, float(pet.face), float(pet.sc), none, s.ground_lift(pet.p), pet.p.y)

## One of the Swarm at home: a worker carries its load on its back.
func _swarm(v, a: Dictionary):
	var k := str(a.who.vharr)
	var m := "vx_vh_" + k
	var load_: bool = k == "worker" and str(a.arms) == "carry"
	if a.moving:
		m += ("_cw%d" if load_ else "_w%d") % posmod(int(float(a.walk) / 11.0), 4)
	elif load_:
		m += "_c"
	var bob := 0.5 * sin(s.t * 1.6 + float(a.i) * 2.0)
	v.put(m, a.p, float(a.face), 1.0, Color(0, 0, 0, 1), s.ground_lift(a.p) + maxf(0.0, bob), a.p.y)

## Shadows, out in the open (surface.gd).
func shade():
	for x in things:
		s._shadow(x[1], 20.0, 0.6)
	for a in folk:
		if a.st != "in":
			s._shadow(a.p, 11.0, 0.6)
	for a in pack:
		s._shadow(a.p, 13.0, 0.6)
	if not pet.is_empty():
		s._shadow(pet.p, 12.0, 0.6)
