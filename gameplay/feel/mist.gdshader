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
// soft (linear) filter worked out by hand from four fetches (`mist_read`): the mist is an effect, and
// may be soft (docs/STYLE.md, "Smooth"). The view is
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

// The target's colour at the half place `half_px` (texels, moved by `at`'s xy), filtered as the
// sampler's linear filter would (the four nearest texels' middles, weighed by where it lies between
// them, clamped to the edge) from four `texelFetch`es kept inside the target: on the web's software
// renderer a sampled read of a whole picture cost several times as much (the light's read-back,
// #1321). `at`'s zw is one over the target's size.
vec4 mist_read(sampler2D target, vec4 at, vec2 half_px) {
	ivec2 last = ivec2(round(1.0 / max(at.zw, vec2(1.0e-6)))) - ivec2(1);
	vec2 from = half_px + at.xy - 0.5;
	vec2 corner = floor(from);
	vec2 t = from - corner;
	ivec2 lo = clamp(ivec2(corner), ivec2(0), last);
	ivec2 hi = clamp(ivec2(corner) + ivec2(1), ivec2(0), last);
	vec4 top = mix(texelFetch(target, lo, 0), texelFetch(target, ivec2(hi.x, lo.y), 0), t.x);
	vec4 bottom = mix(texelFetch(target, ivec2(lo.x, hi.y), 0), texelFetch(target, hi, 0), t.x);
	return mix(top, bottom, t.y);
}

void fragment() {
	// The picture's pixel at half the resolution, in the view's target.
	vec2 half_px = 0.5 * SCREEN_UV / SCREEN_PIXEL_SIZE;
	vec4 mist;
	if (mist_view == 0) {
		mist = mist_read(mist_target_0, mist_target_at_0, half_px);
	} else if (mist_view == 1) {
		mist = mist_read(mist_target_1, mist_target_at_1, half_px);
	} else if (mist_view == 2) {
		mist = mist_read(mist_target_2, mist_target_at_2, half_px);
	} else {
		mist = mist_read(mist_target_3, mist_target_at_3, half_px);
	}
	if (mist.a < 0.004) {
		discard;
	}
	COLOR = mist;
}
