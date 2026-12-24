// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;

// Freeze: the whole body in a rough block of ice, frozen to the floor. Its sides are uneven, broad at the
// foot with lumps round it, its faces broken and cloudy with air caught in them, snow on its top. It grows
// up from the foot; a glint runs over it; it lights up as it is struck, cracks as it runs out and bursts into
// shards that fall and slide. The body is seen through it, its eyes too.

#include "res://gameplay/feel/status_front.gdshaderinc"

void vertex() {
	STATUS_ROW
	STATUS_BEHIND
}

const int SHARDS = 14;
const int CRACKS = 5;
const int LUMPS = 7;

// A broken line from 0 to 1, a new slope every whole `x`.
float broken_line(float x, float which) {
	float i = floor(x);
	return mix(hash1(i * 3.1 + which), hash1(i * 3.1 + 3.1 + which), x - i);
}

void fragment() {
	Body b = STATUS_BODY;
	// The block: round all of the body and down to the floor, never a flat plate.
	// (Its length and its breadth, as they lie: the greater, and some of the other: close round one that leans.)
	vec2 lies = vec2(abs(b.up.x) * b.tall * 0.5, b.widest * abs(b.up.y));
	float wide = max(lies.x, lies.y) + 0.45 * min(lies.x, lies.y) + 2.0 * b.k;
	float foot = b.ground + 1.5 * b.k;
	float top = min(-abs(b.up.y) * b.tall * 0.5 - b.widest * abs(b.up.x) - 5.0 * b.k, foot - 1.3 * wide);
	float high = foot - top;
	vec2 middle = vec2(0.0, (top + foot) * 0.5);
	vec2 reach = vec2(wide, high * 0.5);
	vec4 drawn = vec4(0.0);
	if (b.gone <= 0.0) {
		// Up from the foot, a little too far, and back.
		float grown = b.shown < 1.0 ? 1.0 - pow(1.0 - b.shown, 3.0) + 0.12 * sin(3.1416 * b.shown) : 1.0;
		vec2 p = vec2(b.p.x, foot - (foot - b.p.y) / max(grown, 0.02));
		float h = clamp((foot - p.y) / high, 0.0, 1.0);
		float side = p.x < 0.0 ? 0.0 : 50.0;
		float rough = broken_line(h * 4.3 + b.seed * 9.0, side + b.seed * 70.0);
		float half_wide = wide + (2.5 - 5.0 * rough) * b.k + 2.5 * b.k * (1.0 - smoothstep(0.0, 0.2, h));
		half_wide -= max(h - 0.78, 0.0) / 0.22 * wide * mix(0.18, 0.42, hash1(side + b.seed * 13.0));
		float crown = top + 5.0 * b.k * broken_line(p.x / wide * 1.6 + 5.0, b.seed * 90.0);
		float from_side = half_wide - abs(p.x);
		float from_top = p.y - crown;
		float inside = min(min(from_side, from_top), foot + 1.5 * b.k * (1.0 - p.x * p.x / (half_wide * half_wide)) - p.y);
		if (inside > 0.0) {
			bool lit = p.x < 0.0;
			// Its faces: a few broad, crooked ones, each its own tone.
			vec2 q = p / (15.0 * b.k) + b.seed * 30.0;
			vec2 cell = floor(q);
			float near = 9.0;
			float second = 9.0;
			float tone = 0.0;
			for (int y = -1; y <= 1; y++) {
				for (int x = -1; x <= 1; x++) {
					vec2 at = cell + vec2(float(x), float(y));
					float d = distance(q, at + 0.15 + 0.7 * vec2(hash2(at), hash2(at + 7.0)));
					if (d < near) {
						second = near;
						near = d;
						tone = hash2(at + 3.0);
					} else if (d < second) {
						second = d;
					}
				}
			}
			drawn = tone > 0.66 ? solid(shades[2], 0.26) : (tone > 0.33 ? solid(shades[1], 0.26) : solid(shades[0], 0.3));
			if (second - near < 0.05 && tone > 0.3) {
				drawn = solid(shades[2], 0.42);
			}
			float clear = off_eyes(b, p);
			// Clouded, in patches.
			float cloud = 0.65 * noise2(p * 0.12 + b.seed * 60.0) + 0.35 * noise2(p * 0.3 + b.seed * 20.0) + 0.12 * (1.0 - h);
			if (cloud * clear > 0.56) {
				drawn = lay(drawn, solid(WHITE_HOT, cloud > 0.66 ? 0.42 : 0.24));
			}
			// Clearest where its eyes are.
			drawn *= mix(0.2, 1.0, clear);
			// Its thick edges: light on the lit side, deep on the other, of no even width.
			float rim = (1.8 + 4.6 * broken_line(h * 6.1 + b.seed * 5.0, side + 9.0)) * b.k;
			if (from_side < rim) {
				drawn = lit ? solid(mix(shades[2], WHITE_HOT, 0.35), 0.62) : solid(from_side < rim * 0.45 ? shades[0] : shades[1], 0.62);
			}
			// Air caught in it: small rings.
			vec2 room = floor(p / 8.0 + vec2(0.0, 0.5 * mod(floor(p.x / 8.0), 2.0)));
			vec2 in_room = mod(p + vec2(0.0, 4.0 * mod(floor(p.x / 8.0), 2.0)), 8.0) - 2.5 - 3.0 * vec2(hash2(room + b.seed), hash2(room + 5.0));
			if (hash2(room + 9.0) > 0.86 && clear > 0.9) {
				float r = length(in_room);
				float bubble = 0.8 + 1.4 * hash2(room + 2.0);
				if (abs(r - bubble) < 0.35 || length(in_room + bubble * 0.4) < 0.4) {
					drawn = solid(WHITE_HOT, 0.75);
				}
			}
			// The glint.
			float sweep = mod(sim_time * 60.0 + b.seed * 300.0, 150.0) - 40.0;
			float glint = abs(p.x + p.y * 0.55 - sweep);
			if (glint < 1.8 * b.k) {
				drawn = lay(drawn, solid(WHITE_HOT, 0.5));
			}
			if (inside < 0.55) {
				drawn = solid(lit || from_top < 0.6 ? WHITE_HOT : shades[0], 1.0);
			}
			// Snow lies on it, hanging over a little.
			float snow = (2.4 + 3.4 * noise2(vec2(p.x * 0.22 / b.k, b.seed * 80.0))) * b.k;
			if (from_top < snow && from_side > 0.4) {
				drawn = solid(from_top > snow - 0.9 ? shades[2] : WHITE_HOT, 1.0);
			}
			drawn = lay(drawn, solid(WHITE_HOT, 0.35 * b.hit));
			// Cracks from where it is weakest: longer the less of it is left.
			float broken = 1.0 - b.left * 1.5;
			vec2 c = p - middle - reach * vec2(0.25 * (b.seed - 0.5), 0.1);
			for (int i = 0; i < CRACKS && broken > 0.0; i++) {
				float turn = (float(i) + 0.7 * hash1(float(i) + b.seed * 23.0)) * 6.2832 / float(CRACKS);
				vec2 way = vec2(cos(turn), sin(turn));
				float along = dot(c, way);
				float off = dot(c, vec2(-way.y, way.x)) + (noise2(vec2(along * 0.33, float(i) * 9.0 + b.seed * 30.0)) - 0.5) * 9.0 * b.k * min(along * 0.12, 1.0);
				float far = broken * length(reach) * (0.7 + 0.5 * hash1(float(i) + 2.0));
				if (along > 0.0 && along < far) {
					if (abs(off) < mix(0.9, 0.4, along / far)) {
						drawn = lay(drawn, solid(WHITE_HOT, mix(0.3, 1.0, clear)));
					} else if (off > 0.0 && off < 1.5) {
						drawn = lay(drawn, solid(shades[0], 0.7 * clear));
					}
				}
			}
		}
		// Lumps of frost round its foot.
		for (int i = 0; i < LUMPS; i++) {
			float n = float(i) + b.seed * 19.0;
			vec2 at = vec2((float(i) / float(LUMPS - 1) - 0.5 + 0.08 * (hash1(n) - 0.5)) * 2.0 * (wide + 3.0 * b.k), foot + (1.0 + hash1(n + 1.0)) * b.k);
			float r = (2.0 + 2.6 * hash1(n + 2.0)) * b.k * min(b.shown * 2.0, 1.0);
			vec2 off = (b.p - at) * vec2(0.8, 1.0);
			if (off.y < 0.5 * b.k && length(off) < r) {
				drawn = solid(dot(off, vec2(-0.5, -0.85)) > r * 0.25 ? WHITE_HOT : (off.x < r * 0.45 ? shades[2] : shades[1]), 1.0);
			}
		}
	} else {
		// It bursts: shards thrown out, down onto the floor, and sliding to rest.
		float t = b.gone;
		for (int i = 0; i < SHARDS; i++) {
			float n = float(i) + b.seed * 41.0;
			vec2 from = vec2((fract(float(i) * 0.618 + b.seed) - 0.5) * 1.8, (float(i) + 0.5) / float(SHARDS) * 1.8 - 0.9) * reach + middle;
			float fling = (from.x / reach.x * 30.0 + (hash1(n + 1.0) - 0.5) * 34.0) * sqrt(b.k);
			// Down by its own weight; then it only slides.
			float rest_y = foot + (hash1(n + 2.0) - 0.5) * 9.0;
			float fall = min(t * 2.1, 1.0);
			vec2 at = from + vec2(fling * (1.0 - pow(1.0 - t, 2.5)), 0.0);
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
		drawn.rgb += shades[2] * max(1.0 - t * 5.0, 0.0) * 0.8 * clamp(1.3 - ring, 0.0, 1.0);
	}
	COLOR = drawn;
	COLOR *= tops_shown();
}
