// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;

// Burn: the body itself on fire. A low sheet of flame runs along its outline and tongues rise out of it,
// each rooted on the body, leaning away from where it goes, with embers over them. A bigger body has more
// of them; a stronger burn bigger ones; they sink as it dies.

#include "res://gameplay/feel/status_front.gdshaderinc"

void vertex() {
	STATUS_ROW
	STATUS_BEHIND
}

const int TONGUES = 24;
const int EMBERS = 5;

// How hot `p` is in a flame, its root at the origin, `tall` high and `wide` at its belly: 1 at its
// heart, 0 at its edge, below 0 outside.
float tongue(vec2 p, float tall, float wide, float sway) {
	float up = -p.y / tall;
	if (up < -0.2 || up > 1.0) {
		return -1.0;
	}
	float x = p.x - sway * max(up, 0.0) * max(up, 0.0);
	// Broad at the root, drawn out to a point.
	float half_wide = wide * (up < 0.0 ? 1.0 + up * 3.0 : pow(1.0 - up, 1.15));
	return half_wide <= 0.05 ? -1.0 : (1.0 - abs(x) / half_wide) * (1.0 - 0.5 * max(up, 0.0)) * min(wide * 0.45, 1.0);
}

void fragment() {
	Body b = STATUS_BODY;
	float alive = smoothstep(0.0, 1.0, b.shown) * mix(0.55, 1.0, smoothstep(0.0, 0.5, b.left)) * (1.0 - b.gone);
	// (On a big body the flames are more, and somewhat bigger.)
	float size = mix(1.0, b.k, 0.8) * mix(0.8, 1.15, b.strength) * mix(1.0, 0.6, b.small) * alive;
	float flame = -1.0;
	float many = mix(5.0, clamp(9.0 * b.k * b.k, 9.0, float(TONGUES)), detail) * mix(1.0, 0.5, b.small);
	for (int i = 0; i < TONGUES && float(i) < many && size > 0.05; i++) {
		float n = float(i) + b.seed * 37.0;
		// Each licks up and sinks back, then stands somewhere else.
		float beat = sim_time * mix(1.2, 1.8, hash1(n)) + hash1(n + 3.0);
		float life = fract(beat);
		float turn = floor(beat) + n * 7.0;
		// One on its crown, two at its foot, the rest spread up its two edges; on a broad one some before it.
		float u = i == 0 ? 0.97 : (i < 3 ? 0.03 : 0.05 + 0.88 * fract(float(i) * 0.618 + 0.1 * hash1(turn) + b.seed));
		if (!near_body(b, b.p, u, 8.0 * size + abs(b.lean) * 24.0 * size, 24.0 * size, 5.0 * size)) {
			continue;
		}
		float side = i == 0 ? 0.0 : (i % 2 == 0 ? 0.9 : -0.9);
		if (b.radius > 14.0 && i > 2 && i % 4 > 1) {
			side *= 0.1 + 0.7 * hash1(turn + 5.0);
		}
		vec2 root = on_body(b, u, side);
		float grown = i < 3 ? 0.8 + 0.2 * sin(beat * 6.2832) : sin(3.1416 * sqrt(life));
		grown *= min(many - float(i), 1.0) * mix(0.35, 1.0, off_eyes(b, root - vec2(0.0, 5.0 * size)));
		float tall = size * (i == 0 ? 19.0 : 11.0 + 13.0 * hash1(turn + 1.0)) * grown;
		float wide = size * (i == 0 ? 5.5 : 4.2 + 2.2 * hash1(turn + 2.0)) * sqrt(grown);
		float sway = b.lean * tall * 0.95 + sin(sim_time * 8.0 + n * 2.0 + b.p.y * 0.25) * 2.0 * size;
		if (tall > 1.0) {
			flame = max(flame, tongue(b.p - root, tall, wide, sway));
		}
	}
	// The sheet they rise from, along its outline.
	vec2 from = b.p - b.tail;
	float u = dot(from, b.up) / b.tall;
	float off = dot(from, b.across);
	if (u > -0.03 && u < 1.03) {
		float past_edge = abs(off) - edge_at(b, u, off);
		float thick = size * smoothstep(-0.03, 0.1, u) * (4.6 * noise2(vec2(off * 0.12 + b.seed * 40.0, b.p.y * 0.2 + sim_time * 7.0)) - 0.6);
		if (thick > 0.4 && past_edge > -0.9 * size && past_edge < thick) {
			flame = max(flame, 0.6 * (1.0 - max(past_edge, 0.0) / thick));
		}
	}
	// It thins out round its eyes.
	float clear = off_eyes(b, b.p);
	flame -= 0.8 * (1.0 - clear);
	vec4 drawn = vec4(0.0);
	if (flame > 0.0) {
		vec3 colour = flame > 0.62 ? shades[5] : (flame > 0.4 ? shades[2] : (flame > 0.14 ? shades[1] : shades[0]));
		drawn = solid(colour, flame > 0.4 ? 1.0 : 0.92);
	}
	// Embers go up over it.
	for (int i = 0; i < EMBERS && detail > 0.2; i++) {
		float n = float(i) * 5.0 + b.seed * 91.0;
		float beat = sim_time * 0.8 + hash1(n);
		float life = fract(beat);
		float turn = floor(beat) + n;
		vec2 at = on_body(b, hash1(turn), (hash1(turn + 1.0) - 0.5) * 2.0) + vec2(b.lean * life * 20.0 + sin(life * 9.0 + n) * 2.0, -life * 24.0 * b.k);
		vec2 away = abs(b.p - at);
		if (max(away.x, away.y) < (life < 0.5 ? 0.8 : 0.5) * smoothstep(0.2, 0.6, detail) && hash1(turn + 2.0) < size) {
			drawn = solid(life < 0.35 ? shades[5] : (life < 0.7 ? shades[2] : shades[1]), 1.0);
		}
	}
	// Its light on what is round it, as round as it is.
	float t;
	float away = max(line_distance(b.p, b.tail, b.head, t) - b.radius * 0.5, 0.0);
	float flicker = 0.85 + 0.15 * sin(sim_time * 13.0 + b.seed * 40.0);
	drawn.rgb += shades[1] * 0.2 * flicker * alive * clear * pow(clamp(1.0 - away / (b.radius * 0.5 + 8.0 * b.k), 0.0, 1.0), 2.0) * (1.0 - drawn.a);
	COLOR = eyes_clear(b, drawn);
	COLOR *= tops_shown();
}
