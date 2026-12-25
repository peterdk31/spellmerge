// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// The live beams' look in native code (native/README.md; the owner, 2026-12-17: "Anything that can
// be moved into native code and yield better performance should do so"), as a method of MoteKernel
// (mote_kernel.h): `beam_rows` is the loop of `BeamLooks.step` (gameplay/feel/beam_looks.gd), each
// live beam of a frame's `BeamView` walked along its path as far as it got (its gentlest points
// dropped past LIVE_BEAM_POINTS, `_thin`), added to its look's merged shape (`BeamUnion.add` in
// gameplay/feel/beam_union.gd: its rows of the union's lists and its texels of the union's data
// image, written in place) and its motes laid into the frame's births (`BeamLooks.motes`, the births'
// dice the engine's RandomNumberGenerator), on the arrays of the look, the view, the unions and the
// births in place, for one call, calling no script meanwhile. It does what the GDScript does, to the
// bit; the GDScript stays the reference and the fallback
// (tests/gameplay/feel/test_native_beam_looks.gd runs both side by side). Drawing only: the
// simulation never reads what it writes.
//
// A beam is handed back (the call returns its index; GDScript draws that one beam and calls again
// from the next) when the pair of its spell and caster is not yet asked this frame (its union, its
// caster's ramp: a script's answers), or when its union has no room for it (`BeamUnion._grow`, in
// GDScript). A frame hands back about one beam a spell and caster.

#include "birth_rows.h"
#include "dmath.h"
#include "mote_kernel.h"
#include "packed.h"

#include <godot_cpp/classes/image.hpp>
#include <godot_cpp/classes/random_number_generator.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_color_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>

#include <algorithm>
#include <cmath>

using namespace godot;
using spellmerge::take_number;
using spellmerge::take_whole;

namespace {

// The members read and written: C++ name, GDScript member, type (one list each, so
// `check_beam_fields` sees every name used). The look (`BeamLooks`):
#define BEAM_LOOK_FIELDS(X) \
	X(numbers, "_numbers", PACKED_FLOAT64_ARRAY) \
	X(pairs, "_pairs", INT) \
	X(pair_spell, "_pair_spell", ARRAY) \
	X(pair_caster, "_pair_caster", PACKED_INT32_ARRAY) \
	X(pair_union, "_pair_union", ARRAY) \
	X(pair_ramp, "_pair_ramp", PACKED_INT32_ARRAY) \
	X(pair_tint, "_pair_tint", PACKED_COLOR_ARRAY) \
	X(pair_look, "_pair_look", PACKED_INT32_ARRAY) \
	X(pair_infusions, "_pair_infusions", ARRAY) \
	X(pair_radius, "_pair_radius", PACKED_FLOAT64_ARRAY) \
	X(pair_growth, "_pair_growth", PACKED_FLOAT64_ARRAY) \
	X(pair_size, "_pair_size", PACKED_FLOAT64_ARRAY) \
	X(pair_mix, "_pair_mix", PACKED_INT32_ARRAY) \
	X(pair_kind, "_pair_kind", PACKED_INT32_ARRAY)

// The view (`BeamView`):
#define BEAM_VIEW_FIELDS(X) \
	X(rows, "rows", INT) \
	X(stride, "stride", INT) \
	X(clock, "clock", FLOAT) \
	X(fade_share, "fade_share", FLOAT) \
	X(room, "room", FLOAT) \
	X(on, "on", PACKED_BYTE_ARRAY) \
	X(count, "count", PACKED_INT32_ARRAY) \
	X(points, "points", PACKED_VECTOR2_ARRAY) \
	X(reach, "reach", PACKED_FLOAT32_ARRAY) \
	X(caster, "caster", PACKED_INT32_ARRAY) \
	X(tag, "tag", PACKED_INT64_ARRAY) \
	X(hit_at, "hit_at", PACKED_FLOAT32_ARRAY) \
	X(life, "life", PACKED_FLOAT32_ARRAY) \
	X(span, "span", PACKED_FLOAT32_ARRAY) \
	X(spell, "spell", ARRAY)

// A union (`BeamUnion`):
#define BEAM_UNION_FIELDS(X) \
	X(image, "_image", OBJECT) \
	X(beams, "beams", INT) \
	X(segments, "segments", INT) \
	X(points_used, "_points_used", INT) \
	X(beam_room, "_beam_room", INT) \
	X(segment_room, "_segment_room", INT) \
	X(starts, "starts", PACKED_VECTOR2_ARRAY) \
	X(ends, "ends", PACKED_VECTOR2_ARRAY) \
	X(lengths, "lengths", PACKED_FLOAT32_ARRAY) \
	X(fades, "fades", PACKED_FLOAT32_ARRAY) \
	X(swells, "swells", PACKED_FLOAT32_ARRAY) \
	X(widths, "widths", PACKED_FLOAT32_ARRAY) \
	X(cores, "cores", PACKED_COLOR_ARRAY) \
	X(players, "players", PACKED_INT32_ARRAY) \
	X(looks, "looks", PACKED_INT32_ARRAY) \
	X(glows, "glows", PACKED_FLOAT32_ARRAY) \
	X(infusions, "infusions", ARRAY) \
	X(first_segments, "first_segments", PACKED_INT32_ARRAY) \
	X(segment_counts, "segment_counts", PACKED_INT32_ARRAY) \
	X(path_points, "path_points", PACKED_VECTOR3_ARRAY) \
	X(first_points, "first_points", PACKED_INT32_ARRAY) \
	X(point_counts, "point_counts", PACKED_INT32_ARRAY)

// The births (`Births`):
#define BEAM_BIRTH_FIELDS(X) \
	X(rows, "rows", PACKED_FLOAT32_ARRAY) \
	X(count, "count", INT) \
	X(dropped, "dropped", INT) \
	X(rng, "_rng", OBJECT)

struct BeamNames {
#define BN_DECLARE(id, gd, type) StringName look_##id;
	BEAM_LOOK_FIELDS(BN_DECLARE)
#undef BN_DECLARE
#define BN_DECLARE(id, gd, type) StringName view_##id;
	BEAM_VIEW_FIELDS(BN_DECLARE)
#undef BN_DECLARE
#define BN_DECLARE(id, gd, type) StringName union_##id;
	BEAM_UNION_FIELDS(BN_DECLARE)
#undef BN_DECLARE
#define BN_DECLARE(id, gd, type) StringName birth_##id;
	BEAM_BIRTH_FIELDS(BN_DECLARE)
#undef BN_DECLARE
	BeamNames() {
#define BN_INIT(id, gd, type) look_##id = StringName(gd);
		BEAM_LOOK_FIELDS(BN_INIT)
#undef BN_INIT
#define BN_INIT(id, gd, type) view_##id = StringName(gd);
		BEAM_VIEW_FIELDS(BN_INIT)
#undef BN_INIT
#define BN_INIT(id, gd, type) union_##id = StringName(gd);
		BEAM_UNION_FIELDS(BN_INIT)
#undef BN_INIT
#define BN_INIT(id, gd, type) birth_##id = StringName(gd);
		BEAM_BIRTH_FIELDS(BN_INIT)
#undef BN_INIT
	}
};

BeamNames *beam_names = nullptr;

const BeamNames &bn() {
	if (beam_names == nullptr) {
		beam_names = new BeamNames();
	}
	return *beam_names;
}

// The most unions one call draws into (a card with a look shader of its own is a union): a beam of
// one more is handed back.
constexpr int64_t UNIONS_MOST = 8;

// A union's lists and data image, read once in a call (`BeamUnion`).
struct UnionRows {
	Object *object = nullptr;
	float *texels = nullptr;
	int64_t width = 0, height = 0;
	int64_t beams = 0, segments = 0, points_used = 0, beam_room = 0, segment_room = 0;
	Arr<PackedVector2Array> starts, ends;
	Arr<PackedFloat32Array> lengths, fades, swells, widths, glows;
	Arr<PackedColorArray> cores;
	Arr<PackedInt32Array> players, looks, first_segments, segment_counts, first_points, point_counts;
	Arr<PackedVector3Array> path_points;
	// (A Variant, not an Array: an Array made empty allocates, and a call holds eight of these.)
	Variant infusions;
	int64_t infusion_room = 0;
	Ref<Image> image;

	// False (logged) when a list is shorter than its room or the image is not the union's layout.
	bool load(Object *u, int64_t row) {
		const BeamNames &k = bn();
		object = u;
		image = Ref<Image>(Object::cast_to<Image>((Object *)u->get(k.union_image)));
		ERR_FAIL_COND_V_MSG(image.is_null(), false, "MoteKernel.beam_rows: a union has no image");
		beams = u->get(k.union_beams);
		segments = u->get(k.union_segments);
		points_used = u->get(k.union_points_used);
		beam_room = u->get(k.union_beam_room);
		segment_room = u->get(k.union_segment_room);
		starts.load(u, k.union_starts);
		ends.load(u, k.union_ends);
		lengths.load(u, k.union_lengths);
		fades.load(u, k.union_fades);
		swells.load(u, k.union_swells);
		widths.load(u, k.union_widths);
		glows.load(u, k.union_glows);
		cores.load(u, k.union_cores);
		players.load(u, k.union_players);
		looks.load(u, k.union_looks);
		first_segments.load(u, k.union_first_segments);
		segment_counts.load(u, k.union_segment_counts);
		first_points.load(u, k.union_first_points);
		point_counts.load(u, k.union_point_counts);
		path_points.load(u, k.union_path_points);
		infusions = u->get(k.union_infusions);
		infusion_room = infusions.get_type() == Variant::ARRAY ? ((Array)infusions).size() : 0;
		const int64_t n = beam_room;
		ERR_FAIL_COND_V_MSG(starts.n < n || ends.n < n || lengths.n < n || fades.n < n || swells.n < n || widths.n < n ||
						glows.n < n || cores.n < n || players.n < n || looks.n < n || first_segments.n < n ||
						segment_counts.n < n || first_points.n < n || point_counts.n < n || infusion_room < n,
				false, "MoteKernel.beam_rows: a union's lists are shorter than its room");
		ERR_FAIL_COND_V_MSG(beams < 0 || beams > beam_room || segments < 0 || segments > segment_room ||
						points_used < 0 || points_used > path_points.n,
				false, "MoteKernel.beam_rows: a union's counts are past its room");
		width = image->get_width();
		height = image->get_height();
		ERR_FAIL_COND_V_MSG(image->get_format() != Image::FORMAT_RGBAF || width != row || row <= 0 ||
						height * row < beam_room * row + segment_room * 4,
				false, "MoteKernel.beam_rows: a union's image is not its layout");
		texels = reinterpret_cast<float *>(image->ptrw());
		return texels != nullptr;
	}

	// `Image.set_pixel(x, y, Color(r, g, b, a))` on the union's float image.
	inline void put(int64_t x, int64_t y, float r, float g, float b, float a) {
		float *t = texels + (y * width + x) * 4;
		t[0] = r;
		t[1] = g;
		t[2] = b;
		t[3] = a;
	}

	void store() const {
		const BeamNames &k = bn();
		object->set(k.union_beams, beams);
		object->set(k.union_segments, segments);
		object->set(k.union_points_used, points_used);
	}
};

// `BeamUnion.pieces_of(from, to)`: none longer than `most`.
inline int64_t pieces_of(const Vector3 &from, const Vector3 &to, double most) {
	return maxi(ceili((double)Vector2(from.x, from.y).distance_to(Vector2(to.x, to.y)) / most), 1);
}

} // namespace

void MoteKernel::_make_beam_names() {
	bn();
}

void MoteKernel::_free_beam_names() {
	delete beam_names;
	beam_names = nullptr;
}

bool MoteKernel::configure_beams(const Dictionary &c) {
	BeamNumbers &b = _b;
	b.ready = take_whole(c, "POINTS", b.points) && take_number(c, "WIDTH", b.width) &&
			take_number(c, "SPLASH_RATE", b.splash_rate) && take_number(c, "SPLASH_FADE", b.splash_fade) &&
			take_number(c, "PARTICLE_RATE", b.particle_rate) && take_whole(c, "PARTICLES_MOST", b.particles_most) &&
			take_whole(c, "EMITTING_MASK", b.emitting_mask) && take_number(c, "HOLD_LIFETIME", b.hold_lifetime) &&
			take_whole(c, "N_FLARE", b.n_flare) && take_whole(c, "N_SECONDS", b.n_seconds) &&
			take_whole(c, "N_FLARE_SHARE", b.n_flare_share) && take_whole(c, "N_FLICKER_DEPTH", b.n_flicker_depth) &&
			take_whole(c, "N_FLICKER_RATE", b.n_flicker_rate) && take_whole(c, "N_ALPHA", b.n_alpha) &&
			take_whole(c, "NUMBERS", b.numbers) &&
			take_whole(c, "ROW", b.row) && take_whole(c, "B_ENDS", b.b_ends) && take_whole(c, "B_SHAPE", b.b_shape) &&
			take_whole(c, "B_CORE", b.b_core) && take_whole(c, "B_LOOK", b.b_look) && take_whole(c, "B_KIND", b.b_kind) &&
			take_whole(c, "B_INFUSIONS", b.b_infusions) && take_whole(c, "INFUSIONS_MOST", b.infusions_most) &&
			take_whole(c, "SEG_TEXELS", b.seg_texels) && take_whole(c, "SEGS_A_ROW", b.segs_a_row) &&
			take_whole(c, "S_ENDS", b.s_ends) && take_whole(c, "S_SHAPE", b.s_shape) && take_whole(c, "S_WHO", b.s_who) &&
			take_whole(c, "S_WIDTH", b.s_width) && take_number(c, "SOFT", b.soft) && take_number(c, "FADE_GIVES", b.fade_gives) &&
			take_number(c, "PIECE_MOST", b.piece_most) && take_whole(c, "F_FIRST", b.f_first) && take_whole(c, "F_LAST", b.f_last) &&
			take_whole(c, "F_CUT_BEFORE", b.f_cut_before) && take_whole(c, "F_CUT_AFTER", b.f_cut_after) &&
			take_whole(c, "LOOK_CHANNEL_BITS", b.look_channel_bits) && b.births.take(c);
	// The numbers' indices within their list; a path of two points at least; every texel within a row
	// (a piece's four, SEG_TEXELS of them, SEGS_A_ROW to a row); a whole number of channel bits.
	const int64_t indices[] = { b.n_flare, b.n_seconds, b.n_flare_share, b.n_flicker_depth, b.n_flicker_rate, b.n_alpha };
	for (const int64_t at : indices) {
		b.ready = b.ready && at >= 0 && at < b.numbers;
	}
	const int64_t texels[] = { b.b_ends, b.b_shape, b.b_core, b.b_look, b.b_kind, b.b_infusions + b.infusions_most - 1 };
	for (const int64_t at : texels) {
		b.ready = b.ready && at >= 0 && at < b.row;
	}
	const int64_t piece[] = { b.s_ends, b.s_shape, b.s_who, b.s_width };
	for (const int64_t at : piece) {
		b.ready = b.ready && at >= 0 && at < b.seg_texels;
	}
	b.ready = b.ready && b.points >= 2 && b.seg_texels == 4 && b.segs_a_row * b.seg_texels == b.row &&
			b.piece_most > 0.0 && b.fade_gives > 0.0 && b.infusions_most >= 0 && b.look_channel_bits > 0 &&
			b.look_channel_bits < 21;
	if (b.ready) {
		_b_path.resize(b.points);
	}
	return b.ready;
}

PackedStringArray MoteKernel::check_beam_fields(Object *looks, Object *view, Object *union_, Object *births) const {
	PackedStringArray wrong;
	const BeamNames &k = bn();
#define BN_CHECK(object, prefix, id, gd, type)                                         \
	if (object != nullptr && object->get(k.prefix##id).get_type() != Variant::type) { \
		wrong.push_back(String("member ") + gd + " missing or not " #type);            \
	}
#define BN_LOOK(id, gd, type) BN_CHECK(looks, look_, id, gd, type)
#define BN_VIEW(id, gd, type) BN_CHECK(view, view_, id, gd, type)
#define BN_UNION(id, gd, type) BN_CHECK(union_, union_, id, gd, type)
#define BN_BIRTH(id, gd, type) BN_CHECK(births, birth_, id, gd, type)
	BEAM_LOOK_FIELDS(BN_LOOK)
	BEAM_VIEW_FIELDS(BN_VIEW)
	BEAM_UNION_FIELDS(BN_UNION)
	BEAM_BIRTH_FIELDS(BN_BIRTH)
#undef BN_BIRTH
#undef BN_UNION
#undef BN_VIEW
#undef BN_LOOK
#undef BN_CHECK
	if (union_ != nullptr && Object::cast_to<Image>((Object *)union_->get(k.union_image)) == nullptr) {
		wrong.push_back("member _image not an Image");
	}
	if (births != nullptr && Object::cast_to<RandomNumberGenerator>((Object *)births->get(k.birth_rng)) == nullptr) {
		wrong.push_back("member _rng not a RandomNumberGenerator");
	}
	return wrong;
}

void MoteKernel::_thin_beam(const Vector2 *points, int64_t all) {
	// `BeamLooks._thin`: the turns kept in single precision, as its PackedFloat32Arrays keep them.
	if ((int64_t)_b_thin_keep.size() < all) {
		_b_thin_keep.resize(all);
		_b_thin_turn.resize(all);
	}
	_b_thin_sorted.resize(all - 2);
	Vector2 prev = points[0];
	Vector2 here = points[1];
	for (int64_t n = 1; n < all - 1; n++) {
		const Vector2 next = points[n + 1];
		const Vector2 into = here - prev;
		const Vector2 out = next - here;
		double turn = into.is_zero_approx() || out.is_zero_approx() ? 0.0 : std::fabs((double)into.angle_to(out));
		// A turn at a point past the world (no number) is none, so the sort is whole.
		if (!std::isfinite(turn)) {
			turn = 0.0;
		}
		_b_thin_turn[n] = (float)turn;
		_b_thin_sorted[n - 1] = (float)turn;
		prev = here;
		here = next;
	}
	std::sort(_b_thin_sorted.begin(), _b_thin_sorted.end());
	const int64_t room = _b.points - 2;
	const double least = (double)_b_thin_sorted[all - 2 - room];
	int64_t above = 0;
	for (int64_t n = 1; n < all - 1; n++) {
		if ((double)_b_thin_turn[n] > least) {
			above += 1;
		}
	}
	int64_t equal_room = room - above;
	_b_thin_keep[0] = 1;
	_b_thin_keep[all - 1] = 1;
	for (int64_t n = 1; n < all - 1; n++) {
		bool keep = (double)_b_thin_turn[n] > least;
		if (!keep && (double)_b_thin_turn[n] == least && equal_room > 0) {
			keep = true;
			equal_room -= 1;
		}
		_b_thin_keep[n] = keep ? 1 : 0;
	}
}

int64_t MoteKernel::beam_rows(Object *looks, Object *view, Object *births, int64_t from, double real_delta) {
	ERR_FAIL_NULL_V(looks, from);
	ERR_FAIL_NULL_V(view, from);
	ERR_FAIL_COND_V(!_b.ready, from);
	const BeamNumbers &cfg = _b;
	const BeamNames &k = bn();
	const int64_t rows = view->get(k.view_rows);
	const int64_t stride = view->get(k.view_stride);
	const double clock = view->get(k.view_clock);
	const double fade_share = view->get(k.view_fade_share);
	const double room = view->get(k.view_room);
	Arr<PackedByteArray> on;
	Arr<PackedInt32Array> count, caster;
	Arr<PackedVector2Array> points;
	Arr<PackedFloat32Array> reach, hit_at, life, span;
	Arr<PackedInt64Array> tag;
	on.load(view, k.view_on);
	count.load(view, k.view_count);
	caster.load(view, k.view_caster);
	points.load(view, k.view_points);
	reach.load(view, k.view_reach);
	hit_at.load(view, k.view_hit_at);
	life.load(view, k.view_life);
	span.load(view, k.view_span);
	tag.load(view, k.view_tag);
	const Array spell = view->get(k.view_spell);
	// The view's columns hold `rows` (BeamView.hold); one that does not is GDScript's to find.
	ERR_FAIL_COND_V(stride < 0 || on.n < rows || count.n < rows || caster.n < rows || reach.n < rows ||
					hit_at.n < rows || life.n < rows || span.n < rows || tag.n < rows || spell.size() < rows ||
					points.n < rows * stride,
			from);

	Arr<PackedFloat64Array> numbers, pair_radius, pair_growth, pair_size;
	Arr<PackedInt32Array> pair_caster, pair_ramp, pair_look, pair_mix, pair_kind;
	Arr<PackedColorArray> pair_tint;
	numbers.load(looks, k.look_numbers);
	pair_radius.load(looks, k.look_pair_radius);
	pair_growth.load(looks, k.look_pair_growth);
	pair_size.load(looks, k.look_pair_size);
	pair_caster.load(looks, k.look_pair_caster);
	pair_ramp.load(looks, k.look_pair_ramp);
	pair_look.load(looks, k.look_pair_look);
	pair_mix.load(looks, k.look_pair_mix);
	pair_kind.load(looks, k.look_pair_kind);
	pair_tint.load(looks, k.look_pair_tint);
	const Array pair_spell = looks->get(k.look_pair_spell);
	const Array pair_union = looks->get(k.look_pair_union);
	const Array pair_infusions = looks->get(k.look_pair_infusions);
	const int64_t pairs = looks->get(k.look_pairs);
	ERR_FAIL_COND_V(numbers.n < cfg.numbers, from);
	// The pairs' lists are as long as each other and hold `pairs`.
	ERR_FAIL_COND_V(pairs < 0 || pair_caster.n < pairs || pair_radius.n < pairs || pair_growth.n < pairs || pair_size.n < pairs ||
					pair_ramp.n < pairs || pair_look.n < pairs || pair_mix.n < pairs || pair_kind.n < pairs ||
					pair_tint.n < pairs || pair_spell.size() < pairs || pair_union.size() < pairs ||
					pair_infusions.size() < pairs,
			from);
	const double flare_by = numbers[cfg.n_flare];
	const double seconds = numbers[cfg.n_seconds];
	const double flare_share = numbers[cfg.n_flare_share];
	const double flicker_depth = numbers[cfg.n_flicker_depth];
	const double flicker_rate = numbers[cfg.n_flicker_rate];
	const double glow = numbers[cfg.n_alpha];

	// Each pair's spell, and which of this call's unions it draws into (-1: not read yet).
	_b_pair_spell.resize(pairs);
	_b_pair_union.resize(pairs);
	for (int64_t p = 0; p < pairs; p++) {
		_b_pair_spell[p] = pair_spell[p];
		_b_pair_union[p] = -1;
	}
	UnionRows unions[UNIONS_MOST];
	int64_t union_count = 0;

	Arr<PackedFloat32Array> birth_rows;
	int64_t birth_count = 0, dropped = 0;
	RandomNumberGenerator *rng = nullptr;
	if (births != nullptr) {
		birth_rows.load(births, k.birth_rows);
		birth_count = births->get(k.birth_count);
		dropped = births->get(k.birth_dropped);
		rng = Object::cast_to<RandomNumberGenerator>((Object *)births->get(k.birth_rng));
		ERR_FAIL_NULL_V(rng, from);
		ERR_FAIL_COND_V(birth_rows.n < cfg.births.most * cfg.births.stride, from);
	}
	Vector3 *path = _b_path.data();
	const int64_t channel_mask = ((int64_t)1 << cfg.look_channel_bits) - 1;

	int64_t r = from;
	for (; r < rows; r++) {
		if (on[r] == 0) {
			continue;
		}
		const int64_t all = count[r];
		const int64_t first = r * stride;
		const int64_t shown = mini(all, cfg.points);
		const bool thin = all > cfg.points;
		const double reach_r = (double)reach[r];
		// (A row past the view's points is GDScript's to find: handed back.)
		if (all > stride) {
			break;
		}
		const Vector2 origin = shown > 0 ? points[first] : Vector2(INFINITY, INFINITY);
		if (reach_r <= 0.0 || shown < 2 || !origin.is_finite()) {
			continue;
		}
		// Its pair: handed back when its union and ramp are not yet asked this frame.
		const Object *its_spell = spell[r];
		const int64_t its_caster = caster[r];
		int64_t pair = -1;
		for (int64_t p = 0; p < pairs; p++) {
			if (_b_pair_spell[p] == its_spell && pair_caster[p] == its_caster) {
				pair = p;
				break;
			}
		}
		if (pair < 0) {
			break;
		}
		if (thin) {
			_thin_beam(points.p + first, all);
		}
		// `_one`'s walk: whole pieces, then the last one cut short.
		double walked = 0.0;
		Vector2 prev = origin;
		int64_t used = 1;
		Vector2 end_at = origin;
		path[0] = Vector3(origin.x, origin.y, 0.0f);
		for (int64_t n = 1; n < all; n++) {
			if (used == cfg.points) {
				break;
			}
			if (thin && _b_thin_keep[n] == 0) {
				continue;
			}
			const Vector2 point = points[first + n];
			const double piece = (double)prev.distance_to(point);
			if (walked + piece >= reach_r) {
				end_at = prev.move_toward(point, (real_t)(reach_r - walked));
				walked = reach_r;
				path[used] = Vector3(end_at.x, end_at.y, (real_t)walked);
				used += 1;
				break;
			}
			walked += piece;
			path[used] = Vector3(point.x, point.y, (real_t)walked);
			end_at = point;
			used += 1;
			prev = point;
		}
		// Its union, read the first time this call; handed back when it has no room for the beam.
		int64_t slot = _b_pair_union[pair];
		if (slot < 0) {
			Object *u = pair_union[pair];
			// (No union, or one that cannot be read: GDScript's to find, handed back.)
			if (u == nullptr) {
				break;
			}
			for (int64_t s = 0; s < union_count; s++) {
				if (unions[s].object == u) {
					slot = s;
					break;
				}
			}
			if (slot < 0) {
				if (union_count == UNIONS_MOST) {
					break;
				}
				if (!unions[union_count].load(u, cfg.row)) {
					break;
				}
				slot = union_count;
				union_count += 1;
			}
			_b_pair_union[pair] = slot;
		}
		UnionRows &un = unions[slot];
		int64_t pieces = 0;
		for (int64_t n = 0; n < used - 1; n++) {
			pieces += pieces_of(path[n], path[n + 1], cfg.piece_most);
		}
		if (un.beams >= un.beam_room || un.segments + pieces > un.segment_room || un.points_used + used > un.path_points.n) {
			break;
		}
		const Vector3 before = path[used - 2];
		const Vector2 end_dir = Vector2(before.x, before.y).direction_to(end_at);
		const double since = clock - (double)hit_at[r];
		// `Carrier.fade_of`.
		const double share_r = fade_share;
		const double left_r = (double)life[r];
		const double span_r = (double)span[r];
		const double fade = share_r <= 0.0 || span_r <= 0.0 || span_r >= cfg.hold_lifetime ? 1.0 : clampf(left_r / (share_r * span_r), 0.0, 1.0);
		const double flare = 1.0 + flare_by * maxf(1.0 - since / maxf(seconds * flare_share, 0.001), 0.0);
		const double flicker = 1.0 - flicker_depth * (double)((int64_t)(since * flicker_rate) % 2);
		// `BeamView.growth`: `CarrierBeam.width_of` over its carrier's width.
		const double radius = pair_radius[pair];
		double grown = 1.0;
		if (radius > 0.0) {
			double width = radius * 0.5;
			const double growth = pair_growth[pair];
			if (growth > 1.0) {
				width = minf(width * dmath::pow(growth, span_r - left_r), maxf(room, width));
			}
			grown = width / (radius * 0.5);
		}
		// Times its size (`BeamView.size`): its look at rest scaled across by it (the union's size).
		grown *= pair_size[pair];
		const double swell = maxf(fade, 0.35) * flare * flicker;
		const Color tint = pair_tint[pair];
		const Color core(tint.r, tint.g, tint.b, 1.0f);
		const int64_t ramp = pair_ramp[pair];
		const int64_t look = pair_look[pair];
		const int64_t mix = pair_mix[pair];
		const int64_t kind = pair_kind[pair];
		const double beam_width = cfg.width * grown;
		const PackedColorArray infusions = pair_infusions[pair];

		// `BeamUnion.add`.
		const int64_t b = un.beams;
		un.beams += 1;
		const int64_t told = mini(infusions.size(), cfg.infusions_most);
		un.starts[b] = origin;
		un.ends[b] = end_at;
		un.lengths[b] = (float)walked;
		un.fades[b] = (float)fade;
		un.swells[b] = (float)swell;
		un.widths[b] = (float)beam_width;
		un.cores[b] = core;
		un.players[b] = (int32_t)ramp;
		un.looks[b] = (int32_t)look;
		un.glows[b] = (float)glow;
		Array infusion_rows = un.infusions;
		infusion_rows[b] = infusions;
		un.first_segments[b] = (int32_t)un.segments;
		un.segment_counts[b] = (int32_t)pieces;
		un.first_points[b] = (int32_t)un.points_used;
		un.point_counts[b] = (int32_t)used;
		for (int64_t n = 0; n < used; n++) {
			un.path_points[un.points_used + n] = path[n];
		}
		un.points_used += used;
		un.put(cfg.b_ends, b, origin.x, origin.y, end_at.x, end_at.y);
		un.put(cfg.b_shape, b, (float)walked, (float)fade, (float)swell, (float)beam_width);
		un.put(cfg.b_core, b, core.r, core.g, core.b, (float)(double)ramp);
		const int64_t bits = cfg.look_channel_bits;
		un.put(cfg.b_look, b, (float)(double)(look & channel_mask), (float)(double)((look >> bits) & channel_mask),
				(float)(double)((look >> (2 * bits)) & channel_mask), (float)glow);
		un.put(cfg.b_kind, b, (float)(double)told, (float)(double)mix, (float)(double)kind, 0.0f);
		for (int64_t n = 0; n < told; n++) {
			const Color infusion = infusions[n];
			un.put(cfg.b_infusions + n, b, infusion.r, infusion.g, infusion.b, infusion.a);
		}
		const int64_t first_piece = un.segments;
		const int64_t last_piece = un.segments + pieces - 1;
		const double give = -cfg.soft * std::log(clampf(fade / cfg.fade_gives, 0.001, 1.0));
		for (int64_t n = 0; n < used - 1; n++) {
			const Vector3 from_at = path[n];
			const Vector3 to_at = path[n + 1];
			const int64_t cuts = pieces_of(from_at, to_at, cfg.piece_most);
			for (int64_t c = 0; c < cuts; c++) {
				const Vector3 a = from_at.lerp(to_at, (real_t)((double)c / (double)cuts));
				const Vector3 z = from_at.lerp(to_at, (real_t)((double)(c + 1) / (double)cuts));
				const int64_t s = un.segments;
				un.segments += 1;
				const int64_t flags = (s == first_piece ? cfg.f_first : 0) | (s == last_piece ? cfg.f_last : 0) |
						(c > 0 ? cfg.f_cut_before : 0) | (c < cuts - 1 ? cfg.f_cut_after : 0);
				const int64_t x = (s % cfg.segs_a_row) * cfg.seg_texels;
				const int64_t y = un.beam_room + s / cfg.segs_a_row;
				un.put(x + cfg.s_ends, y, a.x, a.y, z.x, z.y);
				un.put(x + cfg.s_shape, y, a.z, (float)walked, (float)swell, (float)give);
				un.put(x + cfg.s_who, y, (float)(double)b, (float)(double)flags, (float)(double)mix, (float)(double)kind);
				un.put(x + cfg.s_width, y, (float)beam_width, (float)glow, (float)fade, (float)grown);
			}
		}

		// `BeamLooks.motes`.
		if (rng == nullptr || real_delta <= 0.0) {
			continue;
		}
		const int64_t tag_r = tag[r];
		bool full = false;
		if (fade > cfg.splash_fade) {
			const int64_t splashes = births_roll(rng, cfg.splash_rate * real_delta);
			for (int64_t n = 0; n < splashes; n++) {
				if (!cfg.births.add(birth_rows.p, birth_count, dropped, end_at, -end_dir, 0, ramp, look, core, tag_r)) {
					full = true;
					break;
				}
			}
		}
		if (full) {
			continue;
		}
		const int64_t emitting = look & cfg.emitting_mask;
		const int64_t kinds = __builtin_popcountll((unsigned long long)emitting);
		if (kinds == 0 || walked <= 0.0) {
			continue;
		}
		const int64_t motes = births_roll(rng, (double)mini(4 + 2 * kinds, cfg.particles_most) * cfg.particle_rate * real_delta);
		for (int64_t m = 0; m < motes; m++) {
			const double along = walked * rng->randf();
			int64_t at = 1;
			while (at < used - 1 && (double)path[at].z < along) {
				at += 1;
			}
			const Vector2 a(path[at - 1].x, path[at - 1].y);
			const Vector2 z(path[at].x, path[at].y);
			const double piece_span = (double)path[at].z - (double)path[at - 1].z;
			const Vector2 place = piece_span > 0.0 ? a.lerp(z, (real_t)clampf((along - (double)path[at - 1].z) / piece_span, 0.0, 1.0)) : a;
			const Vector2 way = a.direction_to(z);
			const Vector2 out = vmul(Vector2(-way.y, way.x), rng->randf() < 0.5 ? 1.0 : -1.0);
			// `Births.emitting_layer`: one of its emitting kinds at random.
			int64_t layer = 0;
			int64_t pick = rng->randi_range(0, kinds - 1);
			int64_t bits_left = emitting;
			int64_t kind_at = 1;
			while (bits_left != 0) {
				if ((bits_left & 1) != 0) {
					if (pick == 0) {
						layer = kind_at;
						break;
					}
					pick -= 1;
				}
				bits_left >>= 1;
				kind_at += 1;
			}
			if (!cfg.births.add(birth_rows.p, birth_count, dropped, place, out, layer, ramp, look, core, tag_r)) {
				break;
			}
		}
	}
	for (int64_t s = 0; s < union_count; s++) {
		unions[s].store();
	}
	if (births != nullptr) {
		births->set(k.birth_count, birth_count);
		births->set(k.birth_dropped, dropped);
	}
	return r;
}

void MoteKernel::_bind_beam_methods() {
	ClassDB::bind_method(D_METHOD("configure_beams", "config"), &MoteKernel::configure_beams);
	ClassDB::bind_method(D_METHOD("check_beam_fields", "looks", "view", "union", "births"), &MoteKernel::check_beam_fields);
	ClassDB::bind_method(D_METHOD("beam_rows", "looks", "view", "births", "from", "real_delta"), &MoteKernel::beam_rows);
}
