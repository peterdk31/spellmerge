// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded;
// A body's or a prop's own sprite, drawn as with no material, with the spells' light on it (gameplay/feel/
// lit_bodies.gd puts it on; the owner, 2026-12-26: "Glowing edges"). A spell before it (nearer the picture's foot)
// lights its face, the side toward it most; one behind it only its edge. What the sprite draws bright (eyes, runes,
// lamps) is left its own colour. One material for every prop and one for every creature, so they share draw calls as
// they did with none: where a sprite stands is read off its own quad (its lowest corner).

#include "res://gameplay/feel/lit_body.gdshaderinc"

// A creature takes the light softer than a stone, and less of its colour.
uniform float body = 0.0;
// TRIAL: drawn by lines, with no picture to light: the room's shade alone.
uniform bool drawn = false;

void vertex() {
	LIT_BODY_VERTEX
}

void fragment() {
	if (drawn) {
		vec2 stands_at = shade_ground_of(shade_number, at_world);
		vec4 shade = room_shade_at(vec2(at_world.x, stands_at.y), max(stands_at.y - at_world.y, 0.0));
		COLOR.rgb *= mix(vec3(1.0), shade.rgb * 1.5, shade.a * BODY_TAKES);
	} else {
		LIT_BODY(body)
	}
}
