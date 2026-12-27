// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// A wizard's staff growing a scythe's blade (a scythe's staff animation, its `form` channel with the
// card's `staff_form` "scythe"; the owner, 2026-12-16: "animate the staff like the slam does - I
// really like the transformation"). Drawn by the staff's Scythe node (gameplay/player/staff_scythe.gd),
// a square round the staff's grip above the staff and under its face, moved and leaned as the staff
// is: a crescent blade stands on the staff's head across it on a short tang, its horns swept back
// toward the grip, outlined, a bright cutting edge along its outer curve, its upper-left half light
// and its lower half in its base, shaded along its hollow, on a collar bound in its infusions' colours
// (the player's with none) with that light round it. As `scythe` rises from 0 to 1 the staff under it reshapes into it
// and its pixels take over (staff_morph.gdshaderinc, `staff_morph_weapon`); as it falls they hand back. `scythe_size` scales it
// (1 a plain scythe's; as many times as its cards grew the spell). Drawn at the art's detail (2 art
// pixels a world unit, docs/STYLE.md). Blending is premultiplied: its pixels are opaque, its light
// added. Warmed as a rect (RECT) before the first room.

#include "res://core/display/body_shade.gdshaderinc"
#include "res://core/projectiles/shot_palette.gdshaderinc"

// How far the staff is a scythe (0 the staff, 1 the blade grown), how big, the way the drawn staff
// points and its tip's distance from the grip (world units).
uniform float scythe = 0.0;
uniform float scythe_size = 1.0;
uniform vec2 scythe_dir = vec2(1.0, 0.0);
uniform float scythe_reach = 16.0;
// Its collar's and light's colour with no infusion (the player's), how bright its light is, and
// every different infusion on its spell (`StaffPoses.staff_infusions`): the first binds the
// collar's front, the second its back (one binds both).
uniform vec4 glow_color = vec4(1.0);
uniform vec4 scythe_infusions[2];
uniform int scythe_infusion_count = 0;
uniform float scythe_glow = 0.0;
uniform float glow_strength = 1.0;

#include "res://core/projectiles/staff_scythe.gdshaderinc"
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
	COLOR = staff_morph_weapon(staff_scythe_colour(local, scythe_size, scythe_dir, scythe_reach, glow_color.rgb, scythe_glow, glow_strength, scythe_infusions[0], scythe_infusions[1], scythe_infusion_count), local, scythe) * fade;
	// The room's long shades on it, as on the body that holds it.
	COLOR.rgb *= body_shaded_but_light(shade_world, shade_stands, COLOR.rgb);
}
