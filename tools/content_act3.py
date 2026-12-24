"""Act 3 of the main story: the final chapter you get for the war you chose.
Merged into STORIES by content_story.py, which says what every field means.
Runs after "the_hunt". One chain per enemy: against the Vharr "sixth_ship",
against the Concord "patient_light", against the Clans "first_hands" (which is in
content_first_hands.py).

What a final chapter adds to a chain (careers/story.gd, galaxy/war_finale.gd):
  war      the faction you must be at war with (war_side.gd foe()), with one
           friend or more who will come. Call the war off and the chapter waits,
           at no cost; declare it again and it goes on where it stopped
  lastwar  in place of a board finale: a siege with both motherships in it that
           ends inside theirs. foe, ally (whose line you fight in), at (system),
           ship (theirs, in words), fleet [theirs, yours], friends (who may join
           the line), paint and title (what you keep), voice (who talks you through it: [who, where]),
           captain (their commander), lines (WAR_LINES: [who, where, text]) and
           ask, the question whose answers are the two `finale` options
  kind muster   careers/muster.gd: break the spires that close the jump lanes.
           Each lane open brings the fleet waiting behind it, if they trust you.
           `lanes`: [[who, its name]]; `came` and `alone`: what is said when that
           lane opens, by whether they come
  bring    [mothership, system]: she waits there while the step is open
  stops    may have `if_will`: only there while that friend stands with you
  kept     on a finale option: {flag: {standing}} on top of `stand` when that
           promise was made. The card counts it in
  unless   chains that rule this one out once they are finished: [[chain, why]]
  later    {if: [flags], ...}: the same chapter for someone who has already been
           through the other one. Whatever it holds replaces that part of the
           chain (steps and finale by their number); made whole by later(). A list
           of them: the first whose flags are set is the one you get

What earlier decisions change is data too. On a muster: `more` {flag: who, or
"all"}: a ship more through that lane; `guard` [flags]: one more on every spire;
`thin` [flags]: one fewer in each answer; `spire`: what the thing in the lane is
called; `quiet` [who]: they come, but not to fight. On a lastwar: `swing` {flag:
[theirs, yours]} on the strengths at the start, `early` the flag that has one
projector down already, `cut` [[fleets, garrisons], ...] they lose by ending,
`score` {scene: piece} where the music is not the Vharr war's (war_finale.gd),
and `ends`, which two endings are played out over the battlefield (ENDINGS
there). An option with `peace` ends the war at no cost.
"""
from content_first_hands import FIRST_HANDS

WAR_LINES = ["brief", "hail", "allies", "bare", "enter", "land", "cut1", "cut2", "gate", "sketh", "stage2", "stage3", "beaten", "cut3",
             "out_a", "out_b", "sketh_a", "sketh_b", "half", "clear_a", "clear_b", "end_a", "end_b"]
MORE_LINES = ["read1", "read2", "read3"]      # said between `beaten` and `cut3` (heart_raid.gd _reading)

ACT3 = {
    "sixth_ship": dict(
        name="The Sixth Ship", who="talbot", side="concord", org="", need=-100, after=["the_hunt"], war="vharr",
        unless=[["patient_light", "The forty singers are already home"], ["first_hands", "The forty singers are already home"]],
        pitch="The Broodcrown is one jump from Crossroads, and forty voices are inside it. This is where all roads cross.",
        steps=[
            dict(kind="muster", at="crossroads", foe="vharr", tier=2, name="Where the roads cross",
                 text="The Swarm has closed the jump lanes at %s. Break the three spires so your friends can come through",
                 brief="Three thorns the size of towers, one in the mouth of each lane. Nothing jumps in while they stand. There are fleets waiting behind them, pilot. Yours, if you have been kind to people.",
                 lanes=[["concord", "the Concord lane"], ["rust", "the Clan lane"], ["oruun", "the Oruun lane"]],
                 more={"crown_warned": "all", "clans_pledged": "rust"}, guard=["crown_silent"], thin=["hunt_fleet"],
                 start=[["talbot", "Farwatch", "They planted them overnight. Traffic control thought it was weather."],
                        ["voice", "Every channel", "We made the tooth. We made the claw. You were made by nobody, and it shows."],
                        ["sketh", "Open channel", "You came to where the roads cross. So did we. I have shut the doors, so that we may talk alone."]],
                 came={"concord": ["holt", "Steadfast Accord", "Lane is open. All ships, transit. Pilot, nine hundred letters say thank you. Now move over and let my gunners work."],
                       "rust": ["haldane", "Old Thunder", "There's daylight! Go, go, go! Whoever's last through buys for the whole fleet!"],
                       "oruun": ["Envoy Solune", "Crossroads", "We have never flown to a battle before. We are not here to shoot well. We are here because they are ours."]},
                 alone={"concord": ["holt", "Steadfast Accord", "Lane is open. I will hold this station because it is my job. Do not mistake that for my trusting you."],
                        "rust": ["haldane", "Old Thunder", "Lane's open, I see it. The moot says you never earned a barrel from us. Sorry, pilot. Truly."],
                        "oruun": ["Envoy Solune", "Crossroads", "The lane is open."]},
                 done=[["sketh", "Open channel", "So many. For you? I had thought you were one small ship. I see now. You are also a brood."],
                       ["talbot", "Farwatch", "They're through. And something very large just dropped out of the dark beyond the belt. It's humming. Come aboard the Accord, pilot. We have until morning."]]),
            dict(kind="talk", mother="ship:concord", bring=["ship:concord", "crossroads"], foe="", tier=2, name="The night before", npc="holt", npc_name="Admiral Holt",
                 text="Dock with the Steadfast Accord at Crossroads, see the people who are coming with you, and settle how tomorrow is fought",
                 brief="Nobody aboard is sleeping. Go and be not asleep with them. And the admiral has two plans and wants to be talked into one.",
                 start=[["holt", "Steadfast Accord", "Berth one is yours, pilot. There are some people on the harbour deck who say they won't go home until they have seen you."]],
                 stops=[
                     dict(key="ilu", name="Ilu", fl=0, x=58.0, y=28.4, look=["oruun", "singer"], where="Harbour deck", lines=[
                         "I'm not meant to be here. I came in a crate of soup. Please don't tell the envoy. She knows, but don't tell her.",
                         "My grandmother is called Marune. She has been holding the third voice since my mother was small. If she stops, the others lose the note.",
                         "I put me on this. Just me humming, badly. If she hears it she'll know somebody came. Will you play it to her? You don't have to say anything. You're not very good at saying things."]),
                     dict(key="brandt", name="Sergeant Brandt", fl=0, x=66.4, y=28.4, look=["person", "officer"], where="Harbour deck", lines=[
                         "Sergeant Ivo Brandt, boarding. When her shields drop you fly straight down her throat, and somebody sits behind you. The bench holds three.",
                         "They can be three of mine. Or there's a scrapper called Brack over there who has cut open more dead ships than I've had breakfasts. She says the beast is just another hull."],
                         ask=dict(who="Sergeant Brandt", frm="Steadfast Accord, harbour deck", side="concord",
                                  line="Three rifles, or three cutting torches. My people keep you alive. Hers get that ship loose faster. Who's on the bench?",
                                  options=[
                                      dict(label="Three of Brandt's marines", text="Better armour and better shots. They hold the line while you work.", say="Good. They've already drawn lots for the window seat. There is no window.", vote=0,
                                           stand={"concord": 3}, flag="bench_marines"),
                                      dict(label="Dagny Brack's cutters", text="Lighter guns, but every binding comes off in half the time. The Clans will like being asked.", say="Your funeral, pilot. She's good, mind. Don't tell her I said it.", vote=0,
                                           stand={"rust": 4}, flag="bench_cutters"),
                                  ])),
                     dict(key="haldane", name="Warmaster Haldane", fl=1, x=30.6, y=24.4, look=["person", "flannel"], where="War room", if_will="rust", lines=[
                         "Never thought I'd stand in this room without being arrested in it. They gave me tea. In a cup with a handle.",
                         "My people are painting names on their shells. Forty names. Kell got the list from the Hummers. The Oruun. I'm told we say Oruun now.",
                         "I threw Teague out for picking fights that weren't ours. This one isn't ours either. Funny how it doesn't feel like that."]),
                     dict(key="solune", name="Envoy Solune", fl=1, x=33.4, y=29.6, look=["oruun", "clerk"], where="War room", after=1, lines=[
                         "The admiral shows me a map. On it the Broodcrown is a red shape, and our ship is a small white mark at the middle. She drew the white mark herself. I was glad of it.",
                         "They did not only fly that ship, pilot. They are the last who know the old songs whole. The ship carries what we were. The people carry it too."],
                         ask=dict(who="Envoy Solune", frm="Steadfast Accord, war room", side="oruun",
                                  line="You will be the one standing there. I will not be. Tell me what you mean to bring us, so I know what to sing for tonight.",
                                  options=[
                                      dict(label="I'll bring your ship home", text="A promise. Bring her home and the Concord will remember who kept their word.", say="Then I will sing for her, plank by plank. There are no planks. It is an old song.", vote=0, flag="promise_ship"),
                                      dict(label="I'll end this for good", text="A promise. Finish the Swarm's fleet and the Clans will remember who kept their word.", say="I have never sung for that before. I will have to find the words.", vote=0, flag="promise_end"),
                                  ])),
                     dict(key="holt", name="Admiral Holt", fl=1, x=47.4, y=27.4, look=["none", ""], where="Bridge", after=3, lines=[
                         "Three projectors hold her shields up. When the last one goes, her harbour mouth is a hole with nothing in it but teeth. That is your door.",
                         "Don't touch her reactor. The brood is wrapped round that ship and so is the reactor. You go in, you get them loose, and you leave.",
                         "I have never lost a ship I meant to keep. I'd like to go on saying that until about noon."]),
                 ],
                 ask=dict(who="holt", frm="Steadfast Accord, bridge",
                          line="Two ways to do this. I send my best ahead tonight, and one of her projectors is burning when you arrive. Or I keep every hull in the line, and the line holds however long you're in there.",
                          options=[
                              dict(label="Strike first, tonight", text="One of the Broodcrown's three shield projectors is already down when the battle starts. Your line is weaker for it. The Clans like the nerve of it.",
                                   stand={"rust": 4, "concord": -2}, flag="plan_spear"),
                              dict(label="Hold the line together", text="Your side starts much stronger, and all three projectors are up. The admiral wins by supply, not by daring.",
                                   stand={"concord": 4}, flag="plan_wall"),
                          ])),
        ],
        lastwar=dict(
            foe="vharr", ally="concord", at="crossroads", ship="Broodcrown", fleet=[120, 104], friends=["rust", "oruun"], paint="war_sixth", title="Voice of the Sixth",
            swing={"clans_pledged": [0, 6], "plan_wall": [0, 18], "plan_spear": [0, -6], "hunt_fleet": [-6, 0]}, early="plan_spear",
            cut=[[0.25, 0.1], [0.7, 0.3]], ends=["home", "lure"],
            voice=["talbot", "Farwatch"], captain="sketh",
            lines=dict(
                brief=["holt", "Steadfast Accord", "All ships, this is Holt. That thing out there has forty prisoners and we are going to go and get them. Pilot, my line is your line."],
                hail=["sketh", "The Broodcrown", "Do you hear it? They sing us in. They have sung us in all my life. I would not know how to be here without them."],
                allies=["haldane", "Old Thunder", "Clans in the line! Mind the paint, Concord, you're parked on my side!"],
                bare=["holt", "Steadfast Accord", "Her shields are gone! Every gun, cease fire on the hull! Pilot, that's your door. Fly down her throat!"],
                enter=["Sergeant Brandt", "On the bench", "That is a mouth. We are flying into a mouth. I'd like it written down that I said so."],
                land=["talbot", "Farwatch", "I can hear them through your suit. All forty. The ship is grown shut in three places. Two on your way in, one at the heart. Cut the roots and they can move."],
                cut1=["Marune", "The sixth ship", "...who is that? Who is that there? Do not stop the low voices. Somebody has opened a door..."],
                cut2=["Marune", "The sixth ship", "Eleven of us can stand. We can hold a note against them now, a short one. When we sing it, child, run at them."],
                gate=["sketh", "The Broodcrown", "Stop. You are pulling out its eyes. Come to the heart, then, and look at what you are doing."],
                sketh=["sketh", "The Heart", "I was hatched beside this ship. The first thing I ever heard was the third voice. I will not let you make it quiet in here."],
                stage2=["sketh", "The Heart", "It holds. Brood, to me! The floor is ours. The floor is US!"],
                stage3=["Marune", "The sixth ship", "That is fear. Can you not hear it? Under all that noise it is only fear. Sing it down, everyone. Third voice, with me."],
                beaten=["sketh", "The Heart", "Enough. I cannot hear them over you. Do it, then. Cut the last one. I would like to hear them say it themselves."],
                cut3=["Marune", "The sixth ship", "There. Oh, there. I had forgotten I had hands. What is that you are playing? Who is that child? They are very flat. They are wonderful."],
                out_a=["Marune", "The sixth ship", "Then we are leaving. Hold on to something, or run. I would run."],
                out_b=["Marune", "Beside you", "We have set her to sing alone. She knows the way. Now, which of you young people will give me an arm?"],
                sketh_a=["sketh", "The Heart", "It is dark. It is so dark. Go, then. Somebody should."],
                sketh_b=["sketh", "The Heart", "She sings and they all come to her. I hear it too. I think that I will stay and listen."],
                half=["Sergeant Brandt", "Behind you", "The floor's going! That's not a figure of speech, the floor is going!"],
                clear_a=["talbot", "Farwatch", "She's out! The sixth ship is out, she's flying! She hasn't any guns, pilot. Stay on her until she's under ours."],
                clear_b=["talbot", "Farwatch", "All forty are away. And the Swarm... look at them. Every ship they have is turning towards the song. Holt, wait for it."],
                end_a=["Envoy Solune", "Crossroads", "Six. Open every door on the deck. We have to learn how to say six."],
                end_b=["Marune", "Your ship", "Listen. She finished the verse. We left the last note out on purpose, you know, all those years. That was it."]),
            ask=dict(who="Marune", frm="The sixth ship", side="oruun",
                     line="The roots are off. She will fly if we ask her. But hear me. They have followed her voice all their lives, and they would follow it anywhere. We could walk out with you, and leave her singing, and every ship they have would come to her. We talked about it. You came all this way. You choose.")),
        finale=[
            dict(label="Fly her home", text="The old ship tears free and you bring her home with all forty aboard. She has no guns, so you must keep the Swarm off her. Much of their fleet gets away. From now on an Oruun ship flies with you against the Vharr.",
                 stand={"concord": 12, "rust": 4}, kept={"promise_ship": {"concord": 4}, "promise_end": {"rust": -4}}, credits=60000, ally={"oruun": True},
                 deeds={"talbot": "Heard the sixth ship come home", "holt": "Held the line at Crossroads until the sixth ship was through it", "sketh": "Lost the song, and was left in the dark with it"},
                 news="THE SIXTH SHIP IS HOME. She came in under her own song with forty aboard and a freelancer on her wing. At Crossroads the Oruun have opened every door they own. The Broodcrown is gone, and what is left of the Swarm's fleet has run for Broodfall.",
                 flag="song_home", result="The sixth ship is home at Crossroads with all forty singers, and an Oruun ship flies with you against the Vharr."),
            dict(label="Leave her singing", text="All forty leave with you on foot, and the empty ship sings the whole Swarm fleet into your guns. The old ship is lost, and so are the songs kept in her walls. From now on the Vharr send fewer ships against you.",
                 stand={"rust": 12, "concord": 5}, kept={"promise_end": {"rust": 4}, "promise_ship": {"concord": -4}}, credits=90000,
                 deeds={"talbot": "Heard the sixth ship sing her last verse", "holt": "Gave the order to fire at Crossroads, and has not spoken of it", "sketh": "Stayed at the heart to listen"},
                 news="THE SWARM'S FLEET IS GONE. It turned from the battle at Crossroads and flew to a song, and the guns of two fleets were waiting. All forty of the lost Oruun were carried out alive. Their ship was not. The bells in the Oruun quarter rang six times.",
                 flag="song_lure", result="The forty singers are home. Their ship took the Swarm's fleet with it, and the Vharr have fewer ships to send against you."),
        ]),
    "patient_light": dict(
        name="The Patient Light", who="sketh", side="vharr", org="", need=-100, after=["the_hunt"], war="concord",
        pitch="Your Senate has locked up a light for twenty years. It could let forty people stop singing. I would like to hire a thief.",
        steps=[
            dict(kind="muster", at="highbank", foe="concord", tier=2, name="The bank's front door",
                 text="The Concord has shut the jump lanes at %s. Break the three gun towers so whoever is with you can come through",
                 brief="You came to us for money. Good. I understand money. There is a thing in the middle of the Steadfast Accord that shows a ship its way from anywhere to anywhere. Your Senate has kept it in a box since before my brood was hatched. We steer by forty captives, because we have nothing else. Bring me the light, and I will not need them.",
                 lanes=[["vharr", "the Swarm's lane"], ["lantern", "the smugglers' lane"], ["oruun", "the Oruun lane"]], quiet=["oruun"], spire="gun tower",
                 more={"crown_silent": "vharr", "magistrate_robbed": "lantern"}, guard=["crown_warned"], thin=["hunt_kept"],
                 start=[["holt", "Open channel", "This is Fleet Admiral Holt. The lanes to Highbank are closed. I built that wall in one night out of stores, and I counted every bolt. Go home."],
                        ["sketh", "Broodcrown", "She counts bolts. I like her. Break the towers, small one. My brood is waiting in the dark behind the first."]],
                 came={"vharr": ["sketh", "Broodcrown", "There. We are through. My soldiers ask what you are called. I told them you are the one we pay."],
                       "lantern": ["lamplighter", "No picture", "The lane is open and nobody has asked us for papers. I could grow used to this. Lights off, everyone. Good hunting."],
                       "oruun": ["Marune's choir", "The Oruun lane", "We carry no guns. We carry forty beds, and soup. When it is over somebody has to take them home, and we do not mind waiting where it is loud."]},
                 alone={"vharr": ["sketh", "Broodcrown", "The lane is open. My soldiers will not fly for you. They remember what you have cost us. I remember it too, but I can count."],
                        "lantern": ["lamplighter", "No picture", "Lovely work. We shall be watching from a long way off. Nobody here knows you well enough to die near you."],
                        "oruun": ["Marune's choir", "The Oruun lane", "The lane is open."]},
                 done=[["holt", "Open channel", "Three towers. That was eleven months of steel. Very well. Then I'll do it with ships."],
                       ["sketh", "Broodcrown", "Come aboard. You are a guest again. Tomorrow we open a bank."]]),
            dict(kind="talk", mother="ship:vharr", bring=["ship:vharr", "highbank"], foe="", tier=2, name="The night before", npc="sketh", npc_name="Brood-Marshal Sketh",
                 text="Dock with the Broodcrown at Highbank, see who is aboard, and settle how tomorrow is fought",
                 brief="Walk where you like. Nobody will bite. Some of them have asked if they may, and I said no. There is an old woman at the heart who wants to know who you are.",
                 start=[["sketh", "Broodcrown", "The maw is open to you. Mind the floor by the pit. It is asleep."]],
                 stops=[
                     dict(key="tarn", name="Josie Tarn", fl=0, x=47.0, y=26.2, look=["person", "smuggler"], where="Feeding cavern", lines=[
                         "Josie Tarn. Safes, vaults, one cathedral. The Lamplighter sent me and two more, and none of us has touched a wall in here since we came aboard. They're warm.",
                         "There's two locks between the harbour and that vault. One in the gunnery hall and one up in the war room. Concord fleet locks. I could have them open while you're still finding your gun.",
                         "Or you can take three of the big quiet ones standing behind me. They haven't blinked. I don't think they've got the parts."],
                         ask=dict(who="Josie Tarn", frm="Broodcrown, feeding cavern", side="lantern",
                                  line="Your ship has three seats going spare. Us or them?",
                                  options=[
                                      dict(label="Three of Sketh's soldiers", text="Harder to kill and better shots. They hold a room while you work.", say="Fair enough. I'd want them in front of me as well.", vote=0,
                                           stand={"vharr": 3}, flag="bench_brood"),
                                      dict(label="Josie Tarn's safecrackers", text="Lighter armour, but both locks open in half the time. The smugglers will like being asked.", say="Smart. Bring a bag. There's always something else in a vault.", vote=0,
                                           stand={"lantern": 30}, flag="bench_crackers"),
                                  ])),
                     dict(key="lamplighter", name="The Lamplighter", fl=0, x=60.6, y=26.4, look=["person", "smuggler"], where="Feeding cavern", if_will="lantern", lines=[
                         "You haven't seen me. Nobody has. It has been a very good arrangement, and here I am standing in a throat.",
                         "A light like that shows everyone the road. Think about my trade for a moment. My whole business is the dark between two customs posts.",
                         "So if I had my way it would go to the Swarm and stay there. But I have been in this work a long time, and I have never once met a light that stayed where it was put."]),
                     dict(key="marune", name="Marune", fl=0, x=31.6, y=26.0, look=["oruun", "elder"], where="The Heart", after=1, lines=[
                         "Come close, child. I can't turn my head, the ship has hold of it. I am the third voice. There are thirty-nine others behind me and they are all listening, so be polite.",
                         "They tell me you are here for money. I am not cross. I would only like to know the number. We have been guessing. It passes the time.",
                         "Is it true there is a light that knows the way? My grandmother had a song about lamps between the stars. Her people thought it was about dying. I always thought it was about lamps."],
                         ask=dict(who="Marune", frm="Broodcrown, the Heart", side="oruun",
                                  line="Everybody who comes in here wants something for somebody. What do you want, when you are standing in front of it?",
                                  options=[
                                      dict(label="You forty go home. Whatever it costs", text="A promise. Trade the Light for them, and the Vharr will remember who kept their word.", say="Whatever it costs. You say that like someone who has not seen a bill. Thank you, child.", vote=0, flag="promise_forty"),
                                      dict(label="Nobody will ever own it again", text="A promise. Light it for everyone, and the Concord will find it hard to forget who kept their word.", say="Oh, that is a much bigger thing to steal. I will have to tell the others. Listen, they are laughing.", vote=0, flag="promise_free"),
                                  ])),
                     dict(key="sketh", name="Brood-Marshal Sketh", fl=1, x=74.8, y=27.0, look=["none", ""], where="The Eye", after=2, lines=[
                         "Marune holds the third voice. I was hatched beside her. I have never told her that I listen.",
                         "One question, and it is not a test. If there were no money, would you still do this? You need not say. I have watched your face, and I think I am learning to read them.",
                         "The Accord has three shields and then an open door. Your friend with no picture offers to cut one of them tonight, from the inside. It would cost us surprise and some good pilots."]),
                 ],
                 ask=dict(who="sketh", frm="Broodcrown, the Eye",
                          line="Two ways to open a bank. A quiet one goes in tonight and cuts one of her three shields. Or every hull I have stays in one swarm, and we knock. Which?",
                          options=[
                              dict(label="Cut a shield tonight", text="One of the Accord's three shield projectors is already dead when the battle starts. Your line is weaker for it. The smugglers get to say they did it.",
                                   stand={"lantern": 40, "vharr": -2}, flag="plan_dark"),
                              dict(label="Keep the swarm together", text="Your side starts much stronger, and all three projectors are up.",
                                   stand={"vharr": 4}, flag="plan_mass"),
                          ])),
        ],
        lastwar=dict(
            foe="concord", ally="vharr", at="highbank", ship="Steadfast Accord", fleet=[122, 104], friends=["lantern"], paint="war_light", title="Keeper of the Light",
            swing={"magistrate_robbed": [0, 6], "plan_mass": [0, 18], "plan_dark": [0, -6], "hunt_kept": [-6, 0], "crown_warned": [6, 0]}, early="plan_dark",
            cut=[[0.35, 0.15], [0.0, 0.0]], ends=["carry", "beacon"],
            score={"lanes": "lanes_light", "eve": "eve", "crown": "accord", "heart": "vault", "boss": "holt", "held": "file", "home": "beacon", "trap": "beacon", "breakaway": "breakaway"},
            voice=["sketh", "Broodcrown"], captain="holt",
            lines=dict(
                brief=["sketh", "Broodcrown", "Brood, this is Sketh. That white ship has a light in it. We are going to go and ask for it. Do not shoot the small one. It is ours today."],
                hail=["holt", "Steadfast Accord", "Forty years I've kept this fleet fed and flying. You will not get one plate of this ship for free. All guns, by the numbers."],
                allies=["lamplighter", "No picture", "The gentlemen of Gallows Rock have arrived. Put your hands on your valuables, admiral."],
                bare=["sketh", "Broodcrown", "Her shields are off! See how bright she is without them. The harbour, small one. Go in where the soup ships go in!"],
                enter=["Josie Tarn", "Over the radio", "Front door, middle of the day. My mother always said I'd never amount to it."],
                land=["sketh", "Broodcrown", "You are inside her. The vault is at the far end of the street, and it has two locks. One is in the gunnery hall. One is in the war room, up the stairs. Open both and it must open its doors."],
                cut1=["holt", "All decks", "That's the gunnery lock. Somebody aboard has read my own manual. Marines to the Avenue. Clerks, cooks, everyone else, get to the boats. That is an order, not a suggestion."],
                cut2=["sketh", "Broodcrown", "Both! The far doors are moving. I can feel it from here. All forty have stopped singing, to listen."],
                gate=["holt", "The vault", "Come in, then. Leave my marines out of it. They have letters to write home."],
                sketh=["holt", "The vault", "I don't know what's in that case. I was told to guard it and not to ask. I've guarded it for twenty years. Guns, on my mark."],
                stage2=["holt", "The vault", "You're good. Damage control, give me the doors. All of them. Let's see how you do in a corridor."],
                stage3=["holt", "The vault", "What is it doing? It's never done that. It's... all right. All right. If it wants to help, I'll take it."],
                beaten=["holt", "The vault", "Enough. Stand down, all guns. I've nothing left to throw at you, and I'm too old to die for a box."],
                read1=["holt", "The vault", "There's a file in the lock. Senate seal. In twenty years I never opened it, because it said not to. Well. Look what that got me."],
                read2=["holt", "Reading", "\"One lighthouse of the elder kind, still burning. It shows a ship its road from any place to any other. Their builders put the rest out, to strand the Swarm. We found it at the edge of Aurora.\""],
                read3=["holt", "Reading", "\"It would free the forty singers. To use it is to admit we have it. Recommendation: tell nobody. Not the Oruun. Not the admiral.\" Signed Marchetti. Eleven of them signed it."],
                cut3=["holt", "The vault", "I sent nine hundred letters to families from this ship. I told them we didn't know a way. Stand back from the lock. I'll do this one."],
                out_a=["holt", "The vault", "Then take it, and get those people out of there. The reactor's cracked. I've ninety seconds of ship left and I'd like you off it."],
                out_b=["holt", "The vault", "Every channel, open. This is Holt. I'm going to read you all something. Pilot, get to your ship. She won't hold together with that thing awake."],
                sketh_a=["holt", "All decks", "Last boat's away. I'll walk to mine. I've never run on this deck and I shan't start."],
                sketh_b=["holt", "Every channel", "\"Tell nobody. Not the Oruun. Not the admiral.\" That's all of it. That's what we've been dying for. I'm done. Do as you like."],
                half=["Josie Tarn", "Over the radio", "Is the street meant to be on fire? Only I'm looking at it from outside, and it's on fire!"],
                clear_a=["sketh", "Broodcrown", "I see it! Bring it slowly, small one. It has been carried by thieves before. Every fighter they have left is coming for it. Keep them off."],
                clear_b=["Marune", "Broodcrown", "Oh, look at that. Look up, all of you, look up. It was about lamps. I always said so."],
                end_a=["sketh", "Broodcrown", "I can see. All of it, every road. I did not know there were so many. Marune, you can stop now. Marune. You can stop."],
                end_b=["sketh", "Broodcrown", "Everyone can see it. It is not ours. You have cheated me, small one, in front of my whole brood. And I have opened the doors for the forty. I do not understand why I did that. Go away, please, while I think."]),
            ask=dict(who="holt", frm="Steadfast Accord, the vault", side="concord",
                     line="So that's it. It's smaller than I thought. The Swarm's paid you to carry it off, and if you do, forty people sleep in their own beds tonight. Or there's this dial, and the file says what's at the end of it. Every ship there is would see it. Theirs, ours, anyone's. Nobody could own it again. I've had my turn at deciding things in here. It's yours.")),
        finale=[
            dict(label="Trade the Light", text="Carry the Light across the battle to the Broodcrown while the last Concord fighters hunt it. The forty singers walk free. You are paid what you were promised. A Vharr ship flies with you from now on. The Swarm sees further than it ever has, and the Concord stays your enemy.",
                 stand={"vharr": 14, "lantern": 60, "concord": -6}, kept={"promise_forty": {"vharr": 4}, "promise_free": {"vharr": -4}}, credits=140000, ally={"vharr": True},
                 deeds={"sketh": "Saw every road there is, and opened the doors for forty people", "holt": "Lost the Steadfast Accord, and read the file", "marchetti": "Denied that there ever was a light", "lamplighter": "Helped to rob the Concord of its best kept secret"},
                 news="THE STEADFAST ACCORD IS LOST. A freelancer took something out of her and carried it to the Swarm. Within the hour forty Oruun walked out of the Broodcrown alive. The Senate says there was no relic, no file and no light, and will not say what it is that is missing.",
                 flag="light_trade", result="The Broodcrown steers by the Light and the forty singers are home. A Vharr ship flies with you now."),
            dict(label="Light it for everyone", text="Turn it up until every ship in the galaxy can steer by it, and let the admiral read the file aloud. The war ends at no cost to you, and the forty go free. The Chancellor falls. There is little pay in it, the Vharr will feel cheated, and smugglers lose the dark.",
                 stand={"concord": 24, "rust": 10, "vharr": -10, "lantern": -80}, kept={"promise_free": {"concord": 4}, "promise_forty": {"rust": -4}}, credits=20000, peace=True,
                 oust={"marchetti": "Chancellor Marchetti steps down over the file from the Steadfast Accord."},
                 deeds={"holt": "Read the Senate's file aloud on every channel, and stopped her own war", "sketh": "Opened the doors for the forty, and has not explained it", "talbot": "Has slept very little since the Light came on", "marchetti": "Signed the file that hid the Light"},
                 news="THERE IS A LIGHT AT HIGHBANK. Every ship from the Rim to the Reach can see it and steer by it. Fleet Admiral Holt read out the Senate's own file on an open channel, and her captains stopped firing one by one. Chancellor Marchetti has resigned. The Broodcrown has opened its doors, and forty Oruun have walked out.",
                 flag="light_all", result="The Light is lit for everyone, the war is over, and the forty singers are home."),
        ],
        later={
            "if": ["song_home", "song_lure", "hands_home", "hands_moot"],
            "pitch": "Our singers are gone, and we fly blind. Your Senate has had a light in a box for twenty years. I would like to hire a thief.",
            "steps": {
                0: dict(brief="The forty are gone from us. I do not say it to be angry. Since then half my brood flies into rocks. There is a thing in the middle of the Steadfast Accord that shows a ship its way from anywhere to anywhere. Your Senate has kept it in a box for twenty years. Bring it, and I will never need a singer again.",
                        came={"oruun": ["Marune's choir", "The Oruun lane", "We carry no guns. We carry beds, and soup. There will be hurt people when it is over, and we do not mind whose. Marune said you would need us, and that you would not ask."]}),
                1: dict(brief="Walk where you like. Nobody will bite. Some of them have asked if they may, and I said no. There is an old woman at the heart. She came back by herself. I do not understand it at all.",
                        stops={2: dict(lines=[
                            "Hello again, child. Don't look like that. I walked in on my own feet, and I shall walk out on them too. It is very odd to see this room from the front.",
                            "I spent my life telling these people where to go. Now they are lost, and they are frightened, and frightened people take things. I would rather they had a lamp than another forty of us.",
                            "Is it true there is one that knows the way? My grandmother had a song about lamps between the stars. Her people thought it was about dying. I always thought it was about lamps."],
                            ask=dict(options={0: dict(label="They'll never need a singer again", text="A promise. Trade the Light to the Swarm, and the Vharr will remember who kept their word.", say="Never again. Say it to the walls as well, child. They held a great many of us."),
                                              1: dict(say="Oh, that is a much bigger thing to steal. I will have to tell the others. They will laugh until they cough.")}))}),
            },
            "lastwar": dict(
                lines=dict(cut2=["sketh", "Broodcrown", "Both! The far doors are moving. My whole brood has gone quiet. We have been blind for so long."],
                           read3=["holt", "Reading", "\"It would have freed the forty singers, years ago. To use it is to admit we have it. Recommendation: tell nobody. Not the Oruun. Not the admiral.\" Signed Marchetti. Eleven of them signed it."],
                           out_a=["holt", "The vault", "Then take it, and may they never lay a hand on a singer again. The reactor's cracked. I've ninety seconds of ship left and I'd like you off it."],
                           end_a=["sketh", "Broodcrown", "I can see. All of it, every road. I did not know there were so many. Marune, look. You will not have to come back here."],
                           end_b=["sketh", "Broodcrown", "Everyone can see it. It is not ours. You have cheated me, small one, in front of my whole brood. And we are not blind any more. Go away, please, while I think."]),
                ask=dict(line="So that's it. It's smaller than I thought. The Swarm's paid you to carry it off, and if you do, they'll never go looking for singers again. Or there's this dial, and the file says what's at the end of it. Every ship there is would see it. Theirs, ours, anyone's. Nobody could own it again. I've had my turn at deciding things in here. It's yours.")),
            "finale": {
                0: dict(text="Carry the Light across the battle to the Broodcrown while the last Concord fighters hunt it. The Swarm will never need a singer again. You are paid what you were promised. A Vharr ship flies with you from now on. The Swarm sees further than it ever has, and the Concord stays your enemy.",
                        deeds={"sketh": "Saw every road there is, and swore off singers"},
                        news="THE STEADFAST ACCORD IS LOST. A freelancer took something out of her and carried it to the Swarm, and the Swarm has sworn to the Oruun that it will never take another voice. The Senate says there was no relic, no file and no light, and will not say what it is that is missing.",
                        result="The Broodcrown steers by the Light, and will never need another singer. A Vharr ship flies with you now."),
                1: dict(text="Turn it up until every ship in the galaxy can steer by it, and let the admiral read the file aloud. The war ends at no cost to you. The Chancellor falls. There is little pay in it, the Vharr will feel cheated, and smugglers lose the dark.",
                        deeds={"sketh": "Was cheated of the Light, and can see by it all the same"},
                        news="THERE IS A LIGHT AT HIGHBANK. Every ship from the Rim to the Reach can see it and steer by it. Fleet Admiral Holt read out the Senate's own file on an open channel, and her captains stopped firing one by one. Chancellor Marchetti has resigned. In the Oruun quarter they are singing an old song about lamps.",
                        result="The Light is lit for everyone, and the war is over."),
            },
        }),
    "first_hands": FIRST_HANDS,
}


def later(d, more):
    """A chain as it reads to someone who has been through another one: `more`,
    one of its `later`, laid over it. Lists are changed by number, dicts by key; a list or a
    text given whole replaces what was there."""
    def over(a, b):
        if isinstance(a, dict) and isinstance(b, dict):
            out = dict(a)
            for k, v in b.items():
                out[k] = over(a[k], v) if k in a else v
            return out
        if isinstance(a, list) and isinstance(b, dict):
            assert all(k < len(a) for k in b), b
            return [over(x, b[i]) if i in b else x for i, x in enumerate(a)]
        return b
    more = dict(more)
    cond = more.pop("if")
    whole = over({k: v for k, v in d.items() if k != "later"}, more)
    return {"if": cond, "chain": whole}


for _k, _d in ACT3.items():
    if "later" in _d:
        _d["later"] = [later(_d, _m) for _m in (_d["later"] if isinstance(_d["later"], list) else [_d["later"]])]
