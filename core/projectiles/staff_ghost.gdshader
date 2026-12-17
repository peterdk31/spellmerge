// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// Feel's stand-ins and a staff's echoes, drawn as batches (gameplay/feel/stand_in_ghosts.gd; the
// owner, 2026-12-17: "Batch those next (one shared ghost shader)"): every copy of a body and every
// staff form they show is an instance of a batch (`Batches.multimesh()`), never a node and a
// material each. A batch a sheet (its texture a staff's head sheet, its frames `ghost_frames`)
// draws the copies on that sheet, each as the shots' sprite does (`shot_sprite.gdshaderinc`), and
// over each its staff's form as the form's own node's shader does (its include: a hammer, a spear,
// a scythe, a flail, a bazooka, claws, a chakram), its numbers its row of `ghost_rows`, or a whip's lash as its
// node's strokes draw it (`StaffWhip.lay`), its points its row. So a crowd of stand-ins is a draw a sheet. Blending is premultiplied, as theirs
// is. Warmed as a batch (BATCH).
//
// An instance's transform puts the mesh's unit quad (0 to 1, its UV the same) where it is drawn: a
// copy's sprite's rect, a form's square round the grip; a lash's is its grip, its quads placed from
// its row. Its colour and custom data:
//   a copy     COLOR the dissolve's colour (its caster's) and how opaque it is (an echo's fade);
//              INSTANCE_CUSTOM x how far fallen apart, y its glow, z 1 for its own colours (an
//              echo: no core colour) plus twice how far from its grip its staff is cut, in quarter
//              units (0: whole; a chakram's head become a ring, `StandInGhosts.add_copy`), w its
//              frame + 1 (negative: flipped across; never 0)
//   a form     COLOR unused; INSTANCE_CUSTOM x its kind (GHOST_* below), y its row of `ghost_rows`,
//              w 0 (a lash too)
// A form's row (`StandInGhosts.write_row`, eight RGBA float texels): its amount, size, glow and
// squash; its way (x, y), its reach and how many infusions; its glow's colour and how opaque it is;
// the corner its hammer's smush keeps (x, y) and where a flail's ball is from the grip (x, y); its
// infusions. A lash's (`StandInGhosts.add_lash`; its fade its COLOR's alpha): its five strokes'
// widths (four, then the cracker's with its thick segments' end and its cracker's first segment);
// the cracker's colour; its 33 points from its grip, two a texel.

#include "res://core/projectiles/shot_palette.gdshaderinc"
#include "res://core/projectiles/shot_sprite.gdshaderinc"

uniform float glow_strength = 1.0;

#include "res://core/projectiles/staff_hammer.gdshaderinc"
#include "res://core/projectiles/staff_spear.gdshaderinc"
#include "res://core/projectiles/staff_scythe.gdshaderinc"
#include "res://core/projectiles/staff_flail.gdshaderinc"
#include "res://core/projectiles/staff_bazooka.gdshaderinc"
#include "res://core/projectiles/staff_chakram.gdshaderinc"
#include "res://core/projectiles/staff_claws.gdshaderinc"

// The kinds of a batch's forms and strokes (`StandInGhosts.GHOST_*`).
const int GHOST_HAMMER = 1;
const int GHOST_SPEAR = 2;
const int GHOST_SCYTHE = 3;
const int GHOST_FLAIL = 4;
const int GHOST_LASH = 5;
const int GHOST_BAZOOKA = 6;
const int GHOST_CLAWS = 7;
const int GHOST_CHAKRAM = 8;
// The texel a lash's points start at, and where the mesh's lash quads start (their VERTEX x: 16 plus
// their segment; y their stroke; UV their corner).
const int LASH_POINTS_AT = 3;
const float LASH_QUADS = 16.0;
// A lash's strokes' colours but the cracker's (StaffWhip.shape).
uniform vec3 whip_outline = vec3(0.0);
uniform vec3 whip_leather = vec3(0.0);
uniform vec3 whip_leather_light = vec3(0.0);

// The sheet's frames (across, down).
uniform vec2 ghost_frames = vec2(1.0);
// The forms' rows (RGBA float, eight texels a row).
uniform sampler2D ghost_rows : filter_nearest, repeat_disable;

// A form's pixel from its grip (world units); a copy's UV is UV.
varying vec2 ghost_at;
// A copy's: its body (white, faded) and dissolve's colour; its dissolve, glow and own-colours flag.
// A form's or a lash's: its kind and row in x, y; a lash's stroke's colour and fade in ghost_a.
varying flat vec4 ghost_a;
varying flat vec4 ghost_b;

vec4 ghost_row(int row, int texel) {
	return texelFetch(ghost_rows, ivec2(texel, row), 0);
}

// Point `k` of the lash in row `row`.
vec2 lash_point(int row, int k) {
	vec4 two = ghost_row(row, LASH_POINTS_AT + k / 2);
	return k % 2 == 0 ? two.xy : two.zw;
}

void vertex() {
	ghost_a = COLOR;
	ghost_b = INSTANCE_CUSTOM;
	ghost_at = vec2(0.0);
	// The mesh is the unit quad, then a lash's quads (`StandInGhosts.MESH`): a lash draws only its
	// quads, the rest only the unit quad; the other quads are folded to nothing.
	bool lash = INSTANCE_CUSTOM.w == 0.0 && int(INSTANCE_CUSTOM.x + 0.5) == GHOST_LASH;
	bool lash_quad = VERTEX.x >= LASH_QUADS - 0.5;
	if (lash != lash_quad) {
		VERTEX = vec2(0.0);
	} else if (lash) {
		// A segment of one of its strokes, from its grip (its instance's transform puts it there), as
		// its node's polyline draws it: the outline (whole, then the thick end), the leather (the same),
		// the cracker, each its width across the segment and its colour.
		int row = int(INSTANCE_CUSTOM.y + 0.5);
		int k = int(VERTEX.x - LASH_QUADS + 0.5);
		int stroke = int(VERTEX.y + 0.5);
		vec4 widths = ghost_row(row, 0);
		vec4 more = ghost_row(row, 1);
		bool thick = k < int(more.y + 0.5);
		bool cracker = k >= int(more.z + 0.5);
		bool drawn = stroke == 0 || stroke == 2 || ((stroke == 1 || stroke == 3) && thick) || (stroke == 4 && cracker);
		float width = stroke == 0 ? widths.x : (stroke == 1 ? widths.y : (stroke == 2 ? widths.z : (stroke == 3 ? widths.w : more.x)));
		vec3 rgb = stroke < 2 ? whip_outline : (stroke == 2 ? whip_leather : (stroke == 3 ? whip_leather_light : ghost_row(row, 2).rgb));
		vec2 from = lash_point(row, k);
		vec2 to = lash_point(row, k + 1);
		vec2 along = to - from;
		float len = length(along);
		vec2 across = len > 0.0 ? vec2(-along.y, along.x) / len : vec2(0.0);
		VERTEX = drawn && len > 0.0 ? from + along * UV.x + across * width * (UV.y - 0.5) : vec2(0.0);
		ghost_a = vec4(rgb, COLOR.a);
	} else if (INSTANCE_CUSTOM.w == 0.0) {
		// A form: its pixel from the grip (the square's middle), in the world's axes (a stand-in's
		// staff never turns).
		ghost_at = mat2(MODEL_MATRIX[0].xy, MODEL_MATRIX[1].xy) * (VERTEX - vec2(0.5));
	} else {
		float code = INSTANCE_CUSTOM.w;
		float frame = abs(code) - 1.0;
		float across = max(ghost_frames.x, 1.0);
		vec2 cell = vec2(mod(frame, across), floor(frame / across));
		vec2 uv = vec2(code < 0.0 ? 1.0 - UV.x : UV.x, UV.y);
		UV = (cell + uv) / max(ghost_frames, vec2(1.0));
	}
}

void fragment() {
	if (ghost_b.w != 0.0) {
		// A copy: white-bodied, faded by its colour's alpha; its own colours (an echo's) or its
		// warm pixels white (a decoy's look).
		vec4 body = vec4(1.0, 1.0, 1.0, ghost_a.a);
		float quarters = floor(ghost_b.z * 0.5);
		bool own = ghost_b.z - quarters * 2.0 > 0.5;
		vec4 t = texture(TEXTURE, UV);
		if (quarters > 0.0) {
			// Its staff cut off past its head's foot, along its column's way (`StaffLook.tip_of`), from
			// its grip (`StaffLook.GRIP` of a 48-unit frame).
			vec2 frame_px = 1.0 / (TEXTURE_PIXEL_SIZE * max(ghost_frames, vec2(1.0)));
			vec2 px = floor(UV / TEXTURE_PIXEL_SIZE) + 0.5;
			vec2 cell = floor(px / frame_px);
			vec2 p = px - cell * frame_px - frame_px * vec2(24.0, 27.0) / 48.0;
			float column = cell.x;
			float angle = column * 6.28318531 / 16.0;
			float detail = frame_px.x / 48.0;
			if (dot(p, vec2(cos(angle), sin(angle))) > quarters * 0.25 * detail) {
				t = vec4(0.0);
			}
		}
		vec4 pixel = shot_sprite_pixel(t, floor(UV / TEXTURE_PIXEL_SIZE), body, !own, vec3(1.0), ghost_b.x, ghost_a.rgb);
		if (pixel.a < 0.5 && ghost_b.y > 0.0) {
			COLOR = shot_sprite_glow(SHOT_SPRITE_NEAR(TEXTURE, UV, TEXTURE_PIXEL_SIZE), body, ghost_b.x, ghost_a.rgb, ghost_b.y, vec4(0.0), glow_strength);
		} else {
			COLOR = pixel;
		}
	} else {
		int kind = int(ghost_b.x + 0.5);
		if (kind == GHOST_LASH) {
			// A stroke's segment: its colour, faded on its own, as a faded node's polylines are.
			COLOR = vec4(ghost_a.rgb * ghost_a.a, ghost_a.a);
		} else {
			int row = int(ghost_b.y + 0.5);
			vec4 made = ghost_row(row, 0);
			vec4 way = ghost_row(row, 1);
			vec4 glow = ghost_row(row, 2);
			vec4 more = ghost_row(row, 3);
			vec4 i0 = ghost_row(row, 4);
			vec4 i1 = ghost_row(row, 5);
			int count = int(way.w + 0.5);
			vec4 colour = vec4(0.0);
			if (kind == GHOST_HAMMER) {
				colour = staff_hammer_colour(ghost_at, made.x, made.y, made.w, way.xy, more.xy, way.z, glow.rgb, made.z, glow_strength, i0, i1, ghost_row(row, 6), ghost_row(row, 7), count);
			} else if (kind == GHOST_SPEAR) {
				colour = staff_spear_colour(ghost_at, made.x, made.y, way.xy, way.z, glow.rgb, made.z, glow_strength, i0, i1, count);
			} else if (kind == GHOST_SCYTHE) {
				colour = staff_scythe_colour(ghost_at, made.x, made.y, way.xy, way.z, glow.rgb, made.z, glow_strength, i0, i1, count);
			} else if (kind == GHOST_CHAKRAM) {
				// Its ring's middle where a flail's ball is; where its staff is cut in its squash's place.
				colour = staff_chakram_colour(ghost_at, made.x, made.y, way.xy, way.z, more.zw, made.w, TIME, glow.rgb, made.z, glow_strength, i0, i1, count);
			} else if (kind == GHOST_BAZOOKA) {
				colour = staff_bazooka_colour(ghost_at, made.x, made.y, way.xy, way.z, glow.rgb, made.z, glow_strength, i0, i1, count);
			} else if (kind == GHOST_CLAWS) {
				colour = staff_claws_colour(ghost_at, made.x, made.y, way.xy, way.z, glow.rgb, made.z, glow_strength, i0, i1, count);
			} else {
				colour = staff_flail_colour(ghost_at, made.x, made.y, way.xy, way.z, more.zw, glow.rgb, made.z, glow_strength, i0, i1, count);
			}
			// Premultiplied: faded as a whole.
			COLOR = colour * glow.a;
		}
	}
}
