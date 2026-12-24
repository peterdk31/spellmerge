// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;

// Gust: a small whirl of wind round the foot, lifting leaves: a body so light that every shove throws it
// further. This is its near half; the far one goes behind the body (gust_floor.gdshader).

#include "res://gameplay/feel/status_look.gdshaderinc"

#include "res://content/statuses/gust/whirl.gdshaderinc"

void vertex() {
	STATUS_ROW
}

void fragment() {
	Body b = STATUS_BODY;
	COLOR = eyes_clear(b, whirl(b, b.p - vec2(b.tail.x, max(b.tail.y, b.head.y)), 1.0));
}
