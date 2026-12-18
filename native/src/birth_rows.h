// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// A frame's births (gameplay/feel/births.gd) as the looks that lay them write them: the row's
// layout (the projectile manager's SPARK_* numbers, handed by a look's `native_numbers()`),
// `Births.add`, `Births.roll` and the manager's `tail_code`, to the bit. Shared by the looks' kernels
// of MoteKernel that lay trails and sparks: the wisps' (wisp_looks.cpp), the saw discs'
// (saw_looks.cpp), the live beams' (beam_looks.cpp) and the lobs' (lob_looks.cpp).

#pragma once

// The layout and `add` are in a named namespace (MoteKernel holds a layout for each look); the
// helpers on the engine's dice and the tail hash are each file's own, as packed.h's are.

#include "packed.h"
#include "tail_hash.h"

#include <godot_cpp/classes/random_number_generator.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/vector2.hpp>

#include <cstdint>

namespace spellmerge {

// A number of `config` (false when it is missing).
inline bool take_number(const godot::Dictionary &config, const char *key, double &out) {
	if (!config.has(key)) {
		return false;
	}
	out = config[key];
	return true;
}

inline bool take_whole(const godot::Dictionary &config, const char *key, int64_t &out) {
	if (!config.has(key)) {
		return false;
	}
	out = config[key];
	return true;
}

struct BirthLayout {
	int64_t stride = 0, most = 0, x = 0, y = 0, back_x = 0, back_y = 0, kind = 0, ramp = 0, look = 0;
	int64_t core = 0, tag = 0, tag_bits = 0, flag_step = 0, flag_shift = 0, layer_mask = 0, tail = 0, tail_kinds = 0;

	// The layout's numbers from `config` (BIRTH_STRIDE, BIRTHS_MAX and the manager's SPARK_* and
	// TAIL_KINDS); false when one is missing or a number of a row falls outside it.
	bool take(const godot::Dictionary &c) {
		bool ok = take_whole(c, "BIRTH_STRIDE", stride) && take_whole(c, "BIRTHS_MAX", most) &&
				take_whole(c, "SPARK_X", x) && take_whole(c, "SPARK_Y", y) &&
				take_whole(c, "SPARK_BACK_X", back_x) && take_whole(c, "SPARK_BACK_Y", back_y) &&
				take_whole(c, "SPARK_KIND", kind) && take_whole(c, "SPARK_RAMP", ramp) &&
				take_whole(c, "SPARK_LOOK", look) && take_whole(c, "SPARK_CORE", core) &&
				take_whole(c, "SPARK_TAG", tag) && take_whole(c, "SPARK_TAG_BITS", tag_bits) &&
				take_whole(c, "SPARK_FLAG_STEP", flag_step) && take_whole(c, "SPARK_FLAG_SHIFT", flag_shift) &&
				take_whole(c, "SPARK_LAYER_MASK", layer_mask) && take_whole(c, "SPARK_TAIL", tail) &&
				take_whole(c, "TAIL_KINDS", tail_kinds) && tail_kinds > 0 && most > 0 && tag_bits > 0 &&
				tag_bits < 62 && flag_shift >= 0 && flag_shift < 62 && flag_step >= 0 && core >= 0 && tag >= 0;
		// Every birth's number within its row.
		const int64_t offsets[] = { x, y, back_x, back_y, kind, ramp, look, core + 2, tag + 1 };
		for (const int64_t at : offsets) {
			ok = ok && at >= 0 && at < stride;
		}
		return ok;
	}

	// `Births.add(at, way, layer, ramp, look, core, tag)` on the births' `rows` (MOST rows long), its
	// `count` and `dropped`: false once the frame's MOST are taken.
	bool add(float *rows, int64_t &count, int64_t &dropped, const godot::Vector2 &at, const godot::Vector2 &way,
			int64_t layer, int64_t ramp_r, int64_t look_r, const godot::Color &core_r, int64_t tag_r) const {
		if (count >= most) {
			dropped += 1;
			return false;
		}
		if (!at.is_finite()) {
			return true;
		}
		float *b = rows + count * stride;
		b[x] = at.x;
		b[y] = at.y;
		b[back_x] = way.x;
		b[back_y] = way.y;
		b[kind] = (float)(double)layer;
		b[ramp] = (float)(double)(ramp_r + flag_step * (look_r >> flag_shift));
		b[look] = (float)(double)(look_r & layer_mask);
		b[core] = core_r.r;
		b[core + 1] = core_r.g;
		b[core + 2] = core_r.b;
		const int64_t tag_mask = ((int64_t)1 << tag_bits) - 1;
		b[tag] = (float)(double)(tag_r & tag_mask);
		b[tag + 1] = (float)(double)(tag_r >> tag_bits);
		count += 1;
		return true;
	}
};

} // namespace spellmerge

namespace {

// The manager's `tail_code(seq)` in `layout`: the tail motes' kind of the thing `seq`.
inline int64_t tail_code(const spellmerge::BirthLayout &layout, int64_t seq) {
	const int64_t hashed = floori(tail_hash(seq, -1) * (double)layout.tail_kinds);
	return layout.tail + mini(hashed, layout.tail_kinds - 1);
}

// `Births.roll(expected)`: its whole part, and one more at the chance of its fraction, on the births'
// own dice.
inline int64_t births_roll(godot::RandomNumberGenerator *rng, double expected) {
	if (!(expected > 0.0)) {
		return 0;
	}
	return floori(expected + rng->randf());
}

} // namespace
