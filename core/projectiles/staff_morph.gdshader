// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// A staff reshaping into its form (staff_morph.gdshaderinc), drawn by the staff's forms' node
// (gameplay/player/staff_forms.gd, `StaffForms`) under the form's own node while the staff's sprite
// is hidden: a square round the grip with the staff's art from its sheet (its frame, placed, scaled,
// leaned and tinted as the sprite is), reshaped as far as the form has come, and the weapon's haft
// where the weapon has taken over. Blending is premultiplied. Warmed as a rect (RECT) before the
// first room.

#include "res://core/display/body_shade.gdshaderinc"
#include "res://core/projectiles/shot_palette.gdshaderinc"

// The form's stations and haft (`StaffForms.outline`, `haft`).
uniform vec4 morph_outline[8];
uniform vec4 morph_haft = vec4(0.0);
// The staff's own outline (`StaffMorph.profile`).
uniform vec4 morph_staff[8];
#define MORPH_STATION(i) morph_outline[i]
#define MORPH_STAFF(i) morph_staff[i]
#include "res://core/projectiles/staff_morph.gdshaderinc"

// The staff's sheet and the frame shown (its corner and size in UV), the sprite's rect in its own
// frame (`Sprite2D.get_rect`), its scale, whether it is flipped across, its grip (its position in
// this node's frame) and its lean (cos, sin), and its colour (its modulates, the hidden alpha left
// out).
uniform sampler2D morph_sheet : filter_nearest, repeat_disable;
uniform vec4 morph_frame = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 morph_rect = vec4(-1.0, -1.0, 2.0, 2.0);
uniform vec2 morph_scale = vec2(1.0);
uniform float morph_flip = 0.0;
uniform vec2 morph_grip = vec2(0.0);
uniform vec2 morph_turn = vec2(1.0, 0.0);
uniform vec4 morph_tint = vec4(1.0);
// How far the staff is in its form, the way its drawn tip points (the sprite's frame) and how far
// out it is (world units), and its haft's bands' colour.
uniform float morph = 0.0;
uniform vec2 morph_dir = vec2(1.0, 0.0);
uniform float morph_reach = 16.0;
uniform vec4 morph_band = vec4(1.0);

// The pixel, from the grip in the staff's frame.
varying vec2 local;
// The vertex colour's alpha: what the nodes above it fade it by.
varying flat float fade;

void vertex() {
	BODY_SHADE_VERTEX(0)
	vec2 d = VERTEX - morph_grip;
	local = vec2(morph_turn.x * d.x + morph_turn.y * d.y, -morph_turn.y * d.x + morph_turn.x * d.y);
	fade = COLOR.a;
}

void fragment() {
	int m_row = 0;
	vec4 colour = vec4(0.0);
	bool taken = staff_morph_taken(staff_morph_pixel(local), staff_morph_handed(morph));
	if (taken) {
		colour = staff_morph_lit(staff_morph_haft(local, morph_dir, morph_reach, morph_haft, morph_band.rgb), morph_tint, morph_flash);
	} else {
		vec2 from = staff_morph_source(local, morph_dir, morph_reach, staff_morph_shaped(morph), m_row);
		vec2 in_frame = (from / morph_scale - morph_rect.xy) / morph_rect.zw;
		if (all(greaterThanEqual(in_frame, vec2(0.0))) && all(lessThan(in_frame, vec2(1.0)))) {
			in_frame.x = morph_flip > 0.5 ? 1.0 - in_frame.x : in_frame.x;
			vec4 art = texture(morph_sheet, morph_frame.xy + in_frame * morph_frame.zw);
			colour = staff_morph_lit(vec4(art.rgb * art.a, art.a), morph_tint, morph_flash);
		}
	}
	COLOR = colour * fade;
	// The room's long shades on it, as on the body that holds it.
	COLOR.rgb *= body_shaded_but_light(shade_world, shade_stands, COLOR.rgb);
}
