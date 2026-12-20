// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// The thunderbolts' look in native code (native/README.md; the owner, 2026-12-17: native by default),
// as a method of MoteKernel (mote_kernel.h): `strike_rows` is the loop of `ThunderboltLooks.step`
// (gameplay/feel/thunderbolt_looks.gd), each bolt of a frame's `ThunderboltView` coloured, its
// brightness worked out and its segments (each strand's channel, a stack's extra strands, its forks;
// two shapes while a flicker cross-fades) written into the look's lists, on the arrays of the look and
// the view in place, for one call, calling no script meanwhile. Its shapes come from a hash of the
// bolt's id (`_hash`), never dice. It does what the GDScript does, to the bit: every number is worked
// in doubles, in the same order, and stored as the engine's floats only at the end; the GDScript stays
// the reference and the fallback (tests/gameplay/feel/test_native_strike_looks.gd runs both side by
// side). Drawing only: the simulation never reads what it writes.
//
// A bolt whose caster's ramp is not yet asked this frame (a script's answer; a caster past the actors'
// table in the look's last slot, the one in `_spare_caster`) is handed back: the call returns its
// index, GDScript makes that one bolt's rows and calls again from the next.

#include "birth_rows.h"
#include "mote_kernel.h"
#include "packed.h"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/packed_color_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>

#include <algorithm>
#include <cmath>

using namespace godot;
using spellmerge::take_number;
using spellmerge::take_whole;

namespace {

// The members read and written: C++ name, GDScript member, type. The look (`ThunderboltLooks`):
#define STRIKE_LOOK_FIELDS(X) \
	X(segs, "_segs", INT) \
	X(seg_a, "_seg_a", PACKED_VECTOR2_ARRAY) \
	X(seg_b, "_seg_b", PACKED_VECTOR2_ARRAY) \
	X(seg_glow, "_seg_glow", PACKED_COLOR_ARRAY) \
	X(seg_core, "_seg_core", PACKED_COLOR_ARRAY) \
	X(seg_wide, "_seg_wide", PACKED_FLOAT32_ARRAY) \
	X(seg_thin, "_seg_thin", PACKED_FLOAT32_ARRAY) \
	X(colour, "_colour", PACKED_COLOR_ARRAY) \
	X(bright, "_bright", PACKED_FLOAT32_ARRAY) \
	X(ramp_frame, "_ramp_frame", PACKED_INT32_ARRAY) \
	X(ramp_colour, "_ramp_colour", PACKED_COLOR_ARRAY) \
	X(frame, "_frame", INT) \
	X(spare_caster, "_spare_caster", INT)

// The view (`ThunderboltView`):
#define STRIKE_VIEW_FIELDS(X) \
	X(bolts, "bolts", INT) \
	X(id, "id", PACKED_INT64_ARRAY) \
	X(at, "at", PACKED_VECTOR2_ARRAY) \
	X(age, "age", PACKED_FLOAT32_ARRAY) \
	X(life, "life", PACKED_FLOAT32_ARRAY) \
	X(stack, "stack", PACKED_INT32_ARRAY) \
	X(caster, "caster", PACKED_INT32_ARRAY) \
	X(grown, "grown", PACKED_FLOAT32_ARRAY) \
	X(strands, "strands", PACKED_INT32_ARRAY) \
	X(strand_colour, "strand_colour", PACKED_COLOR_ARRAY)

struct StrikeNames {
#define SN_DECLARE(id, gd, type) StringName look_##id;
	STRIKE_LOOK_FIELDS(SN_DECLARE)
#undef SN_DECLARE
#define SN_DECLARE(id, gd, type) StringName view_##id;
	STRIKE_VIEW_FIELDS(SN_DECLARE)
#undef SN_DECLARE
	StrikeNames() {
#define SN_INIT(id, gd, type) look_##id = StringName(gd);
		STRIKE_LOOK_FIELDS(SN_INIT)
#undef SN_INIT
#define SN_INIT(id, gd, type) view_##id = StringName(gd);
		STRIKE_VIEW_FIELDS(SN_INIT)
#undef SN_INIT
	}
};

StrikeNames *strike_names = nullptr;

const StrikeNames &sn() {
	if (strike_names == nullptr) {
		strike_names = new StrikeNames();
	}
	return *strike_names;
}

constexpr double TAU = 6.283185307179586;

// `ThunderboltLooks._hash`: the same integer steps, never past 2^63.
inline int64_t strike_hash(int64_t a, int64_t b) {
	int64_t h = ((a & 0x7FFFFFFF) * 0x9E3779B1LL + (b & 0xFFFF) * 0x85EBCA77LL) & 0xFFFFFFFFLL;
	h = ((h ^ (h >> 15)) * 0x2C1B3C6DLL) & 0xFFFFFFFFLL;
	h = ((h ^ (h >> 12)) * 0x297A2D39LL) & 0xFFFFFFFFLL;
	return h ^ (h >> 15);
}

inline double strike_unit(int64_t a, int64_t b) {
	return (double)strike_hash(a, b) / 4294967296.0;
}

inline double clamp01(double x) {
	return x < 0.0 ? 0.0 : (x > 1.0 ? 1.0 : x);
}

// GDScript's `clampf(x, lo, hi)` and `minf` / `maxf`, as the engine writes them.
inline double clampd(double x, double lo, double hi) {
	return x < lo ? lo : (x > hi ? hi : x);
}
inline double mind(double a, double b) {
	return a < b ? a : b;
}
inline double maxd(double a, double b) {
	return a > b ? a : b;
}

} // namespace

void MoteKernel::_make_strike_names() {
	sn();
}

void MoteKernel::_free_strike_names() {
	delete strike_names;
	strike_names = nullptr;
}

bool MoteKernel::configure_strikes(const Dictionary &c) {
	StrikeNumbers &k = _s;
	k.ready = take_number(c, "SKY", k.sky) && take_whole(c, "STEPS", k.steps) && take_number(c, "JAG", k.jag) &&
			take_number(c, "TOP_STRAY", k.top_stray) && take_number(c, "KEEP", k.keep) && take_number(c, "GROW", k.grow) &&
			take_number(c, "FULL_END", k.full_end) && take_number(c, "FLICK_A", k.flick_a) &&
			take_number(c, "FLICK_B", k.flick_b) && take_number(c, "XFADE", k.xfade) &&
			take_number(c, "FLICK_BRIGHT", k.flick_bright) && take_number(c, "FLICK_SPAN", k.flick_span) &&
			take_number(c, "CORE", k.core) && take_number(c, "GLOW", k.glow) && take_number(c, "GLOW_ALPHA", k.glow_alpha) &&
			take_number(c, "CORE_TINT", k.core_tint) && take_whole(c, "STACK_MOST", k.stack_most) &&
			take_number(c, "STACK_CORE", k.stack_core) && take_number(c, "STACK_GLOW", k.stack_glow) &&
			take_number(c, "BRAID", k.braid) && take_number(c, "TURNS", k.turns) && take_number(c, "MEET", k.meet) &&
			take_number(c, "BRAID_CORE", k.braid_core) && take_number(c, "BRAID_GLOW", k.braid_glow) &&
			take_number(c, "BRAID_TINT", k.braid_tint) && take_number(c, "EXTRA_ALPHA", k.extra_alpha) &&
			take_number(c, "EXTRA_CORE", k.extra_core) && take_number(c, "EXTRA_JAG", k.extra_jag) &&
			take_whole(c, "FORKS_LEAST", k.forks_least) && take_whole(c, "FORKS_MORE", k.forks_more) &&
			take_whole(c, "FORK_STEPS", k.fork_steps) && take_number(c, "FORK", k.fork) &&
			take_number(c, "FORK_CORE", k.fork_core) && take_whole(c, "FORK_FROM", k.fork_from) &&
			take_whole(c, "FORK_SPAN", k.fork_span) && take_whole(c, "SEG_MOST", k.seg_most) &&
			take_whole(c, "STRANDS", k.strands) && take_number(c, "WHITE_R", k.white_r) &&
			take_number(c, "WHITE_G", k.white_g) && take_number(c, "WHITE_B", k.white_b);
	// What the loop leans on: whole numbers it divides by or takes a remainder of, and its scratch.
	k.ready = k.ready && k.steps > 0 && k.steps <= 256 && k.fork_steps > 0 && k.forks_more > 0 && k.fork_span > 0 &&
			k.strands > 0 && k.stack_most > 0 && k.grow > 0.0 && k.xfade > 0.0 && k.flick_span > 0.0 &&
			k.fork_from >= 0 && k.fork_from + k.fork_span <= k.steps;
	if (k.ready) {
		_s_xs.assign((size_t)(k.steps + 1), 0.0);
	}
	return k.ready;
}

PackedStringArray MoteKernel::check_strike_fields(Object *looks, Object *view) const {
	PackedStringArray wrong;
	const StrikeNames &k = sn();
#define SN_CHECK(object, prefix, id, gd, type)                                         \
	if (object != nullptr && object->get(k.prefix##id).get_type() != Variant::type) { \
		wrong.push_back(String("member ") + gd + " missing or not " #type);            \
	}
#define SN_LOOK(id, gd, type) SN_CHECK(looks, look_, id, gd, type)
#define SN_VIEW(id, gd, type) SN_CHECK(view, view_, id, gd, type)
	STRIKE_LOOK_FIELDS(SN_LOOK)
	STRIKE_VIEW_FIELDS(SN_VIEW)
#undef SN_VIEW
#undef SN_LOOK
#undef SN_CHECK
	return wrong;
}

namespace {

// One call's arrays and its count of segments: `ThunderboltLooks._segment` writes into them.
struct StrikeOut {
	Vector2 *a = nullptr;
	Vector2 *b = nullptr;
	Color *glow = nullptr;
	Color *core = nullptr;
	float *wide = nullptr;
	float *thin = nullptr;
	int64_t room = 0;
	int64_t segs = 0;
	double glow_alpha = 0.0, white_r = 0.0, white_g = 0.0, white_b = 0.0;

	// `ThunderboltLooks._segment`.
	void segment(double ax, double ay, double bx, double by, double from, double to, double q, double r, double g,
			double b_, double alpha, double wide_, double thin_, double tint) {
		if (from >= q || alpha <= 0.0 || segs >= room) {
			return;
		}
		if (to > q) {
			const double cut = (q - from) / (to - from);
			bx = ax + (bx - ax) * cut;
			by = ay + (by - ay) * cut;
		}
		const int64_t s = segs;
		a[s] = Vector2((real_t)ax, (real_t)ay);
		b[s] = Vector2((real_t)bx, (real_t)by);
		const double al = mind(alpha, 1.0);
		glow[s] = Color((float)r, (float)g, (float)b_, (float)(al * glow_alpha));
		core[s] = Color((float)(white_r + (r - white_r) * tint), (float)(white_g + (g - white_g) * tint),
				(float)(white_b + (b_ - white_b) * tint), (float)al);
		wide[s] = (float)wide_;
		thin[s] = (float)thin_;
		segs = s + 1;
	}
};

} // namespace

int64_t MoteKernel::strike_rows(Object *looks, Object *view, int64_t from) {
	ERR_FAIL_NULL_V(looks, from);
	ERR_FAIL_NULL_V(view, from);
	ERR_FAIL_COND_V(!_s.ready, from);
	const StrikeNumbers &k = _s;
	const StrikeNames &names = sn();
	const int64_t bolts = view->get(names.view_bolts);
	Arr<PackedInt64Array> id;
	Arr<PackedVector2Array> at;
	Arr<PackedFloat32Array> age, life, grown;
	Arr<PackedInt32Array> stack, caster, strands;
	Arr<PackedColorArray> strand_colour;
	id.load(view, names.view_id);
	at.load(view, names.view_at);
	age.load(view, names.view_age);
	life.load(view, names.view_life);
	grown.load(view, names.view_grown);
	stack.load(view, names.view_stack);
	caster.load(view, names.view_caster);
	strands.load(view, names.view_strands);
	strand_colour.load(view, names.view_strand_colour);
	// The view's arrays hold `bolts` (ThunderboltView.hold); one that does not is GDScript's to find.
	ERR_FAIL_COND_V(id.n < bolts || at.n < bolts || age.n < bolts || life.n < bolts || grown.n < bolts ||
					stack.n < bolts || caster.n < bolts || strands.n < bolts || strand_colour.n < bolts * k.strands,
			from);
	Arr<PackedVector2Array> seg_a, seg_b;
	Arr<PackedColorArray> seg_glow, seg_core, colour, ramp_colour;
	Arr<PackedFloat32Array> seg_wide, seg_thin, bright;
	Arr<PackedInt32Array> ramp_frame;
	seg_a.load(looks, names.look_seg_a);
	seg_b.load(looks, names.look_seg_b);
	seg_glow.load(looks, names.look_seg_glow);
	seg_core.load(looks, names.look_seg_core);
	seg_wide.load(looks, names.look_seg_wide);
	seg_thin.load(looks, names.look_seg_thin);
	colour.load(looks, names.look_colour);
	bright.load(looks, names.look_bright);
	ramp_colour.load(looks, names.look_ramp_colour);
	ramp_frame.load(looks, names.look_ramp_frame);
	const int64_t frame = looks->get(names.look_frame);
	const int64_t spare_caster = looks->get(names.look_spare_caster);
	int64_t segs = looks->get(names.look_segs);
	// The look made room for every bolt's segments (`ThunderboltLooks._hold`); the ramps' lists are as
	// long as each other.
	const int64_t room = bolts * k.seg_most;
	ERR_FAIL_COND_V(seg_a.n < room || seg_b.n < room || seg_glow.n < room || seg_core.n < room || seg_wide.n < room ||
					seg_thin.n < room || colour.n < bolts || bright.n < bolts,
			from);
	ERR_FAIL_COND_V(segs < 0 || segs > room, from);
	ERR_FAIL_COND_V(ramp_colour.n != ramp_frame.n || ramp_frame.n < 1, from);
	const int64_t spare = ramp_frame.n - 1;

	StrikeOut out;
	out.a = seg_a.p;
	out.b = seg_b.p;
	out.glow = seg_glow.p;
	out.core = seg_core.p;
	out.wide = seg_wide.p;
	out.thin = seg_thin.p;
	out.room = room;
	out.segs = segs;
	out.glow_alpha = k.glow_alpha;
	out.white_r = k.white_r;
	out.white_g = k.white_g;
	out.white_b = k.white_b;
	double *xs = _s_xs.data();
	const double steps = (double)k.steps;

	int64_t r = from;
	for (; r < bolts; r++) {
		int64_t who = caster[r];
		if (who < 0 || who >= spare) {
			if (who != spare_caster) {
				break;
			}
			who = spare;
		}
		// Handed back: its caster's ramp is a script's answer.
		if (ramp_frame[who] != frame) {
			break;
		}
		const int64_t bolt_strands = strands[r];
		// `_one`: its first infusion's colour, else its caster's ramp's.
		const Color glow0 = bolt_strands > 0 ? strand_colour[r * k.strands] : ramp_colour[who];
		colour[r] = glow0;
		// `brightness`.
		const double age_r = (double)age[r];
		double light = 1.0;
		if (age_r >= k.full_end) {
			const double span = maxd((double)life[r] - k.full_end, 0.001);
			const double t = clampd((age_r - k.full_end) / span, 0.0, 1.0);
			const double fade = (1.0 - t) * (1.0 - t);
			const double bump = maxd(1.0 - std::abs(age_r - k.flick_a) / k.flick_span, 1.0 - std::abs(age_r - k.flick_b) / k.flick_span);
			light = clampd(fade + k.flick_bright * maxd(bump, 0.0) * (1.0 - t), 0.0, 1.0);
		}
		bright[r] = (float)light;
		// `_bolt`: its shape now, and the one before while a flicker cross-fades.
		int64_t shape = 0;
		double w = 1.0;
		if (age_r >= k.flick_b) {
			shape = 2;
			w = clampd((age_r - k.flick_b) / k.xfade, 0.0, 1.0);
		} else if (age_r >= k.flick_a) {
			shape = 1;
			w = clampd((age_r - k.flick_a) / k.xfade, 0.0, 1.0);
		}
		// `reach`.
		const double grow_x = clampd(age_r / k.grow, 0.0, 1.0);
		const double q = 1.0 - (1.0 - grow_x) * (1.0 - grow_x);
		const double g = (double)grown[r];
		const double ax = (double)at[r].x;
		const double ay = (double)at[r].y;
		const int64_t n = std::clamp<int64_t>(stack[r], 1, k.stack_most);
		const int64_t braids = std::max<int64_t>(bolt_strands, 1);
		const double jag = k.jag * g;
		const double core_w = k.core * g * (1.0 + k.stack_core * (double)(n - 1));
		const double glow_w = k.glow * g * (1.0 + k.stack_glow * (double)(n - 1));
		for (int64_t pass = 0; pass < 2; pass++) {
			// Pass 0: the shape before (only while cross-fading); pass 1: the shape now.
			int64_t this_shape = shape;
			double alpha = light * w;
			if (pass == 0) {
				if (!(w < 1.0)) {
					continue;
				}
				this_shape = shape - 1;
				alpha = light * (1.0 - w);
			}
			// `_shape`.
			if (alpha <= 0.0) {
				continue;
			}
			const int64_t seed = (id[r] & 0xFFFFFFF) * 8 + this_shape;
			const double spin = TAU * strike_unit(seed, 99);
			double off = (strike_unit(seed, 0) - 0.5) * 2.0 * jag * k.top_stray;
			xs[0] = off;
			for (int64_t i = 1; i < k.steps; i++) {
				off = off * k.keep + (strike_unit(seed, i) - 0.5) * 2.0 * jag;
				xs[i] = off;
			}
			xs[k.steps] = 0.0;
			for (int64_t j = 0; j < braids; j++) {
				double gr = (double)glow0.r;
				double gg = (double)glow0.g;
				double gb = (double)glow0.b;
				if (bolt_strands > 0) {
					const Color c = strand_colour[r * k.strands + j];
					gr = (double)c.r;
					gg = (double)c.g;
					gb = (double)c.b;
				}
				double thin = core_w;
				double wide = glow_w;
				double tint = k.core_tint;
				if (braids > 1) {
					thin = core_w * k.braid_core;
					wide = glow_w * k.braid_glow;
					tint = k.braid_tint;
				}
				const double phase = spin + TAU * (double)j / (double)braids;
				double px = 0.0, py = 0.0;
				for (int64_t i = 0; i < k.steps + 1; i++) {
					const double along = (double)i / steps;
					double swing = 0.0;
					if (braids > 1) {
						swing = k.braid * g * std::sin(TAU * k.turns * along + phase) * mind((1.0 - along) * k.meet, 1.0);
					}
					const double x = ax + xs[i] + swing;
					const double y = ay - k.sky * (1.0 - along);
					if (i > 0) {
						out.segment(px, py, x, y, (along - 1.0 / steps), along, q, gr, gg, gb, alpha, wide, thin, tint);
					}
					px = x;
					py = y;
				}
			}
			for (int64_t e = 0; e < n - 1; e++) {
				const double side = e % 2 == 0 ? 1.0 : -1.0;
				double px = 0.0, py = 0.0;
				for (int64_t i = 0; i < k.steps + 1; i++) {
					const double along = (double)i / steps;
					double stray = 0.0;
					if (i < k.steps) {
						stray = (strike_unit(seed, 600 + e * 32 + i) - 0.5) * 2.0 * jag * k.extra_jag +
								side * (double)(e + 1) * 1.5 * g * mind((1.0 - along) * k.meet, 1.0);
					}
					const double x = ax + xs[i] + stray;
					const double y = ay - k.sky * (1.0 - along);
					if (i > 0) {
						out.segment(px, py, x, y, (along - 1.0 / steps), along, q, (double)glow0.r, (double)glow0.g, (double)glow0.b,
								alpha * k.extra_alpha, glow_w, core_w * k.extra_core, k.core_tint);
					}
					px = x;
					py = y;
				}
			}
			const int64_t forks = k.forks_least + strike_hash(seed, 200) % k.forks_more;
			for (int64_t f = 0; f < forks; f++) {
				const int64_t start_at = k.fork_from + strike_hash(seed, 201 + f) % k.fork_span;
				const double side = strike_hash(seed, 210 + f) % 2 == 0 ? 1.0 : -1.0;
				const int64_t colour_at = bolt_strands > 0 ? (f % braids) : 0;
				double fr = (double)glow0.r;
				double fg = (double)glow0.g;
				double fb = (double)glow0.b;
				if (bolt_strands > 0) {
					const Color c = strand_colour[r * k.strands + colour_at];
					fr = (double)c.r;
					fg = (double)c.g;
					fb = (double)c.b;
				}
				const double length = k.fork * g * (0.6 + 0.6 * strike_unit(seed, 220 + f));
				double px = ax + xs[start_at];
				double py = ay - k.sky * (1.0 - (double)start_at / steps);
				const double fork_steps = (double)k.fork_steps;
				for (int64_t s = 0; s < k.fork_steps; s++) {
					const double dx = side * length / fork_steps * (0.5 + 0.7 * strike_unit(seed, 400 + f * 8 + s));
					const double dy = length / fork_steps * (0.6 + 0.6 * strike_unit(seed, 500 + f * 8 + s));
					const double taper = 1.0 - (double)s / fork_steps;
					const double start = (double)(start_at + s) / steps;
					out.segment(px, py, px + dx, py + dy, start, start + 1.0 / steps, q, fr, fg, fb, alpha * taper,
							glow_w * k.fork_core * taper, core_w * k.fork_core * taper, k.core_tint);
					px += dx;
					py += dy;
				}
			}
		}
	}
	looks->set(names.look_segs, out.segs);
	return r;
}

void MoteKernel::_bind_strike_methods() {
	ClassDB::bind_method(D_METHOD("configure_strikes", "config"), &MoteKernel::configure_strikes);
	ClassDB::bind_method(D_METHOD("check_strike_fields", "looks", "view"), &MoteKernel::check_strike_fields);
	ClassDB::bind_method(D_METHOD("strike_rows", "looks", "view", "from"), &MoteKernel::strike_rows);
}
