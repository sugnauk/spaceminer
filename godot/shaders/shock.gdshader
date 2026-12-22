shader_type canvas_item;
render_mode unshaded, blend_add;
// A pressure wave running out along the flight plane (src/art/blasts.gd): a
// ragged front of burning gas with streamers trailing behind it, over a glow
// at the middle that fades first. COLOR.r is its age (0 to 1), COLOR.g a seed,
// COLOR.b its hue (0: burning gas) and COLOR.a how strong that colour is.

uniform sampler2D noise : repeat_enable, filter_linear;
varying vec4 par;

void vertex() {
	par = COLOR;
}

vec3 hue(float h) {
	return clamp(abs(fract(h + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float a = atan(q.y, q.x) / 6.2831853;
	float u = par.x;
	float sd = par.y * 7.0;
	// streamers: noise stretched along the radius; three turns close the seam
	float s1 = textureLod(noise, vec2(a * 3.0 + sd, r * 0.35 - u * 0.5), 0.0).r;
	float s2 = textureLod(noise, vec2(a * 8.0 - sd, r * 0.8 - u * 0.9), 0.0).r;
	float cl = textureLod(noise, q * 0.45 + sd - q * u * 0.3, 0.0).r;
	float front = 0.94 * (1.0 - pow(1.0 - u, 2.4)) + 0.02;
	float rr = r + (s1 - 0.5) * 0.10 * (0.4 + u);
	float w = mix(0.10, 0.30, u) * front + 0.02;
	float edge = smoothstep(front - w, front, rr) * (1.0 - smoothstep(front, front + 0.018, rr));
	float line = exp(-pow((rr - front) / 0.012, 2.0));
	float wisps = edge * smoothstep(0.35, 0.8, s1 * 0.6 + s2 * 0.5);
	float gas = (1.0 - smoothstep(0.0, front, rr)) * smoothstep(0.42, 0.75, cl) * (1.0 - u);
	float core = exp(-r * r * mix(60.0, 14.0, u)) * pow(1.0 - u, 3.0) * 1.6;
	float fade = pow(1.0 - u, 1.3) * (1.0 - smoothstep(0.9, 1.0, r));
	vec3 hot = vec3(1.0, 0.86, 0.6);
	vec3 warm = vec3(1.0, 0.42, 0.12);
	if (par.z > 0.0) {
		vec3 e = mix(vec3(1.0), hue(par.z), par.w);
		hot = mix(e, vec3(1.0), 0.55);
		warm = e * 0.9;
	}
	vec3 c = mix(warm, hot, edge * s2) * wisps * 0.9 + hot * line * (0.25 + 0.5 * s2) + warm * gas * 0.35;
	COLOR = vec4(c * fade + hot * core, 1.0);
}
