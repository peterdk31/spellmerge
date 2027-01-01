// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// The fire on the ground (gameplay/feel/ground_fire.gd): all that burns in a room's cover, oil, flower beds and
// cobwebs alike, drawn as one sheet of flame, the same fire as a burning body's (flame.gdshaderinc). The texture is
// how high each cell burns (0 to 1, a texel a cell); read smoothly it is one joined shape, and a cell that catches
// or dies swells and sinks.
//
// Flames stand up from the floor on hearths, which wander slowly, so what burns shows between them. A whole screen
// can burn, so nothing is worked out here that only moves along: the flames' grain and the hearths are read from
// pictures (`hearths`, `grains`; tools/ground_fire_art.py), which say at each place how hot it is and how far under it its
// hearth lies, and the cell there says whether it burns.

#include "res://gameplay/feel/flame.gdshaderinc"

const float CELL = 16.0;
// World px the hearths go on for before they repeat, and how many of the grain's own px its picture and its bend's go on for.
const float TILE = 256.0;
const vec2 GRAIN = vec2(128.0, 256.0);
const vec2 BEND = vec2(178.0, 213.0);
// How high it stands (px; the hearths'), how much darker than a body's fire it is, so a body on fire stands out of it,
// how big its shapes are and how much they tear.
const float TALL = 13.0;
const float CALM = 0.7;
const float BIG = 0.55;
const float ROUGH = 0.6;
// How far down a place asks for flames that stand up over it, of their height.
const float UNDER = 0.45;
// It is its own light: what it holds up against a room's shade, its red the most, or a cold light turns it green.
const vec3 LIT = vec3(1.3, 1.0, 0.85);
// The frames a second it plays at the effects' Low row (as the floor's other dangers).
const float LOW_FPS = 8.0;

global uniform float cover_view_time;
// Where its hearths are, a texel a world px: how hot it is there, and how far under the place its hearth lies.
uniform sampler2D hearths : filter_linear, repeat_enable;
// A flame's grain, and what bends it: drawn finer than the art's pixels, so the nearest texel is enough.
uniform sampler2D grains : filter_nearest, repeat_enable;
// The world point of the texture's corner.
uniform vec2 corner = vec2(0.0);
uniform bool shimmer = true;
// Its shades: shadow, base, light and the palest.
uniform vec4 shades[4];

// How much of a cell that burns `high` is on fire: its edge.
float edge(float high) {
	return smoothstep(0.18, 0.43, high);
}

// How hot it is all over where more than oil burns (over 0.6): no gaps, and the higher the hotter.
float blaze(float high) {
	return max(high - 0.6, 0.0) * 2.5;
}

void fragment() {
	vec2 size = vec2(textureSize(TEXTURE, 0)) * CELL;
	vec2 p = (floor(UV * size * 2.0) + 0.5) * 0.5;
	float here = textureLod(TEXTURE, p / size, 0.0).r;
	float under = textureLod(TEXTURE, (p + vec2(0.0, UNDER * TALL)) / size, 0.0).r;
	float near = max(here, under * (1.0 - UNDER));
	vec2 at = corner + p;
	float t = shimmer ? cover_view_time : floor(cover_view_time * LOW_FPS) / LOW_FPS;
	// Over what does not burn stand only flames from under it: asked for that much lower, and that much cooler.
	float off = UNDER * (1.0 - edge(here));
	vec2 hearth = textureLod(hearths, (at + vec2(1.4, -2.3) * t + vec2(0.0, off * TALL)) / TILE, 0.0).rg;
	float fed = textureLod(TEXTURE, (p + vec2(0.0, (off + hearth.y) * TALL)) / size, 0.0).r;
	float heat = max(hearth.x * edge(fed) - off, max(blaze(here), blaze(under) - UNDER));
	vec4 drawn = vec4(0.0);
	if (heat > 0.0) {
		// flame_grain's, read: drawn out upward, streaming up, bent more the higher it is.
		float rise = (1.0 - heat) * TALL;
		vec2 q = vec2(at.x, at.y - rise * 0.25) / BIG;
		q.x += (textureLod(grains, (q + vec2(0.0, 41.0 * t)) / BEND, 0.0).g - 0.5) * (4.0 + rise * 0.55 / BIG);
		float grain = textureLod(grains, (q + vec2(0.0, 50.0 * t)) / GRAIN, 0.0).r;
		float flame = flame_at(heat, mix(0.5, grain, ROUGH));
		if (flame > 0.0) {
			drawn = flame_shade(flame_heat(flame, heat) * CALM, shades[0].rgb, shades[1].rgb, shades[2].rgb, shades[3].rgb);
			drawn.rgb *= LIT;
		}
	}
	// Its light on the floor round it.
	drawn.rgb += shades[1].rgb * 0.16 * near * near * (1.0 - drawn.a);
	COLOR = drawn;
}
