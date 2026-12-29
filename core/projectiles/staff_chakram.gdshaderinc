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
// The cutting edge of an enemy's: as white as a leaf's vein (shot_orb.gdshaderinc).
const vec3 FOE_EDGE = vec3(1.0, 1.0, 0.965);
// The ring at size 1 (StaffChakram's RING_RADIUS, RING_INNER, TOOTH_LONG: its shape lives there, so
// where it strikes and what is drawn are one), in world units.
uniform float ring_radius = 6.0;
uniform float ring_inner = 3.5;
uniform float tooth_long = 2.0;


// The pixel `c_at` (world units from the grip, in the staff's frame) of the form, `c_size` big, its
// staff pointing `c_dir` with its tip `c_reach` from the grip, its ring's middle at `c_ring` from the
// grip, spun on by the clock `c_time`; its wrap's and light's colour with no
// infusion `c_glow_color`, its light `c_glow` and `c_strength`, and its infusions. Its colour,
// premultiplied (its pixels opaque, its light added), whole (staff_morph.gdshaderinc hands it over),
// before any fade. A `c_reach` below 0 draws the ring alone, with no collar (a ring in flight that
// no staff draws: chakram_rings.gdshader). `c_foe` (0 to 1): how far it is
// an enemy's, all pale steel with a white cutting edge and a
// thicker dark rim, since what hurts most is to be seen best.
vec4 staff_chakram_colour(vec2 c_at, float c_size, vec2 c_dir, float c_reach, vec2 c_ring, float c_time, vec3 c_glow_color, float c_glow, float c_strength, vec4 c_inf0, vec4 c_inf1, int c_count, float c_foe) {
	// Art pixels, from the grip.
	vec2 p = floor(c_at * STAFF_DETAIL) + 0.5;
	vec2 dir = c_dir;
	vec2 across = vec2(-dir.y, dir.x);
	float grow = 1.0;
	vec2 ring = c_ring * STAFF_DETAIL;
	float outer = floor(ring_radius * c_size * STAFF_DETAIL * grow + 0.5);
	float inner = floor(ring_inner * c_size * STAFF_DETAIL * grow + 0.5);
	float tooth = floor(tooth_long * c_size * STAFF_DETAIL * grow + 0.5);
	vec3 first = c_count > 0 ? c_inf0.rgb : c_glow_color;
	vec3 second = c_count > 1 ? c_inf1.rgb : first;
	float hot = 0.0;
	vec2 q = p - ring;
	float r = length(q);
	vec4 colour = vec4(0.0);
	bool drawn = false;
	float rim = floor(2.0 * c_foe + 0.5);
	if (outer >= 1.0 && r <= outer + tooth + rim + 0.5) {
		// Where round the ring the pixel is, spun on: each tooth rises from the ring along its slot
		// and drops back at its end, a hook leaning the way it spins.
		float a = atan(q.y, q.x) - c_time * CHAKRAM_SPIN * 6.28318531;
		float slot = 6.28318531 / CHAKRAM_TEETH;
		float s = fract(a / slot);
		float edge_out = outer + tooth * s;
		float lit = dot(q / max(r, 0.001), vec2(-0.7071, -0.7071));
		if (r >= inner - 0.5 && r <= edge_out + rim + 0.5) {
			bool edge = r > edge_out - 0.5 || r < inner + 0.5;
			bool wrap = r < inner + 2.5 * c_size;
			vec3 steel = lit > 0.35 ? BONE_LIGHT : (lit > -0.3 ? STONE_LIGHT : STONE_BASE);
			vec3 rgb = edge ? OUTLINE : (wrap ? first : steel);
			// The sharpened rim: a bright line just inside the outline, on the lit side.
			if (!edge && !wrap && r > outer - 1.5 && lit > -0.2) {
				rgb = BONE_LIGHT;
			}
			if (c_foe > 0.0 && r >= inner + 0.5) {
				vec3 pale = r > edge_out - 0.5 ? OUTLINE : (r > edge_out - 3.0 ? FOE_EDGE : (wrap ? first : (lit > -0.3 ? BONE_LIGHT : STONE_LIGHT)));
				rgb = r > edge_out + 0.5 ? OUTLINE : mix(rgb, pale, c_foe);
			}
			colour = vec4(mix(rgb, first, hot), 1.0);
			drawn = true;
		}
	}
	if (!drawn && grow > 0.0 && c_reach >= 0.0) {
		// The collar where the haft meets the ring's rim (the haft itself is the morph's).
		float along = dot(p, dir) - (c_reach - (ring_radius + tooth_long) * c_size) * STAFF_DETAIL;
		float side = abs(dot(p, across));
		float collar = floor(2.0 * c_size * STAFF_DETAIL * grow + 0.5);
		float wide = floor(1.5 * c_size * STAFF_DETAIL * grow + 0.5);
		if (collar >= 1.0 && wide >= 1.0 && along > -collar && along <= 0.5 && side <= wide + 0.5) {
			bool edge = side > wide - 0.5 || along < -collar + 1.0 || along > -0.5;
			colour = vec4(mix(edge ? OUTLINE : second, first, hot), 1.0);
			drawn = true;
		}
	}
	if (!drawn) {
		// Its light round the ring, the same few pixels at any size, none in its hole.
		float off = r > inner ? max(r - outer - tooth * 0.5, 0.0) : 99.0;
		float near = falloff(off, 8.0) * step(1.0, outer);
		colour = vec4(first * near * (0.25 + c_glow) * c_strength, 0.0);
	}
	return colour;
}
