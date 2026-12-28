// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

#include "res://core/projectiles/prop_tops.gdshaderinc"

// The shards of a boss's shots that break (`shatter_looks.gd`, which says what is seen when): one
// instance a shot, a disc of its hit radius cut into uneven pieces (UV: the middle of the vertex's piece);
// the mesh holds two cuts (the finer one's UV moved by CUT_AT), and a shot of `big` radius or more shows the finer one. All of it is worked
// out here from the clock: laid over the shot they come in pale, the shot still
// seen through them, and draw apart (the cracks); they are whole as the shot has faded, and fly.
// The instance: its colour the shot's, its alpha the seconds it holds still; its custom data when it broke (`clock`'s seconds), how long it
// waits until it bursts, its own share of a turn, and the way out from the boss (radians).

uniform float clock = 0.0;
uniform float flies = 0.5;
uniform float big = 10.0;

// ShatterLooks.CUT_AT.
const float CUT_AT = 4.0;
const vec3 PALE = vec3(0.93, 0.91, 0.98);
// The seconds it pales over, and how small a piece is as the cracks are widest.
const float PALES = 0.16;
const float CRACKED = 0.82;
// How much of a piece covers the shot while it still stands, and how much of the shot's colour is in the pale.
const float COVERS = 0.55;
const float TINT = 0.3;
// How far a piece flies in all (world pixels), and how much of that is straight out from the boss.
const float FAR = 24.0;
const float OUTWARDS = 0.8;

varying flat vec4 shade;

float dice(float a, float b) {
	return fract(sin(a * 12.9898 + b * 78.233) * 43758.5453);
}

void vertex() {
	float age = clock - INSTANCE_CUSTOM.x;
	float waits = INSTANCE_CUSTOM.y;
	float own = INSTANCE_CUSTOM.z;
	float radius = MODEL_MATRIX[0].x;
	float turn = own * TAU;
	mat2 turned = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	float finer = step(CUT_AT * 0.5, UV.x);
	vec2 cut = UV - vec2(CUT_AT * finer, 0.0);
	vec2 middle = turned * cut;
	vec2 way = normalize(middle);
	float roll = dice(own + cut.x, cut.y);
	float pale = smoothstep(0.0, min(PALES, COLOR.a), age);
	float cracks = smoothstep(COLOR.a * 0.3, waits, age);
	float fly = clamp((age - waits) / flies, 0.0, 1.0);
	float gone = 1.0 - (1.0 - fly) * (1.0 - fly);
	// A piece about its own middle: smaller as the cracks open, then turning and shrinking to nothing.
	float spin = (roll - 0.5) * 9.0 * gone;
	mat2 spun = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin)));
	vec2 piece = spun * (turned * VERTEX - middle) * mix(1.0, CRACKED, cracks) * (1.0 - fly * fly);
	vec2 out_way = vec2(cos(INSTANCE_CUSTOM.w), sin(INSTANCE_CUSTOM.w));
	vec2 flown = (way + out_way * OUTWARDS) * (FAR * (0.6 + 0.8 * roll) + radius) * gone;
	// (The other cut is folded away.)
	float mine = (radius >= big) == (finer > 0.5) ? 1.0 : 0.0;
	VERTEX = (middle + piece + flown / max(radius, 0.001)) * mine;
	// Each piece a little lighter or darker than the next, so the cut is seen.
	vec3 colour = mix(mix(PALE, COLOR.rgb, TINT), COLOR.rgb, smoothstep(0.0, 0.5, fly));
	// Whole by the time the shot under it has faded.
	float whole = smoothstep(COLOR.a * 0.65, COLOR.a, age);
	shade = vec4(colour * (0.72 + 0.28 * dice(cut.y, own)), pale * mix(COVERS, 1.0, whole));
	// Behind a tall prop as its shot was.
	TOPS_PLACE((MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy, MODEL_MATRIX[3].y);
}

void fragment() {
	COLOR = vec4(shade.rgb * shade.a, shade.a);
	COLOR *= tops_shown();
}
