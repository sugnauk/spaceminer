shader_type canvas_item;
render_mode unshaded;
// The place an outlaw is fought in (onfoot/duel_place.gd): a picture built and lit beforehand (art/voxel/pipeline/lairs).
// Its alpha says what stands up in it, and how far south: 255 is floor, 254 - n stands n * BAND south of the north edge.
// With `over` on, a quad laid over somebody draws again only what stands in front of them (red: how far south they are).
const float BAND = 3.0;
uniform sampler2D plate : filter_nearest, repeat_disable;
uniform sampler2D bare : filter_linear, repeat_disable;          // the same without what lies loose, from bare_box.xy, bare_box.zw big
uniform sampler2D plate_map : filter_linear, repeat_disable;     // r glows, g water, b loose
uniform sampler2D here : filter_linear, repeat_disable;          // a texel a tile: is it drawn there
uniform sampler2D trod : filter_nearest, repeat_disable;         // when and how hard each square was last trodden
uniform vec4 bare_box = vec4(0.0, 0.0, 1.0, 1.0);                // in shares of the picture
uniform vec4 trod_box = vec4(0.0, 0.0, 1.0, 1.0);                // in units from its corner
uniform bool wiped = false;                                      // no bare picture: what is trodden is smoothed over
uniform vec2 size = vec2(742.5, 643.9);
uniform vec2 corner = vec2(0.0);
uniform bool over = false;
uniform bool open_air = false;                                   // it runs out into the land instead of into the dark
uniform float heal = 1e9;                                        // s until what was trodden stands again
uniform float t = 0.0;
uniform float still = 0.0;
uniform float glow_k = 1.0;
uniform vec3 tone = vec3(1.0);
uniform float hush = 0.0;                                        // 0..1: the room steps back behind whoever fights in it
uniform int rings_n = 0;
uniform vec4 rings[12];                                          // where, how old 0..1, how hard
uniform int lamp_n = 0;
uniform vec4 lamps[8];                                           // where, radius, strength
uniform vec4 lamp_cols[8];
varying vec2 w;
varying float south;

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { w = VERTEX - corner; south = COLOR.r * 1024.0; }

float trodden(vec2 p) {
	vec2 uv = (p + 5.0 * vec2(noise(p / 7.0) - 0.5, noise(p / 7.0 + 40.0) - 0.5) - trod_box.xy) / trod_box.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) return 0.0;
	vec2 x = texture(trod, uv).rg;
	return x.g * (1.0 - smoothstep(heal * 0.5, heal, t - x.r + 3.0 * hash(floor(p / 0.75))));
}

void fragment() {
	vec2 uv = w / size;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) discard;
	vec2 cell = floor(w / 1.5);
	float edge = min(min(w.x, size.x - w.x), w.y);
	float shown = texture(here, uv).r + (noise(cell / 6.0) - 0.5) * 0.35 + (hash(cell) - 0.5) * 0.12;
	if (open_air) shown = min(shown, edge / 60.0 + (noise(cell / 9.0) - 0.5) * 0.9);
	if (shown < 0.5) discard;
	ivec2 at = ivec2(uv * vec2(textureSize(plate, 0)));
	vec4 px = texelFetch(plate, at, 0);
	float hard = trodden(w);
	bool gone = hard > 0.12 + 0.75 * hash(floor(w / 0.75) + 7.0);
	if (over) {
		if (gone && !wiped || px.a > 0.998 || (254.0 - px.a * 255.0 + 0.5) * BAND < south) discard;
	}
	vec4 m = texture(plate_map, uv);
	vec3 col = px.rgb;
	if (m.g > 0.5 && px.a > 0.998) {
		vec2 push = vec2(0.0);
		float crest = 0.0;
		for (int i = 0; i < rings_n; i++) {
			vec2 d = w - rings[i].xy;
			float r = length(d * vec2(1.0, 1.12)), old = rings[i].z;
			float x = r - (4.0 + 55.0 * old * sqrt(rings[i].w));
			float k = min(rings[i].w, 1.3) * (1.0 - old) * exp(-x * x / 24.0);
			push += d / max(r, 1.0) * sin(x * 0.8) * k * 4.0;
			crest += k * max(0.0, cos(x * 0.8));
		}
		float swell = noise(cell / 9.0 + vec2(t * 0.35, -t * 0.22)) - 0.5;
		push += (1.0 - still) * vec2(swell, 0.6 * swell) * 1.6;
		col = texture(plate, uv + push / size).rgb;
		col += (0.10 + 0.5 * col) * (0.55 * crest + (1.0 - still) * 0.35 * smoothstep(0.28, 0.42, swell));
	}
	if (gone && hard > 0.0) {
		if (wiped) {
			vec3 s = vec3(0.0);
			for (int i = 0; i < 6; i++) {
				float a = float(i) * 1.047 + 0.4;
				s += texture(plate, uv + vec2(cos(a), sin(a)) * (2.5 + 2.0 * float(i & 1)) / size).rgb;
			}
			col = mix(col, s / 6.0 * (0.90 + 0.10 * hash(cell)), 0.85);
		} else {
			vec2 b = (uv - bare_box.xy) / bare_box.zw;
			if (b.x > 0.0 && b.y > 0.0 && b.x < 1.0 && b.y < 1.0) col = texture(bare, b).rgb;
		}
	}
	float g = clamp(m.r * 1.3, 0.0, 1.0);
	float beat = 0.5 + 0.5 * sin(t * (1.6 + 2.2 * hash(floor(w / 26.0))) + 40.0 * noise(w / 22.0));
	vec3 base = col;
	col *= mix(tone, vec3(glow_k * mix(1.0, 0.86 + 0.26 * beat, 1.0 - still)), g);
	for (int i = 0; i < lamp_n; i++) {
		float k = max(0.0, 1.0 - length((w - lamps[i].xy) * vec2(1.0, 1.15)) / lamps[i].z);
		col += base * lamp_cols[i].rgb * lamps[i].w * k * k * 0.32;
	}
	if (!open_air) col *= smoothstep(0.0, 70.0, edge) * smoothstep(0.0, 40.0, size.y - w.y);
	float grey = dot(col, vec3(0.3, 0.55, 0.15));
	vec3 back = mix(vec3(grey), col, 0.55);                      // less colour, and its bright bits held down
	back = back * 0.80 / (1.0 + 1.1 * dot(back, vec3(0.3, 0.55, 0.15)));
	COLOR = vec4(mix(col, back, hush), 1.0);
}
