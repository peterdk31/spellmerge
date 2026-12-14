// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
// PROTOTYPE (not for merging; the owner, 2026-12-14: "Let me see some screenshots"): the light
// pass without the screen read. A multiply blend (dst x src) tints and darkens; the factor is clamped
// to 1 a channel, so a light never brightens past the floor as drawn. The holes' warp lenses need the
// screen and are not drawn here.
render_mode blend_mul;

// Spell light on the world (gameplay/feel/spell_light.gd; docs/milestones/spell-spectacle.md,
// P3a, P3b): one rect over the whole view, drawn above the room and the bodies and under every
// shot, effect and telegraph, that multiplies what is under it by `ambient` plus the light
// buffer's light, in the light's own hue. How the light is cut is `bands`, by its brightest
// channel: 3 (the default) is three steps (dim: none; lit; bright), so a lit floor changes by
// whole bands, like a shade step; 2 is one step; more are more steps between `lit_from` and
// `bright_from`; 0 is no steps, a smooth gradient through the same light (through the steps'
// corners). The owner's choice between the two is open (2026-11-04). Where nothing is lit and the ambient is 1.0
// nothing is drawn: the room looks as it does without spell light until something glows.
//
// The one pass (the owner's decision of 2026-11-22): at any size of picture the factor is worked out
// here, a pixel at a time, from the grid, and the screen is read once; nothing is drawn for it first.
//
// It multiplies by reading the screen, not by blending: a multiply blend cannot brighten (its
// factor is clamped to 1 in an 8-bit target, the web's included), and light added on top would
// wash a dark floor out instead of lighting its colours.

// The light: the grid of the view it is drawn in, at the pixel's world point (light_views.gdshaderinc,
// light_grid.gdshaderinc; grid lighting).
#include "res://gameplay/feel/light_views.gdshaderinc"
#include "res://gameplay/feel/light_apply.gdshaderinc"
// The warp circles (SpellLight.set_warps; a hole's lens, gameplay/feel/hole_looks.gd): `warp_count` of
// `warps`, each a world point (x, y), the radius of the core round it (z, world pixels) and how far in
// its lens draws the floor (w, world pixels at the core's edge, any part of one). Outside the core, out
// to WARP_REACH of its radius (at least WARP_REACH_LEAST pixels), a pixel shows the picture further out
// along its ray from the point, w at the core's edge falling evenly to none at the lens's edge: the floor
// drawn in toward it with no seam, and a lens that deepens or shallows a little a frame as w and z
// change (the owner, 2026-12-04: smooth). Read on the art's pixels, nearest, no blending (no blur). The
// first circle a pixel is in is the one it shows. A fixed loop with no return inside it (both renderers,
// D1). MAX_WARPS is SpellLight.MAX_WARPS.
#define MAX_WARPS 8
#define WARP_REACH 1.5
#define WARP_REACH_LEAST 6.0
uniform vec4 warps[MAX_WARPS];
uniform int warp_count = 0;
// Where the pixel is in the world (the rect's own place through its transform: the world's).
varying vec2 world_at;
// The viewport's pixels a world pixel, each way (the canvas's scale): how far a warp's read moves
// (a varying, not a derivative: a derivative of SCREEN_UV is not one on every GPU's Compatibility path).
varying flat vec2 screen_per_world;

void vertex() {
	LIGHT_VIEW_FIND;
	world_at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	screen_per_world = vec2(length(CANVAS_MATRIX[0].xy), length(CANVAS_MATRIX[1].xy));
}

// The world point whose picture the art pixel `at` shows: `at` itself outside every warp circle.
vec2 warp_source(vec2 at) {
	vec2 from = at;
	for (int k = 0; k < MAX_WARPS; k++) {
		if (k >= warp_count) {
			break;
		}
		vec4 w = warps[k];
		vec2 off = at - w.xy;
		float d = length(off);
		float reach = max(WARP_REACH_LEAST, w.z * WARP_REACH);
		float out_by = d - w.z;
		if (d > 0.0 && out_by >= 0.0 && out_by < reach) {
			float push = w.w * (1.0 - out_by / reach);
			from = at + floor(off / d * push * ART_DETAIL + 0.5) / ART_DETAIL;
			// Found (a break, not a return from inside the loop).
			break;
		}
	}
	return from;
}

void fragment() {
	// An art pixel at a time (whole-pixel bands at any size of picture, as the mist and the tints; ART3:
	// a light's pool on the floor steps by the art's finer pixel).
	vec2 at = art_centre(world_at);
	vec2 uv_per_world = screen_per_world * SCREEN_PIXEL_SIZE;
	bool unchanged;
	vec3 factor = light_factor(view_light(at), at, unchanged);
	if (unchanged) {
		discard;
	}
	COLOR = vec4(min(factor, vec3(1.0)), 1.0);
}
