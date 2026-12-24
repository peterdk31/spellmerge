// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// The living staffs' springs (docs/milestones/enemy-looks.md): `BodyKernel.staff_step`, a body's motion
// moved on by a step (mirrors `StaffSprings.gd_step`), and `BodyKernel.staff_swing`, its loose parts'
// springs, each part's node turned (mirrors `StaffSprings.gd_swing`). View only: nothing the game plays
// by, so the sines are the C library's, as GDScript's are. A GDScript `float` is a double and a Vector2
// single precision; each number is worked out in the type its GDScript works it out in, so the bytes are
// the same (tests/gameplay/actor/test_staff_springs.gd). The rows are the caller's, written in place.

#include "body_kernel.h"
#include "packed.h"

#include <cmath>

#include <godot_cpp/classes/node2d.hpp>
#include <godot_cpp/core/object.hpp>

using namespace godot;

namespace {

// `StaffSprings.Body`, `Manner`, `Part` and what a body does, in their order (the sizes are checked by
// `staff_configure`).
enum Body {
	LEAN, LEAN_SPEED, TALL, TALL_SPEED, SLIDE_X, SLIDE_Y, SLIDE_SPEED_X, SLIDE_SPEED_Y, BEND, CHARGE, DAZE, WALK, AWAKE, HOP, TIME,
	SINCE_CAST, SINCE_HIT, WINDING, UNCAST, REEL_LEFT, SLOW, CASTS, CAST_KICK, HITS, HIT_WAY_X,
	DRAWN_TURN, DRAWN_BEND, DRAWN_WIDE, DRAWN_TALL, DRAWN_X, DRAWN_Y, BODY_SIZE,
};
enum Manner {
	M_SWAY, M_SWAY_RATE, M_BREATH, M_LEAN, M_FULL_SPEED, M_ROCK, M_HOP, M_HOP_SQUASH, M_REAR, M_BOW, M_CROUCH, M_DRAW_BACK, M_TREMBLE, M_REEL, M_SPRING,
	M_DAMPING, M_GIVE, MANNER_SIZE,
};
enum Part {
	P_SWING, P_SPEED, P_TIME, P_CASTS, P_HITS, P_HANG, P_WHIP, P_OPENS, P_FROM_AIM, P_SNAP, P_FLINCH, P_STIFFNESS, P_DAMPING, P_FLUTTER, P_FLUTTER_RATE,
	P_PHASE, P_ODD, P_REST, P_EXTRA, P_HIDDEN, P_ALWAYS, P_TURN, PART_SIZE,
};
enum Does { DAZED = 1, HOPS = 2, PLANTED = 4, ARRIVING = 8 };

// `StaffMotion`'s numbers and `StaffPart`'s (`StaffSprings.NUMBERS` checks each).
constexpr double LONGEST = 1.0 / 28.0;
constexpr double MOST_BEND = 20.0;
constexpr double MOST_LEAN = 38.0;
constexpr double MOST_LEAN_SPEED = 700.0;
constexpr double MOST_SLIDE = 9.0;
constexpr double MOST_SLIDE_SPEED = 160.0;
constexpr double LEAST_TALL = 0.72;
constexpr double MOST_TALL = 1.22;
constexpr double CHARGE_RATE = 7.0;
constexpr double TREMBLE_FROM = 0.6;
constexpr double TREMBLE_X = 61.0;
constexpr double TREMBLE_Y = 47.0;
constexpr double EASE_RATE = 5.0;
constexpr double UNCAST_FOR = 0.1;
constexpr double HIT_BEFORE = 0.3;
constexpr double REEL_TIME = 0.55;
constexpr double TURN_STEP = 0.2;
constexpr double TALL_STEP = 0.004;
constexpr double SLOW_LEAN = 130.0;
constexpr double SLOW_TALL = 1.2;
constexpr double SLOW_SLIDE = 50.0;
constexpr double SLOW_CHARGE = 5.0;
constexpr double SLOW_STEP = 1.0 / 32.0;
constexpr double HOP_RATE = 2.5;
constexpr double MOST_SWING = 75.0;
constexpr double MOST_SPEED = 900.0;
constexpr double PART_SLOW = 90.0;
constexpr double MOST_SWUNG = 0.1;

constexpr double PI_D = 3.14159265358979323846;
constexpr double TAU_D = 6.28318530717958647692;

inline double deg_to_rad(double degrees) { return degrees * (PI_D / 180.0); }

inline double move_toward(double from, double to, double delta) {
	return std::abs(to - from) <= delta ? to : from + (to - from > 0.0 ? 1.0 : (to - from < 0.0 ? -1.0 : 0.0)) * delta;
}

inline double snapped(double value, double step) { return std::floor(value / step + 0.5) * step; }

// `StaffSprings._look_for_broken`.
void look_for_broken(double *s, double delta, bool winding) {
	s[REEL_LEFT] = maxf(s[REEL_LEFT] - delta, 0.0);
	if (s[WINDING] != 0.0 && !winding && s[SINCE_CAST] > UNCAST_FOR && s[SINCE_HIT] <= HIT_BEFORE) {
		s[UNCAST] = 0.0;
	} else if (winding) {
		s[UNCAST] = -1.0;
	}
	s[WINDING] = winding ? 1.0 : 0.0;
	if (s[UNCAST] >= 0.0) {
		s[UNCAST] += delta;
		if (s[UNCAST] >= UNCAST_FOR) {
			s[UNCAST] = -1.0;
			s[REEL_LEFT] = REEL_TIME;
		}
	}
}

// `StaffSprings.gd_draw`.
void draw(double *s, const double *m, bool planted) {
	const double awake = s[AWAKE];
	double bend = s[BEND];
	if (planted) {
		bend = clampf(s[LEAN] + bend, -MOST_BEND, MOST_BEND);
	}
	s[DRAWN_BEND] = deg_to_rad(snapped(bend * awake, TURN_STEP));
	if (planted) {
		s[DRAWN_TURN] = 0.0;
		s[DRAWN_WIDE] = 1.0;
		s[DRAWN_TALL] = 1.0;
		s[DRAWN_X] = 0.0;
		s[DRAWN_Y] = 0.0;
		return;
	}
	s[DRAWN_TURN] = deg_to_rad(snapped(s[LEAN] * awake, TURN_STEP));
	const double height = 1.0 + snapped(s[TALL] * awake, TALL_STEP);
	s[DRAWN_WIDE] = 1.0 / height;
	s[DRAWN_TALL] = height;
	Vector2 at = vmul(Vector2((real_t)s[SLIDE_X], (real_t)s[SLIDE_Y]), awake);
	if (s[CHARGE] > TREMBLE_FROM && m[M_TREMBLE] > 0.0) {
		const double share = (s[CHARGE] - TREMBLE_FROM) / (1.0 - TREMBLE_FROM);
		at += vmul(vmul(Vector2((real_t)std::sin(s[TIME] * TREMBLE_X), (real_t)std::cos(s[TIME] * TREMBLE_Y)), m[M_TREMBLE]), share);
	}
	s[DRAWN_X] = at.x;
	s[DRAWN_Y] = at.y;
}

// `StaffSprings._gd_swung` for the part whose row is `r`.
bool swung(double *r, const double *s, double aim_x) {
	const double now = s[TIME];
	if (r[P_TIME] < 0.0) {
		r[P_TIME] = now - SLOW_STEP * 0.5 * r[P_ODD];
		r[P_CASTS] = s[CASTS];
		r[P_HITS] = s[HITS];
	}
	if (r[P_HIDDEN] != 0.0) {
		r[P_TIME] = now;
		return false;
	}
	double left = now - r[P_TIME];
	double speed = r[P_SPEED];
	const bool cast = r[P_CASTS] != s[CASTS];
	const bool hit = r[P_HITS] != s[HITS];
	if (left < SLOW_STEP && std::abs(speed) < PART_SLOW && !cast && !hit) {
		return false;
	}
	left = minf(left, MOST_SWUNG);
	r[P_TIME] = now;
	const double aimed = r[P_FROM_AIM] != 0.0 && std::abs(aim_x) > 0.1 ? (aim_x > 0.0 ? 1.0 : -1.0) : 1.0;
	if (cast) {
		r[P_CASTS] = s[CASTS];
		speed -= r[P_SNAP] * aimed * s[CAST_KICK];
	}
	if (hit) {
		r[P_HITS] = s[HITS];
		speed += r[P_FLINCH] * s[HIT_WAY_X];
	}
	double goal = -r[P_HANG] * s[LEAN] - r[P_WHIP] * s[LEAN_SPEED] * 0.01 + r[P_OPENS] * aimed * s[CHARGE];
	if (r[P_FLUTTER] != 0.0) {
		goal += r[P_FLUTTER] * std::sin((now * r[P_FLUTTER_RATE] - r[P_PHASE]) * TAU_D);
	}
	speed = clampf(speed, -MOST_SPEED, MOST_SPEED);
	double swing = r[P_SWING];
	const double stiffness = r[P_STIFFNESS];
	const double damping = r[P_DAMPING];
	while (left > 0.0) {
		const double dt = minf(left, LONGEST);
		speed += ((goal - swing) * stiffness - speed * damping) * dt;
		swing += speed * dt;
		left -= dt;
	}
	if (std::abs(swing) > MOST_SWING) {
		swing = clampf(swing, -MOST_SWING, MOST_SWING);
		speed = 0.0;
	}
	r[P_SWING] = swing;
	r[P_SPEED] = speed;
	return true;
}

} // namespace

bool BodyKernel::staff_configure(const Dictionary &numbers) {
	static const struct {
		const char *name;
		double value;
	} MINE[] = {
		{ "BODY", BODY_SIZE }, { "MANNER", MANNER_SIZE }, { "PART", PART_SIZE },
		{ "LONGEST", LONGEST },
		{ "MOST_BEND", MOST_BEND },
		{ "MOST_LEAN", MOST_LEAN },
		{ "MOST_LEAN_SPEED", MOST_LEAN_SPEED },
		{ "MOST_SLIDE", MOST_SLIDE },
		{ "MOST_SLIDE_SPEED", MOST_SLIDE_SPEED },
		{ "LEAST_TALL", LEAST_TALL },
		{ "MOST_TALL", MOST_TALL },
		{ "CHARGE_RATE", CHARGE_RATE },
		{ "TREMBLE_FROM", TREMBLE_FROM },
		{ "TREMBLE_X", TREMBLE_X },
		{ "TREMBLE_Y", TREMBLE_Y },
		{ "EASE_RATE", EASE_RATE },
		{ "UNCAST", UNCAST_FOR },
		{ "HIT_BEFORE", HIT_BEFORE },
		{ "REEL_TIME", REEL_TIME },
		{ "TURN_STEP", TURN_STEP },
		{ "TALL_STEP", TALL_STEP },
		{ "SLOW_LEAN", SLOW_LEAN },
		{ "SLOW_TALL", SLOW_TALL },
		{ "SLOW_SLIDE", SLOW_SLIDE },
		{ "SLOW_CHARGE", SLOW_CHARGE },
		{ "SLOW_STEP", SLOW_STEP },
		{ "HOP_RATE", HOP_RATE },
		{ "MOST_SWING", MOST_SWING },
		{ "MOST_SPEED", MOST_SPEED },
		{ "SLOW", PART_SLOW },
		{ "MOST_SWUNG", MOST_SWUNG },
	};
	_staff_ready = false;
	int64_t known = 0;
	for (const auto &one : MINE) {
		const String name(one.name);
		if (!numbers.has(name) || (double)numbers[name] != one.value) {
			return false;
		}
		known++;
	}
	_staff_ready = known == numbers.size();
	return _staff_ready;
}

bool BodyKernel::staff_step(const PackedFloat64Array &row, const PackedFloat64Array &numbers, double delta, const Vector2 &velocity, const Vector2 &aim,
		double progress, int64_t does) const {
	if (!_staff_ready || row.size() != BODY_SIZE || numbers.size() != MANNER_SIZE) {
		return false;
	}
	double *s = const_cast<double *>(row.ptr());
	const double *m = numbers.ptr();
	const bool planted = (does & PLANTED) != 0;
	const double time = s[TIME] + delta;
	s[TIME] = time;
	s[SINCE_CAST] += delta;
	const double awake = (does & ARRIVING) != 0 ? 0.0 : move_toward(s[AWAKE], 1.0, EASE_RATE * delta);
	s[AWAKE] = awake;
	s[SINCE_HIT] += delta;
	look_for_broken(s, delta, progress >= 0.0);
	const double daze = move_toward(s[DAZE], (does & DAZED) != 0 || s[REEL_LEFT] > 0.0 ? 1.0 : 0.0, EASE_RATE * delta);
	s[DAZE] = daze;
	const double walk = move_toward(s[WALK], velocity.length_squared() > 25.0 ? 1.0 : 0.0, EASE_RATE * delta);
	s[WALK] = walk;
	const double wound = progress > 0.0 ? 1.0 - (1.0 - progress) * (1.0 - progress) : 0.0;
	const double charged = s[CHARGE];
	const double charge = move_toward(charged, wound, CHARGE_RATE * delta);
	s[CHARGE] = charge;
	const double still = (1.0 - walk) * (1.0 - charge);
	double lean_to = 0.0;
	double tall_to = 0.0;
	if (still > 0.0) {
		const double swayed = time * TAU_D * m[M_SWAY_RATE];
		lean_to = m[M_SWAY] * still * std::sin(swayed);
		tall_to = m[M_BREATH] * still * std::sin(swayed * 1.7);
	}
	double hop = 0.0;
	if (!planted) {
		lean_to += m[M_LEAN] * clampf((double)velocity.x / maxf(m[M_FULL_SPEED], 1.0), -1.3, 1.3);
		if ((does & HOPS) != 0 && walk > 0.0) {
			const double turn = time * HOP_RATE * PI_D;
			const double up = std::abs(std::sin(turn));
			hop = up * m[M_HOP] * walk;
			lean_to += m[M_ROCK] * walk * std::cos(turn);
			tall_to += m[M_HOP_SQUASH] * walk * (1.4 * up - 0.9);
		}
	}
	s[HOP] = hop;
	lean_to -= m[M_REAR] * (double)aim.x * charge;
	tall_to -= m[M_CROUCH] * charge;
	Vector2 slide_to = planted ? Vector2() : vmul(vmul(-aim, m[M_DRAW_BACK]), charge);
	if (daze > 0.0) {
		lean_to += m[M_REEL] * daze * std::sin(time * 5.2);
		tall_to -= 0.07 * daze * (1.0 + 0.5 * std::sin(time * 10.4));
		if (!planted) {
			slide_to += vmul(vmul(Vector2((real_t)std::sin(time * 5.2 + 1.2), 0.0f), 1.5), daze);
		}
	}
	double lean = s[LEAN];
	double tall = s[TALL];
	Vector2 slide((real_t)s[SLIDE_X], (real_t)s[SLIDE_Y]);
	double lean_speed = clampf(s[LEAN_SPEED], -MOST_LEAN_SPEED, MOST_LEAN_SPEED);
	double tall_speed = s[TALL_SPEED];
	Vector2 slide_speed = Vector2((real_t)s[SLIDE_SPEED_X], (real_t)s[SLIDE_SPEED_Y]).limit_length((real_t)MOST_SLIDE_SPEED);
	const double spring = m[M_SPRING];
	const double damping = m[M_DAMPING];
	double left = delta;
	while (left > 0.0) {
		const double dt = minf(left, LONGEST);
		lean_speed += ((lean_to - lean) * spring - lean_speed * damping) * dt;
		lean += lean_speed * dt;
		tall_speed += ((tall_to - tall) * spring * 1.6 - tall_speed * damping) * dt;
		tall += tall_speed * dt;
		slide_speed += vmul(vmul(slide_to - slide, spring) - vmul(vmul(slide_speed, damping), 1.6), dt);
		slide += vmul(slide_speed, dt);
		left -= dt;
	}
	if (std::abs(lean) > MOST_LEAN) {
		lean = clampf(lean, -MOST_LEAN, MOST_LEAN);
		lean_speed = 0.0;
	}
	slide = slide.limit_length((real_t)MOST_SLIDE);
	tall = clampf(tall, LEAST_TALL - 1.0, MOST_TALL - 1.0);
	s[LEAN] = lean;
	s[LEAN_SPEED] = lean_speed;
	s[TALL] = tall;
	s[TALL_SPEED] = tall_speed;
	s[SLIDE_X] = slide.x;
	s[SLIDE_Y] = slide.y;
	s[SLIDE_SPEED_X] = slide_speed.x;
	s[SLIDE_SPEED_Y] = slide_speed.y;
	s[BEND] = clampf(-lean_speed * m[M_GIVE] - m[M_BOW] * (double)aim.x * charge, -MOST_BEND, MOST_BEND);
	const bool slow = std::abs(lean_speed) < SLOW_LEAN && std::abs(tall_speed) < SLOW_TALL && (double)slide_speed.length_squared() < SLOW_SLIDE * SLOW_SLIDE &&
			std::abs(charge - charged) < SLOW_CHARGE * delta && awake >= 1.0 && s[UNCAST] < 0.0;
	s[SLOW] = slow ? 1.0 : 0.0;
	draw(s, m, planted);
	return true;
}

bool BodyKernel::staff_swing(const PackedFloat64Array &rows, const PackedInt64Array &nodes, int64_t first, int64_t count, const PackedFloat64Array &row,
		double aim_x) const {
	if (!_staff_ready || row.size() != BODY_SIZE || first < 0 || count < 0 || first + count > nodes.size() || rows.size() != nodes.size() * PART_SIZE) {
		return false;
	}
	double *parts = const_cast<double *>(rows.ptr());
	const double *s = row.ptr();
	for (int64_t n = first; n < first + count; n++) {
		double *r = parts + n * PART_SIZE;
		if (!swung(r, s, aim_x) && r[P_ALWAYS] == 0.0) {
			continue;
		}
		const double turn = r[P_REST] + deg_to_rad(snapped(r[P_SWING] * s[AWAKE] + r[P_EXTRA], TURN_STEP));
		if (r[P_TURN] != turn) {
			r[P_TURN] = turn;
			Node2D *node = Object::cast_to<Node2D>(ObjectDB::get_instance((uint64_t)nodes[n]));
			if (node != nullptr) {
				node->set_rotation((real_t)turn);
			}
		}
	}
	return true;
}
