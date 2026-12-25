extends "res://tests/support/suite.gd"
## A death's break into motes given off when the hit table's rows are read (perf plan H3d2) gives off
## the motes it gave off when it was heard in the tick, frame for frame: two Feels on buses of their
## own hear the same ticks (hits, their damage and deaths as rows, now and then a reaction before a
## death as a row, statuses heard in the tick), the
## dead body freed before the frame as the tick frees it. One gives off each death's break as it is
## heard (as before: the kept break at once), the other when it reads the rows, as Feel does now.
## After every drawn frame every mote row written (each float of its data, and how many) and every
## live flash (slot, kind, place, way, colour, ramp, size, look, age, time) is compared.

const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

const DT: float = 1.0 / 60.0
const FRAMES: int = 40
## Ticks a drawn frame (a slow frame runs several).
const TICKS: int = 2

var registry: RegistryScript


## One side: its bus, manager, Feel and actor table.
class TwinFeel:
	var bus: EventsScript
	var mgr: ManagerScript
	var feel: FeelScript
	var actors: ActorSeats.ActorsScript
	var bodies: Array[Actor] = []
	## Whether its deaths' breaks wait for the rows (the new way) or are given off as heard.
	var later: bool = false


func before_each() -> void:
	registry = own(RegistryScript.new()) as RegistryScript
	registry.scan()


func _side(later: bool) -> TwinFeel:
	var side := TwinFeel.new()
	side.later = later
	side.bus = own(EventsScript.new()) as EventsScript
	side.mgr = own(ManagerScript.new()) as ManagerScript
	side.mgr.events = side.bus
	side.mgr.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	side.actors = own(ActorSeats.table()) as ActorSeats.ActorsScript
	side.feel = own(FeelScript.new()) as FeelScript
	var preset := FeelPresetScript.new()
	preset.hit_sound = &""
	side.feel.events = side.bus
	side.feel.registry = registry
	side.feel.actors = side.actors
	side.feel.drive_engine = false
	side.feel.preset = preset
	side.feel.projectiles = side.mgr
	root.add_child(side.feel)
	return side


## A body of its own art (two frames of 4 x 4, the second shown) and colour, standing at `at`.
func _body(side: TwinFeel, at: Vector2, n: int) -> Actor:
	var image := Image.create_empty(8, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color.MAGENTA)
	for x in 4:
		for y in 4:
			image.set_pixel(4 + x, y, Color.from_hsv(float((n + y) % 7) / 7.0, 0.6, 0.4 + 0.15 * float(y)))
	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = ImageTexture.create_from_image(image)
	sprite.hframes = 2
	sprite.frame = 1
	sprite.flip_h = n % 2 == 1
	sprite.scale = Vector2(2.0, 2.0)
	var body := Actor.new()
	body.data = EnemyBase.new()
	body.data.hit_color = Color.from_hsv(float(n % 5) / 5.0, 0.7, 0.9)
	body.id = ActorSeats.enemy(side.actors)
	body.add_child(sprite)
	root.add_child(body)
	Actor.set_place_of(body, at)
	return body


## A tick's events, the same on both sides: a hit and its damage on a fresh body (rows), a status
## heard in the tick, and every other tick the body's death (its row, then `enemy_died` while it is
## told), the body freed before the frame.
func _tick(side: TwinFeel, tick: int, cues: bool = false) -> void:
	var table: HitTable = side.mgr.hit_table
	side.mgr.step(DT)
	var at: Vector2 = Vector2(60.0 + float((tick * 37) % 500), 80.0 + float((tick * 23) % 200))
	var body: Actor = _body(side, at, tick)
	side.bodies.append(body)
	var caster: int = tick % 4
	table.told = table.write(caster, body, at + Vector2(-8.0, 0.0), Vector2.RIGHT, 0, -1, 1, &"", 0, Color.WHITE, 0)
	side.bus.projectile_impact.emit(caster, body, at + Vector2(-8.0, 0.0), Vector2.RIGHT)
	table.told = table.write_damage(caster, body, body.id, at, 3.0, &"shot", -1, &"", body.data.hit_color)
	side.bus.hit_landed.emit(caster, body, 3.0, at, &"shot", -1, &"")
	side.bus.damage_dealt.emit(caster, body, 3.0, at)
	table.told = -1
	side.bus.status_applied.emit(caster, body, &"burn")
	if tick % 4 == 0:
		# A reaction on it first (perf plan H3d: shown as heard before, a row now), its motes before
		# the death's, as in the tick.
		if side.later:
			table.told = table.write_reaction(caster, &"thaw", at, -1, 0, 0)
		side.bus.reaction_triggered.emit(caster, &"thaw", at, -1)
		table.told = -1
	if tick % 2 == 0:
		table.told = table.write_death(caster, body, at, -1, Color.WHITE, 0, body.data.hit_color)
		side.bus.enemy_died.emit(caster, body, at, -1)
		table.told = -1
		if not side.later:
			# As before: the break given off as its death was heard.
			side.feel._job_hits._breaks_kept()
		if cues:
			# A cue Feel still plays as it is heard (a barrier's block, its sparks), after the death.
			side.bus.cue_shown.emit(caster, &"shield_block", at, Vector2.UP, 0.0, Color.WHITE, 0)


## The tick frees its dead (and here every other body too, once the frame has read them).
func _free_bodies(side: TwinFeel) -> void:
	for body in side.bodies:
		if is_instance_valid(body):
			body.free()
	side.bodies.clear()


## What Feel shows now: every mote row written, every live flash.
func _shown(feel: FeelScript) -> Array:
	var out: Array = []
	var motes: MotesScript = feel.motes()
	out.append(["motes", motes.next_row() if motes != null else -1])
	if motes != null:
		for row in motes.next_row():
			out.append(["mote", row, motes.row_data(row)])
	for slot in feel.effect_slots:
		if feel._flash_seconds[slot] > 0.0:
			out.append(["flash", slot, feel._flash_kind[slot], feel._flash_at[slot], feel._flash_dir[slot], feel._flash_core[slot], feel._flash_ramp[slot], feel._flash_zoom[slot], feel._flash_look[slot], feel._flash_age[slot], feel._flash_seconds[slot]])
	return out


func test_a_death_s_break_gives_off_the_same_motes_in_the_frame_as_in_the_tick() -> void:
	var before: TwinFeel = _side(false)
	var after: TwinFeel = _side(true)
	check(before.feel.motes() != null, "Feel has motes")
	var tick: int = 0
	for frame in FRAMES:
		for i in TICKS:
			_tick(before, tick)
			_tick(after, tick)
			tick += 1
		_free_bodies(before)
		_free_bodies(after)
		before.feel.step(DT)
		after.feel.step(DT)
		var was: Array = _shown(before.feel)
		var now: Array = _shown(after.feel)
		check_equal(now.size(), was.size(), "frame %d: as many motes and flashes" % frame)
		for i in mini(was.size(), now.size()):
			if now[i] != was[i]:
				check_equal(now[i], was[i], "frame %d: %s as before" % [frame, str(was[i][0])])
				break
	check(after.feel.motes().next_row() > 0, "the deaths gave off motes")


## A death row's break waits for the rows: nothing of it in the tick, all of it at the step.
func test_a_death_row_s_break_waits_for_the_step() -> void:
	var side: TwinFeel = _side(true)
	var motes: MotesScript = side.feel.motes()
	var body: Actor = _body(side, Vector2(100.0, 100.0), 0)
	var table: HitTable = side.mgr.hit_table
	var start: int = motes.next_row()
	table.told = table.write_death(0, body, body.global_position, -1, Color.WHITE, 0, body.data.hit_color)
	side.bus.enemy_died.emit(0, body, body.global_position, -1)
	table.told = -1
	check_equal(motes.next_row(), start, "no mote in the tick")
	check(side.feel._spectacle.broken_from() == body.get_node("Sprite").texture, "the body was read while it was there")
	body.free()
	side.feel.step(DT)
	check(motes.next_row() > start, "its motes at the step, though the body is gone")
	var rows: int = motes.next_row()
	side.feel.step(DT)
	check_equal(motes.next_row(), rows, "given off once: nothing more at the next step")
	check_equal(side.feel._dead_count, 0, "and forgotten")


## The motes of each kind written so far.
func _kinds(feel: FeelScript) -> Dictionary:
	var out: Dictionary = {}
	var motes: MotesScript = feel.motes()
	for row in motes.next_row():
		var k: int = roundi(motes.row_data(row)[MotesScript.ROW_KIND] * MotesScript.KIND_CODE)
		out[k] = int(out.get(k, 0)) + 1
	return out


## A cue Feel still plays as it is heard, sent after a death in the same tick, now gives off its
## motes before the death's (the death's are the frame's): as many motes of each kind every frame,
## but written in another order and so drawing other random numbers from the pool's (the owner's
## question in the PR).
func test_with_cues_heard_in_the_tick_as_many_motes_of_each_kind_show() -> void:
	var before: TwinFeel = _side(false)
	var after: TwinFeel = _side(true)
	var tick: int = 0
	for frame in FRAMES:
		for i in TICKS:
			_tick(before, tick, true)
			_tick(after, tick, true)
			tick += 1
		_free_bodies(before)
		_free_bodies(after)
		before.feel.step(DT)
		after.feel.step(DT)
		check_equal(after.feel.motes().next_row(), before.feel.motes().next_row(), "frame %d: as many motes" % frame)
		check_equal(_kinds(after.feel), _kinds(before.feel), "frame %d: of each kind" % frame)
	check(after.feel.motes().next_row() > 0, "the deaths and cues gave off motes")
