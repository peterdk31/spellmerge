// SPDX-License-Identifier: GPL-3.0-or-later
// PROTOTYPE: three ideas for a player's biggest shots.
uniform int big_idea = 0;

const float EL_PLAIN = 0.0;
const float EL_FIRE = 1.0;
const float EL_FROST = 2.0;
const float EL_BOLT = 3.0;
const float EL_VOID = 4.0;
const float EL_WATER = 5.0;

float big_element(vec3 b) {
	return bit_set(b, L_PULL) ? EL_VOID : bit_set(b, L_SPARKS) ? EL_BOLT : bit_set(b, L_FLECKS) ? EL_FROST : bit_set(b, L_EMBERS) ? EL_FIRE : bit_set(b, L_DROPS) ? EL_WATER : EL_PLAIN;
}

float bh(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float bnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(bh(i), bh(i + vec2(1.0, 0.0)), f.x), mix(bh(i + vec2(0.0, 1.0)), bh(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec4 lay(vec4 under, vec4 over) {
	return over + under * (1.0 - over.a);
}

// ---- 1. The sun ----
vec4 sun_colour(vec2 q, float R, float t, float el, vec2 fly, vec3 c_hot, vec3 c_hi, vec3 c_mid, vec3 c_lo, vec3 mine) {
	float d = length(q);
	float body = R * 0.84;
	bool dark = el == EL_VOID;
	if (d > body + 3.0) {
		// Its fire streams back off it: short in front, long behind.
		vec2 dir = q / d;
		float back = 0.5 - 0.5 * dot(dir, fly);
		float reach = R * (0.2 + 0.62 * back * back);
		float u = (d - body - 3.0) / reach;
		vec2 s = q / R * 5.0 + fly * t * 5.0;
		float n = 0.65 * bnoise(s) + 0.35 * bnoise(s * 2.3 + 5.0);
		float heat = n * 1.35 - u - 0.02;
		if (heat < 0.0 || u > 1.0) { return vec4(0.0); }
		return vec4(heat > 0.62 ? c_hot : heat > 0.38 ? c_hi : heat > 0.16 ? c_mid : c_lo, 1.0);
	}
	if (d > body) { return vec4(mine, 1.0); }
	float z = sqrt(max(1.0 - (d / body) * (d / body), 0.0));
	vec2 s = q / body / (0.55 + 0.45 * z) * 3.6;
	float boil = 0.62 * bnoise(s + vec2(t * 0.8, -t * 0.3)) + 0.38 * bnoise(s * 2.1 - vec2(t * 0.9, t * 0.5));
	if (dark) {
		// Void's is a black sun: dark, its cells barely glowing, its edge alight.
		return vec4(d > body - 4.0 ? c_hi : boil > 0.66 ? c_mid : boil > 0.56 ? c_lo : OUTLINE, 1.0);
	}
	float heat = boil + 0.3 * z - 0.12;
	return vec4(heat > 0.84 ? c_hot : heat > 0.52 ? c_hi : heat > 0.32 ? c_mid : c_lo, 1.0);
}

// ---- 2. The globe ----
vec4 globe_colour(vec2 q, float R, float t, float el, vec2 fly, vec3 c_hot, vec3 c_hi, vec3 c_mid, vec3 c_lo, vec3 mine_hi, vec3 mine, vec3 mine_lo) {
	float d = length(q);
	if (d > R + 2.0) { return vec4(0.0); }
	if (d > R) { return vec4(OUTLINE, 1.0); }
	float lit = dot(q, vec2(-0.62, -0.78)) / R;
	if (d > R - 5.0) {
		return vec4(lit > 0.55 ? mine_hi : lit > -0.45 ? mine : mine_lo, 1.0);
	}
	vec2 s = q / R;
	vec4 c = vec4(mix(OUTLINE, c_lo, 0.45) * 0.62, 0.62);
	if (el == EL_FIRE) {
		// A fire burns in it: tongues up from its bottom.
		float x = s.x * 3.4;
		float h = 0.95 * bnoise(vec2(x, t * 2.6 + s.y * 1.6)) + 0.4 * bnoise(vec2(x * 2.3 + 7.0, t * 4.2 + s.y * 3.0));
		float up = (0.9 - s.y) * 0.62 + abs(s.x) * 0.35;
		float heat = h - up + 0.36;
		if (heat > 0.0) { c = vec4(heat > 0.52 ? c_hot : heat > 0.3 ? c_hi : heat > 0.12 ? c_mid : c_lo, 1.0); }
	} else if (el == EL_FROST) {
		// A snow crystal grows in it, six arms with barbs.
		float a = atan(s.y, s.x) + t * 0.25;
		float r = length(s);
		float w = PI / 3.0;
		a = abs(mod(a, w) - w * 0.5);
		vec2 f = r * vec2(cos(a), sin(a));
		float px = 1.0 / R;
		float g = 0.82 + 0.05 * sin(t * 2.0);
		bool arm = f.y < 2.2 * px && f.x < g;
		float barb = 9.0;
		for (int i = 0; i < 3; i++) {
			float at = 0.3 + 0.19 * float(i);
			float k = f.x - at;
			if (k > 0.0 && k < 0.2 - 0.03 * float(i)) { barb = min(barb, abs(f.y - k * 1.2)); }
		}
		if (r < 0.17) { c = vec4(c_hot, 1.0); }
		else if (arm) { c = vec4(c_hot, 1.0); }
		else if (barb < 2.0 * px) { c = vec4(c_hi, 1.0); }
		else if (barb < 4.0 * px || (f.y < 4.5 * px && f.x < g)) { c = vec4(c_mid, 1.0); }
	} else if (el == EL_BOLT) {
		// Lightning: arcs from its heart to the glass, rolled again ten times a second.
		float beat = floor(t * 10.0);
		float near = 9.0;
		float r = length(s);
		for (int i = 0; i < 4; i++) {
			float dir = TAU * (float(i) / 4.0 + 0.12 * bh(vec2(beat, float(i))) + t * 0.04);
			vec2 way = vec2(cos(dir), sin(dir));
			float along = dot(s, way);
			if (along > 0.0) {
				float step_at = along * 7.0;
				float j0 = bh(vec2(floor(step_at), beat + float(i) * 7.0)) - 0.5;
				float j1 = bh(vec2(floor(step_at) + 1.0, beat + float(i) * 7.0)) - 0.5;
				float off = mix(j0, j1, fract(step_at)) * 0.34 * min(along * 3.0, 1.0);
				near = min(near, abs(dot(s, vec2(-way.y, way.x)) - off));
			}
		}
		near *= R;
		if (r < 0.15) { c = vec4(c_hot, 1.0); }
		else if (near < 1.5) { c = vec4(c_hot, 1.0); }
		else if (near < 3.0 || r < 0.21) { c = vec4(c_hi, 1.0); }
		else if (near < 5.0) { c = vec4(c_mid, 1.0); }
	} else if (el == EL_VOID) {
		// The void: arms wound into a dark heart.
		float r = length(s);
		float arm = fract(atan(s.y, s.x) / TAU * 3.0 + 1.3 * log(r + 0.05) - t * 0.35 + 9.0);
		if (r < 0.24) { c = vec4(OUTLINE, 1.0); }
		else if (r < 0.29) { c = vec4(c_hi, 1.0); }
		else if (arm < 0.5) { c = vec4(arm < 0.1 || arm > 0.42 ? c_lo : arm > 0.2 && arm < 0.32 ? c_hi : c_mid, 1.0); }
	} else {
		// No element: the bolt's own gem, turning over, and its rays.
		float w = cos(t * 1.6);
		vec2 g = vec2(s.x / max(abs(w), 0.18), s.y);
		float m = abs(g.x) * 1.25 + abs(g.y);
		if (m < 0.58) { c = vec4(m > 0.5 ? c_mid : (s.x * sign(w) + s.y * 0.6 < 0.0) ? c_hot : c_hi, 1.0); }
		else if ((abs(abs(q.x) - abs(q.y)) < 1.5) && length(s) < 0.62 + 0.08 * sin(t * 4.0)) { c = vec4(c_hi, 1.0); }
	}
	// The glass: a light lying on it up and left, a small one down and right.
	float gl = length(s);
	if (gl > 0.74 && gl < 0.81 && lit > 0.62) { return vec4(1.0); }
	if (gl > 0.76 && gl < 0.81 && lit < -0.7) { return lay(c, vec4(mine_hi, 1.0)); }
	return c;
}

// ---- 3. The bloom ----
vec4 blades(vec2 q, float R, float turn, float count, float bend, float wide, float from, vec3 lit, vec3 dim, vec3 edge, vec3 tip) {
	float r = length(q) / R;
	if (r > 1.0 || r < from * 0.5) { return vec4(0.0); }
	float a = (atan(q.y, q.x) + turn + bend * r) / TAU * count;
	float side = fract(a) - 0.5;
	// How wide a blade is here: out from its foot to its shoulder, then in to its tip.
	float w = r < 0.45 ? mix(0.32, wide, r / 0.45) : wide * (1.0 - (r - 0.45) / 0.55);
	float arc = r * R * TAU / count;
	float off = abs(side) * arc;
	float half_w = w * 0.45 * R * TAU / count;
	if (off > half_w) { return vec4(0.0); }
	if (off > half_w - 1.8) { return vec4(edge, 1.0); }
	if (r > 0.78) { return vec4(tip, 1.0); }
	return vec4(side < 0.0 ? lit : dim, 1.0);
}

vec4 bloom_colour(vec2 q, float R, float t, float el, vec3 c_hot, vec3 c_hi, vec3 c_mid, vec3 c_lo, vec3 mine_hi, vec3 mine) {
	float count = el == EL_FROST ? 6.0 : el == EL_BOLT ? 5.0 : el == EL_VOID ? 7.0 : 8.0;
	float bend = el == EL_FIRE ? 1.1 : el == EL_VOID ? -1.7 : 0.0;
	if (el == EL_BOLT) { bend = 0.0; float r = length(q) / R; q = mat2(vec2(cos(0.0), 0.0), vec2(0.0, 1.0)) * q; float z = (abs(fract(r * 2.0) - 0.5) - 0.25) * 0.5; q = vec2(q.x * cos(z) - q.y * sin(z), q.x * sin(z) + q.y * cos(z)); }
	vec4 back = blades(q, R * 0.82, -t * 0.7 + 0.4, count, -bend, 0.85, 0.2, c_mid, c_lo, OUTLINE, c_mid);
	vec4 front = blades(q, R * 1.08, t * 1.1, count, bend, 0.8, 0.2, c_hi, c_mid, OUTLINE, mine);
	vec4 c = lay(back, front);
	// Its heart, the cut gem of the shot it was.
	float m = abs(q.x) + abs(q.y);
	float g = R * 0.36;
	if (m < g + 2.0) { c = vec4(m > g ? OUTLINE : m > g - 3.0 ? c_hi : q.x + q.y < 0.0 ? c_hot : c_hi, 1.0); }
	return c;
}

vec4 big_colour(vec2 q, float R, float t, float el, float who, vec2 fly, vec3 c_hot, vec3 c_hi, vec3 c_mid, vec3 c_lo) {
	int p = int(who);
	if (big_idea == 1) { return sun_colour(q, R, t, el, fly, c_hot, c_hi, c_mid, c_lo, P_LIGHT[p]); }
	if (big_idea == 2) { return globe_colour(q, R, t, el, fly, c_hot, c_hi, c_mid, c_lo, P_LIGHT[p], P_BASE[p], P_SHADOW[p]); }
	return bloom_colour(q, R, t, el, c_hot, c_hi, c_mid, c_lo, P_LIGHT[p], P_LIGHT[p]);
}
