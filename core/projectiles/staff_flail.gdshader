// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// A wizard's staff turning into a flail (a flail's staff animation, its `form` channel with the
// card's `staff_form` "flail"; the owner, 2026-12-16: "The staff's head breaks off on a chain and
// whirls round you for a moment, hitting whatever it passes, then snaps back"). Drawn by the staff's
// Flail node (gameplay/player/staff_flail.gd), a square round the staff's grip above the staff and
// under its face, moved and leaned as the staff is: the staff's head swells into a spiked iron ball
// on a collar bound in its infusions' colours (the player's with none), with that light round it.
// While its carrier whirls it the ball is out at `flail_head`, hung from the staff's tip by a chain
// of links, flat and edge-on by turns; hauled in, it sits on the tip again. As `flail` rises from 0 to 1 the staff under it reshapes into it
// and its pixels take over (staff_morph.gdshaderinc, `staff_morph_weapon`); as it falls they hand back.
// `flail_size` scales it (1 a plain flail's; as many times as its cards grew the spell). Drawn at
// the art's detail (2 art pixels a world unit, docs/STYLE.md). Blending is premultiplied: its
// pixels are opaque, its light added. Warmed as a rect (RECT) before the first room.

#include "res://core/display/body_shade.gdshaderinc"
#include "res://core/projectiles/shot_palette.gdshaderinc"

// How far the staff is a flail (0 the staff, 1 the flail), how big, the way the drawn staff points
// and its tip's distance from the grip, and where the ball's middle is from the grip (world units;
// StaffFlail.head_at: on the tip, or out on its chain).
uniform float flail = 0.0;
uniform float flail_size = 1.0;
uniform vec2 flail_dir = vec2(1.0, 0.0);
uniform float flail_reach = 16.0;
uniform vec2 flail_head = vec2(20.0, 0.0);
// Its collar's and light's colour with no infusion (the player's), how bright its light is, and
// every different infusion on its spell (`StaffPoses.staff_infusions`): the first binds the collar
// and the ball's band, the second the collar's back (one binds both).
uniform vec4 glow_color = vec4(1.0);
uniform vec4 flail_infusions[2];
uniform int flail_infusion_count = 0;
uniform float flail_glow = 0.0;
uniform float glow_strength = 1.0;

#include "res://core/projectiles/staff_flail.gdshaderinc"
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
	COLOR = staff_morph_weapon(staff_flail_colour(local, flail_size, flail_dir, flail_reach, flail_head, glow_color.rgb, flail_glow, glow_strength, flail_infusions[0], flail_infusions[1], flail_infusion_count), local, flail) * fade;
	// The room's long shades on it, as on the body that holds it.
	COLOR.rgb *= body_shaded_but_light(shade_world, shade_stands, COLOR.rgb);
}
