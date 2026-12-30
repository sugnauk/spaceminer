extends RefCounted
## The galaxy remembers what you did. Reached as g.legacy; store S.legacy.
##
##  * Wreck fields. A fight that costs FIGHT_N ships within FIGHT_R leaves its
##    wreckage where it happened, and a fleet battle you fought in leaves a big
##    field at its line (a dead titan too, if one fell). Only a seed's worth is
##    saved per field ({id, wi, p, t, k, name, n, a, b, cut}): the broken hulls,
##    plates and pieces to salvage are built from it when you are there. A
##    small fight's wrecks are cleared away after FADE s of play, a battle's
##    stay. More fighting in the same place adds to the field. At most
##    MAX_WI at a planet and MAX in all: small old ones go first.
##    Their pieces are ordinary debris for orbit_junk.gd ("junk:w<id>:<piece>"),
##    cut for good: `cut` is the mask of those gone.
##  * Deeds. Things you did that people would hear about: {k, si, t, w (how big),
##    f (who it pleased), x (who it hurt), n (how often, or ships), a (a name)}.
##    Word travels WORD_T s a jump, fades with time and distance (interest()),
##    and what a crowd says depends on whose station it is (gossip(), said over
##    people's heads by stations/crowd_talk.gd).
##  * Friends. A faction you have worked for (HELPED jobs) that counts you a
##    friend sends a wing when you are losing a fight in reach of its space
##    (_rescue()), at most once in AID_COOL s. In a fleet battle your side is
##    losing, a friendly third fleet joins the line, once a battle (_relief()).
## Times are play time.

const FStyle := preload("res://src/factions/faction_style.gd")
const Blasts := preload("res://src/art/blasts.gd")

var g
var store_key := "legacy"
var rng := RandomNumberGenerator.new()

const COL := Color("#ffce69")
const FIGHT_N := 4
const FIGHT_R := 900.0
const FIGHT_T := 120.0
const JOIN_R := 700.0           # a fight this close to a field adds to it
const FADE := 10800.0
const MAX := 20
const MAX_WI := 4
const KEEP_OFF := 500.0         # stations and docks keep their own space clear
const FRESH := 900.0            # s the wrecks still burn
const PIECES := {"fight": 3, "battle": 5, "titan": 6, "giant": 6}      # giant: where a mothership or war base died
const RAD := {"fight": 210.0, "battle": 430.0, "titan": 520.0, "giant": 520.0}
const HULLS := {"fight": ["fighter", "corvette", "gunship"], "battle": ["destroyer", "frigate", "cruiser"], "titan": ["destroyer", "cruiser", "frigate"], "giant": ["cruiser", "frigate", "destroyer"]}
const BROKEN := {"fight": 3, "battle": 8, "titan": 7, "giant": 6}      # ships broken in two
const LOOSE := ["engine", "plate_a", "plate_b", "truss", "tank"]
const NONE := Color(0, 0, 0, 1)

const DEEDS := 30
const WORD_T := 45.0            # s for word to go one jump
const HALF := 5400.0            # s for talk of a deed of weight 1 to halve
const TALK_AT := 0.6            # interest below this is no longer talked about

const HELPED := 3               # jobs for a faction before its wing flies for you
const OLD_FRIEND := 35.0        # or this much standing, however you got it
const FRIEND := 15.0
const TRUSTED := 50.0
const REACH := 3                # jumps from the nearest system they hold
const AID_COOL := 1500.0
const LOSING := 0.35            # your hull
const FOE_R := 1100.0
const AID_ID := -2              # merc.step_wing flies ships with an ally_job
const RELIEF_AT := 0.5          # your side's strength
const RELIEF := 0.2             # of its opening strength, what the third fleet brings
const RELIEF_SHIPS := ["cruiser", "destroyer", "frigate", "fighter", "fighter", "corvette", "fighter"]
const WINGS := {
	"concord": {"who": "Captain Ines Falk", "wing": "KESTREL WING", "model": "vx_concord_fighter"},
	"rust": {"who": "Hroda Stane", "wing": "ANVIL WING", "model": "vx_rust_fighter"},
}
const THE := {"concord": "the Concord", "rust": "the Clans", "vharr": "the Vharr", "syndicate": "Gallows Rock"}

## What a job off the board is remembered as, and how big each deed is.
const JOB_DEED := {"jumpers": "bounty", "combat": "bounty", "convoy": "convoy", "blockade": "blockade"}
const WEIGHT := {"choice": 1.5, "battle": 3.0, "stand": 2.0, "flagship": 4.0, "titan": 5.0, "mothership": 6.0, "story": 4.0, "outlaw": 2.0, "giant": 4.0, "bounty": 1.2, "convoy": 1.2,
	"blockade": 1.3, "rescue": 1.3, "work": 0.8, "sat_theft": 1.5, "murder": 2.0, "police_kill": 2.5, "piracy": 1.6}
const CRIMES := ["sat_theft", "murder", "police_kill", "piracy"]

## Talk: kind -> {pro: at a station of the side it pleased, con: of the side
## it hurt, any}. Each is [a line, what the person with them says back]. {sys}
## the place, {f} who it was for, {x} who it was against, {n} how many (only
## used from 2 up), {a} a name.
const TALK := {
	"battle": {
		"pro": [["That's the pilot from {sys}. Held the line with us against {x}.", "Don't stare. Buy them a drink."],
			["My sister was at {sys}. She says that pilot brought down {n} of them.", "Only {n}? She told me twice that."],
			["Whole fleet at {sys}, and a freelancer in the middle of it.", "I'd have run. They didn't."]],
		"con": [["That one flew against us at {sys}.", "Keep walking. Not here."],
			["We lost good crews at {sys}. There goes one of the reasons.", "They shop here now?"]],
		"any": [["They say the wrecks are still drifting at {sys}.", "And that pilot made some of them."],
			["You were at {sys}, weren't you? Big ships and all?", "Leave them be. Look at their eyes."]]},
	"stand": {
		"pro": [["We lost at {sys}. That one was the last to leave.", "Then we owe them one."]],
		"con": [["That's one of the ones we chased off at {sys}.", "Still flying, though."]],
		"any": [["{sys} went badly. That pilot was in it.", "And walked away. That counts."]]},
	"flagship": {
		"pro": [["Their flagship went down at {sys}. That's who did it.", "Them? In that ship?"]],
		"con": [["Our flagship had a name and a crew. {sys}. That pilot knows.", "Come on. Drink up."]],
		"any": [["Somebody broke a flagship at {sys}. A freelancer!", "Lower your voice. They're right there."]]},
	"titan": {
		"pro": [["When that titan went up over {sys}, this whole deck cheered.", "And that's the one who lit it."]],
		"con": [["Eleven hundred aboard that titan at {sys}.", "And the one who bombed it is out for a stroll."]],
		"any": [["One pilot flew down a titan's throat at {sys}. One!", "You're looking at them."],
			["Do you still see it when you sleep? The titan, at {sys}?", ""]]},
	"mothership": {
		"pro": [["{a} is gone. That pilot helped kill it.", "I never thought I'd see the day."],
			["They took {a} apart at {sys}, piece by piece.", "To whoever did it, then. Oh. Hello!"]],
		"con": [["My brother served on {a}.", "Don't look at them. Just don't."]],
		"any": [["A whole mothership, broken up over {sys}.", "And one of the ones who did it is right there."]]},
	"bounty": {
		"pro": [["Raiders sat on {sys} for weeks. That pilot cleared them out.", "About time somebody did."]],
		"any": [["Quieter round {sys} lately.", "Thank the one behind you."]]},
	"convoy": {
		"pro": [["The convoy made it to {sys}. My parts were on it.", "Then say thank you!"]],
		"any": [["I heard the {sys} convoy got through with one escort.", "One good one."]]},
	"blockade": {
		"pro": [["First ship through at {sys}. That's them.", "Mad. Useful, but mad."]],
		"con": [["That's the one who ran our line at {sys}.", "Next time we aim better."]],
		"any": [["They ran a blockade at {sys} with a full hold.", "For money, I hope."]]},
	"rescue": {
		"any": [["Pulled a stranded crew out at {sys}, I heard.", "Good. I'd want somebody to come."]]},
	"outlaw": {
		"any": [["{a} is off the wanted list.", "That's who did it. Over there."],
			["So much for {a}.", "My cousin had money on them lasting the year."]]},
	"giant": {
		"any": [["{a} is dead. The whole beast! One hunter.", "That hunter, as it happens."],
			["They say {a} was longer than a freighter.", "Ask the one who killed it. Right there."]]},
	"work": {
		"pro": [["That freelancer's done {n} jobs for {f} now.", "And turned up for every one?"]],
		"con": [["Runs errands for {f}, that one. {n} jobs.", "Credits are credits."]]},
	"sat_theft": {
		"pro": [["Took a satellite apart at {sys}. In service!", "Ha. Somebody buy them a round."]],
		"any": [["We lost the {sys} feed for a day. Know why?", "Somebody sold it for parts. That somebody."]]},
	"murder": {
		"pro": [["That's the one from {sys}. No survivors.", "Then be polite."]],
		"any": [["They shot an honest ship at {sys}.", "Stop pointing at them, then."]]},
	"police_kill": {
		"pro": [["Dropped a police ship at {sys} and still walks about.", "I like them already."]],
		"any": [["Fired on the police at {sys}. It was on the news.", "Don't look round. Just walk."]]},
	"piracy": {
		"pro": [["Good haul at {sys}, I hear.", "Better than ours."]],
		"any": [["Hold on to your cargo. That's the one from {sys}.", "I've only got noodles."]]},
}
## Story decisions, by their saved flag (tools/content_story.py).
const STORY_TALK := {
	"works_public": [["The old yard at the Works mends anybody now.", "Got my tug done there. They even swept the hold."]],
	"works_private": [["Somebody has the old yard running again.", "For their own ships. I knocked. Nobody came."]],
	"trade_public": [["The Trade House is weighing ore again. Anybody's.", "Mine came out four kilos heavier than I thought. She paid for the four kilos."]],
	"gate_public": [["There's a light on in the Narrows. First time in thirty years.", "I followed it in with half a hull. She sewed up me and then the hull."]],
	"run_public": [["I counted them in. Eight ships, one line, not a gap in it.", "My mother used to set the clock by that. Now I can."]],
	"run_private": [["A whole freight line, and it all goes to one door.", "Must be some door."]],
	"gate_private": [["There's a light on in the Narrows, but it isn't for us.", "One pilot's. When they're in trouble it goes out to them, they say."]],
	"trade_private": [["Boats with a blue stripe, going by all day. Full ones.", "All for one pilot's base. I counted eleven."]],
	"air_logged": [["Customs says a freelancer handed them the dead ship's log.", "Handed it over? Just like that?"]],
	"air_clans": [["The dead ship's log went to the Clans, not to customs.", "Good. Now somebody will read it."]],
	"roake_jailed": [["Sela Roake's in a cell. That pilot called it in.", "She had it coming. Maybe."]],
	"roake_free": [["Roake got away. Somebody let her go.", "I'd have done the same. Don't tell anyone."]],
	"roake_dead": [["Sela Roake didn't make it, I heard.", "Ask the pilot. Or don't."]],
	"fall_shared": [["Split the whole find with Brack's crew. Fair shares!", "Clan law from a freelancer. Fancy that."]],
	"fall_claimed": [["Brack's crew found it, and that one claimed the lot.", "It was Concord ground."]],
	"song_shared": [["The sixth ship is alive. That's who played us the song.", "My neighbour cried for an hour. She's Oruun."]],
	"song_secret": [["The archive's shut again. Nobody will say why.", "That pilot was the last one in."]],
	"hunt_fleet": [["The Accord's gunners can hear the Swarm coming now.", "Because that one gave them the singing box."]],
	"hunt_kept": [["Holt asked for the recorder and got told no.", "By a freelancer? To her face?"]],
	"clans_pledged": [["The moot pledged its guns. First time in years!", "That's who talked them round."]],
	"clans_wait": [["The moot's sitting this one out.", "Can't blame them. Did you hear the pitch?"]],
	"worm_led": [["They fed a whole Vharr pack to a worm on Pithead.", "You sing to it, I heard. That's all it wants."]],
	"worm_slain": [["The miners on Pithead can walk the sand again.", "Killed the Undersong on foot, that one there."]],
	"hunt_guest": [["Walked into the Hollow Brood by the front door. As a guest!", "And walked out again?"]],
	"hunt_force": [["Told the Swarm's commander where to put the invitation.", "I'd have paid to hear that."]],
	"crown_warned": [["Both fleets are moving to Crossroads. Someone tipped them off.", "Someone. Right there. Don't stare."]],
	"crown_silent": [["Somebody knows where the Broodcrown's going and isn't saying.", "Must have been paid well."]],
	"war_vharr": [["Declared war on the whole Swarm. One ship!", "One ship and everybody behind it."]],
	"war_concord": [["That's the one who's at war with the Concord.", "Then I never saw them. Neither did you."]],
	"war_rust": [["Picked a fight with the Clans, of all people.", "What did the Clans ever do to them?"]],
	# the last war (tools/content_act3.py)
	"bench_marines": [["Three marines rode into the Broodcrown behind that one.", "Volunteers? Or did they lose a bet?"]],
	"bench_cutters": [["Dagny Brack cut her way through the Broodcrown. With that pilot.", "And charged by the metre, I bet."]],
	"promise_ship": [["Promised the envoy her ship back. Out loud.", "You don't promise the Oruun a thing and forget it."]],
	"promise_end": [["Said they'd end the Swarm's war for good.", "People say that. That one might."]],
	"plan_spear": [["Hit the Broodcrown in the dark, the night before. That pilot's idea!", "And Holt agreed to it?"]],
	"plan_wall": [["Not one hull lost before the battle. That was the plan.", "Good plan. My sister was on one."]],
	"song_home": [["The sixth ship's home! I heard her come in. Everyone did.", "That's who flew beside her. There."], ["My neighbour's great-aunt walked off that ship.", "And carried her own bag, I heard."]],
	"song_lure": [["The Swarm's whole fleet, gone. They just flew at the singing.", "I saw it from the ring. I don't talk about it."], ["All forty got out. The ship didn't.", "They ring for her every night. Listen."]],
	"bench_brood": [["Walked aboard the Accord with three Vharr soldiers. Through the front!", "Did they wipe their feet?"]],
	"bench_crackers": [["Josie Tarn opened a Concord vault, and she's telling everyone.", "With that pilot holding the lamp."]],
	"promise_forty": [["Told old Marune that all forty would go home.", "And did they? Well then."]],
	"promise_free": [["Said nobody ought to own a light like that.", "Easy to say. Harder with a buyer in the room."]],
	"plan_dark": [["Put out one of the Accord's shields in the middle of the night.", "I heard. My cousin was asleep behind it."]],
	"plan_mass": [["Everybody went in together at Highbank. One great line.", "Thieves and Vharr, wing to wing. I had to sit down."]],
	"light_trade": [["The Swarm can see every road there is now. And that's who sold it to them.", "Forty people walked out for it. You do the sum."], ["What was in the Accord's vault?", "Nothing, the Senate says. They say it a lot."]],
	"light_all": [["You can see it from the ring at night. The Light.", "That's who turned it up. There, by the rail."], ["Holt read the whole file out. Signatures and all.", "I taught my girl to steer by it last week."]],
	"bench_claws": [["Took three Vharr down a Clan mothership's main street.", "And the noodle stall stayed open, I heard."]],
	"bench_torches": [["A crew of smugglers with cutting torches, in Old Thunder. That pilot let them in.", "Did they put anything back?"]],
	"promise_whole": [["Told Marune the old ship would come home in one piece.", "Told the Clans too? Thought not."]],
	"promise_crews": [["Shook Ada Kell's hand and said they'd look for the lost crews.", "She has four hundred names on that wall."]],
	"plan_knife": [["Drank with the Clans and cut their shield cable on the way out.", "On the last round? Nobody does that."]],
	"plan_custom": [["Drank the last round with the Clans and went home like a guest.", "And fought them in the morning. That's how it's done."]],
	"hands_home": [["Somebody pulled an Oruun ship straight up through Old Thunder's roof.", "Somebody. Third from the left, by the rail."], ["The old ship's at Crossroads with all her lights on.", "The Clans want her back. They can want."]],
	"hands_moot": [["The Clans changed the law! First hands ask first. That's the whole law now.", "Nine hours they argued. My uncle spoke twice."], ["Old Thunder went in fair shares. I got a door.", "What are you going to do with a door?"], ["One of the lost crews came home. Eleven years out!", "Because somebody thought to listen for them."]],
	"morrow_exposed": [["Morrow sold the inspection times. That pilot turned him in.", "I liked Morrow."]],
	"morrow_bought": [["Funny how the Morrow inquiry just stopped.", "Hilarious. Keep your voice down."]],
	"keelyard_lit": [["The Keelyard's hot again, thanks to an outsider.", "That outsider. There."]],
	"keelyard_sold": [["Kell's press plans turned up in Concord yards.", "And look who has new boots."]],
	"teague_captured": [["Took Teague alive on his own bridge!", "With three marines. I counted."]],
	"teague_killed": [["Teague's dead. On his own bridge.", "He'd have liked that. The bridge part."]],
	"sorrel_captured": [["They marched Sorrel off the Reliquary in chains.", "The Archivist? In chains?"]],
	"sorrel_killed": [["Sorrel died with his ship.", "And there's the last one to see him."]],
	# the side stories (tools/content_side_stories.py)
	"ash_booked": [["Tobin Reeve got booked.", "By the freelancer. And Drywell goes without."]],
	"ash_waved": [["That pilot let Tobin Reeve through.", "Good. Drywell was waiting on him."]],
	"ostler_exposed": [["Sergeant Ostler was on the take, and that one said so.", "Out loud? To the police?"]],
	"ostler_sold": [["Ostler's still in uniform. Somebody was paid to forget.", "Keep walking. That's them."]],
	"corran_jailed": [["Gil Corran's in a cell. That pilot brought him in.", "Twelve years running that route. All over."]],
	"corran_free": [["Corran walked off his own ship and nobody stopped him.", "Somebody chose not to."]],
	"corran_dead": [["Gil Corran's dead.", "He never fired first. Not once."]],
	"mayday_passed": [["Somebody passed on a mayday from those stranded miners.", "Off a stolen satellite. I'm not asking."]],
	"mayday_wiped": [["Somebody wiped a miner's mayday. Left them out there.", "Who does that?"]],
	"shares_even": [["Even shares on the Mercato job, I heard.", "From a pirate crew? Where do I sign?"]],
	"shares_skimmed": [["Came up short, the Gallows Rock crew. They're counting it again.", "I know who counted it first."]],
	"magistrate_robbed": [["Somebody robbed the Magistrate. The police flagship!", "Walked aboard and took the bridge."]],
	"crew_sold": [["The Gallows Rock crew got sold to the police.", "By one of their own. Well, nearly."]],
	"fenn_handed": [["Idris Fenn got handed in for the bounty.", "Marr would have done it for less."]],
	"fenn_freed": [["Fenn's bounty never got paid. He's off somewhere.", "Good for him."]],
	"fenn_dead": [["Idris Fenn's dead. And his readings with him.", "Paid on delivery, either way."]],
	"hands_freed": [["Shaw's hands walked home from Quittance.", "I heard that pilot cut them loose."]],
	"hands_jailed": [["Shaw's farm hands went to prison along with him.", "They were only there for the wages."]],
	"marr_beaten": [["Ysolde Marr lost. Ship to ship.", "To that one? Right there?"]],
	"marr_partner": [["Ysolde Marr's got a partner now.", "Then I'd be very polite to them."]],
	"marr_dead": [["Marr's dead. The hunter got hunted.", "I'll sleep better. A bit."]],
	"shaft_stopped": [["They stopped digging the Cold Shaft.", "About time. It was waking things up."]],
	"shaft_hidden": [["There's something down the Cold Shaft and nobody's saying what.", "Ask that pilot who's paying them."]],
	"ravager_baited": [["They put bait down at Stormbreak and walked the crew out.", "It worked, didn't it?"]],
	"bait_burned": [["Burned the bait at Stormbreak and went in the hard way.", "Brave. Or cold."]],
	"lodger_sleeps": [["There's a thing under the lake on Whitewake, and somebody tucked it back in.", "By hand. Three charges, on thin ice!"]],
	"lodger_slain": [["The Lodger's dead. The one under the Stillwater.", "My gran won't believe it. I hardly do."]],
	"hill_told": [["Got a whole village up in the night, I heard. Said their hill had moved.", "And had it?", "Eleven kilometres."]],
	"hill_hushed": [["Somebody knew about that hill on Mercato and kept quiet.", "Paid to, I'd say."]],
	"hill_walks": [["They led a hill home. On foot. With a horn.", "There's still a bell on it, they say. You can hear it when it turns over."]],
	"hill_dead": [["You know Barrow Hill, on Mercato? That pilot killed it.", "Killed a hill?", "It started it."]],
	"board_exposed": [["The Charter Board sold people a live animal as building land.", "And that pilot had it read out at the free port. Every word."]],
	"board_covered": [["New land, twice the size, and nobody at Barrow Hill will say why.", "Ask the pilot. No, don't. They signed too."]],
	"ravager_killed": [["That's who killed the White Ravager.", "There was only ever the one."]],
	"ravager_spared": [["Had the White Ravager in their sights and let it go.", "My gran would have cheered."]],
	"slag_reported": [["The haulers' guild got caught dumping slag in the lanes.", "That pilot sent in the proof."]],
	"slag_sold": [["Somebody had proof about the slag dumping. Then they didn't.", "Funny. The guild looks relieved."]],
	"network_up": [["The old relay network's back up!", "I talked to my sister. First time in a year."]],
	"network_stripped": [["They stripped the relays out for parts.", "So that's why it's so quiet."]],
	# the Kin stories (tools/content_kin.py)
	"song_welcome": [["Been past the Fermata lately? She hums you a welcome.", "A pilot wrote that bit, you know."]],
	"song_remember": [["The Fermata sings for the ones who didn't make it.", "I dim my lights when I go by. Everyone does."]],
	"song_joke": [["Big alien ship, lovely voice, and she told me to mind the kitchen door.", "Did you?", "I did not."]],
	"bloom_gold": [["The Thessil have gold flowers on the Fermata. From home.", "One shoot, that was. One pilot carried it."]],
	"bloom_pink": [["The Thessil are asking for old maps of their world.", "I thought it was dead?", "So did they."]],
}

var hot: Dictionary = {}        # the fight going on: {wi, p, n, fac, t}
var built: Dictionary = {}      # field id -> its junk field
var hulls: Dictionary = {}      # field id -> broken hulls to draw
var bound = null
var last_wi := -1
var noted: Dictionary = {}      # fields you have been told about this visit
var tick := 0.0
var aid_t := 0.0                # how long the sky has been clear with a wing about
var recent: Array = []          # what crowds said lately

func _init(game):
	g = game
	rng.seed = 5505

func connect_bus():
	g.bus.ship_destroyed.connect(_on_destroyed)
	g.bus.contract.connect(_on_contract)
	g.bus.crime.connect(_on_crime)
	if g.bus.has_signal("mothership_lost"):
		g.bus.connect("mothership_lost", _on_mothership)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"fields": [], "next": 1, "deeds": [], "helped": {}, "aid": {}, "saved": 0}

## A wing that was with you when you saved has gone home.
func store_migrate(s: Dictionary, _from_version: int):
	for w in s.get("worlds", []):
		if w is Dictionary and w.get("warships") is Array:
			w.warships = (w.warships as Array).filter(func(x): return int(x.get("ally_job", -1)) != AID_ID)

func st() -> Dictionary:
	return g.stores.section(self)

func now() -> float:
	return float(g.S.play_time)

func clear():
	hot = {}
	built.clear()
	hulls.clear()
	noted.clear()
	recent.clear()
	last_wi = -1
	tick = 0.0
	aid_t = 0.0

func _sync():
	if not is_same(bound, g.S):
		bound = g.S
		clear()

# ----------------------------------------------------------- wreck fields

func fields(wi: int) -> Array:
	return (st().fields as Array).filter(func(f): return int(f.wi) == wi)

func field(id: int) -> Dictionary:
	for f in st().fields:
		if int(f.id) == id:
			return f
	return {}

## Leave a field, or add to the one already there. a: whose ships mostly lie
## here, b: the other side ("" none).
func leave(wi: int, p: Vector2, k: String, name: String, n: int, a: String, b := "") -> Dictionary:
	_sync()
	for f in fields(wi):
		if (f.p as Vector2).distance_to(p) < JOIN_R:
			f.n = int(f.n) + n
			f.t = now()
			if PIECES.keys().find(k) >= PIECES.keys().find(str(f.k)):
				f.k = k
				f.name = name
				f.a = a
				f.b = b
			if k != "fight":
				f.cut = 0            # a new battle's wreckage to pick through
				_forget(int(f.id))
			_drop_cache(int(f.id))
			return f
	var s := st()
	var f := {"id": int(s.next), "wi": wi, "p": p.round(), "t": now(), "k": k, "name": name, "n": n, "a": a, "b": b, "cut": 0}
	s.next = int(s.next) + 1
	s.fields.append(f)
	noted[int(f.id)] = true
	_trim(wi)
	return f

func _drop_cache(id: int):
	built.erase(id)
	hulls.erase(id)

## Salvage's record of how far this field's pieces are cut.
func _forget(id: int):
	var all: Dictionary = g.salvage.st().get("hulks", {})
	for h in all.keys():
		if str(h).begins_with("junk:w%d:" % id):
			all.erase(h)
			g.salvage.tex_cache.erase(h)

func remove(f: Dictionary):
	st().fields.erase(f)
	_forget(int(f.id))
	_drop_cache(int(f.id))

## The field to lose first: small fights before battles, then the oldest.
func _least(list: Array) -> Dictionary:
	var best: Dictionary = list[0]
	for f in list:
		var a := str(f.k) == "fight"
		var b := str(best.k) == "fight"
		if (a and not b) or (a == b and float(f.t) < float(best.t)):
			best = f
	return best

func _trim(wi: int):
	for f in (st().fields as Array).duplicate():
		if str(f.k) == "fight" and now() - float(f.t) > FADE:
			remove(f)
	while fields(wi).size() > MAX_WI:
		remove(_least(fields(wi)))
	while (st().fields as Array).size() > MAX:
		remove(_least(st().fields))

## A field as orbit_junk.gd knows them: what is left in it to salvage.
func junk_field(f: Dictionary) -> Dictionary:
	var id := int(f.id)
	if built.has(id):
		return built[id]
	var r := RandomNumberGenerator.new()
	r.seed = id * 7919 + int(f.wi) * 131
	var rad := float(RAD[str(f.k)])
	var pieces: Array = []
	for k in range(int(PIECES[str(f.k)])):
		var kind: String = LOOSE[(k + id) % LOOSE.size()]
		var at: Vector2 = ((f.p as Vector2) + Vector2.from_angle(TAU * k / float(PIECES[str(f.k)]) + r.randf_range(-0.3, 0.3)) * rad * r.randf_range(0.5, 0.95)).round()
		var h := {"id": "junk:w%d:%d" % [id, k], "p": at, "model": "vx_junk_" + kind, "name": str(g.junk.KINDS[kind].name), "deep": false,
			"kind": kind, "a0": r.randf() * TAU, "av": r.randf_range(0.03, 0.11) * (1.0 if r.randf() < 0.5 else -1.0), "a": 0.0}
		if int(f.cut) & (1 << k) == 0:
			pieces.append(h)
	built[id] = {"id": "w%d" % id, "p": f.p, "r": rad, "pieces": pieces, "bits": [], "war": true}
	return built[id]

func junk_fields(wi: int) -> Array:
	_sync()
	return fields(wi).map(junk_field)

## A piece by its hulk id "junk:w<id>:<k>", or {}.
func piece(id: String) -> Dictionary:
	var f := field(int(id.split(":")[1].substr(1)))
	if not f.is_empty():
		for h in junk_field(f).pieces:
			if str(h.id) == id:
				return h
	return {}

## orbit_junk.prune(): pieces cut up are gone for good. Keep a bit, not a record.
func prune_hulk(id: String, gone: bool) -> bool:
	var a := id.split(":")
	var f := field(int(a[1].substr(1)))
	if f.is_empty():
		return true
	if gone:
		f.cut = int(f.cut) | (1 << int(a[2]))
		_drop_cache(int(f.id))
	return gone

## Room for a field: clear of the station, docks and your base.
func _open(wi: int, p: Vector2) -> bool:
	if p.length() < KEEP_OFF:
		return false
	for q in (g.exchange.spots(wi) if g.get("exchange") != null else []):
		if p.distance_to(q) < KEEP_OFF:
			return false
	return true

func _on_destroyed(i: Dictionary):
	var wi := int(i.get("wi", -1))
	if str(i.get("who", "")) == "player" or int(i.get("ev", -1)) >= 0 or wi != int(g.S.current) or str(i.get("cls", "")) == "pdturret" or i.get("looted", false):
		return
	_sync()
	var p: Vector2 = i.p
	if (g.S.player as Vector2).distance_to(p) > FIGHT_R * 2.0:
		return
	if hot.is_empty() or int(hot.wi) != wi or now() - float(hot.t) > FIGHT_T or (hot.p as Vector2).distance_to(p) > FIGHT_R:
		hot = {"wi": wi, "p": p, "n": 0, "fac": {}, "t": now()}
	hot.n = int(hot.n) + 1
	hot.p = (hot.p as Vector2).lerp(p, 1.0 / float(hot.n))
	hot.t = now()
	var who := str(i.who)
	hot.fac[who] = int(hot.fac.get(who, 0)) + 1
	if int(hot.n) < FIGHT_N or not _open(wi, hot.p):
		return
	var top := ""
	for k in hot.fac:
		if top == "" or int(hot.fac[k]) > int(hot.fac[top]):
			top = k
	leave(wi, hot.p, "fight", "WRECKS OF YOUR FIGHT", int(hot.n), top)
	hot = {}

## galaxy_events.close(): a battle you fought in is over.
func on_battle(e: Dictionary, win: String):
	var place: String = g.battle.place(e)
	var f := str(e.ally)
	var x := str(e.foe)
	help(f, HELPED)
	var flag := str(e.get("flag", ""))
	var k: String = "titan" if flag == "titan" else ("flagship" if not flag in ["", "giant"] else ("battle" if bool(e.get("won", false)) else "stand"))
	deed(k, int(e.si), f, x, int(e.kills))
	if not e.has("bt") or win == "":
		return
	var dead := false
	for side in [str(e.att), str(e.def)]:
		dead = dead or (g.titans.has(e) and not g.titans.alive(e, side))
	leave(int(e.wi), e.p, "titan" if dead else "battle", "BATTLE OF " + place.to_upper(), maxi(FIGHT_N, int(e.bt.get("lost", 0))), g.battle.other(e, win), win)

## A mothership or war base was destroyed (bus mothership_lost). Its own broken
## hull drifts there a while; the scraps round it stay.
func _on_mothership(i: Dictionary):
	var wi := int(i.wi)
	var fac := str(i.fac)
	var ws: Array = g.mothers.st().get("wrecks", [])
	if not ws.is_empty() and int(ws.back().wi) == wi:
		var q: Array = ws.back().p
		leave(wi, Vector2(float(q[0]), float(q[1])), "giant", "WRECK OF " + str(i.name).to_upper(), 12, fac, str(i.by))
	if i.get("you", false):
		deed("mothership", g.db.system_of(wi), str(i.by), fac, 1, str(i.name))

# ------------------------------------------------------------------ deeds

func deed(k: String, si: int, f := "", x := "", n := 1, a := ""):
	var s := st()
	for d in s.deeds:
		if str(d.k) == k and int(d.si) == si and str(d.f) == f and str(d.a) == a:
			d.n = int(d.n) + n
			d.t = now()
			return
	s.deeds.append({"k": k, "si": si, "t": now(), "w": float(WEIGHT.get(k, 1.0)), "f": f, "x": x, "n": n, "a": a})
	while (s.deeds as Array).size() > DEEDS:
		var low := 0
		for i in range(s.deeds.size() - 1):       # never the newest
			if fame(s.deeds[i]) < fame(s.deeds[low]):
				low = i
		s.deeds.remove_at(low)

## How much a deed is still worth talking about, where it happened.
func fame(d: Dictionary) -> float:
	return float(d.w) * pow(0.5, (now() - float(d.t)) / (HALF * float(d.w)))

func interest(d: Dictionary, jumps: int) -> float:
	if now() - float(d.t) < WORD_T * jumps:
		return 0.0                 # word has not got here
	return fame(d) / (1.0 + 0.4 * jumps)

func help(f: String, n := 1):
	if WINGS.has(f):
		var h: Dictionary = st().helped
		h[f] = int(h.get(f, 0)) + n

## economy.complete(): a mission off the board is done.
func on_job(o: Dictionary):
	var f := str(o.get("faction", ""))
	help(f)
	var k := str(JOB_DEED.get(str(o.get("kind", "")), "work"))
	var wi := int(o.get("planet", -1))
	deed(k, g.db.system_of(wi if wi >= 0 else int(g.S.current)), f, str(o.get("foe", "")))

## story.outcome(): you made a choice people will hear of.
func on_story(flag: String, si: int):
	if STORY_TALK.has(flag):
		deed("story", si, "", "", 1, flag)

func on_outlaw(name: String, wi: int):
	deed("outlaw", g.db.system_of(wi), "", "", 1, name)

## giants.gd: you killed one of the giant beasts.
func on_giant(name: String, wi: int):
	deed("giant", g.db.system_of(wi), "", "", 1, name)

func _on_contract(i: Dictionary):
	if str(i.get("kind", "")) == "rescue" and str(i.get("state", "")) == "done":
		deed("rescue", g.db.system_of(int(g.S.current)))

## Connected after law.gd: a crime counts when it went on your record.
func _on_crime(i: Dictionary):
	var k := str(i.get("kind", ""))
	var rec: Array = g.law.st().record
	if not k in CRIMES or rec.is_empty() or str(rec.back().kind) != k or float(rec.back().t) != now():
		return
	deed(k, g.db.system_of(int(i.wi)), "syndicate", side_of(g.db.system_of(int(i.wi))))

# ------------------------------------------------------------------- talk

## Whose people are about in a system: a faction, "syndicate" or "".
func side_of(si: int) -> String:
	if g.authority.key_of(si) == "syndicate":
		return "syndicate"
	return g.galaxy.owner(si)

## Everything the people of a system could say about you, liveliest first:
## [{line, back, tone (pro, con or any), k, v (interest)}].
func gossip(si: int) -> Array:
	var out: Array = []
	var side := side_of(si)
	var far := {}
	for d in st().deeds:
		var at := int(d.si)
		if not far.has(at):
			far[at] = 0 if at == si else jumps_to(si, at)
		var v := interest(d, int(far[at]))
		if v < TALK_AT:
			continue
		var tone := "any"
		if side != "" and side == str(d.f):
			tone = "pro"
		elif side != "" and side == str(d.x):
			tone = "con"
		var pool: Array = []
		if str(d.k) == "story":
			pool = STORY_TALK.get(str(d.a), [])
		elif str(d.k) == "choice":
			pool = g.dilemmas.talk(str(d.a))       # an offer you answered on a job (dilemmas.gd)
		else:
			var t: Dictionary = TALK.get(str(d.k), {})
			pool = (t.get(tone, []) as Array) + ((t.get("any", []) as Array) if tone != "con" or not t.has("con") else [])
		for l in pool:
			if (str(l[0]) + str(l[1])).contains("{n}") and int(d.n) < 2:
				continue
			out.append({"line": fill(str(l[0]), d), "back": fill(str(l[1]), d), "tone": tone, "k": str(d.k), "v": v})
	out.append_array(g.festivals.gossip(si))
	out.append_array(g.broadside.cup.gossip(si))
	out.append_array(g.casino.gossip(si))
	if g.haunts.auto:
		out.append_array(g.haunts.gossip(si))
	out.append_array(g.bonds.deeds.gossip())
	out.sort_custom(func(a, b): return float(a.v) > float(b.v))
	return out

func fill(t: String, d: Dictionary) -> String:
	return t.format({"sys": str(g.db.systems[int(d.si)].name), "f": str(THE.get(str(d.f), "them")), "x": str(THE.get(str(d.x), "them")), "n": str(int(d.n)), "a": str(d.a)})

func jumps_to(a: int, b: int) -> int:
	if a == b:
		return 0
	var p: Array = g.galaxy.route(a, b, false)
	return p.size() - 1 if p.size() > 1 else int(g.news.FAR_JUMPS)

## One of them to say now, not one said lately. {} when there is nothing.
func pick(pool: Array) -> Dictionary:
	var fresh: Array = pool.filter(func(x): return not x.line in recent)
	if fresh.is_empty():
		return {}
	var total := 0.0
	for x in fresh:
		total += float(x.v)
	var r := rng.randf() * total
	var got: Dictionary = fresh.back()
	for x in fresh:
		r -= float(x.v)
		if r <= 0.0:
			got = x
			break
	recent.append(got.line)
	if recent.size() > 12:
		recent.pop_front()
	return got

# ---------------------------------------------------------------- friends

## Does a faction owe you? You have worked for it and it likes you.
func friend(f: String) -> bool:
	var v: float = g.factions.standing(f)
	return WINGS.has(f) and v >= FRIEND and (int(st().helped.get(f, 0)) >= HELPED or v >= OLD_FRIEND)

## Who comes, and whose boats they are: a faction's, or the Gatehouse's (old_line.gd).
func wing_def(f: String) -> Dictionary:
	return {"who": str(g.line.STATIONS.gate.runs), "wing": "THE GATEHOUSE", "model": str(g.line.BOATS[0])} if f == "line" else WINGS[f]

func wing_col(f: String) -> Color:
	return g.yards.COL if f == "line" else g.factions.color(f)

func wing_size(f: String) -> int:
	if f == "line":
		return g.line.boats()
	return 3 if g.factions.standing(f) >= TRUSTED else 2

func in_reach(f: String, si: int) -> bool:
	if g.galaxy.owner(si) == f:
		return true
	for q in range(g.db.systems.size()):
		if g.galaxy.owner(q) == f and jumps_to(si, q) <= REACH:
			return true
	return false

func aid_ready(f: String) -> bool:
	return now() - float(st().aid.get(f, -AID_COOL)) >= AID_COOL

## What they would thank you for on the radio.
func _because(f: String) -> String:
	var best: Dictionary = {}
	for d in st().deeds:
		if str(d.f) == f and (best.is_empty() or fame(d) > fame(best)):
			best = d
	return "We haven't forgotten %s." % str(g.db.systems[int(best.si)].name) if not best.is_empty() else "You've done right by us."

func wing() -> Array:
	return (g.world().get("warships", []) as Array).filter(func(x): return int(x.get("ally_job", -1)) == AID_ID)

## Ships after you, near enough to matter.
func attackers() -> Array:
	return (g.world().get("warships", []) as Array).filter(func(x): return g.combat.foe_of_player(x) and not x.get("disabled", false) and (x.p as Vector2).distance_to(g.S.player) < FOE_R)

func step(dt: float):
	_sync()
	tick += dt
	if tick < 0.5:
		return
	var d1 := tick
	tick = 0.0
	var wi := int(g.S.current)
	if wi != last_wi:
		if last_wi >= 0 and last_wi < g.S.worlds.size() and g.S.worlds[last_wi].get("warships") is Array:
			var w: Dictionary = g.S.worlds[last_wi]
			w.warships = (w.warships as Array).filter(func(x): return int(x.get("ally_job", -1)) != AID_ID)
		last_wi = wi
		noted.clear()
		aid_t = 0.0
		_trim(wi)
	for f in fields(wi):
		if not noted.has(int(f.id)) and (f.p as Vector2).distance_to(g.S.player) < float(RAD[str(f.k)]) + 500.0:
			noted[int(f.id)] = true
			g.notify(arrive_text(f), COL)
	_wing_home(d1)
	if g.combat.flag_down() or (g.get("scenes") != null and g.scenes.mode != ""):
		return
	if g.battle.live(g.battle.cur):
		_relief(g.battle.cur)
	else:
		_rescue()

func arrive_text(f: Dictionary) -> String:
	return "%s: %d ships were lost here, %s. The wrecks are still drifting" % [str(f.name).capitalize().replace(" Of ", " of "), int(f.n), ago(now() - float(f.t))]

func ago(s: float) -> String:
	if s < 120.0:
		return "moments ago"
	return "%d minutes ago" % int(s / 60.0) if s < 5400.0 else "%d hours ago" % int(round(s / 3600.0))

## You are being shot to pieces: whoever owes you, and is near, comes.
func _rescue():
	if g.combat.flag_hp() > g.combat.flag_max() * LOSING or not wing().is_empty():
		return
	var foes := attackers()
	if foes.is_empty() or foes.any(func(x): return x.get("police", false)):
		return
	var si: int = g.db.system_of(int(g.S.current))
	var best := ""
	for f in WINGS:
		if not friend(f) or not aid_ready(f) or foes.any(func(x): return str(x.fac) == f and not g.combat.independent(x)) or (f == "concord" and g.law.wanted(si) > 0) or not in_reach(f, si):
			continue
		if best == "" or g.factions.standing(f) > g.factions.standing(best):
			best = f
	if best == "" and g.line.boats_ready():
		best = "line"
	if best != "":
		send_wing(best, foes[0].p)

func send_wing(f: String, foe: Vector2):
	var d := wing_def(f)
	var me: Vector2 = g.S.player
	var back := (me - foe).normalized() if me.distance_to(foe) > 1.0 else Vector2.LEFT
	for k in range(wing_size(f)):
		var p := me + back.rotated(0.5 * (k - 1)) * 330.0
		var s: Dictionary = g.combat.toughen(g.combat.spawn(int(g.S.current), "you", "interceptor", p), g.pay.flying_rank(), false)
		s.ally_job = AID_ID
		s.scripted = true
		s.from = "ally"
		s.model = str(g.line.BOATS[k]) if f == "line" else str(d.model)
		s.a = (foe - p).angle()
		_jump_ring(p)
	st().aid[f] = now()
	st().saved = int(st().saved) + 1
	aid_t = 0.0
	g.comms.say(str(d.who), str(d.wing), "Hold on, we're coming in beside you. " + ("The white one mends. Keep close to it." if f == "line" else _because(f)), wing_col(f), false, true)
	if not g.smoke:
		g.audio.play("warp", me, -4.0)
		g.notify("%s sent %d ships to help you" % ["The Gatehouse" if f == "line" else str(g.factions.def(f).short), wing_size(f)], Color("#8fe07a"))

func _jump_ring(p: Vector2):
	if not g.smoke:
		g.rings.append({"p": p, "r": 6.0, "max": 90.0, "life": 0.5, "col": Color("#bfe6ff")})

## The wing stays until the sky has been clear a while.
func _wing_home(dt: float):
	var ws := wing()
	if ws.is_empty():
		return
	if ws.any(func(s): return str(s.model) == str(g.line.BOATS[0])):
		g.line.tend(dt)
	aid_t = aid_t + dt if attackers().is_empty() else 0.0
	if aid_t < 10.0:
		return
	for s in ws:
		_jump_ring(s.p)
		g.world().warships.erase(s)
	for f in WINGS.keys() + ["line"]:
		var d := wing_def(f)
		if ws.any(func(s): return str(s.model) == str(d.model)) or (f == "line" and str(ws[0].model) in g.line.BOATS):
			g.comms.say(str(d.who), str(d.wing), "That's the last of them. Get that hull seen to.", wing_col(f))

## Your side is losing a fleet battle: a friendly third fleet takes its part.
func _relief(e: Dictionary):
	if e.get("relief", "") != "" or not e.joined or e.has("story") or e.has("last") or str(e.bt.over) != "":
		return
	var ally := str(e.ally)
	var foe := str(e.foe)
	var mine: float = g.battle.frac(e, ally)
	if mine > RELIEF_AT or mine >= g.battle.frac(e, foe):
		return
	for f in WINGS:
		if f in [ally, foe] or not friend(f) or g.diplomacy.factions_at_war(f, ally):
			continue
		e.relief = f
		g.battle.set_strength(e, ally, minf(float(e.bt.s0[ally]), g.battle.strength(e, ally) + float(e.bt.s0[ally]) * RELIEF))
		for k in RELIEF_SHIPS:
			var size := str(g.combat.SIZE.get(k, "small"))
			var s: Dictionary = g.battle.add(e, ally, k, 0 if size in ["small", "light"] else (2 if size in ["heavy", "capital"] else 1), false)
			s.fac = f
			s.hp = g.combat.hp_cap(s)
			s.sh = g.combat.sh_cap(s)
		var who: String = g.people.name_of(g.people.admiral_of(f))
		g.comms.say(who, "%s FLEET" % str(g.factions.def(f).short).to_upper(), "%s Our ships are yours for this one." % _because(f), g.factions.color(f), false, true)
		if not g.smoke:
			g.audio.play("warp", g.S.player, -2.0)
			g.progress.show_banner("%s ARRIVE" % str(g.factions.def(f).name).to_upper(), "They remember what you did for them", g.factions.color(f), 5)
		return

## A line for the Reputation page.
func perk(f: String, r: int) -> String:
	if not WINGS.has(f) or r < 3 or r > 4:
		return ""
	return "%d ships jump in when you are losing a fight near their space%s" % [2 if r == 3 else 3, " (after %d jobs for them)" % HELPED if r == 3 else ""]

# ------------------------------------------------------------------- draw

func _hulls(f: Dictionary) -> Array:
	var id := int(f.id)
	if hulls.has(id):
		return hulls[id]
	var r := RandomNumberGenerator.new()
	r.seed = id * 104729 + 17
	var k := str(f.k)
	var rad := float(RAD[k])
	var out: Array = []
	var ships := mini(int(BROKEN[k]), int(f.n))
	for i in range(ships):
		# a ship broken in two, its halves still near each other; some lost one
		var fac := str(f.a) if i % 3 != 2 or str(f.b) == "" else str(f.b)
		var c: Vector2 = (f.p as Vector2) + Vector2.from_angle(i * 2.4 + r.randf() * 0.8) * rad * sqrt((i + 0.35) / ships) * r.randf_range(0.8, 1.1)
		var a := r.randf() * TAU
		var gap := r.randf_range(26.0, 44.0) * (1.0 if k == "fight" else 1.9)
		for half in range(2 if i % 4 != 3 else 1):
			var side := -1.0 if half == 0 else 1.0
			out.append({"m": FStyle.ship(fac, HULLS[k][i % 3]), "k": half, "p": c + Vector2.from_angle(a) * side * gap + Vector2.from_angle(a + PI * 0.5) * r.randf_range(-12.0, 12.0),
				"a": a + side * r.randf_range(0.15, 0.7), "av": side * r.randf_range(0.004, 0.02), "z": r.randf_range(-46.0, -16.0)})
	hulls[id] = out
	return out

## Called from orbit_junk.draw_voxel, under the pieces and every ship.
func draw_voxel(v, wi: int):
	var t := float(g.time)
	var made := false
	for f in fields(wi):
		var rad := float(RAD[str(f.k)])
		if not g.drawer.visible(f.p, rad + 200.0) or (g.battle.live(g.battle.cur) and (f.p as Vector2).distance_to(g.battle.cur.p) < 2000.0):
			continue
		var fresh: bool = now() - float(f.t) < FRESH
		if str(f.k) == "titan":
			var a := float(int(f.id) % 7) * 0.2 - 0.6
			for k in range(2):
				var p: Vector2 = (f.p as Vector2) + Vector2.from_angle(a) * (k - 0.5) * 300.0
				v.put("vx_warhulk_%d" % k, p, a + 0.06 * (k * 2 - 1), 1.0, NONE, -70.0, -1.1e6 + p.y)
		var n := 0
		for h in _hulls(f):
			n += 1
			if not g.drawer.visible(h.p, 130.0) or not v.has_sprite(h.m):
				continue
			if not g.ffx.cold.has(h.m):
				if made:
					continue              # cutting a hull in two takes a moment: one a frame
				made = true
			var two: Array = g.ffx.halves(h.m)
			if two.is_empty():
				continue
			v.put(two[int(h.k)], h.p, float(h.a) + t * float(h.av), 1.0, g.vworld.layer.engines(NONE, 2), float(h.z), -1.0e6 + (h.p as Vector2).y)
			if fresh and n % 3 == 1:
				Blasts.flame(v, h.p, t + n * 0.37, 0.7, n * 1.7, float(h.z) + 12.0, -1.0e6 + (h.p as Vector2).y + 1.0)
		if float(g.zoom) < float(g.junk.SHOW_BITS):
			continue
		var r := RandomNumberGenerator.new()
		r.seed = int(f.id) * 31 + 5
		var hs := _hulls(f)
		for i in range(14 if str(f.k) == "fight" else 34):
			# scraps hang round the wrecks they came off
			var by: Vector2 = hs[i % hs.size()].p if i % 4 != 3 else f.p
			var o: Vector2 = by + Vector2.from_angle(r.randf() * TAU) * (r.randf_range(20.0, 80.0) if i % 4 != 3 else rad * 1.2 * sqrt(r.randf()))
			var spin := r.randf() * TAU + t * r.randf_range(-0.2, 0.2)
			var low := r.randf_range(-40.0, -10.0)
			var sc := r.randf_range(0.5, 1.2)
			if g.drawer.visible(o, 40.0):
				if fresh and i % 3 == 0:
					Blasts.plate(v, i, o, spin, sc * 0.6, low, -1.0e6 + o.y)      # torn edges still glowing
				else:
					v.put("vx_junk_bit_%d" % (i % int(g.junk.BITS)), o, spin, sc, NONE, low, -1.0e6 + o.y)

func draw(dr, wi: int):
	if float(g.zoom) >= 0.55:
		return
	for f in fields(wi):
		if dr.visible(f.p, 300.0) and (g.S.player as Vector2).distance_to(f.p) > 400.0:
			var left: int = g.junk.left(junk_field(f))
			dr.label((f.p as Vector2) + Vector2(0, -float(RAD[str(f.k)]) - 20.0), "%s  //  %d LOST%s" % [str(f.name), int(f.n), "  //  %d TO CUT" % left if left > 0 else ""], COL, 8)
