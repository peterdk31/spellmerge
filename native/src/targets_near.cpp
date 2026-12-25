// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// `ShotKernel.targets_near`: the search round one point of `ProjectileTargets.targets_near`
// (core/projectiles/projectile_targets.gd, no `to`, no `keep`), line by line, to the bit. A zap shot
// looks for the bodies in its reach every other step (core/spells/spell_zaps.gd), and in a crowd its
// cells hold the whole crowd: the GDScript walked a hundred targets a look, about 20 us (the owner,
// 2026-11-28: zap slows the game when many shots carry it). It reads the manager's target table as
// `nearest_target` does and writes the bodies found into `out` and their centres and sizes into
// `centres` and `radii` in place; it never grows them: past their size it hands the search back
// (-1), and GDScript, which grows them as it always has, runs it. tests/core/test_targets_near.gd
// compares the two.

#include "near_search.h"
#include "shot_kernel.h"
#include "packed.h"

#include <godot_cpp/variant/array.hpp>

#include <vector>

namespace {

using namespace godot;

// The members it reads (the target table's, and the bodies), made once (ShotKernel::free_names frees them).
struct TargetsNearNames {
	NearNames table;
	StringName targets = StringName("_targets");
};

TargetsNearNames *near_names = nullptr;
// The rows found by one search (the calling thread's only; it keeps its size, so a search allocates
// nothing once it has grown).
std::vector<int32_t> near_rows;

} // namespace

namespace godot {

int64_t ShotKernel::targets_near(Object *m, const Vector2 &point, double radius, int64_t layers, int64_t team, Array out, const PackedVector2Array &centres,
		const PackedFloat32Array &radii) {
	if (near_names == nullptr) {
		near_names = new TargetsNearNames();
	}
	NearTable table;
	if (!table.load(m, near_names->table)) {
		return -2;
	}
	const Array targets = m->get(near_names->targets);
	ERR_FAIL_COND_V(centres.size() != radii.size(), -2);
	// Written through their buffers, shared with the caller's (never grown here).
	Vector2 *centre = const_cast<Vector2 *>(centres.ptr());
	float *size = const_cast<float *>(radii.ptr());
	const int64_t room = centres.size();
	near_rows.clear();
	const bool fit = table.each(point, radius, layers, team, [&](int64_t t) {
		if ((int64_t)near_rows.size() >= room) {
			// GDScript grows the arrays here: it runs the search.
			return false;
		}
		centre[near_rows.size()] = table.target_pos[t];
		size[near_rows.size()] = table.outer_radius(t);
		near_rows.push_back((int32_t)t);
		return true;
	});
	if (!fit) {
		return -1;
	}
	const int64_t found = (int64_t)near_rows.size();
	out.resize(found);
	for (int64_t n = 0; n < found; n++) {
		out[n] = targets[near_rows[n]];
	}
	return found;
}

void ShotKernel::free_near_names() {
	delete near_names;
	near_names = nullptr;
}

} // namespace godot
