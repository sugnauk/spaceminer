shader_type canvas_item;
// A canyon seen once and kept as two pictures (art/voxel/pipeline/canyon.py):
// this puts the hour's light on it, sets its water going and lays the haze and
// the drifting mist in, thicker the further down (planets/canyon.gd).
uniform sampler2D lit : filter_nearest, repeat_disable;      // r: sun, g: height over the bed, b: rock, river, falling water, lamp
uniform sampler2D puff : filter_linear, repeat_enable;       // cloud_puff.webp
uniform vec3 sun_col = vec3(1.0, 0.95, 0.86);
uniform float sun_power = 1.15;
uniform vec3 amb_col = vec3(0.33, 0.4, 0.5);
uniform vec3 haze_col = vec3(0.72, 0.60, 0.66);
uniform float mist = 1.0;
uniform float t = 0.0;

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec4 a = texture(TEXTURE, UV);
	if (a.a < 0.5) discard;
	vec3 m = texture(lit, UV).rgb;
	vec2 at = floor(UV / TEXTURE_PIXEL_SIZE * 0.5);           // voxels
	vec3 c = a.rgb;
	float wet = 0.0;
	if (m.b > 0.25 && m.b < 0.45) {                           // the river runs to the south, brightest where it breaks
		float w = vnoise(vec2(at.x * 0.13 + sin(at.y * 0.05) * 0.8, at.y * 0.11 - t * 1.5));
		float s = vnoise(vec2(at.x * 0.34, at.y * 0.2 - t * 2.6));
		c = mix(vec3(0.17, 0.52, 0.56), vec3(0.30, 0.70, 0.71), floor(w * 4.0) / 3.0);
		if (s * w > 0.50) c = vec3(0.90, 0.97, 0.96);
		wet = 0.5;
	} else if (m.b > 0.6 && m.b < 0.75) {                     // falling water: streaks that come down it
		float s = vnoise(vec2(at.x * 0.55, at.y * 0.085 - t * 4.2)) * 0.65 + vnoise(vec2(at.x * 1.1, at.y * 0.2 - t * 7.0)) * 0.35;
		c = mix(vec3(0.50, 0.74, 0.82), vec3(0.95, 0.99, 1.0), smoothstep(0.25, 0.7, s));
		wet = 1.0;
	}
	vec3 light = amb_col * 1.25 + sun_col * sun_power * m.r * 1.15 + wet * amb_col * 0.35;
	c *= light;
	float bright = clamp(sun_power * 0.8, 0.0, 1.0);
	vec3 air = haze_col * (amb_col * 0.9 + sun_col * sun_power * 0.42);
	float down = 1.0 - m.g;
	float f = pow(down, 1.5) * 0.42;
	// banks of it hang over the river and drift with the wind
	vec2 q = at * vec2(1.0, 1.6);
	float n = texture(puff, q / 620.0 + vec2(t * 0.0045, t * 0.0012)).r * 0.6 + texture(puff, q.yx / 270.0 - vec2(t * 0.003, t * 0.007)).r * 0.4;
	f += smoothstep(0.42, 0.8, n) * smoothstep(0.25, 0.95, down) * 0.55 * mist;
	c = mix(c, air, clamp(f, 0.0, 0.9));
	if (m.b > 0.9) c = a.rgb * 1.2;
	COLOR = vec4(c, 1.0);
}
