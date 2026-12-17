// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// A wizard's staff whose head becomes a ring blade (a chakram's staff animation, its `form` channel
// with the card's `staff_form` "chakram"; the owner, 2026-12-17: "The staff's head becomes a ring
// blade, thrown and caught ... The staff shows without its head while the ring is out; the ring
// returns to it"). Drawn by the staff's Chakram node (gameplay/player/staff_chakram.gd), a square
// round the staff's grip above the staff and under its face, moved and leaned as the staff is: a
// steel ring with hooked teeth round it, spinning, its inner edge wrapped in its infusions' colours
// (the player's with none), with that light round it. As `chakram` rises from 0 to 1 the ring grows
// round the staff's head (whose pixels the staff's own sprite stops drawing, `StaffForm.cut_share`),
// hot in its colour at first, and a collar closes the cut end of the staff; while its carrier throws
// it the ring is out at `chakram_ring`, and back on the tip when caught. `chakram_size` scales it (1 a
// plain chakram's; as many times as its cards grew the spell). Drawn at the art's detail (2 art
// pixels a world unit, docs/STYLE.md). Blending is premultiplied: its pixels are opaque, its light
// added. Warmed as a rect (RECT) before the first room.

#include "res://core/projectiles/shot_palette.gdshaderinc"

// Art pixels a world unit (the 2x detail).
const float DETAIL = 2.0;
// Teeth round the ring, and how fast it spins (turns a second).
const float TEETH = 6.0;
const float SPIN = 2.5;

// How far the staff's head is a ring (0 the staff, 1 the ring), how big, the way the drawn staff
// points and its tip's distance from the grip, where the ring's middle is from the grip (world units;
// StaffChakram.ring_at: on the tip, or out where it was thrown), and where the staff is cut (its
// distance from the grip; StaffChakram.cut_at).
uniform float chakram = 0.0;
uniform float chakram_size = 1.0;
uniform vec2 chakram_dir = vec2(1.0, 0.0);
uniform float chakram_reach = 16.0;
uniform vec2 chakram_ring = vec2(16.0, 0.0);
uniform float chakram_cut = 16.0;
// Its shape at size 1 (StaffChakram's RING_RADIUS, RING_INNER, TOOTH_LONG: its shape lives there, so
// where it strikes and what is drawn are one), in world units.
uniform float ring_radius = 6.0;
uniform float ring_inner = 3.5;
uniform float tooth_long = 2.0;
// Its wrap's and light's colour with no infusion (the player's), how bright its light is, and every
// different infusion on its spell (`StaffPoses.staff_infusions`): the first wraps the ring's inner
// edge, the second the collar (one wraps both).
uniform vec4 glow_color = vec4(1.0);
uniform vec4 chakram_infusions[2];
uniform int chakram_infusion_count = 0;
uniform float chakram_glow = 0.0;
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
	vec2 dir = chakram_dir;
	vec2 across = vec2(-dir.y, dir.x);
	float grow = clamp(chakram * 1.25, 0.0, 1.0);
	vec2 ring = chakram_ring * DETAIL;
	float outer = floor(ring_radius * chakram_size * DETAIL * grow + 0.5);
	float inner = floor(ring_inner * chakram_size * DETAIL * grow + 0.5);
	float tooth = floor(tooth_long * chakram_size * DETAIL * grow + 0.5);
	vec3 first = chakram_infusion_count > 0 ? chakram_infusions[0].rgb : glow_color.rgb;
	vec3 second = chakram_infusion_count > 1 ? chakram_infusions[1].rgb : first;
	float hot = clamp(1.0 - chakram * 1.6, 0.0, 1.0);
	vec2 q = p - ring;
	float r = length(q);
	vec4 colour = vec4(0.0);
	bool drawn = false;
	if (outer >= 1.0 && r <= outer + tooth + 0.5) {
		// Where round the ring the pixel is, spun on: each tooth rises from the ring along its slot
		// and drops back at its end, a hook leaning the way it spins.
		float a = atan(q.y, q.x) - TIME * SPIN * 6.28318531;
		float slot = 6.28318531 / TEETH;
		float s = fract(a / slot);
		float edge_out = outer + tooth * s;
		float lit = dot(q / max(r, 0.001), vec2(-0.7071, -0.7071));
		if (r >= inner - 0.5 && r <= edge_out + 0.5) {
			bool edge = r > edge_out - 0.5 || r < inner + 0.5;
			bool wrap = r < inner + 2.5 * chakram_size;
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
		float along = dot(p, dir) - chakram_cut * DETAIL;
		float side = abs(dot(p, across));
		float collar = floor(2.0 * chakram_size * DETAIL * grow + 0.5);
		float wide = floor(1.5 * chakram_size * DETAIL * grow + 0.5);
		if (collar >= 1.0 && wide >= 1.0 && along > -collar && along <= 0.5 && side <= wide + 0.5) {
			bool edge = side > wide - 0.5 || along < -collar + 1.0 || along > -0.5;
			colour = vec4(mix(edge ? OUTLINE : second, first, hot), 1.0);
			drawn = true;
		}
	}
	if (!drawn) {
		// Its light round the ring, the same few pixels at any size, none in its hole.
		float off = r > inner ? max(r - outer - tooth * 0.5, 0.0) : 99.0;
		float near = falloff(off, 8.0) * chakram * step(1.0, outer);
		colour = vec4(first * near * (0.25 + chakram_glow) * glow_strength, 0.0);
	}
	// Premultiplied: faded as a whole.
	COLOR = colour * fade;
}
