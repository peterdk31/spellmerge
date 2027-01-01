// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// The fire on the ground (gameplay/feel/ground_fire.gd): all that burns in a room's cover, oil, flower beds and
// cobwebs alike, drawn as one sheet of flame, the same fire as a burning body's (flame.gdshaderinc). The texture is
// how high each cell burns (0 to 1, a texel a cell); read smoothly it is one joined shape, and a cell that catches
// or dies swells and sinks.
//
// Its flames are `ground_flame.gdshaderinc`'s; the cell under a place's hearth says whether it burns.

#include "res://gameplay/feel/ground_flame.gdshaderinc"

const float CELL = 16.0;
// How far down a place asks for flames that stand up over it, of their height.
const float UNDER = 0.45;
// The frames a second it plays at the effects' Low row (as the floor's other dangers).
const float LOW_FPS = 8.0;

global uniform float cover_view_time;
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
	float under = textureLod(TEXTURE, (p + vec2(0.0, UNDER * FLAME_TALL)) / size, 0.0).r;
	float near = max(here, under * (1.0 - UNDER));
	vec2 at = corner + p;
	float t = shimmer ? cover_view_time : floor(cover_view_time * LOW_FPS) / LOW_FPS;
	// Over what does not burn stand only flames from under it: asked for that much lower, and that much cooler.
	float off = UNDER * (1.0 - edge(here));
	vec2 hearth = ground_hearth(at + vec2(0.0, off * FLAME_TALL), t);
	float fed = textureLod(TEXTURE, (p + vec2(0.0, (off + hearth.y) * FLAME_TALL)) / size, 0.0).r;
	float heat = max(hearth.x * edge(fed) - off, max(blaze(here), blaze(under) - UNDER));
	vec4 drawn = ground_flame(at, heat, t, shades[0].rgb, shades[1].rgb, shades[2].rgb, shades[3].rgb);
	// Its light on the floor round it.
	drawn.rgb += shades[1].rgb * 0.16 * near * near * (1.0 - drawn.a);
	COLOR = drawn;
}
