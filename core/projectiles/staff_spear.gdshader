// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// A wizard's staff turning into a spear (a javelin's staff animation, its `form` channel with the
// card's `staff_form` "spear"; the owner, 2026-12-16: "The staff becomes a spear ... I really like
// the transformation"). Drawn by the staff's Spear node (gameplay/player/staff_spear.gd), a square
// round the staff's grip above the staff and under its face, moved and leaned as the staff is: a
// leaf-shaped blade stands on the staff's tip, outlined, its upper-left half light and its lower
// half in shade with a dark ridge down its middle, on a collar bound in its infusions' colours (the
// player's with none) with that light round it. As `spear` rises from 0 to 1 the staff under it reshapes into it
// and its pixels take over (staff_morph.gdshaderinc, `staff_morph_weapon`); as it falls they hand back. `spear_size` scales it (1 a
// plain javelin's; as many times as its cards grew the spell). Drawn at the art's detail (2 art
// pixels a world unit, docs/STYLE.md). Blending is premultiplied: its pixels are opaque, its light
// added. Warmed as a rect (RECT) before the first room.

#include "res://core/display/body_shade.gdshaderinc"
#include "res://core/projectiles/shot_palette.gdshaderinc"

// How far the staff is a spear (0 the staff, 1 the spear), how big, the way the drawn staff points
// and its tip's distance from the grip (world units).
uniform float spear = 0.0;
uniform float spear_size = 1.0;
uniform vec2 spear_dir = vec2(1.0, 0.0);
uniform float spear_reach = 16.0;
// Its collar's and light's colour with no infusion (the player's), how bright its light is, and
// every different infusion on its spell (`StaffPoses.staff_infusions`): the first binds the
// collar's front, the second its back (one binds both).
uniform vec4 glow_color = vec4(1.0);
uniform vec4 spear_infusions[2];
uniform int spear_infusion_count = 0;
uniform float spear_glow = 0.0;
uniform float glow_strength = 1.0;

#include "res://core/projectiles/staff_spear.gdshaderinc"
#include "res://core/projectiles/staff_morph.gdshaderinc"

// The pixel, from the grip.
varying vec2 local;
// The vertex colour's alpha: what the nodes above it fade it by (an echo of a staff, Feel's
// stand-ins), since COLOR is written whole below.
varying flat float fade;

void vertex() {
	BODY_SHADE_VERTEX(0)
	local = VERTEX;
	fade = COLOR.a;
}

void fragment() {
	// Premultiplied: faded as a whole.
	COLOR = staff_morph_weapon(staff_spear_colour(local, spear_size, spear_dir, spear_reach, glow_color.rgb, spear_glow, glow_strength, spear_infusions[0], spear_infusions[1], spear_infusion_count), local, spear) * fade;
	// The room's long shades on it, as on the body that holds it.
	COLOR.rgb *= body_shaded_but_light(shade_world, shade_stands, COLOR.rgb);
}
