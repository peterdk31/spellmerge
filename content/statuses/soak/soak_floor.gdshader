// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;

// Soak's floor: the puddle under it, the floor's own water (liquid.gdshaderinc): a bright line along its bank, slow
// swells, the rings its drops make, and drips left behind it as it goes.

#include "res://gameplay/feel/status_look.gdshaderinc"
#include "res://content/statuses/soak/wet.gdshaderinc"
#include "res://gameplay/feel/liquid.gdshaderinc"

void vertex() {
	STATUS_ROW
}

// How far inside the puddle, `big` across from its middle, or a drip of it `p` is.
float in_puddle(Body b, vec2 p, float big, float shown) {
	float turn = atan(p.y, p.x);
	float wave = 1.0 + 0.09 * sin(turn * 3.0 + b.seed * 20.0) + 0.06 * sin(turn * 5.0 - b.seed * 33.0);
	float inside = big * wave - length(p * vec2(1.0, 1.6));
	for (int i = 1; i < 4; i++) {
		vec2 at = vec2(b.lean * (big + 4.0 * float(i) * b.k), (hash1(float(i) + b.seed * 9.0) - 0.5) * 7.0 * b.k);
		inside = max(inside, abs(b.lean) * (3.6 - 0.8 * float(i)) * b.k * shown - length((p - at) * vec2(1.0, 1.4)));
	}
	return inside;
}

void fragment() {
	Body b = STATUS_FLOOR;
	float shown = smoothstep(0.0, 1.0, b.shown) * (1.0 - b.gone * b.gone) * mix(0.6, 1.0, smoothstep(0.0, 0.5, b.left));
	float big = (b.radius + mix(5.0, 9.0, b.strength) * b.k) * shown;
	float inside = in_puddle(b, b.p, big, shown);
	vec4 drawn = vec4(0.0);
	if (inside > 0.0) {
		Liquid w;
		w.rim = vec4(mix(shades[2], WHITE_HOT, 0.3), 0.95);
		w.thin = vec4(mix(shades[1], shades[2], 0.6), 0.68);
		w.shallow = vec4(mix(shades[1], shades[2], 0.18), 0.76);
		w.deep = vec4(mix(shades[1], shades[0], 0.3), 0.84);
		w.light = vec4(mix(shades[2], WHITE_HOT, 0.35), 0.85);
		w.shelf = 2.0;
		w.reach = 12.0;
		w.line = 1.2;
		w.thread = 0.0;
		w.facing = clamp(dot(b.p, vec2(-0.6, -1.2)) / max(big, 1.0), -1.0, 1.0);
		w.swell = 0.8;
		w.mesh = 0.09;
		w.calm = 1.0;
		w.bubbles = 0.0;
		vec4 lying = still_liquid(b.p + b.seed * 40.0, inside, w, sim_time);
		drawn = solid(lying.rgb, lying.a);
		for (int i = 0; i < 2; i++) {
			float beat = sim_time * 0.7 + float(i) * 0.5 + b.seed;
			float life = fract(beat);
			vec2 at = (vec2(hash1(floor(beat) + float(i)), hash1(floor(beat) + 5.0 + float(i))) - 0.5) * vec2(big, big * 0.6);
			if (abs(length((b.p - at) * vec2(1.0, 1.6)) - life * big * 0.7) < 0.45 && life < 0.8) {
				drawn = lay(drawn, solid(WHITE_HOT, 0.7 * (1.0 - life / 0.8)));
			}
		}
	}
	COLOR = drawn;
}
