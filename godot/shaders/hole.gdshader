shader_type canvas_item;
render_mode unshaded;
// A black hole in the far sky (background.gd): the clouds and stars behind it
// bent round it, the thin ring of light at its edge, and its disc of falling
// matter, whose far side is lifted into view over and under it. The quad
// reaches REACH times its radius each way and fades into the plain sky there.

const float REACH = 6.0;
uniform sampler2D sky : filter_linear, repeat_disable;          // the nebula, small (nebula.gdshader)
uniform sampler2D stars : filter_linear, repeat_enable, hint_default_transparent;
uniform vec4 place = vec4(0.5, 0.5, 0.1, 0.1);    // centre and radius, as parts of the view
uniform vec4 star_at = vec4(0.0, 0.0, 1.0, 1.0);  // the star sheet: offset, how often it fits in the view
uniform vec4 hot : source_color = vec4(1.0, 0.6, 0.9, 1.0);
uniform float clock = 0.0;
uniform float lean = -0.32;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// The disc at distance r and angle a: blocks of matter, the inner ones faster.
vec3 disc(float r, float a, float inner, float outer) {
	if (r < inner || r > outer) return vec3(0.0);
	float u = (r - inner) / (outer - inner);
	float lane = floor(u * 26.0);
	float turn = a * 0.15915 * 40.0 + clock * (3.2 / (1.0 + u * 2.4)) + lane * 7.3;
	float n = noise(vec2(turn * 0.22, lane * 0.5)) * 0.6 + hash(vec2(floor(turn), lane)) * 0.4;
	vec3 c = mix(vec3(1.0, 0.96, 0.9), hot.rgb, smoothstep(0.0, 0.45, u));
	c = mix(c, hot.rgb * vec3(0.55, 0.25, 0.4), smoothstep(0.45, 1.0, u));
	return c * (0.25 + 1.2 * n) * smoothstep(0.0, 0.06, u) * pow(1.0 - u, 1.3) * 1.7;
}

void fragment() {
	vec2 q = (UV * 2.0 - 1.0) * REACH;
	float r = length(q);
	float on = smoothstep(REACH, REACH * 0.55, r);
	vec2 way = q / max(r, 0.001);
	float back = r - 3.4 / max(r, 0.35) * on;               // where this light really came from
	vec2 at = place.xy + way * back * place.zw;
	vec3 col = texture(sky, clamp(at, vec2(0.002), vec2(0.998))).rgb * 0.5;
	vec4 st = texture(stars, at * star_at.zw + star_at.xy);
	col += st.rgb * st.a;
	col *= 1.0 + 0.8 * exp(-(r - 1.9) * (r - 1.9) * 3.0);    // light piles up round the ring
	float c = cos(lean);
	float s = sin(lean);
	vec2 d = vec2(c * q.x + s * q.y, -s * q.x + c * q.y);
	float near_side = 1.0 + 0.55 * clamp(-d.x / max(r, 0.6), -1.0, 1.0);   // the side coming at us is brighter
	// the far half of the disc, bent up over the top and, thinner, under the foot
	float up = smoothstep(-0.25, 0.35, -d.y);
	col = col * smoothstep(0.98, 1.04, r);
	float ang = atan(d.y, d.x);
	col += disc(r * 1.45, ang, 1.62, 3.4) * near_side * up * 0.85;
	col += disc(r * 1.45, ang, 1.62, 2.1) * near_side * (1.0 - up) * 0.5;
	col += mix(vec3(1.0), hot.rgb, 0.25) * exp(-(r - 1.07) * (r - 1.07) * 900.0) * near_side * 0.9;
	// the near half passes in front
	vec2 e = vec2(d.x, d.y / 0.17);
	float er = length(e);
	vec3 front = disc(er, atan(e.y, e.x), 1.5, 4.6) * near_side;
	float cut = d.y > 0.0 || r > 1.0 ? 1.0 : 0.0;
	col = mix(col, front, clamp(max(front.r, max(front.g, front.b)) * 1.1, 0.0, 1.0) * cut);
	col += hot.rgb * exp(-r * 0.9) * 0.10 * step(1.0, r);
	COLOR = vec4(col, on);
}
