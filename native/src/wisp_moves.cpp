// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// `ShotKernel.wisps_move`: the Wisp Swarm's first pass (`CarrierWisps._move_all`'s loop over its rows,
// core/spells/carriers/wisps.gd), line by line, to the bit (the owner, 2026-12-17: "Just move it into
// native code!"). Each wisp on before the step drifts, mills round its swarm's spot or seeks a foe on
// the targets' grid (`ProjectileMoves.homing_point`, `_kept` and `_home_pick`, for no shot), sways,
// slides along the room grid's walls (`RoomGrid.circle_blocked`, no holes) and notes whether a body
// is near enough to touch (`ProjectileRays.touches_near`). It sends nothing: the stings that follow
// are GDScript's. `wisps_actors` lists the seeking wisps' actors first, so GDScript reads each one's
// team and hit mask once (`_actor_team`, `_actor_hits`, by id plus one), which this pass then reads.
// It reads the carrier's, the manager's and the room grid's arrays in place and writes the carrier's
// rows through their shared buffers; it grows none: with a size not as it expects it writes nothing
// and hands the pass back (-1), and GDScript runs it. tests/core/test_native_wisps.gd compares the
// two byte for byte.

#include "shot_kernel.h"
#include "dmath.h"
#include "packed.h"

#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/rect2.hpp>
#include <godot_cpp/variant/utility_functions.hpp>
#include <godot_cpp/variant/vector2i.hpp>

#include <cmath>

namespace {

using namespace godot;

// CarrierWisps' constants (checked against the script by `wisps_check`).
constexpr int64_t W_OFF = 0;
constexpr int64_t W_LIVE = 1;
constexpr int64_t W_FADING = 2;
constexpr double W_DRIFT = 0.3;
constexpr double W_TURN = 7.0;
constexpr double W_SETTLE = 3.0;
constexpr double W_HOVER = 0.35;
constexpr double W_SWAY = 0.7;
constexpr double W_SWAY_RATE = 11.0;
constexpr double W_CURL = 2.6;
constexpr double W_FADE_OUT = 0.3;
constexpr double W_FADE_KEEP = 0.15;
constexpr double W_MILL_RATE = 2.2;
constexpr double W_MILL_PULL = 3.0;
constexpr double W_MILL_PACE = 0.7;
constexpr double W_MILL_TURN = 5.0;
constexpr double W_NEAR_SLACK = 1.0;
constexpr int64_t W_ACTOR_ROWS = 1025;
// The manager's, the room grid's and the actors' it reads.
constexpr double W_PI = 3.1415926535897932384626433833;
constexpr double W_TAU = 6.2831853071795864769252867666;
constexpr double W_GRID_CELL = 64.0;
constexpr double W_WALL_CELL = 8.0;
constexpr int64_t W_TEAM_NONE = -1;
constexpr int64_t W_TEAM_WORLD = 2;

struct WispConstant {
	const char *name;
	double value;
};

const WispConstant WISP_CONSTANTS[] = {
	{ "OFF", (double)W_OFF },
	{ "LIVE", (double)W_LIVE },
	{ "FADING", (double)W_FADING },
	{ "DRIFT", W_DRIFT },
	{ "TURN", W_TURN },
	{ "SETTLE", W_SETTLE },
	{ "HOVER", W_HOVER },
	{ "SWAY", W_SWAY },
	{ "SWAY_RATE", W_SWAY_RATE },
	{ "CURL", W_CURL },
	{ "FADE_OUT", W_FADE_OUT },
	{ "FADE_KEEP", W_FADE_KEEP },
	{ "MILL_RATE", W_MILL_RATE },
	{ "MILL_PULL", W_MILL_PULL },
	{ "MILL_PACE", W_MILL_PACE },
	{ "MILL_TURN", W_MILL_TURN },
	{ "NEAR_SLACK", W_NEAR_SLACK },
	{ "ACTOR_ROWS", (double)W_ACTOR_ROWS },
	{ "PI", W_PI },
	{ "TAU", W_TAU },
	{ "GRID_CELL", W_GRID_CELL },
	{ "WALL_CELL", W_WALL_CELL },
	{ "TEAM_NONE", (double)W_TEAM_NONE },
	{ "TEAM_WORLD", (double)W_TEAM_WORLD },
};

// Every member it reads: of the carrier, the manager and its room grid, with their types (the
// carrier's and the grid's checked by `wisps_check`; the manager's are in `MANAGER_FIELDS`, checked by
// `check_fields` when the manager turns the kernel on).
#define WISP_FIELDS(X) \
	X(on, "_wp_on", PACKED_BYTE_ARRAY) \
	X(born, "_wp_born", PACKED_INT64_ARRAY) \
	X(actor, "_wp_actor", PACKED_INT32_ARRAY) \
	X(at, "_wp_at", PACKED_VECTOR2_ARRAY) \
	X(vel, "_wp_vel", PACKED_VECTOR2_ARRAY) \
	X(phase, "_wp_phase", PACKED_FLOAT32_ARRAY) \
	X(spin, "_wp_spin", PACKED_INT32_ARRAY) \
	X(pace, "_wp_pace", PACKED_FLOAT32_ARRAY) \
	X(age, "_wp_age", PACKED_FLOAT32_ARRAY) \
	X(faded, "_wp_faded", PACKED_FLOAT32_ARRAY) \
	X(target, "_wp_target", PACKED_INT64_ARRAY) \
	X(picks, "_wp_picks", PACKED_INT32_ARRAY) \
	X(radius, "_wp_radius", PACKED_FLOAT32_ARRAY) \
	X(reach, "_wp_reach", PACKED_FLOAT64_ARRAY) \
	X(seeks, "_wp_seeks", PACKED_BYTE_ARRAY) \
	X(home, "_wp_home", PACKED_VECTOR2_ARRAY) \
	X(ring, "_wp_ring", PACKED_FLOAT32_ARRAY) \
	X(near, "_wp_near", PACKED_BYTE_ARRAY) \
	X(actor_team, "_actor_team", PACKED_INT32_ARRAY) \
	X(actor_hits, "_actor_hits", PACKED_INT32_ARRAY)

#define WISP_GRID_FIELDS(X) \
	X(g_bounds, "_bounds", RECT2) \
	X(g_has_walls, "_has_walls", BOOL) \
	X(g_footprints, "_footprints_laid", INT) \
	X(g_wall_cells, "_wall_cells", PACKED_BYTE_ARRAY) \
	X(g_ground_cells, "_ground_cells", PACKED_BYTE_ARRAY) \
	X(g_wall_w, "_wall_w", INT) \
	X(g_wall_h, "_wall_h", INT)

#define WISP_MANAGER_FIELDS(X) \
	X(m_target_pos, "_target_pos", PACKED_VECTOR2_ARRAY) \
	X(m_target_half, "_target_half", PACKED_VECTOR2_ARRAY) \
	X(m_target_radius, "_target_radius", PACKED_FLOAT32_ARRAY) \
	X(m_target_layer, "_target_layer", PACKED_INT32_ARRAY) \
	X(m_target_key, "_target_key", PACKED_INT64_ARRAY) \
	X(m_target_owner, "_target_owner", PACKED_INT32_ARRAY) \
	X(m_target_team, "_target_team", PACKED_INT32_ARRAY) \
	X(m_target_next, "_target_next", PACKED_INT32_ARRAY) \
	X(m_target_id, "_target_id", PACKED_INT64_ARRAY) \
	X(m_cell_head, "_cell_head", PACKED_INT32_ARRAY) \
	X(m_grid_w, "_grid_w", INT) \
	X(m_grid_h, "_grid_h", INT) \
	X(m_grid_x, "_grid_x", FLOAT) \
	X(m_grid_y, "_grid_y", FLOAT) \
	X(m_bounds, "_bounds", RECT2) \
	X(m_max_target_reach, "_max_target_reach", FLOAT) \
	X(m_room_grid, "_room_grid", OBJECT)

struct WispNames {
#define WN_DECLARE(id, gd, type) StringName id = StringName(gd);
	WISP_FIELDS(WN_DECLARE)
	WISP_GRID_FIELDS(WN_DECLARE)
	WISP_MANAGER_FIELDS(WN_DECLARE)
#undef WN_DECLARE
};

WispNames *wisp_names = nullptr;

const WispNames &wnames() {
	if (wisp_names == nullptr) {
		wisp_names = new WispNames();
	}
	return *wisp_names;
}

// Vector2 / float in GDScript: the float is rounded to single precision first.
inline Vector2 vdiv(const Vector2 &v, double f) { return v / (real_t)f; }

// `HitShape.gap_sq`.
inline double w_gap_sq(const Vector2 &d, const Vector2 &half) {
	return (double)vmax(d.abs() - half, Vector2()).length_squared();
}

// One call's arrays and numbers.
struct WispPass {
	Arr<PackedByteArray> on, seeks, near, wall_cells, ground_cells;
	Arr<PackedInt64Array> born, target, target_key, target_id;
	Arr<PackedInt32Array> actor, spin, picks, actor_team, actor_hits, target_layer, target_owner, target_team, target_next, cell_head;
	Arr<PackedVector2Array> at, vel, home, target_pos, target_half;
	Arr<PackedFloat32Array> phase, pace, age, faded, radius, ring, target_radius;
	Arr<PackedFloat64Array> reach;
	int64_t grid_w = 0, grid_h = 0, wall_w = 0, wall_h = 0, footprints = 0;
	double grid_x = 0.0, grid_y = 0.0, max_target_reach = 0.0;
	Rect2 bounds, wall_bounds;
	bool has_walls = false;
	Vector2 rim[8];

	// `RoomGrid.circle_blocked(center, radius, false, false)`.
	bool blocked(const Vector2 &center, double radius) const {
		if (radius >= 0.0) {
			const Vector2 low = center - Vector2((real_t)radius, (real_t)radius);
			const Vector2 high = center + Vector2((real_t)radius, (real_t)radius);
			if (wall_bounds.has_point(low) && wall_bounds.has_point(high)) {
				if (!has_walls && footprints == 0) {
					return false;
				}
				const int64_t x0 = maxi(floori(((double)low.x - (double)wall_bounds.position.x) / W_WALL_CELL), 0);
				const int64_t y0 = maxi(floori(((double)low.y - (double)wall_bounds.position.y) / W_WALL_CELL), 0);
				const int64_t x1 = mini(floori(((double)high.x - (double)wall_bounds.position.x) / W_WALL_CELL), wall_w - 1);
				const int64_t y1 = mini(floori(((double)high.y - (double)wall_bounds.position.y) / W_WALL_CELL), wall_h - 1);
				bool clear = true;
				for (int64_t cy = y0; cy <= y1 && clear; cy++) {
					for (int64_t cx = x0; cx <= x1; cx++) {
						if ((wall_cells.p[cy * wall_w + cx] & 255) != 0 || ground_cells.p[cy * wall_w + cx] != 0) {
							clear = false;
							break;
						}
					}
				}
				if (clear) {
					return false;
				}
			}
		}
		for (int n = 0; n < 9; n++) {
			Vector2 point = center;
			if (n > 0) {
				point += vmul(rim[n - 1], radius);
			}
			if (!wall_bounds.has_point(point)) {
				return true;
			}
			if (!has_walls && footprints == 0) {
				continue;
			}
			const int64_t cx = floori(((double)point.x - (double)wall_bounds.position.x) / W_WALL_CELL);
			const int64_t cy = floori(((double)point.y - (double)wall_bounds.position.y) / W_WALL_CELL);
			if (cx >= 0 && cx < wall_w && cy >= 0 && cy < wall_h && ((wall_cells.p[cy * wall_w + cx] & 255) != 0 || ground_cells.p[cy * wall_w + cx] != 0)) {
				return true;
			}
		}
		return false;
	}

	// `ProjectileTargets._query_cells`.
	void query_cells(const Vector2 &point, double radius, int64_t &x0, int64_t &y0, int64_t &x1, int64_t &y1) const {
		const Vector2 pad = vmul(Vector2(1, 1), maxf(radius, 0.0) + max_target_reach);
		const Vector2 low = point - pad;
		const Vector2 high = point + pad;
		x0 = clampi(floori(((double)low.x - (double)bounds.position.x) / W_GRID_CELL), 0, grid_w - 1);
		y0 = clampi(floori(((double)low.y - (double)bounds.position.y) / W_GRID_CELL), 0, grid_h - 1);
		x1 = clampi(floori(((double)high.x - (double)bounds.position.x) / W_GRID_CELL), 0, grid_w - 1);
		y1 = clampi(floori(((double)high.y - (double)bounds.position.y) / W_GRID_CELL), 0, grid_h - 1);
	}

	static bool valid(int64_t id) {
		return ::godot::gdextension_interface::object_get_instance_from_id((GDObjectInstanceID)id) != nullptr;
	}

	// The team and mask test of `_home_pick`'s walk and `_home_takes` (no shot: no mark).
	bool takes_kind(int64_t t, int64_t caster, int64_t team, int64_t layers) {
		return (target_layer[t] & layers) != 0 && (caster < 0 || target_owner[t] != caster) && !spares_target(layers, target_key[t], target_owner[t]) &&
				target_team[t] != W_TEAM_WORLD && (team == W_TEAM_NONE || target_team[t] != team) && valid(target_id[t]);
	}

	// The reach test of both (any way round: `max_angle` is PI).
	bool in_reach(int64_t t, const Vector2 &origin, double within) {
		const Vector2 to_target = target_pos[t] - origin;
		const double r = within + (double)target_radius[t];
		const Vector2 box = target_half[t];
		return (box == Vector2() ? (double)to_target.length_squared() : w_gap_sq(to_target, box)) <= r * r;
	}

	// `ProjectileMoves._kept`.
	int64_t kept(int64_t caster, int64_t team, const Vector2 &origin, int64_t layers, double within, int64_t keep) {
		if (keep == 0) {
			return -1;
		}
		int64_t t = -1;
		for (int64_t i = 0; i < target_key.n; i++) {
			if (target_key[i] == keep) {
				if (t >= 0) {
					return -1;
				}
				t = i;
			}
		}
		if (t < 0 || !takes_kind(t, caster, team, layers) || !in_reach(t, origin, within)) {
			return -1;
		}
		const Vector2 centre = target_pos[t];
		const int64_t cx = clampi(floori(((double)centre.x - grid_x) / W_GRID_CELL), 0, grid_w - 1);
		const int64_t cy = clampi(floori(((double)centre.y - grid_y) / W_GRID_CELL), 0, grid_h - 1);
		int64_t x0, y0, x1, y1;
		query_cells(origin, within, x0, y0, x1, y1);
		if (cx < x0 || cx > x1 || cy < y0 || cy > y1) {
			return -1;
		}
		int64_t n = cell_head[cy * grid_w + cx];
		while (n >= 0) {
			if (n == t) {
				return t;
			}
			n = target_next[n];
		}
		return -1;
	}

	// `ProjectileMoves._home_pick` for no shot (`slot` -1), any way round.
	int64_t home_pick(int64_t caster, int64_t team, const Vector2 &origin, int64_t layers, double within, int64_t keep, int64_t pick_seed) {
		int64_t pick = -1;
		int64_t seen = 0;
		int64_t x0, y0, x1, y1;
		query_cells(origin, within, x0, y0, x1, y1);
		for (int64_t y = y0; y <= y1; y++) {
			for (int64_t x = x0; x <= x1; x++) {
				int64_t t = cell_head[y * grid_w + x];
				while (t >= 0) {
					if (takes_kind(t, caster, team, layers) && in_reach(t, origin, within)) {
						if (keep != 0 && target_key[t] == keep) {
							return t;
						}
						seen += 1;
						const int64_t h = UtilityFunctions::hash(Variant(Vector2i((int32_t)pick_seed, (int32_t)seen)));
						if (UtilityFunctions::posmod(h, seen) == 0) {
							pick = t;
						}
					}
					t = target_next[t];
				}
			}
		}
		return pick;
	}

	// `ProjectileRays.touches_near`.
	bool touches_near(const Vector2 &origin, double r) {
		if (!origin.is_finite() || !std::isfinite(r) || target_key.n == 0) {
			return false;
		}
		const Vector2 pad = vmul(Vector2(1, 1), r + max_target_reach);
		const int64_t x0 = clampi(floori(((double)origin.x - (double)pad.x - (double)bounds.position.x) / W_GRID_CELL), 0, grid_w - 1);
		const int64_t x1 = clampi(floori(((double)origin.x + (double)pad.x - (double)bounds.position.x) / W_GRID_CELL), 0, grid_w - 1);
		const int64_t y0 = clampi(floori(((double)origin.y - (double)pad.y - (double)bounds.position.y) / W_GRID_CELL), 0, grid_h - 1);
		const int64_t y1 = clampi(floori(((double)origin.y + (double)pad.y - (double)bounds.position.y) / W_GRID_CELL), 0, grid_h - 1);
		for (int64_t y = y0; y <= y1; y++) {
			for (int64_t x = x0; x <= x1; x++) {
				int64_t t = cell_head[y * grid_w + x];
				while (t >= 0) {
					const Vector2 to = target_pos[t] - origin;
					const double tr = (double)target_radius[t];
					const Vector2 box = target_half[t];
					if (std::abs((double)to.x) - (double)box.x <= r + tr && std::abs((double)to.y) - (double)box.y <= r + tr) {
						return true;
					}
					t = target_next[t];
				}
			}
		}
		return false;
	}

	// `CarrierWisps._seek`: the goal, or INF; the wisp's target and picks updated.
	Vector2 seek(int64_t w) {
		const int64_t keep = target[w];
		const Vector2 dir = !vel[w].is_zero_approx() ? vel[w] : Vector2(1, 0);
		const int64_t pick_seed = UtilityFunctions::hash(Variant(Vector2i((int32_t)(born[w] & 0x7fffffff), (int32_t)picks[w])));
		// `ProjectileManager.homing_point`.
		const Vector2 origin = at[w];
		const double within = reach[w];
		int64_t key = 0;
		Vector2 goal = Vector2(INFINITY, INFINITY);
		if (origin.is_finite() && dir.is_finite() && !dir.is_zero_approx() && std::isfinite(within) && within > 0.0) {
			const int64_t caster = actor[w];
			const int64_t row = caster + 1;
			const int64_t team = actor_team[row];
			const int64_t layers = actor_hits[row];
			int64_t t = kept(caster, team, origin, layers, within, keep);
			if (t < 0) {
				t = home_pick(caster, team, origin, layers, within, keep, pick_seed);
			}
			if (t >= 0) {
				key = target_key[t];
				goal = target_pos[t];
			}
		}
		if (key != keep) {
			picks[w] += 1;
		}
		target[w] = key;
		return goal;
	}

	// `CarrierWisps._steer`.
	void steer(int64_t w, double delta) {
		Vector2 v = vel[w];
		const double p = (double)pace[w];
		const bool drifted = (double)age[w] >= W_DRIFT;
		if (drifted && seeks[w] == 0) {
			const double turn = (double)phase[w] + (double)age[w] * W_MILL_RATE * (double)spin[w];
			const Vector2 spot = home[w] + vmul(dmath::from_angle(turn), (double)ring[w]);
			Vector2 want = vmul(spot - at[w], W_MILL_PULL);
			const double most = p * W_MILL_PACE;
			const double far = (double)want.length();
			if (far > most) {
				want = vmul(vdiv(want, far), most);
			}
			vel[w] = v.lerp(want, (real_t)minf(W_MILL_TURN * delta, 1.0));
			return;
		}
		const Vector2 goal = drifted ? seek(w) : Vector2(INFINITY, INFINITY);
		if (goal.is_finite() && !goal.is_equal_approx(at[w])) {
			v = v.lerp(vmul(at[w].direction_to(goal), p), (real_t)minf(W_TURN * delta, 1.0));
		} else {
			v = dmath::rotated(v, W_CURL * delta * (double)spin[w]);
			const double length = (double)v.length();
			if (length > 0.0) {
				v = v.lerp(vmul(vmul(vdiv(v, length), p), W_HOVER), (real_t)minf(W_SETTLE * delta, 1.0));
			}
		}
		vel[w] = v;
	}

	// `CarrierWisps._move`.
	void move(int64_t w, double delta, bool sway) {
		const Vector2 v = vel[w];
		const double length = (double)v.length();
		if (!(length > 0.0)) {
			return;
		}
		Vector2 way = v;
		if (sway) {
			const Vector2 side = vdiv(Vector2(-v.y, v.x), length);
			way += vmul(vmul(vmul(side, (double)pace[w]), W_SWAY), dmath::sin((double)phase[w] + (double)age[w] * W_SWAY_RATE));
		}
		const double r = (double)radius[w];
		const Vector2 from = at[w];
		const Vector2 to = from + vmul(way, delta);
		if (!blocked(to, r) || blocked(from, r)) {
			at[w] = to;
			return;
		}
		const Vector2 across = Vector2(to.x, from.y);
		const Vector2 down = Vector2(from.x, to.y);
		if (!blocked(across, r)) {
			at[w] = across;
			vel[w] = Vector2(v.x, 0.0);
		} else if (!blocked(down, r)) {
			at[w] = down;
			vel[w] = Vector2(0.0, v.y);
		} else {
			vel[w] = vmul(-v, 0.5);
		}
	}

	// `CarrierWisps._moved`.
	void moved(int64_t w, double delta) {
		near[w] = 0;
		age[w] = (float)((double)age[w] + delta);
		if (on[w] == W_FADING) {
			faded[w] = (float)((double)faded[w] + delta);
			if ((double)faded[w] >= W_FADE_OUT) {
				return;
			}
			vel[w] = vmul(vel[w], maxf(1.0 - (1.0 - W_FADE_KEEP) * delta / W_FADE_OUT, 0.0));
			move(w, delta, false);
			return;
		}
		steer(w, delta);
		move(w, delta, true);
		if (touches_near(at[w], (double)radius[w] + W_NEAR_SLACK)) {
			near[w] = 1;
		}
	}
};

} // namespace

namespace godot {

PackedStringArray ShotKernel::wisps_check(const Dictionary &constants, Object *wisps, Object *manager) const {
	PackedStringArray wrong;
	for (const WispConstant &c : WISP_CONSTANTS) {
		if (!constants.has(c.name)) {
			wrong.push_back(String("no constant ") + c.name);
		} else if ((double)constants[c.name] != c.value) {
			wrong.push_back(String(c.name) + " is " + String(constants[c.name]) + ", the kernel's " + String::num(c.value));
		}
	}
	ERR_FAIL_NULL_V(wisps, wrong);
	const WispNames &k = wnames();
#define WN_CHECK(id, gd, type)                                         \
	if (wisps->get(k.id).get_type() != Variant::type) {                \
		wrong.push_back(String("member ") + gd + " missing or not " #type); \
	}
	WISP_FIELDS(WN_CHECK)
#undef WN_CHECK
	// The room grid's (the manager's own are `check_fields`').
	ERR_FAIL_NULL_V(manager, wrong);
	Object *grid = manager->get(k.m_room_grid);
	if (grid == nullptr) {
		wrong.push_back(String("member _room_grid missing or empty"));
		return wrong;
	}
#define WN_GRID_CHECK(id, gd, type)                                    \
	if (grid->get(k.id).get_type() != Variant::type) {                 \
		wrong.push_back(String("room grid member ") + gd + " missing or not " #type); \
	}
	WISP_GRID_FIELDS(WN_GRID_CHECK)
#undef WN_GRID_CHECK
	return wrong;
}

int64_t ShotKernel::wisps_actors(Object *wisps, int64_t first_new, const PackedInt32Array &out) {
	ERR_FAIL_NULL_V(wisps, -1);
	const WispNames &k = wnames();
	Arr<PackedByteArray> on, seeks;
	Arr<PackedInt64Array> born;
	Arr<PackedInt32Array> actor;
	on.load(wisps, k.on);
	seeks.load(wisps, k.seeks);
	born.load(wisps, k.born);
	actor.load(wisps, k.actor);
	if (seeks.n != on.n || born.n != on.n || actor.n != on.n) {
		return -1;
	}
	int32_t *list = const_cast<int32_t *>(out.ptr());
	const int64_t room = out.size();
	int64_t count = 0;
	for (int64_t w = 0; w < on.n; w++) {
		if (on[w] != W_LIVE || born[w] >= first_new || seeks[w] == 0) {
			continue;
		}
		const int32_t a = actor[w];
		bool seen = false;
		for (int64_t n = 0; n < count; n++) {
			if (list[n] == a) {
				seen = true;
				break;
			}
		}
		if (seen) {
			continue;
		}
		if (count == room) {
			// No room: GDScript lists them (it grows its list).
			return -1;
		}
		list[count] = a;
		count += 1;
	}
	return count;
}

int64_t ShotKernel::wisps_move(Object *m, Object *wisps, int64_t first_new, double delta) {
	ERR_FAIL_NULL_V(m, -1);
	ERR_FAIL_NULL_V(wisps, -1);
	const WispNames &k = wnames();
	WispPass p;
	p.on.load(wisps, k.on);
	p.born.load(wisps, k.born);
	p.actor.load(wisps, k.actor);
	p.at.load(wisps, k.at);
	p.vel.load(wisps, k.vel);
	p.phase.load(wisps, k.phase);
	p.spin.load(wisps, k.spin);
	p.pace.load(wisps, k.pace);
	p.age.load(wisps, k.age);
	p.faded.load(wisps, k.faded);
	p.target.load(wisps, k.target);
	p.picks.load(wisps, k.picks);
	p.radius.load(wisps, k.radius);
	p.reach.load(wisps, k.reach);
	p.seeks.load(wisps, k.seeks);
	p.home.load(wisps, k.home);
	p.ring.load(wisps, k.ring);
	p.near.load(wisps, k.near);
	p.actor_team.load(wisps, k.actor_team);
	p.actor_hits.load(wisps, k.actor_hits);
	const int64_t rows = p.on.n;
	if (p.born.n != rows || p.actor.n != rows || p.at.n != rows || p.vel.n != rows || p.phase.n != rows || p.spin.n != rows || p.pace.n != rows ||
			p.age.n != rows || p.faded.n != rows || p.target.n != rows || p.picks.n != rows || p.radius.n != rows || p.reach.n != rows ||
			p.seeks.n != rows || p.home.n != rows || p.ring.n != rows || p.near.n != rows || p.actor_team.n != W_ACTOR_ROWS ||
			p.actor_hits.n != W_ACTOR_ROWS) {
		return -1;
	}
	p.target_pos.load(m, k.m_target_pos);
	p.target_half.load(m, k.m_target_half);
	p.target_radius.load(m, k.m_target_radius);
	p.target_layer.load(m, k.m_target_layer);
	p.target_key.load(m, k.m_target_key);
	p.target_owner.load(m, k.m_target_owner);
	p.target_team.load(m, k.m_target_team);
	p.target_next.load(m, k.m_target_next);
	p.target_id.load(m, k.m_target_id);
	p.cell_head.load(m, k.m_cell_head);
	p.grid_w = m->get(k.m_grid_w);
	p.grid_h = m->get(k.m_grid_h);
	p.grid_x = m->get(k.m_grid_x);
	p.grid_y = m->get(k.m_grid_y);
	p.bounds = m->get(k.m_bounds);
	p.max_target_reach = m->get(k.m_max_target_reach);
	const int64_t targets = p.target_key.n;
	if (p.grid_w <= 0 || p.grid_h <= 0 || p.cell_head.n < p.grid_w * p.grid_h || p.target_pos.n != targets || p.target_half.n != targets ||
			p.target_radius.n != targets || p.target_layer.n != targets || p.target_owner.n != targets || p.target_team.n != targets ||
			p.target_next.n != targets || p.target_id.n != targets) {
		return -1;
	}
	Object *grid = m->get(k.m_room_grid);
	if (grid == nullptr) {
		return -1;
	}
	p.wall_cells.load(grid, k.g_wall_cells);
	p.ground_cells.load(grid, k.g_ground_cells);
	p.wall_w = grid->get(k.g_wall_w);
	p.wall_h = grid->get(k.g_wall_h);
	p.has_walls = grid->get(k.g_has_walls);
	p.footprints = grid->get(k.g_footprints);
	p.wall_bounds = grid->get(k.g_bounds);
	if (p.wall_w < 0 || p.wall_h < 0 || p.wall_cells.n < p.wall_w * p.wall_h || p.ground_cells.n < p.wall_w * p.wall_h) {
		return -1;
	}
	// `RoomGrid._rim`.
	for (int n = 0; n < 8; n++) {
		p.rim[n] = dmath::from_angle((double)n * W_TAU / 8.0);
	}
	// Every seeking actor's row in the tables (`wisps_actors` listed them; GDScript filled them).
	for (int64_t w = 0; w < rows; w++) {
		if (p.on[w] == W_LIVE && p.born[w] < first_new && p.seeks[w] != 0 && (p.actor[w] + 1 < 0 || p.actor[w] + 1 >= W_ACTOR_ROWS)) {
			return -1;
		}
	}
	for (int64_t w = 0; w < rows; w++) {
		if (p.on[w] != W_OFF && p.born[w] < first_new) {
			p.moved(w, delta);
		}
	}
	return 0;
}

void ShotKernel::free_wisp_names() {
	delete wisp_names;
	wisp_names = nullptr;
}

} // namespace godot
