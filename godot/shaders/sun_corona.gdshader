shader_type canvas_item;
// The star the Sun moth lives at (galaxy/deep/corona.gd): its face filling the
// top of the view, the fire that stands off its edge, the light that streams
// from it through the gas it blows off (one tile of heaps, cloud_puff.webp), and the dark behind whatever is in its way. Drawn
// in cells of the game's size, under everything else. World units, y down.
uniform sampler2D puff : filter_linear, repeat_enable;
uniform float sy = 0.79;                     // how much the camera squashes the ground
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
float puffs(vec2 p) { return clamp((textureLod(puff, p, 0.0).r - 0.28) * 2.1, 0.0, 1.0); }
// Heaps of gas (cloud_puff.webp): how high, and how much the slope faces the star.
vec2 heap(vec2 p) { vec3 q = textureLod(puff, p, 0.0).rgb; return vec2(clamp((q.r - 0.28) * 2.1, 0.0, 1.0), (0.5 - q.b) * 2.0); }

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
	// the star is a ball: round on the screen however low the camera sits, its near edge where it is
	vec2 fo = vec2(o.x, (o.y - sun_r) * sy + sun_r);
	float fr = length(fo);
	float a = atan(fo.x, fo.y);                   // 0 straight down from its middle
	float off = (fr - sun_r) / sun_r;             // how far past its edge, in its own size
	float size = sun_r / 1400.0;
	float burst = max(0.0, flare - 1.0);
	float day = 1.0 - 0.94 * dusk;
	float s = shade(o, r);
	float open = (1.0 - s) * day;
	float far_ = max(fr - sun_r, 0.0);
	float glow = exp(-far_ / 840.0);
	// far sky
	float n1 = puffs(p / 2900.0 + vec2(0.31, 0.0)), n2 = puffs(p.yx / 1300.0 + n1 * 0.15);
	float cloud = smoothstep(0.30, 0.95, n1 * 0.6 + n2 * 0.5);
	vec3 col = mix(vec3(0.020, 0.010, 0.022), mix(vec3(0.130, 0.030, 0.060), vec3(0.085, 0.030, 0.110), smoothstep(0.3, 0.8, puffs(p / 4100.0 + 0.6))), cloud);
	vec2 cell = floor(p / 27.0);
	float h = hash(cell + 11.0);
	vec2 star = vec2(hash(cell + 3.0), hash(cell + 5.0)) * 20.0 + 3.0 - fract(p / 27.0) * 27.0;
	col += step(0.955, h) * step(max(abs(star.x), abs(star.y)), h > 0.992 ? 3.0 : 1.6) * vec3(0.8, 0.6, 0.5) * (0.15 + 0.55 * dusk) * hash(cell + 8.0) * (1.0 - 0.6 * cloud);
	// banks of gas the star blows off, coming down past you, lit on the side it is on
	float ray = noise(vec2(a * 34.0, t * 0.10)) * 0.6 + noise(vec2(a * 95.0 + 7.0, t * 0.17)) * 0.4;
	vec2 g = vec2(a * 0.80, log(1.0 + far_ / 700.0));
	vec2 big = heap(vec2(g.x * 1.15, g.y * 0.75 - t * 0.010 * (1.0 + flare)) + 0.2);
	vec2 small = heap(vec2(g.x * 3.1, g.y * 2.1 - t * 0.024 * (1.0 + flare)) + big.x * 0.10);
	float rise = big.x * 0.62 + small.x * 0.46;
	float there = smoothstep(0.42, 0.86, rise + 0.10 * glow) * smoothstep(-20.0, 130.0, far_);
	float faces = clamp(0.42 + 1.05 * (big.y * 0.45 + small.y * 0.70), 0.0, 1.6);
	vec3 body = mix(vec3(0.060, 0.018, 0.040), vec3(0.120, 0.034, 0.055), rise);
	body += mix(vec3(0.56, 0.100, 0.060), vec3(1.0, 0.44, 0.13), glow * glow) * faces * (0.05 + 1.05 * glow * (0.55 + 0.75 * ray)) * (0.30 + 0.9 * rise) * (0.10 + 0.90 * open) * (1.0 + 0.5 * flare + 0.8 * burst);
	col = mix(col, body, there * 0.90);
	// and the light itself, in rays that crawl
	float lit = glow * (0.10 + 0.52 * ray * ray) * (1.0 + 0.45 * flare + 0.9 * burst);
	lit = floor(lit * 26.0) / 26.0;                // in steps, as all the game's light is
	col += (vec3(0.62, 0.150, 0.050) * lit + vec3(0.55, 0.26, 0.09) * lit * lit * 1.4) * (0.05 + 0.95 * open);
	col = mix(col, vec3(0.020, 0.010, 0.024), s * 0.70 * day);
	// its fire
	float lick = noise(vec2(a * 26.0 * size + 3.0, off * 9.0 - t * 0.55)) * 0.6 + noise(vec2(a * 70.0 * size, off * 22.0 - t * 1.1)) * 0.4;
	float edge = exp(-max(off, 0.0) / (0.034 + 0.050 * flare + 0.05 * burst) * (1.55 - 1.1 * lick));
	float arcs = 0.0;
	for (int i = 0; i < 6; i++) {                  // loops of it that swell up off the edge, tear open and fall back
		float fi = float(i);
		float life = fract(t * 0.045 + fi * 0.381), turn = floor(t * 0.045 + fi * 0.381);
		float b = (fi - 2.5) * 0.27 + 0.16 * (hash(vec2(fi, turn)) - 0.5);
		vec2 c = vec2(sin(b), cos(b)) * sun_r;
		float grown = (0.050 + 0.055 * hash(vec2(turn, fi + 2.0))) * sun_r;
		float rr = grown * (0.25 + smoothstep(0.0, 0.65, life)) * (1.0 + 0.45 * min(flare, 1.2));
		vec2 e = fo - c;
		float up = clamp((fr - sun_r) / max(rr, 1.0), 0.0, 1.0);
		float thick = (0.006 + 0.007 * lick) * sun_r * (1.3 - 0.6 * up);
		float d = abs(length(e) - rr) / thick;
		float open_ = smoothstep(0.62, 0.98, life);                    // torn from the top down
		float on = smoothstep(0.0, 0.10, life) * (1.0 - smoothstep(0.90, 1.0, life)) * step(up, 1.02 - open_ * 0.85);
		arcs = max(arcs, (exp(-d * d * 0.7) + 0.32 * exp(-d * 0.55) * lick) * step(sun_r, fr) * (0.55 + 0.6 * lick) * on);
	}
	float fire = clamp(edge * 0.92 + arcs * 0.72, 0.0, 1.1);
	col = mix(col, heat(fire), clamp(edge + arcs * 1.2, 0.0, 1.0) * day * (1.0 - s * 0.75));
	// its face: heaps that boil, lit through the cracks, dark spots, and a rim that falls off
	if (fr < sun_r) {
		float in_ = 1.0 - fr / sun_r;
		vec2 q = fo / size;
		vec2 f1 = heap(q / 760.0 + vec2(t * 0.0035, 0.0)), f2 = heap(q.yx / 270.0 + f1.x * 0.14 - vec2(0.0, t * 0.007));
		float g_ = f1.x * 0.50 + f2.x * 0.55;
		float spot = smoothstep(0.60, 0.80, puffs(q / 1700.0 + 0.77));
		float k = 0.46 + (g_ - 0.46) * 1.05 + 0.20 * f2.y + 0.16 * smoothstep(0.0, 0.10, in_) - 0.44 * spot + 0.28 * flare + 0.3 * burst;
		k = floor(k * 16.0) / 16.0;
		vec3 face = heat(clamp(k, 0.14, 1.1));
		float rim = 1.0 - smoothstep(0.0, 0.022, in_);
		col = face * (0.16 + 0.84 * day);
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
	col += add * (0.04 + 0.26 * there * rise);
	COLOR = vec4(col * dim, 1.0);
}
