shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// The lights over a planet's pole (src/galaxy/planet_view.gd): curtains
// standing in a ring round its axis, drawn as a stack of shells above the
// ground so they have height, folds and a far side. In blocks, like the rest
// of the planet. They answer the star's flares (space_weather.gd).

uniform float body = 0.7;                       // planet radius / quad half-size
uniform float tilt = 0.0;                       // as in planet_hd.gdshader
uniform float face_k = 1.0;                     // as in planet_hd.gdshader
uniform mat3 pose = mat3(1.0);
uniform vec3 light_dir = vec3(-0.55, -0.6, 0.58);
uniform vec4 low : source_color = vec4(0.3, 1.0, 0.65, 1.0);
uniform vec4 high : source_color = vec4(0.6, 0.35, 1.0, 1.0);
uniform float power = 0.5;
uniform float storm = 0.0;                      // 0..1: a flare's worth: wider, taller, livelier
uniform float clock = 0.0;
uniform int shells = 11;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Noise round the axis, with no seam: a is an angle.
float ring(float a, float n, float t) {
	return noise(vec2(cos(a), sin(a)) * n + vec2(t, 17.0 - t * 0.6));
}

void fragment() {
	vec2 q = (UV * 2.0 - 1.0) / body;
	float edge = length(q);
	q *= face_k;
	float r = length(q);
	float tall = 0.10 + 0.07 * storm;
	vec3 sum = vec3(0.0);
	float cover = 0.0;
	if (edge < 1.0 + tall && power > 0.01) {
		float ct = cos(tilt);
		float st = sin(tilt);
		vec3 L0 = normalize(light_dir);
		vec3 L = vec3(L0.x, L0.y * ct + L0.z * st, -L0.y * st + L0.z * ct);
		vec3 up = vec3(0.0, 0.0, 1.0) * pose;    // the axis, as we see it
		vec3 east = vec3(1.0, 0.0, 0.0) * pose;
		vec3 north = vec3(0.0, 1.0, 0.0) * pose;
		float wide = 0.36 + 0.10 * storm;        // how far from the pole the ring stands
		for (int i = 0; i < shells; i++) {
			float h = (float(i) + 0.5) / float(shells);
			float R = 1.0 + 0.006 + tall * h;
			float z2 = R * R - r * r;
			if (z2 <= 0.0) continue;
			// the near side of the shell, and past the limb its far side too
			for (int s = 0; s < 2; s++) {
				if (s == 1 && r < 1.0) break;
				vec3 nv = vec3(q, s == 0 ? sqrt(z2) : -sqrt(z2)) / R;
				vec3 n = vec3(nv.x, nv.y * ct + nv.z * st, -nv.y * st + nv.z * ct);
				float c = dot(n, up);
				if (c < 0.55) continue;
				float a = atan(dot(n, north), dot(n, east));
				a = floor(a * 130.0) / 130.0;                    // columns of light
				float t = clock * (0.05 + 0.06 * storm);
				float at = acos(min(c, 1.0));
				float fold = (ring(a, 2.6, t) - 0.5) * 0.22 + (ring(a, 9.0, t * 2.2) - 0.5) * 0.075;
				float w = 0.017 + 0.018 * storm;
				float d = at - wide - fold;
				float veil = exp(-d * d / (w * w)) + 0.55 * exp(-pow((d + 0.075 + 0.03 * ring(a, 4.0, -t)) / (w * 0.9), 2.0));
				if (veil < 0.01) continue;
				float rays = 0.35 + 0.65 * smoothstep(0.3, 0.75, ring(a, 46.0, t * 5.0) * 0.55 + ring(a, 5.0, -t * 1.6) * 0.45);
				float rise = smoothstep(0.0, 0.10, h) * pow(1.0 - h, 1.5) * (0.4 + rays);
				float night = 0.45 + 0.55 * smoothstep(0.45, -0.25, dot(n, L));
				float k = veil * rays * rise * night;
				sum += mix(low.rgb, high.rgb, smoothstep(0.12, 0.85, h)) * k;
				cover += k;
			}
		}
	}
	float gain = power * 11.0 / float(shells);
	vec3 col = sum * gain * 0.62;
	col = col / (1.0 + max(col.r, max(col.g, col.b)) * 0.35);
	// where the disc ends short of the true limb they thin out past its edge
	float out_ = mix(1.0 - smoothstep(1.0, 1.0 + tall * 0.6, edge), 1.0, smoothstep(0.9, 1.0, face_k));
	COLOR = vec4(col, clamp(cover * gain * 0.28, 0.0, 0.6)) * out_;
}
