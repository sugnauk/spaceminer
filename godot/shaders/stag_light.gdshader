shader_type canvas_item;
render_mode unshaded, blend_disabled;
// The giant stag's own look, laid over a finished picture of it (planets/giants/stag_body.gd):
// a body you see a little way into, clearer towards its feet, brighter where it turns away,
// with mist and small stars drifting inside it, and its light hanging in the air round it.
uniform sampler2D beast : filter_linear, repeat_disable;
uniform vec2 room = vec2(560.0, 460.0);     // world units across the picture
uniform vec2 mid = vec2(280.0, 200.0);      // the middle of its body in it: the stars move with that
uniform float ground = 330.0;               // where it stands, down from the top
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
// Stars deeper in than its hide: they slide past slower than it walks.
float stars(vec2 q, float wide, float few) {
	vec2 c = floor(q / wide);
	float h = hash(c + 7.0);
	if (h < few) return 0.0;
	vec2 at = (c + 0.25 + 0.5 * vec2(hash(c + 3.1), hash(c + 9.7))) * wide;
	vec2 d = abs(q - at);
	return step(max(d.x, d.y), 0.76) * (0.55 + 0.45 * sin(t * (0.7 + h) + h * 400.0));
}

void fragment() {
	vec2 q = UV * room;
	vec4 p = texture(beast, UV);
	float full = 0.0;
	vec3 air = vec3(0.0);
	for (int i = 0; i < 24; i++) {
		float k = (float(i) + 0.5) / 24.0;
		float r = k * k * 34.0 + 1.5;
		vec2 o = vec2(cos(float(i) * 2.39996), sin(float(i) * 2.39996)) * r;
		vec4 s = texture(beast, (q + o) / room);
		float hot = smoothstep(0.80, 1.0, min(s.r, s.g)) * s.a;
		air += s.rgb * hot * (1.0 - k * 0.8);
		if (i < 9) full += s.a;
	}
	air /= 24.0;
	full /= 9.0;
	if (p.a < 0.5) {
		float k = clamp(max(air.b, air.r) * (1.1 + 1.5 * lit), 0.0, 0.8);
		COLOR = vec4(mix(vec3(0.62, 0.62, 1.0), vec3(1.0, 0.97, 0.98), k), k);
	} else {
		float edge = pow(clamp((1.0 - full) * 1.7, 0.0, 1.0), 1.5);
		float low = smoothstep(-20.0, 40.0, ground - q.y);
		vec2 in_ = q - mid;
		float n = noise(in_ / 30.0 + vec2(t * 0.10, -t * 0.06) + 40.0);
		float w = noise(in_ / 11.0 + vec2(n * 3.0 - t * 0.08, t * 0.05) + 90.0);
		float mist = smoothstep(0.46, 0.92, n * 0.66 + w * 0.42);
		float hide = 1.0 - smoothstep(0.55, 0.85, min(p.r, p.g));        // not over its spots and antlers
		vec3 c = p.rgb;
		c += hide * mist * mix(vec3(0.09, 0.14, 0.36), vec3(0.26, 0.17, 0.42), w) * (1.0 - 0.7 * dark);
		float st = stars(in_ * 0.985, 9.0, 0.80) + 0.7 * stars(in_ * 0.97 + 31.0, 5.6, 0.90);
		c += hide * st * vec3(0.86, 0.88, 1.0) * (1.0 - 0.5 * dark);
		c += edge * mix(vec3(0.26, 0.34, 0.62), vec3(0.34, 0.28, 0.44), mist) * (1.0 - 0.5 * dark);
		c += air * (0.10 + 0.12 * lit);
		float a = mix(body, 1.0, max(edge, 1.0 - hide)) * mix(0.84, 1.0, low);
		COLOR = vec4(min(c, vec3(1.0)), min(a, 1.0));
	}
}
