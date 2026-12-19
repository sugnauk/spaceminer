shader_type canvas_item;
// Faction territory on the galaxy map (src/galaxy/borders.gd). TEXTURE holds
// influence fields: r, g, b = the three factions, a = you, each f / fmax.
// Each faction's territory is where its field passes thr and beats the other
// two; it is drawn as a faint fill, an inner glow and a bright rim. Where two
// factions' fields both pass thr and come close, stripes mark disputed space.

uniform vec4 c0 : source_color;
uniform vec4 c1 : source_color;
uniform vec4 c2 : source_color;
uniform vec4 c3 : source_color;
uniform float thr = 0.5;
uniform float fmax = 2.0;
uniform float fade = 1.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// signed "distance" into territory i (field units): > 0 inside
float inside_d(vec3 f, int i) {
	float fi = f[i];
	float other = max(f[(i + 1) % 3], f[(i + 2) % 3]);
	return min(fi - thr, (fi - other) * 0.6);
}

vec4 layer(float d, vec3 col, float fill, float rim) {
	float aa = max(fwidth(d), 1e-5);
	float ins = smoothstep(-aa, aa, d);
	float line = 1.0 - smoothstep(aa * 0.4, aa * 1.4, abs(d));
	float inner = ins * exp(-d / 0.18);
	float outer = (1.0 - ins) * exp(d / 0.07);
	float a = ins * fill + inner * 0.34 + outer * 0.26 + line * rim;
	vec3 c = mix(col, vec3(1.0), line * 0.25);
	return vec4(c, clamp(a, 0.0, 1.0));
}

void fragment() {
	vec4 f = texture(TEXTURE, UV) * fmax;
	vec2 q = UV * vec2(2.6, 1.7);
	float n = vnoise(q * 6.0) * 0.65 + vnoise(q * 15.0) * 0.35 - 0.5;
	f += n * 0.30 * smoothstep(0.08, 0.45, f);
	vec3 ff = f.rgb;
	vec4 acc = vec4(0.0);
	vec3 cols[3] = {c0.rgb, c1.rgb, c2.rgb};
	for (int i = 0; i < 3; i++) {
		vec4 l = layer(inside_d(ff, i), cols[i], 0.15, 0.85);
		acc.rgb = mix(acc.rgb, l.rgb, l.a / max(acc.a + l.a, 1e-4));
		acc.a = max(acc.a, l.a);
	}
	// disputed: the two strongest factions both past thr and close together
	float hi = max(ff.r, max(ff.g, ff.b));
	float lo = ff.r + ff.g + ff.b - hi - min(ff.r, min(ff.g, ff.b));
	float disp = smoothstep(thr, thr + 0.15, lo) * (1.0 - smoothstep(0.0, 0.45, hi - lo));
	if (disp > 0.001) {
		int a = ff.r >= ff.g && ff.r >= ff.b ? 0 : (ff.g >= ff.b ? 1 : 2);
		int b = a == 0 ? (ff.g >= ff.b ? 1 : 2) : (a == 1 ? (ff.r >= ff.b ? 0 : 2) : (ff.r >= ff.g ? 0 : 1));
		float s = step(0.5, fract((FRAGCOORD.x + FRAGCOORD.y) / 12.0));
		vec3 sc = mix(cols[a], cols[b], s);
		acc.rgb = mix(acc.rgb, sc, disp * 0.6);
		acc.a = max(acc.a, disp * 0.28);
	}
	// you: an orange island over whoever's space it sits in
	vec4 y = layer(f.a - thr, c3.rgb, 0.06, 0.6);
	acc.rgb = mix(acc.rgb, y.rgb, y.a);
	acc.a = max(acc.a, y.a);
	COLOR = vec4(acc.rgb, acc.a * fade);
}
