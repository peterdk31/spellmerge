// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;

// Freeze's floor: the frost the block stands frozen in, thinning out to specks.

#include "res://gameplay/feel/status_look.gdshaderinc"

void vertex() {
	STATUS_ROW
}

void fragment() {
	Body b = STATUS_FLOOR;
	vec2 q = b.p - vec2((b.tail.x + b.head.x) * 0.5, 0.0);
	float wide = abs(b.up.x) * b.tall * 0.5 + b.widest * abs(b.up.y) + 12.0 * b.k;
	float r = length(q * vec2(1.0, 1.9)) / max(wide * smoothstep(0.0, 1.0, b.shown), 0.01);
	float rime = 0.6 * noise2(q * 0.3 + b.seed * 40.0) + 0.4 * noise2(q * 0.9 + b.seed * 9.0);
	float thick = 1.0 - r - 0.55 * (rime - 0.35);
	vec4 drawn = thick > 0.25 ? solid(shades[2], 0.6) : (thick > 0.0 ? solid(shades[1], 0.4) : vec4(0.0));
	if (thick > -0.2 && hash2(floor(q * 2.0)) > 0.93) {
		drawn = solid(WHITE_HOT, 0.8);
	}
	COLOR = r < 1.0 ? drawn * (1.0 - b.gone * b.gone) : vec4(0.0);
}
