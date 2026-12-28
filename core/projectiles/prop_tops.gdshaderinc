// SPDX-License-Identifier: GPL-3.0-or-later
// Behind a tall prop (gameplay/feel/prop_tops.gd; the owner, 2026-12-24: "The shots should go behind the
// top of the pillar"). Everything that flies is drawn over every body and prop, so each of its shaders
// leaves out the pixels where a tall prop is drawn that it passes behind: `TOPS_PLACE` last in vertex(),
// `COLOR *= tops_shown();` last in fragment() (premultiplied: hidden is nothing). A thing passes behind a
// prop when its line, the height it flies at (a shot's middle), is above what hits meet of the prop
// (`PropBase.hurt_rect`): just the shots the simulation lets by.
#ifndef PROP_TOPS_INC
#define PROP_TOPS_INC

// The tall props' pictures (red: a pixel that is drawn), a column each of the sprites that stand
// (PropTops' ROW_*), and by cell of the world, round and round, the columns that may cover it.
global uniform sampler2D prop_tops_art : filter_nearest, repeat_disable;
global uniform sampler2D prop_tops_rows : filter_nearest, repeat_disable;
global uniform sampler2D prop_tops_cells : filter_nearest, repeat_disable;
// How many sprites stand (0: nothing to hide behind, and nothing read).
global uniform float prop_tops_count;

// PropTops.CELL and CELLS.
const float TOPS_CELL = 32.0;
const float TOPS_CELLS = 128.0;
// How high over its ground point a thing in the air flies (FlownPoints.LINE_UP).
const float TOPS_LINE_UP = 12.0;
// How far over a prop's hit box (world px) a line is hidden whole, and from where it shows whole: a thin
// shot is hidden until it would touch the box.
const float TOPS_HIDDEN = 6.0;
const float TOPS_SEEN = 3.0;

// The pixel's place in the world (xy) and the line its thing flies on (z, the world's y). The fourth is not
// the tops': a shot look keeps its ground's glare there (`ground_glares`, shot_look.gdshaderinc), since the
// Vulkan renderer gives every varying a slot of its own, a GPU has 32, and the largest looks use them all.
varying vec4 tops_at;
#define TOPS_PLACE(at, line) tops_at.xyz = vec3(at, line)

// How much of a thing on `line` the sprite of column `code` (0: none) hides at `at`.
float tops_hides(vec2 at, float line, float code) {
	int column = int(code * 255.0 + 0.5);
	if (column == 0) {
		return 0.0;
	}
	// Its corner in the world, its hit box's top and its art's pixels a world unit; its place in the art.
	vec4 stands = texelFetch(prop_tops_rows, ivec2(column, 0), 0);
	vec4 art = texelFetch(prop_tops_rows, ivec2(column, 1), 0);
	vec2 pixel = floor((at - stands.xy) * stands.w);
	bool inside = all(greaterThanEqual(pixel, vec2(0.0))) && all(lessThan(pixel, art.zw));
	float drawn = inside ? texelFetch(prop_tops_art, ivec2(art.xy + pixel), 0).r : 0.0;
	return drawn * smoothstep(TOPS_SEEN, TOPS_HIDDEN, stands.z - line);
}

// How much of a thing on `line` is seen at `at` (1: nothing before it, 0: a prop hides it).
float tops_shown_at(vec2 at, float line) {
	if (prop_tops_count < 0.5) {
		return 1.0;
	}
	vec4 columns = texelFetch(prop_tops_cells, ivec2(mod(floor(at / TOPS_CELL), TOPS_CELLS)), 0);
	if (columns.x == 0.0) {
		return 1.0;
	}
	float hidden = max(tops_hides(at, line, columns.x), tops_hides(at, line, columns.y));
	return 1.0 - max(hidden, max(tops_hides(at, line, columns.z), tops_hides(at, line, columns.w)));
}

// How much of all that this material draws is seen (1: whole): for one that fades whole (Feel's `shatter_looks.gd`).
// Not by its node's `modulate`: that changes COLOR, where a shot's look is told.
uniform float whole_share = 1.0;

float tops_shown() {
	return tops_shown_at(tops_at.xy, tops_at.z) * whole_share;
}

#endif
