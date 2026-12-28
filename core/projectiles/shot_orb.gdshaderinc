// SPDX-License-Identifier: GPL-3.0-or-later
// How an orb is drawn (`StaffBase.throws_orbs`), by how big it is: three sizes, each with a form of its own, so the eye
// reads a room of them at once (docs/milestones/wizard-boss.md, "The sizes of his shots").
//   small  a bright core in a body: the thread of a pattern
//   large  from ORB_LARGE on: a heart with three arcs turning round it, slowly: a wall one walks between
//   huge   from ORB_HUGE on: a moon with a lit side and seas; with void in it an eye that looks where it flies
// With void in it a small or a large one has four points. `q` is an art pixel's place from its middle, `body` its radius
// in art pixels, `turn` the way (cos, sin) its inside has turned to (an eye's: the way it looks), `beat` 0 to 1.

const float ORB_LARGE = 4.0;
const float ORB_HUGE = 9.0;
const float ORB_ROUND = -1.0;
const float ORB_STAR = -2.0;
const float ORB_ARCS = -3.0;
const float ORB_STAR_ARCS = -4.0;
const float ORB_MOON = -5.0;
const float ORB_EYE = -6.0;

// Its form by its zoom and whether void is in it.
float orb_form(float steps, bool pull) {
	return steps >= ORB_HUGE ? (pull ? ORB_EYE : ORB_MOON) : steps >= ORB_LARGE ? (pull ? ORB_STAR_ARCS : ORB_ARCS) : pull ? ORB_STAR : ORB_ROUND;
}

// How far out a pixel is, as a part of its body's edge there: a star's is drawn in between its points.
float orb_far(vec2 q, float form) {
	vec2 a = abs(q);
	return form == ORB_STAR || form == ORB_STAR_ARCS ? (a.x + a.y) * 0.62 + max(a.x, a.y) * 0.12 : length(q);
}

vec4 orb_colour(vec2 q, float body, float form, vec2 turn, float beat, vec4 light, vec4 white, vec4 base, vec4 dark) {
	float far = orb_far(q, form);
	// Its rim: a dark line, thicker the bigger it is.
	float rim = body > 60.0 ? 4.0 : body > 24.0 ? 3.0 : 2.0;
	if (far > body) {
		return far <= body + rim ? vec4(dark.rgb, 1.0) : vec4(0.0);
	}
	if (form >= ORB_STAR) {
		return far <= body * 0.42 ? white : far > body * 0.62 && far <= body - 1.5 ? base : light;
	}
	// Turned with its inside.
	vec2 t = vec2(dot(q, turn), dot(q, vec2(-turn.y, turn.x)));
	float part = far / body;
	if (form >= ORB_STAR_ARCS) {
		if (part > 0.9) {
			return light;
		}
		if (part <= 0.26 + 0.07 * beat) {
			return white;
		}
		// Three arcs round the heart, each a third of the way round less a gap.
		float third = fract(atan(t.y, t.x) / TAU * 3.0);
		if (part > 0.5 && part <= 0.7 && third < 0.62) {
			return part > 0.6 ? light : white;
		}
		return part <= 0.38 + 0.07 * beat ? light : base;
	}
	if (form == ORB_MOON) {
		// Its lit side up and left, a bright line round all of it, and seas that wander over it.
		float lit = dot(q, vec2(-0.6, -0.8)) / body;
		if (part > 0.94) {
			return white;
		}
		vec2 s = t / body;
		float seas = min(min(length(s - vec2(0.34, 0.2)) - 0.2, length(s - vec2(-0.3, 0.36)) - 0.14), min(length(s - vec2(-0.16, -0.38)) - 0.24, length(s - vec2(0.42, -0.36)) - 0.1));
		if (seas <= 0.0) {
			return lit > -0.15 ? base : vec4(mix(base.rgb, dark.rgb, 0.45), 1.0);
		}
		return seas < 0.035 ? base : lit > 0.3 ? white : lit > -0.35 ? light : base;
	}
	// The eye: two lids that meet at its corners, and in it an iris with a slit, on the side it looks to.
	if (part > 0.93) {
		return light;
	}
	vec2 s = q / body;
	float lid = 0.62 * (1.0 - s.x * s.x * 1.25);
	if (abs(s.y) > lid) {
		return abs(s.y) < lid + 0.07 ? light : vec4(mix(base.rgb, dark.rgb, 0.55), 1.0);
	}
	vec2 p = s - turn * vec2(0.26, 0.16);
	float iris = length(p);
	if (iris < 0.4) {
		if (length(p - vec2(-0.13, -0.16)) < 0.07) {
			return white;
		}
		return abs(p.x) < 0.09 * (1.0 - abs(p.y) * 2.7) + 0.05 * beat * step(abs(p.y), 0.25) ? vec4(dark.rgb, 1.0) : iris > 0.34 ? vec4(dark.rgb, 1.0) : iris > 0.22 ? base : light;
	}
	return white;
}
