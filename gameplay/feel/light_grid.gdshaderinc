// SPDX-License-Identifier: GPL-3.0-or-later
// Grid lighting (gameplay/feel/light_grid.gd, spell_light.gd; the owner's decision of 2026-11-21): the
// spell light worked out on the CPU on a grid of world cells, `light_grid_cell` px each way, a grid a
// view laid side by side in one small texture (`light_grid`). A reader of the light takes it where its
// world point lies (`grid_light`): by default (`light_grid_smooth`) the four nearest cells' middles
// weighed by where the point lies between them (the bands the readers cut it into then follow the
// world's pixels, still in hard steps); with it off, the whole cell, never blurred. Outside its view's grid there is no light.
//
// View k's grid: `light_grid_view_k` its first cell's corner (world x, y) and where its cells start in
// the texture (x, y), `light_grid_size_k` its columns and rows (none: no light in that view, the equal
// split's void quarter). One uniform each, not arrays, so a frame hands over numbers, not arrays.
//
// The views' grids, the cell and the smoothing are global uniforms (project.godot, `[shader_globals]`;
// perf plan L2, 2026-11-28): the light sets each once when it changes, for every reader and every view's
// copy of one (`view_readers.gd`) at once, not on each material (at four views that was some 130
// materials, 0.55 ms a frame). The texture stays the material's own (its filter is the sampler's).

uniform sampler2D light_grid : hint_default_black, filter_nearest, repeat_disable;
global uniform bool light_grid_smooth;
global uniform float light_grid_cell;
global uniform vec4 light_grid_view_0;
global uniform vec4 light_grid_view_1;
global uniform vec4 light_grid_view_2;
global uniform vec4 light_grid_view_3;
global uniform vec4 light_grid_size_0;
global uniform vec4 light_grid_size_1;
global uniform vec4 light_grid_size_2;
global uniform vec4 light_grid_size_3;

vec4 grid_view_of(int k) {
	return k == 1 ? light_grid_view_1 : (k == 2 ? light_grid_view_2 : (k == 3 ? light_grid_view_3 : light_grid_view_0));
}

vec4 grid_size_of(int k) {
	return k == 1 ? light_grid_size_1 : (k == 2 ? light_grid_size_2 : (k == 3 ? light_grid_size_3 : light_grid_size_0));
}

// The view's grid a reader is drawn in, found once a vertex (`grid_view_of`, `grid_size_of` of its view,
// handed on as flat varyings by light_views.gdshaderinc's LIGHT_VIEW_FIND), not again at each pixel:
// picking the view's global uniforms at every pixel was most of a reader's light (the perf pass of
// 2026-12-14: a third of the apply rect and of the mist on the web's renderer). The light it gives is
// the same to the bit.
vec2 grid_cells_of(int k) {
	return k < 0 || k > 3 ? vec2(0.0) : grid_size_of(k).xy;
}

// A cell (column, row) of the grid whose first cell's corner and texels start at `view` and of `size`
// columns and rows, clamped to it, read from the texture.
vec3 grid_cell_in(vec4 view, ivec2 size, ivec2 c) {
	c = clamp(c, ivec2(0), max(size - ivec2(1), ivec2(0)));
	return texelFetch(light_grid, c + ivec2(view.zw), 0).rgb;
}

// The light at world point `world` in the grid at `view` of `size` columns and rows (none: no light).
vec3 grid_light_in(vec4 view, vec2 size, vec2 world) {
	if (size.x < 1.0) {
		return vec3(0.0);
	}
	vec2 at = (world - view.xy) / light_grid_cell;
	if (at.x < 0.0 || at.y < 0.0 || at.x >= size.x || at.y >= size.y) {
		return vec3(0.0);
	}
	ivec2 cells = ivec2(size);
	if (!light_grid_smooth) {
		return grid_cell_in(view, cells, ivec2(floor(at)));
	}
	vec2 from_middle = at - 0.5;
	ivec2 c = ivec2(floor(from_middle));
	vec2 t = from_middle - floor(from_middle);
	vec3 top = mix(grid_cell_in(view, cells, c), grid_cell_in(view, cells, c + ivec2(1, 0)), t.x);
	vec3 bottom = mix(grid_cell_in(view, cells, c + ivec2(0, 1)), grid_cell_in(view, cells, c + ivec2(1, 1)), t.x);
	return mix(top, bottom, t.y);
}

// The light at world point `world` in view `k` (0 to 3; any other: none).
vec3 grid_light(int k, vec2 world) {
	return grid_light_in(grid_view_of(k), grid_cells_of(k), world);
}
