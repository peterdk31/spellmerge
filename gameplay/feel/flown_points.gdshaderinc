// SPDX-License-Identifier: GPL-3.0-or-later
// Things drawn by plain canvas calls (a lob's ball, a thunderbolt's channel; FlownPoints,
// gameplay/feel/flown_points.gd), each behind the tall props it passes behind: a vertex is the thing's
// whose point is nearest, by `near_by` (0 on an axis: it reaches any way along it).
#include "res://core/projectiles/prop_tops.gdshaderinc"

const int POINTS_MOST = 32;
// Each thing's point (xy) and the line it flies on (z).
uniform vec3 points[32];
uniform int point_count = 0;
uniform vec2 near_by = vec2(1.0);
// For a line between two things in the air: each of its points is on a line of its own.
uniform bool each_its_own = false;

void vertex() {
#ifdef FLOWN_SHAPES
	// A corner of the shape this instance is not lies with the rest of it in one point: nothing.
	if (abs(UV.x - INSTANCE_CUSTOM.x) > 0.5) {
		VERTEX = vec2(0.0);
	}
#endif
	vec2 at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	float line = 1.0e6;
	float nearest = 1.0e12;
	for (int i = 0; i < POINTS_MOST; i++) {
		if (i >= point_count) {
			break;
		}
		vec2 off = (at - points[i].xy) * near_by;
		float far = dot(off, off);
		line = far < nearest ? points[i].z : line;
		nearest = min(nearest, far);
	}
	TOPS_PLACE(at, each_its_own ? at.y : line);
}

void fragment() {
	COLOR.a *= tops_shown();
}
