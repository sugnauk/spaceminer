shader_type canvas_item;
// The table Broadside is played on, edge to edge: its cloth, wood or stone,
// the lamp over it, and the padded rail in front of whoever sits at it.
uniform vec2 px = vec2(1600.0, 900.0);
uniform float k = 2.0;            // screen pixels to one of the table's own
uniform int kind = 0;             // 0 cloth, 1 planks, 2 a chart, 3 marble
uniform vec4 fill : source_color = vec4(0.1, 0.2, 0.28, 1.0);
uniform vec4 lamp : source_color = vec4(1.0, 0.75, 0.45, 1.0);
uniform vec4 thread : source_color = vec4(0.7, 0.5, 0.25, 1.0);
uniform float rail = 52.0;        // how deep the rail is, in the table's own

float hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 wood(vec2 p, vec3 tint) {
	float g = noise(vec2(p.x * 0.012, p.y * 0.55)) * 0.55 + noise(vec2(p.x * 0.05, p.y * 1.9)) * 0.3 + noise(vec2(p.x * 0.4, p.y * 3.0)) * 0.15;
	return tint * (0.62 + 0.75 * g);
}

void fragment() {
	vec2 all = px / k;
	vec2 p = UV * all;
	vec2 cell = floor(p * 1.0);
	float far = 1.0 - p.y / all.y;       // the far side lies closer together
	vec2 q = vec2((p.x - all.x * 0.5) * (1.0 + 0.22 * far), p.y * (1.0 + 0.3 * far));
	vec3 c = fill.rgb;
	if (kind == 0) {
		float weave = hash(floor(q * 1.6)) * 0.55 + noise(q * vec2(1.3, 0.5)) * 0.45;
		c *= 0.82 + 0.3 * weave + 0.22 * (noise(q * 0.03) - 0.5);
	} else if (kind == 1) {
		float row = floor(q.y / 46.0);
		c = wood(q + vec2(row * 311.0, row * 57.0), c * 1.25);
		c *= 0.55 + 0.45 * smoothstep(0.0, 1.6, abs(fract(q.y / 46.0) - 0.0) * 46.0);
	} else if (kind == 2) {
		c *= 0.9 + 0.25 * noise(q * 0.02);
		vec2 g = abs(fract(q / 40.0) - 0.5) * 40.0;
		c += thread.rgb * 0.10 * (1.0 - smoothstep(0.0, 0.9, min(20.0 - g.x, 20.0 - g.y)));
		float s = hash(floor(q / 5.0));
		c += vec3(0.7, 0.85, 1.0) * step(0.985, s) * (1.0 - smoothstep(0.3, 1.3, length(fract(q / 5.0) * 5.0 - 2.5)));
	} else {
		float v = noise(q * 0.012 + noise(q * 0.03) * 2.6);
		c = mix(c * 1.15, c * 0.55, pow(1.0 - abs(v * 2.0 - 1.0), 7.0));
		c *= 0.95 + 0.1 * noise(q * 0.4);
	}
	// the lamp hangs over the middle
	vec2 d = (p - vec2(all.x * 0.45, all.y * 0.46)) / vec2(all.x * 0.62, all.y * 0.78);
	float l = exp(-dot(d, d) * 1.35);
	c *= 0.34 + 1.25 * l * mix(vec3(1.0), lamp.rgb, 0.55);
	// the rail: leather over wood, a seam of thread, the light on its round
	float r = p.y - (all.y - rail);
	c *= 1.0 - 0.5 * smoothstep(-9.0, 0.0, r);
	if (r > 0.0) {
		float w = r / rail;
		vec3 t = r < 7.0 ? wood(vec2(p.x, p.y * 1.3), vec3(0.42, 0.25, 0.14)) : vec3(0.21, 0.125, 0.085) * (0.85 + 0.25 * noise(p * 0.8) + 0.1 * hash(cell));
		float round_ = r < 7.0 ? 1.25 - 0.09 * r : 0.65 + 0.75 * exp(-pow((w - 0.36) * 4.2, 2.0));
		t *= round_ * (0.55 + 0.75 * exp(-pow((p.x / all.x - 0.45) * 1.7, 2.0)));
		float seam = step(abs(r - 11.5), 0.6) * step(fract(p.x / 6.0), 0.62);
		t = mix(t, thread.rgb * 0.8, seam * 0.8);
		t *= 1.0 - 0.6 * smoothstep(1.2, 0.0, abs(r - 7.0));
		c = t;
	}
	COLOR = vec4(c, 1.0);
}
