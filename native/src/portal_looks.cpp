// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// The portals' look in native code (native/README.md; the owner, 2026-12-17: "Anything that can be
// moved into native code and yield better performance should do so"), as a method of MoteKernel
// (mote_kernel.h): `portal_rows` is the loop of `PortalLook.step` (gameplay/feel/portal_look.gd), each
// open portal of a frame's `PortalView` drawn as its gates' lens rows and its motes' rows (the lips,
// the loose motes and the dotted lines, a row a stream, `PortalMotes._row` in
// gameplay/feel/portal_motes.gd), the gates out of every view (`ViewBoxes`) left out, on the arrays of
// the look, its motes and the view in place, for one call, calling no script meanwhile. It does what
// the GDScript does, to the bit; the GDScript stays the reference and the fallback
// (tests/gameplay/feel/test_native_portal_looks.gd runs both side by side). Drawing only: the
// simulation never reads what it writes.
//
// A portal is handed back (the call returns its index; GDScript draws that one portal and calls again
// from the next) when its caster and look's colours are not yet asked this frame (the look's pairs,
// a script's answer), or when the motes' rows have no room for all it may write (GDScript grows
// them). A frame hands back about one portal a caster and look.

#include "mote_kernel.h"
#include "packed.h"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_color_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/rect2.hpp>

#include <cmath>

using namespace godot;
using spellmerge::take_number;
using spellmerge::take_whole;

namespace {

// The members read and written: C++ name, GDScript member, type (one list each, so
// `check_portal_fields` sees every name used). The look (`PortalLook`):
#define PORTAL_LOOK_FIELDS(X) \
	X(rows, "_rows", PACKED_FLOAT32_ARRAY) \
	X(gates_drawn, "gates_drawn", INT) \
	X(gates_unseen, "gates_unseen", INT) \
	X(pairs, "_pairs", INT) \
	X(pair_caster, "_pair_caster", PACKED_INT32_ARRAY) \
	X(pair_look, "_pair_look", PACKED_INT32_ARRAY) \
	X(pair_colour, "_pair_colour", PACKED_COLOR_ARRAY) \
	X(pair_source, "_pair_source", PACKED_INT32_ARRAY)

// Its motes (`PortalMotes`):
#define PORTAL_MOTE_FIELDS(X) \
	X(buffer, "_buffer", PACKED_FLOAT32_ARRAY) \
	X(rows, "rows", INT) \
	X(motes, "motes", INT)

// The view (`PortalView`):
#define PORTAL_VIEW_FIELDS(X) \
	X(portals, "portals", INT) \
	X(key, "key", PACKED_INT64_ARRAY) \
	X(caster, "caster", PACKED_INT32_ARRAY) \
	X(look, "look", PACKED_INT32_ARRAY) \
	X(core, "core", PACKED_COLOR_ARRAY) \
	X(infusions, "infusions", ARRAY) \
	X(since, "since", PACKED_FLOAT32_ARRAY) \
	X(left, "left", PACKED_FLOAT32_ARRAY) \
	X(first_gate, "first_gate", PACKED_INT32_ARRAY) \
	X(gate_count, "gate_count", PACKED_INT32_ARRAY) \
	X(gates, "gates", INT) \
	X(centre, "centre", PACKED_VECTOR2_ARRAY) \
	X(face, "face", PACKED_VECTOR2_ARRAY) \
	X(radius, "radius", PACKED_FLOAT32_ARRAY) \
	X(mouth, "mouth", PACKED_BYTE_ARRAY)

// The views' boxes (`ViewBoxes`):
#define PORTAL_BOX_FIELDS(X) \
	X(count, "count", INT) \
	X(boxes, "boxes", ARRAY)

struct PortalNames {
#define PN_DECLARE(id, gd, type) StringName look_##id;
	PORTAL_LOOK_FIELDS(PN_DECLARE)
#undef PN_DECLARE
#define PN_DECLARE(id, gd, type) StringName mote_##id;
	PORTAL_MOTE_FIELDS(PN_DECLARE)
#undef PN_DECLARE
#define PN_DECLARE(id, gd, type) StringName view_##id;
	PORTAL_VIEW_FIELDS(PN_DECLARE)
#undef PN_DECLARE
#define PN_DECLARE(id, gd, type) StringName box_##id;
	PORTAL_BOX_FIELDS(PN_DECLARE)
#undef PN_DECLARE
	PortalNames() {
#define PN_INIT(id, gd, type) look_##id = StringName(gd);
		PORTAL_LOOK_FIELDS(PN_INIT)
#undef PN_INIT
#define PN_INIT(id, gd, type) mote_##id = StringName(gd);
		PORTAL_MOTE_FIELDS(PN_INIT)
#undef PN_INIT
#define PN_INIT(id, gd, type) view_##id = StringName(gd);
		PORTAL_VIEW_FIELDS(PN_INIT)
#undef PN_INIT
#define PN_INIT(id, gd, type) box_##id = StringName(gd);
		PORTAL_BOX_FIELDS(PN_INIT)
#undef PN_INIT
	}
};

PortalNames *portal_names = nullptr;

const PortalNames &pn() {
	if (portal_names == nullptr) {
		portal_names = new PortalNames();
	}
	return *portal_names;
}

// GDScript's `posmod(a, b)` on ints (the engine's Math::posmod).
inline int64_t posmodi(int64_t a, int64_t b) {
	int64_t value = a % b;
	if ((value < 0 && b > 0) || (value > 0 && b < 0)) {
		value += b;
	}
	return value;
}

// The views' boxes for one call: `ViewBoxes.intersects(rect)` (margin 0), the boxes read once.
struct Boxes {
	Rect2 box[8];
	int64_t count = 0;
	bool any = false;
	bool intersects(const Rect2 &rect) const {
		if (!any) {
			return true;
		}
		for (int64_t k = 0; k < count; k++) {
			if (box[k].has_area() && box[k].grow(0.0).intersects(rect)) {
				return true;
			}
		}
		return false;
	}
};

} // namespace

void MoteKernel::_make_portal_names() {
	pn();
}

void MoteKernel::_free_portal_names() {
	delete portal_names;
	portal_names = nullptr;
}

bool MoteKernel::configure_portals(const Dictionary &c) {
	_portals_ready = take_whole(c, "STRIDE", _p_stride) && take_number(c, "OPEN_TALL", _p_open_tall) &&
			take_number(c, "OPEN_WIDE_FROM", _p_open_wide_from) && take_number(c, "OPEN_WIDE", _p_open_wide) &&
			take_number(c, "CLOSE", _p_close) && take_number(c, "CLOSE_WIDE", _p_close_wide) &&
			take_number(c, "CLOSE_TALL", _p_close_tall) && take_number(c, "RADIUS", _p_radius) &&
			take_number(c, "HALF_TALL", _p_half_tall) && take_number(c, "HALF_WIDE", _p_half_wide) &&
			take_number(c, "GATE_PAD", _p_gate_pad) && take_whole(c, "LOOSE", _p_loose) &&
			take_number(c, "LOOSE_REACH", _p_loose_reach) && take_number(c, "LINE_STEP", _p_line_step) &&
			take_number(c, "SEEN_MARGIN", _p_seen_margin) && take_whole(c, "MOTE_STRIDE", _p_mote_stride) &&
			take_whole(c, "QUADS", _p_quads) && take_whole(c, "LOOSE_MOTES", _p_loose_motes) &&
			take_whole(c, "ROW_LIP", _p_row_lip) && take_whole(c, "ROW_LOOSE", _p_row_loose) &&
			take_whole(c, "ROW_LINE", _p_row_line) && take_whole(c, "ROW_MOUTH", _p_row_mouth) &&
			take_whole(c, "ROW_RIGHT", _p_row_right) && take_whole(c, "ROW_FLIP", _p_row_flip) &&
			take_whole(c, "KEY_SPAN", _p_key_span) && take_number(c, "SOURCE_CODE", _p_source_code) &&
			take_number(c, "KIND_CODE", _p_kind_code) && _p_stride == 16 && _p_mote_stride == 16 &&
			_p_quads > 0 && _p_loose > 0 && _p_key_span > 0 && _p_line_step > 0.0 && _p_radius > 0.0 &&
			_p_open_tall > 0.0 && _p_open_wide > 0.0 && _p_close_wide > 0.0 && _p_close_tall > 0.0;
	return _portals_ready;
}

PackedStringArray MoteKernel::check_portal_fields(Object *looks, Object *motes, Object *view, Object *boxes) const {
	PackedStringArray wrong;
	const PortalNames &k = pn();
#define PN_CHECK(object, prefix, id, gd, type)                                         \
	if (object != nullptr && object->get(k.prefix##id).get_type() != Variant::type) { \
		wrong.push_back(String("member ") + gd + " missing or not " #type);            \
	}
#define PN_LOOK(id, gd, type) PN_CHECK(looks, look_, id, gd, type)
#define PN_MOTE(id, gd, type) PN_CHECK(motes, mote_, id, gd, type)
#define PN_VIEW(id, gd, type) PN_CHECK(view, view_, id, gd, type)
#define PN_BOX(id, gd, type) PN_CHECK(boxes, box_, id, gd, type)
	PORTAL_LOOK_FIELDS(PN_LOOK)
	PORTAL_MOTE_FIELDS(PN_MOTE)
	PORTAL_VIEW_FIELDS(PN_VIEW)
	PORTAL_BOX_FIELDS(PN_BOX)
#undef PN_BOX
#undef PN_VIEW
#undef PN_MOTE
#undef PN_LOOK
#undef PN_CHECK
	return wrong;
}

int64_t MoteKernel::portal_rows(Object *looks, Object *motes, Object *view, Object *boxes, int64_t kind, int64_t from) {
	ERR_FAIL_NULL_V(looks, from);
	ERR_FAIL_NULL_V(motes, from);
	ERR_FAIL_NULL_V(view, from);
	ERR_FAIL_COND_V(!_portals_ready, from);
	const PortalNames &k = pn();
	const int64_t portals = view->get(k.view_portals);
	const int64_t gates = view->get(k.view_gates);
	Arr<PackedInt64Array> key;
	Arr<PackedInt32Array> caster, look, first_gate, gate_count;
	Arr<PackedColorArray> core;
	Arr<PackedFloat32Array> since, left, radius;
	Arr<PackedVector2Array> centre, face;
	Arr<PackedByteArray> mouth;
	key.load(view, k.view_key);
	caster.load(view, k.view_caster);
	look.load(view, k.view_look);
	first_gate.load(view, k.view_first_gate);
	gate_count.load(view, k.view_gate_count);
	core.load(view, k.view_core);
	since.load(view, k.view_since);
	left.load(view, k.view_left);
	radius.load(view, k.view_radius);
	centre.load(view, k.view_centre);
	face.load(view, k.view_face);
	mouth.load(view, k.view_mouth);
	const Array infusions = view->get(k.view_infusions);
	// The view's arrays hold `portals` and `gates` (PortalView.hold_portals, hold_gates).
	ERR_FAIL_COND_V(key.n < portals || caster.n < portals || look.n < portals || first_gate.n < portals ||
					gate_count.n < portals || core.n < portals || since.n < portals || left.n < portals ||
					infusions.size() < portals,
			from);
	ERR_FAIL_COND_V(gates < 0 || radius.n < gates || centre.n < gates || face.n < gates || mouth.n < gates, from);

	Arr<PackedFloat32Array> rows, buffer;
	Arr<PackedInt32Array> pair_caster, pair_look, pair_source;
	Arr<PackedColorArray> pair_colour;
	rows.load(looks, k.look_rows);
	pair_caster.load(looks, k.look_pair_caster);
	pair_look.load(looks, k.look_pair_look);
	pair_colour.load(looks, k.look_pair_colour);
	pair_source.load(looks, k.look_pair_source);
	buffer.load(motes, k.mote_buffer);
	const int64_t pairs = looks->get(k.look_pairs);
	int64_t gates_drawn = looks->get(k.look_gates_drawn);
	int64_t gates_unseen = looks->get(k.look_gates_unseen);
	int64_t mote_rows = motes->get(k.mote_rows);
	int64_t placed = motes->get(k.mote_motes);
	ERR_FAIL_COND_V(pairs < 0 || pair_caster.n < pairs || pair_look.n < pairs || pair_colour.n < pairs || pair_source.n < pairs, from);
	ERR_FAIL_COND_V(gates_drawn < 0 || mote_rows < 0, from);
	// The motes' rows the batch has room for (`PortalMotes._room`: its buffer's rows).
	const int64_t mote_room = buffer.n / _p_mote_stride;

	Boxes seen;
	if (boxes != nullptr) {
		const Array list = boxes->get(k.box_boxes);
		seen.count = mini(boxes->get(k.box_count), mini(list.size(), 8));
		seen.any = true;
		for (int64_t b = 0; b < seen.count; b++) {
			seen.box[b] = list[b];
		}
	}
	const bool placing = kind >= 0;
	const double source_code = _p_source_code, kind_code = _p_kind_code;

	int64_t p = from;
	for (; p < portals; p++) {
		const int64_t count = gate_count[p];
		if (count == 0) {
			continue;
		}
		const int64_t first = first_gate[p];
		// A portal whose gates are past the view's is GDScript's to find (the portals before it kept).
		if (first < 0 || first + count > gates) {
			ERR_PRINT("portal_rows: a portal's gates past the view's");
			break;
		}
		// `_pair_of`: handed back when not yet asked this frame.
		int64_t pair = -1;
		for (int64_t i = 0; i < pairs; i++) {
			if (pair_caster[i] == caster[p] && pair_look[i] == look[p]) {
				pair = i;
				break;
			}
		}
		if (pair < 0) {
			break;
		}
		// Handed back when its lenses or its motes' rows may not fit (GDScript makes room, `_fit`).
		if (rows.n < (gates_drawn + count) * _p_stride) {
			break;
		}
		const Color colour = pair_colour[pair];
		const int64_t source = pair_source[pair];
		const PackedColorArray tints = infusions[p];
		const int64_t tint_count = tints.size();
		const Color spell_core = core[p];
		// `_core_of(infusions, slot, core)`.
		auto core_of = [&](int64_t slot) -> Color {
			if (tint_count == 0) {
				return spell_core;
			}
			const Color tint = tints[posmodi(slot, tint_count)];
			return Color(tint.r, tint.g, tint.b);
		};
		// `opening(since, left)`, as a Vector2 of floats.
		const double age = since[p];
		const double ends = left[p];
		double tall_open = 1.0 - std::pow(1.0 - clampf(age / _p_open_tall, 0.0, 1.0), 2.0);
		const double kk = clampf((age - _p_open_wide_from) / _p_open_wide, 0.0, 1.0) - 1.0;
		double wide_open = 1.0 + 2.70158 * kk * kk * kk + 1.70158 * kk * kk;
		if (ends < _p_close) {
			const double narrow = clampf((_p_close - ends) / _p_close_wide, 0.0, 1.0);
			wide_open = minf(wide_open, 1.0 - narrow * narrow);
			tall_open = minf(tall_open, 1.0 - clampf((_p_close - _p_close_wide - ends) / _p_close_tall, 0.0, 1.0));
		}
		const Vector2 open(maxf(tall_open, 0.0), maxf(wide_open, 0.0));
		const int64_t portal_key = key[p] % 4096;
		Vector2 mouth_at(INFINITY, INFINITY);
		for (int64_t g = first; g < first + count; g++) {
			if (mouth[g] == 1) {
				mouth_at = centre[g];
			}
		}
		const bool has_mouth = mouth_at.is_finite();
		// A line's dots from `a` to `b` (`_line`): its length, and how many dots (0: none).
		auto line_dots = [&](const Vector2 &a, const Vector2 &b, real_t &length) -> int64_t {
			length = a.distance_to(b);
			if ((double)length < 8.0 || (double)open.y < 0.5) {
				return 0;
			}
			return (int64_t)((double)length / _p_line_step);
		};
		const int64_t turns = mini(maxi(tint_count, 1), _p_loose);
		// Gate `g`'s size, its lens's half height and width now, and whether it and its line are in a
		// view (false both for a lens too thin to draw).
		struct Gate {
			double size, tall, wide;
			bool gate_seen, line_seen;
		};
		auto gate_of = [&](int64_t g) -> Gate {
			Gate it;
			it.size = (double)radius[g] / _p_radius;
			it.tall = _p_half_tall * it.size * (double)open.x;
			it.wide = _p_half_wide * it.size * (double)open.y;
			it.gate_seen = false;
			it.line_seen = false;
			if (it.tall < 0.5) {
				return it;
			}
			const double reach = maxf(it.tall, _p_loose_reach * it.size + 2.0) + _p_seen_margin;
			const Vector2 round(reach, reach);
			const Vector2 here = centre[g];
			it.gate_seen = seen.intersects(Rect2(here - round, vmul(round, 2.0)));
			it.line_seen = mouth[g] != 1 && has_mouth &&
					seen.intersects(Rect2(mouth_at, Vector2()).expand(here).grow(_p_seen_margin));
			return it;
		};
		// The motes' rows this portal writes at most: two lips and its loose motes a gate in a view,
		// and each exit's line in one.
		if (placing) {
			int64_t need = 0;
			for (int64_t g = first; g < first + count; g++) {
				const Gate it = gate_of(g);
				if (it.gate_seen) {
					need += 2 + turns;
				}
				if (it.line_seen) {
					real_t length = 0.0;
					const int64_t dots = line_dots(mouth_at, centre[g], length);
					if (dots - 1 > 2) {
						need += (dots - 1 - 2 + _p_quads - 1) / _p_quads;
					}
				}
			}
			if (mote_rows + need > mote_room) {
				break;
			}
		}
		// `PortalMotes._row`.
		auto row = [&](double x0, double x1, double y0, double y1, const Vector2 &origin, int64_t code, int64_t row_count, const Color &tint) {
			float *w = buffer.p + mote_rows * _p_mote_stride;
			w[0] = (float)x0;
			w[1] = (float)y0;
			w[2] = 0.0f;
			w[3] = origin.x;
			w[4] = (float)x1;
			w[5] = (float)y1;
			w[6] = 0.0f;
			w[7] = origin.y;
			w[8] = (float)((double)source / source_code);
			w[9] = (float)((double)kind / kind_code);
			w[10] = (float)((double)code / 255.0);
			w[11] = (float)((double)row_count / 255.0);
			w[12] = tint.r;
			w[13] = tint.g;
			w[14] = tint.b;
			w[15] = 0.0f;
			mote_rows++;
		};
		for (int64_t n = 0; n < count; n++) {
			const int64_t g = first + n;
			const bool is_mouth = mouth[g] == 1;
			const Gate it = gate_of(g);
			const double size = it.size, tall = it.tall, wide = it.wide;
			if (tall < 0.5) {
				continue;
			}
			const Vector2 here = centre[g];
			const bool gate_seen = it.gate_seen, line_seen = it.line_seen;
			if (!gate_seen && !line_seen) {
				gates_unseen++;
				continue;
			}
			const Vector2 way = face[g];
			const Vector2 across = (double)way.length_squared() > 0.0001 ? way.normalized() : Vector2(1.0, 0.0);
			Vector2 up(-across.y, across.x);
			if ((double)up.y > 0.0) {
				up = -up;
			}
			if (gate_seen) {
				// `_write_lens`.
				const double seed = fposmodf((double)(portal_key * 13 + n * 7) * 0.618, 1.0);
				const Vector2 x_axis = vmul(across, 2.0 * (wide + _p_gate_pad));
				const Vector2 y_axis = vmul(up, 2.0 * (tall + _p_gate_pad));
				float *w = rows.p + gates_drawn * _p_stride;
				w[0] = x_axis.x;
				w[1] = y_axis.x;
				w[2] = 0.0f;
				w[3] = here.x;
				w[4] = x_axis.y;
				w[5] = y_axis.y;
				w[6] = 0.0f;
				w[7] = here.y;
				w[8] = colour.r;
				w[9] = colour.g;
				w[10] = colour.b;
				w[11] = colour.a;
				w[12] = spell_core.r;
				w[13] = spell_core.g;
				w[14] = spell_core.b;
				w[15] = (float)((is_mouth ? 0.5 : 0.0) + seed * 0.49);
				gates_drawn++;
			}
			if (!placing) {
				continue;
			}
			if (line_seen) {
				// `_line`, then `PortalMotes.line(from, step, 2, dots - 1)`.
				real_t length = 0.0;
				const int64_t dots = line_dots(mouth_at, here, length);
				if (dots > 0) {
					const Vector2 step = vmul((here - mouth_at) / length, _p_line_step);
					const Color tint = core_of(0);
					const int64_t last = dots - 1;
					int64_t at = 2;
					while (at < last) {
						const int64_t upto = mini(at + _p_quads, last);
						row(step.x, step.y, (double)at, (double)upto, mouth_at, _p_row_line, 0, tint);
						placed += upto - at;
						at = upto;
					}
				}
			}
			if (!gate_seen) {
				continue;
			}
			const double gate_key = (double)posmodi(portal_key * 97 + n * 13, _p_key_span);
			// `PortalMotes._gate_flags`.
			const bool turned = (double)Vector2(-across.y, across.x).dot(up) < 0.0;
			const int64_t flags = (is_mouth ? _p_row_mouth : 0) | (turned ? _p_row_flip : 0);
			const double angle = across.angle();
			for (int64_t side = 0; side < 2; side++) {
				// `lips`: the left (side -1, the first infusion's), then the right.
				row(angle, gate_key, tall, wide, here, _p_row_lip | (side == 1 ? _p_row_right : 0) | flags, 0, core_of(side));
				placed += _p_quads;
			}
			if ((double)open.y > 0.5) {
				for (int64_t slot = 0; slot < turns; slot++) {
					// `loose`.
					row(angle, gate_key, size, (double)slot, here, _p_row_loose | flags, turns, core_of(slot));
					placed += ceili((double)(_p_loose_motes - slot) / (double)turns);
				}
			}
		}
	}
	looks->set(k.look_gates_drawn, gates_drawn);
	looks->set(k.look_gates_unseen, gates_unseen);
	motes->set(k.mote_rows, mote_rows);
	motes->set(k.mote_motes, placed);
	return p;
}

void MoteKernel::_bind_portal_methods() {
	ClassDB::bind_method(D_METHOD("configure_portals", "config"), &MoteKernel::configure_portals);
	ClassDB::bind_method(D_METHOD("check_portal_fields", "looks", "motes", "view", "boxes"), &MoteKernel::check_portal_fields);
	ClassDB::bind_method(D_METHOD("portal_rows", "looks", "motes", "view", "boxes", "kind", "from"), &MoteKernel::portal_rows);
}
