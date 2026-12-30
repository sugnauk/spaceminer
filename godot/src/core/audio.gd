extends Node
## Sound manager: Music / Ambience / SFX buses, pooled spatial players with
## distance attenuation, per-sound concurrency limits and cooldowns so large
## fleets never become a wall of noise, looping weapon/engine/machinery beds
## and a layered soundtrack that grows with the industrial empire.
##
## The clans' themes and their battle versions lead the music (score.gd,
## g.audio.score); the layered score below is the bed they rest on.
##
## v0.80: the soundtrack is composed (tools/score.py): 2-3 minute tracks in
## sections instead of short loops, plus station and planet themes that
## crossfade in by place (music_place()).
##
## v0.25 (#103): ambience per place (station concourse, hangar, ship
## interior, deep space) crossfaded on the Ambience bus, engines by hull maker, a combat music layer over the calm exploration layer, and
## interface keys "purchase", "panel" and "place" for other code to play.
## Everything here is safe headless: the dummy audio driver plays nothing,
## and the mixing state is plain numbers the tests can read.

var dice := RandomNumberGenerator.new()      # its own: which sounds play hangs on the real clock, and that mustn't move the game's dice
var g
var streams := {}
var pool2d: Array = []
var pool_ui: Array = []
var last := {}            # name -> time last played (real seconds, not g.time)
var playing := {}         # name -> count currently playing
var loops := {}
var stems := {}
var bed_on := false            # the layers are playing (silent ones cost time too)
var bed_pos := 0.0
var layer_vol := {"pad": 1.0, "arp": 0.0, "bass": 0.0, "drums": 0.0, "explore": 0.8}

# ---- ambience per place: quiet filtered-noise beds plus sparse accents
## bed: looped file in assets/ambience; db: its level at full mix (kept low);
## accents: [file, min gap s, max gap s, db] one-shots scattered over the bed.
const ZONES := {
	"concourse": {"bed": "amb_concourse", "db": -21.0, "accents": [["amb_chime", 35.0, 70.0, -19.0], ["amb_steps", 6.0, 14.0, -20.0]]},
	"hangar": {"bed": "amb_hangar", "db": -20.0, "accents": [["amb_clank", 9.0, 22.0, -21.0], ["amb_whir", 6.0, 16.0, -22.0]]},
	"ship": {"bed": "amb_ship", "db": -24.0, "accents": []},
	"space": {"bed": "amb_space", "db": -27.0, "accents": []},
}
const AMB_FADE := 2.5          # seconds to crossfade between places
## System beds (galaxy 5.2): a system's identity `ambience` key picks a bed
## that plays under the deep-space wash while you fly there. Keys with no
## file yet (later batches record them) play nothing.
const SYS_BEDS := {"busy": ["amb_sys_busy", -29.0], "quiet": ["amb_sys_quiet", -28.0], "forge": ["amb_sys_forge", -27.0],
	"hive": ["amb_sys_hive", -28.0], "void": ["amb_sys_void", -29.0], "storm": ["amb_sys_storm", -27.0],
	"wreck": ["amb_sys_wreck", -28.0]}
var sys_bed := ""              # the system bed being heard ("" = none)
var sys_mix := {}              # key -> 0..1 crossfade level
var sys_players := {}          # key -> AudioStreamPlayer
## Music moods (galaxy 5.2): a system's identity `music` key leans the space
## soundtrack's layers (added to their targets in step_music) while you fly
## there, so the Concord's calm lanes, bright capitals and forge worlds sound
## apart on the same score.
const MOODS := {
	"calm": {"arp": -0.2, "drums": -0.35, "explore": 0.1},
	"bright": {"arp": 0.35, "explore": 0.1, "drums": -0.1},
	"industrial": {"bass": 0.45, "drums": 0.3, "explore": -0.25},
	"alien": {"arp": -0.4, "drums": -0.5, "bass": 0.2},
	"tense": {"bass": 0.35, "explore": -0.35, "arp": 0.1},
	"sparse": {"arp": -0.5, "bass": -0.4, "drums": -0.6, "explore": 0.15},
}
var amb_zone := ""             # the place being heard ("" = none)
var amb_mix := {}              # zone -> 0..1 crossfade level
var amb_beds := {}             # zone -> AudioStreamPlayer
var amb_streams := {}          # accent name -> stream
var amb_next := {}             # accent name -> amb_t when it may play next
var amb_pool: Array = []
var amb_t := 0.0               # own clock: g.time stands still while docked

# ---- your ship: engine and moving parts (ship_sound.gd)
const ShipSound := preload("res://src/core/ship_sound.gd")
var ship                       # ShipSound

# ---- sounds of the sound revamp (tools/sound_out.py): name -> [its file in
# assets/sfx/real, how many takes (0: one file, no number), dB on top of what the
# caller asks]. Takes play in turn, so a burst never stutters on one sample.
const REAL := {
	# the old machines (tools/sound_arcade.py)
	"ar_coin": ["ar_coin", 0, -9.0], "ar_shot": ["ar_shot", 0, -15.0], "ar_pop": ["ar_pop", 0, -12.0], "ar_big": ["ar_big", 0, -9.0], "ar_chip": ["ar_chip", 0, -20.0], "ar_hit": ["ar_hit", 0, -8.0], "ar_dive": ["ar_dive", 0, -17.0], "ar_mother": ["ar_mother", 0, -16.0], "ar_step0": ["ar_step0", 0, -11.0], "ar_step1": ["ar_step1", 0, -11.0], "ar_step2": ["ar_step2", 0, -11.0], "ar_step3": ["ar_step3", 0, -11.0], "ar_wave": ["ar_wave", 0, -11.0], "ar_over": ["ar_over", 0, -9.0], "ar_crack": ["ar_crack", 0, -10.0], "ar_pick": ["ar_pick", 0, -12.0], "ar_unload": ["ar_unload", 0, -10.0], "ar_bat": ["ar_bat", 0, -13.0], "ar_plate": ["ar_plate", 0, -13.0], "ar_clank": ["ar_clank", 0, -15.0], "pl_cue": ["pl_cue", 0, -8.0], "pl_ball": ["pl_ball", 0, -7.0], "pl_rail": ["pl_rail", 0, -8.0], "pl_pot": ["pl_pot", 0, -6.0], "dt_hit": ["dt_hit", 0, -5.0], "dt_off": ["dt_off", 0, -9.0], "dt_fly": ["dt_fly", 0, -17.0], "sg_shot": ["sg_shot", 0, -7.0], "sg_tin": ["sg_tin", 0, -8.0], "sg_can": ["sg_can", 0, -8.0], "sg_load": ["sg_load", 0, -10.0],
	"rd_gate": ["rd_gate", 0, -13.0], "rd_clean": ["rd_clean", 0, -9.0], "rd_ring": ["rd_ring", 0, -8.0], "rd_miss": ["rd_miss", 0, -9.0], "rd_count": ["rd_count", 0, -7.0], "rd_go": ["rd_go", 0, -6.0], "rd_bump": ["rd_bump", 0, -7.0], "rd_boost": ["rd_boost", 0, -9.0],
	"ar_best": ["ar_best", 0, -8.0],
	"sw_laser": ["ship_laser", 3, -2.0], "sw_laser_heavy": ["ship_laser_heavy", 3, -2.0], "sw_enemy": ["ship_enemy", 3, 0.0],
	"sw_cannon": ["ship_cannon", 3, -2.0], "sw_capital": ["ship_cannon_heavy", 2, -7.0], "sw_scatter": ["ship_scatter", 2, -2.0],
	"sw_rail": ["ship_rail", 2, -2.0], "sw_rail_charge": ["ship_rail_charge", 0, -11.0], "sw_distort": ["ship_distort", 3, -2.0], "sw_missile": ["ship_missile", 0, -8.0],
	"hit_shield": ["hit_shield", 3, -3.0], "hit_hull": ["hit_hull", 3, -4.0], "hit_take": ["hit_take", 3, -6.0], "ship_break": ["ship_break", 2, -6.0],
	"gun_light": ["foot_pistol", 3, -1.5], "gun_smg": ["foot_smg", 3, -1.5], "gun_rifle": ["foot_rifle", 3, -1.5], "gun_shotgun": ["foot_shotgun", 2, -1.0],
	"gun_dmr": ["foot_dmr", 2, -1.0], "gun_lmg": ["foot_lmg", 3, -1.5], "gun_heavy": ["foot_heavy", 2, -1.0], "gun_thump": ["foot_launcher", 2, -1.5],
	"gun_plasma": ["foot_plasma", 3, -1.5], "gun_rail": ["foot_rail", 2, -1.5], "pump": ["foot_pump", 0, -6.0], "mag_out": ["foot_mag_out", 0, -1.5],
	"mag_in": ["foot_mag_in", 0, -3.0], "bolt": ["foot_bolt", 0, -5.0],
	# the gun houses' guns and their abilities (tools/sound_special.py)
	"gun_lever": ["foot_lever", 2, -1.5], "gun_slab": ["foot_slab", 3, -2.5], "gun_battle": ["foot_battle", 3, -1.0], "gun_drum": ["foot_drum", 3, -1.5], "gun_siege": ["foot_siege", 2, -1.0],
	"gun_sawn": ["foot_sawn", 2, -0.5], "gun_rivet": ["foot_rivet", 3, -3.0], "gun_flame": ["foot_flame", 4, -2.0], "gun_saw": ["foot_saw", 2, -5.0], "gun_spit": ["foot_spit", 3, -3.5],
	"gun_needle": ["foot_needle", 3, -4.0], "gun_bone": ["foot_bone", 2, -2.5], "gun_grub": ["foot_grub", 2, -2.0], "gun_maw": ["foot_maw", 3, -3.5], "gun_royal": ["foot_royal", 2, -2.0],
	"gun_king": ["foot_king", 3, -3.0], "gun_kings": ["foot_kings", 0, -1.0], "gun_jade": ["foot_jade", 3, -3.5], "gun_odds": ["foot_odds", 2, -1.5], "gun_dragon": ["foot_dragon", 2, -1.0],
	"gun_hush": ["foot_hush", 3, -5.0], "gun_patter": ["foot_patter", 3, -6.5], "gun_hex": ["foot_hex", 2, -2.5], "gun_bow": ["foot_bow", 2, -7.0], "gun_night": ["foot_night", 2, -3.0],
	"gun_knuckle": ["foot_knuckle", 2, -1.0], "gun_warhound": ["foot_warhound", 3, -1.5], "gun_ironclad": ["foot_ironclad", 2, -0.5], "gun_rockets": ["foot_rockets", 2, -2.5], "gun_weld": ["foot_weld", 4, -2.5],
	"gun_ram": ["foot_ram", 2, -4.0], "gun_wind": ["foot_wind", 0, -3.5], "gun_sapper": ["foot_sapper", 2, -4.0], "gun_volt": ["foot_volt", 3, -3.0], "gun_echo": ["foot_echo", 3, -4.5],
	"gun_frost": ["foot_frost", 4, -1.5], "gun_prism": ["foot_prism", 2, -4.5], "gun_coil": ["foot_coil", 4, -1.0], "gun_duel": ["foot_duel", 2, -3.5], "gun_verdict": ["foot_verdict", 3, -2.0],
	"gun_gavel": ["foot_gavel", 2, -1.0], "gun_jar": ["foot_jar", 3, -5.0], "gun_lucky": ["foot_lucky", 0, -2.5], "gun_catch": ["foot_catch", 0, -4.5], "gun_clang": ["foot_clang", 2, -3.5],
	"gun_mark": ["foot_mark", 0, -1.0], "gun_nail": ["foot_nail", 2, -4.0], "gun_pop": ["foot_pop", 2, -4.5], "gun_gulp": ["foot_gulp", 0, -2.5], "gun_fade": ["foot_fade", 0, 0.0],
	"gun_curse": ["foot_curse", 0, -4.5], "gun_ice": ["foot_ice", 0, -3.0],
	# ship abilities and ultimates (tools/sound_abilities.py)
	"tell_rockets": ["tell_rockets", 0, -3.0], "tell_ion": ["tell_ion", 0, -3.0], "tell_overdrive": ["tell_overdrive", 0, -3.0], "tell_mines": ["tell_mines", 0, -3.0], "tell_overcharge": ["tell_overcharge", 0, -3.0], "tell_torpedo": ["tell_torpedo", 0, -3.0], "tell_emp": ["tell_emp", 0, -3.0], "tell_arc": ["tell_arc", 0, -3.0], "tell_lance": ["tell_lance", 0, -3.0], "tell_broadside": ["tell_broadside", 0, -3.0], "tell_flak": ["tell_flak", 0, -3.0], "tell_drones": ["tell_drones", 0, -3.0], "tell_gravity": ["tell_gravity", 0, -3.0], "tell_hook": ["tell_hook", 0, -3.0], "tell_ram": ["tell_ram", 0, -3.0], "tell_thermal": ["tell_thermal", 0, -3.0], "tell_cloak": ["tell_cloak", 0, -3.0],      # an enemy winding up (flight/foe_tells.gd)
	"ab_charge": ["ab_charge", 0, 1.0], "ab_lance_charge": ["ab_lance_charge", 0, 3.0], "ult_charge": ["ult_charge", 0, 1.0], "ab_arc": ["ab_arc", 2, -2.5], "ab_emp": ["ab_emp", 0, -0.5],
	"ab_lance": ["ab_lance", 0, -4.0], "ult_lance": ["ult_lance", 0, -3.5], "ab_thermal": ["ab_thermal", 0, 0.0], "ab_ion": ["ab_ion", 2, -1.5], "ab_gravity": ["ab_gravity", 0, 2.5],
	"ab_implode": ["ab_implode", 0, -2.0], "ab_nova": ["ab_nova", 0, -3.0], "ab_seismic": ["ab_seismic", 0, -3.0], "ab_rockets": ["ab_rockets", 2, -1.0], "ab_torpedo": ["ab_torpedo", 0, -2.0],
	"ab_torp_hit": ["ab_torp_hit", 0, -3.0], "ab_drones": ["ab_drones", 0, 0.0], "ab_wing": ["ab_wing", 0, 2.5], "ab_broadside": ["ab_broadside", 0, -3.5], "ab_mine": ["ab_mine", 2, -3.0],
	"ab_mine_blast": ["ab_mine_blast", 2, -3.0], "ab_flak": ["ab_flak", 0, -1.0], "ab_flak_pop": ["ab_flak_pop", 3, -2.5], "ab_shield": ["ab_shield", 0, 0.0], "ab_ram": ["ab_ram", 0, -0.5],
	"ab_ram_hit": ["ab_ram_hit", 2, -3.5], "ab_dash": ["ab_dash", 2, -0.5], "ab_overdrive": ["ab_overdrive", 0, 0.0], "ab_cloak": ["ab_cloak", 0, 2.5], "ab_decoy": ["ab_decoy", 0, 3.0],
	"ab_hook": ["ab_hook", 0, -0.5], "ab_repair": ["ab_repair", 0, 0.5], "ab_paint": ["ab_paint", 0, 3.0], "ab_ready": ["ab_ready", 0, 3.0], "ab_deny": ["ab_deny", 0, 0.0],
	"ab_multi": ["ab_multi", 0, 2.0], "ab_combo": ["ab_combo", 0, -1.0], "ult_ready": ["ult_ready", 0, 0.0],
	# bosses on foot (tools/sound_bosses.py)
	"tin_creak": ["tin_creak", 0, -1.5], "tin_heave": ["tin_heave", 0, 2.0], "tin_cock": ["tin_cock", 0, -5.5], "tin_scrape": ["tin_scrape", 0, -1.5], "tin_drag": ["tin_drag", 0, -0.5], "tin_whistle": ["tin_whistle", 0, 3.0],
	"tin_roar": ["tin_roar", 0, 0.0], "tin_swing": ["tin_swing", 2, -3.0], "tin_slam": ["tin_slam", 2, 1.0], "tin_boom": ["tin_boom", 0, 0.5], "tin_steam": ["tin_steam", 0, 1.0], "tin_flame": ["tin_flame", 0, -0.5],
	"tin_clang": ["tin_clang", 2, -3.0], "tin_vent": ["tin_vent", 0, -1.5], "tin_fall": ["tin_fall", 0, 0.0], "tin_step": ["tin_step", 3, -6.0], "ivy_rasp": ["ivy_rasp", 0, 1.0], "ivy_breath": ["ivy_breath", 0, 2.5],
	"ivy_laugh": ["ivy_laugh", 0, -1.5], "ivy_shovel": ["ivy_shovel", 2, -4.0], "ivy_hum": ["ivy_hum", 0, 1.0], "ivy_swish": ["ivy_swish", 3, -2.0], "ivy_dig": ["ivy_dig", 2, 0.5], "ivy_latch": ["ivy_latch", 0, -2.0],
	"ivy_snap": ["ivy_snap", 0, -5.5], "ivy_scream": ["ivy_scream", 0, 3.0], "ivy_spill": ["ivy_spill", 0, -1.5], "ivy_knock": ["ivy_knock", 0, -1.0], "holt_draw": ["holt_draw", 0, 0.0], "holt_step": ["holt_step", 2, -4.5],
	"holt_swish": ["holt_swish", 3, -1.5], "holt_ring": ["holt_ring", 2, -1.5], "holt_order": ["holt_order", 0, 3.0], "holt_lock": ["holt_lock", 0, -5.0], "holt_whistle": ["holt_whistle", 0, 3.0], "holt_gun": ["holt_gun", 2, 0.5],
	"holt_klaxon": ["holt_klaxon", 0, 3.0], "holt_door": ["holt_door", 0, -2.5], "holt_slam": ["holt_slam", 2, -1.0], "holt_light": ["holt_light", 0, -0.5], "kell_servo": ["kell_servo", 2, -1.5], "kell_claw": ["kell_claw", 0, -4.0],
	"kell_chain": ["kell_chain", 0, -4.0], "kell_horn": ["kell_horn", 0, 1.5], "kell_steam": ["kell_steam", 2, -1.0], "kell_swing": ["kell_swing", 2, -2.0], "kell_hammer": ["kell_hammer", 2, 1.5], "kell_ladle": ["kell_ladle", 0, -2.5],
	"kell_door": ["kell_door", 0, -3.0], "kell_jet": ["kell_jet", 0, -1.5], "kell_pour": ["kell_pour", 0, -2.5], "kell_stamp": ["kell_stamp", 3, 0.0], "kell_ingot": ["kell_ingot", 2, -6.0], "kell_burst": ["kell_burst", 0, -2.5],
	"kell_down": ["kell_down", 0, 0.0], "kell_step": ["kell_step", 3, -5.0], "thorn_growl": ["thorn_growl", 2, -3.5], "thorn_hiss": ["thorn_hiss", 0, 0.5], "thorn_rake": ["thorn_rake", 3, -3.0], "thorn_crouch": ["thorn_crouch", 0, -1.5],
	"thorn_leap": ["thorn_leap", 0, -2.5], "thorn_land": ["thorn_land", 0, -2.0], "thorn_gulp": ["thorn_gulp", 0, -1.0], "thorn_spit": ["thorn_spit", 0, -4.0], "thorn_splash": ["thorn_splash", 2, -4.5], "thorn_whistle": ["thorn_whistle", 0, 3.0],
	"thorn_hound": ["thorn_hound", 3, -5.5], "thorn_creak": ["thorn_creak", 0, -3.5], "thorn_burst": ["thorn_burst", 3, -1.0], "thorn_rustle": ["thorn_rustle", 0, 3.0], "thorn_howl": ["thorn_howl", 0, -4.0], "thorn_hurt": ["thorn_hurt", 2, -3.0],
	"thorn_pant": ["thorn_pant", 0, -1.0], "thorn_step": ["thorn_step", 3, -6.0], "king_heave": ["king_heave", 0, 1.5], "king_grunt": ["king_grunt", 0, -2.0], "king_step": ["king_step", 3, -1.0], "king_crouch": ["king_crouch", 0, 0.5],
	"king_swing": ["king_swing", 2, -2.5], "king_slam": ["king_slam", 3, 2.5], "king_void": ["king_void", 0, -0.5], "king_pull": ["king_pull", 0, -0.5], "king_burst": ["king_burst", 0, 2.5], "king_horns": ["king_horns", 0, -0.5],
	"king_horn": ["king_horn", 2, -0.5], "king_eclipse": ["king_eclipse", 0, -2.5], "king_vent": ["king_vent", 0, -4.0], "king_roar": ["king_roar", 0, 1.0],
	"dax_edge": ["dax_edge", 0, -0.5], "dax_charge": ["dax_charge", 0, -0.5], "dax_snap": ["dax_snap", 0, -1.5], "dax_hold": ["dax_hold", 0, 0.0], "dax_jet": ["dax_jet", 0, -1.0], "dax_dash": ["dax_dash", 0, -2.0],
	"dax_rail": ["dax_rail", 2, 3.0], "dax_swish": ["dax_swish", 2, -2.0], "dax_beep": ["dax_beep", 2, -1.0], "dax_blow": ["dax_blow", 2, 2.5], "dax_arc": ["dax_arc", 0, -0.5], "dax_vent": ["dax_vent", 0, -1.0],
	"dax_fuse": ["dax_fuse", 0, 3.0], "dax_down": ["dax_down", 0, -1.5], "dax_step": ["dax_step", 2, -4.5], "keep_chain": ["keep_chain", 2, -3.0], "keep_creak": ["keep_creak", 0, -3.0], "keep_groan": ["keep_groan", 0, 2.0],
	"keep_grunt": ["keep_grunt", 0, 0.0], "keep_lever": ["keep_lever", 0, -4.0], "keep_rumble": ["keep_rumble", 0, -3.0], "keep_bell": ["keep_bell", 0, -2.0], "keep_sigh": ["keep_sigh", 0, 0.5], "keep_soul": ["keep_soul", 2, 1.0],
	"keep_swing": ["keep_swing", 2, -1.5], "keep_slam": ["keep_slam", 2, 1.5], "keep_shot": ["keep_shot", 2, 1.0], "keep_cough": ["keep_cough", 0, -3.0], "keep_fall": ["keep_fall", 0, -2.5], "vale_draw": ["vale_draw", 0, 0.5],
	"vale_heel": ["vale_heel", 2, -4.5], "vale_tut": ["vale_tut", 0, -4.5], "vale_cock": ["vale_cock", 0, -4.5], "vale_coin": ["vale_coin", 2, -1.5], "vale_smoke": ["vale_smoke", 0, -2.0], "vale_laugh": ["vale_laugh", 0, -3.5],
	"vale_snap": ["vale_snap", 0, -5.0], "vale_swish": ["vale_swish", 2, -2.5], "vale_stick": ["vale_stick", 0, -0.5], "vale_hush": ["vale_hush", 2, -5.5], "vale_guns": ["vale_guns", 2, 1.5], "vale_burst": ["vale_burst", 2, -1.0],
	"vale_hurt": ["vale_hurt", 2, -1.5], "vale_breath": ["vale_breath", 0, 0.0], "vale_count": ["vale_count", 2, -4.5], "green_click": ["green_click", 2, -2.5], "green_hiss": ["green_hiss", 0, -1.0], "green_crouch": ["green_crouch", 0, -1.5],
	"green_leap": ["green_leap", 0, -3.0], "green_land": ["green_land", 2, -0.5], "green_gun": ["green_gun", 2, -3.5], "green_wings": ["green_wings", 0, -0.5], "green_buzz": ["green_buzz", 0, 0.0], "green_pass": ["green_pass", 0, -1.0],
	"green_swish": ["green_swish", 2, -2.0], "green_hook": ["green_hook", 0, -0.5], "green_rattle": ["green_rattle", 0, -4.5], "green_lure": ["green_lure", 0, 1.0], "green_pop": ["green_pop", 2, -4.0], "green_scream": ["green_scream", 0, -1.5],
	"marsh_ring": ["marsh_ring", 0, -0.5], "marsh_step": ["marsh_step", 2, -3.5], "marsh_charge": ["marsh_charge", 0, 2.0], "marsh_sight": ["marsh_sight", 0, -2.0], "marsh_rail": ["marsh_rail", 2, 2.5], "marsh_swish": ["marsh_swish", 2, -1.5],
	"marsh_chime": ["marsh_chime", 2, -1.5], "marsh_salute": ["marsh_salute", 0, -1.5], "marsh_rise": ["marsh_rise", 0, 3.0], "marsh_break": ["marsh_break", 0, 3.0], "marsh_prism": ["marsh_prism", 0, -4.0], "marsh_rack": ["marsh_rack", 0, -6.0],
	"malo_snort": ["malo_snort", 2, -3.0], "malo_grunt": ["malo_grunt", 0, -3.5], "malo_hoof": ["malo_hoof", 0, -4.0], "malo_rev": ["malo_rev", 0, 1.0], "malo_rip": ["malo_rip", 2, -1.0], "malo_slam": ["malo_slam", 2, -1.0],
	"malo_charge": ["malo_charge", 0, -5.5], "malo_crash": ["malo_crash", 0, 1.0], "malo_tear": ["malo_tear", 0, 0.5], "malo_roar": ["malo_roar", 0, -2.5], "malo_throw": ["malo_throw", 2, -5.0], "malo_catch": ["malo_catch", 0, -5.5],
	"malo_load": ["malo_load", 0, -7.0], "malo_pant": ["malo_pant", 0, -2.0], "malo_hurt": ["malo_hurt", 2, -5.5], "malo_step": ["malo_step", 2, -5.5], "ves_swish": ["ves_swish", 2, -1.5], "ves_breath": ["ves_breath", 0, -1.0],
	"ves_dash": ["ves_dash", 2, -3.0], "ves_sight": ["ves_sight", 0, -2.0], "ves_line": ["ves_line", 2, -0.5], "ves_shot": ["ves_shot", 2, -2.0], "ves_bounce": ["ves_bounce", 2, -0.5], "ves_crouch": ["ves_crouch", 0, -2.5],
	"ves_beat": ["ves_beat", 2, -0.5], "ves_whistle": ["ves_whistle", 0, 0.5], "ves_land": ["ves_land", 0, -0.5], "ves_pass": ["ves_pass", 0, 3.0], "ves_pack": ["ves_pack", 0, -5.0], "ves_stick": ["ves_stick", 2, -4.5],
	"ves_boom": ["ves_boom", 2, -0.5], "ves_lamp": ["ves_lamp", 0, -0.5], "ves_cry": ["ves_cry", 0, -1.0], "ves_hurt": ["ves_hurt", 2, -3.5], "ves_step": ["ves_step", 2, -3.0], "ward_grunt": ["ward_grunt", 2, -7.0],
	"ward_click": ["ward_click", 2, -2.5], "ward_heave": ["ward_heave", 0, -2.5], "ward_swing": ["ward_swing", 2, -1.0], "ward_slam": ["ward_slam", 2, 0.5], "ward_hum": ["ward_hum", 0, -1.0], "ward_beat": ["ward_beat", 0, 3.0],
	"ward_rattle": ["ward_rattle", 0, -2.0], "ward_bite": ["ward_bite", 0, -0.5], "ward_fill": ["ward_fill", 0, 0.0], "ward_spit": ["ward_spit", 2, -3.5], "ward_splat": ["ward_splat", 2, -4.5], "ward_hatch": ["ward_hatch", 2, -1.0],
	"ward_scream": ["ward_scream", 0, -4.0], "ward_breath": ["ward_breath", 0, -1.5], "ward_gag": ["ward_gag", 0, -2.5], "ward_step": ["ward_step", 2, -5.5],
	# menus, loot, doors, mining, on foot, creatures (tools/sound_rest.py)
	"tick": ["tick", 3, -4.0], "ui_open": ["ui_open", 0, -2.5], "ui_close": ["ui_close", 0, -2.0], "panel": ["panel", 2, -2.5], "place": ["place", 2, -6.0], "notify": ["notify", 0, -2.5],
	"alert": ["alert", 0, -2.5], "purchase": ["purchase", 0, -3.0], "contract": ["contract", 0, -1.0], "swoop": ["swoop", 0, 0.5], "collect": ["collect", 3, -1.5], "equip": ["equip", 2, -3.0],
	"deliver": ["deliver", 0, -2.0], "upgrade": ["upgrade", 0, -1.5], "build": ["build", 0, -6.5], "research": ["research", 0, -3.0], "discover": ["discover", 0, -1.0], "discover_big": ["discover_big", 0, -2.0],
	"clear": ["clear", 0, -1.5], "achievement": ["achievement", 0, -2.5], "skin": ["skin", 0, -4.0], "clamp": ["clamp", 2, -5.5], "launch": ["launch", 0, 0.0], "hangar_door": ["hangar_door", 0, -5.0],
	"hangar_seal": ["hangar_seal", 0, -4.5], "hangar_klaxon": ["hangar_klaxon", 0, -1.0], "hull_alarm": ["hull_alarm", 0, -1.5], "rock_alarm": ["rock_alarm", 0, -2.0], "overheat": ["overheat", 0, -1.0], "radio_crackle": ["radio_crackle", 0, 0.5],
	"dark_cut": ["dark_cut", 0, 0.0], "dark_lamp": ["dark_lamp", 3, 0.0], "dark_cool": ["dark_cool", 3, 0.0], "dark_ping": ["dark_ping", 0, 0.0], "dark_sweep": ["dark_sweep", 0, 0.0], "dark_whisper": ["dark_whisper", 3, 0.0],      # your lights off (careers/lights_out.gd)
	"light_on": ["light_on", 0, -0.5], "warp": ["warp", 0, -1.5], "pulse": ["pulse", 3, -0.5], "explode": ["explode", 2, -3.0], "break": ["break", 3, -3.5], "break_big": ["break_big", 2, -1.5],
	"laser_spool": ["laser_spool", 0, -1.0], "fracture": ["fracture", 0, 0.5], "rock_creak": ["rock_creak", 2, -1.0], "rock_clean": ["rock_clean", 0, -0.5], "glint": ["glint", 3, -7.0], "crunch": ["crunch", 3, -3.5], "wash_tick": ["wash_tick", 3, -2.0], "wash_clunk": ["wash_clunk", 2, -3.5],
	"wash_done": ["wash_done", 0, -1.0], "foot_hit": ["foot_hit", 3, -4.5], "foot_squelch": ["foot_squelch", 3, -5.0], "foot_kill": ["foot_kill", 3, -4.5], "foot_ward": ["foot_ward", 3, -5.0], "foot_hurt": ["foot_hurt", 3, -2.5],
	"foot_wall": ["foot_wall", 3, -6.5], "foot_ricochet": ["foot_ricochet", 3, -4.0], "foot_whizz": ["foot_whizz", 3, -4.5], "foot_roll": ["foot_roll", 2, -5.5], "foot_slide": ["foot_slide", 3, -5.0], "foot_land": ["foot_land", 2, -2.0], "dry": ["dry", 2, -6.0],
	"slam": ["slam", 2, -2.5], "claw_swipe": ["claw_swipe", 3, -3.5], "or_hum": ["or_hum", 0, 2.0], "or_bell": ["or_bell", 0, 0.0], "or_crack": ["or_crack", 0, -3.0], "or_ring": ["or_ring", 0, -0.5],
	"cat_purr": ["cat_purr", 0, 0.0], "beast_growl": ["beast_growl", 2, -1.5], "beast_roar": ["beast_roar", 2, -2.5], "beast_bite": ["beast_bite", 2, -4.0], "beast_hurt": ["beast_hurt", 2, -2.5], "brood_spine": ["brood_spine", 3, -5.0], "brood_hiss": ["brood_hiss", 2, -3.0],
	"brood_fill": ["brood_fill", 0, -2.5], "brood_spit": ["brood_spit", 2, -4.0], "acid_splash": ["acid_splash", 2, -3.5], "brood_call": ["brood_call", 0, -2.0], "nest_beat": ["nest_beat", 0, 0.0], "nest_door": ["nest_door", 0, -3.5],
	"burrow": ["burrow", 0, -3.0], "wing": ["wing", 2, -4.0],
	"case_search": ["case_search", 3, -3.0], "case_0": ["case_0", 0, -2.5], "case_1": ["case_1", 0, -1.5], "case_2": ["case_2", 0, -0.5], "case_3": ["case_3", 0, 0.0], "loot_search": ["loot_search", 3, -2.5],
	"loot_0": ["loot_0", 0, -2.5], "loot_1": ["loot_1", 0, -1.5], "loot_2": ["loot_2", 0, 0.0], "loot_3": ["loot_3", 0, -1.0],
	# the giant beasts (tools/sound_giants.py)
	"giant_far": ["giant_far", 0, -3.5], "giant_roar": ["giant_roar", 0, -3.0], "giant_growl": ["giant_growl", 2, -3.0], "giant_hurt": ["giant_hurt", 2, -1.5], "giant_death": ["giant_death", 0, -3.0], "giant_rumble": ["giant_rumble", 0, -3.5],
	"giant_burst": ["giant_burst", 2, -1.5], "giant_sand": ["giant_sand", 0, -0.5], "giant_bite": ["giant_bite", 2, -3.5], "giant_spit": ["giant_spit", 2, -3.5], "giant_stone": ["giant_stone", 3, -2.5], "giant_inhale": ["giant_inhale", 0, -2.5],
	"giant_gulp": ["giant_gulp", 0, -2.0], "giant_slam": ["giant_slam", 2, -2.0], "giant_crack": ["giant_crack", 2, -4.0], "giant_tell": ["giant_tell", 0, -1.5], "giant_tired": ["giant_tired", 0, -3.0], "giant_lash": ["giant_lash", 2, -3.0],
	"giant_wave": ["giant_wave", 0, -1.5], "hill_horn": ["hill_horn", 0, 0.0], "hill_call": ["hill_call", 0, -0.5], "hill_roar": ["hill_roar", 0, 0.0], "hill_snort": ["hill_snort", 2, -2.5], "hill_step": ["hill_step", 3, -2.0],
	"hill_rise": ["hill_rise", 0, -4.5], "hill_crash": ["hill_crash", 0, -3.0], "hill_hurt": ["hill_hurt", 2, 0.0], "hill_groan": ["hill_groan", 0, -0.5], "hill_death": ["hill_death", 0, -0.5], "hill_tree": ["hill_tree", 2, -1.5],
	"krak_crack": ["krak_crack", 2, 0.5], "krak_groan": ["krak_groan", 0, 1.5], "krak_burst": ["krak_burst", 0, -2.5], "krak_slam": ["krak_slam", 2, -2.0], "krak_splash": ["krak_splash", 2, -3.0], "krak_drip": ["krak_drip", 2, -1.0],
	"krak_rise": ["krak_rise", 0, -1.0], "krak_whoosh": ["krak_whoosh", 2, -3.0], "krak_sing": ["krak_sing", 0, 1.5], "krak_roar": ["krak_roar", 0, 0.5], "krak_hurt": ["krak_hurt", 2, 0.0], "krak_cut": ["krak_cut", 0, -4.5],
	"krak_spit": ["krak_spit", 2, -3.0], "krak_death": ["krak_death", 0, -2.0], "ray_call": ["ray_call", 0, 1.5], "ray_wing": ["ray_wing", 2, -2.5], "ray_charge": ["ray_charge", 0, 1.0], "ray_strike": ["ray_strike", 2, -3.0],
	"ray_breath": ["ray_breath", 0, -0.5], "ray_tell": ["ray_tell", 0, 0.0], "ray_clap": ["ray_clap", 0, -0.5], "ray_lash": ["ray_lash", 2, -3.0], "ray_pass": ["ray_pass", 0, -1.0], "ray_scream": ["ray_scream", 0, -0.5],
	"ray_orb": ["ray_orb", 2, -2.0], "ray_nova": ["ray_nova", 0, -1.0], "ray_tired": ["ray_tired", 0, 0.5], "ray_feed": ["ray_feed", 0, -1.0], "ray_hurt": ["ray_hurt", 2, 3.0], "ray_cut": ["ray_cut", 0, -3.0],
	"ray_crash": ["ray_crash", 0, -0.5], "sw_creak": ["sw_creak", 2, -4.0], "sw_step": ["sw_step", 3, -4.0], "sw_raise": ["sw_raise", 0, -1.5], "sw_tell": ["sw_tell", 0, -2.5], "sw_spear": ["sw_spear", 2, -0.5],
	"sw_sweep": ["sw_sweep", 2, -1.0], "sw_drop": ["sw_drop", 0, -0.5], "sw_click": ["sw_click", 2, -1.5], "sw_grab": ["sw_grab", 2, 0.0], "sw_roar": ["sw_roar", 0, -1.0], "sw_wake": ["sw_wake", 0, -5.0],
	"sw_hurt": ["sw_hurt", 2, 3.0], "sw_tired": ["sw_tired", 0, -0.5], "sw_crack": ["sw_crack", 2, -1.0], "sw_fell": ["sw_fell", 0, -2.5], "sw_roots": ["sw_roots", 0, -3.0], "sw_snap": ["sw_snap", 0, 0.0],
	"sw_crash": ["sw_crash", 0, -1.0], "vc_burn": ["vc_burn", 2, 1.5], "vc_groan": ["vc_groan", 0, -2.5], "vc_step": ["vc_step", 3, -2.5], "vc_raise": ["vc_raise", 0, -1.5], "vc_tell": ["vc_tell", 0, -2.5],
	"vc_smash": ["vc_smash", 2, 0.5], "vc_sweep": ["vc_sweep", 2, -0.5], "vc_snip": ["vc_snip", 2, -1.5], "vc_scuttle": ["vc_scuttle", 2, -1.0], "vc_rumble": ["vc_rumble", 0, -3.0], "vc_boom": ["vc_boom", 0, -1.0],
	"vc_bomb": ["vc_bomb", 3, -3.0], "vc_splash": ["vc_splash", 2, -2.5], "vc_dive": ["vc_dive", 0, -1.0], "vc_wake": ["vc_wake", 0, 2.0], "vc_surge": ["vc_surge", 0, -2.5], "vc_spray": ["vc_spray", 0, -1.5],
	"vc_grab": ["vc_grab", 2, 0.0], "vc_click": ["vc_click", 2, -3.0], "vc_crash": ["vc_crash", 0, -0.5], "vc_hurt": ["vc_hurt", 2, 3.0], "vc_tired": ["vc_tired", 0, -1.0], "vc_crack": ["vc_crack", 2, -1.0],
	"vc_roar": ["vc_roar", 0, -1.5],
	"foe_light": ["foe_light", 2, -2.0], "foe_smg": ["foe_smg", 2, -3.0], "foe_rifle": ["foe_rifle", 2, 0.0], "foe_shotgun": ["foe_shotgun", 2, 2.0], "foe_dmr": ["foe_dmr", 2, 3.0],
	"part_gear_heavy": ["part_gear_heavy", 0, -9.0], "part_gear_sharp": ["part_gear_sharp", 0, -9.0], "part_gear_soft": ["part_gear_soft", 0, -8.0],
	"part_ramp_heavy": ["part_ramp_heavy", 0, -9.0], "part_ramp_sharp": ["part_ramp_sharp", 0, -9.0], "part_ramp_soft": ["part_ramp_soft", 0, -8.0],
	"part_wings_heavy": ["part_wings_heavy", 0, -9.0], "part_wings_sharp": ["part_wings_sharp", 0, -9.0], "part_wings_soft": ["part_wings_soft", 0, -8.0],
	"part_clamps": ["part_clamps", 0, -9.0], "part_turret": ["part_turret", 0, -15.0], "part_missile": ["part_missile", 0, -14.0], "rcs": ["rcs", 0, -11.0],
}
const ENGINE_ONES := ["start", "push", "kick", "stop"] # eng_<drive>_<these>
var takes := {}                # name -> its takes, when it has more than one
var turn := {}                 # name -> which take is next
var trim := {}                 # name -> dB

const Score := preload("res://src/core/score.gd")
const COMBAT_R := 650.0        # a hostile this close counts as combat
var score                      # the clans' themes (score.gd)

# ---- themes by place (v0.80, tools/score.py): the layered space soundtrack
# plays in space; walking a station (its hangar and
# high street, the ship sales hall or a capital city) crossfades to the
# station theme, a planet's surface to the planet theme.
const THEMES := {"station": "theme_station", "planet": "theme_planet"}
const PLACE_FADE := 3.0        # seconds to crossfade between places
var place := "space"
var place_mix := {"space": 1.0, "station": 0.0, "planet": 0.0}
var theme_players := {}        # place -> player
var theme_pos := {}            # place -> where its track paused (s)

const LIMITS := {"collect": [3, 0.05], "break": [4, 0.06], "break_big": [3, 0.1], "pulse": [4, 0.04], "clamp": [2, 0.2],
	"crunch": [2, 0.25], "deliver": [2, 0.15], "explode": [3, 0.08], "build": [2, 0.2], "tick": [2, 0.05],
	"notify": [1, 1.5], "alert": [1, 0.6], "ui_open": [1, 0.08], "ui_close": [1, 0.08], "swoop": [1, 1.0],
	"purchase": [1, 0.12], "panel": [1, 0.1], "place": [2, 0.08],
	"hangar_klaxon": [2, 0.5], "hangar_door": [2, 0.5], "hangar_seal": [2, 0.3],
	"gun_light": [4, 0.03], "gun_smg": [6, 0.03], "gun_rifle": [4, 0.04], "gun_heavy": [2, 0.12], "gun_shotgun": [2, 0.2],
	"gun_lmg": [6, 0.03], "gun_dmr": [2, 0.2], "gun_thump": [2, 0.2], "gun_plasma": [3, 0.08], "pump": [1, 0.2],
	# the gun houses' guns (gun_data.gd) and abilities (gun_tricks.gd)
	"gun_lever": [2, 0.12], "gun_slab": [3, 0.05], "gun_battle": [4, 0.04], "gun_rail": [2, 0.2], "gun_drum": [3, 0.1], "gun_siege": [2, 0.3],
	"gun_sawn": [2, 0.1], "gun_rivet": [4, 0.04], "gun_flame": [6, 0.09], "gun_saw": [2, 0.1], "gun_spit": [3, 0.06], "gun_needle": [4, 0.04],
	"gun_bone": [2, 0.12], "gun_grub": [2, 0.2], "gun_maw": [4, 0.04], "gun_royal": [2, 0.1], "gun_king": [3, 0.05], "gun_kings": [1, 0.3],
	"gun_jade": [4, 0.04], "gun_odds": [2, 0.2], "gun_dragon": [2, 0.2], "gun_hush": [3, 0.05], "gun_patter": [5, 0.03], "gun_hex": [2, 0.08],
	"gun_bow": [2, 0.1], "gun_night": [2, 0.08], "gun_lucky": [2, 0.05], "gun_catch": [2, 0.05], "gun_clang": [2, 0.08], "gun_mark": [2, 0.1],
	"gun_nail": [2, 0.08], "gun_pop": [2, 0.06], "gun_gulp": [1, 0.2], "gun_fade": [1, 0.3], "gun_curse": [2, 0.12],
	"gun_knuckle": [3, 0.06], "gun_warhound": [4, 0.05], "gun_ironclad": [2, 0.2], "gun_rockets": [2, 0.2], "gun_weld": [5, 0.1], "gun_ram": [2, 0.2],
	"gun_wind": [1, 0.3], "gun_sapper": [2, 0.1], "gun_volt": [4, 0.04], "gun_echo": [4, 0.05], "gun_frost": [5, 0.12], "gun_prism": [2, 0.15],
	"gun_coil": [6, 0.08], "gun_duel": [2, 0.1], "gun_verdict": [4, 0.04], "gun_gavel": [2, 0.2], "gun_jar": [4, 0.04], "gun_ice": [2, 0.15],
	"foe_light": [3, 0.05], "foe_smg": [3, 0.05], "foe_rifle": [3, 0.05], "foe_shotgun": [2, 0.1], "foe_dmr": [2, 0.15],
	"foot_hit": [2, 0.05], "foot_squelch": [2, 0.05], "foot_kill": [2, 0.08], "foot_ward": [2, 0.06], "foot_hurt": [2, 0.09],
	"foot_wall": [2, 0.07], "foot_ricochet": [1, 0.35], "foot_whizz": [2, 0.09], "foot_roll": [1, 0.1], "foot_slide": [2, 0.08], "foot_land": [1, 0.1], "mag_out": [1, 0.1], "mag_in": [1, 0.1], "bolt": [1, 0.1], "dry": [1, 0.05],
	"sw_laser": [5, 0.06], "sw_laser_heavy": [4, 0.08], "sw_capital": [2, 0.15], "sw_rail_charge": [1, 0.4], "sw_missile": [3, 0.12], "rcs": [2, 0.15], "sw_enemy": [5, 0.05], "hit_shield": [3, 0.06], "hit_hull": [3, 0.05], "hit_take": [2, 0.08],
	"ship_break": [3, 0.1], "hull_alarm": [1, 2.5], "sw_cannon": [3, 0.08], "sw_scatter": [2, 0.12], "sw_rail": [2, 0.2], "sw_distort": [4, 0.06],
	"tell_rockets": [2, 0.15], "tell_ion": [2, 0.15], "tell_overdrive": [2, 0.15], "tell_mines": [2, 0.15], "tell_overcharge": [2, 0.15], "tell_torpedo": [2, 0.15], "tell_emp": [2, 0.15], "tell_arc": [2, 0.15], "tell_lance": [2, 0.15], "tell_broadside": [2, 0.15], "tell_flak": [2, 0.15], "tell_drones": [2, 0.15], "tell_gravity": [2, 0.15], "tell_hook": [2, 0.15], "tell_ram": [2, 0.15], "tell_thermal": [2, 0.15], "tell_cloak": [2, 0.15],
	"ab_charge": [1, 0.2], "ab_lance_charge": [1, 0.5], "ab_arc": [2, 0.2], "ab_emp": [1, 0.3], "ab_rockets": [2, 0.2], "ab_lance": [1, 0.3],
	"ab_shield": [1, 0.3], "ab_dash": [2, 0.1], "ab_ready": [1, 0.3], "ab_deny": [1, 0.25], "ab_multi": [1, 0.3],
	"beast_growl": [1, 1.5], "beast_roar": [2, 0.3], "beast_bite": [2, 0.1], "beast_hurt": [2, 0.12], "skin": [1, 0.3], "cat_purr": [1, 1.0],
	"tin_creak": [2, 0.2], "tin_heave": [1, 0.4], "tin_cock": [1, 0.3], "tin_scrape": [2, 0.15], "tin_drag": [2, 0.2], "tin_whistle": [1, 0.4],
	"tin_roar": [1, 0.8], "tin_swing": [2, 0.1], "tin_slam": [2, 0.15], "tin_boom": [1, 0.3], "tin_steam": [1, 0.4], "tin_flame": [1, 0.8],
	"tin_clang": [3, 0.12], "tin_vent": [1, 0.5], "tin_fall": [1, 1.0], "tin_step": [2, 0.08],
	"ivy_rasp": [2, 0.1], "ivy_breath": [2, 0.1], "ivy_laugh": [1, 0.4], "ivy_shovel": [2, 0.1], "ivy_hum": [2, 0.1], "ivy_swish": [2, 0.1],
	"ivy_dig": [2, 0.1], "ivy_latch": [2, 0.1], "ivy_snap": [2, 0.1], "ivy_scream": [1, 0.4], "ivy_spill": [1, 0.4], "ivy_knock": [2, 0.1],
	"dax_edge": [2, 0.1], "dax_charge": [1, 0.4], "dax_snap": [2, 0.1], "dax_hold": [1, 0.4], "dax_jet": [2, 0.1], "dax_dash": [2, 0.1],
	"dax_rail": [2, 0.1], "dax_swish": [2, 0.1], "dax_beep": [2, 0.1], "dax_blow": [2, 0.1], "dax_arc": [1, 0.4], "dax_vent": [1, 0.4],
	"dax_fuse": [1, 0.4], "dax_down": [1, 0.4], "dax_step": [2, 0.1], "keep_chain": [2, 0.1], "keep_creak": [2, 0.1], "keep_groan": [1, 0.4],
	"keep_grunt": [2, 0.1], "keep_lever": [2, 0.1], "keep_rumble": [2, 0.1], "keep_bell": [2, 0.4], "keep_sigh": [2, 0.1], "keep_soul": [2, 0.1],
	"keep_swing": [2, 0.1], "keep_slam": [2, 0.1], "keep_shot": [2, 0.1], "keep_cough": [2, 0.1], "keep_fall": [1, 0.4],
	"vale_draw": [2, 0.1], "vale_heel": [2, 0.1], "vale_tut": [2, 0.1], "vale_cock": [2, 0.1], "vale_coin": [2, 0.1], "vale_smoke": [2, 0.1],
	"vale_laugh": [1, 0.4], "vale_snap": [2, 0.1], "vale_swish": [2, 0.1], "vale_stick": [2, 0.1], "vale_hush": [2, 0.1], "vale_guns": [2, 0.1],
	"vale_burst": [1, 0.4], "vale_hurt": [2, 0.1], "vale_breath": [2, 0.1], "vale_count": [2, 0.1], "green_click": [2, 0.1], "green_hiss": [2, 0.1],
	"green_crouch": [2, 0.1], "green_leap": [2, 0.1], "green_land": [2, 0.1], "green_gun": [2, 0.1], "green_wings": [2, 0.1], "green_buzz": [1, 0.4],
	"green_pass": [2, 0.1], "green_swish": [2, 0.1], "green_hook": [2, 0.1], "green_rattle": [2, 0.1], "green_lure": [2, 0.1], "green_pop": [2, 0.1],
	"green_scream": [1, 0.4], "marsh_ring": [2, 0.1], "marsh_step": [2, 0.1], "marsh_charge": [1, 0.4], "marsh_sight": [2, 0.1], "marsh_rail": [2, 0.1],
	"marsh_swish": [2, 0.1], "marsh_chime": [2, 0.1], "marsh_salute": [2, 0.1], "marsh_rise": [2, 0.1], "marsh_break": [1, 0.4],
	"marsh_prism": [1, 0.4], "marsh_rack": [2, 0.1], "king_heave": [2, 0.1], "king_grunt": [2, 0.1], "king_step": [2, 0.1], "king_crouch": [2, 0.1],
	"king_swing": [2, 0.1], "king_slam": [2, 0.1], "king_void": [1, 0.4], "king_pull": [1, 0.4], "king_burst": [1, 0.4], "king_horns": [2, 0.1],
	"king_horn": [2, 0.1], "king_eclipse": [1, 0.4], "king_vent": [2, 0.1], "king_roar": [1, 0.4],
	"malo_snort": [2, 0.1], "malo_grunt": [2, 0.1], "malo_hoof": [2, 0.1], "malo_rev": [2, 0.1], "malo_rip": [2, 0.1], "malo_slam": [2, 0.1],
	"malo_charge": [2, 0.1], "malo_crash": [2, 0.1], "malo_tear": [1, 0.4], "malo_roar": [1, 0.4], "malo_throw": [2, 0.1], "malo_catch": [2, 0.1],
	"malo_load": [2, 0.1], "malo_pant": [2, 0.1], "malo_hurt": [2, 0.1], "malo_step": [2, 0.1], "ves_swish": [2, 0.1], "ves_breath": [2, 0.1],
	"ves_dash": [2, 0.1], "ves_sight": [2, 0.1], "ves_line": [2, 0.1], "ves_shot": [2, 0.1], "ves_bounce": [2, 0.1], "ves_crouch": [2, 0.1],
	"ves_beat": [2, 0.1], "ves_whistle": [2, 0.1], "ves_land": [2, 0.1], "ves_pass": [2, 0.1], "ves_pack": [2, 0.1], "ves_stick": [2, 0.1],
	"ves_boom": [2, 0.1], "ves_lamp": [2, 0.1], "ves_cry": [1, 0.4], "ves_hurt": [2, 0.1], "ves_step": [2, 0.1], "thorn_growl": [2, 0.1],
	"thorn_hiss": [2, 0.1], "thorn_rake": [2, 0.1], "thorn_crouch": [2, 0.1], "thorn_leap": [2, 0.1], "thorn_land": [2, 0.1], "thorn_gulp": [2, 0.1],
	"thorn_spit": [2, 0.1], "thorn_splash": [2, 0.1], "thorn_whistle": [2, 0.1], "thorn_hound": [2, 0.1], "thorn_creak": [2, 0.1],
	"thorn_burst": [2, 0.1], "thorn_rustle": [2, 0.1], "thorn_howl": [1, 0.4], "thorn_hurt": [2, 0.1], "thorn_pant": [2, 0.1], "thorn_step": [2, 0.1],
	"ward_grunt": [2, 0.1], "ward_click": [2, 0.1], "ward_heave": [2, 0.1], "ward_swing": [2, 0.1], "ward_slam": [2, 0.1], "ward_hum": [1, 0.4],
	"ward_beat": [2, 0.1], "ward_rattle": [2, 0.1], "ward_bite": [2, 0.1], "ward_fill": [2, 0.1], "ward_spit": [2, 0.1], "ward_splat": [2, 0.1],
	"ward_hatch": [2, 0.1], "ward_scream": [1, 0.4], "ward_breath": [2, 0.1], "ward_gag": [2, 0.1], "ward_step": [2, 0.1],
	"kell_servo": [3, 0.08], "kell_claw": [2, 0.08], "kell_chain": [2, 0.15], "kell_horn": [1, 0.4], "kell_steam": [3, 0.08], "kell_swing": [2, 0.1], "kell_hammer": [2, 0.06], "kell_ladle": [1, 0.4],
	"kell_door": [2, 0.12], "kell_jet": [2, 0.12], "kell_pour": [2, 0.2], "kell_stamp": [3, 0.05], "kell_ingot": [3, 0.05], "kell_burst": [1, 0.3], "kell_down": [1, 0.4], "kell_step": [2, 0.1],
	"holt_draw": [2, 0.1], "holt_step": [2, 0.1], "holt_swish": [2, 0.1], "holt_ring": [2, 0.1], "holt_order": [1, 0.3], "holt_lock": [2, 0.08],
	"holt_whistle": [3, 0.08], "holt_gun": [4, 0.05], "holt_klaxon": [1, 0.5], "holt_door": [1, 0.3], "holt_slam": [2, 0.05], "holt_light": [1, 0.4], "light_on": [1, 0.3],
	"brood_spine": [3, 0.06], "brood_hiss": [2, 0.5], "brood_fill": [2, 0.3], "brood_spit": [2, 0.15], "acid_splash": [2, 0.2], "brood_call": [1, 1.0], "nest_beat": [1, 1.0], "nest_door": [2, 0.2],
	"claw_swipe": [3, 0.08], "slam": [2, 0.15], "burrow": [2, 0.8], "wing": [2, 0.2],
	"ult_charge": [2, 0.5], "ult_lance": [2, 0.3], "ult_ready": [1, 1.0],
	"radio_crackle": [1, 0.5], "wash_tick": [4, 0.05], "wash_clunk": [2, 0.2], "wash_done": [1, 0.5]}
const PRIORITY := {"tell_rockets": 5, "tell_ion": 5, "tell_overdrive": 5, "tell_mines": 5, "tell_overcharge": 5, "tell_torpedo": 5, "tell_emp": 5, "tell_arc": 5, "tell_lance": 5, "tell_broadside": 5, "tell_flak": 5, "tell_drones": 5, "tell_gravity": 5, "tell_hook": 5, "tell_ram": 5, "tell_thermal": 5, "tell_cloak": 5,
	"discover_big": 10, "clear": 10, "achievement": 9, "discover": 8, "contract": 7, "research": 7, "upgrade": 6,
	"overheat": 6, "sw_capital": 5, "sw_missile": 4, "sw_rail": 4, "rcs": 0, "warp": 6, "hull_alarm": 6, "ship_break": 5, "hit_take": 4, "deliver": 5, "break_big": 4, "explode": 4, "break": 3, "launch": 3, "collect": 2, "pulse": 1, "fracture": 5, "rock_creak": 3, "rock_alarm": 6, "rock_clean": 6, "laser_spool": 3, "foot_kill": 4, "foot_hurt": 4, "foe_dmr": 3, "foot_wall": 0, "foot_ricochet": 0, "foot_whizz": 1, "wash_done": 6, "wash_clunk": 4}

func _init(game):
	g = game
	score = Score.new(self)

func _ready():
	for bus in ["Music", "Ambience", "SFX"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	for i in range(20):
		var p := AudioStreamPlayer2D.new()
		p.bus = "SFX"
		p.max_distance = 1500.0
		p.attenuation = 1.6
		p.finished.connect(_done.bind(p))
		add_child(p)
		pool2d.append(p)
	for i in range(14):              # a gunfight on foot plays all of its sounds here
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		p.finished.connect(_done.bind(p))
		add_child(p)
		pool_ui.append(p)
	for n in ["laser_loop", "machine_loop", "wash_loop"]:
		var path = "res://assets/sfx/real/" + n + ".ogg"
		if ResourceLoader.exists(path):
			var s: AudioStreamOggVorbis = load(path)
			s.loop = true
			var p := AudioStreamPlayer.new()
			p.stream = s
			p.bus = "Ambience" if n == "machine_loop" else "SFX"
			p.volume_db = -80.0
			add_child(p)
			p.play()
			loops[n] = p
	for n in layer_vol:
		var path = "res://assets/music/" + n + ".ogg"
		if ResourceLoader.exists(path):
			var s = load(path)
			s.loop = true
			var p: AudioStreamPlayer = Score.voice()
			p.stream = s
			p.volume_db = -80.0
			add_child(p)
			stems[n] = p
	for k in THEMES:
		var path := "res://assets/music/%s.ogg" % str(THEMES[k])
		if ResourceLoader.exists(path):
			var s = load(path)
			s.loop = true
			var p: AudioStreamPlayer = Score.voice()
			p.stream = s
			p.volume_db = -80.0
			add_child(p)
			theme_players[k] = p
	add_child(score)
	_setup_ambience()
	_setup_real()
	ship = ShipSound.new(self)
	# menus muffle the soundtrack behind them, like a helmet visor closing
	var mi := AudioServer.get_bus_index("Music")
	if mi >= 0 and AudioServer.get_bus_effect_count(mi) == 0:
		muffle = AudioEffectLowPassFilter.new()
		muffle.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(mi, muffle)
	apply_volumes()

var muffle: AudioEffectLowPassFilter
var hushed := 0.0              # how soft everything round you sounds (highs.gd Driftmoss)

func _process(dt: float):
	if g.S != null and not g.S.is_empty():
		step_ambience(dt)
		step_music(dt)
		if ship != null:
			ship.step(dt)
	var hush := 1.0 if g.get("highs") != null and g.highs.numb() else 0.0
	if hushed != hush:
		hushed = move_toward(hushed, hush, dt)
		apply_volumes()
	if muffle == null or g.ui == null:
		return
	var menu: bool = g.ui.blocking() or (g.ui.win != null and g.ui.win.visible) or g.paused
	var target := 1100.0 if menu else lerpf(20000.0, 1800.0, hushed)
	# ease in log space so the sweep sounds even
	muffle.cutoff_hz = exp(lerpf(log(muffle.cutoff_hz), log(target), minf(1.0, dt * 5.0)))

func _done(p):
	var n := str(p.get_meta("name", ""))
	playing[n] = maxi(0, int(playing.get(n, 1)) - 1)

func lin(v: float) -> float:
	return linear_to_db(maxf(0.0001, v))

func apply_volumes():
	var s: Dictionary = g.settings
	AudioServer.set_bus_volume_db(0, lin(float(s.get("master", 0.8))))
	for pair in [["Music", "music"], ["Ambience", "ambience"], ["SFX", "sfx"]]:
		var i := AudioServer.get_bus_index(pair[0])
		if i >= 0:
			AudioServer.set_bus_volume_db(i, lin(float(s.get(pair[1], 0.7))) - (9.0 * hushed if pair[0] != "Music" else 0.0))

## Play a one-shot. pos == Vector2.ZERO means a non-spatial interface sound.
func play(name: String, pos: Vector2, db := 0.0, pitch := 0.0):
	if not streams.has(name):
		return
	var lim: Array = LIMITS.get(name, [4, 0.03])
	var now := Time.get_ticks_msec() / 1000.0      # real time: g.time stands still in held scenes
	if now - float(last.get(name, -99.0)) < float(lim[1]):
		return
	var full: bool = int(playing.get(name, 0)) >= int(lim[0])
	if full and not trim.has(name):
		return
	var spatial := pos != Vector2.ZERO
	if spatial and g.camera and pos.distance_to(g.camera.position) > 1800.0:
		return
	var pool: Array = pool2d if spatial else pool_ui
	var p = null
	if full:
		# these ring on in the room: the next shot takes the place of the oldest
		for q in pool:
			if q.playing and str(q.get_meta("name", "")) == name and (p == null or int(q.get_meta("at", 0)) < int(p.get_meta("at", 0))):
				p = q
		if p == null:
			return
		_done(p)
		p.stop()
	for q in pool:
		if p != null:
			break
		if not q.playing:
			p = q
			break
	if p == null:
		# steal the lowest-priority voice if this sound matters more
		var pr := int(PRIORITY.get(name, 2))
		for q in pool:
			if int(PRIORITY.get(str(q.get_meta("name", "")), 2)) < pr:
				p = q
				_done(q)
				q.stop()
				break
	if p == null:
		return
	last[name] = now
	playing[name] = int(playing.get(name, 0)) + 1
	p.set_meta("name", name)
	p.set_meta("at", Time.get_ticks_msec())
	p.stream = streams[name]
	if takes.has(name):
		turn[name] = (int(turn.get(name, -1)) + 1) % (takes[name] as Array).size()
		p.stream = takes[name][turn[name]]
	p.volume_db = db + float(trim.get(name, 0.0))
	p.pitch_scale = pitch if pitch > 0.0 else dice.randf_range(0.97, 1.03) if trim.has(name) else dice.randf_range(0.94, 1.06)
	if spatial:
		p.global_position = pos
	p.play()

## You are out in space at the stick of your own ship.
func flying() -> bool:
	if zone() != "space" or (g.get("scenes") != null and g.scenes.in_mode()) or g.vworld == null or not g.vworld.ship_shown():
		return false
	return not (g.ui != null and g.ui.front != null and g.ui.front.title_active())

func tick(dt: float):
	if g.ship == null:
		return
	var firing: bool = g.ship.firing and str(g.ship.st.get("kind", "")) in ["beam", "plasma", "lance", "graviton", "pierce", "chain", "wide", "drill"]
	if loops.has("laser_loop"):
		var lp: AudioStreamPlayer = loops.laser_loop
		# the beam spools up: its hum swells and climbs to pitch with the head's charge
		var sp: float = g.mfx.spool if g.mfx != null else 1.0
		lp.volume_db = lerpf(lp.volume_db, -16.0 + 7.0 * sp if firing else -80.0, minf(1.0, dt * 12))
		lp.pitch_scale = {"plasma": 0.7, "lance": 1.4, "graviton": 0.55, "chain": 1.25, "wide": 0.85, "drill": 0.38}.get(str(g.ship.st.get("kind", "")), 1.0) * (0.75 + 0.25 * sp)
	if loops.has("wash_loop"):
		# the salvage laser: a full roar on hull, a thin hiss over bare frame
		var wp: AudioStreamPlayer = loops.wash_loop
		var jet = g.salvage.jet
		var wash: bool = g.salvage.beam_on
		wp.volume_db = lerpf(wp.volume_db, -19.0 + 7.0 * float(jet.bite) if wash else -80.0, minf(1.0, dt * (12.0 if wash else 7.0)))
		wp.pitch_scale = lerpf(1.45, 0.95, float(jet.bite)) * (0.7 + 0.3 * float(jet.spool))
	if ship != null and flying() and not g.drops.dark():      # (engines out: careers/lights_out.gd)
		var top := maxf(1.0, float(g.ship.st.get("top", 200.0)))
		ship.fly(maxf(float(g.ship.throttle), minf(1.0, float(g.ship.thrust_vis))), bool(g.ship.boost) and float(g.ship.throttle) > 0.05, (g.S.velocity as Vector2).length() / (top * 1.6))
	# industrial ambience: nearby working machinery and capital units
	if loops.has("machine_loop"):
		var w: Dictionary = g.world()
		var near := 0.0
		for b in w.structures:
			if b.p.distance_to(g.S.player) < 600.0:
				near += 1.0
		for u in w.units:
			if g.db.unit(int(u.kind)).role in ["capital", "platform"] and u.p.distance_to(g.S.player) < 700.0:
				near += 2.0
		var mp: AudioStreamPlayer = loops.machine_loop
		mp.volume_db = lerpf(mp.volume_db, -30.0 + minf(18.0, near * 3.0) if near > 0 else -80.0, minf(1.0, dt * 2))

# ------------------------------------------------------------ ambience

func _setup_ambience():
	for z in ZONES:
		var path := "res://assets/ambience/%s.ogg" % str(ZONES[z].bed)
		amb_mix[z] = 0.0
		if not ResourceLoader.exists(path):
			continue
		var st = load(path)
		st.loop = true
		var p := AudioStreamPlayer.new()
		p.stream = st
		p.bus = "Ambience"
		p.volume_db = -80.0
		add_child(p)
		amb_beds[z] = p
		for a in ZONES[z].accents:
			var ap := "res://assets/ambience/%s.ogg" % str(a[0])
			if ResourceLoader.exists(ap):
				amb_streams[str(a[0])] = load(ap)
	for k in SYS_BEDS:
		sys_mix[k] = 0.0
		var sp := "res://assets/ambience/%s.ogg" % str(SYS_BEDS[k][0])
		if not ResourceLoader.exists(sp):
			continue
		var ss = load(sp)
		ss.loop = true
		var sq := AudioStreamPlayer.new()
		sq.stream = ss
		sq.bus = "Ambience"
		sq.volume_db = -80.0
		add_child(sq)
		sys_players[k] = sq
	for i in range(3):
		var q := AudioStreamPlayer.new()
		q.bus = "Ambience"
		add_child(q)
		amb_pool.append(q)

## Which place you are in, for the ambience: "concourse", "hangar", "ship"
## (aboard your hull in the hangar, landing or seated), "space", or "" where
## a mode brings its own sound.
func zone() -> String:
	var ex = g.get("exchange")
	if ex != null and ex.get("node") != null and is_instance_valid(ex.node):
		var n = ex.node
		if n.has_method("bay_centre"):
			var pl: Dictionary = n.player
			var sh = n.get("ship")
			if bool(pl.get("seated", false)) or float(n.arrive) >= 0.0 or float(n.launch) >= 0.0:
				return "ship"
			if sh != null and sh.on_deck(pl.p):
				return "ship"
			return "hangar"
		return "concourse"
	var sc = g.get("scenes")
	if sc != null and sc.in_mode():
		# a derelict's life support is dead: it gets the hush of space
		return "space" if str(sc.mode) in ["derelict", "warbase", "heart", "vault", "dock"] else ""
	return "space"

func step_ambience(dt: float):
	amb_t += dt
	var z := zone()
	if z != amb_zone:
		amb_zone = z
		# accents wait a little after you arrive, then come at random
		if ZONES.has(z):
			for a in ZONES[z].accents:
				amb_next[str(a[0])] = amb_t + dice.randf_range(float(a[1]) * 0.3, float(a[1]))
	for k in amb_mix:
		amb_mix[k] = move_toward(float(amb_mix[k]), 1.0 if k == z else 0.0, dt / AMB_FADE)
		if amb_beds.has(k):
			var p: AudioStreamPlayer = amb_beds[k]
			var m := float(amb_mix[k])
			# equal-power crossfade, each bed at its own low level
			p.volume_db = float(ZONES[k].db) + lin(sin(m * PI * 0.5))
			if m > 0.0 and not p.playing:
				p.play(dice.randf() * p.stream.get_length())
			elif m <= 0.0 and p.playing:
				p.stop()
	step_sys_bed(dt, z)
	if not ZONES.has(z):
		return
	for a in ZONES[z].accents:
		var nm := str(a[0])
		if amb_t < float(amb_next.get(nm, 0.0)):
			continue
		var gap := dice.randf_range(float(a[1]), float(a[2]))
		if nm == "amb_whir":
			# the loader robots whir more while they're busy with crates
			gap *= 0.5 if _bots_busy() else 1.6
		amb_next[nm] = amb_t + gap
		_accent(nm, float(a[3]))

## The current system's identity moods: {"music": key, "ambience": key}
## ("" each in dev galaxies or before a game is loaded).
func sys_moods() -> Dictionary:
	if g.S.is_empty() or g.get("galaxy") == null:
		return {"music": "", "ambience": ""}
	var idn: Dictionary = g.galaxy.identity(g.db.system_of(int(g.S.current)))
	return {"music": str(idn.get("music", "")), "ambience": str(idn.get("ambience", ""))}

## Crossfade the system beds: the current system's plays in space only.
func step_sys_bed(dt: float, z: String):
	sys_bed = str(sys_moods().ambience) if z == "space" else ""
	for k in sys_mix:
		sys_mix[k] = move_toward(float(sys_mix[k]), 1.0 if k == sys_bed else 0.0, dt / AMB_FADE)
		if sys_players.has(k):
			var p: AudioStreamPlayer = sys_players[k]
			var m := float(sys_mix[k])
			p.volume_db = float(SYS_BEDS[k][1]) + lin(sin(m * PI * 0.5))
			if m > 0.0 and not p.playing:
				p.play(dice.randf() * p.stream.get_length())
			elif m <= 0.0 and p.playing:
				p.stop()

func _bots_busy() -> bool:
	var ex = g.get("exchange")
	if ex == null or ex.get("node") == null or not is_instance_valid(ex.node):
		return false
	var bots = ex.node.get("bots")
	if bots == null:
		return false
	for b in bots:
		if not (b.get("path", []) as Array).is_empty():
			return true
	return false

func _accent(nm: String, db: float):
	if not amb_streams.has(nm):
		return
	for q in amb_pool:
		if not q.playing:
			q.stream = amb_streams[nm]
			q.volume_db = db + dice.randf_range(-3.0, 0.0)
			q.pitch_scale = dice.randf_range(0.95, 1.04)
			q.play()
			return

# ------------------------------------------------------------- engines

func _setup_real():
	var all := REAL.duplicate()
	for d in ShipSound.DRIVES.values():
		for o in ENGINE_ONES:
			all["eng_%s_%s" % [d, o]] = ["eng_%s_%s" % [d, o], 0, ShipSound.DB]
	for n in all:
		var row: Array = all[n]
		var got: Array = []
		for i in range(maxi(1, int(row[1]))):
			var path := "res://assets/sfx/real/%s%s.ogg" % [row[0], "_%d" % (i + 1) if int(row[1]) > 0 else ""]
			if ResourceLoader.exists(path):
				got.append(load(path))
		if got.is_empty():
			continue
		streams[n] = got[0]
		trim[n] = float(row[2])
		if got.size() > 1:
			takes[n] = got

## The maker whose engine a hull gets: the first maker named in its brand
## ("WarTech Arms x Corvane Systems" is WarTech). "" for an unknown maker.
func engine_brand_of(h: Dictionary) -> String:
	var b := str(h.get("brand", "")).to_lower()
	var best := ""
	var at := 1 << 30
	for k in ShipSound.DRIVES:
		var i := b.find(str(k))
		if i >= 0 and i < at:
			at = i
			best = k
	return best

# --------------------------------------------------------------- music

## True while hostiles are on you: the pilot's guns have taken over, or an
## enemy warship is within COMBAT_R. Never in a station or mode scene.
func combat_now() -> bool:
	if g.S.is_empty() or zone() != "space" or g.get("pilot") == null:
		return false
	var ex = g.get("exchange")
	if ex != null and ex.has_method("busy") and ex.get("appr") != null and not (ex.appr as Dictionary).is_empty():
		return false
	if g.pilot.engaged():
		return true
	var wi := int(g.S.current)
	if g.get("combat") == null or not g.combat.enemies_present(wi):
		return false
	for o in g.S.worlds[wi].get("warships", []):
		if o.get("disabled", false) or not g.combat.hostile("you", str(o.fac)):
			continue
		if (o.p as Vector2).distance_squared_to(g.S.player) < COMBAT_R * COMBAT_R:
			return true
	return false

## Where the soundtrack is: "station" (a station's hangar, decks and high
## street, the ship sales hall, a capital city), "planet" (a planet's
## surface) or "space" (flying, and everywhere else).
func music_place() -> String:
	if zone() in ["concourse", "hangar", "ship"]:
		return "station"
	var sc = g.get("scenes")
	if sc != null and sc.in_mode():
		match str(sc.mode):
			"sales_hall":
				return "station"
			"surface":
				var n = sc.get("mode_node")
				var m = n.get("map") if n != null and is_instance_valid(n) else null
				if m is Dictionary and str(m.get("kind", "")) == "city":
					return "station"
				return "planet"
	return "space"

## Crossfade the place themes: the one for where you are rises, the rest
## fall and pause where they were, so coming back picks the track up again.
func step_place(dt: float, to: String):
	place = to
	for k in place_mix:
		place_mix[k] = move_toward(float(place_mix[k]), 1.0 if k == to else 0.0, dt / PLACE_FADE)
	for k in theme_players:
		var p: AudioStreamPlayer = theme_players[k]
		var m := float(place_mix[k])
		var v: float = sin(m * PI * 0.5) * (1.0 - score.lead())
		p.volume_db = lin(v) - 5.0 + band * 3.5
		if v > 0.0 and not p.playing:
			p.play(float(theme_pos.get(k, 0.0)))
		elif v <= 0.0 and p.playing:
			theme_pos[k] = p.get_playback_position()
			p.stop()

## Somebody plays in the street (onfoot/pastimes.gd): the place's own music is
## theirs, and louder beside them. 0 to 1, asked for every frame.
var band := 0.0

func step_music(dt: float):
	band = maxf(0.0, band - dt)
	score.step(dt)
	step_place(dt, music_place())
	# soundtrack layers: isolation early, rhythm and industry as the empire grows
	var units: int = g.progress.units_total() if g.get("progress") != null else 0
	var structs := 0
	for w2 in g.S.worlds:
		structs += w2.structures.size()
	var e := log(1.0 + units + structs * 3.0) / log(10.0)
	var target := {"pad": 1.0, "arp": clampf(e - 0.3, 0.0, 1.0), "bass": clampf(e - 0.9, 0.0, 1.0), "drums": clampf(e - 1.5, 0.0, 1.0),
		# the calm bells thin out as the soundtrack fills
		"explore": clampf(0.9 - e * 0.25, 0.35, 0.9)}
	# the system's music mood leans the layers (galaxy 5.2)
	var lean: Dictionary = MOODS.get(str(sys_moods().music), {})
	for n in lean:
		target[n] = clampf(float(target[n]) + float(lean[n]), 0.0, 1.0)
	# the layers rest while a clan's theme leads; stations and planets have
	# their own beds
	var duck: float = (1.0 - score.lead()) * sin(float(place_mix.space) * PI * 0.5)
	for n in stems:
		layer_vol[n] = lerpf(float(layer_vol[n]), float(target[n]), minf(1.0, dt * 0.2))
		stems[n].volume_db = lin(float(layer_vol[n]) * duck) - 6.0
	if duck > 0.0 and not bed_on:
		# together, in one mix step, so the layers stay locked
		AudioServer.lock()
		for n in stems:
			stems[n].play(bed_pos)
		AudioServer.unlock()
	elif duck <= 0.0 and bed_on:
		bed_pos = stems.pad.get_playback_position() if stems.has("pad") else 0.0
		for n in stems:
			stems[n].stop()
	bed_on = duck > 0.0
	# engines and beams fall silent once you step off the ship
	if zone() != "space":
		for n in ["laser_loop", "wash_loop"]:
			if loops.has(n):
				loops[n].volume_db = lerpf(loops[n].volume_db, -80.0, minf(1.0, dt * 3.0))
