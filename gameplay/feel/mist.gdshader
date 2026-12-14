// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// A room's low floor mist (gameplay/feel/mist.gd; docs/milestones/atmosphere.md, F; RoomMist): one
// rect over the room, under the bodies and over the floor, its cover, its marks and the bodies'
// shadows, and under the spell light's apply rect, so the room's dark darkens it and the light's
// bands light it as they light the floor. Soft and see-through: the owner's one exception to the
// pixel rules (2026-11-18, docs/STYLE.md).
//
// It is worked out, lit, at half the picture's resolution, into the target of the view this is drawn
// in (mist_density.gdshader, mist_targets.gd; the owner, 2026-12-14), and only read back here, with a
// soft (linear) filter: the mist is an effect, and may be soft (docs/STYLE.md, "Smooth"). The view is
// told as the light's readers tell theirs (light_views.gdshaderinc's `light_view_of`), once a vertex.

#define LIGHT_VIEW_IN_VERTEX
#include "res://gameplay/feel/light_views.gdshaderinc"

// Each view's half-resolution target (MistTargets.TEXTURES) and where a picture's pixel falls in it
// (MistTargets.PLACES: xy what its half place is moved by, in texels; zw one over the target's size).
global uniform sampler2D mist_target_0 : filter_linear, repeat_disable;
global uniform sampler2D mist_target_1 : filter_linear, repeat_disable;
global uniform sampler2D mist_target_2 : filter_linear, repeat_disable;
global uniform sampler2D mist_target_3 : filter_linear, repeat_disable;
global uniform vec4 mist_target_at_0;
global uniform vec4 mist_target_at_1;
global uniform vec4 mist_target_at_2;
global uniform vec4 mist_target_at_3;

// The view this is drawn in, found once a vertex.
varying flat int mist_view;

void vertex() {
	mist_view = light_view_of(CANVAS_MATRIX, SCREEN_MATRIX);
}

void fragment() {
	// The picture's pixel at half the resolution, in the view's target.
	vec2 half_px = 0.5 * SCREEN_UV / SCREEN_PIXEL_SIZE;
	vec4 mist;
	if (mist_view == 0) {
		mist = textureLod(mist_target_0, (half_px + mist_target_at_0.xy) * mist_target_at_0.zw, 0.0);
	} else if (mist_view == 1) {
		mist = textureLod(mist_target_1, (half_px + mist_target_at_1.xy) * mist_target_at_1.zw, 0.0);
	} else if (mist_view == 2) {
		mist = textureLod(mist_target_2, (half_px + mist_target_at_2.xy) * mist_target_at_2.zw, 0.0);
	} else {
		mist = textureLod(mist_target_3, (half_px + mist_target_at_3.xy) * mist_target_at_3.zw, 0.0);
	}
	if (mist.a < 0.004) {
		discard;
	}
	COLOR = mist;
}
