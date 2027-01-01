// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// What burns of a prop (`PropLayer.burns`): the sprite's picture is never drawn, it is what feeds the fire, which is the
// burning ground's own (ground_flame.gdshaderinc) standing on every part of it. How much of the sprite is seen is how far
// the fire has climbed from the prop's foot, so it catches from below and sinks back as it dies, and never fades.

#include "res://gameplay/feel/ground_flame.gdshaderinc"

// Art pixels a world pixel: the picture's (`<name>@2x`).
const float DETAIL = 2.0;
// World px over its picture that its flames may stand.
const float OVER = 15.0;
// How far down a place asks for flames that stand up over it, of their height.
const float UNDER = 0.45;
// The share of its height over which the fire's front thins out as it climbs.
const float FRONT = 0.35;
// The frames a second it plays at the effects' Low row (as the ground's).
const float LOW_FPS = 8.0;

global uniform float cover_view_time;
// Off at the effects' Low row (`PropLayer.waters_move`).
global uniform bool waters_move;
// How high it burns (0 to 1): over 0.6 it is hot all over, not only on its hearths.
uniform float burns = 0.6;
// Its shades: shadow, base and light.
uniform vec4 shades[3];

varying vec2 world;
// How much of the sprite is seen (its own and its parents' modulate).
varying flat float climbed;

void vertex() {
	if (UV.y < 0.5) {
		VERTEX.y -= OVER * DETAIL;
		UV.y -= OVER * DETAIL * TEXTURE_PIXEL_SIZE.y;
	}
	climbed = COLOR.a;
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// How far the fire has come to the place `uv` of the picture (0 outside it).
float reached(vec2 uv) {
	if (uv.y < 0.0 || uv.y > 1.0 || uv.x < 0.0 || uv.x > 1.0) {
		return 0.0;
	}
	return smoothstep(0.0, FRONT, climbed * (1.0 + FRONT) - (1.0 - uv.y));
}

void fragment() {
	float t = waters_move ? cover_view_time : floor(cover_view_time * LOW_FPS) / LOW_FPS;
	// Its shapes are at the art's detail.
	vec2 q = (floor(world * DETAIL) + 0.5) / DETAIL;
	vec2 step_uv = DETAIL * TEXTURE_PIXEL_SIZE;
	vec2 uv = UV + (q - world) * step_uv;
	float sway = 1.7 * sin(q.y * 0.42 + t * 5.0) + 0.8 * sin(q.y * 0.95 + t * 8.0);
	float here = textureLod(TEXTURE, uv, 0.0).a * reached(uv);
	vec2 below = uv + vec2(sway, UNDER * FLAME_TALL) * step_uv;
	float under = textureLod(TEXTURE, below, 0.0).a * reached(below);
	float off = UNDER * (1.0 - here);
	vec2 hearth = ground_hearth(q + vec2(sway, off * FLAME_TALL), t);
	vec2 foot = uv + vec2(sway, (off + hearth.y) * FLAME_TALL) * step_uv;
	float fed = textureLod(TEXTURE, foot, 0.0).a * reached(foot);
	float blaze = max(burns - 0.6, 0.0) * 2.5;
	float heat = max(hearth.x * fed - off, max(blaze * here, blaze * under - UNDER));
	COLOR = ground_flame(q, heat, t, shades[0].rgb, shades[1].rgb, shades[2].rgb);
}
