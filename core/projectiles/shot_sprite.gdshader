// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// A sprite in the shots' style (core/README.md, "The shot shaders"): Feel's afterimages and
// deaths, a wizard's dash ghosts (gameplay/player/staff_look.gd), Entities' totems. A neutral
// bone sprite whose Spark-coloured (warm) pixels take `core_override`'s colour, that can fall
// apart pixel by pixel and glow round its own pixels. Blending is premultiplied: the sprite's
// pixels are opaque, the glow round them is light added to what is below.

#include "res://core/projectiles/shot_palette.gdshaderinc"
#include "res://core/projectiles/shot_sprite.gdshaderinc"
#include "res://core/display/time_drain.gdshaderinc"
#include "res://core/display/body_shade.gdshaderinc"

// The colour the warm pixels take (alpha above 0 turns it on; alpha 0 keeps the sprite's own colours:
// a staff's body glowing with its animation, gameplay/player/staff_look.gd).
uniform vec4 core_override = vec4(0.0);
// Multiplies the vertex colour: the tint and the fade of a lone Sprite2D.
uniform vec4 body_tint = vec4(1.0);
// How bright the glow is (1.0 the look; 0.0 none).
uniform float glow_strength = 1.0;
// The dissolve (Feel's death, a wizard's dash afterimages): 0 whole, 1 gone. Its pixels turn
// `dissolve_color` (white-hot unless set) and fall out one by one.
uniform float dissolve = 0.0;
uniform vec4 dissolve_color = vec4(0.957, 0.945, 0.918, 1.0);
// The glow: light added round the sprite's own pixels (a combo mark, an afterimage), as bright
// as this; the sprite needs a few empty pixels round it to hold it. Its hue is `glow_color` when
// that has alpha above 0 (a staff's charge in its player's colour), else the tint's or the dissolve's.
uniform float sprite_glow = 0.0;
uniform vec4 glow_color = vec4(0.0);
// 1 on a body whose time may stand still (gameplay/feel/stopped_time_look.gd): it is drained with the rest.
uniform float stands = 0.0;
// 1 on a body's own sprite: the room's long shades lie on it (body_shade.gdshaderinc).
uniform float in_room = 0.0;

varying flat vec4 body;
varying flat vec3 core;

void vertex() {
	if (in_room > 0.5) {
		BODY_SHADE_VERTEX(0)
	}
	body = COLOR * body_tint;
	core = core_override.a > 0.0 ? core_override.rgb : vec3(1.0);
}

void fragment() {
	vec4 pixel = shot_sprite_pixel(texture(TEXTURE, UV), floor(UV / TEXTURE_PIXEL_SIZE), body, core_override.a > 0.0, core, dissolve, dissolve_color.rgb);
	if (pixel.a < 0.5 && sprite_glow > 0.0) {
		COLOR = shot_sprite_glow(SHOT_SPRITE_NEAR(TEXTURE, UV, TEXTURE_PIXEL_SIZE), body, dissolve, dissolve_color.rgb, sprite_glow, glow_color, glow_strength);
	} else {
		COLOR = pixel;
		if (in_room > 0.5) {
			COLOR.rgb *= body_shaded_at(shade_world, shade_stands);
		}
	}
	if (stands > 0.5) {
		COLOR.rgb = drained(COLOR.rgb);
	}
}
