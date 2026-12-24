shader_type canvas_item;
// The lava a Volcano crab lives in (planets/giants/lava_lake.gd): plates of
// black skin drifting on something much hotter, banks you can see down over,
// a shore of scorched basalt whose cracks still glow, pools burning where a
// bomb came down, and a sheet of lava running out over the ground.
// The quad is square to the ground, world units. `mask` r says how far into
// the lava a place lies: the shore is where it passes 0.5 - level.
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 size = vec2(2400.0, 960.0);    // the quad, world units
uniform float view_tan = 0.9;
uniform float t = 0.0;
uniform float level = 0.0;                  // how far it has risen, in the mask's own measure
uniform float warm = 0.0;                   // about to rise: the shore lights up ahead of it
uniform float span = 300.0;                 // world units from 0 to 1 of the mask
uniform vec3 sun_col = vec3(1.0, 0.95, 0.85);
uniform vec3 amb = vec3(0.42, 0.44, 0.5);
uniform vec4 pools[16];                     // where a bomb burst: x, y, reach, heat
uniform int pools_n = 0;
uniform vec4 waves[12];                     // what just struck it: x, y, seconds since, strength
uniform int waves_n = 0;
uniform vec4 surge = vec4(0.0);             // a sheet running over the ground: where from, which way (x, y)
uniform vec4 surge_k = vec4(0.0);           // half its breadth, how far its front is, its length, how hot (0: none)
varying vec2 w;

const vec3 WHITE = vec3(1.25, 0.98, 0.48);
const vec3 GOLD = vec3(1.18, 0.62, 0.14);
const vec3 RED = vec3(0.94, 0.28, 0.05);
const vec3 DULL = vec3(0.42, 0.10, 0.04);
const vec3 SKIN = vec3(0.105, 0.080, 0.085);
const vec3 ROCK = vec3(0.225, 0.200, 0.205);
const vec3 ROCK2 = vec3(0.155, 0.135, 0.140);
const float BANK = 9.0;                     // from the ground to the lava
const float VX = 1.5;

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
vec2 hash2(vec2 p) { return vec2(hash(p), hash(p + 71.7)); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// how far p is from the nearest crack of a net with cells c wide; the cell's own number
vec2 net(vec2 p, float c) {
	p /= c;
	p += (vec2(noise(p * 1.9), noise(p * 1.9 + 19.0)) - 0.5) * 0.6;
	vec2 i = floor(p), f = fract(p);
	float a = 9.0, b = 9.0, id = 0.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 r = g + 0.1 + 0.8 * hash2(i + g) - f;
		float d = dot(r, r);
		if (d < a) { b = a; a = d; id = hash(i + g + 5.0); }
		else b = min(b, d);
	}
	return vec2((sqrt(b) - sqrt(a)) * c * 0.5, id);
}
void vertex() { w = UV * size; }

float deep(vec2 q) {                        // world units into the lava; under 0 on the shore
	return (texture(mask, q / size).r - 0.5 + level) * span + (noise(q / 21.0) - 0.5) * 16.0 + (noise(q / 6.0) - 0.5) * 5.0;
}
vec3 heat(float h) {
	h = floor(clamp(h, 0.0, 1.0) * 14.0 + 0.5) / 14.0;
	vec3 c = mix(SKIN, DULL, smoothstep(0.04, 0.25, h));
	c = mix(c, RED, smoothstep(0.22, 0.46, h));
	c = mix(c, GOLD, smoothstep(0.46, 0.72, h));
	return mix(c, WHITE, smoothstep(0.74, 1.0, h));
}
float rings(vec2 p) {
	float a = 0.0;
	for (int i = 0; i < waves_n; i++) {
		float r = length((p - waves[i].xy) * vec2(1.0, 1.1));
		float d = r - waves[i].z * 105.0 - 12.0;
		a += waves[i].w * exp(-d * d / 260.0) * exp(-waves[i].z * 1.0);
		a += waves[i].w * 0.8 * exp(-r * r / 1500.0) * exp(-waves[i].z * 1.7);      // torn open where it was struck
	}
	return a;
}
vec3 lava(vec2 p, float d) {
	float ring = rings(p);
	vec2 q = p + vec2(sin(p.y * 0.008 + t * 0.10), cos(p.x * 0.007 - t * 0.08)) * 26.0 + vec2(t * 5.0, t * 1.6);
	vec2 big = net(q, 118.0);
	vec2 small = net(q * 1.07 + 40.0, 34.0);
	float swell = 0.5 + 0.5 * sin(t * 0.9 + big.y * 40.0 + p.x * 0.012);
	float seam = smoothstep(7.0 + 5.0 * swell, 0.0, big.x);
	float fine = smoothstep(3.2, 0.0, small.x) * (0.35 + 0.65 * noise(q / 70.0 + t * 0.05));
	float h = max(seam * (0.40 + 0.16 * swell), fine * 0.26);                          // sullen, until something stirs it
	h = max(h, smoothstep(20.0, 1.0, d + 5.0 * noise(p / 11.0 + t * 0.3)) * 0.78);      // hottest along its bank
	h += min(ring, 0.62) * 0.62 * (0.7 + 0.6 * noise(q / 9.0 + 7.0)) + (noise(q / 17.0 + t * 0.1) - 0.5) * 0.12;
	vec3 c = heat(h);
	c += SKIN * 0.55 * step(h, 0.16) * (step(0.55, noise(q / 8.0)) + step(0.62, small.y)) * (sun_col * 0.6 + amb);
	return c;
}
void fragment() {
	vec2 p = floor(w / VX) * VX + VX * 0.5;
	float d = deep(p);
	vec3 light = amb * 0.9 + sun_col * 0.5;
	vec3 col = vec3(0.0);
	float a = 0.0;
	if (d > 0.0) {
		vec2 q = p;
		bool wall = false;
		float z = 0.0;
		for (int i = 0; i < 6; i++) {
			z -= VX;
			q.y -= VX * view_tan;
			if (deep(q) <= 0.0) { wall = true; break; }
		}
		if (wall) {
			float k = -z / BANK;
			col = mix(ROCK, ROCK2, step(0.5, noise(vec2(q.x / 5.0, z / 2.5)))) * light * (1.1 - 0.4 * k);
			col = mix(col, RED, smoothstep(0.35, 1.0, k) * 0.75);
			col += GOLD * step(0.80, noise(vec2(q.x / 3.0, z * 0.2))) * k * 0.6;
		} else {
			col = lava(q, deep(q));
		}
		a = 1.0;
	} else {
		// the shore: cooled flows, cracked, warm toward the edge
		float s = -d;
		float reach = 62.0 + 46.0 * (noise(p / 48.0) - 0.4);
		a = smoothstep(reach, reach * 0.45, s);
		if (a > 0.0) {
			vec2 n = net(p, 27.0);
			col = mix(ROCK2, ROCK, step(0.42, n.y)) * (0.86 + 0.28 * step(0.6, noise(p / 5.0))) * light;
			col *= 1.0 - 0.45 * smoothstep(2.2, 0.8, n.x);
			float near = smoothstep(34.0 + 62.0 * warm, 0.0, s);
			float h = near * smoothstep(2.0 + 2.2 * warm, 0.2, n.x) * (0.5 + 0.35 * sin(t * 1.7 + n.y * 30.0) + warm * 0.5);
			col = mix(col, heat(h), step(0.10, h));
			col += RED * 0.30 * near * near;
			a = step(0.5, a + (hash(p) - 0.5) * 0.35);
		}
	}
	float run = 0.0;                            // the sheet that runs out over the ground
	if (surge_k.w > 0.0) {
		vec2 e = p - surge.xy;
		float x = dot(e, surge.zw), y = dot(e, vec2(-surge.w, surge.z));
		float front = surge_k.y + (noise(vec2(y / 26.0, 3.0)) - 0.5) * 34.0 + (noise(vec2(y / 8.0, t * 2.0)) - 0.5) * 10.0;
		float side = surge_k.x + (noise(vec2(x / 24.0, 9.0)) - 0.5) * 26.0;
		float back = front - x;
		if (back > 0.0 && back < surge_k.z && x > 0.0 && abs(y) < side) {
			run = (1.0 - back / surge_k.z) * surge_k.w;
			run *= smoothstep(0.0, 14.0, side - abs(y)) * 0.5 + 0.5;
		}
	}
	float pool = 0.0;
	for (int i = 0; i < pools_n; i++) {
		vec2 e = p - pools[i].xy;
		float r = length(e * vec2(1.0, 1.08)) + (noise(p / 13.0 + float(i) * 7.0) - 0.5) * 15.0;
		pool = max(pool, pools[i].w * smoothstep(pools[i].z, pools[i].z - 7.0, r));
	}
	float on = max(pool, run);
	if (on > 0.02 && d < 0.0) {
		vec2 n = net(p + vec2(0.0, t * 1.5), 23.0);
		float h = max(smoothstep(4.5, 0.2, n.x), on * 1.25 - 0.45) * min(1.0, on * 1.6);
		h = max(h, step(on, 0.99) * step(0.9, run) * 0.95);
		vec3 c = heat(h) + SKIN * 0.5 * step(h, 0.12);
		float k = step(0.06, on);
		col = mix(col, c, k);
		a = max(a, k);
	}
	COLOR = vec4(col, a);
}
