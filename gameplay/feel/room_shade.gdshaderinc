// SPDX-License-Identifier: GPL-3.0-or-later
// TRIAL (the owner, 2026-12-26): the one answer to "does this room's light reach this point, at this height?"
// (gameplay/feel/shade_field.gd writes what it reads). The floor asks at height 0 (ground/lit_floor.gdshader), a body
// or a thing at its own ground place and each pixel's height over it (lit_body.gdshaderinc).
//
// A shade is one row of numbers: where its thing stands, which way it falls, how high the thing is. Along it the dark
// sinks from the thing's height at its foot to the floor at its far end, so a point `height` up is as a floor point
// that much farther along. `room_shade_cells` says which rows come near a square of the world (its numbers wrap
// round, so every view reads one small picture). The darkest answers, so no two shades ever darken twice.
#ifndef ROOM_SHADE_INC
#define ROOM_SHADE_INC

global uniform sampler2D room_shade_rows : filter_nearest, repeat_disable;
global uniform sampler2D room_shade_cells : filter_nearest, repeat_disable;
global uniform sampler2D room_shade_pictures : filter_linear, repeat_disable;
global uniform sampler2D room_shade_floors : filter_linear, repeat_disable;
// Each body's ground place, by its number.
global uniform sampler2D room_shade_bodies : filter_nearest, repeat_disable;
// 1: there are shades (0: nothing is read).
global uniform float room_shade_on;

const float SHADE_CELL = 32.0;
const ivec2 SHADE_CELLS = ivec2(64, 32);
const int SHADE_TEXELS = 4;
// How softly a shade ends on what stands up (px).
const float SHADE_EASE = 5.0;

// How dark the shade of `row` is at the ground place `at`, `height` over it.
float shade_row_at(int row, vec2 at, float height) {
	vec4 one = texelFetch(room_shade_rows, ivec2(0, row), 0);
	vec4 two = texelFetch(room_shade_rows, ivec2(1, row), 0);
	vec4 three = texelFetch(room_shade_rows, ivec2(2, row), 0);
	vec4 four = texelFetch(room_shade_rows, ivec2(3, row), 0);
	vec4 own = texelFetch(room_shade_rows, ivec2(4, row), 0);
	// What stands on the ground this shade is thrown from is what throws it.
	if (height >= 0.0 && own.z > own.x && at.x > own.x && at.y > own.y && at.x < own.z && at.y < own.w) {
		return 0.0;
	}
	float up = max(height, 0.0) / four.w;
	bool stands = height >= 0.0;
	float along = 0.0;
	float lies = 0.0;
	if (four.z < 0.5) {
		vec2 ray = at - three.xy;
		vec2 across = one.zw - one.xy;
		vec2 out_of = vec2(-across.y, across.x);
		float past = dot(out_of, ray) / dot(out_of, one.xy - three.xy);
		float gone = length(ray) * (1.0 - 1.0 / max(past, 1.0));
		float in_by = min(dot(two.xy, at - one.xy), dot(two.zw, at - one.zw));
		along = gone / three.z;
		float blur = max(three.w * gone, stands ? 1.5 : 0.001);
		lies = past >= 1.0 && in_by > 0.0 && along + up < 1.0 ? min(in_by / blur, 1.0) : 0.0;
	} else {
		vec2 from = at - one.xy;
		float down = dot(from, one.zw);
		vec2 side = one.w > 0.0 ? vec2(one.w, -one.z) : vec2(-one.w, one.z);
		float over = (dot(from, side) / max(1.0 + down / three.w, 0.01) - three.x) / three.y;
		along = down / three.z;
		float top = along + up;
		if (along >= 0.0 && top < 1.0 && over >= 0.0 && over < 1.0) {
			vec2 texel = two.xy + vec2(over, 1.0 - top) * two.zw;
			if (stands) {
				lies = smoothstep(0.2, 0.8, textureLod(room_shade_pictures, texel / vec2(textureSize(room_shade_pictures, 0)), 0.0).a);
			} else {
				lies = texelFetch(room_shade_pictures, ivec2(min(floor(texel), two.xy + two.zw - 1.0)), 0).a >= 0.5 ? 1.0 : 0.0;
			}
		}
	}
	if (stands) {
		// Its upper edge on what stands in it: eased, as the light's own edge is not a line.
		lies *= clamp((1.0 - along - up) * four.w / SHADE_EASE, 0.0, 1.0);
	}
	// A body's begins past the small shadow at its foot, which lies on the floor already.
	float begins = texelFetch(room_shade_rows, ivec2(7, row), 0).z;
	if (begins > 0.0) {
		lies *= smoothstep(0.35, 1.0, along * three.z / begins);
	}
	return lies * four.x * (1.0 - four.y * clamp(along, 0.0, 1.0));
}

// The shade's colour and how much of it lies (a) at the ground place `at`, `height` over it; below 0: the floor itself.
vec4 room_shade_at(vec2 at, float height) {
	if (room_shade_on < 0.5) {
		return vec4(0.0);
	}
	ivec2 cell = ivec2(floor(at / SHADE_CELL)) & (SHADE_CELLS - 1);
	float darkest = 0.0;
	int whose = 0;
	for (int t = 0; t < SHADE_TEXELS; t++) {
		vec4 four_rows = texelFetch(room_shade_cells, ivec2(cell.x * SHADE_TEXELS + t, cell.y), 0) * 255.0;
		if (four_rows.x < 0.5) {
			break;
		}
		for (int k = 0; k < 4; k++) {
			int row = int(four_rows[k] + 0.5);
			if (row == 0) {
				break;
			}
			float dark = shade_row_at(row, at, height);
			if (dark > darkest) {
				darkest = dark;
				whose = row;
			}
		}
	}
	if (whose == 0) {
		return vec4(0.0);
	}
	vec4 colour = texelFetch(room_shade_rows, ivec2(5, whose), 0);
	float ground = 1.0;
	if (height < 0.0) {
		vec4 floor_box = texelFetch(room_shade_rows, ivec2(6, whose), 0);
		vec2 cells = texelFetch(room_shade_rows, ivec2(7, whose), 0).xy;
		if (cells.x > 0.0) {
			vec2 place = clamp((at - floor_box.xy) / 8.0, vec2(-0.5), cells + 0.5);
			ground = clamp(textureLod(room_shade_floors, (floor_box.zw + place) / vec2(textureSize(room_shade_floors, 0)), 0.0).r * 2.0 - 1.0, 0.0, 1.0);
		}
	}
	return vec4(colour.rgb, colour.a * darkest * ground);
}

// The ground place of body `number` (its id and 1; 0: none known: `own`).
vec2 shade_ground_of(int number, vec2 own) {
	if (number <= 0) {
		return own;
	}
	vec4 body = texelFetch(room_shade_bodies, ivec2(number, 0), 0);
	return body.z > 0.5 ? body.xy : own;
}

#endif
