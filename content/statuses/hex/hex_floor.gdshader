// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;

// Hex's far half: the runes behind the body (hex.gdshader draws the near ones and the eye).

#include "res://gameplay/feel/status_look.gdshaderinc"

#include "res://content/statuses/hex/ring.gdshaderinc"

void vertex() {
	STATUS_ROW
}

void fragment() {
	Body b = STATUS_FLOOR;
	COLOR = rune_ring(b, b.p - mix(b.tail, b.head, 0.3), -1.0);
}
