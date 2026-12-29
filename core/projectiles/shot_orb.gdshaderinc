// SPDX-License-Identifier: GPL-3.0-or-later
// How an orb is drawn (`StaffBase.throws_orbs`), by how big it is: three sizes, each with a form of its own, so the eye
// reads a room of them at once (docs/milestones/wizard-boss.md, "The sizes of his shots").
//   small  a bright core in a body: the thread of a pattern
//   large  from ORB_LARGE on: a wheel of a clock turning in it round a star that turns the other way; with void in it a
//          gem whose facets catch the light one after another: a wall one walks between
//   huge   from ORB_HUGE on: a silver moon, round in five steps of light, with few craters; with void in it an eye that
//          looks where it flies, and blinks
//   a leaf  of any size, with the flag LEAF (`StaffBase.throws_leaves`): clipped from a hedge, turning
//   a fish  of any size, with LEAF and a drip or a ripple (`StaffBase.throws_fish`): out of the sea, swimming the way it
//          flies, silver or coral
// With void in it a small or a large one has four points. `q` is an art pixel's place from its middle, `body` its radius
// in art pixels, `turn` the way (cos, sin) its inside has turned to (an eye's: the way it looks), `beat` 0 to 1 (an eye's:
// how far open it is).

const float ORB_LARGE = 4.0;
const float ORB_HUGE = 9.0;
const float ORB_ROUND = -1.0;
const float ORB_STAR = -2.0;
const float ORB_ARCS = -3.0;
const float ORB_STAR_ARCS = -4.0;
const float ORB_MOON = -5.0;
const float ORB_EYE = -6.0;
const float ORB_LEAF = -7.0;
// A leaf's colours: a silver edge, a white vein that swells in its middle, and its halves, of which the one toward the
// light is nearly as pale as an orb.
const vec3 LEAF_VEIN = vec3(1.0, 1.0, 0.965);
const vec3 LEAF_EDGE = vec3(0.957, 0.992, 0.780);
const vec3 LEAF_LIT = vec3(0.890, 0.957, 0.545);
const vec3 LEAF_SHADE = vec3(0.561, 0.702, 0.275);
const vec3 LEAF_RIM = vec3(0.055, 0.086, 0.094);
// How long and how wide it is to its body's radius: the round it hits with is as wide as the leaf is across its narrow
// way, its rim counted, so nothing it hits is past what is drawn.
const vec2 LEAF_SPAN = vec2(1.36, 0.9);

// A fish: a back, sides, a belly, and a rim darker than any floor; silver, then coral.
const float ORB_FISH = -8.0;
const float ORB_FISH_CORAL = -9.0;
const vec3 FISH_BACK = vec3(0.055, 0.420, 0.475);
const vec3 FISH_SIDE = vec3(0.322, 0.835, 0.812);
const vec3 FISH_CORAL_BACK = vec3(0.690, 0.106, 0.180);
const vec3 FISH_CORAL_SIDE = vec3(1.0, 0.420, 0.298);
const vec3 FISH_BELLY = vec3(1.0, 0.996, 0.945);
const vec3 FISH_RIM = vec3(0.043, 0.067, 0.129);
// Its body's middle, its half length and half height, where its tail ends and how high that is, to its body's radius: the
// round it hits with lies inside it.
const float FISH_MIDDLE = 0.2;
const vec2 FISH_SPAN = vec2(1.3, 0.94);
const vec2 FISH_TAIL = vec2(-1.95, 0.8);
// Its box to its body's radius.
const float FISH_REACH = 2.0;

// Its form by its zoom and whether void is in it.
float orb_form(float steps, bool pull) {
	return steps >= ORB_HUGE ? (pull ? ORB_EYE : ORB_MOON) : steps >= ORB_LARGE ? (pull ? ORB_STAR_ARCS : ORB_ARCS) : pull ? ORB_STAR : ORB_ROUND;
}

// How far out a pixel is, as a part of its body's edge there: a star's is drawn in between its points.
float orb_far(vec2 q, float form) {
	vec2 a = abs(q);
	return form == ORB_STAR || form == ORB_STAR_ARCS ? (a.x + a.y) * 0.62 + max(a.x, a.y) * 0.12 : length(q);
}

// The moon's five steps of light, and its halo.
const vec3 MOON_A = vec3(0.957, 0.969, 1.0);
const vec3 MOON_B = vec3(0.776, 0.816, 0.902);
const vec3 MOON_C = vec3(0.561, 0.604, 0.741);
const vec3 MOON_D = vec3(0.365, 0.388, 0.553);
const vec3 MOON_E = vec3(0.224, 0.224, 0.376);
const vec3 MOON_LIT = vec3(-0.52, -0.58, 0.63);

// The step of light (0 the brightest) a crater at `c`, `r` wide, adds at `s`: its near side lies in shade, its far wall
// and the rim before it are lit.
float crater(vec2 s, vec2 c, float r) {
	vec2 v = s - c;
	float l = length(v) / r;
	float away = dot(v, MOON_LIT.xy) / (r * 0.78);
	if (l < 1.0) {
		return away > 0.35 ? 2.0 : away < -0.55 ? -1.0 : 1.0;
	}
	return l < 1.25 && away > 0.5 ? -1.0 : 0.0;
}

vec4 moon_colour(vec2 q, vec2 turn, float body) {
	vec2 s = q / body;
	float d = dot(vec3(s, sqrt(max(1.0 - dot(s, s), 0.0))), MOON_LIT);
	float step_of = d > 0.86 ? 0.0 : d > 0.6 ? 1.0 : d > 0.32 ? 2.0 : d > 0.02 ? 3.0 : 4.0;
	// Its craters go round with it, their light stays where it is.
	mat2 on = mat2(turn, vec2(-turn.y, turn.x));
	step_of += crater(s, on * vec2(0.3, 0.16), 0.24) + crater(s, on * vec2(-0.36, -0.2), 0.15) + crater(s, on * vec2(-0.12, 0.52), 0.1);
	return vec4(step_of < 0.5 ? MOON_A : step_of < 1.5 ? MOON_B : step_of < 2.5 ? MOON_C : step_of < 3.5 ? MOON_D : MOON_E, 1.0);
}

vec4 eye_colour(vec2 q, float body, vec2 looks, float open, vec4 light, vec4 white, vec4 base, vec4 dark) {
	vec2 s = q / body;
	float part = length(s);
	if (part > 0.92) {
		return light;
	}
	vec4 skin = vec4(mix(base.rgb, dark.rgb, 0.62), 1.0);
	float lid = 0.6 * (1.0 - s.x * s.x * 1.25) * open;
	if (abs(s.y) > lid || lid <= 0.0) {
		// Its lids: a bright edge, and a fold over the upper one.
		float over = abs(s.y) - max(lid, 0.0);
		return over < 0.06 && abs(s.x) < 0.9 ? light : over > 0.15 && over < 0.2 && s.y < 0.0 && abs(s.x) < 0.7 ? base : skin;
	}
	vec4 ball = vec4(dark.rgb, 1.0);
	vec2 p = s - looks * vec2(0.24, 0.14);
	float iris = length(p);
	// The upper lid's shade lies on it.
	bool shaded = s.y < -lid + 0.14;
	if (iris < 0.42) {
		if (length(p - vec2(-0.15, -0.17)) < 0.065 || length(p - vec2(0.13, 0.17)) < 0.035) {
			return white;
		}
		if (abs(p.x) < 0.085 * (1.0 - p.y * p.y * 7.5)) {
			return ball;
		}
		if (iris > 0.37) {
			return base;
		}
		// Rays, long and short by turns, out from the slit.
		float ray = fract(atan(p.y, p.x) / TAU * 18.0);
		bool lit = ray < 0.5 && iris > 0.14 || iris < 0.2;
		return shaded ? (lit ? base : skin) : lit ? white : light;
	}
	return shaded ? ball : iris < 0.48 ? ball : skin;
}

// A leaf: the lens between two arcs, its tips along `turn`.
vec4 leaf_colour(vec2 q, float body, vec2 turn) {
	vec2 t = vec2(dot(q, turn), dot(q, vec2(-turn.y, turn.x)));
	vec2 span = LEAF_SPAN * body;
	float arc = (span.x * span.x + span.y * span.y) / (2.0 * span.y);
	float past = length(vec2(t.x, abs(t.y) + arc - span.y)) - arc;
	float rim = body > 24.0 ? 3.0 : 2.0;
	if (past > 0.0) {
		return past <= rim ? vec4(LEAF_RIM, 1.0) : vec4(0.0);
	}
	float vein = max(0.8, span.y * 0.34 * (1.0 - abs(t.x) / (span.x * 0.42)));
	if (abs(t.y) < vein && t.x < span.x * 0.6) {
		return vec4(LEAF_VEIN, 1.0);
	}
	if (past > -1.5) {
		return vec4(LEAF_EDGE, 1.0);
	}
	// (The light is up and to the left; as the leaf turns each half goes from the one to the other.)
	float lit = (turn.y - turn.x) * sign(t.y);
	return vec4(mix(LEAF_SHADE, LEAF_LIT, clamp(0.5 + lit, 0.0, 1.0)), 1.0);
}

// A fish that swims along `turn`, its back up whichever way that is; `beat` where its tail is in its stroke.
vec4 fish_colour(vec2 q, float body, vec2 turn, float beat, bool coral) {
	float up = turn.x < 0.0 ? -1.0 : 1.0;
	vec2 t = vec2(dot(q, turn), dot(q, vec2(-turn.y, turn.x)) * up) / body;
	// Its tail sweeps, its head hardly.
	t.y += sin(beat * TAU + t.x * 1.8) * 0.13 * (1.0 - smoothstep(-1.6, 1.0, t.x));
	vec2 b = vec2(t.x - FISH_MIDDLE, t.y) / FISH_SPAN;
	float past = (length(b) - 1.0) * FISH_SPAN.y;
	// Its tail: two lobes, notched between.
	float back = clamp((-0.75 - t.x) / (-0.75 - FISH_TAIL.x), 0.0, 1.0);
	float notch = FISH_TAIL.x + 0.42 * (1.0 - abs(t.y) / FISH_TAIL.y);
	float tail = max(max(abs(t.y) - mix(0.14, FISH_TAIL.y, back), t.x + 0.6), notch - t.x);
	float rim = (body > 24.0 ? 3.0 : 2.0) / body;
	float edge = min(past, tail);
	if (edge > 0.0) {
		return edge <= rim ? vec4(FISH_RIM, 1.0) : vec4(0.0);
	}
	vec3 dark = coral ? FISH_CORAL_BACK : FISH_BACK;
	vec3 side = coral ? FISH_CORAL_SIDE : FISH_SIDE;
	if (past > 0.0) {
		// Its tail's rays.
		return vec4(fract(abs(t.y) * 3.2) < 0.4 ? dark : side, 1.0);
	}
	vec2 eye = t - vec2(0.92, -0.2);
	float round_eye = length(eye);
	if (round_eye < 0.24) {
		return vec4(round_eye < 0.13 ? FISH_RIM : FISH_BELLY, 1.0);
	}
	// Its gill, its back, its shining side and its belly.
	if (abs(length(t - vec2(1.0, 0.0)) - 0.62) < 0.06 && abs(t.y) < 0.5) {
		return vec4(dark, 1.0);
	}
	if (t.y < -0.42) {
		return vec4(dark, 1.0);
	}
	return vec4(t.y < -0.02 ? side : t.y < 0.16 && t.x < 0.4 ? mix(side, FISH_BELLY, 0.5) : FISH_BELLY, 1.0);
}

vec4 orb_colour(vec2 q, float body, float form, vec2 turn, float beat, vec4 light, vec4 white, vec4 base, vec4 dark) {
	if (form == ORB_LEAF) {
		return leaf_colour(q, body, turn);
	}
	if (form <= ORB_FISH) {
		return fish_colour(q, body, turn, beat, form == ORB_FISH_CORAL);
	}
	float far = orb_far(q, form);
	// Its rim: a dark line, thicker the bigger it is.
	float rim = body > 60.0 ? 4.0 : body > 24.0 ? 3.0 : 2.0;
	if (far > body) {
		// (The moon's halo: a thin cold ring round its rim.)
		return far <= body + rim ? vec4(dark.rgb, 1.0) : form == ORB_MOON && far <= body + rim + 1.5 ? vec4(MOON_C, 1.0) : vec4(0.0);
	}
	if (form >= ORB_STAR) {
		return far <= body * 0.42 ? white : far > body * 0.62 && far <= body - 1.5 ? base : light;
	}
	if (form == ORB_MOON) {
		return moon_colour(q, turn, body);
	}
	if (form == ORB_EYE) {
		return eye_colour(q, body, turn, beat, light, white, base, dark);
	}
	float part = far / body;
	vec4 deep = vec4(mix(base.rgb, dark.rgb, 0.5), 1.0);
	if (part > 0.8) {
		// Its edge glows inward by steps.
		return part > 0.9 ? light : part > 0.85 ? base : deep;
	}
	if (form == ORB_STAR_ARCS) {
		// The gem: a bright table, and round it eight facets, each lit as the light goes by.
		if (part < 0.3 + 0.05 * beat) {
			return white;
		}
		vec2 a = abs(q);
		vec2 facet = normalize((a.x > a.y ? vec2(2.4, 1.0) : vec2(1.0, 2.4)) * sign(q + 0.01));
		float lit = dot(facet, turn);
		return part < 0.36 + 0.05 * beat ? light : lit > 0.8 ? white : lit > 0.2 ? light : lit > -0.5 ? base : deep;
	}
	// The wheel, its teeth out, and the star in it that turns the other way.
	vec2 t = vec2(dot(q, turn), dot(q, vec2(-turn.y, turn.x)));
	vec2 u = vec2(dot(q, vec2(turn.x, -turn.y)), dot(q, vec2(turn.y, turn.x))) / body;
	float tooth = fract(atan(t.y, t.x) / TAU * 10.0);
	if (part > 0.46 && (part < 0.57 || (part < 0.69 && tooth < 0.5))) {
		return part < 0.52 ? white : light;
	}
	vec2 b = abs(u);
	float star = b.x + b.y + 3.0 * min(b.x, b.y);
	return star < 0.3 + 0.06 * beat ? white : star < 0.42 + 0.06 * beat ? light : base;
}
