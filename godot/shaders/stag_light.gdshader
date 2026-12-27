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

void fragment() {
	vec2 q = UV * room;
	vec4 p = texture(beast, UV);
	vec2 b = (floor((q - mid) / block) + 0.5) * block + mid;      // the middle of the block it is in
	float full = 0.0;
	for (int i = 0; i < 8; i++) {
		vec2 o = vec2(cos(float(i) * 0.7854), sin(float(i) * 0.7854)) * block * 1.6;
		full += step(0.5, texture(beast, (b + o) / room).a);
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
		float a = mix(body, 1.0, max(edge, 1.0 - hide)) * mix(0.84, 1.0, low);
		COLOR = vec4(min(c, vec3(1.0)), a);
	}
}
