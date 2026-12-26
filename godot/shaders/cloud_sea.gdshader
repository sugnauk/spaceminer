shader_type canvas_item;
// The sea of cloud the Nebula leviathan swims in (galaxy/deep/sea.gd): a live
// surface under the ships, seen at the game's own angle. Its shape is one tile
// of heaps (cloud_puff.webp, from nebula_places.py) at two sizes that drift
// past each other, plus the banks that wall it in, what pushes it up from
// below, a whirl, and hollows. Lamps under it glow through; lamps over it light
// its heaps. mode 0: the deep, seen through the gaps; 1: the surface; 2: the
// spray where something stands out of it, drawn over that.
uniform sampler2D puff : filter_linear, repeat_enable;
uniform sampler2D bank : filter_linear, repeat_disable;
uniform vec4 bank_rect;                     // where that map lies: x, y, width, height
uniform int mode = 1;
uniform float sea = -80.0;                  // its middle height; the ships fly at 0
uniform float view_tan = 0.78;
uniform float t = 0.0;
uniform float dim = 1.0;
uniform float wild = 0.0;                   // 0 calm .. 1 storm
uniform vec4 lamp[24];                      // x, y, height, reach
uniform vec4 lamp_col[24];
uniform int lamps = 0;
uniform vec4 swell[12];                     // x, y, radius, height (under 0: a hollow)
uniform int swells = 0;
uniform vec4 whirl = vec4(0.0);             // x, y, radius, 0..1
uniform vec4 foam[56];                      // x, y, radius, 0..1
uniform int foams = 0;
uniform float turned = 0.0;                 // how far round all of it has gone (galaxy/deep/eye.gd)
varying vec2 at;

uniform vec3 deep = vec3(0.030, 0.045, 0.125);
uniform vec3 low = vec3(0.040, 0.052, 0.145);
uniform vec3 mid = vec3(0.112, 0.112, 0.275);
uniform vec3 crown = vec3(0.395, 0.330, 0.560);
uniform vec3 moon = vec3(0.42, 0.36, 0.55);

void vertex() { at = VERTEX; }

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }

vec2 turn(vec2 p) {
	if (whirl.w <= 0.0 && turned == 0.0) return p;
	vec2 d = p - whirl.xy;
	float r = length(d) / max(whirl.z, 1.0);
	float a = whirl.w * 3.2 * exp(-r * r * 1.6) + turned;
	float c = cos(a), s = sin(a);
	return whirl.xy + vec2(d.x * c - d.y * s, d.x * s + d.y * c);
}

// How heaped the cloud is at p, 0 to 1.
float heaps(vec2 p) {
	vec2 q = turn(p);
	vec2 go = vec2(1.0, 0.36) * t * (1.0 + wild * 1.2);
	float a = textureLod(puff, q / 2100.0 + go * 0.0024, 0.0).r;
	float b = textureLod(puff, q.yx / 760.0 + vec2(a * 0.12) - go.yx * 0.0052, 0.0).r;
	return a * 0.64 + b * 0.36;
}

float banked(vec2 p) {
	return textureLod(bank, (p - bank_rect.xy) / bank_rect.zw, 0.0).r * 255.0;
}

float pushed(vec2 p) {
	float h = 0.0;
	for (int i = 0; i < 12; i++) {
		if (i >= swells) break;
		float d = length(p - swell[i].xy) / swell[i].z;
		h += swell[i].w * exp(-d * d * 2.2);
	}
	if (whirl.w > 0.0) {
		float d = length(p - whirl.xy) / whirl.z;
		h -= whirl.w * 150.0 * exp(-d * d * 5.0);
		h += whirl.w * 26.0 * exp(-(d - 0.95) * (d - 0.95) * 14.0);
	}
	return h;
}

float height(vec2 p, float n, float b) {
	return sea + (n - 0.5) * (84.0 + 40.0 * wild) + b * (0.62 + 0.75 * n) + pushed(p);
}

vec3 lights(vec3 w, vec3 n, float up, float thick, out float glow) {
	vec3 sum = vec3(0.0);
	glow = 0.0;
	for (int i = 0; i < 24; i++) {
		if (i >= lamps) break;
		vec3 d = lamp[i].xyz - w;
		float r = length(d * vec3(1.0, 1.0, d.z < 0.0 ? 1.5 : 1.0));
		float k = clamp(1.0 - r / lamp[i].w, 0.0, 1.0);
		if (k <= 0.0) continue;
		// from above it falls on the heaps; from below it soaks up through them
		float over = smoothstep(-20.0, 30.0, d.z);
		float f = mix((1.05 - 0.55 * thick) * 0.85, max(0.0, dot(n, d / max(r, 1.0))) * 0.9 + 0.12, over);
		sum += lamp_col[i].rgb * lamp_col[i].a * k * k * f;
		glow += k * k * (1.0 - over);
	}
	return sum;
}

vec3 paint(vec2 p, float h, float n, float b, vec3 nrm, float thick, vec3 base_low) {
	float up = clamp((h - sea) / 90.0 * 0.5 + 0.5, 0.0, 1.0);
	vec3 from = normalize(vec3(-0.55, -0.62, 0.56));
	float l = dot(nrm, from);
	float lit = clamp(l * 0.62 + 0.40, 0.0, 1.0);
	float heap = smoothstep(0.18, 0.86, n) * 0.72 + clamp(b / 260.0, 0.0, 1.0) * 0.30;
	vec3 col = mix(base_low, mid, smoothstep(0.05, 0.55, heap));
	col = mix(col, crown, smoothstep(0.42, 1.05, heap) * lit);
	col *= 0.42 + 0.78 * lit;
	col += moon * pow(max(l, 0.0), 5.0) * smoothstep(0.35, 0.8, n) * 0.34;    // moonlight on the crowns
	float glow;
	vec3 add = lights(vec3(p, h), nrm, up, thick, glow);
	col = col * dim * (1.0 - 0.6 * min(glow * 1.4, 1.0)) + (0.24 + 0.45 * col + 0.30 * heap * (0.35 + 0.65 * lit)) * add * 1.75;
	return col;
}

void fragment() {
	vec2 s = floor(at / 2.0) * 2.0 + 1.0;                     // the size of the game's own cells
	vec4 sum = vec4(0.0);
	float eps = 17.0;
	if (mode == 0) {
		// far down: a second, slower sea, and dark between
		float h = -400.0;
		vec2 p = s + vec2(0.0, h * view_tan);
		float n = heaps(p * 0.8 + vec2(900.0, -400.0));
		float nx = heaps((p + vec2(eps, 0.0)) * 0.8 + vec2(900.0, -400.0)) - n;
		float ny = heaps((p + vec2(0.0, eps)) * 0.8 + vec2(900.0, -400.0)) - n;
		vec3 nrm = normalize(vec3(-nx * 9.0, -ny * 9.0, 1.0));
		vec3 col = mix(deep, vec3(0.085, 0.085, 0.23), smoothstep(0.25, 0.85, n) * (0.6 + 0.4 * dot(nrm, vec3(-0.5, -0.6, 0.6))));
		float glow;
		col = col * dim + lights(vec3(p, -260.0), nrm, 0.0, 0.2, glow) * vec3(0.24, 0.24, 0.30);
		sum = vec4(col, 1.0);
	} else if (mode == 1) {
		// down the line of sight until it meets the cloud
		float b0 = banked(s) + banked(s + vec2(0.0, 150.0 * view_tan));
		float hi = b0 > 1.0 ? 200.0 : sea + 62.0 + wild * 20.0;
		int steps = b0 > 1.0 ? 11 : 5;
		float lo = sea - 60.0;
		float dh = (hi - lo) / float(steps);
		float h = hi, was = hi, gap0 = 0.0, n = 0.0, b = 0.0;
		vec2 p = s;
		for (int i = 0; i < 12; i++) {
			if (i > steps) break;
			p = s + vec2(0.0, h * view_tan);
			n = heaps(p);
			b = banked(p);
			float gap = h - height(p, n, b);
			if (gap <= 0.0) {
				float k = i == 0 ? 0.0 : gap0 / max(gap0 - gap, 0.001);
				h = mix(was, h, k);
				p = s + vec2(0.0, h * view_tan);
				n = heaps(p);
				b = banked(p);
				break;
			}
			gap0 = gap;
			was = h;
			h -= dh;
		}
		float nx = heaps(p + vec2(eps, 0.0));
		float ny = heaps(p + vec2(0.0, eps));
		float h0 = height(p, n, b);
		float hx = height(p + vec2(eps, 0.0), nx, banked(p + vec2(eps, 0.0)));
		float hy = height(p + vec2(0.0, eps), ny, banked(p + vec2(0.0, eps)));
		vec3 nrm = normalize(vec3((h0 - hx) * 1.5, (h0 - hy) * 1.5, eps));
		float push = pushed(p);
		float thick = smoothstep(0.20, 0.52, n + b * 0.01 + push * 0.004);
		vec3 col = paint(p, h0, n, b, nrm, thick, low);
		sum = vec4(col, max(thick * 0.96, smoothstep(6.0, 40.0, b)));
	} else {
		// spray: heaps of it round whatever stands in the cloud
		vec2 p = s + vec2(0.0, (sea + 12.0) * view_tan);
		float n = textureLod(puff, p / 520.0 + vec2(t * 0.013, -t * 0.02), 0.0).r;
		float m = textureLod(puff, p.yx / 230.0 - vec2(t * 0.03, t * 0.017), 0.0).r;
		float q = n * 0.55 + m * 0.45;
		float a = 0.0, wall = 0.0;                             // (a strength over 1: a wall of it, pale)
		for (int i = 0; i < 56; i++) {
			if (i >= foams) break;
			vec2 d = (p - foam[i].xy) / foam[i].z;
			d.y *= 1.25;
			float on = smoothstep(0.0, 0.42, 1.0 - length(d) + (q - 0.62) * 1.25);
			a = max(a, min(foam[i].w, 1.0) * on);
			wall = max(wall, (foam[i].w - 1.0) * on);
		}
		if (a < 0.02) discard;
		float qx = textureLod(puff, (p + vec2(eps, 0.0)) / 520.0 + vec2(t * 0.013, -t * 0.02), 0.0).r * 0.55 + textureLod(puff, (p.yx + vec2(0.0, eps)) / 230.0 - vec2(t * 0.03, t * 0.017), 0.0).r * 0.45;
		float qy = textureLod(puff, (p + vec2(0.0, eps)) / 520.0 + vec2(t * 0.013, -t * 0.02), 0.0).r * 0.55 + textureLod(puff, (p.yx + vec2(eps, 0.0)) / 230.0 - vec2(t * 0.03, t * 0.017), 0.0).r * 0.45;
		vec3 nrm = normalize(vec3((q - qx) * 90.0, (q - qy) * 90.0, eps));
		vec3 col = paint(p, sea + 24.0, 0.30 + q * 0.62, 0.0, nrm, 0.6, low);
		col += max(wall, 0.0) * vec3(0.30, 0.36, 0.58) * (0.25 + 1.1 * smoothstep(0.35, 0.85, q)) * (0.6 + 0.6 * nrm.z);
		sum = vec4(col, a * 0.92);
	}
	COLOR = vec4(sum.rgb / (1.0 + max(vec3(0.0), sum.rgb - 0.72) * 0.7), sum.a);
}
