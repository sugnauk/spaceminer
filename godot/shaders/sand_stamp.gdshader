shader_type canvas_item;
render_mode blend_add, unshaded;
// One shape pressed into the live sand (planets/giants/sand_bed.gd), added to
// the height map: red how far it stands up (of 64), green how far it is sunk
// (of 128), blue how loose the sand is. COLOR: kind, up, down, seed.
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
uniform float torn_up = 0.35;           // how far a wave breaks the ground open: more on turf
varying vec4 par;
void vertex() { par = COLOR; }
void fragment() {
	vec2 u = UV * 2.0 - 1.0;
	int kind = int(par.r * 8.0 + 0.5);
	float seed = par.a * 91.0;
	float n = noise(u * 3.2 + seed) * 0.6 + noise(u * 7.5 + seed * 1.7) * 0.4;
	float r = length(u);
	float up = 0.0, down = 0.0, loose = 0.0;
	if (kind == 0) {                       // a heap
		float k = max(0.0, 1.0 - r * r * (0.85 + 0.35 * n));
		up = k * k * (0.72 + 0.56 * n);
		loose = smoothstep(0.02, 0.5, k);
	} else if (kind == 1) {                // a hole with sand thrown up round it, torn at the edge
		float a = atan(u.y, u.x);
		float tongue = noise(vec2(cos(a), sin(a)) * 4.0 + seed);
		float q = r / (0.80 + 0.34 * tongue);
		up = exp(-pow((r - 0.55) / (q > 0.62 ? 0.22 : 0.10), 2.0)) * (0.6 + 0.8 * n) * smoothstep(1.0, 0.8, q);
		float b = smoothstep(0.52, 0.0, r);
		down = b * b * (3.0 - 2.0 * b) * 0.6 + b * 0.4;
		loose = smoothstep(1.0, 0.72, q);
	} else if (kind == 2) {                // a wave running outwards
		vec2 o = u / max(r, 0.01);
		float torn = smoothstep(0.25, 0.7, noise(o * 2.6 + seed) * 0.65 + n * 0.35);       // broken up, no neat ring
		float w = 0.84 + 0.12 * (noise(o * 4.3 + seed * 2.0) - 0.5);
		up = exp(-pow((r - w) / 0.06, 2.0)) * (0.3 + 0.9 * n) * step(r, 1.0) * torn;
		down = exp(-pow((r - w + 0.16) / 0.08, 2.0)) * 0.7 * torn;
		loose = up * torn_up;
	} else if (kind == 3) {                // a trough with a bank along each side
		float e = smoothstep(1.0, 0.55, abs(u.x) + 0.25 * (n - 0.5));
		float v = abs(u.y) + (n - 0.5) * 0.16 + 0.3 * u.x * u.x * u.x * u.x;      // its ends draw in
		up = exp(-pow((v - 0.62) / 0.17, 2.0)) * e * (0.6 + 0.8 * n);
		down = smoothstep(0.62, 0.1, v) * e;
		loose = smoothstep(1.0, 0.7, v) * e;
	}
	COLOR = vec4(up * par.g, down * par.b, loose * min(1.0, (par.g + par.b) * 14.0) * 0.8, 1.0);
}
