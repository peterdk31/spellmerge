// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded;

// The spell light's factor (gameplay/feel/spell_light.gd, light_targets.gd; the owner's choice of
// 2026-12-14, half-size light): what the apply rect (light_apply.gdshader) multiplies the picture by,
// worked out into each view's half-resolution target, a texel at a time: the room's dark plus the light
// in its hue, cut into its bands, leaning toward each room's tint (light_apply.gdshaderinc). A factor
// over 1 is clamped (a light lifts the dark back toward the art, never past it); where nothing is
// lit and there is no dark the factor is 1, which the apply rect draws nothing for.
//
// The light: the grid of the view whose target this is drawn in (half_targets.gdshaderinc, by the
// target's canvas transform, LightTargets.KEYS), at the texel's world point (light_grid.gdshaderinc).

#include "res://gameplay/feel/light_grid.gdshaderinc"
#include "res://gameplay/feel/half_targets.gdshaderinc"
#include "res://gameplay/feel/light_apply.gdshaderinc"

// Each target's canvas transform (LightTargets.KEYS: its scale, its origin x and y; far off for a
// target not drawn).
global uniform vec4 light_target_key_0;
global uniform vec4 light_target_key_1;
global uniform vec4 light_target_key_2;
global uniform vec4 light_target_key_3;

varying vec2 world_at;
// The light's grid of the view this target is drawn for, found once a vertex.
varying flat vec4 factor_grid_at;
varying flat vec2 factor_grid_cells;

void vertex() {
	int k = half_target_view_of(CANVAS_MATRIX, light_target_key_0, light_target_key_1, light_target_key_2, light_target_key_3);
	factor_grid_at = grid_view_of(k);
	factor_grid_cells = grid_cells_of(k);
	world_at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	// An art pixel at a time (whole-pixel bands; ART3), as it was worked out a picture's pixel at a time.
	vec2 at = art_centre(world_at);
	bool unchanged;
	vec3 factor = min(light_factor(grid_light_in(factor_grid_at, factor_grid_cells, at), at, unchanged), vec3(1.0));
	COLOR = vec4(unchanged ? vec3(1.0) : factor, 1.0);
}
