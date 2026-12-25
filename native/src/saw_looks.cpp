// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// The saw discs' look in native code (native/README.md; the owner, 2026-12-17: "Anything that can be
// moved into native code and yield better performance should do so"), as a method of MoteKernel
// (mote_kernel.h): `saw_rows` is the loop of `SawLooks.step` (gameplay/feel/saw_looks.gd), each disc
// of a frame's `SawView` found in last frame's lists, written as its row of the batch, and its trail
// and the sparks it throws off its wall laid into the frame's births (gameplay/feel/births.gd,
// birth_rows.h), on the arrays of the look, the view and the births in place, for one call, calling
// no script meanwhile (the births' dice are the engine's RandomNumberGenerator, rolled as
// `Births.roll` and `dice` roll them). It does what the GDScript does, to the bit; the GDScript stays
// the reference and the fallback (tests/gameplay/feel/test_native_saw_looks.gd runs both side by
// side). Drawing only: the simulation never reads what it writes.
//
// A disc whose caster's ramp is not yet asked this frame (a script's answer; a caster past the actors'
// table in the look's last slot, the one in `_spare_caster`) is handed back: the call returns its
// index, GDScript draws that one disc and calls again from the next. A frame hands back about one
// disc a caster.

#include "birth_rows.h"
#include "mote_kernel.h"
#include "packed.h"

#include <godot_cpp/classes/random_number_generator.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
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
// `check_saw_fields` sees every name used). The look (`SawLooks`):
#define SAW_LOOK_FIELDS(X) \
	X(rows, "_rows", PACKED_FLOAT32_ARRAY) \
	X(last_count, "_last_count", INT) \
	X(last_id, "_last_id", PACKED_INT64_ARRAY) \
	X(last_at, "_last_at", PACKED_VECTOR2_ARRAY) \
	X(last_shown, "_last_shown", PACKED_FLOAT32_ARRAY) \
	X(next_id, "_next_id", PACKED_INT64_ARRAY) \
	X(next_at, "_next_at", PACKED_VECTOR2_ARRAY) \
	X(next_shown, "_next_shown", PACKED_FLOAT32_ARRAY) \
	X(hint, "_hint", INT) \
	X(ramp, "_ramp", PACKED_INT32_ARRAY) \
	X(ramp_frame, "_ramp_frame", PACKED_INT32_ARRAY) \
	X(ramp_colour, "_ramp_colour", PACKED_COLOR_ARRAY) \
	X(frame, "_frame", INT) \
	X(spare_caster, "_spare_caster", INT)

// The view (`SawView`):
#define SAW_VIEW_FIELDS(X) \
	X(discs, "discs", INT) \
	X(id, "id", PACKED_INT64_ARRAY) \
	X(at, "at", PACKED_VECTOR2_ARRAY) \
	X(dir, "dir", PACKED_VECTOR2_ARRAY) \
	X(side, "side", PACKED_INT32_ARRAY) \
	X(grind, "grind", PACKED_BYTE_ARRAY) \
	X(turned, "turned", PACKED_FLOAT32_ARRAY) \
	X(share, "share", PACKED_FLOAT32_ARRAY) \
	X(caster, "caster", PACKED_INT32_ARRAY) \
	X(tag, "tag", PACKED_INT64_ARRAY) \
	X(look, "look", PACKED_INT32_ARRAY) \
	X(core, "core", PACKED_COLOR_ARRAY) \
	X(radius, "radius", PACKED_FLOAT32_ARRAY) \
	X(grown, "grown", PACKED_FLOAT32_ARRAY)

// The births (`Births`):
#define SAW_BIRTH_FIELDS(X) \
	X(rows, "rows", PACKED_FLOAT32_ARRAY) \
	X(count, "count", INT) \
	X(dropped, "dropped", INT) \
	X(rng, "_rng", OBJECT)

struct SawNames {
#define SN_DECLARE(id, gd, type) StringName look_##id;
	SAW_LOOK_FIELDS(SN_DECLARE)
#undef SN_DECLARE
#define SN_DECLARE(id, gd, type) StringName view_##id;
	SAW_VIEW_FIELDS(SN_DECLARE)
#undef SN_DECLARE
#define SN_DECLARE(id, gd, type) StringName birth_##id;
	SAW_BIRTH_FIELDS(SN_DECLARE)
#undef SN_DECLARE
	SawNames() {
#define SN_INIT(id, gd, type) look_##id = StringName(gd);
		SAW_LOOK_FIELDS(SN_INIT)
#undef SN_INIT
#define SN_INIT(id, gd, type) view_##id = StringName(gd);
		SAW_VIEW_FIELDS(SN_INIT)
#undef SN_INIT
#define SN_INIT(id, gd, type) birth_##id = StringName(gd);
		SAW_BIRTH_FIELDS(SN_INIT)
#undef SN_INIT
	}
};

SawNames *saw_names = nullptr;

const SawNames &sn() {
	if (saw_names == nullptr) {
		saw_names = new SawNames();
	}
	return *saw_names;
}

constexpr double TAU_D = 6.28318530717958647692;

} // namespace

void MoteKernel::_make_saw_names() {
	sn();
}

void MoteKernel::_free_saw_names() {
	delete saw_names;
	saw_names = nullptr;
}

bool MoteKernel::configure_saws(const Dictionary &c) {
	_saws_ready = take_whole(c, "STRIDE", _s_stride) && take_number(c, "PAD", _s_pad) &&
			take_number(c, "GROW", _s_grow) && take_number(c, "GROW_FROM", _s_grow_from) &&
			take_number(c, "FADE_FROM", _s_fade_from) && take_number(c, "FADE_TO", _s_fade_to) &&
			take_number(c, "SPARK_RATE", _s_spark_rate) && take_number(c, "TRAIL_STEP", _s_trail_step) &&
			_s_births.take(c) && _s_stride == 16 && _s_trail_step > 0.0 && _s_grow > 0.001 && _s_fade_from < 0.999;
	// (smoothstepf leaves out the engine's case of ends that are all but equal: kept well apart.)
	return _saws_ready;
}

PackedStringArray MoteKernel::check_saw_fields(Object *looks, Object *view, Object *births) const {
	PackedStringArray wrong;
	const SawNames &k = sn();
#define SN_CHECK(object, prefix, id, gd, type)                                         \
	if (object != nullptr && object->get(k.prefix##id).get_type() != Variant::type) { \
		wrong.push_back(String("member ") + gd + " missing or not " #type);            \
	}
#define SN_LOOK(id, gd, type) SN_CHECK(looks, look_, id, gd, type)
#define SN_VIEW(id, gd, type) SN_CHECK(view, view_, id, gd, type)
#define SN_BIRTH(id, gd, type) SN_CHECK(births, birth_, id, gd, type)
	SAW_LOOK_FIELDS(SN_LOOK)
	SAW_VIEW_FIELDS(SN_VIEW)
	SAW_BIRTH_FIELDS(SN_BIRTH)
#undef SN_BIRTH
#undef SN_VIEW
#undef SN_LOOK
#undef SN_CHECK
	if (births != nullptr && Object::cast_to<RandomNumberGenerator>((Object *)births->get(k.birth_rng)) == nullptr) {
		wrong.push_back("member _rng not a RandomNumberGenerator");
	}
	return wrong;
}

int64_t MoteKernel::saw_rows(Object *looks, Object *view, Object *births, int64_t from, double real_delta) {
	ERR_FAIL_NULL_V(looks, from);
	ERR_FAIL_NULL_V(view, from);
	ERR_FAIL_COND_V(!_saws_ready, from);
	const SawNames &k = sn();
	const int64_t discs = view->get(k.view_discs);
	Arr<PackedInt64Array> id, tag;
	Arr<PackedVector2Array> at, dir;
	Arr<PackedInt32Array> side, caster, look;
	Arr<PackedByteArray> grind;
	Arr<PackedFloat32Array> turned, share, radius, grown;
	Arr<PackedColorArray> core;
	id.load(view, k.view_id);
	tag.load(view, k.view_tag);
	at.load(view, k.view_at);
	dir.load(view, k.view_dir);
	side.load(view, k.view_side);
	caster.load(view, k.view_caster);
	look.load(view, k.view_look);
	grind.load(view, k.view_grind);
	turned.load(view, k.view_turned);
	share.load(view, k.view_share);
	radius.load(view, k.view_radius);
	grown.load(view, k.view_grown);
	core.load(view, k.view_core);
	// The view's arrays hold `discs` (SawView.hold); one that does not is GDScript's to find.
	ERR_FAIL_COND_V(id.n < discs || tag.n < discs || at.n < discs || dir.n < discs || side.n < discs ||
					caster.n < discs || look.n < discs || grind.n < discs || turned.n < discs ||
					share.n < discs || radius.n < discs || grown.n < discs || core.n < discs,
			from);
	Arr<PackedFloat32Array> rows, last_shown, next_shown;
	Arr<PackedInt64Array> last_id, next_id;
	Arr<PackedVector2Array> last_at, next_at;
	Arr<PackedInt32Array> ramp, ramp_frame;
	Arr<PackedColorArray> ramp_colour;
	rows.load(looks, k.look_rows);
	last_id.load(looks, k.look_last_id);
	last_at.load(looks, k.look_last_at);
	last_shown.load(looks, k.look_last_shown);
	next_id.load(looks, k.look_next_id);
	next_at.load(looks, k.look_next_at);
	next_shown.load(looks, k.look_next_shown);
	ramp.load(looks, k.look_ramp);
	ramp_frame.load(looks, k.look_ramp_frame);
	ramp_colour.load(looks, k.look_ramp_colour);
	const int64_t frame = looks->get(k.look_frame);
	const int64_t spare_caster = looks->get(k.look_spare_caster);
	const int64_t last_count = looks->get(k.look_last_count);
	int64_t hint = looks->get(k.look_hint);
	// The look made room for every disc (`SawLooks._hold`); last frame's lists hold its discs; the
	// ramps' lists are as long as each other.
	ERR_FAIL_COND_V(rows.n < discs * _s_stride || next_id.n < discs || next_at.n < discs || next_shown.n < discs, from);
	ERR_FAIL_COND_V(last_count < 0 || last_id.n < last_count || last_at.n < last_count || last_shown.n < last_count, from);
	ERR_FAIL_COND_V(hint < 0 || hint > last_count, from);
	ERR_FAIL_COND_V(ramp_frame.n != ramp.n || ramp_colour.n != ramp.n || ramp.n < 1, from);
	// The last slot is the spare's, for a caster past the table.
	const int64_t spare = ramp.n - 1;

	Arr<PackedFloat32Array> birth_rows;
	int64_t birth_count = 0, dropped = 0;
	RandomNumberGenerator *rng = nullptr;
	if (births != nullptr) {
		birth_rows.load(births, k.birth_rows);
		birth_count = births->get(k.birth_count);
		dropped = births->get(k.birth_dropped);
		rng = Object::cast_to<RandomNumberGenerator>((Object *)births->get(k.birth_rng));
		ERR_FAIL_NULL_V(rng, from);
		ERR_FAIL_COND_V(birth_rows.n < _s_births.most * _s_births.stride, from);
	}
	const Color white(1.0f, 1.0f, 1.0f, 1.0f);

	int64_t r = from;
	for (; r < discs; r++) {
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
		const int64_t ramp_r = ramp[who];
		// `colour_of`: its element's, else its caster's ramp's.
		const Color tint = core[r];
		const Color colour = tint.is_equal_approx(white) ? ramp_colour[who] : Color(tint.r, tint.g, tint.b, 1.0f);
		const Vector2 now = at[r];
		const int64_t disc_id = id[r];
		// `_last_of`: from the hint round to it.
		int64_t last = -1;
		for (int64_t n = 0; n < last_count; n++) {
			int64_t i = hint + n;
			if (i >= last_count) {
				i -= last_count;
			}
			if (last_id[i] == disc_id) {
				hint = i + 1;
				last = i;
				break;
			}
		}
		const Vector2 was = last >= 0 ? last_at[last] : now;
		next_id[r] = disc_id;
		next_at[r] = now;
		next_shown[r] = (float)((last >= 0 ? (double)last_shown[last] : 0.0) + real_delta);
		// `_write_row`: at its place snapped to half pixels, grown in (`grown`) and faded (`strength`).
		const double shown = (double)next_shown[r];
		const Vector2 snapped = (now * (real_t)2.0).round() * (real_t)0.5;
		const double size = (double)radius[r] * lerpf(_s_grow_from, 1.0, smoothstepf(0.0, _s_grow, shown));
		const double big = (double)grown[r];
		const double square = 2.0 * (size + _s_pad * big);
		const double power = lerpf(1.0, _s_fade_to, smoothstepf(_s_fade_from, 1.0, (double)share[r]));
		float *w = rows.p + r * _s_stride;
		w[0] = (float)square;
		w[1] = 0.0f;
		w[2] = 0.0f;
		w[3] = snapped.x;
		w[4] = 0.0f;
		w[5] = (float)square;
		w[6] = 0.0f;
		w[7] = snapped.y;
		w[8] = colour.r;
		w[9] = colour.g;
		w[10] = colour.b;
		w[11] = (float)clampf(power, 0.0, 1.0);
		w[12] = (float)size;
		w[13] = (float)(fposmodf((double)turned[r], TAU_D) / TAU_D);
		w[14] = (float)big;
		w[15] = 0.0f;
		if (rng == nullptr) {
			continue;
		}
		const int64_t look_r = look[r];
		const int64_t tag_r = tag[r];
		// `_trail`: not from or to infinity.
		const real_t length = was.distance_to(now);
		if (length > 0.0 && std::isfinite(length)) {
			const Vector2 back = (was - now) / length;
			const int64_t code = tail_code(_s_births, disc_id);
			const int64_t rolls = births_roll(rng, (double)length / _s_trail_step);
			for (int64_t n = 0; n < rolls; n++) {
				const Vector2 place = now.lerp(was, (real_t)rng->randf());
				if (!_s_births.add(birth_rows.p, birth_count, dropped, place, back, code, ramp_r, look_r, colour, tag_r)) {
					break;
				}
			}
		}
		// `_sparks`: where it touches its wall (`SawView.wall_way`, `contact`), back along its way and
		// off the wall.
		if (grind[r] == 0) {
			continue;
		}
		const Vector2 way_r = dir[r];
		const int64_t side_r = side[r];
		const Vector2 wall_way = side_r == 0 ? Vector2() : vmul(Vector2(-way_r.y, way_r.x), (double)side_r);
		const Vector2 off = -wall_way;
		const Vector2 back = -way_r;
		const Vector2 contact = now + vmul(wall_way, (double)radius[r]);
		const int64_t sparks = births_roll(rng, _s_spark_rate * real_delta);
		for (int64_t n = 0; n < sparks; n++) {
			const Vector2 thrown = (back + vmul(off, 0.3 + 0.9 * (double)rng->randf())).normalized();
			if (!_s_births.add(birth_rows.p, birth_count, dropped, contact, thrown, 0, ramp_r, look_r, colour, tag_r)) {
				break;
			}
		}
	}
	looks->set(k.look_hint, hint);
	if (births != nullptr) {
		births->set(k.birth_count, birth_count);
		births->set(k.birth_dropped, dropped);
	}
	return r;
}

void MoteKernel::_bind_saw_methods() {
	ClassDB::bind_method(D_METHOD("configure_saws", "config"), &MoteKernel::configure_saws);
	ClassDB::bind_method(D_METHOD("check_saw_fields", "looks", "view", "births"), &MoteKernel::check_saw_fields);
	ClassDB::bind_method(D_METHOD("saw_rows", "looks", "view", "births", "from", "real_delta"), &MoteKernel::saw_rows);
}
