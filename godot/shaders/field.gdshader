shader_type canvas_item;
render_mode unshaded, blend_add;
// The atmosphere shield across a hangar's space door (stations/bay_door.gd):
// a skin of hexagonal cells with slow currents in it, bright where it meets
// the frame, and rings that spread from where a hull goes through.
// COLOR: r = the ripple's age (0 none .. 1), g = where along the door it
// started, b = a phase so doors differ, a = how far the shield is up.

uniform sampler2D noise : repeat_enable, filter_linear;
uniform vec3 tone : source_color = vec3(0.28, 0.72, 1.0);
uniform float aspect = 2.6;
varying vec4 par;

void vertex() {
	par = COLOR;
}

float hexes(vec2 p, out float id) {
	vec2 s = vec2(1.0, 1.7320508);
	vec4 c = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - c.xy * s, p - (c.zw + 0.5) * s);
	vec4 r = dot(h.xy, h.xy) < dot(h.zw, h.zw) ? vec4(h.xy, c.xy) : vec4(h.zw, c.zw + 0.5);
	id = fract(sin(dot(r.zw, vec2(12.9898, 78.233))) * 43758.5453);
	vec2 q = abs(r.xy);
	return 0.5 - max(dot(q, s * 0.5), q.x);
}

void fragment() {
	vec2 q = vec2(UV.x * aspect, UV.y);
	float t = TIME + par.b * 40.0;
	float n1 = textureLod(noise, q * 0.35 + vec2(t * 0.02, -t * 0.05), 0.0).r;
	float n2 = textureLod(noise, q * 0.9 + vec2(-t * 0.04, t * 0.03) + n1 * 0.3, 0.0).r;
	float ring = 0.0;
	float d = length(q - vec2(par.g * aspect, 0.6));
	float u = par.r;
	if (u > 0.0) {
		float w = d - u * aspect * 0.8;
		ring = exp(-w * w * 160.0) + 0.6 * exp(-pow(w + 0.14, 2.0) * 220.0);
		ring *= 1.0 - u;
	}
	float id;
	float e = hexes((q + vec2(0.0, (n1 - 0.5) * 0.03 + ring * 0.02)) * 15.0, id);
	float line = 1.0 - smoothstep(0.0, 0.07, e);
	float cell = smoothstep(0.55, 0.95, sin(t * (0.5 + id) + id * 40.0) * 0.5 + 0.5) * n2;
	vec2 b = min(vec2(UV.x, UV.y), 1.0 - vec2(UV.x, UV.y)) * vec2(aspect, 1.0);
	float rim = exp(-min(b.x, b.y) * 16.0);
	float up = par.a;
	// it closes from the frame inward as it comes up
	float grown = smoothstep(0.0, 0.25, up * 1.3 - (1.0 - rim) * 0.8 * (0.6 + 0.8 * n1));
	float g = 0.05 + 0.16 * smoothstep(0.35, 0.75, n1) + line * (0.10 + 0.35 * n2) + cell * 0.22 + rim * 0.75 + ring * (0.5 + line);
	COLOR = vec4(mix(tone, vec3(0.85, 0.97, 1.0), clamp(ring + rim * 0.35, 0.0, 1.0)) * g * grown, 1.0);
}
