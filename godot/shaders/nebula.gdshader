shader_type canvas_item;
render_mode unshaded;
// The clouds of deep space, drawn small (background.gd: a third of the view's
// size, a few times a second) and stretched over the sky by sky.gdshader.
// What each system's look like is a row of src/galaxy/skies.gd.
// Colours are written at twice their strength, so the dark ones keep their
// steps in eight bits.

uniform vec4 base : source_color = vec4(0.03, 0.04, 0.08, 1.0);
uniform vec4 c0 : source_color = vec4(0.2, 0.3, 0.5, 1.0);
uniform vec4 c1 : source_color = vec4(0.4, 0.2, 0.5, 1.0);
uniform vec4 c2 : source_color = vec4(0.7, 0.4, 0.5, 1.0);
uniform vec2 cam = vec2(0.0);
uniform float aspect = 1.78;
uniform float seed = 0.0;
uniform float clock = 0.0;
uniform float cover = 0.5;
uniform float threads = 0.5;
uniform float dust = 0.5;
uniform float glow = 1.0;
uniform vec2 size = vec2(1.0);
uniform float lean = 0.0;
uniform float swirl = 0.0;
uniform vec3 eye = vec3(0.9, 0.5, 0.5);
uniform vec4 band = vec4(0.0);        // angle, offset, width, strength (below 0: a gap)
uniform vec4 shell = vec4(0.0);       // x, y, radius, strength
uniform vec2 sun = vec2(0.36, 0.24);  // in heights of the view
uniform vec4 bolts[3];                // lightning inside: x, y, reach, how bright now
uniform vec4 bolt_col : source_color = vec4(0.7, 0.75, 1.0, 1.0);

float h2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453);
}

float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) {
		s += a * n2(p);
		p = p * 2.02 + vec2(5.3, 1.7);
		a *= 0.5;
	}
	return s / 0.96875;
}

vec2 turn(vec2 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * v.x - s * v.y, s * v.x + c * v.y);
}

void fragment() {
	vec2 p = UV * vec2(aspect, 1.0);
	vec2 mid = vec2(aspect, 1.0) * 0.5;
	vec2 w = p;
	if (swirl != 0.0) {                 // wound up round the eye, tighter the nearer
		vec2 d = p - eye.xy;
		w = eye.xy + turn(d, swirl * exp(-length(d) / eye.z) + clock * 0.004 * swirl);
	}
	w = turn(w - mid, lean) * size + mid;
	float t = clock * 0.01;
	// far layer: broad clouds that slowly roll over
	vec2 p1 = w * 1.4 + cam * 0.000012 + vec2(seed * 0.13);
	vec2 warp = vec2(fbm(p1 * 1.3 + vec2(t, 0.0)), fbm(p1 * 1.3 + 7.7 - vec2(0.0, t * 0.7))) - 0.5;
	float v = fbm(p1 + warp * 0.9);
	float road = 0.0;
	if (band.w != 0.0) {
		vec2 n = vec2(-sin(band.x), cos(band.x));
		float x = dot(p - mid, n) - band.y + (warp.x + warp.y) * 0.16;
		road = exp(-x * x / (band.z * band.z));
		v += band.w > 0.0 ? (road - 0.4) * 0.26 * band.w : (0.62 - road) * -0.3 * band.w;
	}
	float lo = 0.62 - 0.4 * cover;
	float thick = smoothstep(lo, lo + 0.38, v);
	// the side toward the star is lit, the far side falls into its own shade
	vec2 to_sun = normalize(sun - p + 1e-4);
	float v_sun = fbm(p1 + warp * 0.9 + turn(to_sun, lean) * size * 0.10);
	float lit = clamp(1.0 + (v - v_sun) * 4.2, 0.25, 2.1);
	vec3 hue = mix(c0.rgb, c1.rgb, smoothstep(0.3, 0.7, fbm(p1 * 0.7 + 3.0)));
	vec3 col = base.rgb;
	col = mix(col, hue * lit, thick * 0.62);
	// near layer: threads of brighter gas, moving faster
	vec2 p2 = w * 2.3 + cam * 0.00004 + vec2(4.1, seed * 0.07);
	float v2 = fbm(p2 + warp * 1.6 + vec2(t * 0.5, 0.0));
	float fil = smoothstep(0.80, 0.985, 1.0 - abs(v2 - 0.5) * 2.0) * smoothstep(lo - 0.02, lo + 0.26, v);
	col += c2.rgb * fil * threads * (0.18 + 0.32 * lit) * 0.8;
	if (band.w > 0.0) col += mix(c2.rgb, vec3(1.0), 0.3) * road * road * band.w * (0.05 + 0.10 * v2);
	if (shell.w > 0.0) {                // the ring of an old supernova, torn and beaded
		vec2 d = p - shell.xy;
		float r = length(d) + (v2 - 0.5) * 0.16 * shell.z + warp.x * 0.14 * shell.z;
		float x = (r - shell.z) / shell.z;
		float rim = exp(-x * x * 420.0) + 0.45 * exp(-(x + 0.13) * (x + 0.13) * 160.0);
		col += mix(c2.rgb, vec3(1.0, 0.92, 0.85), 0.2) * rim * shell.w * (0.12 + 0.6 * smoothstep(0.42, 0.7, v2)) * 0.8;
		col += c1.rgb * smoothstep(0.02, -0.5, x) * shell.w * 0.16;
	}
	// dark lanes in front of it all
	float lane = smoothstep(0.52, 0.76, fbm(w * 0.95 + cam * 0.00002 + 11.0 + warp * 0.5));
	col *= 1.0 - lane * dust * 0.62;
	// lightning: the cloud it is in lights up from inside
	for (int i = 0; i < 3; i++) {
		if (bolts[i].w > 0.003) {
			vec2 d = (p - bolts[i].xy) / bolts[i].z;
			float r = dot(d, d);
			col += bolt_col.rgb * bolts[i].w * (exp(-r * 2.4) * (0.10 + 1.1 * thick * v2) + exp(-r * 26.0) * 0.30);
		}
	}
	// and the star's own light in the haze round it
	col += (c2.rgb * 0.5 + 0.2) * exp(-length(p - sun) * 2.6) * 0.16;
	COLOR = vec4(clamp(col * glow * 2.0, 0.0, 1.0), 1.0);
}
