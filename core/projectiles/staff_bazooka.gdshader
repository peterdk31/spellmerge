// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// A wizard's staff turning into a bazooka (a rocket's staff animation, its `form` channel with the
// card's `staff_form` "bazooka"; the owner, 2026-12-17: "Can rocket also transform the staff into a
// bazooka when fired?"). Drawn by the staff's Bazooka node (gameplay/player/staff_bazooka.gd), a
// square round the staff's grip above the staff and under its face, moved and leaned as the staff
// is: a fat iron tube swells round the staff from its tip back, outlined and lit from the top-left
// (its upper side light, its lower in shade), with a brass-ringed muzzle past the tip whose dark bore
// faces along the aim, a flared brass vent at its back and a band in its infusions' colours (the
// player's with none) with that light round the muzzle. As `bazooka` rises from 0 to 1 the staff under it reshapes into it
// and its pixels take over (staff_morph.gdshaderinc, `staff_morph_weapon`); as it falls they hand back.
// `bazooka_size` scales it (1 a plain rocket's; as many times as its cards grew the spell). Drawn at
// the art's detail (2 art pixels a world unit, docs/STYLE.md). Blending is premultiplied: its pixels
// are opaque, its light added. Warmed as a rect (RECT) before the first room.

#include "res://core/display/body_shade.gdshaderinc"
#include "res://core/projectiles/shot_palette.gdshaderinc"

// How far the staff is a bazooka (0 the staff, 1 the bazooka), how big, the way the drawn staff
// points and its tip's distance from the grip (world units).
uniform float bazooka = 0.0;
uniform float bazooka_size = 1.0;
uniform vec2 bazooka_dir = vec2(1.0, 0.0);
uniform float bazooka_reach = 16.0;
// Its band's and light's colour with no infusion (the player's), how bright its light is, and every
// different infusion on its spell (`StaffPoses.staff_infusions`): the first binds the band's front
// half, the second its back (one binds both).
uniform vec4 glow_color = vec4(1.0);
uniform vec4 bazooka_infusions[2];
uniform int bazooka_infusion_count = 0;
uniform float bazooka_glow = 0.0;
uniform float glow_strength = 1.0;

#include "res://core/projectiles/staff_bazooka.gdshaderinc"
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
	COLOR = staff_morph_weapon(staff_bazooka_colour(local, bazooka_size, bazooka_dir, bazooka_reach, glow_color.rgb, bazooka_glow, glow_strength, bazooka_infusions[0], bazooka_infusions[1], bazooka_infusion_count), local, bazooka) * fade;
	// The room's long shades on it, as on the body that holds it.
	COLOR.rgb *= body_shaded_but_light(shade_world, shade_stands, COLOR.rgb);
}
