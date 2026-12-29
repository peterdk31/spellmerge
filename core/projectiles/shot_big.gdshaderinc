// SPDX-License-Identifier: GPL-3.0-or-later
// How a player's biggest shots are drawn (docs/CARRIERS.md, "Size"): a SUN of their element, by their exact hit radius (the
// row's, so a shot that grows in flight goes through it without a jump). From BIG_FROM the shot's gem kindles and its fire
// wraps round it, whole from BIG_WHOLE on. Its face is as wide as it hits, a crust of its element with the floor seen
// between (what is under it must be read); round it a ring, and a thin fire that streams back as it flies, its tips the
// ring's: the player's colour, kept apart from the element's by a dark line.
// Every element has a face and a fire of its own (`sun_face`, `sun_fire`); a shot of none is its player's own star.
// Only a player's: an enemy's is never one (its moon and its eye: shot_orb.gdshaderinc).
// `q` is an art pixel's place from its middle, `R` its drawn radius in art pixels. Include `shot_palette.gdshaderinc` first.

const float BIG_FROM = 14.0;
const float BIG_WHOLE = 30.0;
// How far its fire reaches, in its radii: the quad's half size.
const float BIG_REACH = 1.8;

const float EL_PLAIN = 0.0;
const float EL_FIRE = 1.0;
const float EL_FROST = 2.0;
const float EL_BOLT = 3.0;
const float EL_VOID = 4.0;
const float EL_WATER = 5.0;
const float EL_STORM = 6.0;
const float EL_OIL = 7.0;
const float EL_MEND = 8.0;

// The element a look shows: its first by this order.
float big_element(vec3 b) {
	return bit_set(b, L_PULL) ? EL_VOID : bit_set(b, L_SPARKS) ? EL_BOLT : bit_set(b, L_FLECKS) ? EL_FROST : bit_set(b, L_EMBERS) ? EL_FIRE : bit_set(b, L_GUSTS) ? EL_STORM : bit_set(b, L_DROPS) ? EL_WATER : bit_set(b, L_SLICK) ? EL_OIL : bit_set(b, L_MOTES) ? EL_MEND : EL_PLAIN;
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

// A shot's colours: its element's ramp, white-hot first, and its player's.
struct BigRamp {
	vec3 white;
	vec3 light;
	vec3 base;
	vec3 dark;
	vec3 own_light;
	vec3 own;
};

// The fire every sun boils with, along its cells' borders, at `s` as below.
float sun_boil(vec2 s, float t) {
	float z = sqrt(max(1.0 - dot(s, s), 0.0));
	vec2 c = s / (0.55 + 0.45 * z) * 3.4;
	float boil = 0.62 * big_noise(c + vec2(t * 0.8, -t * 0.3)) + 0.38 * big_noise(c * 2.1 - vec2(t * 0.9, t * 0.5));
	return 1.0 - abs(boil - 0.5) * 5.5;
}

// How hot its element's own sign on the face is at `s` (its middle 0, its rim 1, a pixel `px` wide): above 1.35 white-hot, 0.9 light, 0.55 base; fire has none.
float sun_face(vec2 s, float px, float t, float el) {
	float r = length(s);
	float turn = atan(s.y, s.x) / TAU;
	if (el == EL_FROST) {
		// A snow crystal, six arms with three barbs each, turning slowly.
		float w = PI / 3.0;
		float a = abs(mod(atan(s.y, s.x) + t * 0.25, w) - w * 0.5);
		vec2 f = r * vec2(cos(a), sin(a));
		float k = f.x - 0.3;
		float at = clamp(floor(k / 0.19), 0.0, 2.0);
		k -= at * 0.19;
		float barb = k > 0.0 && k < 0.19 ? abs(f.y - k * 1.1) : 9.0;
		float near = min(f.y, barb) / px;
		return r < 0.15 ? 1.4 : f.x > 0.86 ? 0.0 : near < 1.6 ? 1.4 : near < 3.0 ? 1.0 : near < 4.5 ? 0.6 : 0.0;
	}
	if (el == EL_BOLT) {
		// Arcs from its heart to its rim, rolled again ten times a second: the arm nearest the pixel.
		float beat = floor(t * 10.0);
		float arm = floor((turn - t * 0.04) * 5.0 + 0.5);
		float dir = TAU * (arm / 5.0 + 0.11 * (big_hash(vec2(beat, mod(arm, 5.0))) - 0.5) + t * 0.04);
		vec2 way = vec2(cos(dir), sin(dir));
		float along = max(dot(s, way), 0.0);
		vec2 seeds = vec2(floor(along * 7.0), beat + mod(arm, 5.0) * 7.0);
		float off = (mix(big_hash(seeds), big_hash(seeds + vec2(1.0, 0.0)), fract(along * 7.0)) - 0.5) * 0.34 * min(along * 3.0, 1.0);
		float near = abs(dot(s, vec2(-way.y, way.x)) - off) / px;
		return r < 0.14 || near < 1.5 ? 1.4 : near < 3.0 || r < 0.2 ? 1.0 : near < 4.5 ? 0.6 : 0.0;
	}
	if (el == EL_VOID) {
		// Arms wound into its dark heart (drawn by `sun`).
		float arm = fract(turn * 3.0 + 1.3 * log(r + 0.05) - t * 0.35 + 9.0);
		return arm > 0.45 ? 0.0 : arm > 0.16 && arm < 0.29 ? 1.0 : 0.6;
	}
	if (el == EL_WATER) {
		// Swell upon swell rolling down it, foam on their crests.
		float swell = fract(s.y * 2.6 - t * 0.55 + 0.45 * sin(s.x * 4.5 + t * 1.3) + 0.35 * big_noise(s * 3.0 + t * 0.4));
		return swell > 0.4 ? 0.0 : swell < 0.1 ? 1.4 : swell < 0.22 ? 1.0 : 0.6;
	}
	if (el == EL_STORM) {
		// Bands of wind round a calm eye, thin and fast.
		float band = fract(turn * 2.0 - 2.6 * r + t * 1.1 + 0.25 * big_noise(s * 4.0) + 9.0);
		return r < 0.2 || band > 0.42 ? 0.0 : band < 0.1 ? 1.4 : band < 0.24 ? 1.0 : 0.6;
	}
	if (el == EL_OIL) {
		// A slick's rings, creeping.
		float rings = fract((big_noise(s * 1.7 + vec2(t * 0.16, -t * 0.1)) + 0.4 * big_noise(s * 3.4 - t * 0.12)) * 4.0);
		return rings > 0.5 ? 0.0 : rings < 0.12 ? 1.0 : 0.6;
	}
	if (el == EL_MEND) {
		// A flower of five petals within five, breathing.
		float open = abs(cos((turn * 5.0 + t * 0.1) * PI));
		float wide = (0.42 + 0.46 * open) * (0.95 + 0.05 * sin(t * 2.2));
		float within = (0.2 + 0.28 * (1.0 - open)) * (0.95 + 0.05 * sin(t * 2.2 + 1.0));
		float near = min(abs(r - wide), abs(r - within)) / px;
		return r < 0.11 ? 1.4 : near < 1.6 ? 1.4 : near < 3.2 ? 1.0 : r < within ? 0.6 : 0.0;
	}
	if (el == EL_PLAIN) {
		// The shot's own gem, turning over, and eight rays out of it.
		float w = cos(t * 1.6);
		float gem = abs(s.x) / max(abs(w), 0.2) * 1.2 + abs(s.y);
		float ray = min(min(abs(s.x), abs(s.y)), abs(abs(s.x) - abs(s.y)) * 0.707) / px;
		return gem < 0.5 ? (gem > 0.43 ? 0.6 : s.x * sign(w) + s.y * 0.6 < 0.0 ? 1.4 : 1.0) : ray < 1.6 && r > 0.55 && r < 0.84 + 0.06 * sin(t * 4.0) ? 1.0 : 0.0;
	}
	return 0.0;
}

// How hot its fire is, `u` of the way out (0 to 1) at `p` (in its radii), flying along `fly`: at 0 and below there is none.
float sun_fire(vec2 p, float u, vec2 fly, float t, float el) {
	vec2 along = vec2(dot(p, fly), dot(p, vec2(-fly.y, fly.x)));
	float ragged;
	if (el == EL_FROST) {
		// Icicles.
		float turn = atan(p.y, p.x) / TAU * 22.0;
		float spike = big_hash(vec2(mod(floor(turn) + 22.0, 22.0), floor(t * 2.0 + big_hash(vec2(floor(turn), 3.0)))));
		ragged = (0.45 + 0.65 * spike) * (1.0 - abs(fract(turn) - 0.5) * 1.5);
	} else if (el == EL_BOLT) {
		// Forks that jump.
		vec2 jumps = along * 5.0 + vec2(big_hash(vec2(floor(t * 12.0), 1.0)), big_hash(vec2(floor(t * 12.0), 2.0))) * 9.0;
		ragged = 1.25 - abs(big_noise(jumps) - 0.5) * 3.6;
	} else if (el == EL_STORM) {
		// Streaks of wind.
		ragged = big_noise(vec2(along.x * 1.6 + t * 7.0, along.y * 9.0)) * 1.3;
	} else if (el == EL_WATER || el == EL_OIL || el == EL_MEND) {
		// Round drops and tongues, oil's slow and thick, mend's drifting.
		float pace = el == EL_WATER ? 3.4 : el == EL_OIL ? 1.0 : 1.6;
		ragged = smoothstep(0.2, 0.8, big_noise(along * 3.6 + vec2(t * pace, 0.0))) * 1.15;
	} else {
		// Flames; void's curl in instead of streaming off.
		vec2 s = p * 5.0 + (el == EL_VOID ? vec2(-p.y, p.x) * u * 4.0 + vec2(t * 1.3, -t * 0.9) : fly * t * 5.0);
		ragged = (0.65 * big_noise(s) + 0.35 * big_noise(s * 2.3 + 5.0)) * 1.4;
	}
	return ragged - u;
}

// A pixel of a fire this hot: the element's, a dark line, then the player's tips.
vec4 sun_flame(float heat, BigRamp c) {
	return heat <= 0.0 ? vec4(0.0) : vec4(heat > 0.64 ? c.light : heat > 0.36 ? c.base : heat > 0.27 ? OUTLINE : heat > 0.12 ? c.own_light : c.own, 1.0);
}

// The sun, `lit` (0 to 1) how far it has kindled: at 0 its ring alone.
vec4 big_sun(vec2 q, float R, float t, float el, vec2 fly, float lit, BigRamp c) {
	float d = length(q);
	float ring = clamp(R * 0.05, 2.0, 4.0);
	if (d > R + 1.0) {
		// Short in front, longer behind.
		float back = 0.5 - 0.5 * dot(q / d, fly);
		float u = (d - R - 1.0) / (R * (0.2 + 0.56 * back * back) * max(lit, 0.01));
		return u > 1.0 ? vec4(0.0) : sun_flame(sun_fire(q / R, u, fly, t, el), c);
	}
	float face = R - ring;
	if (d > face) {
		return vec4(d > R || d < face + 1.0 ? OUTLINE : d > R - ring * 0.4 ? c.own : c.own_light, 1.0);
	}
	vec2 s = q / face;
	// It burns hotter toward its rim; but for fire's own the middle is its sign's.
	float out_at = d / face;
	float fire = sun_boil(s, t) + 0.8 * smoothstep(0.6, 1.0, out_at) - (el == EL_FIRE ? 0.0 : 1.1 * (1.0 - smoothstep(0.5, 0.92, out_at)));
	float heat = max(sun_face(s, 1.0 / face, t, el), fire) - (1.0 - lit) * 0.9;
	if (el == EL_VOID && d < face * 0.27) {
		return d < face * 0.23 ? vec4(OUTLINE, 1.0) : vec4(c.light, 1.0);
	}
	float veil = 0.3 * lit;
	return heat > 1.35 ? vec4(c.white, 1.0) : heat > 0.9 ? vec4(c.light, 1.0) : heat > 0.55 ? vec4(c.base, 1.0) : vec4((el == EL_VOID ? OUTLINE : mix(c.dark, c.base, 0.35)) * veil, veil);
}

#ifdef BIG_LOOK
// The gem of a shot just short of a giant, as the head's shader draws a bead of its zoom (`fragment`), to the pixel.
vec4 big_gem(vec2 q, float d, float hits, float el, BigRamp c) {
	float z = floor(hits * 0.25 + 0.5);
	float r = 0.6 + 0.9 * z;
	float lit = q.x + q.y;
	bool heart = el == EL_VOID;
	vec4 white = vec4(heart ? OUTLINE : c.white, 1.0);
	vec4 light = vec4(heart ? VOID_LIGHT : c.light, 1.0);
	vec4 base = vec4(heart ? VOID_BASE : c.base, 1.0);
	vec4 dark = vec4(heart ? VOID_BASE : c.dark, 1.0);
	vec2 a = abs(q);
	if (d <= r) {
		bool middle = heart ? d <= r - 2.0 : q == vec2(0.0) || (d <= r - HEAD_FACET(r) && lit <= 0.0);
		return middle ? white : d > r - HEAD_FACET(r) && lit > 0.0 ? base : light;
	}
	if (HEAD_RAY(a, r, 2.0 * z + 0.5)) {
		return HEAD_RAY((a + step(vec2(0.5), a)), r, 2.0 * z + 0.5) ? light : base;
	}
	return d <= r + EDGE_WIDE || HEAD_RAY_EDGE(a, 2.0 * z + 0.5) ? vec4(dark.rgb * EDGE_DEEP, 1.0) : vec4(0.0);
}
#endif

// The whole, `hits` its hit radius in world units, `body` how far `q` is from the middle by its gem's own measure: the gem it
// opens from fades in it. Nothing in a shader without the look (no BIG_LOOK), so it costs those nothing.
vec4 big_colour(vec2 q, float body, float R, float hits, float t, float el, vec2 fly, float lit, BigRamp c) {
#ifdef BIG_LOOK
	vec4 sun = big_sun(q, R, t, el, fly, lit, c);
	float gem = 1.0 - smoothstep(BIG_FROM, BIG_FROM + 5.0, hits);
	return gem > 0.0 ? mix(sun, big_gem(q, body, hits, el, c), gem) : sun;
#else
	return vec4(0.0);
#endif
}
