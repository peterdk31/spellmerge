// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// A wizard's staff splitting into three talons (the claws' staff animation, its `form` channel with
// the card's `staff_form` "claws"; the owner, 2026-12-17: "The staff splits into three talons").
// Drawn by the staff's Claws node (gameplay/player/staff_claws.gd), a square round the staff's grip
// above the staff and under its face, moved and leaned as the staff is: three curved bone talons
// splay open from the staff's tip, outlined, the middle one lighter, their points in its
// colour (its first infusion's, the player's with none), with that light round them. As `claws`
// rises from 0 to 1 the staff under it reshapes into it and its pixels take over
// (staff_morph.gdshaderinc, `staff_morph_weapon`); as it falls they hand back.
// `claws_size` scales them. Drawn at the art's detail (2 art pixels a world unit, docs/STYLE.md).
// Blending is premultiplied: its pixels are opaque, its light added. Warmed as a rect (RECT) before
// the first room.

#include "res://core/display/body_shade.gdshaderinc"
#include "res://core/projectiles/shot_palette.gdshaderinc"

// How far the staff is claws (0 the staff, 1 the talons), how big, the way the drawn staff points
// and its tip's distance from the grip (world units).
uniform float claws = 0.0;
uniform float claws_size = 1.0;
uniform vec2 claws_dir = vec2(1.0, 0.0);
uniform float claws_reach = 16.0;
// Its light's colour with no infusion (the player's), how bright, and its spell's infusions (the
// first colours the points).
uniform vec4 glow_color = vec4(1.0);
uniform vec4 claws_infusions[2];
uniform int claws_infusion_count = 0;
uniform float claws_glow = 0.0;
uniform float glow_strength = 1.0;

#include "res://core/projectiles/staff_claws.gdshaderinc"
#include "res://core/projectiles/staff_morph.gdshaderinc"

// The pixel, from the grip.
varying vec2 local;
// The vertex colour's alpha: what the nodes above it fade it by (an echo of a staff), since COLOR
// is written whole below.
varying flat float fade;

void vertex() {
	BODY_SHADE_VERTEX(0)
	local = VERTEX;
	fade = COLOR.a;
}

void fragment() {
	// Premultiplied: faded as a whole.
	COLOR = staff_morph_weapon(staff_claws_colour(local, claws_size, claws_dir, claws_reach, glow_color.rgb, claws_glow, glow_strength, claws_infusions[0], claws_infusions[1], claws_infusion_count), local, claws) * fade;
	// The room's long shades on it, as on the body that holds it.
	COLOR.rgb *= body_shaded_but_light(shade_world, shade_stands, COLOR.rgb);
}
