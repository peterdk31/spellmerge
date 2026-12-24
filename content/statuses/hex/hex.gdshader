// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;

// Hex: cursed, and seen to be. An ill eye opens over its head and stares down at it (every hit on it
// hurts more), and a ring of crooked runes draws in round it (every hit pulls it). This is the eye and
// the runes before the body; those behind it are the floor's.

#include "res://gameplay/feel/status_front.gdshaderinc"

#include "res://content/statuses/hex/ring.gdshaderinc"

void vertex() {
	STATUS_ROW
	STATUS_BEHIND
}

void fragment() {
	Body b = STATUS_BODY;
	vec4 drawn = rune_ring(b, b.p - mix(b.tail, b.head, 0.3), 1.0);
	// The eye: two arcs that meet in points, its lids open as it comes and as it is struck, shut as it
	// goes; it blinks at every beat once little is left, else at every third.
	float open = smoothstep(0.35, 1.0, b.shown) * (1.0 - smoothstep(0.0, 0.7, b.gone));
	float beat = sim_time * 1.1 + b.seed;
	float blinks = mod(floor(beat), 3.0) < 0.5 ? 1.0 : 1.0 - smoothstep(0.35, 0.65, b.left);
	beat = fract(beat);
	open *= 1.0 - 0.95 * blinks * smoothstep(0.86, 0.9, beat) * (1.0 - smoothstep(0.94, 1.0, beat));
	float here = smoothstep(0.0, 0.35, b.shown) * (1.0 - smoothstep(0.7, 1.0, b.gone));
	float big = b.k * mix(1.0, 0.65, b.small);
	float wide = 7.5 * big * here;
	float top = min(b.tail.y, b.head.y);
	vec2 q = b.p - vec2(b.head.x, top - (10.0 - sin(sim_time * 1.7 + b.seed * 9.0)) * b.k);
	float arc = 1.0 - q.x * q.x / max(wide * wide, 0.01);
	if (arc > 0.0) {
		float lid = arc * mix(0.6, 4.9, open) * big;
		float rim = arc * mix(0.6, 4.9, open) * big + 1.0;
		if (abs(q.y) < lid) {
			// It looks down at whom it is on.
			vec2 looks = b.eyes - (b.p - q);
			looks = normalize(looks + vec2(sin(sim_time * 0.9 + b.seed * 20.0) * 3.0, 0.01));
			vec2 iris = q - looks * vec2(2.6, 2.2) * big;
			float r = length(iris) / big;
			drawn = solid(r < 3.0 ? shades[1] : shades[5], 1.0);
			if (abs(iris.x) < 0.75 * big && abs(iris.y) < 2.6 * big) {
				drawn = solid(OUTLINE, 1.0);
			} else if (r < 3.0 && r > 2.4) {
				drawn = solid(shades[0], 1.0);
			}
		} else if (abs(q.y) < rim) {
			drawn = solid(shades[0], 1.0);
		} else if (abs(q.y) < rim + 0.8) {
			drawn = solid(shades[2], 1.0);
		}
	}
	// Lashes over it, crooked.
	for (int i = 0; i < 3; i++) {
		float x = (float(i) - 1.0) * 4.4 * big;
		vec2 root = vec2(x, -(1.0 - x * x / (56.0 * big * big)) * 4.9 * open * big - 1.0);
		float t;
		if (line_distance(q, root, root + vec2(float(i) - 1.0, -2.4) * 1.3 * big * open, t) < 0.6 && open > 0.3) {
			drawn = solid(shades[2], 1.0);
		}
	}
	COLOR = eyes_clear(b, drawn);
	COLOR *= tops_shown();
}
