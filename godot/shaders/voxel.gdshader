shader_type canvas_item;
render_mode unshaded;
// Beltbreaker voxel renderer. Draws a voxel object from its top-down data map
// (one texel per voxel column: R = height in voxels, G = material id, B = baked
// ambient occlusion, A = column present).
//
// The camera looks down at an angle (view_tan = tan of the angle from straight
// down; the game squashes the world vertically by cos of the same angle). Each
// pixel casts a ray through the height field with a 2D DDA, so columns show
// their front and side faces as well as their bevelled tops. Lighting: a warm
// sun with cast shadows, cool ambient, emissive materials and local lights.
// The texel <-> screen mapping comes from screen-space derivatives, so objects
// can spin while the sun and camera stay fixed.
//
// Two texture layouts:
//  * volume atlas (models): the data map followed by `depth` slices side by
//    side (slice texel R = material, A = solid). Rays test real voxel
//    occupancy, so overhangs, masts and wings show correctly. Flagged by
//    modulate g = 1.
//  * column map (asteroids, nuggets): A also encodes each column's bottom,
//    bottom = (1 - A) * 255 (A >= 0.5 = present), for convex rocks.
// Draw with the source region enlarged by a margin on every side (see
// voxel.gd) so tall columns can project outside the footprint. Per draw, the
// modulate colour carries: r = primary tint index / 255, g = secondary tint
// index / 255 (or 1 = volume atlas, 0.9 = one worn by a person: r is then a
// column of the wardrobe, wardrobe.gd), b = depth bound / 255, a = 1 - flash / 2.
// Volume atlases use r % 64 >= livery_from (48) as a livery slot (see voxel_world.gd) and
// r / 64 as the engine state (voxel.gd ENGINES_*: running, idle, off).
// Material 234 is the see-through water of a glass tank (fish_tank.gd).
// Materials 224..233 are liquids (liquid.gdshaderinc): they move and mirror.
// State 3 is energy (voxel.gd energy()): r % 64 is a slot on row 2 of the
// tints, the fire materials take that colour's ramp, the rest turns to
// hologram, and the flash channel is how much of the model has melted away.
// On a limb it is see-through light with scan lines (onfoot/arc_pairs.gd).

#include "res://shaders/liquid.gdshaderinc"
#include "res://shaders/ship_pattern.gdshaderinc"

uniform sampler2D palette : filter_nearest;     // 256 wide: colour; (emit/4, metal); then the same two rows for each book (book_row)
uniform sampler2D tints : filter_nearest;       // 64 x 9: mineral colours; livery trim; energy colours; wardrobe (2 rows); a patterned paint's other colours (4 rows)
uniform sampler2D coats : filter_nearest;       // ship paint: what a coat covers on each hull, a row a hull (art/voxel/pipeline/coats.py)
uniform sampler2D cloths : filter_nearest;      // capes and coat tails, a row each (onfoot/cloth.gd)
uniform sampler2D skins : filter_nearest;       // how the bent ones among them hang (art/bent.gd)
uniform sampler2D limbs : filter_nearest;       // parts of the giant beasts, posed any way round, a row each (art/limbs.gd)
uniform vec3 sun_dir = vec3(-0.55, -0.6, 0.58); // toward the sun; game axes (+y down)
uniform vec3 sun_col : source_color = vec3(1.0, 0.945, 0.84);   // #FFF1D6, shared with the planet
uniform float sun_power = 1.35;
uniform vec3 rim_col : source_color = vec3(1.0, 0.48, 0.2);     // #FF7A33 warm rim on sun-facing edges
uniform vec3 amb_col : source_color = vec3(0.102, 0.165, 0.302); // #1A2A4D cool fill
uniform vec3 fill_dir = vec3(0.25, 0.75, 0.6);   // camera-side fill so faces turned to the viewer read
uniform vec3 fill_col : source_color = vec3(0.42, 0.46, 0.56);
uniform vec3 rock_tint : source_color = vec3(1.0);   // planet tone for rock materials
uniform vec4 own_dark = vec4(0.0);              // your ship going dark (careers/lights_out.gd): where, half its length, seconds since
uniform vec2 own_way = vec2(1.0, 0.0);          // and where its bow points
uniform bool rock_beds = false;                 // asteroids (voxel_world.gd): finer voxels, wider strata
uniform float voxel_world = 1.5;                // world units per voxel
uniform int livery_from = 48;                    // first livery slot (a layer with no minerals can lower it)
uniform float view_tan = 0.0;                   // tan(view angle from straight down)
uniform float bands = 6.0;                      // light quantisation (pixel-art banding)
uniform float grain = 0.12;                     // per-voxel albedo jitter
uniform int light_count = 0;
uniform vec4 light_pos[12];                     // xy world, z height above plane, w radius
uniform vec4 light_col[12];                     // rgb, a intensity
// v0.29 planet surfaces (src/planets/terrain.gd). Terrain materials in
// strata_lo..strata_hi show layered rock (rock1-4) on their side faces
// below a thin lip of the top material, and a chunk bake keeps only hits
// inside hit_clip (texels: x0, y0, x1, y1) so neighbouring chunks that
// overlap on screen never draw each other's ground twice. Off by default.
uniform int strata_lo = 999;
uniform int strata_hi = -1;
uniform float strata_lip = 1.5;
// Capitals: terrace walls (terrain side faces) drawn as a row of ordinary
// houses (house_front). facade: 0 none, else 1 + the row of FRONT_WALLS the
// city builds in. tex_origin: this chunk's first texel.
uniform int facade = 0;
uniform float tier_h = 48.0;                    // texels per level
uniform ivec2 tex_origin = ivec2(0);
uniform bool clip_on = false;
uniform vec4 hit_clip = vec4(0.0);
// Top-face bevels: grid_k is the faint edge every voxel gets (the crisp
// built-object look); step_min is how much higher a column must be than its
// neighbour to get a full bevel. Terrain turns the grid off and only bevels
// real steps, so ground reads as smooth sculpted relief, not a pixel grid.
uniform float grid_k = 0.18;
uniform float step_min = 0.0;
// v0.55 calm floors (Voxel.Baked.calm): a tile's open border is read as
// flush with the next tile, so a tiled floor gets no bevel, slope shading or
// warm rim along every tile edge (that drew a dark grid across the floor).
uniform bool flush_edges = false;
// How much sun a cast shadow lets through. Shadows march the height field,
// so anything overhanging shades all below it; the character portraits
// raise this so a nose doesn't grey out the chin.
uniform float shade_min = 0.25;
// How far a cast shadow is followed, in texels. Models seen from space
// (stations, bases) stand tall in many fine voxels, so the space layer
// raises it and a tower throws its whole shadow.
uniform float shade_reach = 9.7;
// Cast shadow quads (voxel.gd shadow(), modulate g = 254 / 255): only the
// shade a model throws on the flat ground it stands on.
uniform float cast_dark = 0.5;
// v0.153 cosy interiors (src/art/interior_light.gd): a soft light map over
// the room in world space, painted once from every ceiling lamp, wall strip
// and console glow, so a whole deck has pools of warm light and cool accents
// instead of the dozen live lights nearest the player. lightmap_rect is the
// world rect it covers (x, y, w, h); lightmap_k 0 turns it off.
uniform sampler2D lightmap : filter_linear, repeat_disable, hint_default_black;
uniform vec4 lightmap_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float lightmap_k = 0.0;
uniform float soft = 0.0;                       // > 0: bright surfaces level off here too, light map or not (stations, space); more starts sooner
// The voxel node's global transform, inverted (voxel.gd sets it each draw):
// MODEL_MATRIX carries each sprite's own draw transform, so this takes a
// pixel back to the room's world units whatever the camera does.
uniform vec4 room_inv_basis = vec4(1.0, 0.0, 0.0, 1.0);
uniform vec2 room_inv_origin = vec2(0.0);
// Local lights by room_pos too. world_pos is each sprite's own local space
// (its draw transform is not in VERTEX), so lights placed in world units
// only reached sprites near the origin; places lit by a light map turn
// this on and their live lights (muzzle flashes, crates, consoles) land
// where they are. Off elsewhere until those places are re-tuned.
uniform bool room_lights = false;
// v0.170 see-through walls (under a ship's hull, trees, shop signs; never
// aboard a ship): anything standing between the camera and the player (south of them on
// the ground, overlapping them on screen) fades to xray_min, so walls and
// tall fittings never hide you. xray_k eases it in (0 = off). Room space,
// like the room lights (voxel.gd sets room_inv_* while it is on).
uniform vec3 picture_tone = vec3(1.0);         // the hour, on pictures lit for the day (planets/daylight.gd)
uniform float xray_k = 0.0;
uniform vec2 xray_p = vec2(0.0);                // the player's feet
uniform float xray_head = 30.0;                 // world units: the middle of the body on screen
uniform float xray_r = 56.0;                    // screen radius (world units) of the clear patch
uniform float xray_min = 0.18;
// v0.191 cut-open hulls (stations/hull_cut.gd): a parked ship you walk up to
// opens so its walkable deck shows inside it. Per draw, a modulate alpha
// under 0.495 carries a slice: voxels at or above cut = a / 0.49 * depth
// are gone (no heat flash then). The layer that draws the cut hull slices
// only over the deck (hole_rect, data map texels x0 y0 x1 y1, so the deck
// baked beneath shows through) and stands a wall wall_z voxels high round
// it, in the plating's own colours; the rest of the hull stays whole.
uniform bool hole_on = false;
uniform float wall_z = 0.0;
uniform int wall_w = 3;                         // wall thickness in texels (more on finer models)
uniform vec4 hole_rect = vec4(0.0);
uniform vec4 hole_rect2 = vec4(0.0);            // the narrower bridge and nose ahead of it
uniform int holes_n = 0;                        // a deck in the hull's own shape: a rect a room instead
uniform vec4 holes[14];                         // (HOLES in hull_cut.gd)
uniform vec4 nose_rect = vec4(0.0);             // the nose ahead of the screens (ship_noses.gd): hollow, but for the hull's own side
uniform vec2 nose_w = vec2(0.0);                // how much narrower the opening is at the front than aft (texels), and how thick that side is
uniform float stern_x = -1.0;                   // columns aft of this (texel x) are cut down to wall_z too
uniform float bow_x = 1e6;                     // and forward of this, ahead of the bridge
uniform vec4 door_rect = vec4(0.0);             // no wall here: the way in (the ramp)

// Liquids in a bake (src/art/liquid.gd): 0 = this is drawn live; 1 = mark the
// pixel for liquid.gdshader with what it needs to know (ground: the data
// map's occlusion holds the way to the north bank); 2 = keep the colour and
// only mark it (floor channels in models).
uniform bool crust = false;                  // a picture of a city's ground, for its map: calm lava (liq_crust)
uniform int liquid_bake = 0;
uniform vec4 edge_col : source_color = vec4(0.0);     // over 0: only the outline of what is drawn, all in this colour (voxel.gd edge())
uniform float bile = 0.0;      // 1: acid here is a Vharr nest's bile

// Only what stands in front of an upright plane is drawn (voxel.gd front_y):
// a ship halfway through a hangar's shield, over the shield. Room units: the
// plane's ground line, and how far down the screen to draw at all. While it
// is on, alpha carries each draw's own lift (no heat flash then), and energy,
// which needs its alpha, uses front_lift.
uniform bool front_on = false;
uniform float front_y = 0.0;
uniform float front_end = 1e6;
uniform float front_lift = 0.0;

varying vec2 world_pos;
varying vec2 room_pos;
varying vec4 vcol;

void vertex() {
	world_pos = VERTEX;          // the voxel layer is unscaled under the game node: local = world
	vec2 gp = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	room_pos = mat2(room_inv_basis.xy, room_inv_basis.zw) * gp + room_inv_origin;
	vcol = COLOR;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// size: the data map's width and height, how many panels it takes (1, or 4 in a
// packed atlas: art/packed_tex.gd), and the width of a row of panels.
vec4 cell(sampler2D tex, ivec2 c, ivec4 size) {
	if (c.x < 0 || c.y < 0 || c.x >= size.x || c.y >= size.y) return vec4(0.0);
	if (size.z == 1) return texelFetch(tex, c, 0);
	int x = c.x * 4;
	return vec4(texelFetch(tex, ivec2(x, c.y), 0).r, texelFetch(tex, ivec2(x + 1, c.y), 0).r, texelFetch(tex, ivec2(x + 2, c.y), 0).r, texelFetch(tex, ivec2(x + 3, c.y), 0).r);
}

// the r and a of cell() alone: the height, and what is there
vec2 cell_ra(sampler2D tex, ivec2 c, ivec4 size) {
	if (c.x < 0 || c.y < 0 || c.x >= size.x || c.y >= size.y) return vec2(0.0);
	if (size.z == 1) return texelFetch(tex, c, 0).ra;
	return vec2(texelFetch(tex, ivec2(c.x * 4, c.y), 0).r, texelFetch(tex, ivec2(c.x * 4 + 3, c.y), 0).r);
}

float hgt(sampler2D tex, ivec2 c, ivec4 size) {
	vec2 d = cell_ra(tex, c, size);
	return d.y > 0.5 ? d.x * 255.0 : 0.0;
}

// material of voxel (c, z) in a volume atlas (0 = empty)
int vox(sampler2D tex, ivec2 c, int z, ivec4 size) {
	if (c.x < 0 || c.y < 0 || c.x >= size.x || c.y >= size.y || z < 0) return 0;
	int x = c.x + size.x * (size.z + z);
	vec4 d = texelFetch(tex, x < size.w ? ivec2(x, c.y) : ivec2(x - size.w, c.y + size.y), 0);
	return d.a > 0.5 ? int(d.r * 255.0 + 0.5) : 0;
}

// Cloth (modulate g 0.82, or 0.86 in wardrobe colours; b = its row in the
// cloth table + 1): the voxel at (c, z) comes from wherever that piece of the
// cape hangs now. Table: depth, side edges, split; ripple phase, ripple
// width, the way down the screen; then for every z two texels: shift back at either edge, shift across
// at either edge; source row, ripple height, reach to the row below.
//
// Split 2: a feather or a flag, held at one end, bending more the further out.
// ripple width is then its flutter, and the next two texels are where it is
// held and one over its length, then how far its tip has bent and whether it
// is held at a point (1) or all along an upright pole (0).
int plume_vox(sampler2D tex, ivec2 c, int z, ivec4 size, int row, vec4 h1) {
	int still = vox(tex, c, z, size);
	if (still == 239) return still;                    // what it is on, in the way
	vec4 at = texelFetch(cloths, ivec2(2, row), 0);
	vec4 bend = texelFetch(cloths, ivec2(3, row), 0);
	vec3 p = vec3(vec2(c), float(z)) + 0.5;
	vec3 q = p;
	for (int i = 0; i < 2; i++) {
		float s = clamp(length((q - at.xyz) * vec3(1.0, 1.0, bend.w)) * at.w, 0.0, 1.0);
		vec3 d = bend.xyz * s * sqrt(s);
		d.y += h1.y * s * sin(h1.x - s * 4.5);
		q = p - d;
	}
	int m = vox(tex, ivec2(floor(q.xy)), int(floor(q.z)), size);
	return m == 239 ? 0 : m;
}

int cloth_vox(sampler2D tex, ivec2 c, int z, ivec4 size, int row, vec4 h0, vec4 h1) {
	if (z < 0 || z >= int(h0.x) || abs(c.x) > 128 || abs(c.y) > 128) return 0;
	if (h0.w > 1.5) return plume_vox(tex, c, z, size, row, h1);
	vec4 b = texelFetch(cloths, ivec2(3 + z * 2, row), 0);
	if (b.x < 0.0) return 0;
	vec4 a = texelFetch(cloths, ivec2(2 + z * 2, row), 0);
	float y = float(c.y) + 0.5;
	float t = clamp((y - h0.y) / max(h0.z - h0.y, 1.0), 0.0, 1.0);
	if (h0.w > 0.5) t = step(0.5, t);
	float dx = mix(a.x, a.y, t) + b.y * sin(y * h1.y + h1.x - b.x * 0.35);
	int sy = c.y - int(floor(mix(a.z, a.w, t) + 0.5));
	int s = int(b.x);
	if (sy < 0 || sy >= size.y) return 0;
	int m = 0;
	float reach = abs(b.z);
	for (int i = 0; i < 16 && m == 0; i++) {     // flying out: fill in down to the next row, voxel by voxel, or it tears
		float on = min(float(i) * max(1.0, reach / 15.0), reach);
		m = vox(tex, ivec2(c.x - int(floor(dx + sign(b.z) * on + 0.5)), sy), s, size);
		if (reach < 0.6 || on >= reach) break;
	}
	return m;
}

// A skin (art/bent.gd): a limb that is bent along its y as well, wings and
// body in one. Where the bent thing has a voxel at p, which of the flat model
// that is. A row of skins: 0 = (first knot's y, one over the step, knots,
// middle x), 1 and 2 = how bright veins 1-3 are and the beat's phase, a side
// each, 3 = (charge, middle z, , ), 4 and 5 = the box it all fits in,
// 6 = its veil, what of it is behind (how far that ripples, the time in the
// ripple, how far it is blown aside, how far up), then a
// knot a texel: (y in the model, height there, height gained per voxel of x,
// how far back it is swept).
vec3 skin_at(vec3 p, int skin) {
	vec4 a = texelFetch(skins, ivec2(0, skin), 0);
	vec4 veil = texelFetch(skins, ivec2(6, skin), 0);
	float up = 0.0;
	if (veil.x > 0.0) {
		float off = p.y - a.x - 0.5 * (a.z - 1.0) / a.y;
		float s = clamp(1.12 - p.x / a.w * 0.78, 0.0, 1.0);
		s *= s * (0.2 + 0.8 * smoothstep(20.0, 85.0, abs(off)));
		up = s * (veil.w + veil.x * (sin(p.x * 0.045 - abs(off) * 0.055 + veil.y) + 0.4 * s * sin(p.x * 0.05 - off * 0.15 + veil.y * 1.43)));
		p.y -= s * s * (1.0 - smoothstep(130.0, 225.0, abs(off))) * (veil.z + 0.4 * veil.x * sin(p.x * 0.045 + off * 0.055 + veil.y * 0.8));
	}
	float u = (p.y - a.x) * a.y;
	float i = floor(u);
	if (i < 0.0 || i >= a.z - 1.0) return vec3(-1.0);
	vec4 k0 = texelFetch(skins, ivec2(7 + int(i), skin), 0);
	vec4 k1 = texelFetch(skins, ivec2(8 + int(i), skin), 0);
	vec4 k = mix(k0, k1, u - i);
	float mz = texelFetch(skins, ivec2(3, skin), 0).y;
	float flatness = clamp(1.0 / max((k1.x - k0.x) * a.y, 1.0), 0.2, 1.0);       // a steep wing is no thicker for it
	float x = p.x - k.w;
	return vec3(x, k.x, mz + (p.z - mz - up - k.y - k.z * (x - a.w)) * flatness);
}

// A limb (modulate g 0.81; b = its row in the limb table + 1): a model turned
// any way in space, not only about the upright axis. Its voxels stay square to
// the world: each one looks up which voxel of the model has turned to there.
// Row: 0 = (height of the box it turns in, the model's own depth, the ground: nothing
// under this height shows, nor the model past this x);
// 1-3 = the turn and shift from the box back into the model; 6-7 = the corners of
// the only part of the model it shows (7.x 0: all of it).
int limb_vox(sampler2D tex, ivec2 c, int z, ivec4 size, int depth, mat3 turn, vec3 shift, ivec2 cut, int skin, ivec3 from, ivec3 upto) {
	if (z < cut.x) return 0;
	vec3 at = turn * (vec3(vec2(c), float(z)) + 0.5) + shift;
	if (skin >= 0) at = skin_at(at, skin);
	ivec3 q = ivec3(floor(at));
	if (any(lessThan(q, from)) || any(greaterThanEqual(q, upto))) return 0;
	if (q.z >= depth || q.x >= cut.y) return 0;
	return vox(tex, q.xy, q.z, size);
}

// is column c liquid at height z? Past the model's own edge it goes on: a tile
// of water laid beside another has no bank between them
bool liquid_at(sampler2D tex, ivec2 c, int z, ivec4 size, bool atlas) {
	if (c.x < 0 || c.y < 0 || c.x >= size.x || c.y >= size.y) return true;
	int m = atlas ? vox(tex, c, z, size) : int(cell(tex, c, size).g * 255.0 + 0.5);
	return m >= LIQ0 && m < LIQ0 + LIQ_N;
}

// Which palette row material m's colour is on. Rows 192..223 may belong to the
// model alone (voxlib.py BOOKS): its book's number is the alpha, out of 255,
// of its first texel, which is an empty corner in every volume atlas.
int book_row(float corner, int m, bool atlas) {
	if (!atlas || m < 192 || m >= LIQ0) return 0;
	float a = corner * 255.0;
	return a < 128.0 ? int(a + 0.5) * 2 : 0;
}

const ivec2 AROUND[4] = ivec2[](ivec2(1, 0), ivec2(-1, 0), ivec2(0, 1), ivec2(0, -1));

bool in_rect(ivec2 c, vec4 r) {
	return float(c.x) >= r.x && float(c.y) >= r.y && float(c.x) < r.z && float(c.y) < r.w;
}

bool in_nose(ivec2 c) {
	if (!in_rect(c, nose_rect)) return false;
	float in_by = nose_w.x * (float(c.x) - nose_rect.x) / max(nose_rect.z - nose_rect.x, 1.0);
	return float(c.y) >= nose_rect.y + in_by && float(c.y) < nose_rect.w - in_by;
}

bool in_holes(ivec2 c) {
	for (int i = 0; i < holes_n; i++) if (in_rect(c, holes[i])) return true;
	return false;
}

bool in_hole(ivec2 c) {
	if (hole_on && in_nose(c)) return true;
	if (hole_on && holes_n > 0) {
		// (between its rooms the hull stands as high as the wall and no higher:
		// left whole there, it would lean over the floor of the room behind)
		return in_rect(c, hole_rect) || in_rect(c, door_rect) || in_holes(c);
	}
	return hole_on && (in_rect(c, hole_rect) || in_rect(c, hole_rect2) || in_rect(c, door_rect));
}

// In the hole a hull keeps a wall round the deck, a band wall_w wide just
// outside the deck's edge, in the plating's own colours: 1 = where that is
// also the hull's outline (seen from above), standing whole as the ship's
// real side; 2 = where the hull runs on past the deck, raised to wall_z.
// 0 = hollow: over the deck itself nothing of the hull is left, or its
// ribs and nacelles would stand about in the rooms (or the way in).
int wall(sampler2D tex, ivec2 c, ivec4 size, float h) {
	if (h <= 0.0 || in_rect(c, door_rect)) return 0;
	bool nose = in_nose(c);
	if (!nose) {
		if (float(c.x) < stern_x || float(c.x) >= bow_x) return 2;
		vec4 band = vec4(1.0, 1.0, -1.0, -1.0) * float(wall_w);
		if (holes_n > 0) {
			for (int i = 0; i < holes_n; i++) if (in_rect(c, holes[i] + band)) return 0;
			return 2;
		}
		if (in_rect(c, vec4(max(hole_rect.x + band.x, stern_x), hole_rect.yzw + band.yzw)) || in_rect(c, vec4(hole_rect2.xy + band.xy, min(hole_rect2.z + band.z, bow_x), hole_rect2.w + band.w))) return 0;
	}
	int far = nose ? int(nose_w.y) : wall_w;
	for (int i = 0; i < far * 4; i++) {
		int s = i % 4;
		if (nose && s == 1) continue;              // the nose is open aft
		if (hgt(tex, c + AROUND[s] * (i / 4 + 1), size) <= 0.0) return nose ? 2 : 1;
	}
	return nose ? 0 : 2;
}

// a column's top (h) under the cut: in the hole its wall or what the slice
// leaves; outside it whole on the cut-hull layer
float cut_top(float h, bool inside, int w, float cutz) {
	if (!hole_on) return min(h, cutz);
	if (!inside) return h;
	return w == 1 ? max(wall_z, h) : (w == 2 ? max(wall_z, min(h, cutz)) : min(h, cutz));
}

float hgt_cut(sampler2D tex, ivec2 c, ivec4 size, float cutz, float h) {
	bool inside = in_hole(c);
	return cut_top(h, inside, inside ? wall(tex, c, size, h) : 0, cutz);
}

// What the walls of a city's fronts are built of, four kinds a look (wall,
// joints, light): neon, hive, rust, ice, sand, glass (terrain.gd FRONTS).
const int FRONT_WALLS[72] = int[](
	178, 179, 180,  194, 192, 209,  129, 118, 128,  45, 69, 150,
	211, 212, 217,  203, 202, 204,  178, 179, 180,  216, 217, 125,
	45, 69, 150,  118, 5, 117,  68, 104, 131,  135, 116, 129,
	209, 194, 208,  153, 142, 152,  149, 131, 148,  129, 118, 128,
	131, 124, 140,  149, 131, 148,  45, 69, 150,  153, 142, 152,
	178, 179, 180,  135, 116, 129,  209, 194, 208,  129, 118, 128);
const int FRONT_PAINT[6] = int[](43, 55, 44, 68, 87, 60);

// One texel of a terrace wall: houses 52 to 76 texels wide, as tall as the
// step, in the same storeys, windows and brick as the houses in the street
// (art/voxel/pipeline/city_plain.py). gx along the wall, z up from the foot
// of the level, dz down from the brink, cap the ground on top.
int house_front(float gx, float z, float dz, int cap, out float shade) {
	shade = 1.0;
	if (dz < 2.5) return 6;
	if ((cap == 7 || cap == 8) && dz < 18.0) return mod(gx, 16.0) < 1.5 ? 9 : 6;      // steel lips and bars: channels, kerbs, the river bank
	float cell_n = floor(gx / 128.0);
	float u = gx - cell_n * 128.0;
	float cut = 52.0 + floor(hash(vec2(cell_n, 3.0)) * 24.0);
	float w = cut;
	vec2 id = vec2(cell_n, 11.0);
	if (u >= cut) { u -= cut; w = 128.0 - cut; id.y = 12.0; }
	int row = (facade - 1) * 12 + int(hash(id) * 3.99) * 3;
	int wall = FRONT_WALLS[row];
	int joint = FRONT_WALLS[row + 1];
	int light = FRONT_WALLS[row + 2];
	int paint = FRONT_PAINT[int(hash(id + 5.0) * 5.99)];
	int trim = hash(id + 7.0) < 0.6 ? 60 : 117;
	float kind = hash(id + 9.0);

	if (dz < 5.0) shade = 0.6;                               // under the coping
	if (u < 1.0) return 9;                                   // where two houses meet
	if (u < 3.0) return mod(z, 16.0) < 2.0 ? 5 : 26;         // and the pipe down the joint
	if (z < 3.0) return joint;
	if (z >= 33.0 && z < 35.0) return light;                 // the ledge over the ground floor
	if (z >= 31.0 && z < 33.0) shade = 0.72;

	// the wall itself: brick, or plaster in big smooth sheets
	float course = floor(z / 4.0);
	float bx = u + mod(course, 2.0) * 4.0;
	int m = wall;
	if (hash(id + 13.0) < 0.62) {
		if (mod(z, 4.0) < 1.0 || mod(bx, 8.0) < 1.0) m = joint;
		else if (hash(vec2(floor(bx / 8.0) + gx - u, course)) < 0.16) m = light;
	} else if (hash(floor(vec2(gx, z) / 5.0)) < 0.1) m = light;

	float mid = floor(w * 0.5) + 1.0;
	if (z >= 35.0) {
		// over the ledge: a painted board on a shop, small windows on a house
		if (kind >= 0.45 && kind < 0.72) {
			float e = abs(u - mid);
			if (e < 19.0 && z >= 36.0 && z < 44.0) return e >= 18.0 || z < 37.0 || z >= 43.0 ? trim : paint;
			return m;
		}
		float many = floor((w - 6.0) / 22.0);
		float s = u - mid + many * 11.0;
		bool on = s >= 0.0 && s < many * 22.0;
		s = mod(s, 22.0);
		if (on && s >= 6.0 && s < 16.0 && z >= 36.0 && z < 43.0) {
			if (s < 7.0 || s >= 15.0 || z < 37.0 || z >= 42.0) return trim;
			return hash(vec2(gx - s, id.y)) < 0.25 ? 46 : 10;
		}
		return m;
	}

	if (kind >= 0.45 && kind < 0.72) {
		// a shop: door, glass in bays, a striped awning over all of it
		float a = 7.0;
		float b = w - 5.0;
		if (u < a || u >= b) return m;
		if (z >= 25.0) {
			shade = z < 26.0 ? 0.75 : 1.0;
			return mod(floor((u - a) / 5.0), 2.0) < 1.0 ? paint : (paint == 60 ? 55 : 60);
		}
		shade = z >= 21.0 ? 0.6 : 1.0;
		if (u < a + 12.0) {
			float q = u - a;
			if (q < 1.0 || q >= 11.0) return trim;
			if (q >= 3.0 && q < 9.0 && z >= 12.0 && z < 21.0) return 46;
			return q >= 8.0 && z >= 9.0 && z < 11.0 ? 61 : paint;
		}
		bool open = hash(id + 19.0) < 0.65;
		if (z < 8.0) return z >= 7.0 ? trim : paint;
		float bay = mod(u - a - 12.0, 13.0);
		if (bay < 1.0 || u >= b - 1.0) return trim;
		// goods on the shelf in a lit window
		if (z < 14.0) {
			float g = hash(vec2(floor((gx) / 3.0), id.y));
			if (z < 9.0 + floor(g * 5.0)) return FRONT_PAINT[int(g * 57.0) % 6];
		}
		if (!open) return bay + z > 24.0 && bay + z < 27.0 ? 209 : 10;
		return z >= 20.0 ? 11 : 46;
	}
	if (kind >= 0.72 && kind < 0.86) {
		// a workshop: a roller door, a lamp over it, a small window
		float e = u - 9.0;
		if (e >= 0.0 && e < 30.0 && z < 27.0) {
			if (e < 2.0 || e >= 28.0 || z >= 25.0) return z >= 25.0 && mod(floor((u + z) / 3.0), 2.0) < 1.0 ? 19 : 5;
			if (z >= 23.0) shade = 0.6;
			return mod(z, 4.0) < 1.0 ? 5 : (z < 6.0 ? 105 : 8);
		}
		if (abs(e - 15.0) < 3.0 && z >= 28.0 && z < 30.0) return 18;
		float s = u - 43.0;
		if (s >= 0.0 && s < 11.0 && u < w - 3.0 && z >= 13.0 && z < 26.0) return s < 1.0 || s >= 10.0 || z < 14.0 || z >= 25.0 || abs(s - 5.0) < 0.6 ? 5 : 10;
		return m;
	}
	if (kind >= 0.86) {
		// a blind wall: two vents and a pipe along it
		if (z >= 26.0 && z < 28.0) return mod(gx, 14.0) < 2.0 ? 5 : 26;
		float s = abs(u - mid);
		if (s >= 8.0 && s < 18.0 && z >= 10.0 && z < 18.0) return mod(z, 2.0) < 1.0 ? 9 : 8;
		return m;
	}

	// a home: even windows, one of the places a door
	float n = floor((w - 8.0) / 22.0);
	float x = u - mid + n * 11.0;
	float i = floor(x / 22.0);
	x = mod(x, 22.0) - 4.0;
	if (i < 0.0 || i >= n || x < 0.0 || x >= 14.0) return m;
	if (i == floor(hash(id + 17.0) * n)) {
		if (z >= 27.0) return m;
		if (x < 1.5 || x >= 12.5 || z >= 25.0) return trim;
		if (z >= 23.0) shade = 0.6;
		if (x >= 4.0 && x < 10.0 && z >= 15.0 && z < 22.0) return 46;
		return x >= 10.0 && z >= 11.0 && z < 13.0 ? 61 : paint;
	}
	if (z >= 7.0 && z < 9.0) return light;                   // the sill
	if (x < 1.0 || x >= 13.0 || z < 9.0 || z >= 28.0) return m;
	if (x < 2.0 || x >= 12.0 || z < 10.0 || z >= 27.0 || (z >= 18.0 && z < 19.0) || (x >= 6.5 && x < 7.5)) return trim;
	if (z >= 25.0) shade = 0.6;
	float lit = hash(vec2(gx - x, id.y));
	if (lit < 0.32) return z >= 21.0 || x < 4.0 || x >= 10.0 ? 149 : 46;      // someone in, curtains drawn back
	return x + z > 24.0 && x + z < 27.0 ? 209 : 10;
}

void fragment() {
	if (vcol.b < 0.001) {
		// a picture of a model, already lit (voxel.gd put_picture()): only the
		// see-through patch round the player is worked out here. vcol.r: it
		// stands in front of them.
		COLOR = texture(TEXTURE, UV);
		COLOR.rgb *= picture_tone;
		vec2 off = (room_pos - (xray_p - vec2(0.0, xray_head * view_tan))) * vec2(1.0, inversesqrt(1.0 + view_tan * view_tan));
		COLOR.a *= mix(1.0, xray_min, (1.0 - smoothstep(xray_r * 0.55, xray_r, length(off))) * vcol.r * xray_k);
	} else {        // not indented further: everything below is the model's own ray march
	ivec2 tsize = textureSize(TEXTURE, 0);
	float flash = (1.0 - vcol.a) * 2.0;
	float zmax = max(vcol.b * 255.0, 1.0);
	float zmax_row = zmax;                      // limb: its row in the table, before zmax becomes its height
	bool casting = vcol.g > 0.994 && vcol.g < 0.998;
	bool atlas = vcol.g > 0.8;
	bool limb = atlas && vcol.g < 0.816;
	bool gold = limb ? vcol.g < 0.807 : (vcol.g > 0.983 && vcol.g < 0.989);      // voxel.gd GOLD_LIMB, GOLD_PUT
	bool gold_big = limb && vcol.g < 0.803;       // GOLD_BIG
	bool glass = limb && vcol.g > 0.8145;         // GLASS
	bool cloth = atlas && !limb && vcol.g < 0.88;
	bool person = atlas && !limb && (cloth ? vcol.g > 0.84 : vcol.g < 0.98);
	int crow = 0;                               // cloth: its row in the table
	vec4 c0 = vec4(0.0), c1 = vec4(0.0);
	if (cloth) {
		crow = int(zmax + 0.5) - 1;
		c0 = texelFetch(cloths, ivec2(0, crow), 0);
		c1 = texelFetch(cloths, ivec2(1, crow), 0);
		zmax = max(c0.x, 1.0);
	}
	mat3 turn = mat3(1.0);                      // limb: the box it turns in back to its model
	vec3 shift = vec3(0.0);
	int ldepth = 0;
	ivec2 lcut = ivec2(0);
	ivec3 lfrom = ivec3(0), lupto = ivec3(4096);     // the part of its model it shows (a joint of a person, onfoot/rig.gd)
	int skin = -1;
	bool joint = false;                         // such a part: lit voxel by voxel, just like the whole suit it was cut from
	if (limb) {
		int row = int(zmax + 0.5) - 1;
		vec4 l0 = texelFetch(limbs, ivec2(0, row), 0);
		vec4 a = texelFetch(limbs, ivec2(1, row), 0);
		vec4 b = texelFetch(limbs, ivec2(2, row), 0);
		vec4 d = texelFetch(limbs, ivec2(3, row), 0);
		turn = transpose(mat3(a.xyz, b.xyz, d.xyz));
		shift = vec3(a.w, b.w, d.w);
		zmax = max(l0.x, 1.0);
		ldepth = int(l0.y + 0.5) % 1000;            // and over that, its row of skins + 1
		skin = int(l0.y + 0.5) / 1000 - 1;
		lcut = ivec2(l0.zw);
		vec4 part = texelFetch(limbs, ivec2(7, row), 0);
		joint = part.x > 0.0;
		if (joint) {
			lfrom = ivec3(texelFetch(limbs, ivec2(6, row), 0).xyz);
			lupto = ivec3(part.xyz);
		}
	}
	float cutz = 1e6;
	if (vcol.a < 0.495) {
		cutz = floor(vcol.a / 0.49 * zmax + 0.5);
		flash = 0.0;
	}
	bool cutting = cutz < 1e5 || hole_on;
	int energy = atlas ? int(vcol.r * 255.0 + 0.5) - 192 : -1;     // its slot, below 0 for everything else
	float lift = front_lift;
	if (front_on) {
		if (room_pos.y > front_end) discard;
		if (energy < 0) {
			lift = (vcol.a - 0.5) * 2.0 * 512.0;                   // voxel.gd LIFT_MAX
			flash = 0.0;
		}
	}
	float melt = 0.0;
	if (energy >= 0) {
		melt = flash;
		flash = 0.0;
	}
	float lit_gold = 0.0;                       // a part to shoot at: it glows, and goes white as it is hit
	if (gold) {
		lit_gold = flash;
		flash = 0.0;
	}
	int depth = limb ? ldepth : int(zmax + 0.5);
	ivec4 size = ivec4(tsize, 1, 1 << 20);      // data map size, and how it is laid out (cell())
	if (atlas) {
		vec4 corner = texelFetch(TEXTURE, ivec2(0), 0);
		if (corner.a > 0.99 && corner.g + corner.b < 0.001) {     // packed (art/packed_tex.gd)
			size = ivec4(tsize.x / (4 + depth), tsize.y, 4, 1 << 20);
			if (tsize.x % (4 + depth) != 0) {     // in two rows
				int cols = (5 + depth) / 2;
				size = ivec4(tsize.x / cols, tsize.y / 2, 4, 0);
				size.w = size.x * cols;
			}
		} else size.x = tsize.x / (1 + depth);
	}
	bool blocky = rock_beds && !atlas && tsize.y == tsize.x * 2;    // an asteroid: a second map below the first
	if (blocky) size.y = tsize.x;
	vec2 p0 = UV * vec2(tsize);                 // ground-level texel position of this pixel
	vec2 dpx = dFdx(p0);
	vec2 dpy = dFdy(p0);
	float px = max(length(dpx), length(dpy));   // texels per screen pixel
	mat2 J = mat2(dpx, dpy);                    // screen -> texel
	mat2 Ji = inverse(J);
	mat2 Jw = mat2(dFdx(world_pos), dFdy(world_pos));   // screen -> world
	int vmat = -1;                              // material at a hit inside the volume

	if (casting) {
		// a voxel between this spot on the ground and the sun: shade
		vec2 to_sun = normalize(J * normalize(sun_dir.xy));
		float up = sun_dir.z / max(length(sun_dir.xy), 1e-3);
		vec2 at = p0;
		bool shade = false;
		for (int i = 1; i <= 150; i++) {
			float z = up * float(i);
			if (z > zmax) break;
			at += to_sun;
			if (vox(TEXTURE, ivec2(floor(at)), int(z), size) > 0) { shade = true; break; }
		}
		if (!shade) discard;
	}

	// ---- ray through the height field ---------------------------------
	// A point at height z seen at this pixel lies on the ground at p0 + dn * z * tan.
	vec2 dn = normalize(J * vec2(0.0, 1.0));    // texel direction of "toward the camera"
	if (limb && !joint) dn = vec2(0.0, 1.0);    // never drawn turned; a joint is, the way it faces
	if (cloth) dn = c1.zw;                      // it knows: at the very corners of a turning quad the derivatives stray
	float k = view_tan;
	bool hit = false;
	bool side = false;
	vec2 hp = p0;                               // hit ground position (texels)
	float hz = 0.0;                             // hit height (voxels)
	vec2 sn = vec2(0.0);                        // side face normal (texel space)
	ivec2 c = ivec2(floor(p0));
	vec4 under = vec4(0.0);                     // asteroids: what lies below this column's ore
	bool low = false;                           // the hit is on that
	if (casting) {
		hit = true;                             // settled above
	} else if (k < 1e-3) {
		hit = true;                             // or not: once its height is known, below
	} else {
		vec2 a = p0 + dn * zmax * k;            // ray start (top of the bound)
		vec2 dir = -dn;                         // ground travel per unit of t
		float len = zmax * k;                   // ground length to p0
		float ztop = zmax;                      // the ray's height there
		if (limb) {
			// only the stretch of the ray that is inside the turned model
			vec3 o = turn * vec3(a, zmax) + shift;
			vec3 r = turn * vec3(dir, -1.0 / k);
			vec3 iv = 1.0 / mix(r, vec3(1e-5), lessThan(abs(r), vec3(1e-5)));
			vec3 b0 = skin < 0 ? vec3(lfrom) : texelFetch(skins, ivec2(4, skin), 0).xyz;
			vec3 b1 = skin < 0 ? min(vec3(lupto), vec3(vec2(size.xy), float(depth))) : texelFetch(skins, ivec2(5, skin), 0).xyz;
			vec3 u0 = (b0 - o) * iv;
			vec3 u1 = (b1 - o) * iv;
			vec3 lo = min(u0, u1);
			vec3 hi = max(u0, u1);
			float t0 = max(max(max(lo.x, lo.y), lo.z) - 1.5, 0.0);
			float t1 = min(min(min(hi.x, hi.y), hi.z) + 1.5, len);
			if (t1 <= t0) discard;
			a += dir * t0;
			ztop = zmax - t0 / k;
			len = t1 - t0;
		}
		c = ivec2(floor(a));
		vec2 stp = sign(dir);
		vec2 inv = 1.0 / max(abs(dir), vec2(1e-6));
		vec2 nb = (vec2(c) + max(stp, 0.0) - a) * stp;    // distance to next boundary per axis
		vec2 tmax = nb * inv;
		vec2 tdel = inv;
		float t = 0.0;
		int axis = -1;
		for (int i = 0; i < 320; i++) {   // v0.94: deep city canyons need long rays (the loop stops at len)
			float zin = ztop - t / k;           // ray height entering this cell
			float tout = min(tmax.x, tmax.y);
			float tend = min(tout, len);
			float zout = ztop - tend / k;
			bool ih = false;
			int w = 0;
			float hc = 0.0;
			if (cutting) {
				hc = hgt(TEXTURE, c, size);
				ih = in_hole(c);
				if (ih) w = wall(TEXTURE, c, size, hc);
			}
			if (atlas && !cloth && !limb && ((c.x < 0 && stp.x <= 0.0) || (c.y < 0 && stp.y <= 0.0) || (c.x >= size.x && stp.x >= 0.0) || (c.y >= size.y && stp.y >= 0.0))) {
				break;                          // past the model and heading away: nothing left to hit
			} else if (atlas) {
				// exact voxels: the ray spans heights zout..zin inside this cell
				int z0 = int(floor(zin - 1e-4));
				int z1 = int(floor(max(zout, 0.0)));
				// nothing in this column, or the ray passes over it: one look, not four
				vec2 top = cutting || cloth || limb ? vec2(1.0) : cell_ra(TEXTURE, c, size);
				// (under 1, alpha also says how high the stand-ins of art/layers.gd reach here)
				float reach = max(top.y > 0.5 ? top.x * 255.0 : 0.0, top.y > 0.998 ? 0.0 : floor(top.y * 255.0 + 0.5) - (top.y > 0.5 ? 128.0 : 0.0));
				bool over = !cutting && !cloth && !limb && float(z1) >= reach;
				for (int zz = 0; zz < 4; zz++) {
					int z = z0 - zz;
					if (over || z < z1 || z < 0) break;
					int m = cloth ? cloth_vox(TEXTURE, c, z, size, crow, c0, c1) : limb ? limb_vox(TEXTURE, c, z, size, depth, turn, shift, lcut, skin, lfrom, lupto) : vox(TEXTURE, c, z, size);
					if (melt > 0.0 && m > 0 && hash(vec2(c) + float(z) * 7.31) < melt) m = 0;
					if (cutting) {
						if (w > 0 && float(z) < wall_z) m = m > 0 ? m : int(cell(TEXTURE, c, size).g * 255.0 + 0.5);
						else if (w != 1 && float(z) >= cutz && (ih || !hole_on)) m = 0;
					}
					if (m > 0) {
						hit = true;
						vmat = m;
						if (zz == 0 && axis >= 0) {
							side = true; hz = zin; hp = a + dir * t;
							sn = axis == 0 ? vec2(-stp.x, 0.0) : vec2(0.0, -stp.y);
						} else {
							hz = min(float(z + 1), zin);
							hp = a + dir * ((ztop - hz) * k);
						}
						break;
					}
				}
				if (hit) break;
			} else {
				vec4 dd = cell(TEXTURE, c, size);
				float h = dd.a > 0.5 ? dd.r * 255.0 : 0.0;
				if (cutting) h = cut_top(hc, ih, w, cutz);
				float b = (1.0 - dd.a) * 255.0;          // column bottom
				if (h > 0.0 && zout <= h && zin >= b) {
					if (blocky && dd.g > 0.94) {
						// ore on top: down to its foot first, then the rock below
						under = texelFetch(TEXTURE, ivec2(c.x, c.y + size.y), 0);
						low = under.a > 0.0 && zin < under.b * 255.0;
						if (low) h = under.r * 255.0;
					} else under = vec4(0.0);
				}
				if (h > 0.0 && zout <= h && zin >= b) {
					if (h >= zin && axis >= 0) {
						hit = true; side = true; hz = zin; hp = a + dir * t;
						sn = axis == 0 ? vec2(-stp.x, 0.0) : vec2(0.0, -stp.y);
						break;
					}
					if (h >= zout && h <= zin) {
						hit = true; hz = h; hp = a + dir * ((zmax - h) * k);
						break;
					}
					if (h > zin) {                       // started inside the column
						hit = true; hz = zin; hp = a + dir * t;
						break;
					}
				}
			}
			if (tout >= len) break;
			t = tout;
			if (tmax.x < tmax.y) { tmax.x += tdel.x; c.x += int(stp.x); axis = 0; }
			else { tmax.y += tdel.y; c.y += int(stp.y); axis = 1; }
		}
	}
	if (!hit || vmat == 239 || vmat == 238) discard;         // 238: what is under this layer, whole (art/layers.gd); 239: an invisible stand-in for the body under a layer (heads.py MASK)
	if (edge_col.a > 0.0) {
		COLOR = edge_col;
	} else {        // not indented further: how what was hit is lit
	if (clip_on && (float(c.x) < hit_clip.x || float(c.y) < hit_clip.y || float(c.x) >= hit_clip.z || float(c.y) >= hit_clip.w)) discard;

	// where the hit stands on the ground, in room units (its lift aside)
	vec2 rp = room_pos + mat2(dFdx(room_pos), dFdy(room_pos)) * (Ji * (hp - p0));
	if (front_on && rp.y + lift * view_tan < front_y) discard;

	vec4 d = cell(TEXTURE, c, size);
	// This column's top and its neighbours' (AROUND), all from one place: the
	// functions are copied in wherever they are called, and a shader too long
	// takes some computers so long to compile that the browser gives up on it
	// ("Shaders and start-up" in docs/SYSTEMS.md).
	float h = d.r * 255.0;
	vec4 hn = vec4(0.0);
	bool flat_down = k < 1e-3 && !casting;
	vec4 hn_whole = vec4(0.0);                  // before any cut
	for (int i = 4; i >= (side ? 4 : 0); i--) {
		ivec2 at = i < 4 ? c + AROUND[i] : c;
		float top = hgt(TEXTURE, at, size);
		if (i < 4) hn_whole[i] = top;
		if (cutting) top = hgt_cut(TEXTURE, at, size, cutz, top);
		else if (cloth && i < 4) top = float(cloth_vox(TEXTURE, at, int(hz + 0.01) - 1, size, crow, c0, c1));
		if (i < 4) hn[i] = top;
		else {
			if (cutting) h = top;
			if (flat_down) hz = top;
		}
	}
	if (flat_down && hz <= 0.0) discard;
	int mat = int(d.g * 255.0 + 0.5);
	float ao = d.b;
	if (under.a > 0.0) {                        // an asteroid's column topped with ore
		if (low) { h = under.r * 255.0; mat = int(under.g * 255.0 + 0.5); ao *= 0.8; }
		else if (side) ao = max(ao, 0.7);
	}
	if (vmat > 0) {
		mat = vmat;
		if (limb) h = max(hz, 1.0);
		else if (cloth) {
			h = max(hz, 1.0);
			// the folds: light on the crests, dark in the hollows
			vec4 cb = texelFetch(cloths, ivec2(3 + clamp(int(hz - 0.01), 0, int(zmax) - 1) * 2, crow), 0);
			ao = c0.w > 1.5 ? 0.9 : 0.72 - 0.26 * min(cb.y, 1.0) * sin((float(c.y) + 0.5) * c1.y + c1.x - cb.x * 0.35);
		} else if (hz < h - 0.5) { h = hz; ao *= 0.8; }     // a lower top, under an overhang
	} else if (side && ((mat >= 33 && mat <= 38) || (mat >= 240 && mat != 244 && !blocky && hz < h - 3.0))) {
		// rock sides: strata from the rock tones, under any ore at the top
		// (244 is crystal all the way down)
		if (rock_beds) {
			// asteroids: beds that dip and wander, broken into blocks
			vec2 q = vec2(c);
			float bed = floor((hz + 2.5 * sin(q.x * 0.11 + q.y * 0.07) + 2.0 * hash(floor(q / 7.0))) / 5.0);
			int tone = int(mod(bed + floor(hash(vec2(bed, 3.0)) * 2.99), 4.0));
			if (mat == 37) mat = tone == 1 ? 36 : 37;            // ice
			else if (mat == 38) mat = tone == 1 ? 35 : 38;       // metal
			else mat = 33 + tone;
		} else mat = 33 + int(mod(floor(hz / 3.0) + hash(vec2(c)) * 2.0, 4.0));
	} else if (side && facade > 0 && hz < h - 1.0 && (mat < strata_lo || mat > strata_hi)) {
		float gx = float(c.x + tex_origin.x + c.y + tex_origin.y);
		float shade;
		float foot = hgt(TEXTURE, c + ivec2(sn), size);
		if (h - foot < tier_h * 0.5) mat = h - hz < 2.0 ? 26 : 5;         // a stair
		else {
			mat = house_front(gx, floor(mod(hz - foot, tier_h)), h - hz, mat, shade);
			ao *= shade;
		}
	} else if (side && mat >= strata_lo && mat <= strata_hi && hz < h - strata_lip) {
		mat = 33 + int(mod(floor(hz / 2.0) + hash(vec2(float(c.x), floor(hz / 2.0))) * 1.6, 4.0));
	}
	vec2 f = fract(hp);
	vec2 sxy = normalize(sun_dir.xy);
	vec2 lt = normalize(J * sxy);               // sun direction in texel space
	float slope = sun_dir.z / max(length(sun_dir.xy), 1e-3);

	vec3 n;
	vec2 grad = vec2(0.0);
	if (side) {
		// side face: flat, darker toward its foot
		n = vec3(sn, 0.0);
		ao = mix(ao, 1.0, 0.3) * (0.75 + 0.25 * clamp(hz / max(h, 1.0), 0.0, 1.0));
	} else {
		// top face: crisp bevels when voxels are big on screen, smooth slope otherwise
		if (cloth && !cutting) hn = mix(vec4(h - 1.0), vec4(h), greaterThan(hn, vec4(0.0)));
		if (limb && !cutting) hn = vec4(h);
		float hl = hn.y, hr = hn.x, hu = hn.w, hd = hn.z;
		if (flush_edges) {
			hl = hl > 0.0 ? hl : h; hr = hr > 0.0 ? hr : h;
			hu = hu > 0.0 ? hu : h; hd = hd > 0.0 ? hd : h;
		}
		float bev = smoothstep(0.55, 0.3, px);
		float e = clamp(1.6 * px, 0.12, 0.3);
		float grid = grid_k;
		vec2 tilt = vec2(0.0);
		if (f.x < e) tilt.x -= h > hl + step_min ? 1.0 : grid;
		if (f.x > 1.0 - e) tilt.x += h > hr + step_min ? 1.0 : grid;
		if (f.y < e) tilt.y -= h > hu + step_min ? 1.0 : grid;
		if (f.y > 1.0 - e) tilt.y += h > hd + step_min ? 1.0 : grid;
		grad = clamp(vec2(hr - hl, hd - hu) * 0.5, vec2(-3.0), vec2(3.0));
		n = normalize(vec3(tilt * 1.1 * bev - grad * 0.55, 1.0));
	}

	if (cloth) {
		// lit as the sheet it is, not step by step, or a cape flying out turns
		// to stripes: its lie from the row below, its folds from the ripple
		vec4 cb = texelFetch(cloths, ivec2(3 + clamp(int(hz - 0.01), 0, int(zmax) - 1) * 2, crow), 0);
		float fold = cb.y * c1.y * cos((float(c.y) + 0.5) * c1.y + c1.x - cb.x * 0.35);
		vec3 sheet = normalize(vec3(-1.0, fold * 0.8, clamp(-cb.z, -2.0, 2.0)));
		if (dot(sheet, vec3(dn * k, 1.0)) < 0.0) sheet = -sheet;      // the lining
		n = normalize(mix(n, sheet, 0.82));
	}

	if (limb) {
		// the lie of the surface round here, felt out both near and further off,
		// so a round body is lit round and its ridges and hollows show. A joint
		// feels its four neighbours instead (beside it, then a voxel up), for the
		// crisp edges every standing model has.
		vec3 at = vec3(hp, hz) - vec3(sn, 0.0) * 0.5 - vec3(0.0, 0.0, side ? 0.0 : 0.5);
		vec3 away = vec3(0.0);
		float full = 0.0;
		vec4 near = vec4(-4.0);                 // how much higher each neighbour stands
		for (int i = 0; i < 14; i++) {
			vec3 o = i < 6 ? vec3(i / 2 == 0 ? 1.0 : 0.0, i / 2 == 1 ? 1.0 : 0.0, i / 2 == 2 ? 1.0 : 0.0) * (i % 2 == 0 ? 2.2 : -2.2)
				: vec3(i % 2 == 0 ? 1.0 : -1.0, (i / 2) % 2 == 0 ? 1.0 : -1.0, i < 10 ? 1.0 : -1.0) * 3.1;
			if (joint && i < 8) o = vec3(vec2(AROUND[i % 4]), i < 4 ? 0.0 : 1.0);
			vec3 s = at + o;
			if (s.z > 0.0 && limb_vox(TEXTURE, ivec2(floor(s.xy)), int(floor(s.z)), size, depth, turn, shift, lcut, skin, lfrom, lupto) > 0) {
				away -= o;
				full += 1.0;
				if (i < 8) near[i % 4] = i < 4 ? max(near[i % 4], 0.0) : 4.0;
			}
		}
		ao = clamp(1.35 - full / 14.0, 0.25, 1.0);
		if (joint) {
			ao = (side ? mix(ao, 1.0, 0.3) * 0.75 : ao) * (0.5 + 0.5 * clamp((turn * vec3(hp, hz) + shift).z / 10.0, 0.0, 1.0));     // darker toward its foot
			if (!side) {
				float e = clamp(1.6 * px, 0.12, 0.3);
				vec2 tilt = vec2(0.0);
				if (f.x < e) tilt.x -= near.y < 0.0 ? 1.0 : grid_k;
				if (f.x > 1.0 - e) tilt.x += near.x < 0.0 ? 1.0 : grid_k;
				if (f.y < e) tilt.y -= near.w < 0.0 ? 1.0 : grid_k;
				if (f.y > 1.0 - e) tilt.y += near.z < 0.0 ? 1.0 : grid_k;
				grad = clamp(vec2(near.x - near.y, near.z - near.w) * 0.5, vec2(-3.0), vec2(3.0));
				n = normalize(vec3(tilt * 1.1 * smoothstep(0.55, 0.3, px) - grad * 0.55, 1.0));
			}
		} else if (dot(away, away) > 0.5) n = normalize(mix(n, normalize(away), 0.72));
	}

	// albedo
	vec3 albedo;
	vec4 first = cell(TEXTURE, ivec2(0), size);      // the empty corner, where a model says things about itself
	int book = book_row(first.a, mat, atlas);
	vec4 prow = texelFetch(palette, ivec2(mat, book + 1), 0);
	float emit = prow.r * 4.0;
	float metal = prow.g;
	if (mat >= 240) {
		int ti = int(((mat == 242) ? vcol.g : vcol.r) * 255.0 + 0.5);
		albedo = texelFetch(tints, ivec2(ti, 0), 0).rgb;
		// minerals are brilliant: push the resource colour's saturation
		float lum = dot(albedo, vec3(0.3, 0.55, 0.15));
		albedo = clamp(mix(vec3(lum), albedo, 1.8), 0.0, 1.0);
		// pale ores (stone, silicon...) still grow coloured gem crystals
		float sat = max(albedo.r, max(albedo.g, albedo.b)) - min(albedo.r, min(albedo.g, albedo.b));
		if ((mat == 241 || mat == 244) && sat < 0.2) {
			int gi = ti % 4;
			albedo = gi == 0 ? vec3(0.2, 0.95, 0.85) : (gi == 1 ? vec3(0.7, 0.35, 1.0) : (gi == 2 ? vec3(1.0, 0.62, 0.15) : vec3(0.35, 0.75, 1.0)));
		}
		emit = (mat == 241 || mat == 244) ? 0.4 : ((mat == 243) ? 0.8 : 0.1);
		metal = 0.5;
	} else {
		albedo = texelFetch(palette, ivec2(mat, book), 0).rgb;
		if (mat >= 33 && mat <= 38) albedo *= rock_tint;
		// settlement livery: models drawn with tint index >= 48 swap their
		// orange safety paint (materials 3, 4) for that tint slot's colour
		int li = int(vcol.r * 255.0 + 0.5);
		int eng = atlas ? li / 64 : 0;         // engine state: 0 running, 1 idle, 2 off
		if (atlas) li = li % 64;
		// (and gas and dust, 167 and 168: art/voxel/pipeline/docking.py)
		if (person) {
			if (mat == 3 || mat == 4)
				albedo = texelFetch(tints, ivec2(li, mat == 4 ? 4 : 3), 0).rgb;
		} else if (atlas && li >= livery_from && (mat == 3 || mat == 4 || mat == 167 || mat == 168 || mat == 234))
			albedo = texelFetch(tints, ivec2(li, mat == 4 || mat == 168 ? 1 : 0), 0).rgb;
		// a painted ship: a slot whose alpha names a hull (refit.gd coat())
		// covers that hull's own plating, not only its safety paint
		if (atlas && !person && li >= livery_from) {
			vec4 paint = texelFetch(tints, ivec2(li, 0), 0);
			if (paint.a < 0.998) {
				vec4 coat = texelFetch(coats, ivec2(mat, 254 - int(paint.a * 255.0 + 0.5)), 0);
				if (coat.r > 0.1) {
					vec4 second = texelFetch(tints, ivec2(li, 1), 0);
					int pat = 255 - int(second.a * 255.0 + 0.5);
					if (coat.r > 0.6) paint = second;
					if (pat > 0) {                  // a rare colourway
						vec3 at = vec3(vec2(c) + 0.5, max(hz - 0.01, 0.0));
						vec3 box = vec3(vec2(size.xy), float(depth));
						if (limb) {                 // a wing: where it sits on its hull
							at = turn * (vec3(hp, hz) - vec3(sn, 0.0) * 0.5 - vec3(0.0, 0.0, side ? 0.0 : 0.5)) + shift;
							vec4 l4 = texelFetch(limbs, ivec2(4, int(zmax_row + 0.5) - 1), 0);
							vec4 l5 = texelFetch(limbs, ivec2(5, int(zmax_row + 0.5) - 1), 0);
							if (l4.w > 0.0) { at = at * l4.w + l4.xyz; box = l5.xyz; }
						}
						bool rim = side && !limb && d.r * 255.0 - hz < 1.0 && (pat == 4 || pat == 5) && d.r * 255.0 - hgt(TEXTURE, c + ivec2(sn), size) >= 4.0;
						if (!side && !limb && (pat == 4 || pat == 5))
							rim = h - min(min(hn_whole.x, hn_whole.y), min(hn_whole.z, hn_whole.w)) >= 4.0;
						paint.rgb = ship_pattern(pat, tints, li, at, box, coat.r > 0.6, rim, px, paint.rgb);
					}
					float s = coat.g * 255.0 / 128.0;
					albedo = mix(texelFetch(palette, ivec2(mat, book), 0).rgb, mix(paint.rgb * min(s, 1.0), vec3(1.0), max(s - 1.0, 0.0) * 0.5), coat.b);
					metal = mix(metal, pat == 8 ? 0.75 : 0.15, coat.b);
				}
			}
		}
		// engine glows (engine, engine_rim, engine_hot, engine_ring, engine_halo,
		// and the faction halo / ring pairs 108..113)
		bool fring = mat >= 108 && mat <= 113 && mat % 2 == 1;
		bool fhalo = mat >= 108 && mat <= 113 && mat % 2 == 0;
		if (atlas && (mat == 12 || mat == 13 || (mat >= 98 && mat <= 100) || fring || fhalo)) {
			float ph = hash(vec2(c) + 7.0);
			if (eng == 0) {
				// running: a quick per-voxel flicker so the bore shimmers
				emit *= 0.86 + 0.14 * sin(TIME * (15.0 + ph * 9.0) + ph * 6.28);
			} else if (eng == 1) {
				// parked: a breathing blue pilot light in the core, the injector
				// ring cooling to a dull ember, the bore walls going dark
				float br = 0.75 + 0.25 * sin(TIME * 1.7 + ph * 0.6);
				if (mat == 98) { emit = 1.1 * br; }
				else if (mat == 12) { albedo = vec3(0.22, 0.5, 0.85); emit = 0.55 * br; }
				else if (mat == 99 || fring) { albedo = vec3(0.95, 0.42, 0.16); emit = 0.42 * (0.85 + 0.15 * br); }
				else if (mat == 100 || fhalo) { albedo = vec3(0.4, 0.16, 0.08); emit = 0.28; }
				else { albedo = vec3(0.17, 0.19, 0.23); emit = 0.04; }
			} else {
				albedo = mat == 98 ? vec3(0.3, 0.32, 0.36) : vec3(0.12, 0.13, 0.16);
				emit = 0.0;
			}
		}
	}
	vec3 on_skin = vec3(0.0);
	if (skin >= 0 && mat >= 192 && mat <= 203) on_skin = skin_at(turn * vec3(hp - sn * 0.5, max(hz - (side ? 0.0 : 0.5), 0.0)) + shift, skin);
	if (skin >= 0 && mat == 203) {                  // the Storm ray's shoulders, gold when they are what to shoot at
		float k3 = texelFetch(skins, ivec2(3, skin), 0).w;
		vec3 at = on_skin;
		vec2 d3 = vec2(at.x - float(size.x) * 0.5, abs(at.y - float(size.y) * 0.5));
		d3 = size.y == 532 ? (d3 - vec2(42.0, 35.0)) / vec2(19.0, 40.0) : (d3 - vec2(-6.0, 22.0)) / vec2(66.0, 62.0);      // its cousins have it further back, and their skins are not as wide
		bool one = size.x > 312;                    // the storm cloud ray's is one heart, deep in its dark middle
		if (one) d3 = vec2(at.x - float(size.x) * 0.5 - 18.0, at.y - float(size.y) * 0.5) / vec2(44.0, 36.0);
		float core = clamp(1.0 - dot(d3, d3) + 0.16 * sin(at.y * 0.55 + at.x * 0.25), 0.0, 1.0);        // hot in the middle, embers at the rim
		albedo = mix(albedo, mix(vec3(0.80, 0.24, 0.03), vec3(1.0, 0.80, 0.46), core), min(1.0, k3 * 1.4) * (one ? smoothstep(0.02, 0.30, core) : 1.0));
		emit = max(emit, k3 * mix(one ? 0.0 : 0.45, 1.05, core));
	}
	if (skin >= 0 && mat >= 192 && mat < 198) {
		// a vein: as bright as its wing's, the beat running out along it
		vec3 at = on_skin;
		float off = at.y - float(size.y) * 0.5;
		vec4 own = texelFetch(skins, ivec2(off < 0.0 ? 1 : 2, skin), 0);
		vec4 of_it = texelFetch(skins, ivec2(3, skin), 0);
		float charge = of_it.x;
		int vein = (mat - 192) / 2;
		float lv = vein == 0 ? own.x : vein == 1 ? own.y : own.z;
		float beat = pow(0.5 + 0.5 * sin(abs(off) * 0.045 - own.w - float(vein) * 0.9), 5.0);
		float k2 = lv * (0.62 + 0.75 * beat) * (1.0 + charge);
		if (of_it.z > 0.0) {
			// lightning that never holds still: each stretch of a branch stutters by itself,
			// and strokes run out along it from the heart, a glow dying behind each
			float far = abs(off);
			float branch = float(vein) + (off < 0.0 ? 0.0 : 3.0);
			float tick = floor(TIME * 15.0 + branch * 0.37);
			float jump = hash(vec2(branch * 7.0 + floor(far / 38.0 + at.x / 70.0), tick));
			float run = 0.0;
			for (int i = 0; i < 2; i++) {
				float go = TIME * (1.25 + 0.21 * branch) + float(i) * 0.5 + branch * 0.31;
				float head = (fract(go) * 1.5 - 0.1) * 250.0 * (0.8 + 0.4 * hash(vec2(branch, floor(go))));
				run += far > head ? smoothstep(16.0, 0.0, far - head) : exp((far - head) / 48.0);
			}
			k2 *= mix(1.0, 0.16 + 0.80 * jump * jump * jump + 1.9 * run, of_it.z);
		}
		vec3 cold = mat % 2 == 0 ? vec3(0.10, 0.09, 0.20) : vec3(0.07, 0.10, 0.22);       // gone out: a dark scar
		albedo = mix(cold, mix(albedo, vec3(1.0), clamp(charge * 0.45, 0.0, 0.7)), clamp(lv * 1.6, 0.0, 1.0));
		albedo = mix(albedo, vec3(1.0, 0.20, 0.13), texelFetch(skins, ivec2(off < 0.0 ? 4 : 5, skin), 0).w * step(0.02, lv));       // to shoot at: it burns red
		if (of_it.z > 0.0) albedo *= mix(1.0, clamp(0.20 + 0.85 * k2, 0.0, 1.0), of_it.z * step(0.02, lv));
		emit *= k2;
	}
	if (energy >= 0) {
		vec4 en = texelFetch(tints, ivec2(energy, 2), 0);
		float ht = mat >= 154 && mat <= 161 ? float(161 - mat) / 7.0 : 0.12 + 0.75 * dot(albedo, vec3(0.3, 0.55, 0.15));
		ht = clamp(ht + (en.a - 0.5) * 2.0, 0.0, 1.15);
		// pale colours are pushed out, so blue plasma isn't just white
		vec3 pure = clamp(mix(vec3(dot(en.rgb, vec3(0.33))), en.rgb, 1.4), 0.0, 1.0);
		vec3 deep = pow(pure, vec3(2.4)) * 0.45;
		albedo = ht < 0.45 ? mix(deep * 0.25, deep * 1.7, ht / 0.45) : ht < 0.72 ? mix(deep * 1.7, pure, (ht - 0.45) / 0.27) : mix(pure, vec3(1.0), smoothstep(0.72, 1.12, ht) * 0.9);
		emit = 0.2 + 0.6 * ht;
		metal = 0.0;
	}
	albedo *= 1.0 - grain * 0.5 + grain * hash(vec2(c) + float(mat));
	if (side) {
		// faint seams between voxel layers when voxels are big on screen
		albedo *= (fract(hz) < 0.12 && px < 0.45) ? 0.86 : 1.0;
	}

	// sun with a cast shadow marched across the height field from the hit point
	vec3 L = normalize(vec3(lt * length(sun_dir.xy), sun_dir.z));
	float diff = max(dot(n, L), 0.0);
	float shadow = 1.0;
	vec2 q = hp + (side ? sn * 0.05 : vec2(0.0));
	if (limb) {
		vec3 s = vec3(hp, hz) + (joint ? vec3(sn * 0.05, 0.05) : n * 1.6);
		vec3 to = normalize(vec3(lt * length(sun_dir.xy), sun_dir.z));
		for (int i = 1; i <= 16; i++) {
			s += to * (1.0 + 0.16 * float(i)) * (joint ? 0.75 : 1.0);
			if (limb_vox(TEXTURE, ivec2(floor(s.xy)), int(floor(s.z)), size, depth, turn, shift, lcut, skin, lfrom, lupto) > 0) { shadow = joint ? shade_min : mix(shade_min, 0.7, float(i) / 16.0); break; }
		}
	}
	bool unsunned = side && n.z == 0.0 && diff <= 0.0 && dot(sn, lt) <= 0.0;      // a wall facing away from the sun is as dark with a shadow on it as without
	for (int i = 1; i <= 120; i++) {
		q += lt * 0.6;
		float rise = hz + slope * 0.6 * float(i);
		if (casting || cloth || limb || unsunned || rise > zmax || 0.6 * float(i) > shade_reach) break;
		float hq = hgt(TEXTURE, ivec2(floor(q)), size);
		if (cutting) hq = hgt_cut(TEXTURE, ivec2(floor(q)), size, cutz, hq);
		if (hq > rise + 0.05) {
			// a model that asks for it (voxlib "true_shade": red in its empty
			// corner texel) is only shaded where a voxel really is in the way,
			// so a nose or a hat brim doesn't grey out everything below it
			if (atlas && !cutting && first.r > 0.5) {
				int sv = vox(TEXTURE, ivec2(floor(q)), int(floor(rise)), size);
				if (sv == 0 || sv == 238) continue;
			}
			shadow = shade_min;
			break;
		}
	}
	float lit = floor(diff * shadow * bands + 0.5) / bands;
	float hs = 0.82 + 0.18 * clamp(hz / 12.0, 0.0, 1.0);
	vec2 fl2 = normalize(J * normalize(fill_dir.xy)) * length(fill_dir.xy);
	float fill = max(dot(n, normalize(vec3(fl2, fill_dir.z))), 0.0);
	vec3 col = albedo * (amb_col * (0.6 + 1.0 * ao) + fill_col * fill * 0.4 * ao + sun_col * sun_power * lit) * hs;
	// warm rim on sun-facing slopes and side faces
	float rim = side ? max(dot(sn, lt), 0.0) * 0.6 : max(dot(normalize(-grad + 1e-5), lt), 0.0) * clamp(length(grad) / 2.5, 0.0, 1.0);
	col += rim_col * rim * rim * 0.35 * shadow;
	vec3 H = normalize(L + vec3(0.0, 0.0, 1.0));
	col += sun_col * metal * pow(max(dot(n, H), 0.0), 28.0) * 0.6 * shadow;

	// local lights (mining impacts, engines, furnaces) in world space
	vec2 wp = world_pos + Jw * (Ji * (hp - p0));        // world ground position of the hit
	if (room_lights) wp = rp;
	if (own_dark.w > 0.0 && energy < 0 && emit > 0.0) {
		vec2 o = wp - own_dark.xy;
		if (dot(o, o) < (own_dark.z + 24.0) * (own_dark.z + 24.0)) {
			if (mat == 12 || mat == 13 || (mat >= 98 && mat <= 100) || (mat >= 108 && mat <= 113)) {
				// the engines run down: blue, then an ember, then cold
				float heat = 1.0 - smoothstep(0.5, 3.7, own_dark.w);
				albedo = mix(vec3(0.62, 0.17, 0.05), albedo, smoothstep(0.35, 0.85, heat));
				emit *= heat;
			} else {
				// lamps and windows, one by one from the bow (lights_out.gd lamp())
				float u = clamp(0.5 - dot(o, own_way) / (2.0 * own_dark.z), 0.0, 1.0);
				float since = own_dark.w - mix(0.35, 2.35, floor(u * 9.0) / 9.0);
				if (since > 0.0) emit *= since < 0.22 ? (fract(since / 0.11) < 0.55 ? 0.15 : 0.75) : 0.0;
			}
		}
	}
	vec2 nw = length(n.xy) > 1e-4 ? normalize(Jw * (Ji * n.xy)) * length(n.xy) : vec2(0.0);
	vec3 nW = normalize(vec3(nw, n.z));
	float hw = hz * voxel_world;
	for (int i = 0; i < 12; i++) {
		if (i >= light_count) break;
		vec4 lp = light_pos[i];
		vec3 Lv = vec3(lp.xy - wp, lp.z - hw);
		float dist = length(Lv);
		float att = clamp(1.0 - dist / lp.w, 0.0, 1.0);
		att *= att;
		float ld = max(dot(nW, Lv / max(dist, 1e-3)), 0.0);
		col += albedo * light_col[i].rgb * light_col[i].a * ld * att * (energy >= 0 ? 0.3 : 2.0);      // energy is its own light
	}
	if (lightmap_k > 0.0) {
		vec2 luv = (rp - lightmap_rect.xy) / lightmap_rect.zw;
		if (luv.x >= 0.0 && luv.y >= 0.0 && luv.x <= 1.0 && luv.y <= 1.0) {
			// light from above: tops catch the full pool, walls facing it
			// some, and taller things stand a little nearer the lamp
			float up = 0.45 + 0.55 * max(nW.z, 0.0);
			float near_k = 1.0 + 0.3 * clamp(hw / 48.0, 0.0, 1.0);
			col += albedo * texture(lightmap, luv).rgb * lightmap_k * up * near_k;
		}
	}
	if (lightmap_k > 0.0 || soft > 0.0) {
		// under many lamps a pale floor levels off instead of going white: its
		// seams, its colour and the light's own colour stay
		float hot = max(col.r, max(col.g, col.b));
		float knee = 0.68 - 0.2 * soft;
		if (hot > knee) col *= (knee + (1.0 - knee) * (1.0 - exp(-(hot - knee) / 0.42))) / hot;
	}

	float holo = 1.0;                           // a limb of energy is a hologram: how solid it is here
	if (limb && energy >= 0) {
		// thin light, brightest along its drawn edges: scan lines run up it (or
		// out along a blade), a pulse goes after them, and a row drops out now
		// and then. Nothing in the room lights it.
		vec3 mp = turn * vec3(hp, hz) + shift;
		float along = mp.x + mp.z;
		// (a model not painted for it, such as a person, is as solid as it is pale)
		float ht = mat >= 154 && mat <= 161 ? float(161 - mat) / 7.0 : 0.3 + 0.5 * dot(albedo, vec3(0.3, 0.55, 0.15));
		float scan = 0.7 + 0.3 * step(0.5, fract(along * 0.25 - TIME * 2.0));
		float pulse = smoothstep(0.10, 0.0, abs(fract(along / 64.0 - TIME * 0.9) - 0.5));
		float drop = step(0.965, hash(vec2(floor(along / 3.0), floor(TIME * 14.0))));
		holo = clamp(mix(0.1, 1.0, pow(ht, 1.25)) * mix(scan, 1.0, ht * 0.6) + pulse * 0.25 + (texelFetch(tints, ivec2(energy, 2), 0).a - 0.5), 0.0, 1.0) * (1.0 - 0.6 * drop);
		col = albedo * (0.95 + 0.35 * ht + 0.5 * pulse);
		emit = 0.0;
	}
	float unlit = dot(albedo, vec3(0.3, 0.55, 0.15));
	float lum = dot(col, vec3(0.3, 0.55, 0.15)) / max(unlit, 0.02);      // how bright the light is here
	col += albedo * emit;
	float alpha = holo;
	if (mat >= LIQ0 && mat < LIQ0 + LIQ_N) {
		int kind = mat - LIQ0;
		if (bile > 0.5 && kind == 3 && liquid_bake == 0) kind = LIQ_BILE;
		int lz = int(floor(hz - 0.01));
		if (liquid_bake == 2) {
			alpha = 235.0 / 255.0;
		} else {
			// how far the nearest bank is, in voxels
			float far = liquid_bake == 1 ? 22.0 : 5.0;
			float shore = far;
			for (int i = 0; i < 8 && !side; i++) {
				vec2 dir = vec2(cos(float(i) * 0.7854 + 0.2), sin(float(i) * 0.7854 + 0.2));
				for (float r = 1.0; r < shore; r += liquid_bake == 1 ? 1.0 : 1.5) {
					if (!liquid_at(TEXTURE, c + ivec2(round(dir * r)), lz, size, atlas)) { shore = r; break; }
				}
			}
			if (liquid_bake == 1) {
				float bri = floor(clamp(sqrt(lum * 0.5), 0.0, 1.0) * 13.0 + hash(vec2(c) + 3.0) * 0.98) + 1.0;
				col = vec3(d.b, floor(shore * 7.0) / 255.0, (float(kind * 16) + min(bri, 14.0)) / 255.0);
				alpha = 252.0 / 255.0;
			} else {
				// live, in a model: sides fall, tops ripple and mirror the
				// rest of the model along the reflected ray
				vec2 w = side && kind != 4 ? vec2(float(c.x + c.y) * 2.0, hz * 0.7 + TIME * 16.0) : (side ? vec2(float(c.x + c.y), hz * 1.5) : vec2(c));
				vec4 wv = liq_wave(kind, w, TIME);
				vec4 refl = vec4(0.0);
				if (atlas && !side && k > 1e-3) {
					vec2 q2 = hp + wv.xy * 5.0;
					for (int i = 1; i <= 16; i++) {
						float s = float(i) * 1.25;
						int m = vox(TEXTURE, ivec2(floor(q2 - dn * s)), int(floor(hz + s / k)), size);
						if (m > 0 && (m < LIQ0 || m >= LIQ0 + LIQ_N)) {
							int mb = book_row(first.a, m, atlas);
							vec4 e = texelFetch(palette, ivec2(m, mb + 1), 0);
							refl = vec4(texelFetch(palette, ivec2(m, mb), 0).rgb * (0.7 * min(lum, 1.2) + e.r * 3.0), 1.0);
							break;
						}
					}
				}
				vec3 over = mix(amb_col * 1.3, sun_col, 0.25) * clamp(lum, 0.3, 1.0);
				if (crust && kind == 5) col = liq_crust(w, shore + 1.5, vec3(0.0), TIME);
				else col = liq_color(kind, w, w * 1.7 + wv.xy * 8.0, wv, shore + (kind == LIQ_BILE ? 9.0 : 1.5), min(lum, 1.6), refl, over, vec4(0.0), TIME);
			}
		}
	}
	col = mix(col, vec3(1.0, 0.75, 0.45), liquid_bake == 1 && alpha < 0.999 ? 0.0 : flash * 0.6);
	if (lit_gold > 0.0) {
		float form = clamp(dot(col, vec3(0.35, 0.5, 0.15)) * 1.6, 0.0, 1.0);          // its own light and dark still show its shape
		if (gold_big) {      // so much of it: a red light inside, that comes through where it is dark; its own colours stay
			float heart = min(1.0, lit_gold * 1.45);
			bool pale = vcol.r > 0.004 && vcol.r < 0.02;          // voxel.gd gild_pale: yellow, where red would be lost
			col = mix(col, (pale ? mix(vec3(1.35, 0.70, 0.02), vec3(1.75, 1.25, 0.25), min(1.0, form * 4.0)) : mix(vec3(0.62, 0.20, 0.42), vec3(1.0, 0.36, 0.26), heart)) * (pale ? 1.0 + min(form, 0.32) : 0.46 + 0.85 * form), (pale ? sqrt(heart) : heart) * mix(pale ? 0.86 : 0.80, pale ? 0.0 : 0.16, pale ? min(1.0, form * 1.7) : form));
		} else
			col = mix(col, mix(vec3(1.0, 0.52, 0.04), vec3(1.0, 0.92, 0.45), form), min(1.0, lit_gold * 1.25));
		col = mix(col, vec3(1.0), smoothstep(0.8, 1.0, lit_gold) * 0.8);
	}
	if (xray_k > 0.0) {
		vec2 rpx = room_lights ? rp : room_pos + mat2(dFdx(room_pos), dFdy(room_pos)) * (Ji * (hp - p0));
		// on screen: this pixel against the player's middle, squashed like the view
		float sq = inversesqrt(1.0 + view_tan * view_tan);
		vec2 dv = room_pos - (xray_p - vec2(0.0, xray_head * view_tan));
		float d = length(vec2(dv.x, dv.y * sq));
		float near_k = 1.0 - smoothstep(xray_r * 0.55, xray_r, d);
		// only what stands in front of the player (nearer the camera), and
		// stands up off the floor
		float front = smoothstep(2.0, 8.0, rpx.y - xray_p.y);
		float up = smoothstep(3.0, 7.0, hw);
		alpha = holo * mix(1.0, xray_min, near_k * front * up * xray_k);
	}
	if (glass) {
		// a thin wet skin: clear where you look straight through it, thicker
		// towards its edge, and solid where its colour has metal in it
		float face = abs(dot(normalize(n), normalize(vec3(0.0, view_tan, 1.0))));
		alpha = clamp(mix(0.14, 0.92, pow(1.0 - face, 1.5)) + metal + flash * 0.3, 0.0, 1.0);
	}
	if (atlas && (mat == 167 || mat == 168)) {
		// gas and dust: thin, and lit from within rather than by every lamp,
		// or a white base's vapour burns out to solid snow
		col = min(col, albedo * 0.95);
		alpha *= side ? 0.5 : 0.66;
	}
	if (atlas && mat == 234) {
		// the water in a fish tank: you look through it at what swims there.
		// Nets of light drift over it, shafts lean down the front, and the
		// glass catches the room along two slanting streaks.
		vec2 w = side ? vec2(float(c.x), floor(hz)) : vec2(c);
		float a1 = sin(w.x * 0.31 + TIME * 0.9 + 1.7 * sin(w.y * 0.27 + TIME * 0.6));
		float a2 = sin(w.y * 0.44 - TIME * 0.7 + 1.9 * sin(w.x * 0.21 - TIME * 0.5));
		float net = smoothstep(0.8, 1.0, 1.0 - min(abs(a1), abs(a2)));
		if (side) {
			float deep = clamp(1.0 - hz / zmax, 0.0, 1.0);
			float shaft = smoothstep(0.55, 1.0, sin((w.x + w.y * 0.45) * 0.16 + 0.8 * sin(TIME * 0.35))) * (1.0 - deep);
			float slant = mod(w.x - w.y * 0.8, 74.0);
			float shine = (slant > 5.0 && slant < 9.0) || (slant > 11.0 && slant < 12.5) ? 0.13 : 0.0;
			col = albedo * (1.1 - 0.75 * deep) + vec3(0.5, 0.6, 0.6) * (shaft * 0.5 + net * 0.25 + shine * 2.0);
			alpha *= 0.2 + 0.2 * deep + 0.12 * shaft + shine;
		} else {
			col = albedo * 1.15 + vec3(0.45, 0.55, 0.55) * net;
			alpha *= 0.24 + 0.16 * net;
		}
	}
	COLOR = casting ? vec4(0.0, 0.004, 0.02, cast_dark) : vec4(col, alpha);
	}
	}
}
