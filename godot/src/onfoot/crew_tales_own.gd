extends RefCounted
## The big stories of the hand-made crew (crew_gen.gd SPECIAL): three missions
## each and a choice at the end. Told and played by crew_bonds.gd, in the shape
## of crew_tales.gd TRADE, with these on top:
##
##   choice   two endings [{say (your answer), does (what it changes, shown over
##            it), after [their words then], home [their lines from then on]}].
##            The pick is kept in S.crew.deeds, so what it changes outlives the
##            person's time with you; crew_deeds.gd is what each one does
##   sys      on a step: the one star system it can be in
##   at "meet"   somebody waits for you on that system's station deck
##            (stations/crew_meet.gd). npc: a key of PEOPLE; talk: the pages,
##            [{lines, say [your answers, any of them goes on]}]
##   type "shadow"   a ship to stay with (careers/mate_jobs.gd): `way` "chase" or
##            "follow", `prey` what it is
##   item     what a "core" job takes instead of a data core
##   wake     a "raid" job wakes these machines instead of blowing anything up
##   clock    a "defend" job runs to a clock, and the lights come on at the end
##   lone     a "convoy" is this one ship {name, model, word}
##   carry    what a nest's "egg" job carries out instead {name, model}
##   scene    a scene of its own (ground.gd ensure_mode())

const Gen := preload("res://src/onfoot/crew_gen.gd")
const Folk := preload("res://src/onfoot/folk.gd")

## People these stories send you to, made like SPECIAL. title: under the name;
## model: they are drawn as this instead (the Vharr); head: one of folk.gd's, for
## somebody who has a look already (Slake: stations/lair_deck.gd BOSS).
const PEOPLE := {
	"harrow": {"name": "Old Harrow", "title": "Clan cook, Bannerhold", "job": "cook", "out": "chef", "cloth": 11,
		"lk": {"head": "broad", "hair": "bald", "beard": "full", "brow": "heavy", "detail": "lines", "mouth": "smirk", "skin": 2, "hair_col": 7}},
	"slake": {"name": "Mother Slake", "title": "Mother of the Cinder Hand", "job": "cook", "out": "chef", "seed": 11, "cloth": 5, "head": "7"},
	"hessil": {"name": "Hessil the Echo", "title": "Keeper of the echo chamber", "job": "navigator", "model": "vx_vh_trader", "cloth": 0},
	"tansy": {"name": "Tansy Rowe", "title": "Kitchen hand", "job": "engineer", "rank": 1, "traits": ["quick", "brave"], "out": "overalls", "cloth": 7, "set": ["", "scav", "scav"],
		"lk": {"head": "slim", "hair": "bun", "mark": "freckles", "mouth": "smile", "skin": 7, "hair_col": 6}, "line": "Nineteen, and has kept four vats from exploding since she was fifteen."},
}

static func person(key: String) -> Dictionary:
	var d: Dictionary = PEOPLE[key]
	var c := Gen.base(str(d.name), "human", str(d.job), int(d.get("rank", 1)), (d.get("traits", []) as Array).duplicate(), Gen.rng_of("tale:" + key))
	c.cloth = int(d.cloth)
	c.line = str(d.get("line", ""))
	c.title = str(d.title)
	if d.has("model"):
		c.model = str(d.model)
	else:
		c.folk = Folk.make(str(d.out), int(d.get("seed", c.seed)), c.cloth)
		if d.has("head"):
			c.folk.head = str(d.head)
		c.lk = (d.get("lk", {}) as Dictionary).duplicate()
	if d.has("set"):
		c.set = {"helmet": d.set[0], "torso": d.set[1], "legs": d.set[2]}
	return c

const OWN := {
	"marlow": {
		"name": "The Same Stew Twice",
		"names": {},
		"steps": [{
			"name": "Ask Old Harrow",
			"ask": [["You know what I say. Forty years, and never the same stew twice. People think it's a boast. It isn't. I've been trying to make the same one again for thirty of them.", "There were two of us in that galley, on a freighter called the Kettledrum. I kept the log, she kept the book. One morning she was gone, and so was the book, and that stew with it."]],
			"more": ["She goes by Mother Slake now. You'll have heard of her. She has a kitchen of her own, and guards on it.", "I want to know where the Kettledrum ended up, because my half is still aboard. The only one who'd tell me is Harrow, who cooks for the Clans at Bannerhold. He ate that stew once. He cried."],
			"take": "Let's go and see Harrow",
			"yes": "Good. He'll be on the deck at {place}, near the lift to the hangars, pretending not to wait. Let me do the hugging.",
			"again": ["Harrow's still at Bannerhold, and I still don't know where the Kettledrum went. Shall we?"],
			"at": "meet", "type": "talk", "sys": "clan_hold", "npc": "harrow",
			"text": "{me} wants to know what became of the freighter Kettledrum. Dock at %s and ask Old Harrow, who cooks for the Clans",
			"brief": "He'll offer you something in a bowl. Say yes, then don't eat it.",
			"talk": [
				{"lines": ["Marlow! They told me you'd died. Twice. Sit down, there's a pot on. And this is your captain? Too thin. They're always too thin."], "say": ["We're looking for the Kettledrum", "What's in the pot?"]},
				{"lines": ["The Kettledrum. Well. She's a dead ship now, drifting off the Works, with some people living in her who'd shoot you for a tin of beans. Nobody has touched the galley. They're frightened of it, and they're right."], "say": ["And the book?"]},
				{"lines": ["Slake has the book. She cooks from it every night and it's never quite right, because the book only says how much. It was your log that said what, Marlow. She's been one half short for thirty years, the same as you.", "So fetch your half. Then you'll have something she wants, and she'll have to let you sit down."], "say": ["Thank you, Harrow"]}],
			"won": "One half short, the same as me. Thirty years, captain. We could have written a letter.",
			"lost": "Never mind. Harrow isn't going anywhere. He can't, with that knee.",
		}, {
			"name": "The Kettledrum",
			"ask": [["I've been thinking about that galley. The log's in the cold store, behind the flour. I hid it there because she never looked behind the flour. She said flour was dull.", "The people living aboard won't know what it is. They'll still mind us taking it."]],
			"more": ["It's a fat brown book, tied with string. There's a ring on the cover where I stood a mug on it every day for eleven years.", "I'll come in with you. I know which steps creak."],
			"take": "Let's fetch your log",
			"yes": "She's off {world}, in {system}. Mind your head in the galley. I never did.",
			"again": ["My log's still behind the flour. I'd like to try the Kettledrum again."],
			"at": "orbit", "type": "core", "sys": "abandoned_works", "foe": "bandit", "theme": "derelict", "place": ["The Kettledrum"], "item": {"name": "the galley log", "where": "The galley log is behind the flour in the cold store", "model": "vx_ct_log"},
			"text": "The Kettledrum is a dead freighter with squatters aboard. {me} hid the galley log in her cold store thirty years ago. Go in together and bring it out.",
			"brief": "Smell that? That's forty years of onions. We're home.",
			"won": "Every day we ever cooked, in my own handwriting. I was happy, look. You can tell from the capitals.",
			"lost": "They can keep the ship. They can't keep my log. Another time.",
		}, {
			"name": "Mother Slake's table",
			"ask": [["I sent word to Slake. I said I've got the log. She said come to supper. Just that. Come to supper.", "She'll let us in. It's the other direction I'm not sure about."]],
			"more": ["It's the real place, her Kitchens, over the Works. We walk through her cook line and sit down at her table like guests. When she has what she wants, we get up and go back to the ship.", "Bring something in your pocket. I'll bring a ladle."],
			"take": "Supper it is",
			"yes": "Put on a clean shirt. She notices. It's {place}, in {system}.",
			"again": ["We never did finish that supper. She says there's still a chair."],
			"at": "orbit", "type": "bounty", "sys": "abandoned_works", "foe": "bandit", "place": ["Slake's Kitchens"], "scene": "supper", "boss": "Mother Slake",
			"text": "Mother Slake has asked {me} to supper. Walk through her Kitchens to her table, sit down, and then get back to your ship. She may not want you to.",
			"brief": "Smile at everyone and don't touch the drums. Her table's at the far end, past the cook line.",
			"won": "She had it open at the page, captain. Our page. She'd been waiting for someone to tell her what.",
			"lost": "I've had worse suppers. Not many.",
		}],
		"end": ["Slake's sent a boy to the dock with a message. She says nobody has walked out of her Kitchens since she put the door in, and she's too old to be cross about it. We may have one thing off her shelf. One.", "There's my book. And there's Tansy, the youngest one in there, who held the gate for us and will be washing pots till she's sixty because of it. I know what I ought to say. I'd like you to say it."],
		"choice": [
			{"say": "Take your book back", "does": "Old Marlow cooks with a star more than anyone can", "after": ["It's all here. Her sums and my scribbles. Supper's at seven, captain, and it'll be the same one tomorrow. You've no idea how good that sounds."],
				"home": ["Same stew tonight. Same as last night. Listen to that, eh? Same stew.", "She wrote a note in the back of the book. It says 'more salt'. She was right."]},
			{"say": "Leave it. Fetch Tansy", "does": "Tansy Rowe, engineer, joins your crew for nothing", "after": ["I hoped you'd say that. A book's only a book. She's on her way up with one bag and a spanner nobody's going to ask about."],
				"home": ["Tansy asked me what's in it. I said I never know. She wrote that down.", "Never the same stew twice. I've decided it is a boast."]}],
	},
	"tock": {
		"name": "Nineteen Years Late",
		"names": {},
		"steps": [{
			"name": "The master clock",
			"ask": [["Captain. Tock has a confession. Tock takes clocks apart because Tock is looking for one that is right. There was one. It hung in the time office of the Works, and everybody was paid by it.", "The company fell down on a payday, nineteen years ago. The clock stopped at four minutes to. The wages are still in the vault. The vault is still waiting for the clock."]],
			"more": ["Four minutes, captain. Tock was the time office's machine. Tock should have been there, and Tock was under a desk.", "The clock was thrown out with the furniture. It is in pieces in a debris field. Tock knows every piece by name."],
			"take": "Let's go and find your clock",
			"yes": "It is off the rim of {world}, in {system}. Please cut gently. That is somebody's escapement.",
			"again": ["The clock is still in pieces. It has been in pieces for nineteen years, so it is not in a hurry. Tock is."],
			"at": "space", "type": "salvage", "sys": "abandoned_works", "sweep": true, "label": "MASTER CLOCK",
			"text": "The master clock of the Works was thrown out with the rubbish. It is off the rim of %s, in pieces. Cut them out of the debris for {me}",
			"brief": "There! That is the minute hand. Oh, it is bent. Tock can unbend it.",
			"won": "All of it. Even the little brass man who hits the bell. Hello, little man.",
			"lost": "It has waited this long. Tock will wait with it.",
		}, {
			"name": "The time office",
			"ask": [["Tock has put the clock back together. It ticks! But it will not talk to the vault from here. It has to hang on its own hook, in the time office, and three old machines there have to be awake to hear it.", "The power is out. There are others in there now, too. Not workers. The kind that broke and never stopped."]],
			"more": ["The three are called Punch, Stamp and Ledger. They were Tock's friends. They counted hours, and Tock kept the hour.", "You find them and press the button on the back. Tock will say the right thing to each."],
			"take": "Let's wake them up",
			"yes": "It is {place}, off {world}, in {system}. Bring a lamp. Tock is not afraid of the dark. Tock is only mentioning it.",
			"again": ["Punch, Stamp and Ledger are still asleep. Tock said we would come back."],
			"at": "orbit", "type": "raid", "sys": "abandoned_works", "foe": "machine", "theme": "facility", "place": ["The Time Office"], "wake": {"names": ["Punch", "Stamp", "Ledger"], "bots": ["vx_bot_rollo", "vx_bot_glim", "vx_bot_tink"]},
			"text": "The time office of the Works is dark, and broken machines walk it. {me} needs three old friends in there awake again before the clock can go back on its hook.",
			"brief": "It is exactly as Tock left it. Only darker. And with holes.",
			"won": "They asked Tock what time it was. Tock said, nearly.",
			"lost": "They have slept nineteen years. One more night is nothing. Tock will not think about it at all.",
		}, {
			"name": "Four minutes to",
			"ask": [["It is time. Tock means that exactly. The clock is on its hook and it says four minutes to. If Tock lets it go, it will run to the hour, and the vault will open, and the lights will come on, all of them, right across the Works.", "Everybody will see. The scavengers will see first."]],
			"more": ["Tock only needs the four minutes. They have to run in order. You cannot skip any. People have tried.", "Punch, Stamp and Ledger will help. They are not fighters, but they are very cross."],
			"take": "You'll have your four minutes",
			"yes": "The time office again. {place}, off {world}. Tock will wind it. You stand in front.",
			"again": ["It stopped again, at four minutes to. It always stops there. Tock would like to try once more."],
			"at": "orbit", "type": "defend", "sys": "abandoned_works", "foe": "bandit", "theme": "facility", "place": ["The Time Office"], "clock": 240.0, "wake": {"names": ["Punch", "Stamp", "Ledger"], "bots": ["vx_bot_rollo", "vx_bot_glim", "vx_bot_tink"]},
			"text": "The clock of the Works is back on its hook, four minutes to payday. Hold the time office with {me} until it strikes. Scavengers are on their way.",
			"brief": "Tock is letting go of the pendulum. Now. Four minutes, captain!",
			"won": "It struck! Did you hear? The little brass man hit the bell. It is payday. It is payday, captain!",
			"lost": "Four minutes to. Again. Tock is not upset. Tock is a machine. Please do not look at Tock.",
		}],
		"end": ["Tock has counted the vault. It is all there. Nineteen years of wages, in envelopes, with names on. The families still live in Lights-On. Some of the names are on the doors.", "But the company is dead, and a dead company cannot owe. Tock looked it up. If the clock is stopped again, now, the vault belongs to whoever has the key. Tock has the key. Tock does not want to be the one to say."],
		"choice": [
			{"say": "Pay them. Every envelope", "does": "Your ship is mended free at the Abandoned Works, for good", "after": ["Tock walked down the street and knocked on every door. One man read the date on his envelope and laughed until he had to sit down. They say your ship will never pay for a rivet at the Works again. Tock was on time, captain. Tock was only nineteen years late."],
				"home": ["Tock has stopped looking for a clock that is right. Tock has one.", "A lady in Lights-On sends Tock a card every payday. It has a cat on it."]},
			{"say": "Stop the clock. We keep it", "does": "The whole vault: {vault} CR", "after": ["Tock has stopped the clock. It says one minute past. That is the latest it has ever been. The envelopes were heavy. Tock took the names off first, and has kept them, in order."],
				"home": ["One minute past is also a time. Tock is getting used to it.", "Tock bought a very small clock with Tock's share. It is wrong. Tock likes it."]}],
	},
	"sparrow": {
		"name": "The Little Auk",
		"names": {"foe": ["Captain Orla Skene"]},
		"steps": [{
			"name": "Haddon's papers",
			"ask": [["You know I flew a freighter when I was eleven? The Little Auk. She was my mum's. Mum got ill halfway to Free Port and somebody had to land the thing, so I stood on a box.", "We lost her to a debt. Haddon Freight bought the debt. I was told she'd been scrapped, and yesterday I heard a Haddon pilot moan about the box. There's a box by the stick, he said. Keeps kicking it."]],
			"more": ["So she isn't scrap. He sold her on, and it'll be in the papers his haulers carry. All of them carry the lot. He's very organised.", "They won't stop and they won't chat. But if you sit right on one's tail for long enough I can read its papers off the beacon. No shooting. It's only some poor pilot doing his rounds."],
			"take": "I'll keep you close to it",
			"yes": "Ha! Right. There's one due off {world}, in {system}. They bolt when they're followed, so stick to it like jam.",
			"again": ["There's another Haddon run going out soon. I can still get those papers, if you can stay on its tail."],
			"at": "space", "type": "shadow", "sys": "free_port", "way": "chase", "prey": {"name": "Haddon hauler", "model": "vx_ship_percheron", "cls": "frigate"},
			"text": "A Haddon Freight hauler off %s is carrying papers that say who bought the Little Auk. Stay close behind it while {me} reads them. Don't fire on it",
			"brief": "There he goes! Get in behind him, close as you dare. I'm reading.",
			"won": "Got it. Oh, you are joking. He sold her to pirates. He sold my mum's ship to actual pirates.",
			"lost": "Lost him. That's all right. They run to a timetable, bless them.",
		}, {
			"name": "Don't scratch her",
			"ask": [["{foe}. That's who's got the Auk. She's put guns on her. Guns! She had a biscuit tin and a horn.", "She's working the lanes out of here. I know how the Auk flies, so I know where she'll be weakest. It's the port engine. It was always the port engine."]],
			"more": ["You can't blow her up. You can't even dent her much. Stop her, and then we go aboard and have the captain out.", "I'll be with you. I know where everything is, unless they've moved the kettle."],
			"take": "We'll get her back in one piece",
			"yes": "Port engine. Then the airlock. Then I'm going to be very rude to somebody. Off {world}, in {system}.",
			"again": ["She's still out there with guns on. Port engine, remember. Shall we have another go?"],
			"at": "space", "type": "jumpers", "sys": "free_port", "board": true, "cls": "corvette", "escorts": 2, "target": "{foe}", "model": "vx_ship_drover",
			"text": "{foe} is flying the Little Auk as a pirate ship off %s. Cripple her, go aboard with {me} and take the captain. Don't destroy her",
			"brief": "That's her! That's the Auk! Oh, look what they've done to her nose.",
			"won": "The box is still here. By the stick. It's still got my name on it.",
			"lost": "Don't be sorry. She's a tough old bird, the Auk. She'll keep.",
		}, {
			"name": "Bring her home",
			"ask": [["She's patched up enough to fly, just. One engine, no guns, and a hole where the kettle was. I'm taking her back to Free Port myself. On the box, if I have to.", "Skene's friends want her back. So I could do with somebody big next to me."]],
			"more": ["I'll be flying her, so I can't look behind me. You're my looking behind me.", "If she goes down I'll be in the pod before you can say told you so. But she won't."],
			"take": "I'll be right beside you",
			"yes": "I thought you'd say that. I've already filed the plan. Off {world}, all the way in. She's slow. She's so slow! It's wonderful.",
			"again": ["The Auk's back in her berth and none the worse. Fancy walking her home again?"],
			"at": "space", "type": "convoy", "sys": "free_port", "lone": {"name": "The Little Auk", "model": "vx_ship_drover", "word": "THE LITTLE AUK"},
			"text": "{me} is flying the Little Auk home off %s with one engine and no guns. Stay beside her and keep the pirates off",
			"brief": "Little Auk to big ship. I've always wanted to say that. Off we go.",
			"won": "Down. She's down! Same bay as when I was eleven. I didn't even need the box.",
			"lost": "I'm fine. I'm fine! She's spinning, but she's all there. They can tow her in and we'll go again.",
		}],
		"end": ["So. She's mine again. Haddon's man had to sign it over, and I made him use his good pen.", "Here's the thing. There's work for a small freighter out of Free Port. I could captain her. I'd fly for you, proper cut of every run, but I wouldn't be here. Or I sell her to someone who'll love her, and I stay in this seat, which I also love. I keep nearly deciding. You say."],
		"choice": [
			{"say": "Go and be a captain", "leaves": true, "does": "Sparrow leaves your crew, and the Little Auk pays you {haul} CR after every {every} minutes you play", "after": ["Oh, don't you dare look at me like that. I'll be on the radio every week, and you'll be sick of me. Captain Sparrow. No. Captain of the Little Auk. Thank you. Thank you for my ship."], "home": []},
			{"say": "Stay. Sell her well", "does": "The Little Auk sells for {sale} CR, and Sparrow stays", "after": ["Good. I hoped it'd be you who said it. She's gone to a family with a girl who asked what the box was for. I told her. Budge up, that's my seat."],
				"home": ["Got a picture of the Auk. They've painted her yellow. She suits it.", "I kept the box. It's under my chair. You never know."]}],
	},
	"gus": {
		"name": "Fern Hears Everything",
		"names": {},
		"steps": [{
			"name": "Something is following us",
			"ask": [["This'll sound daft. Fern's been leaning. Not to the window. Backwards. For three days she's leaned the same way, whichever way we turn, and last night I looked where she was looking.", "There's a ship out there. One of the Swarm's. It isn't attacking. It just comes along behind, like a dog."]],
			"more": ["I got her off a trader who said she came out of a wreck. I never asked which wreck. She was in a boot.", "I think we ought to turn round and follow it. Not too close, or it'll bolt. Not too far, or we'll lose it. Fern'll tell us which way."],
			"take": "Then we'll follow it back",
			"yes": "I'll put her by the forward window, so she can see. Well, not see. You know. It's off {world}, in {system}.",
			"again": ["She's leaning again. It's come back. Shall we see where it goes this time?"],
			"at": "space", "type": "shadow", "way": "follow", "prey": {"name": "Vharr scout", "model": "", "cls": "corvette"},
			"text": "A Vharr ship has been trailing you off %s, and Fern leans towards it. Follow it home with Gus: not too close, and don't lose it",
			"brief": "Steady. Hang back. Fern says left a bit. I know how that sounds.",
			"won": "It went to their Gate, and it stopped, and it waited for us. There's somebody there it wanted us to meet.",
			"lost": "It's gone. Fern's gone limp. She'll pick up. She always picks up.",
		}, {
			"name": "The one who repeats",
			"ask": [["I asked about. There's one at Vharr Gate who talks to people. Hessil the Echo. It says back whatever the Swarm hears, if you bring it a chart.", "I'd like to ask it about Fern. I don't like asking about her behind her back, so she's coming."]],
			"more": ["They let traders dock at the Gate. It's a bit like a customs house, if a customs house had a pulse.", "I'll do the talking. You stand there and look like a captain."],
			"take": "Let's ask it",
			"yes": "Right you are. I'll wash her leaves. It's {place}, and Hessil waits by the lift to the hangars.",
			"again": ["I still want to ask Hessil. I've got the chart rolled up and everything."],
			"at": "meet", "type": "talk", "sys": "vharr_gate", "npc": "hessil",
			"text": "Gus wants to ask Hessil the Echo why the Swarm is following a fern. Dock at %s and hear what it says",
			"brief": "Don't mind the walls. They do that.",
			"talk": [
				{"lines": ["You have brought the small green one. She has been loud. She has been loud for years. She says: kettle. She says: spanner. She says: Gus, Gus, Gus."], "say": ["She's a fern", "You can hear her?"]},
				{"lines": ["All of us can hear her. She was cut from the listening bed, where I was grown. What stands near her, the bed hears. It has heard every breakfast on your ship. It does not understand breakfast."], "say": ["Is she in danger?"]},
				{"lines": ["The bed wants her back. I was grown to repeat, so I repeat it: they have already come for her. While you stand here. I am sorry. That last part was mine."], "say": ["Where have they taken her?"]},
				{"lines": ["To a nest not far from here. They will not hurt her. They will plant her, and she will be everyone. Go quietly. She will hear you coming, and she will not tell."], "say": ["We're going to get her"]}],
			"won": "Her pot's empty. Captain, her pot's empty. They've been aboard, and they've wiped their feet.",
			"lost": "We'll go back to the Gate another day.",
		}, {
			"name": "Fetch Fern home",
			"ask": [["I've got the empty pot in my bunk. I know what she is. I don't care. She's been on every ship I ever worked. She's heard me cry about a gearbox.", "Hessil sent the way to the nest. It didn't ask for a chart. We go in quiet, we pick her up, and we come home."]],
			"more": ["She'll be in the royal chamber. That's where they put the good ones. There'll be eggs, so walk soft and shoot late.", "I'll carry the pot. You carry her."],
			"take": "Nobody plants Fern",
			"yes": "Thank you. {place}, off {world}, in {system}. I've brought her watering can. It's mostly for me.",
			"again": ["She's still in there, captain. The pot's still empty. When you're ready."],
			"at": "orbit", "type": "nest", "sv": "egg", "foe": "husk", "place": ["The Listening Bed"], "carry": {"name": "Fern", "model": "vx_ct_fern"},
			"text": "The Swarm has taken Fern to a nest called {place}. Go in with Gus, quietly, and carry her out.",
			"brief": "Walk soft. She knows we're here. I can feel it, same as you'd feel someone smile.",
			"won": "There you are. There you are, girl. Mind her fronds, captain, she's had a day.",
			"lost": "She'll hang on. She once went four months without water, and that was my fault as well.",
		}],
		"end": ["She's back in her pot. New leaf already. Hessil's been on, in a manner of speaking. She twitched, and I wrote it down.", "It works both ways, see. If we leave her as she is, Hessil can hear us, and we can hear Hessil. It says it'd warn us when their patrols are about. Or there's a drop of something I can put in her water, and she'd stop listening. She'd be a fern. Just ours. I can't pick, captain. I'm too fond."],
		"choice": [
			{"say": "Leave the line open", "does": "Hessil warns you: half the ambushes on your way never happen, and Swarm ships notice you later", "after": ["Then I'll say good night to the both of them. She's leaning again, look. Just a bit. That one means hello."],
				"home": ["Fern says there's nothing about. Well, she's drooping to port. Same thing.", "I read Hessil the news of an evening. It likes the weather best."]},
			{"say": "Let her be a fern", "does": "Everybody aboard feels at home twice as fast, for good", "after": ["Right. Down the hatch, girl. There. She's gone quiet. D'you know, I think she looks relieved. I've put her on the table where everyone can see her. It looks like a home, with a plant on the table."],
				"home": ["She's a fern. Best one I ever met.", "People keep watering her when I'm not looking. She'll drown. It's lovely."]}],
	},
}
