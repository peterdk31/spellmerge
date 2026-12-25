// SPDX-License-Identifier: GPL-3.0-or-later
// The runes round a hexed body, `near_half` 1 for those before it and -1 for those behind: a slow,
// crooked ring of them that keeps drawing in on it (a hex pulls what it is on toward each blow).
const int RUNES = 7;
// Seven crooked runes (no numbers: hits show those), 3 x 5 each, a bit a pixel, the top left first.
const int GLYPHS[7] = {24253, 11949, 19794, 30162, 11095, 21690, 6041};

bool in_glyph(int glyph, vec2 q) {
	ivec2 cell = ivec2(floor(q));
	return cell.x >= 0 && cell.x < 3 && cell.y >= 0 && cell.y < 5 && ((glyph >> (14 - cell.y * 3 - cell.x)) & 1) == 1;
}

vec4 rune_ring(Body b, vec2 p, float near_half) {
	float shown = smoothstep(0.0, 1.0, b.shown) * (1.0 - b.gone);
	vec4 drawn = vec4(0.0);
	float beat = fract(sim_time * 0.45 + b.seed);
	float pull = pow(min(beat / 0.75, 1.0), 3.0) * (1.0 - smoothstep(0.75, 1.0, beat));
	float wide = (b.widest + (7.0 - 3.5 * pull + 14.0 * b.gone + 8.0 * (1.0 - shown)) * b.k);
	float size = b.k * (1.0 - b.small);
	if (abs(p.x) > wide + 4.0 * size || abs(p.y) > wide * 0.36 + 4.0 * size) {
		return drawn;
	}
	for (int i = 0; i < RUNES; i++) {
		float turn = float(i) * 6.2832 / float(RUNES) + sim_time * 0.9 + b.seed * 6.0;
		if (sin(turn) * near_half < 0.0 || b.small > 0.95) {
			continue;
		}
		vec2 at = vec2(cos(turn) * wide, sin(turn) * wide * 0.36);
		float crook = (hash1(float(i) + b.seed * 11.0) - 0.5) * 0.5;
		vec2 q = p - at;
		q = vec2(q.x * cos(crook) + q.y * sin(crook), q.y * cos(crook) - q.x * sin(crook)) / (size * max(shown, 0.05)) + vec2(1.5, 2.5);
		if (abs(q.x - 1.5) > 2.6 || abs(q.y - 2.5) > 3.6) {
			continue;
		}
		if (in_glyph(GLYPHS[i], q)) {
			drawn = solid(near_half > 0.0 ? shades[2] : shades[1], 1.0);
		} else if (in_glyph(GLYPHS[i], q + vec2(0.7, 0.0)) || in_glyph(GLYPHS[i], q - vec2(0.7, 0.0)) || in_glyph(GLYPHS[i], q + vec2(0.0, 0.7)) || in_glyph(GLYPHS[i], q - vec2(0.0, 0.7))) {
			drawn = solid(near_half > 0.0 ? shades[0] : shades[0] * 0.6, 1.0);
		}
	}
	return drawn;
}
