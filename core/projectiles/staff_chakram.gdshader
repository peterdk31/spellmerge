// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// A wizard's staff whose head becomes a ring blade (a chakram's staff animation, its `form` channel
// with the card's `staff_form` "chakram"; the owner, 2026-12-17: "The staff's head becomes a ring
// blade, thrown and caught ... The staff shows without its head while the ring is out; the ring
// returns to it"). Drawn by the staff's Chakram node (gameplay/player/staff_chakram.gd), a square
// round the staff's grip above the staff and under its face, moved and leaned as the staff is: a
// steel ring with hooked teeth round it, spinning, its inner edge wrapped in its infusions' colours
// (the player's with none), with that light round it. As `chakram` rises from 0 to 1 the staff
// reshapes into the weapon, a haft with a collar and the ring on its tip (`StaffMorph`,
// `staff_morph_weapon`), and the weapon takes over from it; while its carrier throws
// it the ring is out at `chakram_ring`, and back on the tip when caught. `chakram_size` scales it (1 a
// plain chakram's; as many times as its cards grew the spell). Drawn at the art's detail (2 art
// pixels a world unit, docs/STYLE.md). Blending is premultiplied: its pixels are opaque, its light
// added. Its drawing is `staff_chakram.gdshaderinc`, shared with the stand-ins' ghost batch.
// Warmed as a rect (RECT) before the first room.

#include "res://core/display/body_shade.gdshaderinc"
#include "res://core/projectiles/shot_palette.gdshaderinc"

// How far the staff's head is a ring (0 the staff, 1 the ring), how big, the way the drawn staff
// points and its tip's distance from the grip, where the ring's middle is from the grip (world units;
// StaffChakram.ring_at: on the tip, or out where it was thrown).
uniform float chakram = 0.0;
uniform float chakram_size = 1.0;
uniform vec2 chakram_dir = vec2(1.0, 0.0);
uniform float chakram_reach = 16.0;
uniform vec2 chakram_ring = vec2(16.0, 0.0);
// Its wrap's and light's colour with no infusion (the player's), how bright its light is, and every
// different infusion on its spell (`StaffPoses.staff_infusions`): the first wraps the ring's inner
// edge, the second the collar (one wraps both).
uniform vec4 glow_color = vec4(1.0);
uniform vec4 chakram_infusions[2];
uniform int chakram_infusion_count = 0;
uniform float chakram_glow = 0.0;
uniform float glow_strength = 1.0;

#include "res://core/projectiles/staff_chakram.gdshaderinc"
#include "res://core/projectiles/staff_morph.gdshaderinc"

// The pixel, from the grip.
varying vec2 local;
// The vertex colour's alpha: what the nodes above it fade it by, since COLOR is written whole below.
varying flat float fade;

void vertex() {
	BODY_SHADE_VERTEX(0)
	local = VERTEX;
	fade = COLOR.a;
}

void fragment() {
	// Premultiplied: faded as a whole.
	COLOR = staff_morph_weapon(staff_chakram_colour(local, chakram_size, chakram_dir, chakram_reach, chakram_ring, TIME, glow_color.rgb, chakram_glow, glow_strength, chakram_infusions[0], chakram_infusions[1], chakram_infusion_count, 0.0), local, chakram) * fade;
	// The room's long shades on it, as on the body that holds it.
	COLOR.rgb *= body_shaded_but_light(shade_world, shade_stands, COLOR.rgb);
}
