// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// `ShotKernel.portal_bodies`: the portals' gate walk of `CarrierPortal._gd_pass_bodies`
// (core/spells/carriers/portal.gd), line by line, to the bit. Every step each open portal's every gate
// searches the target table round itself (`targets_near`) for a body to pass through it, and almost
// never finds one: in a 4-player Portal fight that walk was about 1.6 ms a frame of GDScript (the
// owner, 2026-12-17: "Anything that can be moved into native code and yield better performance should
// do so"). Here the walk goes from where it is asked, each portal's gates as many as it had when the
// walk came to it, and hands back the first gate a body may go through (its middle in the gate, no
// bigger than it, not resting: `_pass_gate`'s tests of a body), or any gate whose search GDScript
// must run (the targets' grid to fill first). GDScript passes it (`_pass_gate`: the moves, statuses
// and looks, all events) and asks again from the next gate, so everything goes out in the same order.
// It writes nothing but its hand-back. tests/core/test_native_portal.gd compares the two.

#include "near_search.h"
#include "shot_kernel.h"
#include "packed.h"

#include <godot_cpp/core/error_macros.hpp>
#include <godot_cpp/variant/array.hpp>

#include <cmath>

namespace {

using namespace godot;

// CarrierPortal's constants (checked against the script by `portal_check`).
constexpr int64_t P_BODIES_DONE = -1;
constexpr int64_t P_BODIES_REFUSED = -2;
constexpr int64_t P_BODIES_HANDED = 0;
constexpr int64_t P_HAND_SIZE = 3;

struct PortalConstant {
	const char *name;
	double value;
};

const PortalConstant PORTAL_CONSTANTS[] = {
	{ "BODIES_DONE", (double)P_BODIES_DONE },
	{ "BODIES_REFUSED", (double)P_BODIES_REFUSED },
	{ "BODIES_HANDED", (double)P_BODIES_HANDED },
	{ "HAND_SIZE", (double)P_HAND_SIZE },
	{ "ACTORS_NONE", (double)NEAR_TEAM_NONE },
	{ "TEAM_WORLD", (double)NEAR_TEAM_WORLD },
	{ "GRID_CELL", NEAR_GRID_CELL },
};

// The members it reads, with their types (checked by `portal_check`).
#define PORTAL_FIELDS(X) \
	X(on, "_pt_on", PACKED_BYTE_ARRAY) \
	X(gates, "_pt_gates", PACKED_INT32_ARRAY) \
	X(gates_used, "_pt_gates_used", PACKED_INT32_ARRAY) \
	X(stride, "_pt_stride", INT) \
	X(rest_body, "_rest_body", ARRAY) \
	X(rest_until, "_rest_until", PACKED_FLOAT64_ARRAY)

#define PORTAL_MANAGER_FIELDS(X) \
	X(m_gate_on, "_gate_on", PACKED_BYTE_ARRAY) \
	X(m_gate_pos, "_gate_pos", PACKED_VECTOR2_ARRAY) \
	X(m_gate_radius, "_gate_radius", PACKED_FLOAT32_ARRAY) \
	X(m_targets, "_targets", ARRAY) \
	X(m_grid_stale, "_grid_stale", BOOL) \
	X(m_stepping, "_stepping", BOOL)

struct PortalNames {
#define PN_DECLARE(id, gd, type) StringName id = StringName(gd);
	PORTAL_FIELDS(PN_DECLARE)
	PORTAL_MANAGER_FIELDS(PN_DECLARE)
#undef PN_DECLARE
	NearNames table;
};

PortalNames *portal_names = nullptr;

const PortalNames &pnames() {
	if (portal_names == nullptr) {
		portal_names = new PortalNames();
	}
	return *portal_names;
}

// One call's arrays: the portals' rows and rests, the manager's gates and target table.
struct GateWalk {
	Arr<PackedByteArray> on, gate_on;
	Arr<PackedInt32Array> gates, gates_used;
	Arr<PackedFloat64Array> rest_until;
	Arr<PackedVector2Array> gate_pos;
	Arr<PackedFloat32Array> gate_radius;
	Array rest_body;
	Array targets;
	NearTable table;
	int64_t stride = 0;
	// `_query_ready` would fill the targets' grid first: every gate's search is GDScript's.
	bool stale = false;

	bool load(Object *m, Object *portal) {
		const PortalNames &k = pnames();
		on.load(portal, k.on);
		gates.load(portal, k.gates);
		gates_used.load(portal, k.gates_used);
		rest_until.load(portal, k.rest_until);
		rest_body = portal->get(k.rest_body);
		stride = portal->get(k.stride);
		gate_on.load(m, k.m_gate_on);
		gate_pos.load(m, k.m_gate_pos);
		gate_radius.load(m, k.m_gate_radius);
		targets = m->get(k.m_targets);
		stale = (bool)m->get(k.m_grid_stale) && !(bool)m->get(k.m_stepping);
		ERR_FAIL_COND_V(stride <= 0 || gates_used.n < on.n || gates.n < on.n * stride || rest_until.n < rest_body.size(), false);
		ERR_FAIL_COND_V(gate_pos.n < gate_on.n || gate_radius.n < gate_on.n, false);
		return table.load(m, k.table);
	}

	// `_resting(body, now)`: the first of the rests that is `body`'s says.
	bool resting(const Variant &body, double now) {
		const int64_t count = rest_body.size();
		for (int64_t i = 0; i < count; i++) {
			if (rest_body[i] == body) {
				return now < rest_until[i];
			}
		}
		return false;
	}

	// Whether `_pass_gate` of gate `gate` may pass a body (or must search in GDScript): it is open, and
	// round it a body on `layers` stands whose middle is in it, no bigger than it, and not resting.
	bool wants(int64_t gate, double now, int64_t layers) {
		// `gate_open`.
		if (gate < 0 || gate >= gate_on.n || gate_on[gate] == 0) {
			return false;
		}
		const Vector2 centre = gate_pos[gate];
		const double radius = (double)gate_radius[gate];
		// `targets_near` finds nothing round a point or a radius that is not finite.
		if (!centre.is_finite() || !std::isfinite(radius)) {
			return false;
		}
		if (stale) {
			return true;
		}
		bool want = false;
		table.each(centre, radius, layers, NEAR_TEAM_NONE, [&](int64_t t) {
			// `_pass_gate`'s tests, on what `targets_near` would have found (its `radii` and `centres`).
			if ((double)table.outer_radius(t) > radius || (double)table.target_pos[t].distance_to(centre) > radius || resting(targets[t], now)) {
				return true;
			}
			want = true;
			return false;
		});
		return want;
	}
};

} // namespace

namespace godot {

PackedStringArray ShotKernel::portal_check(const Dictionary &constants, Object *portal, Object *manager) const {
	PackedStringArray wrong;
	for (const PortalConstant &c : PORTAL_CONSTANTS) {
		if (!constants.has(c.name)) {
			wrong.push_back(String("no constant ") + c.name);
		} else if ((double)constants[c.name] != c.value) {
			wrong.push_back(String(c.name) + " is " + String(constants[c.name]) + ", the kernel's " + String::num(c.value));
		}
	}
	ERR_FAIL_NULL_V(portal, wrong);
	const PortalNames &k = pnames();
#define PN_CHECK(id, gd, type)                                          \
	if (portal->get(k.id).get_type() != Variant::type) {                \
		wrong.push_back(String("member ") + gd + " missing or not " #type); \
	}
	PORTAL_FIELDS(PN_CHECK)
#undef PN_CHECK
	ERR_FAIL_NULL_V(manager, wrong);
#define PN_MANAGER_CHECK(id, gd, type)                                  \
	if (manager->get(k.id).get_type() != Variant::type) {               \
		wrong.push_back(String("manager member ") + gd + " missing or not " #type); \
	}
	PORTAL_MANAGER_FIELDS(PN_MANAGER_CHECK)
#undef PN_MANAGER_CHECK
	return wrong;
}

int64_t ShotKernel::portal_bodies(Object *m, Object *portal, int64_t at, int64_t k, int64_t k_end, int64_t end, double now, int64_t layers,
		const PackedInt32Array &hand) {
	ERR_FAIL_NULL_V(m, P_BODIES_REFUSED);
	ERR_FAIL_NULL_V(portal, P_BODIES_REFUSED);
	ERR_FAIL_COND_V(hand.size() != P_HAND_SIZE, P_BODIES_REFUSED);
	GateWalk w;
	if (!w.load(m, portal) || at < 0 || end > w.on.n) {
		return P_BODIES_REFUSED;
	}
	// `_gd_pass_bodies(now, end, at, k, k_end)`.
	while (at < end) {
		if (k_end < 0) {
			if (w.on[at] == 0) {
				at++;
				continue;
			}
			k = 0;
			k_end = w.gates_used[at];
		}
		while (k < k_end) {
			// A portal's gates past its stride were never written: GDScript reads them as it always has.
			if (k >= w.stride) {
				return P_BODIES_REFUSED;
			}
			if (w.wants(w.gates[at * w.stride + k], now, layers)) {
				// Written through its buffer, shared with the caller's.
				int32_t *out = const_cast<int32_t *>(hand.ptr());
				out[0] = (int32_t)at;
				out[1] = (int32_t)k;
				out[2] = (int32_t)k_end;
				return P_BODIES_HANDED;
			}
			k++;
		}
		at++;
		k_end = -1;
	}
	return P_BODIES_DONE;
}

void ShotKernel::free_portal_names() {
	delete portal_names;
	portal_names = nullptr;
}

} // namespace godot
