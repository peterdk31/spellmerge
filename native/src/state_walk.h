// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// StateWalker (`BodyKernel.state_plan`, `state_members`): the state hash's walk over an object's members, the twin of `StateWalk._members_of` and
// what it calls (core/sim/state_walk.gd) while the hash collects its leaves (`StateWalk.values`). It
// appends the same leaves in the same order to the walk's own list, so the hash is the same.
//
// It shares the walk's list and its table of objects met, and hands back to the walk (`_object`, `_value`,
// `_ref`, `_key`) whatever is not plain data: a node, a frozen object, an object of a script it was not
// told of, a body of a REFS member, a member that may not be state (a problem's text is GDScript's). So the
// rules live in the GDScript; this only runs through the plain values quicker.
// tests/core/test_native_state_walk.gd compares the two leaf by leaf.

#pragma once

#include <godot_cpp/core/object.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>

#include <cstdint>
#include <unordered_map>
#include <vector>

namespace godot {

class StateWalker {
public:
	// How the objects of `script` are walked: its state members' `names` and `how` (`StateWalk.PLAIN` ...),
	// and whether its objects are `plain` (no node, resource or generator), not frozen, and say `idle`.
	void plan(Object *script, const Array &names, const PackedByteArray &how, bool plain, bool idles);
	// `StateWalk._members_of(path, object, script, skip)` for the walk `walk` (`path` only names a problem): the leaves appended to `values`, the
	// objects met added to `seen` (both the walk's own). False, with nothing done, for a script not told of.
	bool members(Object *walk, const String &path, Object *object, Object *script, const PackedByteArray &skip, Array values, Dictionary seen);

	// `StateWalk.PLAIN`, `REF`, `SPARE`, `PACKED`: how a member is walked (0: by what it holds).
	static constexpr uint8_t PLAIN = 1;
	static constexpr uint8_t REF = 2;
	static constexpr uint8_t SPARE = 3;
	static constexpr uint8_t PACKED = 4;
	struct Plan {
		std::vector<StringName> names;
		std::vector<uint8_t> how;
		bool plain = false;
		bool idles = false;
	};
	// The plan of `script`, null when it was not told of (a snapshot's copy goes by the same: state_copy.h).
	const Plan *plan_of(const Object *script) const;

private:
	struct Walk;

	std::unordered_map<uint64_t, Plan> plans;

	void walk_members(Walk &w, Object *object, const Plan &plan, const uint8_t *skip) const;
	void walk_value(Walk &w, const Variant &value, Object *holder) const;
	void walk_object(Walk &w, const Variant &value, Object *holder) const;
	void walk_array(Walk &w, const Variant &value, Object *holder) const;
	void walk_table(Walk &w, const Dictionary &table, Object *holder) const;
	bool walk_refs(Walk &w, const Variant &value) const;
};

} // namespace godot
