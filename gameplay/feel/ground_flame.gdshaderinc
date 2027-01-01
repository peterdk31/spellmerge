// SPDX-License-Identifier: GPL-3.0-or-later
// The flames of a fire that lies on the ground: the room's burning cover (ground_fire.gdshader) and a burning Pool
// (content/spells/carriers/pool/pool.gdshader), so the two are one fire. They stand up from the floor on hearths, which
// wander slowly, so what burns shows between them. A whole screen can burn, so nothing is worked out here that only
// moves along: the flames' grain and the hearths are read from two pictures (tools/ground_fire_art.py). Who draws it
// says what burns: it asks the hearth of a place (`ground_hearth`), whether that hearth is fed, and draws the heat left.
#ifndef GROUND_FLAME_INC
#define GROUND_FLAME_INC

#include "res://gameplay/feel/flame.gdshaderinc"

// World px the hearths go on for before they repeat, and how many of the grain's own px its picture and its bend's go on for.
const float HEARTH_TILE = 256.0;
const vec2 GRAIN_TILE = vec2(128.0, 256.0);
const vec2 BEND_TILE = vec2(178.0, 213.0);
// How high it stands (px; the hearths'), how much darker than a body's fire it is, so a body on fire stands out of it,
// how big its shapes are and how much they tear.
const float FLAME_TALL = 13.0;
const float FLAME_CALM = 0.7;
const float FLAME_BIG = 0.55;
const float FLAME_ROUGH = 0.6;
// It is its own light: what it holds up against a room's shade, its red the most, or a cold light turns it green.
const vec3 FLAME_LIT = vec3(1.3, 1.0, 0.85);
// Its hottest, a yellow well on the red's side: a dim room halves what is drawn here, and a pale yellow at half its light
// is khaki. Nothing here is brighter than 1 once lit, or its red alone would be cut.
const vec3 FLAME_HOT = vec3(0.769, 0.74, 0.28);

// Where its hearths are, a texel a world px: how hot it is there, and how far under the place its hearth lies.
global uniform sampler2D ground_fire_hearths : filter_linear, repeat_enable;
// A flame's grain, and what bends it: drawn finer than the art's pixels, so the nearest texel is enough.
global uniform sampler2D ground_fire_grain : filter_nearest, repeat_enable;

// At the world point `at`, `t` seconds on: how hot it is (x), and how far under it its hearth lies, of FLAME_TALL (y).
vec2 ground_hearth(vec2 at, float t) {
	return textureLod(ground_fire_hearths, (at + vec2(1.4, -2.3) * t) / HEARTH_TILE, 0.0).rg;
}

// The flame at the world point `at` where it is `heat` hot (0 to 1), premultiplied; alpha 0 for none.
vec4 ground_flame(vec2 at, float heat, float t, vec3 shadow, vec3 base, vec3 light) {
	if (heat <= 0.0) {
		return vec4(0.0);
	}
	// flame_grain's, read: drawn out upward, streaming up, bent more the higher it is.
	float rise = (1.0 - heat) * FLAME_TALL;
	vec2 q = vec2(at.x, at.y - rise * 0.25) / FLAME_BIG;
	q.x += (textureLod(ground_fire_grain, (q + vec2(0.0, 41.0 * t)) / BEND_TILE, 0.0).g - 0.5) * (4.0 + rise * 0.55 / FLAME_BIG);
	float grain = textureLod(ground_fire_grain, (q + vec2(0.0, 50.0 * t)) / GRAIN_TILE, 0.0).r;
	float flame = flame_at(heat, mix(0.5, grain, FLAME_ROUGH));
	if (flame <= 0.0) {
		return vec4(0.0);
	}
	vec4 drawn = flame_shade(flame_heat(flame, heat) * FLAME_CALM, shadow, base, light, FLAME_HOT);
	drawn.rgb *= FLAME_LIT;
	return drawn;
}

#endif
