shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// A night sky under a clear skin: laid over a limb (art/voxel.gd put_limb(), while
// `starry` is set) right after voxel.gdshader has drawn it, on the cells whose colour
// asks for it (voxlib.py NIGHT). A shader of its own, so that the one everything is
// drawn with stays small: this is only built when the Old Ram is on the screen.
// The way to the voxel under a pixel is the limb's part of voxel.gdshader: keep them alike.

uniform sampler2D palette : filter_nearest;
uniform sampler2D limbs : filter_nearest;
uniform float view_tan = 0.0;

varying vec4 vcol;

void vertex() {
	vcol = COLOR;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// A night sky under a clear skin (the Old Ram's back): stars at four depths, each
// further one sliding more as the body turns under you, and lit gas behind them.
// uv: the place on the skin in voxels; slide: how far the look goes along the skin
// for each voxel it goes down.
float soft_hash(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 night_sky(vec2 uv, vec2 slide, float seed) {
	vec2 far = floor(uv + slide * 46.0) + seed;
	float gas = soft_hash(far / 34.0) * 0.6 + soft_hash(far / 13.0 + 7.0) * 0.4;
	float veil = smoothstep(0.42, 0.78, gas);
	vec3 col = mix(vec3(0.006, 0.012, 0.045), mix(vec3(0.05, 0.10, 0.34), vec3(0.15, 0.08, 0.32), smoothstep(0.35, 0.8, soft_hash(far / 52.0 + 3.0))), veil);
	col += vec3(0.0, 0.10, 0.13) * smoothstep(0.55, 0.9, soft_hash(far / 24.0 + 11.0));
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		float g = 9.0 - fi * 1.5;                          // further off they are smaller and closer together
		vec2 p = floor(uv + slide * (2.0 + 5.0 * fi + 3.5 * fi * fi)) + seed + fi * 37.0;
		p.x += floor(hash(vec2(floor(p.y / g), 4.0 + fi)) * g);              // no row lines up with the next
		vec2 id = floor(p / g);
		float big = hash(id + 3.1);
		if (big > 0.50 + 0.07 * fi + 0.32 * veil) continue;                   // more of them where the gas is
		bool great = i < 2 && big < 0.21 - 0.10 * fi;        // a few near ones, with rays
		float edge = great ? 3.0 : 0.0;
		vec2 d = abs(p - ceil(id * g) - floor(edge + vec2(hash(id + 5.7), hash(id + 9.3)) * (g - 2.0 * edge)));
		float far_k = (1.0 - 0.21 * fi) * (great ? 1.0 : 0.35 + 0.75 * hash(id + 6.6));
		float lum = d.x + d.y < 0.5 ? 1.0 : 0.0;
		if (great) {
			float r = big < 0.07 ? 3.5 : 1.5;
			lum = max(d.x, d.y) < r * 0.45 ? 1.0 : min(d.x, d.y) < 0.5 && max(d.x, d.y) < r ? 0.6 : 0.0;
		}
		float beat = 0.8 + 0.2 * sin(TIME * (0.8 + 2.0 * hash(id)) + 40.0 * hash(id + 1.0));
		vec3 hue = mix(vec3(0.42, 0.62, 1.0), vec3(1.0, 0.98, 0.95), hash(id + 2.0) * far_k + 0.15);
		col += hue * lum * far_k * beat * 1.25;
	}
	return col;
}

// material of voxel q of the model (0 = empty). size: as in voxel.gdshader cell()
int vox(sampler2D tex, ivec3 q, ivec4 size) {
	if (q.x < 0 || q.y < 0 || q.x >= size.x || q.y >= size.y) return 0;
	int x = q.x + size.x * (size.z + q.z);
	vec4 d = texelFetch(tex, x < size.w ? ivec2(x, q.y) : ivec2(x - size.w, q.y + size.y), 0);
	return d.a > 0.5 ? int(d.r * 255.0 + 0.5) : 0;
}

void fragment() {
	float k = view_tan;
	if (k < 1e-3) discard;
	ivec2 tsize = textureSize(TEXTURE, 0);
	int row = int(vcol.b * 255.0 + 0.5) - 1;
	vec4 l0 = texelFetch(limbs, ivec2(0, row), 0);
	vec4 ta = texelFetch(limbs, ivec2(1, row), 0);
	vec4 tb = texelFetch(limbs, ivec2(2, row), 0);
	vec4 tc = texelFetch(limbs, ivec2(3, row), 0);
	mat3 turn = transpose(mat3(ta.xyz, tb.xyz, tc.xyz));      // the box it turns in back to its model
	vec3 shift = vec3(ta.w, tb.w, tc.w);
	float zmax = max(l0.x, 1.0);
	int depth = int(l0.y + 0.5) % 1000;
	ivec2 lcut = ivec2(l0.zw);
	ivec4 size = ivec4(tsize, 1, 1 << 20);
	vec4 corner = texelFetch(TEXTURE, ivec2(0), 0);
	float book = corner.a;
	if (corner.a > 0.99 && corner.g + corner.b < 0.001) {     // packed (art/packed_tex.gd)
		size = ivec4(tsize.x / (4 + depth), tsize.y, 4, 1 << 20);
		if (tsize.x % (4 + depth) != 0) {     // in two rows
			int cols = (5 + depth) / 2;
			size = ivec4(tsize.x / cols, tsize.y / 2, 4, 0);
			size.w = size.x * cols;
		}
		book = texelFetch(TEXTURE, ivec2(3, 0), 0).r;
	} else size.x = tsize.x / (1 + depth);

	vec2 p0 = UV * vec2(tsize);
	vec2 dir = vec2(0.0, -1.0);
	vec2 a = p0 - dir * zmax * k;
	vec3 o = turn * vec3(a, zmax) + shift;
	vec3 r = turn * vec3(dir, -1.0 / k);
	vec3 iv = 1.0 / mix(r, vec3(1e-5), lessThan(abs(r), vec3(1e-5)));
	vec3 u0 = -o * iv;
	vec3 u1 = (vec3(vec2(size.xy), float(depth)) - o) * iv;
	vec3 lo = min(u0, u1);
	vec3 hi = max(u0, u1);
	float t0 = max(max(max(lo.x, lo.y), lo.z) - 1.5, 0.0);
	float t1 = min(min(min(hi.x, hi.y), hi.z) + 1.5, zmax * k);
	if (t1 <= t0) discard;
	a += dir * t0;
	float ztop = zmax - t0 / k;
	float len = t1 - t0;
	// the ray only ever goes north: a row of cells at a time
	ivec2 c = ivec2(floor(a));
	float next = a.y - float(c.y);
	float t = 0.0;
	int mat = 0;
	bool side = false;
	vec2 hp = p0;
	float hz = 0.0;
	for (int i = 0; i < 320; i++) {
		float zin = ztop - t / k;
		float zout = ztop - min(next, len) / k;
		int z0 = int(floor(zin - 1e-4));
		int z1 = int(floor(max(zout, 0.0)));
		for (int zz = 0; zz < 4; zz++) {
			int z = z0 - zz;
			if (z < z1 || z < 0) break;
			if (z < lcut.x) continue;
			ivec3 q = ivec3(floor(turn * (vec3(vec2(c), float(z)) + 0.5) + shift));
			if (q.z < 0 || q.z >= depth || q.x >= lcut.y) continue;
			mat = vox(TEXTURE, q, size);
			if (mat > 0) {
				side = zz == 0 && i > 0;
				hz = side ? zin : min(float(z + 1), zin);
				hp = a + dir * (side ? t : (ztop - hz) * k);
				break;
			}
		}
		if (mat > 0 || next >= len) break;
		t = next;
		next += 1.0;
		c.y -= 1;
	}
	if (mat < 192 || mat >= 224 || texelFetch(palette, ivec2(mat, int(book * 255.0 + 0.5) * 2 + 1), 0).b < 0.5) discard;

	vec2 sn = side ? vec2(0.0, 1.0) : vec2(0.0);
	vec3 at = turn * vec3(hp - sn * 0.5, max(hz - (side ? 0.0 : 0.5), 0.0)) + shift;
	vec3 look = normalize(turn * vec3(0.0, -1.0, -1.0 / k));
	vec4 on = texelFetch(limbs, ivec2(4, row), 0);          // ram_body.gd round_(): where along a body it is, how high its middle line, 1
	vec2 uv = at.xy;                                        // a fin: flat
	vec2 slide = look.xy / max(abs(look.z), 0.4);
	if (on.w > 0.5) {                                       // a length of the body: one sky runs on through all of them
		vec4 wide = texelFetch(limbs, ivec2(5, row), 0);    // half as wide as it is at its rear and front end
		vec2 out_ = normalize(at.yz - vec2(float(size.y) * 0.5, on.y));
		uv = vec2(at.x + on.x, atan(out_.x, out_.y) * mix(wide.x, wide.y, at.x / float(size.x)));
		slide = vec2(look.x, dot(look.yz, vec2(out_.y, -out_.x))) / max(-dot(look.yz, out_), 0.4);
	}
	vec3 sky = night_sky(uv, slide * 0.8, 500.0);
	// over the hide as it is lit, which shows through at a little over half; and a hit
	// flashes over both alike
	float flash = (1.0 - vcol.a) * 1.2;
	COLOR = vec4(sky * (1.0 - flash) + vec3(1.0, 0.75, 0.45) * flash * 0.45, 0.45);
}
