// SPDX-License-Identifier: GPL-3.0-or-later
// The spells' light on the world, as a shader reads it (gameplay/feel/glow_field.gd works it out, a slot a
// view side by side in one small picture; the owner, 2026-12-26). The floor (ground/lit_floor.gdshader) and
// the bodies (lit_body.gdshader) light themselves with it: no quad, sprite or draw call a light.
//
// `spell_glow_map`, a cell in two texels: upper half, the light's colour (bent under 1: GLOW_UNBEND) and how
// much of it only edges catch; lower half, the way to it (0.5: none), how warm it is and its place's gain / 4.
// `spell_glow_view_k`: the slot's corner in the world, its cell (px) and its number from 1 (0: no light).
//
// A vertex function finds its view once (`glow_view_of(CANVAS_MATRIX, SCREEN_MATRIX)`) and hands it on flat; a
// pixel with no light in its view reads nothing.
#ifndef SPELL_GLOW_INC
#define SPELL_GLOW_INC

global uniform sampler2D spell_glow_map : filter_linear, repeat_disable;
// Four white noises (glow_field.gd), 32 x 32.
global uniform sampler2D spell_glow_noise : filter_linear, repeat_enable;
// The lights' clock (s): it stands while the game does.
global uniform float spell_glow_now;
global uniform vec4 spell_glow_view_0;
global uniform vec4 spell_glow_view_1;
global uniform vec4 spell_glow_view_2;
global uniform vec4 spell_glow_view_3;

const vec2 GLOW_SLOT = vec2(112.0, 72.0);
// A light of 1 is its own colour again.
const float GLOW_UNBEND = 1.41421;
// Under this much light a pixel is left as it is (less than a step of an 8 bit colour once lit).
const float GLOW_LEAST = 0.006;

// How far (world px, squared) the middle of the picture lies from the middle of slot `view`.
float glow_apart(vec4 view, vec2 middle) {
	vec2 d = view.xy + GLOW_SLOT * 0.5 * view.z - middle;
	return view.w < 0.5 ? 1.0e30 : dot(d, d);
}

// The slot of the view this is drawn in: the one round the middle of the picture (w 0: no light).
vec4 glow_view_of(mat4 canvas, mat4 screen) {
	if (spell_glow_view_1.w < 0.5) {
		return spell_glow_view_0;
	}
	vec2 size = 2.0 / max(abs(vec2(screen[0][0], screen[1][1])), vec2(1.0e-6));
	vec2 middle = inverse(mat2(canvas[0].xy, canvas[1].xy)) * (size * 0.5 - canvas[3].xy);
	vec4 best = spell_glow_view_0;
	float nearest = glow_apart(best, middle);
	float d = glow_apart(spell_glow_view_1, middle);
	if (d < nearest) {
		nearest = d;
		best = spell_glow_view_1;
	}
	d = glow_apart(spell_glow_view_2, middle);
	if (d < nearest) {
		nearest = d;
		best = spell_glow_view_2;
	}
	d = glow_apart(spell_glow_view_3, middle);
	return d < nearest ? spell_glow_view_3 : best;
}

// Where world point `p` lies in the slot `view` (its cells), and whether it does.
vec2 glow_cell(vec4 view, vec2 p) {
	return (p - view.xy) / max(view.z, 1.0);
}

bool glow_inside(vec4 view, vec2 cell) {
	return view.w > 0.5 && cell.x > 0.0 && cell.y > 0.0 && cell.x < GLOW_SLOT.x && cell.y < GLOW_SLOT.y;
}

// The light at `cell` (rgb; a: the share only edges catch), and the way to it, its warmth and gain. Clamped
// half a texel inside the slot, so no view reads its neighbour's.
vec4 glow_light(vec4 view, vec2 cell) {
	vec2 at = clamp(cell, vec2(0.5), GLOW_SLOT - 0.5) + vec2((view.w - 1.0) * GLOW_SLOT.x, 0.0);
	return textureLod(spell_glow_map, at / vec2(textureSize(spell_glow_map, 0)), 0.0);
}

vec4 glow_way(vec4 view, vec2 cell) {
	vec2 at = clamp(cell, vec2(0.5), GLOW_SLOT - 0.5) + vec2((view.w - 1.0) * GLOW_SLOT.x, GLOW_SLOT.y);
	vec4 low = textureLod(spell_glow_map, at / vec2(textureSize(spell_glow_map, 0)), 0.0);
	return vec4(low.xy * 2.0 - 1.004, low.z, low.w * 4.0);
}

#endif
