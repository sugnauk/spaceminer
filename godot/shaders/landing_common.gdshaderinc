// Shared noise, terrain and colour helpers for the planet-landing views
// (descent_view, site_ground, globe_hd). Everything is evaluated per pixel
// at full resolution with smooth value noise and band-limited fbm (octaves
// finer than a pixel fade out), so the landings read as soft, lit, HD
// surfaces: no texture upscaling, no quantised light, no dithering.

float lh_hash2(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float lh_hash3(vec3 p) {
	p = fract(p * vec3(443.897, 441.423, 437.195));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

vec2 lh_hash22(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.xx + a.yz) * a.zy);
}

float lh_noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = lh_hash2(i);
	float b = lh_hash2(i + vec2(1.0, 0.0));
	float c = lh_hash2(i + vec2(0.0, 1.0));
	float d = lh_hash2(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float lh_noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float n000 = lh_hash3(i);
	float n100 = lh_hash3(i + vec3(1, 0, 0));
	float n010 = lh_hash3(i + vec3(0, 1, 0));
	float n110 = lh_hash3(i + vec3(1, 1, 0));
	float n001 = lh_hash3(i + vec3(0, 0, 1));
	float n101 = lh_hash3(i + vec3(1, 0, 1));
	float n011 = lh_hash3(i + vec3(0, 1, 1));
	float n111 = lh_hash3(i + vec3(1, 1, 1));
	return mix(mix(mix(n000, n100, u.x), mix(n010, n110, u.x), u.y),
		mix(mix(n001, n101, u.x), mix(n011, n111, u.x), u.y), u.z);
}

// Band-limited fbm: `px` is the size of one screen pixel in the units of p.
// Octaves whose wavelength is under ~2 pixels fade out instead of aliasing.
float lh_fbm(vec2 p, float px, int octaves) {
	float sum = 0.0;
	float amp = 0.5;
	float norm = 0.0;
	float wl = 1.0;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 14; i++) {
		if (i >= octaves) break;
		float keep = smoothstep(1.5, 4.0, wl / max(px, 1e-6));
		if (keep <= 0.0) break;
		sum += amp * (keep * lh_noise2(p) + (1.0 - keep) * 0.5);
		norm += amp;
		p = rot * p * 2.03 + vec2(17.3, -9.1);
		amp *= 0.5;
		wl *= 0.4926;
	}
	// faded octaves settle to the noise mean instead of darkening
	return norm > 0.0 ? sum / norm : 0.5;
}

float lh_fbm3(vec3 p, int octaves) {
	float sum = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 8; i++) {
		if (i >= octaves) break;
		sum += amp * lh_noise3(p);
		p = p * 2.02 + vec3(5.1, -3.7, 2.9);
		amp *= 0.5;
	}
	return sum / (1.0 - amp * 2.0 + 1e-6) * 1.0;
}

// Crater field: returns (height offset, floor mask). Cells of size 1 in p.
vec2 lh_craters(vec2 p, float px) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float h = 0.0;
	float fl = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 r = lh_hash22(i + o);
			if (r.x > 0.62) continue;                    // not every cell has one
			vec2 c = o + 0.25 + r * 0.5;
			float rad = 0.18 + 0.3 * lh_hash2(i + o + 7.7);
			float d = length(f - c) / rad;
			float aa = clamp(px / rad, 0.0, 1.0);
			float bowl = (1.0 - d * d) * step(d, 1.0);
			float rim = exp(-pow((d - 1.0) / 0.28, 2.0));
			h += (-0.9 * bowl + 0.45 * rim) * rad * (1.0 - aa);
			fl = max(fl, smoothstep(0.75, 0.55, d));
		}
	}
	return vec2(h, fl);
}

// Terra (temperate): height 0..1 with the sea at 0.5 -> colour.
vec3 lh_temperate(float h, float moist, float slope, float lat) {
	vec3 deep = vec3(0.035, 0.12, 0.24);
	vec3 shelf = vec3(0.07, 0.30, 0.40);
	vec3 sand = vec3(0.74, 0.69, 0.52);
	vec3 grass = vec3(0.30, 0.50, 0.22);
	vec3 meadow = vec3(0.46, 0.58, 0.28);
	vec3 forest = vec3(0.13, 0.30, 0.15);
	vec3 rock = vec3(0.45, 0.42, 0.37);
	vec3 snow = vec3(0.92, 0.94, 0.97);
	if (h < 0.5) {
		return mix(deep, shelf, smoothstep(0.36, 0.5, h));
	}
	float l = (h - 0.5) / 0.5;
	vec3 land = mix(meadow, grass, smoothstep(0.02, 0.12, l));
	land = mix(land, forest, smoothstep(0.45, 0.7, moist) * smoothstep(0.05, 0.2, l));
	land = mix(land, rock, smoothstep(0.42, 0.62, l + slope * 0.25));
	land = mix(land, snow, smoothstep(0.7, 0.8, l + abs(lat) * 0.3));
	return mix(sand, land, smoothstep(0.0, 0.025, l));
}

// Selka (lunar regolith): base albedo from maria and highlands.
vec3 lh_lunar(float mare, float bright) {
	vec3 high = vec3(0.56, 0.55, 0.53);
	vec3 low = vec3(0.30, 0.30, 0.31);
	vec3 col = mix(high, low, smoothstep(0.42, 0.56, mare));
	return mix(col, vec3(0.78, 0.78, 0.77), bright);
}
