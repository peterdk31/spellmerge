// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded;
// What lit_body.gdshaderinc reads off a region (`page_lit`), as a red the smoke test counts (renderer_shaders.gd).

#include "res://gameplay/feel/lit_body.gdshaderinc"

void fragment() {
	COLOR = vec4(page_lit(REGION_RECT, TEXTURE_PIXEL_SIZE) * 0.25 + 0.25, 0.0, 0.0, 1.0);
}
