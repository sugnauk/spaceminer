shader_type canvas_item;
render_mode unshaded;
// The sand of a giant's den where something has moved it (planets/giants/
// sand_bed.gd): real heaps, holes and furrows seen from the on-foot camera.
// It lifts the ground already on the screen, so untouched sand stays exactly
// as it was, lights it by its new slope and shows fresh sand where it broke.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D map : repeat_disable, filter_linear;
uniform vec2 map_at;                // world place of the map's corner
uniform vec2 map_size = vec2(1024.0, 768.0);
uniform vec2 to_uv = vec2(0.001);   // a world unit on the screen
uniform float top = 40.0;
uniform float bottom = 40.0;
uniform float view_tan = 0.9;
uniform float t = 0.0;
uniform vec3 sand = vec3(0.8, 0.7, 0.5);
uniform vec3 dark = vec3(0.45, 0.36, 0.24);
uniform vec3 sun_dir = vec3(-0.55, 0.5, 0.67);
uniform vec3 sun_col = vec3(1.0, 0.95, 0.85);
uniform vec3 amb = vec3(0.42, 0.44, 0.5);
// the great bowl it pulls the sand into
uniform vec2 pit_at = vec2(0.0);
uniform float pit_r = 180.0;
uniform float pit_d = 0.0;
uniform float spin = 1.0;
varying vec2 w;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { w = VERTEX; }

// terraces that wind towards the middle
float pit(vec2 q) {
	if (pit_d < 0.5) return 0.0;
	vec2 p = q - pit_at;
	float r = length(p) / pit_r;
	if (r > 1.3) return 0.0;
	float k = pit_d / 62.0;
	float rim = 5.0 * k * exp(-pow((r - 1.0) / 0.07, 2.0));
	if (r >= 1.0) return rim;
	float a = atan(p.y, p.x);
	float arm = sin(a * 5.0 + log(max(r, 0.03)) * 7.0 - t * 1.7 * spin);
	return rim - pit_d * pow(1.0 - r, 1.15) + arm * 2.6 * k * smoothstep(1.0, 0.8, r) * smoothstep(0.0, 0.2, r);
}
float h(vec2 q) {
	vec4 m = textureLod(map, (q - map_at) / map_size, 0.0);
	return m.r * 64.0 - m.g * 128.0 + pit(q);
}
void fragment() {
	vec2 p = floor(w / 1.5) * 1.5 + 0.75;            // on the voxel grid
	// down the line of sight: up the screen as it sinks
	float z = top;
	float dz = (top + bottom) / 44.0;
	float hit = -999.0;
	vec2 q = p;
	for (int i = 0; i < 46; i++) {
		q = p + vec2(0.0, z * view_tan);
		if (h(q) >= z) { hit = z; break; }
		z -= dz;
	}
	if (hit < -900.0) discard;
	float a0 = hit, a1 = hit + dz;                    // closer in
	for (int i = 0; i < 4; i++) {
		float m = (a0 + a1) * 0.5;
		if (h(p + vec2(0.0, m * view_tan)) >= m) a0 = m; else a1 = m;
	}
	z = a0;
	q = p + vec2(0.0, z * view_tan);
	vec4 m = textureLod(map, (q - map_at) / map_size, 0.0);
	float e = 2.6;
	vec2 g = vec2(h(q + vec2(e, 0)) - h(q - vec2(e, 0)), h(q + vec2(0, e)) - h(q - vec2(0, e))) / (2.0 * e);
	float inside = pit_d > 0.5 ? smoothstep(1.06, 0.98, length(q - pit_at) / pit_r) : 0.0;
	float loose = clamp(m.b * 1.15, 0.0, 1.0);
	if (abs(z) < 0.35 && dot(g, g) < 0.0012 && loose < 0.03 && inside < 0.01) discard;
	// the ground that was here, moved to where it lies now
	vec3 was = textureLod(screen_tex, SCREEN_UV + (q - w) * to_uv, 0.0).rgb;
	vec2 cell = floor(q / 1.5);
	float grain = hash(cell);
	float drift = noise(q * vec2(0.05, 0.11) + noise(q * 0.03) * 3.0);
	vec3 s = mix(sand, dark, 0.12 + 0.30 * smoothstep(0.45, 0.8, drift) + 0.22 * step(0.86, grain));
	if (inside > 0.0) {                               // sand running round and in
		vec2 c = q - pit_at;
		float r = length(c) / pit_r;
		float lr = log(max(r, 0.03));
		float run = noise(vec2(atan(c.y, c.x) * 9.0 + lr * 12.0 - t * 1.7 * spin, lr * 16.0 + t * 1.1));
		vec3 b = mix(sand, dark, smoothstep(0.52, 0.86, run) * 0.45 + 0.10 * step(0.8, hash(cell + floor(t * 9.0))));
		s = mix(s, mix(b, dark * 0.55, smoothstep(0.34, 0.0, r) * min(1.0, pit_d / 50.0)), inside);
		loose = max(loose, inside);
	}
	vec3 sun = normalize(sun_dir);
	vec3 n = normalize(vec3(-g, 1.0));
	float flat_lit = max(sun.z, 0.05);
	float lit = max(dot(n, sun), 0.0);
	// its own shadow
	float sh = 1.0;
	for (int i = 1; i <= 7; i++) {
		float d = float(i) * 5.5;
		vec2 o = q + sun.xy / max(sun.z, 0.2) * d;
		sh = min(sh, 1.0 - 0.75 * smoothstep(0.5, 5.0, h(o) - z - d));
	}
	lit = floor(lit * sh * 14.0 + 0.5) / 14.0;
	vec3 light = amb * 0.75 + sun_col * lit * 0.95;
	vec3 flat_light = amb * 0.75 + sun_col * flat_lit * 0.95;
	float ao = mix(1.0, 0.42, clamp(-z / 75.0, 0.0, 1.0)) * mix(1.0, 1.08, clamp(z / 30.0, 0.0, 1.0));
	vec3 col = mix(was * light / flat_light, s * light, loose * 0.9) * ao;
	COLOR = vec4(col, 1.0);
}
