// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// A wizard's staff turning into a spear (a javelin's staff animation, its `form` channel with the
// card's `staff_form` "spear"; the owner, 2026-12-16: "The staff becomes a spear ... I really like
// the transformation"). Drawn by the staff's Spear node (gameplay/player/staff_spear.gd), a square
// round the staff's grip above the staff and under its face, moved and leaned as the staff is: a
// leaf-shaped blade grows out of the staff's tip, outlined, its upper-left half light and its lower
// half in shade with a dark ridge down its middle, on a collar bound in its infusions' colours (the
// player's with none) with that light round it. As `spear` rises from 0 to 1 the blade grows out of
// the tip, hot in its colour at first; as it falls it goes back in. `spear_size` scales it (1 a
// plain javelin's; as many times as its cards grew the spell). Drawn at the art's detail (2 art
// pixels a world unit, docs/STYLE.md). Blending is premultiplied: its pixels are opaque, its light
// added. Warmed as a rect (RECT) before the first room.

#include "res://core/projectiles/shot_palette.gdshaderinc"

// Art pixels a world unit (the 2x detail).
const float DETAIL = 2.0;

// How far the staff is a spear (0 the staff, 1 the spear), how big, the way the drawn staff points
// and its tip's distance from the grip (world units).
uniform float spear = 0.0;
uniform float spear_size = 1.0;
uniform vec2 spear_dir = vec2(1.0, 0.0);
uniform float spear_reach = 16.0;
// The blade at size 1 (StaffSpear's BLADE_*: its shape lives there, so where it strikes and what is
// drawn are one): its length past the tip, its widest half-width and where along it that is (a
// share of its length), and the collar's length back from the tip and half-width, in world units.
uniform float blade_long = 12.0;
uniform float blade_half_wide = 3.0;
uniform float blade_widest = 0.3;
uniform float collar_long = 2.5;
uniform float collar_half_wide = 1.5;
// Its collar's and light's colour with no infusion (the player's), how bright its light is, and
// every different infusion on its spell (`StaffPoses.staff_infusions`): the first binds the
// collar's front, the second its back (one binds both).
uniform vec4 glow_color = vec4(1.0);
uniform vec4 spear_infusions[2];
uniform int spear_infusion_count = 0;
uniform float spear_glow = 0.0;
uniform float glow_strength = 1.0;

// The pixel, from the grip.
varying vec2 local;
// The vertex colour's alpha: what the nodes above it fade it by (an echo of a staff, Feel's
// stand-ins), since COLOR is written whole below.
varying flat float fade;

void vertex() {
	local = VERTEX;
	fade = COLOR.a;
}

// The blade's half-width `t` art pixels past its base, of a blade `len` long and `wide` at most.
float blade_half(float t, float len, float wide) {
	if (t < 0.0 || t > len) {
		return -1.0;
	}
	float shoulder = len * blade_widest;
	if (t < shoulder) {
		return wide * (0.55 + 0.45 * t / max(shoulder, 0.001));
	}
	return wide * (1.0 - (t - shoulder) / max(len - shoulder, 0.001));
}

void fragment() {
	// Art pixels, from the grip.
	vec2 p = floor(local * DETAIL) + 0.5;
	vec2 dir = spear_dir;
	vec2 across_dir = vec2(-dir.y, dir.x);
	float grow = clamp(spear * 1.25, 0.0, 1.0);
	float reach = spear_reach * DETAIL;
	float len = floor(blade_long * spear_size * DETAIL * grow + 0.5);
	float wide = floor(blade_half_wide * spear_size * DETAIL * max(grow, 0.4) + 0.5);
	float collar = floor(collar_long * spear_size * DETAIL + 0.5);
	float collar_wide = floor(collar_half_wide * spear_size * DETAIL + 0.5) * max(grow, 0.5);
	float along = dot(p, dir) - reach;
	float across = dot(p, across_dir);
	float side = abs(across);
	// Inside the blade (past the tip) or the collar (just behind it), and how far from its edge.
	float half_here = blade_half(along, len, wide);
	bool in_blade = len >= 1.0 && half_here >= 0.0 && side <= half_here + 0.5;
	bool in_collar = !in_blade && along > -collar && along <= 0.5 && side <= collar_wide + 0.5;
	vec3 first = spear_infusion_count > 0 ? spear_infusions[0].rgb : glow_color.rgb;
	vec3 band = spear_infusion_count > 1 && along < -collar * 0.5 ? spear_infusions[1].rgb : first;
	vec4 colour = vec4(0.0);
	if (in_blade) {
		// The edge: one art pixel inside its outline, the point and the shoulders included.
		bool edge = side > half_here - 0.5 || along > len - 1.0 || (along < 1.0 && side > 0.5);
		// Lit from the top-left: the half whose side faces up the screen is light.
		float up = dot(across_dir * sign(across + 0.001), vec2(-0.7071, -0.7071));
		vec3 metal = side < 0.75 ? BONE_SHADOW : (up > 0.0 ? BONE_LIGHT : BONE_BASE);
		vec3 rgb = edge ? OUTLINE : metal;
		// Hot in its colour as it forms.
		rgb = mix(rgb, band, clamp(1.0 - spear * 1.6, 0.0, 1.0));
		colour = vec4(rgb, 1.0);
	} else if (in_collar && collar_wide >= 1.0) {
		bool edge = side > collar_wide - 0.5 || along < -collar + 1.0;
		colour = vec4(edge ? OUTLINE : band, 1.0);
	} else {
		// Its light round the blade, the same few pixels at any size.
		float t = clamp(along, 0.0, max(len, 0.0));
		float near_half = max(blade_half(t, len, wide), 0.0);
		float off = length(vec2(along - t, max(side - near_half, 0.0)));
		float near = falloff(off, 8.0) * spear * step(1.0, len);
		colour = vec4(band * near * (0.25 + spear_glow) * glow_strength, 0.0);
	}
	// Premultiplied: faded as a whole.
	COLOR = colour * fade;
}
