// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;

// Freeze: the whole body in a block of clear, cut ice. It grows up from the foot; a glint runs over
// it; it cracks as it is struck and as it runs out, and bursts into shards that fall and slide.

#include "res://gameplay/feel/status_look.gdshaderinc"

void vertex() {
	STATUS_ROW
}

const int PLANES = 8;
const int SHARDS = 14;
const int CRACKS = 5;

void fragment() {
	Body b = STATUS_BODY;
	vec2 low = min(b.tail, b.head) - vec2(b.radius * 1.45 + 3.0 * b.k, 5.0 * b.k);
	vec2 high = max(b.tail, b.head) + vec2(b.radius * 1.45 + 3.0 * b.k, 3.0 * b.k);
	vec2 middle = (low + high) * 0.5;
	vec2 reach = (high - low) * 0.5;
	vec4 drawn = vec4(0.0);
	if (b.gone <= 0.0) {
		// Up from the foot, a little too far, and back.
		float grown = b.shown < 1.0 ? 1.0 - pow(1.0 - b.shown, 3.0) + 0.12 * sin(3.1416 * b.shown) : 1.0;
		vec2 p = b.p - middle;
		p.y = reach.y - (reach.y - p.y) / max(grown, 0.02);
		// Cut by eight planes, each a little off: `inside` how deep it is, `face` whose facet it is.
		float inside = 1000.0;
		float second = 1000.0;
		vec2 face = vec2(0.0);
		for (int i = 0; i < PLANES; i++) {
			float turn = (float(i) + (hash1(float(i) + b.seed * 17.0) - 0.5) * 0.3) * 0.7854;
			vec2 n = vec2(cos(turn), sin(turn));
			float far = abs(n.x) * reach.x + abs(n.y) * reach.y - (i % 2 == 1 ? min(reach.x, reach.y) * (0.42 + 0.16 * hash1(float(i) + b.seed * 5.0)) : 0.0);
			float deep = far - dot(p, n);
			if (deep < inside) {
				second = inside;
				inside = deep;
				face = n;
			} else if (deep < second) {
				second = deep;
			}
		}
		if (inside > 0.0) {
			float bevel = 4.2 * b.k;
			float light = dot(face, vec2(-0.55, -0.83));
			if (inside < 0.55) {
				drawn = solid(light > 0.1 ? WHITE_HOT : shades[0], 1.0);
			} else if (inside < bevel) {
				// A facet, by how it stands to the light; a line where two meet.
				drawn = solid(light > 0.45 ? WHITE_HOT : (light > -0.2 ? shades[2] : (light > -0.7 ? shades[1] : shades[0])), light > 0.45 ? 0.72 : 0.6);
				if (second - inside < 0.5) {
					drawn = solid(shades[2], 0.9);
				}
			} else {
				// The front of it, clear: the body is seen through it.
				drawn = solid(shades[1], 0.24);
				if (inside < bevel + 0.55) {
					drawn = solid(light > -0.2 ? WHITE_HOT : shades[1], 0.85);
				}
				float slant = p.x + p.y * 0.55;
				float band = mod(slant + b.seed * 40.0, 23.0 * b.k);
				if (band < 1.4 * b.k || (band > 2.6 * b.k && band < 3.2 * b.k)) {
					drawn = lay(drawn, solid(WHITE_HOT, 0.3));
				}
				// Air caught in it.
				vec2 cell = floor(p / 6.0);
				vec2 in_cell = mod(p, 6.0) - 1.0 - 4.0 * vec2(hash2(cell + b.seed), hash2(cell + 5.0));
				if (hash2(cell + 9.0) > 0.78 && length(in_cell) < 0.8) {
					drawn = solid(WHITE_HOT, 0.8);
				}
			}
			// The glint.
			float sweep = mod(sim_time * 60.0 + b.seed * 300.0, 150.0) - 40.0;
			float glint = abs(p.x + p.y * 0.55 - sweep);
			if (glint < 1.8 * b.k) {
				drawn = lay(drawn, solid(WHITE_HOT, 0.55));
			}
			// Cracks from where it is weakest: longer the less of it is left, and as it is struck.
			float broken = max(1.0 - b.left * 1.5, b.hit * 0.55);
			vec2 q = p - reach * vec2(0.25 * (b.seed - 0.5), 0.1);
			for (int i = 0; i < CRACKS && broken > 0.0; i++) {
				float turn = (float(i) + 0.7 * hash1(float(i) + b.seed * 23.0)) * 6.2832 / float(CRACKS);
				vec2 way = vec2(cos(turn), sin(turn));
				float along = dot(q, way);
				float off = dot(q, vec2(-way.y, way.x)) + (noise2(vec2(along * 0.33, float(i) * 9.0 + b.seed * 30.0)) - 0.5) * 9.0 * b.k * min(along * 0.12, 1.0);
				float far = broken * length(reach) * (0.7 + 0.5 * hash1(float(i) + 2.0));
				if (along > 0.0 && along < far) {
					if (abs(off) < mix(0.9, 0.4, along / far)) {
						drawn = solid(WHITE_HOT, 1.0);
					} else if (off > 0.0 && off < 1.5) {
						drawn = lay(drawn, solid(shades[0], 0.7));
					}
				}
			}
		}
	} else {
		// It bursts: shards thrown out, down onto the floor, and sliding to rest.
		float t = b.gone;
		float floor_y = high.y - 1.0;
		for (int i = 0; i < SHARDS; i++) {
			float n = float(i) + b.seed * 41.0;
			vec2 from = vec2((fract(float(i) * 0.618 + b.seed) - 0.5) * 1.8, (float(i) + 0.5) / float(SHARDS) * 1.8 - 0.9) * reach + middle;
			vec2 fling = vec2((from.x - middle.x) / reach.x * 30.0 + (hash1(n + 1.0) - 0.5) * 34.0, 0.0) * sqrt(b.k);
			// Down by its own weight; then it only slides.
			float rest_y = floor_y + (hash1(n + 2.0) - 0.4) * 9.0;
			float fall = min(t * 2.1, 1.0);
			vec2 at = from + vec2(fling.x * (1.0 - pow(1.0 - t, 2.5)), 0.0);
			at.y = mix(from.y, rest_y, fall * fall) - sin(fall * 3.1416) * (4.0 + 7.0 * hash1(n + 3.0));
			float turn = n * 2.4 + (hash1(n + 4.0) - 0.5) * 9.0 * fall;
			vec2 p = b.p - at;
			p = vec2(p.x * cos(turn) + p.y * sin(turn), p.y * cos(turn) - p.x * sin(turn));
			float big = (2.6 + 3.4 * hash1(n + 5.0)) * b.k * (1.0 - smoothstep(0.7, 1.0, t));
			// A long, crooked triangle.
			float inside = min(p.y + big * 0.55, min(dot(p, vec2(-0.93, -0.37)), dot(p, vec2(0.86, -0.5))) + big * 0.6);
			if (inside > 0.0) {
				drawn = inside < 0.6 ? solid(p.x < 0.0 ? WHITE_HOT : shades[1], 1.0) : solid(p.x < 0.0 ? shades[2] : shades[1], 0.8);
			}
		}
		// The blow of it: a flash that opens and is gone.
		float ring = length((b.p - middle) / reach);
		float front = t * 5.0;
		drawn.rgb += shades[2] * max(1.0 - front, 0.0) * 0.8 * clamp(1.3 - ring, 0.0, 1.0);
	}
	COLOR = drawn;
}
