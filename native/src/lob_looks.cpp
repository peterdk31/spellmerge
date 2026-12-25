// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// The lobs' look in native code (native/README.md; the owner, 2026-12-17: "Anything that can be moved
// into native code and yield better performance should do so"), as a method of MoteKernel
// (mote_kernel.h): `lob_rows` is the loop of `LobLooks.step` (gameplay/feel/lob_looks.gd), each lob
// of a frame's `LobView` coloured, its ball placed up its arc (`AirRules.height_at`), found in last
// frame's lists, its trail laid into the frame's births (gameplay/feel/births.gd, birth_rows.h) and
// its fuse's smoke listed for the plumes, on the arrays of the look, the view and the births in
// place, for one call, calling no script meanwhile (the births' dice are the engine's
// RandomNumberGenerator, rolled as `Births.roll` and `dice` roll them; the plumes are GDScript's, fed
// from the list after the loop). It does what the GDScript does, to the bit; the GDScript stays the
// reference and the fallback (tests/gameplay/feel/test_native_lob_looks.gd runs both side by side).
// Drawing only: the simulation never reads what it writes.
//
// A lob whose caster's ramp is not yet asked this frame (a script's answer; a caster past the actors'
// table in the look's last slot, the one in `_spare_caster`) is handed back: the call returns its
// index, GDScript draws that one lob and calls again from the next. A frame hands back about one lob
// a caster.

#include "birth_rows.h"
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

namespace {

// The members read and written: C++ name, GDScript member, type (one list each, so
// `check_lob_fields` sees every name used). The look (`LobLooks`):
#define LOB_LOOK_FIELDS(X) \
	X(last_count, "_last_count", INT) \
	X(last_id, "_last_id", PACKED_INT64_ARRAY) \
	X(last_at, "_last_at", PACKED_VECTOR2_ARRAY) \
	X(next_id, "_next_id", PACKED_INT64_ARRAY) \
	X(next_at, "_next_at", PACKED_VECTOR2_ARRAY) \
	X(colour, "_colour", PACKED_COLOR_ARRAY) \
	X(hint, "_hint", INT) \
	X(ramp, "_ramp", PACKED_INT32_ARRAY) \
	X(ramp_frame, "_ramp_frame", PACKED_INT32_ARRAY) \
	X(ramp_colour, "_ramp_colour", PACKED_COLOR_ARRAY) \
	X(frame, "_frame", INT) \
	X(spare_caster, "_spare_caster", INT) \
	X(plume_at, "_plume_at", PACKED_VECTOR2_ARRAY) \
	X(plume_back, "_plume_back", PACKED_VECTOR2_ARRAY) \
	X(plumes, "_plumes", INT)

// The view (`LobView`):
#define LOB_VIEW_FIELDS(X) \
	X(lobs, "lobs", INT) \
	X(id, "id", PACKED_INT64_ARRAY) \
	X(from, "from", PACKED_VECTOR2_ARRAY) \
	X(to, "to", PACKED_VECTOR2_ARRAY) \
	X(share, "share", PACKED_FLOAT32_ARRAY) \
	X(seconds, "seconds", PACKED_FLOAT32_ARRAY) \
	X(caster, "caster", PACKED_INT32_ARRAY) \
	X(tag, "tag", PACKED_INT64_ARRAY) \
	X(look, "look", PACKED_INT32_ARRAY) \
	X(core, "core", PACKED_COLOR_ARRAY)

// The births (`Births`):
#define LOB_BIRTH_FIELDS(X) \
	X(rows, "rows", PACKED_FLOAT32_ARRAY) \
	X(count, "count", INT) \
	X(dropped, "dropped", INT) \
	X(rng, "_rng", OBJECT)

struct LobNames {
#define LN_DECLARE(id, gd, type) StringName look_##id;
	LOB_LOOK_FIELDS(LN_DECLARE)
#undef LN_DECLARE
#define LN_DECLARE(id, gd, type) StringName view_##id;
	LOB_VIEW_FIELDS(LN_DECLARE)
#undef LN_DECLARE
#define LN_DECLARE(id, gd, type) StringName birth_##id;
	LOB_BIRTH_FIELDS(LN_DECLARE)
#undef LN_DECLARE
	LobNames() {
#define LN_INIT(id, gd, type) look_##id = StringName(gd);
		LOB_LOOK_FIELDS(LN_INIT)
#undef LN_INIT
#define LN_INIT(id, gd, type) view_##id = StringName(gd);
		LOB_VIEW_FIELDS(LN_INIT)
#undef LN_INIT
#define LN_INIT(id, gd, type) birth_##id = StringName(gd);
		LOB_BIRTH_FIELDS(LN_INIT)
#undef LN_INIT
	}
};

LobNames *lob_names = nullptr;

const LobNames &ln() {
	if (lob_names == nullptr) {
		lob_names = new LobNames();
	}
	return *lob_names;
}

} // namespace

void MoteKernel::_make_lob_names() {
	ln();
}

void MoteKernel::_free_lob_names() {
	delete lob_names;
	lob_names = nullptr;
}

bool MoteKernel::configure_lobs(const Dictionary &c) {
	_lobs_ready = take_number(c, "TRAIL_STEP", _l_trail_step) && take_number(c, "GRAVITY", _l_gravity) &&
			_l_births.take(c) && _l_trail_step > 0.0;
	return _lobs_ready;
}

PackedStringArray MoteKernel::check_lob_fields(Object *looks, Object *view, Object *births) const {
	PackedStringArray wrong;
	const LobNames &k = ln();
#define LN_CHECK(object, prefix, id, gd, type)                                         \
	if (object != nullptr && object->get(k.prefix##id).get_type() != Variant::type) { \
		wrong.push_back(String("member ") + gd + " missing or not " #type);            \
	}
#define LN_LOOK(id, gd, type) LN_CHECK(looks, look_, id, gd, type)
#define LN_VIEW(id, gd, type) LN_CHECK(view, view_, id, gd, type)
#define LN_BIRTH(id, gd, type) LN_CHECK(births, birth_, id, gd, type)
	LOB_LOOK_FIELDS(LN_LOOK)
	LOB_VIEW_FIELDS(LN_VIEW)
	LOB_BIRTH_FIELDS(LN_BIRTH)
#undef LN_BIRTH
#undef LN_VIEW
#undef LN_LOOK
#undef LN_CHECK
	if (births != nullptr && Object::cast_to<RandomNumberGenerator>((Object *)births->get(k.birth_rng)) == nullptr) {
		wrong.push_back("member _rng not a RandomNumberGenerator");
	}
	return wrong;
}

int64_t MoteKernel::lob_rows(Object *looks, Object *view, Object *births, int64_t from) {
	ERR_FAIL_NULL_V(looks, from);
	ERR_FAIL_NULL_V(view, from);
	ERR_FAIL_COND_V(!_lobs_ready, from);
	const LobNames &k = ln();
	const int64_t lobs = view->get(k.view_lobs);
	Arr<PackedInt64Array> id, tag;
	Arr<PackedVector2Array> start, end;
	Arr<PackedFloat32Array> share, seconds;
	Arr<PackedInt32Array> caster, look;
	Arr<PackedColorArray> core;
	id.load(view, k.view_id);
	tag.load(view, k.view_tag);
	start.load(view, k.view_from);
	end.load(view, k.view_to);
	share.load(view, k.view_share);
	seconds.load(view, k.view_seconds);
	caster.load(view, k.view_caster);
	look.load(view, k.view_look);
	core.load(view, k.view_core);
	// The view's arrays hold `lobs` (LobView.hold); one that does not is GDScript's to find.
	ERR_FAIL_COND_V(id.n < lobs || tag.n < lobs || start.n < lobs || end.n < lobs || share.n < lobs ||
					seconds.n < lobs || caster.n < lobs || look.n < lobs || core.n < lobs,
			from);
	Arr<PackedInt64Array> last_id, next_id;
	Arr<PackedVector2Array> last_at, next_at, plume_at, plume_back;
	Arr<PackedColorArray> colour, ramp_colour;
	Arr<PackedInt32Array> ramp, ramp_frame;
	last_id.load(looks, k.look_last_id);
	last_at.load(looks, k.look_last_at);
	next_id.load(looks, k.look_next_id);
	next_at.load(looks, k.look_next_at);
	plume_at.load(looks, k.look_plume_at);
	plume_back.load(looks, k.look_plume_back);
	colour.load(looks, k.look_colour);
	ramp_colour.load(looks, k.look_ramp_colour);
	ramp.load(looks, k.look_ramp);
	ramp_frame.load(looks, k.look_ramp_frame);
	const int64_t frame = looks->get(k.look_frame);
	const int64_t spare_caster = looks->get(k.look_spare_caster);
	const int64_t last_count = looks->get(k.look_last_count);
	int64_t hint = looks->get(k.look_hint);
	int64_t plumes = looks->get(k.look_plumes);
	// The look made room for every lob (`LobLooks._hold`); last frame's lists hold its lobs; the
	// plumes listed so far are of the lobs before `from`; the ramps' lists are as long as each other.
	ERR_FAIL_COND_V(next_id.n < lobs || next_at.n < lobs || colour.n < lobs || plume_at.n < lobs || plume_back.n < lobs, from);
	ERR_FAIL_COND_V(last_count < 0 || last_id.n < last_count || last_at.n < last_count, from);
	ERR_FAIL_COND_V(hint < 0 || hint > last_count || plumes < 0 || plumes > from, from);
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
		ERR_FAIL_COND_V(birth_rows.n < _l_births.most * _l_births.stride, from);
	}
	const Color white(1.0f, 1.0f, 1.0f, 1.0f);

	int64_t r = from;
	for (; r < lobs; r++) {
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
		const Color tinted = tint.is_equal_approx(white) ? ramp_colour[who] : Color(tint.r, tint.g, tint.b, 1.0f);
		colour[r] = tinted;
		// `ball_at`: up its arc (`LobView.ground`, `height`; `AirRules.height_at`) over its shadow, at
		// whole art pixels.
		const double share_r = (double)share[r];
		const Vector2 ground = start[r].lerp(end[r], (real_t)share_r);
		const double flight = (double)seconds[r];
		const double t = clampf(share_r, 0.0, 1.0);
		const double height = 4.0 * (_l_gravity * flight * flight / 8.0) * t * (1.0 - t);
		const Vector2 lifted = ground + Vector2((real_t)0.0, (real_t)(-height));
		const Vector2 at = (lifted * (real_t)2.0).round() * (real_t)0.5;
		const int64_t lob_id = id[r];
		// `_last_of`: from the hint round to it.
		int64_t last = -1;
		for (int64_t n = 0; n < last_count; n++) {
			int64_t i = hint + n;
			if (i >= last_count) {
				i -= last_count;
			}
			if (last_id[i] == lob_id) {
				hint = i + 1;
				last = i;
				break;
			}
		}
		const Vector2 was = last >= 0 ? last_at[last] : at;
		next_id[r] = lob_id;
		next_at[r] = at;
		if (rng != nullptr) {
			// `_trail`: not from or to infinity.
			const real_t length = was.distance_to(at);
			if (length > 0.0 && std::isfinite(length)) {
				const Vector2 back = (was - at) / length;
				const int64_t code = tail_code(_l_births, lob_id);
				const int64_t rolls = births_roll(rng, (double)length / _l_trail_step);
				const int64_t look_r = look[r];
				const int64_t tag_r = tag[r];
				for (int64_t n = 0; n < rolls; n++) {
					const Vector2 place = at.lerp(was, (real_t)rng->randf());
					if (!_l_births.add(birth_rows.p, birth_count, dropped, place, back, code, ramp_r, look_r, tinted, tag_r)) {
						break;
					}
				}
			}
		}
		// Its fuse's smoke, for the plumes (`_plume`).
		if (was != at) {
			plume_at[plumes] = at;
			plume_back[plumes] = (was - at).normalized();
			plumes += 1;
		}
	}
	looks->set(k.look_hint, hint);
	looks->set(k.look_plumes, plumes);
	if (births != nullptr) {
		births->set(k.birth_count, birth_count);
		births->set(k.birth_dropped, dropped);
	}
	return r;
}

void MoteKernel::_bind_lob_methods() {
	ClassDB::bind_method(D_METHOD("configure_lobs", "config"), &MoteKernel::configure_lobs);
	ClassDB::bind_method(D_METHOD("check_lob_fields", "looks", "view", "births"), &MoteKernel::check_lob_fields);
	ClassDB::bind_method(D_METHOD("lob_rows", "looks", "view", "births", "from"), &MoteKernel::lob_rows);
}
