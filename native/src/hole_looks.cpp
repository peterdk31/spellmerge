// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// A black hole's arms in native code (native/README.md; the owner, 2026-12-17: "Anything that can be
// moved into native code and yield better performance should do so"), as methods of MoteKernel
// (mote_kernel.h): `hole_arms_step` is `HoleArms.step` (gameplay/feel/hole_arms.gd), every track's
// spots throwing what is owed and every mote falling in toward its hole (or `_step_track` of one
// track, a new hole's warm-up), and `hole_arms_draw` is its `draw`, every mote alive written as a row
// of a placed motes' batch (gameplay/feel/placed_motes.gd, its `put`), on the arms' and the batch's
// arrays in place, for one call, calling no script meanwhile. It does what the GDScript does, to the
// bit; the GDScript stays the reference and the fallback (tests/gameplay/feel/test_native_hole_arms.gd
// runs both side by side). Drawing only: the simulation never reads what it writes. Nothing is handed
// back: the arms ask nothing of a script.

#include "mote_kernel.h"
#include "packed.h"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_color_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>

#include <cmath>

using namespace godot;
using spellmerge::take_number;
using spellmerge::take_whole;

namespace {

// The members read and written: C++ name, GDScript member, type (one list each, so
// `check_hole_fields` sees every name used). The arms (`HoleArms`):
#define HOLE_ARMS_FIELDS(X) \
	X(tracks, "tracks", INT) \
	X(alive, "alive", INT) \
	X(used, "_used", PACKED_BYTE_ARRAY) \
	X(seen, "_seen", PACKED_BYTE_ARRAY) \
	X(throwing, "_throwing", PACKED_BYTE_ARRAY) \
	X(tight, "_tight", PACKED_BYTE_ARRAY) \
	X(at, "_at", PACKED_VECTOR2_ARRAY) \
	X(speed, "_speed", PACKED_VECTOR2_ARRAY) \
	X(inner, "_inner", PACKED_FLOAT32_ARRAY) \
	X(emit, "_emit", PACKED_FLOAT32_ARRAY) \
	X(source, "_source", PACKED_INT32_ARRAY) \
	X(core, "_core", PACKED_COLOR_ARRAY) \
	X(phase, "_phase", PACKED_FLOAT32_ARRAY) \
	X(owed, "_owed", PACKED_FLOAT32_ARRAY) \
	X(thrown, "_thrown", PACKED_INT32_ARRAY) \
	X(ring, "_ring", PACKED_INT32_ARRAY) \
	X(alive_of, "_alive", PACKED_INT32_ARRAY) \
	X(high, "_high", PACKED_INT32_ARRAY) \
	X(on, "_on", PACKED_BYTE_ARRAY) \
	X(place, "_place", PACKED_VECTOR2_ARRAY) \
	X(velocity, "_velocity", PACKED_VECTOR2_ARRAY) \
	X(born, "_born", PACKED_FLOAT32_ARRAY) \
	X(twinkle, "_twinkle", PACKED_FLOAT32_ARRAY)

// The placed motes' batch (`PlacedMotes`):
#define HOLE_PLACED_FIELDS(X) \
	X(rows, "rows", INT) \
	X(buffer, "_buffer", PACKED_FLOAT32_ARRAY) \
	X(now, "_now", FLOAT)

struct HoleNames {
#define HN_DECLARE(id, gd, type) StringName arms_##id;
	HOLE_ARMS_FIELDS(HN_DECLARE)
#undef HN_DECLARE
#define HN_DECLARE(id, gd, type) StringName placed_##id;
	HOLE_PLACED_FIELDS(HN_DECLARE)
#undef HN_DECLARE
	HoleNames() {
#define HN_INIT(id, gd, type) arms_##id = StringName(gd);
		HOLE_ARMS_FIELDS(HN_INIT)
#undef HN_INIT
#define HN_INIT(id, gd, type) placed_##id = StringName(gd);
		HOLE_PLACED_FIELDS(HN_INIT)
#undef HN_INIT
	}
};

HoleNames *hole_names = nullptr;

const HoleNames &hn() {
	if (hole_names == nullptr) {
		hole_names = new HoleNames();
	}
	return *hole_names;
}

constexpr double TAU_D = 6.28318530717958647692;

// `HoleArms._hash(a, b, c)`: a number in [0, 1) from three numbers.
inline double arms_hash(double a, double b, double c) {
	const double s = std::sin(a * 127.1 + b * 311.7 + c * 74.7) * 43758.5453;
	return s - std::floor(s);
}

// `HoleArms.spin_way(offset)`.
inline Vector2 spin_way(const Vector2 &offset) {
	return Vector2(offset.y, -offset.x) / (real_t)maxf((double)offset.length(), 0.001);
}

// The arms' arrays for one call.
struct Arms {
	int64_t tracks = 0;
	Arr<PackedByteArray> used, seen, throwing, tight, on;
	Arr<PackedVector2Array> at, speed, place, velocity;
	Arr<PackedFloat32Array> inner, emit, phase, owed, born, twinkle;
	Arr<PackedInt32Array> source, thrown, ring, alive, high;
	Arr<PackedColorArray> core;

	// Its arrays from `arms`; false when one is shorter than its tracks (or its motes) need, or a
	// ring's place or the places thrown into are past a track's MOTES.
	bool load(Object *arms, int64_t motes) {
		const HoleNames &k = hn();
		tracks = arms->get(k.arms_tracks);
		used.load(arms, k.arms_used);
		seen.load(arms, k.arms_seen);
		throwing.load(arms, k.arms_throwing);
		tight.load(arms, k.arms_tight);
		on.load(arms, k.arms_on);
		at.load(arms, k.arms_at);
		speed.load(arms, k.arms_speed);
		place.load(arms, k.arms_place);
		velocity.load(arms, k.arms_velocity);
		inner.load(arms, k.arms_inner);
		emit.load(arms, k.arms_emit);
		phase.load(arms, k.arms_phase);
		owed.load(arms, k.arms_owed);
		born.load(arms, k.arms_born);
		twinkle.load(arms, k.arms_twinkle);
		source.load(arms, k.arms_source);
		thrown.load(arms, k.arms_thrown);
		ring.load(arms, k.arms_ring);
		alive.load(arms, k.arms_alive_of);
		high.load(arms, k.arms_high);
		core.load(arms, k.arms_core);
		const int64_t t = tracks, m = tracks * motes;
		if (t < 0 || used.n < t || seen.n < t || throwing.n < t || tight.n < t || at.n < t || speed.n < t ||
				inner.n < t || emit.n < t || phase.n < t || owed.n < t || source.n < t || thrown.n < t ||
				ring.n < t || alive.n < t || high.n < t || core.n < t) {
			return false;
		}
		if (on.n < m || place.n < m || velocity.n < m || born.n < m || twinkle.n < m) {
			return false;
		}
		for (int64_t n = 0; n < t; n++) {
			if (high[n] < 0 || high[n] > motes || ring[n] < 0) {
				return false;
			}
		}
		return true;
	}
};

} // namespace

void MoteKernel::_make_hole_names() {
	hn();
}

void MoteKernel::_free_hole_names() {
	delete hole_names;
	hole_names = nullptr;
}

bool MoteKernel::configure_holes(const Dictionary &c) {
	HoleNumbers h;
	h.ready = take_whole(c, "MOTES", h.motes) && take_whole(c, "ARMS", h.arms) &&
			take_number(c, "FALL_TIME", h.fall_time) && take_number(c, "ARM_SPIN", h.arm_spin) &&
			take_number(c, "BIRTH_SPIN", h.birth_spin) && take_number(c, "JITTER", h.jitter) &&
			take_number(c, "FALL_FAR", h.fall_far) && take_number(c, "FALL_NEAR", h.fall_near) &&
			take_number(c, "SWIRL", h.swirl) && take_number(c, "STEER", h.steer) &&
			take_number(c, "TIGHT", h.tight) && take_number(c, "MOTE_LIFE", h.mote_life) &&
			take_number(c, "LIFE", h.life) && take_number(c, "FAR_AGE", h.far_age) &&
			take_whole(c, "DRAW_STRIDE", h.stride) && take_whole(c, "ROW_VX", h.row_vx) &&
			take_whole(c, "ROW_BORN", h.row_born) && take_whole(c, "ROW_X", h.row_x) &&
			take_whole(c, "ROW_VY", h.row_vy) && take_whole(c, "ROW_VZ", h.row_vz) &&
			take_whole(c, "ROW_Y", h.row_y) && take_whole(c, "ROW_SOURCE", h.row_source) &&
			take_whole(c, "ROW_KIND", h.row_kind) && take_whole(c, "ROW_LIFE", h.row_life) &&
			take_whole(c, "ROW_HEIGHT", h.row_height) && take_whole(c, "ROW_CORE", h.row_core) &&
			take_whole(c, "ROW_SEED", h.row_seed) && take_number(c, "SOURCE_CODE", h.source_code) &&
			take_number(c, "KIND_CODE", h.kind_code) && take_number(c, "LIFE_MAX", h.life_max) &&
			h.motes > 0 && h.arms > 0 && h.fall_time > 0.0;
	// Every number of a row within it.
	const int64_t offsets[] = { h.row_vx, h.row_born, h.row_x, h.row_vy, h.row_vz, h.row_y, h.row_source,
		h.row_kind, h.row_life, h.row_height, h.row_core + 2, h.row_seed };
	for (const int64_t at : offsets) {
		h.ready = h.ready && at >= 0 && at < h.stride;
	}
	_h = h;
	return _h.ready;
}

PackedStringArray MoteKernel::check_hole_fields(Object *arms, Object *placed) const {
	PackedStringArray wrong;
	const HoleNames &k = hn();
#define HN_CHECK(object, prefix, id, gd, type)                                         \
	if (object != nullptr && object->get(k.prefix##id).get_type() != Variant::type) { \
		wrong.push_back(String("member ") + gd + " missing or not " #type);            \
	}
#define HN_ARMS(id, gd, type) HN_CHECK(arms, arms_, id, gd, type)
#define HN_PLACED(id, gd, type) HN_CHECK(placed, placed_, id, gd, type)
	HOLE_ARMS_FIELDS(HN_ARMS)
	HOLE_PLACED_FIELDS(HN_PLACED)
#undef HN_PLACED
#undef HN_ARMS
#undef HN_CHECK
	return wrong;
}

bool MoteKernel::hole_arms_step(Object *arms, double now, double delta, int64_t many, int64_t track) {
	ERR_FAIL_NULL_V(arms, false);
	ERR_FAIL_COND_V(!_h.ready, false);
	Arms a;
	ERR_FAIL_COND_V(!a.load(arms, _h.motes), false);
	ERR_FAIL_COND_V(track >= a.tracks, false);
	const int64_t motes = _h.motes;

	// `_throw(t, i, now)`: a mote thrown into ring place `i` of track `t`, at the next spot in turn,
	// jittered.
	auto throw_mote = [&](int64_t t, int64_t i) {
		const int64_t n = a.thrown[t];
		a.thrown[t] = (int32_t)(n + 1);
		const double phase = (double)a.phase[t];
		// `spot_angle(n % ARMS, phase, now)`.
		const double angle = phase - now * _h.arm_spin * TAU_D + (double)(n % _h.arms) * TAU_D / (double)_h.arms;
		const Vector2 jitter = vmul(vmul(Vector2((real_t)(arms_hash((double)n, phase, 5.0) - 0.5),
												 (real_t)(arms_hash((double)n, phase, 6.0) - 0.5)),
										   2.0),
				_h.jitter);
		const double emit = (double)a.emit[t];
		const Vector2 offset = vmul(Vector2((real_t)std::cos(angle), (real_t)std::sin(angle)), emit) + jitter;
		a.on[i] = 1;
		a.alive[t] += 1;
		a.high[t] = (int32_t)maxi(a.high[t], i - t * motes + 1);
		a.twinkle[i] = (float)arms_hash((double)(i - t * motes), phase, 3.0);
		a.place[i] = a.at[t] + offset;
		// `birth_velocity(offset, emit)`.
		const Vector2 inward = -offset / (real_t)maxf((double)offset.length(), 0.001);
		a.velocity[i] = vmul(vmul(vmul(vmul(spin_way(offset), _h.arm_spin), TAU_D), emit), _h.birth_spin) +
				vmul(inward, _h.fall_far);
		a.born[i] = (float)now;
	};

	// `_step_track(t, now, delta, many)`: its spots throw what is owed (one each in turn, into the next
	// free place of its ring, `many` places; none while all are falling), then its motes fall.
	auto step_track = [&](int64_t t) {
		if (a.throwing[t] == 1 && many > 0) {
			a.owed[t] = (float)((double)a.owed[t] + delta * (double)many / _h.fall_time);
			const int64_t places = mini(many, motes);
			while ((double)a.owed[t] >= 1.0) {
				int64_t i = -1;
				for (int64_t k = 0; k < places; k++) {
					const int64_t place = ((int64_t)a.ring[t] + k) % places;
					if (a.on[t * motes + place] == 0) {
						i = t * motes + place;
						a.ring[t] = (int32_t)((place + 1) % places);
						break;
					}
				}
				if (i < 0) {
					a.owed[t] = 0.0f;
					break;
				}
				a.owed[t] = (float)((double)a.owed[t] - 1.0);
				throw_mote(t, i);
			}
		} else {
			a.owed[t] = 0.0f;
		}
		if (a.alive[t] == 0) {
			return;
		}
		const bool tight = a.tight[t] == 1;
		const double steer = 1.0 - std::exp(-_h.steer * delta * (tight ? _h.tight : 1.0));
		const Vector2 at = a.at[t];
		const Vector2 speed = a.speed[t];
		const double inner = (double)a.inner[t];
		const double emit = (double)a.emit[t];
		const int64_t first = t * motes;
		const double reach = maxf(emit - inner, 1.0);
		const int64_t high = a.high[t];
		for (int64_t m = 0; m < high; m++) {
			const int64_t i = first + m;
			if (a.on[i] == 0) {
				continue;
			}
			const Vector2 offset = a.place[i] - at;
			const double distance = maxf((double)offset.length(), 0.001);
			const double falling = lerpf(_h.fall_near, _h.fall_far, clampf((distance - inner) / reach, 0.0, 1.0));
			const Vector2 inward = -offset / (real_t)distance;
			const Vector2 wanted = tight
					? vmul(vmul(inward, falling), _h.tight)
					: vmul(inward + vmul(Vector2(offset.y, -offset.x) / (real_t)distance, _h.swirl), falling);
			const Vector2 velocity = a.velocity[i].lerp(wanted + speed, (real_t)steer);
			a.velocity[i] = velocity;
			const Vector2 next = offset + vmul(velocity, delta);
			// In at its core, through its middle in one step, or too old: gone.
			if ((double)next.length() <= inner || (double)next.dot(offset) <= 0.0 || now - (double)a.born[i] > _h.mote_life) {
				a.on[i] = 0;
				a.alive[t] -= 1;
				continue;
			}
			a.place[i] = a.place[i] + vmul(velocity, delta);
		}
	};

	if (track >= 0) {
		if (a.used[track] == 1) {
			step_track(track);
		}
		return true;
	}
	int64_t alive = 0;
	for (int64_t t = 0; t < a.tracks; t++) {
		if (a.used[t] == 0) {
			continue;
		}
		if (a.seen[t] == 0) {
			a.throwing[t] = 0;
			a.tight[t] = 1;
			a.speed[t] = Vector2();
		}
		step_track(t);
		const int64_t left = a.alive[t];
		if (a.seen[t] == 0 && left == 0) {
			a.used[t] = 0;
		}
		alive += left;
		a.seen[t] = 0;
	}
	arms->set(hn().arms_alive, alive);
	return true;
}

bool MoteKernel::hole_arms_draw(Object *arms, Object *placed, int64_t kind) {
	ERR_FAIL_NULL_V(arms, false);
	ERR_FAIL_NULL_V(placed, false);
	ERR_FAIL_COND_V(!_h.ready, false);
	const HoleNames &k = hn();
	Arms a;
	ERR_FAIL_COND_V(!a.load(arms, _h.motes), false);
	Arr<PackedFloat32Array> buffer;
	buffer.load(placed, k.placed_buffer);
	const int64_t first_row = placed->get(k.placed_rows);
	const double placed_now = placed->get(k.placed_now);
	// Room for every mote alive past the rows placed (`PlacedMotes.hold`, GDScript's): counted here
	// as the loop below walks them.
	int64_t alive = 0;
	for (int64_t t = 0; t < a.tracks; t++) {
		if (a.used[t] == 0 || a.alive[t] == 0) {
			continue;
		}
		const int64_t first = t * _h.motes;
		for (int64_t m = 0; m < a.high[t]; m++) {
			alive += a.on[first + m] != 0 ? 1 : 0;
		}
	}
	ERR_FAIL_COND_V(first_row < 0, false);
	// Short of room (the arms' `alive`, which `hold` was given, not yet counted since a warm-up):
	// GDScript's `put` grows the batch and draws them, no error.
	if ((first_row + alive) * _h.stride > buffer.n) {
		return false;
	}
	const double source_code = _h.source_code, kind_code = _h.kind_code;
	int64_t rows = first_row;
	for (int64_t t = 0; t < a.tracks; t++) {
		if (a.used[t] == 0 || a.alive[t] == 0) {
			continue;
		}
		const double inner = (double)a.inner[t];
		const double span = maxf((double)a.emit[t] - inner, 1.0);
		const Vector2 at = a.at[t];
		const int64_t source = a.source[t];
		const Color core = a.core[t];
		const int64_t first = t * _h.motes;
		for (int64_t m = 0; m < a.high[t]; m++) {
			const int64_t i = first + m;
			if (a.on[i] == 0) {
				continue;
			}
			const Vector2 place = a.place[i];
			const double out = clampf(((double)place.distance_to(at) - inner) / span, 0.0, 1.0);
			// `PlacedMotes.put(place, kind, source, core, FAR_AGE * out, twinkle, LIFE, true)`.
			const double age = _h.far_age * out;
			float *w = buffer.p + rows * _h.stride;
			w[_h.row_vx] = 0.0f;
			w[_h.row_born] = (float)(placed_now - age);
			w[_h.row_x] = place.x;
			w[_h.row_vy] = 0.0f;
			w[_h.row_vz] = 0.0f;
			w[_h.row_y] = place.y;
			w[_h.row_source] = (float)((double)source / source_code);
			w[_h.row_kind] = (float)((double)kind / kind_code);
			w[_h.row_life] = (float)(_h.life / _h.life_max);
			w[_h.row_height] = 0.0f;
			w[_h.row_core] = core.r;
			w[_h.row_core + 1] = core.g;
			w[_h.row_core + 2] = core.b;
			w[_h.row_seed] = a.twinkle[i];
			rows += 1;
		}
	}
	placed->set(k.placed_rows, rows);
	return true;
}

void MoteKernel::_bind_hole_methods() {
	ClassDB::bind_method(D_METHOD("configure_holes", "config"), &MoteKernel::configure_holes);
	ClassDB::bind_method(D_METHOD("check_hole_fields", "arms", "placed"), &MoteKernel::check_hole_fields);
	ClassDB::bind_method(D_METHOD("hole_arms_step", "arms", "now", "delta", "many", "track"), &MoteKernel::hole_arms_step);
	ClassDB::bind_method(D_METHOD("hole_arms_draw", "arms", "placed", "kind"), &MoteKernel::hole_arms_draw);
}
