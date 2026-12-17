// SPDX-License-Identifier: GPL-3.0-or-later
// A slam's hammer on a staff: the staff_hammer.gdshader node's and the stand-ins' ghost batch's
// (staff_ghost.gdshader) one drawing, so a form looks the same wherever it is drawn. Its shape is
// uniforms set from its script's constants; what changes as it plays is the function's arguments.
// Included after `shot_palette.gdshaderinc`.

#ifndef STAFF_DETAIL_SET
#define STAFF_DETAIL_SET
// Art pixels a world unit (the 2x detail).
const float STAFF_DETAIL = 2.0;
#endif
// How the head smushes at a squash of 1: the share its length shortens by and its thickness grows
// by, and the pixels the lip at each end spreads past its sides (at size 1).
const float SQUASH_SHORT = 1.2;
const float SQUASH_WIDE = 1.6;
const float SQUASH_LIP = 8.0;
// The head at size 1 (StaffLook's HAMMER_*: its shape lives there, so where it lands and what is
// drawn are one): half as thick along the staff, half as long across it, and how far back from the
// tip its back face is, in pixels.
uniform float hammer_half_thick = 5.5;
uniform float hammer_half_long = 10.0;
uniform float hammer_back = 6.0;


// The pixel `f_at` (world units from the grip, in the staff's frame) of the form: its colour,
// premultiplied (its pixels opaque, its light added), before any fade.
vec4 staff_hammer_colour(vec2 f_at, float f_amount, float f_size, float f_squash, vec2 f_dir, vec2 f_down, float f_reach, vec3 f_glow_color, float f_glow, float f_strength, vec4 f_inf0, vec4 f_inf1, vec4 f_inf2, vec4 f_inf3, int f_count) {
	vec2 p = floor(f_at) + 0.5;
	vec2 dir = f_dir;
	vec2 across_dir = vec2(-dir.y, dir.x);
	float grow = clamp(f_amount * 1.3, 0.0, 1.0);
	float squash = clamp(f_squash, 0.0, 0.5);
	float ht_rest = floor(hammer_half_thick * f_size + 0.5) * max(grow, 0.3);
	float hl_rest = floor(hammer_half_long * f_size + 0.5) * grow;
	// Squashed, it is shorter along its length and thicker along the staff, its lowest corner (the
	// one that hit the ground) kept where it is.
	float ht = floor(ht_rest * (1.0 + SQUASH_WIDE * squash) + 0.5);
	float hl = floor(hammer_half_long * f_size * max(1.0 - SQUASH_SHORT * squash, 0.4) + 0.5) * grow;
	vec2 h = dir * (f_reach - hammer_back + ht_rest) + across_dir * f_down.x * (hl_rest - hl) + dir * f_down.y * (ht_rest - ht);
	vec2 d = p - h;
	float along = dot(d, dir);
	float across = dot(d, across_dir);
	// The lips at its ends, spread past its sides while it is squashed (its ends driven in).
	float lip = floor(SQUASH_LIP * f_size * squash);
	ht += abs(across) > hl - 1.5 - floor(lip * 0.5) ? lip : 0.0;
	vec2 box = vec2(abs(along) - ht, abs(across) - hl);
	// Its light reaches the same few pixels at any size, so a big one stays inside its square.
	float near = falloff(length(max(box, vec2(0.0))), 6.0) * f_amount;
	bool inside = box.x <= 0.5 && box.y <= 0.5 && !(box.x > -0.5 && box.y > -0.5);
	// Its pixels come in from the middle out as it grows, and go back the same way.
	float out_from = length(d) / (hammer_half_long * f_size + 1.0);
	bool come = hash_seeded(floor(p.x), floor(p.y), 91.0, 0.0) < f_amount * 1.8 - out_from * 0.8;
	// The band of the end it is nearer (and the light there): the first infusion's, the second's.
	vec3 first = f_count > 0 ? f_inf0.rgb : f_glow_color;
	vec3 band = f_count > 1 && across > 0.0 ? f_inf1.rgb : first;
	vec4 colour = vec4(0.0);
	if (inside && come && hl >= 0.5) {
		bool edge = box.x > -0.5 || box.y > -0.5;
		float bands = max(floor(1.5 * f_size), 1.0);
		// Its striking face (toward the tip) light, its back in shadow, the socket dark.
		vec3 stone = along > ht - 1.0 - bands ? STONE_LIGHT : (along < -ht + 1.0 + bands ? STONE_SHADOW : STONE_BASE);
		stone = abs(across) < 1.0 && along < ht - 1.0 - bands ? STONE_SHADOW : stone;
		vec3 rgb = edge ? OUTLINE : (abs(across) > hl - 0.5 - bands ? band : stone);
		if (!edge && f_count > 2 && abs(across) >= 1.0 && abs(across) < 1.0 + bands) {
			// The third (and fourth, every other pixel along) rings the socket.
			rgb = f_count > 3 && mod(floor(along), 2.0) > 0.5 ? f_inf3.rgb : f_inf2.rgb;
		}
		// White-hot as it forms.
		rgb = mix(rgb, BONE_LIGHT, clamp(1.0 - f_amount * 1.6, 0.0, 1.0));
		colour = vec4(rgb, 1.0);
	} else {
		colour = vec4(band * near * (0.25 + f_glow) * f_strength, 0.0);
	}
	return colour;
}
