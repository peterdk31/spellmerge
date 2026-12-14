// SPDX-License-Identifier: GPL-3.0-or-later
// The spell light a view (gameplay/feel/spell_light.gd; connected biomes CB6,
// docs/milestones/connected-biomes.md): what reads the light (the apply rect, the lit-only motes, the
// mist) reads the grid of the view it is drawn in (light_grid.gdshaderinc: a grid a view, side by side
// in one texture; grid lighting, the owner's decision of 2026-11-21), at its world point.
// While the screen is split each view draws the world again through its own canvas transform. Which
// view a reader is drawn in (`ViewReaders`,
// gameplay/feel/view_readers.gd; the owner's decisions of 2026-11-20):
// - the third and fourth views draw a copy of it, on their own visibility layer, with their own copy
//   of the material, which names its view by the uniform `light_view_id` (2 or 3);
// - the first two views share the item itself (`light_view_id` 0): while they are drawn
//   (`light_views_shared`) it is in the one whose canvas transform and size (`light_view_0`,
//   `light_view_1`: scale, origin; `light_view_size_0`, `_1`) are nearer what it is drawn through
//   (`CANVAS_MATRIX`, and the viewport's size from `SCREEN_MATRIX`), `ViewReaders.view_of` line for line.
//
// A shader that includes this calls `LIGHT_VIEW_FIND` in its vertex function and reads the light
// with `view_light(world)` (its world point) in its fragment function. The view and its grid are found
// once a vertex and handed on as two flat varyings (`light_grid_at`, `light_grid_cells`), so a pixel
// reads the light with no pick between the views' uniforms (that pick at every pixel was a third of the
// apply rect's and the mist's cost on the web's renderer: the perf pass of 2026-12-14). A shader that
// reads its light at one point a vertex (a mote: one light a mote) defines LIGHT_VIEW_IN_VERTEX before
// the include, has no varyings from it, and reads with `VERTEX_VIEW_LIGHT(world)` in its vertex function.

#include "res://gameplay/feel/light_grid.gdshaderinc"
// The view a copy is drawn in (ViewReaders.VIEW_ID); 0: the item itself (the one picture, or one of
// the first two views).
uniform int light_view_id = 0;
uniform bool light_views_shared = false;
uniform vec4 light_view_0 = vec4(0.0);
uniform vec4 light_view_1 = vec4(0.0);
uniform vec2 light_view_size_0 = vec2(0.0);
uniform vec2 light_view_size_1 = vec2(0.0);
// ViewReaders.SIZE_WEIGHT: a pixel of size against a pixel of origin (only a tie's breaker).
const float LIGHT_SIZE_WEIGHT = 0.001;

// The view this is drawn in: a copy's own, or the nearer of the first two by what it is drawn
// through (`canvas`, and `screen`'s size: 2 / its scale each way).
int light_view_of(mat4 canvas, mat4 screen) {
	if (light_view_id != 0 || !light_views_shared) {
		return light_view_id;
	}
	vec2 size = 2.0 / max(abs(vec2(screen[0][0], screen[1][1])), vec2(1.0e-6));
	int best = 0;
	float nearest = 1.0e30;
	for (int k = 0; k < 2; k++) {
		vec4 v = k == 0 ? light_view_0 : light_view_1;
		vec2 s = k == 0 ? light_view_size_0 : light_view_size_1;
		float d = abs(canvas[0][0] - v.x) * 4096.0 + abs(canvas[3][0] - v.y) + abs(canvas[3][1] - v.z);
		d += (abs(size.x - s.x) + abs(size.y - s.y)) * LIGHT_SIZE_WEIGHT;
		if (d < nearest) {
			nearest = d;
			best = k;
		}
	}
	return best;
}

// The light at world point `world` in the view this is drawn in, read in a vertex function
// (`grid_light`; LIGHT_VIEW_IN_VERTEX).
#define VERTEX_VIEW_LIGHT(world) grid_light(light_view_of(CANVAS_MATRIX, SCREEN_MATRIX), world)

#ifndef LIGHT_VIEW_IN_VERTEX
// The grid of the view this is drawn in (light_grid.gdshaderinc: its first cell's corner and texels, its
// columns and rows), found by LIGHT_VIEW_FIND.
varying flat vec4 light_grid_at;
varying flat vec2 light_grid_cells;

#define LIGHT_VIEW_FIND light_grid_at = grid_view_of(light_view_of(CANVAS_MATRIX, SCREEN_MATRIX)); light_grid_cells = grid_cells_of(light_view_of(CANVAS_MATRIX, SCREEN_MATRIX))

// The light at world point `world`, from the grid of the view this is drawn in (light_grid.gdshaderinc:
// `grid_light` of the view, its grid found by LIGHT_VIEW_FIND).
vec3 view_light(vec2 world) {
	return grid_light_in(light_grid_at, light_grid_cells, world);
}
#endif
