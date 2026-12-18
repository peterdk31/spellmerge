// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// The wisps' look in native code (native/README.md; the owner, 2026-12-17: with thousands of wisps,
// drawing them cost more than moving them), as a method of MoteKernel (mote_kernel.h):
// `wisp_rows` is the loop of `WispLooks.step` (gameplay/feel/wisp_looks.gd), each wisp of a frame's
// `WispView` written as its row of the batch and its trail laid into the frame's births
// (gameplay/feel/births.gd), on the arrays of the look, the view and the births in place, for one
// call, calling no script meanwhile (the births' dice are the engine's RandomNumberGenerator, rolled
// as `Births.roll` and `dice` roll them). It does what the GDScript does, to the bit; the GDScript
// stays the reference and the fallback (tests/gameplay/feel/test_native_wisp_looks.gd runs both side
// by side). Drawing only: the simulation never reads what it writes.
//
// A wisp whose caster's ramp is not yet asked this frame (a script's answer; a caster past the
// actors' table in the look's last slot, the one in `_spare_caster`), or whose carrier row is past the
// look's lists (they grow in GDScript) is handed back: the call returns its index, GDScript draws
// that one wisp and calls again from the next. A frame hands back about one wisp a caster.

#include "mote_kernel.h"
#include "packed.h"
#include "tail_hash.h"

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

namespace {

// The members read and written: C++ name, GDScript member, type (one list each, so
// `check_wisp_fields` sees every name used). The look (`WispLooks`):
#define WISP_LOOK_FIELDS(X) \
	X(rows, "_rows", PACKED_FLOAT32_ARRAY) \
	X(row_id, "_row_id", PACKED_INT64_ARRAY) \
	X(row_frame, "_row_frame", PACKED_INT32_ARRAY) \
	X(row_at, "_row_at", PACKED_VECTOR2_ARRAY) \
	X(ramp, "_ramp", PACKED_INT32_ARRAY) \
	X(ramp_frame, "_ramp_frame", PACKED_INT32_ARRAY) \
	X(ramp_colour, "_ramp_colour", PACKED_COLOR_ARRAY) \
	X(frame, "_frame", INT) \
	X(count, "_count", INT) \
	X(spare_caster, "_spare_caster", INT)

// The view (`WispView`):
#define WISP_VIEW_FIELDS(X) \
	X(wisps, "wisps", INT) \
	X(id, "id", PACKED_INT64_ARRAY) \
	X(row, "row", PACKED_INT32_ARRAY) \
	X(at, "at", PACKED_VECTOR2_ARRAY) \
	X(age, "age", PACKED_FLOAT32_ARRAY) \
	X(fade, "fade", PACKED_FLOAT32_ARRAY) \
	X(caster, "caster", PACKED_INT32_ARRAY) \
	X(tag, "tag", PACKED_INT64_ARRAY) \
	X(look, "look", PACKED_INT32_ARRAY) \
	X(core, "core", PACKED_COLOR_ARRAY)

// The births (`Births`):
#define WISP_BIRTH_FIELDS(X) \
	X(rows, "rows", PACKED_FLOAT32_ARRAY) \
	X(count, "count", INT) \
	X(dropped, "dropped", INT) \
	X(rng, "_rng", OBJECT)

struct WispNames {
#define WN_DECLARE(id, gd, type) StringName look_##id;
	WISP_LOOK_FIELDS(WN_DECLARE)
#undef WN_DECLARE
#define WN_DECLARE(id, gd, type) StringName view_##id;
	WISP_VIEW_FIELDS(WN_DECLARE)
#undef WN_DECLARE
#define WN_DECLARE(id, gd, type) StringName birth_##id;
	WISP_BIRTH_FIELDS(WN_DECLARE)
#undef WN_DECLARE
	WispNames() {
#define WN_INIT(id, gd, type) look_##id = StringName(gd);
		WISP_LOOK_FIELDS(WN_INIT)
#undef WN_INIT
#define WN_INIT(id, gd, type) view_##id = StringName(gd);
		WISP_VIEW_FIELDS(WN_INIT)
#undef WN_INIT
#define WN_INIT(id, gd, type) birth_##id = StringName(gd);
		WISP_BIRTH_FIELDS(WN_INIT)
#undef WN_INIT
	}
};

WispNames *wisp_names = nullptr;

const WispNames &wn() {
	if (wisp_names == nullptr) {
		wisp_names = new WispNames();
	}
	return *wisp_names;
}

bool take_number(const Dictionary &config, const char *key, double &out) {
	if (!config.has(key)) {
		return false;
	}
	out = config[key];
	return true;
}

bool take_whole(const Dictionary &config, const char *key, int64_t &out) {
	if (!config.has(key)) {
		return false;
	}
	out = config[key];
	return true;
}

// GDScript's `smoothstep(from, to, s)` on doubles, for `from` below `to` (the engine's Math::smoothstep).
inline double smooth(double from, double to, double s) {
	const double t = clampf((s - from) / (to - from), 0.0, 1.0);
	return t * t * (3.0 - 2.0 * t);
}

// GDScript's `fposmod(x, y)` on doubles (the engine's Math::fposmod).
inline double fposmod_d(double x, double y) {
	double value = std::fmod(x, y);
	if ((value < 0.0 && y > 0.0) || (value > 0.0 && y < 0.0)) {
		value += y;
	}
	value += 0.0;
	return value;
}

constexpr double TAU_D = 6.28318530717958647692;

} // namespace

void MoteKernel::_make_wisp_names() {
	wn();
}

void MoteKernel::_free_wisp_names() {
	delete wisp_names;
	wisp_names = nullptr;
}

bool MoteKernel::configure_wisps(const Dictionary &c) {
	_wisps_ready = take_number(c, "FADE_IN", _w_fade_in) && take_number(c, "QUAD", _w_quad) &&
			take_whole(c, "STRIDE", _w_stride) && take_number(c, "FLICKER", _w_flicker) &&
			take_number(c, "FLICKER_RATE", _w_flicker_rate) && take_number(c, "FLICKER_RATE_2", _w_flicker_rate_2) &&
			take_number(c, "SPARK_RATE", _w_spark_rate) && take_number(c, "TRAIL_STEP", _w_trail_step) &&
			take_whole(c, "BIRTH_STRIDE", _w_birth_stride) && take_whole(c, "BIRTHS_MAX", _w_births_max) &&
			take_whole(c, "SPARK_X", _w_x) && take_whole(c, "SPARK_Y", _w_y) &&
			take_whole(c, "SPARK_BACK_X", _w_back_x) && take_whole(c, "SPARK_BACK_Y", _w_back_y) &&
			take_whole(c, "SPARK_KIND", _w_kind) && take_whole(c, "SPARK_RAMP", _w_ramp) &&
			take_whole(c, "SPARK_LOOK", _w_look) && take_whole(c, "SPARK_CORE", _w_core) &&
			take_whole(c, "SPARK_TAG", _w_tag) && take_whole(c, "SPARK_TAG_BITS", _w_tag_bits) &&
			take_whole(c, "SPARK_FLAG_STEP", _w_flag_step) && take_whole(c, "SPARK_FLAG_SHIFT", _w_flag_shift) &&
			take_whole(c, "SPARK_LAYER_MASK", _w_layer_mask) && take_whole(c, "SPARK_TAIL", _w_tail) &&
			take_whole(c, "TAIL_KINDS", _w_tail_kinds) && _w_stride == 16 && _w_tail_kinds > 0 &&
			_w_trail_step > 0.0 && _w_fade_in > 0.0 && _w_births_max > 0 && _w_tag_bits > 0 && _w_tag_bits < 62 &&
			_w_flag_shift >= 0 && _w_flag_shift < 62 && _w_flag_step >= 0;
	// Every birth's number within its row.
	const int64_t offsets[] = { _w_x, _w_y, _w_back_x, _w_back_y, _w_kind, _w_ramp, _w_look, _w_core + 2, _w_tag + 1 };
	for (const int64_t at : offsets) {
		_wisps_ready = _wisps_ready && at >= 0 && at < _w_birth_stride && _w_core >= 0 && _w_tag >= 0;
	}
	return _wisps_ready;
}

PackedStringArray MoteKernel::check_wisp_fields(Object *looks, Object *view, Object *births) const {
	PackedStringArray wrong;
	const WispNames &k = wn();
#define WN_CHECK(object, prefix, id, gd, type)                                         \
	if (object != nullptr && object->get(k.prefix##id).get_type() != Variant::type) { \
		wrong.push_back(String("member ") + gd + " missing or not " #type);            \
	}
#define WN_LOOK(id, gd, type) WN_CHECK(looks, look_, id, gd, type)
#define WN_VIEW(id, gd, type) WN_CHECK(view, view_, id, gd, type)
#define WN_BIRTH(id, gd, type) WN_CHECK(births, birth_, id, gd, type)
	WISP_LOOK_FIELDS(WN_LOOK)
	WISP_VIEW_FIELDS(WN_VIEW)
	WISP_BIRTH_FIELDS(WN_BIRTH)
#undef WN_BIRTH
#undef WN_VIEW
#undef WN_LOOK
#undef WN_CHECK
	if (births != nullptr && Object::cast_to<RandomNumberGenerator>((Object *)births->get(k.birth_rng)) == nullptr) {
		wrong.push_back("member _rng not a RandomNumberGenerator");
	}
	return wrong;
}

int64_t MoteKernel::wisp_rows(Object *looks, Object *view, Object *births, int64_t from) {
	ERR_FAIL_NULL_V(looks, from);
	ERR_FAIL_NULL_V(view, from);
	ERR_FAIL_COND_V(!_wisps_ready, from);
	const WispNames &k = wn();
	const int64_t wisps = view->get(k.view_wisps);
	Arr<PackedInt64Array> id, tag;
	Arr<PackedInt32Array> row, caster, look;
	Arr<PackedVector2Array> at;
	Arr<PackedFloat32Array> age, fade;
	Arr<PackedColorArray> core;
	id.load(view, k.view_id);
	tag.load(view, k.view_tag);
	row.load(view, k.view_row);
	caster.load(view, k.view_caster);
	look.load(view, k.view_look);
	at.load(view, k.view_at);
	age.load(view, k.view_age);
	fade.load(view, k.view_fade);
	core.load(view, k.view_core);
	// The view's arrays hold `wisps` (WispView.hold); one that does not is GDScript's to find.
	ERR_FAIL_COND_V(id.n < wisps || tag.n < wisps || row.n < wisps || caster.n < wisps || look.n < wisps ||
					at.n < wisps || age.n < wisps || fade.n < wisps || core.n < wisps,
			from);
	Arr<PackedFloat32Array> rows;
	Arr<PackedInt64Array> row_id;
	Arr<PackedInt32Array> row_frame, ramp, ramp_frame;
	Arr<PackedVector2Array> row_at;
	Arr<PackedColorArray> ramp_colour;
	rows.load(looks, k.look_rows);
	row_id.load(looks, k.look_row_id);
	row_frame.load(looks, k.look_row_frame);
	row_at.load(looks, k.look_row_at);
	ramp.load(looks, k.look_ramp);
	ramp_frame.load(looks, k.look_ramp_frame);
	ramp_colour.load(looks, k.look_ramp_colour);
	const int64_t frame = looks->get(k.look_frame);
	const int64_t spare_caster = looks->get(k.look_spare_caster);
	int64_t out = looks->get(k.look_count);
	// The look made room for every wisp (`WispLooks._hold`); and its lists are as long as each other.
	ERR_FAIL_COND_V(rows.n < wisps * _w_stride, from);
	ERR_FAIL_COND_V(row_frame.n != row_id.n || row_at.n != row_id.n, from);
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
		ERR_FAIL_COND_V(birth_rows.n < _w_births_max * _w_birth_stride, from);
	}
	const Color white(1.0f, 1.0f, 1.0f, 1.0f);
	const int64_t tag_mask = ((int64_t)1 << _w_tag_bits) - 1;

	int64_t r = from;
	for (; r < wisps; r++) {
		int64_t who = caster[r];
		if (who < 0 || who >= spare) {
			if (who != spare_caster) {
				break;
			}
			who = spare;
		}
		const int64_t slot = row[r];
		// Handed back: its caster's ramp is a script's answer, or its row is past the lists.
		if (ramp_frame[who] != frame || slot < 0 || slot >= row_id.n) {
			break;
		}
		const int64_t ramp_r = ramp[who];
		// `colour_of`: its element's, else its caster's ramp's.
		const Color tint = core[r];
		const Color colour = tint.is_equal_approx(white) ? ramp_colour[who] : Color(tint.r, tint.g, tint.b, 1.0f);
		const Vector2 now = at[r];
		const int64_t wisp_id = id[r];
		// `_drawn_at`.
		const Vector2 was = (row_id[slot] == wisp_id && row_frame[slot] == frame - 1) ? row_at[slot] : now;
		row_id[slot] = wisp_id;
		row_frame[slot] = (int32_t)frame;
		row_at[slot] = now;
		const double fade_r = (double)fade[r];
		// `_trail`.
		if (rng != nullptr && fade_r <= 0.0) {
			const real_t length = was.distance_to(now);
			if (length > 0.0 && std::isfinite(length)) {
				const Vector2 back = (was - now) / length;
				const int64_t hashed = floori(tail_hash(wisp_id, -1) * (double)_w_tail_kinds);
				const int64_t code = _w_tail + mini(hashed, _w_tail_kinds - 1);
				const int64_t look_r = look[r];
				// `Births.roll`.
				const double expected = (double)length / _w_trail_step;
				const int64_t rolls = expected > 0.0 ? floori(expected + rng->randf()) : 0;
				for (int64_t n = 0; n < rolls; n++) {
					const Vector2 place = now.lerp(was, (real_t)rng->randf());
					// `Births.add`.
					if (birth_count >= _w_births_max) {
						dropped += 1;
						break;
					}
					if (!place.is_finite()) {
						continue;
					}
					float *b = birth_rows.p + birth_count * _w_birth_stride;
					b[_w_x] = place.x;
					b[_w_y] = place.y;
					b[_w_back_x] = back.x;
					b[_w_back_y] = back.y;
					b[_w_kind] = (float)(double)code;
					b[_w_ramp] = (float)(double)(ramp_r + _w_flag_step * (look_r >> _w_flag_shift));
					b[_w_look] = (float)(double)(look_r & _w_layer_mask);
					b[_w_core] = colour.r;
					b[_w_core + 1] = colour.g;
					b[_w_core + 2] = colour.b;
					const int64_t tag_r = tag[r];
					b[_w_tag] = (float)(double)(tag_r & tag_mask);
					b[_w_tag + 1] = (float)(double)(tag_r >> _w_tag_bits);
					birth_count += 1;
				}
			}
		}
		// `_write_row`: `strength`, unless it is not seen now.
		const double age_r = (double)age[r];
		const double power = smooth(0.0, _w_fade_in, age_r) * (1.0 - smooth(0.0, 1.0, fade_r));
		if (power <= 0.0) {
			continue;
		}
		// `flicker`.
		const double phase = (double)(wisp_id % 64) * 0.731;
		const double flicker = 1.0 - _w_flicker * (0.5 + 0.25 * std::sin(age_r * _w_flicker_rate + phase) + 0.25 * std::sin(age_r * _w_flicker_rate_2 + phase * 2.1));
		const double light = power * flicker;
		const double turn = age_r * _w_spark_rate + (double)(wisp_id % 16) * 0.39;
		float *w = rows.p + out * _w_stride;
		w[0] = (float)_w_quad;
		w[1] = 0.0f;
		w[2] = 0.0f;
		w[3] = now.x;
		w[4] = 0.0f;
		w[5] = (float)_w_quad;
		w[6] = 0.0f;
		w[7] = now.y;
		w[8] = colour.r;
		w[9] = colour.g;
		w[10] = colour.b;
		w[11] = (float)clampf(light, 0.0, 1.0);
		w[12] = (float)clampf(fade_r, 0.0, 1.0);
		w[13] = (float)(fposmod_d(turn, TAU_D) / TAU_D);
		w[14] = 0.0f;
		w[15] = 0.0f;
		out += 1;
	}
	looks->set(k.look_count, out);
	if (births != nullptr) {
		births->set(k.birth_count, birth_count);
		births->set(k.birth_dropped, dropped);
	}
	return r;
}

void MoteKernel::_bind_wisp_methods() {
	ClassDB::bind_method(D_METHOD("configure_wisps", "config"), &MoteKernel::configure_wisps);
	ClassDB::bind_method(D_METHOD("check_wisp_fields", "looks", "view", "births"), &MoteKernel::check_wisp_fields);
	ClassDB::bind_method(D_METHOD("wisp_rows", "looks", "view", "births", "from"), &MoteKernel::wisp_rows);
}
