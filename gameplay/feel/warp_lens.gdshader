// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;

// One warp circle's lens (gameplay/feel/warp_lens.gd; a hole's, gameplay/feel/hole_looks.gd): a rect
// over the circle's lens alone, drawn just after a BackBufferCopy of that rect and just before the
// light's apply rect (light_apply.gdshader), which multiplies what it draws by the light where it is
// drawn. `warp` is a world point (x, y), the radius of the core round it (z, world pixels) and how far
// in its lens draws the floor (w, world pixels at the core's edge, any part of one). Outside the core,
// out to WARP_REACH of its radius (at least WARP_REACH_LEAST pixels), a pixel shows the picture further
// out along its ray from the point, w at the core's edge falling evenly to none at the lens's edge:
// the floor drawn in toward it with no seam, and a lens that deepens or shallows a little a frame as
// w and z change (the owner, 2026-12-04: smooth). Read on the art's pixels, nearest, no blending (no
// blur). Elsewhere (the core, past the lens) nothing is drawn. WARP_REACH and WARP_REACH_LEAST are
// WarpLens.REACH and REACH_LEAST.

#include "res://core/display/art_detail.gdshaderinc"
#define WARP_REACH 1.5
#define WARP_REACH_LEAST 6.0
uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec4 warp = vec4(0.0);
// Where the pixel is in the world (the rect's own place through its transform: the world's).
varying vec2 world_at;
// The viewport's pixels a world pixel, each way (the canvas's scale): how far the read moves (a
// varying, not a derivative: a derivative of SCREEN_UV is not one on every GPU's Compatibility path).
varying flat vec2 screen_per_world;

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	screen_per_world = vec2(length(CANVAS_MATRIX[0].xy), length(CANVAS_MATRIX[1].xy));
}

void fragment() {
	// An art pixel at a time (whole-pixel steps at any size of picture, as the light).
	vec2 at = art_centre(world_at);
	vec2 off = at - warp.xy;
	float d = length(off);
	float reach = max(WARP_REACH_LEAST, warp.z * WARP_REACH);
	float out_by = d - warp.z;
	if (d <= 0.0 || out_by < 0.0 || out_by >= reach) {
		discard;
	}
	float push = warp.w * (1.0 - out_by / reach);
	vec2 from = at + floor(off / d * push * ART_DETAIL + 0.5) / ART_DETAIL;
	if (from == at) {
		discard;
	}
	vec2 uv_per_world = screen_per_world * SCREEN_PIXEL_SIZE;
	COLOR = vec4(texture(screen, SCREEN_UV + (from - world_at) * uv_per_world).rgb, 1.0);
}
