"""The two stories that make you Kin: one for the Oruun, one for the Thessil,
both ending aboard the Fermata, the home ship the two peoples built together
(galaxy/home_ship.gd). Each opens once you are a Partner of that race
(factions/kith.gd), in either order, and each changes the ship for good: the
Oruun's lights her lamp, the Thessil's brings her garden into flower.
content_story.py joins them to STORIES and documents the fields.

Rules: nobody here goes to war and only pirates are fought. The nine ships the
Oruun left on are the main story's: say nothing of them here, so both work
whichever way that ended.
"""

KIN = {
    # ------------------------------------------------------------- the Oruun
    "open_song": dict(
        name="The Open Song", who="solune", side="oruun", need=0, kith="oruun",
        pitch="The Oruun and the Thessil built a home ship together, the Fermata, and her lamp has never lit. Envoy Solune thinks it needs a pair of human ears.",
        steps=[
            dict(kind="attune", at="crossroads", foe="", tier=0, name="Out of tune",
                 text="Fly slowly round the Fermata off %s with Glimmer, and hold still wherever her hull hums wrong",
                 brief="You have seen her, parked out past the rocks. We built her with the Thessil, and she is finished, and she is not alive. An Oruun ship lights her own lamp when she is in tune. Something in her is sour. We have listened so long that we can no longer hear it. Would you?",
                 start=[["Lampkeeper Osha", "Fermata", "Oh, you're the pilot! Fly slowly, please. If you go fast all you'll hear is you."],
                        ["Lampkeeper Osha", "Fermata", "Glimmer hums along with whatever is wrong. Follow it, and when it gets excited, hold still. It'll do the rest."]],
                 done=[["Lampkeeper Osha", "Fermata", "She rings! All the way down, I felt it in my feet! So why is it still dark in here?"],
                       ["solune", "Oruun Quarter", "Because she knows the song now, and the song has a hole in it. There is a verse we lost. I had hoped it was only the hull."]]),
            dict(kind="talk", mother="ship:rust", foe="", tier=0, name="The cook's verse", npc="fermata_cook", npc_name="Cook Oreth",
                 text="Dock with Old Thunder and find the Oruun family who still know the missing verse",
                 brief="When we came here one family did not stop at Crossroads. They went on, to the Rustbanner Clans, and they cook there now. The Clans call us Hummers and do not like visitors who want things. So do not take anything, please. Trade for it.",
                 start=[["solune", "Oruun Quarter", "Ask for Oreth, in the dry dock. Old Thunder's guns will let you by: I asked them nicely, and then I sent soup."]],
                 stops=[
                     dict(key="harrow", name="Sten Harrow", fl=0, x=26.4, y=29.6, look=["person", "engineer"], where="The Foundry", lines=[
                         "Quartermaster. You're here about my cook. Everyone who comes here about my cook wants to take my cook.",
                         "That family's fed this ship for eleven years. Nobody lays a hand on them, and nobody walks off with what's theirs. That's how it works here."],
                          ask=dict(who="Sten Harrow", frm="Old Thunder, foundry", side="rust",
                                   line="You want a song off my deck. Fair enough. What does my deck get?",
                                   options=[
                                       dict(label="The whole song, when it's finished", text="Old Thunder's galley hears it first, before Crossroads does. The Clans like being first.", vote=1,
                                            stand={"rust": 4}, say="First. Before the Hummers themselves? Ha! Go on down. Mind the wet floor."),
                                       dict(label="A shift in the scrap line", text="You work it off, elbow to elbow with the dockers. The Clans like that too.", vote=1,
                                            stand={"rust": 6}, say="You'd get your hands dirty for a tune? Huh. Grab some gloves on the way back, then. Go and see the cook."),
                                   ])),
                     dict(key="nettle", name="Nettle", fl=0, x=47.0, y=26.2, look=["person", "smuggler"], where="Scrap Row", after=1, lines=[
                         "You're looking for the verse? I know the verse! Everybody my age knows it. Oreth sings it when the bread's in.",
                         "It goes hm, hm-hm, then there's a bit like a door closing. I always thought it was about bread."]),
                     dict(key="oreth", name="Cook Oreth", fl=0, x=30.6, y=44.0, look=["oruun", "elder"], where="Dry dock", after=2, lines=[
                         "Solune sent you. Of course. I have been waiting eleven years for somebody to ask, and I was going to be very angry with them.",
                         "It was my grandmother's verse. We thought you all remembered it. We thought you had left it out because we left.",
                         "Tell them it is about closing the kitchen door quietly, because somebody is asleep. Here. I will sing it once. No, sit down first. Eat something."]),
                 ],
                 done=[["solune", "Oruun Quarter", "It was about a door. We have written whole books about that gap, friend. It was about a kitchen door."],
                       ["solune", "Oruun Quarter", "Oreth's children are flying here to teach it to the choir. I am going to clean my house."]]),
            dict(kind="aboard", at="free_port", foe="", tier=1, name="Held for ransom", place="The Tin Whistle", job="hostage", held="bandit", race="oruun",
                 names=["Oreth's eldest", "Oreth's youngest", "Their pilot"],
                 text="Board the pirates' den off %s, find Oreth's children with Glimmer and cut them loose",
                 brief="They did not arrive. There was a message instead, with a number in it. Pirates took their skiff in the lanes and towed it into a hollow rock. I will pay the number if you tell me to. But I have read it four times, and I do not believe the people who wrote it can count.",
                 start=[["solune", "Oruun Quarter", "Take Glimmer. It will lean towards them, it always does. And take the cutter: whatever they are locked behind, it has a note."]],
                 done=[["Oreth's youngest", "Your ship", "We sang the whole time. They hated it. One of them asked us to stop, and then he asked how the second part goes."],
                       ["solune", "Oruun Quarter", "They are safe, they are loud, and they have eaten everything in my kitchen. Thank you. I will say it better when I can."]]),
            dict(kind="vigil", at="crossroads", foe="pirates", tier=2, name="The last line",
                 text="Keep pirates away from the Fermata, off %s, while the choir finishes the song beside her",
                 brief="It is ready. All of it but one line. We sing it to her tonight, outside, where she can feel it. And the people from the Tin Whistle are coming, all of them, because they have been told what a lit lamp would be worth. We do not carry guns, partner. We carry on. Will you stand with us?",
                 start=[["Lampkeeper Osha", "Fermata", "I've polished it again. Just in case. Third time today."],
                        ["solune", "Beside the Fermata", "Sing with us if you can. It keeps them safe, and you are not as flat as you think."]],
                 done=[["Lampkeeper Osha", "Fermata", "Something moved! In the glass! Nobody breathe!"]]),
        ],
        ending=dict(who="solune", frm="Beside the Fermata", side="oruun",
                    line="Every singer adds one note of their own, and the last line is always left for a guest. We have never had a guest stay this long. What should she say, partner, to every ship that ever sees her light?"),
        finale=[
            dict(label="Welcome. Come in", text="A greeting. She sings it to every ship that comes up the lane.",
                 stand={"oruun": 60}, deeds={"solune": "Wrote the last line of the Open Song, a welcome"}, flag="song_welcome",
                 after=[["Lampkeeper Osha", "Fermata", "It's lit. It's LIT. She's humming it, can you hear her? Come in, come in, come in. Oh, I need to sit down."]],
                 news="A light has come on at Crossroads. The Oruun and Thessil home ship, the Fermata, lit her lamp last night, and pilots thirty minutes out say they could hear her humming.",
                 result="You gave the song its last line, a welcome. The Fermata's lamp is lit."),
            dict(label="We remember you", text="A remembrance, for everyone who didn't get this far.",
                 stand={"oruun": 60}, deeds={"solune": "Wrote the last line of the Open Song, a remembrance"}, flag="song_remember",
                 after=[["Lampkeeper Osha", "Fermata", "It's lit. She's singing it very quietly. Nobody up here is saying anything. I don't think we need to."]],
                 news="A light has come on at Crossroads. The Oruun and Thessil home ship, the Fermata, lit her lamp last night. Ships in the lanes dimmed their own as they went by.",
                 result="You gave the song its last line, a remembrance. The Fermata's lamp is lit."),
            dict(label="Mind the kitchen door", text="A joke. It's also, when you think about it, about somebody being asleep and safe.",
                 stand={"oruun": 60}, deeds={"solune": "Wrote the last line of the Open Song, and it is a joke"}, flag="song_joke",
                 after=[["Lampkeeper Osha", "Fermata", "It's lit! It's lit, and the whole choir's laughing, and I think SHE'S laughing! She's off the beat! She's perfect!"],
                        ["solune", "Beside the Fermata", "Oreth will tell this story for the rest of their life. So will I."]],
                 news="A light has come on at Crossroads. The Oruun and Thessil home ship, the Fermata, lit her lamp last night, and asks all visitors to mind the kitchen door.",
                 result="You gave the song its last line, a joke. The Fermata's lamp is lit."),
        ]),
    # ----------------------------------------------------------- the Thessil
    "first_bloom": dict(
        name="First Bloom", who="imbry", side="thessil", need=0, kith="thessil",
        pitch="Nothing has ever flowered in the garden aboard the Fermata, the home ship the Thessil built with the Oruun. Envoy Imbry wants somebody to come and look at it with them.",
        steps=[
            dict(kind="talk", mother="home:fermata", foe="", tier=0, name="House call", npc="fermata_garden", npc_name="Envoy Imbry",
                 text="Dock with the Fermata off Crossroads, walk the garden with Imbry and look after what is sick",
                 brief="I'm going to ask you for something silly. Come for a walk. There's a garden on the Fermata, four years old, all buds, and it won't open. I've been a healer all my life and I don't know what hurts. Two pairs of eyes, that's all. Wear shoes you don't mind.",
                 start=[["imbry", "The Glasshouse, Crossroads", "I'll go ahead and put the kettle on. She's the big quiet one past the rocks. You can't miss her, she's very bad at hiding."]],
                 stops=[
                     dict(key="imbry", name="Envoy Imbry", fl=0, x=30.6, y=25.4, look=["thessil", ""], where="By the lamp", lines=[
                         "You came! Good. Look at it all. It's healthy, it's fed, it has music twice a day. And nothing. Not one flower.",
                         "There's a bed up in the nursery that's gone grey. Go and sit with it for a minute, would you? You have the Bloom with you. Let it breathe."]),
                     dict(key="bed", name="The grey bed", fl=0, x=40.0, y=21.6, look=["tend", ""], where="The Nursery", after=1, lines=[
                         "(The leaves lift a little, and turn, all of them together, as if they were looking for somebody.)"]),
                     dict(key="brindle", name="Gardener Brindle", fl=0, x=23.5, y=4.4, look=["none", ""], where="The Seed Room", after=2, lines=[
                         "They all turned? The same way? Oh. Oh no. Oh, I'm an idiot. They're LONELY.",
                         "A thing like this only flowers near another of its kind. We had more. We gave them away, when we first came here. To every ship that helped us. As a thank-you!",
                         "Eleven cuttings. I wrote them all down, look. Most of these ships are gone now. Most of them."]),
                 ],
                 done=[["imbry", "The Fermata", "So it isn't sick. It's homesick. I should have known, I see that one in the mirror. We have to find it some family, friend."]]),
            dict(kind="aboard", at="haven", foe="", tier=1, name="The one that lived", place="The Good Neighbour", job="clear", held="husk",
                 text="Go aboard the Good Neighbour, adrift off %s, and clear the blight out of her garden",
                 brief="Ten of the eleven are gone. I've made the calls, and some of them were hard. But there was a freighter called the Good Neighbour, and her last captain wrote that the cutting had grown right through the mess hall and the crew ate under it. She's adrift now. Something's living in her that shouldn't be.",
                 start=[["Gardener Brindle", "The Fermata", "If it's still alive it'll be somewhere warm. By the reactor, or the kitchen. Please don't step on it. Sorry. I know you wouldn't."]],
                 done=[["Gardener Brindle", "The Fermata", "It's ENORMOUS. Look at it, it's got a spoon grown into it! You brought a piece? You brought a piece with the spoon!"],
                       ["imbry", "The Glasshouse, Crossroads", "Twenty years in the dark, full of blight, and it kept a hand on the kitchen table. I'm not crying. Yes, I am. It's all right."]]),
            dict(kind="land", at="outlaw_port", foe="", tier=1, name="Stolen green", site="cold_frame", job="rescue", race="thessil",
                 text="Land at Cold Frame on Cutpurse and bring out the growers the pirates are keeping there",
                 brief="Something odd. There's fresh fruit in the market at Gallows Rock, and it's ours. Not bought. Grown, by hands I trained. Three of my growers went missing in the spring, and everyone told me people wander off. My people don't wander off. They put down roots.",
                 start=[["imbry", "The Glasshouse, Crossroads", "They'll be frightened, and they'll want to bring the seedlings. Let them. You won't win that one anyway."]],
                 done=[["Osier", "Your ship", "We'd planted the exit. A row of beans, all the way to the fence. Another month and we'd have climbed out. But thank you, this was faster."],
                       ["Osier", "Your ship", "They have one of the cuttings! The pirates! They never knew what it was. They used it to prop a door open. It's on my lap."]]),
            dict(kind="land", at="vharr_gate", foe="", tier=2, name="A handful of home", site="first_garden", job="salvage", quiet=True, wild=1,
                 parts=["Soil from the first tray", "Soil from the second tray", "Soil from the deep tray", "Soil from the broken tray"], box="The soil under the hull",
                 text="Slip past the Vharr to Maw, land by the first garden ship and bring home a handful of soil",
                 brief="It has company now, and it's thinking about it. I can tell. There's one thing left that I know how to give it. The Vharr call the world Maw. We called it Home, which I admit isn't very original. There's a garden ship there that never got off the ground. The soil in her trays is the last of ours.",
                 start=[["imbry", "The Glasshouse, Crossroads", "Don't fight anyone. Please. There's nothing left there to win. Land quietly, fill your pockets, come home."],
                        ["imbry", "The Glasshouse, Crossroads", "I was nine when we left. I remember it smelled of rain. Tell me if it still does."]],
                 done=[["imbry", "The Glasshouse, Crossroads", "You've gone quiet. What is it? What did you find?"]]),
        ],
        ending=dict(who="imbry", frm="The Glasshouse, Crossroads", side="thessil",
                    line="A shoot? A green one? In the soil under the hull? Everybody said that world was dead. I said it. I stood up in front of people and said it. Friend, you're the one who's standing there. What do we do?"),
        finale=[
            dict(label="Bring the shoot home", text="It grows up among family, in the garden aboard the Fermata. The flowers come up gold.",
                 stand={"thessil": 60}, deeds={"imbry": "Carried the last shoot of the Thessil home world to the Fermata"}, flag="bloom_gold",
                 after=[["Gardener Brindle", "The Fermata", "They're opening. All of them. All at once, they're GOLD, nobody told me they'd be gold! Come and see! Come and see!"]],
                 news="The garden aboard the Fermata at Crossroads is in flower for the first time, and it is gold. The Thessil say the colour hasn't been seen since they lost their world.",
                 result="You brought the shoot home. The Fermata's garden is in bloom, and it is gold."),
            dict(label="Leave it where it grew", text="You bring only soil. The flowers come up pink, and the Thessil begin to talk about going back one day.",
                 stand={"thessil": 60}, deeds={"imbry": "Found the Thessil home world alive, and left it that way"}, flag="bloom_pink",
                 after=[["Gardener Brindle", "The Fermata", "They're opening! All of them! Pink, every single one, all the way to the stream! Oh, come and see!"],
                        ["imbry", "The Glasshouse, Crossroads", "It isn't dead. I keep saying it out loud. We've started a list, you know, of what to pack. It'll take fifty years. We're very good at waiting for things to come up."]],
                 news="The garden aboard the Fermata at Crossroads is in flower for the first time. The Thessil have asked for old maps of the world the Vharr took from them, and won't say why, but they are smiling.",
                 result="You left the shoot where it grew. The Fermata's garden is in bloom, and the Thessil world isn't dead."),
        ]),
}
