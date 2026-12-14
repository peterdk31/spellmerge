// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// `GroundKernel.cover_walk`: the ground cover's cells walked by the bodies near it (the run's frame,
// 2026-12-14), `Cover.gd_walk_bodies` (gameplay/feel/cover.gd, the reference and the fallback) in one
// call: each body in reach of the layout's cells, each foot of its footprint on a covered cell, that
// cell's time (`_times`' first channel) set to Feel's clock, each cell once a walk; how many cells it
// walked, and how many of them the last walk (at `prev`) did not, so the view hands the times over
// only when what it walks changed (`Cover._times_due`). View only: the image's pixels are read and
// written by the engine's own `get_pixel` and `set_pixel`, as the GDScript does, so the bytes are the
// same (tests/gameplay/feel/test_native_feel.gd compares them). Main thread, one call, nothing kept.

#include "ground_kernel.h"

#include <godot_cpp/classes/image.hpp>
#include <godot_cpp/core/class_db.hpp>

#include <cmath>

using namespace godot;

Vector2i GroundKernel::cover_walk(const PackedVector2Array &bodies, int64_t start, int64_t count, double now, double prev, const Vector2 &low,
		const Vector2 &high, const PackedVector2Array &footprint, const PackedByteArray &cells, int64_t columns, int64_t rows, const Vector2 &origin,
		double cell, Object *times_object) const {
	const Vector2i refused(-1, -1);
	Image *times = Object::cast_to<Image>(times_object);
	ERR_FAIL_NULL_V_MSG(times, refused, "GroundKernel.cover_walk: no image");
	ERR_FAIL_COND_V_MSG(start < 0 || count < 0 || start + count > bodies.size(), refused, "GroundKernel.cover_walk: the bodies are fewer than start + count");
	ERR_FAIL_COND_V_MSG(columns <= 0 || rows <= 0 || cells.size() < columns * rows || times->get_width() < columns || times->get_height() < rows, refused,
			"GroundKernel.cover_walk: the cells or the image are smaller than columns * rows");
	// The times as the image keeps them (single precision): this walk's, and the last walk's.
	const float now_kept = (float)now;
	const float prev_kept = (float)prev;
	const Vector2 *body_at = bodies.ptr();
	const Vector2 *feet = footprint.ptr();
	const int64_t n_feet = footprint.size();
	const uint8_t *covered = cells.ptr();
	int32_t walked = 0;
	int32_t fresh = 0;
	for (int64_t at = start; at < start + count; at++) {
		const Vector2 body = body_at[at];
		// Its footprint wholly off the cells: passed by with one test.
		if (body.x < low.x || body.y < low.y || body.x > high.x || body.y > high.y) {
			continue;
		}
		for (int64_t f = 0; f < n_feet; f++) {
			// `CoverLayout.cell_of(body + foot)`: the point in single precision, the cell in double.
			const Vector2 point = body + feet[f];
			const double fx = std::floor(((double)point.x - (double)origin.x) / cell);
			const double fy = std::floor(((double)point.y - (double)origin.y) / cell);
			// Off the cells (NaN too) before the floors are made whole numbers, as `cell_of`'s are.
			if (!(fx >= 0.0 && fy >= 0.0 && fx < (double)columns && fy < (double)rows)) {
				continue;
			}
			const int64_t x = (int64_t)fx;
			const int64_t y = (int64_t)fy;
			if (covered[y * columns + x] == 0) {
				continue;
			}
			Color time = times->get_pixel((int32_t)x, (int32_t)y);
			if (time.r == now_kept) {
				// Walked already in this walk.
				continue;
			}
			if (time.r != prev_kept) {
				// Not walked in the last walk either: newly walked.
				fresh++;
			}
			walked++;
			time.r = now_kept;
			times->set_pixel((int32_t)x, (int32_t)y, time);
		}
	}
	return Vector2i(walked, fresh);
}
