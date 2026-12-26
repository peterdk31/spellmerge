// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_add, unshaded;

// The glow round a flame (light_round.gd, a prototype): UV is the place in the disc, -1 to 1.

void fragment() {
	float f = max(1.0 - length(UV), 0.0);
	COLOR = vec4(COLOR.rgb * (f * f * 0.75 + pow(f, 7.0) * 0.9), 1.0);
}
