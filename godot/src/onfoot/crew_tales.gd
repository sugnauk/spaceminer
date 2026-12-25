extends RefCounted
## The stories of the people in your crew: what crew_bonds.gd tells and plays.
##
## TRADE: one for each job, for anyone you hire. The names in it (`names`) and
## which way they bring it up (`ask`) come from the person's own seed, so two
## gunners don't tell you the same thing in the same words.
##
## A story: name, names {word: [picks]} filled in wherever {word} stands ({me}
## is the one telling it, {place}, {world} and {system} where the mission is),
## steps, end (what they say when it is over), thanks (your answer), home (what
## they say about the place afterwards, as Family).
##
## A step is a mission and the talk before it:
##   ask    [[lines], ...] ways to bring it up, one is picked
##   more   the lines for "Tell me more"
##   take   your yes; yes: what they say to that
##   again  how they bring it up after it went wrong or was called off
##   at     "orbit" (a station or cave in space), "city", "space" (jobs.gd), or a
##          list of landing site kinds
##   type   ground.gd TYPES or SURFACE_TYPES, or a jobs.gd kind
##   text   the card. In space it has one %s, for the place
##   brief  over the radio as you set out; won, lost: as it ends
##   works  on foot, they have something to do there and you guard them (escort)
## and what the type itself takes: foe, place, boss, alpha, target, cls, escorts,
## board, thing (what the dead satellites are called), who.

const TRADE := {
	"pilot": {
		"name": "The One That Got Away",
		"names": {"ship": ["Little Wren", "Tin Whistle", "Second Breakfast", "Dandelion", "Paper Boat", "Good Intentions"], "foe": ["Marrick Stroud", "Dela Crane", "Silas Overy", "Wim Tarker", "Posy Lagrange", "Hob Ketteridge"]},
		"steps": [{
			"name": "Get her back",
			"ask": [
				["Have you got a minute? I had a ship once. The {ship}. Small, slow, pulled to the left. I'd have flown her until one of us fell apart.", "{foe} took her off me at a mooring, two years ago. Last night I saw her on the traffic list. She's been sold to the breakers at Splitrock."],
				["There's something I never told you, because it makes me look a fool. I lost a ship. Not in a fight. I went out for noodles, and when I came back {foe} was waving at me from the bridge.", "The {ship}, she's called. I've just found out where she's going. Splitrock. They'll cut her up for plate."]],
			"more": ["She isn't worth anything. The heating's broken and something lives in the vents. But I learned to fly in her, and I'm the only one who knows how to get her out of a spin.", "You'd have to stop her without breaking her. Then I'll come aboard with you and do the talking. Or the shouting."],
			"take": "Let's go and get her",
			"yes": "You mean it? Right. Right! She's off the rim of {world}, in {system}. Shoot the engines, please, and nothing else. I'll be in the airlock, practising what to say.",
			"again": ["She's still out there, the {ship}. The breakers are slow payers, so {foe} is still waiting for the money. We could try again."],
			"at": "space", "type": "jumpers", "board": true, "cls": "corvette", "escorts": 1, "target": "{foe}",
			"text": "{foe} stole the {ship} from {me}, and is taking her to the breakers by way of %s. Cripple her, board her and take the captain. Don't destroy her",
			"brief": "That's her. Oh, what have they painted her for? Engines only, please!",
			"won": "She still smells the same. I've got her, captain. I've got her. See you at the table.",
			"lost": "No. No, it's all right. She's quicker than she looks. I taught her that.",
		}],
		"end": ["I've found the {ship} a berth at a little yard I know, where she can sit in the sun. I went to say goodbye to her, and I couldn't think what I was sad about. I've got a ship.", "This one, I mean. If it's all the same to you, I'd like to stop reading other people's job adverts."],
		"thanks": "Hands off my adverts, then",
		"home": ["I wrote to the yard. They say the {ship} has a cat now.", "She doesn't pull to the left at all, this one. I nearly miss it.", "If you ever want to know how to get out of a spin, ask me before you're in one."]},
	"gunner": {
		"name": "Left on the Dock",
		"names": {"foe": ["Captain Orsolo", "Captain Hesper Mayne", "Captain Dunstan Rook", "Captain Ilse Farrant", "Captain Brody Kane", "Captain Yevna Marsh"], "old": ["Tolland Ring", "Dock Nine", "the Anselm yards", "Harrow Station", "Saint Odo's", "the Low Moorings"]},
		"steps": [{
			"name": "The captain who left",
			"ask": [
				["You'll have noticed I always sit facing the door. There's a reason. I had a captain before you. {foe}. It went wrong at {old}, and the last thing I saw was our ship leaving. I was still on the dock.", "There were four of us. I'm the one who walked off it. And I've just heard where {foe} is hiding."],
				["Somebody bought me a drink last week and told me about a brave captain who got away from {old} without losing a soul. {foe}, they said.", "I was there. I'm one of the souls. There were three more, and they didn't walk off that dock. I know where {foe} is now, captain."]],
			"more": ["I don't want money, and I don't want an apology. I want {foe} to look round and see who's come through the door.", "There'll be guns in there. That's all right. I've had years to practise."],
			"take": "We'll go through that door together",
			"yes": "Thank you. I'd have gone alone, you know, and I don't think I'd have come back. It's {place}, a hole in a rock off {world}, in {system}. I'll bring the ammunition.",
			"again": ["{foe} is still sitting in that hole, telling people about {old}. I'd like another go at that door. When you're ready."],
			"at": "orbit", "type": "bounty", "foe": "bandit", "boss": "{foe}", "place": ["Lantern Hole", "The Snug", "Cold Pocket", "Second Cellar", "The Long Drop", "Magpie Rock"],
			"text": "{foe} left four gunners behind at {old} to save a ship, and {me} was one of them. Go into {place} together and take the captain down.",
			"brief": "I'll be right beside you. If I go quiet, I'm counting, that's all.",
			"won": "That's that, then. Three names I can stop reading out at night. Let's go home.",
			"lost": "We're out, and we're both walking. I've had worse days on worse docks.",
		}],
		"end": ["I slept last night. All of it, in one go. I woke up and thought the alarm must have broken.", "You didn't leave that place until I was through the hatch. I was counting. So I'll tell you something: if this ship ever goes down, I'm not getting off it before you do."],
		"thanks": "Then let's not go down",
		"home": ["I sat with my back to the door today. Whole meal. Didn't think about it till pudding.", "Somebody asked me who my captain was. I went on a bit, they said.", "Three of them I'd have liked you to meet. They'd have cheated you at cards."]},
	"engineer": {
		"name": "First of the Line",
		"names": {"ship": ["Marchioness", "Old Faithful", "Perpetua", "Bright Idea", "Lady Agnes", "Number One"], "foe": ["the foreman", "old Prosser", "the shift boss"]},
		"steps": [{
			"name": "Back to front",
			"ask": [
				["Do you know how many ships I've worked on? Nor do I. But I know which was the first. The {ship}. I was the new apprentice, and I signed off a relay I knew wasn't right. It was late, and I was scared of {foe}.", "She lost all her power a year later. Everybody got off. But last week her beacon came on by itself, captain. Something in there still wants to go."],
				["I keep a list of everything I've ever mended. Eleven pages. The first line says {ship}, and then a question mark.", "I put her main relay in back to front, and I was too frightened of {foe} to say so. She's drifting out there now with squatters aboard. I'd very much like to cross out that question mark."]],
			"more": ["I need a few minutes at the main relay. The trouble is who's moved in. They won't care for visitors.", "So I'll have my head in a cupboard, and somebody would have to stand behind me and mean it."],
			"take": "You mend, I'll stand guard",
			"yes": "Best offer I've had all year. She's off {world}, in {system}. Stay close, and if you hear bad words, that's normal. If I go quiet, that's when you worry.",
			"again": ["That question mark's still there, on page one. I've sharpened the pencil. Another go at the {ship}?"],
			"at": "orbit", "type": "escort", "works": true, "foe": "bandit", "place": ["{ship}"],
			"text": "The {ship} was the first ship {me} ever worked on, and her relay is still in back to front. Armed squatters live aboard her now. Lead {me} to the relay, hold them off, and walk back out together.",
			"brief": "That's my old handwriting on the wall. Don't read it. The relay's further in. Stay close!",
			"won": "Listen to that. No, listen. That's what she should have sounded like all along.",
			"lost": "I'm all right. Bruised. It's the relay that isn't. We'll need another run at it.",
		}],
		"end": ["They've put the {ship} back on the registry. Ferry work. Somebody's granny is going to work on her tomorrow and won't notice a thing, and that's the best thing anyone can say about an engineer.", "I've crossed out the question mark. And I've started a new page. It's got your ship at the top."],
		"thanks": "Try to keep it to one page",
		"home": ["I passed the {ship} on the scanner. On time, too. I waved.", "I signed off this whole ship last night. Every relay. And I'd do it again with {foe} watching.", "Page twelve. All of it's you. You are very hard on a ship, captain."]},
	"medic": {
		"name": "The One We Left",
		"names": {"foe": ["Anders Pell", "Rosalind Teague", "Corporal Imani", "Little Jory Moss", "Bettany Shore", "Emeric Vane"], "old": ["a survey boat", "a colony ship", "a mapping crew", "a relief ship"]},
		"steps": [{
			"name": "Medicine, late",
			"ask": [
				["I'm going to say this quickly. Before you, I was the doctor on {old}. There was a fever, and we had medicine for all of us but one. Somebody had to say who. It was me who said it.", "{foe} said not to worry, and that somebody had to mind the beacon anyway. This morning I heard that beacon. There's still a voice on it, captain. It's reading out its own temperature, the way I showed it."],
				["You asked me once why I count the medpens every night. We ran out, that's why. On {old}. One short.", "We left {foe} behind with a beacon and a promise. I've been listening to that beacon ever since, and last night it was {foe}, asking if it was still our turn to call."]],
			"more": ["The medicine's in my bag. It's been in my bag the whole time. I just never had a captain I thought would turn round.", "There'll be scavengers at the wreck by now. They heard the beacon too. And {foe} won't be able to run."],
			"take": "We're turning round",
			"yes": "I'd packed. I'm sorry, I'd already packed. They came down at {place}, on {world}, in {system}. Go gently on the landing. I'd like to be able to use my hands.",
			"again": ["I heard the beacon again. Slower, but it's still going. We could still be in time, if we went now."],
			"at": ["crash"], "type": "rescue", "foe": "",
			"text": "{me} left {foe} behind at {place}, on {world}, with a fever and a beacon. The medicine is years late, and scavengers are closing in on the wreck. Land together, reach {foe} and walk them back to your ship.",
			"brief": "I can hear the beacon from here. I'm coming, I'm coming. Mind the scavengers, captain.",
			"won": "Temperature's down already. Do you know what the first words were? \"You're late.\" I've never been so pleased to be told off.",
			"lost": "They're still breathing. I could hear it on the beacon. We'll go back. We have to go back.",
		}],
		"end": ["{foe} is home. Sitting up, eating soup, complaining about the soup. I got a card. It just says \"Next time bring two\".", "I've been a doctor on six ships, captain. I always kept my bag packed. I unpacked it this morning. It turns out there was a jumper at the bottom."],
		"thanks": "It suits you",
		"home": ["{foe} sends you a jar of something. I tested it. It's jam.", "I only counted the medpens once last night.", "Six ships I've sailed on, and this is the first where I know where the good mugs are."]},
	"cook": {
		"name": "The Proper Recipe",
		"names": {"dish": ["dumplings", "Sunday stew", "fish pie", "green curry", "bean soup", "honey bread"], "herb": ["moonsage", "bitter nettle", "blue thyme", "wild ginger", "smoke basil", "pepperwort"], "foe": ["my gran", "my old mum", "my aunt", "my grandad"], "beast": ["Old Butterball", "The Dinner Guest", "Auntie Maud", "Second Helpings", "Greedy Tom", "The Head Gardener"]},
		"steps": [{
			"name": "What it's missing",
			"ask": [
				["Sit down. Taste this. No, don't be polite. It's brown, isn't it? It tastes of brown. When {foe} made {dish}, people cried. I've been at it for eleven years, and nobody has cried once.", "It's the {herb}. What they sell on stations is dried grass with a nice label. The real thing only grows wild. And there is one small difficulty, which isn't small."],
				["I've got a confession about the {dish}. It isn't right. You've all been very kind about it, and it isn't right.", "{foe} wrote the recipe out for me, and at the bottom it says \"{herb}, fresh, and mind the you-know-what\". I've finally found out what the you-know-what is."]],
			"more": ["It's big, it's called {beast}, and it eats {herb}. All of it. It's been sitting on the last good patch for years.", "It must taste wonderful by now. I'd like a bunch of the one, and I wouldn't say no to a steak of the other."],
			"take": "I'll bring the forks",
			"yes": "Ha! I'll bring the big pot. It's at {place}, on {world}, in {system}. If it charges, get out of the way, and don't let it tread on the {herb}.",
			"again": ["We had brown for supper again. I saw your face. {beast} is still out there, eating my {herb}. Shall we?"],
			"at": ["camp", "crash", "ore", "cave"], "type": "hunt", "foe": "", "alpha": "{beast}",
			"text": "Real {herb} grows wild at {place}, on {world}, and {me} needs it for the {dish}. {beast} eats it, and doesn't share. Land together, track it down and kill it.",
			"brief": "Smell that? That's {herb}. That's the real thing! Oh. And that will be {beast}.",
			"won": "Got it! A whole armful. Don't let anybody talk to me for four hours.",
			"lost": "It sat on it. It looked right at me, and it sat on it.",
		}],
		"end": ["Go on, then. One spoon. ... You're crying. You are! Look at you! Eleven years!", "I've written it all down again, with a page for the you-know-what. {foe} left that book to me, and I never knew who I'd leave it to. It can live here, in this galley. If I can."],
		"thanks": "As long as there's {dish}",
		"home": ["Two sorts of {dish} tonight. The good sort, and the sort for guests.", "I've got {herb} growing behind the water tank. Nobody tell {beast}'s cousins.", "Somebody cried at supper again. I'm not made of stone, I went and got them seconds."]},
	"navigator": {
		"name": "The Short Way",
		"names": {"foe": ["Professor Halloran", "Old Miss Ferrow", "Captain Ito", "Dr Amsel", "Mother Corrigan", "Tobias Quill"], "road": ["Halfpenny Road", "Swallow's Way", "The Needle", "Lamplight Passage", "The Back Stair", "Milk Run"]},
		"steps": [{
			"name": "Lights along the road",
			"ask": [
				["There's a line on my chart that isn't on anybody else's. {foe} drew it. {road}, through the dust, with beacons all along it. They called it a drinker's line, and laughed {foe} out of the guild.", "I've found the first beacon, captain. It's stone dead, and it is exactly where the line says."],
				["Can I show you something? You're not allowed to laugh. That's {road}. Three days off the long haul, if it's there. {foe} swore it was, right up to the end, and nobody would go and look.", "I went and looked. On the scanner, on my night watches. There's a dead beacon on it. Then another one. All in a row."]],
			"more": ["If the beacons were lit, anybody could fly it and see for themselves. I only have to wake them.", "But scavengers have been pulling them to bits for years, and they won't like it. You'd hold the ship beside each one, and keep them off me."],
			"take": "Let's light it up",
			"yes": "I've waited a long time for somebody to say that. The first of them is off the rim of {world}, in {system}. I know the way. Obviously.",
			"again": ["{road} is still dark. I had another look last night. They're all still there, in their row. Shall we try again?"],
			"at": "space", "type": "repair", "thing": "beacon",
			"text": "{road} is an old passage past the rim of %s that nobody believes in, and its beacons are dead. Stop beside each one while {me} lights it, and keep the scavengers off, to prove {foe} right",
			"brief": "There. Do you see it? No, nor does anybody. That's rather the point. Take us alongside.",
			"won": "Look behind us. Look at that! A road. It was always a road.",
			"lost": "They've broken one. I can mend one. I've waited this long.",
		}],
		"end": ["It's on the guild's new chart. {road}, first recorded by {foe}. They asked who proved it, and I gave them this ship's name. I hope you don't mind being in small print.", "They offered me a chair, too. At the guild, with a window. I looked at it. It doesn't go anywhere."],
		"thanks": "You'd be bored by lunch",
		"home": ["Eleven ships came down {road} yesterday. I've stopped counting. I haven't really.", "The guild wrote again about that chair. I'm using the letter as a bookmark.", "I put a star on my chart where this table is. It moves, so I have to rub it out a lot."]},
	"trader": {
		"name": "Return to Sender",
		"names": {"foe": ["Lucan Ferris", "Tamsin Ferris", "Mortimer Bly", "Cordelia Bly", "Jasper Coombe", "Hettie Coombe"], "crate": ["fever medicine for a children's ward", "spare parts for a water plant", "seed corn for a whole valley", "new lungs for a miners' hospital", "winter coats for two hundred", "school books for six moons"]},
		"steps": [{
			"name": "The wrong {foe}",
			"ask": [
				["I've never lost a crate. People say that and mean they've stopped counting. I mean it. Except for one.", "It was {crate}. The label said {foe}, so I gave it to {foe}. It turns out there are two. One of them was waiting for it. The other one signed for it, and has been selling it off a bit at a time ever since."],
				["Do you know what this is? It's a delivery note. Six years old. It says {crate}, and it's got a signature, and the signature is a lie.", "I handed it to the wrong {foe}. I looked a thief in the eye and I said \"mind your back, it's heavy\". I've never told anybody that."]],
			"more": ["The wrong {foe} lives in the city now, very nicely, and still has half of that crate. I've seen the adverts.", "They'll run. They always run, that sort, it's how they stay so slim. I'm not as quick as I was. You are."],
			"take": "Let's go and get a signature",
			"yes": "Oh, I am going to enjoy this. {place}, on {world}, in {system}. Look for the orange racing jacket. I'll bring the delivery note.",
			"again": ["The wrong {foe} put another advert out this morning. \"Nearly new\", it says. I've still got the delivery note in my pocket."],
			"at": "city", "type": "chase", "foe": "bandit", "who": "{foe}",
			"text": "Six years ago {me} handed {crate} to the wrong {foe}, who lives in {place} now on what it fetched. They'll run at the sight of you. Catch them before they're out of town. Alive and unhurt pays best.",
			"brief": "Orange jacket, by the market. Look, they're even wearing it on a hot day. Off you go. I'll guard the ship. No I won't, I'm coming.",
			"won": "Got it all back, near enough. And I made them carry it. \"Mind your back,\" I said. \"It's heavy.\"",
			"lost": "Gone. In my day you'd at least get a wave.",
		}],
		"end": ["The crate's where it was meant to go. Six years late. I took it myself, and the right {foe} looked at the note, and looked at me, and said \"I'd given up on you\". I said so had I.", "So that's every crate delivered. I always told myself that when I'd done that, I'd stop and see where I was. Well, I've stopped. I'm here."],
		"thanks": "Sign here, then",
		"home": ["Never lost a crate. You can put that on the side of the ship.", "The right {foe} sent a thank-you card. I've filed it under valuables.", "I had a dream that somebody else was doing your books. Horrible. Woke up shouting."]},
}
