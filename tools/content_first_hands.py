"""The last chapter of a war with the Rustbanner Clans, merged into ACT3 by
content_act3.py, whose header says what every field means.

First hands on a wreck own it: that is the only law the Clans ever agreed on, and
by it an old Oruun ship lies chained in the dry dock of Old Thunder. Nobody in it
is a villain. Three tellings: the sixth ship, cut out of the Broodcrown in a raid
that let the forty singers go (as written); the same when the forty were freed by
the Patient Light first (`later` 1); and a seventh ship, found adrift, when the
sixth went home or was lost in the war with the Vharr (`later` 0).
"""

FIRST_HANDS = dict(
    name="First Hands", who="lamplighter", side="lantern", org="", need=-100, after=["the_hunt"], war="rust",
    pitch="There is an old ship chained up in Old Thunder's dry dock. Its owners want it back, and I want Old Thunder gone. You want to be paid. How well we all fit together.",
    steps=[
        dict(kind="muster", at="anvil", foe="rust", tier=2, name="The chained lanes",
             text="The Clans have shut the jump lanes at %s with old hulks, welded together and hung with guns. Break the three hulks so whoever is with you can come through",
             brief="You'll have heard. Clan wreckers boarded the Broodcrown while she slept, let forty singers walk out of the door, and cut the ship they came in out of her with torches. It is in Old Thunder's dry dock now. The Oruun ask for it, and the Clans say first hands. I have no feelings about it. But Old Thunder sits on every road I use, and I would pay a great deal to see her sit somewhere else.",
             lanes=[["lantern", "the smugglers' lane"], ["vharr", "the Swarm's lane"], ["oruun", "the Oruun lane"]], quiet=["oruun"], spire="chained hulk",
             more={"magistrate_robbed": "lantern", "crown_silent": "vharr"}, guard=["clans_pledged"], thin=["fall_shared"],
             start=[["haldane", "Old Thunder", "Three dead ships in every lane, welded nose to tail. We did it in a night. We were very drunk. Go home, pilot, I don't want to do this with you."],
                    ["lamplighter", "No picture", "She doesn't, either. That is the trouble with those people, you end up liking them. Start with mine, if you'd be so kind."]],
             came={"lantern": ["lamplighter", "No picture", "We're through. Everybody count your fingers. Good evening, Anvil. We are not here, and you did not see us."],
                   "vharr": ["sketh", "Broodcrown", "They came into my ship with fire while we slept. They took our eyes and they were gentle about it. I do not know what to do with that. So I have come here."],
                   "oruun": ["Marune", "The Oruun lane", "One ship, no guns, and me. I flew in that old boat for longer than I like to say. Somebody has to fly her home, child, and nobody else knows where the draughts are."]},
             alone={"lantern": ["lamplighter", "No picture", "Beautifully done. My people will watch from further back. You will understand that they don't know you."],
                    "vharr": ["sketh", "Broodcrown", "The lane is open. I will bring my ship, because I am owed. My small ones will not fly beside you. They remember."],
                    "oruun": ["Marune", "The Oruun lane", "The lane is open. I am only one old woman in a very small ship, but I am coming through it."]},
             done=[["haldane", "Old Thunder", "That's all three. Right. Tomorrow, then. You know there's a custom, the night before? Nobody lifts a hand. Your side drinks with ours. Berth's open, and so's the bar."],
                   ["lamplighter", "No picture", "She means it. It is the only invitation in this galaxy that has never once been a trap. Do go. Take a coat, the place is all draughts."]]),
        dict(kind="talk", mother="ship:rust", bring=["ship:rust", "anvil"], foe="", tier=2, name="The last round", npc="haldane", npc_name="Warmaster Haldane",
             text="Dock with Old Thunder at Anvil under the Clans' own custom, drink with the people you fight tomorrow, and settle how it starts",
             brief="Tonight you are a guest, and nobody aboard will lay a finger on you. They will talk, though. My advice is not to listen. Nobody has ever taken it.",
             start=[["haldane", "Old Thunder", "Guns on the hook, pilot. You get them back in the morning. First round is on whoever loses, so we'll settle up after."]],
             stops=[
                 dict(key="tarn", name="Josie Tarn", fl=0, x=47.0, y=25.8, look=["person", "smuggler"], where="Scrap Row", lines=[
                     "Josie Tarn. Locks, chains, one cathedral. That's my third free drink. I've never been so well looked after by people I'm robbing.",
                     "I had a look at that ship. Two big chains on her and a lot of small ones. One's made fast up in the container yard. The other runs right into the foundry, to a winch the size of a house.",
                     "There's three of Sketh's soldiers at the end table. Somebody gave them a deck of cards. I think they're winning."],
                     ask=dict(who="Josie Tarn", frm="Old Thunder, Scrap Row", side="lantern",
                              line="You've three seats behind you tomorrow. Them or us?",
                              options=[
                                  dict(label="Three of Sketh's soldiers", text="Harder to kill and better shots. They hold a yard while you work.", say="Suits me. I'd only have scratched the paint. If there was any.", vote=0,
                                       stand={"vharr": 3}, flag="bench_claws"),
                                  dict(label="Josie Tarn and two torches", text="Lighter armour, but every chain comes off in half the time. The smugglers will like being asked.", say="Lovely. I'll go easy on the fourth.", vote=0,
                                       stand={"lantern": 30}, flag="bench_torches"),
                              ])),
                 dict(key="brack", name="Dagny Brack", fl=0, x=43.6, y=43.4, look=["person", "dockhand"], where="Dry dock", lines=[
                     "I cut her out myself. Me and thirty others, four hours, and a hive snoring all round us. I carried a singer out on my back. She told me my boots wanted mending.",
                     "First hands on a wreck own it. My mother's mother said that, and nobody ever had to ask what a wreck was. It's what's left when there's nobody home.",
                     "Only, I've been aboard her every night since. She's cold and she's dark, and I keep wiping my feet. I don't know what that means. Get yourself a drink."],
                     lines_if={"fall_shared": ["You. You split Choir Fall with me when you needn't have. I'd sooner it was anybody else out there tomorrow."],
                               "fall_claimed": ["You. Well, at least it isn't anybody I'll be sorry about."]}),
                 dict(key="marune", name="Marune", fl=0, x=30.6, y=44.0, look=["oruun", "elder"], where="Dry dock", if_will="oruun", lines=[
                     "They let me sit with her. Nobody asked who I was. A large man brought me a chair and a blanket, and then he stood there until I had tucked it in.",
                     "They are not wicked, these people. They are only very sure. I have been sure of things too. It passes.",
                     "Forty of us sang in there, and never saw who held the wheel. There was always somebody at the wheel. We used to say good night to them."]),
                 dict(key="kell", name="Forgemistress Kell", fl=0, x=24.0, y=25.6, look=["person", "engineer"], where="The Foundry", after=1, lines=[
                     "You've come to look at it as well. Go on. Four hundred and twelve plates. Every crew of ours that went out into the dark and stopped answering. That one's my brother.",
                     "The Oruun say that ship could hear a lost voice from ten stars off. They heard their own people with it. So I thought, if she can hear them, she can hear ours.",
                     "I'm not keeping her to be cruel. I want one night with her pointed at the dark and somebody listening. Then I'd carry her home on my own back."],
                     lines_if={"keelyard_lit": ["I remember who lit the Keelyard. I'd have asked you for this, you know. If you'd been on our side of it."],
                               "keelyard_sold": ["You sold my press plans, and you've come to my foundry to look at my dead. Look, then. Take your hat off."]},
                     ask=dict(who="kell", frm="Old Thunder, foundry",
                              line="Nobody's asking you to change sides. Only tell me what you'll do when you're standing next to her with a cutter in your hand.",
                              options=[
                                  dict(label="She goes home, whatever it costs", text="A promise. Take the ship back to the Oruun, and the smugglers will remember who kept their word.", say="That's plain. I like plain. I'll be standing in front of her, then, and I'll be sorry.", vote=0, flag="promise_whole"),
                                  dict(label="Somebody will look for your crews", text="A promise. See that the lost are listened for, and the Clans will remember who kept their word.", say="Don't say that if you don't mean it. No, don't say anything else. Drink your drink.", vote=0, flag="promise_crews"),
                              ])),
                 dict(key="haldane", name="Warmaster Haldane", fl=1, x=68.8, y=24.8, look=["none", ""], where="The Wheelhouse", after=2, lines=[
                     "Sit. That's the good bottle. I was keeping it for the end of a war, and then I thought, which one?",
                     "I could give the thing back. I'd be Warmaster till about breakfast. It's the only law we've got that everybody signed. If I bend it for a friend, it's not a law, it's a favour.",
                     "So talk me out of it. Go on, I mean it. No? No. I couldn't either."]),
             ],
             ask=dict(who="haldane", frm="Old Thunder, the Wheelhouse",
                      line="Nobody lifts a hand on the last night. That custom is older than my ship. But your thief friend's been seen by one of my shield engines with a bag, and I've not asked what's in it. I'm asking you. Is the custom good?",
                      options=[
                          dict(label="Break it. Josie does her work", text="One of Old Thunder's three shield projectors is dead when the battle starts. Your line is weaker for it, and the Clans will talk about it for years.",
                               stand={"lantern": 40, "rust": -6}, flag="plan_knife"),
                          dict(label="Keep it. The bag stays shut", text="All three projectors are up, but nobody aboard sleeps badly. Your side has the night to form up, and starts much stronger.",
                               stand={"rust": 4}, flag="plan_custom"),
                      ])),
    ],
    lastwar=dict(
        foe="rust", ally="vharr", at="anvil", ship="Old Thunder", fleet=[122, 104], friends=["lantern"], paint="war_hands", title="First Hands",
        swing={"magistrate_robbed": [0, 6], "plan_custom": [0, 18], "plan_knife": [0, -6], "clans_pledged": [6, 0], "fall_shared": [-6, 0]}, early="plan_knife",
        cut=[[0.35, 0.15], [0.0, 0.0]], ends=["chains", "moot"],
        score={"lanes": "lanes_hands", "eve": "round", "crown": "thunder", "heart": "dock", "boss": "kell", "held": "helm", "home": "home", "trap": "shares", "breakaway": "breakaway"},
        voice=["lamplighter", "No picture"], captain="kell",
        lines=dict(
            brief=["lamplighter", "No picture", "All ships. The large ugly one is Old Thunder. In the middle of her is somebody else's property. Do try to leave the bar standing, I grew fond of it."],
            hail=["haldane", "Old Thunder", "Morning, pilot. Hope your head's as bad as mine. Clans! You know whose dock that is. Fire when you like."],
            allies=["lamplighter", "No picture", "Gallows Rock, on time, for once. Lights off, gentlemen. We were never here."],
            bare=["sketh", "Broodcrown", "Her shields are gone. She is all rust and patches underneath, and still she shoots. Go in at the harbour, small one. I will hold her."],
            enter=["Josie Tarn", "Over the radio", "In by the front, straight past the bar. I left my scarf in there. If you see a scarf."],
            land=["Marune", "Over the radio", "I can see her from the lane, child, right through the hole in the roof. Two great chains. One is up in the container yard. The other goes into the foundry. Mind the cranes, they are swinging on their own."],
            cut1=["Dagny Brack", "Loudspeaker", "That's the yard chain! All right, everybody whose job isn't shooting, get to the boats! Take the cat! Somebody take the cat!"],
            cut2=["Marune", "Over the radio", "There go the boxes. The foundry door is clear. There is a light on in there, and somebody is standing in it."],
            gate=["kell", "The foundry", "Leave them be, all of you. This is mine. Come in out of the noise, pilot. Mind the floor, some of it's hot."],
            sketh=["kell", "The foundry", "You see the wall? I've read it every morning for eleven years. I'm not fighting for a ship. I'm fighting for the people on it. Now put your hands up, or put them on something."],
            stage2=["kell", "The foundry", "Still up? Good. I'd hate to lose to somebody soft. Ladle one! Pour! Straight down the shop!"],
            stage3=["kell", "The foundry", "Open the doors. All of them. I've a lot of heat to get rid of and nobody left to shout at but you."],
            beaten=["kell", "The foundry", "That's the hydraulics gone. That's... all right. All right! I'm done. I can't lift the arm. Cut your chain. I'll not watch."],
            cut3=["Marune", "The sixth ship", "She is loose. I am going up to the wheel, to see if she remembers me. It is very dark. Wait. There is... oh. Kell, dear, would you come here a moment?"],
            read1=["Marune", "At the helm", "Put your lamp on the wheel. Do you see it? The rail is worn. Four fingers and a thumb. It is as deep as a spoon."],
            read2=["Marune", "At the helm", "There was always somebody at the wheel. We took it in turns, forty of us, all the way through the dark and all the time in that belly. We never let go of it. Not once. We thought somebody ought to be steering."],
            read3=["kell", "At the helm", "First hands on it. They're still on it. They never came off. ...I cut a chain round this. I had it on my wall as salvage. It was never a wreck. There was somebody home the whole time."],
            out_a=["Marune", "The sixth ship", "Then I shall drive. Everybody off who isn't coming! Oh, listen to her. She has been wanting to do this for years."],
            out_b=["kell", "Every channel", "This is Kell. Shut up, all of you. I've got my hand in a mark that somebody wore with theirs, and I want the moot to hear about it. All of you. Now. Guns off."],
            sketh_a=["kell", "The foundry", "Go on, then. Take her home. You might have asked her to listen, that's all. Just the once."],
            sketh_b=["haldane", "Every channel", "What's a wreck, then? That's what she's asking. No, one at a time! ONE AT A TIME! Pilot, get to your ship. The reactor's cracked and this is going to take all day."],
            half=["Josie Tarn", "Over the radio", "There's a crane coming down! Your side! No, your other side!"],
            clear_a=["lamplighter", "No picture", "There she goes, right through the roof. Magnificent. Every Clan ship with an engine is going after her, so kindly stay close. The Broodcrown is holding a door open."],
            clear_b=["haldane", "Every channel", "All right! A show of hands! Every ship that says you can't have first hands on a thing somebody's still holding, take your finger off the trigger and leave it off!"],
            end_a=["Marune", "The sixth ship", "Home. I have put the lights on. I went round and did every one of them, by hand. Come and see, child, you can see it from the ring."],
            end_b=["haldane", "Every channel", "Carried! It's law. A ship somebody still lives in is never a wreck. Now, Old Thunder's done for, so nobody waste her. Fair shares, everyone. Even him with no picture. Bring your own cutter."]),
        ask=dict(who="Marune", frm="The sixth ship, at the helm", side="oruun",
                 line="She would fly now, this minute, and you were paid to see it. But look at that woman's face. She has a voice that every one of those ships would stop for, and she has just learned something. We could go. Or we could let her tell them. You came all this way. You choose.")),
    finale=[
        dict(label="Take her home", text="Cut the old ship loose and guard her across the battle, with Marune at the helm. You are paid in full, and from now on a smuggler warship flies with you. Old Thunder breaks up. The Clans stay your enemy, and nobody looks for Kell's lost crews.",
             stand={"lantern": 60, "vharr": 8, "rust": -8}, kept={"promise_whole": {"lantern": 30}, "promise_crews": {"rust": -6}}, credits=140000, ally={"lantern": True},
             deeds={"kell": "Lost the old ship, and still reads four hundred and twelve names every morning", "haldane": "Lost Old Thunder over a law she could not bend", "lamplighter": "Paid in full for the end of Old Thunder, and denies all of it"},
             news="OLD THUNDER IS GONE. A freelancer cut the sixth ship out of her dry dock and flew it through the guns to Crossroads, where every light aboard is on. The Oruun have thanked the pilot and asked to be told what it cost. The Clans have not answered, and at Foundry the hammers stopped for a day.",
             flag="hands_home", result="The sixth ship is home at Crossroads with her lights on. A smuggler warship flies with you now, and the Clans will not forget Old Thunder."),
        dict(label="Say it to the moot", text="Let Kell tell every Clan ship what is on that wheel. The fighting stops, the law is changed and the war ends at no cost to you. The Clans and the Oruun will think far more of you. There is very little pay in it, and the smugglers and the Vharr will feel cheated.",
             stand={"rust": 26, "concord": 8, "lantern": -60, "vharr": -8}, kept={"promise_crews": {"rust": 6}, "promise_whole": {"lantern": -20}}, credits=20000, peace=True,
             deeds={"kell": "Told every Clan ship what was worn into the wheel, and heard her first lost crew answer", "haldane": "Changed the oldest law the Clans have, by a show of hands", "lamplighter": "Was given a fair share of Old Thunder, and has not known what to do with it"},
             news="THE CLANS HAVE CHANGED THEIR LAW. In the middle of the battle at Anvil the guns stopped, and then three hundred captains argued for nine hours. A ship somebody still lives in is never a wreck. Old Thunder was too badly hurt to save and has been taken apart, fair shares for all. The sixth ship has gone back into the dark with an Oruun crew to listen for lost ones. This morning the first came home: the Tin Kettle, six hands, eleven years late.",
             flag="hands_moot", result="The war is over and the law is changed. The Oruun take the old ship out to listen for lost crews, and the first one has come home."),
    ],
    later=[
        {   # the sixth went home, or was lost, in the war with the Vharr: another has been found
            "if": ["song_home", "song_lure"],
            "pitch": "Nine Oruun ships set out, and you know where six of them went. The Clans have found the seventh. It is chained up in Old Thunder, its owners want it back, and I want Old Thunder gone. You want to be paid. How well we all fit together.",
            "steps": {
                0: dict(brief="You'll have heard. A Clan crew found an Oruun ship adrift past the last beacon, cold as a stone, nobody aboard. The seventh of nine. It is in Old Thunder's dry dock now. The Oruun ask for it, and the Clans say first hands. I have no feelings about it. But Old Thunder sits on every road I use, and I would pay a great deal to see her sit somewhere else.",
                        came={"vharr": ["sketh", "Broodcrown", "You left us with nobody to steer by. I have not forgotten. But if there is another of the old ships, I would like to see her fly. Only see her. I will hold your line for that."],
                              "oruun": ["Marune", "The Oruun lane", "One ship, no guns, and me. I flew in her sister for longer than I like to say. Somebody has to fly this one home, child, and nobody else knows where the draughts are."]}),
                1: dict(stops={
                    1: dict(lines=[
                        "My crew found her. Nine jumps past anywhere, tumbling, not a light on. I put my hand on her hull and said the words, and that was that. First hands.",
                        "First hands on a wreck own it. My mother's mother said that, and nobody ever had to ask what a wreck was. It's what's left when there's nobody home.",
                        "Only, there was no one in her. No bones, no beds slept in. Just a cup by the wheel. I've been aboard every night since, and I keep wiping my feet. I don't know what that means. Get yourself a drink."]),
                    2: dict(lines=[
                        "They let me sit with her. Nobody asked who I was. A large man brought me a chair and a blanket, and then he stood there until I had tucked it in.",
                        "They are not wicked, these people. They are only very sure. I have been sure of things too. It passes.",
                        "We lost sight of the seventh on the first night. She had the slow engines, and mostly old people. They told us to go on. We could hear them singing behind us for a year."]),
                }),
            },
            "lastwar": dict(
                lines=dict(
                    cut3=["Marune", "The seventh ship", "She is loose. I am going up to the wheel, to see if she is like ours. It is very dark. Wait. There is... oh. Kell, dear, would you come here a moment?"],
                    read2=["Marune", "At the helm", "They were old when they set out. There is a list here, scratched beside the wheel. Whose turn it is. Forty names, then thirty, then nine. Then one name, over and over, all the way down to the floor. She never let go of it. She thought somebody ought to be steering."],
                    read3=["kell", "At the helm", "First hands on it. They're still on it. They never came off till there was nobody left to hold it. ...I had this down as salvage. She wasn't lost. She was still on her way. She was only late."],
                    out_a=["Marune", "The seventh ship", "Then I shall finish it for them. Everybody off who isn't coming! Oh, listen to her. She has been wanting to do this for such a long time."],
                    end_a=["Marune", "The seventh ship", "They have arrived. I have put the lights on. I went round and did every one of them, by hand. Come and see, child, you can see it from the ring."],
                    end_b=["haldane", "Every channel", "Carried! It's law. A ship that's still on her way is never a wreck. Now, Old Thunder's done for, so nobody waste her. Fair shares, everyone. Even him with no picture. Bring your own cutter."]),
                ask=dict(frm="The seventh ship, at the helm")),
            "finale": {
                0: dict(news="OLD THUNDER IS GONE. A freelancer cut the seventh ship out of her dry dock and flew it through the guns to Crossroads, where every light aboard is on. The Oruun have thanked the pilot and asked to be told what it cost. The Clans have not answered, and at Foundry the hammers stopped for a day.",
                        result="The seventh ship has reached Crossroads at last, with her lights on. A smuggler warship flies with you now, and the Clans will not forget Old Thunder."),
                1: dict(news="THE CLANS HAVE CHANGED THEIR LAW. In the middle of the battle at Anvil the guns stopped, and then three hundred captains argued for nine hours. A ship that is still on her way is never a wreck. Old Thunder was too badly hurt to save and has been taken apart, fair shares for all. The seventh ship has gone back into the dark with an Oruun crew to listen for lost ones. This morning the first came home: the Tin Kettle, six hands, eleven years late.",
                        result="The war is over and the law is changed. The Oruun take the seventh ship out to listen for lost crews, and the first one has come home."),
            },
        },
        {   # the forty were already home by the Patient Light
            "if": ["light_trade", "light_all"],
            "steps": {
                0: dict(brief="You'll have heard. The forty went home, and left their old ship behind in the Broodcrown, grown in like a tooth. So Clan wreckers went and cut it out one night with torches. It is in Old Thunder's dry dock now. The Oruun ask for it, and the Clans say first hands. I have no feelings about it. But Old Thunder sits on every road I use, and I would pay a great deal to see her sit somewhere else.",
                        came={"vharr": ["sketh", "Broodcrown", "They came into my ship with fire while we slept, and took out a thing that had been in us for longer than I have lived. We do not need it now. There is a hole where it was. I would like to be asked before people make a hole in me."]}),
                1: dict(stops={
                    1: dict(lines=[
                        "I cut her out myself. Me and thirty others, four hours, and a hive snoring all round us. The forty had been gone for weeks. Their cups were still on the hooks.",
                        "First hands on a wreck own it. My mother's mother said that, and nobody ever had to ask what a wreck was. It's what's left when there's nobody home.",
                        "Only, I've been aboard her every night since. She's cold and she's dark, and I keep wiping my feet. I don't know what that means. Get yourself a drink."]),
                }),
            },
        },
    ],
)
