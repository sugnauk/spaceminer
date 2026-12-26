shader_type canvas_item;
// The star the Sun moth lives at (galaxy/deep/corona.gd): its face filling the
// top of the view, the fire that stands off its edge, the light that streams
// from it through hot dust, and the dark behind whatever is in its way. Drawn
// in cells of the game's size, under everything else. World units, y down.
uniform float t = 0.0;
uniform float dim = 1.0;
uniform vec2 sun = vec2(0.0, -1850.0);      // its middle ...
uniform float sun_r = 1400.0;               // ... and how big it is
uniform float flare = 0.0;                  // 0 .. 1 gathering, over 1 bursting
uniform float dusk = 0.0;                   // 1: something is before it, and only its edge shows
uniform vec4 caster[16];                    // where, half as wide as it is, how far its shade reaches
uniform int casters = 0;
uniform vec4 lamp[24];
uniform vec4 lamp_col[24];
uniform int lamps = 0;
varying vec2 at;

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float cloud(vec2 p) { return noise(p) * 0.55 + noise(p * 2.7 + 9.0) * 0.30 + noise(p * 6.1 + 4.0) * 0.15; }

vec3 heat(float k) {
	vec3 c = mix(vec3(0.0), vec3(0.30, 0.05, 0.02), smoothstep(0.0, 0.25, k));
	c = mix(c, vec3(0.86, 0.22, 0.04), smoothstep(0.22, 0.50, k));
	c = mix(c, vec3(1.0, 0.60, 0.20), smoothstep(0.48, 0.76, k));
	return mix(c, vec3(1.0, 0.94, 0.78), smoothstep(0.74, 1.05, k));
}

// how dark it is at p, behind what stands in the light (corona.gd shade_at() is the same)
float shade(vec2 p, float r) {
	float k = 0.0;
	for (int i = 0; i < 16; i++) {
		if (i >= casters) break;
		vec2 c = caster[i].xy - sun;
		float rc = length(c);
		float past = r - rc;
		if (past < -30.0) continue;
		vec2 n = c / rc;
		float side = abs(dot(p, vec2(-n.y, n.x))) * rc / max(r, 1.0);
		float w = caster[i].z * (1.0 - 0.55 * clamp(past / caster[i].w, 0.0, 1.0));
		float soft = 8.0 + past * 0.045;
		past -= min(side * side / w, w) * 0.6;                      // (round at the top, as what throws it is)
		k = max(k, (1.0 - smoothstep(w - soft, w + soft, side)) * (1.0 - smoothstep(0.62, 1.0, past / caster[i].w)) * smoothstep(-30.0, 40.0, past));
	}
	return k;
}

void vertex() { at = VERTEX; }

void fragment() {
	vec2 p = floor(at / 3.0) * 3.0;
	vec2 o = p - sun;
	float r = length(o);
	float a = atan(o.x, o.y);                     // 0 straight down from its middle
	float off = (r - sun_r) / 1400.0 * 1400.0 / max(sun_r, 1.0);      // how far past its edge, in its own size
	float size = sun_r / 1400.0;
	float burst = max(0.0, flare - 1.0);
	float day = 1.0 - 0.94 * dusk;
	// far sky
	float n = cloud(p / 520.0 + vec2(3.0, 0.0));
	vec3 col = vec3(0.022, 0.010, 0.016) + vec3(0.085, 0.022, 0.018) * smoothstep(0.35, 0.8, n);
	vec2 cell = floor(p / 27.0);
	float h = hash(cell + 11.0);
	vec2 star = vec2(hash(cell + 3.0), hash(cell + 5.0)) * 20.0 + 3.0 - fract(p / 27.0) * 27.0;
	col += step(0.965, h) * step(max(abs(star.x), abs(star.y)), 1.6) * vec3(0.8, 0.6, 0.5) * (0.15 + 0.45 * dusk) * hash(cell + 8.0);
	// hot dust, lit from the star: rays that crawl, and lumps drifting down
	float ray = noise(vec2(a * 34.0, t * 0.10)) * 0.6 + noise(vec2(a * 95.0 + 7.0, t * 0.17)) * 0.4;
	float dust = cloud(vec2(o.x, o.y - t * 26.0) / 300.0);
	float grain = cloud(vec2(o.x, o.y - t * 60.0) / 74.0);
	float s = shade(o, r);
	float glow = exp(-max(off, 0.0) * 1.55);
	float lit = glow * (0.34 + 0.40 * dust + 0.24 * grain) * (0.72 + 0.62 * ray) * (1.0 + 0.45 * flare + 0.9 * burst);
	lit = floor(lit * 26.0) / 26.0;                // in steps, as all the game's light is
	float open = (1.0 - s) * day;
	col += (vec3(0.62, 0.150, 0.050) * lit + vec3(0.55, 0.26, 0.09) * lit * lit * 0.9) * (0.07 + 0.93 * open);
	col = mix(col, vec3(0.020, 0.010, 0.024), s * 0.62 * day);
	// its fire
	float lick = noise(vec2(a * 26.0 * size + 3.0, off * 9.0 - t * 0.55)) * 0.6 + noise(vec2(a * 70.0 * size, off * 22.0 - t * 1.1)) * 0.4;
	float edge = exp(-max(off, 0.0) / (0.034 + 0.050 * flare + 0.05 * burst) * (1.55 - 1.1 * lick));
	float arcs = 0.0;
	for (int i = 0; i < 4; i++) {                  // loops of it, standing off the edge
		float fi = float(i);
		float b = (fi - 1.4) * 0.36 + 0.05 * sin(t * 0.07 + fi);
		vec2 c = vec2(sin(b), cos(b)) * sun_r;
		float rr = (0.055 + 0.03 * hash(vec2(fi, 2.0)) + 0.045 * min(flare, 1.0)) * sun_r;
		float d = abs(length(o - c) - rr) / (0.010 * sun_r);
		arcs = max(arcs, exp(-d * d * (0.5 + lick)) * step(sun_r, r) * (0.6 + 0.5 * lick));
	}
	col += heat(clamp(edge * 0.92 + arcs * 0.62, 0.0, 1.1)) * clamp(edge + arcs, 0.0, 1.0) * day * (1.0 - s * 0.75);
	// its face: cells that boil, dark spots, and a rim that falls off
	if (r < sun_r) {
		float in_ = 1.0 - r / sun_r;
		vec2 q = o / size;
		vec2 warp = vec2(cloud(q / 170.0 + t * 0.018), cloud(q / 170.0 + 31.0 - t * 0.015)) * 190.0;
		float g = cloud((q + warp) / 92.0) * 0.62 + noise((q + warp * 0.5) / 17.0 + t * 0.12) * 0.38;
		float spot = smoothstep(0.66, 0.76, cloud(q / 260.0 + 17.0));
		float k = 0.50 + (g - 0.46) * 1.45 + 0.20 * smoothstep(0.0, 0.10, in_) - 0.42 * spot + 0.28 * flare + 0.3 * burst;
		k = floor(k * 14.0) / 14.0;
		vec3 face = heat(clamp(k, 0.18, 1.1));
		float rim = 1.0 - smoothstep(0.0, 0.022, in_);
		col = mix(col, face * (0.16 + 0.84 * day) , 1.0);
		col = mix(col, vec3(1.0, 0.82, 0.52), rim * 0.55 * (0.35 + 0.65 * day));
		col *= mix(1.0, 0.10 + 0.9 * rim, dusk);
	}
	vec3 add = vec3(0.0);
	for (int i = 0; i < 24; i++) {
		if (i >= lamps) break;
		vec2 d = p - lamp[i].xy;
		float z = clamp(1.0 - length(vec3(d, lamp[i].z * 0.6 + 60.0)) / (lamp[i].w * 1.2), 0.0, 1.0);
		add += lamp_col[i].rgb * lamp_col[i].a * z * z;
	}
	col += add * (0.05 + 0.10 * dust);
	COLOR = vec4(col * dim, 1.0);
}
