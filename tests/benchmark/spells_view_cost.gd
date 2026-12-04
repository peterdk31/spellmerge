extends SceneTree
## Times what the views read of the spell runtime (perf plan T4-10e, docs/milestones/perf-plan.md;
## core/spells/spells_view.gd): 16 staffs of four seats each holding a fan of beams in the combo
## arena (tests/content/spells/combo_arena.gd), a Feel and the HUD's panels over it. Each frame the
## arena steps once, then Feel's pass over the live beams (`FeelBeams._draw_live_beams`: the
## per-beam and per-point reads) and the HUD's staff rows (`step_staffs`) are timed. Prints `BENCH:`
## lines with the median and mean of each.
##
## `--detached` plays it with the runtime's view detached and also times the hand-over
## (`SpellRuntime.hand_views`, the copy a tick's end would make), and its beams' and animations'
## parts alone.
##
## godot --headless --path . --script res://tests/benchmark/spells_view_cost.gd [-- --frames=N --detached]

const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const NO_SAVE: String = "user://bench_spells_view_none.json"
const DT: float = 1.0 / 60.0
const WARMUP: int = 30
const FRAMES: int = 600
const HANDS: Array[Vector2] = [Vector2(0.0, -120.0), Vector2(0.0, 120.0), Vector2(420.0, -120.0), Vector2(420.0, 120.0)]


func _initialize() -> void:
	await process_frame
	var frames: int = FRAMES
	var detached: bool = false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):
			frames = arg.trim_prefix("--frames=").to_int()
		elif arg == "--detached":
			detached = true
	var arena := ArenaScript.new(root)
	var spells: SpellRuntime = arena.spells
	var feel := FeelScript.new()
	var preset := FeelPresetScript.new()
	preset.hit_sound = &""
	feel.events = arena.bus
	feel.registry = arena.registry
	feel.actors = arena.projectiles.actors
	feel.drive_engine = false
	feel.preset = preset
	feel.projectiles = arena.projectiles
	feel.spells = spells
	root.add_child(feel)
	var hud := (load(HUD_SCENE_PATH) as PackedScene).instantiate() as HudScript
	hud.events = arena.bus
	hud.settings = SettingsFile.new(NO_SAVE)
	var focus := UIFocusScript.new()
	hud.ui_focus = focus
	hud.spells = spells
	root.add_child(hud)
	for player in 4:
		arena.bus.player_joined.emit(player)
	arena.bus.room_entered.emit(&"arena_01", 0)
	for player in 4:
		arena.place_caster(player, HANDS[player])
		spells.set_aim(player, HANDS[player], HANDS[player].direction_to(Vector2(210.0, 0.0)), HANDS[player])
		for staff in SpellLimits.STAFFS:
			var cards: Array = ["plus_three", "hold", "beam"]
			var compiled: CompiledStaff = arena.install_cards(player, staff, cards)
			var row: Array[StringName] = []
			row.assign(compiled.cards)
			arena.bus.staff_changed.emit(player, staff, spells.staff_view(row, ArenaScript.plain_staff(row.size())))
			arena.projectiles.set_anchor(player, HANDS[player])
			spells.press_staff(player, staff, HANDS[player], HANDS[player].direction_to(Vector2(210.0, float(staff - 2) * 30.0)), 1000.0)
	if detached and spells.has_method(&"detach_view"):
		spells.call(&"detach_view")
	var beams_usec := PackedInt64Array()
	var hud_usec := PackedInt64Array()
	var hand_usec := PackedInt64Array()
	for frame in WARMUP + frames:
		arena.run(DT)
		if detached and spells.has_method(&"hand_views"):
			var before: int = Time.get_ticks_usec()
			spells.call(&"hand_views")
			if frame >= WARMUP:
				hand_usec.append(Time.get_ticks_usec() - before)
		var start: int = Time.get_ticks_usec()
		feel._job_beams._draw_live_beams(DT)
		var drawn: int = Time.get_ticks_usec()
		hud.step_staffs()
		var told: int = Time.get_ticks_usec()
		if frame >= WARMUP:
			beams_usec.append(drawn - start)
			hud_usec.append(told - drawn)
	var on: int = CarrierBeam.of(spells).beam_count()
	var how: String = " (detached)" if detached else ""
	print("BENCH: Feel's live beams a frame%s, %d beams on, %d frames: %s" % [how, on, frames, _line(beams_usec)])
	print("BENCH: the HUD's staff rows a frame%s, 16 rows: %s" % [how, _line(hud_usec)])
	if not hand_usec.is_empty():
		print("BENCH: the views' hand-over a tick, %d beam rows of %d points: %s" % [CarrierBeam.of(spells).beam_slots(), CarrierBeam.of(spells)._bm_stride, _line(hand_usec)])
		# Its parts alone, into scratch views of their own.
		var beam_rows: BeamView = BeamView.new()
		beam_rows.hold_own()
		var seen := StaffPosesSeen.new()
		var part_beams := PackedInt64Array()
		var part_poses := PackedInt64Array()
		for n in 400:
			var a: int = Time.get_ticks_usec()
			CarrierBeam.of(spells).read_view(beam_rows, true)
			var b: int = Time.get_ticks_usec()
			seen.copy_from(spells.poses(), spells._clock, spells._aim_dir)
			var c: int = Time.get_ticks_usec()
			part_beams.append(b - a)
			part_poses.append(c - b)
		print("BENCH:   of it, the beams' rows: %s" % _line(part_beams))
		print("BENCH:   of it, the staff animations: %s" % _line(part_poses))
	hud.free()
	focus.free()
	feel.free()
	arena.free_all()
	quit(0)


## The median and mean of `samples` (microseconds), as words.
static func _line(samples: PackedInt64Array) -> String:
	samples.sort()
	var total: float = 0.0
	for value in samples:
		total += float(value)
	return "median %d us, mean %.1f us" % [samples[samples.size() / 2], total / float(samples.size())]
