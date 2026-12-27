// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// A wizard's staff turning into a katana (a swing's staff animation, its `form` channel with the
// card's `staff_form` "katana"; the owner, 2026-12-18: "Swing needs a morph. It shoud be a katana").
// Drawn by the staff's Katana node (gameplay/player/staff_katana.gd), a square round the staff's grip
// above the staff and under its face, moved and leaned as the staff is: a wrapped grip in its
// infusions' colours (the player's with none) with an iron cap, a small round iron guard, a brass
// collar and a long, gently curved single-edged blade past the tip, outlined, a bright line along its
// edge and shade under its spine, its point cut from the edge up to the spine, with its light round
// the blade. As `katana` rises from 0 to 1 the staff under it reshapes into it and its pixels take
// over (staff_morph.gdshaderinc, `staff_morph_weapon`); as it falls they hand back. `katana_size`
// scales its guard and blade (1 a plain swing's; as many times as its cards grew the spell). Drawn
// at the art's detail (2 art pixels a world unit, docs/STYLE.md). Blending is premultiplied: its
// pixels are opaque, its light added. Warmed as a rect (RECT) before the first room.

#include "res://core/display/body_shade.gdshaderinc"
#include "res://core/projectiles/shot_palette.gdshaderinc"

// How far the staff is a katana (0 the staff, 1 the katana), how big, the way the drawn staff
// points and its tip's distance from the grip (world units).
uniform float katana = 0.0;
uniform float katana_size = 1.0;
uniform vec2 katana_dir = vec2(1.0, 0.0);
uniform float katana_reach = 16.0;
// Its wrap's and light's colour with no infusion (the player's), how bright its light is, and every
// different infusion on its spell (`StaffPoses.staff_infusions`): the first wraps the grip's front
// half, the second its back (one wraps both).
uniform vec4 glow_color = vec4(1.0);
uniform vec4 katana_infusions[2];
uniform int katana_infusion_count = 0;
uniform float katana_glow = 0.0;
uniform float glow_strength = 1.0;

#include "res://core/projectiles/staff_katana.gdshaderinc"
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
	COLOR = staff_morph_weapon(staff_katana_colour(local, katana_size, katana_dir, katana_reach, glow_color.rgb, katana_glow, glow_strength, katana_infusions[0], katana_infusions[1], katana_infusion_count), local, katana) * fade;
	// The room's long shades on it, as on the body that holds it.
	COLOR.rgb *= body_shaded_but_light(shade_world, shade_stands, COLOR.rgb);
}
