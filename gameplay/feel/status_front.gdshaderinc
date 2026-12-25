// SPDX-License-Identifier: GPL-3.0-or-later
// What the shader of a status look's `front` includes (gameplay/feel/status_look.gdshaderinc has the
// rest, and all a `floor` needs). A front is drawn over every body and prop, so it goes behind a tall
// prop with the body it is on: `STATUS_BEHIND` last in its vertex stage, `COLOR *= tops_shown();` last in
// its fragment stage.
#ifndef STATUS_FRONT_INC
#define STATUS_FRONT_INC

#include "res://gameplay/feel/status_look.gdshaderinc"
#include "res://core/projectiles/prop_tops.gdshaderinc"

#define STATUS_BEHIND TOPS_PLACE(VERTEX, MODEL_MATRIX[3].y + feet_under(INSTANCE_CUSTOM, COLOR, s_wide) - TOPS_LINE_UP);

// How far a body over a prop is drawn before it (`LeapLook.OVER`).
const float OVER_PROPS = 32.0;

// How far under the middle of a front's drawing its body stands, as it is sorted.
float feet_under(vec4 line, vec4 row, vec2 wide) {
	float tall = max(length(line.xy), 1.0);
	return abs(line.y) * 0.5 + (mod(line.z, 16.0) * 2.0 - (past.y - past.x) * scale_of(tall, max(wide.x * tall, 3.0))) * 0.5 + step(1024.0, row.y) * OVER_PROPS;
}

#endif
