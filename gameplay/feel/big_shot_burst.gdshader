// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;

// A player's biggest shot, a sun, as it ends (`big_shot_bursts.gd`): its fire flares outward, opens to a ring and burns
// away, the player's colour at its tips (`sun_flame`). On the art's pixels.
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
	bool shown = age >= 0.0 && age < 1.0;
	vec2 middle = MODEL_MATRIX[3].xy;
	float r = MODEL_MATRIX[0].x;
	Look L = look_from_color(COLOR, INSTANCE_CUSTOM.rgb, fract(middle.x * 0.37 + middle.y * 0.61) * 8.0, false);
	SET_LOOK(L);
	VERTEX = shown ? middle + sign(VERTEX - middle) * (r * 2.0 + 4.0) : vec2(-1.0e6);
	at_world = VERTEX;
	where = vec4(middle, r, age);
	TOPS_PLACE(VERTEX, MODEL_MATRIX[3].y);
}

void fragment() {
	vec2 q = floor(at_world * ART_DETAIL) - floor(where.xy * ART_DETAIL);
	float R = where.z * ART_DETAIL * smoothstep(BIG_FROM * 0.5, BIG_WHOLE, where.z);
	float age = where.w;
	float el = big_element(bits);
	float out_by = 1.0 - (1.0 - age) * (1.0 - age);
	int who = int(player);
	vec2 p = q / R;
	float d = length(p);
	vec2 dir = p / max(d, 0.001);
	// A front that runs out and frays, hollow behind it: its element's own fire, bent round it.
	float behind = abs(d - mix(0.72, 1.15, out_by)) / mix(0.45, 0.2, out_by);
	float ragged = 0.55 * (sun_fire(p, 0.0, dir, out_by * 0.5, el) - 0.5) + 0.65 * big_noise(p * 4.0 - dir * out_by * 5.0 + seed);
	float heat = ragged * 1.35 + 0.2 - behind * 0.55 - age * 1.05;
	COLOR = sun_flame(heat, BigRamp(hot, hi, mid, lo, P_LIGHT[who], P_BASE[who]));
	COLOR *= tops_shown();
}
