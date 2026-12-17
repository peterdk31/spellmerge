// SPDX-License-Identifier: GPL-3.0-or-later
// A scythe's blade on a staff: the staff_scythe.gdshader node's and the stand-ins' ghost batch's
// (staff_ghost.gdshader) one drawing, so a form looks the same wherever it is drawn. Its shape is
// uniforms set from its script's constants; what changes as it plays is the function's arguments.
// Included after `shot_palette.gdshaderinc`.

#ifndef STAFF_DETAIL_SET
#define STAFF_DETAIL_SET
// Art pixels a world unit (the 2x detail).
const float STAFF_DETAIL = 2.0;
#endif
// The blade at size 1 (StaffScythe's BLADE_* and COLLAR_*: its shape lives there, so where it
// strikes and what is drawn are one): inside the outer circle `out_back` back from the tip and
// `out_radius` round, outside the inner one `in_back` back and `in_radius` round; the collar's
// length and half width; and how fast it forms with its channel.
uniform float out_back = 0.0;
uniform float out_radius = 10.0;
uniform float in_back = 3.5;
uniform float in_radius = 10.0;
uniform float scythe_collar_long = 2.5;
uniform float scythe_collar_half_wide = 1.5;
uniform float grow_rate = 1.25;


// The pixel `f_at` (world units from the grip, in the staff's frame) of the form: its colour,
// premultiplied (its pixels opaque, its light added), before any fade.
vec4 staff_scythe_colour(vec2 f_at, float f_amount, float f_size, vec2 f_dir, float f_reach, vec3 f_glow_color, float f_glow, float f_strength, vec4 f_inf0, vec4 f_inf1, int f_count) {
	// Art pixels, from the grip.
	vec2 p = floor(f_at * STAFF_DETAIL) + 0.5;
	vec2 dir = f_dir;
	vec2 across_dir = vec2(-dir.y, dir.x);
	float grow = clamp(f_amount * grow_rate, 0.0, 1.0);
	// The blade grows out of the head: every length of it times how far it has grown.
	float k = f_size * STAFF_DETAIL * grow;
	float reach = f_reach * STAFF_DETAIL;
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
	float collar = floor(scythe_collar_long * f_size * STAFF_DETAIL * grow + 0.5);
	float collar_wide = floor(scythe_collar_half_wide * f_size * STAFF_DETAIL * grow + 0.5);
	// The collar round the tip, and the tang on from it to the blade's hollow (the blade is held off
	// the tip by its hollow).
	float tang = max(floor((in_radius - in_back) * k + 0.5), 0.0);
	bool in_collar = !in_blade && along > -collar && along <= 0.5 && side <= collar_wide + 0.5;
	bool in_tang = !in_blade && !in_collar && along > 0.5 && along <= tang + 1.0 && side <= collar_wide - 0.5;
	vec3 first = f_count > 0 ? f_inf0.rgb : f_glow_color;
	vec3 band = f_count > 1 && along < -collar * 0.5 ? f_inf1.rgb : first;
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
		rgb = mix(rgb, band, clamp(1.0 - f_amount * 1.6, 0.0, 1.0));
		colour = vec4(rgb, 1.0);
	} else if (in_tang && collar_wide >= 1.5) {
		bool edge = side > collar_wide - 1.5;
		colour = vec4(edge ? OUTLINE : mix(BONE_SHADOW, band, clamp(1.0 - f_amount * 1.6, 0.0, 1.0)), 1.0);
	} else if (in_collar && collar_wide >= 1.0) {
		bool edge = side > collar_wide - 0.5 || along < -collar + 1.0;
		colour = vec4(edge ? OUTLINE : band, 1.0);
	} else if (r_out >= 1.0) {
		// Its light round the blade, the same few pixels at any size.
		float off = max(max(-d_out, -d_in), 0.0);
		float near = falloff(off, 8.0) * f_amount;
		colour = vec4(band * near * (0.25 + f_glow) * f_strength, 0.0);
	}
	return colour;
}
