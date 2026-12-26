shader_type canvas_item;
// A flat picture lying or standing in the room you see from your seat
// (src/casino/seat.gd): each point of the screen looks up what it sees on it.
render_mode unshaded, skip_vertex_transform;
uniform sampler2D pic : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 org = vec3(0.0);      // its top left corner, from your eye (right, up, towards you)
uniform vec3 across = vec3(1.0, 0.0, 0.0);
uniform vec3 down = vec3(0.0, -1.0, 0.0);
uniform float focal = 700.0;
uniform int kind = 0;              // 0 the picture, 1 the hall's carpet
uniform float edge = 0.0;          // how round a table is at its far corners, in its own depths; 0: a plain picture
uniform vec4 far_col : source_color = vec4(0.05, 0.02, 0.04, 1.0);
uniform float far_at = 1e6;
varying vec2 at;

void vertex() {
	at = VERTEX;
	VERTEX = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec3 d = vec3(at.x / focal, -at.y / focal, -1.0);
	vec3 n = cross(across, down);
	float t = dot(org, n) / dot(d, n);
	vec3 p = d * t - org;
	vec2 uv = vec2(dot(p, across) / dot(across, across), dot(p, down) / dot(down, down));
	if (t <= 0.0 || (kind != 1 && (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))))) discard;
	vec4 c;
	if (kind == 0) {
		c = texture(pic, uv);
		if (edge > 0.0) {                 // its far side: brass, and dark wood outside it
			vec2 q = vec2((0.5 - abs(uv.x - 0.5)) * length(across) / length(down), uv.y);
			vec2 k = max(edge - q, 0.0);
			float in_ = min(edge - length(k), min(q.x, q.y) + (k.x * k.y > 0.0 ? 1.0 : 0.0));
			if (in_ < 0.0) discard;
			c.rgb = mix(vec3(0.16, 0.07, 0.04) * (0.8 + 0.5 * smoothstep(0.0, 0.03, in_)), c.rgb, smoothstep(0.034, 0.037, in_));
			c.rgb = mix(vec3(0.86, 0.6, 0.28), c.rgb, smoothstep(0.006, 0.009, abs(in_ - 0.036)));
		}
	} else if (kind == 2) {            // the reels of the machine next to yours
		vec2 q = vec2((uv.x - 0.17) / 0.66 * 3.0, uv.y * 3.0);
		c = vec4(0.30, 0.09, 0.07, 1.0);
		if (q.x > 0.0 && q.x < 3.0) {
			vec2 f = fract(q) - 0.5;
			float h = fract(sin(dot(floor(q), vec2(12.99, 78.2)) + org.x) * 4375.85);
			c.rgb = abs(f.x) > 0.47 ? vec3(0.1, 0.04, 0.05) : vec3(0.86, 0.80, 0.68);
			vec3 ore = h < 0.25 ? vec3(0.35, 0.6, 0.85) : h < 0.5 ? vec3(0.85, 0.5, 0.15) : h < 0.75 ? vec3(0.68, 0.3, 0.85) : vec3(0.75, 0.7, 0.15);
			vec2 g = floor(f * 14.0) / 14.0;
			if (length(g + 0.035) < 0.27) c.rgb = ore * (0.55 + 0.9 * fract(sin(dot(g, vec2(37.1, 91.7)) + h) * 951.13));
			c.rgb *= 1.0 - 0.75 * pow(abs(uv.y - 0.5) * 2.0, 3.0);
		}
		c.rgb *= 0.8;
	} else {
		vec2 q = uv * vec2(1000.0, 700.0);          // carpet: world units
		vec2 e = abs(fract(q / 18.0) - 0.5) * 18.0;
		float dia = e.x + e.y;
		float s = max(fwidth(q.x), fwidth(q.y));
		c = vec4(0.27, 0.045, 0.06, 1.0);
		c.rgb = mix(c.rgb, vec3(0.32, 0.058, 0.07), step(dia, 6.6));
		c.rgb = mix(c.rgb, vec3(0.75, 0.48, 0.2), (1.0 - smoothstep(0.5, 0.5 + s, abs(dia - 7.2))) * 0.4);
		c.rgb = mix(c.rgb, vec3(0.75, 0.48, 0.2), 1.0 - smoothstep(1.2, 1.2 + s, dia));
		
	}
	float f = 1.0 - exp(-t / far_at);
	c.rgb = mix(c.rgb, far_col.rgb, f);
	COLOR = c;
}
