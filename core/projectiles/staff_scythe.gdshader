// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// A wizard's staff growing a scythe's blade (a scythe's staff animation, its `form` channel with the
// card's `staff_form` "scythe"; the owner, 2026-12-16: "animate the staff like the slam does - I
// really like the transformation"). Drawn by the staff's Scythe node (gameplay/player/staff_scythe.gd),
// a square round the staff's grip above the staff and under its face, moved and leaned as the staff
// is: a crescent blade grows out of the staff's head across it on a short tang, its horns swept back
// toward the grip, outlined, a bright cutting edge along its outer curve, its upper-left half light
// and its lower half in its base, shaded along its hollow, on a collar bound in its infusions' colours
// (the player's with none) with that light round it. As `scythe` rises from 0 to 1 the blade grows
// out of the head, hot in its colour at first; as it falls it goes back in. `scythe_size` scales it
// (1 a plain scythe's; as many times as its cards grew the spell). Drawn at the art's detail (2 art
// pixels a world unit, docs/STYLE.md). Blending is premultiplied: its pixels are opaque, its light
// added. Warmed as a rect (RECT) before the first room.

#include "res://core/projectiles/shot_palette.gdshaderinc"

// Art pixels a world unit (the 2x detail).
const float DETAIL = 2.0;

// How far the staff is a scythe (0 the staff, 1 the blade grown), how big, the way the drawn staff
// points and its tip's distance from the grip (world units).
uniform float scythe = 0.0;
uniform float scythe_size = 1.0;
uniform vec2 scythe_dir = vec2(1.0, 0.0);
uniform float scythe_reach = 16.0;
// The blade at size 1 (StaffScythe's BLADE_*: its shape lives there, so where it strikes and what is
// drawn are one): inside the outer circle `out_back` back from the tip and `out_radius` round, outside
// the inner one `in_back` back and `in_radius` round; and the collar's length back from the tip and
// half-width, in world units.
uniform float out_back = 0.0;
uniform float out_radius = 10.0;
uniform float in_back = 3.5;
uniform float in_radius = 10.0;
uniform float collar_long = 2.5;
uniform float collar_half_wide = 1.5;
// How fast it forms with its channel (StaffScythe.GROW_RATE): whole at 1 / grow_rate of the way.
uniform float grow_rate = 1.25;
// Its collar's and light's colour with no infusion (the player's), how bright its light is, and
// every different infusion on its spell (`StaffPoses.staff_infusions`): the first binds the
// collar's front, the second its back (one binds both).
uniform vec4 glow_color = vec4(1.0);
uniform vec4 scythe_infusions[2];
uniform int scythe_infusion_count = 0;
uniform float scythe_glow = 0.0;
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
	vec2 dir = scythe_dir;
	vec2 across_dir = vec2(-dir.y, dir.x);
	float grow = clamp(scythe * grow_rate, 0.0, 1.0);
	// The blade grows out of the head: every length of it times how far it has grown.
	float k = scythe_size * DETAIL * grow;
	float reach = scythe_reach * DETAIL;
	float along = dot(p, dir) - reach;
	float across = dot(p, across_dir);
	float side = abs(across);
	// How far inside the outer circle and outside the inner one (art pixels; both above 0 in the blade).
	float r_out = out_radius * k;
	float r_in = in_radius * k;
	float d_out = r_out - length(vec2(along + out_back * k, across));
	float d_in = length(vec2(along + in_back * k, across)) - r_in;
	bool in_blade = r_out >= 1.0 && d_out >= 0.0 && d_in >= 0.0;
	// The collar grows with the blade, from nothing (AGENTS.md, "Smooth": no part pops on).
	float collar = floor(collar_long * scythe_size * DETAIL * grow + 0.5);
	float collar_wide = floor(collar_half_wide * scythe_size * DETAIL * grow + 0.5);
	// The collar round the tip, and the tang on from it to the blade's hollow (the blade is held off
	// the tip by its hollow).
	float tang = max(floor((in_radius - in_back) * k + 0.5), 0.0);
	bool in_collar = !in_blade && along > -collar && along <= 0.5 && side <= collar_wide + 0.5;
	bool in_tang = !in_blade && !in_collar && along > 0.5 && along <= tang + 1.0 && side <= collar_wide - 0.5;
	vec3 first = scythe_infusion_count > 0 ? scythe_infusions[0].rgb : glow_color.rgb;
	vec3 band = scythe_infusion_count > 1 && along < -collar * 0.5 ? scythe_infusions[1].rgb : first;
	vec4 colour = vec4(0.0);
	if (in_blade) {
		// The outline: one art pixel inside either curve.
		bool edge = d_out < 1.0 || d_in < 1.0;
		// Its cutting edge: the two pixels inside the outer curve's outline, bright.
		bool keen = d_out < 3.0;
		// Lit from the top-left: the half whose side faces up the screen is light, the other in its
		// base; a pixel of shade along its hollow.
		float up = dot(across_dir * sign(across + 0.001), vec2(-0.7071, -0.7071));
		vec3 metal = keen ? BONE_LIGHT : (d_in < 2.0 ? BONE_SHADOW : (up > 0.0 ? BONE_LIGHT : BONE_BASE));
		vec3 rgb = edge ? OUTLINE : metal;
		// Hot in its colour as it forms.
		rgb = mix(rgb, band, clamp(1.0 - scythe * 1.6, 0.0, 1.0));
		colour = vec4(rgb, 1.0);
	} else if (in_tang && collar_wide >= 1.5) {
		bool edge = side > collar_wide - 1.5;
		colour = vec4(edge ? OUTLINE : mix(BONE_SHADOW, band, clamp(1.0 - scythe * 1.6, 0.0, 1.0)), 1.0);
	} else if (in_collar && collar_wide >= 1.0) {
		bool edge = side > collar_wide - 0.5 || along < -collar + 1.0;
		colour = vec4(edge ? OUTLINE : band, 1.0);
	} else if (r_out >= 1.0) {
		// Its light round the blade, the same few pixels at any size.
		float off = max(max(-d_out, -d_in), 0.0);
		float near = falloff(off, 8.0) * scythe;
		colour = vec4(band * near * (0.25 + scythe_glow) * glow_strength, 0.0);
	}
	// Premultiplied: faded as a whole.
	COLOR = colour * fade;
}
