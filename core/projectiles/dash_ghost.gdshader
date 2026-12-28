// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// The copies a dash leaves of a staff (`StaffLook`'s ghosts), each as `shot_sprite.gdshader` draws a sprite falling
// apart: white where it is warm, glowing round its own pixels in the light it turns to. All of a wizard's wear one
// material and no colour of their own, so they are one draw call (core/README.md, "What joins into one draw call"):
// which copy one is, its picture's region tells, begun so many eighths of a texel further right. That is taken back
// before the picture is read. The desktop's renderer rounds a region: there each copy wears a material of its own
// that says which it is (`which`).

#include "res://core/projectiles/shot_palette.gdshaderinc"
#include "res://core/projectiles/shot_sprite.gdshaderinc"

const float MARK = 8.0;

// How far each copy falls apart while the dash lasts (0 whole, 1 gone), and how much of the trail stands (0 to 1): they
// come together as it starts and fall apart once it is over.
uniform float dissolves[3];
uniform float stands = 1.0;
// The copy that wears it (below 0: its region tells).
uniform float which = -1.0;
// What they turn to, and how bright the light added round them is.
uniform vec4 turns_to = vec4(1.0);
uniform float sprite_glow = 0.7;

varying flat vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	float copy = floor(fract(REGION_RECT.x / TEXTURE_PIXEL_SIZE.x + 0.5 / MARK) * MARK);
	copy = which < 0.0 ? copy : 0.0;
	vec2 uv = UV - vec2(copy / MARK * TEXTURE_PIXEL_SIZE.x, 0.0);
	float dissolve = mix(1.0, dissolves[int(clamp(max(copy, which), 0.0, 2.0))], stands);
	vec4 pixel = shot_sprite_pixel(texture(TEXTURE, uv), floor(uv / TEXTURE_PIXEL_SIZE), tint, true, vec3(1.0), dissolve, turns_to.rgb);
	if (pixel.a < 0.5) {
		pixel = shot_sprite_glow(SHOT_SPRITE_NEAR(TEXTURE, uv, TEXTURE_PIXEL_SIZE), tint, dissolve, turns_to.rgb, sprite_glow, vec4(0.0), 1.0);
	}
	COLOR = pixel;
}
