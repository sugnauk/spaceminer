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
##   * the look: one screen shader for all of them, and for the crash;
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
	return crash * (1.0 + WORSE * had)

## What you feel as it takes.
func felt(node):
	var k: String = g.boosts.on
	g.notify("%s. %s" % [str(g.boosts.ITEMS[k].name), SAY[k] if bite_now > 0.6 or not LOOK.has(k) else "You hardly feel it. You need a few clean hours"], Color(str(g.boosts.ITEMS[k].col)))
	g.audio.play("overheat" if k == "cindrite" else "gun_gulp", Vector2.ZERO, -8.0 if k == "cindrite" else 0.0)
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
	calm_t = maxf(0.0, calm_t - dt)
	if high():
		var k: String = b.on
		if b.crashing() and not told:
			told = true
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
	depth = move_toward(depth, 1.0 if high() else 0.0, dt * 1.6)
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
float lum(vec3 c) { return dot(c, vec3(0.3, 0.59, 0.11)); }
vec3 hue(vec3 c, float a) {
	vec3 ax = vec3(0.57735);
	return c * cos(a) + cross(ax, c) * sin(a) + ax * dot(ax, c) * (1.0 - cos(a));
}
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r = length(c * vec2(1.0, 0.85));
	float edge = smoothstep(0.2, 0.62, r) * k;
	float up = 1.0 - down;
	float mv = 1.0 - still;
	vec3 col;
	if (mode == 1) uv += k * up * mv * 0.006 * vec2(sin(uv.y * 9.0 + time * 0.9), cos(uv.x * 8.0 + time * 0.7)) * (0.4 + 2.0 * edge);
	if (mode == 2) uv -= c * 0.035 * beat * k * mv * (0.3 + r);
	if (mode == 3) {
		// facets round the rim, as if looking out through the glass
		vec2 q = vec2(atan(c.y, c.x) * 3.5, r * 9.0 - time * 0.15 * mv);
		vec2 f = floor(q);
		vec2 h = fract(sin(vec2(dot(f, vec2(127.1, 311.7)), dot(f, vec2(269.5, 183.3)))) * 43758.5) - 0.5;
		uv += h * 0.05 * edge * up;
	}
	float split = (mode == 0 ? 0.011 : mode == 2 ? 0.004 : 0.007) * edge + down * k * 0.004;
	vec2 d = c * split * 2.0;
	col = vec3(texture(screen_tex, uv + d).r, texture(screen_tex, uv).g, texture(screen_tex, uv - d).b);
	if (mode <= 1 || down > 0.5) {
		// streaks out from the middle (Starsalt), soft rims (Driftmoss, any crash)
		vec3 s = col;
		for (int i = 1; i < 6; i++) {
			float f = float(i) / 5.0;
			s += texture(screen_tex, uv - c * f * (mode == 0 && up > 0.5 ? 0.16 : 0.05) * edge).rgb;
		}
		col = mix(col, s / 6.0, edge);
	}
	vec3 o = col;
	if (mode == 0) {
		col = mix(col, vec3(lum(col)) * vec3(0.86, 1.0, 1.16), 0.72);
		col = clamp((col - 0.5) * 1.22 + 0.55, 0.0, 1.0) + vec3(0.55, 0.72, 0.85) * edge * 0.30;
	} else if (mode == 1) {
		col = hue(col, 0.45 * sin(time * 0.35) + 0.75 * sin(r * 5.0 - time * 0.5));
		col = mix(vec3(lum(col)), col, 1.35) * 1.06 + vec3(0.08, 0.20, 0.07) * edge;
	} else if (mode == 2) {
		col = mix(vec3(lum(col)), col, 1.45);
		col = clamp((col - 0.45) * 1.25 + 0.47, 0.0, 1.0) * vec3(1.14, 0.95, 0.86);
		col = mix(col, vec3(0.62, 0.03, 0.01), edge * (0.42 + 0.4 * beat));
	} else {
		col = mix(col, vec3(lum(col)) * vec3(0.80, 0.55, 1.25), 0.78) * 0.72;
		// whoever the glass shows you burns through it
		col += vec3(0.85, 0.5, 1.0) * smoothstep(0.12, 0.45, o.b - o.g) * 0.9;
		col += vec3(0.42, 0.16, 0.75) * edge * (0.22 + 0.3 * beat);
	}
	// what it takes back: the colour, and the rim of what you see
	vec3 grey = vec3(lum(o)) * vec3(0.94, 0.95, 1.0);
	grey = mix(o, grey, 0.75) * (1.0 - 0.72 * smoothstep(0.22, 0.66, r));
	COLOR = vec4(mix(o, mix(col, grey, down), k), 1.0);
}
"""
static var shader: Shader = null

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
