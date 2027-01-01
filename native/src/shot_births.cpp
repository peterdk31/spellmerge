// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// `ShotKernel.spawn_rows`: the shots of one launch written into the manager's rows together
// (`ProjectileRows._gd_spawn_rows`, core/projectiles/projectile_rows.gd, `_write_row` for each), line
// by line, to the bit. A staff whose trigger fires a nova's worth of payloads writes a hundred and
// fifty rows a tick, each about sixty members and four lists (the owner's chains of triggers,
// 2027-01-01). It writes the manager's arrays in place (kept between calls, `Kept`) and the draw
// log's rows (room made by the caller, `ShotDrawLog.make_room`), and calls nothing. It refuses
// (-1, nothing written) when an array is not as it expects: GDScript writes them then.
// tests/core/test_native_births.gd compares the two.

#include "packed.h"
#include "shot_kernel.h"

#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/color.hpp>

namespace {

using namespace godot;

// The manager's arrays a birth writes: the kernel's name, the GDScript member and its type (`Arr`).
#define BIRTH_ARRAYS(X) \
	X(pos, "_pos", PackedVector2Array) \
	X(prev, "_prev", PackedVector2Array) \
	X(vel, "_vel", PackedVector2Array) \
	X(motion, "_motion", PackedByteArray) \
	X(body, "_body", PackedByteArray) \
	X(turn, "_turn", PackedFloat32Array) \
	X(home_at, "_home_at", PackedVector2Array) \
	X(home_range, "_home_range", PackedFloat32Array) \
	X(home_target, "_home_target", PackedInt64Array) \
	X(life, "_life", PackedFloat32Array) \
	X(radius, "_radius", PackedFloat32Array) \
	X(actor, "_actor", PackedInt32Array) \
	X(team, "_team", PackedInt32Array) \
	X(ramp, "_ramp", PackedInt32Array) \
	X(layers, "_layers", PackedInt32Array) \
	X(pierce, "_pierce", PackedInt32Array) \
	X(tag, "_tag", PackedInt64Array) \
	X(core, "_core", PackedColorArray) \
	X(look, "_look", PackedInt32Array) \
	X(born, "_born", PackedFloat32Array) \
	X(seq, "_seq", PackedInt64Array) \
	X(trail, "_trail", PackedByteArray) \
	X(skip_on, "_skip_on", PackedFloat32Array) \
	X(skip_near, "_skip_near", PackedFloat32Array) \
	X(flags, "_flags", PackedInt32Array) \
	X(facing, "_facing", PackedVector2Array) \
	X(bounce, "_bounce", PackedInt32Array) \
	X(shield, "_shield", PackedInt32Array) \
	X(deflect, "_deflect", PackedByteArray) \
	X(span, "_span", PackedFloat32Array) \
	X(radius0, "_radius0", PackedFloat32Array) \
	X(growth, "_growth", PackedFloat32Array) \
	X(curve_from, "_curve_from", PackedFloat32Array) \
	X(curve_to, "_curve_to", PackedFloat32Array) \
	X(curve_ease, "_curve_ease", PackedFloat32Array) \
	X(curve_speed, "_curve_speed", PackedFloat32Array) \
	X(wave, "_wave", PackedFloat32Array) \
	X(wave_age, "_wave_age", PackedFloat32Array) \
	X(linger, "_linger", PackedFloat32Array) \
	X(hold, "_hold", PackedFloat32Array) \
	X(stop_at, "_stop_at", PackedFloat32Array) \
	X(second, "_second", PackedFloat32Array) \
	X(curl, "_curl", PackedFloat32Array) \
	X(freeze, "_freeze", PackedFloat32Array) \
	X(stick, "_stick", PackedFloat32Array) \
	X(base, "_base", PackedVector2Array) \
	X(caster_slot, "_caster_slot", PackedInt32Array) \
	X(caster_at, "_caster_at", PackedVector2Array) \
	X(move_head, "_move_head", PackedInt32Array) \
	X(mem_head, "_mem_head", PackedInt32Array) \
	X(orbit_centre, "_orbit_centre", PackedVector2Array) \
	X(state, "_state", PackedByteArray) \
	X(alive, "_alive", PackedByteArray) \
	X(budget_of, "_budget", PackedByteArray) \
	X(own_prev, "_own_prev", PackedInt32Array) \
	X(own_next, "_own_next", PackedInt32Array) \
	X(group_of, "_group", PackedInt32Array) \
	X(free_slots, "_free_slots", PackedInt32Array)

// Those not as long as the cap: the move and memory lists' links, and each group's and budget's.
#define BIRTH_LISTS(X) \
	X(move_next, "_move_next", PackedInt32Array) \
	X(mem_next, "_mem_next", PackedInt32Array) \
	X(group_count, "_group_count", PackedInt32Array) \
	X(group_at, "_group_at", PackedInt32Array) \
	X(groups, "_groups", PackedInt32Array) \
	X(owned, "_owned", PackedInt32Array) \
	X(own_head, "_own_head", PackedInt32Array) \
	X(own_tail, "_own_tail", PackedInt32Array)

// What only an end reads and writes: the shot's behaviours and their lists (`ProjectileMoves._leave_all`).
#define END_ARRAYS(X) \
	X(kinds, "_kinds", PackedInt32Array) \
	X(members, "_members", PackedInt32Array) \
	X(member_at, "_member_at", PackedInt32Array) \
	X(member_count, "_member_count", PackedInt32Array)

// The manager's numbers a birth reads and writes.
#define BIRTH_NUMBERS(X) \
	X(free_count, "_free_count") \
	X(next_seq, "_next_seq") \
	X(count, "_count") \
	X(high, "_high") \
	X(slots_used, "_slots_used") \
	X(mem_free, "_mem_free") \
	X(move_free, "_move_free") \
	X(group_live, "_group_live")

enum BirthSlot {
#define BN_SLOT(id, gd, type) BK_##id,
	BIRTH_ARRAYS(BN_SLOT)
	BIRTH_LISTS(BN_SLOT)
	END_ARRAYS(BN_SLOT)
#undef BN_SLOT
	BK_cards,
	BK_stuck_to,
	BK_draw_log,
	BK_SLOTS,
};

struct BirthNames {
#define BN_DECLARE(id, gd, type) StringName id = StringName(gd);
	BIRTH_ARRAYS(BN_DECLARE)
	BIRTH_LISTS(BN_DECLARE)
	END_ARRAYS(BN_DECLARE)
#undef BN_DECLARE
#define BN_NUMBER(id, gd) StringName id = StringName(gd);
	BIRTH_NUMBERS(BN_NUMBER)
#undef BN_NUMBER
	StringName bind_stamp = StringName("_bind_stamp");
	StringName sim_time = StringName("sim_time");
	StringName threat_step = StringName("_threat_step");
	StringName cards = StringName("_carrier_card_ids");
	StringName stuck_to = StringName("_stuck_to");
	StringName draw_log = StringName("draw_log");
	StringName log_rows = StringName("rows");
	StringName log_kind = StringName("kind");
	StringName log_slot = StringName("slot");
	StringName log_at = StringName("at");
	StringName log_seq = StringName("seq");
};

BirthNames *birth_names = nullptr;

const BirthNames &bnames() {
	if (birth_names == nullptr) {
		birth_names = new BirthNames();
	}
	return *birth_names;
}

// ProjectileManager's MOTION_STRAIGHT, S_IDLE and CASTER_BODY, ProjectileRows.FLOAT32_STEP and
// ShotDrawLog.BORN (checked by `births_check`).
constexpr int64_t BN_MOTION_STRAIGHT = 0;
constexpr int64_t BN_S_IDLE = 0;
constexpr int64_t BN_CASTER_BODY = -1;
constexpr double BN_FLOAT32_STEP = 1.0 / 8388608.0;
constexpr int64_t BN_LOG_BORN = 0;

// `ProjectileRows.born_at`.
double born_at(double now) {
	const double kept = (double)(float)now;
	return kept <= now ? kept : now - now * BN_FLOAT32_STEP;
}

// Gives the list headed `head[slot]` back to the free links from `free` (`_drop_moves`, `_forget_all`).
void free_list(int32_t *head, Arr<PackedInt32Array> &next, int64_t slot, int64_t &free) {
	int64_t at = head[slot];
	while (at >= 0) {
		const int64_t after = next[at];
		next[at] = (int32_t)free;
		free = at;
		at = after;
	}
	head[slot] = -1;
}

} // namespace

namespace godot {

struct ShotKernel::BirthKeep {
	Kept<BK_SLOTS> m;
};

int64_t ShotKernel::spawn_rows(Object *m, int64_t caster, const Vector2 &origin, const PackedVector2Array &velocities, double lifetime, double shot_radius,
		int64_t hit_layers, int64_t shot_pierce, int64_t shot_tag, int64_t its_team, int64_t its_ramp, int64_t budget, int64_t group, int64_t shot_flags,
		const PackedInt32Array &slots) {
	const BirthNames &k = bnames();
	if (_birth_keep == nullptr) {
		_birth_keep = new BirthKeep();
	}
	Kept<BK_SLOTS> &kept = _birth_keep->m;
	kept.begin(m, m->get(k.bind_stamp));
#define BN_LOAD(id, gd, type) \
	Arr<type> id;             \
	id.load(kept.get(m, BK_##id, k.id));
	BIRTH_ARRAYS(BN_LOAD)
	BIRTH_LISTS(BN_LOAD)
#undef BN_LOAD
	const int64_t shots = velocities.size();
	const int64_t cap = alive.n;
	bool sized = slots.size() >= shots && group >= 0 && group < group_count.n && group < group_at.n && group_count.n <= groups.n && budget >= 0 &&
			budget < owned.n && budget < own_head.n && budget < own_tail.n;
#define BN_SIZED(id, gd, type) sized = sized && id.n >= cap;
	BIRTH_ARRAYS(BN_SIZED)
#undef BN_SIZED
	Array cards = kept.get(m, BK_cards, k.cards);
	Array stuck_to = kept.get(m, BK_stuck_to, k.stuck_to);
	Object *log = kept.get(m, BK_draw_log, k.draw_log);
	ERR_FAIL_COND_V(!sized || cards.size() < cap || stuck_to.size() < cap || log == nullptr, -1);
	// The log's arrays are read anew: it swaps them with the view's (`ShotDrawLog.take_from`).
	Arr<PackedByteArray> log_kind;
	Arr<PackedInt32Array> log_slot;
	Arr<PackedVector2Array> log_at;
	Arr<PackedInt64Array> log_seq;
	log_kind.load(log, k.log_kind);
	log_slot.load(log, k.log_slot);
	log_at.load(log, k.log_at);
	log_seq.load(log, k.log_seq);
	int64_t log_rows = log->get(k.log_rows);
	const int64_t log_end = log_rows + shots;
	ERR_FAIL_COND_V(log_kind.n < log_end || log_slot.n < log_end || log_at.n < log_end || log_seq.n < log_end, -1);
#define BN_READ(id, gd) int64_t id = m->get(k.id);
	BIRTH_NUMBERS(BN_READ)
#undef BN_READ
	ERR_FAIL_COND_V(free_count < shots || free_count > free_slots.n, -1);
	const float born_now = (float)born_at(m->get(k.sim_time));
	const float wide = (float)maxf(shot_radius, 0.0);
	const float lives = (float)lifetime;
	const Vector2 nowhere(INFINITY, INFINITY);
	const StringName no_card;
	int32_t *out = const_cast<int32_t *>(slots.ptr());
	const Vector2 *way = velocities.ptr();
	bool any = false;
	for (int64_t n = 0; n < shots; n++) {
		if (!way[n].is_finite()) {
			out[n] = -1;
			continue;
		}
		any = true;
		free_count -= 1;
		const int64_t slot = free_slots[free_count];
		out[n] = (int32_t)slot;
		// `_write_row` of a straight shot.
		pos[slot] = origin;
		prev[slot] = origin;
		vel[slot] = way[n];
		motion[slot] = (uint8_t)BN_MOTION_STRAIGHT;
		body[slot] = 0;
		cards[slot] = no_card;
		turn[slot] = 0.0f;
		home_at[slot] = nowhere;
		home_range[slot] = 0.0f;
		home_target[slot] = 0;
		life[slot] = lives;
		radius[slot] = wide;
		actor[slot] = (int32_t)caster;
		team[slot] = (int32_t)its_team;
		ramp[slot] = (int32_t)its_ramp;
		layers[slot] = (int32_t)hit_layers;
		pierce[slot] = (int32_t)maxi(shot_pierce, 0);
		tag[slot] = shot_tag;
		core[slot] = Color(1.0f, 1.0f, 1.0f, 1.0f);
		look[slot] = 0;
		born[slot] = born_now;
		seq[slot] = next_seq;
		// `ShotDrawLog.born`.
		log_kind[log_rows] = (uint8_t)BN_LOG_BORN;
		log_slot[log_rows] = (int32_t)slot;
		log_at[log_rows] = origin;
		log_seq[log_rows] = next_seq;
		log_rows += 1;
		next_seq += 1;
		trail[slot] = 0;
		// `_join_group`.
		group_of[slot] = (int32_t)group;
		if (group_count[group] == 0) {
			group_at[group] = (int32_t)group_live;
			groups[group_live] = (int32_t)group;
			group_live += 1;
		}
		group_count[group] += 1;
		skip_on[slot] = 0.0f;
		skip_near[slot] = 0.0f;
		flags[slot] = (int32_t)shot_flags;
		facing[slot] = Vector2();
		bounce[slot] = 0;
		shield[slot] = 0;
		deflect[slot] = 0;
		span[slot] = lives;
		radius0[slot] = wide;
		growth[slot] = 1.0f;
		curve_from[slot] = 1.0f;
		curve_to[slot] = 1.0f;
		curve_ease[slot] = 1.0f;
		curve_speed[slot] = 0.0f;
		wave[slot] = 0.0f;
		wave_age[slot] = 0.0f;
		linger[slot] = 0.0f;
		hold[slot] = -1.0f;
		stop_at[slot] = 0.5f;
		second[slot] = 0.0f;
		curl[slot] = 0.0f;
		freeze[slot] = 0.0f;
		stick[slot] = 0.0f;
		stuck_to[slot] = Variant();
		base[slot] = origin;
		caster_slot[slot] = (int32_t)BN_CASTER_BODY;
		caster_at[slot] = nowhere;
		free_list(move_head.p, move_next, slot, move_free);
		free_list(mem_head.p, mem_next, slot, mem_free);
		orbit_centre[slot] = nowhere;
		state[slot] = (uint8_t)BN_S_IDLE;
		alive[slot] = 1;
		count += 1;
		// `_join_budget`.
		budget_of[slot] = (uint8_t)budget;
		owned[budget] += 1;
		const int64_t last = own_tail[budget];
		own_prev[slot] = (int32_t)last;
		own_next[slot] = -1;
		if (last >= 0) {
			own_next[last] = (int32_t)slot;
		} else {
			own_head[budget] = (int32_t)slot;
		}
		own_tail[budget] = (int32_t)slot;
		if (slot >= high) {
			high = slot + 1;
			if (high > slots_used) {
				slots_used = high;
			}
		}
	}
	if (any) {
#define BN_WRITE(id, gd) m->set(k.id, id);
		BIRTH_NUMBERS(BN_WRITE)
#undef BN_WRITE
		m->set(k.threat_step, (int64_t)-1);
		log->set(k.log_rows, log_rows);
	}
	return shots;
}

bool ShotKernel::end_row(Object *m, int64_t slot) {
	const BirthNames &k = bnames();
	if (_birth_keep == nullptr) {
		_birth_keep = new BirthKeep();
	}
	Kept<BK_SLOTS> &kept = _birth_keep->m;
	kept.begin(m, m->get(k.bind_stamp));
	Arr<PackedByteArray> alive, state, budget_of;
	Arr<PackedInt32Array> mem_head, mem_next, move_head, move_next, kinds, members, member_at, member_count, group_of, group_count, group_at, groups, owned, own_prev,
			own_next, own_head, own_tail;
#define BN_LOAD(id) id.load(kept.get(m, BK_##id, k.id));
	BN_LOAD(alive)
	BN_LOAD(state)
	BN_LOAD(budget_of)
	BN_LOAD(mem_head)
	BN_LOAD(mem_next)
	BN_LOAD(move_head)
	BN_LOAD(move_next)
	BN_LOAD(kinds)
	BN_LOAD(members)
	BN_LOAD(member_at)
	BN_LOAD(member_count)
	BN_LOAD(group_of)
	BN_LOAD(group_count)
	BN_LOAD(group_at)
	BN_LOAD(groups)
	BN_LOAD(owned)
	BN_LOAD(own_prev)
	BN_LOAD(own_next)
	BN_LOAD(own_head)
	BN_LOAD(own_tail)
#undef BN_LOAD
	const int64_t cap = alive.n;
	ERR_FAIL_COND_V(slot < 0 || slot >= cap || state.n < cap || budget_of.n < cap || mem_head.n < cap || move_head.n < cap || kinds.n < cap || group_of.n < cap ||
					own_prev.n < cap || own_next.n < cap || members.n < member_count.n * cap || member_at.n < member_count.n * cap,
			false);
	const int64_t group = group_of[slot];
	const int64_t budget = budget_of[slot];
	ERR_FAIL_COND_V(group < 0 || group >= group_count.n || group >= group_at.n || budget >= owned.n || budget >= own_head.n || budget >= own_tail.n, false);
	// `_forget_all`, `_drop_moves`.
	if (mem_head[slot] >= 0) {
		int64_t mem_free = m->get(k.mem_free);
		free_list(mem_head.p, mem_next, slot, mem_free);
		m->set(k.mem_free, mem_free);
	}
	if (move_head[slot] >= 0) {
		int64_t move_free = m->get(k.move_free);
		free_list(move_head.p, move_next, slot, move_free);
		m->set(k.move_free, move_free);
	}
	// `_leave_all`.
	uint32_t left = (uint32_t)kinds[slot];
	for (int64_t kind = 0; left != 0; kind++, left >>= 1) {
		if ((left & 1) == 0 || kind >= member_count.n) {
			continue;
		}
		const int64_t base = kind * cap;
		const int32_t last = member_count[kind] - 1;
		const int32_t at = member_at[base + slot];
		const int32_t moved = members[base + last];
		members[base + at] = moved;
		member_at[base + moved] = at;
		member_count[kind] = last;
	}
	kinds[slot] = 0;
	alive[slot] = 0;
	state[slot] = (uint8_t)BN_S_IDLE;
	// `_leave_group`.
	group_count[group] -= 1;
	if (group_count[group] == 0) {
		const int64_t at = group_at[group];
		const int64_t group_live = (int64_t)m->get(k.group_live) - 1;
		const int32_t last = groups[group_live];
		groups[at] = last;
		group_at[last] = (int32_t)at;
		m->set(k.group_live, group_live);
	}
	m->set(k.count, (int64_t)m->get(k.count) - 1);
	// `_leave_budget`.
	owned[budget] -= 1;
	const int32_t before = own_prev[slot];
	const int32_t after = own_next[slot];
	if (before >= 0) {
		own_next[before] = after;
	} else {
		own_head[budget] = after;
	}
	if (after >= 0) {
		own_prev[after] = before;
	} else {
		own_tail[budget] = before;
	}
	int64_t high = m->get(k.high);
	if (high == slot + 1) {
		while (high > 0 && alive[high - 1] == 0) {
			high -= 1;
		}
		m->set(k.high, high);
	}
	return true;
}

PackedStringArray ShotKernel::births_check(const Dictionary &constants, Object *m) const {
	PackedStringArray wrong;
	ERR_FAIL_NULL_V(m, wrong);
	const BirthNames &k = bnames();
	const struct {
		const char *name;
		double value;
	} held[] = {
		{ "MOTION_STRAIGHT", (double)BN_MOTION_STRAIGHT },
		{ "S_IDLE", (double)BN_S_IDLE },
		{ "CASTER_BODY", (double)BN_CASTER_BODY },
		{ "FLOAT32_STEP", BN_FLOAT32_STEP },
		{ "LOG_BORN", (double)BN_LOG_BORN },
	};
	for (const auto &c : held) {
		if (!constants.has(c.name) || (double)constants[c.name] != c.value) {
			wrong.push_back(c.name);
		}
	}
#define BN_CHECK(id, gd, type)                                   \
	if (m->get(k.id).get_type() != Variant(type()).get_type()) { \
		wrong.push_back(gd);                                     \
	}
	BIRTH_ARRAYS(BN_CHECK)
	BIRTH_LISTS(BN_CHECK)
	END_ARRAYS(BN_CHECK)
#undef BN_CHECK
#define BN_CHECK(id, gd)                          \
	if (m->get(k.id).get_type() != Variant::INT) { \
		wrong.push_back(gd);                       \
	}
	BIRTH_NUMBERS(BN_CHECK)
#undef BN_CHECK
	if (m->get(k.cards).get_type() != Variant::ARRAY) {
		wrong.push_back("_carrier_card_ids");
	}
	if (m->get(k.stuck_to).get_type() != Variant::ARRAY) {
		wrong.push_back("_stuck_to");
	}
	Object *log = m->get(k.draw_log);
	if (log == nullptr || log->get(k.log_kind).get_type() != Variant::PACKED_BYTE_ARRAY || log->get(k.log_slot).get_type() != Variant::PACKED_INT32_ARRAY ||
			log->get(k.log_at).get_type() != Variant::PACKED_VECTOR2_ARRAY || log->get(k.log_seq).get_type() != Variant::PACKED_INT64_ARRAY ||
			log->get(k.log_rows).get_type() != Variant::INT) {
		wrong.push_back("draw_log");
	}
	return wrong;
}

void ShotKernel::free_birth_keep() {
	delete _birth_keep;
	_birth_keep = nullptr;
}

void ShotKernel::free_birth_names() {
	delete birth_names;
	birth_names = nullptr;
}

} // namespace godot
