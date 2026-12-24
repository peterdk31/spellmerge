// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
// A puff is laid over what is below it as one premultiplied colour.
render_mode blend_premul_alpha, world_vertex_coords;

// Smoke plumes (gameplay/feel/plumes.gd, content/plumes/): every puff one row of one batch, its
// flight, size and colour worked out here from its birth (`Plumes.puff_at` is the same on the CPU).
// A puff is soft (an effect's softness, docs/STYLE.md "Smooth"): a round of smoke denser in its
// middle, its edge billowing as it turns, a little lighter on its top left; it fades in, grows,
// thins and fades out, so it never pops.
//
// A row (Plumes.STRIDE floats; the batch sits untransformed at the origin, so the transform carries
// data, in full floats on every renderer):
//   MODEL_MATRIX[0].xy  its push off its source at birth (px/s)
//   MODEL_MATRIX[1].x   its birth, on `now`'s clock (s)
//   MODEL_MATRIX[1].y   its life (s)
//   MODEL_MATRIX[3].xy  where it was born
//   COLOR               its kind / KIND_CODE, its seed, its size's share
//                       (0 to 1: 0.8 to 1.2 times its kind's), its strength
// The colour is between 0 and 1 and needs no more than bytes.
//
// `kind_table`: a row a kind (Plumes.KIND_COLUMNS texels): its three colours over its life, then
// (size at birth, size at its end, rise, drag) and (drift, billow, fade-in, 0).

const float KIND_CODE = 255.0;

#include "res://core/projectiles/prop_tops.gdshaderinc"

uniform sampler2D kind_table : filter_nearest;
uniform int kind_rows = 1;
uniform float now = 0.0;

varying vec4 tint;
varying vec3 puff;

void vertex() {
	vec2 push = MODEL_MATRIX[0].xy;
	float born = MODEL_MATRIX[1].x;
	float life = MODEL_MATRIX[1].y;
	vec2 from = MODEL_MATRIX[3].xy;
	int k = clamp(int(floor(COLOR.r * KIND_CODE + 0.5)), 0, kind_rows - 1);
	float seed = COLOR.g;
	float t = now - born;
	bool alive = life > 0.0 && t >= 0.0 && t < life;
	VERTEX = vec2(0.0);
	tint = vec4(0.0);
	puff = vec3(0.0);
	// An unused or spent row is folded away, with none of the work below.
	if (alive) {
		float u = t / life;
		vec4 shape = texelFetch(kind_table, ivec2(3, k), 0);
		vec4 more = texelFetch(kind_table, ivec2(4, k), 0);
		float drag = shape.w;
		vec2 at = from + push * (1.0 - exp(-drag * t)) / max(drag, 0.001) + vec2(0.0, -shape.z * t);
		at.x += sin(seed * 6.28318530718 + t * 1.7) * more.x * u;
		float grown = 1.0 - (1.0 - u) * (1.0 - u);
		float across = mix(shape.x, shape.y, grown) * (0.8 + 0.4 * COLOR.b);
		// Its colour: the three of its kind evenly over its life.
		float c = u * 2.0;
		vec4 a = texelFetch(kind_table, ivec2(0, k), 0);
		vec4 b = texelFetch(kind_table, ivec2(1, k), 0);
		vec4 e = texelFetch(kind_table, ivec2(2, k), 0);
		vec4 colour = c < 1.0 ? mix(a, b, c) : mix(b, e, c - 1.0);
		colour.a *= smoothstep(0.0, more.z, u) * COLOR.a;
		tint = colour;
		puff = vec3(seed, more.y, t);
		VERTEX = at + (UV - vec2(0.5)) * across;
	}
	TOPS_PLACE(VERTEX, MODEL_MATRIX[3].y);
}

void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	float d = length(p);
	float turn = atan(p.y, p.x);
	float seed = puff.x;
	float billow = puff.y;
	// Its edge, lumpy by its billow: a few slow lobes, turning as it rises.
	float lobes = sin(turn * 3.0 + seed * 31.0 + puff.z * 0.9) * 0.6 + sin(turn * 5.0 - seed * 17.0 - puff.z * 0.6) * 0.4;
	float edge = 0.95 - 0.12 * billow + 0.12 * billow * lobes;
	float thick = 1.0 - smoothstep(edge * 0.3, edge, d);
	// Lit from the top left, as the art is.
	float lit = 1.0 + 0.16 * clamp(-(p.x + p.y) * 0.7, -1.0, 1.0);
	float alpha = thick * tint.a;
	COLOR = vec4(min(tint.rgb * lit, vec3(1.0)) * alpha, alpha);
	COLOR *= tops_shown();
}
