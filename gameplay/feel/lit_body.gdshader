// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded;
// A body's or a prop's own sprite, drawn as with no material, with the spells' light on it (gameplay/feel/
// lit_bodies.gd puts it on; the owner, 2026-12-26: "Glowing edges"). A spell before it (nearer the picture's foot)
// lights its face, the side toward it most; one behind it only its edge. What the sprite draws bright (eyes, runes,
// lamps) is left its own colour. A few materials for all of them (a prop's, a creature's, and on the web one
// for all that is on a shared page), so they share draw calls: where a sprite stands is read off its own quad (its lowest corner).

#include "res://gameplay/feel/lit_body.gdshaderinc"

// A creature (1) takes the light softer than a stone (0), and less of its colour. Below 0: what is drawn from a shared
// page, whose region says which it is, or that it keeps its own colours (core/base/texture_page.gd, `Lit`).
uniform float body = 0.0;

void vertex() {
	// (A creature's sprite looks for the body it is a part of, and so does what may be one; a prop stands where it is drawn.)
	LIT_BODY_VERTEX(abs(body) > 0.5 ? 0 : -1)
}

void fragment() {
	float lit_as = body < 0.0 ? page_lit(REGION_RECT, TEXTURE_PIXEL_SIZE) : body;
	if (lit_as < 1.5) {
		LIT_BODY(lit_as)
	}
}
