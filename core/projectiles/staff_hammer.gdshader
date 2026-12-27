// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// A wizard's staff turning into a hammer (a slam's staff animation, its `form` channel with the card's `staff_form` "hammer"; the owner,
// 2026-11-08: "make slam morph the staff into a hammer", "make it bigger"). Drawn by the staff's
// own Hammer node (gameplay/player/staff_look.gd), a square round the staff's grip above the staff
// and under its face, moved and stretched as the staff is: a hammer's head grows out of the
// staff's head, a block of stone across the staff over its tip, outlined, its outer face light,
// its back in shadow, a dark socket where the staff goes through and its two ends bound in its
// infusions' colours (`hammer_infusions`; the player's with none), with that light round it. As `hammer` rises from 0 to 1 the staff under it
// reshapes into it and its pixels take over (staff_morph.gdshaderinc, `staff_morph_weapon`); as it
// falls they hand back. `hammer_size` scales it (1 a plain
// slam's; as many times as its cards grew the spell, a bigger card's 1.6). As it lands its head
// smushes (`hammer_squash`, 0 to 0.5: the staff's squash), as a hammer's head does when its end
// strikes: it shortens along its length and bulges thicker along the staff, the middle of its striking end (`hammer_down`:
// StaffHammer.kept, the end the swing brings down) kept where it struck, and a lip spreads round that end; then it springs back. Blending is premultiplied: its pixels are
// opaque, its light added. Warmed as a rect (RECT) before the first room.

#include "res://core/display/body_shade.gdshaderinc"
#include "res://core/projectiles/shot_palette.gdshaderinc"

// How far the head has turned into the hammer's (0 the staff, 1 the hammer), how big it is, the way
// the drawn staff points (its head sheet's column) and its tip's distance from the grip.
uniform float hammer = 0.0;
uniform float hammer_size = 1.0;
uniform float hammer_squash = 0.0;
uniform vec2 hammer_down = vec2(1.0, 0.0);
uniform vec2 hammer_dir = vec2(1.0, 0.0);
uniform float hammer_reach = 16.0;
// Its bands' and light's colour with no infusion (the player's; the infusion's when it has one)
// and how bright the light is.
uniform vec4 glow_color = vec4(1.0);
// Every different infusion on its spell, in slot order (`StaffPoses.staff_infusions`: rgb its tint),
// and how many: each shows (the owner, 2026-11-08: "I would like this for the hammer as well", as a
// beam's several infusions show). The first binds one end, the second the other (one infusion
// binds both), the third rings its socket, the fourth too, in turn with the third along the head.
uniform vec4 hammer_infusions[4];
uniform int hammer_infusion_count = 0;
uniform float hammer_glow = 0.0;
uniform float glow_strength = 1.0;

#include "res://core/projectiles/staff_hammer.gdshaderinc"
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
	COLOR = staff_morph_weapon(staff_hammer_colour(local, hammer_size, hammer_squash, hammer_dir, hammer_down, hammer_reach, glow_color.rgb, hammer_glow, glow_strength, hammer_infusions[0], hammer_infusions[1], hammer_infusions[2], hammer_infusions[3], hammer_infusion_count), local, hammer) * fade;
	// The room's long shades on it, as on the body that holds it.
	COLOR.rgb *= body_shaded_but_light(shade_world, shade_stands, COLOR.rgb);
}
