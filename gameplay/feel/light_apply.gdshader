// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_mul;

// Spell light on the world (gameplay/feel/spell_light.gd; docs/milestones/spell-spectacle.md,
// P3a, P3b): one rect over the whole view, drawn above the room and the bodies and under every
// shot, effect and telegraph, that multiplies what is under it by the light's factor: the room's
// `ambient` plus the light, in the light's own hue, cut into `bands` (light_apply.gdshaderinc).
// Where nothing is lit and the ambient is 1.0 nothing is drawn: the room looks as it does without
// spell light until something glows.
//
// The factor is worked out at half the picture's resolution each way, into the target of the view
// this is drawn in (light_factor.gdshader, light_targets.gd; the owner's choice of 2026-12-14, after
// the drawing audit, #1315), and only read back here, whole: a texel lights a 2x2 block of pixels, on
// texels fixed to the world. It is read by `texelFetch`, kept inside the target, not through a sampler:
// on the web's software renderer a sampled read of the whole picture cost about 30 ms a frame, a fetch
// about 4. The view is told as the light's readers tell theirs (light_views.gdshaderinc's
// `light_view_of`), once a vertex.
//
// It multiplies by blending (dst x src), not by reading the screen (the owner, 2026-12-14: the read
// cost 3-6 ms a frame on the web's software GL): the factor is clamped to 1 a channel, so a light
// tints and darkens toward what the art is as drawn, never brightens past it. A hole's lens, which
// needs the picture, is drawn just before this by warp_lens.gdshader, from a copy of its own rect
// alone (gameplay/feel/warp_lens.gd).

#define LIGHT_VIEW_IN_VERTEX
#include "res://gameplay/feel/light_views.gdshaderinc"

// Each view's half-resolution target (LightTargets.TEXTURES) and where a picture's pixel falls in it
// (LightTargets.PLACES: xy what its half place is moved by, in texels; zw one over the target's size).
global uniform sampler2D light_target_0 : filter_nearest, repeat_disable;
global uniform sampler2D light_target_1 : filter_nearest, repeat_disable;
global uniform sampler2D light_target_2 : filter_nearest, repeat_disable;
global uniform sampler2D light_target_3 : filter_nearest, repeat_disable;
global uniform vec4 light_target_at_0;
global uniform vec4 light_target_at_1;
global uniform vec4 light_target_at_2;
global uniform vec4 light_target_at_3;
// How much smaller the targets are than their views (LightTargets.SCALE: 2, or 1 at full size, the
// performance overlay's switch).
global uniform float light_target_scale;

// The view this is drawn in, found once a vertex.
varying flat int light_view;

void vertex() {
	light_view = light_view_of(CANVAS_MATRIX, SCREEN_MATRIX);
}

void fragment() {
	// The picture's pixel at half the resolution, in the view's target.
	vec2 half_px = SCREEN_UV / SCREEN_PIXEL_SIZE / max(light_target_scale, 1.0);
	vec4 at;
	if (light_view == 0) {
		at = light_target_at_0;
	} else if (light_view == 1) {
		at = light_target_at_1;
	} else if (light_view == 2) {
		at = light_target_at_2;
	} else {
		at = light_target_at_3;
	}
	// The texel the pixel falls in, kept inside the target (a whole texel: read as it is, no filter).
	ivec2 texel = clamp(ivec2(floor(half_px + at.xy)), ivec2(0), ivec2(round(1.0 / max(at.zw, vec2(1.0e-6)))) - ivec2(1));
	vec4 worked;
	if (light_view == 0) {
		worked = texelFetch(light_target_0, texel, 0);
	} else if (light_view == 1) {
		worked = texelFetch(light_target_1, texel, 0);
	} else if (light_view == 2) {
		worked = texelFetch(light_target_2, texel, 0);
	} else {
		worked = texelFetch(light_target_3, texel, 0);
	}
	vec3 factor = worked.rgb;
	// Nothing drawn where the factor is 1 every channel (no dark, or a light that would only brighten),
	// nor where the target holds no factor (not drawn yet: cleared, see-through).
	if (worked.a < 0.5 || min(factor.r, min(factor.g, factor.b)) >= 0.999) {
		discard;
	}
	COLOR = vec4(factor, 1.0);
}
