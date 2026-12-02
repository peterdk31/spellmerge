extends "res://tests/support/suite.gd"
## Feel's reaction and arc looks read from the hit table (perf plan H3d) show what they showed when
## they were heard in the tick, frame for frame: two Feels on buses of their own hear the same ticks
## (hits and their damage as rows, as since H2, statuses heard in the tick, reactions and discharge
## arcs among them), one with the reactions and arcs sent as before (no row: shown as heard), one
## with each its row first, as Combat sends them now. After every drawn frame every live flash
## (slot, kind, place, way, colour, ramp, size, look, age, time, length) and every reaction name
## (slot, text, place, colour, time left) is compared. The looks are view only.

const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")

const DT: float = 1.0 / 60.0
const FRAMES: int = 90
## Ticks a drawn frame (a slow frame runs several).
const TICKS: int = 2
const REACTIONS: Array[StringName] = [&"shatter", &"thaw", &"flare", &"kindle", &"rift", &"stillness", &"discharge", &"overload"]


## One side: its bus, manager, Feel and bodies.
class TwinFeel:
	var bus: EventsScript
	var mgr: ManagerScript
	var feel: FeelScript
	var enemies: Array[Actor] = []
	## Whether its reactions and arcs are rows (the new way) or sent by hand (as before).
	var rows: bool = false


var _sides: Array[TwinFeel] = []


func after_each() -> void:
	for side in _sides:
		for enemy in side.enemies:
			if is_instance_valid(enemy):
				enemy.free()
	_sides.clear()


func _side(rows: bool) -> TwinFeel:
	var side := TwinFeel.new()
	side.rows = rows
	side.bus = own(EventsScript.new()) as EventsScript
	side.mgr = own(ManagerScript.new()) as ManagerScript
	side.mgr.events = side.bus
	side.mgr.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	var actors := own(ActorSeats.table()) as ActorSeats.ActorsScript
	side.feel = own(FeelScript.new()) as FeelScript
	var preset := FeelPresetScript.new()
	preset.hit_sound = &""
	side.feel.events = side.bus
	side.feel.actors = actors
	side.feel.drive_engine = false
	side.feel.preset = preset
	side.feel.projectiles = side.mgr
	root.add_child(side.feel)
	side.feel._rng.seed = 7
	for i in 6:
		var enemy := Actor.new()
		enemy.data = EnemyBase.new()
		enemy.data.hit_color = Color.from_hsv(float(i) / 6.0, 0.7, 0.9)
		enemy.id = ActorSeats.enemy(actors)
		root.add_child(enemy)
		Actor.set_place_of(enemy, Vector2(80.0 + 80.0 * float(i), 120.0 + 30.0 * float(i % 2)))
		side.enemies.append(enemy)
	_sides.append(side)
	return side


## A tick's events, the same on both sides: a hit and its damage (rows), statuses (heard in the
## tick), and now and then a reaction (with a discharge's arc) on the hit body, and with `cues` a
## cue heard in the tick after it.
func _tick(side: TwinFeel, tick: int, cues: bool) -> void:
	var table: HitTable = side.mgr.hit_table
	side.mgr.step(DT)
	var enemy: Actor = side.enemies[tick % side.enemies.size()]
	var caster: int = tick % 4
	var at: Vector2 = enemy.global_position + Vector2(-8.0, 0.0)
	table.told = table.write(caster, enemy, at, Vector2.RIGHT, 0, -1, 1, &"", 0, Color.WHITE, 0)
	side.bus.projectile_impact.emit(caster, enemy, at, Vector2.RIGHT)
	table.told = table.write_damage(caster, enemy, enemy.id, enemy.global_position, 3.0, &"shot", -1, &"", enemy.data.hit_color)
	side.bus.hit_landed.emit(caster, enemy, 3.0, enemy.global_position, &"shot", -1, &"")
	side.bus.damage_dealt.emit(caster, enemy, 3.0, enemy.global_position)
	table.told = -1
	if tick % 3 == 0:
		side.bus.status_applied.emit(caster, enemy, &"burn")
	if tick % 2 == 1:
		var id: StringName = REACTIONS[(tick / 2) % REACTIONS.size()]
		var centre: Vector2 = enemy.global_position + Vector2(0.0, -6.0)
		if side.rows:
			table.told = table.write_reaction(caster, id, centre, -1, 0, 0)
		side.bus.reaction_triggered.emit(caster, id, centre, -1)
		table.told = -1
		if id == &"discharge":
			var to: Vector2 = side.enemies[(tick + 1) % side.enemies.size()].global_position
			if side.rows:
				table.told = table.write_arc(caster, centre, to)
			side.bus.discharge_arc.emit(caster, centre, to)
			table.told = -1
		# A status heard in the tick after the reaction (the reacting hit's own).
		side.bus.status_applied.emit(caster, side.enemies[(tick + 2) % side.enemies.size()], &"chill")
		if cues:
			# A cue Feel still plays as it is heard (a barrier's block), sent after the reaction.
			side.bus.cue_shown.emit(caster, &"shield_block", centre, Vector2.UP, 0.0, Color.WHITE, 0)


## What Feel shows now: every live flash and every reaction name.
func _shown(feel: FeelScript) -> Array:
	var out: Array = []
	for slot in feel.effect_slots:
		if feel._flash_seconds[slot] > 0.0:
			out.append(["flash", slot, feel._flash_kind[slot], feel._flash_at[slot], feel._flash_dir[slot], feel._flash_core[slot], feel._flash_ramp[slot], feel._flash_zoom[slot], feel._flash_look[slot], feel._flash_age[slot], feel._flash_seconds[slot], feel._flash_length[slot]])
	for i in FeelScript.REACTION_SLOTS:
		if feel._label_left[i] > 0.0:
			var label: Label = feel._labels[i]
			out.append(["name", i, label.text, label.global_position, label.modulate, label.visible, feel._label_left[i]])
	return out


func _unslotted(shown: Array) -> Array:
	var out: Array = []
	for row: Array in shown:
		var copy: Array = row.duplicate()
		copy.remove_at(1)
		out.append(str(copy))
	out.sort()
	return out


## Both sides through FRAMES drawn frames of TICKS ticks each, what they show compared after each:
## slot for slot (`slotted`: the flashes drawn in the same order), else as the same looks.
func _compare(cues: bool, slotted: bool) -> void:
	var before: TwinFeel = _side(false)
	var after: TwinFeel = _side(true)
	var tick: int = 0
	var shown_names: int = 0
	var shown_flashes: int = 0
	for frame in FRAMES:
		for i in TICKS:
			_tick(before, tick, cues)
			_tick(after, tick, cues)
			tick += 1
		# The tick's end, by hand (no Tick steps these managers): Feel hands nothing over itself.
		before.mgr.hand_views()
		after.mgr.hand_views()
		before.feel.step(DT)
		after.feel.step(DT)
		var was: Array = _shown(before.feel) if slotted else _unslotted(_shown(before.feel))
		var now: Array = _shown(after.feel) if slotted else _unslotted(_shown(after.feel))
		check_equal(now.size(), was.size(), "frame %d: as many looks" % frame)
		for i in mini(was.size(), now.size()):
			if now[i] != was[i]:
				check_equal(now[i], was[i], "frame %d: look %d as before" % [frame, i])
				break
		shown_names = maxi(shown_names, after.feel.live_labels())
		shown_flashes = maxi(shown_flashes, after.feel.flashes_of(&"puff"))
	check(shown_names > 0, "reaction names were shown")
	check(shown_flashes > 0, "and their puffs")


## Among the frame's rows (hits, damage) and the statuses heard in the tick, the reactions and arcs
## take the same flash slots as before, so they are drawn in the same order too (oldest first).
func test_reaction_and_arc_rows_show_as_heard_in_the_tick_slot_for_slot() -> void:
	_compare(false, true)


## A cue Feel still plays as it is heard, sent after a reaction in the same tick, now takes its
## flash before the reaction's (the reaction's is the frame's): the same looks, frame for frame;
## only where two such flashes overlap is the one drawn over the other another (as for the hits'
## rows since H2).
func test_with_cues_heard_in_the_tick_the_same_looks_show_frame_for_frame() -> void:
	_compare(true, false)
