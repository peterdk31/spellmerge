// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;

// Chill: ledges of frost round the shaft, a fringe of icicles hanging from each, one over another from
// the foot to the crown: more of them the stronger the chill is, so a freeze is seen coming. A bigger body
// has more. And its cold breath.

#include "res://gameplay/feel/status_front.gdshaderinc"

void vertex() {
	STATUS_ROW
	STATUS_BEHIND
}

const int LEDGES = 9;

void fragment() {
	Body b = STATUS_BODY;
	float shown = smoothstep(0.0, 1.0, b.shown) * (1.0 - b.gone);
	float reach = mix(0.1, 1.05, b.strength) * shown * mix(0.55, 1.0, smoothstep(0.0, 0.6, b.left));
	vec4 drawn = vec4(0.0);
	reach *= mix(1.0, 0.45, b.small);
	int most = int(clamp(5.0 * b.k, 5.0, float(LEDGES)));
	// (Across a body that leans, a ledge lies level.)
	float slant = 1.0 / max(abs(b.up.y), 0.45);
	for (int i = 0; i < most; i++) {
		float n = float(i) + b.seed * 31.0;
		// The foot's first, the crown's next, then those between; none over its eyes.
		float along = i == 0 ? 0.08 : (i == 1 ? 0.97 : 0.1 + 0.85 * fract(float(i) * 0.618 + 0.05));
		float due = 0.1 + 0.85 * float(i) / float(most);
		if (reach < due - 0.07) {
			continue;
		}
		vec2 middle = b.tail + b.up * b.tall * along;
		if (i > 1 && off_eyes(b, middle + vec2(0.0, 2.5 * b.k)) < 0.6) {
			along *= 0.55;
			middle = b.tail + b.up * b.tall * along;
		}
		if (!near_body(b, b.p, along, 4.0 * b.k, 5.0 * b.k, 11.0 * b.k)) {
			continue;
		}
		float grown = clamp((reach - due) * 6.0 + 0.4, 0.0, 1.0) * (i == 1 ? 1.0 : smoothstep(0.1, 0.6, off_eyes(b, middle + vec2(0.0, 2.5 * b.k))));
		if (grown <= 0.0) {
			continue;
		}
		// Each a little off the last, to one side.
		float right = edge_at(b, along, 1.0);
		float left = edge_at(b, along, -1.0);
		float span = (right + left) * 0.5;
		vec2 p = b.p - (middle + b.across * (right - left) * 0.5 + vec2((hash1(n) - 0.5) * span * 0.3, 0.0));
		float wide = (span * slant * (0.8 + 0.25 * hash1(n + 1.0)) + 1.5) * grown;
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
		float tall = (1.5 + 8.0 * pow(hash2(vec2(which, n)), 1.5)) * b.k * grown * (1.0 - 0.5 * edge) * (i == 1 ? 0.5 : 1.0);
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
	if (detail > 0.2 && b.small < 0.95) {
		float beat = sim_time * 0.7 + b.seed * 9.0;
		float life = fract(beat);
		vec2 from = b.eyes + vec2(max(b.eye_half.x, b.radius) + 2.0 + 9.0 * b.k * sqrt(life), -5.0 * life * b.k);
		float thin = shown * smoothstep(0.0, 0.12, life) * (1.0 - smoothstep(0.45, 0.85, life)) * smoothstep(0.2, 0.6, detail) * (1.0 - b.small);
		for (int i = 0; i < 3; i++) {
			vec2 puff = from + vec2(float(i) * 2.6, sin(float(i) * 2.1 + beat) * 1.6) * b.k;
			float r = (1.3 + 2.6 * life + 0.6 * float(i)) * b.k;
			if (distance(b.p, puff) < r) {
				drawn = lay(drawn, solid(shades[2], 0.34 * thin));
			}
		}
	}
	COLOR = eyes_clear(b, drawn);
	COLOR *= tops_shown();
}
