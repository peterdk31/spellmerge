// SPDX-License-Identifier: GPL-3.0-or-later
// How a candle's flame is drawn that a shot is (a clod with fire in it: `StaffBase.throws_clods`,
// `ProjectileManager.is_flame`): so many art pixels wider than a bead, so many times its width long, and how wide the
// dark round it is, by which it is seen on a floor as bright as itself.

const float FLAME_WIDER = 7.0;
const float FLAME_LONG = 2.2;
const float FLAME_RIM = 2.4;

// The flame of a candle that flies the way `fly`, `body` art pixels round, at the moment `t`: a drop whose tip streams
// out behind and licks from side to side, white-hot in its middle, a dark edge outside.
vec4 flame_colour(vec2 q, float body, vec2 fly, float t, vec4 white, vec4 bright, vec4 orange, vec4 rim) {
	float back = -dot(q, fly);
	float run = clamp(back / (body * FLAME_LONG), 0.0, 1.0);
	float side = dot(q, vec2(-fly.y, fly.x)) + sin(t * 17.0 - back * 0.32) * body * 0.42 * run;
	// How far out of the drop's middle line it is, 1 on its edge.
	float wide = body * (1.0 - run * run * (0.55 + 0.45 * run));
	float out_by = back <= 0.0 ? length(q) / body : (back > body * FLAME_LONG ? 9.0 : abs(side) / max(wide, 0.01));
	float edge = back <= 0.0 ? length(q) - body : (back > body * FLAME_LONG ? 9.0 : abs(side) - wide);
	if (edge > 0.0) {
		return edge <= FLAME_RIM ? rim : vec4(0.0);
	}
	float heart = out_by + run * 0.9;
	return heart < 0.62 ? white : (heart < 0.92 ? bright : orange);
}
