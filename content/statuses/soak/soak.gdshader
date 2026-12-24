// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;

// Soak: dripping wet. Drops gather at its edges, swell, run down and let go; a wet shine down its lit
// side. A stronger soak drips more.

#include "res://gameplay/feel/status_look.gdshaderinc"

void vertex() {
	STATUS_ROW
}

const int DROPS = 7;

void fragment() {
	Body b = STATUS_BODY;
	vec2 way = b.head - b.tail;
	float shown = smoothstep(0.0, 1.0, b.shown) * (1.0 - b.gone) * mix(0.45, 1.0, smoothstep(0.0, 0.5, b.left));
	vec4 drawn = vec4(0.0);
	// Runs of water slipping down it, a light head and a thin tail each.
	for (int i = 0; i < 4 && detail > 0.2; i++) {
		float n = float(i) * 3.0 + b.seed * 61.0;
		float beat = sim_time * 0.6 + hash1(n);
		float turn = floor(beat) + n;
		float down = fract(beat);
		vec2 q = b.p - (b.head - way * (0.12 + 0.85 * down) + vec2((hash1(turn) - 0.5) * b.radius * 1.1, 0.0));
		q.x += sin(b.p.y * 0.5 + n) * 0.8;
		float long_tail = 6.0 * b.k;
		if (q.y < 0.7 && q.y > -long_tail && abs(q.x) < 0.45 * b.k + 0.15) {
			drawn = solid(q.y > -1.0 ? WHITE_HOT : shades[2], shown * (q.y > -1.0 ? 1.0 : 0.75) * smoothstep(0.0, 0.1, down) * (1.0 - smoothstep(0.85, 1.0, down)));
		}
	}
	for (int i = 0; i < DROPS; i++) {
		if (float(i) > mix(4.0, float(DROPS), detail)) {
			break;
		}
		float n = float(i) + b.seed * 43.0;
		float beat = sim_time * mix(0.55, 0.85, hash1(n)) + hash1(n + 1.0);
		float life = fract(beat);
		float turn = floor(beat) * 3.0 + n;
		float edge = i % 3 == 2 ? 0.0 : (i % 2 == 0 ? 1.0 : -1.0);
		vec2 from = edge == 0.0 ? b.tail : b.tail + way * (0.2 + 0.75 * hash1(turn)) + vec2(edge * b.radius * 0.95, 0.0);
		// It swells where it hangs, then falls to the floor.
		float swell = smoothstep(0.0, 0.5, life);
		float fall = clamp((life - 0.5) * 2.4, 0.0, 1.0);
		float ground = max(b.tail.y, b.head.y) + 2.0;
		vec2 at = vec2(from.x + b.lean * fall * 7.0, mix(from.y, max(ground, from.y + 3.0), fall * fall));
		float r = 2.5 * b.k * swell * shown * (0.75 + 0.5 * hash1(turn + 2.0));
		vec2 p = b.p - at;
		// A drop: round below, drawn out to a point above.
		float up = clamp(-p.y / (r * 2.6 + 0.01), 0.0, 1.0);
		float inside = r * (1.0 - up) - length(vec2(p.x, max(p.y, 0.0)));
		if (life < 0.92 && r > 0.4 && inside > 0.0 && -p.y < r * 2.6) {
			drawn = solid(inside < 0.55 ? shades[0] : shades[1], 1.0);
			if (distance(p, vec2(-r * 0.35, -r * 0.2)) < max(r * 0.38, 0.5)) {
				drawn = solid(WHITE_HOT, 1.0);
			}
		} else if (life >= 0.92) {
			// It strikes: two flecks up off the floor.
			float out_to = (life - 0.92) * 45.0;
			vec2 q = vec2(abs(b.p.x - at.x) - out_to, b.p.y - ground + 1.5 + sin((life - 0.92) * 39.0) * 2.5);
			if (max(abs(q.x), abs(q.y)) < 0.6 && shown > 0.3) {
				drawn = solid(shades[2], 1.0);
			}
		}
	}
	COLOR = drawn;
}
