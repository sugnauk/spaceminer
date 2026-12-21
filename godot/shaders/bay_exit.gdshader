shader_type canvas_item;
render_mode unshaded;
// Hangar launches and dockings (stations/bay_exit.gd, stations/bay_dock.gd):
// the run out of your bay, or in from space onto its pad, from a chase camera
// behind the ship (yaw = PI: looking into the bay from outside). A real perspective camera, ray-cast per pixel:
// the bay (deck plates, wall panels and ribs, ceiling light strips, the guide
// lights chasing toward the door), the door frame face with hazard stripes and
// amber beacons, the short doorway passage with the atmosphere shield across
// it, and open space with stars and the system's planet beyond. From outside
// (docking): the station's outer face round the door, its lead-in lights
// chasing toward the opening, the bay seen through the shield, and the
// landing pad marked on the deck.
//
// Units: the door opening is 2 wide (x -1..1) and 1 tall (y -0.5..0.5); the
// frame face is at z = 0, the doorway runs to z = DOOR_D, space beyond.
// x right, y up, z forward (out of the bay).

uniform vec2 view_size = vec2(1920.0, 1080.0);
uniform vec3 cam = vec3(0.0, 0.2, -6.0);
uniform float pitch = 0.1;           // radians, nose down
uniform float bank = 0.0;            // roll, radians
uniform float fov = 1.0;             // vertical field of view, radians
uniform float time = 0.0;
uniform vec3 bay_hi = vec3(1.45, 1.0, 0.0);     // bay half width, ceiling, (unused)
uniform float bay_floor = -0.62;
uniform float bay_len = 40.0;        // how far back the bay runs
uniform vec2 open_half = vec2(1.0, 0.5);
uniform float door_d = 0.7;
uniform float shield_z = 0.35;
uniform float shield = 1.0;          // shield strength (0 off .. 1 up)
uniform float ripple = -1.0;         // 0..1 while the hull crosses it
uniform vec3 ship_p = vec3(0.0, -0.2, -3.0);    // engine light
uniform float thrust = 0.5;
uniform vec4 livery : source_color = vec4(0.88, 0.51, 0.23, 1.0);
uniform vec4 lamp : source_color = vec4(0.75, 0.88, 1.0, 1.0);
uniform vec2 target_half = vec2(0.24, 0.17);    // the lined-up box on the shield
uniform float lined = 0.0;           // 0..1 how lined up you are (box colour)
uniform float show_target = 1.0;
uniform float rush = 0.0;            // star streaks once you're out
uniform vec3 planet_dir = vec3(-0.55, -0.35, 1.0);
uniform vec4 planet_col : source_color = vec4(0.35, 0.55, 0.8, 1.0);
uniform float seed = 3.0;
uniform float yaw = 0.0;             // 0: looking out of the bay (+z); PI: looking in (-z)
uniform float chase = 1.0;           // deck guide lights run toward +z (1) or the back (-1)
uniform float eng_back = -1.0;       // the engines sit at this side (z sign) of ship_p
uniform vec2 face_half = vec2(5.4, 3.0);        // the outer face's extent round the door (x, top)
uniform vec3 pad = vec3(0.0, -6.0, -1.0);       // landing pad on the deck: x, z, radius (radius < 0: none)

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float hash3(vec3 p) {
	return hash(p.xy + p.z * 17.13);
}

vec3 space(vec3 d) {
	vec3 col = vec3(0.004, 0.007, 0.016);
	// soft nebula band
	float n = sin(d.x * 3.1 + seed) * sin(d.y * 2.3 - seed * 0.7) + sin((d.x + d.y) * 5.7 + seed * 1.3) * 0.4;
	col += vec3(0.06, 0.035, 0.09) * smoothstep(0.2, 1.3, n) * 0.6;
	// stars on a direction grid, streaked along z when rushing
	vec3 sd = d / max(abs(d.z), 0.2);
	vec2 g = sd.xy * 90.0;
	vec2 cell = floor(g);
	vec2 f = fract(g) - 0.5;
	float h = hash(cell + seed);
	if (h > 0.86) {
		vec2 off = vec2(hash(cell + 3.1), hash(cell + 7.7)) - 0.5;
		vec2 q = f - off * 0.6;
		vec2 dir = normalize(sd.xy + 1e-4);
		float along = dot(q, dir);
		float across = dot(q, vec2(-dir.y, dir.x));
		float len = 0.06 + rush * 0.9 * length(sd.xy);
		float s = exp(-across * across * 900.0) * exp(-max(abs(along) - len, 0.0) * max(abs(along) - len, 0.0) * 900.0);
		col += vec3(0.85, 0.9, 1.0) * s * (h - 0.86) * 9.0;
	}
	// the planet: a lit sphere with soft cloud bands
	vec3 pd = normalize(planet_dir);
	float a = acos(clamp(dot(d, pd), -1.0, 1.0));
	float r = 0.32;
	if (a < r) {
		float u = a / r;
		vec3 side = normalize(d - pd * dot(d, pd) + 1e-5);
		vec3 nrm = normalize(side * u - pd * sqrt(max(1.0 - u * u, 0.0)));
		float lit = clamp(dot(nrm, normalize(vec3(0.75, 0.45, -0.5))), 0.0, 1.0);
		float lat = nrm.y;
		float band = 0.82 + 0.18 * sin(lat * 26.0 + sin(nrm.x * 7.0 + seed) * 1.5);
		col = planet_col.rgb * (0.04 + lit * 1.1) * band;
		col += vec3(0.3, 0.5, 0.8) * pow(u, 6.0) * 0.35 * (0.3 + lit);
	} else {
		col += planet_col.rgb * 0.22 * exp(-(a - r) * 22.0);
	}
	return col;
}

// Light from the ship's engines and the bay lamps on a surface point.
vec3 light_at(vec3 p, vec3 n) {
	vec3 l = vec3(0.0);
	vec3 e = ship_p + vec3(0.0, 0.0, 0.4 * eng_back);
	vec3 to = e - p;
	float dd = dot(to, to);
	l += vec3(1.0, 0.6, 0.3) * thrust * 0.55 * max(dot(n, normalize(to)), 0.0) / (1.0 + dd * 2.5);
	// space light spilling in through the opening
	vec3 to2 = vec3(0.0, 0.0, door_d) - p;
	l += vec3(0.25, 0.45, 0.8) * shield * 0.35 * max(dot(n, normalize(to2)), 0.0) / (1.0 + dot(to2, to2) * 0.08);
	return l;
}

vec3 metal(vec3 p, vec3 n, vec2 uv, float base) {
	// panels with seams
	vec2 pp = uv * vec2(2.2, 2.2);
	vec2 f = abs(fract(pp) - 0.5);
	float seam = smoothstep(0.47, 0.5, max(f.x, f.y));
	float tone = 0.8 + 0.2 * hash(floor(pp) + seed);
	vec3 c = vec3(0.16, 0.18, 0.21) * base * tone * (1.0 - seam * 0.6);
	return c;
}

vec3 shade_bay(vec3 p, vec3 n, float dist) {
	vec3 c;
	vec3 amb = vec3(0.18, 0.2, 0.24);
	float rib = smoothstep(0.08, 0.0, abs(fract(p.z / 3.0) - 0.5) - 0.42);   // a rib band every 3 units
	if (n.y > 0.5) {
		// deck: plates, lane edges, centre line, chasing guide lights
		c = metal(p, n, vec2(p.x, p.z), 1.15);
		float edge = smoothstep(0.03, 0.0, abs(abs(p.x) - open_half.x * 0.92));
		c = mix(c, vec3(0.9, 0.75, 0.2) * 0.6, edge * 0.7);
		float dash = step(0.5, fract(p.z * 1.2)) * smoothstep(0.03, 0.0, abs(p.x));
		c = mix(c, vec3(0.95, 0.8, 0.3) * 0.7, dash * 0.6);
		// guide lights: two rows, a pulse running toward the door
		vec2 gl = vec2(abs(p.x) - open_half.x * 0.78, fract(p.z * 0.8) - 0.5);
		float dot_ = exp(-dot(gl, gl) * 2500.0);
		float run_ = 0.35 + 0.65 * pow(0.5 + 0.5 * sin(p.z * 1.6 - chase * time * 7.0), 6.0);
		c += vec3(0.3, 1.0, 0.6) * dot_ * run_ * 2.5;
		if (pad.z > 0.0) {
			// the landing pad: a ring, a cross and corner chevrons, amber until you're over it
			vec2 pq = vec2(p.x - pad.x, p.z - pad.y);
			float pr = length(pq);
			vec3 pc = mix(vec3(1.0, 0.72, 0.22), vec3(0.35, 1.0, 0.55), lined);
			c = mix(c, vec3(0.05, 0.06, 0.07), smoothstep(pad.z * 1.08, pad.z, pr) * 0.6);
			float ring = smoothstep(0.035, 0.0, abs(pr - pad.z)) + smoothstep(0.02, 0.0, abs(pr - pad.z * 0.62)) * 0.6;
			float cross_ = smoothstep(0.025, 0.0, min(abs(pq.x), abs(pq.y))) * step(pr, pad.z * 0.45);
			float pulse = 0.6 + 0.4 * sin(time * 5.0);
			c += pc * (ring + cross_ * 0.7) * 1.6 * pulse;
		}
	} else if (n.y < -0.5) {
		// ceiling: dark, two light strips
		c = metal(p, n, vec2(p.x, p.z), 0.6);
		float strip = smoothstep(0.05, 0.0, abs(abs(p.x) - bay_hi.x * 0.62));
		c += lamp.rgb * strip * 1.6;
	} else {
		// walls: panels, ribs, livery band, lamps on the ribs
		c = metal(p, n, vec2(p.z, p.y), 1.0);
		float band = smoothstep(0.02, 0.0, abs(p.y - 0.42) - 0.05);
		c = mix(c, livery.rgb * 0.55, band);
		c *= 1.0 - rib * 0.45;
		vec2 lp = vec2((fract(p.z / 3.0) - 0.5) * 3.0, p.y - 0.72);
		c += lamp.rgb * exp(-dot(lp, lp) * 180.0) * 1.4;
		float low = smoothstep(0.04, 0.0, abs(p.y - bay_floor - 0.06));
		c += vec3(0.3, 1.0, 0.6) * low * 0.5;
	}
	c = c * (amb + light_at(p, n) * 3.0) * 3.0 + c * 0.0;
	// emissive stays bright: re-add a little of the raw colour
	return c;
}

vec3 shade_frame(vec3 p) {
	// the door frame face around the opening, seen from inside the bay
	vec2 q = p.xy;
	vec2 dd = max(abs(q) - open_half, 0.0);
	float edge = length(dd);
	vec3 c = metal(p, vec3(0.0, 0.0, -1.0), q, 0.95);
	if (edge < 0.16) {
		float stripe = step(0.5, fract((q.x + q.y) * 6.0));
		c = mix(vec3(0.95, 0.72, 0.15) * 0.75, vec3(0.03), stripe);
	}
	c = c * (vec3(0.2, 0.22, 0.26) + light_at(p, vec3(0.0, 0.0, -1.0)) * 3.0) * 3.0;
	// livery header plate
	if (q.y > open_half.y + 0.22 && q.y < open_half.y + 0.3 && abs(q.x) < 0.55)
		c = mix(c, livery.rgb * (0.55 + 0.25 * step(0.5, fract(q.x * 5.0))), 0.85);
	return c;
}

vec3 shade_doorway(vec3 p, vec3 n) {
	// the doorway's inner walls: dark metal with slat grooves and a lit lip
	vec2 uv = abs(n.x) > 0.5 ? vec2(p.z, p.y) : vec2(p.x, p.z);
	vec3 c = metal(p, n, uv * 2.0, 0.7);
	float groove = smoothstep(0.02, 0.0, abs(fract(p.z / door_d * 3.0) - 0.5) - 0.44);
	c *= 1.0 - groove * 0.5;
	c = c * (vec3(0.2, 0.22, 0.26) + light_at(p, n) * 3.0) * 3.0;
	float lip = smoothstep(0.04, 0.0, abs(p.z - door_d + 0.02));
	c += vec3(0.35, 0.8, 1.0) * lip * shield * 0.8;
	return c;
}

// Glow of a point light seen along the ray.
float glow(vec3 o, vec3 d, vec3 c, float k) {
	vec3 w = c - o;
	float t = max(dot(w, d), 0.0);
	vec3 q = w - d * t;
	return exp(-dot(q, q) * k) * step(0.0, dot(w, d));
}

vec3 shield_at(vec3 p) {
	float sh = 0.5 + 0.5 * sin(p.x * 23.0 + time * 2.3) * sin(p.y * 31.0 - time * 1.7);
	vec3 c = vec3(0.35, 0.8, 1.0) * (0.10 + 0.08 * sh) * shield;
	// hex shimmer
	vec2 h = p.xy * vec2(9.0, 10.4);
	vec2 a = fract(h) - 0.5;
	float hx = smoothstep(0.46, 0.5, max(abs(a.x), abs(a.y)));
	c += vec3(0.4, 0.9, 1.0) * hx * 0.12 * shield;
	if (ripple >= 0.0) {
		float r = length(p.xy - ship_p.xy);
		float w = ripple * 2.2;
		c += vec3(0.6, 0.95, 1.0) * exp(-(r - w) * (r - w) * 30.0) * (1.0 - ripple) * 1.6;
	}
	// the lined-up box: where the ship needs to be
	if (show_target > 0.5) {
		vec2 b = abs(p.xy) - target_half;
		float box = smoothstep(0.012, 0.0, abs(max(b.x, b.y)));
		vec2 cb = abs(p.xy) - target_half + 0.06;
		float corner = step(0.0, cb.x) * step(0.0, cb.y);
		vec3 tc = mix(vec3(1.0, 0.75, 0.25), vec3(0.35, 1.0, 0.55), lined);
		c += tc * box * corner * 2.0;
	}
	return c;
}

// The station's outer face round the door, seen from space while docking.
vec3 shade_hull(vec3 p) {
	vec2 q = p.xy;
	vec3 n = vec3(0.0, 0.0, 1.0);
	vec3 c = metal(p, n, q * 0.45, 0.95);
	float band = smoothstep(0.03, 0.0, abs(fract(q.y * 0.6 + 0.3) - 0.5) - 0.46);
	c *= 1.0 - band * 0.45;
	vec2 dd = max(abs(q) - open_half, 0.0);
	float edge = length(dd);
	if (edge < 0.2) {
		float stripe = step(0.5, fract((q.x + q.y) * 6.0));
		c = mix(vec3(0.95, 0.72, 0.15) * 0.75, vec3(0.03), stripe);
	}
	if (abs(q.y - open_half.y - 0.5) < 0.09 && abs(q.x) < 2.2)
		c = mix(c, livery.rgb * (0.55 + 0.25 * step(0.5, fract(q.x * 3.0))), 0.85);
	// rim at the face's edges
	float rim = smoothstep(0.08, 0.0, min(face_half.x - abs(q.x), face_half.y - q.y));
	c *= 1.0 - rim * 0.5;
	c = c * (vec3(0.17, 0.19, 0.23) + light_at(p, n) * 3.0) * 3.0;
	// lit windows away from the door
	vec2 w = vec2(q.x * 2.2, q.y * 1.6);
	vec2 wc = floor(w);
	vec2 wf = abs(fract(w) - 0.5);
	if ((abs(q.x) > open_half.x + 0.7 || q.y > open_half.y + 0.75) && hash(wc + seed) > 0.78 && wf.x < 0.3 && wf.y < 0.12)
		c += lamp.rgb * 0.32 * (0.5 + 0.5 * hash(wc + 1.7));
	// lead-in lights: rows above and below the door, chasing in toward it
	for (int i = 0; i < 2; i++) {
		float ly = i == 0 ? -open_half.y - 0.28 : open_half.y + 0.24;
		float ax = abs(q.x);
		if (ax > open_half.x + 0.15) {
			vec2 lp = vec2(fract(ax * 1.6) - 0.5, (q.y - ly) * 1.6);
			float dot_ = exp(-dot(lp, lp) * 260.0);
			float run_ = 0.25 + 0.75 * pow(0.5 + 0.5 * sin(ax * 2.2 + time * 8.0), 8.0);
			c += vec3(0.3, 1.0, 0.6) * dot_ * run_ * 2.2;
		}
	}
	// red marker lights on the face's corners
	vec2 cq = vec2(face_half.x - abs(q.x) - 0.15, face_half.y - q.y - 0.15);
	c += vec3(1.0, 0.2, 0.15) * exp(-dot(cq, cq) * 300.0) * (0.5 + 0.5 * step(0.5, fract(time * 0.8))) * 2.0;
	return c;
}

// The bay (camera or ray inside it, z < 0): walls, deck, ceiling, back wall;
// or, heading out, the frame face round the door. Returns true when it hit;
// otherwise o moves to the door plane (z = 0).
bool in_bay(inout vec3 o, vec3 d, inout vec3 col, inout float fog) {
	float tx = ((d.x > 0.0 ? bay_hi.x : -bay_hi.x) - o.x) / d.x;
	float ty = ((d.y > 0.0 ? bay_hi.y : bay_floor) - o.y) / d.y;
	float tb = d.z < 0.0 ? (-bay_len - o.z) / d.z : 1e9;
	float tz = d.z > 0.0 ? (0.0 - o.z) / d.z : 1e9;
	float tw = min(min(tx, ty), tb);
	if (tw < tz) {
		vec3 p = o + d * tw;
		if (tb < min(tx, ty)) {
			col = metal(p, vec3(0.0, 0.0, 1.0), p.xy, 0.8) * (vec3(0.2, 0.22, 0.26) + light_at(p, vec3(0.0, 0.0, 1.0)) * 3.0) * 3.0;
		} else {
			vec3 n = tx < ty ? vec3(-sign(d.x), 0.0, 0.0) : vec3(0.0, -sign(d.y), 0.0);
			col = shade_bay(p, n, tw);
		}
		fog += tw;
		return true;
	}
	vec3 p = o + d * tz;
	fog += tz;
	if (abs(p.x) > open_half.x || abs(p.y) > open_half.y) {
		col = shade_frame(p);
		return true;
	}
	o = p;
	return false;
}

// The doorway passage (0 <= z <= door_d), either way, with the shield across
// it. Returns true when it hit a wall; otherwise o moves to the end it leaves by.
bool in_doorway(inout vec3 o, vec3 d, inout vec3 col, inout vec3 add, inout float fog) {
	float tx = ((d.x > 0.0 ? open_half.x : -open_half.x) - o.x) / d.x;
	float ty = ((d.y > 0.0 ? open_half.y : -open_half.y) - o.y) / d.y;
	float tz = d.z > 0.0 ? (door_d - o.z) / d.z : (d.z < 0.0 ? (0.0 - o.z) / d.z : 1e9);
	float ts = abs(d.z) > 1e-5 ? (shield_z - o.z) / d.z : -1.0;
	float tw = min(tx, ty);
	if (ts > 0.0 && ts < min(tw, tz))
		add += shield_at(o + d * ts);
	if (tw < tz) {
		vec3 p = o + d * tw;
		vec3 n = tx < ty ? vec3(-sign(d.x), 0.0, 0.0) : vec3(0.0, -sign(d.y), 0.0);
		col = shade_doorway(p, n);
		fog += tw;
		return true;
	}
	o = o + d * tz;
	o.z += d.z > 0.0 ? 1e-4 : -1e-4;
	fog += tz;
	return false;
}

void fragment() {
	float aspect = view_size.x / view_size.y;
	float tf = tan(fov * 0.5);
	vec3 d = normalize(vec3((UV.x - 0.5) * 2.0 * aspect * tf, (0.5 - UV.y) * 2.0 * tf, 1.0));
	// pitch (nose down), bank, then yaw about y
	float cp = cos(pitch), sp = sin(pitch);
	d = vec3(d.x, d.y * cp - d.z * sp, d.y * sp + d.z * cp);
	float cb = cos(bank), sb = sin(bank);
	d = vec3(d.x * cb - d.y * sb, d.x * sb + d.y * cb, d.z);
	float cy = cos(yaw), sy = sin(yaw);
	d = vec3(d.x * cy + d.z * sy, d.y, -d.x * sy + d.z * cy);
	vec3 o = cam;
	vec3 col = vec3(0.0);
	vec3 add = vec3(0.0);
	float fog = 0.0;
	bool done = false;
	// 0. outside, looking at the station: its face, or in through the door
	if (o.z > door_d) {
		if (d.z < 0.0) {
			float t = (door_d - o.z) / d.z;
			vec3 p = o + d * t;
			if (abs(p.x) <= open_half.x && abs(p.y) <= open_half.y) {
				o = p;
				o.z -= 1e-4;
				fog += t * 0.15;
			} else if (abs(p.x) < face_half.x && p.y < face_half.y) {
				col = shade_hull(p);
				fog += t * 0.3;
				done = true;
			}
		}
	}
	// 1. inside the bay
	if (!done && o.z < 0.0)
		done = in_bay(o, d, col, fog);
	// 2. the doorway passage, with the shield across it
	if (!done && o.z >= 0.0 && o.z <= door_d) {
		done = in_doorway(o, d, col, add, fog);
		// 2b. in through it from outside: on into the bay
		if (!done && o.z < 0.0)
			done = in_bay(o, d, col, fog);
	}
	// 3. open space
	if (!done) {
		col = space(d);
	} else {
		col = mix(col, vec3(0.01, 0.012, 0.02), 1.0 - exp(-fog * 0.045));
	}
	// beacons: amber, turning, on the frame's top corners
	float spin = 0.5 + 0.5 * sin(time * 6.0);
	for (int i = 0; i < 2; i++) {
		float sx = i == 0 ? -1.0 : 1.0;
		vec3 bc = vec3(sx * (open_half.x + 0.14), open_half.y + 0.12, cam.z > door_d ? door_d + 0.02 : -0.02);
		add += vec3(1.0, 0.65, 0.2) * glow(cam, d, bc, 900.0) * (0.6 + 0.8 * (i == 0 ? spin : 1.0 - spin));
	}
	add += vec3(1.0, 0.55, 0.25) * glow(cam, d, ship_p + vec3(0.0, 0.0, 0.35 * eng_back), 260.0) * thrust * 0.5;
	COLOR = vec4(col + add, 1.0);
}
