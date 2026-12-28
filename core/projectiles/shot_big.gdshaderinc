// SPDX-License-Identifier: GPL-3.0-or-later
// How a player's biggest shots are drawn (docs/CARRIERS.md, "Size"), by their exact hit radius (the row's, so a shot that grows
// in flight goes through it without a jump):
//   from BIG_FROM   the shot's gem opens into a GLOBE: a glass ball with its element alive in it, whole and as big as it
//                   hits from BIG_WHOLE on. Its rim is the player's colour
//   from BIG_CRACKS the glass cracks, the light in it swells
//   from BIG_BURSTS the glass flies apart and the SUN is out, whole from BIG_SUN on: a ball of its element's fire that
//                   streams back as it flies, its flames' tips and its corona the player's colour
// Only a player's: an enemy's is never one (his moon and his eye: shot_orb.gdshaderinc). `q` is an art pixel's place from
// its middle, `R` its drawn radius in art pixels.

const float BIG_FROM = 14.0;
const float BIG_WHOLE = 30.0;
const float BIG_CRACKS = 37.0;
const float BIG_BURSTS = 44.0;
const float BIG_SUN = 51.0;

// PROTOTYPE, for the owner's choice: 0 globe then sun, 1 by element, 2 globes only, 3 suns only, 4 none.
uniform int big_way = 0;

const float EL_PLAIN = 0.0;
const float EL_FIRE = 1.0;
const float EL_FROST = 2.0;
const float EL_BOLT = 3.0;
const float EL_VOID = 4.0;
const float EL_WATER = 5.0;

float big_element(vec3 b) {
	return bit_set(b, L_PULL) ? EL_VOID : bit_set(b, L_SPARKS) ? EL_BOLT : bit_set(b, L_FLECKS) ? EL_FROST : bit_set(b, L_EMBERS) ? EL_FIRE : bit_set(b, L_DROPS) ? EL_WATER : EL_PLAIN;
}

// How far it has burst from the globe into the sun (0 to 1), and how far its glass has cracked.
vec2 big_stage(float r, float el) {
	if (big_way == 2) { return vec2(0.0); }
	if (big_way == 3) { return vec2(1.0, 0.0); }
	if (big_way == 1) { return vec2(el == EL_FIRE || el == EL_BOLT ? 1.0 : 0.0, 0.0); }
	return vec2(smoothstep(BIG_BURSTS, BIG_SUN, r), smoothstep(BIG_CRACKS, BIG_BURSTS, r));
}

float big_hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float big_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(big_hash(i), big_hash(i + vec2(1.0, 0.0)), f.x), mix(big_hash(i + vec2(0.0, 1.0)), big_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec4 big_over(vec4 under, vec4 over) {
	return over + under * (1.0 - over.a);
}

struct BigRamp {
	vec3 white;
	vec3 light;
	vec3 base;
	vec3 dark;
	vec3 own_light;
	vec3 own;
	vec3 own_dark;
};

// The sun. Its face is a crust of fire with the floor seen between: what is under it must be read.
vec4 big_sun(vec2 q, float R, float t, float el, vec2 fly, BigRamp c) {
	float d = length(q);
	float body = R * 0.86;
	float corona = body > 60.0 ? 5.0 : 4.0;
	if (d > body + corona) {
		// Its fire streams back off it: short in front, long behind; its tips are the player's.
		vec2 dir = q / d;
		float back = 0.5 - 0.5 * dot(dir, fly);
		float u = (d - body - corona) / (R * (0.2 + 0.75 * back * back));
		if (u > 1.0) { return vec4(0.0); }
		vec2 s = q / R * 5.0 + fly * t * 5.0;
		float heat = (0.65 * big_noise(s) + 0.35 * big_noise(s * 2.3 + 5.0)) * 1.4 - u;
		return heat < 0.0 ? vec4(0.0) : vec4(heat > 0.66 ? c.light : heat > 0.42 ? c.base : heat > 0.2 ? c.own_light : c.own, 1.0);
	}
	if (d > body) {
		return vec4(d > body + corona * 0.5 ? c.own : c.own_light, 1.0);
	}
	float z = sqrt(max(1.0 - (d / body) * (d / body), 0.0));
	vec2 s = q / body / (0.55 + 0.45 * z) * 3.4;
	float boil = 0.62 * big_noise(s + vec2(t * 0.8, -t * 0.3)) + 0.38 * big_noise(s * 2.1 - vec2(t * 0.9, t * 0.5));
	// Fire along its cells' borders, hotter toward its edge.
	float vein = 1.0 - abs(boil - 0.5) * 5.0;
	float heat = vein + 0.75 * smoothstep(0.55, 1.0, d / body);
	if (el == EL_VOID) {
		return heat > 1.35 ? vec4(c.light, 1.0) : heat > 0.95 ? vec4(c.base, 1.0) : vec4(OUTLINE * 0.72, 0.72);
	}
	return heat > 1.35 ? vec4(c.white, 1.0) : heat > 0.9 ? vec4(c.light, 1.0) : heat > 0.55 ? vec4(c.base, 1.0) : vec4(mix(c.dark, c.base, 0.35) * 0.42, 0.42);
}

// What lives in the globe, at `s` (its middle 0, its glass at 1); `over` what is seen where nothing is.
vec4 big_inside(vec2 s, float R, float t, float el, vec4 over, BigRamp c) {
	float r = length(s);
	float px = 1.0 / R;
	if (el == EL_FIRE) {
		float x = s.x * 3.4;
		float h = 0.95 * big_noise(vec2(x, t * 2.6 + s.y * 1.6)) + 0.4 * big_noise(vec2(x * 2.3 + 7.0, t * 4.2 + s.y * 3.0));
		float heat = h - (0.9 - s.y) * 0.75 - abs(s.x) * 0.3 + 0.22;
		return heat < 0.0 ? over : vec4(heat > 0.6 ? c.white : heat > 0.34 ? c.light : heat > 0.13 ? c.base : c.dark, 1.0);
	}
	if (el == EL_FROST) {
		// A snow crystal, six arms with three barbs each.
		float w = PI / 3.0;
		float a = abs(mod(atan(s.y, s.x) + t * 0.25, w) - w * 0.5);
		vec2 f = r * vec2(cos(a), sin(a));
		float g = 0.82 + 0.05 * sin(t * 2.0);
		float k = f.x - 0.3;
		float at = clamp(floor(k / 0.19), 0.0, 2.0);
		k -= at * 0.19;
		float barb = k > 0.0 && k < 0.19 ? abs(f.y - k * 1.1) : 9.0;
		if (r < 0.17 || (f.y < 2.2 * px && f.x < g)) { return vec4(c.white, 1.0); }
		if (f.x > g) { return over; }
		return barb < 2.0 * px ? vec4(c.light, 1.0) : barb < 4.0 * px || f.y < 4.5 * px ? vec4(c.base, 1.0) : over;
	}
	if (el == EL_BOLT) {
		// Arcs from its heart to the glass, rolled again ten times a second: the arm nearest the pixel.
		float beat = floor(t * 10.0);
		float turn = atan(s.y, s.x) / TAU - t * 0.04;
		float arm = floor(turn * 4.0 + 0.5);
		float dir = TAU * (arm / 4.0 + 0.14 * (big_hash(vec2(beat, mod(arm, 4.0))) - 0.5) + t * 0.04);
		vec2 way = vec2(cos(dir), sin(dir));
		float along = max(dot(s, way), 0.0);
		float at = along * 7.0;
		vec2 seeds = vec2(floor(at), beat + mod(arm, 4.0) * 7.0);
		float off = (mix(big_hash(seeds), big_hash(seeds + vec2(1.0, 0.0)), fract(at)) - 0.5) * 0.34 * min(along * 3.0, 1.0);
		float near = abs(dot(s, vec2(-way.y, way.x)) - off) * R;
		if (r < 0.15 || near < 1.5) { return vec4(c.white, 1.0); }
		return near < 3.0 || r < 0.21 ? vec4(c.light, 1.0) : near < 5.0 ? vec4(c.base, 1.0) : over;
	}
	if (el == EL_VOID) {
		// Arms wound into a dark heart.
		float arm = fract(atan(s.y, s.x) / TAU * 3.0 + 1.3 * log(r + 0.05) - t * 0.35 + 9.0);
		if (r < 0.29) { return vec4(r < 0.24 ? OUTLINE : c.light, 1.0); }
		return arm > 0.5 ? over : vec4(arm < 0.1 || arm > 0.42 ? c.dark : arm > 0.2 && arm < 0.32 ? c.light : c.base, 1.0);
	}
	// No element: the shot's own gem, turning over, and its rays.
	float w = cos(t * 1.6);
	float m = abs(s.x) / max(abs(w), 0.18) * 1.25 + abs(s.y);
	if (m < 0.58) { return vec4(m > 0.5 ? c.base : s.x * sign(w) + s.y * 0.6 < 0.0 ? c.white : c.light, 1.0); }
	return abs(abs(s.x) - abs(s.y)) < 1.5 * px && r < 0.62 + 0.08 * sin(t * 4.0) ? vec4(c.light, 1.0) : over;
}

// How near `s` is to a crack in the glass (0 on one): a web of uneven rays and a ring.
float big_crack(vec2 s) {
	float r = length(s);
	float turn = atan(s.y, s.x) / TAU * 7.0 + 0.5 * (big_noise(vec2(r * 5.0, 3.0)) - 0.5);
	float ray = abs(fract(turn) - 0.5) * r * TAU / 7.0;
	float ring = abs(r - 0.55 - 0.16 * (big_hash(vec2(floor(turn), 5.0)) - 0.5));
	return min(ray, ring);
}

vec4 big_globe(vec2 q, float R, float t, float el, float cracked, BigRamp c) {
	float d = length(q);
	if (d > R + 2.0) { return vec4(0.0); }
	if (d > R) { return vec4(OUTLINE, 1.0); }
	float lit = dot(q, vec2(-0.62, -0.78)) / R;
	float rim = min(R * 0.14, 5.0);
	vec4 colour;
	if (d > R - rim) {
		colour = vec4(lit > 0.55 ? c.own_light : lit > -0.45 ? c.own : c.own_dark, 1.0);
	} else {
		vec2 s = q / R;
		colour = big_inside(s * (1.0 - 0.2 * cracked), R, t, el, vec4(mix(OUTLINE, c.dark, 0.45) * 0.5, 0.5), c);
		// A light on the glass up and left, a small one down and right.
		float gl = d / R;
		if (gl > 0.74 && gl < 0.81 && lit > 0.62) { colour = vec4(1.0); }
		if (gl > 0.76 && gl < 0.81 && lit < -0.7) { colour = vec4(c.own_light, 1.0); }
	}
	if (cracked > 0.0) {
		// Its cracks run in from the rim, the light in it shines out of them.
		float near = big_crack(q / R) * R;
		float reach = d / R - 1.0 + cracked * 1.1;
		if (reach > 0.0 && near < 0.8 + 1.6 * cracked) { colour = vec4(near < 0.8 + 0.6 * cracked ? c.white : c.light, 1.0); }
	}
	return colour;
}

// The glass as it flies off the sun: a ring of pieces, farther and smaller the farther it has burst.
vec4 big_glass(vec2 q, float R, float burst, BigRamp c) {
	float turn = atan(q.y, q.x) / TAU * 11.0;
	float piece = floor(turn);
	float roll = big_hash(vec2(mod(piece + 11.0, 11.0), 2.0));
	float at = R * (0.95 + burst * (0.35 + 0.4 * roll));
	vec2 p = vec2((length(q) - at) / R, (fract(turn) - 0.5) * TAU / 11.0 * length(q) / R);
	float size = (0.13 + 0.08 * roll) * (1.0 - burst);
	float edge = abs(p.x + p.y * (roll - 0.5)) * 1.7 + abs(p.y);
	return edge > size ? vec4(0.0) : vec4(edge > size - 2.0 / R ? c.own_light : c.own, 1.0);
}

// The whole: `r` its hit radius in world units, `gem` how much of the shot's own gem is still seen.
vec4 big_colour(vec2 q, float R, float r, float t, float el, vec2 fly, BigRamp c) {
	vec2 stage = big_stage(r, el);
	vec4 colour = vec4(0.0);
	if (stage.x > 0.0) {
		colour = big_sun(q, R * mix(0.55, 1.0, stage.x), t, el, fly, c);
	}
	if (stage.x < 1.0) {
		if (stage.x > 0.0) {
			colour = big_over(colour, big_glass(q, R, stage.x, c));
		} else {
			colour = big_globe(q, R, t, el, stage.y, c);
		}
	}
	return colour;
}
