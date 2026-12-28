// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;

// A player's biggest shot as it ends (`big_shot_bursts.gd`): a globe's glass flies off in pieces and its element bursts out in
// a ring of flames; a sun's fire flares outward, the player's colour at its tips, and burns away. On the art's pixels.
// The instance: its place, its hit radius in the x axis, a shot's own colour and core (`shot_look.gdshaderinc`), and in
// the core's alpha `clock` as it began.

#include "res://core/projectiles/shot_palette.gdshaderinc"
#include "res://core/projectiles/shot_look.gdshaderinc"
#include "res://core/projectiles/prop_tops.gdshaderinc"
#include "res://core/projectiles/shot_big.gdshaderinc"

uniform float clock = 0.0;
uniform float lasts = 0.55;

varying vec2 at_world;
varying flat vec4 where;

void vertex() {
	float age = (clock - INSTANCE_CUSTOM.a) / lasts;
	bool shown = age >= 0.0 && age < 1.0 && big_way < 4;
	vec2 middle = MODEL_MATRIX[3].xy;
	float r = MODEL_MATRIX[0].x;
	Look L = look_from_color(COLOR, INSTANCE_CUSTOM.rgb, fract(middle.x * 0.37 + middle.y * 0.61) * 8.0, false);
	SET_LOOK(L);
	VERTEX = shown ? middle + sign(VERTEX - middle) * (r * 2.1 + 4.0) : vec2(-1.0e6);
	at_world = VERTEX;
	where = vec4(middle, r, age);
	TOPS_PLACE(VERTEX, MODEL_MATRIX[3].y);
}

void fragment() {
	vec2 q = floor(at_world * ART_DETAIL) - floor(where.xy * ART_DETAIL);
	float R = where.z * ART_DETAIL * smoothstep(BIG_FROM * 0.5, BIG_WHOLE, where.z);
	float age = where.w;
	float el = big_element(bits);
	float sun = big_stage(where.z, el).x;
	float out_by = 1.0 - (1.0 - age) * (1.0 - age);
	int who = int(player);
	float d = length(q) / R;
	vec2 dir = q / max(length(q), 0.5);
	// The fire: a front that runs out and frays, hollow behind it.
	float front = mix(mix(0.55, 1.0, sun), mix(1.35, 1.6, sun), out_by);
	float thick = mix(mix(0.75, 0.45, sun), mix(0.3, 0.2, sun), out_by);
	float behind = abs(d - front * 0.72) / thick;
	float n = 0.65 * big_noise(q / R * 4.0 - dir * out_by * 5.0 + seed) + 0.35 * big_noise(q / R * 9.0 - dir * out_by * 8.0 + seed);
	float heat = n * 1.5 - behind * 0.55 - age * 1.05;
	vec4 colour = heat < 0.0 ? vec4(0.0) : vec4(heat > mix(0.62, 0.85, sun) ? hot : heat > mix(0.4, 0.55, sun) ? hi : heat > 0.2 ? mid : sun > 0.5 ? P_BASE[who] : lo, 1.0);
	if (el == EL_VOID && heat > 0.62) {
		colour = vec4(OUTLINE, 1.0);
	}
	if (sun < 1.0) {
		BigRamp ramp = BigRamp(hot, hi, mid, lo, P_LIGHT[who], P_BASE[who], P_SHADOW[who]);
		colour = big_over(colour, big_glass(q, R, out_by * (1.0 - sun) + sun, ramp));
	}
	COLOR = colour * tops_shown();
}
