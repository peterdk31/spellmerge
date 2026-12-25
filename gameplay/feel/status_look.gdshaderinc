// SPDX-License-Identifier: GPL-3.0-or-later
// What every status look's shader (content/statuses/<id>/) is handed and shares: gameplay/feel/
// status_looks.gd writes a row a body, this unpacks it. A shader says `STATUS_ROW` in its vertex
// stage, is drawn with `world_vertex_coords`, says `Body b = STATUS_BODY;` in its fragment stage, and draws in the body's own pixels.
//
// It is drawn on the art's own pixels (two a world pixel), counted from the body, so a pattern keeps
// its shape as the body moves. Its result is premultiplied: colour with no alpha is light.
#ifndef STATUS_LOOK_INC
#define STATUS_LOOK_INC

#include "res://core/display/art_detail.gdshaderinc"

// Feel's clock (s), how much detail there is time for (1 all, down to 0 in a crowd), the shades of the
// look's two materials (shadow, base, light, then the second's), the bodies' outlines
// (gameplay/feel/body_outlines.gd: a row a kind), and how far over and under the body the look is drawn.
uniform float sim_time = 0.0;
uniform float detail : hint_range(0.0, 1.0) = 1.0;
uniform vec3 shades[6];
uniform sampler2D outlines : filter_linear, repeat_disable;
uniform vec2 past = vec2(0.0);

const vec3 WHITE_HOT = vec3(0.957, 0.945, 0.918);
const vec3 OUTLINE = vec3(0.078, 0.071, 0.122);
// The outlines' texture: its bands, a texel after them, and its rows.
const float BANDS = 16.0;
const float KINDS = 128.0;

varying vec2 s_at;
varying flat vec4 s_line;
varying flat vec4 s_row;
varying flat vec2 s_wide;

// (A canvas shader's varyings are set in its own stages only, so this is a macro.)
#define STATUS_ROW \
	s_at = VERTEX - MODEL_MATRIX[3].xy; \
	s_line = INSTANCE_CUSTOM; \
	s_row = COLOR; \
	s_wide = texelFetch(outlines, ivec2(int(BANDS), int(COLOR.x / 16.0)), 0).rg;
// What a `front` is drawn on, from the middle of the body's line, and what a `floor` is, from its feet.
#define STATUS_BODY status_front(s_at, s_line, s_row, s_wide)
#define STATUS_FLOOR status_floor(s_at, s_line, s_row, s_wide)

// How much bigger than a common staff's the things on a body `tall` and `radius` wide are drawn.
float scale_of(float tall, float radius) {
	return clamp(sqrt(max(tall, radius * 2.0) / 34.0), 0.85, 2.6);
}

struct Body {
	vec2 p; // this pixel (px, y down)
	vec2 tail; // the body's line, from its foot to its head
	vec2 head;
	vec2 up; // the way it goes, and across it, to its right
	vec2 across;
	float tall; // how long it is
	float radius; // half its common width, and its widest
	float widest;
	float kind; // its row of the outlines
	vec2 eyes; // the middle of its eyes, and half their box (0: none; a floor is not told)
	vec2 eye_half;
	float ground; // the floor under it (y)
	float k; // how much bigger than a common staff's its things are drawn
	float seed; // 0 to 1, a body's own
	float lean; // -1 to 1: what is loose on it trails this way
	float shown; // 0 to 1 as it comes
	float gone; // 0 to 1 as it goes
	float hit; // 1 as it is struck, down to 0
	float small; // 1: in its smallest form, a stronger one being on the same body
	float strength; // 0 to 1
	float left; // 1, down to 0 as it runs out
};

Body status_body(vec2 tail, vec2 head, vec4 row, vec2 wide) {
	Body b;
	b.tail = tail;
	b.head = head;
	b.tall = max(distance(tail, head), 1.0);
	b.up = (head - tail) / b.tall;
	b.across = vec2(-b.up.y, b.up.x);
	b.kind = floor(row.x / 16.0);
	b.radius = max(wide.x * b.tall, 3.0);
	b.widest = wide.y * b.tall;
	b.eyes = vec2(0.0);
	b.eye_half = vec2(0.0);
	b.ground = 0.0;
	b.k = scale_of(b.tall, b.radius);
	b.seed = mod(floor(row.y / 64.0), 16.0) / 16.0;
	b.lean = mod(row.y, 64.0) / 31.5 - 1.0;
	float phase = floor(row.z / 32.0) / 31.0;
	b.shown = min(phase, 1.0);
	b.gone = max(phase - 1.0, 0.0);
	b.hit = floor(mod(row.z, 32.0) / 8.0) / 3.0;
	b.small = mod(row.z, 8.0) / 7.0;
	b.strength = floor(row.w / 64.0) / 31.0;
	b.left = mod(row.w, 64.0) / 63.0;
	return b;
}

Body status_front(vec2 at, vec4 line, vec4 row, vec2 widths) {
	Body b = status_body(line.xy * -0.5, line.xy * 0.5, row, widths);
	float drop = mod(line.z, 16.0) * 2.0;
	b.p = art_centre(at + vec2(0.0, (drop + (past.y - past.x) * b.k) * 0.5));
	b.ground = abs(line.y) * 0.5 + drop;
	float wide = mod(row.x, 16.0) * 2.0;
	b.eyes = vec2(floor(line.z / 16.0) - 64.0, line.w);
	b.eye_half = wide > 0.0 ? vec2(wide + 1.5, wide * 0.5 + 3.0) : vec2(0.0);
	return b;
}

Body status_floor(vec2 at, vec4 line, vec4 row, vec2 widths) {
	Body b = status_body(line.xy, line.zw, row, widths);
	b.p = art_centre(at);
	return b;
}

// How far the body reaches from its line at `u` of the way up it, to its right (`side` 1) or left (-1).
float edge_at(Body b, float u, float side) {
	vec2 reach = textureLod(outlines, vec2((0.5 + clamp(u, 0.0, 1.0) * (BANDS - 1.0)) / (BANDS + 1.0), (b.kind + 0.5) / KINDS), 0.0).rg;
	return (side > 0.0 ? reach.x : reach.y) * b.tall;
}

// The point `u` of the way up the body, `out_to` of the way from its line to its edge (below 0: its left).
vec2 on_body(Body b, float u, float out_to) {
	return b.tail + b.up * b.tall * u + b.across * edge_at(b, u, out_to) * out_to;
}

float hash1(float n) {
	return fract(sin(n * 12.9898 + 4.137) * 4375.5453);
}

float hash2(vec2 v) {
	return fract(sin(dot(v, vec2(12.9898, 78.233))) * 4375.5453);
}

float noise2(vec2 v) {
	vec2 i = floor(v);
	vec2 f = fract(v);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

// How far `p` is from the line `a` to `b`; `t` how far along it the nearest point is.
float line_distance(vec2 p, vec2 a, vec2 b, out float t) {
	vec2 way = b - a;
	t = clamp(dot(p - a, way) / max(dot(way, way), 0.001), 0.0, 1.0);
	return distance(p, a + way * t);
}

// How clear of the body's eyes `at` is: 0 at their box, 1 well past it. What would hide them keeps off.
float off_eyes(Body b, vec2 at) {
	return b.eye_half.x <= 0.0 ? 1.0 : smoothstep(0.0, 4.0 * b.k, length(max(abs(at - b.eyes) - b.eye_half, vec2(0.0))));
}

// Whether `p` is within `aside` of the body's sides at `u` of the way up it, no more than `over` above it
// and `under` below: asked first, so a pixel works out only the things near it.
bool near_body(Body b, vec2 p, float u, float aside, float over, float under) {
	vec2 off = p - b.tail - b.up * b.tall * u;
	return abs(off.x) < b.widest * abs(b.across.x) + aside && -off.y < b.widest * abs(b.across.y) + over && off.y < b.widest * abs(b.across.y) + under;
}

// `drawn`, and nothing of it over the body's eyes: the last a `front` that is not see-through does.
vec4 eyes_clear(Body b, vec4 drawn) {
	vec2 past_them = abs(b.p - b.eyes) - b.eye_half;
	return b.eye_half.x > 0.0 && max(past_them.x, past_them.y) < 0.0 ? vec4(0.0) : drawn;
}

// `over` drawn on `under`, both premultiplied.
vec4 lay(vec4 under, vec4 over) {
	return over + under * (1.0 - over.a);
}

vec4 solid(vec3 colour, float alpha) {
	return vec4(colour * alpha, alpha);
}

#endif
