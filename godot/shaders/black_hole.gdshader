shader_type canvas_item;
// The black hole of the Black hole nautilus (galaxy/deep/verge.gd): what burns
// as it goes round it, the ring of light it bends round itself, the stars it
// pushes aside, and dust on its way in. Drawn in cells of the game's size, under
// everything else. Units are the world's, y down; what lies flat round the hole
// is squashed by the camera, the hole itself is round on the screen.
uniform float t = 0.0;
uniform float dim = 1.0;
uniform vec2 mid = vec2(0.0);               // where the hole is ...
uniform float far = 1.0;                    // ... and how big: under 1 on the way in
uniform float flare = 0.0;                  // it has just swallowed something
uniform float surge = 0.0;                  // it pulls harder
uniform float sy = 0.788;                   // how much the camera squashes the ground
uniform vec4 wave[4];                       // radius, how wide, strength: fire going out from it
uniform vec4 lamp[24];
uniform vec4 lamp_col[24];
uniform int lamps = 0;
varying vec2 at;

const float RH = 150.0;

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
// the same, meeting itself after n cells of y
float round_noise(vec2 p, float n) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mod(i.y, n), b = mod(i.y + 1.0, n);
	return mix(mix(hash(vec2(i.x, a)), hash(vec2(i.x + 1.0, a)), f.x), mix(hash(vec2(i.x, b)), hash(vec2(i.x + 1.0, b)), f.x), f.y);
}

vec3 heat(float k) {
	vec3 c = mix(vec3(0.0), vec3(0.34, 0.06, 0.03), smoothstep(0.0, 0.28, k));
	c = mix(c, vec3(0.95, 0.36, 0.08), smoothstep(0.24, 0.55, k));
	c = mix(c, vec3(1.0, 0.78, 0.44), smoothstep(0.52, 0.84, k));
	return mix(c, vec3(1.0, 0.97, 0.90), smoothstep(0.82, 1.15, k));
}

// what goes round it: streaks drawn out by the pull, quicker the nearer it is
float streaks(float r, float a, float when) {
	float w = a + when * (1.9 * pow(260.0 / max(r, 120.0), 1.5));
	float l = log(max(r, 1.0));
	w = w / 6.2831853 + l * 0.34;
	return round_noise(vec2(l * 34.0, w * 14.0), 14.0) * 0.55 + round_noise(vec2(l * 78.0 + 9.0, w * 30.0), 30.0) * 0.45;
}
float flow(float r, float a) {
	float p = t * 0.11;
	float f = fract(p), g = fract(p + 0.5);
	float x = streaks(r, a, f / 0.11 + 7.0), y = streaks(r, a + 2.4, g / 0.11 + 3.0);
	return mix(y, x, 1.0 - abs(2.0 * f - 1.0));
}

void vertex() { at = VERTEX; }

void fragment() {
	vec2 p = floor(at / 3.0) * 3.0;
	vec2 w = (p - mid) / far;                      // on the ground
	vec2 s = vec2(w.x, w.y * sy);                  // on the screen
	float r = length(w), q = length(s);
	float a = atan(w.y, w.x);
	// the sky, pushed aside by it
	vec2 u = (s * (1.0 - RH * RH * 1.5 / (q * q + 9000.0)) * far + mid * 0.35);
	float n = noise(u / 620.0 + 3.0) * 0.55 + noise(u / 230.0) * 0.3 + noise(u / 80.0) * 0.15;
	vec3 col = vec3(0.012, 0.010, 0.026) + mix(vec3(0.050, 0.036, 0.105), vec3(0.115, 0.040, 0.075), noise(u / 800.0 + 40.0)) * smoothstep(0.40, 0.85, n);
	vec2 cell = floor(u / 21.0);
	float h = hash(cell + 11.0);
	vec2 star = (vec2(hash(cell + 3.0), hash(cell + 5.0)) * 15.0 + 3.0) - fract(u / 21.0) * 21.0;
	col += step(0.955, h) * step(max(abs(star.x), abs(star.y)), h > 0.992 ? 3.0 : 1.6) * vec3(0.62, 0.70, 0.95) * (0.25 + 0.9 * hash(cell + 8.0));
	// dust falling in from far out
	float f = flow(r, a);
	float lane = smoothstep(0.50, 0.86, f) * smoothstep(1900.0, 700.0, r) * smoothstep(330.0, 640.0, r);
	col += lane * mix(vec3(0.34, 0.12, 0.06), vec3(0.13, 0.08, 0.17), smoothstep(560.0, 1250.0, r)) * (0.8 + 0.6 * surge);
	// what burns
	float hot = 1.0 - (r - 212.0) / (400.0 + 90.0 * surge);
	float body = smoothstep(200.0, 226.0, r) * clamp(hot, 0.0, 1.0);
	float side = 1.0 - 0.26 * w.x / max(r, 1.0);     // the side that comes at you is brighter
	float k = (pow(body, 0.85) * (0.36 + 0.95 * f) * side) * (1.0 + 0.25 * surge) + body * flare * 0.55;
	col = mix(col, heat(k * 1.02), clamp(body * 2.6 * (0.35 + f), 0.0, 1.0));
	// the hole, and the light it bends round itself: the far side of the disc, seen over its top
	float over = 0.5 - 0.5 * s.y / max(q, 1.0);
	float bow = exp(-pow((q - 183.0) / (9.0 + 12.0 * over), 2.0)) * (0.35 + 0.75 * over);
	float thin = exp(-pow((q - 159.0) / 3.6, 2.0));
	float dark = smoothstep(RH + 26.0 + 20.0 * over, RH - 3.0, q);
	col *= 1.0 - dark;
	col += heat(clamp(bow * (0.75 + 0.5 * f) + flare * bow, 0.0, 1.1)) * bow + vec3(1.0, 0.86, 0.66) * thin * (0.75 + flare);
	if (q < RH - 1.0) col = vec3(0.0);
	// fire going out over the ground
	for (int i = 0; i < 4; i++) {
		if (wave[i].z <= 0.0) continue;
		float d = (r - wave[i].x + 13.0 * (noise(vec2(a * 9.0, t * 5.0 + float(i) * 7.0)) - 0.5)) / wave[i].y;
		float front = exp(-d * d * 3.0);
		float trail = d < 0.0 ? exp(d * 0.55) * (0.35 + 0.6 * f) : 0.0;
		col += heat(clamp(front * 1.1 + trail * 0.55, 0.0, 1.1)) * max(front, trail * 0.6) * wave[i].z;
	}
	vec3 add = vec3(0.0);
	for (int i = 0; i < 24; i++) {
		if (i >= lamps) break;
		vec2 d = p - lamp[i].xy;
		float z = clamp(1.0 - length(vec3(d, lamp[i].z * 0.6 + 60.0)) / (lamp[i].w * 1.2), 0.0, 1.0);
		add += lamp_col[i].rgb * lamp_col[i].a * z * z;
	}
	col += add * (0.035 + 0.10 * lane) * (1.0 - dark);
	COLOR = vec4(col * dim, 1.0);
}
