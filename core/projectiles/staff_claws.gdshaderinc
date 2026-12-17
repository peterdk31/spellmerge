// SPDX-License-Identifier: GPL-3.0-or-later
// The claws' three talons on a staff: the staff_claws.gdshader node's and the stand-ins' ghost
// batch's (staff_ghost.gdshader) one drawing, so a form looks the same wherever it is drawn. Its
// shape is uniforms set from its script's constants (StaffClaws: TALONS, TALON_LONG, SPLAY, CURL,
// ROOT_HALF, GROW_RATE); what changes as it plays is the function's arguments.
// Included after `shot_palette.gdshaderinc`.

#ifndef STAFF_DETAIL_SET
#define STAFF_DETAIL_SET
// Art pixels a world unit (the 2x detail).
const float STAFF_DETAIL = 2.0;
#endif
// The talons at size 1: their length past the tip (world units), the angle between two when open
// and how much each bends back toward the middle by its point (radians), their half width at the
// root, and how fast they form with the channel.
uniform float claws_talon_long = 14.0;
uniform float claws_splay = 0.5;
uniform float claws_curl = 0.6;
uniform float claws_root_half = 2.2;
uniform float claws_grow_rate = 1.25;
// The arm the staff becomes, the talons' haft (world units at size 1): how far back from the tip it
// reaches (about the staff's whole length, so the weapon stands in for the staff), its half-width,
// and the knuckle's length at its front, bound in its colour, where the talons root.
uniform float claws_arm_back = 15.0;
uniform float claws_arm_half_wide = 1.75;
uniform float claws_knuckle_long = 2.5;


// Where the pixel `p` (art pixels from the tip, in the staff's frame along `dir`) is on talon `off`
// (-1, 0 or 1: the middle one straight) of talons `len` long and `half` wide at the root, `g` grown:
// x how far along (art pixels), y how far outside its edge (art pixels; below 0 inside). Its middle
// line turns from its splay back toward the middle as it goes (`StaffClaws.talon_points`: the angle
// off * (SPLAY - CURL s²) times g, s its share along), here its small-angle sum.
vec2 claws_talon(vec2 p, vec2 dir, float off, float len, float half_w, float g) {
	float a = off * claws_splay * g;
	vec2 way = vec2(dir.x * cos(a) - dir.y * sin(a), dir.x * sin(a) + dir.y * cos(a));
	vec2 across_way = vec2(-way.y, way.x);
	float t = dot(p, way);
	float bend = -off * claws_curl * g * t * t * t / (3.0 * max(len * len, 0.001));
	float side = abs(dot(p, across_way) - bend);
	float w = half_w * (1.0 - clamp(t / max(len, 0.001), 0.0, 1.0));
	float outside = t < 0.0 ? max(-t, side - half_w) : (t > len ? max(t - len, side) : side - w);
	return vec2(t, outside);
}

// The pixel `f_at` (world units from the grip, in the staff's frame) of the form: its colour,
// premultiplied (its pixels opaque, its light added), before any fade.
vec4 staff_claws_colour(vec2 f_at, float f_amount, float f_size, vec2 f_dir, float f_reach, vec3 f_glow_color, float f_glow, float f_strength, vec4 f_inf0, vec4 f_inf1, int f_count) {
	// Art pixels, from the tip.
	vec2 p = floor(f_at * STAFF_DETAIL) + 0.5 - f_dir * f_reach * STAFF_DETAIL;
	float g = clamp(f_amount * claws_grow_rate, 0.0, 1.0);
	float size = max(f_size, 1.0);
	float len = claws_talon_long * size * STAFF_DETAIL * g;
	float half_w = max(claws_root_half * size * STAFF_DETAIL * g, 0.75);
	vec3 first = f_count > 0 ? f_inf0.rgb : f_glow_color;
	vec3 hot = mix(first, BONE_LIGHT, clamp(f_glow * 0.5, 0.0, 0.5));
	float nearest = 1e6;
	vec4 colour = vec4(0.0);
	for (int n = 0; n < 3; n++) {
		float off = float(n) - 1.0;
		vec2 at = claws_talon(p, f_dir, off, len, half_w, g);
		nearest = min(nearest, max(at.y, 0.0));
		if (len >= 1.0 && at.y <= 0.5 && colour.a == 0.0) {
			// The edge: one art pixel inside its outline; its point's last pixels hot.
			bool edge = at.y > -0.5 || at.x < 0.5;
			vec3 bone = n == 1 ? BONE_BASE : BONE_SHADOW;
			vec3 rgb = edge ? OUTLINE : (at.x > len - 3.0 ? hot : bone);
			// Hot in its colour as it forms.
			rgb = mix(rgb, first, clamp(1.0 - f_amount * 1.6, 0.0, 1.0));
			colour = vec4(rgb, 1.0);
		}
	}
	// The arm under them, from about the grip to the tip: its length grows with it, its width swells
	// from the staff's own to its whole.
	float swell = max(g, 0.35);
	float back = floor(claws_arm_back * size * STAFF_DETAIL * g + 0.5);
	float arm_half = floor(claws_arm_half_wide * size * STAFF_DETAIL * swell + 0.5);
	float knuckle = floor(claws_knuckle_long * size * STAFF_DETAIL * swell + 0.5);
	float along = dot(p, f_dir);
	float across = dot(p, vec2(-f_dir.y, f_dir.x));
	float side = abs(across);
	if (colour.a == 0.0 && back >= 1.0 && along >= -back && along <= 0.5 && side <= arm_half + 0.5) {
		bool edge = side > arm_half - 0.5 || along < -back + 1.0 || along > -0.5;
		bool in_knuckle = along > -knuckle;
		// Lit from the top-left: the half whose side faces up the screen is light.
		float up = dot(vec2(-f_dir.y, f_dir.x) * sign(across + 0.001), vec2(-0.7071, -0.7071));
		vec3 bone = up > 0.0 ? BONE_BASE : BONE_SHADOW;
		vec3 band = f_count > 1 ? f_inf1.rgb : first;
		vec3 rgb = edge ? OUTLINE : (in_knuckle ? band : bone);
		rgb = mix(rgb, first, clamp(1.0 - f_amount * 1.6, 0.0, 1.0));
		colour = vec4(rgb, 1.0);
	}
	if (colour.a == 0.0) {
		// Its light round the talons, the same few pixels at any size.
		float near = falloff(nearest, 6.0) * f_amount * step(1.0, len);
		colour = vec4(first * near * (0.2 + f_glow) * f_strength, 0.0);
	}
	return colour;
}
