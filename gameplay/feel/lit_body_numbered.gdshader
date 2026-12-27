// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded;
// As `lit_body.gdshader`, for a creature's sprite that carries its body's number (gameplay/feel/lit_bodies.gd): so all
// of a body asks the rooms' long shades from the one place it stands on, however bodies crowd. A shader of its own, for
// every sprite drawn with one that has an instance uniform takes a place in the renderer's table, wanted or not, and
// the web's holds about 250 (`LitBodies.numbers_most`).

#include "res://gameplay/feel/lit_body.gdshaderinc"

// Its body's actor id and 1.
instance uniform int shade_body = 0;

void vertex() {
	LIT_BODY_VERTEX(shade_body)
}

void fragment() {
	// (Its eyes, on a shared page, keep their own colours.)
	if (page_lit(REGION_RECT, TEXTURE_PIXEL_SIZE) < 1.5) {
		LIT_BODY(1.0)
	}
}
