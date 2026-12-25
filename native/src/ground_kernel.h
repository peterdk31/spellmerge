// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// A room's ground drawn when it is laid out (connected biomes CB4, docs/milestones/connected-biomes.md):
// the floor, the rock face, the glow, the walls' art and the edges' mote lines from the room's shape,
// mirrored or not. It stands for `GroundDrawing.draw` (gameplay/feel/ground/ground_drawing.gd, the
// twin of tools/ground_shape.py), line by line, to the bit (`GroundKernel.draw`). A pure function
// of the dictionary it is handed (`GroundShape.spec`): it keeps nothing between calls. View only, so
// it keeps `std::` maths, as MoteKernel does; tests/gameplay/feel/test_ground_drawing.gd compares it
// with the GDScript byte for byte.

#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/vector2.hpp>
#include <godot_cpp/variant/vector2i.hpp>

namespace godot {

class GroundKernel : public RefCounted {
	GDCLASS(GroundKernel, RefCounted)

protected:
	static void _bind_methods();

public:
	// `GroundDrawing.draw(spec)`.
	Dictionary draw(const Dictionary &spec) const;
	// `GroundMarks.draw(art, spec)` (src/ground_marks.cpp) and `GroundPits.draw(art, spec)`
	// (src/ground_pits.cpp): the room's marks, then its pits, drawn over what `draw` drew, into `art`'s own
	// images; `art` is handed back.
	Dictionary draw_marks(Dictionary art, const Dictionary &spec) const;
	Dictionary draw_pits(Dictionary art, const Dictionary &spec) const;
	// `Cover.gd_walk_bodies` (src/cover_walk.cpp): `count` of `bodies` from `start`, each inside `low` to
	// `high`, walk the covered cells (`cells`, `columns` by `rows` of `cell` px from `origin`) under each
	// foot of `footprint`, their time in the image `times` (its first channel) set to `now`, each cell
	// once. x: the cells walked; y: those of them not walked by the last walk, at `prev`. (-1, -1),
	// logged, nothing written, when the arrays do not fit.
	Vector2i cover_walk(const PackedVector2Array &bodies, int64_t start, int64_t count, double now, double prev, const Vector2 &low, const Vector2 &high,
			const PackedVector2Array &footprint, const PackedByteArray &cells, int64_t columns, int64_t rows, const Vector2 &origin, double cell,
			Object *times) const;
};

} // namespace godot
