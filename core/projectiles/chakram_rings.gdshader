// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// The chakram rings in flight that no staff draws any more (a newer cast took over the staff while
// the ring still chases foes or flies home: StandInView.add_ring), one batch for all of them (Feel's
// stand-ins' rings, gameplay/feel/stand_in_rings.gd). Each instance is a square round its ring's
// middle; its ring is drawn by the chakram's own drawing (staff_chakram.gdshaderinc, the staff's and
// the ghosts' one), alone, with no collar, so it looks as it did on its staff's tip. Blending is
// premultiplied, as the staff's. Warmed as a batch (BATCH) before the first room.
//
// An instance: TRANSFORM_2D its square (RINGS_HALF times its size each way); COLOR its light's
// colour (rgb) and how opaque it is (a: a caught ring fades into the hand, one that was an echo is
// see-through); INSTANCE_CUSTOM x how big (its cards' growth, shrinking as a caught ring goes), y its glow (below FOE_STEP), and
// FOE_STEP times how far it is an enemy's in FOE_STEPS, z and w its first and second infusion, each an 8-bit RGB packed in a whole
// number (-1 for none).

#include "res://core/projectiles/shot_palette.gdshaderinc"

uniform float glow_strength = 1.0;

#include "res://core/projectiles/staff_chakram.gdshaderinc"
#include "res://core/projectiles/prop_tops.gdshaderinc"

// The square's half-width at size 1 (world units): StandInRings.HALF.
const float RINGS_HALF = 16.0;
// StandInRings.FOE_STEP, FOE_STEPS.
const float FOE_STEP = 16.0;
const float FOE_STEPS = 8.0;

// The pixel, from the ring's middle (world units), and the instance's numbers.
varying vec2 local;
varying flat vec4 ring_light;
varying flat vec4 numbers;

void vertex() {
	ring_light = COLOR;
	numbers = INSTANCE_CUSTOM;
	// The mesh is a quad from 0 to 1 (its UV the same): the square's own coordinates.
	local = (UV - 0.5) * 2.0 * RINGS_HALF * INSTANCE_CUSTOM.x;
	TOPS_PLACE((MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy, MODEL_MATRIX[3].y);
}

vec4 unpacked(float bits) {
	float n = max(bits, 0.0);
	return vec4(floor(n / 65536.0), mod(floor(n / 256.0), 256.0), mod(n, 256.0), 255.0) / 255.0;
}

void fragment() {
	int count = numbers.z < 0.0 ? 0 : (numbers.w < 0.0 ? 1 : 2);
	float foe = floor(numbers.y / FOE_STEP);
	vec4 ring = staff_chakram_colour(local, numbers.x, vec2(1.0, 0.0), -1.0, vec2(0.0), TIME, ring_light.rgb, mod(numbers.y, FOE_STEP), glow_strength, unpacked(numbers.z), unpacked(numbers.w), count, foe / FOE_STEPS);
	COLOR = ring * ring_light.a;
	COLOR *= tops_shown();
}
