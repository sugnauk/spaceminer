shader_type canvas_item;
// The fine ice of a planet's rings, going by (galaxy/deep/ring.gd): grooves of
// dust and grit drawn out along the way everything goes, thin in the lane the
// Ring eel keeps clear, and lit by whatever passes. Drawn in cells of the game's
// size, over the planet and under the lumps.
uniform float run = 0.0;                    // how far the race has come
uniform float t = 0.0;
uniform float dim = 1.0;
uniform float half_lane = 380.0;
uniform float fast = 1.0;                   // 0 standing still .. 1 at full speed: how long the streaks are
uniform vec4 lamp[24];                      // x, y, height, reach
uniform vec4 lamp_col[24];
uniform int lamps = 0;
uniform vec4 wake[12];                      // x, y, width, strength: where it has just been
uniform int wakes = 0;
varying vec2 at;

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

// bright grains, one to a cell, each a dash
float grains(vec2 p, vec2 cell, float some) {
	vec2 i = floor(p / cell);
	p.x += hash(vec2(i.y, 7.0)) * cell.x;
	i = floor(p / cell);
	vec2 f = fract(p / cell);
	float h = hash(i + 3.0);
	float len = mix(0.03, 0.12 + 0.5 * hash(i + 9.0), fast);
	return step(1.0 - some, h) * step(f.x, len) * step(abs(f.y - 0.5), 0.5) * (0.35 + 0.65 * hash(i + 5.0));
}

void vertex() { at = VERTEX; }

void fragment() {
	vec2 p = floor(at / 3.0) * 3.0;
	float out_ = smoothstep(half_lane * 0.72, half_lane * 1.12, abs(p.y));
	float groove = noise(vec2(3.0, p.y / 21.0)) * 0.55 + noise(vec2(9.0, p.y / 7.0)) * 0.25 + noise(vec2((p.x + run * 0.8) / 900.0, p.y / 34.0)) * 0.45;
	float dust = clamp((groove - 0.42) * 2.1, 0.0, 1.0) * mix(0.07, 0.62, out_);
	dust *= 0.72 + 0.5 * noise(vec2((p.x + run) / 170.0, p.y / 13.0));
	float g = grains(vec2(p.x + run, p.y), vec2(150.0, 6.0), mix(0.035, 0.20, out_)) * 0.75;
	g += grains(vec2(p.x + run * 0.62, p.y + 400.0), vec2(96.0, 3.0), mix(0.03, 0.16, out_)) * 0.34;
	float hot = 0.0;
	for (int i = 0; i < 12; i++) {                 // the wake: a long tongue of warm steam
		if (i >= wakes) break;
		vec2 q = (p - wake[i].xy) / vec2(150.0, wake[i].z);
		hot = max(hot, wake[i].w * exp(-dot(q, q)));
	}
	hot *= 0.45 + 0.9 * noise(vec2((p.x + run * 0.93) / 110.0, p.y / 15.0));
	vec3 col = (vec3(0.20, 0.37, 0.60) * dust + vec3(0.62, 0.82, 1.0) * g) * dim;
	vec3 add = vec3(0.0);
	for (int i = 0; i < 24; i++) {
		if (i >= lamps) break;
		vec2 d = p - lamp[i].xy;
		float k = clamp(1.0 - length(vec3(d, lamp[i].z * 0.6)) / (lamp[i].w * 1.25), 0.0, 1.0);
		add += lamp_col[i].rgb * lamp_col[i].a * k * k;
	}
	float body = clamp(dust + g + 0.05, 0.0, 1.0);
	col += add * (body * 0.95 + 0.05);
	col += vec3(1.0, 0.34, 0.14) * hot * 0.62;
	float a = clamp(dust * 0.72 + g + hot * 0.30 + max(add.r, max(add.g, add.b)) * 0.08, 0.0, 0.94);
	COLOR = vec4(col / max(a, 0.02) * min(1.0, a * 1.4), a);
}
