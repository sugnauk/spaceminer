shader_type canvas_item;
render_mode unshaded;
// Sand in the air (planets/giants/sand_bed.gd): every grain and puff flies its
// whole way here, from how it was thrown. COLOR: height, life, size, tone (2
// and up: a puff). INSTANCE_CUSTOM: way it was thrown (x, y, up), when.
uniform float t = 0.0;              // wraps at 64
uniform float view_tan = 0.9;
uniform float lift = 0.0;
uniform vec3 sand = vec3(0.8, 0.7, 0.5);
uniform vec3 dark = vec3(0.45, 0.36, 0.24);
uniform vec3 sun_dir = vec3(-0.55, 0.5, 0.67);
uniform vec3 sun_col = vec3(1.0, 0.95, 0.85);
uniform vec3 amb = vec3(0.42, 0.44, 0.5);
varying flat vec4 par;
varying flat float age;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	par = COLOR;
	UV.y = 1.0 - UV.y;                                // a mesh's up is the screen's down
	vec4 c = INSTANCE_CUSTOM;
	float a = t - c.w;
	a += a < -32.0 ? 64.0 : 0.0;
	float life = par.y;
	age = a / max(life, 0.01);
	if (a < 0.0 || a > life) {
		VERTEX = vec2(-1e6);
	} else if (par.w < 2.0) {                         // a grain: up, over, and it lies where it falls
		float g = 330.0;
		float land = (c.z + sqrt(max(0.0, c.z * c.z + 2.0 * g * par.x))) / g;
		float f = min(a, land);
		vec2 o = c.xy * f;
		float z = max(0.0, par.x + c.z * f - 0.5 * g * f * f) + lift;
		float s = par.z * (a > land ? 1.0 - 0.8 * smoothstep(land, life, a) : 1.0);
		VERTEX = VERTEX * s + o - vec2(0.0, z * view_tan);
	} else {                                          // a puff: slows, swells, hangs
		float k = 2.6;
		float f = (1.0 - exp(-k * a)) / k;
		float z = max(0.0, par.x + c.z * f - 5.0 * a * a) + lift;
		float s = par.z * (0.45 + 0.75 * (1.0 - exp(-3.2 * age)));
		par.z = s;
		VERTEX = VERTEX * s + c.xy * f - vec2(0.0, z * view_tan);
	}
}
void fragment() {
	vec3 sun = normalize(sun_dir);
	if (par.w < 2.0) {
		vec3 c = mix(sand * 1.12, dark, par.w * 0.6);
		float l = UV.y < 0.45 ? 1.5 : 0.85;            // its top, its face
		COLOR = vec4(c * (amb * 0.75 + sun_col * sun.z * 0.95 * l), 1.0);
	} else {
		float seed = (par.w - 2.0) * 57.0;
		vec2 cell = max(vec2(1.0), floor(vec2(par.z) / 2.0));
		vec2 u = (floor(UV * cell) + 0.5) / cell * 2.0 - 1.0;
		vec2 m = u * 1.7 + seed;
		float n = noise(m * 1.3 + vec2(0.0, age * 0.8)) * 0.55 + noise(m * 3.1 - vec2(0.0, age)) * 0.30 + noise(m * 6.5) * 0.15;
		float r = length(u);
		float body = 1.0 - r + (n - 0.5) * 1.15;       // torn at the edge, and it comes apart
		float gone = smoothstep(0.25, 1.0, age);
		float d = body - 0.12 - gone * 0.62;
		if (d < 0.0) discard;
		vec3 nn = normalize(vec3(u * 0.9 + (n - 0.5) * vec2(1.1, 1.5), 0.75));
		float lit = max(0.0, dot(nn, normalize(vec3(sun.x, -0.55, 0.75))));
		lit = floor(lit * 6.0) / 6.0;
		vec3 c = mix(dark, sand * 1.1, 0.7 + 0.4 * n);
		float a = clamp(d * 3.0, 0.0, 1.0) * (0.78 - 0.45 * gone) * smoothstep(0.0, 0.06, age);
		a = floor(a * 6.0 + hash(floor(UV * cell)) * 0.8) / 6.0;
		COLOR = vec4(c * (amb * 1.0 + sun_col * (0.42 + lit * 0.75)), a);
	}
}
