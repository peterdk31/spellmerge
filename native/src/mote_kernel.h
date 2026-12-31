// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// The motes' trail births in native code (native/README.md): MoteKernel writes a frame's births
// (core/projectiles' `spark_births`) into the mote ring's rows, as `Motes.give_off` and the
// one-mote `burst` it calls do (gameplay/feel/mote.gd). As the other kernels, each method works on
// the pool's own packed arrays in place for one call, calls no script meanwhile, and does what the
// GDScript does, to the bit; the GDScript stays the reference and the fallback
// (tests/gameplay/feel/test_native_motes.gd runs both side by side).
//
// Two calls a frame: `key_births` names each birth's (spell tag, look kind) pair and lists the
// pairs once, so GDScript looks up the kinds of each pair once (`card_kinds.gd`, a script); then
// `give_off` picks a kind for each birth and writes its row. The settling motes' marks are handed
// back in a list (`_settle_out`), since the mark layer is a script.
//
// And the motes drawn by room (the performance pass, 2026-11-20): `region_rows` copies the rows
// written since the last step into their rooms' chunks, as `MoteRegions._hand` does, and
// `squeeze_chunks` moves each chunk's live rows down over its gone ones, as `MoteRegions._squeeze`.

#pragma once

#include "birth_rows.h"

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/vector3.hpp>

#include <vector>

namespace godot {

class MoteKernel : public RefCounted {
	GDCLASS(MoteKernel, RefCounted)

public:
	MoteKernel();
	// The pool's numbers (`Motes.native_config()`); false when one is missing.
	bool configure(const Dictionary &config);
	// One line for each member of `motes` this kernel reads that is missing or of another type.
	PackedStringArray check_fields(Object *motes) const;
	// The first `count` births of `given`: each one's pair in `_birth_pair`, and the pairs, once
	// each, in `_pair_key` (tag * PAIR_LAYERS + the kind + 1; the streak's kind is -1). Returns
	// how many pairs.
	int64_t key_births(Object *motes, const PackedFloat32Array &given, int64_t count);
	// `Motes.give_off(given, count)`, with the kinds of pair p at `_pair_kinds[_pair_from[p]]`, of
	// `_pair_size[p]`. Returns how many settles it handed back in `_settle_out`.
	int64_t give_off(Object *motes, const PackedFloat32Array &given, int64_t count, bool has_marks);
	// One line for each member of the motes' regions (`MoteRegions`) the hand-out reads that is
	// missing or of another type, and for its numbers when they are not the kernel's.
	PackedStringArray check_regions(Object *regions) const;
	// `MoteRegions._hand(motes, from, count, now)`: the ring's rows from `from` handed to their
	// rooms' chunks (gameplay/feel/mote_regions.gd). Returns how many rows were handed out.
	int64_t region_rows(Object *regions, Object *motes, int64_t from, int64_t count, double now);
	// `MoteRegions.squeeze(now)`: the chunks due squeezed of their gone rows (gameplay/feel/
	// mote_regions.gd). Returns how many it squeezed, -1 when it refused the call.
	int64_t squeeze_chunks(Object *regions, double now);
	// At the module's end (register_types.cpp).
	static void free_names();

	// Feel's other per-frame loops (the performance pass, 2026-11-28), in feel_loops.cpp: the
	// flashes' rows, the world's stirs and a room's mist parting (see there). On this class, the one
	// Feel's native loops have (core/native/native.gd makes the listed classes alone).
	// The flashes' numbers (`FeelFlashes.set_native`); false when one is missing.
	bool configure_flashes(const Dictionary &config);
	// One line for each member of `flashes` the flash loops read that is missing or of another type.
	PackedStringArray check_flash_fields(Object *flashes) const;
	// `FeelFlashes._find_special(effect_slots)`: returns how many slots it listed in `_flash_special_slots`.
	int64_t find_special(Object *flashes, int64_t effect_slots);
	// `FeelFlashes._write_rows(real_delta, next_flash, effect_slots)`.
	void write_rows(Object *flashes, double real_delta, int64_t next_flash, int64_t effect_slots);
	// The stirs' numbers (`Stirs.set_native`); false when one is missing.
	bool configure_stirs(const Dictionary &config);
	// One line for each member of `stirs` the stir step reads that is missing or of another type.
	PackedStringArray check_stir_fields(Object *stirs) const;
	// `Stirs._read(births, count)` then `Stirs._ease(delta)`, the cells whose shown way changed listed
	// in `_changed` (in the live list's order); returns how many.
	int64_t stir_step(Object *stirs, const PackedFloat32Array &births, int64_t count, double delta);
	// The mist parting's numbers (`MistParting.set_native`); false when one is missing.
	bool configure_parting(const Dictionary &config);
	// One line for each member of `parting` the parting reads that is missing or of another type.
	PackedStringArray check_parting_fields(Object *parting) const;
	// `MistParting.work(delta, feet, count)`, the cells whose parting changed listed in `_changed`
	// (in the live list's order); returns how many.
	int64_t part_work(Object *parting, double delta, const PackedVector2Array &feet, int64_t count);

	// The wisps' look (the owner, 2026-12-17), in wisp_looks.cpp: `WispLooks.step`'s loop.
	// Its numbers (`WispLooks.native_numbers()`); false when one is missing.
	bool configure_wisps(const Dictionary &config);
	// One line for each member of the look, its view and its births (null: not checked) that
	// `wisp_rows` reads and is missing or of another type.
	PackedStringArray check_wisp_fields(Object *looks, Object *view, Object *births) const;
	// `WispLooks.step`'s loop from wisp `from` of `view`, its rows into the look's `_rows` from its
	// `_count` and its trails into `births` (null: none). Returns the wisp it hands back to GDScript
	// (its caster's ramp not asked this frame, or its row past the look's lists), or `view.wisps`.
	int64_t wisp_rows(Object *looks, Object *view, Object *births, int64_t from);

	// The saw discs' look (the owner, 2026-12-17), in saw_looks.cpp: `SawLooks.step`'s loop.
	// Its numbers (`SawLooks.native_numbers()`); false when one is missing.
	bool configure_saws(const Dictionary &config);
	// One line for each member of the look, its view and its births (null: not checked) that
	// `saw_rows` reads and is missing or of another type.
	PackedStringArray check_saw_fields(Object *looks, Object *view, Object *births) const;
	// `SawLooks.step`'s loop from disc `from` of `view`, `real_delta` seconds after the last frame:
	// its rows into the look's `_rows` and this frame's lists, its trails and sparks into `births`
	// (null: none). Returns the disc it hands back to GDScript (its caster's ramp not asked this
	// frame), or `view.discs`; `from` when it cannot run (logged), and GDScript draws that disc.
	int64_t saw_rows(Object *looks, Object *view, Object *births, int64_t from, double real_delta);

	// The Pulses' rings' motes, in pulse_looks.cpp: `PulseRings._ring`.
	// Its numbers (`PulseRings.native_numbers()`); false when one is missing.
	bool configure_pulses(const Dictionary &config);
	// One line for each member of the view and its births (null: not checked) that `pulse_ring`
	// reads and is missing or of another type.
	PackedStringArray check_pulse_fields(Object *view, Object *births) const;
	// Ring `r` of `view`, its edge swept from `was` in `delta` seconds, its caster's ramp `ramp`: its
	// motes into `births`. False once the frame's births are taken.
	bool pulse_ring(Object *view, int64_t r, double was, double delta, int64_t ramp, Object *births);

	// The portals' look (the owner, 2026-12-17), in portal_looks.cpp: `PortalLook.step`'s loop.
	// Its numbers (`PortalLook.native_numbers()`); false when one is missing.
	bool configure_portals(const Dictionary &config);
	// One line for each member of the look, its motes, the view and the views' boxes (null: not
	// checked) that `portal_rows` reads and is missing or of another type.
	PackedStringArray check_portal_fields(Object *looks, Object *motes, Object *view, Object *boxes) const;
	// `PortalLook.step`'s loop from portal `from` of `view`: its lenses into the look's `_rows` from
	// its `gates_drawn`, its motes' rows into `motes`' `_buffer` from its `rows` (`kind` -1: none),
	// only the gates in a box of `boxes` (null: all). Returns the portal it hands back to GDScript
	// (its caster and look's colours not asked this frame, or its rows past the room), or
	// `view.portals`; `from` when it cannot run (logged), and GDScript draws that portal.
	int64_t portal_rows(Object *looks, Object *motes, Object *view, Object *boxes, int64_t kind, int64_t from);

	// The live beams' look (the owner, 2026-12-17), in beam_looks.cpp: `BeamLooks.step`'s loop.
	// Its numbers (`BeamLooks.native_numbers()`); false when one is missing.
	bool configure_beams(const Dictionary &config);
	// One line for each member of the look, the view, a union and the births (null: not checked)
	// that `beam_rows` reads and is missing or of another type.
	PackedStringArray check_beam_fields(Object *looks, Object *view, Object *union_, Object *births) const;
	// `BeamLooks.step`'s loop from beam `from` of `view`, `real_delta` seconds after the last frame:
	// each live beam into its pair's union (`BeamUnion.add`), its motes into `births` (null: none).
	// Returns the beam it hands back to GDScript (its spell and caster not asked this frame, or its
	// union without room for it), or `view.rows`; `from` when it cannot run (logged), and GDScript
	// draws that beam.
	int64_t beam_rows(Object *looks, Object *view, Object *births, int64_t from, double real_delta);

	// A black hole's arms (the owner, 2026-12-17), in hole_looks.cpp: `HoleArms.step` and its
	// `draw`. Its numbers (`HoleArms.native_numbers()`); false when one is missing.
	bool configure_holes(const Dictionary &config);
	// One line for each member of the arms and of a placed motes' batch (null: not checked) that
	// `hole_arms_step` and `hole_arms_draw` read and is missing or of another type.
	PackedStringArray check_hole_fields(Object *arms, Object *placed) const;
	// `HoleArms.step(now, delta, many)` with `track` -1, else its `_step_track(track, now, delta,
	// many)` alone; false when it cannot run (logged, nothing written), and GDScript steps them.
	bool hole_arms_step(Object *arms, double now, double delta, int64_t many, int64_t track);
	// `HoleArms.draw(placed, kind)` once `placed` holds room for the arms' `alive` motes past its
	// `rows`; false when it cannot run (logged, nothing written) or `placed` is short of room for
	// them (nothing written), and GDScript draws them.
	bool hole_arms_draw(Object *arms, Object *placed, int64_t kind);

	// The lobs' look (the owner, 2026-12-17), in lob_looks.cpp: `LobLooks.step`'s loop.
	// Its numbers (`LobLooks.native_numbers()`); false when one is missing.
	bool configure_lobs(const Dictionary &config);
	// One line for each member of the look, its view and its births (null: not checked) that
	// `lob_rows` reads and is missing or of another type.
	PackedStringArray check_lob_fields(Object *looks, Object *view, Object *births) const;
	// `LobLooks.step`'s loop from lob `from` of `view`: each lob's colour, its ball's place into this
	// frame's lists, its trail into `births` (null: none) and its smoke's place and way into the
	// look's plume list. Returns the lob it hands back to GDScript (its caster's ramp not asked this
	// frame), or `view.lobs`; `from` when it cannot run (logged), and GDScript draws that lob.
	int64_t lob_rows(Object *looks, Object *view, Object *births, int64_t from);

	// The thunderbolts' look (the owner, 2026-12-20), in strike_looks.cpp: `ThunderboltLooks.step`'s
	// loop. Its numbers (`ThunderboltLooks.native_numbers()`); false when one is missing or wrong.
	bool configure_strikes(const Dictionary &config);
	// One line for each member of the look and its view (null: not checked) that `strike_rows` reads
	// and is missing or of another type.
	PackedStringArray check_strike_fields(Object *looks, Object *view) const;
	// `ThunderboltLooks.step`'s loop from bolt `from` of `view`: each bolt's colour, brightness and
	// segments into the look's lists. Returns the bolt it hands back to GDScript (its caster's ramp
	// not asked this frame), or `view.bolts`; `from` when it cannot run (logged), and GDScript makes
	// that bolt's rows.
	int64_t strike_rows(Object *looks, Object *view, int64_t from);
	// `ThunderboltLooks._tris`: this frame's triangle lists (the glow, the core, the light on the
	// ground, the impact's flash and the floor's rings) from the look's segments and `view`'s bolts,
	// into the look's lists, which `_size_tris` made as long. False when it cannot run (logged), and
	// GDScript fills them.
	bool strike_tris(Object *looks, Object *view);

protected:
	static void _bind_feel_methods();
	static void _make_feel_names();
	static void _free_feel_names();
	static void _bind_wisp_methods();
	static void _make_wisp_names();
	static void _free_wisp_names();
	static void _bind_saw_methods();
	static void _make_saw_names();
	static void _free_saw_names();
	static void _bind_pulse_methods();
	static void _make_pulse_names();
	static void _free_pulse_names();
	static void _bind_portal_methods();
	static void _make_portal_names();
	static void _free_portal_names();
	static void _bind_beam_methods();
	static void _make_beam_names();
	static void _free_beam_names();
	static void _bind_hole_methods();
	static void _make_hole_names();
	static void _free_hole_names();
	static void _bind_lob_methods();
	static void _make_lob_names();
	static void _free_lob_names();
	static void _bind_strike_methods();
	static void _make_strike_names();
	static void _free_strike_names();
	// `BeamLooks._thin` of the `all` points from `points`, into `_b_thin_keep`.
	void _thin_beam(const Vector2 *points, int64_t all);


protected:
	static void _bind_methods();

private:
	bool _ready = false;
	int64_t _chunk = 0, _stride = 0, _birth_stride = 0, _settle_stride = 0;
	int64_t _row_vx = 0, _row_born = 0, _row_x = 0, _row_vy = 0, _row_vz = 0, _row_y = 0;
	int64_t _row_source = 0, _row_kind = 0, _row_life = 0, _row_height = 0, _row_core = 0, _row_seed = 0;
	int64_t _spark_x = 0, _spark_y = 0, _spark_back_x = 0, _spark_back_y = 0, _spark_kind = 0;
	int64_t _spark_ramp = 0, _spark_look = 0, _spark_core = 0, _spark_tag = 0, _spark_tag_bits = 0;
	int64_t _spark_flag_step = 0, _spark_flag_shift = 0;
	int64_t _spark_streak = 0, _pair_layers = 0;
	int64_t _enemy_source = 0, _exact_source = 0, _look_enemy_ramp = 0, _look_exact = 0;
	double _life_max = 0.0, _height_max = 0.0, _source_code = 0.0, _kind_code = 0.0, _trail_speed = 0.0;
	int64_t _look_layers = 0;
	// feel_loops.cpp's numbers.
	bool _flashes_ready = false;
	int64_t _flash_stride = 0, _kind_arc = 0, _kind_status = 0, _kind_shell = 0, _kind_fireball = 0;
	int64_t _table = 0, _table_code = 0;
	double _grid = 0.0, _blast_span = 0.0, _arc_across = 0.0, _arc_margin = 0.0, _from = 0.0, _span = 0.0;
	bool _stirs_ready = false;
	int64_t _field_w = 0, _field_h = 0, _births_read = 0, _stir_birth_stride = 0;
	int64_t _stir_spark_x = 0, _stir_spark_y = 0, _stir_back_x = 0, _stir_back_y = 0;
	bool _parting_ready = false;
	double _reach = 0.0, _reach_down = 0.0, _feet_drop = 0.0, _open_rate = 0.0, _close_rate = 0.0, _closed = 0.0;
	double _cell = 0.0, _pass_push = 0.0, _shown_rate = 0.0, _wake_half = 0.0, _faded = 0.0;
	// wisp_looks.cpp's numbers.
	bool _wisps_ready = false;
	double _w_fade_in = 0.0, _w_quad = 0.0, _w_flicker = 0.0, _w_flicker_rate = 0.0, _w_flicker_rate_2 = 0.0;
	double _w_spark_rate = 0.0, _w_trail_step = 0.0;
	int64_t _w_stride = 0;
	spellmerge::BirthLayout _w_births;
	// saw_looks.cpp's numbers.
	bool _saws_ready = false;
	double _s_pad = 0.0, _s_grow = 0.0, _s_grow_from = 0.0, _s_fade_from = 0.0, _s_fade_to = 0.0;
	double _s_spark_rate = 0.0, _s_trail_step = 0.0;
	int64_t _s_stride = 0;
	spellmerge::BirthLayout _s_births;
	// pulse_looks.cpp's numbers.
	bool _pulses_ready = false;
	int64_t _r_segments = 0, _r_emitting_mask = 0;
	double _r_sparks = 0.0, _r_infused = 0.0, _r_particles = 0.0, _r_trail_area = 0.0;
	spellmerge::BirthLayout _r_births;
	// portal_looks.cpp's numbers.
	bool _portals_ready = false;
	int64_t _p_stride = 0, _p_loose = 0, _p_mote_stride = 0, _p_quads = 0, _p_loose_motes = 0, _p_key_span = 0;
	int64_t _p_row_lip = 0, _p_row_loose = 0, _p_row_line = 0, _p_row_mouth = 0, _p_row_right = 0, _p_row_flip = 0;
	double _p_open_tall = 0.0, _p_open_wide_from = 0.0, _p_open_wide = 0.0, _p_close = 0.0, _p_close_wide = 0.0;
	double _p_close_tall = 0.0, _p_radius = 0.0, _p_half_tall = 0.0, _p_half_wide = 0.0, _p_gate_pad = 0.0;
	double _p_loose_reach = 0.0, _p_line_step = 0.0, _p_seen_margin = 0.0, _p_source_code = 0.0, _p_kind_code = 0.0;
	// beam_looks.cpp's numbers, and its scratch (grown to the most seen, never an array of an
	// object's: a path, a long path's thinning, each pair's spell and union in a call).
	struct BeamNumbers {
		bool ready = false;
		int64_t points = 0, particles_most = 0, emitting_mask = 0, numbers = 0;
		int64_t n_flare = 0, n_seconds = 0, n_flare_share = 0, n_flicker_depth = 0, n_flicker_rate = 0, n_alpha = 0;
		int64_t row = 0, b_ends = 0, b_shape = 0, b_core = 0, b_look = 0, b_kind = 0, b_infusions = 0, infusions_most = 0;
		int64_t seg_texels = 0, segs_a_row = 0, s_ends = 0, s_shape = 0, s_who = 0, s_width = 0;
		int64_t f_first = 0, f_last = 0, f_cut_before = 0, f_cut_after = 0, look_channel_bits = 0;
		double width = 0.0, splash_rate = 0.0, splash_fade = 0.0, particle_rate = 0.0, hold_lifetime = 0.0;
		double soft = 0.0, fade_gives = 0.0, piece_most = 0.0;
		spellmerge::BirthLayout births;
	};
	BeamNumbers _b;
	// hole_looks.cpp's numbers.
	struct HoleNumbers {
		bool ready = false;
		int64_t motes = 0, arms = 0, stride = 0, row_vx = 0, row_born = 0, row_x = 0, row_vy = 0, row_vz = 0;
		int64_t row_y = 0, row_source = 0, row_kind = 0, row_life = 0, row_height = 0, row_core = 0, row_seed = 0;
		double fall_time = 0.0, arm_spin = 0.0, birth_spin = 0.0, jitter = 0.0, fall_far = 0.0, fall_near = 0.0;
		double swirl = 0.0, steer = 0.0, tight = 0.0, mote_life = 0.0, life = 0.0, far_age = 0.0;
		double source_code = 0.0, kind_code = 0.0, life_max = 0.0;
	};
	HoleNumbers _h;
	// lob_looks.cpp's numbers.
	bool _lobs_ready = false;
	double _l_trail_step = 0.0, _l_gravity = 0.0;
	spellmerge::BirthLayout _l_births;
	// strike_looks.cpp's numbers, and a shape's bends (scratch, as many as its steps and one).
	struct StrikeNumbers {
		bool ready = false;
		int64_t steps = 0, stack_most = 0, forks_least = 0, forks_more = 0, fork_steps = 0, fork_from = 0, fork_span = 0;
		int64_t seg_most = 0, strands = 0;
		double sky = 0.0, jag = 0.0, top_stray = 0.0, keep = 0.0, grow = 0.0, full_end = 0.0, flick_a = 0.0, flick_b = 0.0;
		double xfade = 0.0, flick_bright = 0.0, flick_span = 0.0, core = 0.0, glow = 0.0, glow_alpha = 0.0, core_tint = 0.0;
		double stack_core = 0.0, stack_glow = 0.0, braid = 0.0, turns = 0.0, meet = 0.0, braid_core = 0.0, braid_glow = 0.0;
		double braid_tint = 0.0, extra_alpha = 0.0, extra_core = 0.0, extra_jag = 0.0, fork = 0.0, fork_core = 0.0;
		double white_r = 0.0, white_g = 0.0, white_b = 0.0;
		// `_tris`'s numbers.
		int64_t circle = 0, bloom_rings = 0;
		double feather = 0.0, ring_time = 0.0, ring_line = 0.0, ring_alpha = 0.0, ring_inner = 0.0, ring_inner_alpha = 0.0;
		double ground_glow = 0.0, ground_alpha = 0.0, bloom_white = 0.0, light_mid = 0.0, light_half = 0.0, light_edge = 0.0;
		double flash = 0.0, flash_time = 0.0, flash_alpha = 0.0, flash_mid = 0.0, flash_half = 0.0, flash_edge = 0.0;
		double glow_outer = 0.0, glow_outer_alpha = 0.0;
	};
	StrikeNumbers _s;
	// A circle's sides' directions (`ThunderboltLooks._round`): x then y of each.
	std::vector<double> _s_round;
	std::vector<double> _s_xs;
	std::vector<Vector3> _b_path;
	std::vector<uint8_t> _b_thin_keep;
	std::vector<float> _b_thin_turn, _b_thin_sorted;
	std::vector<const Object *> _b_pair_spell;
	std::vector<int64_t> _b_pair_union;
};

} // namespace godot
