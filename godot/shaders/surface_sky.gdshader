shader_type canvas_item;
render_mode unshaded;
// Planet surface backdrop (v0.29, src/planets/surface.gd): the sky behind a
// site's back ridge. Smooth gradients only (no dithering, no pixel steps):
// sky colour from zenith to a hazy horizon, a soft sun glow, three layers
// of distant ranges that fade into the haze (parallax with the camera), and
// on an airless moon a starfield and the parent planet hanging in the sky.

uniform float horizon = 300.0;      // screen y of the ridge line
uniform float cam_x = 0.0;          // camera x (world units) for parallax
uniform int biome = 0;              // 0 temperate (Terra), 1 lunar (Selka)
uniform vec3 zenith : source_color = vec3(0.16, 0.36, 0.66);
uniform vec3 haze : source_color = vec3(0.72, 0.82, 0.9);
uniform vec3 range_col : source_color = vec3(0.36, 0.46, 0.56);
uniform vec3 sun_col : source_color = vec3(1.0, 0.92, 0.78);
uniform vec2 sun_at = vec2(0.22, 0.12);   // screen fraction
uniform float seed = 0.0;
uniform float t = 0.0;

float h11(float x) { return fract(sin(x * 127.1 + seed) * 43758.5453); }
float h21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031 + seed * 0.013);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float vn(float x) {
	float i = floor(x), f = fract(x);
	float u = f * f * (3.0 - 2.0 * f);
	return mix(h11(i), h11(i + 1.0), u);
}
float ridge(float x, float s) {
	float a = 0.0, amp = 0.55, fq = 1.0;
	for (int i = 0; i < 4; i++) {
		a += (1.0 - abs(vn(x * fq + s) * 2.0 - 1.0)) * amp;
		fq *= 2.1; amp *= 0.48;
	}
	return a;
}
float vn2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), u.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), u.x), u.y);
}
float fbm2(vec2 p) {
	float a = 0.0, amp = 0.5;
	for (int i = 0; i < 5; i++) { a += vn2(p) * amp; p *= 2.02; amp *= 0.5; }
	return a;
}

void fragment() {
	vec2 sz = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 px = FRAGCOORD.xy;
	float y = px.y;
	float hz = horizon;
	// sky: zenith down to haze at the horizon
	float k = clamp((hz - y) / max(hz, 1.0), 0.0, 1.0);
	vec3 col = mix(haze, zenith, pow(k, 0.55));
	vec2 sp = sun_at * sz;
	float sd = length(px - sp) / sz.y;
	if (biome == 1) {
		// airless: black sky, stars, the sun a hard disc with a thin corona
		col = mix(vec3(0.012, 0.014, 0.022), vec3(0.03, 0.035, 0.05), 1.0 - k);
		vec2 cell = floor(px / 3.0);
		float st = h21(cell + floor(cam_x * 0.02));
		if (st > 0.9965) {
			vec2 cp = (cell + vec2(h21(cell + 3.0), h21(cell + 7.0))) * 3.0;
			float d = length(px - cp);
			float b = h21(cell + 11.0);
			col += vec3(0.75 + 0.25 * b, 0.82, 1.0) * smoothstep(1.6, 0.0, d) * (0.4 + 0.6 * b);
		}
		col += sun_col * (smoothstep(0.03, 0.022, sd) * 1.4 + exp(-sd * 18.0) * 0.35);
		// Terra in the sky: an ocean world with cloud bands, lit from the sun's side
		vec2 pc = vec2(0.72, 0.2) * sz + vec2(-cam_x * 0.01, 0.0);
		float pr = sz.y * 0.17;
		vec2 q = (px - pc) / pr;
		float r2 = dot(q, q);
		if (r2 < 1.0) {
			float z = sqrt(1.0 - r2);
			vec3 n = vec3(q, z);
			vec3 L = normalize(vec3((sp - pc) / pr, 0.6));
			float lit = clamp(dot(n, L) * 1.2 + 0.08, 0.0, 1.0);
			vec2 uv = q / (1.0 + z) * 2.2 + vec2(t * 0.003, 0.0);
			float land = smoothstep(0.52, 0.56, fbm2(uv * 2.0 + 4.0));
			float cloud = smoothstep(0.5, 0.75, fbm2(uv * 3.0 + vec2(9.0, 2.0)));
			vec3 sur = mix(vec3(0.07, 0.26, 0.45), vec3(0.24, 0.42, 0.3), land);
			sur = mix(sur, vec3(0.92, 0.95, 0.98), cloud * 0.85);
			col = sur * lit + vec3(0.02, 0.03, 0.06);
			col += vec3(0.35, 0.6, 1.0) * pow(1.0 - z, 3.0) * lit * 0.9;
		} else {
			float rim = exp(-(sqrt(r2) - 1.0) * 30.0);
			vec3 L = normalize(vec3((sp - pc) / pr, 0.6));
			col += vec3(0.3, 0.55, 1.0) * rim * clamp(dot(normalize(q), L.xy) + 0.3, 0.0, 1.0) * 0.6;
		}
	} else {
		col += sun_col * (exp(-sd * 7.0) * 0.45 + smoothstep(0.035, 0.02, sd) * 0.8);
		// high soft cloud bands drifting
		vec2 cp = vec2(px.x / sz.y + cam_x * 0.0004 + t * 0.004, px.y / sz.y * 3.2);
		float cl = smoothstep(0.55, 0.85, fbm2(cp * vec2(1.6, 1.0)));
		col = mix(col, mix(vec3(1.0), haze, 0.3), cl * k * 0.55);
	}
	// distant ranges: farthest first, each paler with the haze
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float par = 0.04 + 0.07 * fi;
		float wx = (px.x + cam_x * par * 3.0) / sz.y;
		float ht = (0.05 + 0.045 * fi) * sz.y * (0.55 + 0.6 * ridge(wx * (1.2 + fi * 0.6), fi * 13.0));
		float top = hz - ht + fi * sz.y * 0.012;
		if (y > top) {
			float a = (biome == 1) ? (0.28 + 0.24 * fi) : (0.55 - 0.16 * fi);
			vec3 rc = biome == 1 ? mix(vec3(0.28, 0.28, 0.3), vec3(0.42, 0.42, 0.44), fi * 0.5) : range_col * (0.8 + 0.12 * fi);
			// lit from the sun's side: brighter towards the crest
			rc *= 0.85 + 0.25 * clamp((y - top) / max(ht, 1.0), 0.0, 1.0) * -1.0 + 0.25;
			vec3 c2 = mix(rc, biome == 1 ? vec3(0.05) : haze, a);
			float soft = smoothstep(top, top + 1.5, y);
			col = mix(col, c2, soft);
			// the foot of each range sinks into the haze
			col = mix(col, biome == 1 ? vec3(0.2, 0.2, 0.21) : haze, smoothstep(top, hz, y) * 0.35);
		}
	}
	if (y > hz) col = biome == 1 ? vec3(0.2, 0.2, 0.21) : haze;
	COLOR = vec4(col, 1.0);
}
