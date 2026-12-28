// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded;
// What a body's own parts are drawn with while it is a sheep (gameplay/feel/sheep_look.gd): what of it is over `cut`
// is its tail, turned about the place where it is cut and put on the sheep's rump. Lit as every body's
// (lit_body.gdshaderinc).

#include "res://gameplay/feel/lit_body.gdshaderinc"
#include "res://core/display/time_drain.gdshaderinc"

// Where the body stands; how high over its feet it turns, how far it turns (sine, cosine) and how big it is drawn;
// where that place is put, from its feet; and how high over its feet it is cut (world units).
uniform vec2 feet = vec2(0.0);
// It is stood up first, where it lies on its side: turned (sine, cosine) about `middle`, which comes to `stood` (from its feet).
uniform vec2 tilt = vec2(0.0, 1.0);
uniform vec2 middle = vec2(0.0);
uniform vec2 stood = vec2(0.0);
uniform float pivot = 0.0;
uniform vec2 turned = vec2(0.0, 1.0);
uniform float size = 1.0;
uniform vec2 root = vec2(0.0);
uniform float cut = -100.0;

varying float over_feet;

void vertex() {
	vec2 stands = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy - feet - middle;
	stands = stood + vec2(stands.x * tilt.y - stands.y * tilt.x, stands.x * tilt.x + stands.y * tilt.y);
	over_feet = -stands.y;
	vec2 arm = (stands + vec2(0.0, pivot)) * size;
	vec2 put = feet + root + vec2(arm.x * turned.y - arm.y * turned.x, arm.x * turned.x + arm.y * turned.y);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(put, 0.0, 1.0)).xy;
	LIT_BODY_VERTEX(0)
}

void fragment() {
	LIT_BODY(1.0)
	COLOR.rgb = drained(COLOR.rgb);
	COLOR.a *= step(cut, over_feet);
}
