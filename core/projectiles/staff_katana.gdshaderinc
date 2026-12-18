// SPDX-License-Identifier: GPL-3.0-or-later
// A swing's katana on a staff: the staff_katana.gdshader node's and the stand-ins' ghost batch's
// (staff_ghost.gdshader) one drawing, so a form looks the same wherever it is drawn. Its shape is
// uniforms set from its script's constants; what changes as it plays is the function's arguments.
// Included after `shot_palette.gdshaderinc`.

#ifndef STAFF_DETAIL_SET
#define STAFF_DETAIL_SET
// Art pixels a world unit (the 2x detail).
const float STAFF_DETAIL = 2.0;
#endif
// The katana at size 1 (StaffKatana's GRIP_*, GUARD_* and BLADE_*: its shape lives there, so where
// it strikes and what is drawn are one): the grip's butt behind the hand and its half width; the
// guard's middle past the hand, its half thickness along and half width across; the blade's point
// past the staff's tip, its half width, how far its point curves back toward its spine and how long
// its cut point is.
uniform float katana_grip_butt = -7.0;
uniform float katana_grip_half_wide = 1.25;
uniform float katana_guard_at = 3.0;
uniform float katana_guard_half_thick = 0.75;
uniform float katana_guard_half_wide = 2.5;
uniform float katana_blade_past = 10.0;
uniform float katana_blade_half_wide = 1.25;
uniform float katana_blade_curve = 2.0;
uniform float katana_blade_point = 3.0;


// The pixel `f_at` (world units from the grip, in the staff's frame) of the form: its colour,
// premultiplied (its pixels opaque, its light added), whole (staff_morph.gdshaderinc hands it over),
// before any fade. Its edge is on the `across` side (+), its spine and its curve on the other.
vec4 staff_katana_colour(vec2 f_at, float f_size, vec2 f_dir, float f_reach, vec3 f_glow_color, float f_glow, float f_strength, vec4 f_inf0, vec4 f_inf1, int f_count) {
	// Art pixels, from the grip.
	vec2 p = floor(f_at * STAFF_DETAIL) + 0.5;
	vec2 dir = f_dir;
	vec2 across_dir = vec2(-dir.y, dir.x);
	float along = dot(p, dir);
	float across = dot(p, across_dir);
	float side = abs(across);
	float k = f_size * STAFF_DETAIL;
	// Where its parts are along (art pixels from the grip).
	float butt = floor(katana_grip_butt * STAFF_DETAIL + 0.5);
	float guard_mid = floor(katana_guard_at * STAFF_DETAIL + 0.5);
	float guard_thick = max(floor(katana_guard_half_thick * STAFF_DETAIL + 0.5), 1.0);
	float guard_wide = floor(katana_guard_half_wide * k + 0.5);
	float grip_wide = floor(katana_grip_half_wide * STAFF_DETAIL + 0.5);
	float from = guard_mid + guard_thick;
	float to = floor((f_reach + katana_blade_past * f_size) * STAFF_DETAIL + 0.5);
	float len = max(to - from, 1.0);
	// The blade: its middle bends back toward the spine (-across) as t * t along it, so its edge is
	// the outer, longer curve.
	float t = clamp((along - from) / len, 0.0, 1.0);
	float mid = -katana_blade_curve * k * t * t;
	float rel = across - mid;
	float half_wide = katana_blade_half_wide * k;
	// Its cut point: the edge side runs up to the spine over its last `point` pixels.
	float point = max(katana_blade_point * k, 1.0);
	float cut = clamp((along - (to - point)) / point, 0.0, 1.0);
	float edge_side = half_wide - 2.0 * half_wide * cut;
	bool in_blade = along >= from && along <= to && rel >= -half_wide && rel <= edge_side;
	// The brass collar where the blade leaves the guard.
	bool in_collar = in_blade && along < from + 2.0;
	bool in_guard = !in_blade && abs(along - guard_mid) <= guard_thick && side <= guard_wide + 0.5
		&& !(side > guard_wide - 0.5 && abs(along - guard_mid) > guard_thick - 1.0);
	bool in_grip = !in_blade && !in_guard && along >= butt && along < guard_mid && side <= grip_wide + 0.5;
	vec3 first = f_count > 0 ? f_inf0.rgb : f_glow_color;
	vec4 colour = vec4(0.0);
	if (in_collar) {
		bool edge = rel < -half_wide + 1.0 || rel > edge_side - 1.0;
		colour = vec4(edge ? OUTLINE : OIL_LIGHT, 1.0);
	} else if (in_blade) {
		// The outline one art pixel inside its two sides and its point; inside it a bright edge
		// line along the cutting side, a shaded line under the spine, the steel between.
		bool outline = rel < -half_wide + 1.0 || rel > edge_side - 1.0 || along > to - 1.0;
		bool keen = rel > edge_side - 2.0;
		bool back = rel < -half_wide + 2.0;
		vec3 steel = keen ? BONE_LIGHT : (back ? BONE_SHADOW : BONE_BASE);
		colour = vec4(outline ? OUTLINE : steel, 1.0);
	} else if (in_guard) {
		// A round iron guard, its rim outlined, lit on its upper-left half.
		bool rim = side > guard_wide - 0.5 || abs(along - guard_mid) > guard_thick - 1.0;
		float up = dot(across_dir * sign(across + 0.001), vec2(-0.7071, -0.7071));
		colour = vec4(rim ? OUTLINE : (up > 0.0 ? STONE_LIGHT : STONE_BASE), 1.0);
	} else if (in_grip) {
		// The wrap crossing over pale diamonds, an iron cap at the butt; the wrap in its first
		// infusion's colour (its glow's with none), its back half in a second's.
		bool rim = side > grip_wide - 0.5;
		bool cap = along < butt + 2.0;
		vec3 wrap = f_count > 1 && along < (butt + guard_mid) * 0.5 ? f_inf1.rgb : first;
		float a = floor(along);
		float c = floor(across);
		bool crossing = mod(a + c, 4.0) < 1.0 || mod(a - c, 4.0) < 1.0;
		vec3 rgb = rim ? OUTLINE : (cap ? STONE_BASE : (crossing ? wrap : BONE_BASE));
		colour = vec4(rgb, 1.0);
	} else if (along >= from && along <= to + 8.0) {
		// Its light round the blade, the same few pixels at any size.
		float off_side = rel > 0.0 ? rel - max(edge_side, 0.0) : -half_wide - rel;
		float off = length(vec2(max(along - to, 0.0), max(off_side, 0.0)));
		float near = falloff(off, 8.0);
		colour = vec4(first * near * (0.25 + f_glow) * f_strength, 0.0);
	}
	return colour;
}
