// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Grid lighting (the owner's decision of 2026-11-21; docs/milestones/connected-biomes.md, "Grid
// lighting"): the spell light worked out at each cell of a grid of world cells, on a LightGrid's
// arrays in place (gameplay/feel/light_grid.gd, line by line, to the bit; light_grid.cpp). It keeps
// nothing between calls but the names it reads members by (made once, `check_light_grid`) and its
// `threads`, so each
// grid can be filled on its own thread. View only, so it keeps `std::` maths, as MoteKernel does;
// tests/gameplay/feel/test_light_grid.gd compares it with the GDScript byte for byte. Its bake and
// clear run on spans of cells on `threads` threads (jobs.h; perf plan L1): every cell is its own,
// so the bytes are the same on one thread or several.

#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/packed_vector4_array.hpp>
#include <godot_cpp/variant/vector4.hpp>

namespace godot {

class LightKernel : public RefCounted {
	GDCLASS(LightKernel, RefCounted)

protected:
	static void _bind_methods();

public:
	LightKernel();
	// The threads the bake and the clear run on (jobs.h): 0 (and at first) the machine's cores less
	// one, 1 without threads. Never changes a result (rule T2): tests compare 1 with several.
	void set_threads(int64_t threads);
	int64_t get_threads() const;
	// One line for each member or number of `grid` (a LightGrid) that is not the kernel's.
	PackedStringArray check_light_grid(Object *grid) const;
	// LightGrid's `add_rows` and `bake` on its arrays in place.
	void light_grid_rows(Object *grid, const PackedFloat32Array &rows, int64_t count, int64_t kind, double reach, double pad, double now, bool blocked, int64_t first_view,
			int64_t views);
	void light_grid_bake(Object *grid);
	// LightGrid's `clear` (every cell dark again), on its `rgb` in place.
	void light_grid_clear(Object *grid);
	// The spells' light on the world (spell_glow.cpp): one line for each member or number of `glow` (a
	// SpellGlow, gameplay/feel/spell_glow.gd) or `field` (a GlowField, glow_field.gd) that is not the kernel's.
	PackedStringArray check_glow(Object *glow) const;
	PackedStringArray check_glow_field(Object *field) const;
	// SpellGlow's `_follow` and `_write`, and GlowField's `_work`, on their arrays in place.
	int64_t glow_follow(Object *glow, int64_t from, const PackedInt64Array &ids, const PackedVector2Array &places, const PackedVector2Array &was, const PackedByteArray &alive,
			const PackedFloat32Array &sizes, int64_t of, double fraction, const PackedVector4Array &views, double delta);
	int64_t glow_rows(Object *glow, double now, double delta, const Vector4 &wakes, double share, bool beats);
	void glow_still(Object *field, int64_t view, const PackedFloat32Array &rows, int64_t count);
	void glow_field(Object *field, const PackedFloat32Array &rows, int64_t count);
	// The rooms' long shades (shade_rows.cpp): one line for each member or number of `rows` (a ShadeRows,
	// gameplay/feel/shade_rows.gd) that is not the kernel's; its `_gather` and `_work`, on its arrays in place.
	PackedStringArray check_shade_rows(Object *rows) const;
	int64_t shade_gather(Object *rows, bool due_only);
	void shade_work(Object *rows, double delta);
	// At the module's end (register_types.cpp).
	static void free_names();

private:
	static void _bind_glow();
	static void _free_glow_names();
	static void _bind_shades();
	static void _free_shade_names();
	int _width = 1;
};

} // namespace godot
