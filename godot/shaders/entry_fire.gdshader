shader_type canvas_item;
// The fire of coming into air, seen from any side (art/ship_view.gd): a sheet
// that stands off the nose and streams back past the hull in small squares.
// The nose is at u = 0.93; the hull stays in sight inside it.
render_mode blend_premul_alpha, unshaded;
uniform float hot = 1.0;
uniform float cell = 0.012;          // a square, as a share of its length
uniform float seedf = 0.0;           // steps on: another picture of the same fire
uniform float wide = 0.34;
float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seedf) * 43758.5453); }
float ns(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	// x: 1 at the nose side, 0 far behind; y across
	vec2 p = (floor(UV / cell) + 0.5) * cell;
	float back = (0.93 - p.x);
	float y = (p.y - 0.5);
	float shell = wide * sqrt(max(back, 0.0) * 1.15);          // the bow wave, standing off the nose
	float d = shell - abs(y);
	float fl = ns(vec2(p.x * 26.0 + seedf, p.y * 60.0)) * 0.6 + ns(vec2(p.x * 9.0, p.y * 90.0)) * 0.5;
	float thick = mix(0.018, 0.10, smoothstep(0.0, 0.6, back));
	float s = back > 0.0 ? smoothstep(0.0, 0.006, d) * exp(-max(d, 0.0) / thick) : 0.0;
	float fade = exp(-max(back, 0.0) * 2.7);
	float body = back > 0.0 && d > 0.0 ? 0.20 * fade : 0.0;
	float st = back > 0.0 && d > 0.0 ? pow(ns(vec2(p.x * 3.5, p.y * 120.0)), 5.0) * 1.3 * exp(-back * 1.9) : 0.0;
	float v = (s * (0.55 + 0.75 * fl) * fade * 1.5 + body * (0.5 + fl) + st) * hot;
	vec3 c = mix(vec3(0.85, 0.12, 0.03), vec3(1.0, 0.45, 0.10), smoothstep(0.05, 0.5, v));
	c = mix(c, vec3(1.0, 0.86, 0.55), smoothstep(0.55, 1.25, v));
	COLOR = vec4(c * min(v * 1.15, 1.1), clamp(v * 0.75, 0.0, 0.8));
}
