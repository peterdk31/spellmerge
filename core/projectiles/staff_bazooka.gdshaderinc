// SPDX-License-Identifier: GPL-3.0-or-later
// A rocket's bazooka on a staff: the staff_bazooka.gdshader node's and the stand-ins' ghost batch's
// (staff_ghost.gdshader) one drawing, so a form looks the same wherever it is drawn. Its shape is
// uniforms set from its script's constants; what changes as it plays is the function's arguments.
// Included after `shot_palette.gdshaderinc`.

#ifndef STAFF_DETAIL_SET
#define STAFF_DETAIL_SET
// Art pixels a world unit (the 2x detail).
const float STAFF_DETAIL = 2.0;
#endif
// The tube at size 1 (StaffBazooka's TUBE_*, MUZZLE_*, VENT_*: its shape lives there, so where it
// fires from and what is drawn are one), in world units: how far back from the tip the tube reaches
// and its half-width, the muzzle's length past the tip and half-width, the vent's length at the back
// and half-width.
uniform float tube_back = 15.0;
uniform float tube_half_wide = 2.5;
uniform float muzzle_long = 4.0;
uniform float muzzle_half_wide = 3.0;
uniform float vent_long = 2.0;
uniform float vent_half_wide = 3.0;

// The pixel `f_at` (world units from the grip, in the staff's frame) of the form: its colour,
// premultiplied (its pixels opaque, its light added), before any fade.
vec4 staff_bazooka_colour(vec2 f_at, float f_amount, float f_size, vec2 f_dir, float f_reach, vec3 f_glow_color, float f_glow, float f_strength, vec4 f_inf0, vec4 f_inf1, int f_count) {
	// Art pixels, from the grip.
	vec2 p = floor(f_at * STAFF_DETAIL) + 0.5;
	vec2 dir = f_dir;
	vec2 across_dir = vec2(-dir.y, dir.x);
	float grow = clamp(f_amount * 1.25, 0.0, 1.0);
	float scale = f_size * STAFF_DETAIL;
	float reach = f_reach * STAFF_DETAIL;
	// Its lengths grow with it; its widths swell from the staff's own to their whole.
	float swell = max(grow, 0.35);
	float back = floor(tube_back * scale * grow + 0.5);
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
	vec3 first = f_count > 0 ? f_inf0.rgb : f_glow_color;
	float band_at = -back * 0.55;
	vec3 band = f_count > 1 && along < band_at ? f_inf1.rgb : first;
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
		bool banded = !brass && abs(along - band_at) <= 1.5 * f_size;
		vec3 rgb = brass ? metal : (banded ? band : iron);
		rgb = edge || bore ? OUTLINE : rgb;
		// Hot in its colour as it forms.
		rgb = mix(rgb, band, clamp(1.0 - f_amount * 1.6, 0.0, 1.0));
		colour = vec4(rgb, 1.0);
	} else {
		// Its light round the muzzle, the same few pixels at any size.
		float off = length(vec2(max(along - muzzle, 0.0), max(side - muzzle_half, 0.0)));
		float near = falloff(off, 8.0) * f_amount * step(1.0, muzzle) * step(0.0, along);
		colour = vec4(band * near * (0.25 + f_glow) * f_strength, 0.0);
	}
	return colour;
}
