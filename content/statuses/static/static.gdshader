// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;

// Static: a charge that wants out. Jagged arcs leap over the body and down to the floor, a few at a
// time; its loose fibres stand on end at its head; splinters hang in the air round it. It crackles
// harder the stronger it is.

#include "res://gameplay/feel/status_look.gdshaderinc"

void vertex() {
	STATUS_ROW
}

const int ARCS = 4;
const int JOINTS = 5;
const int HAIRS = 9;

void fragment() {
	Body b = STATUS_BODY;
	vec2 way = b.head - b.tail;
	float tall = length(way);
	vec2 along_way = way / max(tall, 0.01);
	float shown = smoothstep(0.0, 1.0, b.shown) * (1.0 - b.gone);
	vec4 drawn = vec4(0.0);
	// The fibres, fanned out over its head, trembling.
	for (int i = 0; i < HAIRS; i++) {
		if (detail < 0.4 && i % 2 == 1) {
			continue;
		}
		float n = float(i) + b.seed * 19.0;
		float fan = (float(i) / float(HAIRS - 1) - 0.5) * 2.7;
		float shake = sin(sim_time * 31.0 + n * 5.0) * 0.07;
		vec2 out_way = vec2(sin(fan + shake), -cos(fan + shake));
		vec2 root = b.head + vec2(sin(fan), 0.35 * (1.0 - cos(fan))) * min(b.radius * 0.5, 4.0 * b.k) + vec2(0.0, 2.0);
		float t;
		float off = line_distance(b.p, root, root + out_way * (6.0 + 5.0 * hash1(n)) * b.k * shown, t);
		if (off < mix(0.75, 0.4, t) && shown > 0.1) {
			drawn = solid(t > 0.75 ? shades[2] : shades[1], 1.0);
		}
	}
	// Splinters hang round it, shivering.
	for (int i = 0; i < 5 && detail > 0.3; i++) {
		float n = float(i) * 3.0 + b.seed * 29.0;
		float side = i % 2 == 0 ? 1.0 : -1.0;
		vec2 at = mix(b.tail, b.head, hash1(n) * 0.7) + vec2(side * (b.radius + (4.0 + 5.0 * hash1(n + 1.0)) * b.k), sin(sim_time * 2.0 + n) * 1.5 + (1.0 - shown) * 6.0);
		at += vec2(sin(sim_time * 43.0 + n), cos(sim_time * 37.0 + n)) * 0.5;
		vec2 q = b.p - at;
		q = vec2(q.x * 0.8 + q.y * 0.6 * side, q.y * 0.8 - q.x * 0.6 * side);
		if (abs(q.x) < 0.7 && abs(q.y) < 1.8 && shown > 0.2) {
			drawn = solid(shades[4], 1.0);
		}
	}
	// The arcs: each strikes from one side of it to the other or to the floor, holds and fades.
	float near = 1000.0;
	float bright = 0.0;
	int most = int(mix(2.0, float(ARCS), detail) + 0.5);
	for (int i = 0; i < most; i++) {
		float beat = sim_time * mix(3.4, 5.2, b.strength) + float(i) * 0.37 + b.seed * 7.0;
		float life = fract(beat);
		float turn = floor(beat) * 11.0 + float(i) * 3.0 + b.seed * 53.0;
		float live = (1.0 - smoothstep(0.45, 0.85, life)) * shown;
		if (live <= 0.02 || hash1(turn + 9.0) > 0.88) {
			continue;
		}
		float side = hash1(turn) > 0.5 ? 1.0 : -1.0;
		float low = hash1(turn + 1.0);
		vec2 from = mix(b.tail, b.head, 0.35 + 0.6 * low) + vec2(side * b.radius * 0.8, 0.0);
		vec2 to = i == 0 ? vec2(b.tail.x + side * (b.radius + 9.0 * b.k), max(b.tail.y, b.head.y) + 1.0) : mix(b.tail, b.head, 0.05 + 0.5 * hash1(turn + 2.0)) - vec2(side * b.radius * 1.1, 0.0);
		vec2 bulge = i == 0 ? vec2(side * 5.0, 0.0) * b.k : (i % 2 == 0 ? vec2(side * 9.0, 0.0) * b.k : vec2(0.0));
		vec2 last = from;
		for (int j = 1; j <= JOINTS; j++) {
			float u = float(j) / float(JOINTS);
			vec2 next = mix(from, to, u) + bulge * sin(u * 3.1416);
			if (j < JOINTS) {
				next += (vec2(hash1(turn + float(j) * 1.7), hash1(turn + float(j) * 2.9)) - 0.5) * 9.0 * b.k;
			}
			float t;
			float off = line_distance(b.p, last, next, t);
			if (off / max(live, 0.35) < near) {
				near = off / max(live, 0.35);
				bright = live;
			}
			last = next;
		}
	}
	// They thin away to nothing over its eyes.
	near /= max(off_face(b, b.p), 0.02);
	if (near < 0.5 * sqrt(b.k)) {
		drawn = solid(WHITE_HOT, 1.0);
	} else if (near < 1.2 * sqrt(b.k)) {
		drawn = solid(shades[1], 1.0);
	}
	drawn.rgb += shades[1] * bright * 0.5 * pow(clamp(1.0 - near / (8.0 * b.k), 0.0, 1.0), 2.0) * (1.0 - drawn.a);
	COLOR = drawn;
}
