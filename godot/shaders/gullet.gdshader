shader_type canvas_item;
// Inside the Great worm (planets/giants/great_worm.gd): a throat of ringed
// muscle running away into the dark, drawn in the same blocks as the world.
// Every ring squeezes in turn, teeth line them, and the way out glows as you
// shoot through it.
uniform vec2 size = vec2(1280.0, 800.0);
uniform float t = 0.0;
uniform float done = 0.0;               // 0..1, how nearly you are out
uniform float hit = 0.0;                // your last shot, fading
uniform float block = 4.0;

float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
// radius of the throat at depth z, angle a
float wall(float z, float a) {
	float k = fract(z);
	float ring = smoothstep(0.0, 0.42, k) * smoothstep(1.0, 0.72, k);
	float squeeze = 0.09 * sin(z * 1.7 + t * 4.0);
	float fold = 0.05 * sin(a * 7.0 + floor(z) * 1.3) + 0.03 * sin(a * 13.0 - floor(z) * 2.1);
	return 1.0 - 0.2 * ring - squeeze - fold;
}

void fragment() {
	vec2 px = (floor(UV * size / block) + 0.5) * block;
	vec2 q = (px - size * 0.5) / size.y * 2.0;
	q += vec2(sin(t * 1.3), cos(t * 1.7)) * 0.05;
	vec3 rd = normalize(vec3(q, 1.05));
	vec3 col = vec3(0.012, 0.004, 0.004);
	float s = 0.15;
	for (int i = 0; i < 64; i++) {
		vec3 p = rd * s;
		p.xy += vec2(sin(p.z * 0.35 + t * 0.6), cos(p.z * 0.28)) * 0.05 * p.z;        // it bends as it moves
		float a = atan(p.y, p.x);
		float r = length(p.xy);
		float z = p.z * 1.15 + t * 0.5;
		float w = wall(z, a);
		float d = w - r;
		// teeth on every ring, pointing down the throat
		float k = fract(z);
		float ta = fract(a / 6.28318 * 22.0 + 0.5 * mod(floor(z), 2.0)) - 0.5;
		float tooth = 0.17 * smoothstep(0.42, 0.62, k) * smoothstep(0.86, 0.66, k) * smoothstep(0.42, 0.0, abs(ta) * (1.0 + 1.6 * smoothstep(0.75, 0.55, k)));
		if (d - tooth < 0.006) {
			float e = 0.03;
			float dz = (wall(z + e, a) - w) / e;
			float dn = clamp(0.62 + dz * 0.42, 0.0, 1.0);                       // rings catch the light on their near side
			float n = vn(vec2(a * 9.0, z * 5.0)) * 0.6 + vn(vec2(a * 23.0, z * 13.0)) * 0.4;
			float strk = sin(a * 34.0 + n * 5.0) * 0.5 + 0.5;
			vec3 c = mix(vec3(0.20, 0.055, 0.045), vec3(0.42, 0.13, 0.09), floor((dn * 0.7 + n * 0.45) * 5.0) / 5.0);
			c = mix(c, vec3(0.13, 0.035, 0.035), step(0.78, strk) * 0.7);
			if (d > 0.012 && tooth > 0.02) c = mix(vec3(0.55, 0.42, 0.3), vec3(0.95, 0.88, 0.72), clamp(tooth * 7.0, 0.0, 1.0));
			float far = exp(-p.z * 0.42);
			c *= (0.1 + 1.25 * dn) * far * (1.7 + hit * 1.6);
			// ember light from the glands between the rings
			c += vec3(1.0, 0.36, 0.08) * 0.55 * smoothstep(0.16, 0.0, abs(k - 0.06)) * far * (0.6 + 0.4 * sin(t * 5.0 + floor(z)));
			col = c;
			break;
		}
		s += clamp(d * 0.42, 0.012, 0.3);
	}
	// daylight through the wound you are making
	float c0 = length(q * vec2(1.0, 1.25)) + (vn(q * 9.0 + 3.0) - 0.5) * 0.14;
	float gap = done * 0.42;
	col = mix(col, vec3(1.0, 0.83, 0.58), smoothstep(gap + 0.02, gap - 0.03, c0) * step(0.02, done));
	col += vec3(1.0, 0.5, 0.2) * smoothstep(gap + 0.35, gap, c0) * done * 0.7;
	col *= 1.0 - 0.55 * smoothstep(0.7, 1.7, length(q));
	COLOR = vec4(col, 1.0);
}
