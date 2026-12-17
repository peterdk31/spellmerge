// SPDX-License-Identifier: GPL-3.0-or-later
// A javelin's spear on a staff: the staff_spear.gdshader node's and the stand-ins' ghost batch's
// (staff_ghost.gdshader) one drawing, so a form looks the same wherever it is drawn. Its shape is
// uniforms set from its script's constants; what changes as it plays is the function's arguments.
// Included after `shot_palette.gdshaderinc`.

#ifndef STAFF_DETAIL_SET
#define STAFF_DETAIL_SET
// Art pixels a world unit (the 2x detail).
const float STAFF_DETAIL = 2.0;
#endif
// The blade at size 1 (StaffSpear's BLADE_* and COLLAR_*: its shape lives there, so where it
// strikes and what is drawn are one): its length past the tip, its half width at its widest and
// where along it that is (a share of its length), and the collar's length and half width.
uniform float blade_long = 12.0;
uniform float blade_half_wide = 3.0;
uniform float blade_widest = 0.3;
uniform float spear_collar_long = 2.5;
uniform float spear_collar_half_wide = 1.5;


// The blade's half width `t` along it (art pixels past the tip), for a blade `len` long and `wide`
// at its widest; -1 outside it.
float spear_blade_half(float t, float len, float wide) {
	if (t < 0.0 || t > len) {
		return -1.0;
	}
	float shoulder = len * blade_widest;
	if (t < shoulder) {
		return wide * (0.55 + 0.45 * t / max(shoulder, 0.001));
	}
	return wide * (1.0 - (t - shoulder) / max(len - shoulder, 0.001));
}

// The pixel `f_at` (world units from the grip, in the staff's frame) of the form: its colour,
// premultiplied (its pixels opaque, its light added), before any fade.
vec4 staff_spear_colour(vec2 f_at, float f_amount, float f_size, vec2 f_dir, float f_reach, vec3 f_glow_color, float f_glow, float f_strength, vec4 f_inf0, vec4 f_inf1, int f_count) {
	// Art pixels, from the grip.
	vec2 p = floor(f_at * STAFF_DETAIL) + 0.5;
	vec2 dir = f_dir;
	vec2 across_dir = vec2(-dir.y, dir.x);
	float grow = clamp(f_amount * 1.25, 0.0, 1.0);
	float reach = f_reach * STAFF_DETAIL;
	float len = floor(blade_long * f_size * STAFF_DETAIL * grow + 0.5);
	float wide = floor(blade_half_wide * f_size * STAFF_DETAIL * max(grow, 0.4) + 0.5);
	float collar = floor(spear_collar_long * f_size * STAFF_DETAIL + 0.5);
	float collar_wide = floor(spear_collar_half_wide * f_size * STAFF_DETAIL + 0.5) * max(grow, 0.5);
	float along = dot(p, dir) - reach;
	float across = dot(p, across_dir);
	float side = abs(across);
	// Inside the blade (past the tip) or the collar (just behind it), and how far from its edge.
	float half_here = spear_blade_half(along, len, wide);
	bool in_blade = len >= 1.0 && half_here >= 0.0 && side <= half_here + 0.5;
	bool in_collar = !in_blade && along > -collar && along <= 0.5 && side <= collar_wide + 0.5;
	vec3 first = f_count > 0 ? f_inf0.rgb : f_glow_color;
	vec3 band = f_count > 1 && along < -collar * 0.5 ? f_inf1.rgb : first;
	vec4 colour = vec4(0.0);
	if (in_blade) {
		// The edge: one art pixel inside its outline, the point and the shoulders included.
		bool edge = side > half_here - 0.5 || along > len - 1.0 || (along < 1.0 && side > 0.5);
		// Lit from the top-left: the half whose side faces up the screen is light.
		float up = dot(across_dir * sign(across + 0.001), vec2(-0.7071, -0.7071));
		vec3 metal = side < 0.75 ? BONE_SHADOW : (up > 0.0 ? BONE_LIGHT : BONE_BASE);
		vec3 rgb = edge ? OUTLINE : metal;
		// Hot in its colour as it forms.
		rgb = mix(rgb, band, clamp(1.0 - f_amount * 1.6, 0.0, 1.0));
		colour = vec4(rgb, 1.0);
	} else if (in_collar && collar_wide >= 1.0) {
		bool edge = side > collar_wide - 0.5 || along < -collar + 1.0;
		colour = vec4(edge ? OUTLINE : band, 1.0);
	} else {
		// Its light round the blade, the same few pixels at any size.
		float t = clamp(along, 0.0, max(len, 0.0));
		float near_half = max(spear_blade_half(t, len, wide), 0.0);
		float off = length(vec2(along - t, max(side - near_half, 0.0)));
		float near = falloff(off, 8.0) * f_amount * step(1.0, len);
		colour = vec4(band * near * (0.25 + f_glow) * f_strength, 0.0);
	}
	return colour;
}
