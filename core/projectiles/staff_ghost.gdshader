// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// Feel's stand-ins and a staff's echoes, drawn as batches (gameplay/feel/stand_in_ghosts.gd; the
// owner, 2026-12-17: "Batch those next (one shared ghost shader)"): every copy of a body and every
// staff form they show is an instance of a batch (`Batches.multimesh()`), never a node and a
// material each. A batch a sheet (its texture a staff's head sheet, its frames `ghost_frames`)
// draws the copies on that sheet, each as the shots' sprite does (`shot_sprite.gdshaderinc`), and
// over each its staff's form as the form's own node's shader does (its include: a hammer, a spear,
// a scythe, a flail), its numbers its row of `ghost_rows`, or a whip's lash as its strokes, one
// instance a line. So a crowd of stand-ins is a draw a sheet. Blending is premultiplied, as theirs
// is. Warmed as a batch (BATCH).
//
// An instance's transform puts the unit quad (0 to 1, its UV the same) where it is drawn: a copy's
// sprite's rect, a form's square round the grip, a stroke's rect. Its colour and custom data:
//   a copy     COLOR the dissolve's colour (its caster's) and how opaque it is (an echo's fade);
//              INSTANCE_CUSTOM x how far fallen apart, y its glow, z 1 for its own colours (an
//              echo: no core colour), w its frame + 1 (negative: flipped across; never 0)
//   a form     COLOR unused; INSTANCE_CUSTOM x its kind (GHOST_* below), y its row of `ghost_rows`,
//              w 0
//   a stroke   COLOR its colour and how opaque; INSTANCE_CUSTOM x GHOST_STROKE, w 0
// A form's row (`StandInGhosts.write_row`, eight RGBA float texels): its amount, size, glow and
// squash; its way (x, y), its reach and how many infusions; its glow's colour and how opaque it is;
// the corner its hammer's smush keeps (x, y) and where a flail's ball is from the grip (x, y); its
// infusions.

#include "res://core/projectiles/shot_palette.gdshaderinc"
#include "res://core/projectiles/shot_sprite.gdshaderinc"

uniform float glow_strength = 1.0;

#include "res://core/projectiles/staff_hammer.gdshaderinc"
#include "res://core/projectiles/staff_spear.gdshaderinc"
#include "res://core/projectiles/staff_scythe.gdshaderinc"
#include "res://core/projectiles/staff_flail.gdshaderinc"

// The kinds of a batch's forms and strokes (`StandInGhosts.GHOST_*`).
const int GHOST_STROKE = 0;
const int GHOST_HAMMER = 1;
const int GHOST_SPEAR = 2;
const int GHOST_SCYTHE = 3;
const int GHOST_FLAIL = 4;

// The sheet's frames (across, down).
uniform vec2 ghost_frames = vec2(1.0);
// The forms' rows (RGBA float, eight texels a row).
uniform sampler2D ghost_rows : filter_nearest, repeat_disable;

// A form's pixel from its grip (world units); a copy's UV is UV.
varying vec2 ghost_at;
// A copy's: its body (white, faded) and dissolve's colour; its dissolve, glow and own-colours flag.
// A form's: its kind and row in x, y. A stroke's colour is COLOR.
varying flat vec4 ghost_a;
varying flat vec4 ghost_b;

void vertex() {
	ghost_a = COLOR;
	ghost_b = INSTANCE_CUSTOM;
	ghost_at = vec2(0.0);
	if (INSTANCE_CUSTOM.w == 0.0) {
		// A form or a stroke: its pixel from the grip (the square's middle), in the world's axes (a
		// stand-in's staff never turns).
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

vec4 ghost_row(int row, int texel) {
	return texelFetch(ghost_rows, ivec2(texel, row), 0);
}

void fragment() {
	if (ghost_b.w != 0.0) {
		// A copy: white-bodied, faded by its colour's alpha; its own colours (an echo's) or its
		// warm pixels white (a decoy's look).
		vec4 body = vec4(1.0, 1.0, 1.0, ghost_a.a);
		vec4 pixel = shot_sprite_pixel(texture(TEXTURE, UV), floor(UV / TEXTURE_PIXEL_SIZE), body, ghost_b.z < 0.5, vec3(1.0), ghost_b.x, ghost_a.rgb);
		if (pixel.a < 0.5 && ghost_b.y > 0.0) {
			COLOR = shot_sprite_glow(SHOT_SPRITE_NEAR(TEXTURE, UV, TEXTURE_PIXEL_SIZE), body, ghost_b.x, ghost_a.rgb, ghost_b.y, vec4(0.0), glow_strength);
		} else {
			COLOR = pixel;
		}
	} else {
		int kind = int(ghost_b.x + 0.5);
		if (kind == GHOST_STROKE) {
			// Premultiplied: faded as a whole.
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
			} else {
				colour = staff_flail_colour(ghost_at, made.x, made.y, way.xy, way.z, more.zw, glow.rgb, made.z, glow_strength, i0, i1, count);
			}
			// Premultiplied: faded as a whole.
			COLOR = colour * glow.a;
		}
	}
}
