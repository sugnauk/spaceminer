shader_type canvas_item;
// The gas round the Ship eater (galaxy/deep/graves.gd): cold and dark, two
// layers of heaps (cloud_puff.webp) with stars between them, and red wherever
// the beast's own light soaks into it. Drawn in cells of the game's size, under
// everything else. World units, y down.
uniform sampler2D puff : filter_linear, repeat_enable;
uniform float t = 0.0;
uniform float dim = 1.0;
uniform vec4 red = vec4(0.0, -300.0, 900.0, 0.0);    // where its light is, how far it reaches, how strong
uniform float suck = 0.0;                    // it draws the gas in
uniform float run = 0.0;                     // you are on your way there
// its colours: the empty sky, thin to thick, the gas from shade to light, and the beast's own light in it (haze.gd has others)
uniform vec3 deep_a = vec3(0.010, 0.017, 0.034);
uniform vec3 deep_b = vec3(0.030, 0.060, 0.105);
uniform vec3 gas_a = vec3(0.022, 0.040, 0.075);
uniform vec3 gas_b = vec3(0.060, 0.105, 0.170);
uniform vec3 gas_c = vec3(0.165, 0.225, 0.320);
uniform vec3 glow = vec3(1.25, 0.13, 0.09);
uniform vec4 edge = vec4(0.0);               // it thins out from xy to zw (battlefields.gd); 0: it has no end
uniform float clear_r = 0.0;                 // no gas nearer the middle than about this
uniform vec4 lamp[24];
uniform vec4 lamp_col[24];
uniform int lamps = 0;
varying vec2 at;

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
// how high the gas is heaped here, and how much its slope faces up the picture
vec2 heap(vec2 p) { vec3 q = textureLod(puff, p, 0.0).rgb; return vec2(clamp((q.r - 0.24) * 1.9, 0.0, 1.0), (0.5 - q.b) * 2.0); }

void vertex() { at = VERTEX; }

void fragment() {
	vec2 p = floor(at / 3.0) * 3.0;
	vec2 o = p - red.xy;
	float r = length(o);
	// drawn in, it runs in streaks to the mouth
	float a = atan(o.y, o.x);
	vec2 q = p + o * 0.10 * suck + vec2(-o.y, o.x) * 0.35 * suck * exp(-r / 600.0);
	vec2 go = vec2(t * 5.0, -t * mix(3.0, 70.0, run));
	vec2 far = heap((q * 0.8 + go * 0.4) / 1500.0 + vec2(0.31, 0.62));
	vec2 mid = heap((q + go) / 980.0 + vec2(far.x * 0.10));
	vec2 fine = heap((q.yx - go.yx) / 390.0 + vec2(mid.x * 0.12));
	float h = mid.x * 0.62 + fine.x * 0.38;
	float cover = smoothstep(0.30, 0.78, h);
	if (clear_r > 0.0) cover *= mix(0.16, 1.0, smoothstep(clear_r * 0.55, clear_r * 1.15, length(p) + (h - 0.5) * 420.0));
	vec3 col = mix(deep_a, deep_b, smoothstep(0.2, 0.9, far.x));
	// stars, where the gas is thin
	vec2 cell = floor(p / 6.0);
	float s = hash(cell);
	col += vec3(0.75, 0.85, 1.0) * step(0.9955, s) * (0.35 + 0.65 * hash(cell + 7.0)) * (1.0 - cover) * (1.0 - smoothstep(0.35, 0.8, far.x));
	float lit = clamp(0.45 + 0.75 * (mid.y * 0.6 + fine.y * 0.4), 0.0, 1.0);
	vec3 gas = mix(gas_a, mix(gas_b, gas_c, smoothstep(0.5, 1.0, h)), lit * smoothstep(0.25, 0.9, h));
	col = mix(col, gas, cover * 0.94);
	float body = 0.25 + 0.75 * h;
	float k = clamp(1.0 - r / red.z, 0.0, 1.0);
	col += glow * red.w * k * k * body * (0.55 + 0.45 * lit);
	if (suck > 0.0) {
		float streak = textureLod(puff, vec2(a * 0.95, r / 900.0 + t * 0.55), 0.0).r;
		col += vec3(0.33, 0.33, 0.33) * mix(glow, vec3(0.3), 0.15) * suck * smoothstep(0.52, 0.80, streak) * exp(-r / 420.0) * smoothstep(40.0, 140.0, r);
	}
	for (int i = 0; i < 24; i++) {
		if (i >= lamps) break;
		float d = length(vec3(p - lamp[i].xy, lamp[i].z + 90.0)) / lamp[i].w;
		float m = clamp(1.0 - d, 0.0, 1.0);
		col += lamp_col[i].rgb * lamp_col[i].a * m * m * (0.03 + 0.26 * h * (0.5 + 0.5 * lit));
	}
	col *= dim;
	float there = 1.0;
	if (edge.z > 0.0) there = 1.0 - smoothstep(0.0, 1.0, (length(p / edge.zw) - edge.x / edge.z) / (1.0 - edge.x / edge.z) + (0.5 - h) * 0.35);
	COLOR = vec4(floor(col * 72.0 + hash(p) * 0.6) / 72.0, there);
}
