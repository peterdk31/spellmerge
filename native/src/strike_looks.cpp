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
	X(spare_caster, "_spare_caster", INT) \
	X(glow_at, "_glow_at", PACKED_VECTOR2_ARRAY) \
	X(glow_col, "_glow_col", PACKED_COLOR_ARRAY) \
	X(glow_idx, "_glow_idx", PACKED_INT32_ARRAY) \
	X(core_at, "_core_at", PACKED_VECTOR2_ARRAY) \
	X(core_col, "_core_col", PACKED_COLOR_ARRAY) \
	X(core_idx, "_core_idx", PACKED_INT32_ARRAY) \
	X(light_at, "_light_at", PACKED_VECTOR2_ARRAY) \
	X(light_col, "_light_col", PACKED_COLOR_ARRAY) \
	X(light_idx, "_light_idx", PACKED_INT32_ARRAY) \
	X(flash_at, "_flash_at", PACKED_VECTOR2_ARRAY) \
	X(flash_col, "_flash_col", PACKED_COLOR_ARRAY) \
	X(flash_idx, "_flash_idx", PACKED_INT32_ARRAY) \
	X(ring_at, "_ring_at", PACKED_VECTOR2_ARRAY) \
	X(ring_col, "_ring_col", PACKED_COLOR_ARRAY) \
	X(ring_idx, "_ring_idx", PACKED_INT32_ARRAY) \
	X(glow_made, "_glow_made", INT) \
	X(core_made, "_core_made", INT) \
	X(light_made, "_light_made", INT) \
	X(flash_made, "_flash_made", INT) \
	X(ring_made, "_ring_made", INT)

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
	X(strand_colour, "strand_colour", PACKED_COLOR_ARRAY) \
	X(radius, "radius", PACKED_FLOAT32_ARRAY)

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
			take_number(c, "WHITE_G", k.white_g) && take_number(c, "WHITE_B", k.white_b) &&
			take_whole(c, "CIRCLE", k.circle) && take_number(c, "FEATHER", k.feather) &&
			take_number(c, "RING_TIME", k.ring_time) && take_number(c, "RING_LINE", k.ring_line) &&
			take_number(c, "RING_ALPHA", k.ring_alpha) && take_number(c, "RING_INNER", k.ring_inner) &&
			take_number(c, "RING_INNER_ALPHA", k.ring_inner_alpha) && take_number(c, "GROUND_GLOW", k.ground_glow) &&
			take_number(c, "GROUND_ALPHA", k.ground_alpha) && take_whole(c, "BLOOM_RINGS", k.bloom_rings) &&
			take_number(c, "BLOOM_WHITE", k.bloom_white) && take_number(c, "LIGHT_MID", k.light_mid) &&
			take_number(c, "LIGHT_HALF", k.light_half) && take_number(c, "LIGHT_EDGE", k.light_edge) &&
			take_number(c, "FLASH", k.flash) && take_number(c, "FLASH_TIME", k.flash_time) &&
			take_number(c, "FLASH_ALPHA", k.flash_alpha) && take_number(c, "FLASH_MID", k.flash_mid) &&
			take_number(c, "FLASH_HALF", k.flash_half) && take_number(c, "FLASH_EDGE", k.flash_edge) &&
			take_number(c, "GLOW_OUTER", k.glow_outer) && take_number(c, "GLOW_OUTER_ALPHA", k.glow_outer_alpha);
	// What the loop leans on: whole numbers it divides by or takes a remainder of, and its scratch.
	k.ready = k.ready && k.steps > 0 && k.steps <= 256 && k.fork_steps > 0 && k.forks_more > 0 && k.fork_span > 0 &&
			k.strands > 0 && k.stack_most > 0 && k.grow > 0.0 && k.xfade > 0.0 && k.flick_span > 0.0 &&
			k.fork_from >= 0 && k.fork_from + k.fork_span <= k.steps && k.circle >= 3 && k.circle <= 1024 &&
			k.bloom_rings > 0 && k.ring_time > 0.0 && k.flash_time > 0.0;
	if (k.ready) {
		_s_xs.assign((size_t)(k.steps + 1), 0.0);
		// `ThunderboltLooks._make_round`.
		_s_round.assign((size_t)(k.circle * 2), 0.0);
		for (int64_t i = 0; i < k.circle; i++) {
			const double a = TAU * (double)i / (double)k.circle;
			_s_round[(size_t)(i * 2)] = std::cos(a);
			_s_round[(size_t)(i * 2 + 1)] = std::sin(a);
		}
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

namespace {

// One triangle list of the look (`ThunderboltLooks._quad`, `_disc`, `_ring`, `_strip`), on its arrays.
struct TriList {
	Vector2 *at = nullptr;
	Color *col = nullptr;
	int32_t *idx = nullptr;
	int64_t points = 0, indices = 0;
	// Its quads, discs or rings whose indices are written already (`_glow_made` and the others).
	int64_t made = 0;
	const double *round = nullptr;
	int64_t circle = 0;

	bool load(Arr<PackedVector2Array> &a, Arr<PackedColorArray> &c, Arr<PackedInt32Array> &i) {
		at = a.p;
		col = c.p;
		idx = i.p;
		points = a.n;
		indices = i.n;
		return c.n == a.n;
	}

	// `_quad`.
	void quad(int64_t q, const Vector2 &a, const Vector2 &b, double wide, const Color &colour) {
		const double ax = (double)a.x, ay = (double)a.y, bx = (double)b.x, by = (double)b.y;
		const double dx = bx - ax, dy = by - ay;
		const double length = std::sqrt(dx * dx + dy * dy);
		double nx = 0.0, ny = 0.0;
		if (length > 0.0) {
			nx = -dy / length * wide * 0.5;
			ny = dx / length * wide * 0.5;
		}
		const int64_t p = q * 4;
		at[p] = Vector2((real_t)(ax + nx), (real_t)(ay + ny));
		at[p + 1] = Vector2((real_t)(ax - nx), (real_t)(ay - ny));
		at[p + 2] = Vector2((real_t)(bx - nx), (real_t)(by - ny));
		at[p + 3] = Vector2((real_t)(bx + nx), (real_t)(by + ny));
		for (int64_t k = 0; k < 4; k++) {
			col[p + k] = colour;
		}
		if (q < made) {
			return;
		}
		int32_t *o = idx + q * 6;
		o[0] = (int32_t)p;
		o[1] = (int32_t)(p + 1);
		o[2] = (int32_t)(p + 2);
		o[3] = (int32_t)p;
		o[4] = (int32_t)(p + 2);
		o[5] = (int32_t)(p + 3);
	}

	// `_strip`.
	int64_t strip(int64_t i, int64_t inner, int64_t outer) {
		for (int64_t k = 0; k < circle; k++) {
			const int64_t k1 = (k + 1) % circle;
			idx[i] = (int32_t)(inner + k);
			idx[i + 1] = (int32_t)(outer + k);
			idx[i + 2] = (int32_t)(outer + k1);
			idx[i + 3] = (int32_t)(inner + k);
			idx[i + 4] = (int32_t)(outer + k1);
			idx[i + 5] = (int32_t)(inner + k1);
			i += 6;
		}
		return i;
	}

	// The points of one circle round (cx, cy), `out` from it, in (r, g, b, alpha), from `base`.
	void circle_at(int64_t base, double cx, double cy, double out, const Color &colour, double alpha) {
		const Color c(colour.r, colour.g, colour.b, (float)alpha);
		for (int64_t k = 0; k < circle; k++) {
			at[base + k] = Vector2((real_t)(cx + round[k * 2] * out), (real_t)(cy + round[k * 2 + 1] * out));
			col[base + k] = c;
		}
	}

	// `_disc`.
	void disc(int64_t d, const Vector2 &where, double radius, const Color &colour, double mid, double half, double edge, double feather_of) {
		const int64_t disc_points = 1 + 3 * circle;
		const int64_t disc_indices = 3 * circle + 2 * 6 * circle;
		const int64_t p = d * disc_points;
		const double cx = (double)where.x, cy = (double)where.y;
		at[p] = Vector2((real_t)cx, (real_t)cy);
		col[p] = Color(colour.r, colour.g, colour.b, (float)mid);
		const double feather = radius > 0.0 ? feather_of : 0.0;
		for (int64_t band = 0; band < 3; band++) {
			const double out = band == 0 ? radius * 0.5 : (band == 1 ? radius : radius + feather);
			const double alpha = band == 0 ? half : (band == 1 ? edge : 0.0);
			circle_at(p + 1 + band * circle, cx, cy, out, colour, alpha);
		}
		if (d < made) {
			return;
		}
		int64_t i = d * disc_indices;
		for (int64_t k = 0; k < circle; k++) {
			const int64_t k1 = (k + 1) % circle;
			idx[i] = (int32_t)p;
			idx[i + 1] = (int32_t)(p + 1 + k);
			idx[i + 2] = (int32_t)(p + 1 + k1);
			i += 3;
		}
		for (int64_t band = 0; band < 2; band++) {
			const int64_t inner = p + 1 + band * circle;
			i = strip(i, inner, inner + circle);
		}
	}

	// `_ring`.
	void ring(int64_t n, const Vector2 &where, double radius, double line, const Color &colour, double feather_of) {
		const int64_t ring_points = 4 * circle;
		const int64_t ring_indices = 3 * 6 * circle;
		const int64_t p = n * ring_points;
		const double cx = (double)where.x, cy = (double)where.y;
		const double h = radius > 0.0 ? line * 0.5 : 0.0;
		const double feather = radius > 0.0 ? feather_of : 0.0;
		for (int64_t band = 0; band < 4; band++) {
			double out = radius - h - feather;
			double alpha = 0.0;
			if (band == 1) {
				out = radius - h;
				alpha = (double)colour.a;
			} else if (band == 2) {
				out = radius + h;
				alpha = (double)colour.a;
			} else if (band == 3) {
				out = radius + h + feather;
			}
			out = maxd(out, 0.0);
			circle_at(p + band * circle, cx, cy, out, colour, alpha);
		}
		if (n < made) {
			return;
		}
		int64_t i = n * ring_indices;
		for (int64_t band = 0; band < 3; band++) {
			i = strip(i, p + band * circle, p + (band + 1) * circle);
		}
	}
};

} // namespace

bool MoteKernel::strike_tris(Object *looks, Object *view) {
	ERR_FAIL_NULL_V(looks, false);
	ERR_FAIL_NULL_V(view, false);
	ERR_FAIL_COND_V(!_s.ready, false);
	const StrikeNumbers &k = _s;
	const StrikeNames &names = sn();
	const int64_t bolts = view->get(names.view_bolts);
	const int64_t segs = looks->get(names.look_segs);
	Arr<PackedVector2Array> at, seg_a, seg_b;
	Arr<PackedFloat32Array> age, life, grown, radius, seg_wide, seg_thin, bright;
	Arr<PackedColorArray> seg_glow, seg_core, colour;
	at.load(view, names.view_at);
	age.load(view, names.view_age);
	life.load(view, names.view_life);
	grown.load(view, names.view_grown);
	radius.load(view, names.view_radius);
	seg_a.load(looks, names.look_seg_a);
	seg_b.load(looks, names.look_seg_b);
	seg_glow.load(looks, names.look_seg_glow);
	seg_core.load(looks, names.look_seg_core);
	seg_wide.load(looks, names.look_seg_wide);
	seg_thin.load(looks, names.look_seg_thin);
	colour.load(looks, names.look_colour);
	bright.load(looks, names.look_bright);
	ERR_FAIL_COND_V(bolts < 0 || at.n < bolts || age.n < bolts || life.n < bolts || grown.n < bolts || radius.n < bolts ||
					colour.n < bolts || bright.n < bolts,
			false);
	ERR_FAIL_COND_V(segs < 0 || seg_a.n < segs || seg_b.n < segs || seg_glow.n < segs || seg_core.n < segs ||
					seg_wide.n < segs || seg_thin.n < segs,
			false);
	Arr<PackedVector2Array> glow_at, core_at, light_at, flash_at, ring_at;
	Arr<PackedColorArray> glow_col, core_col, light_col, flash_col, ring_col;
	Arr<PackedInt32Array> glow_idx, core_idx, light_idx, flash_idx, ring_idx;
	glow_at.load(looks, names.look_glow_at);
	glow_col.load(looks, names.look_glow_col);
	glow_idx.load(looks, names.look_glow_idx);
	core_at.load(looks, names.look_core_at);
	core_col.load(looks, names.look_core_col);
	core_idx.load(looks, names.look_core_idx);
	light_at.load(looks, names.look_light_at);
	light_col.load(looks, names.look_light_col);
	light_idx.load(looks, names.look_light_idx);
	flash_at.load(looks, names.look_flash_at);
	flash_col.load(looks, names.look_flash_col);
	flash_idx.load(looks, names.look_flash_idx);
	ring_at.load(looks, names.look_ring_at);
	ring_col.load(looks, names.look_ring_col);
	ring_idx.load(looks, names.look_ring_idx);
	TriList glow, core, light, flash, ring;
	const int64_t disc_points = 1 + 3 * k.circle, disc_indices = 3 * k.circle + 2 * 6 * k.circle;
	const int64_t ring_points = 4 * k.circle, ring_indices = 3 * 6 * k.circle;
	// The lists are as long as `_size_tris` made them for these segments and bolts.
	ERR_FAIL_COND_V(!glow.load(glow_at, glow_col, glow_idx) || glow.points != segs * 8 || glow.indices != segs * 12, false);
	ERR_FAIL_COND_V(!core.load(core_at, core_col, core_idx) || core.points != segs * 4 || core.indices != segs * 6, false);
	ERR_FAIL_COND_V(!light.load(light_at, light_col, light_idx) || light.points != bolts * disc_points || light.indices != bolts * disc_indices, false);
	ERR_FAIL_COND_V(!flash.load(flash_at, flash_col, flash_idx) || flash.points != bolts * disc_points || flash.indices != bolts * disc_indices, false);
	ERR_FAIL_COND_V(!ring.load(ring_at, ring_col, ring_idx) || ring.points != bolts * 2 * ring_points || ring.indices != bolts * 2 * ring_indices, false);
	for (TriList *list : { &glow, &core, &light, &flash, &ring }) {
		list->round = _s_round.data();
		list->circle = k.circle;
	}
	glow.made = looks->get(names.look_glow_made);
	core.made = looks->get(names.look_core_made);
	light.made = looks->get(names.look_light_made);
	flash.made = looks->get(names.look_flash_made);
	ring.made = looks->get(names.look_ring_made);
	for (int64_t s = 0; s < segs; s++) {
		const Color c = seg_glow[s];
		glow.quad(s * 2, seg_a[s], seg_b[s], (double)seg_wide[s] * k.glow_outer, Color(c.r, c.g, c.b, (float)((double)c.a * k.glow_outer_alpha)));
		glow.quad(s * 2 + 1, seg_a[s], seg_b[s], (double)seg_wide[s], c);
		core.quad(s, seg_a[s], seg_b[s], maxd((double)seg_thin[s], 1.0), seg_core[s]);
	}
	for (int64_t r = 0; r < bolts; r++) {
		const Vector2 where = at[r];
		const double age_r = (double)age[r];
		const Color c = colour[r];
		// `_bloom_colour`.
		const Color bloom((float)((double)c.r + (1.0 - (double)c.r) * k.bloom_white), (float)((double)c.g + (1.0 - (double)c.g) * k.bloom_white),
				(float)((double)c.b + (1.0 - (double)c.b) * k.bloom_white), (float)((double)c.a + (1.0 - (double)c.a) * k.bloom_white));
		// `reach`.
		const double grow_x = clampd(age_r / k.grow, 0.0, 1.0);
		const double grown_in = 1.0 - (1.0 - grow_x) * (1.0 - grow_x);
		const double ring_strength = k.ground_alpha * (double)bright[r] * grown_in / (double)k.bloom_rings;
		light.disc(r, where, (double)radius[r] * k.ground_glow, bloom, ring_strength * k.light_mid, ring_strength * k.light_half,
				ring_strength * k.light_edge, k.feather);
		const double flash_now = grown_in * clampd(1.0 - (age_r - k.grow) / k.flash_time, 0.0, 1.0);
		const double flash_strength = k.flash_alpha * flash_now;
		flash.disc(r, where, flash_now > 0.0 ? (double)radius[r] * k.flash : 0.0, bloom, flash_strength * k.flash_mid,
				flash_strength * k.flash_half, flash_strength * k.flash_edge, k.feather);
		const double g = (double)grown[r];
		const double life_r = maxd((double)life[r], 0.001);
		const double fade = clampd(1.0 - age_r / life_r, 0.0, 1.0) * grown_in;
		// `ring_radius`: its circle times `ring_share`.
		const double ring_x = clampd(age_r / k.ring_time, 0.0, 1.0);
		double ring_r = (double)radius[r] * (1.0 - (1.0 - ring_x) * (1.0 - ring_x));
		if (ring_r <= 0.5) {
			ring_r = 0.0;
		}
		ring.ring(r * 2, where, ring_r, k.ring_line * g, Color(c.r, c.g, c.b, (float)(k.ring_alpha * fade)), k.feather);
		ring.ring(r * 2 + 1, where, ring_r * k.ring_inner, k.ring_line * 0.5 * g, Color(1.0f, 1.0f, 1.0f, (float)(k.ring_inner_alpha * fade * fade)),
				k.feather);
	}
	looks->set(names.look_glow_made, segs * 2);
	looks->set(names.look_core_made, segs);
	looks->set(names.look_light_made, bolts);
	looks->set(names.look_flash_made, bolts);
	looks->set(names.look_ring_made, bolts * 2);
	return true;
}

void MoteKernel::_bind_strike_methods() {
	ClassDB::bind_method(D_METHOD("strike_tris", "looks", "view"), &MoteKernel::strike_tris);
	ClassDB::bind_method(D_METHOD("configure_strikes", "config"), &MoteKernel::configure_strikes);
	ClassDB::bind_method(D_METHOD("check_strike_fields", "looks", "view"), &MoteKernel::check_strike_fields);
	ClassDB::bind_method(D_METHOD("strike_rows", "looks", "view", "from"), &MoteKernel::strike_rows);
}
