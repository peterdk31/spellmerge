// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha, world_vertex_coords;

// The Katana's cuts in a wizard's hands (content/spells/carriers/katana/: its `wizard_move`'s
// `look_shader`; the owner, 2026-12-31: "fast, straight cuts flash right in front of you"): each cut one
// long, thin, straight sliver of light, thickest at its middle and coming to a point at both ends.
// Feel's swing trails draw every cut in one batch with it, a row a cut (`CarrierFlurry.read_view`,
// swing_row.gdshaderinc): the row's origin is where the cut begins, its aim the way it goes and its
// reach how long it is; it has no arc.
//
// The blade is through in DRAWN seconds: the sliver runs out from its beginning to its end, white-hot;
// then it thins to a hairline and fades by LINE_LIFE (docs/STYLE.md, "Smooth"), so three or four
// cross at a time while the storm lasts. Its edge is the colour of its infusion, else of its player;
// an infused cut keeps its player's colour in its outermost pixel, so it reads as whose. Under it a soft glow
// that goes sooner (an effect's softness). Its thickness is a share of its length, so a bigger storm
// cuts thicker lines.

#include "res://core/projectiles/shot_palette.gdshaderinc"
#include "res://core/projectiles/shot_look.gdshaderinc"
#include "res://core/projectiles/swing_row.gdshaderinc"
#include "res://core/projectiles/prop_tops.gdshaderinc"

// The quad kinds (SWING_Q_* in swing_trails.gd), in UV.y.
const float Q_LINE = 1.0;
// The fragment's modes.
const float M_LIGHT = 0.0;
const float M_LINE = 1.0;
// Seconds the blade takes from end to end, a cut stays from its beginning on, and its light.
const float DRAWN = 0.035;
const float LINE_LIFE = 0.24;
const float LIGHT_LIFE = 0.16;
// Half its thickness at its middle, fresh: a share of its length.
const float HALF_THICK = 0.032;
// How wide its coloured edge is, in world units.
const float EDGE = 0.75;
// How much of an infused cut's thickness is white, and white or its lighter colour.
const float CORE = 0.35;
const float CORE_NEAR = 0.65;
// The square round it this far outside.
const float MARGIN = 9.0;

// The pixel in the world.
varying vec2 world;
varying flat float mode;
// The player's ramp.
varying flat vec3 p_hi;
varying flat vec3 p_mid;

void vertex() {
	// Its cut, from its row in the batch (swing_row.gdshaderinc).
	SwingRow S = swing_row(MODEL_MATRIX, INSTANCE_CUSTOM, INSTANCE_ID);
	SWING_SET(S);
	Look L = look_from_color(COLOR, INSTANCE_CUSTOM.rgb, S.seed, true);
	SET_LOOK(L);
	int pi = int(L.player);
	p_hi = P_LIGHT[pi];
	p_mid = P_BASE[pi];
	int slot = int(floor(UV.x));
	float quad = floor(UV.y);
	vec2 corner = vec2(fract(UV.x) > 0.5 ? 1.0 : 0.0, fract(UV.y) > 0.5 ? 1.0 : 0.0);
	// A narrow box along the cut; folded away when there is nothing to draw.
	bool shown = slot == 0 && S.reach > 0.0;
	vec2 side = vec2(-S.dir.y, S.dir.x);
	float wide = S.reach * HALF_THICK + MARGIN;
	vec2 at = S.origin + S.dir * mix(-MARGIN, S.reach + MARGIN, corner.x) + side * mix(-wide, wide, corner.y);
	VERTEX = shown ? at : vec2(-1.0e6);
	world = VERTEX;
	mode = quad == Q_LINE ? M_LINE : M_LIGHT;
	TOPS_PLACE(VERTEX, MODEL_MATRIX[3].y);
}

// ---- Fragments ----
// Small on purpose (core/README.md, "The shot shaders"): no loops.

void fragment() {
	vec4 colour = vec4(0.0);
	vec2 v = art_centre(world) - swing_origin;
	// How far along the cut the pixel is (0 where it began, 1 its end), and how far off its middle line.
	float along = dot(v, swing_dir) / max(swing_reach, 0.001);
	float off = abs(dot(v, vec2(-swing_dir.y, swing_dir.x)));
	bool on_line = along >= 0.0 && along <= 1.0 && along * DRAWN <= swing_now;
	float u = clamp(swing_now / LINE_LIFE, 0.0, 1.0);
	// To a point at both ends; the whole of it thinning as it goes.
	float point = 1.0 - abs(along * 2.0 - 1.0);
	float half_w = swing_reach * HALF_THICK * point * (1.0 - u * u);
	vec3 edge_near = plain > 0.5 ? p_hi : hi;
	vec3 edge_far = plain > 0.5 ? p_mid : mid;
	if (mode < M_LIGHT + 0.5) {
		if (along >= -0.1 && along <= 1.1 && swing_now < LIGHT_LIFE) {
			float f = 1.0 - swing_now / LIGHT_LIFE;
			float lit = 0.5 * f * f * falloff(max(off - half_w, 0.0), 8.0) * clamp(point * 3.0, 0.0, 1.0);
			colour = vec4(glow * lit * swing_glow * glow_strength, 0.0);
		}
	} else if (on_line && u < 1.0) {
		// (At least an art pixel wide while it is there: a hairline to its points.)
		float shown_w = max(half_w, 0.5 / ART_DETAIL);
		float alpha = 1.0 - smoothstep(0.45, 1.0, u);
		if (off <= shown_w) {
			// (An infused one is its element's colour round a white-hot middle.)
			colour = vec4(plain > 0.5 || off <= shown_w * CORE ? BONE_LIGHT : (off <= shown_w * CORE_NEAR ? edge_near : edge_far), 1.0) * alpha;
		} else if (off <= shown_w + EDGE * clamp(point * 6.0, 0.0, 1.0)) {
			vec3 rgb = off <= shown_w + EDGE * 0.5 ? (plain > 0.5 ? edge_near : edge_far) : (plain > 0.5 ? edge_far : p_mid);
			colour = vec4(rgb, 1.0) * alpha;
		}
	}
	COLOR = colour;
	COLOR *= tops_shown();
}
