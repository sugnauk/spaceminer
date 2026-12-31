shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Lights that move, and what hangs in the air (src/art/air.gd): each is a
// quad in the room's own units. What falls on a surface multiplies the
// picture already there, so it lights floors that were baked long ago,
// furniture and people alike.
//   COLOR    rgb = the light's colour times its strength, a = a number of its own
//   UV       -1..1 across the quad, plus 4 x its kind (x) and 4 x its seed (y)

#include "res://shaders/liquid.gdshaderinc"

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float clock = 0.0;
uniform float passer = -1e5;       // a ship going by outside: where its shadow is on the floor (room x)
uniform float passer_w = 60.0;
uniform float dusk = 0.0;          // how much darker the room lies away from its lamps

varying vec2 room;
varying flat vec2 what;
varying vec2 q;
varying vec4 ink;

void vertex() {
	room = VERTEX;
	what = floor((UV + 2.0) / 4.0);
	q = UV - what * 4.0;
	ink = COLOR;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fall(float r) {
	float f = clamp(1.0 - r, 0.0, 1.0);
	return f * f * (1.6 - 0.6 * f);
}

void fragment() {
	int kind = int(what.x + 0.5);
	float seed = what.y;
	vec2 vx = (floor(room / 0.75) + 0.5) * 0.75;           // patterns keep to the fine voxels
	float r = length(q);
	float k = 0.0;              // light on the surface here
	vec3 col = ink.rgb;
	vec3 air = vec3(0.0);       // light in the air, over whatever is there
	float dark = 0.0;
	if (kind == 0 || kind == 13 || kind == 18) {   // a pool of light, or a flash that reaches what was dark
		k = fall(r);
	} else if (kind == 1) {     // daylight through a window: panes, a soft edge that widens with the way it has come
		float soft = 0.05 + 0.09 * (q.y * 0.5 + 0.5);
		vec2 e = smoothstep(vec2(1.0), vec2(1.0 - soft * 2.0), abs(q));
		float bars = smoothstep(0.02, 0.02 + soft, abs(abs(q.x) - 0.36)) * smoothstep(0.01, 0.01 + soft, abs(q.y + 0.1));
		float gone = 1.0 - 0.92 * smoothstep(1.0, 0.55, abs(room.x + room.y * 0.35 - passer) / passer_w);
		k = e.x * e.y * (0.25 + 0.75 * bars) * gone * (1.0 - 0.3 * (q.y * 0.5 + 0.5));
	} else if (kind == 2) {     // light that has come through water
		k = fall(r) * (0.22 + 1.5 * liq_caustic(vx * 1.6 + seed * 31.0, clock));
	} else if (kind == 3) {     // a lamp behind a turning fan
		float a = atan(q.y, q.x) + clock * (0.8 + ink.a);
		k = fall(r) * mix(1.0, smoothstep(-0.25, 0.25, sin(a * 4.0)), smoothstep(0.03, 0.16, r) * 0.75);
	} else if (kind == 4) {     // a lamp through leaves that stir
		vec2 w = vx * 0.11 + vec2(sin(clock * 0.7 + vx.y * 0.05), cos(clock * 0.55 + vx.x * 0.04)) * 0.22 + seed * 3.1;
		float n = noise(w) * 0.62 + noise(w * 2.3 + 9.0) * 0.38;
		k = fall(r) * (0.1 + 1.35 * smoothstep(0.44, 0.6, n));
	} else if (kind == 5) {     // a shaft of light standing in the air: narrow at the top, spread and faint below
		float y = q.y * 0.5 + 0.5;
		float side = smoothstep(1.0, 0.25, abs(q.x));
		float n = noise(vec2(q.x * 3.5 + seed, y * 1.4 - clock * 0.05)) * 0.6 + 0.4;
		float gone = ink.a > 0.5 ? 1.0 - 0.92 * smoothstep(1.0, 0.55, abs(room.x + room.y * 0.35 - passer) / passer_w) : 1.0;
		air = col * side * smoothstep(0.0, 0.1, y) * pow(1.0 - y, 1.3) * n * gone;
	} else if (kind == 6) {     // light off a hologram: rings running out, a spoke going round
		float ring = 0.5 + 0.5 * sin(r * 26.0 - clock * 1.6);
		float a = fract(atan(q.y, q.x) / 6.2832 - clock * 0.05);
		k = fall(r) * (0.7 + 0.35 * smoothstep(0.55, 0.95, ring) + 0.7 * smoothstep(0.86, 1.0, a) * smoothstep(0.1, 0.3, r));
	} else if (kind == 7) {     // firelight: it leans and jumps
		vec2 lean = vec2(noise(vec2(clock * 2.1, seed)), noise(vec2(clock * 1.7, seed + 9.0))) - 0.5;
		k = fall(length(q + lean * 0.22)) * (0.78 + 0.45 * noise(vec2(clock * 5.0, seed + 3.0)));
	} else if (kind == 8) {     // a room at rest: the dark over it, soft at its edges
		vec2 e = smoothstep(vec2(1.0), vec2(0.82), abs(q));
		dark = ink.a * e.x * e.y;
		air = col * dark;
	} else if (kind == 9 || kind == 12) {     // steam rising, or cold air falling and spreading: lit by the room round it
		float y = kind == 9 ? 0.5 - q.y * 0.5 : 0.5 + q.y * 0.5;       // 0 where it starts
		vec2 c = floor(vec2(q.x * 9.0 + sin(y * 5.0 - clock * 1.1 + seed) * 1.6 * y, y * 22.0 - clock * (kind == 9 ? 7.0 : 3.0)));
		float n = noise(c * vec2(0.42, 0.3) + seed * 7.0) * 0.65 + noise(c * 0.8 + seed) * 0.35;
		float wide = kind == 9 ? 0.25 + 0.75 * y : 0.45 + 0.55 * y;
		float body = smoothstep(wide, wide * 0.35, abs(q.x)) * smoothstep(0.0, 0.1, y) * (1.0 - y);
		float d = floor(smoothstep(0.42, 0.78, n + body * 0.18) * body * 5.0 + 0.5) / 5.0;
		vec3 lit = textureLod(screen, SCREEN_UV, 5.0).rgb;
		dark = d * ink.a * 0.5;
		air = (0.25 + lit * 0.9) * col * d * ink.a;
	} else if (kind == 10) {    // embers going up
		float y = 0.5 - q.y * 0.5;
		for (int i = 0; i < 5; i++) {
			float h = hash(vec2(float(i), seed));
			float u = fract(clock * (0.16 + 0.12 * h) + h * 7.0);
			vec2 o = vec2((h - 0.5) * 1.1 + 0.3 * sin(u * 7.0 + h * 20.0) * u, u);
			vec2 d = abs(vec2(q.x, y) - o) * ink.a * vec2(1.0, 2.0);        // a: half its width in fine voxels
			air += col * step(max(d.x, d.y), 0.75) * (1.0 - u) * smoothstep(0.0, 0.08, u);
		}
	} else if (kind == 11) {    // a glint on something precious
		float u = fract(clock * 0.22 + seed * 0.37);
		float on = smoothstep(0.0, 0.05, u) * smoothstep(0.13, 0.05, u);
		vec2 c = abs(q);
		float s = smoothstep(on, 0.0, c.x) * smoothstep(0.10, 0.0, c.y) + smoothstep(on, 0.0, c.y) * smoothstep(0.10, 0.0, c.x);
		air = col * s * on;
	} else if (kind == 17) {    // the glow in the air round a lamp: bright close in, then a wide soft edge
		vec3 there = textureLod(screen, SCREEN_UV, 0.0).rgb;
		float f = clamp(1.0 - r, 0.0, 1.0);
		air = col * (0.35 * f * f + 0.65 * f * f * f * f) * (1.0 - 0.8 * smoothstep(0.35, 1.0, max(there.r, max(there.g, there.b))));
	} else if (kind == 19) {    // the evening of a room: a little darker all over, but for what shines by itself
		vec3 there = textureLod(screen, SCREEN_UV, 0.0).rgb;
		float hi = max(there.r, max(there.g, there.b));
		dark = ink.a * (1.0 - 0.9 * smoothstep(0.8, 1.0, hi) * smoothstep(0.25, 0.6, hi - min(there.r, min(there.g, there.b))));
	}
	vec3 out_col = air;
	if (k > 0.002) {
		vec3 scr = textureLod(screen, SCREEN_UV, 0.0).rgb;
		// roughly what colour the surface has, whatever light it is in now
		float light = dot(textureLod(screen, SCREEN_UV, 4.0).rgb, vec3(0.3, 0.55, 0.15));
		vec3 body = scr / ((kind == 13 ? 0.09 : 0.38) + 1.1 * light);
		float room_left = 1.0 - smoothstep(0.3, 1.0, max(scr.r, max(scr.g, scr.b)));
		if (kind == 18 || kind == 7) {
			// lamplight is amber on a violet floor too, not pink; and where it
			// falls the evening is gone, so a pale floor has its pool of light as well
			// (leaves keep their green: grey light on them looks like frost)
			float leaf = clamp((scr.g - max(scr.r, scr.b)) * 6.0, 0.0, 1.0);
			body = mix(body, vec3(dot(body, vec3(0.3, 0.55, 0.15))), 0.65 * (1.0 - leaf)) * (1.0 - 0.45 * leaf);
			room_left = 1.0 - smoothstep(0.3, 0.8, max(scr.r, max(scr.g, scr.b)));
			// a hall's lamps (own number) overlap, so they leave what is bright as it is
			float lift = min(k * 1.6, 1.0) * (0.4 + 0.6 * room_left) + ink.a * fall(r) * room_left;
			out_col += scr * min(lift, 1.0) * dusk * vec3(1.12, 1.0, 0.8);
		}
		out_col += body * col * k * room_left;
	}
	COLOR = vec4(out_col, dark);
}
