// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// What every kernel shares: reading an object's packed arrays for one call (`Arr`), and GDScript's
// helpers written as the engine writes them, so the numbers come out to the bit.

#pragma once

#include <cmath>
#include <type_traits>
#include <utility>

#include <godot_cpp/classes/object.hpp>
#include <godot_cpp/core/math.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_color_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/packed_vector4_array.hpp>
#include <godot_cpp/variant/string_name.hpp>
#include <godot_cpp/variant/variant.hpp>
#include <godot_cpp/variant/vector2.hpp>

// Whether a kept member is checked against a fresh read at every use (`Kept`, a test's: ShotKernel's
// `set_bind_checked`), and how many were found stale (read again then). Shared by every kernel.
namespace kept_check {
inline bool on = false;
inline int64_t misses = 0;
} // namespace kept_check

namespace {

using namespace godot;

// Reading an object's arrays: a packed array from it shares its buffer; writing through `ptr()` writes the object's
// member (`ptrw()` would copy it, as the object holds a reference too).
template <typename A>
struct Arr {
	A a;
	using T = std::remove_const_t<std::remove_pointer_t<decltype(std::declval<A>().ptr())>>;
	T *p = nullptr;
	int64_t n = 0;
	void load(Object *m, const StringName &name) {
		a = m->get(name);
		p = const_cast<T *>(a.ptr());
		n = a.size();
	}
	T &operator[](int64_t i) { return p[i]; }
	// The same from a member kept between calls (`Kept`): the array it refers to now, for this call.
	void load(const Variant &member) {
		a = member;
		p = const_cast<T *>(a.ptr());
		n = a.size();
	}
};

// GDScript's helpers, as the engine writes them.
inline int64_t floori(double x) { return (int64_t)std::floor(x); }
inline int64_t ceili(double x) { return (int64_t)std::ceil(x); }
inline double minf(double a, double b) { return a < b ? a : b; }
inline double maxf(double a, double b) { return a > b ? a : b; }
inline int64_t mini(int64_t a, int64_t b) { return a < b ? a : b; }
inline int64_t maxi(int64_t a, int64_t b) { return a > b ? a : b; }
inline int64_t clampi(int64_t v, int64_t lo, int64_t hi) { return v < lo ? lo : (v > hi ? hi : v); }
inline double clampf(double v, double lo, double hi) { return v < lo ? lo : (v > hi ? hi : v); }
inline Vector2 vmin(const Vector2 &a, const Vector2 &b) { return Vector2(MIN(a.x, b.x), MIN(a.y, b.y)); }
inline Vector2 vmax(const Vector2 &a, const Vector2 &b) { return Vector2(MAX(a.x, b.x), MAX(a.y, b.y)); }
// Vector2 * float in GDScript: the float is rounded to single precision first.
inline Vector2 vmul(const Vector2 &v, double f) { return v * (real_t)f; }
// GDScript's `lerpf(from, to, weight)` (the engine's Math::lerp).
inline double lerpf(double from, double to, double weight) { return from + (to - from) * weight; }
// GDScript's `smoothstep(from, to, s)` for `from` below `to` (the engine's Math::smoothstep).
inline double smoothstepf(double from, double to, double s) {
	const double t = clampf((s - from) / (to - from), 0.0, 1.0);
	return t * t * (3.0 - 2.0 * t);
}
// GDScript's `fposmod(x, y)` on floats (the engine's Math::fposmod).
inline double fposmodf(double x, double y) {
	double value = std::fmod(x, y);
	if ((value < 0.0 && y > 0.0) || (value > 0.0 && y < 0.0)) {
		value += y;
	}
	value += 0.0;
	return value;
}

// Whether a member kept reads as a fresh read of it does: a packed array the same buffer (so the
// same numbers; cheap, as a test checks every use), anything else equal.
template <typename A>
bool same_packed(const Variant &held, const Variant &fresh) {
	const A a = held;
	const A b = fresh;
	return a.ptr() == b.ptr() && a.size() == b.size();
}

inline bool same_member(const Variant &held, const Variant &fresh) {
	if (held.get_type() != fresh.get_type()) {
		return false;
	}
	switch (held.get_type()) {
		case Variant::PACKED_BYTE_ARRAY:
			return same_packed<PackedByteArray>(held, fresh);
		case Variant::PACKED_INT32_ARRAY:
			return same_packed<PackedInt32Array>(held, fresh);
		case Variant::PACKED_INT64_ARRAY:
			return same_packed<PackedInt64Array>(held, fresh);
		case Variant::PACKED_FLOAT32_ARRAY:
			return same_packed<PackedFloat32Array>(held, fresh);
		case Variant::PACKED_FLOAT64_ARRAY:
			return same_packed<PackedFloat64Array>(held, fresh);
		case Variant::PACKED_VECTOR2_ARRAY:
			return same_packed<PackedVector2Array>(held, fresh);
		case Variant::PACKED_VECTOR3_ARRAY:
			return same_packed<PackedVector3Array>(held, fresh);
		case Variant::PACKED_VECTOR4_ARRAY:
			return same_packed<PackedVector4Array>(held, fresh);
		case Variant::PACKED_COLOR_ARRAY:
			return same_packed<PackedColorArray>(held, fresh);
		default:
			return held.hash_compare(fresh);
	}
}

// An object's members kept between calls (the owner, 2026-12-18: "Everything is allowed, if it makes
// it faster"; native/README.md, "Kept members"): a reference type only (a packed array, a Dictionary,
// an Array, an Object), never a number. A packed array a GDScript member holds is shared by reference
// (the manager's jobs share its arrays so, `link`): a write, an append or a resize of it is the same
// array, so the member kept reads what GDScript wrote, read through `Arr::load` within a call. Only a
// member assigned anew is another array: the object then turns its stamp (the manager's `_bind_stamp`,
// turned in `_link_jobs`, which an assigned array needs already), and every member kept is read again.
// `N` slots, each a member by its own index (a kernel's field table).
template <int N>
struct Kept {
	uint64_t id = 0;
	int64_t stamp = 0;
	bool any = false;
	Variant held[N];
	bool has[N] = {};

	// A call on `o` whose stamp is `now`: what is kept of another object or stamp is dropped (true then:
	// the caller reads again what it keeps beside).
	bool begin(Object *o, int64_t now) {
		const uint64_t of = (uint64_t)o->get_instance_id();
		if (any && of == id && now == stamp) {
			return false;
		}
		drop();
		id = of;
		stamp = now;
		any = true;
		return true;
	}

	void drop() {
		for (int i = 0; i < N; i++) {
			if (has[i]) {
				held[i] = Variant();
				has[i] = false;
			}
		}
		any = false;
	}

	// Member `name` of `o` (slot `slot`), kept: read once a stamp. Checked against a fresh read while
	// `kept_check::on`: one that reads otherwise is counted a miss and read again.
	const Variant &get(Object *o, int slot, const StringName &name) {
		if (!has[slot]) {
			held[slot] = o->get(name);
			has[slot] = true;
		} else if (kept_check::on) {
			const Variant fresh = o->get(name);
			if (!same_member(held[slot], fresh)) {
				kept_check::misses += 1;
				held[slot] = fresh;
			}
		}
		return held[slot];
	}
};

// A number kept beside a `Kept` (read again whenever its stamp turns): checked against a fresh read
// while `kept_check::on`, as `Kept::get` checks a member.
template <typename T>
void kept_value(Object *o, const StringName &name, T &held) {
	if (!kept_check::on) {
		return;
	}
	const Variant fresh = o->get(name);
	if (!same_member(Variant(held), fresh)) {
		kept_check::misses += 1;
		held = fresh;
	}
}

} // namespace
