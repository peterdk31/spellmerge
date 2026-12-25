// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;

// Gust's far half: the whirl behind the body (gust.gdshader draws its near one).

#include "res://gameplay/feel/status_look.gdshaderinc"

#include "res://content/statuses/gust/whirl.gdshaderinc"

void vertex() {
	STATUS_ROW
}

void fragment() {
	Body b = STATUS_FLOOR;
	COLOR = whirl(b, b.p - vec2(b.tail.x, 0.0), -1.0);
}
