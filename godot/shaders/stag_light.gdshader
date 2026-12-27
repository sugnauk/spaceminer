shader_type canvas_item;
render_mode unshaded, blend_disabled;
// The giant stag's own look, laid over a finished picture of it (planets/giants/stag_body.gd):
// a body you see a little way into, clearer towards its feet, brighter where it turns away,
// with mist and small stars drifting inside it, and its light hanging in the air round it: all of it
// in whole blocks and few shades, like the rest of the game.
uniform sampler2D beast : filter_nearest, repeat_disable;
uniform vec2 room = vec2(560.0, 460.0);     // world units across the picture
uniform vec2 mid = vec2(280.0, 200.0);      // the middle of its body in it: the stars move with that
uniform float ground = 330.0;               // where it stands, down from the top
uniform float block = 1.5;                  // world units
uniform float t = 0.0;
uniform float lit = 0.0;                    // its antlers
uniform float dark = 0.0;                   // 1: its light is out
uniform float body = 0.90;                  // how solid it is face on
uniform int weak_n = 0;                     // what to shoot at now
uniform vec4 weak[8];                       // where in the picture, how wide, how strongly
uniform int style = 0;                      // 0 its spots turn gold, 1 cracks with light in them, 2 a light deep inside
const vec3 GOLD = vec3(1.0, 0.86, 0.56);
float own(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }      // finer than hash(), which repeats in small cells

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// Stars deeper in than its hide, a block each: they slide past slower than it walks.
float stars(vec2 q, float wide, float few) {
	q = floor(q / block);
	vec2 c = floor(q / wide);
	float h = hash(c + 7.0);
	if (h < few) return 0.0;
	vec2 at = c * wide + floor(wide * vec2(hash(c + 3.1), hash(c + 9.7)));
	return q == at ? floor(2.99 * (0.5 + 0.5 * sin(t * (0.7 + h) + h * 400.0))) * 0.5 : 0.0;
}

// How near the edge between two cells of a cracked surface.
float crack(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	float d1 = 9.0, d2 = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		float d = length(g + vec2(own(i + g + 1.7), own(i + g + 5.3)) * 0.9 - f);
		if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) d2 = d;
	}
	return d2 - d1;
}

void fragment() {
	vec2 q = UV * room;
	vec4 p = texture(beast, UV);
	vec2 b = (floor((q - mid) / block) + 0.5) * block + mid;      // the middle of the block it is in
	float full = 0.0;
	float glint = 0.0;                                            // spots next to it
	for (int i = 0; i < 8; i++) {
		vec2 o = vec2(cos(float(i) * 0.7854), sin(float(i) * 0.7854)) * block * 1.6;
		vec4 s = texture(beast, (b + o) / room);
		full += step(0.5, s.a);
		glint += step(0.70, min(s.r, s.g)) * s.a;
	}
	if (p.a < 0.5) {
		float air = 0.0;
		for (int i = 0; i < 20; i++) {
			float k = (float(i) + 0.5) / 20.0;
			vec4 s = texture(beast, (b + vec2(cos(float(i) * 2.39996), sin(float(i) * 2.39996)) * (k * k * 26.0 + block)) / room);
			air += smoothstep(0.80, 1.0, min(s.r, s.g)) * s.a * (1.0 - k * 0.8);
		}
		float k = floor(clamp(air / 20.0 * (1.1 + 1.5 * lit), 0.0, 0.7) * 8.0 + 0.4 * hash(b)) / 8.0;
		COLOR = vec4(mix(vec3(0.62, 0.62, 1.0), vec3(1.0, 0.97, 0.98), k), k);
	} else {
		float edge = step(full, 5.5);
		float low = smoothstep(-20.0, 40.0, ground - b.y);
		vec2 in_ = b - mid;
		float n = noise(in_ / 30.0 + vec2(t * 0.10, -t * 0.06) + 40.0);
		float w = noise(in_ / 11.0 + vec2(n * 3.0 - t * 0.08, t * 0.05) + 90.0);
		float m = n * 0.66 + w * 0.42;
		float mist = 0.5 * step(0.60, m) + 0.5 * step(0.74, m);
		float hide = 1.0 - step(0.70, min(p.r, p.g));                    // not over its spots and antlers
		vec3 c = p.rgb;
		c += hide * mist * mix(vec3(0.06, 0.10, 0.24), vec3(0.17, 0.11, 0.28), step(0.5, w)) * (1.0 - 0.7 * dark);
		c += hide * (stars(in_ * 0.985, 7.0, 0.80) + 0.6 * stars(in_ * 0.97 + 31.0, 4.0, 0.92)) * vec3(0.86, 0.88, 1.0) * (1.0 - 0.5 * dark);
		c += edge * hide * vec3(0.16, 0.20, 0.34) * (1.0 - 0.5 * dark);
		float near = 0.0;
		vec2 of = vec2(0.0);
		for (int i = 0; i < weak_n; i++) {
			float k = weak[i].w * (1.0 - smoothstep(0.30, 1.0, length(b - weak[i].xy) / weak[i].z));
			if (k > near) { near = k; of = b - weak[i].xy; }
		}
		if (near > 0.0) {
			near = min(1.0, near * 1.5 + 0.10 * (hash(b) - 0.5));            // it ends in loose blocks, not in a line
			if (style == 0) {                                                  // gold spots, no two alike or in line, each with a little glow
				vec2 g = of / block / 12.0 + 40.0;
				float best = 9.0, size = 0.0;
				for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
					vec2 k = floor(g) + vec2(float(x), float(y));
					float d = length((k + 0.2 + 0.6 * vec2(own(k + 1.7), own(k + 5.3)) - g) * 12.0);
					float r = 1.0 + 1.5 * own(k + 8.1);
					if (d - r < best) { best = d - r; size = r; }
				}
				size *= smoothstep(0.10, 0.55, near);
				float on = max(step(best + 1.6, size * 1.6) * step(0.14, near), (1.0 - hide) * step(0.30, near));
				c = mix(c, mix(GOLD * vec3(1.0, 0.90, 0.80), vec3(1.0, 0.92, 0.70), step(best, -0.9)), on * 0.96);
				c += (1.0 - on) * hide * near * 0.30 * (1.0 - smoothstep(0.0, 4.0, best)) * vec3(1.0, 0.66, 0.26);
			} else if (style == 1) {                                           // thin cracks that break off, light in them
				vec2 q2 = of / 19.0 + 20.0 + 0.55 * vec2(noise(of / 9.0), noise(of / 9.0 + 50.0));
				float e = crack(q2);
				float runs = step(0.27, noise(of / 14.0 + 7.0));
				float line = step(e, 0.075 * near + 0.012) * step(0.16, near) * runs;
				c = mix(c, mix(GOLD * vec3(1.0, 0.88, 0.72), vec3(1.0, 0.94, 0.78), step(e, 0.035)), line * 0.95);
				c += (1.0 - line) * hide * runs * near * 0.28 * (1.0 - smoothstep(0.0, 0.42, e)) * vec3(1.0, 0.62, 0.22);
			} else {                                                          // a lantern inside: its coat stays, the light comes through the thin of it
				float heart = floor(near * near * (0.35 + 1.0 * m) * 5.0 + 0.5 * hash(b + 4.0)) / 5.0;
				float form = dot(p.rgb, vec3(0.35, 0.45, 0.20));
				vec3 glow = mix(vec3(0.80, 0.42, 0.95), vec3(1.0, 0.62, 0.62), smoothstep(0.10, 0.4, heart));      // through violet and rose, or gold on blue is grey
				glow = mix(glow, vec3(1.0, 0.90, 0.60), smoothstep(0.35, 0.75, heart));
				c = mix(c, glow * (0.50 + 0.95 * form), clamp(heart * 1.7, 0.0, 0.90) * mix(0.75, 1.0, hide));
				c += stars(of, 5.0, 0.45) * near * vec3(0.9, 0.75, 0.45);
			}
		}
		float a = mix(body, 1.0, max(edge, 1.0 - hide)) * mix(0.84, 1.0, low);
		COLOR = vec4(min(c, vec3(1.0)), a);
	}
}
