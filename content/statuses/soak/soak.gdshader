// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;

// Soak: dripping wet. A wet shine lies along its lit edge and slips down it; small drops gather on the body,
// run down its edge, let go and fall to the puddle (the floor's). A stronger soak drips more.

#include "res://gameplay/feel/status_front.gdshaderinc"
#include "res://content/statuses/soak/wet.gdshaderinc"

void vertex() {
	STATUS_ROW
	STATUS_BEHIND
}

const int DROPS = 20;
// A drop's most half width (px): however big the body, it is water.
const float DROP = 1.15;

void fragment() {
	Body b = STATUS_BODY;
	float shown = smoothstep(0.0, 1.0, b.shown) * (1.0 - b.gone) * mix(0.45, 1.0, smoothstep(0.0, 0.5, b.left));
	vec4 drawn = vec4(0.0);
	// The shine: broken bright lines just inside its edges, slipping down.
	vec2 from = b.p - b.tail;
	float u = dot(from, b.up) / b.tall;
	float off = dot(from, b.across);
	if (u > 0.02 && u < 0.98) {
		float side = off * b.across.x < 0.0 ? 0.0 : 1.0;
		float deep = edge_at(b, u, off) - abs(off);
		float slip = noise2(vec2(off * 0.25 + side * 30.0 + b.seed * 50.0, b.p.y * 0.16 - sim_time * 1.6));
		if (deep > 0.4 && deep < mix(2.6, 1.6, side) && slip > mix(0.36, 0.55, side) + 0.4 * b.small + 0.6 * (1.0 - shown)) {
			drawn = solid(deep < 1.3 && side < 0.5 ? WHITE_HOT : WATER_LIGHT, 0.8);
		} else if (deep > 0.0 && deep < 4.0 && slip > 0.52 + 0.5 * (1.0 - shown)) {
			drawn = solid(WATER, 0.4);
		}
	}
	float many = mix(4.0, clamp(9.0 * b.k * b.k, 9.0, float(DROPS)), detail) * mix(0.6, 1.0, b.strength) * mix(1.0, 0.4, b.small);
	for (int i = 0; i < DROPS && float(i) < many; i++) {
		float n = float(i) + b.seed * 43.0;
		float beat = sim_time * mix(0.6, 0.95, hash1(n)) + hash1(n + 1.0);
		float life = fract(beat);
		float turn = floor(beat) * 3.0 + n;
		float side = (i % 2 == 0 ? 1.0 : -1.0) * (i % 3 == 2 ? hash1(turn + 4.0) * 0.8 : 0.96);
		float high = 0.12 + 0.8 * fract(float(i) * 0.618 + 0.3 * hash1(turn));
		if (life < 0.9 && !near_body(b, b.p, high, 9.0, 4.0, b.tall + 30.0)) {
			continue;
		}
		// It swells where it is, runs down the body, lets go and falls.
		float swell = smoothstep(0.0, 0.2, life);
		float run = clamp((life - 0.15) / 0.4, 0.0, 1.0);
		float fall = clamp((life - 0.55) / 0.35, 0.0, 1.0);
		vec2 hangs = on_body(b, max(high - 0.3 * run * run, 0.0), side);
		vec2 at = vec2(hangs.x + b.lean * fall * 7.0, mix(hangs.y, max(b.ground, hangs.y), fall * fall));
		float r = DROP * swell * shown * (0.7 + 0.3 * hash1(turn + 2.0)) * min(many - float(i), 1.0);
		vec2 p = b.p - at;
		if (life < 0.9) {
			// Round below, drawn out to a point above; a thin wet trail over one that runs.
			float up = clamp(-p.y / (r * 2.6 + 0.01), 0.0, 1.0);
			if (r > 0.3 && -p.y < r * 2.6 && r * (1.0 - up) + 0.2 > length(vec2(p.x, max(p.y, 0.0)))) {
				drawn = solid(p.x < 0.0 && p.y < 0.2 ? WHITE_HOT : (fall > 0.0 ? WATER_LIGHT : WATER), 1.0);
			} else if (fall <= 0.0 && abs(p.x) < 0.45 && p.y < 0.0 && -p.y < 7.0 * run * shown) {
				drawn = solid(WATER_LIGHT, 0.7);
			}
		} else {
			// It strikes: two flecks up off the floor.
			float out_to = (life - 0.9) * 40.0;
			vec2 q = vec2(abs(b.p.x - at.x) - out_to, b.p.y - at.y + sin((life - 0.9) * 31.4) * 2.5);
			if (max(abs(q.x), abs(q.y)) < 0.5 && shown > 0.3) {
				drawn = solid(WATER_LIGHT, 1.0);
			}
		}
	}
	COLOR = eyes_clear(b, drawn);
	COLOR *= tops_shown();
}
