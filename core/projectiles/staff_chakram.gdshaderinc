// SPDX-License-Identifier: GPL-3.0-or-later
// A chakram's ring blade on a staff: the staff_chakram.gdshader node's and the stand-ins' ghost batch's
// (staff_ghost.gdshader) one drawing, so a form looks the same wherever it is drawn. Its shape is
// uniforms set from its script's constants; what changes as it plays is the function's arguments.
// Included after `shot_palette.gdshaderinc`.

#ifndef STAFF_DETAIL_SET
#define STAFF_DETAIL_SET
// Art pixels a world unit (the 2x detail).
const float STAFF_DETAIL = 2.0;
#endif
// Teeth round the ring, and how fast it spins (turns a second).
const float CHAKRAM_TEETH = 6.0;
const float CHAKRAM_SPIN = 2.5;
// The ring at size 1 (StaffChakram's RING_RADIUS, RING_INNER, TOOTH_LONG: its shape lives there, so
// where it strikes and what is drawn are one), in world units.
uniform float ring_radius = 6.0;
uniform float ring_inner = 3.5;
uniform float tooth_long = 2.0;


// The pixel `c_at` (world units from the grip, in the staff's frame) of the form, `c_amount` (0 to 1)
// of the way a ring, `c_size` big, its staff pointing `c_dir` with its tip `c_reach` from the grip, its
// ring's middle at `c_ring` from the grip and its staff cut `c_cut` from the grip
// (`StaffChakram.cut_length`), spun on by the clock `c_time`; its wrap's and light's colour with no
// infusion `c_glow_color`, its light `c_glow` and `c_strength`, and its infusions. Its colour,
// premultiplied (its pixels opaque, its light added), before any fade.
vec4 staff_chakram_colour(vec2 c_at, float c_amount, float c_size, vec2 c_dir, float c_reach, vec2 c_ring, float c_cut, float c_time, vec3 c_glow_color, float c_glow, float c_strength, vec4 c_inf0, vec4 c_inf1, int c_count) {
	// Art pixels, from the grip.
	vec2 p = floor(c_at * STAFF_DETAIL) + 0.5;
	vec2 dir = c_dir;
	vec2 across = vec2(-dir.y, dir.x);
	float grow = clamp(c_amount * 1.25, 0.0, 1.0);
	vec2 ring = c_ring * STAFF_DETAIL;
	float outer = floor(ring_radius * c_size * STAFF_DETAIL * grow + 0.5);
	float inner = floor(ring_inner * c_size * STAFF_DETAIL * grow + 0.5);
	float tooth = floor(tooth_long * c_size * STAFF_DETAIL * grow + 0.5);
	vec3 first = c_count > 0 ? c_inf0.rgb : c_glow_color;
	vec3 second = c_count > 1 ? c_inf1.rgb : first;
	float hot = clamp(1.0 - c_amount * 1.6, 0.0, 1.0);
	vec2 q = p - ring;
	float r = length(q);
	vec4 colour = vec4(0.0);
	bool drawn = false;
	if (outer >= 1.0 && r <= outer + tooth + 0.5) {
		// Where round the ring the pixel is, spun on: each tooth rises from the ring along its slot
		// and drops back at its end, a hook leaning the way it spins.
		float a = atan(q.y, q.x) - c_time * CHAKRAM_SPIN * 6.28318531;
		float slot = 6.28318531 / CHAKRAM_TEETH;
		float s = fract(a / slot);
		float edge_out = outer + tooth * s;
		float lit = dot(q / max(r, 0.001), vec2(-0.7071, -0.7071));
		if (r >= inner - 0.5 && r <= edge_out + 0.5) {
			bool edge = r > edge_out - 0.5 || r < inner + 0.5;
			bool wrap = r < inner + 2.5 * c_size;
			vec3 steel = lit > 0.35 ? BONE_LIGHT : (lit > -0.3 ? STONE_LIGHT : STONE_BASE);
			vec3 rgb = edge ? OUTLINE : (wrap ? first : steel);
			// The sharpened rim: a bright line just inside the outline, on the lit side.
			if (!edge && !wrap && r > outer - 1.5 && lit > -0.2) {
				rgb = BONE_LIGHT;
			}
			colour = vec4(mix(rgb, first, hot), 1.0);
			drawn = true;
		}
	}
	if (!drawn && grow > 0.0) {
		// The collar on the staff where its head was cut off, as the ring takes its place.
		float along = dot(p, dir) - c_cut * STAFF_DETAIL;
		float side = abs(dot(p, across));
		float collar = floor(2.0 * c_size * STAFF_DETAIL * grow + 0.5);
		float wide = floor(1.5 * c_size * STAFF_DETAIL * grow + 0.5);
		if (collar >= 1.0 && wide >= 1.0 && along > -collar && along <= 0.5 && side <= wide + 0.5) {
			bool edge = side > wide - 0.5 || along < -collar + 1.0 || along > -0.5;
			colour = vec4(mix(edge ? OUTLINE : second, first, hot), 1.0);
			drawn = true;
		} else if (along <= -collar) {
			// The haft, from the collar back to the grip, growing down it as the head becomes a ring: the
			// whole weapon stands in for the staff (the owner, 2026-12-17: a form is a whole weapon).
			float haft = floor(1.0 * STAFF_DETAIL + 0.5);
			float from_grip = dot(p, dir);
			float top = c_cut * STAFF_DETAIL - collar;
			if (side <= haft + 0.5 && from_grip <= top && from_grip >= top * (1.0 - grow)) {
				bool rim = side > haft - 0.5;
				float lit = dot(across, vec2(-0.7071, -0.7071)) * sign(dot(p, across));
				colour = vec4(mix(rim ? OUTLINE : (lit > 0.0 ? STONE_LIGHT : STONE_BASE), first, hot), 1.0);
				drawn = true;
			}
		}
	}
	if (!drawn) {
		// Its light round the ring, the same few pixels at any size, none in its hole.
		float off = r > inner ? max(r - outer - tooth * 0.5, 0.0) : 99.0;
		float near = falloff(off, 8.0) * c_amount * step(1.0, outer);
		colour = vec4(first * near * (0.25 + c_glow) * c_strength, 0.0);
	}
	return colour;
}
