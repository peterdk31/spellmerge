// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;

// Burn: flames rooted along the shaft, licking up off its sides and its top and leaning away from
// where it goes, with embers over them. A stronger burn has bigger ones; they shrink as it dies. Between
// them the shaft's middle stays clear, where its eyes are.

#include "res://gameplay/feel/status_look.gdshaderinc"

void vertex() {
	STATUS_ROW
}

const int TONGUES = 14;
const int EMBERS = 5;

// How hot `p` is in a flame, its root at the origin, `tall` high and `wide` at its belly: 1 at its
// heart, 0 at its edge, below 0 outside.
float tongue(vec2 p, float tall, float wide, float sway) {
	float up = -p.y / tall;
	if (up < -0.3 || up > 1.0) {
		return -1.0;
	}
	float x = p.x - sway * max(up, 0.0) * max(up, 0.0);
	// Round at the root, its belly low, drawn out to a point.
	float half_wide = up < 0.12 ? wide * sqrt(max(1.0 - pow((up - 0.12) / 0.42, 2.0), 0.0)) : wide * pow(1.0 - (up - 0.12) / 0.88, 1.25);
	return half_wide <= 0.05 ? -1.0 : (1.0 - abs(x) / half_wide) * (1.0 - 0.45 * max(up, 0.0)) * min(wide * 0.4, 1.0);
}

void fragment() {
	Body b = STATUS_BODY;
	vec2 way = b.head - b.tail;
	float size = b.k * mix(0.8, 1.15, b.strength) * smoothstep(0.0, 1.0, b.shown) * mix(0.55, 1.0, smoothstep(0.0, 0.5, b.left)) * (1.0 - b.gone);
	float flame = -1.0;
	int most = int(mix(6.0, clamp(9.0 * b.k * b.k, 9.0, float(TONGUES)), detail) + 0.5);
	for (int i = 0; i < most && size > 0.05; i++) {
		float n = float(i) + b.seed * 37.0;
		// Each lives, licks up and is gone, another in its place.
		float beat = sim_time * mix(1.3, 1.9, hash1(n)) + hash1(n + 3.0);
		float life = fract(beat);
		float turn = floor(beat) + n * 7.0;
		// One on its crown, two round its foot, the rest up its sides.
		float along = i == 0 ? 0.94 : (i < 3 ? 0.03 : 0.06 + 0.8 * fract(float(i) * 0.37 + 0.22 * hash1(turn)));
		float side = i == 0 ? 0.0 : (i % 2 == 0 ? 1.0 : -1.0) * (i < 3 ? 0.5 : mix(0.75, b.radius > 14.0 ? 0.15 : 0.75, hash1(turn + 5.0)) + 0.25 * hash1(turn + 6.0));
		vec2 root = b.tail + way * along + vec2(side * b.radius, 0.0);
		if (i > 0 && off_face(b, root - vec2(0.0, 5.0 * b.k)) < 0.5 + 0.5 * abs(side) * step(b.radius, 14.0) - 0.45) {
			continue;
		}
		float grown = i < 3 ? 0.8 + 0.2 * sin(beat * 6.2832) : sin(3.1416 * sqrt(life));
		float tall = size * (i == 0 ? 19.0 : 12.0 + 8.0 * hash1(turn + 1.0)) * (0.4 + 0.6 * grown);
		float wide = size * (i == 0 ? 5.5 : 3.6 + 1.8 * hash1(turn + 2.0)) * grown;
		vec2 p = b.p - root + vec2(0.0, i < 3 ? 0.0 : life * 4.0 * size);
		float sway = b.lean * tall * 0.95 + sin(sim_time * 8.0 + n * 2.0 + p.y * 0.25) * 2.4 * size;
		flame = max(flame, tongue(p, tall, wide, sway));
	}
	vec4 drawn = vec4(0.0);
	if (flame > 0.0) {
		vec3 colour = flame > 0.62 ? shades[5] : (flame > 0.4 ? shades[2] : (flame > 0.14 ? shades[1] : shades[0]));
		drawn = solid(colour, flame > 0.4 ? 1.0 : 0.92);
	}
	// Embers go up over it.
	for (int i = 0; i < EMBERS && detail > 0.3; i++) {
		float n = float(i) * 5.0 + b.seed * 91.0;
		float beat = sim_time * 0.8 + hash1(n);
		float life = fract(beat);
		float turn = floor(beat) + n;
		vec2 at = mix(b.tail, b.head, hash1(turn)) + vec2((hash1(turn + 1.0) - 0.5) * b.radius * 2.6 + b.lean * life * 20.0 + sin(life * 9.0 + n) * 2.0, -life * 24.0 * b.k);
		vec2 off = abs(b.p - at);
		if (max(off.x, off.y) < (life < 0.5 ? 0.8 : 0.5) && hash1(turn + 2.0) < size) {
			drawn = solid(life < 0.35 ? shades[5] : (life < 0.7 ? shades[2] : shades[1]), 1.0);
		}
	}
	// Its light on what is round it.
	vec2 past = max(min(b.tail, b.head) - vec2(b.radius, 0.0) - b.p, b.p - max(b.tail, b.head) - vec2(b.radius, 0.0));
	float away = length(max(past, vec2(0.0)));
	float flicker = 0.85 + 0.15 * sin(sim_time * 13.0 + b.seed * 40.0);
	drawn.rgb += shades[1] * 0.2 * flicker * min(size / b.k, 1.0) * pow(clamp(1.0 - away / (12.0 * b.k), 0.0, 1.0), 2.0) * (1.0 - drawn.a);
	COLOR = drawn;
}
