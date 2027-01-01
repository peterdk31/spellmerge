// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// Two questions of every shot in the air, asked while a staff's triggers fill it (the owner's chains
// of triggers, 2027-01-01), line by line, to the bit:
//
// - `ShotKernel.shots_in_wedge`: the shots a swing's or a pulse's guard meets
//   (`ProjectileGuards._gd_shots_in_wedge`), into `slots` in slot order.
// - `ShotKernel.trail_ways`: the floor the shots the trail pass handed back passed over with their
//   spells' elements (`SpellStrikes._trail_shot`), but for those a cell on their way lends an
//   element they have not (`FloorLends.crossed`). Nearly every shot takes none.
//
// Both read the manager's arrays in place, write nothing of its and refuse (-2) when an array is
// not as they expect: GDScript answers then. tests/core/test_native_births.gd and test_native_trail_ways.gd compare the two.

#include "dmath.h"
#include "packed.h"
#include "shot_kernel.h"

#include <algorithm>
#include <vector>

#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/rect2.hpp>

namespace {

using namespace godot;

#define ASK_ARRAYS(X) \
	X(alive, "_alive", PackedByteArray) \
	X(team, "_team", PackedInt32Array) \
	X(layers, "_layers", PackedInt32Array) \
	X(actor, "_actor", PackedInt32Array) \
	X(radius, "_radius", PackedFloat32Array) \
	X(state, "_state", PackedByteArray) \
	X(pos, "_pos", PackedVector2Array) \
	X(prev, "_prev", PackedVector2Array) \
	X(vel, "_vel", PackedVector2Array) \
	X(tag, "_tag", PackedInt64Array) \
	X(seq, "_seq", PackedInt64Array) \
	X(trail_out, "_trail_out", PackedInt32Array)

enum AskSlot {
#define AN_SLOT(id, gd, type) AK_##id,
	ASK_ARRAYS(AN_SLOT)
#undef AN_SLOT
	AK_SLOTS,
};

struct AskNames {
#define AN_DECLARE(id, gd, type) StringName id = StringName(gd);
	ASK_ARRAYS(AN_DECLARE)
#undef AN_DECLARE
	StringName bind_stamp = StringName("_bind_stamp");
	StringName high = StringName("_high");
	// A floor's lends (`FloorLends`), and a compiled spell's hit and its elements.
	StringName origin = StringName("origin");
	StringName columns = StringName("columns");
	StringName rows = StringName("rows");
	StringName cells = StringName("cells");
	StringName elements = StringName("elements");
	StringName open = StringName("open");
	StringName bounds = StringName("bounds");
	StringName hit = StringName("hit");
	StringName element_ids = StringName("element_ids");
};

AskNames *ask_names = nullptr;

const AskNames &anames() {
	if (ask_names == nullptr) {
		ask_names = new AskNames();
	}
	return *ask_names;
}

// ProjectileManager's S_STUCK, S_FROZEN, S_HELD and GUARD_PATH_SAMPLES and WAYS_ROW_BITS, CoverLayout.CELL and SpellRuntime's
// PASS_SPACING and PASS_MOST (checked
// by `asks_check`); what a question answers when it refuses.
constexpr int64_t AN_S_STUCK = 5;
constexpr int64_t AN_S_FROZEN = 9;
constexpr int64_t AN_S_HELD = 2;
constexpr int64_t AN_GUARD_PATH_SAMPLES = 16;
constexpr double AN_COVER_CELL = 16.0;
constexpr double AN_PASS_SPACING = 16.0;
constexpr int64_t AN_PASS_MOST = 64;
constexpr int64_t WAYS_ROW_BITS = 32;
constexpr int64_t ASK_REFUSED = -2;

// GDScript's `angle_difference` (the engine's Math::angle_difference).
double angle_difference(double from, double to) {
	const double difference = std::fmod(to - from, dmath::TAU);
	return std::fmod(2.0 * difference, dmath::TAU) - difference;
}

// `ProjectileGuards._guard_samples_on`.
int64_t guard_samples_on(const Vector2 &a, const Vector2 &b, double radius) {
	const double step = (double)a.distance_to(b);
	const double width = maxf(radius * 2.0, 1.0);
	return step <= width ? 1 : mini(ceili(step / width), AN_GUARD_PATH_SAMPLES);
}

// A floor's lends, read once a call.
struct Lends {
	Arr<PackedByteArray> cells;
	std::vector<Variant> elements;
	Vector2 origin;
	Rect2 bounds;
	int64_t columns = 0, rows = 0;

	// Whether the way from `a` to `b` meets a cell that lends an element not in `carried` (the cells
	// `FloorLends.crossed` reads, in its order, until the first): a shot takes none it has.
	bool gives(const Vector2 &a, const Vector2 &b, const std::vector<Variant> &carried) {
		if (!(a.is_finite() && b.is_finite())) {
			return false;
		}
		const Vector2 end = bounds.position + bounds.size;
		if (MAX(a.x, b.x) < bounds.position.x || MAX(a.y, b.y) < bounds.position.y || MIN(a.x, b.x) >= end.x || MIN(a.y, b.y) >= end.y) {
			return false;
		}
		const double size = AN_COVER_CELL;
		int64_t x = floori(((double)a.x - (double)origin.x) / size);
		int64_t y = floori(((double)a.y - (double)origin.y) / size);
		const int64_t last_x = floori(((double)b.x - (double)origin.x) / size);
		const int64_t last_y = floori(((double)b.y - (double)origin.y) / size);
		const Vector2 way = b - a;
		const int64_t step_x = last_x > x ? 1 : (last_x < x ? -1 : 0);
		const int64_t step_y = last_y > y ? 1 : (last_y < y ? -1 : 0);
		const double each_x = step_x != 0 ? size / std::fabs((double)way.x) : INFINITY;
		const double each_y = step_y != 0 ? size / std::fabs((double)way.y) : INFINITY;
		double next_x = step_x != 0 ? ((double)origin.x + (double)(x + (step_x > 0 ? 1 : 0)) * size - (double)a.x) / (double)way.x : INFINITY;
		double next_y = step_y != 0 ? ((double)origin.y + (double)(y + (step_y > 0 ? 1 : 0)) * size - (double)a.y) / (double)way.y : INFINITY;
		int64_t left = std::abs(last_x - x) + std::abs(last_y - y);
		int64_t was = 0;
		while (true) {
			const int64_t number = x >= 0 && y >= 0 && x < columns && y < rows ? cells[y * columns + x] : 0;
			if (number != 0 && number != was) {
				if (number > (int64_t)elements.size() || std::find(carried.begin(), carried.end(), elements[number - 1]) == carried.end()) {
					return true;
				}
			}
			was = number;
			if (left <= 0) {
				return false;
			}
			left -= 1;
			if ((next_x <= next_y && x != last_x) || y == last_y) {
				next_x += each_x;
				x += step_x;
			} else {
				next_y += each_y;
				y += step_y;
			}
		}
	}
};

} // namespace

namespace godot {

// What the questions keep of the manager between calls (native/README.md, "Kept members").
struct ShotKernel::AskKeep {
	Kept<AK_SLOTS> m;
};

ShotKernel::AskKeep &ShotKernel::ask_keep(Object *m) {
	if (_ask_keep == nullptr) {
		_ask_keep = new AskKeep();
	}
	_ask_keep->m.begin(m, m->get(anames().bind_stamp));
	return *_ask_keep;
}

int64_t ShotKernel::shots_in_wedge(Object *m, int64_t mine, const Vector2 &origin, const Vector2 &direction, int64_t side, double from_angle, double to_angle,
		double reach, double ahead, const PackedInt32Array &slots) {
	const AskNames &k = anames();
	Kept<AK_SLOTS> &kept = ask_keep(m).m;
	Arr<PackedByteArray> alive, state;
	Arr<PackedInt32Array> team, layers;
	Arr<PackedFloat32Array> radii;
	Arr<PackedVector2Array> pos, prev, vel;
	alive.load(kept.get(m, AK_alive, k.alive));
	state.load(kept.get(m, AK_state, k.state));
	team.load(kept.get(m, AK_team, k.team));
	layers.load(kept.get(m, AK_layers, k.layers));
	radii.load(kept.get(m, AK_radius, k.radius));
	pos.load(kept.get(m, AK_pos, k.pos));
	prev.load(kept.get(m, AK_prev, k.prev));
	vel.load(kept.get(m, AK_vel, k.vel));
	const int64_t high = m->get(k.high);
	ERR_FAIL_COND_V(high > alive.n || high > state.n || high > team.n || high > layers.n || high > radii.n || high > pos.n || high > prev.n || high > vel.n,
			ASK_REFUSED);
	const double base = dmath::angle(direction);
	const double turn = side >= 0 ? 1.0 : -1.0;
	int32_t *out = const_cast<int32_t *>(slots.ptr());
	const int64_t room = slots.size();
	int64_t found = 0;
	for (int64_t slot = 0; slot < high; slot++) {
		if (alive[slot] == 0 || team[slot] == mine || layers[slot] == 0) {
			continue;
		}
		const double radius = radii[slot];
		const Vector2 at = pos[slot];
		const bool flies = ahead > 0.0 && state[slot] != AN_S_STUCK && state[slot] != AN_S_FROZEN && state[slot] != AN_S_HELD;
		const Vector2 next = flies ? at + vmul(vel[slot], ahead) : at;
		const int64_t later = next != at ? guard_samples_on(at, next, radius) : 0;
		const int64_t samples = maxi(guard_samples_on(prev[slot], at, radius), 1);
		for (int64_t n = 0; n < samples + later; n++) {
			const Vector2 point = n < samples ? at.lerp(prev[slot], (real_t)((double)n / (double)samples))
											  : at.lerp(next, (real_t)((double)(n - samples + 1) / (double)later));
			const Vector2 to = point - origin;
			const double distance = (double)to.length();
			if (distance > reach + radius) {
				continue;
			}
			const double width = distance <= radius ? dmath::PI_HI : dmath::asin(radius / distance);
			const double local = angle_difference(base, dmath::angle(to)) * turn;
			if (local + width >= from_angle && local - width <= to_angle) {
				if (found < room) {
					out[found] = (int32_t)slot;
				}
				found += 1;
				break;
			}
		}
	}
	return found;
}

int64_t ShotKernel::trail_ways(Object *m, int64_t from, int64_t count, const Dictionary &spells, const Array &own_hits, const PackedInt64Array &own_seqs,
		int64_t ray_tag, const Array &floors, int64_t used, const PackedInt32Array &casters, const PackedInt64Array &tags, Array elements, const PackedVector2Array &at) {
	const AskNames &k = anames();
	Kept<AK_SLOTS> &kept = ask_keep(m).m;
	Arr<PackedByteArray> alive;
	Arr<PackedInt32Array> trail_out, actor;
	Arr<PackedVector2Array> pos, prev;
	Arr<PackedInt64Array> tag, seq;
	seq.load(kept.get(m, AK_seq, k.seq));
	alive.load(kept.get(m, AK_alive, k.alive));
	trail_out.load(kept.get(m, AK_trail_out, k.trail_out));
	actor.load(kept.get(m, AK_actor, k.actor));
	pos.load(kept.get(m, AK_pos, k.pos));
	prev.load(kept.get(m, AK_prev, k.prev));
	tag.load(kept.get(m, AK_tag, k.tag));
	const int64_t room = casters.size();
	ERR_FAIL_COND_V(from < 0 || count > trail_out.n || alive.n > pos.n || alive.n > prev.n || alive.n > tag.n || alive.n > seq.n || alive.n > actor.n, ASK_REFUSED);
	ERR_FAIL_COND_V(used < 0 || used > room || tags.size() < room || elements.size() < room || at.size() < room, ASK_REFUSED);
	std::vector<Lends> lends;
	for (int64_t n = 0; n < floors.size(); n++) {
		Object *floor = floors[n];
		ERR_FAIL_NULL_V(floor, ASK_REFUSED);
		if ((int64_t)floor->get(k.open) == 0) {
			continue;
		}
		Lends one;
		one.cells.load(floor, k.cells);
		one.origin = floor->get(k.origin);
		one.bounds = floor->get(k.bounds);
		one.columns = floor->get(k.columns);
		one.rows = floor->get(k.rows);
		const Array lent = floor->get(k.elements);
		for (int64_t e = 0; e < lent.size(); e++) {
			one.elements.push_back(lent[e]);
		}
		ERR_FAIL_COND_V(one.columns * one.rows > one.cells.n, ASK_REFUSED);
		lends.push_back(one);
	}
	// What the shots met so far carry: the elements of their own hit (by the hit), or of their spell's
	// (by its tag), a handful a tick; and whether they leave them on the floor.
	struct Carried {
		int64_t key;
		bool own;
		bool leaves = false;
		std::vector<Variant> elements;
	};
	std::vector<Carried> carried;
	int32_t *out_caster = const_cast<int32_t *>(casters.ptr());
	int64_t *out_tag = const_cast<int64_t *>(tags.ptr());
	Vector2 *out_at = const_cast<Vector2 *>(at.ptr());
	const int64_t *own_seq = own_seqs.ptr();
	const int64_t known = MIN(own_hits.size(), own_seqs.size());
	int64_t n = from;
	for (; n < count; n++) {
		const int64_t slot = trail_out[n];
		if (slot < 0 || slot >= alive.n || alive[slot] == 0) {
			continue;
		}
		const Vector2 a = prev[slot], b = pos[slot];
		const int64_t its = tag[slot];
		if (its == ray_tag || slot >= known) {
			break;
		}
		// `SpellGenerations.hit_profile`: a record of this very shot's, else its spell's hit.
		Object *own_hit = own_seq[slot] == seq[slot] ? (Object *)own_hits[slot] : nullptr;
		const int64_t key = own_hit != nullptr ? (int64_t)own_hit->get_instance_id() : its;
		size_t of = 0;
		while (of < carried.size() && (carried[of].key != key || carried[of].own != (own_hit != nullptr))) {
			of += 1;
		}
		if (of == carried.size()) {
			Carried one;
			one.key = key;
			one.own = own_hit != nullptr;
			Object *spell = spells.get(its, Variant());
			Object *hit = spell == nullptr ? nullptr : (one.own ? own_hit : (Object *)spell->get(k.hit));
			if (hit != nullptr) {
				const Array its_own = hit->get(k.element_ids);
				for (int64_t e = 0; e < its_own.size(); e++) {
					one.elements.push_back(its_own[e]);
				}
				one.leaves = one.own || !((Array)spell->get(k.element_ids)).is_empty();
			}
			carried.push_back(one);
		}
		const std::vector<Variant> &leaving = carried[of].elements;
		bool given = false;
		for (size_t f = 0; !given && f < lends.size(); f++) {
			given = lends[f].gives(a, b, leaving);
		}
		if (given) {
			break;
		}
		if (leaving.empty() || !carried[of].leaves || !b.is_finite()) {
			continue;
		}
		// `_add_way`.
		const Vector2 way = b - a;
		const int64_t steps = a.is_finite() ? maxi(mini(ceili((double)way.length() / AN_PASS_SPACING), AN_PASS_MOST), 1) : 1;
		if (used + steps * (int64_t)leaving.size() > room) {
			break;
		}
		for (int64_t step = 1; step <= steps; step++) {
			const Vector2 point = step < steps ? a + vmul(way, (double)step / (double)steps) : b;
			for (const Variant &element : leaving) {
				out_caster[used] = actor[slot];
				out_tag[used] = its;
				elements[used] = element;
				out_at[used] = point;
				used += 1;
			}
		}
	}
	return (n << WAYS_ROW_BITS) | used;
}

PackedStringArray ShotKernel::asks_check(const Dictionary &constants, Object *m) const {
	PackedStringArray wrong;
	ERR_FAIL_NULL_V(m, wrong);
	const AskNames &k = anames();
	const struct {
		const char *name;
		int64_t value;
	} held[] = {
		{ "S_STUCK", AN_S_STUCK },
		{ "S_FROZEN", AN_S_FROZEN },
		{ "S_HELD", AN_S_HELD },
		{ "GUARD_PATH_SAMPLES", AN_GUARD_PATH_SAMPLES },
		{ "COVER_CELL", (int64_t)AN_COVER_CELL },
		{ "PASS_SPACING", (int64_t)AN_PASS_SPACING },
		{ "PASS_MOST", AN_PASS_MOST },
		{ "WAYS_ROW_BITS", WAYS_ROW_BITS },
	};
	for (const auto &c : held) {
		if (!constants.has(c.name) || (int64_t)constants[c.name] != c.value) {
			wrong.push_back(c.name);
		}
	}
#define AN_CHECK(id, gd, type)                                   \
	if (m->get(k.id).get_type() != Variant(type()).get_type()) { \
		wrong.push_back(gd);                                     \
	}
	ASK_ARRAYS(AN_CHECK)
#undef AN_CHECK
	return wrong;
}

void ShotKernel::free_ask_keep() {
	delete _ask_keep;
	_ask_keep = nullptr;
}

void ShotKernel::free_ask_names() {
	delete ask_names;
	ask_names = nullptr;
}

} // namespace godot
