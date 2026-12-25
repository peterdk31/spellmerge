// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// See state_walk.h. Each function names its twin in core/sim/state_walk.gd: change one and you change the
// other.

#include "state_walk.h"

#include <godot_cpp/core/error_macros.hpp>

#include <algorithm>

using namespace godot;

namespace {

// `StateWalk.PLAIN`, `REF`, `SPARE`, `PACKED`.
constexpr uint8_t PLAIN = 1;
constexpr uint8_t REF = 2;
constexpr uint8_t SPARE = 3;
constexpr uint8_t PACKED = 4;

int64_t size_of(const Variant &list) {
	switch (list.get_type()) {
		case Variant::ARRAY: return Array(list).size();
		case Variant::PACKED_BYTE_ARRAY: return PackedByteArray(list).size();
		case Variant::PACKED_INT32_ARRAY: return PackedInt32Array(list).size();
		case Variant::PACKED_INT64_ARRAY: return PackedInt64Array(list).size();
		case Variant::PACKED_FLOAT32_ARRAY: return PackedFloat32Array(list).size();
		case Variant::PACKED_FLOAT64_ARRAY: return PackedFloat64Array(list).size();
		case Variant::PACKED_STRING_ARRAY: return PackedStringArray(list).size();
		case Variant::PACKED_VECTOR2_ARRAY: return PackedVector2Array(list).size();
		case Variant::PACKED_VECTOR3_ARRAY: return PackedVector3Array(list).size();
		case Variant::PACKED_COLOR_ARRAY: return PackedColorArray(list).size();
		case Variant::PACKED_VECTOR4_ARRAY: return PackedVector4Array(list).size();
		default: return 0;
	}
}

// `item == null` in GDScript, where a freed object is null too (the engine's own `==` says it is not).
bool is_null(const Variant &item) {
	const Variant::Type type = item.get_type();
	return type == Variant::NIL || (type == Variant::OBJECT && item.get_validated_object() == nullptr);
}

// `StateWalk._key_before`: a StringName sorts as its text, never by its address.
bool key_before(const Variant &a, const Variant &b) {
	const int type_a = a.get_type() == Variant::STRING_NAME ? Variant::STRING : a.get_type();
	const int type_b = b.get_type() == Variant::STRING_NAME ? Variant::STRING : b.get_type();
	if (type_a != type_b) {
		return type_a < type_b;
	}
	if (type_a == Variant::STRING) {
		return String(a) < String(b);
	}
	return a < b;
}

} // namespace

struct StateWalker::Walk {
	Object *back;
	Array values;
	Dictionary seen;
	StringName idle = "idle";
	StringName to_object = "_object";
	StringName to_value = "_value";
	StringName to_ref = "_ref";
	StringName to_key = "_key";
	String path;

	// `StateWalk._append`, `SimHash.add_leaf`.
	void leaf(const Variant &value) {
		const Variant::Type type = value.get_type();
		if (type == Variant::ARRAY || type >= Variant::PACKED_BYTE_ARRAY) {
			packed(value);
		} else {
			values.push_back(value);
		}
	}

	void packed(const Variant &list) {
		values.push_back(int64_t(list.get_type()));
		values.push_back(size_of(list));
		values.push_back(int64_t(list.hash()));
	}
};

void StateWalker::plan(Object *script, const Array &names, const PackedByteArray &how, bool plain, bool idles) {
	ERR_FAIL_NULL(script);
	ERR_FAIL_COND(names.size() != how.size());
	Plan &made = plans[script->get_instance_id()];
	made = Plan();
	for (int64_t i = 0; i < names.size(); i++) {
		made.names.push_back(names[i]);
		made.how.push_back(how[i]);
	}
	made.plain = plain;
	made.idles = idles;
}

const StateWalker::Plan *StateWalker::plan_of(const Object *script) const {
	if (script == nullptr) {
		return nullptr;
	}
	const auto found = plans.find(script->get_instance_id());
	return found == plans.end() ? nullptr : &found->second;
}

bool StateWalker::members(Object *walk, const String &path, Object *object, Object *script, const PackedByteArray &skip, Array values, Dictionary seen) {
	const Plan *of = plan_of(script);
	if (of == nullptr || walk == nullptr || object == nullptr) {
		return false;
	}
	Walk w;
	w.back = walk;
	w.path = path;
	w.values = values;
	w.seen = seen;
	walk_members(w, object, *of, skip.is_empty() ? nullptr : skip.ptr());
	return true;
}

// `StateWalk._members_of`. (A hand-back may teach the kernel a new script: `unordered_map` keeps a plan's
// address through that.)
void StateWalker::walk_members(Walk &w, Object *object, const Plan &of, const uint8_t *skip) const {
	for (size_t i = 0; i < of.names.size(); i++) {
		if (skip != nullptr && skip[i] != 0) {
			continue;
		}
		const Variant value = object->get(of.names[i]);
		switch (of.how[i]) {
			case PLAIN:
				w.leaf(value);
				break;
			case PACKED:
				w.packed(value);
				break;
			case SPARE:
				w.values.push_back(size_of(value));
				break;
			case REF:
				if (!walk_refs(w, value)) {
					w.back->call(w.to_ref, w.path, value);
				}
				break;
			default:
				walk_value(w, value, object);
		}
	}
}

// `StateWalk._ref` for what holds no body: false, with nothing done, when it may.
bool StateWalker::walk_refs(Walk &w, const Variant &value) const {
	switch (value.get_type()) {
		case Variant::OBJECT:
		case Variant::DICTIONARY:
			return false;
		case Variant::ARRAY: {
			const Array items = value;
			const int64_t size = items.size();
			const bool may_hold_null = !items.is_typed() || items.get_typed_builtin() == Variant::OBJECT;
			if (may_hold_null && items.count(Variant()) != size) {
				return false;
			}
			w.values.push_back(size);
			if (may_hold_null) {
				return true;
			}
			for (int64_t i = 0; i < size; i++) {
				const Variant item = items[i];
				w.values.push_back(i);
				if (!walk_refs(w, item)) {
					w.back->call(w.to_ref, w.path, item);
				}
			}
			return true;
		}
		default:
			walk_value(w, value, nullptr);
			return true;
	}
}

// `StateWalk._value`.
void StateWalker::walk_value(Walk &w, const Variant &value, Object *holder) const {
	switch (value.get_type()) {
		case Variant::OBJECT:
			walk_object(w, value, holder);
			break;
		case Variant::ARRAY:
			walk_array(w, value, holder);
			break;
		case Variant::DICTIONARY:
			walk_table(w, value, holder);
			break;
		case Variant::CALLABLE:
		case Variant::SIGNAL:
		case Variant::RID:
			w.back->call(w.to_value, w.path, value, holder);
			break;
		default:
			w.leaf(value);
	}
}

// `StateWalk._object`'s short way, for an object of a script told of as plain.
void StateWalker::walk_object(Walk &w, const Variant &value, Object *holder) const {
	Object *object = value.get_validated_object();
	const Plan *of = nullptr;
	if (object != nullptr) {
		const Variant script = object->get_script();
		of = plan_of(script.operator Object *());
	}
	if (of == nullptr || !of->plain) {
		w.back->call(w.to_object, w.path, value, holder);
		return;
	}
	const int64_t id = int64_t(object->get_instance_id());
	const Variant met = w.seen.get(id, Variant());
	if (met.get_type() != Variant::NIL) {
		w.values.push_back(String("@") + String::num_int64(met));
		return;
	}
	const int64_t order = w.seen.size();
	w.seen[id] = order;
	if (of->idles && bool(object->call(w.idle))) {
		w.values.push_back(w.idle);
		return;
	}
	walk_members(w, object, *of, nullptr);
}

// `StateWalk._value`'s array, and `_idle_rows`.
void StateWalker::walk_array(Walk &w, const Variant &value, Object *holder) const {
	const Array items = value;
	const bool typed = items.is_typed();
	const int element = items.get_typed_builtin();
	if (typed && (element < Variant::RID || element >= Variant::PACKED_BYTE_ARRAY)) {
		w.packed(value);
		return;
	}
	const int64_t size = items.size();
	const Plan *rows = nullptr;
	if (typed && element == Variant::OBJECT) {
		Object *script = items.get_typed_script();
		rows = plan_of(script);
		if (script != nullptr && rows == nullptr && size > 0) {
			// Whether its rows say when they are idle is the walk's to find out.
			w.back->call(w.to_value, w.path, value, holder);
			return;
		}
	}
	const int64_t empty = typed && element != Variant::OBJECT ? 0 : items.count(Variant());
	w.values.push_back(size);
	w.values.push_back(empty);
	if (empty == size) {
		return;
	}
	if (rows != nullptr && rows->idles) {
		PackedInt32Array idle;
		std::vector<int64_t> busy;
		for (int64_t i = 0; i < size; i++) {
			const Variant item = items[i];
			if (is_null(item)) {
				continue;
			}
			if (bool(item.operator Object *()->call(w.idle))) {
				idle.push_back(int32_t(i));
			} else {
				busy.push_back(i);
			}
		}
		w.packed(idle);
		for (const int64_t i : busy) {
			w.values.push_back(i);
			walk_object(w, items[i], holder);
		}
		return;
	}
	for (int64_t i = 0; i < size; i++) {
		const Variant item = items[i];
		if (empty > 0) {
			if (is_null(item)) {
				continue;
			}
			w.values.push_back(i);
		}
		walk_value(w, item, holder);
	}
}

// `StateWalk._value`'s dictionary, with `sorted_keys` and `_key`.
void StateWalker::walk_table(Walk &w, const Dictionary &table, Object *holder) const {
	Array keys = table.keys();
	const int64_t size = keys.size();
	const bool typed = table.is_typed_key();
	bool named = typed && table.get_typed_key_builtin() == Variant::STRING_NAME;
	for (int64_t i = 0; !typed && !named && i < size; i++) {
		named = Variant(keys[i]).get_type() == Variant::STRING_NAME;
	}
	std::vector<Variant> order;
	if (!named) {
		keys.sort();
	}
	order.reserve(size);
	for (int64_t i = 0; i < size; i++) {
		order.push_back(keys[i]);
	}
	if (named) {
		std::sort(order.begin(), order.end(), key_before);
	}
	w.values.push_back(size);
	for (const Variant &key : order) {
		if (key.get_type() == Variant::OBJECT) {
			w.back->call(w.to_key, w.path, key);
		} else {
			w.leaf(key);
		}
		walk_value(w, table[key], holder);
	}
}
