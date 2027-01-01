// SPDX-License-Identifier: GPL-3.0-or-later
// What makes a flame look like one, whatever burns: its grain, which streams up and tears, and its
// colours by heat. Who draws it says where it can reach (`heat`: 1 at what feeds it, 0 where it ends)
// and takes `flame_at` of that and the grain: there is flame where it is over 0.
#ifndef FLAME_INC
#define FLAME_INC

#include "res://gameplay/feel/value_noise.gdshaderinc"

const vec3 FLAME_WHITE = vec3(0.957, 0.945, 0.918);

// The grain at `p` (px, y down), `rise` px over what feeds the fire, at `t` seconds: noise drawn out
// upward that streams up, bent by a slower one, more the higher it is. 0 to 1, about a half. `own`: a
// fire's own; `k`: how big its shapes are drawn.
float flame_grain(vec2 p, float rise, float t, float own, float k) {
	vec2 q = vec2(p.x, p.y - rise * 0.25) / k;
	float bend = noise2(vec2(q.x * 0.09 + own * 31.0, q.y * 0.075 + t * 3.1)) - 0.5;
	q.x += bend * (4.0 + rise * 0.55 / k);
	float big = noise2(vec2(q.x * 0.21 + own * 57.0, q.y * 0.10 + t * 5.0));
	float fine = noise2(vec2(q.x * 0.43 - own * 23.0, q.y * 0.19 + t * 9.5));
	return big * 0.66 + fine * 0.34;
}

// How much flame there is; it dies out before the end of its reach, so it never ends in a cut.
float flame_at(float heat, float grain) {
	return heat * 0.95 + (grain - 0.5) * 1.9 - 0.34 - 0.5 * (1.0 - smoothstep(0.0, 0.12, heat));
}

// How hot that is: hottest low and inside, cooling as it climbs.
float flame_heat(float flame, float heat) {
	return flame * 0.8 + heat * 0.34 - 0.12;
}

// The colour of it, premultiplied: whole shades of the fire's `shadow`, `base` and `light`, the palest
// (`spark`) and white; its coolest edge is a little seen through.
vec4 flame_shade(float heat, vec3 shadow, vec3 base, vec3 light, vec3 spark) {
	vec3 shade = heat > 0.86 ? FLAME_WHITE : (heat > 0.55 ? spark : (heat > 0.33 ? light : (heat > 0.13 ? base : shadow)));
	float alpha = heat > 0.13 ? 1.0 : 0.85;
	return vec4(shade * alpha, alpha);
}

#endif
