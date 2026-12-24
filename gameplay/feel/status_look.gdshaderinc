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

// Feel's clock (s), how much detail there is time for (1 all, down to 0 in a crowd), and the shades
// of the look's two materials: shadow, base, light, then the second's.
uniform float sim_time = 0.0;
uniform float detail : hint_range(0.0, 1.0) = 1.0;
uniform vec3 shades[6];

const vec3 WHITE_HOT = vec3(0.957, 0.945, 0.918);
const vec3 OUTLINE = vec3(0.078, 0.071, 0.122);

varying vec2 s_at;
varying flat vec4 s_line;
varying flat vec4 s_row;

// (A canvas shader's varyings are set in its own stages only, so this is a macro.)
#define STATUS_ROW \
	s_at = VERTEX - MODEL_MATRIX[3].xy; \
	s_line = INSTANCE_CUSTOM; \
	s_row = COLOR;
#define STATUS_BODY status_body(s_at, s_line, s_row)

struct Body {
	vec2 p; // this pixel, from the row's middle (px, y down)
	vec2 tail; // the body's line, from its foot to its head
	vec2 head;
	float radius; // half its width
	float face; // how far along its line its eyes are
	float k; // how much bigger than a common staff's its things are drawn
	float seed; // 0 to 1, a body's own
	float lean; // -1 to 1: what is loose on it trails this way
	float shown; // 0 to 1 as it comes
	float gone; // 0 to 1 as it goes
	float hit; // 1 as it is struck, down to 0
	float strength; // 0 to 1
	float left; // 1, down to 0 as it runs out
};

Body status_body(vec2 at, vec4 line, vec4 row) {
	Body b;
	b.p = art_centre(at);
	b.tail = line.xy;
	b.head = line.zw;
	b.radius = floor(row.x / 16.0);
	b.face = mod(row.x, 16.0) / 15.0;
	b.k = clamp(sqrt(max(distance(b.tail, b.head), b.radius * 2.0) / 34.0), 0.85, 2.6);
	b.seed = floor(row.y / 64.0) / 32.0;
	b.lean = mod(row.y, 64.0) / 31.5 - 1.0;
	float phase = floor(row.z / 32.0) / 31.0;
	b.shown = min(phase, 1.0);
	b.gone = max(phase - 1.0, 0.0);
	b.hit = mod(row.z, 32.0) / 31.0;
	b.strength = floor(row.w / 64.0) / 31.0;
	b.left = mod(row.w, 64.0) / 63.0;
	return b;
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

// How clear of the body's eyes `at` on it is: 0 on them, 1 past them. What would hide them keeps off.
float off_face(Body b, vec2 at) {
	return smoothstep(5.0, 8.0, distance(at, mix(b.tail, b.head, b.face)) / b.k);
}

// `over` drawn on `under`, both premultiplied.
vec4 lay(vec4 under, vec4 over) {
	return over + under * (1.0 - over.a);
}

vec4 solid(vec3 colour, float alpha) {
	return vec4(colour * alpha, alpha);
}

#endif
