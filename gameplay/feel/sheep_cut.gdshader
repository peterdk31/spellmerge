// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded;
// What a body's own parts are drawn with while it is a sheep (gameplay/feel/sheep_look.gd): they sink into the wool,
// and only what stands up out of it is drawn. Lit as every body's (lit_body.gdshaderinc).

#include "res://gameplay/feel/lit_body.gdshaderinc"
#include "res://core/display/time_drain.gdshaderinc"

// Where the body stands, how far its parts are moved, and how high over its feet it is cut (world units).
uniform vec2 feet = vec2(0.0);
uniform vec2 moved = vec2(0.0);
uniform float cut = -100.0;
// The wool's half width: farther out the cut is higher, down its shoulders.
uniform float wide = 9.0;

varying vec2 stands_at;

void vertex() {
	mat4 to_world = MODEL_MATRIX;
	VERTEX = (inverse(to_world) * (to_world * vec4(VERTEX, 0.0, 1.0) + vec4(moved, 0.0, 0.0))).xy;
	LIT_BODY_VERTEX(0)
	stands_at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy - feet;
}

void fragment() {
	LIT_BODY(1.0)
	COLOR.rgb = drained(COLOR.rgb);
	COLOR.a *= step(stands_at.y, -cut - max(abs(stands_at.x) - wide, 0.0) * 0.8);
}
