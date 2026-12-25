// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;

// Static: a charge that wants out. Jagged arcs leap over the body and down to the floor, a few at a
// time; its loose fibres stand on end at its head; splinters hang in the air round it. Its arcs are
// thicker the stronger it is.

#include "res://gameplay/feel/status_front.gdshaderinc"

void vertex() {
	STATUS_ROW
	STATUS_BEHIND
}

const int ARCS = 4;
const int JOINTS = 5;
const int HAIRS = 9;

// `at`, or if that is by the body's eyes the nearest place well clear of them: an arc goes round.
vec2 round_eyes(Body b, vec2 at) {
	vec2 off = (at - b.eyes) / (b.eye_half * 1.42 + 3.0 * b.k);
	float far = length(off);
	return b.eye_half.x <= 0.0 || far >= 1.0 ? at : b.eyes + (far > 0.05 ? off / far : vec2(0.0, 1.0)) * (b.eye_half * 1.42 + 3.0 * b.k);
}

void fragment() {
	Body b = STATUS_BODY;
	float shown = smoothstep(0.0, 1.0, b.shown) * (1.0 - b.gone);
	vec4 drawn = vec4(0.0);
	// The fibres: thin, no two alike, each bent and twitching, here and gone.
	bool by_head = distance(b.p, b.head) < 18.0 * b.k;
	for (int i = 0; i < HAIRS && by_head; i++) {
		float here = i % 2 == 1 ? smoothstep(0.2, 0.6, detail) : 1.0;
		float n = float(i) + b.seed * 19.0;
		float twitch = floor(sim_time * 11.0 + n * 3.0);
		if (hash1(n + twitch * 1.3) > 0.72) {
			continue;
		}
		float fan = (float(i) / float(HAIRS - 1) - 0.5) * 2.6 + (hash1(n) - 0.5) * 0.5;
		vec2 out_way = vec2(sin(fan), -cos(fan));
		vec2 root = b.head + vec2(sin(fan) * min(b.radius * 0.6, 5.0 * b.k), 1.5);
		vec2 bent = vec2(out_way.y, -out_way.x) * (hash1(n + twitch) - 0.5) * 4.0 * b.k;
		float far = (3.0 + 8.0 * hash1(n + 1.0)) * b.k * shown * here;
		vec2 elbow = root + out_way * far * 0.5 + bent;
		float t;
		float off = min(line_distance(b.p, root, elbow, t), line_distance(b.p, elbow, root + out_way * far, t));
		if (off < 0.4 && shown * here > 0.1) {
			drawn = solid(hash1(n + twitch * 2.1) > 0.6 ? WHITE_HOT : shades[1], 1.0);
		}
	}
	// Splinters hang round it, shivering.
	float hang = smoothstep(0.2, 0.6, detail) * (1.0 - b.small) * shown;
	for (int i = 0; i < 5 && hang > 0.05; i++) {
		float n = float(i) * 3.0 + b.seed * 29.0;
		float side = i % 2 == 0 ? 1.0 : -1.0;
		vec2 at = mix(b.tail, b.head, hash1(n) * 0.7) + vec2(side * (b.radius + (4.0 + 5.0 * hash1(n + 1.0)) * b.k), sin(sim_time * 2.0 + n) * 1.5 + (1.0 - shown) * 6.0);
		at += vec2(sin(sim_time * 43.0 + n), cos(sim_time * 37.0 + n)) * 0.5;
		vec2 q = b.p - at;
		q = vec2(q.x * 0.8 + q.y * 0.6 * side, q.y * 0.8 - q.x * 0.6 * side);
		if (abs(q.x) < 0.7 * hang && abs(q.y) < 1.8 * hang) {
			drawn = solid(shades[4], 1.0);
		}
	}
	// The arcs: each strikes from one side of it to the other or to the floor, holds and fades.
	float near = 1000.0;
	float bright = 0.0;
	float many = mix(2.0, float(ARCS), detail) * mix(1.0, 0.4, b.small) * mix(0.4, 1.0, smoothstep(0.0, 0.5, b.left));
	for (int i = 0; i < ARCS && float(i) < many; i++) {
		float beat = sim_time * 4.3 + float(i) * 0.37 + b.seed * 7.0;
		float life = fract(beat);
		float turn = floor(beat) * 11.0 + float(i) * 3.0 + b.seed * 53.0;
		float live = (1.0 - smoothstep(0.45, 0.85, life)) * shown * min(many - float(i), 1.0);
		if (live <= 0.02 || hash1(turn + 9.0) > 0.88) {
			continue;
		}
		float side = hash1(turn) > 0.5 ? 1.0 : -1.0;
		float low = hash1(turn + 1.0);
		vec2 from = on_body(b, 0.35 + 0.6 * low, side * 0.9);
		vec2 to = i == 0 ? vec2(b.tail.x + side * (b.radius + 9.0 * b.k), b.ground) : on_body(b, 0.05 + 0.5 * hash1(turn + 2.0), -side * 1.1);
		vec2 bulge = i == 0 ? vec2(side * 5.0, 0.0) * b.k : (i % 2 == 0 ? vec2(side * 9.0, 0.0) * b.k : vec2(0.0));
		from = round_eyes(b, from);
		// (Only near where it can run: its ends' box, its bends and its light past it.)
		vec2 lowest = min(from, to) + min(bulge, vec2(0.0)) - 12.0 * b.k;
		vec2 highest = max(from, to) + max(bulge, vec2(0.0)) + 12.0 * b.k;
		if (any(lessThan(b.p, lowest)) || any(greaterThan(b.p, highest))) {
			continue;
		}
		vec2 last = from;
		for (int j = 1; j <= JOINTS; j++) {
			float u = float(j) / float(JOINTS);
			vec2 next = mix(from, to, u) + bulge * sin(u * 3.1416);
			if (j < JOINTS) {
				next += (vec2(hash1(turn + float(j) * 1.7), hash1(turn + float(j) * 2.9)) - 0.5) * 9.0 * b.k;
			}
			next = round_eyes(b, next);
			float t;
			float off = line_distance(b.p, last, next, t);
			if (off / max(live, 0.35) < near) {
				near = off / max(live, 0.35);
				bright = live;
			}
			last = next;
		}
	}
	near /= mix(0.8, 1.2, b.strength);
	if (near < 0.5 * sqrt(b.k)) {
		drawn = solid(WHITE_HOT, 1.0);
	} else if (near < 1.2 * sqrt(b.k)) {
		drawn = solid(shades[1], 1.0);
	}
	drawn.rgb += shades[1] * bright * 0.5 * off_eyes(b, b.p) * pow(clamp(1.0 - near / (8.0 * b.k), 0.0, 1.0), 2.0) * (1.0 - drawn.a);
	COLOR = eyes_clear(b, drawn);
	COLOR *= tops_shown();
}
