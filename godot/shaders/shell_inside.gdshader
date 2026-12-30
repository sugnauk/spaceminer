shader_type canvas_item;
// Inside the Black hole nautilus (galaxy/deep/whorl.gd, which has the same walls
// for the ship): a hall of mother-of-pearl winding in to its heart. Walls stand up
// out of the floor, thin enough for the hole's fire outside to glow through; the
// vessel that fed its rooms runs along the floor, and light runs along that from
// the heart at every beat. Drawn in cells of the game's size. Units are the
// world's, y down.
uniform sampler2D puff : filter_linear, repeat_enable;
uniform float t = 0.0;
uniform float dim = 1.0;
uniform float beat = 0.0;                   // 1 at a beat of its heart, then dying down
uniform vec2 fall = vec2(0.0);              // which way it tumbles
uniform float ring[3];                      // light on its way out: radii in the room ...
uniform float band[3];                      // ... and turns round the hall, 0: none
uniform vec4 lamp[24];
uniform vec4 lamp_col[24];
uniform int lamps = 0;
varying vec2 at;

const float TAU_ = 6.2831853;
const float R = 1900.0;
const float CAP = 0.20;
const float START = 0.27;
const float SEPTA[5] = {0.38, 0.52, 0.66, 0.80, 0.93};
const float GAPS[5] = {0.70, 0.30, 0.70, 0.30, 0.52};
const float GAP = 112.0;
const float THICK = 24.0;
const float TALL = 78.0;                    // how far up the screen a wall stands

float puffs(vec2 p) { return clamp((textureLod(puff, p, 0.0).r - 0.28) * 2.1, 0.0, 1.0); }
float round_(vec2 p) { return fract(atan(p.y, p.x) / TAU_ + 1.0); }
float wall(float a) { return R * exp2(-a); }

// How deep in a wall a place is; which: 0 the shell itself, 1 a wall across the hall.
float rock(vec2 p, out float which) {
	float r = max(length(p), 1.0), a = round_(p), s = log2(R / r) - a, o = wall(a);
	float k = THICK - abs(r - o * 0.5);
	which = 0.0;
	if (s < 1.0) {
		k = max(k, max(r - o, min((CAP - a) * TAU_ * r, r - o * 0.5)));
		float x = clamp((1.0 - r / o) * 2.0, 0.0, 1.0);
		for (int i = 0; i < 5; i++) {
			float gap = abs(r - o * (1.0 - 0.5 * GAPS[i])) - GAP;
			float q = min(THICK - abs(a - SEPTA[i] - 0.018 * sin(x * 3.14159)) * TAU_ * r, gap);
			if (q > k) { k = q; which = 1.0; }
		}
	}
	return k;
}

float mid_of(float a) {
	float was = 0.5, from = START;
	for (int i = 0; i < 5; i++) {
		if (a < SEPTA[i]) return mix(was, GAPS[i], smoothstep(0.0, 1.0, (a - from) / (SEPTA[i] - from)));
		was = GAPS[i];
		from = SEPTA[i];
	}
	return mix(was, 0.5, clamp((a - from) / 0.07, 0.0, 1.0));
}

// Mother-of-pearl: pale, with colours that slide over one another.
vec3 pearl(float k) { return vec3(0.60, 0.58, 0.68) + vec3(0.30, 0.20, 0.22) * cos(TAU_ * (k + vec3(0.02, 0.36, 0.64))); }

vec3 fire(float k) { return mix(vec3(0.62, 0.10, 0.04), vec3(1.0, 0.62, 0.26), clamp(k, 0.0, 1.0)) * k; }

void vertex() { at = VERTEX; }

void fragment() {
	vec2 p = floor(at / 3.0) * 3.0;
	float kind, k = rock(p + vec2(0.0, TALL), kind);
	bool top_ = k > 0.0;
	float face = 0.0;                              // how far down a wall's front, 0 its foot .. 1 its top
	vec2 q = p + vec2(0.0, TALL);
	if (!top_) {
		for (int i = 5; i >= 0; i--) {
			float h = float(i) / 6.0, w;
			vec2 e = p + vec2(0.0, TALL * h);
			if (rock(e, w) > 0.0) { face = 1.0 - h; q = e; kind = w; break; }
		}
	}
	float r = length(p), a = round_(p), s = log2(R / max(r, 1.0)) - a, o = wall(a);
	float n1 = puffs(p / 620.0), n2 = puffs(p.yx / 210.0 + n1 * 0.2);
	float roomy = s >= 1.0 ? 1.0 : smoothstep(0.88, 1.0, a);      // 1 in the room its heart hangs in
	vec3 col;
	float glow;                                    // how much of the lamps' light it takes
	// the fire outside, seen through the shell where it is thinnest
	float qa = round_(q);
	float panes = smoothstep(0.35, 0.95, 0.5 + 0.5 * cos(qa * TAU_ * 26.0 + 2.0 * n1));
	float flick = 0.72 + 0.28 * sin(t * 2.7 + qa * 19.0) * sin(t * 1.3 + qa * 7.0);
	if (top_) {
		float deep = clamp(k / 260.0, 0.0, 1.0);
		float grain = puffs(q / 300.0) * 0.6 + puffs(q.yx / 95.0) * 0.4;
		col = pearl(0.12 * log2(length(q)) * 9.0 + grain * 0.35) * (0.26 + 0.20 * grain);
		col += vec3(0.55, 0.52, 0.62) * exp(-k / 7.0) * 0.55;             // its lip catches the light
		if (length(q) > wall(qa) || (qa < CAP && length(q) > wall(qa) * 0.5 + THICK)) {
			col = mix(col, vec3(0.012, 0.009, 0.022), smoothstep(0.10, 0.9, deep));
			col += fire(0.75 * flick) * smoothstep(0.55, 1.0, grain + 0.25 * panes) * (1.0 - deep) * 0.8;
		}
		glow = 0.30;
	} else if (face > 0.0) {
		float grain = puffs(vec2(q.x, face * 60.0) / 130.0);
		float ribs = 0.5 + 0.5 * sin(q.x * 0.085 + 3.0 * n1);
		col = pearl(face * 0.7 + 0.25 * grain + qa * 6.0) * (0.18 + 0.36 * face + 0.10 * ribs);
		if (kind > 0.5) col += vec3(0.20, 0.34, 0.46) * (0.25 + 0.6 * beat) * (0.4 + 0.6 * grain);      // thin as a leaf: its light shines through
		else if (length(q) > wall(qa) - 30.0) col += fire(flick) * panes * (0.30 + 0.7 * face);
		glow = 0.75;
	} else {
		float w;
		float open_ = -rock(p, w);
		// growth lines, each a little on from the last
		float line = fract(a * 150.0 + 1.6 * sin(clamp((1.0 - r / o) * 2.0, 0.0, 2.0) * 3.14159) + 0.25 * n1);
		float step_ = smoothstep(0.0, 0.16, line) * smoothstep(1.0, 0.80, line);
		if (roomy > 0.0) {                         // the room: they run round the heart
			float ln = fract(r / 46.0 + 0.8 * n1 + a * 2.0);
			step_ = mix(step_, smoothstep(0.0, 0.2, ln) * smoothstep(1.0, 0.75, ln), roomy);
		}
		col = pearl(0.45 * log2(max(r, 60.0)) + n1 * 0.55 + a * 3.0) * (0.15 + 0.13 * n2 + 0.08 * step_);
		col *= 0.40 + 0.60 * smoothstep(0.0, 130.0, open_);
		// shafts of the fire through the panes, over the floor
		if (s < 1.0) {
			float shaft = smoothstep(0.25, 0.95, 0.5 + 0.5 * cos(a * TAU_ * 26.0 + 2.0 * n1 + (o - r) * 0.004));
			col += fire(0.85 * flick) * shaft * exp(-(o - r) / 210.0) * (0.25 + 0.5 * n2) * (1.0 - roomy);
		}
		// the vessel
		float off = 1.0e4, run = 0.0;
		if (s < 1.0) {
			if (a > CAP) { off = abs(r - o * (1.0 - 0.5 * mid_of(a))); run = a * 7.0; }
		} else {
			float arm = (a + 0.30 * log2(max(r, 60.0) / 712.0)) * 5.0;
			off = abs(fract(arm + 0.5) - 0.5) / 5.0 * TAU_ * r;
			run = 7.0 - r / 700.0;
		}
		off += 16.0 * (n2 - 0.5);
		float pulse = pow(0.5 + 0.5 * cos((run + t * 0.9) * TAU_), 6.0);
		float body = smoothstep(26.0, 17.0, off);
		col = mix(col, vec3(0.05, 0.16, 0.26) + vec3(0.10, 0.44, 0.62) * smoothstep(20.0, 2.0, off) * (0.35 + 1.5 * pulse), body);
		col += vec3(0.06, 0.26, 0.38) * exp(-off / 46.0) * (0.25 + 0.9 * pulse);
		glow = 0.9;
		col *= mix(1.0, 0.75 + 0.5 * smoothstep(900.0, 200.0, r), roomy);
	}
	vec2 g = top_ || face > 0.0 ? q : p;
	float gr = length(g), ga = round_(g), gs = log2(R / max(gr, 1.0)) - ga;
	col += (gs >= 1.0 ? 1.0 : smoothstep(0.88, 1.0, ga)) * vec3(0.10, 0.42, 0.60) * exp(-gr / 300.0) * (0.55 + 0.9 * beat) * glow;
	// light on its way out from the heart
	for (int i = 0; i < 3; i++) {
		float d = 1.0e4;
		if (gs >= 1.0 && ring[i] > 0.0) d = (gr - ring[i] + 20.0 * (n2 - 0.5)) / 26.0;
		if (gs < 1.0 && band[i] > 0.0) d = ((band[i] - ga) * TAU_ * gr + 20.0 * (n2 - 0.5)) / 26.0;
		float front = exp(-d * d * 1.4) + (d < 0.0 ? exp(d * 0.28) * 0.45 * (0.3 + n2) : 0.0);
		col += vec3(0.30, 0.86, 1.0) * front * (top_ ? 0.35 : 1.0);
		col += vec3(0.7, 0.9, 1.0) * exp(-d * d * 6.0) * (top_ ? 0.2 : 0.8);
	}
	vec3 add = vec3(0.0);
	for (int i = 0; i < 24; i++) {
		if (i >= lamps) break;
		vec2 d = g - lamp[i].xy;
		float z = clamp(1.0 - length(vec3(d, lamp[i].z * 0.6 + 40.0)) / (lamp[i].w * 1.2), 0.0, 1.0);
		add += lamp_col[i].rgb * lamp_col[i].a * z * z;
	}
	col += add * (0.05 + 0.50 * (col + 0.10)) * glow;
	COLOR = vec4(col * dim, 1.0);
}
