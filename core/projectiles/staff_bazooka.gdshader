// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// A wizard's staff turning into a bazooka (a rocket's staff animation, its `form` channel with the
// card's `staff_form` "bazooka"; the owner, 2026-12-17: "Can rocket also transform the staff into a
// bazooka when fired?"). Drawn by the staff's Bazooka node (gameplay/player/staff_bazooka.gd), a
// square round the staff's grip above the staff and under its face, moved and leaned as the staff
// is: a whole weapon standing in for the staff, a fat iron tube the staff's full length from a stock
// behind the grip to its muzzle, outlined and lit from the top-left
// (its upper side light, its lower in shade), with a brass-ringed muzzle past the tip whose dark bore
// faces along the aim, a flared brass vent at its back and a band in its infusions' colours (the
// player's with none) with that light round the muzzle. As `bazooka` rises from 0 to 1 the tube
// swells out of the staff along its whole length, hot in its colour at first; as it falls it shrinks
// back into it.
// `bazooka_size` scales it (1 a plain rocket's; as many times as its cards grew the spell). Drawn at
// the art's detail (2 art pixels a world unit, docs/STYLE.md). Blending is premultiplied: its pixels
// are opaque, its light added. Warmed as a rect (RECT) before the first room.

#include "res://core/projectiles/shot_palette.gdshaderinc"

// Art pixels a world unit (the 2x detail).
const float DETAIL = 2.0;

// How far the staff is a bazooka (0 the staff, 1 the bazooka), how big, the way the drawn staff
// points and its tip's distance from the grip (world units).
uniform float bazooka = 0.0;
uniform float bazooka_size = 1.0;
uniform vec2 bazooka_dir = vec2(1.0, 0.0);
uniform float bazooka_reach = 16.0;
// The tube at size 1 (StaffBazooka's TUBE_*, MUZZLE_*, VENT_*: its shape lives there, so where it
// fires from and what is drawn are one), in world units: how far past the grip the tube reaches (its
// stock; it runs the staff's whole length from there) and its half-width, the muzzle's length past
// the tip and half-width, the vent's length at the back and half-width.
uniform float stock_long = 10.0;
uniform float tube_half_wide = 2.5;
uniform float muzzle_long = 4.0;
uniform float muzzle_half_wide = 3.0;
uniform float vent_long = 2.0;
uniform float vent_half_wide = 3.0;
// Its band's and light's colour with no infusion (the player's), how bright its light is, and every
// different infusion on its spell (`StaffPoses.staff_infusions`): the first binds the band's front
// half, the second its back (one binds both).
uniform vec4 glow_color = vec4(1.0);
uniform vec4 bazooka_infusions[2];
uniform int bazooka_infusion_count = 0;
uniform float bazooka_glow = 0.0;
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

void fragment() {
	// Art pixels, from the grip.
	vec2 p = floor(local * DETAIL) + 0.5;
	vec2 dir = bazooka_dir;
	vec2 across_dir = vec2(-dir.y, dir.x);
	float grow = clamp(bazooka * 1.25, 0.0, 1.0);
	float scale = bazooka_size * DETAIL;
	float reach = bazooka_reach * DETAIL;
	// The tube runs the staff's whole length, its stock growing out behind the grip and its muzzle
	// past the tip; its widths swell from the staff's own to their whole.
	float swell = max(grow, 0.35);
	float back = floor(reach + stock_long * scale * grow + 0.5);
	float muzzle = floor(muzzle_long * scale * grow + 0.5);
	float vent = floor(vent_long * scale * grow + 0.5);
	float tube_half = floor(tube_half_wide * scale * swell + 0.5);
	float muzzle_half = floor(muzzle_half_wide * scale * swell + 0.5);
	float vent_half = floor(vent_half_wide * scale * swell + 0.5);
	float along = dot(p, dir) - reach;
	float across = dot(p, across_dir);
	float side = abs(across);
	// Its half-width here: the vent at its back, the tube, the muzzle past the tip (below 0: outside).
	float half_here = -1.0;
	bool brass = false;
	if (back >= 1.0 && along >= -back && along < -back + vent) {
		half_here = vent_half;
		brass = true;
	} else if (back >= 1.0 && along >= -back && along <= 0.5) {
		half_here = tube_half;
	} else if (muzzle >= 1.0 && along > 0.5 && along <= muzzle + 0.5) {
		half_here = muzzle_half;
		brass = true;
	}
	vec3 first = bazooka_infusion_count > 0 ? bazooka_infusions[0].rgb : glow_color.rgb;
	float band_at = -back * 0.55;
	vec3 band = bazooka_infusion_count > 1 && along < band_at ? bazooka_infusions[1].rgb : first;
	vec4 colour = vec4(0.0);
	if (half_here >= 0.0 && side <= half_here + 0.5) {
		// The edge: one art pixel inside its outline, its ends included.
		bool edge = side > half_here - 0.5 || along < -back + 1.0 || along > muzzle - 0.5;
		// The bore: the muzzle's mouth, dark inside its rim.
		bool bore = muzzle >= 1.0 && along > muzzle - 1.5 && side < half_here - 1.5;
		// Lit from the top-left: the half whose side faces up the screen is light.
		float up = dot(across_dir * sign(across + 0.001), vec2(-0.7071, -0.7071));
		bool rim = side > half_here * 0.35;
		vec3 iron = rim ? (up > 0.0 ? STONE_LIGHT : STONE_SHADOW) : STONE_BASE;
		vec3 metal = rim ? (up > 0.0 ? OIL_LIGHT : OIL_BASE) : OIL_LIGHT;
		bool banded = !brass && abs(along - band_at) <= 1.5 * bazooka_size;
		vec3 rgb = brass ? metal : (banded ? band : iron);
		rgb = edge || bore ? OUTLINE : rgb;
		// Hot in its colour as it forms.
		rgb = mix(rgb, band, clamp(1.0 - bazooka * 1.6, 0.0, 1.0));
		colour = vec4(rgb, 1.0);
	} else {
		// Its light round the muzzle, the same few pixels at any size.
		float off = length(vec2(max(along - muzzle, 0.0), max(side - muzzle_half, 0.0)));
		float near = falloff(off, 8.0) * bazooka * step(1.0, muzzle) * step(0.0, along);
		colour = vec4(band * near * (0.25 + bazooka_glow) * glow_strength, 0.0);
	}
	// Premultiplied: faded as a whole.
	COLOR = colour * fade;
}
