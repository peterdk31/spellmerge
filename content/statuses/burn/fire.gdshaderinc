// SPDX-License-Identifier: GPL-3.0-or-later
// Fire fed by a body, shared by the looks tried.
#include "res://gameplay/feel/status_front.gdshaderinc"

// Where a pixel is in the fire of a body: how far over what feeds it (px, up the screen), how far
// aside of it (px, to its right), and whether it is on the body.
struct Fed {
	float rise;
	float aside;
	float under; // how far under it (px)
	float inside; // px in from the body's edge (0: outside)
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
	float along = dot(b.p - b.tail, b.up);
	f.inside = max(min(edge - abs(out_by), b.tall - along), 0.0);
	return f;
}

// How hot the fire can be at a pixel fed as `f` says, `tall` high and `wide` at its foot: 1 on the
// body, 0 where it can no longer reach. Blown aside by `sway` px at its top.
float reach_of(Fed f, float tall, float wide, float sway) {
	float up = f.rise / tall;
	float x = f.aside - sway * up * up;
	return 1.0 - up - (abs(x) + f.under * 2.5) / (wide * (1.0 - 0.45 * min(up, 1.0)));
}

// The fire's own grain: noise drawn out upward that streams up faster the higher it is, bent by a
// slower one. 0 to 1, about a half.
float streams(vec2 p, float rise, float t, float seed, float k) {
	vec2 q = vec2(p.x, p.y - rise * 0.25) / k;
	float bend = noise2(vec2(q.x * 0.09 + seed * 31.0, q.y * 0.075 + t * 3.1)) - 0.5;
	q.x += bend * (4.0 + rise * 0.55 / k);
	float big = noise2(vec2(q.x * 0.21 + seed * 57.0, q.y * 0.10 + t * 5.0));
	float fine = noise2(vec2(q.x * 0.43 - seed * 23.0, q.y * 0.19 + t * 9.5));
	return big * 0.66 + fine * 0.34;
}

// How strongly it burns as it comes, holds, runs out and goes.
float burning(Body b) {
	return smoothstep(0.0, 1.0, b.shown) * mix(0.5, 1.0, smoothstep(0.0, 0.5, b.left)) * (1.0 - b.gone);
}
