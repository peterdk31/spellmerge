// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// See state_copy.h. Each function names its twin in core/sim/snapshot.gd (`Snapshot.Taker`): change one and you
// change the other.

#include "state_copy.h"

#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/classes/resource.hpp>
#include <godot_cpp/core/error_macros.hpp>

#include <cstring>
#include <map>
#include <tuple>

using namespace godot;

namespace {

template <typename T>
Variant whole(const Variant &value) {
	const T from = value;
	T to;
	const int64_t size = from.size();
	to.resize(size);
	if (size > 0) {
		memcpy(to.ptrw(), from.ptr(), size_t(size) * sizeof(*from.ptr()));
	}
	return to;
}

// `Taker._copy`: a packed array in a buffer of its own (a kernel may write to the game's past copy-on-write).
Variant copy_plain(const Variant &value) {
	switch (value.get_type()) {
		case Variant::PACKED_BYTE_ARRAY: return whole<PackedByteArray>(value);
		case Variant::PACKED_INT32_ARRAY: return whole<PackedInt32Array>(value);
		case Variant::PACKED_INT64_ARRAY: return whole<PackedInt64Array>(value);
		case Variant::PACKED_FLOAT32_ARRAY: return whole<PackedFloat32Array>(value);
		case Variant::PACKED_FLOAT64_ARRAY: return whole<PackedFloat64Array>(value);
		case Variant::PACKED_STRING_ARRAY: return PackedStringArray(value).slice(0);
		case Variant::PACKED_VECTOR2_ARRAY: return whole<PackedVector2Array>(value);
		case Variant::PACKED_VECTOR3_ARRAY: return whole<PackedVector3Array>(value);
		case Variant::PACKED_COLOR_ARRAY: return whole<PackedColorArray>(value);
		case Variant::PACKED_VECTOR4_ARRAY: return whole<PackedVector4Array>(value);
		default: return value;
	}
}

// `value == null` in GDScript, where a freed object is null too.
bool is_null(const Variant &value) {
	const Variant::Type type = value.get_type();
	return type == Variant::NIL || (type == Variant::OBJECT && value.get_validated_object() == nullptr);
}

} // namespace

struct StateCopier::Copy {
	const StateWalker &plans;
	Object *back;
	Dictionary numbers;
	StringName make = "new";
	StringName idle = "idle";
	StringName to_object = "_object";
	StringName to_value = "_value";
	StringName to_ref = "_ref";
	StringName of = "of";
	StringName number = "number";
	StringName values = "values";
	StringName items = "items";
	StringName spares = "spares";
	StringName builtin = "builtin";
	StringName class_named = "class_named";
	StringName key_builtin = "key_builtin";
	StringName key_class = "key_class";
	StringName key_of = "key_of";
	StringName value_builtin = "value_builtin";
	StringName value_class = "value_class";
	StringName value_of = "value_of";
	StringName keys = "keys";
	StringName object = "object";
	StringName is_node = "is_node";
	StringName path = "path";
	// One record for all the empty lists of a kind under one area or body (a restore only reads them).
	std::map<std::tuple<int64_t, uint64_t, StringName>, Variant> empties;

	Variant made(const Ref<RefCounted> &form) {
		return const_cast<RefCounted *>(form.ptr())->call(make);
	}
};

void StateCopier::forms(const Ref<RefCounted> &obj, const Ref<RefCounted> &list, const Ref<RefCounted> &table, const Ref<RefCounted> &idle,
		const Ref<RefCounted> &seen, const Ref<RefCounted> &keep) {
	obj_form = obj;
	list_form = list;
	table_form = table;
	idle_form = idle;
	seen_form = seen;
	keep_form = keep;
}

void StateCopier::kind(const Object *script, int64_t is) {
	if (script != nullptr) {
		kinds[script->get_instance_id()] = is;
	}
}

bool StateCopier::members(const StateWalker &plans, Object *taker, Object *object, Object *script, Array values, Dictionary numbers) const {
	const StateWalker::Plan *of = plans.plan_of(script);
	if (of == nullptr || taker == nullptr || object == nullptr || list_form.is_null()) {
		return false;
	}
	Copy c{ plans, taker, numbers };
	copy_members(c, object, *of, values);
	return true;
}

// The member loop of `Taker._object`. (A hand-back may teach the kernel a new script: `unordered_map` keeps a
// plan's address through that.)
void StateCopier::copy_members(Copy &c, Object *object, const StateWalker::Plan &of, Array values) const {
	values.resize(int64_t(of.names.size()));
	for (size_t i = 0; i < of.names.size(); i++) {
		const Variant value = object->get(of.names[i]);
		switch (of.how[i]) {
			case StateWalker::PLAIN:
			case StateWalker::PACKED:
				values[int64_t(i)] = copy_plain(value);
				break;
			case StateWalker::SPARE: {
				const Array spares = value;
				values[int64_t(i)] = list_of(c, spares, Array(), spares.size());
				break;
			}
			case StateWalker::REF:
				values[int64_t(i)] = copy_ref(c, value);
				break;
			default:
				values[int64_t(i)] = copy_value(c, value, object);
		}
	}
}

// `Taker._ref`: what points at nothing is copied here, the rest is the taker's.
Variant StateCopier::copy_ref(Copy &c, const Variant &value) const {
	switch (value.get_type()) {
		case Variant::OBJECT:
			return is_null(value) ? Variant() : c.back->call(c.to_ref, String(), value);
		case Variant::ARRAY:
			return copy_array(c, value, nullptr, true);
		case Variant::DICTIONARY:
			return copy_table(c, value, nullptr, true);
		default:
			return copy_value(c, value, nullptr);
	}
}

// `Taker._value`.
Variant StateCopier::copy_value(Copy &c, const Variant &value, Object *holder) const {
	switch (value.get_type()) {
		case Variant::OBJECT:
			return copy_object(c, value, holder);
		case Variant::ARRAY:
			return copy_array(c, value, holder, false);
		case Variant::DICTIONARY:
			return copy_table(c, value, holder, false);
		case Variant::CALLABLE:
		case Variant::SIGNAL:
		case Variant::RID:
			return c.back->call(c.to_value, String(), value, holder);
		default:
			return copy_plain(value);
	}
}

// `Taker._object`, for what is no area of its own (never `root`).
Variant StateCopier::copy_object(Copy &c, const Variant &value, Object *holder) const {
	Object *object = value.get_validated_object();
	if (object == nullptr) {
		return Variant();
	}
	const Variant script = object->get_script();
	const Object *script_object = script;
	const StateWalker::Plan *of = c.plans.plan_of(script_object);
	Node *node = nullptr;
	if (of == nullptr || !of->plain) {
		const Resource *resource = Object::cast_to<Resource>(object);
		if (resource != nullptr && (script_object == nullptr || resource->get_path().begins_with("res://"))) {
			// `Snapshot.is_content`: kept as itself.
			return value;
		}
		const auto told = script_object == nullptr ? kinds.end() : kinds.find(script_object->get_instance_id());
		const int64_t is = told == kinds.end() ? 0 : told->second;
		if (is == FROZEN) {
			const Variant keep = c.made(keep_form);
			keep.operator Object *()->set(c.object, value);
			return keep;
		}
		Node *owner = Object::cast_to<Node>(holder);
		if (is == OWNED && of != nullptr && owner != nullptr) {
			node = Object::cast_to<Node>(object);
		}
		if (node == nullptr || !owner->is_ancestor_of(node)) {
			return c.back->call(c.to_object, String(), value, holder);
		}
	}
	const int64_t id = int64_t(object->get_instance_id());
	const Variant met = c.numbers.get(id, Variant());
	if (met.get_type() != Variant::NIL) {
		const Variant seen = c.made(seen_form);
		seen.operator Object *()->set(c.number, met);
		return seen;
	}
	const int64_t number = c.numbers.size();
	c.numbers[id] = number;
	const bool idle = of->idles && bool(object->call(c.idle));
	const Variant record = c.made(idle ? idle_form : obj_form);
	Object *into = record;
	into->set(c.of, script);
	into->set(c.number, number);
	if (!idle) {
		if (node != nullptr) {
			into->set(c.is_node, true);
			into->set(c.path, Object::cast_to<Node>(holder)->get_path_to(node));
		}
		Array values;
		copy_members(c, object, *of, values);
		into->set(c.values, values);
	}
	return record;
}

// `Taker._list_of`, its items `copied`.
Variant StateCopier::list_of(Copy &c, const Array &items, const Array &copied, int64_t spares) const {
	const bool typed = items.is_typed();
	const Variant script = typed ? items.get_typed_script() : Variant();
	const int64_t builtin = typed ? int64_t(items.get_typed_builtin()) : 0;
	const StringName named = typed ? items.get_typed_class_name() : StringName();
	Variant *kept = nullptr;
	if (spares < 0 && copied.is_empty()) {
		Object *of = script;
		kept = &c.empties[{ builtin, of == nullptr ? 0 : of->get_instance_id(), named }];
		if (kept->get_type() != Variant::NIL) {
			return *kept;
		}
	}
	const Variant list = c.made(list_form);
	Object *into = list;
	if (typed) {
		into->set(c.builtin, builtin);
		into->set(c.class_named, named);
		into->set(c.of, script);
	}
	if (!copied.is_empty()) {
		into->set(c.items, copied);
	}
	if (spares >= 0) {
		into->set(c.spares, spares);
	}
	if (kept != nullptr) {
		*kept = list;
	}
	return list;
}

// The array of `Taker._value`, and with `refs` of `Taker._ref`.
Variant StateCopier::copy_array(Copy &c, const Variant &value, Object *holder, bool refs) const {
	const Array items = value;
	const bool typed = items.is_typed();
	const int element = items.get_typed_builtin();
	if (!refs && typed && (element < Variant::RID || element >= Variant::PACKED_BYTE_ARRAY)) {
		return items.duplicate(true);
	}
	const int64_t size = items.size();
	Array copied;
	copied.resize(size);
	// Most of a carrier's rows are empty slots, tens of thousands in all: looked at where they are (an array's items
	// lie in a row), not copied out one by one.
	const Variant *item = size > 0 ? &items[0] : nullptr;
	for (int64_t i = 0; i < size; i++, item++) {
		if (!is_null(*item)) {
			const Variant held = *item;
			copied[i] = refs ? copy_ref(c, held) : copy_value(c, held, holder);
			// GDScript may have run: nothing it runs here changes the game, and if it ever did, this array's items
			// would lie elsewhere.
			ERR_FAIL_COND_V_MSG(items.size() != size, Variant(), "a state array changed size while it was copied");
			item = &items[i];
		}
	}
	return list_of(c, items, copied, -1);
}

// The dictionary of `Taker._value`, and with `refs` of `Taker._ref`: its keys in their order (`Taker._table_of`).
Variant StateCopier::copy_table(Copy &c, const Dictionary &table, Object *holder, bool refs) const {
	const Variant made = c.made(table_form);
	Object *into = made;
	if (table.is_typed_key()) {
		into->set(c.key_builtin, table.get_typed_key_builtin());
		into->set(c.key_class, table.get_typed_key_class_name());
		into->set(c.key_of, table.get_typed_key_script());
	}
	if (table.is_typed_value()) {
		into->set(c.value_builtin, table.get_typed_value_builtin());
		into->set(c.value_class, table.get_typed_value_class_name());
		into->set(c.value_of, table.get_typed_value_script());
	}
	const Array keys = table.keys();
	const int64_t size = keys.size();
	// Set where it is empty too: a typed table's keys are a typed array.
	into->set(c.keys, keys);
	if (size > 0) {
		Array values;
		values.resize(size);
		for (int64_t i = 0; i < size; i++) {
			const Variant item = table[keys[i]];
			values[i] = refs ? copy_ref(c, item) : copy_value(c, item, holder);
		}
		into->set(c.values, values);
	}
	return made;
}
