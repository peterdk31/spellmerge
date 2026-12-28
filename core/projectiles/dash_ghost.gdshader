// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// The copies a dash leaves of a staff (gameplay/player/dash_ghosts.gd), each as `shot_sprite.gdshader` draws a sprite
// falling apart: white where it is warm, glowing round its own pixels in the light it turns to. The colour a copy is
// drawn in says how much of it still stands (a: 1 less its dissolve), so they are one draw call; its rgb is its
// wizard's tint, as any sprite's.

#include "res://core/projectiles/shot_palette.gdshaderinc"
#include "res://core/projectiles/shot_sprite.gdshaderinc"

// How bright the light added round it is.
uniform float sprite_glow = 0.7;
// What it turns to as it falls apart.
uniform vec3 light = vec3(1.0);

varying flat vec4 ghost;

void vertex() {
	ghost = COLOR;
}

void fragment() {
	float dissolve = 1.0 - ghost.a;
	vec4 pixel = shot_sprite_pixel(texture(TEXTURE, UV), floor(UV / TEXTURE_PIXEL_SIZE), vec4(ghost.rgb, 1.0), true, vec3(1.0), dissolve, light);
	if (pixel.a < 0.5) {
		pixel = shot_sprite_glow(SHOT_SPRITE_NEAR(TEXTURE, UV, TEXTURE_PIXEL_SIZE), vec4(ghost.rgb, 1.0), dissolve, light, sprite_glow, vec4(0.0), 1.0);
	}
	COLOR = pixel;
}
