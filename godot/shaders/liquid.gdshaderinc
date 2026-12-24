// Every liquid in the game: what it looks like and how it moves. Shared by
// voxel.gdshader (liquids in models: fountains, ponds, tanks) and
// liquid.gdshader (liquids in baked ground: rivers, streams, puddles, floor
// channels). Kinds are palette rows LIQ0 + kind (voxlib.py LIQUIDS):
// 0 water, 1 city river, 2 murk, 3 acid, 4 lit water (tanks, glow streams),
// 5 lava, 6 ice, 7 violet, 8 coolant, 9 puddle.
// Everything is worked out per voxel (w is a voxel's position), so water
// moves in the same small blocks the ground is built of.

const int LIQ0 = 224;
const int LIQ_N = 10;
// 10 is the bile of a Vharr nest: no palette row, a scene's materials ask for it
// (uniform bile), and its acid (3) turns into it
const int LIQ_BILE = 10;
// far from the bank; at the bank; foam and sparkle
const vec3 LIQ_DEEP[11] = vec3[](vec3(0.06, 0.30, 0.50), vec3(0.03, 0.05, 0.13), vec3(0.13, 0.16, 0.08), vec3(0.15, 0.33, 0.04), vec3(0.02, 0.24, 0.42), vec3(0.10, 0.035, 0.025), vec3(0.42, 0.60, 0.74), vec3(0.13, 0.05, 0.27), vec3(0.02, 0.16, 0.24), vec3(0.09, 0.10, 0.17), vec3(0.36, 0.17, 0.02));
const vec3 LIQ_EDGE[11] = vec3[](vec3(0.24, 0.66, 0.70), vec3(0.07, 0.15, 0.27), vec3(0.30, 0.31, 0.15), vec3(0.50, 0.72, 0.12), vec3(0.10, 0.62, 0.78), vec3(0.55, 0.12, 0.03), vec3(0.72, 0.86, 0.94), vec3(0.42, 0.20, 0.72), vec3(0.08, 0.50, 0.62), vec3(0.13, 0.15, 0.24), vec3(0.88, 0.58, 0.09));
const vec3 LIQ_FOAM[11] = vec3[](vec3(0.88, 0.97, 1.0), vec3(0.45, 0.80, 0.95), vec3(0.66, 0.68, 0.42), vec3(0.90, 1.0, 0.45), vec3(0.72, 1.0, 1.0), vec3(1.0, 0.80, 0.30), vec3(1.0, 1.0, 1.0), vec3(0.85, 0.66, 1.0), vec3(0.60, 1.0, 1.0), vec3(0.55, 0.65, 0.80), vec3(1.0, 0.92, 0.55));
// own light, how much it mirrors, how fast it runs, how rough it is
const vec4 LIQ_PRM[11] = vec4[](vec4(0.0, 0.62, 1.0, 1.0), vec4(0.05, 0.80, 0.7, 0.9), vec4(0.0, 0.42, 0.3, 0.6), vec4(0.45, 0.25, 0.45, 0.8), vec4(0.55, 0.35, 0.7, 0.9), vec4(1.0, 0.0, 0.22, 1.0), vec4(0.0, 0.42, 0.0, 0.0), vec4(0.5, 0.35, 0.35, 0.8), vec4(0.4, 0.35, 1.2, 0.9), vec4(0.0, 0.85, 0.12, 0.25), vec4(0.5, 0.2, 0.3, 0.7));

// caustics: how strongly sunlight, bent by the ripples, draws its web on the bed
const float LIQ_WEB[11] = float[](1.0, 0.55, 0.22, 0.5, 0.85, 0.0, 0.0, 0.7, 0.8, 0.0, 0.35);

float liq_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float liq_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(liq_hash(i), liq_hash(i + vec2(1.0, 0.0)), f.x), mix(liq_hash(i + vec2(0.0, 1.0)), liq_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// two sheets of ripples sliding over each other: long ones that run with the
// stream (+x) and short ones that cross it
vec2 liq_sheets(vec2 w, float run, float t) {
	return vec2(liq_noise(vec2(w.x * 0.045 - t * 0.75 * run, w.y * 0.17 + t * 0.06)), liq_noise(vec2(w.x * 0.13 - t * 0.9 * run, w.y * 0.23 - t * 0.35)));
}

// The surface at w: xy = its slope, z = height 0..1, w = the short ripples
vec4 liq_wave(int kind, vec2 w, float t) {
	vec4 pr = LIQ_PRM[kind];
	vec2 a = liq_sheets(w, pr.z, t);
	float h = a.x * 0.6 + a.y * 0.4;
	vec2 b = liq_sheets(w + vec2(2.0, 0.0), pr.z, t), c = liq_sheets(w + vec2(0.0, 2.0), pr.z, t);
	return vec4(vec2(b.x * 0.6 + b.y * 0.4 - h, c.x * 0.6 + c.y * 0.4 - h) * pr.w, h, a.y);
}

// One sheet of light: a net of bright lines between cells that wander and
// swap places. 0..1.
float liq_net(vec2 p, float t) {
	vec2 i = floor(p), f = p - i;
	float a = 9.0, b = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			float h = liq_hash(i + o);
			vec2 to = abs(fract(t * (0.11 + 0.10 * h) + vec2(h, h * 57.0)) * 2.0 - 1.0);     // there and back
			vec2 d = o + 0.08 + 0.84 * to * to * (3.0 - 2.0 * to) - f;
			float q = dot(d, d);
			b = min(b, max(a, q));
			a = min(a, q);
		}
	}
	float line = 1.0 - smoothstep(0.0, 0.24, sqrt(b) - sqrt(a));
	return line * line;
}

// Caustics: the web of light that ripples throw on whatever is under the
// water, or stands beside it. w in voxels (a cell is about 13 across), 0..1.
// Two nets slide over each other, brightest where they cross.
float liq_caustic(vec2 w, float t) {
	// the lines bend and swell with the water over them
	w += (vec2(liq_noise(w * 0.06 + t * 0.21), liq_noise(w * 0.06 + 19.0 - t * 0.17)) - 0.5) * 13.0;
	float a = liq_net(w * 0.075 + vec2(-t * 0.10, t * 0.03), t);
	float b = liq_net(w * vec2(0.095, 0.11) + vec2(t * 0.07, 7.3 - t * 0.09), t * 1.2);
	return floor(clamp(a * 0.55 + b * 0.35 + a * b * 1.2, 0.0, 1.0) * 6.0 + 0.5) / 6.0;
}

// The lava of a city: broad plates of dark crust, nearly still, a few thin
// cracks between them that glow in places. Fills a big part of the screen, so
// it stays darker than anything standing on it. over: what it mirrors.
vec3 liq_crust(vec2 w, float shore, vec3 over, float t) {
	vec2 q = w * vec2(0.026, 0.036) - vec2(t * 0.022, 0.0);
	q += (vec2(liq_noise(w * 0.09), liq_noise(w * 0.09 + 40.0)) - 0.5) * 0.34;      // ragged, not round
	float n = liq_noise(q) * 0.68 + liq_noise(q * 2.1 + 7.0) * 0.32;
	float gap = abs(n - 0.5);
	float hot = smoothstep(0.40, 0.72, liq_noise(q * 0.8 + vec2(3.0, t * 0.03)));     // where the crack is open
	float heat = (1.0 - smoothstep(0.004, 0.026, gap)) * (0.30 + 0.60 * hot) + (1.0 - smoothstep(0.0, 0.09, gap)) * 0.16 * hot;
	heat += (1.0 - smoothstep(0.0, 7.0, shore)) * 0.14;
	heat = floor(clamp(heat, 0.0, 1.0) * 9.0 + 0.5) / 9.0;
	vec3 c = LIQ_DEEP[5] * (0.75 + 0.6 * floor(liq_noise(w * 0.21 + 11.0) * 4.0) / 4.0 + 0.25 * step(0.5, n));
	// a little gloss: each plate is domed and catches the light along the
	// edge that faces it, and what the street throws down lies faintly on it
	float cold = 1.0 - smoothstep(0.0, 0.3, heat);
	vec2 e = q + vec2(0.075, 0.10);
	float dome = smoothstep(0.0, 0.16, abs(liq_noise(e) * 0.68 + liq_noise(e * 2.1 + 7.0) * 0.32 - 0.5)) - smoothstep(0.0, 0.16, gap);
	float shine = floor(smoothstep(0.22, 0.75, dome) * 5.0 + 0.5) / 5.0;
	c = c * (1.0 - 0.2 * cold) + (vec3(0.32, 0.25, 0.25) * shine + max(over - 0.45, 0.0) * 0.26) * cold;
	c = mix(c, vec3(0.40, 0.075, 0.02), smoothstep(0.05, 0.4, heat));
	return mix(c, vec3(0.90, 0.34, 0.06), smoothstep(0.4, 0.9, heat));
}

// Its colour. shore: voxels to the nearest bank; lum: how bright the light
// is here; refl: what it mirrors (rgb, how much of it is there); sky: what
// it mirrors where nothing stands; cw: where on the bed the light falls
// (w, pushed about by the waves, scaled up in small basins). sunk: what
// swims here below the surface, as the light finds it (rgb, how much of it).
vec3 liq_color(int kind, vec2 w, vec2 cw, vec4 wv, float shore, float lum, vec4 refl, vec3 sky, vec4 sunk, float t) {
	vec4 pr = LIQ_PRM[kind];
	float edge = 1.0 - smoothstep(0.0, 15.0, shore + (wv.z - 0.5) * 9.0);
	if (kind == 5) {
		// lava: dark plates drifting on something much hotter, parting and closing
		vec2 q = w * 0.075 - vec2(t * 0.16, 0.0);
		float n = liq_noise(q + (wv.zw - 0.5) * 0.9) * 0.65 + liq_noise(q * 2.3 + 7.0) * 0.35;
		float crack = 1.0 - smoothstep(0.01, 0.12, abs(n - 0.5));
		float heat = crack * (0.75 + 0.25 * sin(t * 1.3 + w.x * 0.05 + n * 9.0)) + edge * 0.22 + 0.10 * wv.w;
		heat = floor(clamp(heat, 0.0, 1.0) * 9.0 + 0.5) / 9.0;
		vec3 c = mix(LIQ_DEEP[5], vec3(0.62, 0.11, 0.02), smoothstep(0.05, 0.4, heat));
		c = mix(c, vec3(1.0, 0.42, 0.06), smoothstep(0.35, 0.7, heat));
		return mix(c, vec3(1.0, 0.86, 0.42), smoothstep(0.7, 1.0, heat));
	}
	vec3 c = mix(LIQ_DEEP[kind], LIQ_EDGE[kind], edge * 0.85);
	if (kind == 6) {
		// ice: still, clouded, with old cracks through it
		float cr = min(abs(liq_noise(w * 0.06) - 0.5), abs(liq_noise(w * 0.11 + 31.0) - 0.5) * 1.6);
		c = mix(c, LIQ_FOAM[6], (1.0 - smoothstep(0.008, 0.03, cr)) * 0.7);
		c *= 0.9 + 0.2 * liq_noise(w * 0.3);
	} else {
		c *= 0.80 + 0.4 * floor(wv.z * 6.0) / 6.0;
	}
	vec3 lit = c * mix(lum, 1.0, pr.x) + LIQ_EDGE[kind] * pr.x * 0.35 * wv.z;
	// seen through the water: its colour, and less of it the deeper it swims
	lit = mix(lit, mix(sunk.rgb * (LIQ_EDGE[kind] * 0.3 + 0.68), lit, 0.15), sunk.a);
	// more of a mirror where the surface tips away from the camera
	float k = pr.y * clamp(0.62 + wv.y * 2.2, 0.25, 1.0) * (1.0 - edge * 0.35) * (1.0 - sunk.a * 0.75);
	lit = mix(lit, mix(sky, refl.rgb, refl.a), k * mix(0.62, 1.0, refl.a));
	if (LIQ_WEB[kind] > 0.0) {
		// light focused on the bed: clear in the shallows, faint far down.
		// It needs light to focus, so it goes out in shadow and at night
		// unless the liquid glows
		float web = liq_caustic(cw, t) * LIQ_WEB[kind] * mix(0.5, 1.0, edge) * mix(clamp(lum, 0.0, 1.3), 1.0, pr.x);
		lit += mix(LIQ_EDGE[kind], LIQ_FOAM[kind], 0.45) * web * (0.65 + 0.35 * edge);
	}
	if (kind != 6) {
		// a lip of foam that laps at the bank, and sparks on the crests
		float lap = shore + sin(t * 1.4 + w.x * 0.13 + wv.z * 5.0) * 1.3 + (wv.w - 0.5) * 5.0;
		float foam = kind == 9 ? 0.0 : (1.0 - step(1.5, lap)) * 0.6 + step(5.0, lap) * (1.0 - step(6.0, lap)) * 0.25 * step(0.45, wv.w);
		float spark = step(0.70, wv.z) * step(0.86, liq_hash(w + floor(t * 5.0) * 3.7)) * pr.w;
		lit = mix(lit, LIQ_FOAM[kind] * mix(clamp(lum, 0.25, 1.15), 1.0, pr.x), clamp(foam + spark * 0.75, 0.0, 1.0));
	} else {
		lit += vec3(0.5) * step(0.985, liq_hash(w + floor(t * 1.5))) * lum;
	}
	if (kind == 3 || kind == 2 || kind == LIQ_BILE) {
		// gas coming up: a bubble swells, then breaks into a ring
		vec2 cell = floor(w / 17.0);
		float r0 = liq_hash(cell + 3.0);
		float u = fract(t * (0.25 + 0.3 * r0) + r0 * 7.0);
		vec2 at = (cell + 0.25 + 0.5 * vec2(liq_hash(cell + 11.0), liq_hash(cell + 23.0))) * 17.0 + 0.5;
		float d = length(w - at);
		float rad = u < 0.6 ? u * 4.5 : 2.7 + (u - 0.6) * 9.0;
		float on = r0 > (kind == LIQ_BILE ? 0.2 : 0.45) && shore > 7.0 ? 1.0 : 0.0;
		lit = mix(lit, LIQ_FOAM[kind] * mix(lum, 1.0, pr.x), on * (u < 0.6 ? step(d, rad) * 0.6 : step(abs(d - rad), 0.7) * (1.0 - u)));
	}
	return lit;
}
