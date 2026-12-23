"""Act 3 of the main story: the final chapter you get for the war you chose.
Merged into STORIES by content_story.py, which says what every field means.
Runs after "the_hunt". One chain per enemy; the Vharr's is "sixth_ship".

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
"""

WAR_LINES = ["brief", "hail", "allies", "bare", "enter", "land", "cut1", "cut2", "gate", "sketh", "stage2", "stage3", "beaten", "cut3",
             "out_a", "out_b", "sketh_a", "sketh_b", "half", "clear_a", "clear_b", "end_a", "end_b"]

ACT3 = {
    "sixth_ship": dict(
        name="The Sixth Ship", who="talbot", side="concord", org="", need=-100, after=["the_hunt"], war="vharr",
        pitch="The Broodcrown is one jump from Crossroads, and forty voices are inside it. This is where all roads cross.",
        steps=[
            dict(kind="muster", at="crossroads", foe="vharr", tier=2, name="Where the roads cross",
                 text="The Swarm has closed the jump lanes at %s. Break the three spires so your friends can come through",
                 brief="Three thorns the size of towers, one in the mouth of each lane. Nothing jumps in while they stand. There are fleets waiting behind them, pilot. Yours, if you have been kind to people.",
                 lanes=[["concord", "the Concord lane"], ["rust", "the Clan lane"], ["oruun", "the Oruun lane"]],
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
}
