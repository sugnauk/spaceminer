"""Act 2 of the main story (The Sixth Ship): "The Hunt", six missions that end
in choosing who you go to war with. Merged into STORIES by content_story.py,
which says what every field means. Runs after "dead_air" and reads the flags
its decisions left.

What this chain adds to the step table:
  mother   a mothership or war base ("ship:concord", "base:vharr") the step
           happens at instead of `at`. The job follows it when it jumps, and
           the chapter waits while it is lost (story.gd place_wi)
  kind supply    war_jobs.gd: load shells from a barge and dock under fire
  kind warbase   war_jobs.gd: on foot inside an enemy war base, unseen if you
           can: `job` is "listen" (hold still at the nerve knots) or "sabotage"
  kind talk with `mother` has `stops`, people to find on its decks:
           key, name, fl (0 harbour deck, 1 command deck), x and y in tiles;
           look = [kind, name] (person: an onfoot/folk.gd job, oruun: a job
           there, model: a pose prefix, none: already standing there); lines;
           after = how many others you must see first; quiet = it can only be
           done while no one stands close; ask = a question, {who, frm, line,
           side, options}, each option with say (their answer) and vote
  beats    [[who, where, line]] said as the job goes on: one with each wave of
           raiders (supply), or as they appear and at half their leader's hull
           (jumpers)
  after    on a finale option: lines said once it is chosen
  moot     {need, won, lost}: outcomes by the votes your answers earned. `base`
           {flag: votes} is what you bring with you
  easier   on jumpers, {flag: escorts}: how many come, by what you decided
  alt      {flag: {fields}}: a different step when that flag is set
  offers   {flag: helper} on jumpers: who else flies with you
  ways     {way: outcome} on a land step that can end more than one way: the
           scene says which (m.hunt.way) and settle() applies it, with the
           outcome's own `done` lines after the step's

The desert relay (kind land, hunt mode "giant", scene "relay") is played by
planets/giants/relay_hunt.gd; `says` holds the lines said there.

An `ending` whose options carry `war` (a faction) is the choice of who to go
to war with (careers/war_side.gd). Closing the card is an answer too.
"""

CROWN = [
    "...the Crown is fed. The Crown wakes...",
    "...it follows the song to where all roads cross...",
    "...when it opens its mouth there, the five ships will sing as the sixth does...",
]

CROWN_HEARD = [
    ["talbot", "Farwatch", "Where all roads cross. Oh no. It is going to Crossroads. It wants the other five ships."],
    ["Ilu", "Crossroads", "The archivist let me hear it. My grandmother changed one note. We have a word for that note. It means: come closer. Or it means: run. I'm sorry. I'm only eleven."],
]

ACT2 = {
    "the_hunt": dict(
        name="The Hunt", who="talbot", side="concord", org="", need=-100, after=["dead_air"],
        pitch="The Vharr mothership steers by forty stolen voices. Two fleets could go after it, and neither trusts the other. They might trust you.",
        steps=[
            dict(kind="supply", mother="ship:concord", foe="vharr", tier=1, name="The front door",
                 text="Load shells from the supply barge off %s, then dock with the Steadfast Accord under fire",
                 brief="Admiral Holt will see you. She is also being shot at. Bring her shells, she says, and use the front door.",
                 start=[["talbot", "Farwatch", "I told her what the recording is. She said nothing for a while. Then she asked what ship you fly."],
                        ["talbot", "Farwatch", "I have been listening to it at night. All forty of them breathe at the same moment. I wish I had not noticed that."]],
                 beats=[["Barge Six", "Supply barge", "That's the lot, pilot. My last two runners didn't make the harbour. No pressure."],
                        ["holt", "Steadfast Accord", "I have you on my scope. Turret nine has eleven rounds left, and I would like it to have more. Keep flying."]],
                 done=[["holt", "Steadfast Accord", "Shells aboard, and half the Swarm behind you. That is one way to knock."],
                       ["holt", "Steadfast Accord", "There is an Oruun in my war room, and nobody here knows where to look. Come up to the command deck, pilot. Bring your recorder."]]),
            dict(kind="talk", mother="ship:concord", foe="", tier=1, name="The admiral and the envoy", npc="holt", npc_name="Admiral Holt",
                 text="Go aboard the Steadfast Accord, take the lift to the command deck and hear out Envoy Solune and Admiral Holt",
                 brief="The Oruun have sent an envoy to sit at a human war table. That has never happened. Be there.",
                 start=[["talbot", "Farwatch", "Envoy Solune asked for you by name. She has brought a boy with her from the quarter. Be kind to him. You will hear why."]],
                 done=[["Envoy Solune", "War room", "Whatever you choose, choose it where we can hear. We have had enough of silence."]],
                 stops=[
                     dict(key="ilu", name="Ilu", fl=0, x=58.0, y=28.4, look=["oruun", "singer"], where="Harbour deck", lines=[
                         "Are you the pilot with the song? They said I should wait upstairs. I wanted to see the ship you brought it in.",
                         "The third voice, the low one. That is my grandmother. I was not born when they left. I know her because my mother hums the same way when she cooks.",
                         "Everyone upstairs talks about guns. Could you tell them she is still singing? They forget that part."]),
                     dict(key="solune", name="Envoy Solune", fl=1, x=33.4, y=29.6, look=["oruun", "clerk"], where="War room", after=1, lines=[
                         "You are the one who carried the song. We share stations with the Concord. We share water. We have never asked them to die for us.",
                         "Nine ships left our world. Five arrived. We sang for the four, and closed the song, and taught our children it was closed.",
                         "Now there are forty of ours inside that beast, alive, and it uses their voices to find its way. If the admiral burns it, she burns them. Please remember that when she speaks."]),
                     dict(key="holt", name="Admiral Holt", fl=1, x=47.4, y=27.4, look=["none", ""], where="Bridge", after=2, lines=[
                         "I have heard the recording. I have also written nine hundred letters to families this year. Both of those are on my desk.",
                         "I have one mothership and so do they. To win I need to know where the Broodcrown will be before it gets there.",
                         "The voices in your recorder change before every jump. My gunners could learn to hear that."]),
                 ],
                 ask=dict(who="holt", frm="Steadfast Accord, bridge",
                          line="Leave the recorder with my gunners and the Swarm will never surprise this ship again. Or keep it. But the Vharr know who carries it, and they will come and take it.",
                          options=[
                              dict(label="Leave it with the Accord", text="The fleet hears the Swarm coming. Fewer hunters get through to you. The Clans will hear that you gave it away.",
                                   stand={"concord": 6, "rust": -4}, flag="hunt_fleet"),
                              dict(label="Keep it in your own hold", text="It is nobody's weapon but yours. The Clans respect that, and it counts at their table. More hunters come for you.",
                                   stand={"rust": 5, "concord": -3}, flag="hunt_kept"),
                          ])),
            dict(kind="talk", mother="ship:rust", poster="rust", foe="", tier=1, name="The moot on Old Thunder", npc="haldane", npc_name="Warmaster Haldane",
                 text="Go aboard Old Thunder and win over the Clan moot. Three people have a say: Kell in the foundry, Brack in the dry dock and Warmaster Haldane on the bridge",
                 brief="The Clans do not take orders and they do not take sides. They hold a moot, and they shout. Go and be shouted at. Two voices out of three is a pledge.",
                 start=[["haldane", "Old Thunder", "So you're the one Holt sends when she wants a favour and won't ask. Come aboard. Leave the salute at the airlock."],
                        ["haldane", "Old Thunder", "Nobody gives orders on this ship, me included. Talk to Kell. Talk to Brack. If they shout, that's good. It's when they go quiet you've lost them."]],
                 stops=[
                     dict(key="kell", name="Forgemistress Kell", fl=0, x=26.4, y=29.6, look=["person", "engineer"], where="The Foundry", lines=[
                         "Mind your sleeves. So you're the one with the singing box. Everybody wants my guns this week.",
                         "See this one? My brother cast the barrel. It was on the Long Tom when the Swarm took her. We cut it out of a hive two years on, and it still fires.",
                         "The dockers played your song down here last night. Forty hammers stopped at once. I've never heard this foundry quiet before. I didn't like it."],
                          lines_if={"keelyard_sold": ["You've a nerve. My press plans are in every Concord yard, and here you stand in my foundry. Say your piece."]},
                          ask=dict(who="kell", frm="Old Thunder, foundry",
                                   line="They say you work for whoever pays. If I put guns on your friends' ships, who gets the first shot?",
                                   options=[
                                       dict(label="The Swarm, and nobody else", text="She wants to hear a line you won't cross. It wins her voice, and the Swarm hears about it.", vote=1,
                                            stand={"vharr": -5}, say="Good. A gun should know its own mind, and so should you."),
                                       dict(label="Whoever I'm paid to shoot", text="Honest. She laughs and gives you work money, but not her voice.", vote=0, credits=2500,
                                            say="Ha! At least you say it out loud. Here, that's for the honesty. You don't get my vote for it."),
                                   ])),
                     dict(key="brack", name="Dagny Brack", fl=0, x=43.6, y=42.6, look=["person", "dockhand"], where="Dry dock", lines=[
                         "Glasswater. I remember. We drank to the ones the stalkers got.",
                         "I've pulled people out of wrecks for thirty years. You know what they all say first? They ask what year it is. Forty times, somebody will have to answer that."],
                          lines_if={"fall_shared": ["There they are! Fair shares at Choir Fall, and I've told everyone on this deck. You've a voice here already."],
                                    "fall_claimed": ["You. You took Choir Fall for the Concord with my crew's blood still on the ground. I've told everyone on this deck."]},
                          ask=dict(who="Dagny Brack", frm="Old Thunder, dry dock", side="rust",
                                   line="Clan law says first hands on a wreck own it. Now there's a wreck with forty people singing in it. So whose is it?",
                                   options=[
                                       dict(label="First hands. Clan law holds", text="Her crew cheers. The Concord will not like hearing it.", vote=1,
                                            stand={"rust": 4, "concord": -4}, say="Then we'll be there first, and we'll hand your singers out the door ourselves."),
                                       dict(label="It belongs to the people inside", text="The Oruun and the Concord hear of it, and are glad. Brack calls it a pretty thought.", vote=0,
                                            stand={"concord": 5}, say="Pretty. You can't weld with pretty. I'll think on it."),
                                   ])),
                     dict(key="haldane", name="Warmaster Haldane", fl=1, x=68.8, y=24.8, look=["none", ""], where="The Wheelhouse", after=2, lines=[
                         "I've had both of them up here already, shouting. Kell broke a cup.",
                         "People think we're loud because we like a fight. We're loud because everyone here ran from somewhere they weren't allowed to be. The Swarm doesn't argue. That's what frightens me about it."],
                          ask=dict(who="haldane", frm="Old Thunder, the Wheelhouse",
                                   line="Holt wants my ships on her left, under her flag. Say it plain, pilot. Do we fly under the Concord, or beside it?",
                                   options=[
                                       dict(label="Beside it. Your own flag", text="It wins her voice. Admiral Holt wanted one chain of command.", vote=1,
                                            stand={"concord": -4}, say="Beside. I can sell beside."),
                                       dict(label="Under one flag, or you all lose", text="Holt will thank you for trying. Haldane won't.", vote=0,
                                            stand={"concord": 5}, say="You may even be right. Say it more quietly on the way out."),
                                   ])),
                 ],
                 moot=dict(need=2, base={"fall_shared": 1, "hunt_kept": 1, "fall_claimed": -1},
                           won=dict(stand={"rust": 8}, help="rust", flag="clans_pledged", say=["haldane", "Old Thunder", "The moot has spoken, and for once it only said one thing. Our guns are with you against the Swarm."]),
                           lost=dict(stand={"rust": -2}, flag="clans_wait", say=["haldane", "Old Thunder", "The moot says wait. You'll fly the next one without us. Come back with something better than words."]))),
            dict(kind="land", at="haven", foe="", tier=1, name="The desert that sings", site="singing_relay", job="hunt",
                 text="Land on Pithead, cross the sand to the Vharr relay and silence it. Its song has woken something under the desert",
                 brief="The Swarm has a mast in the desert on Pithead, playing your recording to the dark and listening for who answers. Silence it. And walk softly, pilot. Something under the sand has started singing along.",
                 start=[["talbot", "Farwatch", "They made a copy of the song. A mast on Pithead plays it, and three grown throats in the sand pass it on. Then everything goes quiet, and they listen for who sings back."],
                        ["Ilu", "Crossroads", "They play it wrong. It sounds like somebody calling your name in the wrong house."],
                        ["talbot", "Farwatch", "The miners there say the desert hums now. They call it the Undersong, and they have stopped going out. It hunts by footsteps, so keep to the rock when you can."]],
                 hunt=dict(mode="giant", kind="worm", name="The Undersong", scene="relay", weak=0.6, read=[], tries=0, broken=[], says=dict(
                     eaten=[["talbot", "Farwatch", "It took them off the sand like crumbs. They were marching in step, pilot. Do not march."]],
                     relay=[["talbot", "Farwatch", "That's the mast. The miners' breaker is still on its west leg, the yellow box. Pull it and the song stops dead. The thing under you will want to know who stopped it."],
                            ["Ilu", "Crossroads", "Or take the glass, on the other side. That's what sings. The big one follows it. It doesn't care who is holding it, and it doesn't care who is standing there."]],
                     cut=[["Ilu", "Crossroads", "It's quiet. Oh. It heard that too."]],
                     took=[["talbot", "Farwatch", "You have the song now, and it knows. Throw the shard down by one of their throats, get clear, and let it come."],
                           ["voice", "Open channel", "Put that down. It is ours. Put it down!"]],
                     throat=[["talbot", "Farwatch", "One throat gone, and everyone who was guarding it. I find I am not sorry."],
                             ["Ilu", "Crossroads", "One left. It's singing with you now, not with them. Can you hear? It has the low part."]],
                     led=[["Ilu", "Crossroads", "Leave the shard for it. Please. It came all this way."]])),
                 ways={
                     "led": dict(stand={"vharr": -5, "concord": 3}, flag="worm_led",
                                 done=[["talbot", "Farwatch", "The relay is down and the pack that held it is under the desert. When the Swarm comes for your recorder now, it will come with fewer."],
                                       ["Ilu", "Crossroads", "It went down deep, still humming. I think it only wanted somebody to sing with. I know how that is."]]),
                     "slain": dict(stand={"rust": 5, "vharr": -3}, flag="worm_slain",
                                   done=[["haldane", "Old Thunder", "On foot? You killed the Undersong on foot? Kell wants to know what you used. The whole foundry wants to know."],
                                         ["Ilu", "Crossroads", "It only came because it heard us. I'm not angry. I just wanted somebody to say it."]]),
                 }),
            dict(kind="jumpers", at="crossroads", foe="vharr", tier=1, name="They come for the song", cls="corvette", escorts=3, easier={"hunt_fleet": 1, "worm_led": 2}, target="The Listening Pack",
                 text="A Vharr hunter pack has followed the recording to %s. Break it before it finds you docked",
                 brief="Four of their hunters have jumped into Crossroads and they are listening. They know the song is yours. Meet them in the open.",
                 start=[["voice", "Open channel", "The desert is silent. Only one stolen voice still sings, and you carry it. We will take it out of you."]],
                 beats=[["talbot", "Farwatch", "They are holding still. Four warships, holding still at Crossroads to listen. They can hear the recorder in your hold, pilot."],
                        ["voice", "Open channel", "You do not know what it says. You carry it, and you do not know."]],
                 done=[["sketh", "Open channel", "Enough. I am Sketh, and those were my best. I would rather talk to you than keep feeding you hunters."]],
                 ask=dict(who="sketh", frm="Open channel",
                          line="Come to the Hollow Brood as a guest. No tooth will touch you. Walk among us, then say whether we are the monster. Or stay away, and be prey.",
                          options=[
                              dict(label="Go as a guest", text="You walk in by the front door, under Sketh's word. The Swarm thinks better of you. Admiral Holt does not.",
                                   stand={"vharr": 14, "concord": -6}, flag="hunt_guest"),
                              dict(label="Refuse. You will get in anyway", text="No one owes anyone. You go in by the drains, on foot, and the fleet backs you.",
                                   stand={"concord": 5, "rust": 3, "vharr": -4}, flag="hunt_force"),
                          ])),
            dict(kind="warbase", mother="base:vharr", foe="vharr", tier=1, name="Under the Hollow Brood", job="listen",
                 text="Slip into the Vharr war base off %s through its drive glands, and listen at three nerve knots to learn where the Broodcrown goes next",
                 brief="The whole base is one animal, pilot, and it talks to itself. Put the recorder to its nerves and it will tell us where the Broodcrown goes. Try not to wake it.",
                 start=[["sketh", "Open channel", "No guest, then. I will have the floors watched. I would think less of you if you did not come."],
                        ["talbot", "Farwatch", "Come at it from behind. Its guns can't see its own tail. Then in through the drains, I'm sorry to say."]],
                 hears=CROWN,
                 done=[["sketh", "Open channel", "You came by the drains, so nobody has told you why. Scent does not cross between the stars. The Voice cannot call us home. There were lights to steer by once. Somebody put them out."],
                       ["sketh", "Open channel", "Then we found a cold ship, and it sang. You were born, and then you looked for a purpose. I was given the purpose first. I am told yours is the harder way."],
                       *CROWN_HEARD],
                 alt={"hunt_guest": dict(kind="talk", foe="", name="A guest of the Hollow Brood", npc="knots", npc_name="the nerve knots",
                                         text="Dock at the Hollow Brood as Sketh's guest, and quietly put the recorder to three of its nerve knots to learn where the Broodcrown goes next",
                                         brief="You are a guest, so walk like one. The base is one animal and it talks to itself through its nerves. Put the recorder to three of them when nobody is standing close.",
                                         start=[["sketh", "The Hollow Brood", "The maw is open to you, guest. Look at anything. Touch nothing. I will be by the heart, if you have questions. Your kind always has questions."],
                                                ["talbot", "Farwatch", "I would ask them. I would also keep the recorder in your sleeve."]],
                                         done=CROWN_HEARD,
                                         stops=[
                                             dict(key="sketh", name="Brood-Marshal Sketh", fl=0, x=31.0, y=27.6, look=["vharr", ""], where="Feeding cavern", lines=[
                                                 "You think we killed your sixth ship. We found it cold, with its lights out, between two stars. We were starving too.",
                                                 "The brood grew round it to keep the cold off. They sang. My brood had never heard anyone sing. We have not been lost since.",
                                                 "You were born, and then you looked for a purpose. I was given the purpose first. I am told yours is the harder way.",
                                                 "Scent does not cross between the stars. The Voice cannot call us home from there. Once there were lights to steer by, and somebody put them out. Did you think we took your singers for the music?",
                                                 "You ask me to give them back. I ask you what a blind thing should do when you ask for its eyes. Now walk. I must be seen to turn my back on you."]),
                                             dict(key="heart", name="Nerve knot by the heart", fl=0, x=36.6, y=23.0, look=["knot", ""], quiet=True, where="Feeding cavern", lines=[CROWN[0]]),
                                             dict(key="hatch", name="Nerve knot in the hatchery", fl=0, x=34.6, y=40.4, look=["knot", ""], quiet=True, where="Hatchery", lines=[CROWN[1]]),
                                             dict(key="eye", name="Nerve knot under the Eye", fl=1, x=63.4, y=28.2, look=["knot", ""], quiet=True, where="The Eye", after=3, lines=[CROWN[2]]),
                                         ])},
                 ask=dict(who="talbot", frm="Farwatch",
                          line="The Broodcrown is going to Crossroads for the five ships that lived. We know, and they don't know we know. Who do we tell? The Swarm would pay a great deal for us to tell nobody.",
                          options=[
                              dict(label="Warn both fleets", text="The Accord and Old Thunder start moving, and Crossroads gets ready. The Swarm learns who talked.",
                                   stand={"concord": 6, "rust": 6, "vharr": -10}, flag="crown_warned"),
                              dict(label="Sell the Swarm your silence", text="Sketh pays well, and remembers it. When the Broodcrown comes, nobody will be ready.",
                                   stand={"vharr": 12, "concord": -8, "rust": -5}, credits=20000, flag="crown_silent"),
                          ])),
        ],
        ending=dict(who="talbot", frm="Farwatch",
                    line="There is a war coming, and everyone in it wants you. You don't have to choose today. You can fly for wages as long as you like, and a truce can be bought, if you find you picked wrong. But when it starts, who are you against?"),
        finale=[
            dict(label="War on the Vharr", war="vharr", text="Stop the Broodcrown and bring forty voices home. The Oruun, the Concord and the Clans are all behind this one.",
                 stand={"concord": 8, "rust": 6}, deeds={"talbot": "Found the sixth ship's road, and the pilot who would follow it"},
                 news="WAR ON THE SWARM. The freelancer who found the sixth ship says so out loud, and the Oruun sing it down every corridor at Crossroads.",
                 after=[["Envoy Solune", "Crossroads", "Then we open the song again. Every deck, every shift, until they are home."],
                        ["haldane", "Old Thunder", "One enemy, one round for every barrel. The moot's already drinking to you."],
                        ["sketh", "Open channel", "So. You heard all of it, and you chose. I will meet you where the roads cross."]],
                 flag="war_vharr", result="You are at war with the Vharr Swarm."),
            dict(label="War on the Concord", war="concord", text="Break the biggest fleet there is. It also costs you the Oruun, who live among them. Home is Concord space, and they will refuse you there.",
                 stand={"vharr": 12, "lantern": 60, "customs": -60}, deeds={"talbot": "Asked a pilot who they were against, and did not like the answer"},
                 news="A freelancer everyone knows turns on the Concord. The Oruun close their doors to them.",
                 after=[["holt", "Steadfast Accord", "I put your name on the list myself. I left the shells on the manifest. You did fly them well."],
                        ["Ilu", "Crossroads", "They took your picture down in the quarter. I kept mine."],
                        ["sketh", "The Hollow Brood", "A strange thing, to be chosen. The maw stays open."]],
                 flag="war_concord", result="You are at war with the Aurelian Concord."),
            dict(label="War on the Clans", war="rust", text="The moot claims the sixth ship as salvage. The singers may walk free, but the ship stays with the Clans. Take Old Thunder and end that claim. Bannerhold never forgets, and no Clan port will have you.",
                 stand={"vharr": 8, "lantern": 40}, deeds={"talbot": "Watched a pilot pick a fight with people who had never asked for one"},
                 news="A freelancer everyone knows declares war on the Rustbanner Clans over their claim to the sixth ship. Bannerhold nails the name to the door.",
                 after=[["haldane", "Old Thunder", "First hands on a wreck own it. It's the only law we ever agreed on, and you'd go to war over it. You drank our beer, pilot. I'll remember your voice."],
                        ["Envoy Solune", "Crossroads", "It is not a wreck. It is a home with the lights out. But we did not ask for a war over it."],
                        ["Dagny Brack", "Old Thunder", "First hands on a wreck. When it's yours, I'll be there early."]],
                 flag="war_rust", result="You are at war with the Rustbanner Clans."),
        ]),
}
