// SPDX-License-Identifier: GPL-3.0-or-later
// A fence's lightning (gameplay/feel/fence.gdshader): the bolt of a zap (core/projectiles/shot_arc.gdshader, whose
// shapes and numbers these are) that stays: it never burns out, has no star and no sparks, and is rolled anew
// `roll` times over. A bolt runs from (0, 0) to (len, 0); `calm` (0 to 1) makes it straighter. The includer has
// `shot_palette.gdshaderinc`.
#ifndef FENCE_BOLT_INC
#define FENCE_BOLT_INC

// Pixels between the bolt's bends.
const float BOLT_SEG = 5.0;
// A point no pixel is near: a fork not drawn.
const vec2 BOLT_FAR = vec2(-1000.0, -1000.0);

// A whole-pixel point (each axis within +-1024) as one float, exactly, and back.
float bolt_pack(vec2 q) {
	return (q.x + 1024.0) * 2048.0 + (q.y + 1024.0);
}

vec2 bolt_unpack(float v) {
	float x = floor(v / 2048.0);
	return vec2(x - 1024.0, v - x * 2048.0 - 1024.0);
}

float bolt_line(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
	return length(p - (a + ab * t));
}

float bolt_wander(float len, float calm) {
	return clamp(len * 0.12, 2.0, 9.0) * (1.0 - 0.5 * calm);
}

// Bend `i` of `n`: on the line at both ends, wandering up to `amp` across in the middle.
vec2 bolt_bend(float i, float n, float len, float roll, float amp, float s) {
	float x = min(i * BOLT_SEG, len);
	if (i <= 0.0 || i >= n) {
		return vec2(x, 0.0);
	}
	float env = sin(3.14159 * x / len);
	float c = floor(i / 3.0);
	float sway = mix(hash_seeded(c, roll, 65.0, s), hash_seeded(c + 1.0, roll, 65.0, s), fract(i / 3.0)) - 0.5;
	float jitter = hash_seeded(i, roll, 61.0, s) - 0.5;
	return vec2(x, round(env * (sway * 2.4 + jitter * 1.2) * amp));
}

// Fork `b` as four packed points (BOLT_FAR when it is not drawn this roll). In vertex().
vec4 bolt_fork(float b, float len, float roll, float amp, float s) {
	if (len < 14.0 || hash_seeded(b, roll, 70.0, s) > 0.6) {
		return vec4(bolt_pack(BOLT_FAR));
	}
	float n = ceil(len / BOLT_SEG);
	vec2 from = bolt_bend(1.0 + floor(hash_seeded(b, roll, 71.0, s) * max(n - 2.0, 1.0) * 0.8), n, len, roll, amp, s);
	float reach = min(len * (0.18 + 0.22 * hash_seeded(b, roll, 74.0, s)), 26.0);
	float turn = (hash_seeded(b, roll, 72.0, s) < 0.5 ? -1.0 : 1.0) * (0.45 + 0.6 * hash_seeded(b, roll, 73.0, s));
	vec2 way = vec2(cos(turn), sin(turn));
	vec2 across = vec2(-way.y, way.x);
	vec2 q1 = round(from + way * reach / 3.0 + across * (hash_seeded(b * 5.0 + 1.0, roll, 75.0, s) - 0.5) * 5.0);
	vec2 q2 = round(from + way * reach * 2.0 / 3.0 + across * (hash_seeded(b * 5.0 + 2.0, roll, 75.0, s) - 0.5) * 5.0);
	vec2 q3 = round(from + way * reach + across * (hash_seeded(b * 5.0 + 3.0, roll, 75.0, s) - 0.5) * 5.0);
	return vec4(bolt_pack(from), bolt_pack(q1), bolt_pack(q2), bolt_pack(q3));
}

float bolt_fork_far(vec2 p, vec4 f) {
	vec2 q0 = bolt_unpack(f.x);
	vec2 q1 = bolt_unpack(f.y);
	vec2 q2 = bolt_unpack(f.z);
	vec2 q3 = bolt_unpack(f.w);
	return min(min(bolt_line(p, q0, q1), bolt_line(p, q1, q2)), bolt_line(p, q2, q3));
}

// How far `p` is from the bolt (its bends on either side of the pixel; far for one too far across to show).
float bolt_far(vec2 p, float len, float roll, float amp, float s) {
	float far = 1.0e9;
	if (abs(p.y) < 1.8 * amp + 11.0) {
		float n = ceil(len / BOLT_SEG);
		float k = floor(p.x / BOLT_SEG);
		vec2 from = bolt_bend(k - 1.0, n, len, roll, amp, s);
		for (int j = -1; j <= 1; j++) {
			float i = k + float(j);
			vec2 to = bolt_bend(i + 1.0, n, len, roll, amp, s);
			if (i >= 0.0 && i < n) {
				far = min(far, bolt_line(p, from, to));
			}
			from = to;
		}
	}
	return far;
}

#endif
