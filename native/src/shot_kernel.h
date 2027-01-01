// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// ShotKernel: the projectile manager's hot loops in native code (native/README.md).
//
// Each method takes the manager (core/projectiles/projectile_manager.gd) and works on its own
// packed arrays in place, for the length of that one call: it reads them with `get`, writes
// through their buffers (shared with the manager's members, never copied) and keeps no reference
// once it returns, so the manager's own writes never copy an array either. Every method does
// exactly what the GDScript it stands for does, to the bit: the manager's GDScript is the
// reference (and the fallback when this library is not built), and
// tests/core/test_native_kernel.gd steps both side by side and compares every array. The kernel
// calls no script while it holds the arrays (a script writing one then would get its own copy).

#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/vector3.hpp>
#include <godot_cpp/variant/rect2.hpp>
#include <godot_cpp/variant/string_name.hpp>
#include <godot_cpp/variant/vector2.hpp>

#include <vector>

#include "spark_roll.h"

namespace godot {

// ProjectileManager.SPARE_SHIFT: a hit mask's layers sit below SPARE_OWNED, and from SPARE_SHIFT up
// the one actor (plus one; 0: none) it spares whatever the layer: that actor's own body
// (`set_pass_actor`, a soul's summoner) or, with SPARE_OWNED, every body that belongs to it but its
// own (`set_pass_owned`, a summoner's souls).
constexpr int64_t SPARE_SHIFT = 16;
constexpr int64_t SPARE_OWNED = (int64_t)1 << (SPARE_SHIFT - 1);
// Actors.ACTORS: an actor's key is its birth * SPARE_ACTORS + its id (`Actors.key_of`).
constexpr int64_t SPARE_ACTORS = 1024;

// `ProjectileManager.spares`: whether hit mask `layers` passes through the target of key `key` (an
// actor's own body has its actor's key; a plain body's, the manager's own, is below 0) and owner
// `owner` (who it belongs to).
inline bool spares_target(int64_t layers, int64_t key, int64_t owner) {
	const int64_t spare = (layers >> SPARE_SHIFT) - 1;
	if (spare < 0) {
		return false;
	}
	const int64_t own = key > 0 ? key % SPARE_ACTORS : -1;
	if ((layers & SPARE_OWNED) != 0) {
		return owner == spare && own != spare;
	}
	return own == spare;
}

class ShotKernel : public RefCounted {
	GDCLASS(ShotKernel, RefCounted)

public:
	ShotKernel();
	~ShotKernel();

	// The threads a loop of the kernel runs on (jobs.h): 0 (and at first) the machine's cores less
	// one, 1 without threads (the web). Never changes a result (rule T2): tests compare 1 with several.
	void set_threads(int64_t threads);
	int64_t get_threads() const;

	// The manager's constants this code was written against, against `constants` (name to value:
	// the manager's constant map and a few from other scripts): one line for each the kernel holds
	// that is missing or different (none: they match; else the manager runs its GDScript).
	PackedStringArray check(const Dictionary &constants) const;
	// One line for each member of the manager the kernel reads that is missing or of another type.
	PackedStringArray check_fields(Object *manager) const;
	// At the module's end (register_types.cpp).
	static void free_names();
	// Pass 1 of the step (`_pass_common`).
	void pass_common(Object *manager, int64_t top, double delta);
	// Pass 3 of the step (`_pass_hits`), from its `n`-th shot on, as long as a shot needs nothing
	// of GDScript; see the .cpp.
	int64_t hits(Object *manager, int64_t n, int64_t top, int64_t resume, const Rect2 &limit, double delta, bool merge_first);
	// The behaviour passes that need nothing of GDScript (homing among them: the hit pass catches up
	// a homing shot that waited for its search); false for one it doesn't run.
	bool run_pass(Object *manager, int64_t kind, int64_t first, int64_t count, double delta);
	// The drawing (`_count_batches`, then `update_draw`'s writing into the buffers the kernel holds).
	// The solid shots' rows of stones are handed over (`ProjectileDraw._tell_solids`): each one's slot,
	// its stones, and the way its quads turn, the step from stone to stone and half the row's length.
	void count_draw(Object *manager, const PackedInt32Array &solid_slots, const PackedInt32Array &solid_stones, const PackedVector2Array &solid_ways);
	void draw_shots(Object *manager, double fraction, const PackedInt32Array &solid_slots, const PackedInt32Array &solid_stones, const PackedVector2Array &solid_ways);
	PackedFloat32Array buffer(int64_t batch) const;
	// `threat`: its loop over every shot, the filling of its grid and an ask of the grid.
	double threat_scan(Object *manager, const Vector2 &point, double radius, int64_t team, int64_t own, double horizon);
	int64_t threat_fill(Object *manager, double horizon);
	double threat_query(Object *manager, const Vector2 &point, double radius, int64_t team, int64_t own, double horizon);
	// `nearest_target`'s search (sim-native SN3): the row of the nearest target on `layers` whose hit
	// shape overlaps the circle, by distance to its centre, skipping rows `skip` and `skip_also`, the
	// world's and, with a `team`, that team's; -1 for none. The grid must be ready (`_query_ready`).
	int64_t nearest_target(Object *manager, const Vector2 &point, double radius, int64_t layers, int64_t skip, int64_t skip_also, int64_t team);
	// `targets_near`'s search round a point (targets_near.cpp; a zap's look): the foes of `team` on
	// `layers` whose hit shape overlaps the circle into `out`, their centres and sizes into `centres`
	// and `radii` in place; how many, -1 when they would not fit (GDScript grows them and searches).
	// The grid must be ready (`_query_ready`).
	int64_t targets_near(Object *manager, const Vector2 &point, double radius, int64_t layers, int64_t team, Array out, const PackedVector2Array &centres,
			const PackedFloat32Array &radii);
	// At the module's end, from `free_names` (targets_near.cpp's names).
	static void free_near_names();
	// The Wisp Swarm's first pass (wisp_moves.cpp, `CarrierWisps._move_all`): the seeking wisps'
	// actors listed into `out` (how many; -1 past its size), every wisp on before `first_new` moved
	// by `delta` (0; -1 refused, nothing written), and the check of the carrier's constants and members
	// and the room grid's.
	int64_t wisps_actors(Object *wisps, int64_t first_new, const PackedInt32Array &out);
	int64_t wisps_move(Object *manager, Object *wisps, int64_t first_new, double delta);
	PackedStringArray wisps_check(const Dictionary &constants, Object *wisps, Object *manager) const;
	// At the module's end, from `free_names` (wisp_moves.cpp's names).
	static void free_wisp_names();
	// A Saw disc's roll (saw_roll.cpp, `CarrierSaw._gd_roll_by`): disc `at` of `saw` rolls `length`
	// pixels round `radius` on the manager's room grid (`whole`: the roll's start, which may roll free
	// at once); -1 when it is rolled, -2 refused (nothing written: GDScript rolls it), or, with `homes`,
	// what is left of the roll when it let go of its wall (GDScript homes it and hands the rest back,
	// not `whole`). And the check of the carrier's constants and members and the room grid's.
	double saw_roll(Object *manager, Object *saw, int64_t at, double length, bool whole, bool homes, double radius);
	PackedStringArray saw_check(const Dictionary &constants, Object *saw, Object *manager) const;
	// `CarrierSaw.step`'s loop (saw_roll.cpp): the discs from `from` to before `end` on before
	// `first_new` stepped by `delta` in order, each as `_saw_step` does, until one needs GDScript: that
	// disc handed back (its row; in `hand` the part GDScript does from, what is left of its roll and
	// where its step started), -1 when all are stepped, -2 refused (nothing written). `masks` and
	// `known` are each actor's hit mask (`hits_of`) and whether it is worked out (2: and it crosses the
	// void); a disc whose actor's is not is handed back first.
	int64_t saw_steps(Object *manager, Object *saw, int64_t from, int64_t end, int64_t first_new, double delta, const PackedInt64Array &masks,
			const PackedByteArray &known, const PackedFloat64Array &hand);
	// At the module's end, from `free_names` (saw_roll.cpp's names).
	static void free_saw_names();
	// The portals' gate walk (portal_gates.cpp, `CarrierPortal._gd_pass_bodies`): from portal `at`'s
	// gate `k` (`k_end` its gates when the walk came to it; -1: not yet) to the last of the first `end`
	// portals of `portal`, the first gate a body may go through (or whose search GDScript must run)
	// handed back, in `hand` [its portal, its place, its portal's gates]: 0; -1 when there is none,
	// -2 refused (nothing written). And the check of the carrier's constants and members and the
	// manager's.
	int64_t portal_bodies(Object *manager, Object *portal, int64_t at, int64_t k, int64_t k_end, int64_t end, double now, int64_t layers,
			const PackedInt32Array &hand);
	PackedStringArray portal_check(const Dictionary &constants, Object *portal, Object *manager) const;
	// At the module's end, from `free_names` (portal_gates.cpp's names).
	static void free_portal_names();
	// An AI's questions of the hazards near a spot or a walk (hazards_near.cpp, `AISight._gd_in_hazard_near`
	// and `_gd_hazard_along_near`): the hazard `hurts` (a registered target) of `radius` at `at` stands in
	// (its slot, -1 for none), or whether walking from `from` to `to` comes into one it is not in (1 or 0);
	// -2 refused (the hazard grid not built this step: GDScript asks). `margin` is AISight.HAZARD_MARGIN.
	// And the check of the manager's constants and members and its hazard grid's.
	int64_t hazard_in_near(Object *manager, Object *hurts, const Vector2 &at, double radius, double margin);
	int64_t hazard_along_near(Object *manager, Object *hurts, const Vector2 &from, const Vector2 &to, double radius, double margin);
	PackedStringArray hazards_check(const Dictionary &constants, Object *manager) const;
	// An AI's keep-out probe (hazards_near.cpp, `AIBrain._gd_keep_out_answer`), its questions of the
	// open wells, of the hazards near (`hazards`: the brain's `_hazard_any`) and its walks' wall tests in
	// one call: Vector3(x, y, what), what as the brain's KEEP_* (0 refused: GDScript answers).
	Vector3 keep_out_steer(Object *manager, Object *hurts, const Vector2 &feet, const Vector2 &offset, double radius, bool hazards, double hazard_round,
			const Vector2 &move, double keep_side, double probe, double side_keep, double margin, double keep_share);
	// A way search's hazards (hazards_near.cpp, `AIWays._gd_close_hazards`): the cells of the window
	// (`columns` by `rows` of `cell` pixels from `origin`) round the first `count` hazards in `slots`
	// a body's middle (`body` from its feet) would stand in the keep-out of (`margin` and `round_it`
	// past each one's radius), all but `start`, shut in the ask's memo (`open_seen` given `stamp`,
	// `open` 0), written in place; 0, or -2 refused (nothing written: GDScript shuts them).
	int64_t close_hazards(Object *manager, const PackedInt32Array &slots, int64_t count, double round_it, const Vector2 &body, int64_t start,
			const Vector2 &origin, double cell, int64_t columns, int64_t rows, int64_t stamp, const PackedInt32Array &open_seen, const PackedByteArray &open,
			double margin);
	// `AISight._gd_hazard_along` (hazards_near.cpp): whether a body of `radius` walking from `from` to
	// `to` comes into the keep-out of one of the first `count` hazards in `slots` it is not in; 1, 0, or
	// -2 refused.
	int64_t hazards_along(Object *manager, const PackedInt32Array &slots, int64_t count, const Vector2 &from, const Vector2 &to, double radius, double margin);
	// The manager's hazard grid built (hazards_near.cpp, `ProjectileManager._build_hazard_grid` after
	// the grid's `begin`: each of the first `count` hazard rows boxed, `HazardGrid.box`, then laid in its
	// cells, `index`), its arrays written in place (sized by GDScript: `HazardGrid.build_native`). The
	// list's entries it needs: when the list is shorter, nothing is laid in it (GDScript grows it and
	// asks again); -2 refused (nothing written: GDScript builds it).
	int64_t hazard_grid_build(Object *manager, Object *grid, int64_t count);
	// At the module's end, from `free_names` (hazards_near.cpp's names).
	static void free_hazard_names();
	// What the hazard questions keep of the manager between calls (hazards_near.cpp; native/README.md,
	// "Kept members"), made at the first.
	struct HazardKeep;
	HazardKeep &hazard_keep();
	// The shots of one launch written into the manager's rows together (shot_births.cpp,
	// `ProjectileRows._gd_spawn_rows`): one for each of `velocities`, from `origin`, its slot into
	// `slots` (-1 for a velocity that is not finite). Returns how many it handled, or -1 (nothing
	// written: GDScript writes them). And the check of the constants and members it holds.
	int64_t spawn_rows(Object *manager, int64_t caster, const Vector2 &origin, const PackedVector2Array &velocities, double lifetime, double shot_radius,
			int64_t hit_layers, int64_t shot_pierce, int64_t shot_tag, int64_t its_team, int64_t its_ramp, int64_t budget, int64_t group, int64_t shot_flags,
			const PackedInt32Array &slots);
	// The row of the shot in `slot`, which ended, off every list it is on (shot_births.cpp,
	// `ProjectileManager._gd_end_row`). False refused, nothing written.
	bool end_row(Object *manager, int64_t slot);
	PackedStringArray births_check(const Dictionary &constants, Object *manager) const;
	static void free_birth_names();
	struct BirthKeep;
	// The shots a guard's wedge meets (shot_asks.cpp, `ProjectileGuards._gd_shots_in_wedge`), into
	// `slots`, and how many there are (more than `slots` holds: GDScript grows it and asks again); -2
	// refused. `mine` is the asker's team.
	int64_t shots_in_wedge(Object *manager, int64_t mine, const Vector2 &origin, const Vector2 &direction, int64_t side, double from_angle, double to_angle,
			double reach, double ahead, const PackedInt32Array &slots);
	// The elements the shots the trail pass handed back pass over the floor with (shot_asks.cpp,
	// `SpellStrikes._trail_shot`), from the `from`th of `count`: written into `casters`, `tags`,
	// `elements` and `at` from their `used`th row on, until a shot GDScript has more to do with: one a
	// flower bed of `floors` gives an element, one of `ray_tag`, or one the arrays have no room for. Returns that shot's number (`count` for none) and the
	// rows used, in the low WAYS_ROW_BITS bits, or -2 refused. `spells` is the runtime's `_profiles`,
	// `own_hits` and `own_seqs` its `_rec_own_hit` and `_rec_seq`.
	int64_t trail_ways(Object *manager, int64_t from, int64_t count, const Dictionary &spells, const Array &own_hits, const PackedInt64Array &own_seqs, int64_t ray_tag, const Array &floors,
			int64_t used, const PackedInt32Array &casters, const PackedInt64Array &tags, Array elements, const PackedVector2Array &at);
	PackedStringArray asks_check(const Dictionary &constants, Object *manager) const;
	static void free_ask_names();
	struct AskKeep;
	AskKeep &ask_keep(Object *manager);
	// A test's: every member kept is checked against a fresh read at its use (packed.h, `Kept`), and
	// how many were found stale since the module was loaded (each read again then). Every kernel's.
	void set_bind_checked(bool on);
	int64_t bind_misses() const;
	// `ProjectileTargets._refresh_targets`' pass from target `from` on (targets_refresh.cpp): each
	// target's team, centre and chain and the grid's heads written in place, the world's and the
	// over-wall rows written from `counts` (room made by the caller) and their counts left there; the
	// first target it hands back (GDScript takes it), the targets' count when none, -1 on bad sizes.
	int64_t refresh_targets(Object *manager, int64_t from, const PackedInt32Array &teams, const PackedVector2Array &places, const PackedByteArray &flags,
			const PackedInt64Array &nodes, const PackedInt32Array &counts);
	// The constants `refresh_targets` holds that differ from `constants` (from `check`).
	static PackedStringArray refresh_constants_wrong(const Dictionary &constants);
	// At the module's end, from `free_names` (targets_refresh.cpp's names).
	static void free_refresh_names();
	// `ProjectileRays._gd_sweep`'s walk (sweep.cpp): the target rows whose shape reaches into the wedge
	// (`side`, `from_angle` to `to_angle` off `direction`, out to `reach`; past `inner` for a ring's
	// band) round `origin`, on `layers`, but the target of instance id `skip_id`, with no wall between
	// unless `walls` is off (`crosses`: a Void Step wearer's), into `rows`, where and which way it meets
	// each into `points` and `heads` (room for every target, made by the caller); how many. The grid
	// must be ready (`_query_ready`).
	int64_t sweep(Object *manager, const Vector2 &origin, const Vector2 &direction, int64_t side, double from_angle, double to_angle, double reach, double inner,
			int64_t layers, int64_t skip_id, bool walls, bool crosses, const PackedInt32Array &rows, const PackedVector2Array &points,
			const PackedVector2Array &heads);
	// At the module's end, from `free_names` (sweep.cpp's names).
	static void free_sweep_names();
	// `ProjectileRays.ray_walks`: many beams' rays between their hits, each as `ray_points` walks it
	// (no event), from ray `from` on; returns the first it hands back to GDScript, or `rays`.
	int64_t ray_walks(Object *manager, int64_t from, int64_t rays, const PackedInt32Array &actors, const PackedVector2Array &points, const PackedInt32Array &offsets,
			const PackedInt32Array &counts, const PackedFloat64Array &lengths, const PackedInt32Array &pierces, const PackedFloat64Array &widths,
			const PackedByteArray &ghosts, const PackedInt32Array &skips, int64_t layers, int64_t targets, bool stale, const PackedFloat64Array &got,
			const PackedVector2Array &ends, const PackedVector2Array &headings);
	// `_ray_path`'s search of the targets' grid along the first `used` pieces of `_path`: the nearest
	// `wanted` targets it touches, into `rows`, `alongs`, `points` and `heads`, and the row it spares
	// at the end into `skip_left[0]`; how many.
	int64_t ray_search(Object *manager, int64_t used, int64_t wanted, double width, int64_t skip, int64_t layers, int64_t targets,
			const PackedInt32Array &rows, const PackedFloat64Array &alongs, const PackedVector2Array &points, const PackedVector2Array &heads,
			const PackedInt32Array &skip_left);
	// `shot_places`: which places hold a shot, from the room grid's whole squares (asks handed back).
	int64_t shot_places(Object *manager, int64_t from);
	// `_pass_trail`: the shots that trail and entered a new floor cell, handed back in `_trail_out`.
	int64_t trail_pass(Object *manager, int64_t top);
	// `_pass_fields`: the shots that came into a field this step, handed back in `_field_out`.
	int64_t field_pass(Object *manager, const PackedInt32Array &fields, int64_t count);
	// `_pass_wells`: the shots in reach of a well bent toward it, those that came into a core handed
	// back in `_well_out`.
	int64_t well_pass(Object *manager, double delta);
	// The draw regions' hand-out (`DrawRegions`: `_count`, `_write`): each region's rows counted, and
	// each row copied into its region's buffer, by the place its square lies in.
	void region_counts(Object *regions, const PackedFloat32Array &rows, int64_t count);
	void region_rows(Object *regions, const PackedFloat32Array &rows, int64_t count);

	// The sparks the drawn shots give off (`ProjectileDraw._give_off_sparks`; spark_roll.h).
	bool spark_configure(const Dictionary &config) { return _sparks.configure(config); }
	int64_t give_off_sparks(const Array &arrays, const PackedFloat32Array &births, int64_t count, int64_t state, int64_t moments, double fraction,
			double span, double sim_time, int64_t live) {
		return _sparks.give_off(arrays, births, count, state, moments, fraction, span, sim_time, live);
	}
	int64_t spark_state() const { return _sparks.state(); }

protected:
	static void _bind_methods();

private:
	// The threads a loop runs on (jobs.h).
	int _width = 1;
	// The kernel's own memory between calls (the .cpp): the drawing's counts and tail plans.
	struct Scratch;
	Scratch *_scratch = nullptr;

	void homing_pass(Object *manager, int64_t first, int64_t count, double delta);
	// The draw batches' instance data (BATCH_* of the manager, `_batch_total` of them, growing with
	// its card bodies), handed to the MultiMeshes.
	std::vector<PackedFloat32Array> _buffers;
	// The hazard rows a question met (hazards_near.cpp): scratch, filled and read within one call.
	std::vector<int32_t> _hazard_rows;
	HazardKeep *_hazard_keep = nullptr;
	void free_hazard_keep();
	BirthKeep *_birth_keep = nullptr;
	void free_birth_keep();
	AskKeep *_ask_keep = nullptr;
	void free_ask_keep();
	// The halves of the hazards a way search shuts (hazards_near.cpp, `close_hazards`): scratch.
	std::vector<Vector2> _hazard_halves;
	SparkRoll _sparks;
};

} // namespace godot
