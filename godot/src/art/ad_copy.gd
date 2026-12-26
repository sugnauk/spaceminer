extends RefCounted
## The words on the adverts, campaign posters and news screens (adverts.gd).
## Products are never listed here: ships, dishes, guns and shops come from the
## game's own tables, so whatever is on sale gets advertised. A line below adds
## a slogan where one was written for it.

## Colours of a maker: [back, back lower down, letters, accent].
const MAKERS := {
	"Optimus": ["yellow", "orange", "black", "maroon"], "WarTech": ["coal", "black", "white", "red"], "Helix": ["ice", "sky", "navy", "blue"],
	"Atlas": ["green", "pine", "cream", "yellow"], "Corvane": ["navy", "night", "yellow", "sand"], "Umbra": ["plum", "black", "lilac", "violet"],
	"Tidewright": ["teal", "pine", "cream", "orange"], "Halcyon": ["cream", "sand", "maroon", "red"]}
const MAKER_LINES := {
	"Optimus": ["DIG DEEPER", "THE ROCK LOSES", "BUILT LIKE A QUARRY", "HARD WORK. HARDER HULL."],
	"WarTech": ["SHOOT FIRST", "PEACE HAS A PRICE", "BRING MORE GUN", "THEY WILL MOVE"],
	"Helix": ["GO AND SEE", "FURTHER. LIGHTER.", "THE SKY IS A START", "CLEAN LINES, LONG LEGS"],
	"Atlas": ["IT ALL FITS", "WE CARRY THE GALAXY", "ONE MORE CRATE", "ON TIME SINCE FOREVER"],
	"Corvane": ["COMMAND IT", "ARRIVE IN ORDER", "RANK HAS ITS HULL", "YOUR FLEET AWAITS"],
	"Umbra": ["YOU SAW NOTHING", "NOT ON ANY SCAN", "QUIET IS POWER", "WHO WAS THAT?"],
	"Tidewright": ["ONE CREW'S WRECK...", "WE TOW ANYTHING", "HAUL IT HOME", "TIDE'S IN"],
	"Halcyon": ["TRAVEL WELL", "THE LONG WAY ROUND", "DRESS FOR DINNER", "NEVER HURRY"]}
const SHIPS := {
	"cruiser": "EVERYONE STARTS HERE", "skiff": "THE FIRST OF THE FIRST", "prospector": "YOUR FIRST FORTUNE", "mule": "STUBBORN. RELIABLE.", "sparrow": "SMALL SHIP, BIG SKY", "kestrel": "STRIKE FROM THE SUN",
	"hound": "IT NEVER LOSES A SCENT", "nomad": "HOME IS WHERE YOU PARK", "packhorse": "MORE HOLD PER CREDIT", "dreadminer": "BREAKFAST: ONE ASTEROID", "worldbreaker": "IT IS IN THE NAME",
	"lifeline": "WE COME WHEN YOU CALL", "wraith": "MINE IT. VANISH.", "ghostrunner": "NOTHING TO DECLARE", "culverin": "A GUN WITH A SHIP ON IT", "monarch": "LONG MAY IT REIGN",
	"leviathan": "BRING THE WAREHOUSE", "teamster": "TWO WAGONS. NO WAITING.", "albatross": "A TOWN THAT FLIES", "mistral": "OPEN THE FANS", "aurelia": "DRIFT IN GLASS",
	"nightjar": "SLEEP TIGHT", "stiletto": "ONE CLEAN CUT", "condor": "SEE THEM FIRST", "sojourn": "STAY OUT A WHILE", "seeker": "FIND WHAT THEY MISSED"}
## Dishes, by their key (personal.gd FOODS), and by the place that sells them.
const FOODS := {
	"noodles": "SLURP LOUD", "skewers": "HOT OFF THE COIL", "coffee": "STAY AWAKE. STAY ALIVE.", "brew": "BLACK AS THE VOID", "burger": "HITS LIKE A FREIGHTER", "hotpot": "AFTER A LONG SHIFT",
	"ribs": "BRING A TOWEL", "bun": "BAKED THIS ORBIT", "tea": "BREATHE. SIP.", "sour": "PUCKER UP", "ration": "BETTER THAN IT LOOKS", "fizz": "TASTE THE STATIC",
	"scrap_stew": "NO SCRAP IN IT. MOSTLY.", "hive_jelly": "IT WOBBLES BACK", "orbit_tea": "ONE CUP A ROTATION", "banner_ale": "RAISE THE BANNER", "gold_rum": "SPEND IT ON THIS",
	"lantern_crab": "CLAWS OUT", "gamblers_fizz": "FEELING LUCKY?", "clan_roast": "FEEDS SIX OR ONE", "star_cake": "SAVE A SLICE", "coolant_shot": "NOT ACTUAL COOLANT"}
const FOOD_LINES := {"cafe": ["FRESH THIS HOUR", "TAKE TEN MINUTES", "WARM HANDS, WARM HEART"], "noodles": ["A BOWL FOR THE ROAD", "SEATS AT THE COUNTER", "SECOND BOWL, NO SHAME"],
	"grill": ["FOLLOW THE SMOKE", "SMOKED SINCE DAWN", "EAT WITH YOUR HANDS"], "bar": ["LAST ORDERS NEVER", "ONE FOR THE ORBIT", "CHEERS, SPACER"]}
const FOOD_SHOPS := {"cafe": "LONG HAUL ROASTERS", "noodles": "BELT NOODLES", "grill": "GRAV-GRILL", "bar": "THE SLAG PIT"}
const FOOD_COL := {"cafe": ["brown", "bark", "cream", "orange"], "noodles": ["red", "maroon", "cream", "yellow"], "grill": ["orange", "maroon", "white", "yellow"], "bar": ["yellow", "rust", "black", "white"]}
const HOUSE_LINES := {
	"kessler": ["AN HONEST GUN", "GOOD SHOTS WANTED"], "atlas": ["HOLD YOUR GROUND", "STAND BEHIND IT"], "rust": ["LOUD ON PURPOSE", "IT MIGHT GO OFF"], "vharr": ["IT IS HUNGRY", "FEED IT WELL"],
	"gilded": ["WIN IN STYLE", "DOUBLE OR NOTHING"], "umbra": ["SHH.", "THEY WON'T HEAR"], "wartech": ["BIG. SLOW. FINAL.", "ASK THEM TWICE"], "optimus": ["A TOOL FOR PEOPLE", "GETS THE JOB DONE"],
	"helix": ["CLEAN ENERGY", "FEEL THE HUM"], "corvane": ["ONE PERFECT SHOT", "TAKE YOUR TIME"]}
const HOUSE_COL := {
	"kessler": ["maroon", "bark", "cream", "red"], "atlas": ["pine", "black", "cream", "green"], "rust": ["rust", "bark", "yellow", "orange"], "vharr": ["maroon", "black", "coral", "red"],
	"gilded": ["red", "maroon", "yellow", "white"], "umbra": ["plum", "black", "lilac", "violet"], "wartech": ["coal", "black", "white", "red"], "optimus": ["yellow", "orange", "black", "rust"],
	"helix": ["ice", "sky", "navy", "blue"], "corvane": ["navy", "night", "yellow", "sand"]}

## Shops, by zone (shop_items.gd ZONES): [colours, lines].
const SHOPS := {
	"contracts": [["coal", "black", "yellow", "orange"], ["NEED A JOB?", "WORK. PAID. TODAY."]], "yard": [["sky", "navy", "white", "cyan"], ["FLY HOME IN ONE", "YOUR NEXT HULL"]],
	"cafe": [["brown", "bark", "cream", "orange"], ["COME IN, WARM UP", "COFFEE FIRST"]], "noodles": [["red", "maroon", "cream", "yellow"], ["HUNGRY? OVER HERE!", "NOODLES THIS WAY"]],
	"grill": [["orange", "maroon", "white", "yellow"], ["FOLLOW YOUR NOSE", "COALS ARE HOT"]], "bar": [["black", "bark", "yellow", "orange"], ["COME DOWN AND DRINK", "PULL UP A STOOL"]],
	"food2": [["yellow", "orange", "black", "red"], ["GET UP. GO.", "WAKE THE BEAST"]], "rations": [["olive", "black", "cream", "yellow"], ["PLAN B IS IN STOCK", "WHEN TALKING FAILS"]],
	"barber": [["cyan", "blue", "black", "pink"], ["YOU NEED A CUT", "NEW HEAD, NEW YOU"]], "threads": [["plum", "night", "pink", "lilac"], ["WEAR THE NEBULA", "LOOK EXPENSIVE"]],
	"helmets": [["navy", "night", "yellow", "white"], ["KEEP YOUR HEAD", "FACE THE VOID"]], "armour": [["silver", "coal", "black", "red"], ["BE HARD TO KILL", "WEAR A WALL"]],
	"guns": [["maroon", "black", "white", "red"], ["ARMED IS POLITE", "COME AND HOLD ONE"]], "pharmacy": [["white", "ice", "red", "red"], ["STILL BLEEDING?", "BACK ON YOUR FEET"]],
	"outfit": [["blue", "navy", "white", "cyan"], ["TUNE HER UP", "FASTER BY TONIGHT"]], "outfit2": [["yellow", "orange", "black", "rust"], ["MINE MORE. SLEEP LESS.", "SHARPER BEAMS"]],
	"gear": [["rust", "bark", "yellow", "orange"], ["DRILLS! DRILLS! DRILLS!", "IT'S ONLY DENTED"]], "systems": [["rust", "bark", "cream", "orange"], ["MORE ENGINE", "LOUDER REACTORS"]],
	"ordnance": [["coal", "black", "yellow", "red"], ["SPEAK LOUDLY", "MISSILES IN STOCK"]], "fleet": [["navy", "black", "cyan", "sky"], ["LET THEM DO IT", "HIRE A SWARM (NICE ONE)"]],
	"modules": [["cream", "sand", "teal", "orange"], ["HOME, IN A BOX", "ADD A ROOM"]], "haulers": [["blue", "navy", "white", "yellow"], ["WE'LL FETCH IT", "CREWS WAITING"]],
	"bots": [["teal", "navy", "white", "yellow"], ["MAKE A FRIEND", "BEEP. BOLT. BUDDY."]], "decor": [["green", "pine", "cream", "lime"], ["HOMES NEED PLANTS", "TALK TO A FERN"]],
	"paint": [["black", "plum", "pink", "cyan"], ["COLOUR HER LOUD", "NEVER FLY GREY"]]}

## Campaigns and orders from whoever rules (authority.gd keys). A poster shows a
## face (assets/cast) or, with none, a crest. {who} is the holder of the post
## today, so nobody campaigns after they are gone (people.gd).
const CAMPAIGNS := {
	"concord": [
		{"who": "marchetti", "line": "STEADY HANDS", "foot": "RE-ELECT THE CHANCELLOR", "col": ["navy", "night", "white", "yellow"]},
		{"who": "abara", "line": "COLONIES FIRST", "foot": "ABARA FOR CHANCELLOR", "col": ["orange", "maroon", "white", "yellow"]},
		{"who": "okafor", "line": "DECLARE IT", "foot": "HONEST CARGO, SHORT QUEUES", "col": ["teal", "navy", "white", "cyan"]},
		{"who": "holt", "line": "STAND WATCH", "foot": "JOIN THE CONCORD FLEET", "col": ["blue", "night", "white", "yellow"]},
		{"who": "merriweather", "line": "ROOM TO GROW", "foot": "SETTLE THE GULF", "col": ["green", "pine", "cream", "yellow"]}],
	"free_port": [
		{"who": "abara", "line": "FREE MEANS FREE", "foot": "VOTE ABARA", "col": ["orange", "maroon", "white", "yellow"]},
		{"who": "tarrant", "line": "WHOSE HAUL? OURS.", "foot": "JOIN THE GUILD", "col": ["brown", "bark", "cream", "yellow"]},
		{"who": "marchetti", "line": "SAFER LANES", "foot": "VOTE MARCHETTI", "col": ["navy", "night", "white", "yellow"]}],
	"colony": [
		{"who": "abara", "line": "OUR SOIL, OUR SAY", "foot": "VOTE ABARA", "col": ["orange", "maroon", "white", "yellow"]},
		{"who": "merriweather", "line": "ROOM TO GROW", "foot": "GULF SETTLERS' PACT", "col": ["green", "pine", "cream", "yellow"]}],
	"clans": [
		{"who": "vosk", "line": "HOLD THE BANNER", "foot": "ONE CLAN. MANY FIRES.", "col": ["red", "maroon", "cream", "yellow"]},
		{"who": "haldane", "line": "THE SWARM BLEEDS", "foot": "SAIL WITH THE WARMASTER", "col": ["rust", "bark", "cream", "orange"]},
		{"who": "kell", "line": "BRING ME STEEL", "foot": "THE KEELYARD IS HIRING", "col": ["coal", "black", "orange", "yellow"]}],
	"swarm": [
		{"who": "voice", "line": "BE ONE OF MANY", "foot": "THE VOICE HEARS", "col": ["maroon", "black", "coral", "red"]},
		{"who": "sketh", "line": "FEED THE BROOD", "foot": "NOTHING IS WASTED", "col": ["black", "maroon", "coral", "red"]}],
	"syndicate": [
		{"who": "lamplighter", "line": "PAY ON TIME", "foot": "A FRIENDLY REMINDER", "col": ["black", "night", "yellow", "orange"]}]}
## Notices with no face: [line, foot, colours].
const NOTICES := {
	"concord": [["SEE GLASS? SAY SO.", "REPORT VHARR GLASS TO CUSTOMS", ["white", "ice", "navy", "red"]], ["MIND THE LOCKS", "CHECK YOUR SEAL TWICE", ["yellow", "orange", "black", "red"]], ["HAVE PAPERS READY", "CONCORD CUSTOMS SERVICE", ["blue", "navy", "white", "cyan"]]],
	"free_port": [["NO GUNS ON THE LANES", "FREE-PORT CHARTER", ["yellow", "orange", "black", "red"]], ["TRADE FAIR", "THE CHARTER BOARD IS WATCHING", ["teal", "navy", "white", "yellow"]]],
	"colony": [["SAVE WATER", "THE FERNS NEED IT", ["sky", "blue", "white", "ice"]], ["WE NEED HANDS", "ASK AT THE CONTRACT HUB", ["green", "pine", "cream", "yellow"]]],
	"clans": [["SETTLE IT OUTSIDE", "HOUSE RULES", ["rust", "bark", "cream", "yellow"]], ["LEAVE THE FIRE LIT", "SOMEONE IS COMING HOME", ["maroon", "black", "orange", "yellow"]]],
	"swarm": [["DO NOT TOUCH THE WALLS", "THEY ARE RESTING", ["maroon", "black", "coral", "red"]]],
	"syndicate": [["YOU WERE NEVER HERE", "NEITHER WERE WE", ["black", "night", "lime", "green"]], ["NO BADGES", "NO EXCEPTIONS", ["maroon", "black", "white", "red"]]]}

## What fills the bulletin when little has happened. Colour only: nothing here
## says anything about the state of the galaxy.
const FILLER := [
	["SPORT", "Grav-ball: Kepler Comets edge the Clan Hammers by one in extra time"], ["SPORT", "Sparrow Cup: pilot, 71, wins it for the ninth time"],
	["CULTURE", "Noodle chef sues rival over secret broth. The broth will testify"], ["CULTURE", "Oruun chime choir sells out in four minutes"],
	["SCIENCE", "Study finds asteroids mostly rock"], ["SCIENCE", "Lab bots ask for longer weekends"],
	["LOCAL", "Lost companion bot found running a fruit stall"], ["LOCAL", "Dock cat promoted to harbour master, morale up"],
	["WEATHER", "Solar wind light to moderate. Pack a visor"], ["MONEY", "Experts say ore prices may go up, or down"],
	["TRAFFIC", "Slow cargo queue at the outer beacon. Thank you for not hooting"], ["OPINION", "Your ship does not need a third cup holder. Or does it?"]]
