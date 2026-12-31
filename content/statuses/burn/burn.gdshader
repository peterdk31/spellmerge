// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;

// Burn: the body itself on fire (the owner's pick of 2026-12-31). One sheet of flame fed by all of the
// body, streaming up it, joining over its crown and tearing off above; pale and hot near the body, red
// at its tips, trailing behind a body that moves. A bigger body has more of it; a stronger burn a
// taller one; it sinks as it dies.

#include "res://gameplay/feel/status_front.gdshaderinc"
#include "res://gameplay/feel/flame.gdshaderinc"

void vertex() {
	STATUS_ROW
	STATUS_BEHIND
}

// Where a pixel lies in the fire, from the place of the body that feeds it (px).
struct Fed {
	float rise; // how far over it
	float aside; // to its right
	float under; // how far under it
	float inside; // how far in from the body's edge (0: outside)
};

// From the point `t` of the way up the body.
Fed fed_from(Body b, float t) {
	vec2 off = b.p - mix(b.tail, b.head, t);
	float out_by = dot(off, b.across);
	float edge = edge_at(b, t, out_by);
	float beyond = max(abs(out_by) - edge, 0.0);
	vec2 rest = b.across * sign(out_by) * beyond + b.up * dot(off, b.up);
	Fed f;
	f.rise = max(-rest.y, 0.0);
	f.aside = rest.x;
	f.under = max(rest.y, 0.0);
	f.inside = max(min(edge - abs(out_by), b.tall - dot(b.p - b.tail, b.up)), 0.0);
	return f;
}

// How hot it can be there, in a fire `tall` high and `wide` at its foot, blown aside by `sway` px at
// its top: 1 on the body, 0 where it no longer reaches.
float reach_of(Fed f, float tall, float wide, float sway) {
	float up = f.rise / tall;
	float x = f.aside - sway * up * up;
	return 1.0 - up - (abs(x) + f.under * 2.5) / (wide * (1.0 - 0.45 * min(up, 1.0)));
}

void fragment() {
	Body b = STATUS_BODY;
	float alive = smoothstep(0.0, 1.0, b.shown) * mix(0.5, 1.0, smoothstep(0.0, 0.5, b.left)) * (1.0 - b.gone);
	float size = max(mix(1.0, b.k, 0.8) * mix(0.8, 1.15, b.strength) * mix(1.0, 0.6, b.small) * alive, 0.01);
	float tall = 28.0 * size;
	float wide = 6.5 * size;
	float sway = b.lean * tall * 0.9;
	// It is fed from the nearest place of the body, from its upper end, and from right under (a body
	// that leans or flies lying down burns all along it).
	vec2 way = b.head - b.tail;
	float t_near = clamp(dot(b.p - b.tail, way) / (b.tall * b.tall), 0.0, 1.0);
	float t_under = abs(way.x) > 1.0 ? clamp((b.p.x - b.tail.x) / way.x, 0.0, 1.0) : t_near;
	Fed near = fed_from(b, t_near);
	Fed top = fed_from(b, way.y < 0.0 ? 1.0 : 0.0);
	Fed under = fed_from(b, t_under);
	near.aside -= b.lean * 2.5 * size * min(abs(near.aside), 1.0);
	float crown = wide * mix(1.0, 1.25, abs(b.up.y));
	float heat = max(reach_of(near, tall, wide, sway), max(reach_of(top, tall, crown, sway), reach_of(under, tall, wide, sway)));
	float clear = off_eyes(b, b.p);
	vec4 drawn = vec4(0.0);
	if (heat > 0.0 && alive > 0.02) {
		// (Skewed, so what licks out at its sides points up.)
		float grain = flame_grain(b.p + vec2(0.0, abs(near.aside) * 1.6), min(top.rise, tall), sim_time, b.seed, sqrt(size));
		// Over the body only its strongest licks, so what burns stays seen; and it thins out round the eyes.
		float flame = flame_at(heat, grain) - smoothstep(0.0, 3.0, near.inside) * 0.68 - (1.0 - clear) * 0.92;
		// It starts and ends as small red licks, never as a pale line round the body.
		float hot = flame_heat(flame, heat) - 0.45 * (1.0 - alive);
		if (flame > 0.35 * (1.0 - alive)) {
			drawn = flame_colour(hot, shades[0], shades[1], shades[2], shades[5]);
		}
	}
	// Its light on what is round it.
	drawn.rgb += shades[1] * 0.22 * alive * clear * pow(clamp(heat * 0.6 + 0.35, 0.0, 1.0), 2.0) * (1.0 - drawn.a);
	COLOR = eyes_clear(b, drawn);
	COLOR *= tops_shown();
}
