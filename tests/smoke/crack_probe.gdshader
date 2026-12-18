// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
// The crack tree (core/projectiles/crack_tree.gdshaderinc) alone, an art pixel a pixel of its rect,
// for tests/smoke/renderer_shaders.gd (`_check_cracks`): its dark line red, its lit lip green, nothing
// else drawn. Its middle is the rect's. Seeded and lit as the crack mark is (`by_place` off: the seed
// handed in, crack_tree.gd's, the light turned by the stamp's `turn` as mark.gdshader turns it) or as
// the quake flash is (on: the seed of its `place`, worked out here, the light by its aim's angle, as
// shot_flash.gdshader has them), so the two are seen to draw one crack.

#include "res://core/projectiles/shot_palette.gdshaderinc"
#include "res://core/projectiles/crack_tree.gdshaderinc"

uniform float reach = 16.0;
uniform float base = 7.0;
uniform float rough = 0.6;
uniform float crack_seed = 0.37;
uniform vec2 size = vec2(64.0);
uniform bool by_place = false;
uniform vec2 place = vec2(0.0);
uniform float turn = 0.0;

void fragment() {
	vec2 q = floor(UV * size) + 0.5 - floor(size * 0.5);
	vec2 k_turn = vec2(cos(turn), sin(turn));
	vec2 lit = by_place ? vec2(-cos(turn) - sin(turn), sin(turn) - cos(turn)) : vec2(-k_turn.x - k_turn.y, k_turn.y - k_turn.x);
	CrackHit hit = crack_tree(q, reach, base, rough, by_place ? crack_seed_at(place) : crack_seed, lit);
	COLOR = hit.part == 1 ? vec4(1.0, 0.0, 0.0, 1.0) : (hit.part == 2 ? vec4(0.0, 1.0, 0.0, 1.0) : vec4(0.0));
}
