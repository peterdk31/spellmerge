// SPDX-License-Identifier: GPL-3.0-or-later
// A flail's ball and chain on a staff: the staff_flail.gdshader node's and the stand-ins' ghost batch's
// (staff_ghost.gdshader) one drawing, so a form looks the same wherever it is drawn. Its shape is
// uniforms set from its script's constants; what changes as it plays is the function's arguments.
// Included after `shot_palette.gdshaderinc`.

#ifndef STAFF_DETAIL_SET
#define STAFF_DETAIL_SET
// Art pixels a world unit (the 2x detail).
const float STAFF_DETAIL = 2.0;
#endif
// Spikes round the ball.
const float FLAIL_SPIKES = 6.0;
// The ball at size 1 (StaffFlail's HEAD_RADIUS, SPIKE_LONG, LINK_LONG: its shape lives there, so
// where it strikes and what is drawn are one): its radius, its spikes' length and a link's length.
uniform float head_radius = 4.0;
uniform float spike_long = 2.0;
uniform float link_long = 3.5;


// The pixel `f_at` (world units from the grip, in the staff's frame) of the form: its colour,
// premultiplied (its pixels opaque, its light added), before any fade.
vec4 staff_flail_colour(vec2 f_at, float f_amount, float f_size, vec2 f_dir, float f_reach, vec2 f_head, vec3 f_glow_color, float f_glow, float f_strength, vec4 f_inf0, vec4 f_inf1, int f_count) {
	// Art pixels, from the grip.
	vec2 p = floor(f_at * STAFF_DETAIL) + 0.5;
	vec2 dir = f_dir;
	float grow = clamp(f_amount * 1.25, 0.0, 1.0);
	vec2 tip = dir * f_reach * STAFF_DETAIL;
	vec2 head = f_head * STAFF_DETAIL;
	float radius = floor(head_radius * f_size * STAFF_DETAIL * grow + 0.5);
	float spike = floor(spike_long * f_size * STAFF_DETAIL * grow + 0.5);
	float link = max(floor(link_long * f_size * STAFF_DETAIL + 0.5), 4.0);
	vec3 first = f_count > 0 ? f_inf0.rgb : f_glow_color;
	vec3 second = f_count > 1 ? f_inf1.rgb : first;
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
		float a = atan(dot(q, chain_across), dot(q, chain_dir)) + 3.14159265 / FLAIL_SPIKES;
		float slot = 6.28318531 / FLAIL_SPIKES;
		float off = a - slot * floor(a / slot + 0.5);
		float side = abs(sin(off)) * r;
		float out_t = clamp((r - radius) / max(spike, 1.0), 0.0, 1.0);
		bool in_ball = r <= radius + 0.5;
		bool in_spike = !in_ball && spike >= 1.0 && r <= radius + spike + 0.5 && side <= mix(1.6, 0.4, out_t) * f_size;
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
			rgb = mix(rgb, first, clamp(1.0 - f_amount * 1.6, 0.0, 1.0));
			colour = vec4(rgb, 1.0);
			drawn = true;
		} else if (in_spike) {
			bool edge = side > mix(1.6, 0.4, out_t) * f_size - 0.9 || r > radius + spike - 0.5;
			float lit = dot(q / max(r, 0.001), vec2(-0.7071, -0.7071));
			vec3 rgb = edge ? OUTLINE : (lit > 0.0 ? BONE_LIGHT : BONE_SHADOW);
			rgb = mix(rgb, first, clamp(1.0 - f_amount * 1.6, 0.0, 1.0));
			colour = vec4(rgb, 1.0);
			drawn = true;
		}
	}
	if (!drawn) {
		// The collar on the staff's tip, where the chain is made fast.
		float along_tip = dot(p, dir) - f_reach * STAFF_DETAIL;
		float across_tip = abs(dot(p, vec2(-dir.y, dir.x)));
		float collar = floor(2.5 * f_size * STAFF_DETAIL * grow + 0.5);
		float collar_wide = floor(1.5 * f_size * STAFF_DETAIL * grow + 0.5);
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
				colour.rgb = mix(colour.rgb, first, clamp(1.0 - f_amount * 1.6, 0.0, 1.0));
			}
		}
	}
	if (!drawn) {
		// Its light round the ball, the same few pixels at any size.
		float off = max(r - radius - spike * 0.5, 0.0);
		float near = falloff(off, 8.0) * f_amount * step(1.0, radius);
		colour = vec4(first * near * (0.25 + f_glow) * f_strength, 0.0);
	}
	return colour;
}
