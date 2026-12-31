// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// A Pulse ring's motes in native code (native/README.md), as a method of MoteKernel (mote_kernel.h):
// `pulse_ring` is `PulseRings._ring` (gameplay/feel/pulse_rings.gd), one live ring of the frame's
// `PulseView`: the trail over the band its edge swept and the sparks and card particles along its edge,
// laid into the frame's births (gameplay/feel/births.gd, birth_rows.h) in place, calling no script (the
// births' dice are the engine's RandomNumberGenerator, rolled as `Births.roll` and `dice` roll them).
// It does what the GDScript does, to the bit; the GDScript stays the reference and the fallback
// (tests/gameplay/feel/test_native_pulse_rings.gd runs both side by side). Drawing only: the simulation
// never reads what it writes.

#include "birth_rows.h"
#include "dmath.h"
#include "mote_kernel.h"
#include "packed.h"

#include <godot_cpp/classes/random_number_generator.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/packed_color_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>

#include <cmath>

using namespace godot;
using spellmerge::take_number;
using spellmerge::take_whole;

namespace {

// The members read and written: C++ name, GDScript member, type (one list each, so
// `check_pulse_fields` sees every name used). The view (`PulseView`):
#define PULSE_VIEW_FIELDS(X) \
	X(id, "id", PACKED_INT64_ARRAY) \
	X(centre, "centre", PACKED_VECTOR2_ARRAY) \
	X(radius, "radius", PACKED_FLOAT32_ARRAY) \
	X(tag, "tag", PACKED_INT64_ARRAY) \
	X(look, "look", PACKED_INT32_ARRAY) \
	X(core, "core", PACKED_COLOR_ARRAY) \
	X(stop, "stop", PACKED_FLOAT32_ARRAY)

// The births (`Births`):
#define PULSE_BIRTH_FIELDS(X) \
	X(rows, "rows", PACKED_FLOAT32_ARRAY) \
	X(count, "count", INT) \
	X(dropped, "dropped", INT) \
	X(rng, "_rng", OBJECT)

struct PulseNames {
#define PN_DECLARE(id, gd, type) StringName view_##id;
	PULSE_VIEW_FIELDS(PN_DECLARE)
#undef PN_DECLARE
#define PN_DECLARE(id, gd, type) StringName birth_##id;
	PULSE_BIRTH_FIELDS(PN_DECLARE)
#undef PN_DECLARE
	PulseNames() {
#define PN_INIT(id, gd, type) view_##id = StringName(gd);
		PULSE_VIEW_FIELDS(PN_INIT)
#undef PN_INIT
#define PN_INIT(id, gd, type) birth_##id = StringName(gd);
		PULSE_BIRTH_FIELDS(PN_INIT)
#undef PN_INIT
	}
};

PulseNames *pulse_names = nullptr;

const PulseNames &pn() {
	if (pulse_names == nullptr) {
		pulse_names = new PulseNames();
	}
	return *pulse_names;
}

constexpr double TAU_D = 6.28318530717958647692;
constexpr double PI_D = 3.14159265358979323846;

// `Births.emitting_layer`: one of the kinds in `emitting` (`kinds` of them, at least one) at random.
int64_t emitting_layer(RandomNumberGenerator *rng, int64_t emitting, int64_t kinds) {
	int64_t pick = rng->randi_range(0, (int32_t)(kinds - 1));
	int64_t kind = 1;
	for (int64_t bits = emitting; bits != 0; bits >>= 1) {
		if ((bits & 1) != 0) {
			if (pick == 0) {
				return kind;
			}
			pick -= 1;
		}
		kind += 1;
	}
	return 0;
}

} // namespace

void MoteKernel::_make_pulse_names() {
	pn();
}

void MoteKernel::_free_pulse_names() {
	delete pulse_names;
	pulse_names = nullptr;
}

bool MoteKernel::configure_pulses(const Dictionary &c) {
	_pulses_ready = take_whole(c, "SEGMENTS", _r_segments) && take_whole(c, "EMITTING_MASK", _r_emitting_mask) &&
			take_number(c, "SPARKS_PER_100", _r_sparks) && take_number(c, "INFUSED_SHARE", _r_infused) &&
			take_number(c, "PARTICLES_PER_100", _r_particles) && take_number(c, "TRAIL_AREA", _r_trail_area) &&
			_r_births.take(c) && _r_segments > 0 && _r_trail_area > 0.0;
	return _pulses_ready;
}

PackedStringArray MoteKernel::check_pulse_fields(Object *view, Object *births) const {
	PackedStringArray wrong;
	const PulseNames &k = pn();
#define PN_CHECK(object, prefix, id, gd, type)                                         \
	if (object != nullptr && object->get(k.prefix##id).get_type() != Variant::type) { \
		wrong.push_back(String("member ") + gd + " missing or not " #type);            \
	}
#define PN_VIEW(id, gd, type) PN_CHECK(view, view_, id, gd, type)
#define PN_BIRTH(id, gd, type) PN_CHECK(births, birth_, id, gd, type)
	PULSE_VIEW_FIELDS(PN_VIEW)
	PULSE_BIRTH_FIELDS(PN_BIRTH)
#undef PN_BIRTH
#undef PN_VIEW
#undef PN_CHECK
	if (births != nullptr && Object::cast_to<RandomNumberGenerator>((Object *)births->get(k.birth_rng)) == nullptr) {
		wrong.push_back("member _rng not a RandomNumberGenerator");
	}
	return wrong;
}

bool MoteKernel::pulse_ring(Object *view, int64_t r, double was, double delta, int64_t ramp, Object *births) {
	ERR_FAIL_NULL_V(view, true);
	ERR_FAIL_NULL_V(births, true);
	ERR_FAIL_COND_V(!_pulses_ready, true);
	const PulseNames &k = pn();
	Arr<PackedInt64Array> id, tags;
	Arr<PackedVector2Array> centres;
	Arr<PackedFloat32Array> radii, stop, rows;
	Arr<PackedInt32Array> looks;
	Arr<PackedColorArray> cores;
	id.load(view, k.view_id);
	tags.load(view, k.view_tag);
	centres.load(view, k.view_centre);
	radii.load(view, k.view_radius);
	stop.load(view, k.view_stop);
	looks.load(view, k.view_look);
	cores.load(view, k.view_core);
	ERR_FAIL_COND_V(r < 0 || id.n <= r || tags.n <= r || centres.n <= r || radii.n <= r || looks.n <= r || cores.n <= r ||
					stop.n < (r + 1) * _r_segments,
			true);
	rows.load(births, k.birth_rows);
	ERR_FAIL_COND_V(rows.n < _r_births.most * _r_births.stride, true);
	RandomNumberGenerator *rng = Object::cast_to<RandomNumberGenerator>((Object *)births->get(k.birth_rng));
	ERR_FAIL_NULL_V(rng, true);
	int64_t count = births->get(k.birth_count);
	int64_t dropped = births->get(k.birth_dropped);

	const double radius = (double)radii[r];
	const Vector2 centre = centres[r];
	const int64_t look = looks[r];
	const int64_t tag = tags[r];
	const Color tint = cores[r];
	const Color core(tint.r, tint.g, tint.b, 1.0f);
	const Color white(1.0f, 1.0f, 1.0f, 1.0f);
	const float *stops = stop.p + r * _r_segments;
	const double segment = TAU_D / (double)_r_segments;
	// A way out from the centre at random, and how far the ring's segment there goes out
	// (`PulseView.stop_toward`, `CarrierPulse.segment_of`).
	const auto roll_way = [&]() { return Vector2(1.0f, 0.0f).rotated((real_t)((double)rng->randf() * TAU_D)); };
	const auto stop_toward = [&](const Vector2 &way) {
		int64_t s = floori(dmath::angle(way) / segment + 0.5) % _r_segments;
		return (double)stops[s < 0 ? s + _r_segments : s];
	};
	const auto lay = [&]() {
		// The trail: over the band swept, evenly by area, thrown back the way the edge came.
		const double low = minf(was, radius);
		const double high = maxf(was, radius);
		const double back = was > radius ? 1.0 : (was < radius ? -1.0 : 0.0);
		const int64_t code = tail_code(_r_births, id[r]);
		const int64_t trail = births_roll(rng, PI_D * (high * high - low * low) / _r_trail_area);
		for (int64_t n = 0; n < trail; n++) {
			const Vector2 out = roll_way();
			const double at = std::sqrt(lerpf(low * low, high * high, (double)rng->randf()));
			if (stop_toward(out) < at) {
				continue;
			}
			if (!_r_births.add(rows.p, count, dropped, centre + vmul(out, at), vmul(out, back), code, ramp, look, core, tag)) {
				return false;
			}
		}
		if (!(radius > 0.0)) {
			return true;
		}
		// The edge.
		const double edge = TAU_D * radius / 100.0 * delta;
		const int64_t sparks = births_roll(rng, _r_sparks * edge);
		for (int64_t n = 0; n < sparks; n++) {
			const Vector2 out = roll_way();
			const Color colour = (double)rng->randf() < _r_infused ? core : white;
			if (stop_toward(out) < radius) {
				continue;
			}
			if (!_r_births.add(rows.p, count, dropped, centre + vmul(out, radius), out, 0, ramp, look, colour, tag)) {
				return false;
			}
		}
		const int64_t emitting = look & _r_emitting_mask;
		if (emitting == 0) {
			return true;
		}
		const int64_t kinds = __builtin_popcountll((unsigned long long)emitting);
		const int64_t particles = births_roll(rng, _r_particles * edge);
		for (int64_t n = 0; n < particles; n++) {
			const Vector2 out = roll_way();
			if (stop_toward(out) < radius) {
				continue;
			}
			const int64_t layer = emitting_layer(rng, emitting, kinds);
			if (!_r_births.add(rows.p, count, dropped, centre + vmul(out, radius), out, layer, ramp, look, core, tag)) {
				return false;
			}
		}
		return true;
	};
	const bool room = lay();
	births->set(k.birth_count, count);
	births->set(k.birth_dropped, dropped);
	return room;
}

void MoteKernel::_bind_pulse_methods() {
	ClassDB::bind_method(D_METHOD("configure_pulses", "config"), &MoteKernel::configure_pulses);
	ClassDB::bind_method(D_METHOD("check_pulse_fields", "view", "births"), &MoteKernel::check_pulse_fields);
	ClassDB::bind_method(D_METHOD("pulse_ring", "view", "r", "was", "delta", "ramp", "births"), &MoteKernel::pulse_ring);
}
