// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// Feel's stand-ins and a staff's echoes, drawn as batches (gameplay/feel/stand_in_ghosts.gd; the
// owner, 2026-12-17: "Batch those next (one shared ghost shader)"): every copy of a body and every
// staff form they show is an instance of a batch (`Batches.multimesh()`), never a node and a
// material each. A batch a sheet (its texture a staff's head sheet, its frames `ghost_frames`)
// draws the copies on that sheet, each as the shots' sprite does (`shot_sprite.gdshaderinc`), and
// a copy whose staff is in a form as its staff's forms' node and the form's own node draw it (the
// owner, 2026-12-17: "it should morph the whole staff"): the copy's art reshaping into the form
// (staff_morph.gdshaderinc, the copy's own look on its reshaped pixels) and handing over to the
// weapon (its include: a hammer, a spear, a scythe, a flail, a bazooka, claws, a chakram, a katana; a whip's handle alone), its
// numbers its row of `ghost_rows`, and a whip's lash as its node's strokes draw it (`StaffWhip.lay`),
// its points its row. So a crowd of stand-ins is a draw a sheet. Blending is premultiplied, as theirs
// is. Warmed as a batch (BATCH).
//
// An instance's transform puts the mesh's unit quad (0 to 1, its UV the same) where it is drawn: a
// copy's sprite's rect, a form's square round the grip; a lash's is its grip, its quads placed from
// its row. Its colour and custom data:
//   a copy     COLOR the dissolve's colour (its caster's) and how opaque it is (an echo's fade);
//              INSTANCE_CUSTOM x how far fallen apart, y its glow, z 1 for its own colours (an
//              echo: no core colour), w its frame + 1 (negative: flipped across; never 0)
//   a form     COLOR unused; INSTANCE_CUSTOM x its kind (GHOST_* below), y its row of `ghost_rows`,
//              w 0 (a lash too); its copy is not drawn on its own (the form draws it, reshaping)
// A form's row (`StandInGhosts.write_row`, eight RGBA float texels): its amount, size, glow and
// squash; its way (x, y), its reach and how many infusions; its glow's colour and how opaque it is;
// the corner its hammer's smush keeps (x, y) and where a flail's ball is from the grip (x, y); its
// infusions; its copy's tint and opacity, its dissolve, glow, own-colours flag and frame code (as a
// copy's), its sprite's rect; its haft (`StaffForms.haft`); its outline's eight stations
// (`StaffForms.outline`); its sprite's scale; its staff's own outline's eight pairs
// (`StaffMorph.profile`). A lash's (`StandInGhosts.add_lash`; its fade its COLOR's alpha): its five strokes'
// widths (four, then the cracker's with its thick segments' end and its cracker's first segment);
// the cracker's colour; its 33 points from its grip, two a texel; all from LASH_AT (a whip's form,
// its handle, is the row's start).

#include "res://core/projectiles/shot_palette.gdshaderinc"
#include "res://core/projectiles/shot_sprite.gdshaderinc"

uniform float glow_strength = 1.0;

// The sheet's frames (across, down).
uniform vec2 ghost_frames = vec2(1.0);
// The forms' rows (RGBA float, ROW_TEXELS texels a row).
uniform sampler2D ghost_rows : filter_nearest, repeat_disable;

vec4 ghost_row(int row, int texel) {
	return texelFetch(ghost_rows, ivec2(texel, row), 0);
}

// Where a form's row has its copy's numbers, its haft, its outline and its sprite's scale
// (`StandInGhosts.ROW_COPY`...).
const int ROW_COPY = 8;
const int ROW_HAFT = 11;
const int ROW_OUTLINE = 12;
const int ROW_SCALE = 20;
const int ROW_STAFF = 21;
#define MORPH_STATION(i) ghost_row(m_row, ROW_OUTLINE + (i))
#define MORPH_STAFF(i) ghost_row(m_row, ROW_STAFF + (i))

#include "res://core/projectiles/staff_morph.gdshaderinc"
#include "res://core/projectiles/staff_hammer.gdshaderinc"
#include "res://core/projectiles/staff_spear.gdshaderinc"
#include "res://core/projectiles/staff_scythe.gdshaderinc"
#include "res://core/projectiles/staff_flail.gdshaderinc"
#include "res://core/projectiles/staff_bazooka.gdshaderinc"
#include "res://core/projectiles/staff_claws.gdshaderinc"
#include "res://core/projectiles/staff_chakram.gdshaderinc"
#include "res://core/projectiles/staff_katana.gdshaderinc"

// The kinds of a batch's forms and strokes (`StandInGhosts.GHOST_*`).
const int GHOST_HAMMER = 1;
const int GHOST_SPEAR = 2;
const int GHOST_SCYTHE = 3;
const int GHOST_FLAIL = 4;
const int GHOST_LASH = 5;
const int GHOST_BAZOOKA = 6;
const int GHOST_CLAWS = 7;
const int GHOST_CHAKRAM = 8;
const int GHOST_WHIP = 9;
const int GHOST_KATANA = 10;
// The texel a lash's points start at, and where the mesh's lash quads start (their VERTEX x: 16 plus
// their segment; y their stroke; UV their corner).
const int LASH_AT = 32;
const int LASH_POINTS_AT = 3;
const float LASH_QUADS = 16.0;
// A lash's strokes' colours but the cracker's (StaffWhip.shape).
uniform vec3 whip_outline = vec3(0.0);
uniform vec3 whip_leather = vec3(0.0);
uniform vec3 whip_leather_light = vec3(0.0);

// A form's pixel from its grip (world units); a copy's UV is UV.
varying vec2 ghost_at;
// A copy's: its body (white, faded) and dissolve's colour; its dissolve, glow and own-colours flag.
// A form's or a lash's: its kind and row in x, y; a lash's stroke's colour and fade in ghost_a.
varying flat vec4 ghost_a;
varying flat vec4 ghost_b;

// Point `k` of the lash in row `row`.
vec2 lash_point(int row, int k) {
	vec4 two = ghost_row(row, LASH_AT + LASH_POINTS_AT + k / 2);
	return k % 2 == 0 ? two.xy : two.zw;
}

// Where on its sheet (UV) the copy of row `m_row`, reshaped `amount` of the way into its form, shows
// at `at` (from the grip), its staff pointing `dir`, its tip `reach` out; z 0 where none does.
vec3 ghost_morph_uv(int m_row, vec2 at, vec2 dir, float reach, float amount) {
	vec2 from = staff_morph_source(at, dir, reach, staff_morph_shaped(amount), m_row);
	vec4 rect = ghost_row(m_row, ROW_COPY + 2);
	vec2 in_frame = (from / ghost_row(m_row, ROW_SCALE).xy - rect.xy) / rect.zw;
	if (any(lessThan(in_frame, vec2(0.0))) || any(greaterThanEqual(in_frame, vec2(1.0)))) {
		return vec3(0.0);
	}
	float code = ghost_row(m_row, ROW_COPY + 1).w;
	float frame = abs(code) - 1.0;
	float across = max(ghost_frames.x, 1.0);
	vec2 cell = vec2(mod(frame, across), floor(frame / across));
	in_frame.x = code < 0.0 ? 1.0 - in_frame.x : in_frame.x;
	return vec3((cell + in_frame) / max(ghost_frames, vec2(1.0)), 1.0);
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
		vec4 widths = ghost_row(row, LASH_AT);
		vec4 more = ghost_row(row, LASH_AT + 1);
		bool thick = k < int(more.y + 0.5);
		bool cracker = k >= int(more.z + 0.5);
		bool drawn = stroke == 0 || stroke == 2 || ((stroke == 1 || stroke == 3) && thick) || (stroke == 4 && cracker);
		float width = stroke == 0 ? widths.x : (stroke == 1 ? widths.y : (stroke == 2 ? widths.z : (stroke == 3 ? widths.w : more.x)));
		vec3 rgb = stroke < 2 ? whip_outline : (stroke == 2 ? whip_leather : (stroke == 3 ? whip_leather_light : ghost_row(row, LASH_AT + 2).rgb));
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
		// warm pixels white (a totem's look).
		vec4 body = vec4(1.0, 1.0, 1.0, ghost_a.a);
		vec4 pixel = shot_sprite_pixel(texture(TEXTURE, UV), floor(UV / TEXTURE_PIXEL_SIZE), body, ghost_b.z < 0.5, vec3(1.0), ghost_b.x, ghost_a.rgb);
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
				colour = staff_hammer_colour(ghost_at, made.y, made.w, way.xy, more.xy, way.z, glow.rgb, made.z, glow_strength, i0, i1, ghost_row(row, 6), ghost_row(row, 7), count);
			} else if (kind == GHOST_SPEAR) {
				colour = staff_spear_colour(ghost_at, made.y, way.xy, way.z, glow.rgb, made.z, glow_strength, i0, i1, count);
			} else if (kind == GHOST_SCYTHE) {
				colour = staff_scythe_colour(ghost_at, made.y, way.xy, way.z, glow.rgb, made.z, glow_strength, i0, i1, count);
			} else if (kind == GHOST_BAZOOKA) {
				colour = staff_bazooka_colour(ghost_at, made.y, way.xy, way.z, glow.rgb, made.z, glow_strength, i0, i1, count);
			} else if (kind == GHOST_KATANA) {
				colour = staff_katana_colour(ghost_at, made.y, way.xy, way.z, glow.rgb, made.z, glow_strength, i0, i1, count);
			} else if (kind == GHOST_CLAWS) {
				colour = staff_claws_colour(ghost_at, made.y, way.xy, way.z, glow.rgb, made.z, glow_strength, i0, i1, count);
			} else if (kind == GHOST_CHAKRAM) {
				// Its ring's middle where a flail's ball is.
				colour = staff_chakram_colour(ghost_at, made.y, way.xy, way.z, more.zw, TIME, glow.rgb, made.z, glow_strength, i0, i1, count, 0.0);
			} else if (kind == GHOST_FLAIL) {
				colour = staff_flail_colour(ghost_at, made.y, way.xy, way.z, more.zw, glow.rgb, made.z, glow_strength, i0, i1, count);
			}
			// The weapon where it has taken over, over its copy reshaping into it (already faded as
			// the copy is) or its haft; premultiplied, the weapon and haft faded as a whole.
			colour = staff_morph_weapon(colour, ghost_at, made.x);
			if (colour.a > 0.5) {
				COLOR = colour * glow.a;
			} else {
				vec4 under = vec4(0.0);
				if (staff_morph_taken(staff_morph_pixel(ghost_at), staff_morph_handed(made.x))) {
					// Its haft, bound in its first infusion's colour (its glow's with none).
					vec3 band = count > 0 ? i0.rgb : glow.rgb;
					under = staff_morph_haft(ghost_at, way.xy, way.z, ghost_row(row, ROW_HAFT), band) * glow.a;
				} else {
					// Its copy's own pixel, reshaped: as a copy draws it (faded as the copy is).
					vec3 at = ghost_morph_uv(row, ghost_at, way.xy, way.z, made.x);
					if (at.z > 0.5) {
						vec4 look = ghost_row(row, ROW_COPY);
						vec4 how = ghost_row(row, ROW_COPY + 1);
						vec4 body = vec4(1.0, 1.0, 1.0, look.a);
						under = shot_sprite_pixel(texture(TEXTURE, at.xy), floor(at.xy / TEXTURE_PIXEL_SIZE), body, how.z < 0.5, vec3(1.0), how.x, look.rgb);
						if (under.a < 0.5 && how.y > 0.0) {
							under = shot_sprite_glow(SHOT_SPRITE_NEAR(TEXTURE, at.xy, TEXTURE_PIXEL_SIZE), body, how.x, look.rgb, how.y, vec4(0.0), glow_strength);
						}
					}
				}
				COLOR = under + colour * glow.a;
			}
		}
	}
}
