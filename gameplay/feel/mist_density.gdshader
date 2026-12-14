// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

// A room's low floor mist, worked out at half the picture's resolution (gameplay/feel/mist.gd;
// mist_targets.gd; the owner, 2026-12-14): drawn into each view's half-resolution target, never into the
// picture, and read back softly by the mist's own rect (mist.gdshader). Its colour, premultiplied by
// how much it hides, is held there; rooms side by side lie over each other as they would on the picture.
//
// - **How thick it is:** mist_density.gdshaderinc (where it lies, its billows, what pushes and parts it).
// - **Lit:** the spell light's grid of the view the target is drawn for (`mist_view_of`: the target whose
//   canvas transform it is drawn through, MistTargets.KEYS) under each texel's world point brings it out
//   and tints it the light's colour, so it glows warm in a candle's pool, in a wizard's hat colour round
//   their staff, and flares as a fireball passes. The light is smooth over its cells, so half the
//   resolution reads it as the whole one did.

#include "res://gameplay/feel/mist_density.gdshaderinc"
#include "res://gameplay/feel/light_grid.gdshaderinc"

// Each target's canvas transform (MistTargets.KEYS: its scale, its origin x and y; far off for a target
// not drawn).
global uniform vec4 mist_target_key_0;
global uniform vec4 mist_target_key_1;
global uniform vec4 mist_target_key_2;
global uniform vec4 mist_target_key_3;

uniform float in_dark = 0.5;
uniform float lit = 1.0;
// The floor's bright step (SpellLight.BRIGHT_FROM): a light this bright brings the mist out fully.
uniform float bright_from = 0.45;

varying vec2 world;
// The light's grid of the view this target is drawn for, found once a vertex.
varying flat vec4 mist_grid_at;
varying flat vec2 mist_grid_cells;

// The view whose target this is drawn in: the one whose target's canvas transform is nearest `canvas`.
int mist_view_of(mat4 canvas) {
	int best = 0;
	float nearest = 1.0e30;
	for (int k = 0; k < 4; k++) {
		vec4 v = k == 0 ? mist_target_key_0 : (k == 1 ? mist_target_key_1 : (k == 2 ? mist_target_key_2 : mist_target_key_3));
		float d = abs(canvas[0][0] - v.x) * 4096.0 + abs(canvas[3][0] - v.y) + abs(canvas[3][1] - v.z);
		if (d < nearest) {
			nearest = d;
			best = k;
		}
	}
	return best;
}

void vertex() {
	int k = mist_view_of(CANVAS_MATRIX);
	mist_grid_at = grid_view_of(k);
	mist_grid_cells = grid_cells_of(k);
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float density = mist_density(world);
	if (density < 0.004) {
		discard;
	}
	vec3 shine = grid_light_in(mist_grid_at, mist_grid_cells, art_centre(world));
	float most = max(shine.r, max(shine.g, shine.b));
	float bright = clamp(most / bright_from, 0.0, 1.0) * lit;
	vec3 hue = most > 0.001 ? shine / most : vec3(1.0);
	float shown = clamp(bright, 0.0, 1.0);
	vec3 tint = mix(colour, colour * 0.5 + hue * 0.6, shown * 0.8) * (1.0 + 0.25 * bright);
	float alpha = density * mix(in_dark, 1.0, shown);
	COLOR = vec4(min(tint, vec3(1.0)) * alpha, alpha);
}
