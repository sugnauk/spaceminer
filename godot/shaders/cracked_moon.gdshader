shader_type canvas_item;
// The moon the Moon drinker sits on (galaxy/deep/wound.gd). Its ground is a
// picture (art/voxel/pipeline/wound_moon.py) lit again by whatever glows over
// it, as in hollow.gdshader; its alpha says how soon each place splits, so the
// cracks grow with `open`. The melt in them and the sky behind are drawn here.
// World units, y down.
uniform sampler2D geo : filter_nearest, repeat_disable;
uniform sampler2D puff : filter_linear, repeat_enable;
uniform vec4 rect;
uniform float tall = 400.0;
uniform float z0 = 260.0;
uniform float view_tan = 0.78;
uniform vec2 hole = vec2(0.0, 41.0);         // where it is seen
uniform float near = 1.0;                    // under 1: you are still on your way down to it
uniform float open = 0.2;                    // how far it has split, 0..1
uniform float heat = 1.0;                    // how hot what is in there burns; 0 it has set
uniform float drink = 0.0;                   // it runs to the hole
uniform vec4 shade = vec4(0.0, 0.0, 1.0, 0.0);     // what stands over it: x, y, how wide, how dark
uniform vec4 burn[14];                       // melt lying on the ground: x, y, r, how hot
uniform int burns = 0;
uniform float t = 0.0;
uniform float dim = 1.0;
uniform vec4 lamp[24];
uniform vec4 lamp_col[24];
uniform int lamps = 0;
varying vec2 at;

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float heap(vec2 p) { return clamp((textureLod(puff, p, 0.0).r - 0.24) * 1.9, 0.0, 1.0); }

void vertex() { at = VERTEX; }

// thick and slow, a skin on it that breaks and shuts again; k: how far from its bank
vec3 melt(vec2 p, float k) {
	vec2 o = p - hole;
	vec2 to = normalize(o + vec2(0.01)) * t * (6.0 + 46.0 * drink);
	float a = heap((p + to) / 610.0 + vec2(t * 0.004, 0.3));
	float b = heap((p.yx + to.yx * 1.4) / 230.0 - vec2(t * 0.006, a * 0.12));
	float skin = smoothstep(0.42, 0.62, a * 0.55 + b * 0.45) * smoothstep(0.02, 0.10, k);
	vec3 c = mix(vec3(1.0, 0.36, 0.05), vec3(1.0, 0.74, 0.30), smoothstep(0.03, 0.22, k) * (1.0 - a * 0.7));
	c = mix(c, vec3(1.0, 0.95, 0.72), smoothstep(0.30, 0.10, b) * 0.8);
	c = mix(c, vec3(0.30, 0.075, 0.03) + vec3(0.35, 0.10, 0.02) * b, skin * 0.86);
	c *= 0.90 + 0.10 * sin(t * 1.7 + a * 9.0) + 0.5 * drink * smoothstep(0.55, 1.0, sin(length(o) * 0.020 + t * 5.0));
	return mix(vec3(0.045, 0.035, 0.045) + c * 0.05, c, heat);
}

vec3 sky(vec2 p) {
	p.y *= 0.849;                                 // the low camera squashes the world, not the sky
	vec2 cell = floor(p / 5.0);
	float far = heap(p / 1700.0 + vec2(0.31 + t * 0.0006, 0.55));
	float mid = heap(p.yx / 800.0 + vec2(far * 0.1, t * 0.0010));
	vec3 col = mix(vec3(0.010, 0.012, 0.026), vec3(0.055, 0.070, 0.125), smoothstep(0.35, 1.0, far) * (0.4 + 0.6 * mid));
	col += vec3(0.075, 0.035, 0.060) * smoothstep(0.62, 1.0, mid);
	float s = hash(cell);
	col += vec3(0.80, 0.88, 1.0) * step(0.9945, s) * (0.25 + 0.75 * hash(cell + 9.0)) * (1.0 - 0.7 * far);
	// the world it went round
	vec2 q = (p - vec2(660.0, -640.0)) / 330.0;
	float r = length(q);
	if (r < 1.0) {
		vec3 n = vec3(q, sqrt(1.0 - r * r));
		float lit = clamp(dot(n, normalize(vec3(-0.80, -0.32, 0.36))), 0.0, 1.0);
		vec2 on = vec2(q.x * 0.35 + 0.93 * n.z * 0.2, q.y + q.x * 0.30);
		float bands = heap(vec2(on.x * 0.22 + t * 0.0008, on.y * 0.95)) * 0.6 + 0.4 * sin(on.y * 17.0 + 3.0 * heap(on * 0.5));
		vec3 c = mix(vec3(0.16, 0.30, 0.42), vec3(0.52, 0.66, 0.72), smoothstep(0.0, 0.8, bands));
		c = mix(c, vec3(0.70, 0.62, 0.58), smoothstep(0.55, 0.95, bands) * 0.5);
		col = c * (0.012 + 1.0 * pow(lit, 0.8)) + vec3(0.10, 0.22, 0.34) * pow(1.0 - n.z, 3.0) * lit * 1.6;
	} else {
		col += vec3(0.10, 0.20, 0.32) * exp(-(r - 1.0) * 14.0) * clamp(dot(q / r, vec2(-0.93, -0.37)), 0.0, 1.0) * 0.6;
	}
	return col;
}

void fragment() {
	vec2 seen = floor(at / 1.6) * 1.6;
	vec2 p = (at - hole) / near + hole;
	vec2 uv = (p - rect.xy) / rect.zw;
	vec4 q = texture(geo, uv);
	vec3 col;
	// from up there it is a ball; down here its far side is past the screen
	vec2 ball = (p - vec2(0.0, 438.0)) / vec2(1440.0, 880.0) / mix(1.0, 2.4, smoothstep(0.72, 1.0, near));
	float limb = length(ball) + 0.03 * (heap(floor(p / 6.0) / 60.0) - 0.5) * step(near, 0.999);
	if (limb > 1.0 || q.b < 0.002 || uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		col = sky(seen);
	} else {
		vec4 px = texture(TEXTURE, uv);
		vec3 n = vec3((q.rg * 255.0 - 128.0) / 127.0, 0.0);
		n.z = sqrt(max(0.02, 1.0 - dot(n.xy, n.xy)));
		float h = q.b * tall - z0;
		vec3 w = vec3(p.x, p.y + h * view_tan, h);
		vec2 c = floor(p / 1.6) * 1.6;
		float dark = shade.w * (1.0 - smoothstep(0.72, 1.12, length((w.xy - shade.xy) / vec2(1.0, 0.86)) / shade.z));
		float round = 1.0 - smoothstep(0.72, 0.98, near);
		float day = clamp(sqrt(max(0.0, 1.0 - limb * limb)) * 0.85 - dot(ball, vec2(0.62, 0.50)) + 0.35, 0.05, 1.15);
		col = px.rgb * dim * (1.0 - 0.74 * dark) * mix(1.0, day, round);
		vec3 skin = vec3(0.62, 0.63, 0.70) * (q.a * 0.85 + 0.06);
		vec3 add = vec3(0.0);
		for (int i = 0; i < 24; i++) {
			if (i >= lamps) break;
			vec3 d = lamp[i].xyz - w;
			float r = length(d);
			float k = clamp(1.0 - r / lamp[i].w, 0.0, 1.0);
			if (k <= 0.0) continue;
			add += lamp_col[i].rgb * lamp_col[i].a * k * k * (max(0.0, dot(n, d / max(r, 1.0))) * 0.82 + 0.18);
		}
		// the cracks
		float v = px.a - (1.0 - open);
		float glow = heat * smoothstep(-0.24, 0.0, v);
		add += vec3(1.0, 0.38, 0.09) * glow * glow * (0.7 + 0.7 * clamp(-n.y, 0.0, 1.0));
		float pool = -1.0;
		for (int i = 0; i < 14; i++) {
			if (i >= burns) break;
			vec2 o = (w.xy - burn[i].xy);
			float r = length(o) + 22.0 * (heap(c / 300.0) - 0.5) + 9.0 * (hash(floor(c / 5.0)) - 0.5);
			float k = (1.0 - r / max(burn[i].z, 1.0));
			pool = max(pool, min(k, 0.3) * step(0.01, burn[i].w) - (1.0 - burn[i].w) * 0.32);
			add += vec3(1.0, 0.42, 0.12) * burn[i].w * exp(-max(r - burn[i].z, 0.0) / 46.0) * 0.8;
		}
		col += skin * add * 1.9;
		col = mix(col, vec3(0.030, 0.020, 0.026) + vec3(0.22, 0.05, 0.01) * heat, smoothstep(-0.034, -0.012, v) * 0.85);
		if (v > 0.0) col = melt(c, v) * (0.85 + 0.35 * clamp(open, 0.0, 1.0));
		else if (pool > 0.0) col = melt(c, pool);
	}
	col = col / (1.0 + max(vec3(0.0), col - 0.75) * 0.6);
	COLOR = vec4(col, 1.0);
}
