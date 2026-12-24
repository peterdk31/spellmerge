// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;

// Chill: ledges of frost round the shaft, a fringe of icicles hanging from each, one over another from
// the foot up: more of them the stronger the chill is, so a freeze is seen coming. And its cold breath.

#include "res://gameplay/feel/status_look.gdshaderinc"

void vertex() {
	STATUS_ROW
}

const int LEDGES = 5;

void fragment() {
	Body b = STATUS_BODY;
	vec2 way = b.head - b.tail;
	float shown = smoothstep(0.0, 1.0, b.shown) * (1.0 - b.gone);
	float reach = mix(0.1, 1.05, b.strength) * shown * mix(0.55, 1.0, smoothstep(0.0, 0.6, b.left));
	vec4 drawn = vec4(0.0);
	for (int i = 0; i < LEDGES; i++) {
		float n = float(i) + b.seed * 31.0;
		// (The face is kept clear: the ledges stand under it, the last one on its crown.)
		float along = i == LEDGES - 1 ? 0.97 : 0.1 + max(b.face - 0.3, 0.12) * float(i) / 3.0;
		float due = 0.12 + 0.2 * float(i);
		float grown = clamp((reach - due) * 6.0 + 0.4, 0.0, 1.0);
		if (grown <= 0.0) {
			continue;
		}
		// Each a little off the last, to one side.
		vec2 p = b.p - (b.tail + way * along + vec2((hash1(n) - 0.5) * b.radius * 0.7, 0.0));
		float wide = (b.radius * (i == LEDGES - 1 ? 0.75 : 1.0) * (0.85 + 0.3 * hash1(n + 1.0)) + 1.0) * grown;
		float edge = abs(p.x) / wide;
		if (edge >= 1.0) {
			continue;
		}
		// The ledge: a drift of snow, higher in its middle, its edge uneven.
		float high = (1.0 + 1.9 * (1.0 - edge * edge) + noise2(vec2(p.x * 0.7, n * 7.0))) * b.k * grown;
		// Its icicles, side by side, long and short.
		float step_wide = 2.9 * b.k;
		float which = floor(p.x / step_wide);
		float x = p.x - (which + 0.5) * step_wide;
		float tall = (1.5 + 8.0 * pow(hash2(vec2(which, n)), 1.5)) * b.k * grown * (1.0 - 0.5 * edge) * (i == LEDGES - 1 ? 0.5 : 1.0);
		float half_wide = 1.45 * b.k * (1.0 - p.y / tall);
		if (p.y <= 0.0 && -p.y < high) {
			drawn = solid(-p.y > high - 0.9 ? WHITE_HOT : shades[2], 1.0);
		} else if (p.y > 0.0 && p.y < tall && abs(x) < half_wide) {
			drawn = solid(x < -0.1 * b.k ? shades[2] : shades[1], 1.0);
		} else if (p.y > 0.0 && p.y < tall + 1.0 && abs(x) < half_wide + 0.6) {
			drawn = lay(drawn, solid(shades[0], 0.85));
		}
	}
	// Its breath: a puff every so often, out ahead of its face and up, wider and thinner as it goes.
	if (detail > 0.2) {
		float beat = sim_time * 0.7 + b.seed * 9.0;
		float life = fract(beat);
		vec2 from = mix(b.tail, b.head, 0.72) + vec2(b.radius * 0.9 + 9.0 * b.k * sqrt(life), -5.0 * life * b.k);
		float thin = shown * smoothstep(0.0, 0.12, life) * (1.0 - smoothstep(0.45, 0.85, life));
		for (int i = 0; i < 3; i++) {
			vec2 puff = from + vec2(float(i) * 2.6, sin(float(i) * 2.1 + beat) * 1.6) * b.k;
			float r = (1.3 + 2.6 * life + 0.6 * float(i)) * b.k;
			if (distance(b.p, puff) < r) {
				drawn = lay(drawn, solid(shades[2], 0.34 * thin));
			}
		}
	}
	COLOR = drawn;
}
