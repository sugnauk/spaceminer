shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// The air of a place (src/art/air.gd), one pass over the finished picture of
// a room, under its HUD: a glow round what shines by itself, light hanging in
// the air under the lamps, the colours of things spilling onto their
// neighbours, dust turning in the light, and dark at the edges of the frame.
// It only ever adds light (rgb) or takes some away (a), so it can lie over
// the lights drawn since the picture was copied (air_light.gdshader).

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D lightmap : filter_linear, repeat_disable, hint_default_black;
uniform vec4 lightmap_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float lightmap_k = 0.0;                // 0: no light map here, the picture's own blur stands in for it
uniform vec4 to_room = vec4(0.0, 0.0, 1.0, 1.0); // where the room's origin is on screen, and its scale
uniform float view_tan = 0.9;
uniform float glow = 0.5;
uniform float bleed = 0.25;
uniform float haze = 0.08;
uniform vec3 haze_col : source_color = vec3(1.0, 0.92, 0.8);
uniform float motes = 0.5;
uniform float edge = 0.3;                       // how dark the frame's corners go
uniform sampler2D wet_map : filter_linear, repeat_disable, hint_default_black;   // open floor, a texel a tile
uniform vec4 wet_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float wet = 0.0;                        // how much that floor mirrors what shines above it
uniform float clouds = 0.0;                     // shadows of clouds going over
uniform float rays = 0.0;                       // sun coming down in shafts
uniform vec4 roofs[6];                          // floors with a roof over them (left, top, right, bottom)
uniform int roof_n = 0;
uniform float clock = 0.0;
uniform int fine = 1;                           // 0: the cheap version, glow and edges only

varying vec2 at;

void vertex() {
	at = VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// What shines by itself: strong colour near full brightness, and only the
// very brightest of the whites, so a white wall under a lamp stays a wall.
vec3 shine(vec2 uv, float lod) {
	vec3 c = textureLod(screen, uv, lod).rgb;
	float hi = max(c.r, max(c.g, c.b));
	float lo = min(c.r, min(c.g, c.b));
	return c * smoothstep(0.6, 1.0, hi) * (0.12 + 0.88 * smoothstep(0.18, 0.62, hi - lo));
}

vec3 lamps(vec2 q) {
	vec2 uv = (q - lightmap_rect.xy) / lightmap_rect.zw;
	return textureLod(lightmap, clamp(uv, vec2(0.0), vec2(1.0)), 0.0).rgb * lightmap_k;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;
	float unit = 1.0 / (px.y * 810.0);          // screen pixels in one of an 810 line picture
	vec3 add = vec3(0.0);
	// the glow: three rings, each from a blurrier copy
	vec3 g = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		vec2 d = vec2(cos(float(i) * 1.5708 + 0.4), sin(float(i) * 1.5708 + 0.4)) * px * unit;
		g += shine(uv + d * 3.0, 1.0) * 0.10;
		g += shine(uv + d.yx * 9.0, 2.6) * 0.09;
		if (fine > 0) g += shine(uv + d * 24.0, 4.0) * 0.10;
	}
	add += g * glow;
	vec3 here = textureLod(screen, uv, 0.0).rgb;
	if (fine > 0) {
		vec2 room = (at - to_room.xy) / to_room.zw;
		vec3 wide = textureLod(screen, uv, 5.0).rgb;
		// light bounces: a thing takes on some of the colour round it
		float grey = dot(wide, vec3(0.3, 0.55, 0.15));
		add += here * max(wide - grey * 0.55, vec3(0.0)) * bleed;
		// light in the air in front of what we see here, up to a lamp's height
		vec3 air = wide * wide * 0.7;
		if (lightmap_k > 0.0) {
			vec3 l = lamps(room) + lamps(room + vec2(0.0, 26.0 * view_tan)) + lamps(room + vec2(0.0, 58.0 * view_tan));
			air = mix(air, l * 0.2, 0.75);
		}
		float drift = noise(room * 0.013 + vec2(clock * 0.03, clock * 0.012)) * 0.6 + noise(room * 0.031 - vec2(clock * 0.05, clock * 0.02)) * 0.4;
		add += air * haze_col * haze * (0.35 + 1.3 * drift) * (1.0 - 0.6 * here);
		// dust: a speck a cell in two depths, only seen where light falls on it
		if (motes > 0.0) {
			for (int k = 0; k < 2; k++) {
				float s = k == 0 ? 34.0 : 53.0;
				vec2 q = room * (k == 0 ? 1.0 : 0.86) + vec2(clock * (k == 0 ? 1.6 : -1.1), clock * (k == 0 ? -2.2 : -1.3) + float(k) * 17.0);
				vec2 c = floor(q / s);
				float r = hash(c + float(k) * 31.0);
				if (r > 0.45) continue;
				vec2 o = (vec2(hash(c + 5.0), hash(c + 9.0)) * 0.7 + 0.15 + 0.12 * vec2(sin(clock * (0.3 + r) + r * 40.0), cos(clock * (0.25 + r) + r * 70.0))) * s;
				vec2 d = abs(floor((q - c * s - o) / 0.75 + 0.5));
				float on = step(max(d.x, d.y), k == 0 ? 0.5 : 0.0);
				float tw = 0.5 + 0.5 * sin(clock * (0.7 + 2.0 * r) + r * 90.0);
				add += on * tw * (air * 1.6 + 0.02) * haze_col * motes;
			}
		}
	}
	float shade = 0.0;
	if (fine > 0) {
		vec2 room = (at - to_room.xy) / to_room.zw;
		if (wet > 0.01) {
			float open = texture(wet_map, (room - wet_rect.xy) / wet_rect.zw).r;
			if (open > 0.02) {
				// a wet street or a waxed floor: what shines higher up the picture
				// runs down over it, broken by ripples, most of all in the puddles
				vec2 vx = floor(room / 1.5) * 1.5;
				float pud = smoothstep(0.46, 0.6, noise(vx * 0.018 + 3.0) * 0.65 + noise(vx * 0.055) * 0.35);
				vec2 wob = vec2(sin(vx.y * 0.42 + clock * 1.4 + noise(vx * 0.12) * 6.0) * 2.2, 0.0) * px * unit;
				vec3 rf = vec3(0.0);
				for (int i = 0; i < 5; i++) {
					float f = float(i);
					float up = (8.0 + f * 17.0 + f * f * 6.0) * unit;
					vec3 c = textureLod(screen, uv - vec2(0.0, up * px.y) + wob * (0.4 + f * 0.3), 0.8 + f * 0.5).rgb;
					// only of what stands there: paint on the ground is no lamp
					float ground = texture(wet_map, (room - vec2(0.0, up / to_room.w) - wet_rect.xy) / wet_rect.zw).r;
					float hi = max(c.r, max(c.g, c.b));
					rf += c * smoothstep(0.25, 0.9, hi) * (0.2 + 0.8 * smoothstep(0.1, 0.45, hi - min(c.r, min(c.g, c.b)))) * (1.0 - 0.85 * ground) * (1.0 - f / 5.5);
				}
				float k = open * open * wet;
				add += rf * 1.05 * k * (0.35 + 1.0 * pud);
				shade = k * (0.05 + 0.26 * pud) * (1.0 - smoothstep(0.5, 0.9, min(here.r, min(here.g, here.b))));   // wet stone is darker, paint stays
			}
		}
		float sky = 1.0;
		for (int i = 0; i < roof_n; i++) {
			vec2 d = min(room - roofs[i].xy + vec2(0.0, 40.0), roofs[i].zw - room);
			sky *= 1.0 - smoothstep(-6.0, 6.0, min(d.x, d.y));
		}
		if (clouds * sky > 0.01) {
			// small enough that you nearly always see an edge go by: cool shade,
			// and the sun a little warmer in the gaps
			vec2 q = room * vec2(0.0052, 0.0074) + vec2(clock * 0.02, clock * 0.007);
			float c = noise(q) * 0.58 + noise(q * 2.3 + 7.0) * 0.28 + noise(q * 5.1 + 3.0) * 0.14;
			c = smoothstep(0.53, 0.63, c);
			shade = max(shade, c * clouds * sky);
			add += here * mix(vec3(0.10, 0.08, 0.03), vec3(0.0, 0.03, 0.09), c) * clouds * sky * 1.6;
		}
		if (rays * sky > 0.01) {
			float s = room.x * 0.9 + room.y * 0.42;                 // the way the sun leans
			float b = noise(vec2(s * 0.014, clock * 0.035)) * 0.6 + noise(vec2(s * 0.041 + 5.0, clock * 0.06)) * 0.4;
			b = smoothstep(0.5, 0.82, b) * (0.35 + 0.65 * noise(room * 0.012 - vec2(clock * 0.05, 0.0))) * rays * sky;
			// mostly sun on what it falls on, a little of it caught in the air
			add += (here * vec3(1.15, 1.0, 0.62) * 0.75 + haze_col * 0.16) * b;
		}
	}
	// what is bright already has no room left: it keeps its own colours and shapes
	add *= 1.0 - 0.94 * smoothstep(0.3, 0.92, max(here.r, max(here.g, here.b)));
	vec2 v = (uv - 0.5) * vec2(1.15, 1.0);
	float dark = 1.0 - (1.0 - edge * smoothstep(0.32, 0.86, length(v))) * (1.0 - shade);
	add += (hash(at + fract(clock) * 61.0) - 0.5) / 255.0;      // no bands in the soft light
	COLOR = vec4(max(add, vec3(0.0)) * (1.0 - dark), dark);
}
