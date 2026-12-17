// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// A wizard's staff turning into a flail (a flail's staff animation, its `form` channel with the
// card's `staff_form` "flail"; the owner, 2026-12-16: "The staff's head breaks off on a chain and
// whirls round you for a moment, hitting whatever it passes, then snaps back"). Drawn by the staff's
// Flail node (gameplay/player/staff_flail.gd), a square round the staff's grip above the staff and
// under its face, moved and leaned as the staff is: the staff's head swells into a spiked iron ball
// on a collar bound in its infusions' colours (the player's with none), with that light round it.
// While its carrier whirls it the ball is out at `flail_head`, hung from the staff's tip by a chain
// of links, flat and edge-on by turns; hauled in, it sits on the tip again. As `flail` rises from 0
// to 1 the ball grows out of the tip, hot in its colour at first; as it falls it goes back in.
// `flail_size` scales it (1 a plain flail's; as many times as its cards grew the spell). Drawn at
// the art's detail (2 art pixels a world unit, docs/STYLE.md). Blending is premultiplied: its
// pixels are opaque, its light added. Warmed as a rect (RECT) before the first room.

#include "res://core/projectiles/shot_palette.gdshaderinc"

// Art pixels a world unit (the 2x detail).
const float DETAIL = 2.0;
// Spikes round the ball.
const float SPIKES = 6.0;

// How far the staff is a flail (0 the staff, 1 the flail), how big, the way the drawn staff points
// and its tip's distance from the grip, and where the ball's middle is from the grip (world units;
// StaffFlail.head_at: on the tip, or out on its chain).
uniform float flail = 0.0;
uniform float flail_size = 1.0;
uniform vec2 flail_dir = vec2(1.0, 0.0);
uniform float flail_reach = 16.0;
uniform vec2 flail_head = vec2(20.0, 0.0);
// Its shape at size 1 (StaffFlail's HEAD_RADIUS, SPIKE_LONG, LINK_LONG: its shape lives there, so
// where it strikes and what is drawn are one), in world units.
uniform float head_radius = 4.0;
uniform float spike_long = 2.0;
uniform float link_long = 3.5;
// Its collar's and light's colour with no infusion (the player's), how bright its light is, and
// every different infusion on its spell (`StaffPoses.staff_infusions`): the first binds the collar
// and the ball's band, the second the collar's back (one binds both).
uniform vec4 glow_color = vec4(1.0);
uniform vec4 flail_infusions[2];
uniform int flail_infusion_count = 0;
uniform float flail_glow = 0.0;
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
	vec2 dir = flail_dir;
	float grow = clamp(flail * 1.25, 0.0, 1.0);
	vec2 tip = dir * flail_reach * DETAIL;
	vec2 head = flail_head * DETAIL;
	float radius = floor(head_radius * flail_size * DETAIL * grow + 0.5);
	float spike = floor(spike_long * flail_size * DETAIL * grow + 0.5);
	float link = max(floor(link_long * flail_size * DETAIL + 0.5), 4.0);
	vec3 first = flail_infusion_count > 0 ? flail_infusions[0].rgb : glow_color.rgb;
	vec3 second = flail_infusion_count > 1 ? flail_infusions[1].rgb : first;
	// The chain, from the tip to the ball, and how far the ball is out.
	vec2 span = head - tip;
	float span_len = length(span);
	vec2 chain_dir = span_len > 0.5 ? span / span_len : dir;
	vec2 chain_across = vec2(-chain_dir.y, chain_dir.x);
	// The ball: where the pixel is from its middle, and the way round.
	vec2 q = p - head;
	float r = length(q);
	vec4 colour = vec4(0.0);
	bool drawn = false;
	if (radius >= 1.0 && r <= radius + spike + 0.5) {
		// The spikes stand round it from the way the chain pulls (so they turn with it).
		float a = atan(dot(q, chain_across), dot(q, chain_dir)) + 3.14159265 / SPIKES;
		float slot = 6.28318531 / SPIKES;
		float off = a - slot * floor(a / slot + 0.5);
		float side = abs(sin(off)) * r;
		float out_t = clamp((r - radius) / max(spike, 1.0), 0.0, 1.0);
		bool in_ball = r <= radius + 0.5;
		bool in_spike = !in_ball && spike >= 1.0 && r <= radius + spike + 0.5 && side <= mix(1.6, 0.4, out_t) * flail_size;
		if (in_ball) {
			bool edge = r > radius - 0.5;
			// Lit from the top-left; the band where the chain is bound faces it.
			float lit = dot(q / max(r, 0.001), vec2(-0.7071, -0.7071));
			vec3 iron = lit > 0.35 ? STONE_LIGHT : (lit > -0.3 ? STONE_BASE : STONE_SHADOW);
			bool band = dot(q, -chain_dir) > radius * 0.55 && abs(dot(q, chain_across)) < radius * 0.75;
			vec3 rgb = edge ? OUTLINE : (band ? first : iron);
			// One glint, high on the lit side.
			if (!edge && !band && length(q - vec2(-0.4, -0.4) * radius) < max(radius * 0.22, 0.8)) {
				rgb = BONE_LIGHT;
			}
			rgb = mix(rgb, first, clamp(1.0 - flail * 1.6, 0.0, 1.0));
			colour = vec4(rgb, 1.0);
			drawn = true;
		} else if (in_spike) {
			bool edge = side > mix(1.6, 0.4, out_t) * flail_size - 0.9 || r > radius + spike - 0.5;
			float lit = dot(q / max(r, 0.001), vec2(-0.7071, -0.7071));
			vec3 rgb = edge ? OUTLINE : (lit > 0.0 ? BONE_LIGHT : BONE_SHADOW);
			rgb = mix(rgb, first, clamp(1.0 - flail * 1.6, 0.0, 1.0));
			colour = vec4(rgb, 1.0);
			drawn = true;
		}
	}
	if (!drawn) {
		// The collar on the staff's tip, where the chain is made fast.
		float along_tip = dot(p, dir) - flail_reach * DETAIL;
		float across_tip = abs(dot(p, vec2(-dir.y, dir.x)));
		float collar = floor(2.5 * flail_size * DETAIL * grow + 0.5);
		float collar_wide = floor(1.5 * flail_size * DETAIL * grow + 0.5);
		if (collar >= 1.0 && collar_wide >= 1.0 && along_tip > -collar && along_tip <= 1.5 && across_tip <= collar_wide + 0.5) {
			bool edge = across_tip > collar_wide - 0.5 || along_tip < -collar + 1.0 || along_tip > 0.5;
			colour = vec4(edge ? OUTLINE : (along_tip < -collar * 0.5 ? second : first), 1.0);
			drawn = true;
		}
	}
	float chain_end = span_len - radius;
	if (!drawn && chain_end > 1.0) {
		// The chain: links one after another along it, flat (a ring with its hole) and edge-on (a bar)
		// by turns.
		float s = dot(p - tip, chain_dir);
		float c = dot(p - tip, chain_across);
		if (s >= 0.0 && s <= chain_end + 1.0 && abs(c) <= 2.5) {
			float k = floor(s / link);
			float u = s - (k + 0.5) * link;
			float half_len = link * 0.5 + 0.5;
			if (mod(k, 2.0) < 1.0) {
				float e = (u * u) / (half_len * half_len) + (c * c) / 4.0;
				float hole = (u * u) / max((half_len - 2.0) * (half_len - 2.0), 0.25) + c * c / 0.36;
				if (e <= 1.0 && hole > 1.0) {
					colour = vec4(e > 0.5 ? OUTLINE : STONE_LIGHT, 1.0);
					drawn = true;
				}
			} else if (abs(c) <= 1.5 && abs(u) <= half_len) {
				colour = vec4(abs(c) > 0.75 ? OUTLINE : STONE_BASE, 1.0);
				drawn = true;
			}
			if (drawn) {
				colour.rgb = mix(colour.rgb, first, clamp(1.0 - flail * 1.6, 0.0, 1.0));
			}
		}
	}
	if (!drawn) {
		// Its light round the ball, the same few pixels at any size.
		float off = max(r - radius - spike * 0.5, 0.0);
		float near = falloff(off, 8.0) * flail * step(1.0, radius);
		colour = vec4(first * near * (0.25 + flail_glow) * glow_strength, 0.0);
	}
	// Premultiplied: faded as a whole.
	COLOR = colour * fade;
}
