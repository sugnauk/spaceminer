extends RefCounted
## The sky of every system: what background.gd paints behind the flight view.
## One row a system, made to fit what is said of it (tools/content_atlas.py),
## so no two look alike. A row holds what differs from BASE.
##
##   cols    three nebula colours: the broad clouds, their other half, the
##           bright threads
##   cover   how much of the sky is cloud, 0 (clear) .. 1 (fog)
##   threads bright filaments      dust   dark lanes      churn  how it moves
##   size    how fine the clouds are, across and down (unequal: streaks)
##   lean    which way they lie, radians
##   swirl   how far they wind round `eye` (x, y in heights of the view, reach)
##   band    a river of light over the sky: angle, how far off the middle, how
##           wide, how strong. Below 0: a clear road between two banks instead
##   shell   the ring an old supernova left: x, y, radius, strength
##   storm   lightning inside the clouds, flashes a minute; storm_col
##   stars   how many small stars    glow  how bright the clouds may get
##   sun     radius (24: ours), and what it is: "star", "twin", "pulsar"
##   flares  minutes between its flares (0: a quiet star), see space_weather.gd
##   hole    a black hole: x, y (part of the view), radius
##   giant   the far gas giant: x, y (part of the view), radius (part of its
##           height); [] none
##   galaxies how many are near enough to see; big: one of them, edge on
##   comet   true: one hangs in the sky
##   lights  how strong the lights over its planets' poles are, 1 as usual
##   traffic ships far off, 0 .. 1
const BASE := {"cols": ["#1b2d4f", "#3a2f6b", "#16485a"], "cover": 0.5, "threads": 0.5, "dust": 0.5, "churn": 0.4,
	"size": Vector2(1, 1), "lean": 0.0, "swirl": 0.0, "eye": Vector3(0.9, 0.5, 0.5), "band": Vector4(), "shell": Vector4(),
	"storm": 0.0, "storm_col": Color(0.7, 0.75, 1.0), "stars": 1.0, "glow": 1.0, "sun": 24.0, "kind": "star", "flares": 14.0,
	"hole": Vector3(), "giant": [1.0, -0.08, 0.5], "galaxies": 2, "big": false, "comet": false, "lights": 1.0, "traffic": 0.35}

const SKIES := {
	# ---- home: a calm blue sky with the river of the galaxy across it
	"kepler": {"cols": ["#1f3a68", "#3a2f6b", "#2a7a8a"], "cover": 0.42, "band": Vector4(-0.5, 0.05, 0.3, 0.9), "stars": 1.5, "traffic": 0.6},
	"ember": {"glow": 0.8, "cols": ["#5a2014", "#6a3414", "#d0662a"], "cover": 0.55, "threads": 0.8, "dust": 0.8, "churn": 0.7, "sun": 38.0, "flares": 6.0,
		"giant": [0.06, 1.05, 0.34], "traffic": 0.4},
	"glacier": {"cols": ["#123c58", "#2a5a80", "#8ad0f0"], "cover": 0.36, "threads": 0.7, "dust": 0.15, "size": Vector2(0.5, 2.4), "lean": -0.35, "stars": 1.4,
		"sun": 18.0, "comet": true, "giant": [0.92, 1.0, 0.4]},
	# ---- the Veil: fog you can't see out of, lit from inside
	"aurora": {"lights": 1.7, "glow": 0.85, "cols": ["#3a2070", "#125a5a", "#6affc8"], "cover": 0.72, "threads": 1.0, "dust": 0.2, "churn": 1.0, "size": Vector2(2.6, 0.45), "lean": 0.12,
		"storm": 5.0, "storm_col": Color(0.55, 1.0, 0.85), "flares": 5.0, "giant": [1.02, 0.02, 0.56], "galaxies": 0},
	"outlaw_port": {"cols": ["#2c3a2a", "#3a2450", "#7a9a3a"], "cover": 0.9, "threads": 0.35, "dust": 0.9, "churn": 0.9, "storm": 11.0, "storm_col": Color(0.8, 0.7, 1.0),
		"stars": 0.3, "sun": 20.0, "giant": [], "galaxies": 0, "traffic": 0.3},
	# ---- the Maelstrom: everything winds into the Fold
	"eidolon": {"lights": 1.4, "glow": 0.8, "cols": ["#4a1458", "#5a1440", "#ff6ad0"], "cover": 0.6, "threads": 1.0, "dust": 0.5, "churn": 1.2, "swirl": 4.2, "eye": Vector3(1.24, 0.4, 0.34),
		"storm": 6.0, "storm_col": Color(1.0, 0.6, 0.95), "hole": Vector3(0.70, 0.40, 0.075), "sun": 16.0, "giant": [], "galaxies": 1, "traffic": 0.0},
	# ---- the Concord: clean, bright, busy
	"concord_prime": {"cols": ["#16406a", "#2a5a8a", "#ffdca0"], "cover": 0.32, "threads": 0.35, "dust": 0.2, "band": Vector4(0.42, -0.06, 0.2, 1.2), "stars": 1.7,
		"kind": "twin", "sun": 28.0, "traffic": 1.0},
	"free_port": {"cols": ["#7a3a50", "#2a4a7a", "#ffb07a"], "cover": 0.55, "threads": 0.55, "dust": 0.4, "size": Vector2(0.6, 1.5), "lean": 0.2, "traffic": 1.0,
		"giant": [0.96, 0.98, 0.46]},
	"highbank": {"cols": ["#5a4a24", "#1b3a5a", "#ffe0a0"], "cover": 0.4, "threads": 0.8, "dust": 0.6, "size": Vector2(0.45, 2.6), "lean": -0.12, "sun": 22.0, "traffic": 0.7,
		"giant": [-0.02, 0.92, 0.42]},
	# ---- the Clans: forge light on heavy dust
	"clan_hold": {"glow": 0.75, "cols": ["#4a4018", "#5a3a18", "#d8b04a"], "cover": 0.62, "threads": 0.45, "dust": 1.0, "band": Vector4(0.9, 0.0, 0.34, 0.8), "sun": 32.0, "traffic": 0.6},
	"anvil": {"cols": ["#33291c", "#1c3040", "#ff8a3a"], "cover": 0.5, "threads": 0.95, "dust": 1.0, "churn": 0.6, "sun": 14.0, "giant": [1.02, 0.98, 0.4], "traffic": 0.5},
	"cinder": {"glow": 0.85, "cols": ["#6a1c10", "#4a1420", "#ff7a30"], "cover": 0.66, "threads": 1.0, "dust": 0.7, "churn": 1.1, "shell": Vector4(1.1, 0.75, 0.46, 0.8),
		"sun": 52.0, "flares": 4.0, "giant": [], "galaxies": 0},
	"ironwake": {"cols": ["#4a3a28", "#33302c", "#b8864a"], "cover": 0.78, "threads": 0.3, "dust": 1.0, "size": Vector2(1.7, 1.7), "stars": 0.6, "sun": 30.0, "giant": [1.0, 1.02, 0.36],
		"galaxies": 0},
	"foundry": {"cols": ["#5a3010", "#40281c", "#ffa040"], "cover": 0.5, "threads": 1.0, "dust": 0.8, "swirl": 1.1, "eye": Vector3(0.3, 0.9, 0.7), "kind": "twin", "sun": 26.0,
		"flares": 8.0, "giant": [1.04, 0.3, 0.3]},
	# ---- the Swarm: blood dark, veined, round a dead star
	"vharr_hive": {"lights": 1.5, "cols": ["#4a0c14", "#2c0a1c", "#ff4a3a"], "cover": 0.5, "threads": 0.9, "dust": 0.8, "churn": 0.8, "shell": Vector4(0.36, 0.26, 0.62, 1.0),
		"kind": "pulsar", "sun": 9.0, "flares": 0.0, "stars": 0.8, "giant": [], "traffic": 0.2},
	"keth": {"glow": 0.8, "cols": ["#5a1016", "#38101c", "#e0503a"], "cover": 0.78, "threads": 1.0, "dust": 0.9, "size": Vector2(1.5, 1.0), "sun": 34.0, "giant": [1.02, 0.96, 0.5],
		"stars": 0.6, "galaxies": 0},
	"silith": {"cols": ["#3a1230", "#14384a", "#9af0ff"], "cover": 0.38, "threads": 1.0, "dust": 0.3, "size": Vector2(2.2, 2.2), "lean": 0.6, "sun": 20.0, "stars": 1.3},
	"broodfall": {"cols": ["#4a1620", "#2a2418", "#c08a3a"], "cover": 0.7, "threads": 0.6, "dust": 0.8, "swirl": 2.2, "eye": Vector3(1.6, 0.9, 0.8), "storm": 5.0,
		"storm_col": Color(1.0, 0.6, 0.5), "sun": 22.0, "giant": [0.0, 0.0, 0.36], "galaxies": 0},
	"vharr_gate": {"glow": 0.72, "cols": ["#5a1420", "#301030", "#ff7a5a"], "cover": 0.6, "threads": 0.8, "dust": 0.6, "band": Vector4(0.25, 0.0, 0.26, -1.0), "sun": 24.0, "traffic": 0.4, "giant": []},
	# ---- free worlds
	"haven": {"cols": ["#1b2d4a", "#2a2a52", "#5a78a8"], "cover": 0.22, "threads": 0.3, "dust": 0.2, "stars": 2.0, "sun": 26.0, "galaxies": 3, "giant": [0.98, 1.04, 0.42]},
	"crossroads": {"cols": ["#1c4a4a", "#5a3a24", "#ffc070"], "cover": 0.45, "threads": 0.6, "dust": 0.5, "band": Vector4(-0.8, 0.1, 0.22, 0.8), "traffic": 1.0, "stars": 1.3,
		"giant": [0.04, 1.0, 0.38]},
	"narrows": {"glow": 0.62, "cols": ["#5a3c18", "#3a2434", "#ffb050"], "cover": 0.8, "threads": 0.7, "dust": 0.8, "band": Vector4(0.12, 0.02, 0.2, -1.3), "stars": 1.2, "sun": 20.0,
		"giant": [], "traffic": 0.8},
	"abandoned_works": {"cols": ["#443524", "#2a2630", "#a08050"], "cover": 0.55, "threads": 0.35, "dust": 1.0, "churn": 0.2, "shell": Vector4(1.25, 0.35, 0.4, 0.6),
		"stars": 0.7, "sun": 20.0, "flares": 0.0, "traffic": 0.05, "giant": [0.1, 1.06, 0.4]},
	# ---- the Gulf: almost nothing at all
	"pale_reach": {"cols": ["#141c2c", "#1a2430", "#5a7088"], "cover": 0.1, "threads": 0.25, "dust": 0.0, "stars": 0.28, "sun": 10.0, "flares": 0.0, "giant": [], "galaxies": 0,
		"big": true, "traffic": 0.0},
	"farwatch": {"cols": ["#0c1220", "#14141c", "#3a2a30"], "cover": 0.06, "threads": 0.1, "dust": 0.0, "stars": 0.14, "sun": 13.0, "flares": 20.0, "giant": [], "galaxies": 3,
		"traffic": 0.0},
}

static func of(key: String) -> Dictionary:
	var s := BASE.duplicate()
	s.merge(SKIES.get(key, {}), true)
	return s
