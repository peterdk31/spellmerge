// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
// The crack tree (core/projectiles/crack_tree.gdshaderinc) alone, an art pixel a pixel of its rect,
// for tests/smoke/renderer_shaders.gd (`_check_cracks`): its dark line red, its lit lip green, nothing
// else drawn. Its middle is the rect's.

#include "res://core/projectiles/shot_palette.gdshaderinc"
#include "res://core/projectiles/crack_tree.gdshaderinc"

uniform float reach = 16.0;
uniform float base = 5.0;
uniform float rough = 0.5;
uniform float crack_seed = 0.37;
uniform vec2 size = vec2(64.0);

void fragment() {
	vec2 q = floor(UV * size) + 0.5 - floor(size * 0.5);
	CrackHit hit = crack_tree(q, reach, base, rough, crack_seed, vec2(-1.0, -1.0));
	COLOR = hit.part == 1 ? vec4(1.0, 0.0, 0.0, 1.0) : (hit.part == 2 ? vec4(0.0, 1.0, 0.0, 1.0) : vec4(0.0));
}
