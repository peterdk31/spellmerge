// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// The projectile manager's `tail_hash` (core/projectiles/projectile_draw.gd), shared by the kernels
// that lay tails: the shots' (shot_kernel.cpp) and the looks' births (birth_rows.h: the wisps' and
// the saw discs' looks).

#pragma once

#include <cstdint>

namespace {

// A number from 0 up to 1 for the pair (a, b), every product below 2^63 there, so the two agree.
inline double tail_hash(int64_t a, int64_t b) {
	uint64_t h = (((uint64_t)a & 0xFFFFFFFFull) * 374761393ull + ((uint64_t)b & 0xFFFFFFFFull) * 668265263ull) & 0xFFFFFFFFull;
	h = ((h ^ (h >> 16)) * 0x45D9F3Bull) & 0xFFFFFFFFull;
	h = ((h ^ (h >> 16)) * 0x45D9F3Bull) & 0xFFFFFFFFull;
	h = h ^ (h >> 16);
	return (double)(h & 0xFFFFFFull) / 16777216.0;
}

} // namespace
