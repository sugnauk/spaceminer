shader_type canvas_item;
render_mode unshaded;
// Draws a picture baked by Voxel.Baked in which some pixels are liquid
// (src/art/liquid.gd). The ground itself is only copied; where the bake
// marked liquid in alpha, the surface is worked out live:
//  * 252: a stream, river or puddle in open ground. The colour channels carry
//    how far north its bank is (1.5 world units a step, 255 = no bank), how
//    far the nearest one is (voxels, times 7), and kind * 16 + brightness.
//  * 234..246 (235, a little more where shadows lie over it): liquid in a baked model (a floor channel). The colour is the
//    model's own; it is only set moving.
#include "res://shaders/liquid.gdshaderinc"
#include "res://shaders/pressed.gdshaderinc"

uniform sampler2D mirror : filter_linear, repeat_disable, hint_default_transparent;   // what stands on the banks (liquid.gd)
uniform vec4 mirror_rect = vec4(0.0, 0.0, 1.0, 1.0);   // the world it covers
uniform float mirror_k = 0.0;
uniform sampler2D deep : filter_nearest, repeat_disable, hint_default_transparent;    // what swims under it (liquid.gd), a texel a voxel
uniform vec4 deep_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float deep_k = 0.0;
uniform vec3 sky : source_color = vec3(0.45, 0.6, 0.75);
uniform vec3 cloud : source_color = vec3(0.8, 0.85, 0.9);
uniform float neon = 0.0;                    // a city's lights down in the water
uniform float melt = 0.0;                    // 1: hot liquid in a baked model is lava with plates on it, not only a glow (a refinery's sea)
uniform bool crust = false;                  // the lava of a city: mostly dark plates (liq_crust)
uniform vec4 bile = vec4(0.0);               // a pool of bile in a baked floor: its middle and half its size (vharr_nest.gd _pool_wave has its outline)
uniform float dance = 0.0;                   // light thrown up the banks: 0 = no water in view, or none that throws any
uniform float bank = 6.0;                    // how much of the bank shows on screen (world units)
// what makes waves (who is wading, stones in a stream): x, y, strength,
// radius; and how fast it moves through the water, as a share of the waves'
// own speed
uniform vec4 splash[28];
uniform vec2 splash_m[28];
uniform int splash_n = 0;

// an outpost's evening (planets/town_day.gd): the colour of the light on the baked
// ground, and the pools of its lamps, one texel a tile
uniform vec3 tone = vec3(1.0);
uniform float pools_k = 0.0;
uniform sampler2D pools : filter_linear, repeat_disable, hint_default_black;
uniform vec2 pools_size = vec2(1.0);         // world units

// low grass laid flat (planets/flora.gd turf): the picture's blue says how high that ground is, 0 = none grows there
uniform float laid_k = 0.0;                  // 0 = nothing lies flat anywhere
uniform float laid_tan = 0.8;

varying vec2 wp;

float laid_h(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// The colour of low grass that lies flat here: blades side by side along the way it was
// pushed, each the colour of what grew there, and a little darker.
vec3 laid_col(sampler2D pic, vec2 uv, vec2 per, vec3 was) {
	vec2 at = (floor(wp / 0.75) + 0.5) * 0.75;
	vec4 q = textureLod(pressed, (at - pressed_box.xy) / pressed_box.zw, 0.0);
	vec2 g = at + vec2(0.0, q.b * laid_tan);
	if (abs(textureLod(pressed, (g - pressed_box.xy) / pressed_box.zw, 0.0).b - q.b) > 8.0) return was;       // the face of a cliff
	vec2 clump = floor(g / 3.0);
	g += 9.0 * (vec2(laid_h(clump), laid_h(clump + 71.0)) - 0.5);          // or the squares show
	q = textureLod(pressed, (g - pressed_box.xy) / pressed_box.zw, 0.0);
	float hard = length(q.rg);
	if (hard <= 0.0 || q.b <= 0.0) return was;
	float own = laid_h(clump + 13.0);
	float age = pressed_t - q.a + 0.6 * own;
	float k = hard * (1.0 - smoothstep(0.0, 1.0, (age - 4.0 * hard) / (1.5 + 9.0 * hard)));
	if (k < 0.04) return was;
	vec2 along = q.rg / hard;
	vec2 across = vec2(-along.y, along.x);
	float row = floor(dot(at, across) / 1.5);
	float off = laid_h(vec2(row, 5.0));
	float len = 7.0 + 7.0 * laid_h(vec2(row, 9.0));
	float u = dot(at, along) / len + off;
	vec2 from = along * ((floor(u) + 0.3 - off) * len) + across * ((row + 0.5) * 1.5);
	vec2 fuv = uv + (from - wp) * per;
	if (fuv != clamp(fuv, vec2(0.0), vec2(1.0))) return was;
	vec4 c = textureLod(pic, fuv, 0.0);
	if (c.a < 0.997 || distance(normalize(c.rgb + 0.02), normalize(was + 0.02)) > 0.2) c.rgb = was;      // a stone, a flower: not a blade
	float shade = mix(1.12, 0.66, fract(u));                                 // light on its bend, dark towards the tip
	return mix(was, c.rgb * shade, smoothstep(0.05, 0.55, k) * 0.9);
}

void vertex() {
	wp = VERTEX;
}

// how far inside the pool of bile a point is, in world units
float bile_in(vec2 p) {
	vec2 q = (p - bile.xy) / bile.zw;
	float a = atan(q.y, q.x);
	return (0.95 * (1.0 + 0.07 * sin(a * 3.0 + 0.6) + 0.05 * sin(a * 5.0 + 2.0)) - length(q)) * bile.w;
}

void fragment() {
	vec4 px = texture(TEXTURE, UV);
	bool glows = false;                          // lava and hot spills light themselves
	float a = px.a * 255.0;
	vec2 per = vec2(dFdx(UV.x) / dFdx(wp.x), dFdy(UV.y) / dFdy(wp.y));     // UV per world unit
	if (a > 251.4 && a < 252.6) {
		vec3 d = floor(px.rgb / px.a * 255.0 + 0.5);
		float axis = d.r > 254.0 ? 1e4 : d.r * 1.5;
		float shore = d.g / 7.0;
		int kind = clamp(int(d.b) / 16, 0, LIQ_N - 1);
		float lum = (mod(d.b, 16.0) - 1.0) / 13.0;
		lum = lum * lum * 2.0;
		vec2 w = floor(wp / 0.75);
		glows = kind == 5;
		vec4 wv = liq_wave(kind, w, TIME);
		float ring = 0.0;
		vec2 at = (w + 0.5) * 0.75;
		for (int i = 0; i < splash_n; i++) {
			vec2 o = (at - splash[i].xy) * vec2(1.0, 1.25);
			float r = length(o);
			float far = r - splash[i].w;
			if (far > 60.0) continue;
			// Doppler: this wave left when its maker was back along its path,
			// so waves crowd together ahead of it and stretch out behind
			vec2 m = splash_m[i];
			float om = dot(o, m);
			float q = 1.0 - dot(m, m);
			float gone = (om + sqrt(om * om + q * r * r)) / q;
			float s = sin(gone * 0.62 - TIME * 9.0) * exp(-far * 0.055) * smoothstep(0.0, 4.0, far) * splash[i].z * (1.0 + 0.3 * om / max(r, 1.0));
			wv.xy += o / max(r, 1.0) * s * 0.35;
			ring = max(ring, s);
		}
		// what it mirrors: the foot of the bank from this same picture, what
		// stands on the bank from the mirror layer, clouds above that
		vec2 off = wv.xy * vec2(26.0, 34.0);
		float up = axis + off.y;                       // how far up the bank this pixel looks
		vec4 refl = vec4(0.0);
		if (axis < 1e3 && up > 0.0) {
			vec2 q = vec2(wp.x + off.x, wp.y - axis - up);
			if (up < bank) {
				vec4 g = texture(TEXTURE, UV + (q - wp) * per);
				if (g.a > 0.995) refl = vec4(g.rgb * 0.8, 1.0);
			}
			if (mirror_k > 0.0) {
				vec2 muv = (q - mirror_rect.xy) / mirror_rect.zw;
				vec4 m = texture(mirror, muv) * mirror_k;
				if (muv.y > 0.0) refl = vec4(refl.rgb * refl.a * (1.0 - m.a) + m.rgb, max(refl.a, m.a));
				refl.rgb /= max(refl.a, 0.01);
			}
		}
		refl.a *= 1.0 - smoothstep(35.0, 95.0, axis);      // far from its bank the water has the sky to itself
		float cl = liq_noise(vec2(w.x * 0.012 - TIME * 0.03, w.y * 0.03) + off * 0.05);
		vec3 over = mix(sky, cloud, smoothstep(0.45, 0.75, cl));
		if (neon > 0.0 && (kind != 5 || crust)) {
			// lit signs and windows, drawn out down the water in broken streaks
			float x = floor((wp.x + off.x * 1.4) / 3.0);
			vec3 on = smoothstep(vec3(0.60), vec3(0.82), vec3(liq_noise(vec2(x * 0.17, 3.0)), liq_noise(vec2(x * 0.17, 13.0)), liq_noise(vec2(x * 0.21, 23.0))));
			vec3 sign_col = vec3(1.0, 0.25, 0.75) * on.x + vec3(0.25, 0.95, 1.0) * on.y + vec3(1.0, 0.6, 0.2) * on.z;
			float long = kind == 9 ? 1.0 : 1.0 - smoothstep(20.0, 60.0 + 180.0 * liq_noise(vec2(x * 0.17, 9.0)), axis);
			float broken = smoothstep(0.25, 0.70, liq_noise(vec2(x * 0.6, w.y * 0.22 - TIME * 0.8)));
			over += sign_col * neon * long * broken * (kind == 9 ? 1.5 : 1.2);
		}
		vec4 sunk = vec4(0.0);
		if (deep_k > 0.0) {
			// bent by the ripples; its shadow lies on the bed beyond it
			vec2 q = at + wv.xy * 9.0 - deep_rect.xy;
			sunk = texture(deep, q / deep_rect.zw);
			sunk.rgb /= max(sunk.a, 0.01);
			lum *= 1.0 - 0.6 * texture(deep, (q - vec2(4.0, 7.0)) / deep_rect.zw).a * (1.0 - sunk.a);
		}
		vec3 col;
		if (crust && kind == 5) col = liq_crust(w, shore, over, TIME);
		else col = liq_color(kind, w, w + wv.xy * 16.0, wv, shore, lum, refl, over, sunk, TIME);
		col = mix(col, LIQ_FOAM[kind] * clamp(lum, 0.35, 1.0), step(0.38, ring) * 0.55);
		COLOR = vec4(col, 1.0);
	} else if (bile.z > 0.0 && bile_in(wp) > 0.0) {
		vec2 w = floor(wp / 0.75);
		vec4 wv = liq_wave(LIQ_BILE, w, TIME);
		float lum = clamp(dot(px.rgb / max(px.a, 0.01), vec3(0.3, 0.55, 0.15)) * 1.8, 0.3, 1.1);
		COLOR = vec4(liq_color(LIQ_BILE, w, w + wv.xy * 16.0, wv, bile_in(floor(wp / 1.5) * 1.5) / 0.75, lum, vec4(0.0), vec3(0.0), vec4(0.0), TIME), 1.0);
	} else if ((a > 233.5 && a < 246.0) || (melt > 0.0 && a >= 246.0 && distance(px.rgb, vec3(0.984, 0.434, 0.122)) < 0.05)) {
		// (where two pieces of a sea of melt overlap, their marks add up to solid)
		vec3 base = px.rgb / px.a;
		vec2 w = floor(wp / 0.75);
		bool hot = base.r > base.b * 1.6 && base.r > base.g * 1.4;
		glows = hot;
		vec4 wv = liq_wave(hot ? 5 : 8, w, TIME);
		float hi = floor(wv.z * 6.0) / 6.0;
		vec3 col = base * (hot ? 0.45 + 1.5 * hi * hi * 1.6 : 0.6 + 0.8 * hi);
		float crest = step(0.66, wv.z) * step(0.5, wv.w);
		col += (hot ? vec3(1.0, 0.45, 0.1) : base * 1.6 + vec3(0.04, 0.09, 0.1)) * crest * 0.5;
		if (melt > 0.0) {
			float lit = clamp(dot(base, vec3(0.5)), 0.55, 1.1);
			col = liq_color(5, w, w, wv, 30.0, 1.0, vec4(0.0), vec3(0.0), vec4(0.0), TIME) * lit;
		}
		COLOR = vec4(col, 1.0);
	} else {
		COLOR = px;
		if (laid_k > 0.0 && a > 254.5) COLOR.rgb = laid_col(TEXTURE, UV, per, px.rgb);
		if (dance > 0.0 && a > 254.5) {
			// a bank with water at its foot: the ripples throw light up it
			float web = 0.0;
			for (int i = 1; i <= 2; i++) {
				vec4 q = texture(TEXTURE, UV + vec2(0.0, float(i) * 7.0) * per);
				float qa = q.a * 255.0;
				if (qa > 251.4 && qa < 252.6) { web = 1.0 - float(i - 1) * 0.5; break; }
			}
			if (web > 0.0) COLOR.rgb += px.rgb * liq_caustic(floor(wp / 0.75) * 1.3, TIME) * web * dance;
		}
	}
	if (tone != vec3(1.0) && !glows) COLOR.rgb *= tone + (pools_k > 0.0 ? texture(pools, wp / pools_size).rgb * pools_k : vec3(0.0));
}
