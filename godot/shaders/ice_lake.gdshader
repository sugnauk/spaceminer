shader_type canvas_item;
// The frozen lake the Ice kraken lives under (planets/giants/ice_lake.gd): a
// sheet of ice with snow blown over it, clear places you can see down through,
// and holes that show how thick it is, with black water standing in them.
// The quad is square to the ground, world units. `mask` says, cell by cell:
// r how whole the ice is (a hole under a half), g how cracked, b lake or shore.
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 size = vec2(2400.0, 960.0);    // the quad, world units
uniform float view_tan = 0.9;
uniform float t = 0.0;
uniform vec3 sun_dir = vec3(-0.55, 0.5, 0.67);
uniform vec3 sun_col = vec3(1.0, 0.95, 0.85);
uniform vec3 amb = vec3(0.42, 0.44, 0.5);
uniform vec4 under[10];                     // what swims below: lengths a.xy to b.xy ...
uniform float under_r[10];                  // ... and how thick
uniform int under_n = 0;
uniform vec4 eyes[2];                       // x, y, how bright, how big
uniform vec4 lights[4];                     // lamps on the ice: x, y, reach, strength
uniform vec4 waves[12];                     // what just struck the lake: x, y, seconds since, strength (under 0: a dry blow on the ice)
uniform int waves_n = 0;
uniform bool drawn = false;                 // the ice is a picture built beforehand (den_floor.gd); plate_map g: where it is clear
uniform sampler2D plate : filter_linear, repeat_disable;
uniform sampler2D plate_map : filter_linear, repeat_disable;
uniform vec4 plate_at = vec4(0.0, 0.0, 1.0, 1.0);          // where the quad lies on it, and its size
uniform vec3 tone = vec3(1.0);
varying vec2 w;

const vec3 SNOW = vec3(0.90, 0.93, 0.95);
const vec3 FROST = vec3(0.62, 0.71, 0.76);
const vec3 BLUE = vec3(0.32, 0.45, 0.53);
const vec3 DEEP = vec3(0.10, 0.20, 0.27);
const vec3 WATER = vec3(0.022, 0.065, 0.105);
const vec3 GLOW = vec3(0.33, 0.94, 1.0);
const float THICK = 15.0;                   // from the top of the ice to the water in a hole
const float VX = 1.5;

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
vec2 hash2(vec2 p) { return vec2(hash(p), hash(p + 71.7)); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.03 + 7.1) * 0.3 + noise(p * 4.1 + 3.3) * 0.15; }

// how far p is from the nearest crack of a net with cells `c` wide, and that crack's own number
vec2 net(vec2 p, float c) {
	p /= c;
	p += (vec2(noise(p * 2.3), noise(p * 2.3 + 19.0)) - 0.5) * 0.35;
	vec2 i = floor(p), f = fract(p), at = vec2(0.0), mine = vec2(0.0);
	float best = 9.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 r = g + hash2(i + g) - f;
		float d = dot(r, r);
		if (d < best) { best = d; at = r; mine = i + g; }
	}
	float edge = 9.0, id = 0.0;
	for (int y = -2; y <= 2; y++) for (int x = -2; x <= 2; x++) {
		vec2 g = vec2(float(x), float(y));
		vec2 o = floor(p) + g;
		if (o == mine) continue;
		vec2 r = g + hash2(o) - f;
		float d = dot(0.5 * (at + r), normalize(r - at));
		if (d < edge) { edge = d; id = hash(o + mine); }
	}
	return vec2(edge * c, id);
}
void vertex() { w = UV * size; }

vec4 cell(vec2 q) { return texture(mask, q / size); }
float whole(vec2 q) { return cell(q).r + (noise(q / 9.0) - 0.5) * 0.10; }
float drift(vec2 p) {                       // low waves of snow, all leaning the way the wind went
	float n = fbm(p / 210.0 + 5.0);
	float rib = 0.5 + 0.5 * sin((p.y * 1.0 + p.x * 0.35) / 17.0 + noise(p / 60.0) * 7.0);
	return n + (rib - 0.5) * 0.07;
}
// the light, with less of its colour than its strength: snow stays white
vec3 pale(vec3 l) { return mix(vec3(dot(l, vec3(0.33, 0.5, 0.17))), l, 0.6); }

float below(vec2 p) {                       // the shape of what is under there
	float d = 1e5;
	for (int i = 0; i < under_n; i++) {
		vec2 a = under[i].xy, b = under[i].zw - a;
		float k = clamp(dot(p - a, b) / max(dot(b, b), 0.01), 0.0, 1.0);
		d = min(d, length((p - a - b * k) * vec2(1.0, 1.12)) - under_r[i]);
	}
	return d;
}
vec3 glare(vec2 p) {
	float g = 0.0;
	for (int i = 0; i < 2; i++) {
		if (eyes[i].z <= 0.0) continue;
		float d = length((p - eyes[i].xy) * vec2(1.0, 1.15)) / eyes[i].w;
		g += eyes[i].z * (exp(-d * d * 0.9) * 0.75 + smoothstep(0.52, 0.34, d) * 0.9);
	}
	return GLOW * g;
}
// Water: rings going out. Ice: x the water that ran out over it, y its foaming
// edge, z the snow a dry blow throws up in a ring.
float rings(vec2 p) {
	float a = 0.0;
	for (int i = 0; i < waves_n; i++) {
		if (waves[i].w <= 0.0) continue;
		float r = length((p - waves[i].xy) * vec2(1.0, 1.12));
		float d = r - waves[i].z * 95.0;
		a += waves[i].w * sin(d * 0.30) * exp(-d * d / 900.0) * exp(-waves[i].z * 1.1);
	}
	return a;
}
vec3 wash(vec2 p) {
	vec3 o = vec3(0.0);
	float ragged = (noise(p / 15.0) - 0.5) * 46.0 + (noise(p / 5.0) - 0.5) * 12.0;
	for (int i = 0; i < waves_n; i++) {
		float age = waves[i].z, k = waves[i].w;
		float r = length((p - waves[i].xy) * vec2(1.0, 1.12));
		if (k < 0.0) {
			float d = r + ragged * 0.4 - 24.0 - 260.0 * (1.0 - exp(-age * 3.2));
			o.z = max(o.z, -k * smoothstep(-34.0, -4.0, d) * step(d, 0.0) * smoothstep(0.75, 0.1, age));
			continue;
		}
		if (k < 0.5) continue;
		float run = 34.0 + 92.0 * k * (1.0 - exp(-age * 2.6)) + ragged;
		float gone = smoothstep(6.0, 1.6, age);
		o.x = max(o.x, smoothstep(0.0, 9.0, run - r) * gone);
		o.y = max(o.y, smoothstep(9.0, 2.0, abs(run - r - 5.0)) * smoothstep(1.7, 0.3, age));
	}
	return o;
}
void fragment() {
	vec2 p = floor(w / VX) * VX + VX * 0.5;
	vec4 c = cell(p);
	float shore = c.b + (noise(p / 26.0) - 0.5) * 0.35 + (noise(p / 7.0) - 0.5) * 0.12;
	if (shore < 0.42) discard;
	vec3 sun = normalize(sun_dir);
	vec3 col;
	float dark = smoothstep(12.0, -20.0, below(p));
	if (whole(p) < 0.5 && c.b > 0.3) {
		// down the line of sight: the far wall of the hole, or the water
		float z = 0.0;
		bool wall = false;
		vec2 q = p;
		for (int i = 0; i < 10; i++) {
			z -= VX;
			q.y -= VX * view_tan;
			if (z < -THICK) break;
			if (whole(q) >= 0.5) { wall = true; break; }
		}
		if (wall) {
			float k = -z / THICK;
			col = mix(FROST, BLUE, smoothstep(0.0, 0.35, k));
			col = mix(col, DEEP, smoothstep(0.35, 1.0, k));
			col *= 0.72 + 0.36 * step(0.5, noise(vec2(q.x / 6.0, z / 3.0))) * (1.0 - k);
			col *= pale(amb * 0.9 + sun_col * 0.45);
			col = mix(col, vec3(0.75, 0.88, 0.95), step(k, 0.11) * 0.6);
		} else {
			vec2 s = q * 0.035;
			float a = noise(s + vec2(t * 0.35, t * 0.22)) + noise(s * 2.1 - vec2(t * 0.3, -t * 0.41)) * 0.5;
			float ring = rings(q);
			a += ring * 0.55;
			float glint = step(1.16, a + noise(q * 0.21 + t * 0.6) * 0.18);
			col = WATER * (0.8 + 0.55 * a);
			col += vec3(0.20, 0.34, 0.44) * glint * 0.65;
			col *= 1.0 - 0.55 * dark;
			col += glare(p) * 0.95;
			col = mix(col, vec3(0.50, 0.68, 0.76), step(0.62, ring) * 0.75);
			float lap = whole(q + vec2(0.0, -3.0)) + 0.10 * ring + 0.06 * sin(t * 2.4 + q.x * 0.15);
			col = mix(col, vec3(0.55, 0.72, 0.8), step(0.44, lap) * 0.6);        // where it laps at the wall
		}
		COLOR = vec4(col, 1.0);
	} else if (drawn) {
		if (shore < 0.5) discard;                                                  // the shore is the ground's own
		vec2 uv = (w + plate_at.xy) / plate_at.zw;
		col = texture(plate, uv).rgb;
		float clear = smoothstep(0.35, 0.65, texture(plate_map, uv).g);
		col = mix(col, col * 0.30 + WATER * 0.35, dark * 0.85 * clear);
		if (c.g > 0.03) {
			vec2 n2 = net(p, 40.0);
			float wd = c.g * 3.4 * (0.45 + n2.y);
			col = mix(col, vec3(0.74, 0.87, 0.93), smoothstep(wd + 1.6, wd, n2.x) * min(1.0, c.g * 2.2));
			col = mix(col, WATER * 2.0, step(n2.x, wd * 0.42) * step(0.45, c.g));
		}
		vec3 wet = wash(p);
		col = mix(col, mix(col * vec3(0.80, 0.91, 1.0), mix(col * 0.60, WATER * 4.0, 0.30), clear), wet.x * 0.78);
		col = mix(col, vec3(0.86, 0.95, 1.0), wet.y * step(0.32, noise(p / 4.0)) * 0.9);
		col = mix(col, vec3(0.95, 0.98, 1.0), wet.z * step(0.30, noise(p / 6.0)) * 0.85);
		float edge = whole(p);
		col = mix(col, FROST * 1.12, step(edge, 0.60) * 0.8);
		col = mix(col, BLUE * 0.9, step(0.60, edge) * step(edge, 0.72) * 0.45);
		col = col * tone + glare(p) * (0.25 + 0.75 * clear);
		COLOR = vec4(col, 1.0);
	} else {
		float clear = smoothstep(0.47, 0.60, fbm(p / 210.0 + 2.7));
		float sn = drift(p);
		float snow = smoothstep(0.515, 0.525, sn + (hash(p) - 0.5) * 0.02) * (1.0 - clear * 0.35);
		snow = max(snow, smoothstep(0.80, 0.60, shore));                          // banked up along the shore
		// clear ice: dark, the light going down into it, what swims there
		vec2 dn = p - vec2(0.0, 26.0 * view_tan);
		vec3 deep = mix(DEEP * 0.85, DEEP * 1.35, noise(dn / 60.0));
		deep = mix(deep, WATER * 1.3, dark * 0.88);
		deep += glare(p);
		vec3 haze = mix(BLUE * 1.05, FROST * 0.88, 0.25 + 0.5 * step(0.5, fbm(p / 70.0 + 9.0)));
		col = mix(mix(haze, haze * 0.55, dark * 0.75) + glare(p) * 0.55, deep, mix(0.10, 0.86, clear));
		// bubbles frozen in, in strings
		vec2 bc = floor(p / 11.0);
		vec2 bo = (hash2(bc) - 0.5) * 6.0;
		float br = hash(bc + 3.0) * 3.2 - 0.4;
		float bub = step(length(mod(p, 11.0) - 5.5 - bo), br) * step(0.60, noise(bc * 0.33));
		col = mix(col, mix(BLUE, FROST, 0.55), bub * 0.42 * clear);
		// old cracks, each a white sheet leaning down into the ice
		vec2 n1 = net(p, 176.0);
		float on = step(0.36, n1.y);
		float lean = net(p - vec2(3.0, 7.0), 176.0).x;
		col = mix(col, BLUE * 1.25, on * step(lean, 5.0) * 0.32 * clear);
		col = mix(col, vec3(0.80, 0.90, 0.95), on * step(n1.x, 1.1) * 0.8);
		// where something has struck it
		if (c.g > 0.03) {
			vec2 n2 = net(p, 40.0);
			float wd = c.g * 3.4 * (0.45 + n2.y);
			col = mix(col, vec3(0.84, 0.93, 0.97), smoothstep(wd + 1.6, wd, n2.x) * min(1.0, c.g * 2.2));
			col = mix(col, WATER * 2.0, step(n2.x, wd * 0.42) * step(0.45, c.g));
			snow *= 1.0 - 0.6 * smoothstep(wd + 3.0, wd, n2.x);
		}
		float gloss = pow(max(0.0, 1.0 - abs(fract((p.x + p.y * 1.9) / 520.0 + noise(p / 120.0) * 0.18) - 0.5) * 5.0), 3.0);
		col += vec3(0.10, 0.13, 0.15) * gloss * clear;
		// snow lies on top, in low waves the wind left
		float e = 3.0;
		vec2 gr = vec2(drift(p + vec2(e, 0.0)) - drift(p - vec2(e, 0.0)), drift(p + vec2(0.0, e)) - drift(p - vec2(0.0, e)));
		float lit = clamp(0.72 + dot(-gr, sun.xy) * 9.0, 0.55, 1.10);
		lit = floor(lit * 9.0) / 9.0;
		vec3 top = mix(SNOW, FROST, step(0.68, noise(p / 5.0)) * 0.35) * lit;
		float lip = smoothstep(0.522, 0.510, drift(p + vec2(0.0, 4.0))) * snow;    // a drift's near edge stands up
		top = mix(top, FROST * 0.72, lip * 0.5);
		col = mix(col, top * vec3(1.42, 1.44, 1.46), snow);
		vec3 wet = wash(p);
		col = mix(col, mix(col * 0.60, WATER * 4.0, 0.30), wet.x * 0.78);          // slush, and wet ice
		col += vec3(0.13, 0.17, 0.20) * wet.x * step(0.80, noise(vec2(p.x / 19.0 + t * 0.4, p.y / 6.0 - t * 0.15)));
		col = mix(col, vec3(1.05, 1.16, 1.22), wet.y * step(0.32, noise(p / 4.0)) * 0.9);
		col = mix(col, vec3(1.28, 1.32, 1.36), wet.z * step(0.30, noise(p / 6.0)) * 0.85);
		float edge = whole(p);
		if (c.b > 0.3) {
			col = mix(col, FROST * 1.12, step(edge, 0.60) * 0.8);                  // broken clean at a hole's edge
			col = mix(col, BLUE * 0.9, step(0.60, edge) * step(edge, 0.72) * 0.45);   // ... and wet behind that
		}
		col *= pale(amb * 0.80 + sun_col * 0.52);
		col += glare(p) * 0.20;
		COLOR = vec4(col, smoothstep(0.42, 0.47, shore));
	}
	for (int i = 0; i < 4; i++) {
		if (lights[i].w > 0.0) COLOR.rgb *= 1.0 + vec3(0.9, 1.2, 1.3) * lights[i].w * smoothstep(lights[i].z, 0.0, length(p - lights[i].xy));
	}
}
