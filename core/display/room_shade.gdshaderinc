// SPDX-License-Identifier: GPL-3.0-or-later
// The one answer to "does this room's low light reach this place, at this height?" (the owner, 2026-12-26: "Build
// it"; gameplay/feel/shade_field.gd writes what is read here). The floor asks at its own height
// (gameplay/feel/ground/lit_floor.gdshader), what stands on it at its ground place and each pixel's height over it
// (body_shade.gdshaderinc), so no shade is drawn: whoever is drawn is darkened by its own shader.
//
// A shade is a row of numbers (gameplay/feel/shade_rows.gd, "A row"): along it the dark sinks from its thing's height
// at the foot to the floor at the far end, so a place `height` up is as a floor place that much farther along.
// `room_shade_cells` names the rows that come near each square of the world, wrapping round it, so every view reads
// one small picture. The darkest answers: two shades never darken twice.
//
// No local here has the name of a uniform or varying of a shader that includes it: on Vulkan Godot takes the one for
// the other and the shader fails (test_shade_field.gd reads them all).
#ifndef ROOM_SHADE_INC
#define ROOM_SHADE_INC

// First two rows of the bodies' places (body_shade.gdshaderinc), then the shades' rows, so many beside each other.
global uniform sampler2D room_shade_rows : filter_nearest, repeat_disable;
// The squares, and under them the bodies' shapes as they are drawn now, a bit a texel (gameplay/feel/shade_field.gd).
global uniform sampler2D room_shade_cells : filter_nearest, repeat_disable;
// The shapes of the things thrown: their own pictures.
global uniform sampler2D room_shade_pictures : filter_linear, repeat_disable;
global uniform sampler2D room_shade_floors : filter_linear, repeat_disable;
// 0: no room has a low light, nothing is read; 1: shades lie on the floor alone; up to 2: so much on what stands there.
global uniform float room_shade_on;

const float SHADE_CELL = 32.0;
const ivec2 SHADE_CELLS = ivec2(64, 32);
// A square's texels, four rows each.
const int SHADE_TEXELS = 8;
// The floor pictures' cell (px).
const float SHADE_FLOOR_CELL = 8.0;
// The floor's own height, for `room_shade_at`.
const float SHADE_FLOOR = -1.0;
// How softly a shade's upper edge ends on what stands in it (px).
const float SHADE_EASE = 5.0;

// The shades beside each other, and under how many of the bodies' rows.
const int SHADE_ACROSS = 128;
const int SHADE_STANDS = 2;
const int SHADE_DRAWN_WIDE = 512;

// Texel `k` of the row of shade `row`.
vec4 shade_row(int row, int k) {
	return texelFetch(room_shade_rows, ivec2((row & (SHADE_ACROSS - 1)) * 8 + k, SHADE_STANDS + row / SHADE_ACROSS), 0);
}

// Whether a body is drawn at the texel `at` of the shapes' picture.
float shade_drawn(ivec2 at) {
	ivec2 where = ivec2((at.y & 31) * (SHADE_DRAWN_WIDE / 32) + (at.x >> 5), SHADE_CELLS.y + (at.y >> 5));
	int bits = int(texelFetch(room_shade_cells, where, 0)[(at.x >> 3) & 3] * 255.0 + 0.5);
	return float((bits >> (at.x & 7)) & 1);
}

// The same between the texels, as a picture filtered would have it, no farther than its tile (`least` to `most`).
float shade_drawn_soft(vec2 texel, vec2 least, vec2 most) {
	vec2 from = floor(texel - 0.5);
	vec2 part = texel - 0.5 - from;
	ivec2 a = ivec2(clamp(from, least, most));
	ivec2 b = ivec2(clamp(from + 1.0, least, most));
	return mix(mix(shade_drawn(a), shade_drawn(ivec2(b.x, a.y)), part.x), mix(shade_drawn(ivec2(a.x, b.y)), shade_drawn(b), part.x), part.y);
}

// How dark the shade of `row` is at the ground place `at`, `height` over it, for body `number` (0: none).
float shade_row_at(int row, vec2 at, float height, int number) {
	vec4 one = shade_row(row, 0);
	vec4 two = shade_row(row, 1);
	vec4 three = shade_row(row, 2);
	vec4 four = shade_row(row, 3);
	bool upright = height >= 0.0;
	if (upright) {
		// What throws it is never in it: a body by its number, a thing by the ground it stands on.
		vec4 own = shade_row(row, 4);
		if (four.z > 1.5 ? int(own.x + 0.5) == number : (at.x > own.x && at.y > own.y && at.x < own.z && at.y < own.w)) {
			return 0.0;
		}
	}
	float up = max(height, 0.0) / four.w;
	float along = 0.0;
	float lies = 0.0;
	if (four.z < -0.5) {
		// A box under a light endlessly far, swept along its way: `one` its ground, `two` the way across and how far to
		// either side it reaches, `three` one over how far it falls, its length and blur. Back toward the light the
		// ground is met at `met` and left at `past`, in shares of that length.
		vec2 a = (at - one.xy) * three.xy;
		vec2 b = (at - one.zw) * three.xy;
		vec2 first = min(a, b);
		vec2 last = max(a, b);
		float met = max(first.x, first.y);
		float past = min(last.x, last.y);
		along = max(met, 0.0);
		float side = dot(two.xy, at);
		float blur = max(three.w * along * three.z, upright ? 1.5 : 0.001);
		lies = met <= past && past >= 0.0 && along + up < 1.0 ? clamp(min(side - two.z, two.w - side) / blur, 0.0, 1.0) : 0.0;
	} else if (four.z < 0.5) {
		// A box: `one` its two sides' corners, `two` the ways in from each side, `three` the light, length and blur.
		vec2 ray = at - three.xy;
		vec2 across = one.zw - one.xy;
		vec2 out_of = vec2(-across.y, across.x);
		float past = dot(out_of, ray) / dot(out_of, one.xy - three.xy);
		float from_top = length(ray) * (1.0 - 1.0 / max(past, 1.0));
		float in_by = min(dot(two.xy, at - one.xy), dot(two.zw, at - one.zw));
		along = from_top / three.z;
		float blur = max(three.w * from_top, upright ? 1.5 : 0.001);
		lies = past >= 1.0 && in_by > 0.0 && along + up < 1.0 ? min(in_by / blur, 1.0) : 0.0;
	} else {
		// A shape: `one` its foot and the way it falls, `two` its place on its page, `three` its left side from the
		// foot, its width, its length and how far its light is.
		vec2 from = at - one.xy;
		float down = dot(from, one.zw);
		vec2 side = one.w > 0.0 ? vec2(one.w, -one.z) : vec2(-one.w, one.z);
		float over = (dot(from, side) / max(1.0 + down / three.w, 0.01) - three.x) / three.y;
		along = down / three.z;
		float to_top = along + up;
		if (along >= 0.0 && to_top < 1.0 && over >= 0.0 && over < 1.0) {
			vec2 texel = two.xy + vec2(over, 1.0 - to_top) * two.zw;
			bool as_drawn = four.z > 1.5;
			vec2 most = two.xy + two.zw - 1.0;
			if (as_drawn) {
				// Drawn out to twice its size and more: between its texels, or its edge would be steps on the floor.
				float a = shade_drawn_soft(texel, two.xy, most);
				lies = upright ? smoothstep(0.2, 0.8, a) : smoothstep(0.3, 0.7, a);
			} else if (upright) {
				lies = smoothstep(0.2, 0.8, textureLod(room_shade_pictures, texel / vec2(textureSize(room_shade_pictures, 0)), 0.0).a);
			} else {
				lies = step(0.5, texelFetch(room_shade_pictures, ivec2(min(floor(texel), most)), 0).a);
			}
		}
	}
	if (upright) {
		lies *= clamp((1.0 - along - up) * four.w / SHADE_EASE, 0.0, 1.0);
	}
	// A body's comes in past the small shadow at its foot, which lies on the floor already.
	float begins = shade_row(row, 7).z;
	if (begins > 0.0) {
		lies *= smoothstep(0.35, 1.0, along * three.z / begins);
	} else if (upright && along * three.z < -begins) {
		// Before its thing's foot a shape lies on the floor alone.
		lies = 0.0;
	}
	return lies * four.x * (1.0 - four.y * clamp(along, 0.0, 1.0));
}

// The shade's colour, and how much of it lies (a) at the ground place `at`, `height` over it (SHADE_FLOOR: the floor
// itself), for body `number`.
vec4 room_shade_of(vec2 at, float height, int number) {
	if (room_shade_on <= (height < 0.0 ? 0.5 : 1.0)) {
		return vec4(0.0);
	}
	ivec2 cell = ivec2(floor(at / SHADE_CELL)) & (SHADE_CELLS - 1);
	float darkest = 0.0;
	int whose = 0;
	for (int t = 0; t < SHADE_TEXELS; t++) {
		vec4 rows = texelFetch(room_shade_cells, ivec2(cell.x * SHADE_TEXELS + t, cell.y), 0) * 255.0;
		for (int k = 0; k < 4; k++) {
			int row = int(rows[k] + 0.5);
			if (row == 0) {
				break;
			}
			float dark = shade_row_at(row, at, height, number);
			if (dark > darkest) {
				darkest = dark;
				whose = row;
			}
		}
		// They are named from the first on: a texel not full is the last.
		if (rows.w < 0.5) {
			break;
		}
	}
	if (whose == 0) {
		return vec4(0.0);
	}
	vec4 colour = shade_row(whose, 5);
	float ground = 1.0;
	if (height < 0.0) {
		// The floor under it: none past its edge nor over a pit, let out over the half cell before them.
		vec4 floor_box = shade_row(whose, 6);
		vec4 last = shade_row(whose, 7);
		if (last.x > 0.0) {
			vec2 place = clamp((at - floor_box.xy) / SHADE_FLOOR_CELL, vec2(-0.5), last.xy + 0.5);
			ground = clamp(textureLod(room_shade_floors, (floor_box.zw + place) / vec2(textureSize(room_shade_floors, 0)), 0.0).r * 2.0 - 1.0, 0.0, 1.0);
		}
		ground *= last.w;
	}
	return vec4(colour.rgb, colour.a * darkest * ground);
}

vec4 room_shade_at(vec2 at, float height) {
	return room_shade_of(at, height, 0);
}

#endif
