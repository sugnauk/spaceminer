shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// One pass over the finished picture in flight, under the HUD (space_air.gd):
// a glow round what shines, the star's light in shafts past the rocks and
// hulls in front of it, the colour of this system's sky in the shadows,
// lightning that lights up everything near it, the dark of an eclipse and a
// little dark at the edges. It only adds light (rgb) or takes some away (a).

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 sun = vec2(0.2, 0.24);             // the star, in screen UV
uniform float sun_r = 0.03;                     // its radius, in screen heights
uniform float shafts = 0.0;                     // 0 while something big is in front of it
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.84);
uniform vec3 sky_col : source_color = vec3(0.2, 0.3, 0.6);
uniform float tint = 0.0;                       // how much of the sky's colour gets into the shadows
uniform float glow = 0.5;
uniform float edge = 0.2;
uniform float dim = 0.0;                        // an eclipse, 0..1
uniform vec4 bolts[3];                          // place (screen heights), reach, light
uniform vec3 bolt_col : source_color = vec3(0.7, 0.8, 1.0);
uniform float clock = 0.0;
uniform int fine = 1;                           // 0: glow, eclipse and edges only

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 shine(vec2 uv, float lod) {
	vec3 c = textureLod(screen, uv, lod).rgb;
	float hi = max(c.r, max(c.g, c.b));
	float lo = min(c.r, min(c.g, c.b));
	return c * smoothstep(0.62, 1.0, hi) * smoothstep(0.2, 0.65, hi - lo);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	float unit = 1.0 / (px.y * 810.0);
	float wide = px.y / px.x;                    // of the picture, against its height
	vec3 here = textureLod(screen, uv, 0.0).rgb;
	vec3 add = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		vec2 d = vec2(cos(float(i) * 1.5708 + 0.4), sin(float(i) * 1.5708 + 0.4)) * px * unit;
		add += (shine(uv + d * 3.0, 1.0) * 0.10 + shine(uv + d.yx * 9.0, 2.6) * 0.09) * glow;
	}
	vec2 h = vec2(uv.x * wide, uv.y);            // in screen heights
	if (fine > 0) {
		float lum = dot(here, vec3(0.3, 0.55, 0.15));
		add += sky_col * tint * lum * (1.0 - smoothstep(0.05, 0.5, lum));
		if (shafts > 0.01) {
			// from here towards the star: how much of its light gets past what
			// stands in between. Only what is close to it counts as its light.
			vec2 to = vec2((sun.x - uv.x) * wide, sun.y - uv.y);
			float far = length(to);
			if (far < 1.5) {
				float a = atan(to.y, to.x);
				float jit = fract(52.98 * fract(dot(mod(FRAGCOORD.xy, 256.0), vec2(0.0671, 0.00584)))) * 0.7;
				float got = 0.0;
				float full = 0.0;
				float near = min(0.34, far) / max(far, 1e-4);     // the last stretch of the way
				for (int i = 0; i < 16; i++) {
					float s = 1.0 - near * (float(i) + jit) / 16.0;
					vec2 q = uv + (sun - uv) * s;
					float d = far * (1.0 - s);
					float w = exp(-d * 7.0);
					vec3 c = textureLod(screen, q, 2.6).rgb;
					got += w * smoothstep(0.10 + 0.5 * exp(-d * 14.0), 0.35 + 0.6 * exp(-d * 14.0), dot(c, vec3(0.34)));
					full += w;
				}
				got /= full;
				float fan = 0.55 + 0.45 * sin(a * 23.0 + clock * 0.05) * sin(a * 41.0 - clock * 0.08);
				add += sun_col * got * shafts * (0.62 + 0.38 * fan) * (exp(-far * 1.9) * 0.62 + exp(-far * 6.0) * 0.3);
			}
		}
		for (int i = 0; i < 3; i++) {
			if (bolts[i].w <= 0.01) continue;
			float r = length(h - bolts[i].xy) / max(bolts[i].z * 2.4, 0.01);
			add += here * bolt_col * bolts[i].w * exp(-r * r) * 1.1;
		}
	}
	add *= 1.0 - 0.94 * smoothstep(0.3, 0.92, max(here.r, max(here.g, here.b)));
	vec2 v = (uv - 0.5) * vec2(1.15, 1.0);
	float dark = edge * smoothstep(0.34, 0.86, length(v));
	// in the shadow of the moon: all but the ring round it goes blue and dim
	float by = length(vec2((sun.x - uv.x) * wide, sun.y - uv.y));
	dark = 1.0 - (1.0 - dark) * (1.0 - dim * 0.42 * smoothstep(sun_r * 2.0, sun_r * 2.0 + 0.45, by));
	add += here * vec3(0.0, 0.03, 0.10) * dim;
	add += (hash(FRAGCOORD.xy + fract(clock) * 61.0) - 0.5) / 255.0;
	COLOR = vec4(max(add, vec3(0.0)) * (1.0 - dark), dark);
}
