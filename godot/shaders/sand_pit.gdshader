shader_type canvas_item;
// The bowl the Great worm pulls the sand into (planets/giants/giant_hunt.gd): a
// real hollow seen from the on-foot camera, sand sliding round and in.
// The quad is square to the ground, world units; the bowl's rim is its circle.
uniform float radius = 180.0;       // rim, world units
uniform float depth = 0.0;          // how deep the middle is now
uniform float view_tan = 0.9;
uniform float t = 0.0;
uniform float spin = 1.0;
uniform vec3 sand = vec3(0.8, 0.7, 0.5);
uniform vec3 dark = vec3(0.45, 0.36, 0.24);
uniform vec3 sun_dir = vec3(-0.55, 0.5, 0.67);
uniform vec3 sun_col = vec3(1.0, 0.95, 0.85);
uniform vec3 amb = vec3(0.42, 0.44, 0.5);
varying vec2 w;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { w = (UV - 0.5) * 2.0 * radius * 1.16; }

// height of the sand at p: 0 outside, a low heaped rim, then the bowl in
// terraces that wind towards the middle
float h(vec2 p) {
	float r = length(p) / radius;
	float k = depth / 62.0;
	float rim = 5.0 * k * exp(-pow((r - 1.0) / 0.07, 2.0));
	if (r >= 1.0) return rim;
	float a = atan(p.y, p.x);
	float bowl = depth * pow(1.0 - r, 1.15);
	float arm = sin(a * 5.0 + log(max(r, 0.03)) * 7.0 - t * 1.7 * spin);
	return rim - bowl + arm * 2.6 * k * smoothstep(1.0, 0.8, r) * smoothstep(0.0, 0.2, r);
}
void fragment() {
	vec2 p = floor(w / 1.5) * 1.5 + 0.75;            // on the voxel grid
	if (depth < 0.5) discard;
	// down the line of sight: up the screen as it sinks
	float top = 6.0;
	vec2 q = p + vec2(0.0, top * view_tan);
	float z = top;
	float dz = (top + depth + 4.0) / 56.0;
	float hit = -999.0;
	for (int i = 0; i < 58; i++) {
		if (h(q) >= z) { hit = z; break; }
		z -= dz;
		q.y -= dz * view_tan;
	}
	if (hit < -900.0) discard;
	float r = length(q) / radius;
	if (r > 1.13) discard;
	float e = 2.0;
	vec3 n = normalize(vec3(h(q - vec2(e, 0)) - h(q + vec2(e, 0)), h(q - vec2(0, e)) - h(q + vec2(0, e)), 2.0 * e));
	float a = atan(q.y, q.x);
	float lr = log(max(r, 0.03));
	float grain = noise(vec2(a * 9.0 + lr * 12.0 - t * 1.7 * spin, lr * 16.0 + t * 1.1));
	float fine = hash(floor(q / 1.5) + floor(t * 9.0) * step(0.93, hash(floor(q / 1.5))));
	vec3 col = mix(sand, dark, smoothstep(0.52, 0.86, grain) * 0.45 + fine * 0.10);
	col = mix(col, dark * 0.55, smoothstep(0.34, 0.0, r) * min(1.0, depth / 50.0));
	float lit = max(dot(n, normalize(sun_dir)), 0.0);
	lit = floor(lit * 9.0) / 9.0;
	float ao = mix(1.0, 0.5, clamp(-hit / 70.0, 0.0, 1.0));
	col *= (amb * 0.75 + sun_col * lit * 0.95) * ao;
	COLOR = vec4(col, smoothstep(1.13, 1.03, r));
}
