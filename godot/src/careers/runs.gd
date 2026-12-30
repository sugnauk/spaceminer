extends RefCounted
## Linked runs (mission overhaul stage 3, Dec 2026). Reached as g.runs. A run
## is three jobs from one person, then a fight with a named boss
## (onfoot/bosses.gd). How each job goes changes the next one and the fight.
##
##  * A contact calls on the radio once you have done enough on-foot work and
##    you are in the boss's region. The run is then a card in the Contracts
##    app (entries(), drawn by ui/run_card.gd): the next job is shown, the
##    ones after it are blank. You start each job from the card, whenever you
##    like. One run at a time; dropping one puts it back to "called".
##  * A job is an ordinary contract with `run` (a RUNS key) and `run_step` on
##    it: on foot, on a planet or in a city through ground.gd's one slot, in
##    space through jobs.gd. ground.gd, economy.gd, jobs.gd and dilemmas.gd
##    tell on_ground() / on_space() how it ended, and put_back() when you
##    abandoned it. A failed or skipped job costs its pay and what it would
##    have given you; the run goes on.
##  * What is kept of each job (r.res): ok, heat (-1 nobody noticed you, 0, 1
##    the whole place did), alive (you took someone alive), letgo (who you let
##    walk). effects() turns them into what waits at the end, arm() writes
##    that on the boss's contract as run_fx, and stations/site_run.gd plays it.
##  * Finishing pays half of what the jobs paid, once more, and leaves you the
##    contact (PERKS).
##
## State, S.runs (store): runs {key: {state "called" | "on" | "done", step,
## home, seed, at [a place per job], res, job {kind, id}, paid}}, next (when
## somebody may call again).

const COL := Color("#ffce69")
const STEPS := 3
const CALL_EVERY := 3.0          # s between looks at who could call
const CALL_GAP := 420.0          # s between two calls
const BONUS := 0.5               # of what the jobs paid, on finishing
const QUIET := 0.4               # share of the guards who saw you, or fewer: nobody noticed
const LOUD := 0.8                # or more: everybody did
const GUARDS := 0.25             # fewer (or more) guards at the end per quiet (or loud) job
const GUARDS_MAX := 0.5
const WEAK := 0.85               # the boss's health when somebody told you where to hit
const HUNT_MIN := 2.0            # payscale minutes a hunter sent after you asks for

## who: a PEOPLE key. help: [the job it comes from, "ok" | "alive" | "quiet",
## what it does (site_run.gd), the card's line]. call, take, last, end: what
## the contact says when they ring, when you say yes, before the boss and after.
## voice: how they take each kind of result. sour: {story flag: another call}.
## war: the call when you are at war with their side. Without it they don't ring.
## spoil (help "spoil"): {move, note, say, at}: the first time the boss tries
## that move it goes wrong and leaves them open, and they never try it again
## (onfoot/duel.gd). at: s into it, else just before it does anything.
##
## A job: at "orbit" (a station or cave in space), "city", "space" (jobs.gd)
## or a list of landing site kinds; type (ground.gd TYPES, DEEP_TYPES,
## SURFACE_TYPES, or a jobs.gd kind); sv: which of the type's variations;
## place: names to pick from, for a place of the run's own; illegal: the law
## minds; alpha: the animal a hunt is after. sneak: whether being seen counts. alive: what counts as
## taking someone alive ("caught" a runner, a ship's "captain", an "offer"
## you answered, or "ok": getting them there). dil: the offer you will get.
const RUNS := {
	"ivy": {"who": "sorrel", "name": "The Grave Robber", "help": [2, "ok", "map", "The archivists drew you a map: nobody waits in her side tunnels"],
		"call": "Pilot. Ivy Sorrow has been digging up the Veil's dead and selling what she finds, and now she has taken three of my archivists. I need someone who can follow a thread. Interested?",
		"take": "Good. She sells through a buyer in the city. Start there.",
		"last": "That's everyone who stood between you and her. She's gone to ground in the caves. Finish it.",
		"end": "It's done, then. The dead can lie still. You'll find our clients pay you a little better from now on.",
		"voice": {"quiet": "And nobody knows you were there. Beautifully done.", "loud": "I heard about it before you called. So will she.", "alive": "Alive! They're already talking. That will help.",
			"letgo": "You let them go. I hope you know what you're doing.", "failed": "That door is shut, then. We carry on without it."},
		"steps": [
			{"name": "Follow her buyer", "at": "city", "type": "tail", "foe": "bandit", "sneak": true,
				"desc": "Ivy Sorrow's buyer is shopping for her in %s. Pick them out of the market crowd, follow them without being seen, and record who they meet.",
				"brief": "Her buyer doesn't know your face. Keep it that way.", "won": "The recording names a dead station. Her diggers are living on it."},
			{"name": "Clear her diggers out", "at": "orbit", "type": "clear", "theme": "derelict", "foe": "bandit", "alive": "offer", "dil": "yield", "who": "Ivy's foreman",
				"place": ["Saint Corvin", "The Ossuary", "Lamplight Ring"],
				"desc": "Ivy Sorrow's diggers sleep at %s, a dead station with the graves already emptied. Clear them out. Some of them may know where she keeps her prisoners.",
				"brief": "They're diggers, not soldiers. If they lay down their arms, one of them might talk.", "won": "Her camp books were still there. My people are in a cave, alive."},
			{"name": "Free the archivists", "at": "orbit", "type": "hostage", "theme": "cave", "foe": "bandit", "sneak": true, "place": ["The Reading Room", "Candle Deep", "The Long Shelf"],
				"desc": "Three weeks underground at %s, sorting stolen relics for Ivy Sorrow. Cut the archivists loose and walk them out alive.",
				"brief": "Go softly. She'll kill them before she loses them.", "won": "They're safe. And they have been drawing maps of her tunnels the whole time."}]},
	"dax": {"who": "dunne", "name": "The Unpaid Toll", "help": [1, "alive", "lights", "His captain told you how to turn the lights on: the power is up and the turrets sleep"],
		"call": "Warden-General Dunne. Dax Hollow has taken nine ships out of my Narrows this season. My wardens fly in formation and he can smell it. You don't. Want the work?",
		"take": "He's after a convoy leaving today. Be beside it when he comes.",
		"last": "He has nothing left but the ship he's standing on. Go and collect.",
		"end": "Nine ships, paid in full. My gates are open to you, pilot. No toll. Not ever.",
		"voice": {"quiet": "Not one alarm. I've wardens who could learn from you.", "loud": "They heard you three systems over. Expect him to be ready.", "alive": "A prisoner. Good. I like a man who can still answer questions.",
			"letgo": "You let them walk out of my Narrows? On your head, then.", "failed": "We lost that one. He'll be laughing. Let's stop him laughing."},
		"steps": [
			{"name": "Guard the freighters", "at": "space", "type": "convoy", "text": "Dax Hollow is hunting a convoy of %d freighters. Fly with it out to the rim of %s: %d must get through",
				"brief": "He takes the slowest one first. Stay close.", "won": "They're through. One of his raiders limped home, and we followed it to his second ship."},
			{"name": "Board his second ship", "at": "space", "type": "jumpers", "board": true, "cls": "corvette", "escorts": 1, "target": "Lio Sant", "alive": "captain",
				"text": "Dax Hollow's second ship, under Lio Sant, is waiting off the rim of %s. Cripple it, board it and take the captain",
				"brief": "Cripple it, don't burst it. Lio Sant knows how Dax rigs a dead ship. I want that captain breathing.", "won": "That's his second ship gone. And its log says where he left his last prize, with the crew still in it."},
			{"name": "Rescue the crew", "at": "orbit", "type": "rescue", "theme": "derelict", "foe": "bandit", "sneak": true, "place": ["The Good Penny", "Marigold Ann", "The Fair Copy"],
				"desc": "Dax Hollow stripped the %s and left her crew aboard with his men. Reach them and get them out.",
				"brief": "There are people in there who paid their toll. Bring them home.", "won": "Every one of them accounted for. Now we know the inside of his kind of ship."}]},
	"tinman": {"who": "kell", "name": "Melting Down the Tinman", "help": [0, "ok", "charge", "The yard cut you a charge: your first grenade on him cracks his plate"],
		"call": "Kell, at the Foundry. The Tinman melts down my yards and sells me back the scrap. I'd go myself, but I'm told I'm needed here. You look like you can hold a door. Yes?",
		"sour": {"keelyard_sold": "Kell. You sold my press plans, and I've not forgotten. But the Tinman is melting down my yards, and you're the one who can hold a door. Do this and we're even. Not friends. Even."},
		"take": "His raiders are on their way to one of my yards right now. Hold it.",
		"last": "No ships, no buyer, no friends. Just him and that plate. Go and open him up.",
		"end": "Ha! I heard it from here. You need anything in Clan space, it's cheaper for you now. My word on it.",
		"voice": {"quiet": "Quiet as a cold forge. I like that.", "loud": "You made enough noise to wake the dead furnaces. He knows you're coming.", "alive": "Still breathing? Good. I've some questions about my steel.",
			"letgo": "You let them run. In my yard we'd call that slag.", "failed": "That one cracked. Never mind. We cast it again."},
		"steps": [
			{"name": "Hold the yard", "at": "orbit", "type": "defend", "foe": "rust", "place": ["Yard Eleven", "The Old Anvil", "Hammerfall"],
				"desc": "The Tinman's raiders are coming for the steel at %s. Hold the yard through every wave.",
				"brief": "Hold the door. My welders will do something for you if they live.", "won": "The yard's standing. They've cut you a charge for thick plate. Now, his buyer."},
			{"name": "Run down his buyer", "at": "city", "type": "chase", "foe": "rust", "alive": "caught", "who": "The scrap buyer",
				"desc": "The Tinman's scrap buyer is in %s with a bag of receipts, and will run at the sight of you. Catch them before they're out of town. Alive, they can tell you where his plate is thin.",
				"brief": "Fast little thing. Don't shoot, I want to talk to them.", "won": "Got the receipts. He has ships on the rim, watching the way to his bunker."},
			{"name": "Break his guard ships", "at": "space", "type": "jumpers", "escorts": 2, "target": "Old Rivet", "text": "Old Rivet's ships guard the way to the Tinman's bunker, on the outer rim of %s. Break them",
				"brief": "Bolted-together junk, most of it. Hit it until it stops.", "won": "The way's open. He's alone in there with his scrap."}]},
	"vesna": {"who": "merriweather", "name": "The Turncoat Scout", "help": [2, "quiet", "asleep", "Nobody raised the alarm: she'll be asleep. Stay quiet"],
		"call": "Joss Merriweather, for the Gulf Pact. A scout called Sanna Kroll sold our roads to raiders, and folk died on them. She sees everyone coming. I'm hoping she hasn't seen you. Will you help us?",
		"take": "Bless you. There's a ship down with our road maps in it. She wants them too, so hurry.",
		"last": "No maps, no scout, and a witness on the train. She's camped for the night. Go gently, or go loaded.",
		"end": "The roads are quiet tonight. When you fly against pirates, look beside you. One of ours will be there.",
		"voice": {"quiet": "Like you were never there. My grandmother hunted like that.", "loud": "Half the Gulf saw those lights. She'll have her rifles out.", "alive": "Alive, and willing to say so out loud. That's worth more than a bullet.",
			"letgo": "You showed mercy. It comes back, one way or the other.", "failed": "Well. The weather turns. On to the next."},
		"steps": [
			{"name": "Reach the crash first", "at": ["crash"], "type": "salvage", "twist": "rival", "foe": "",
				"desc": "The Gulf Pact's survey ship is down at %s on %s with their road maps in its black box. Cut the box and two parts out before Sanna Kroll's crew does.",
				"brief": "She'll have a crew on the way. Get the box first.", "won": "Our roads are safe. And someone who used to carry her messages wants to talk."},
			{"name": "Walk the witness", "at": "city", "type": "witness", "foe": "bandit", "alive": "ok", "who": "The witness",
				"desc": "Somebody who carried Sanna Kroll's messages is hiding in the housing at %s. Walk them to the mag-train. People have been hired to stop them, and they look like anyone else.",
				"brief": "They're frightened, and they're right to be. Stay near them.", "won": "On the train, and talking. She has a scout who watches the way in."},
			{"name": "Take her scout by night", "at": ["camp", "bunker"], "type": "bounty", "foe": "", "night": true, "sneak": true, "alive": "offer", "dil": "payoff", "boss": "Pell Marrow",
				"desc": "Pell Marrow keeps watch for Sanna Kroll at %s on %s. Go in after dark. If the alarm goes up here, she'll hear it.",
				"brief": "Pell sleeps light. If it's loud, Sanna will know by morning.", "won": "Then there's nobody left to warn her."}]},
	"king": {"who": "listener", "name": "The Voice in the Storm", "help": [0, "ok", "turned", "The recording has his old voice on it: some of his followers will turn on him"],
		"call": "You don't know me. I listen. There's a voice in the Maelstrom that dead crews are answering, and it calls itself a king. I'd like it to stop. You'd be paid, of course.",
		"take": "First, find where it comes from. Bring me a recording.",
		"last": "I know that voice now. It was a man, once, before he climbed into a Vharr vat. Play him his own recording and see who still kneels.",
		"end": "Silence. You've no idea how lovely that is. Look at the Black Market jobs. I'll see they pay you properly.",
		"voice": {"quiet": "I was listening for you, and I heard nothing. That's praise.", "loud": "Oh, I heard that. So did he.", "alive": "A living voice out of that place. Rare. Useful.",
			"letgo": "Interesting. I wonder who they'll call first.", "failed": "Static, then. We'll do without."},
		"steps": [
			{"name": "Trace the signal", "at": "space", "type": "salvage", "label": "SIGNAL", "text": "A voice is calling from the Maelstrom, off the rim of %s. Hold your ship close to it until you have it all recorded",
				"brief": "Hold still beside it, and don't answer it.", "won": "There. Under the words, there's an older voice. Keep that recording."},
			{"name": "Find the lost crew", "at": "orbit", "type": "rescue", "theme": "derelict", "foe": "husk", "sneak": true, "place": ["Kittiwake Station", "Relay Marguerite", "The Low Bell"],
				"desc": "%s answered the voice a week ago and has not spoken since. Husks are aboard. Some of the crew may still be themselves. Get them out.",
				"brief": "One of them is still tapping on a pipe. I can hear it.", "won": "They say he makes them kneel, and then he makes them forget. There's a relay that carries his voice."},
			{"name": "Silence the relay", "at": "orbit", "type": "escort", "theme": "derelict", "foe": "husk", "place": ["Choir Relay", "Hollow Mast", "The Throat"],
				"desc": "The king's voice is carried by the relay at %s. Take an engineer in to cut it off, and get them back out alive.",
				"brief": "She has twelve minutes of work and no gun. Stand in front of her.", "won": "He's shouting into an empty room now. Go and see him."}]},
	"keeper": {"who": "tarrant", "name": "The Second Burial", "help": [2, "ok", "spoil", "His bell is cracked: the first time he rings it, nothing will come"],
		"spoil": {"move": "toll", "note": "His bell only clanks. He's wide open", "say": "No. No, it always rings."},
		"call": "Tarrant, of the Wreckwrights. Somebody is burying the Graveyard's dead a second time, and nine of my salvagers along with them. The Gravekeeper, they call him. He rings a bell first. I'd like it to stop ringing. Will you take it on?",
		"take": "He was chaplain on a prison ship once. There's a riot aboard her today, so nobody will ask what you're doing there.",
		"last": "No boats, no bell. Just him and his shovel. Go and put him to rest.",
		"end": "Nine of mine, and I can say it's settled. Salvage work will pay you better from now on. Guild rules.",
		"voice": {"quiet": "In and out and not a rivet out of place. That's guild work.", "loud": "They heard that out at the far wrecks. He'll be waiting for you.", "alive": "They're breathing, and they're talking. He has a bad side, they say.",
			"letgo": "You let them go. The guild would have voted against it.", "failed": "That one's scrap. We work with what's left."},
		"steps": [
			{"name": "Find his old crew", "at": "orbit", "type": "hulk", "sv": "trapped", "foe": "bandit", "alive": "ok", "place": ["ISV Last Mercy", "ISV Absolution", "ISV Long Vigil"],
				"desc": "The Gravekeeper was chaplain aboard %s, until they caught him burying people who weren't dead yet. Three of the crew who knew him are locked in cells there, in the middle of a riot. Cut your way in, get them out and walk them back.",
				"brief": "Three of them, somewhere in the wings. They'll be glad to talk to anyone.", "won": "They remember him, all right. He took the ship's boats when he left, and he still flies them."},
			{"name": "Bring the dead home", "at": "space", "type": "convoy", "text": "%d barges are taking the Graveyard's dead home, off the rim of %s, and the Gravekeeper's boats want them back. Fly with them: %d must get through",
				"brief": "They're slow and they can't shoot. Neither could the people aboard.", "won": "Home, and buried once. One of the barges heard his bell all the way. It's wired through a bunker."},
			{"name": "Break his bell", "at": "orbit", "type": "raid", "foe": "bandit", "sneak": true, "place": ["The Bellhouse", "Tollgate Nine", "The Sexton's Store"],
				"desc": "The Gravekeeper's bell rings through three relay cores in the bunker at %s. Plant a charge on each of them and get out.",
				"brief": "Go in softly if you can. He listens for more than bells.", "won": "I had a man listening. It rang once, and it cracked."}]},
	"malo": {"who": "faulk", "name": "Both Sides Paid", "help": [2, "ok", "spoil", "You blew up his saw works: he's down to bad blades, and Turncoat will jam"],
		"spoil": {"move": "fan", "note": "Bad blades. Turncoat has jammed, and he's wide open", "say": "Come on, you piece of junk!"},
		"call": "Edric Faulk, Tallyman at Smeltgate. I count things. Rask Malo has sold us to the Concord twice, and the Concord to us twice, and he says we both still owe him. I would like to close the account. Interested?",
		"take": "He has sold the road our pay crawlers take. They leave today. Ride with them.",
		"last": "No buyers, no go-between, no blades. By my count he has one coat left on each shoulder. Go and collect.",
		"end": "Account closed. When you sell at a Clan station, look at the price twice. I've added a little.",
		"voice": {"quiet": "Nobody saw you. I'll write down nothing.", "loud": "I've had eleven reports of you. He'll have had twelve.", "alive": "Alive. Good. I have a list of questions, and it's numbered.",
			"letgo": "You let them walk. I'll put it under debts.", "failed": "A loss. I'll carry it over. Next line."},
		"steps": [
			{"name": "Ride with the pay", "at": ["camp", "crash", "ore", "cave", "bunker"], "type": "ride", "foe": "rust", "place": ["Tally Cut", "The Counting Mile", "Pinchpenny Gap"],
				"desc": "Three crawlers carry the Clans' pay through %s on %s, and Rask Malo has sold the road to Clan outcasts. Ride with them, clear the way and get as many through as you can.",
				"brief": "Three crawlers. I'd like to count three at the other end.", "won": "The pay is in, and it adds up. One of the raiders was carrying a letter from Malo's go-between."},
			{"name": "Take his go-between", "at": "space", "type": "jumpers", "board": true, "cls": "corvette", "escorts": 1, "target": "Sable Wick", "alive": "captain",
				"text": "Sable Wick carries Rask Malo's offers from one side to the other, and is waiting off the rim of %s. Cripple the ship, board it and take the captain",
				"brief": "Cripple it, don't burst it. Sable Wick has fitted Malo's plate for him, and knows where it doesn't meet.", "won": "That's the end of his letters. There was a bill in the cabin, too, for four hundred saw blades."},
			{"name": "Break his saw works", "at": ["camp", "crash", "ore", "cave", "bunker"], "type": "assault", "sv": "charges", "foe": "bandit", "place": ["The Grindhouse", "Whetstone Keep", "Fort Ripsaw"],
				"desc": "Every blade Rask Malo throws is cut at %s, a walled base on %s. Get in by the gate, up the cliff or through the old mine, shut down two of its three posts and deal with the commander. Then leave three charges behind you. A Burro mech goes down with you.",
				"brief": "I've sent you a Burro. I'd like it back, but I have written it off already.", "won": "I felt that from here. He'll be throwing yesterday's blades now."}]},
	"vale": {"who": "breck", "name": "The Fixer's Books", "help": [0, "ok", "spoil", "You have his books, and the Board has bought up every favour he was owed: nobody will come when he calls"],
		"spoil": {"move": "favours", "note": "He calls in his favours, and nobody answers. He's wide open", "say": "Hello? Is anyone there?"},
		"call": "Ottoline Breck, of the Charter Board. Orrin Vale fixes things for the free ports: judges, prices, people. Some of the people were mine. The Board can't be seen to ask you for anything, so I'm not asking. Are you listening?",
		"take": "He keeps his real books in an apartment that isn't his. I hear the owner is away tonight.",
		"last": "He has no books, no collectors and a judge who remembers him. He'll offer you a price. Don't take it.",
		"end": "We never spoke, of course. But you'll find the free ports a little cheaper. Call it a rounding error.",
		"voice": {"quiet": "I've heard nothing about it at all. Perfect.", "loud": "It was on the news before you were off the roof. He'll have doubled his guards.", "alive": "Safe, and willing to talk. Vale always did leave people alive to save money.",
			"letgo": "Generous of you. I do hope it wasn't expensive.", "failed": "A setback. The Board has seen worse. Go on."},
		"steps": [
			{"name": "Borrow his books", "at": "city", "type": "afterhours", "sv": "home", "foe": "guard", "illegal": true, "sneak": true,
				"desc": "Orrin Vale keeps his real books in a safe on a top floor in %s. Go in at night by any of three ways and bring them out. It's a break-in: if the alarm goes, the city police are there in a minute and a half.",
				"brief": "Three ways in, and I couldn't possibly know any of them. Look for the lifts.", "won": "Fascinating reading. Every favour he's owed, with dates. I've made some calls. He also paid a prison ship to lose a judge."},
			{"name": "Free the judge", "at": "orbit", "type": "hulk", "sv": "breakout", "foe": "guard", "illegal": true, "sneak": true, "alive": "ok", "who": "Judge Imre Halloway", "place": ["ISV Quiet Word", "ISV Good Behaviour", "ISV Discretion"],
				"desc": "Judge Imre Halloway wouldn't take Orrin Vale's money, so Vale had the judge locked up aboard %s. Cut your way in, open one cell and walk the judge out. The law will call it a prison break. If the alarm goes, three gates drop between you and your ship.",
				"brief": "The judge is innocent. The guards are only paid. Do try to be quiet.", "won": "The judge is at my table, eating everything. That leaves the people who collect for him."},
			{"name": "Clear his collectors out", "at": "city", "type": "rooftop", "sv": "gang", "foe": "bandit", "boss": "Penny Lockhart",
				"desc": "Penny Lockhart collects Orrin Vale's debts from the roofs over %s, and the people under them pay for it. Take the lift up, put her down and break the rest.",
				"brief": "Mind the edge. A lot of people who owed him money didn't.", "won": "The whole street has stopped paying. He's shut himself in with what guards he has left."}]},
	"marshal": {"who": "okafor", "name": "The Badge", "help": [2, "ok", "spoil", "Her great lens is out of true: when she opens it, it will turn on her"],
		"spoil": {"move": "prism", "at": 0.9, "note": "The great lens turns on her. She's wide open", "say": "Who touched my glass?"},
		"call": "Commissioner Okafor, Customs. One of our marshals kept her badge and stopped answering calls. People who go and ask her why are shot from a very long way off. I need someone who isn't on any list she has. Is that you?",
		"take": "She listens to everything said in the city. Let's make her deaf first.",
		"last": "She can't hear, her sergeant is gone, and her lens is crooked. She'll still see you coming. Bring me the badge.",
		"end": "I have the badge on my desk. It's heavier than I remember. My inspectors have been told about you: your fines are halved, from today.",
		"voice": {"quiet": "No calls, no complaints. I wish my own people worked like that.", "loud": "I've had forty calls about you. She'll have had one, and that's enough.", "alive": "In custody and in one piece. Thank you. That's how it's meant to be done.",
			"letgo": "You let a suspect go. I'll have to write that down.", "failed": "That lead is closed, then. We still have others."},
		"steps": [
			{"name": "Take down her ears", "at": "city", "type": "rooftop", "sv": "jammers", "foe": "bandit", "sneak": true,
				"desc": "Four masts on the roofs over %s let the Glass Marshal listen to the whole district. Her hired hands look after them. Take the lift up and cut them down, in any order you like.",
				"brief": "Stay low up there. If they see you, so does she.", "won": "Silence. And the first thing we heard in it was her sergeant, asking for orders."},
			{"name": "Catch her sergeant", "at": "city", "type": "chase", "foe": "guard", "alive": "caught", "who": "Sergeant Amory",
				"desc": "Sergeant Amory still carries the Glass Marshal's orders through %s, and will run at the sight of you. Catch them before they're out of town. Alive, they can tell you where her glass is thin.",
				"brief": "Amory was a good officer once. Alive, please.", "won": "The orders were all about one place: the deck where she tunes her lens."},
			{"name": "Bend her light", "at": "orbit", "type": "beam", "foe": "bandit", "place": ["The Grinding Room", "Prism House", "The Long Gallery"],
				"desc": "The Glass Marshal's great lens is tuned from a beam deck at %s. She has gone and left it running. Walk the chamber, set its mirrors and cubes, and send the beam where she doesn't want it. No one's shooting.",
				"brief": "It's empty, and it's only mirrors. Take your time.", "won": "It's out by a hair. She won't notice until she opens it."}]},
	"greenwing": {"who": "abara", "name": "The Light in the Dust", "help": [2, "ok", "spoil", "Her lamps are out, and Firefly aims by them: the first needles she fires will go astray"],
		"spoil": {"move": "needles", "note": "Her needles can't find you in the dark. She's wide open", "say": "Where did you go? Where did the light go?"},
		"call": "Nell Abara, for the settlers at Haven. Somebody out in the dust leaves a light on. Families steer by it, and then we don't hear from them again. They call her Greenwing. Will you help me put it out?",
		"take": "She has sent raiders to a village, now that fewer ships come to her. Please get there first.",
		"last": "Every false light in the dust is out except the one she sits under. Don't look at it for too long.",
		"end": "It's dark out there tonight, and nobody has ever been so glad of it. Dock anywhere you like: our medics will fill your belt with medpens.",
		"voice": {"quiet": "They never knew you were there. I'll tell the children it was the wind.", "loud": "You lit up half the dust. She'll be watching for you.", "alive": "They're alive. I've just told their families. Thank you.",
			"letgo": "You gave them a chance. That's what we came out here for.", "failed": "We've lost things before. We get up. What's next?"},
		"steps": [
			{"name": "Hold the village", "at": ["camp", "crash", "ore", "cave", "bunker"], "type": "settle", "foe": "bandit", "place": ["Lantern Rest", "Dusk Orchard", "Mothwick"],
				"desc": "%s, a walled village on %s, has word that Greenwing's raiders are on the way. Land, set out its three turrets, its barricades and its floodlight, and hold until they give up. You are paid by how many settlers live.",
				"brief": "They have three turrets and a floodlight, and nobody who has used either.", "won": "They held. And they saw a ship come down last night, following a light."},
			{"name": "Find who followed her light", "at": ["camp", "crash", "ore", "cave", "bunker"], "type": "fallen", "sv": "survivors", "foe": "bandit", "alive": "ok", "place": ["The Harvest Home", "The Good Anna", "The Long Furrow"],
				"desc": "%s steered by Greenwing's light and came down on %s in two halves. Somebody in the back half is still knocking on the hull. Her pirates and a crew of Clan salvagers are too busy fighting over the wreck to listen. Bring the survivors out. A Burro mech goes down with you.",
				"brief": "Listen for the knocking. Please hurry.", "won": "They saw where the light came from: a bunker full of lamps, with ships round it."},
			{"name": "Put out her lamps", "at": "orbit", "type": "strike", "foe": "bandit", "sneak": true, "place": ["The Lamp Room", "Wickhouse", "Tallow Deep"],
				"desc": "Greenwing's false lights are run from a bunker, %s, with a picket of ships round it. Break the picket in space, then board, plant a charge on each of the three cores and get out.",
				"brief": "Ships first, then the lamps. Once you're inside, the quieter the better.", "won": "I watched them go out from my window, one after another."}]},
	"thorn": {"who": "ilith", "name": "The Stolen Scent", "help": [2, "ok", "spoil", "You wear the pack leader's scent: her animals keep away, and none of them will come when she whistles"],
		"spoil": {"move": "whistle", "note": "She whistles, and nothing comes. She's wide open", "say": "Come! Come to me! What have you done to them?"},
		"call": "I am Ilith, at the Gate. One of yours took something of ours: the scent our hunters obey. She wears it, and they believe she is their mother. We do not ask outsiders for things. I am asking.",
		"war": "I am Ilith, at the Gate. You are at war with us. I know this. What I bring is older than your war. One of yours stole the scent our hunters obey, and wears it, and is killing your people with it too. I am asking.",
		"take": "She keeps what she kills. Some of it is not dead yet, and it is your kind. Begin there.",
		"last": "Now she is one woman in a skin that is not hers. Go before the scent on you fades.",
		"end": "It is finished. We will grow the scent again, differently. Some of it is on you, and it will stay. Wild things will be slow to see you. That is a gift. We do not give many.",
		"voice": {"quiet": "Nothing smelled you. We could have used you.", "loud": "Every hunter on that world knows you now. So does she.", "alive": "You brought it back alive. It spoke for a long time. We listened.",
			"letgo": "You opened your hand. I will think about why.", "failed": "It did not work. We also make many things that do not work."},
		"steps": [
			{"name": "Reach the ones she let run", "at": ["crash"], "type": "rescue", "foe": "husk", "alive": "ok",
				"desc": "Thornmother brought a ship down at %s on %s, and she is letting its crew run for sport. Reach them first, and walk them back to your ship.",
				"brief": "She gives them until dark. It is a kind of manners.", "won": "They saw how she turns when she strikes, and which side she leaves open. They also saw cages, and the man who fills them."},
			{"name": "Stop her trapper", "at": ["camp", "bunker"], "type": "bounty", "foe": "bandit", "night": true, "sneak": true, "alive": "offer", "dil": "payoff", "boss": "Corin Hask",
				"desc": "Corin Hask traps the animals that Thornmother can't call, and sells them to her. He is camped at %s on %s. Go in after dark.",
				"brief": "He is afraid of her. Perhaps he is not yet afraid of you.", "won": "The cages are open. Everything that was in them ran to one animal. She had it first."},
			{"name": "Hunt her Firstborn", "at": ["camp", "crash", "ore", "cave"], "type": "hunt", "foe": "", "alpha": "Firstborn",
				"desc": "Thornmother's whole pack follows one animal, the first she ever called. Firstborn was last seen around %s on %s. Track it down and kill it. Its glands carry the scent, and you will need it.",
				"brief": "We made its kind to hunt you. I am sorry. I am also proud.", "won": "Put it on your sleeves. All of it. To them you are now the eldest."}]},
	"warden": {"who": "haldane", "name": "The Long Lullaby", "help": [2, "ok", "spoil", "You have its lullaby recorded: its young will sleep through its scream"],
		"spoil": {"move": "wake", "note": "It screams for its young, and they sleep on. It's wide open", "say": "Wake. Wake! Why do you sleep?"},
		"call": "Haldane, Warmaster. There's a thing in the Vharr war base that sings their young to sleep by the thousand, and when it stops singing, they come here. It's cost me two crews. They tell me you come back. Do you want it?",
		"take": "One brood has woken already, and it's found a post of mine. Hold it with us.",
		"last": "You know the song and you know where the shell is thin. Go in at the tail, and don't stop to look at the cradles.",
		"end": "Two crews, and I can finally tell their families. Whenever you fight the Swarm, one of my banners flies with you. That's an order. I've already given it.",
		"voice": {"quiet": "Not one of them stirred. I've scouts who'll want to buy you a drink.", "loud": "You woke the lot. It'll have the hatchery on guard.", "alive": "All breathing? Then today's a good day, and they've something to tell you.",
			"letgo": "You let them go. I'd have done the same, once.", "failed": "We lost that one. I don't count those until the end. Go on."},
		"steps": [
			{"name": "Hold the post", "at": "orbit", "type": "defend", "foe": "husk", "place": ["Hargrave Post", "The Long Watch", "Cinder Picket"],
				"desc": "A brood has woken early and is making for %s, a Clan listening post. Hold it through every wave.",
				"brief": "They're young, and there are a lot of them. Keep your back to a wall.", "won": "The post stands. Now I want something that goes through a Warden's shell."},
			{"name": "Get the shell cutters out", "at": "orbit", "type": "refinery", "sv": "engineers", "foe": "machine", "alive": "ok", "place": ["The Quenching", "Breaker Works", "Hot Harrow"],
				"desc": "Four engineers were cutting up Vharr shell at %s, until the works' own security robots turned on them. They're cut off over the melt. Cool the channels and get them out. They know where a Warden's shell is thin.",
				"brief": "Mind the red tanks. And mind the crucible. Mind all of it.", "won": "They've drawn me a picture of it, with an arrow. Last thing: the song."},
			{"name": "Record its song", "at": "orbit", "type": "nest", "sv": "map", "foe": "husk", "sneak": true, "place": ["The Low Cradle", "Hushfall", "The Warm Dark"],
				"desc": "The Brood Warden's song still runs through every nest it has tended. Set a sensor in five chambers of %s and record it. It pays in full if the nest sleeps through it, and a good deal less if you wake it.",
				"brief": "Slow feet, and no shooting if you can help it. The eggs can hear.", "won": "I've listened to it. I had to sit down. Play it to them, and they won't wake for anyone."}]},
}

## What the contact does for you once their run is finished.
const PERKS := {
	"ivy": "The Archivist puts your name forward: lawful on-foot work pays 10% more",
	"dax": "Dunne's gates are open to you: no gate tolls",
	"tinman": "Kell's word: 8% off at stations the Clans run",
	"vesna": "A Gulf Pact ship flies with you on bounties and convoys",
	"king": "The Listener speaks for you: Black Market work pays 15% more",
	"keeper": "Guild rules: salvage contracts in space pay 15% more",
	"malo": "Faulk's thumb on the scale: Clan stations pay 5% more for trade goods",
	"vale": "A rounding error: 8% off at the free ports",
	"marshal": "Okafor's word: new fines are halved",
	"greenwing": "Haven's medics fill your belt with medpens whenever you dock",
	"thorn": "Ilith's gift: wild hunters only notice you from half as far",
	"warden": "A Clan ship flies with you on work against the Swarm",
}
const LAWFUL := 1.10
const HIDDEN := 1.15
const CLAN_OFF := 0.08
const PORT_OFF := 0.08
const SALVAGE := 0.15
const CLAN_SELL := 1.05
const FINES := 0.5
const SCENT := 0.5
const TELLS := ["payoff", "yield", "contact"]      # offers where you jail someone or let them walk

var g
var store_key := "runs"
var auto := true                 # contacts call by themselves (off in the smoke tests)
var wait := CALL_EVERY
var nursed := false              # Haven's medics have seen you since you docked
var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	auto = not g.smoke
	rng.randomize()

func store_default() -> Dictionary:
	return {"runs": {}, "next": 0.0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func rec(key: String) -> Dictionary:
	return st().runs.get(key, {})

func state(key: String) -> String:
	return str(rec(key).get("state", ""))

func now() -> float:
	return float(g.S.get("play_time", 0.0))

## The run you are on ("" for none).
func current() -> String:
	for k in RUNS:
		if state(k) == "on":
			return k
	return ""

func boss(key: String) -> Dictionary:
	return g.bosses.TABLE[key]

func who(key: String) -> String:
	return g.people.name_of(str(RUNS[key].who))

func steps(key: String) -> Array:
	return RUNS[key].steps

func step_def(key: String, i: int) -> Dictionary:
	return steps(key)[i] if i >= 0 and i < STEPS else {}

func say(key: String, text: String):
	g.comms.say(who(key), "Secure channel", text, COL)

# -------------------------------------------------------------- the call

func step(dt: float):
	wait -= dt
	if wait > 0.0:
		return
	wait = CALL_EVERY
	_sync()
	if auto and current() == "" and now() >= float(st().next) and not g.scenes.in_mode() and not g.scenes.busy() and not g.combat.flag_down() and not g.law.in_prison():
		var ks := callers(g.ground.system_here())
		if not ks.is_empty():
			call_you(ks[rng.randi() % ks.size()], g.ground.system_here())

## Whose contact would ring you in system si: their boss works here, and you
## have the jobs and the ship for them.
func callers(si: int) -> Array:
	return RUNS.keys().filter(func(k): return state(k) == "" and not g.once.dead(k) and int(g.ground.st().done) >= int(boss(k).need) and g.ground.tier_lock(boss(k)) == "" and not shunned(k) and g.bosses.homes(k).has(si))

## Their side is who you went to war with, and they have nothing to say to you.
func shunned(key: String) -> bool:
	return at_war(key) and not RUNS[key].has("war")

func at_war(key: String) -> bool:
	var side := str(g.people.def(str(RUNS[key].who)).side)
	return g.war.foe() != "" and g.war.at_war("concord" if side == "customs" else side)

## What they say when they ring: `sour` {story flag: line} when you wronged them.
func call_line(key: String) -> String:
	var sour: Dictionary = RUNS[key].get("sour", {})
	for f in sour:
		if g.story.flag(str(f)):
			return str(sour[f])
	if at_war(key) and RUNS[key].has("war"):
		return str(RUNS[key].war)
	return str(RUNS[key].call)

func call_you(key: String, si: int):
	st().runs[key] = {"state": "called", "step": 0, "home": si, "seed": rng.randi() & 0x7fffffff, "at": [], "res": [], "job": {}, "paid": 0.0}
	st().next = now() + CALL_GAP
	say(key, call_line(key))
	g.notify("%s is calling about %s. See Contracts" % [who(key), str(boss(key).name)], COL)

## Why you can't take it on now ("" when you can).
func lock(key: String) -> String:
	var c := current()
	return "" if c == "" or c == key else "Finish the run against %s first" % str(boss(c).name)

func take(key: String) -> bool:
	if state(key) != "called" or lock(key) != "":
		return false
	var r := rec(key)
	r.merge({"state": "on", "step": 0, "at": [], "res": [], "job": {}, "paid": 0.0}, true)
	_reveal(key)
	say(key, str(RUNS[key].take))
	return true

## Walk away from it. The contact keeps the offer open, from the beginning.
func drop(key: String):
	if state(key) != "on":
		return
	_end_job(key)
	var r := rec(key)
	r.merge({"state": "called", "step": 0, "at": [], "res": [], "job": {}, "paid": 0.0}, true)
	g.notify("%s will find you if you change your mind" % who(key), COL)

func _end_job(key: String):
	var j: Dictionary = rec(key).job
	if j.is_empty():
		return
	rec(key).job = {}
	if str(j.kind) == "ground":
		g.ground.abandon()
	else:
		g.economy.abandon(int(j.id))

# ------------------------------------------------------------- the jobs

## The systems a run's jobs are in: where it started and one jump round it.
func near(home: int) -> Array:
	var out: Array = [home]
	for si in range(g.db.systems.size()):
		if si != home and g.galaxy.route(home, si, false).size() == 2 and not worlds(si).is_empty():
			out.append(si)
	return out

func worlds(si: int) -> Array:
	return range(g.db.planets.size()).filter(func(i): return g.db.system_of(i) == si and g.jobs.world_ok(i) and g.progress.planet_open(i))

## Landing sites in system si a job can use.
func _sites(sd: Dictionary, si: int) -> Array:
	var kinds: Array = ["city"] if str(sd.at) == "city" else sd.at
	return g.sites.sites_in_system(si).filter(func(x): return kinds.has(str(x.kind)) and not x.get("story", false) and (str(sd.at) == "city" or str(x.get("foe", "")) != "") and g.progress.planet_open(g.sites.planet_of(x)))

## Settle where the job you have reached is, once, so its card can say.
func _reveal(key: String):
	var r := rec(key)
	var i := int(r.step)
	if i >= STEPS or (r.at as Array).size() > i:
		return
	var sd := step_def(key, i)
	var d := RandomNumberGenerator.new()
	d.seed = hash("run:%s:%d:%d" % [key, int(r.seed), i])
	var spots: Array = []
	for si in near(int(r.home)):
		if str(sd.at) in ["orbit", "space"]:
			for wi in worlds(si):
				spots.append({"wi": wi})
		else:
			for x in _sites(sd, si):
				spots.append({"wi": g.sites.planet_of(x), "site_key": str(x.key)})
	r.at.append(spots[d.randi() % spots.size()] if not spots.is_empty() else {})

func tier(key: String, i: int) -> int:
	var t := int(boss(key).tier)
	return t if i >= STEPS - 1 else maxi(1, t - 1)

## Why the job on the card can't be started ("" when it can).
func start_lock(key: String) -> String:
	var r := rec(key)
	var i := int(r.step)
	if i < STEPS and (r.at[i] as Dictionary).is_empty():
		return "There is nowhere to do this one now. Skip it"
	var sp: bool = i < STEPS and str(step_def(key, i).at) == "space"
	if sp and g.S.contracts.active.size() >= g.jobs.MAX_ACTIVE:
		return "You already have %d space missions" % g.jobs.MAX_ACTIVE
	if not sp and not g.ground.active().is_empty():
		return "Finish your on-foot contract first"
	return g.ground.tier_lock({"tier": tier(key, i)})

## Take the job on the card.
func start(key: String) -> bool:
	var r := rec(key)
	if state(key) != "on" or not (r.job as Dictionary).is_empty() or start_lock(key) != "":
		return false
	var i := int(r.step)
	if i >= STEPS:
		var b := finale(key)
		if b.is_empty():
			g.notify("%s has moved on. Try again in a while" % str(boss(key).name), COL)
			return false
		_take_ground(key, b)
		return true
	var sd := step_def(key, i)
	if str(sd.at) == "space":
		var o := make_space(key, i)
		r.job = {"kind": "space", "id": int(o.id)}
		g.S.contracts.active.append(o)
		g.jobs.record(o, "taken")
		g.jobs.on_accept(o)
	else:
		_take_ground(key, make_ground(key, i))
	say(key, str(sd.brief))
	return true

func _take_ground(key: String, m: Dictionary):
	rec(key).job = {"kind": "ground", "id": str(m.id)}
	g.ground.st().active = m
	g.ground.armed = true
	g.ground._log(m, "taken")
	g.notify("Contract accepted: " + str(m.name), Color("#8fe07a"))

## The run's own name for the place of job i.
func _place(key: String, i: int) -> String:
	var ps: Array = step_def(key, i).place
	return str(ps[int(rec(key).seed) % ps.size()])

## What the card says about a job on foot.
func _desc(key: String, i: int) -> String:
	var sd := step_def(key, i)
	var at: Dictionary = rec(key).at[i]
	if not at.has("site_key"):
		return str(sd.desc) % _place(key, i)
	var s: Dictionary = g.sites.site(str(at.site_key))
	if str(sd.at) == "city":
		return str(sd.desc) % str(s.name)
	return str(sd.desc) % [_place(key, i) if sd.has("place") else str(s.name), g.sites.body_name(s)]

func make_ground(key: String, i: int) -> Dictionary:
	var r := rec(key)
	var sd := step_def(key, i)
	var at: Dictionary = r.at[i]
	var gr = g.ground
	var ty := str(sd.type)
	var t := tier(key, i)
	gr.st().seq = int(gr.st().seq) + 1
	var bad: bool = sd.get("illegal", false)
	var m := {"id": "g%d" % int(gr.st().seq), "type": ty, "illegal": bad, "foe": str(sd.foe), "tier": t, "wi": int(at.wi),
		"seed": rng.randi() & 0x7fffffff, "run": key, "run_step": i, "name": "%s: %s" % [str(boss(key).name), str(sd.name)], "desc": _desc(key, i)}
	if at.has("site_key"):
		var s: Dictionary = g.sites.site(str(at.site_key))
		m.merge({"site": _place(key, i) if sd.has("place") else str(s.name), "site_key": str(s.key), "reward": gr.surface_pay(t, float(gr.SURFACE_TYPES[ty].pay))})
		if str(m.foe) == "":
			m.foe = str(s.foe)
		if ty == "hunt":
			var beast := str(gr.Hunting.HUNTERS.get(gr.Hunting.Biomes.key_of(s), [""])[0])
			m.hunt = {"mode": "alpha", "kind": beast if beast != "" else "stalker", "name": str(sd.alpha)}
	else:
		m.site = _place(key, i)
		var k := float(gr.DEEP_TYPES[ty]["crime" if bad else "pay"]) if gr.DEEP_TYPES.has(ty) else float(gr.TYPES[ty].pay)
		m.reward = g.pay.tidy(minf(gr.MAX_PAY, gr.pay_for(t) * k))
	for f in ["theme", "night", "boss", "sv", "who"]:
		if sd.has(f):
			m[f] = sd[f]
	if gr.DEEP_TYPES.has(ty) or ty == "rooftop":
		m.map = gr.which_map(m)
	gr.extras(m)
	if sd.has("dil"):
		m.erase("dil")
		if str(m.foe) != "husk":
			g.dilemmas.give(m, str(sd.dil))
	if sd.has("twist"):
		m.mtwist = str(sd.twist)
	return m

func make_space(key: String, i: int) -> Dictionary:
	var sd := step_def(key, i)
	var jb = g.jobs
	var kind := str(sd.type)
	var ti: int = clampi(tier(key, i) - 1, 0, jb.TOP)
	var wi := int(rec(key).at[i].wi)
	var c: Dictionary = g.S.contracts
	var o := {"id": int(c.get("next", 1)), "faction": str(g.people.def(str(RUNS[key].who)).side), "kind": kind, "res": -1, "n": 0, "planet": wi, "sector": -1, "key": "", "tier": ti}
	c.next = int(o.id) + 1
	var top := mini(int(g.S.unlocked), g.db.planets.size()) - 1
	var reward := {"credits": 0.0, "items": {}, "rep": (10.0 + top * 2.0) * (1.0 + 0.5 * ti)}
	jb.make(o, reward, top)
	# its own place, foe and pay in place of the board's roll
	o.merge({"tier": ti, "planet": wi, "site": jb.rim_pos(wi), "foe": g.conflicts.PIRATES, "run": key, "run_step": i, "who": str(RUNS[key].who), "brief": str(sd.brief),
		"cname": "%s: %s" % [str(boss(key).name), str(sd.name)]}, true)
	reward.items = {}
	reward.erase("blueprint")
	reward.credits = g.pay.tidy(g.pay.job_pay(ti, float(jb.MINUTES[kind]) * jb.travel_mult(wi)))
	o.reward = reward
	var place: String = jb.place_name(wi)
	match kind:
		"jumpers":
			o.cls = str(sd.get("cls", jb.JUMPER_CLASS[ti]))
			o.escorts = int(sd.get("escorts", jb.JUMPER_ESCORTS[ti]))
			o.target = str(sd.target)
			o.text = str(sd.text) % place
			if sd.get("board", false):
				o.board = true
				o.erase("bonus")
		"convoy":
			o.n = jb.CONVOY_SHIPS[ti]
			o.need = jb.CONVOY_NEED[ti]
			o.waves = jb.CONVOY_WAVES[ti]
			o.text = str(sd.text) % [int(o.n), place, int(o.need)]
		_:
			o.time = jb.SALVAGE_TIME[ti]
			o.text = str(sd.text) % place
	if sd.has("label"):
		o.label = str(sd.label)
	return o

## The fight at the end: the boss's own contract, with what your jobs did.
func finale(key: String) -> Dictionary:
	var m: Dictionary = g.bosses.make(key, int(rec(key).home))
	if m.is_empty():
		return m
	m.run = key
	m.run_step = STEPS
	return arm(key, m)

# --------------------------------------------------------- how a job ended

## Their boss is dead (once.gd). In the run's own contract that ends as always
## (on_ground()); anywhere else, the run is over here and now.
func killed(key: String):
	if state(key) == "called":
		st().runs.erase(key)
	elif state(key) == "on":
		var a: Dictionary = g.ground.active()
		if str(a.get("run", "")) == key and int(a.get("run_step", 0)) >= STEPS:
			return
		_end_job(key)
		rec(key).step = STEPS
		_finish(key)

func _mine(d: Dictionary) -> bool:
	return state(str(d.get("run", ""))) == "on" and int(rec(str(d.run)).step) == int(d.run_step)

func on_ground(m: Dictionary, done: bool, pay := 0.0):
	if not _mine(m):
		return
	var key := str(m.run)
	if int(m.run_step) >= STEPS:
		if done or g.once.dead(key):            # you got them, whatever became of you after
			_finish(key)
		else:
			put_back(m)
		return
	var sd := step_def(key, int(m.run_step))
	var end := str(m.get("dil_end", "")) if str(m.get("dil", "")) in TELLS else ""
	var res := {"ok": done, "heat": heat(m, sd) if done or end != "" else 0, "alive": false, "letgo": ""}
	match str(sd.get("alive", "")):
		"caught":
			res.alive = done and bool(m.get("caught", false))
		"ok":
			res.alive = done
	if end == "keep" and done:
		res.alive = true
	elif end == "take":
		res.letgo = str(sd.get("who", m.get("boss", "Somebody")))
	_result(key, res, pay if done else 0.0)

func on_space(o: Dictionary, done: bool, pay := 0.0):
	if _mine(o):
		_result(str(o.run), {"ok": done, "heat": 0, "alive": done and bool(o.get("alive", false)), "letgo": ""}, pay if done else 0.0)

## Abandoned: the job is back on the card.
func put_back(d: Dictionary):
	if _mine(d):
		rec(str(d.run)).job = {}

## -1: hardly anyone saw you. 1: everybody did, or the alarm went up. Only
## jobs that can be done quietly count.
func heat(m: Dictionary, sd: Dictionary) -> int:
	if not sd.get("sneak", false):
		return 0
	if str(sd.type) == "tail":
		return 1 if m.get("made", false) or m.get("hot", false) else -1
	if m.get("run_alarm", false):
		return 1
	var k := float(m.get("run_seen", 0.0))
	return -1 if k <= QUIET else (1 if k >= LOUD else 0)

func skip(key: String):
	if state(key) != "on" or int(rec(key).step) >= STEPS:
		return
	_end_job(key)
	_result(key, {"ok": false, "heat": 0, "alive": false, "letgo": ""}, 0.0)

func _result(key: String, res: Dictionary, pay: float):
	var r := rec(key)
	var i := int(r.step)
	r.res.append(res)
	r.job = {}
	r.step = i + 1
	r.paid = float(r.paid) + pay
	var v: Dictionary = RUNS[key].voice
	var bits: Array = [str(step_def(key, i).won) if bool(res.ok) else str(v.failed)]
	if str(res.letgo) != "":
		bits.append(str(v.letgo))
	elif res.alive:
		bits.append(str(v.alive))
	if int(res.heat) != 0:
		bits.append(str(v.quiet if int(res.heat) < 0 else v.loud))
	if i + 1 >= STEPS:
		bits.append(str(RUNS[key].last))
	say(key, " ".join(bits))
	if int(res.heat) > 0:
		_send_hunter(key)
	if int(r.step) < STEPS:
		_reveal(key)
	g.notify("%s: %s. The next job is in Contracts" % [str(RUNS[key].name), "job done" if bool(res.ok) else "job lost, but the run goes on"], COL)

## They know your name now, and may send someone (flight/ambush.gd).
func _send_hunter(key: String):
	var te: Dictionary = g.travel_events.st()
	if (te.get("debt", {}) as Dictionary).is_empty():
		te.debt = {"why": "the trouble you gave %s" % str(boss(key).name), "sum": g.pay.job_pay(g.pay.flying_rank(), HUNT_MIN), "at": float(te.clock), "by": key}

func bonus(key: String) -> float:
	return g.pay.tidy(float(rec(key).get("paid", 0.0)) * BONUS)

func _finish(key: String):
	var r := rec(key)
	var b := bonus(key)
	r.state = "done"
	r.job = {}
	st().next = now() + CALL_GAP
	if b > 0.0:
		g.earn(b)
	say(key, str(RUNS[key].end))
	g.goals.push_card({"kind": "debrief", "title": str(RUNS[key].name), "from": who(key), "credits": b, "bonus": 0.0,
		"lines": ["✓ %s is finished" % str(boss(key).name), "★ " + str(PERKS[key])], "thanks": str(RUNS[key].end)})
	g.notify("Run finished: +₢%s. %s" % [g.fmt(b), str(PERKS[key])], COL)

## A job that went some other way (an old save, a cleared slot) goes back on
## the card.
func _sync():
	var key := current()
	if key == "":
		return
	var j: Dictionary = rec(key).job
	if j.is_empty():
		return
	if str(j.kind) == "ground":
		if str(g.ground.active().get("id", "")) != str(j.id):
			rec(key).job = {}
	elif not g.S.contracts.active.any(func(o): return int(o.id) == int(j.id)):
		rec(key).job = {}

# ------------------------------------------------- what you take to the end

## [{id, good, text}] from the jobs so far, for the card and arm().
func effects(key: String) -> Array:
	var out: Array = []
	var res: Array = rec(key).get("res", [])
	var nm := str(boss(key).name)
	var net := 0
	for x in res:
		net -= int(x.heat)
	if net > 0:
		out.append({"id": "fewer", "n": net, "good": true, "text": "%s isn't expecting you: fewer guards, no surprises" % nm})
	elif net < 0:
		out.append({"id": "more", "n": -net, "good": false, "text": "%s knows your name: more guards, and more on the way" % nm})
	if res.any(func(x): return x.alive):
		out.append({"id": "weak", "n": 1, "good": true, "text": "Someone you took alive told you where to hit %s" % nm})
	var h: Array = RUNS[key].help
	if res.size() > int(h[0]):
		var x: Dictionary = res[int(h[0])]
		var got: bool = {"ok": x.ok, "alive": x.alive, "quiet": x.ok and int(x.heat) < 0}[str(h[1])]
		if got:
			out.append({"id": str(h[2]), "n": 1, "good": true, "text": str(h[3])})
		elif str(h[2]) == "asleep" and int(x.heat) > 0:
			out.append({"id": "snipers", "n": 2, "good": false, "text": "She heard the alarm: she has snipers out"})
	for x in res:
		if str(x.letgo) != "":
			out.append({"id": "letgo", "n": 1, "good": true, "who": str(x.letgo), "text": "%s walked free, and hasn't forgotten you" % str(x.letgo)})
	return out

## Does the one you let go turn up to help, or go straight to the boss?
func returns(key: String) -> bool:
	return hash("letgo:%d" % int(rec(key).seed)) % 2 == 0

## Write what your jobs did on the boss's contract, for site_run.gd.
func arm(key: String, m: Dictionary) -> Dictionary:
	var fx := {}
	for x in effects(key):
		match str(x.id):
			"fewer":
				fx.guards = -minf(GUARDS_MAX, GUARDS * int(x.n))
				m.erase("mtwist")
			"more":
				fx.guards = minf(GUARDS_MAX, GUARDS * int(x.n))
				if not m.has("warbase"):     # nothing from outside gets in there
					m.mtwist = "reinforce"
			"spoil":
				fx.spoil = str(RUNS[key].spoil.move)
				m.erase("beasts")            # Thornmother's: they come at the same whistle
			"letgo":
				if returns(key):
					fx.ally = str(x.who)
				else:
					fx.warned = str(x.who)
			_:
				fx[str(x.id)] = int(x.n)
	if fx.has("turned") and str(m.get("mtwist", "")) == "rival":
		m.mtwist = "reinforce"       # one crew switching sides is enough to follow
	if fx.has("warned"):
		fx.guards = minf(GUARDS_MAX, float(fx.get("guards", 0.0)) + GUARDS)
		if fx.has("asleep"):
			fx.erase("asleep")
	if fx.has("lights"):
		m.powered = true
	m.run_fx = fx
	return m

# ------------------------------------------------- the contact, afterwards

func perk(key: String) -> bool:
	return state(key) == "done"

## Times the pay of an on-foot offer (dilemmas.pay_mult).
func pay_mult(illegal: bool) -> float:
	if illegal:
		return HIDDEN if perk("king") else 1.0
	return LAWFUL if perk("ivy") else 1.0

func discount(fac: String) -> float:
	return CLAN_OFF if fac == "rust" and perk("tinman") else 0.0

## The same at a free port, whoever's it is.
func port_discount(si: int) -> float:
	return PORT_OFF if perk("vale") and g.galaxy.culture_key(si) == "traders" else 0.0

func sell_mult(si: int) -> float:
	return CLAN_SELL if perk("malo") and g.reputation.station_faction(si) == "rust" else 1.0

## Added to what a space contract pays.
func space_bonus(o: Dictionary) -> float:
	return g.pay.tidy(float(o.reward.credits) * SALVAGE) if perk("keeper") and str(o.kind) == "salvage" else 0.0

func fine_mult() -> float:
	return FINES if perk("marshal") else 1.0

func scent() -> float:
	return SCENT if perk("thorn") else 1.0

## You have just docked somewhere (law.gd on_dock()).
func on_dock():
	var ps: Dictionary = g.personal.st()
	var n: int = int(g.personal.MEDPEN_MAX) - int(ps.get("medpens", 0))
	if nursed or not perk("greenwing"):
		return
	nursed = true                    # once a visit
	if n > 0:
		ps.medpens = int(g.personal.MEDPEN_MAX)
		g.notify("Haven's medics filled your belt: +%d medpen%s" % [n, "" if n == 1 else "s"], COL)

func ally_for(o: Dictionary) -> String:
	if perk("warden") and str(o.get("foe", "")) == "vharr" and not g.war.at_war("rust"):
		return "rust"
	return "frontier" if perk("vesna") and str(o.get("kind", "")) in ["jumpers", "convoy"] and str(o.get("foe", "")) != "frontier" else ""

# --------------------------------------------------------- Contracts app

func entries(app) -> Array:
	var out: Array = []
	for k in RUNS:
		var key: String = k
		var s := state(key)
		if s != "called" and s != "on":
			continue
		var r := rec(key)
		var i := int(r.step)
		var on := s == "on"
		var e: Dictionary = app._e("run:" + key, "onfoot", "%s: %s" % [str(RUNS[key].name), str(boss(key).name)],
			"₢%s  •  a favour" % g.fmt(bonus(key)) if on else "3 jobs and a boss", ("Job %d of 4" % (i + 1)) if on else "A run for " + who(key), on)
		e.run = key
		e.gm = {"named": key}
		e.sig = true
		e.tier = int(boss(key).tier) - 1
		e.foot = true
		if not on:
			e.desc = "\"%s\"" % call_line(key)
			e.lock = lock(key)
			if e.lock == "":
				e.accept = func(): take(key)
			out.append(e)
			continue
		var busy: bool = not (r.job as Dictionary).is_empty()
		e.desc = _card_desc(key, i)
		if i < STEPS and not (r.at[i] as Dictionary).is_empty():
			e.where = _where(key, i)
			e.jumps = g.jobs.jumps(int(g.S.current), int(r.at[i].wi))
		elif i >= STEPS:
			e.where = str(g.db.systems[int(r.home)].name)
		e.extra = []
		if not busy:
			e.lock = start_lock(key)
			if e.lock == "":
				e.extra.append(["START THIS JOB", func(): _press(func(): start(key)), "Take it now. Other work can wait beside it"])
		if i < STEPS:
			e.extra.append(["Skip it", func(): _press(func(): skip(key)), "The run goes on without this job's pay or what it would have given you"])
		e.abandon = func(): drop(key)
		out.append(e)
	return out

func _press(f: Callable):
	f.call()
	if not g.smoke:
		g.ui.refresh()

func _card_desc(key: String, i: int) -> String:
	if i >= STEPS:
		return "\"%s\"" % str(RUNS[key].last)
	var r := rec(key)
	var sd := step_def(key, i)
	var at: Dictionary = r.at[i]
	if at.is_empty():
		return str(sd.name)
	if str(sd.at) == "space":
		var ti: int = tier(key, i) - 1
		var place: String = g.jobs.place_name(int(at.wi))
		return str(sd.text) % ([int(g.jobs.CONVOY_SHIPS[ti]), place, int(g.jobs.CONVOY_NEED[ti])] if str(sd.type) == "convoy" else place) + "."
	return _desc(key, i)

func _where(key: String, i: int) -> String:
	var at: Dictionary = rec(key).at[i]
	return "%s, %s" % [str(g.db.planets[int(at.wi)].name), str(g.db.systems[g.db.system_of(int(at.wi))].name)]
