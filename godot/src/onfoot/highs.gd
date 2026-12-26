extends RefCounted
## Taking what you smuggle (g.highs): a dose out of your own hold is a big rush
## on foot that costs you afterwards. boosts.gd keeps the numbers and the clock
## (ITEMS of kind "drug", up to DOSE_MAX in your pocket); this owns the rest:
##   * what each does that no stim can: Starsalt slows everything but you
##     (slow(), own()) and leaves your hands shaking (sway()); Driftmoss takes
##     the pain and hides your health (numb()); Burnrush beats in your ears;
##     Spawnglass shows people through walls (draw()) while the Vharr in it tell
##     on you; Cindrite is packed in the gun (arm(), fired()): burning shots, and
##     a gun that cooks off if you never let it rest;
##   * the look: one screen shader for all of them. It lands as a hit (HIT),
##     then comes in waves (WAVE), and the crash sees double with heavy eyes;
##   * habit: a dose soon after others bites less and crashes longer. EASE
##     seconds of play take one off;
##   * who notices: a guard who watches you for SEEN seconds where it is banned
##     searches you (_noticed()), and a ship scan finds it in your blood for a
##     while (in_blood()).
## Save (stores "highs"): {habit: {good: [doses, at]}, at: when you last took one}.

const FoeLook := preload("res://src/onfoot/foe_look.gd")
const Energy := preload("res://src/art/energy.gd")
const Style := preload("res://src/ui/ui_style.gd")
const EASE := 1200.0            # s of play that take one dose off your habit
const BITE := 0.15              # what each dose in your habit takes off the next
const WORSE := 0.35             # and adds to its crash
const BLOOD := 300.0            # s of play a scan still finds it
const SHAKE := 0.09             # rad your aim wanders coming off Starsalt
const CINDER_K := 0.6           # a second of burning, in rounds of the gun
const COOK := 4.5               # s of steady fire that cook a gun off
const COOL := 0.3               # of its heat gone a second
const BLAST := 0.2              # of your health when it does
const SENSE := 5.0              # s between whispers
const SENSE_R := 340.0
const LOOK_R := 150.0           # how far a guard can tell
const CONE := 0.8
const SEEN := 1.6
const HIT := 2.2                # s the first rush takes to settle
const WAVE := 6.5               # s from one swell of it to the next
const LIDS := 3.6               # s between your eyes falling shut, coming down
const LET_GO := 180.0           # s before anyone looks at you again
const LOOK := {"starsalt": 0, "driftmoss": 1, "burnrush": 2, "spawnglass": 3}
const SAY := {
	"starsalt": "The room goes quiet and slow",
	"driftmoss": "Nothing hurts",
	"burnrush": "Your heart kicks like an engine",
	"spawnglass": "Something in the glass opens its eyes",
	"cindrite": "The magazine is warm in your hand",
}
const AFTER := {
	"starsalt": "Everything catches up at once. Your hands won't stay still",
	"driftmoss": "The pain you missed comes in together",
	"burnrush": "Your legs give up. You can hardly walk",
	"spawnglass": "The glass goes dark. They still know your face",
}

var g
var store_key := "highs"
var rate := 1.0                 # how fast everything but you goes
var heat := 0.0                 # of the gun with cindrite in it
var pulse := 0.0                # the last beat, 1 to 0
var beat_t := 0.0
var whisper := 0.0
var watched := 0.0              # s a guard has been looking
var calm_t := 0.0               # nobody looks at you again until this runs out
var told := false               # the crash has been told
var bite_now := 1.0
var view: ColorRect = null
var depth := 0.0                # how far in the look is, 0 to 1
var hit := 0.0                  # the rush as it takes, 1 to 0 in HIT s
var ride := 0.0                 # s since the last dose took: it comes in waves

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"habit": {}, "at": -99999.0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func now() -> float:
	return float(g.S.get("play_time", 0.0))

# ----------------------------------------------------------------- a dose

func on(k: String) -> bool:
	return g.boosts.on == k and g.boosts.active()

func off(k: String) -> bool:
	return g.boosts.on == k and g.boosts.crashing()

## High, or coming down. Cindrite goes in the gun, not in you.
func high() -> bool:
	return LOOK.has(g.boosts.on) and (g.boosts.active() or g.boosts.crashing())

## Doses still in you.
func habit(k: String) -> float:
	var h: Array = st().habit.get(k, [0.0, 0.0])
	return maxf(0.0, float(h[0]) - maxf(0.0, now() - float(h[1])) / EASE)

func bite(k: String) -> float:
	return bite_now if LOOK.has(k) else 1.0

## boosts.gd take(): one goes in. How long the crash will be.
func dose(k: String, crash: float) -> float:
	told = false
	heat = 0.0
	whisper = 0.0
	beat_t = 0.0
	if not LOOK.has(k):
		return crash
	var had := habit(k)
	bite_now = maxf(0.4, 1.0 - BITE * had)
	st().habit[k] = [had + 1.0, now()]
	st().at = now()
	hit = 1.0
	ride = 0.0
	return crash * (1.0 + WORSE * had)

## What you feel as it takes.
func felt(node):
	var k: String = g.boosts.on
	g.notify("%s. %s" % [str(g.boosts.ITEMS[k].name), SAY[k] if bite_now > 0.6 or not LOOK.has(k) else "You hardly feel it. You need a few clean hours"], Color(str(g.boosts.ITEMS[k].col)))
	g.audio.play("overheat" if k == "cindrite" else "gun_gulp", Vector2.ZERO, -8.0 if k == "cindrite" else 0.0)
	if LOOK.has(k):
		pulse = 1.0
		g.audio.play("nest_beat", Vector2.ZERO, 2.0)
		if "shake" in node:
			node.shake = maxf(node.shake, 0.7 * bite_now)
	if node.get("acts") != null:
		node.acts.healed()

## A scan reads your blood too.
func in_blood() -> bool:
	return now() - float(st().at) < BLOOD

## On your feet somewhere: the scene, or null.
func ground() -> Node:
	var n = g.scenes.mode_node if g.get("scenes") != null and g.scenes.in_mode() else g.exchange.node if g.get("exchange") != null else null
	return n if n != null and is_instance_valid(n) and n.get("player") is Dictionary else null

## Why you can't take it now ("" = you can).
func lock(k: String) -> String:
	var n := ground()
	if n == null:
		return "Only on your feet"
	if k == "cindrite" and not n.has_method("fire"):
		return "Nothing to shoot in here"
	if g.boosts.active():
		return "%s is still working" % str(g.boosts.ITEMS[g.boosts.on].name)
	return "You're still coming down" if g.boosts.crashing() else ""

func take_now(k: String) -> bool:
	if lock(k) != "" or not g.boosts.take(k, ground()):
		return false
	felt(ground())
	return true

## One dose out of the hold and into your pocket, and back.
func pocket_lock(k: String) -> String:
	if g.merchant.contra_have(k) <= 0:
		return "None aboard"
	if not g.loadout.at_ship():
		return "It's on your ship"
	return "" if g.boosts.room(k) > 0 else "You carry %d doses already" % g.boosts.DOSE_MAX

func pocket(k: String) -> bool:
	if pocket_lock(k) != "":
		return false
	g.merchant.contra_take(k, 1)
	g.boosts.add(k, 1)
	return true

func put_back(k: String):
	if g.boosts.count(k) > 0 and g.contraband.add(k, 1) > 0:
		g.boosts.add(k, -1)

# ------------------------------------------------------- what they do to you

## The scene's clock. Starsalt holds it back; own() gives you yours.
func slow(dt: float, node) -> float:
	var want := 1.0
	if on("starsalt") and g.boosts.scene.get_ref() == node:
		want = lerpf(1.0, float(g.boosts.ITEMS.starsalt.slow), bite_now)
	rate = move_toward(rate, want, dt * 2.5)
	return dt * rate

func own(dt: float) -> float:
	return dt / maxf(0.05, rate)

## Coming off Starsalt your aim wanders, and a little on Burnrush.
func sway(aim: Vector2, t: float) -> Vector2:
	var k := SHAKE if off("starsalt") else SHAKE * 0.3 if on("burnrush") else 0.0
	return aim if k <= 0.0 else aim.rotated(k * (sin(t * 9.0) * 0.6 + sin(t * 23.0 + 1.0) * 0.4))

func numb() -> bool:
	return on("driftmoss")

## Walking about a station, where nothing else reads your speed.
func pace() -> float:
	return g.boosts.buff("spd") if high() else 0.0

func arm(b: Dictionary):
	if on("cindrite"):
		b["cinder"] = true
		b.col = Color("#ff6a3a")

## derelict.gd fire(): each shot heats the gun.
func fired(s):
	if not on("cindrite"):
		return
	heat += 1.0 / (COOK * maxf(0.5, float(s.stats().rate)))
	if heat < 1.0:
		return
	heat = 0.0
	s.player.hp = maxf(1.0, float(s.player.hp) - g.personal.max_hp() * BLAST)
	s.player.ammo = 0
	s.player.cool = 2.0
	s.hurt_flash = 1.0
	s.shake = maxf(s.shake, 0.5)
	s.sparks.append({"p": s.player.p + s.aim * 14.0, "t": 0.5, "col": Color("#ff7a3a")})
	g.boosts.left = 0.0
	g.audio.play("overheat", Vector2.ZERO)
	g.notify("The cindrite cooks off in your hands", Color("#ff4a6a"))

## boosts.gd step(), in every scene you walk in.
func tick(dt: float, node):
	if node == null:
		return
	var b = g.boosts
	heat = maxf(0.0, heat - COOL * dt)
	pulse = maxf(0.0, pulse - dt * 3.0)
	hit = maxf(0.0, hit - dt / HIT)
	ride += dt
	calm_t = maxf(0.0, calm_t - dt)
	if high():
		var k: String = b.on
		if b.crashing() and not told:
			told = true
			ride = 0.0
			pulse = 1.0
			g.audio.play("nest_beat", Vector2.ZERO, 0.0)
			g.notify(AFTER[k], Color("#ff8a4a"))
		if k == "burnrush":
			beat_t -= dt
			if beat_t <= 0.0:
				beat_t = 0.46 if b.active() else 1.15
				pulse = 1.0
				g.audio.play("nest_beat", Vector2.ZERO, -4.0 if b.active() else -9.0)
		if k == "spawnglass":
			whisper -= dt
			if whisper <= 0.0:
				whisper = SENSE
				pulse = 1.0
				g.audio.play("green_hiss" if fposmod(b.left, 10.0) < 5.0 else "green_rattle", Vector2.ZERO, -9.0)
				if node.has_method("alert_near"):
					node.alert_near(node.player.p, SENSE_R)
		if calm_t <= 0.0:
			_noticed(dt, node)
	depth = move_toward(depth, 1.0 if high() else 0.0, dt * 2.6)
	_look(node)

# ------------------------------------------------------------- who can tell

## Is this one a guard here, looking at you?
static func eyes(n: Dictionary, p: Vector2) -> bool:
	if not (n.has("rt") and str(n.rt.get("kind", "")) == "guard" or str(n.get("style", "")) == "guard"):
		return false
	var d: Vector2 = p - (n.p as Vector2)
	return d.length() < LOOK_R and (d.length() < 34.0 or absf(angle_difference(float(n.get("face", 0.0)), d.angle())) < CONE)

func _noticed(dt: float, s):
	var folk: Array = s.npcs if s.get("npcs") is Array else s.crowd.floors[s.fl] if s.get("crowd") != null and s.get("fl") != null else []
	if folk.is_empty() or not s.get("modal") == null or not g.contraband.illegal_here(g.boosts.on):
		watched = 0.0
		return
	var saw: bool = folk.any(func(n): return eyes(n, s.player.p) and (not s.has_method("los") or s.los(n.p, s.player.p)))
	if saw and watched <= 0.0:
		g.notify("A guard is looking at your eyes. Walk on", Color("#ffb347"))
	watched = watched + dt if saw else maxf(0.0, watched - dt)
	if watched >= SEEN:
		searched()

## They stop you: what is in your pocket is gone, and it goes on your record.
func searched():
	watched = 0.0
	calm_t = LET_GO
	var found := {}
	for k in g.boosts.DRUGS:
		if g.boosts.count(k) > 0 and g.contraband.illegal_here(k):
			found[k] = g.boosts.count(k)
			g.boosts.add(k, -int(found[k]))
	g.audio.play("alert", Vector2.ZERO)
	var n: int = found.values().reduce(func(a, b): return a + int(b), 0)
	g.law.report("contraband" if n > 0 else "high", -1, Vector2.INF, {"witnessed": true, "amount": n, "by": "a guard who looked in your eyes"})

# ---------------------------------------------------------------- the look

const CODE := """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform int mode = 0;
uniform float k = 0.0;      // how far in
uniform float down = 0.0;   // coming off it
uniform float beat = 0.0;
uniform float time = 0.0;
uniform float still = 0.0;  // reduced motion
uniform float hit = 0.0;    // the moment it takes, 1 to 0
uniform float wave = 0.0;   // it comes and goes
uniform float lids = 0.0;   // your eyes falling shut
float lum(vec3 c) { return dot(c, vec3(0.3, 0.59, 0.11)); }
vec3 hue(vec3 c, float a) {
	vec3 ax = vec3(0.57735);
	return c * cos(a) + cross(ax, c) * sin(a) + ax * dot(ax, c) * (1.0 - cos(a));
}
vec2 h2(vec2 f) { return fract(sin(vec2(dot(f, vec2(127.1, 311.7)), dot(f, vec2(269.5, 183.3)))) * 43758.5); }
float noise(vec2 q) {
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i).x, h2(i + vec2(1, 0)).x, f.x), mix(h2(i + vec2(0, 1)).x, h2(i + vec2(1, 1)).x, f.x), f.y);
}
// thin branching lines, for what grows and what bulges
float veins(vec2 q) {
	q += 1.1 * vec2(noise(q * 1.3), noise(q * 1.3 + 9.0));
	float a = 1.0 - abs(noise(q * 2.0) - 0.5) * 2.0;
	float b = 1.0 - abs(noise(q * 4.6 + 4.0) - 0.5) * 2.0;
	return smoothstep(0.90, 1.0, a) + 0.55 * smoothstep(0.92, 1.0, b);
}
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r = length(c * vec2(1.0, 0.85));
	float up = 1.0 - down;
	float mv = 1.0 - still;
	float w = 0.62 + 0.38 * wave;
	float edge = smoothstep(0.13, 0.56, r) * k;
	vec2 wide = c * vec2(1.7, 1.0);
	uv -= c * mv * (0.20 * hit * hit + 0.05 * k * wave * up);
	if (mode == 1) uv += k * up * mv * w * 0.017 * vec2(sin(uv.y * 8.0 + time * 1.1), cos(uv.x * 7.0 + time * 0.8)) * (0.35 + 1.5 * edge);
	if (mode == 2) uv -= c * 0.11 * beat * k * mv * (0.35 + r);
	float eye = 0.0;
	float seam = 0.0;
	float face = 0.0;
	if (mode == 3) {
		// facets, as if looking out through the glass, and some look back
		vec2 q = wide * 5.2 + vec2(0.0, time * 0.05 * mv);
		vec2 g0 = floor(q);
		float d1 = 9.0;
		float d2 = 9.0;
		vec2 near = vec2(0.0);
		vec2 h = vec2(0.0);
		for (int y = -1; y < 2; y++) for (int x = -1; x < 2; x++) {
			vec2 cell = g0 + vec2(float(x), float(y));
			vec2 hh = h2(cell);
			vec2 to = q - cell - 0.15 - 0.7 * hh;
			float dd = length(to);
			if (dd < d1) { d2 = d1; d1 = dd; near = to; h = hh; } else if (dd < d2) { d2 = dd; }
		}
		uv += (h - 0.5) * 0.11 * edge * up * w;
		seam = smoothstep(0.07, 0.0, d2 - d1) * edge * up;
		face = (h.y - 0.5) * edge * up;
		vec2 e = mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * near;
		float open = step(0.66, h.x) * smoothstep(0.0, 0.9, sin(time * 0.8 + h.y * 20.0) + 0.5) * smoothstep(0.32, 0.44, r) * k * up;
		float rim = abs(e.y) / max(0.001, 0.11 * open * (1.0 - 14.0 * e.x * e.x));
		eye = open * smoothstep(1.0, 0.45, rim) * step(abs(e.x), 0.26) * smoothstep(0.012, 0.045, abs(e.x)) * smoothstep(0.24, 0.04, abs(e.x));
	}
	float split = (mode == 0 ? 0.030 : mode == 2 ? 0.012 : 0.018) * edge * w + 0.05 * hit * r + down * k * 0.009;
	vec2 d = c * split * 2.0;
	vec3 col = vec3(texture(screen_tex, uv + d).r, texture(screen_tex, uv).g, texture(screen_tex, uv - d).b);
	// two of everything, drifting apart and together
	float twin = k * (mode == 2 ? 0.25 * up : mode == 3 ? 0.45 * up : 0.8 * up) * (0.25 + 0.75 * wave) + k * down * 0.9;
	vec2 off = vec2(cos(time * 0.7 * mv), 0.6 * sin(time * 0.5 * mv)) * (0.020 * up + 0.028 * down);
	vec3 a2 = texture(screen_tex, uv + off).rgb;
	vec3 b2 = texture(screen_tex, uv - off).rgb;
	if (mode == 1) { a2 = hue(a2, 1.4); b2 = hue(b2, -1.4); }
	col = mix(col, (a2 + b2) * 0.5, 0.62 * twin);
	// streaks out from the middle
	float run = (mode == 0 ? 0.30 : mode == 1 ? 0.10 : 0.07) * up + 0.08 * down + 0.35 * hit;
	vec3 s = col;
	for (int i = 1; i < 8; i++) s += texture(screen_tex, uv - c * float(i) / 7.0 * run * max(edge, hit * smoothstep(0.0, 0.3, r))).rgb;
	col = mix(col, s / 8.0, max(edge, hit));
	vec3 o = texture(screen_tex, SCREEN_UV).rgb;
	vec3 flash;
	if (mode == 0) {
		// everything bleached and hard, and spokes of light standing still
		float ray = noise(vec2(atan(c.y, c.x) * 14.0, time * 0.25 * mv)) * noise(vec2(atan(c.y, c.x) * 37.0, 3.0));
		col = mix(col, vec3(lum(col)) * vec3(0.80, 1.0, 1.22), 0.86);
		col = clamp((col - 0.42) * 1.6 + 0.50, 0.0, 1.0);
		col += vec3(0.62, 0.84, 1.0) * edge * (0.30 + 1.1 * ray) * w;
		flash = vec3(0.92, 0.98, 1.0);
	} else if (mode == 1) {
		col = hue(col, w * (0.9 * sin(time * 0.45) + 1.5 * sin(r * 7.0 - time * 0.9)));
		col = mix(vec3(lum(col)), col, 1.9) * 1.10;
		float v = veins(wide * 2.6 + vec2(0.0, time * 0.03 * mv)) * smoothstep(0.30 - 0.12 * wave, 0.62, r) * k;
		col *= 1.0 - 0.45 * edge;
		col += (vec3(0.25, 1.0, 0.35) * (0.6 + 0.4 * sin(time * 1.3 + r * 14.0)) + vec3(0.35, 0.0, 0.6) * (1.0 - wave)) * v;
		flash = vec3(0.45, 1.0, 0.40);
	} else if (mode == 2) {
		col = mix(vec3(lum(col)), col, 1.7);
		col = clamp((col - 0.42) * 1.55 + 0.46, 0.0, 1.0) * vec3(1.25, 0.88, 0.74);
		float v = veins(wide * 3.0) * smoothstep(0.26 - 0.08 * beat, 0.60, r) * k;
		col = mix(col, vec3(0.60, 0.02, 0.0), edge * edge * (0.50 + 0.45 * beat));
		col = mix(col, vec3(0.13, 0.0, 0.01), clamp(v * 1.5, 0.0, 0.95));
		col += vec3(0.75, 0.10, 0.02) * v * v * beat * 0.6;
		col += vec3(0.30, 0.05, 0.0) * beat * k;
		flash = vec3(1.0, 0.25, 0.05);
	} else {
		col = mix(col, vec3(lum(col)) * vec3(0.78, 0.42, 1.35), 0.88) * 0.74;
		// whoever the glass shows you burns through it
		col += vec3(0.85, 0.5, 1.0) * smoothstep(0.12, 0.45, o.b - o.g) * 0.9;
		col += vec3(0.42, 0.10, 0.80) * edge * (0.28 + 0.5 * beat) * w;
		col *= 1.0 + 0.9 * face;
		col += vec3(0.62, 0.34, 1.0) * seam * (0.30 + 0.5 * beat);
		col += vec3(1.0, 0.16, 0.26) * eye * (0.75 + 0.8 * beat);
		flash = vec3(0.70, 0.30, 1.0);
	}
	// what it takes back: the colour, and the rim of what you see
	vec3 grey = mix(col, vec3(lum(col)) * vec3(0.92, 0.96, 1.0), 1.0);
	if (down > 0.5) grey = vec3(lum((a2 + b2) * 0.5)) * vec3(0.92, 0.96, 1.0);
	grey *= (0.92 - 0.90 * smoothstep(0.16, 0.56, r)) * (1.0 + 0.10 * wave);
	col = mix(o, mix(col, grey, down), max(k, hit));
	col = mix(col, flash, clamp(hit * hit * (0.35 + 1.0 * r) , 0.0, 0.92) * up * (1.0 - 0.6 * still));
	float shut = 0.62 - 0.62 * lids + 0.10 * (1.0 - 4.0 * c.x * c.x);
	col *= 1.0 - down * lids * smoothstep(shut - 0.12, shut + 0.02, abs(c.y) + 0.001);
	COLOR = vec4(col, 1.0);
}
"""
static var shader: Shader = null

## How far up a wave you are, 0 to 1. It starts at the top.
func swell() -> float:
	return 0.5 + 0.5 * cos(TAU * ride / WAVE)

## Coming down your eyes keep falling shut, never long enough to lose a fight.
func lids() -> float:
	if not told:
		return 0.0
	return pow(maxf(0.0, sin(PI * fposmod(ride, LIDS) / LIDS)), 10.0) * (0.45 if g.settings.get("motion", false) else 0.9)

func _look(node):
	if view != null and not is_instance_valid(view):
		view = null
	if view != null and view.get_parent() != node:
		view.queue_free()
		view = null
	if depth <= 0.0 or not LOOK.has(g.boosts.on):
		if view != null:
			view.queue_free()
			view = null
		return
	if view == null:
		if shader == null:
			shader = Shader.new()
			shader.code = CODE
		view = ColorRect.new()
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = shader
		view.material = m
		node.add_child(view)
		node.move_child(view, node.world.get_index() + 1)      # over the place, under your HUD
	view.size = node.get_viewport_rect().size
	var m2: ShaderMaterial = view.material
	m2.set_shader_parameter("mode", LOOK[g.boosts.on])
	m2.set_shader_parameter("k", smoothstep(0.0, 1.0, depth) * (0.55 + 0.45 * bite_now))
	m2.set_shader_parameter("down", 1.0 if told and g.boosts.crashing() else 0.0)
	m2.set_shader_parameter("beat", pulse)
	m2.set_shader_parameter("time", Time.get_ticks_msec() / 1000.0)
	m2.set_shader_parameter("hit", hit * bite_now)
	m2.set_shader_parameter("wave", swell())
	m2.set_shader_parameter("lids", lids())
	m2.set_shader_parameter("still", 1.0 if g.settings.get("motion", false) else 0.0)

## Spawnglass: everyone you couldn't see, in its own light, over the walls.
func draw(s, v):
	if not on("spawnglass"):
		if on("cindrite"):
			var q: Vector2 = s.player.p + s.aim * 12.0
			v.add_light(q, s.ground_lift(q) + 12.0, 34.0, Color(1.0, 0.35, 0.15), 0.5 + 1.8 * heat)
		return
	for e in s.enemies:
		if e.dead or not s.visible_at(e.p, 30.0) or s.los(s.player.p, e.p):
			continue
		var z: float = s.ground_lift(e.p)
		var tint: Color = v.energy(Color(0.62, 0.22, 1.0), 0.0, 0.12)
		var over: float = e.p.y + 900.0
		if s.flies(e) or str(e.get("role", "")) == "turret" or str(e.get("bot", "")) != "":
			Energy.orb(v, e.p, 7.0, tint, s.t, z + 14.0, over)
		else:
			FoeLook.draw(v, e, FoeLook.crew_of(str(e.get("model", s.foe.model))), 1.0, tint, z, over)
		v.add_light(e.p, z + 14.0, 60.0, Color(0.6, 0.2, 1.0), 1.6)
