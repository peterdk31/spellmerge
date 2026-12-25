// SPDX-License-Identifier: GPL-3.0-or-later
// The whirl round a gusted body's foot, `near_half` 1 for the half of it before the body and -1 for the
// half behind: bands of wind turning round it, wider the higher they are, with leaves and dust in them.
const int TURNS = 4;
const int LEAVES = 6;

vec4 whirl(Body b, vec2 p, float near_half) {
	float shown = smoothstep(0.0, 1.0, b.shown) * (1.0 - b.gone);
	float wild = mix(0.75, 1.15, b.strength) * mix(0.6, 1.0, smoothstep(0.0, 0.5, b.left));
	vec4 drawn = vec4(0.0);
	for (int i = 0; i < TURNS; i++) {
		float h = float(i) / float(TURNS - 1);
		float wide = (b.radius * 0.7 + (3.0 + 9.0 * h) * b.k) * wild * mix(0.4, 1.0, shown) * (1.0 + 0.7 * b.gone);
		float high = (1.0 + 15.0 * h * mix(1.0, 0.35, b.small)) * b.k * wild * shown;
		vec2 at = p + vec2(-sin(sim_time * 5.0 + h * 3.0) * 1.5 * h * b.k - b.lean * h * 6.0 * b.k, high);
		vec2 q = vec2(at.x, at.y / 0.34) / wide;
		if (q.y * near_half < 0.0) {
			continue;
		}
		// Two streaks a band, each running round it, thick at its head and drawn out to nothing.
		float turn = atan(q.y, q.x) - sim_time * (9.0 - 2.5 * h) - float(i) * 1.9 - b.seed * 20.0;
		float tail_of = fract(-turn / 3.1416);
		float thick = (1.7 * (1.0 - tail_of) + 0.2) * b.k * shown;
		float off = abs(length(q) - 1.0) * wide * mix(0.34, 1.0, abs(q.x) / max(length(q), 0.01));
		if (tail_of < 0.78 && off < thick * 0.62) {
			drawn = solid(tail_of < 0.25 ? shades[2] : (tail_of < 0.5 ? shades[1] : shades[0]), tail_of < 0.5 ? 0.95 : 0.7);
		}
	}
	for (int i = 0; i < LEAVES; i++) {
		float here = i > 2 ? smoothstep(0.2, 0.6, detail) * (1.0 - b.small) : 1.0;
		if (here < 0.05) {
			break;
		}
		float n = float(i) + b.seed * 27.0;
		float turn = sim_time * (5.0 + 2.0 * hash1(n)) + n * 2.3;
		float h = (0.25 + 0.75 * fract(hash1(n + 1.0) + sim_time * 0.35)) * mix(1.0, 0.35, b.small);
		vec2 at = vec2(cos(turn) * (b.radius * 0.7 + (5.0 + 10.0 * h) * b.k), sin(turn) * 4.5 * b.k - (1.0 + 18.0 * h) * b.k) * wild;
		if (sin(turn) * near_half < 0.0 || h > 0.97) {
			continue;
		}
		vec2 q = p - at - vec2(b.lean * h * 6.0 * b.k, 0.0);
		float tumble = turn * 1.7 + n;
		q = vec2(q.x * cos(tumble) + q.y * sin(tumble), q.y * cos(tumble) - q.x * sin(tumble)) / (sqrt(b.k) * max(shown * here, 0.05));
		// A leaf: two arcs meeting, its rib light; every third only dust.
		if (i % 3 == 2) {
			if (max(abs(q.x), abs(q.y)) < 0.6) {
				drawn = solid(shades[0], 1.0);
			}
		} else if (abs(q.y) < 1.35 * (1.0 - q.x * q.x / 7.3) && abs(q.x) < 2.7) {
			drawn = solid(abs(q.y) < 0.3 ? shades[3] : (q.y < 0.0 ? shades[5] : shades[4]), 1.0);
		}
	}
	return drawn;
}
