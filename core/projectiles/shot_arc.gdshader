// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// Lightning from the flash's place along its aim for zoom x 4 pixels (Feel's K_ARC: an arc's zap
// or spark, a discharge; its own batch in gameplay/feel/feel.gd; core/README.md, "The shot
// shaders"; owner, 2026-10-30: "arcs should look waaaay cooler"). A jagged bolt that wanders
// widest in its middle, with a white-hot core and coloured edges, up to three forks off it, a star
// where it lands with sparks flying off, and a glow round all of it; re-rolled 30 times a second,
// it strobes, and burns out from its ends as it ages. Its quad is that long plus ARC_MARGIN each
// end, ARC_ACROSS across; the age is the code beside the kind.

// With `steady` it is an arc that stays (a fence's, gameplay/feel/fence_looks.gd): the same bolt and
// forks, never burning out, with no star and no sparks; it grows and goes by its quad's length.

#include "res://core/projectiles/shot_palette.gdshaderinc"
#include "res://core/projectiles/shot_look.gdshaderinc"
#include "res://core/projectiles/prop_tops.gdshaderinc"

// 1 for an arc that stays; its roll now (its bends are rolled anew at each whole number; a zap's are 30
// times a second); and how calm it is, 0 to 1: straighter, without its forks and with less round it.
uniform float steady = 0.0;
uniform float steady_roll = 0.0;
uniform float calm = 0.0;

const float ARC_MARGIN = 12.0;
const float ARC_ACROSS = 56.0;
// Pixels between the bolt's bends (it has three forks at most and six sparks: the vertex stage's
// `fork_points` and `spark_points`).
const float SEG = 5.0;
// The age of an arc that stays: past its star and its sparks.
const float STEADY_AGE = 0.9;

varying flat float age;
// What is the same at every pixel of an arc, worked out once a vertex rather than once a pixel
// (the owner, 2026-11-29: zap's lightning, the frame's dearest part with many zaps): each fork's
// four points (`forks[b]`: where it leaves the bolt and its three bends, one packed point each,
// `pack_point`; far off for a fork not drawn) and each spark's pixel and its tail's (`sparks`: two
// sparks a vector, far off when there are none). Every one is a whole pixel, so it packs exactly.
varying flat vec4 forks0;
// The ground's glare, from corner to corner: an arc is long enough to cross from sand to shade.
varying float arc_glares;
varying flat vec4 forks1;
varying flat vec4 forks2;
varying flat vec4 sparks0;
varying flat vec4 sparks1;
varying flat vec4 sparks2;

// A point no pixel of the quad is near: a fork not drawn, a spark not flying.
const vec2 FAR = vec2(-1000.0, -1000.0);

// A whole-pixel point (each axis within +-1024) as one float, exactly (under 2^24), and back.
float pack_point(vec2 q) {
	return (q.x + 1024.0) * 2048.0 + (q.y + 1024.0);
}

vec2 unpack_point(float v) {
	float x = floor(v / 2048.0);
	return vec2(x - 1024.0, v - x * 2048.0 - 1024.0);
}

// How far `p` is from the line `a`-`b`.
float seg_dist(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
	return length(p - (a + ab * t));
}

// Bend `i` of a bolt `len` long with `n` bends, re-rolled on frame `jf`, of the arc whose look's seed
// is `s`: on the line at both ends, wandering up to `amp` across in the middle (a slow sway and a
// fine jitter on top). The vertex stage passes its own seed; a pixel's bends are `bend_with`'s.
vec2 bend_seeded(float i, float n, float len, float jf, float amp, float s) {
	float x = min(i * SEG, len);
	if (i <= 0.0 || i >= n) {
		return vec2(x, 0.0);
	}
	float env = sin(3.14159 * x / len);
	float c = floor(i / 3.0);
	float sway = mix(hash_seeded(c, jf, 65.0, s), hash_seeded(c + 1.0, jf, 65.0, s), fract(i / 3.0)) - 0.5;
	float jitter = hash_seeded(i, jf, 61.0, s) - 0.5;
	return vec2(x, round(env * (sway * 2.4 + jitter * 1.2) * amp));
}

// `bend` (the pixel's seed) with its sway's rolls given: `sways` holds `hash(c, jf, 65)` for c = `c0`
// to `c0` + 2, and bend `i` needs c = floor(i / 3) and c + 1 of them (the same numbers, rolled once).
vec2 bend_with(float i, float n, float len, float jf, float amp, float c0, vec3 sways) {
	float x = min(i * SEG, len);
	if (i <= 0.0 || i >= n) {
		return vec2(x, 0.0);
	}
	float env = sin(3.14159 * x / len);
	float c = floor(i / 3.0);
	bool low = c == c0;
	float sway = mix(low ? sways.x : sways.y, low ? sways.y : sways.z, fract(i / 3.0)) - 0.5;
	float jitter = hash(i, jf, 61.0) - 0.5;
	return vec2(x, round(env * (sway * 2.4 + jitter * 1.2) * amp));
}

// Fork `b` of the arc (the look's seed `s`) as four packed points: from a bend in its first four
// fifths, off at an angle, now and then (FAR when it is not drawn this frame).
vec4 fork_points(float fb, float len, float a, float jf, float n, float amp, float s) {
	if (len < 14.0 || a >= 0.75 || hash_seeded(fb, jf, 70.0, s) > 0.6) {
		float far = pack_point(FAR);
		return vec4(far);
	}
	vec2 from = bend_seeded(1.0 + floor(hash_seeded(fb, jf, 71.0, s) * max(n - 2.0, 1.0) * 0.8), n, len, jf, amp, s);
	float reach = min(len * (0.18 + 0.22 * hash_seeded(fb, jf, 74.0, s)), 26.0);
	float turn = (hash_seeded(fb, jf, 72.0, s) < 0.5 ? -1.0 : 1.0) * (0.45 + 0.6 * hash_seeded(fb, jf, 73.0, s));
	vec2 way = vec2(cos(turn), sin(turn));
	vec2 across = vec2(-way.y, way.x);
	vec2 q1 = round(from + way * reach * 1.0 / 3.0 + across * (hash_seeded(fb * 5.0 + 1.0, jf, 75.0, s) - 0.5) * 5.0);
	vec2 q2 = round(from + way * reach * 2.0 / 3.0 + across * (hash_seeded(fb * 5.0 + 2.0, jf, 75.0, s) - 0.5) * 5.0);
	vec2 q3 = round(from + way * reach * 3.0 / 3.0 + across * (hash_seeded(fb * 5.0 + 3.0, jf, 75.0, s) - 0.5) * 5.0);
	return vec4(pack_point(from), pack_point(q1), pack_point(q2), pack_point(q3));
}

// Spark `fs`'s pixel and its tail's (the look's seed `s`), packed: most fly on past the end, a few
// back (FAR once they are spent).
vec2 spark_points(float fs, float len, float a, float s) {
	if (a >= 0.85) {
		float far = pack_point(FAR);
		return vec2(far);
	}
	vec2 end = vec2(len, 0.0);
	float angle = (hash_seeded(fs, 0.0, 80.0, s) - 0.5) * (hash_seeded(fs, 0.0, 83.0, s) < 0.75 ? 2.4 : 6.283);
	float speed = 10.0 + 18.0 * hash_seeded(fs, 0.0, 81.0, s);
	vec2 fly = vec2(cos(angle), sin(angle)) * speed;
	return vec2(pack_point(floor(end + fly * a)), pack_point(floor(end + fly * max(a - 0.06, 0.0))));
}

void vertex() {
	age = coded_age(coded_code(INSTANCE_CUSTOM.a));
	Look L = look_from_color(COLOR, INSTANCE_CUSTOM.rgb, float(INSTANCE_ID % 61) * 1.618, false);
	// Its length in steps of 4 px from the quad (Feel's length + 2 x ARC_MARGIN along), uncapped:
	// the look's red byte holds 63 steps at most.
	L.zoom = max(floor((length(MODEL_MATRIX[0].xy) - 2.0 * ARC_MARGIN) / 4.0 + 0.5), 1.0);
	SET_LOOK(L);
	arc_glares = glare_at((MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy);
	// As `arc` works them out from the same look.
	float len = L.zoom * 4.0;
	float jf = floor(steady > 0.5 ? steady_roll : sim_time * 30.0);
	if (steady > 0.5) {
		age = STEADY_AGE;
	}
	float fork_age = steady > 0.5 ? 0.0 : age;
	float n = ceil(len / SEG);
	float amp = clamp(len * 0.12, 2.0, 9.0) * (1.0 - 0.5 * calm);
	forks0 = fork_points(0.0, len, fork_age, jf, n, amp, L.seed);
	forks1 = fork_points(1.0, len, fork_age, jf, n, amp, L.seed);
	forks2 = fork_points(2.0, len, fork_age, jf, n, amp, L.seed);
	sparks0 = vec4(spark_points(0.0, len, age, L.seed), spark_points(1.0, len, age, L.seed));
	sparks1 = vec4(spark_points(2.0, len, age, L.seed), spark_points(3.0, len, age, L.seed));
	sparks2 = vec4(spark_points(4.0, len, age, L.seed), spark_points(5.0, len, age, L.seed));
	// A jump runs from one body to the next: each of its pixels is on a line of its own.
	vec2 tops_place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	TOPS_PLACE(tops_place, tops_place.y);
}

// How far `p` is from the fork packed in `f` (its three pieces).
float fork_dist(vec2 p, vec4 f) {
	vec2 q0 = unpack_point(f.x);
	vec2 q1 = unpack_point(f.y);
	vec2 q2 = unpack_point(f.z);
	vec2 q3 = unpack_point(f.w);
	return min(min(seg_dist(p, q0, q1), seg_dist(p, q1, q2)), seg_dist(p, q2, q3));
}

vec4 arc(vec2 uv) {
	float len = zoom * 4.0;
	vec2 size = vec2(len + 2.0 * ARC_MARGIN, ARC_ACROSS);
	// The pixel's middle, the bolt from (0, 0) to (len, 0).
	vec2 p = art_centre(uv * size) - vec2(ARC_MARGIN, size.y * 0.5);
	float a = age;
	float jf = floor(steady > 0.5 ? steady_roll : sim_time * 30.0);
	float n = ceil(len / SEG);
	float amp = clamp(len * 0.12, 2.0, 9.0) * (1.0 - 0.5 * calm);
	// It strikes bright, then strobes as it fades.
	float bright = a < 0.12 ? 1.0 : (hash(jf, 0.0, 64.0) < 0.55 ? 1.0 : 0.3) * (1.0 - 0.7 * a);
	if (steady > 0.5) {
		bright = hash(jf, 0.0, 64.0) < 0.7 ? 0.9 : mix(0.6, 0.8, calm);
	}
	bool strong = bright > (steady > 0.5 ? 0.7 : 0.5);
	// It burns out from the ends inwards as it fades.
	bool kept = steady > 0.5 || hash(floor(p.x), 0.0, 62.0) > a * 1.3 - 0.3;

	// The bolt: its bends round the pixel, each bend worked out once. A bend is at most
	// round(1.8 x amp) across (`bend`: sway and jitter each within a half), and nothing of the bolt
	// shows 10 or more pixels off it (its widest glow), so a pixel further across (with a pixel to
	// spare) skips it.
	// The four bends k - 1 to k + 2 share their sway's rolls: `bend`'s, each worked out once.
	float dist = 1.0e9;
	if (abs(p.y) < 1.8 * amp + 11.0) {
		float k = floor(p.x / SEG);
		float c0 = floor((k - 1.0) / 3.0);
		vec3 sways = vec3(hash(c0, jf, 65.0), hash(c0 + 1.0, jf, 65.0), hash(c0 + 2.0, jf, 65.0));
		vec2 b0 = bend_with(k - 1.0, n, len, jf, amp, c0, sways);
		for (int j = -1; j <= 1; j++) {
			float i = k + float(j);
			vec2 b1 = bend_with(i + 1.0, n, len, jf, amp, c0, sways);
			if (i >= 0.0 && i < n) {
				dist = min(dist, seg_dist(p, b0, b1));
			}
			b0 = b1;
		}
	}

	// The forks (the vertex stage's `fork_points`): one far off when it is not drawn.
	float fork = min(min(fork_dist(p, forks0), fork_dist(p, forks1)), fork_dist(p, forks2)) + 6.0 * calm;

	// Where it lands: a star, and sparks flying off it.
	vec2 end = vec2(len, 0.0);
	vec2 to_end = p - end;
	float flash = max(1.0 - a / 0.4, 0.0);
	float star = max(abs(to_end.x), abs(to_end.y));
	bool on_star = flash > 0.0 && (abs(to_end.x) < 1.0 || abs(to_end.y) < 1.0) && star <= 1.5 + 3.0 * flash;
	bool star_corner = flash > 0.0 && abs(abs(to_end.x) - abs(to_end.y)) < 1.0 && star <= 1.5 + flash;
	bool spark = false;
	bool spark_tail = false;
	// The sparks' pixels and their tails' (the vertex stage's `spark_points`; far off when spent).
	vec2 here = floor(p);
	spark = all(equal(unpack_point(sparks0.x), here)) || all(equal(unpack_point(sparks0.z), here));
	spark_tail = all(equal(unpack_point(sparks0.y), here)) || all(equal(unpack_point(sparks0.w), here));
	spark = spark || all(equal(unpack_point(sparks1.x), here)) || all(equal(unpack_point(sparks1.z), here));
	spark_tail = spark_tail || all(equal(unpack_point(sparks1.y), here)) || all(equal(unpack_point(sparks1.w), here));
	spark = spark || all(equal(unpack_point(sparks2.x), here)) || all(equal(unpack_point(sparks2.z), here));
	spark_tail = spark_tail || all(equal(unpack_point(sparks2.y), here)) || all(equal(unpack_point(sparks2.w), here));

	// The pixels: core, edges, forks, star and sparks.
	// Thresholds for art pixels' middles (ART2): the core 2 world pixels, the band 4, as before.
	if (kept && dist < 1.0) {
		return vec4(strong ? hot : hi, 1.0);
	}
	if (on_star) {
		return vec4(hot, 1.0);
	}
	if (spark) {
		return vec4(a < 0.4 ? hot : hi, 1.0);
	}
	if (kept && fork < 0.75) {
		return vec4(strong ? hi : mid, 1.0);
	}
	if (kept && dist < 2.0 && hash(floor(p.x), jf, 63.0) < 0.7 * (1.0 - calm)) {
		return vec4(strong ? hi : mid, 1.0);
	}
	if (star_corner || spark_tail) {
		return vec4(hi, 1.0);
	}
	if (kept && fork < 1.5 && hash(floor(p.x + p.y), jf, 66.0) < 0.3) {
		return vec4(mid, 1.0);
	}
	// The glow round all of it.
	float lit = bright * (0.55 * falloff(dist, 3.0) + 0.35 * falloff(dist, 10.0));
	lit += bright * 0.4 * falloff(fork, 4.0);
	lit *= 1.0 - 0.5 * calm;
	lit += flash * (0.9 * falloff(length(to_end), 4.0) + 0.5 * falloff(length(to_end), 11.0));
	lit += max(1.0 - a / 0.25, 0.0) * 0.5 * falloff(length(p), 4.0);
	return shed_light(glow * lit * glow_strength, 0.0, arc_glares);
}

void fragment() {
	COLOR = arc(UV);
	COLOR *= tops_shown();
}
