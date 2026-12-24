// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;

// Chill's floor: hoarfrost grown out from the foot, six feathered arms, longer the stronger it is.

#include "res://gameplay/feel/status_look.gdshaderinc"

void vertex() {
	STATUS_ROW
}

void fragment() {
	Body b = STATUS_FLOOR;
	float shown = smoothstep(0.0, 1.0, b.shown) * (1.0 - b.gone) * mix(0.5, 1.0, smoothstep(0.0, 0.6, b.left));
	float reach = (b.radius + mix(4.0, 13.0, b.strength) * b.k) * shown;
	float r = length(b.p);
	if (r > reach + 1.0) {
		discard;
	}
	float turn = atan(b.p.y, b.p.x) + b.seed * 6.0;
	float arm = mod(turn, 1.0472) - 0.5236;
	vec2 q = vec2(cos(arm), abs(sin(arm))) * r;
	float along = q.x / max(reach, 0.01);
	// The arm, and the barbs off it, slanting outward.
	bool on = q.y < 0.7 && along < 1.0;
	float barb = mod(q.x - q.y * 0.9, 4.2 * b.k);
	on = on || (barb < 0.8 && along < 0.95 && q.y < (1.0 - along) * reach * 0.42 + 0.6);
	float rime = noise2(b.p * 0.4 + b.seed * 20.0);
	float veil = r < reach * (0.55 + 0.45 * rime) ? 0.16 : 0.0;
	COLOR = on ? solid(mix(shades[2], shades[1], smoothstep(0.4, 1.0, along)), 0.85) : solid(shades[2], veil);
}
