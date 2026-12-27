// SPDX-License-Identifier: GPL-3.0-or-later
// The rooms' long shades (room_shade.gdshaderinc) on what stands in them, for every shader a body's part is drawn
// with: `BODY_SHADE_VERTEX(number)` in vertex() and `COLOR.rgb *= body_shaded();` in fragment(), before what drains
// or fades it. `number` is the body's (its actor id and 1) where the sprite carries it (lit_body_numbered.gdshader),
// else 0: then the body it is a part of is looked for, the one whose box its own place lies in best.
//
// All of a body's parts ask from the one ground place its feet stand on, each pixel at its height over that.
#ifndef BODY_SHADE_INC
#define BODY_SHADE_INC

#include "res://core/display/room_shade.gdshaderinc"

// The first two rows of `room_shade_rows`. Upper: by a body's number, its ground place, half its width and its height (px; 0: not known). Lower: how
// many there are (its first texel), then their numbers.

// How much of the floor's dark what stands in it takes, so a fight reads.
const float BODY_TAKES = 0.9;
// What is as bright as this is light of its own and keeps its colour (`body_shaded_but_light`).
const vec2 OWN_LIGHT = vec2(0.55, 0.85);

varying vec2 shade_world;
// The ground place it stands on, and its number (0: none known).
varying flat vec3 shade_stands;

// The body of number `number`, or with 0 the one that holds `place` best: its ground place, and its number. Below 0:
// it is no body's (a prop, which stands where it is drawn).
vec3 shade_stands_of(int number, vec2 place) {
	if (room_shade_on <= 1.0) {
		return vec3(0.0);
	}
	int found = number;
	if (number == 0) {
		int count = int(texelFetch(room_shade_rows, ivec2(0, 1), 0).x + 0.5);
		float best = 1.0;
		for (int k = 1; k <= count; k++) {
			int other = int(texelFetch(room_shade_rows, ivec2(k, 1), 0).x + 0.5);
			vec4 whose = texelFetch(room_shade_rows, ivec2(other, 0), 0);
			// How far out it lies of the middle of the body's box: 1 on its edge, a few px to spare.
			vec2 off = abs(place - whose.xy + vec2(0.0, whose.w * 0.5)) / vec2(whose.z + 3.0, whose.w * 0.5 + 4.0);
			float out_by = max(off.x, off.y);
			if (out_by < best) {
				best = out_by;
				found = other;
			}
		}
	}
	vec4 whose = texelFetch(room_shade_rows, ivec2(max(found, 0), 0), 0);
	return found > 0 && whose.w > 0.0 ? vec3(whose.xy, float(found)) : vec3(0.0);
}

#define BODY_SHADE_VERTEX(number) { \
	shade_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; \
	shade_stands = shade_stands_of(number, MODEL_MATRIX[3].xy); \
}

// What is left of its colour at the world place `at` of a thing on the ground line `foot`.
vec3 body_shade_left(vec2 at, float foot, int number) {
	vec4 shade = room_shade_of(vec2(at.x, foot), max(foot - at.y, 0.0), number);
	return mix(vec3(1.0), shade.rgb * 1.5, shade.a * BODY_TAKES * (room_shade_on - 1.0));
}

// (`at` is `shade_world`, `standing` is `shade_stands`: a function cannot read a varying.)
vec3 body_shaded_at(vec2 at, vec3 standing) {
	return standing.z > 0.5 ? body_shade_left(at, standing.y, int(standing.z + 0.5)) : vec3(1.0);
}

// The same for what is partly light itself (a staff in a weapon's form): how bright `colour` is keeps it.
vec3 body_shaded_but_light(vec2 at, vec3 standing, vec3 colour) {
	return mix(body_shaded_at(at, standing), vec3(1.0), smoothstep(OWN_LIGHT.x, OWN_LIGHT.y, max(colour.r, max(colour.g, colour.b))));
}

#endif
