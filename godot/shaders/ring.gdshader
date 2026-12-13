shader_type canvas_item;
// The planet's ring as fine dust between the asteroids. It shears with the
// same Keplerian speeds as the rocks (inner faster than outer) and thins out
// as the ring is cleared. Smooth and anti-aliased at any zoom: broad lanes,
// fine ringlets and soft orbiting clumps, with the odd ice glint.

uniform float r_in = 2900.0;       // ring inner edge (world units, from the planet)
uniform float r_out = 3900.0;      // ring outer edge
uniform float half_size = 1300.0;  // quad half-size (world units)
uniform float clear = 0.0;
uniform vec4 tint : source_color = vec4(0.8, 0.75, 0.65, 1.0);
uniform float seed = 0.0;
uniform float sy = 1.0;            // vertical squash of the ring plane (orbital view)
uniform float occ_r = 0.0;         // planet radius: hides the far side of the ring behind it

float h1(float x) {
	return fract(sin(x * 127.1 + seed * 3.7) * 43758.5453);
}

float n1(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(h1(i), h1(i + 1.0), f);
}

float h2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453);
}

float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 w = (UV * 2.0 - 1.0) * half_size;
	float d = length(w);
	float x = (d - r_in) / (r_out - r_in);
	if (x < -0.06 || x > 1.06) {
		discard;
	}
	// in the tilted view the far half of the ring passes behind the planet
	if (sy < 0.99 && w.y < 0.0 && length(vec2(w.x, w.y * sy)) < occ_r) {
		discard;
	}
	// radial structure: broad lanes, fine ringlets and a few gaps. The finest
	// ringlets fade out when they get smaller than a screen pixel (no shimmer).
	float px = max(fwidth(x), 1e-5);
	float fine = 1.0 - smoothstep(0.004, 0.012, px);
	float dens = n1(x * 6.0) * 0.4 + n1(x * 28.0) * 0.4 + mix(0.12, n1(x * 95.0), fine) * 0.25;
	dens += (n1(x * 260.0) - 0.5) * 0.18 * (1.0 - smoothstep(0.0015, 0.004, px));
	dens *= smoothstep(-0.06, 0.08, x) * (1.0 - smoothstep(0.92, 1.06, x));
	dens *= smoothstep(0.08, 0.2, abs(fract(x * 4.3 + 0.37) - 0.5));
	// clumps orbit at the rocks' speed: rotate each radius by its own angle
	float dd = max(d, 200.0);
	float om = 18.0 * sqrt(1150.0 / dd) / dd;
	float a = -TIME * om;
	vec2 wr = vec2(cos(a) * w.x - sin(a) * w.y, sin(a) * w.x + cos(a) * w.y);
	float clump = n2(wr * 0.008) * 0.55 + n2(wr * 0.03) * 0.3 + n2(wr * 0.09) * 0.15;
	float v = clamp(dens * (0.45 + clump * 0.9), 0.0, 1.0);
	float keep = 1.0 - clear * 0.85;
	float alpha = v * mix(0.55, 0.17, (sy - 0.36) / 0.64) * keep;
	// lit from the star: brighter on the sunward side, a touch of forward scatter
	vec2 dir = w / max(d, 1.0);
	float sun = 0.85 + 0.25 * dot(dir, normalize(vec2(-0.55, -0.6)));
	vec3 col = tint.rgb * (0.7 + v * 0.55) * sun;
	// rare ice glints, round and soft
	vec2 cell = floor(wr / 6.0);
	float g = h2(cell);
	if (g > 0.996 && dens > 0.25) {
		vec2 off = fract(wr / 6.0) - 0.5;
		float tw = 0.5 + 0.5 * sin(TIME * 3.0 + g * 900.0);
		float spot = exp(-dot(off, off) * 30.0);
		col = mix(col, vec3(0.92, 0.97, 1.0), spot);
		alpha = max(alpha, 0.6 * tw * keep * spot);
	}
	if (alpha <= 0.003) {
		discard;
	}
	COLOR = vec4(col, alpha);
}
