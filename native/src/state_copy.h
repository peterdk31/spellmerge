// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// StateCopier (`BodyKernel.state_forms`, `state_copy`): a snapshot's copy of an object's members, the twin of
// the member loop of `Snapshot.Taker._object` and what it calls (core/sim/snapshot.gd). It makes the same
// records (`Snapshot.Obj`, `List`, `Table`, `Idle`, `Seen`, handed over once as scripts) with the same numbers in
// the same order, so a restore cannot tell who took it.
//
// How a script's members are copied is the state walk's plan (state_walk.h); which objects are kept as they are, or
// are nodes their holder owns, the taker tells (`kind`). Whatever else goes back to the taker (`_object`, `_value`,
// `_ref`): a script not told of, a node with a place, a REFS member that points at something, what may not be state
// (a problem's text is GDScript's).
// tests/core/test_native_state_copy.gd compares the two record by record.

#pragma once

#include "state_walk.h"

#include <godot_cpp/classes/ref.hpp>
#include <godot_cpp/classes/ref_counted.hpp>

#include <cstdint>
#include <unordered_map>


namespace godot {

class StateCopier {
public:
	// The scripts of the records: `Snapshot.Obj`, `List`, `Table`, `Idle`, `Seen`, `Keep`.
	void forms(const Ref<RefCounted> &obj, const Ref<RefCounted> &list, const Ref<RefCounted> &table, const Ref<RefCounted> &idle,
			const Ref<RefCounted> &seen, const Ref<RefCounted> &keep);
	// What an object of `script` is (`Snapshot.Taker.FROZEN`, `OWNED`).
	void kind(const Object *script, int64_t is);
	// The state members of `object` (of `script`) for the taker `taker`, appended to `values`; the objects met are added to
	// `numbers` (the taker's own). False, with nothing done, for a script `plans` was not told of.
	bool members(const StateWalker &plans, Object *taker, Object *object, Object *script, Array values, Dictionary numbers) const;

private:
	// `Snapshot.Taker.FROZEN`: kept as itself (a `Keep`). `OWNED`: a node with no place, walked where its holder owns it.
	static constexpr int64_t FROZEN = 1;
	static constexpr int64_t OWNED = 2;
	struct Copy;

	std::unordered_map<uint64_t, int64_t> kinds;

	Ref<RefCounted> obj_form;
	Ref<RefCounted> list_form;
	Ref<RefCounted> table_form;
	Ref<RefCounted> idle_form;
	Ref<RefCounted> seen_form;
	Ref<RefCounted> keep_form;

	void copy_members(Copy &c, Object *object, const StateWalker::Plan &of, Array values) const;
	Variant copy_value(Copy &c, const Variant &value, Object *holder) const;
	Variant copy_object(Copy &c, const Variant &value, Object *holder) const;
	Variant copy_array(Copy &c, const Variant &value, Object *holder, bool refs) const;
	Variant copy_table(Copy &c, const Dictionary &table, Object *holder, bool refs) const;
	Variant copy_ref(Copy &c, const Variant &value) const;
	Variant list_of(Copy &c, const Array &items, const Array &copied, int64_t spares) const;
};

} // namespace godot
