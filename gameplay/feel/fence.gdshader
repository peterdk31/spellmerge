// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// A fence between two shots (the Fence card; gameplay/feel/fence_looks.gd, one row a fence in one batch), in what
// its shots carry (the owner, 2026-12-28: "It then becomes electric if the shots are lightning infused? But it can
// also become a fire fence and a frost fence etc."), each told by its shape and how it moves, not its colour alone:
//
//   none       a taut glowing thread in its caster's colour, a bead of light running along it
//   fire       low flames that run along the line
//   frost      a thin ridge of ice crystals, still, a glint going over them
//   lightning  the zaps' bolt, held (`fence_bolt.gdshaderinc`)
//   void       a slit torn in the air, breathing, that draws motes into itself
//   water      a run of water with white caps, drops hopping off it
//   storm      strands of wind wound round the line, whirling along it
//   oil        a thick dark rope with a slow sheen, dripping
//   mend       a soft ribbon that small crosses rise from: it heals
//
// Each end's half is in that end's elements, from its shot inward in their order when it has several, and where two
// looks meet they are tied in a knot of both. What struck last flares, its end's half alone (`struck`). Flames, crystals, drops
// and crosses stand up on the screen whichever way the line runs, on the world's own art pixels.
//
// The row (FenceLooks._write): the quad lies along the line, FENCE_END past each end, as wide as its looks need.
//   colour r  each end's ramp (0-3 a hat's, 4 the enemies'), the first's + 8 x the second's  (n / LOOK_CHANNEL)
//   colour g, b  each end's elements, a digit each (E_*), the outermost the ones                (n / LOOK_CHANNEL)
//   colour a  how fresh the last strike is (0 to 255) + 256 when the second end struck          (n / LOOK_CHANNEL)
//   custom r  how much of the line is drawn, from its first end (0 to 1)
//   custom g  its seed; custom b how whole its look is (it shrinks and grows again as its elements change)

#include "res://core/projectiles/shot_palette.gdshaderinc"
#include "res://core/projectiles/ground_glare.gdshaderinc"
#include "res://core/projectiles/prop_tops.gdshaderinc"
#include "res://core/display/time_drain.gdshaderinc"
#include "res://gameplay/feel/fence_bolt.gdshaderinc"

uniform float sim_time = 0.0;
uniform float glow_strength = 1.0;
// How many times the lightning was rolled; how calm every fence is, 0 to 1 (many at once).
uniform float roll = 0.0;
uniform float calm = 0.0;

// As far as what stands on an end may reach, flaring.
const float FENCE_END = 18.0;
// The elements (FenceLooks.ELEMENTS, in order, from 1).
const float E_PLAIN = 1.0;
const float E_FIRE = 2.0;
const float E_FROST = 3.0;
const float E_LIGHTNING = 4.0;
const float E_VOID = 5.0;
const float E_WATER = 6.0;
const float E_STORM = 7.0;
const float E_OIL = 8.0;
const float E_MEND = 9.0;
// How high what stands on the line may be, and the most things a pixel is asked against.
const float STANDS = 14.0;
const int ASKED = 8;
// Mending is the green of what heals (content/cues/heal.tres), its crosses white.
const vec3 MEND_LIGHT = vec3(0.561, 0.93, 0.5);
const vec3 MEND_BASE = vec3(0.247, 0.68, 0.33);
const vec3 MEND_SHADOW = vec3(0.09, 0.26, 0.17);

// The line: its first end and its way; its length and how much is drawn; its elements; its ramps, its last strike
// and who struck; its seed and how whole it is; the longest stretch of lightning on it and that one's forks.
varying flat vec4 line;
varying flat vec4 nums;
varying flat vec4 marks;
varying flat vec4 bolt;
varying flat vec4 forks0;
varying flat vec4 forks1;
varying flat vec4 forks2;
varying vec3 ground;

float pow_ten(float k) {
	return k < 0.5 ? 1.0 : (k < 1.5 ? 10.0 : 100.0);
}

float element_of(float code, float k) {
	return mod(floor(code / pow_ten(k) + 0.001), 10.0);
}

float elements_in(float code) {
	return code < 9.5 ? 1.0 : (code < 99.5 ? 2.0 : 3.0);
}

// What the line is made of at `s` pixels along it: the element (x), and where its stretch begins and ends (y, z).
vec3 stretch_at(float s, vec4 of) {
	float len = of.x;
	if (of.z == of.w && of.z < 9.5) {
		return vec3(of.z, 0.0, len);
	}
	float half_way = len * 0.5;
	bool second = s > half_way;
	float code = second ? of.w : of.z;
	float other = second ? of.z : of.w;
	float t = second ? len - s : s;
	float n = elements_in(code);
	float each = half_way / n;
	float k = clamp(floor(t / each), 0.0, n - 1.0);
	float element = element_of(code, k);
	float from = k * each;
	float to = from + each;
	// The innermost of both ends the same: one stretch across the middle.
	float beyond = elements_in(other);
	if (k == n - 1.0 && element_of(other, beyond - 1.0) == element) {
		to = len - half_way / beyond * (beyond - 1.0);
	}
	return second ? vec3(element, len - to, len - from) : vec3(element, from, to);
}

// How far lightning `long` wanders: at least far enough to show its jags where it has only a part of the line.
float bolt_sway(float long) {
	float sway = bolt_wander(long, calm);
	return long < nums.y - 1.0 ? max(sway, 4.0) : sway;
}

void vertex() {
	float along = length(MODEL_MATRIX[0].xy);
	vec2 way = MODEL_MATRIX[0].xy / max(along, 0.0001);
	float len = max(along - 2.0 * FENCE_END, 0.01);
	line = vec4(MODEL_MATRIX[3].xy - way * len * 0.5, way);
	vec4 told = floor(COLOR * LOOK_CHANNEL + 0.5);
	nums = vec4(len, len * INSTANCE_CUSTOM.r, told.g, told.b);
	marks = vec4(told.r, told.a, INSTANCE_CUSTOM.g, INSTANCE_CUSTOM.b);
	// The longest stretch of lightning: at most three an end.
	bolt = vec4(0.0);
	for (int i = 0; i < 6; i++) {
		vec3 s = stretch_at((float(i) + 0.5) * len / 6.0, nums);
		s.z = min(s.z, nums.y);
		if (s.x == E_LIGHTNING && s.z - s.y > bolt.y - bolt.x) {
			bolt = vec4(s.y, s.z, 1.0, 0.0);
		}
	}
	float wander = bolt_sway(bolt.y - bolt.x);
	float now = floor(roll);
	forks0 = bolt_fork(0.0, bolt.y - bolt.x, now, wander, marks.z);
	forks1 = bolt_fork(1.0, bolt.y - bolt.x, now, wander, marks.z);
	forks2 = bolt_fork(2.0, bolt.y - bolt.x, now, wander, marks.z);
	ground.xy = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	ground.z = glare_at(ground.xy);
	TOPS_PLACE(ground.xy, ground.y);
}

// `over` in front of `under` (premultiplied).
vec4 in_front(vec4 over, vec4 under) {
	return over + under * (1.0 - over.a);
}

float roll_of(float a, float b, float c) {
	return hash_seeded(a, b, c, marks.z);
}

// How fresh a strike is at `s` along the line, 1 as it lands to 0: on the half of the end that struck.
float struck_at(float s) {
	float fresh = mod(marks.y, 256.0) / 255.0;
	if (nums.z == nums.w && nums.z < 9.5) {
		return fresh;
	}
	return (marks.y > 255.5) == (s > nums.x * 0.5) ? fresh : 0.0;
}

// How much of its size a thing standing at `s` of a stretch has: it comes up as the line grows past it, and stands
// lower beside a seam, so the knot between two looks is seen.
float grown_at(float s, vec3 stretch) {
	float seam = min(stretch.y > 0.5 ? s - stretch.y : 99.0, stretch.z < nums.x - 0.5 ? stretch.z - s : 99.0);
	return clamp((nums.y - s) / 6.0, 0.0, 1.0) * (0.35 + 0.65 * clamp(seam / 7.0, 0.0, 1.0)) * marks.w;
}

// The first of the things `apart` pixels apart that stand on the line and may reach the pixel `w` (from the line's
// first end), up to `high` above it and `wide` to a side, and how many: one after another toward the viewer, so the
// nearer is drawn over the farther (x: the first; y: the step to the next; z: how many).
vec3 standing_near(vec2 w, float apart, float high, float wide) {
	float foot = dot(w, line.zw);
	float under = dot(w + vec2(0.0, high), line.zw);
	float first = floor((min(foot, under) - wide) / apart);
	float last = floor((max(foot, under) + wide) / apart);
	return line.w >= 0.0 ? vec3(first, 1.0, last - first + 1.0) : vec3(last, -1.0, last - first + 1.0);
}

// The art pixel the point `s` along the line stands on, from the line's first end.
vec2 stands_on(float s) {
	return art_centre(line.xy + line.zw * s) - line.xy;
}

// Whether the line has `element` at `s`, drawn so far.
bool has_at(float element, float s, out vec3 stretch) {
	stretch = stretch_at(s, nums);
	return stretch.x == element && s >= 0.0 && s <= nums.y;
}

// The dark rim of a light thing on ground that glares: `far` pixels from its edge.
vec4 rim(float far, vec3 lo) {
	return ground.z > 0.0 && far < 1.0 ? vec4(lo * RIM_DEEP, 1.0) * ground.z : vec4(0.0);
}

vec4 light_round(vec3 c, float lit) {
	return shed_light(c * lit * glow_strength * (1.0 - 0.4 * calm), 0.0, ground.z);
}

// The ramp of the end `s` along the line is of.
int ramp_at(float s) {
	return int(s > nums.x * 0.5 ? floor(marks.x / 8.0 + 0.001) : mod(marks.x, 8.0));
}

vec4 thread(float s, float d, bool on_line, float time) {
	int ramp = ramp_at(s);
	vec3 hi = P_LIGHT[ramp];
	vec3 mid = P_BASE[ramp];
	vec3 lo = P_SHADOW[ramp];
	if (ramp == 4) {
		hi = drained(hi);
		mid = drained(mid);
		lo = drained(lo);
	}
	// Plucked as it strikes: it swings between its ends and comes to rest.
	float fresh = struck_at(s);
	float swing = 3.0 * fresh * fresh * sin(9.42478 * s / nums.x) * cos(time * 62.0);
	float off = abs(d - swing);
	float bead = abs(s - fract(time * 0.45 + marks.z * 0.37) * (nums.x + 24.0) + 12.0);
	float thick = 1.0 + (bead < 3.0 ? 0.5 : 0.0) + 0.5 * fresh;
	vec4 c = light_round(mid, (0.55 + 0.5 * fresh) * falloff(off, 7.0) + 0.7 * falloff(length(vec2(bead, off)), 7.0));
	if (!on_line || marks.w < 0.3) {
		return c;
	}
	if (off < 0.5) {
		return vec4(bead < 6.0 || fresh > 0.4 ? BONE_LIGHT : hi, 1.0);
	}
	if (off < thick) {
		return vec4(bead < 3.0 ? hi : mid, 1.0);
	}
	return in_front(rim(off - thick, lo), c);
}

vec4 flames(vec2 w, float s, float d, bool on_line, float time) {
	vec4 c = light_round(FIRE_BASE, (0.5 + 0.12 * sin(time * 17.0 + s * 0.2)) * falloff(abs(d), 11.0));
	if (on_line && abs(d) < 0.8 && marks.w > 0.3) {
		c = vec4(roll_of(floor(s), floor(time * 7.0), 3.0) < 0.35 ? FIRE_LIGHT : SHADES[0], 1.0);
	}
	vec3 near = standing_near(w, 3.5, STANDS, 3.0);
	for (int k = 0; k < ASKED; k++) {
		if (float(k) >= near.z) {
			break;
		}
		float i = near.x + near.y * float(k);
		float at = (i + 0.2 + 0.6 * roll_of(i, 0.0, 1.0)) * 3.5;
		vec3 stretch;
		if (!has_at(E_FIRE, at, stretch)) {
			continue;
		}
		vec2 q = w - stands_on(at);
		// The fire runs along the line: a crest of taller flames that goes by, over a flicker of each its own.
		float crest = 0.5 + 0.5 * sin(at * 0.16 - time * 7.0);
		float beat = time * 9.0 + roll_of(i, 0.0, 2.0) * 7.0;
		float flicker = mix(roll_of(i, floor(beat), 4.0), roll_of(i, floor(beat) + 1.0, 4.0), smoothstep(0.0, 1.0, fract(beat)));
		float high = (3.5 + 3.5 * crest + 3.5 * flicker) * (1.0 + 0.6 * struck_at(at)) * (1.0 - 0.3 * calm) * grown_at(at, stretch);
		float up = 0.5 - q.y;
		if (up < 0.0 || up > high + 4.0) {
			continue;
		}
		float share = up / max(high, 0.01);
		// Licked back along the way it runs.
		float x = q.x + up * up * 0.03 * sign(line.z + 0.001) - sin(time * 11.0 + i * 1.9 - up * 0.6) * up * 0.1;
		float wide = 2.4 * pow(max(1.0 - share, 0.0), 0.75) * min(0.65 + share * 1.6, 1.0);
		if (abs(x) < wide) {
			float heat = abs(x) / wide + share * 0.9;
			c = vec4(heat < 0.55 ? SPARK_LIGHT : (heat < 1.0 ? FIRE_LIGHT : (heat < 1.45 ? FIRE_BASE : SHADES[0])), 1.0);
		} else if (abs(x) < wide + 0.5 && share < 1.0) {
			c = vec4(SHADES[0] * mix(1.0, RIM_DEEP, ground.z), 1.0);
		} else if (abs(x) < 0.5 && abs(up - high - 1.0 - 2.5 * fract(beat)) < 0.5 && flicker > 0.45) {
			c = vec4(FIRE_LIGHT, 1.0);
		}
	}
	return c;
}

vec4 crystals(vec2 w, float s, float d, bool on_line, float time) {
	vec3 lo = SHADES[6];
	vec3 mid = SHADES[7];
	vec4 c = light_round(mid, 0.3 * falloff(abs(d), 9.0));
	if (on_line && abs(d) < 1.3 && marks.w > 0.3) {
		c = vec4(d * (line.z >= 0.0 ? 1.0 : -1.0) < -0.3 ? mid : lo, 1.0);
	}
	// A glint that goes over the ridge now and then, and over all of its end as it strikes.
	float glint = fract(time * 0.22 + marks.z * 0.61) * (nums.x + 60.0) - 20.0;
	vec3 near = standing_near(w, 4.0, STANDS, 3.5);
	for (int k = 0; k < ASKED; k++) {
		if (float(k) >= near.z) {
			break;
		}
		float i = near.x + near.y * float(k);
		float at = (i + 0.25 + 0.5 * roll_of(i, 1.0, 11.0)) * 4.0;
		vec3 stretch;
		if (!has_at(E_FROST, at, stretch)) {
			continue;
		}
		vec2 q = w - stands_on(at);
		float fresh = struck_at(at);
		float tall = roll_of(i, 2.0, 12.0);
		float high = (4.0 + 7.0 * tall * tall) * (1.0 + 0.3 * fresh) * (1.0 - 0.25 * calm) * grown_at(at, stretch);
		float up = 1.0 - q.y;
		if (up < 0.0 || up > high + 0.8) {
			continue;
		}
		// A shard leaning to one side, straight from its shoulders to its point: a lit face and a dark one.
		float lean = (roll_of(i, 3.0, 13.0) - 0.5) * 0.7;
		float x = q.x - lean * up;
		float wide = (1.3 + 1.1 * tall) * min((high - up) / max(high * 0.6, 0.01), 1.0);
		if (abs(x) < wide) {
			bool shines = abs(at - glint) < 4.0 || fresh > 0.5;
			c = vec4(x < -wide * 0.1 ? (shines ? vec3(1.0) : ICE_LIGHT) : (shines ? ICE_LIGHT : mid), 1.0);
		} else if (abs(x) < wide + 0.7) {
			c = vec4(lo * mix(0.8, RIM_DEEP, ground.z), 1.0);
		}
	}
	return c;
}

vec4 lightning(float s, float d, vec3 stretch) {
	vec3 mid = ARC_BASE;
	vec3 hi = ARC_LIGHT;
	vec3 hot = mix(hi, vec3(1.0), 0.5);
	float len = min(stretch.z, nums.y) - stretch.y;
	if (len <= 0.0) {
		return vec4(0.0);
	}
	vec2 p = art_centre(vec2(s - stretch.y, d));
	float now = floor(roll);
	float bright = roll_of(now, 0.0, 64.0) < 0.7 ? 0.9 : mix(0.6, 0.8, calm);
	bool strong = bright > 0.7;
	float thin = 2.0 * (1.0 - marks.w);
	float off = bolt_far(p, len, now, bolt_sway(len), marks.z) + thin;
	float fork = 1.0e9;
	if (bolt.z > 0.5 && stretch.y == bolt.x) {
		fork = min(min(bolt_fork_far(p, forks0), bolt_fork_far(p, forks1)), bolt_fork_far(p, forks2)) + 6.0 * calm + thin;
	}
	if (off < 1.0) {
		return vec4(strong ? hot : hi, 1.0);
	}
	if (fork < 0.75) {
		return vec4(strong ? hi : mid, 1.0);
	}
	if (off < 2.0 && roll_of(floor(p.x), now, 63.0) < 0.7 * (1.0 - calm)) {
		return vec4(strong ? hi : mid, 1.0);
	}
	if (fork < 1.5 && roll_of(floor(p.x + p.y), now, 66.0) < 0.3) {
		return vec4(mid, 1.0);
	}
	float lit = bright * (0.55 * falloff(off, 3.0) + 0.35 * falloff(off, 10.0) + 0.4 * falloff(fork, 4.0)) * (1.0 - 0.5 * calm);
	return in_front(rim(min(off - 2.0, fork - 0.75), SHADES[12]), shed_light(mix(mid, hi, 0.35) * lit * glow_strength, 0.0, ground.z));
}

vec4 slit(float s, float d, bool on_line, float time) {
	float fresh = struck_at(s);
	float ends = clamp(min(s, nums.y - s) / 8.0, 0.0, 1.0) * marks.w;
	float middle = (1.3 * sin(s * 0.13 + time * 1.4) + 0.8 * sin(s * 0.29 - time * 2.1)) * ends;
	float open = (0.7 + 1.5 * (0.5 + 0.5 * sin(s * 0.24 - time * 2.6)) + 1.8 * fresh) * ends;
	float off = abs(d - middle);
	vec4 c = shed_light(VOID_BASE * 0.4 * falloff(off, 11.0) * glow_strength, 0.45 * falloff(off, 8.0), ground.z);
	if (!on_line) {
		return c;
	}
	if (off < open) {
		return vec4(roll_of(floor(s * 0.5), floor(d + 40.0), 21.0) < 0.05 ? VOID_LIGHT : OUTLINE * 0.6, 1.0);
	}
	if (off < open + 0.6) {
		return vec4(sin(s * 0.5 + time * 4.0) > -0.3 ? VOID_LIGHT : VOID_BASE, 1.0);
	}
	if (off < open + 1.2) {
		return vec4(VOID_BASE * mix(1.0, RIM_DEEP, ground.z), 1.0);
	}
	// Motes drawn in from both sides, faster the nearer they are.
	float slot = floor(s / 6.0);
	float side = d < middle ? 0.0 : 1.0;
	float life = time * 0.9 + roll_of(slot, side, 22.0);
	float age = fract(life);
	float at = (slot + 0.15 + 0.7 * roll_of(slot, side + 2.0 * floor(life), 23.0)) * 6.0;
	float from_it = open + 11.0 * (1.0 - age * age);
	if (abs(s - at) < 0.5 && off > from_it && off < from_it + 1.0 + 3.0 * age && ends > 0.5) {
		return vec4(age > 0.5 ? VOID_LIGHT : VOID_BASE, 1.0);
	}
	return c;
}

vec4 stream(vec2 w, float s, float d, bool on_line, float time) {
	float fresh = struck_at(s);
	float middle = (1.4 + 1.6 * fresh) * sin(s * 0.21 - time * 7.5) * marks.w;
	float wide = (1.6 + 0.6 * sin(s * 0.47 - time * 11.0) + 0.8 * fresh) * marks.w;
	// Its lit side is the one toward the top of the screen.
	float up = (d - middle) * (line.z >= 0.0 ? -1.0 : 1.0);
	vec4 c = light_round(WATER_BASE, 0.32 * falloff(abs(up), 9.0));
	if (on_line && abs(up) < wide) {
		bool cap = fract((s - time * 38.0) / 17.0) < 0.3;
		c = vec4(up > wide - 0.9 ? (cap ? vec3(0.95, 1.0, 0.98) : WATER_LIGHT) : (cap && up > 0.0 ? WATER_LIGHT : WATER_BASE), 1.0);
	} else if (on_line && abs(up) < wide + 0.6) {
		c = vec4(SHADES[18] * mix(1.0, RIM_DEEP, ground.z), 1.0);
	}
	vec3 near = standing_near(w, 8.0, STANDS, 4.0);
	for (int k = 0; k < ASKED; k++) {
		if (float(k) >= near.z) {
			break;
		}
		float i = near.x + near.y * float(k);
		float life = time * 1.5 + roll_of(i, 0.0, 31.0);
		float age = fract(life);
		float at = (i + roll_of(i, floor(life), 32.0)) * 8.0;
		vec3 stretch;
		if (!has_at(E_WATER, at, stretch) || roll_of(i, floor(life), 33.0) > 0.75 - 0.4 * calm) {
			continue;
		}
		// A drop hops off it along the way it runs, and falls back in.
		vec2 hop = stands_on(at) + vec2((age - 0.5) * 6.0 * sign(line.z + 0.001), -2.0 - (6.0 + 5.0 * roll_of(i, floor(life), 34.0)) * 4.0 * age * (1.0 - age) * grown_at(at, stretch));
		vec2 q = abs(w - hop);
		if (max(q.x, q.y) < 0.8) {
			c = vec4(w.y < hop.y ? vec3(0.95, 1.0, 0.98) : WATER_LIGHT, 1.0);
		} else if (max(q.x, q.y) < 1.3 && min(q.x, q.y) < 0.8) {
			c = vec4(SHADES[18], 1.0);
		}
	}
	return c;
}

vec4 whirl(float s, float d, bool on_line, float time) {
	float fresh = struck_at(s);
	vec4 c = light_round(SHADES[4], 0.22 * falloff(abs(d), 10.0));
	if (!on_line) {
		return c;
	}
	float out_to = (3.4 + 0.8 * sin(s * 0.09 - time * 3.0) + 2.2 * fresh) * (1.0 - 0.25 * calm) * marks.w * clamp(min(s, nums.y - s) / 6.0 + 0.2, 0.0, 1.0);
	float dark = 9.0;
	// Three strands of wind wound round the line: before it they are bright, behind it dim.
	for (int j = 0; j < 3; j++) {
		float turn = s * 0.27 - time * 13.0 + float(j) * 2.0944;
		float reach = out_to * (0.75 + 0.25 * float(j));
		float slope = reach * 0.27 * cos(turn);
		float off = abs(d - reach * sin(turn)) / sqrt(1.0 + slope * slope);
		bool front = cos(turn) > 0.0;
		// Each strand in gusts, with gaps between them that go by.
		float gust = fract((s - time * 60.0) / 34.0 + float(j) * 0.37);
		if (gust < 0.8) {
			if (off < (front ? 1.0 : 0.6)) {
				if (front || dark > 1.0) {
					c = vec4(front ? (gust > 0.5 ? vec3(1.0, 0.99, 0.9) : SPARK_LIGHT) : SHADES[3], 1.0);
				}
				dark = front ? 0.0 : dark;
			} else if (front) {
				dark = min(dark, off);
			}
		}
	}
	// Its bright strands are nearly the colour of bright sand: there a whole dark pixel rims them.
	if (dark > 0.0 && dark < mix(1.3, 2.0, ground.z) && (c.a < 0.9 || ground.z > 0.5)) {
		c = in_front(vec4(mix(SHADES[3], OUTLINE, 0.75 * ground.z), 1.0) * mix(0.55, 1.0, ground.z), c);
	}
	return c;
}

vec4 rope(vec2 w, float s, float d, bool on_line, float time) {
	float fresh = struck_at(s);
	float bulge = 0.5 + 0.5 * sin(s * 0.19 - time * 1.1 + 1.3 * sin(s * 0.07 + marks.z));
	float wide = (1.5 + 1.7 * bulge * bulge + 1.3 * fresh) * marks.w;
	float up = d * (line.z >= 0.0 ? -1.0 : 1.0);
	vec4 c = light_round(OIL_LIGHT, 0.14 * falloff(abs(d), 8.0));
	if (on_line && abs(up) < wide) {
		float sheen = fract((s + time * 5.0) / 23.0);
		c = vec4(up > wide - 1.0 ? (sheen < 0.72 ? OIL_LIGHT : OIL_BASE) : (up > wide - 1.6 && sheen < 0.3 ? SPARK_LIGHT : (up > -wide * 0.35 ? OIL_BASE : OIL_SHADOW)), 1.0);
	} else if (on_line && abs(up) < wide + 0.6) {
		c = vec4(OUTLINE, 1.0);
	}
	// Drops that hang from it, let go and fall: asked against as things standing on it, turned over.
	vec3 near = standing_near(vec2(w.x, w.y - STANDS), 9.0, STANDS, 2.0);
	for (int k = 0; k < ASKED; k++) {
		if (float(k) >= near.z) {
			break;
		}
		float i = near.x + near.y * float(k);
		float life = time * 0.55 + roll_of(i, 0.0, 41.0);
		float age = fract(life);
		float at = (i + 0.2 + 0.6 * roll_of(i, floor(life), 42.0)) * 9.0;
		vec3 stretch;
		if (!has_at(E_OIL, at, stretch)) {
			continue;
		}
		float hangs = min(age / 0.6, 1.0);
		float falls = max(age - 0.6, 0.0) / 0.4;
		float low = 2.0 + 3.0 * hangs + 7.0 * falls * falls;
		vec2 q = w - stands_on(at);
		float size = (0.6 + 0.8 * hangs) * (1.0 - 0.7 * falls * falls) * grown_at(at, stretch);
		if (length(q - vec2(0.0, low)) < size || (falls <= 0.0 && abs(q.x) < 0.5 && q.y > 1.0 && q.y < low)) {
			c = vec4(q.x < -0.2 ? OIL_LIGHT : OIL_BASE, 1.0);
		} else if (length(q - vec2(0.0, low)) < size + 0.6) {
			c = vec4(OUTLINE, 1.0);
		}
	}
	return c;
}

vec4 mending(vec2 w, float s, float d, bool on_line, float time) {
	float fresh = struck_at(s);
	float sway = 1.3 * sin(s * 0.14 - time * 1.8) * clamp(min(s, nums.y - s) / 8.0, 0.0, 1.0);
	float off = abs(d - sway);
	vec4 c = light_round(MEND_LIGHT, (0.4 + 0.1 * sin(time * 2.6) + 0.4 * fresh) * falloff(off, 11.0));
	if (on_line && marks.w > 0.3) {
		if (off < 0.5) {
			c = vec4(MEND_LIGHT, 1.0);
		} else if (off < 1.2) {
			c = vec4(MEND_BASE, 1.0);
		} else {
			c = in_front(rim(off - 1.2, MEND_SHADOW), c);
		}
	}
	vec3 near = standing_near(w, 9.0, STANDS + 2.0, 3.5);
	for (int k = 0; k < ASKED; k++) {
		if (float(k) >= near.z) {
			break;
		}
		float i = near.x + near.y * float(k);
		float life = time * 0.6 + roll_of(i, 0.0, 51.0);
		float age = fract(life);
		float at = (i + 0.15 + 0.7 * roll_of(i, floor(life), 52.0)) * 9.0;
		vec3 stretch;
		if (!has_at(E_MEND, at, stretch)) {
			continue;
		}
		// A cross that rises off the line, opens and closes.
		vec2 q = abs(w - stands_on(at) - vec2(0.0, -2.0 - floor(18.0 * age) * 0.5));
		float arm = (2.3 + 0.8 * fresh) * min(sin(3.14159 * age) * 1.5, 1.0) * (1.0 - 0.25 * calm) * grown_at(at, stretch);
		if (max(q.x, q.y) < arm && min(q.x, q.y) < 0.8) {
			c = vec4(BONE_LIGHT, 1.0);
		} else if (max(q.x, q.y) < arm + 0.5 && min(q.x, q.y) < 1.3) {
			c = vec4(ground.z > 0.5 ? MEND_SHADOW : MEND_BASE, 1.0);
		}
	}
	return c;
}

vec4 look_of_element(vec3 stretch, vec2 w, float s, float d, bool own, float time) {
	bool on_line = own && s >= 0.0 && s <= nums.y;
	float e = stretch.x;
	if (e == E_FIRE) {
		return flames(w, s, d, on_line, time);
	}
	if (e == E_FROST) {
		return crystals(w, s, d, on_line, time);
	}
	if (e == E_LIGHTNING) {
		return own ? lightning(s, d, stretch) : vec4(0.0);
	}
	if (e == E_VOID) {
		return slit(s, d, on_line, time);
	}
	if (e == E_WATER) {
		return stream(w, s, d, on_line, time);
	}
	if (e == E_STORM) {
		return whirl(s, d, on_line, time);
	}
	if (e == E_OIL) {
		return rope(w, s, d, on_line, time);
	}
	if (e == E_MEND) {
		return mending(w, s, d, on_line, time);
	}
	return thread(s, d, on_line, time);
}

// The light of what stands at `s`, for the knot: its element's, or its thread's.
vec3 light_of(float element, float s) {
	if (element == E_FIRE) {
		return FIRE_LIGHT;
	}
	if (element == E_FROST) {
		return ICE_LIGHT;
	}
	if (element == E_LIGHTNING) {
		return ARC_LIGHT;
	}
	if (element == E_VOID) {
		return VOID_LIGHT;
	}
	if (element == E_WATER) {
		return WATER_LIGHT;
	}
	if (element == E_STORM) {
		return SPARK_LIGHT;
	}
	if (element == E_OIL) {
		return OIL_LIGHT;
	}
	if (element == E_MEND) {
		return MEND_LIGHT;
	}
	return P_BASE[ramp_at(s)];
}

// Where two looks meet, at `s` from the seam `at`: a knot, each half in its own side's light, that beats.
vec4 knot(float s, float d, float at, float time) {
	float far = abs(s) + abs(d);
	float size = 3.0 + 0.5 * sin(time * 6.0) + struck_at(at + s);
	if (far < size) {
		return vec4(far < 1.2 ? vec3(1.0) : light_of(stretch_at(at + (s < 0.0 ? -1.0 : 1.0), nums).x, at + s), 1.0);
	}
	return far < size + 1.2 ? vec4(OUTLINE, 1.0) : vec4(0.0);
}

void fragment() {
	vec2 w = art_centre(ground.xy) - line.xy;
	float s = dot(w, line.zw);
	float d = dot(w, vec2(-line.w, line.z));
	float time = mod(sim_time, 1024.0);
	vec4 shown = vec4(0.0);
	if (nums.y > 0.0 && s > -FENCE_END && s < nums.y + FENCE_END) {
		vec3 here = stretch_at(clamp(s, 0.0, nums.y), nums);
		shown = look_of_element(here, w, s, d, true, time);
		// Light ends with the line.
		float past = max(-s, s - nums.y);
		if (past > 0.0 && shown.a < 0.9) {
			shown *= falloff(past, 7.0);
		}
		if (nums.z != nums.w || nums.z > 9.5) {
			// What stands farther down the line may reach over this pixel, across a seam.
			vec3 below = stretch_at(clamp(s + 8.0 * line.w, 0.0, nums.y), nums);
			if (below.x != here.x) {
				vec4 over = look_of_element(below, w, s, d, false, time);
				shown = over.a > 0.9 ? over : shown;
			}
			float seam = here.y > 0.5 && s - here.y < here.z - s ? here.y : here.z;
			if (seam > 0.5 && seam < nums.x - 0.5 && seam < nums.y) {
				shown = in_front(knot(s - seam, d, seam, time), shown);
			}
		}
	}
	COLOR = shown;
	COLOR *= tops_shown();
}
