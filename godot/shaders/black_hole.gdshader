shader_type canvas_item;
// The black hole of the Black hole nautilus (galaxy/deep/verge.gd): heaps of
// burning gas going round it and in, arms of cooler gas further out, a red star
// it is pulling apart, the light it bends round itself, and the clouds and stars
// behind, which it pushes aside. Gas is one tile of heaps with its slopes
// (cloud_puff.webp), laid along a spiral, so the hole's own fire lights it from
// the side. Drawn in cells of the game's size, under everything else. Units are the world's, y down; what lies flat round the hole
// is squashed by the camera, the hole itself is round on the screen.
uniform sampler2D puff : filter_linear, repeat_enable;
uniform int mode = 0;                       // 0: all of it; 1: only the gas, over what is down in it
uniform vec4 part[8];                       // where something stands out of the gas: x, y, radius, 0..1
uniform int parts = 0;
uniform float t = 0.0;
uniform float dim = 1.0;
uniform vec2 mid = vec2(0.0);               // where the hole is ...
uniform float far = 1.0;                    // ... and how big: under 1 on the way in
uniform float flare = 0.0;                  // it has just swallowed something
uniform float surge = 0.0;                  // it pulls harder
uniform float sy = 0.788;                   // how much the camera squashes the ground
uniform vec2 sky = vec2(0.0);               // how far the clouds behind it have moved
uniform vec4 hand[2];                       // hands of fire dragged round it: angle, half its width, strength, which way
uniform vec4 wave[4];                       // radius, how wide, strength: fire going out from it
uniform vec4 lamp[24];
uniform vec4 lamp_col[24];
uniform int lamps = 0;
uniform vec4 star = vec4(1060.0, -690.0, 262.0, 1.0);   // the star it eats: x, y, radius, how much is left
varying vec2 at;

const float RH = 150.0;
const float TAU_ = 6.2831853;

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float puffs(vec2 p) { return clamp((textureLod(puff, p, 0.0).r - 0.28) * 2.1, 0.0, 1.0); }

vec3 heat(float k) {
	vec3 c = mix(vec3(0.020, 0.006, 0.012), vec3(0.30, 0.045, 0.03), smoothstep(0.02, 0.26, k));
	c = mix(c, vec3(0.88, 0.27, 0.055), smoothstep(0.22, 0.52, k));
	c = mix(c, vec3(1.0, 0.68, 0.30), smoothstep(0.50, 0.80, k));
	return mix(c, vec3(1.0, 0.96, 0.86), smoothstep(0.80, 1.12, k));
}

// Heaps of gas at l = log(r) and a, wound into a spiral and always on their way
// in. x: how high, y: how much the slope there faces the hole, z: the camera's side.
vec3 gas(float l, float a, float wide, float n, float wind, float speed, vec2 to_cam) {
	vec2 u = vec2(l * wide + t * speed, a / TAU_ * n + l * wind + t * speed * 0.55);
	vec3 q = textureLod(puff, u, 0.0).rgb;
	vec2 g = (q.gb - 0.5) * 2.0;                   // which way it faces, in the tile
	float out_ = -(g.x * wide + g.y * wind) / length(vec2(wide, wind));      // ... and here: towards the hole
	float round_ = g.y;
	return vec3(clamp((q.r - 0.28) * 2.1, 0.0, 1.0), out_, round_ * to_cam.x + out_ * to_cam.y);
}

void vertex() { at = VERTEX; }

void fragment() {
	vec2 p = floor(at / 3.0) * 3.0;
	vec2 w = (p - mid) / far;                      // on the ground
	vec2 s = vec2(w.x, w.y * sy);                  // on the screen
	float r = length(w), q = length(s);
	float a = atan(w.y, w.x);
	float l = log(max(r, 40.0));
	// the sky, pushed aside by it
	vec2 u = s * (1.0 - RH * RH * 1.5 / (q * q + 9000.0)) * far + sky;
	float n1 = puffs(u / 2600.0 + 0.13), n2 = puffs(u.yx / 1150.0 + n1 * 0.16);
	float cloud = smoothstep(0.30, 0.95, n1 * 0.6 + n2 * 0.5);
	vec3 col = mix(vec3(0.010, 0.009, 0.026), mix(vec3(0.085, 0.045, 0.190), vec3(0.230, 0.055, 0.130), smoothstep(0.25, 0.8, puffs(u / 3900.0 + 0.6))), cloud);
	col += vec3(0.10, 0.12, 0.26) * smoothstep(0.62, 1.0, n2) * cloud * 0.6;
	vec2 cell = floor(u / 21.0);
	float h = hash(cell + 11.0);
	vec2 dot_ = (vec2(hash(cell + 3.0), hash(cell + 5.0)) * 15.0 + 3.0) - fract(u / 21.0) * 21.0;
	col += step(0.945, h) * step(max(abs(dot_.x), abs(dot_.y)), h > 0.992 ? 3.0 : 1.6) * vec3(0.62, 0.70, 0.95) * (0.25 + 0.9 * hash(cell + 8.0)) * (1.0 - 0.6 * cloud);

	// the star it is eating
	vec2 sd = vec2(w.x - star.x, w.y * sy - star.y * sy);
	float sr = length(sd);
	vec2 inw = -normalize(vec2(star.x, star.y * sy));
	float lean = max(0.0, dot(sd / max(sr, 1.0), inw));       // drawn out towards the hole
	float edge = star.z * (1.0 + 0.36 * lean * lean * lean);
	float glow = exp(-max(sr - edge, 0.0) / 170.0);
	col += vec3(0.75, 0.16, 0.05) * glow * 0.62;
	if (sr < edge) {
		vec2 b = sd / edge;
		float z = sqrt(max(0.0, 1.0 - dot(b, b)));
		vec2 m = b / (0.55 + 0.45 * z);
		float c = puffs(m * 0.42 + vec2(t * 0.006, 0.0)) * 0.65 + puffs(m.yx * 1.1 - t * 0.011) * 0.45;
		col = heat(0.13 + 0.27 * z + (c - 0.45) * 0.62 + 0.30 * pow(1.0 - z, 3.0));
	}

	float full = 0.0;                              // how much gas there is, for mode 1
	if (mode == 1) col = vec3(0.0);

	// gas further out: arms of it, cold and violet far off, lit by the fire further in
	vec2 dir = w / max(r, 1.0);
	vec2 cam = vec2(-dir.x, dir.y);                // how much round, and out, face the camera
	vec3 big = gas(l, a, 0.60, 2.0, 0.42, 0.010, cam);
	vec3 small = gas(l + big.x * 0.10, a, 1.60, 6.0, 1.25, 0.017, cam);
	float rise = big.x * 0.62 + small.x * 0.46;
	float arm = 0.5 + 0.5 * cos(2.0 * (a + 2.35 * l + 0.03 * t) + 1.3 * big.x);
	float thick = smoothstep(1900.0, 820.0, r) * smoothstep(215.0, 330.0, r);
	float there = smoothstep(0.30, 0.74, rise * (0.62 + 0.62 * arm) + 0.10 * surge) * thick;
	float near_ = exp(-(r - 200.0) / (390.0 + 140.0 * surge + 120.0 * flare));
	float faces = clamp(0.40 + 0.95 * (big.y * 0.45 + small.y * 0.70), 0.0, 1.6);
	vec3 body = mix(vec3(0.050, 0.026, 0.085), vec3(0.120, 0.050, 0.130), rise) * (0.65 + 0.8 * clamp(0.5 + small.z, 0.0, 1.0));
	body += mix(vec3(0.62, 0.16, 0.12), vec3(1.0, 0.46, 0.15), near_) * faces * (0.10 + 1.25 * near_) * (0.35 + 0.9 * rise);
	float starlit = exp(-length(w - star.xy) / 420.0);
	body += vec3(0.85, 0.20, 0.08) * starlit * (0.3 + 0.8 * rise);
	col = mix(col, body, there * 0.92);
	full = mix(full, 1.0, there * 0.92);

	// the river of fire out of the star, down to the hole
	float sa = atan(star.y, star.x), sl = log(length(star.xy));
	float down = sl - l;                           // 0 at the star, more the nearer the hole
	float off = mod(a - (sa + 1.02 * down * (1.0 + 0.16 * down)) + PI, TAU_) - PI;
	float wide = mix(0.115, 0.30, smoothstep(0.0, 1.7, down));
	float mean = off / wide + (small.x - 0.5) * 1.3;
	float river = exp(-mean * mean * 1.5) * smoothstep(0.02, 0.20, down) * smoothstep(300.0, 420.0, r);
	col = mix(col, heat(0.20 + 0.36 * river + 0.55 * (small.x - 0.40) + 0.22 * small.y), clamp(river * 1.9 - 0.12, 0.0, 1.0));
	full = mix(full, 1.0, clamp(river * 1.9 - 0.12, 0.0, 1.0));

	// what burns, close in: heaps drawn out by the pull, with dark lanes in them
	vec3 f1 = gas(l, a, 0.95, 3.0, 1.15, 0.045, cam), f2 = gas(l + f1.x * 0.07, a, 2.3, 8.0, 3.0, 0.080, cam);
	float fire = f1.x * 0.55 + f2.x * 0.58;
	float hot = clamp(1.0 - (r - 206.0) / (300.0 + 80.0 * surge + 110.0 * (f1.x - 0.4)), 0.0, 1.0);
	float in_ = smoothstep(196.0, 222.0, r);
	float side = 1.0 - 0.30 * dir.x;               // the side that comes at you is brighter
	float k = (0.09 + 0.54 * hot + 0.95 * (fire - 0.46) + 0.26 * f2.y + 0.16 * f1.y) * side * (1.0 + 0.2 * surge) + 0.35 * flare * hot;
	float cover = in_ * smoothstep(0.02, 0.34, hot + 0.35 * (fire - 0.5) * smoothstep(0.0, 0.2, hot));
	col = mix(col, heat(k), cover);
	full = mix(full, 1.0, cover);
	// fire on its way over the ground: rings going out, and hands going round
	float blaze = 0.0, blazes = 0.0;
	for (int i = 0; i < 4; i++) {
		if (wave[i].z <= 0.0) continue;
		float d = (r - wave[i].x + 34.0 * (small.x - 0.5) + 22.0 * (f2.x - 0.5)) / wave[i].y;
		float front = exp(-d * d * 2.2);
		float trail = d < 0.0 ? exp(d * 0.42) * (0.15 + 1.1 * f2.x) : 0.0;
		blaze = max(blaze, front * 1.1 + trail * 0.62);
		blazes = max(blazes, max(front, trail * 0.85) * wave[i].z);
	}
	for (int i = 0; i < 2; i++) {
		if (hand[i].z <= 0.0) continue;
		float at_ = hand[i].x - hand[i].w * 0.42 * r / 900.0;
		float d = (mod(a - at_ + PI, TAU_) - PI) * r * hand[i].w / hand[i].y + 0.9 * (small.x - 0.5) + 0.5 * (f2.x - 0.5);
		float front = exp(-d * d * (d > 0.0 ? 3.4 : 1.6));
		float trail = d < 0.0 ? exp(d * 0.36) * (0.10 + 1.15 * f2.x) : 0.0;
		float reach_ = smoothstep(210.0, 260.0, r) * smoothstep(960.0 * hand[i].z + 60.0, 700.0 * hand[i].z, r);
		blaze = max(blaze, (front * 1.12 + trail * 0.60) * reach_);
		blazes = max(blazes, max(front, trail * 0.8) * reach_ * min(1.0, hand[i].z * 2.0));
	}
	blazes = clamp(blazes, 0.0, 1.0);
	if (mode == 1) {
		float open_ = 0.0, rim = 0.0;
		for (int i = 0; i < parts; i++) {
			float d = length(p - part[i].xy) / part[i].z + 0.55 * (small.x - 0.5) + 0.25 * (big.x - 0.5);
			open_ = max(open_, (1.0 - smoothstep(0.80, 1.06, d)) * part[i].w);
			rim = max(rim, exp(-pow((d - 1.05) / 0.11, 2.0)) * part[i].w);
		}
		vec3 lit = vec3(0.0);
		for (int i = 0; i < lamps; i++) {
			float z = clamp(1.0 - length(p - lamp[i].xy) / (lamp[i].w * 1.2), 0.0, 1.0);
			lit += lamp_col[i].rgb * lamp_col[i].a * z * z;
		}
		float veil = clamp(full * (0.35 + 1.05 * rise), 0.0, 0.97) * (1.0 - open_);
		if (parts > 0) veil *= smoothstep(1240.0, 900.0, length(p - part[0].xy));      // (only round it, and no edge)
		col = col / max(full, 0.05) + rim * vec3(0.75, 0.34, 0.16) * (0.3 + rise) + lit * (0.10 + 0.35 * rise);
		col = mix(col, heat(clamp(blaze, 0.0, 1.1)), blazes);
		COLOR = vec4(col * dim, max(veil, blazes));
	} else {
	col += vec3(0.42, 0.13, 0.05) * exp(-max(r - 230.0, 0.0) / 260.0) * (0.22 + 0.5 * flare) * in_ * (1.0 - cover);

	// the hole, and the light it bends round itself: the far side of the disc, seen over its top
	float over = 0.5 - 0.5 * s.y / max(q, 1.0);
	float bow = exp(-pow((q - 183.0) / (9.0 + 14.0 * over), 2.0)) * (0.30 + 0.80 * over);
	float thin = exp(-pow((q - 158.0) / 3.4, 2.0));
	float dark = smoothstep(RH + 26.0 + 20.0 * over, RH - 3.0, q);
	col *= 1.0 - dark;
	col += heat(clamp(bow * (0.62 + 0.75 * f2.x) + flare * bow, 0.0, 1.1)) * bow + vec3(1.0, 0.86, 0.66) * thin * (0.75 + flare);
	if (q < RH - 1.0) col = vec3(0.0);
	col = mix(col, heat(clamp(blaze, 0.0, 1.1)), blazes);
	vec3 add = vec3(0.0);
	for (int i = 0; i < 24; i++) {
		if (i >= lamps) break;
		vec2 d = p - lamp[i].xy;
		float z = clamp(1.0 - length(vec3(d, lamp[i].z * 0.6 + 60.0)) / (lamp[i].w * 1.2), 0.0, 1.0);
		add += lamp_col[i].rgb * lamp_col[i].a * z * z;
	}
	col += add * (0.03 + 0.30 * there * rise) * (1.0 - dark);
	COLOR = vec4(col * dim, 1.0);
	}
}
