// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;

// Soak's floor: the puddle under it, its light edge, the rings its drops make, and drips left behind
// it as it goes.

#include "res://gameplay/feel/status_look.gdshaderinc"

void vertex() {
	STATUS_ROW
}

void fragment() {
	Body b = STATUS_FLOOR;
	float shown = smoothstep(0.0, 1.0, b.shown) * (1.0 - b.gone * b.gone) * mix(0.6, 1.0, smoothstep(0.0, 0.5, b.left));
	float big = (b.radius + mix(3.0, 6.0, b.strength) * b.k) * shown;
	float turn = atan(b.p.y, b.p.x);
	float wave = 1.0 + 0.09 * sin(turn * 3.0 + b.seed * 20.0) + 0.06 * sin(turn * 5.0 - b.seed * 33.0);
	float inside = big * wave - length(b.p * vec2(1.0, 1.12));
	vec4 drawn = vec4(0.0);
	// The drips behind it.
	for (int i = 1; i < 4; i++) {
		vec2 at = vec2(b.lean * (big + 4.0 * float(i) * b.k), (hash1(float(i) + b.seed * 9.0) - 0.5) * 9.0 * b.k);
		inside = max(inside, abs(b.lean) * (3.6 - 0.8 * float(i)) * b.k * shown - distance(b.p, at));
	}
	if (inside > 0.0) {
		drawn = solid(shades[0], 0.78);
		if (inside < 0.6) {
			drawn = solid(shades[2], 0.9);
		} else if (inside < 1.6) {
			drawn = solid(shades[1], 0.8);
		} else {
			for (int i = 0; i < 2; i++) {
				float beat = sim_time * 0.7 + float(i) * 0.5 + b.seed;
				float life = fract(beat);
				vec2 at = (vec2(hash1(floor(beat) + float(i)), hash1(floor(beat) + 5.0 + float(i))) - 0.5) * big;
				if (abs(distance(b.p, at) - life * big * 0.7) < 0.35 && life < 0.8) {
					drawn = solid(shades[2], 0.8 * (1.0 - life));
				}
			}
			if (noise2(b.p * vec2(0.18, 0.5) + vec2(sim_time * 0.5, b.seed * 50.0)) > 0.78) {
				drawn = lay(drawn, solid(shades[2], 0.45));
			}
		}
	}
	COLOR = drawn;
}
