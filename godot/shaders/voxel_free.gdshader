shader_type canvas_item;
render_mode unshaded, skip_vertex_transform;
// One voxel model seen from anywhere, in perspective: what the menus' 3D
// scenes are drawn with (src/ui/stage3d.gd). Unlike voxel.gdshader, which
// looks down on the game's flat world, each pixel's ray is taken into the
// model's own space and walked from voxel to voxel there, so a turned model
// keeps clean square voxels, with shade in its corners, cast shadows, and a
// rim of light in any colour.
//
// The model is a volume atlas: tiles of size.xy laid out cols to a row, the
// slice at height z in tile first + z (red: material, alpha: solid). Colours
// come from the same palette and tints as in voxel.gdshader.

#include "res://shaders/ship_pattern.gdshaderinc"

uniform sampler2D atlas : filter_nearest;
uniform sampler2D who : filter_nearest;         // same tiles: whose colours each voxel takes (red: tint column, green: a wardrobe one)
uniform bool mixed = false;                     // use it; else li and worn for all
uniform int li = 0;
uniform bool worn = false;
uniform ivec3 size = ivec3(1);
uniform int cols = 1;
uniform int first = 1;
uniform sampler2D palette : filter_nearest;
uniform sampler2D tints : filter_nearest;
uniform sampler2D coats : filter_nearest;       // ship paint, as in voxel.gdshader

uniform mat3 way = mat3(1.0);                   // model axes to the viewer's: right, up, towards you
uniform vec3 mid = vec3(0.0);                   // the model's point that stands in the middle
uniform float px = 4.0;                         // picture points to a voxel there
uniform float eye = 200.0;                      // how far away you are, voxels
uniform float focal = 0.0;                      // over 0: one of many models before the same eye (casino/seat.gd), this many points to a step one away;
uniform vec3 stand = vec3(0.0);                 // the eye then is here from the model's mid (right, up, towards you), voxels, and 0,0 straight ahead
uniform vec3 air = vec3(1.0);                   // the light it stands in

uniform vec3 key_dir = vec3(-0.45, 0.72, 0.62);
uniform vec3 key_col = vec3(1.32, 1.24, 1.10);
uniform vec3 fill_col = vec3(0.26, 0.31, 0.38);
uniform vec3 rim_dir = vec3(0.75, 0.25, -0.62);
uniform vec3 rim_col = vec3(0.35, 0.7, 0.9);
uniform float smooth_k = 0.5;                   // how round it is lit
uniform float flash = 0.0;
uniform vec4 ghost = vec4(0.0);                 // a hologram of this colour (alpha: how solid)
uniform float dim = 0.0;                        // 0..1 toward a dark shape

varying vec2 at;

void vertex() {
	at = VERTEX;
	VERTEX = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

int vox(ivec3 c) {
	if (any(lessThan(c, ivec3(0))) || any(greaterThanEqual(c, size))) return 0;
	int i = first + c.z;
	vec4 d = texelFetch(atlas, ivec2((i % cols) * size.x + c.x, (i / cols) * size.y + c.y), 0);
	int m = d.a > 0.5 ? int(d.r * 255.0 + 0.5) : 0;
	return m == 238 || m == 239 ? 0 : m;       // stand-ins (art/layers.gd)
}

float full(ivec3 c) {
	return vox(c) > 0 ? 1.0 : 0.0;
}

float hash(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void fragment() {
	// the ray, in the viewer's space and then the model's
	vec3 from = vec3(0.0, 0.0, eye);
	vec3 dir = normalize(vec3(at.x / px, -at.y / px, -eye));
	if (focal > 0.0) {
		from = stand;
		dir = normalize(vec3(at.x / focal, -at.y / focal, -1.0));
	}
	mat3 inv = transpose(way);
	vec3 o = inv * from + mid;
	vec3 r = normalize(inv * dir);
	r = mix(r, vec3(1e-5), lessThan(abs(r), vec3(1e-5)));
	vec3 iv = 1.0 / r;
	vec3 a = -o * iv;
	vec3 b = (vec3(size) - o) * iv;
	vec3 lo = min(a, b);
	vec3 hi = max(a, b);
	float t0 = max(max(lo.x, lo.y), max(lo.z, 0.0));
	float t1 = min(min(hi.x, hi.y), hi.z);
	if (t1 <= t0) discard;
	vec3 p = o + r * (t0 + 1e-3);
	ivec3 c = clamp(ivec3(floor(p)), ivec3(0), size - 1);
	vec3 stp = sign(r);
	vec3 del = abs(iv);
	vec3 nxt = ((vec3(c) + max(stp, 0.0)) - o) * iv;
	vec3 n = lo.x >= t0 - 1e-4 ? vec3(-stp.x, 0.0, 0.0) : lo.y >= t0 - 1e-4 ? vec3(0.0, -stp.y, 0.0) : vec3(0.0, 0.0, -stp.z);
	float t = t0;
	int m = 0;
	for (int i = 0; i < 480; i++) {
		m = vox(c);
		if (m > 0) break;
		if (nxt.x < nxt.y && nxt.x < nxt.z) { t = nxt.x; nxt.x += del.x; c.x += int(stp.x); n = vec3(-stp.x, 0.0, 0.0); }
		else if (nxt.y < nxt.z) { t = nxt.y; nxt.y += del.y; c.y += int(stp.y); n = vec3(0.0, -stp.y, 0.0); }
		else { t = nxt.z; nxt.z += del.z; c.z += int(stp.z); n = vec3(0.0, 0.0, -stp.z); }
		if (t > t1) break;
	}
	if (m == 0) discard;
	vec3 hit = o + r * t;

	// shade in the corners: the voxels round this face, blended across it
	ivec3 front = c + ivec3(round(n));
	ivec3 u = abs(n.x) > 0.5 ? ivec3(0, 1, 0) : ivec3(1, 0, 0);
	ivec3 w = abs(n.z) > 0.5 ? ivec3(0, 1, 0) : ivec3(0, 0, 1);
	vec2 f = clamp(vec2(dot(hit - vec3(c), vec3(u)), dot(hit - vec3(c), vec3(w))), 0.0, 1.0);
	float e0 = full(front - u), e1 = full(front + u), e2 = full(front - w), e3 = full(front + w);
	float k00 = max(full(front - u - w), e0 * e2), k10 = max(full(front + u - w), e1 * e2);
	float k01 = max(full(front - u + w), e0 * e3), k11 = max(full(front + u + w), e1 * e3);
	float ao = 1.0 - 0.21 * mix(mix(e0 + e2 + k00, e1 + e2 + k10, f.x), mix(e0 + e3 + k01, e1 + e3 + k11, f.x), f.y);
	// edges that stand clear catch the light
	vec2 g = min(f, 1.0 - f);
	float edge = 0.0;
	if (full(c + (f.x < 0.5 ? -u : u)) < 0.5) edge = max(edge, 1.0 - smoothstep(0.04, 0.16, g.x));
	if (full(c + (f.y < 0.5 ? -w : w)) < 0.5) edge = max(edge, 1.0 - smoothstep(0.04, 0.16, g.y));

	// which way the surface lies round here, so a barrel is lit as a round one
	vec3 away = vec3(0.0);
	for (int i = 0; i < 14; i++) {
		vec3 q = i < 6 ? vec3(i / 2 == 0 ? 1.0 : 0.0, i / 2 == 1 ? 1.0 : 0.0, i / 2 == 2 ? 1.0 : 0.0) * (i % 2 == 0 ? 2.0 : -2.0)
			: vec3(i % 2 == 0 ? 1.0 : -1.0, (i / 2) % 2 == 0 ? 1.0 : -1.0, i < 10 ? 1.0 : -1.0) * 2.0;
		away -= q * full(c + ivec3(q));
	}
	vec3 nm = dot(away, away) > 0.5 ? normalize(mix(n, normalize(away), smooth_k)) : n;
	vec3 nv = normalize(way * nm);

	// the colour, as voxel.gdshader has it
	int tl = li;
	bool person = worn;
	if (mixed) {
		int i = first + c.z;
		vec4 d = texelFetch(who, ivec2((i % cols) * size.x + c.x, (i / cols) * size.y + c.y), 0);
		tl = int(d.r * 255.0 + 0.5);
		person = d.g > 0.5;
	}
	int book = 0;
	if (m >= 192 && m < 224) {
		float cn = (first == 4 ? texelFetch(atlas, ivec2(3, 0), 0).r : texelFetch(atlas, ivec2(0), 0).a) * 255.0;     // 4: a packed atlas (art/packed_tex.gd)
		if (cn < 128.0) book = int(cn + 0.5) * 2;
	}
	vec4 row = texelFetch(palette, ivec2(m, book + 1), 0);
	float emit = row.r * 4.0;
	float metal = row.g;
	vec3 albedo = texelFetch(palette, ivec2(m, book), 0).rgb;
	if (m >= 240) {
		albedo = texelFetch(tints, ivec2(tl, 0), 0).rgb;
		float lum = dot(albedo, vec3(0.3, 0.55, 0.15));
		albedo = clamp(mix(vec3(lum), albedo, 1.8), 0.0, 1.0);
		emit = (m == 241 || m == 244) ? 0.4 : (m == 243 ? 0.8 : 0.1);
		metal = 0.5;
		if (li > 0 && !mixed) {                 // ore: its own light and shade, not a lamp's
			albedo *= 0.74;
			emit *= 0.4;
		}
	} else if (m == 3 || m == 4) {
		if (person) albedo = texelFetch(tints, ivec2(tl % 64, m == 4 ? 4 : 3), 0).rgb;
		else if (tl % 64 >= 48) albedo = texelFetch(tints, ivec2(tl % 64, m == 4 ? 1 : 0), 0).rgb;
	}
	if (!person && tl % 64 >= 48 && m < 240) {
		vec4 paint = texelFetch(tints, ivec2(tl % 64, 0), 0);
		if (paint.a < 0.998) {                  // a painted ship: the whole hull
			vec4 coat = texelFetch(coats, ivec2(m, 254 - int(paint.a * 255.0 + 0.5)), 0);
			if (coat.r > 0.1) {
				vec4 second = texelFetch(tints, ivec2(tl % 64, 1), 0);
				int pat = 255 - int(second.a * 255.0 + 0.5);
				if (coat.r > 0.6) paint = second;
				if (pat > 0) {                      // a rare colourway
					bool rim = false;
					if (pat == 4 || pat == 5) {
						// top edges that stand clear by a few voxels
						if (full(c + ivec3(0, 0, 1)) < 0.5) for (int i = 0; i < 4; i++) {
							ivec3 b = c + ivec3(i < 2 ? i * 2 - 1 : 0, i < 2 ? 0 : i * 2 - 5, 0);
							rim = rim || full(b) + full(b - ivec3(0, 0, 1)) + full(b - ivec3(0, 0, 3)) < 0.5;
						}
					}
					paint.rgb = ship_pattern(pat, tints, tl % 64, vec3(c) + 0.5, vec3(size), coat.r > 0.6, rim, 1.0 / max(px, 0.01), paint.rgb);
				}
				float s = coat.g * 255.0 / 128.0;
				albedo = mix(texelFetch(palette, ivec2(m, book), 0).rgb, mix(paint.rgb * min(s, 1.0), vec3(1.0), max(s - 1.0, 0.0) * 0.5), coat.b);
				metal = mix(metal, pat == 8 ? 0.75 : 0.15, coat.b);
			}
		}
	}
	albedo *= 0.96 + 0.08 * hash(vec3(c));

	// light: a warm key with a cast shadow, a cool fill from in front, a rim behind
	vec3 kd = normalize(key_dir);
	float key = max(dot(nv, kd), 0.0);
	float shade = 1.0;
	if (key > 0.0) {
		vec3 to = inv * kd;
		vec3 s = hit + n * 0.6 + to * 0.4;
		for (int i = 0; i < 26; i++) {
			s += to * (0.8 + 0.06 * float(i));
			if (vox(ivec3(floor(s))) > 0) { shade = mix(0.28, 0.75, float(i) / 26.0); break; }
		}
	}
	vec3 view = -dir;
	vec3 col = albedo * (fill_col * (0.75 + 0.5 * max(nv.z, 0.0)) * ao + key_col * key * shade * mix(1.0, ao, 0.6));
	float rim = pow(clamp(1.0 - dot(nv, view), 0.0, 1.0), 2.5) + max(dot(nv, normalize(rim_dir)), 0.0) * 0.9;
	col += rim_col * rim * (0.18 + 0.55 * albedo) * ao;
	vec3 h = normalize(kd + view);
	col += key_col * (0.10 + metal * 0.75) * pow(max(dot(nv, h), 0.0), mix(14.0, 34.0, metal)) * shade;
	// polished metal takes a little of the room: light above, dark below
	col += metal * mix(vec3(0.02, 0.03, 0.05), vec3(0.30, 0.38, 0.46), smoothstep(-0.2, 0.9, reflect(-view, nv).y)) * 0.35 * ao;
	col += (albedo * 0.35 + 0.05) * edge * (0.25 + 0.75 * key * shade);
	col = col * air + albedo * emit;
	col = col / (1.0 + max(max(col.r, max(col.g, col.b)) - 0.85, 0.0) * 0.55);      // bright parts keep their colour
	float alpha = 1.0;
	if (ghost.a > 0.0) {
		float lines = 0.72 + 0.28 * sin(at.y * 1.3 - TIME * 7.0);
		col = ghost.rgb * (0.30 + 0.75 * dot(albedo, vec3(0.33)) + 0.8 * rim + 0.6 * edge + 0.35 * key) * lines;
		alpha = ghost.a * (0.55 + 0.45 * clamp(rim + edge, 0.0, 1.0));
	}
	col = mix(col, vec3(1.0, 0.9, 0.7), flash);
	col = mix(col, vec3(0.03, 0.06, 0.09), dim);
	COLOR = vec4(col, alpha);
}
