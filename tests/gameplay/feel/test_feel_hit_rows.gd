extends "res://tests/support/suite.gd"
## Feel's hit, damage, death, reaction and arc looks read from the projectile manager's hit table
## once a drawn frame (perf plan H2, H3d; the view's table, which the tick's rows are handed to as
## Feel reads here, with no Tick: T4-10b, test_feel_hit_view.gd): the events of a row (`HitTable.told`) are left to the
## rows, which Feel
## shows at its step's start as their events showed before, in the order sent, every tick's since
## the last step, with what each row took from its body while it was there (a killed body is gone
## by the frame). A hand-sent event (no row) is still shown at once. The rows are written here as
## the manager and Combat write them: each row, then its events while it is told.

const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")

const DT: float = 1.0 / 60.0
## A drawn frame short enough that nothing shown in it ends.
const FRAME: float = 0.001

var bus: EventsScript
var feel: FeelScript
var mgr: ManagerScript
var actors: ActorSeats.ActorsScript


func before_each() -> void:
	bus = own(EventsScript.new()) as EventsScript
	mgr = own(ManagerScript.new()) as ManagerScript
	mgr.events = bus
	mgr.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	feel = own(FeelScript.new()) as FeelScript
	var preset := FeelPresetScript.new()
	preset.hit_sound = &""
	feel.events = bus
	actors = own(ActorSeats.table()) as ActorSeats.ActorsScript
	feel.actors = actors
	feel.drive_engine = false
	feel.preset = preset
	feel.projectiles = mgr
	root.add_child(feel)


## An enemy of its own colour, an actor of the enemy ramp, not owned (a test frees it).
func _enemy(at: Vector2, colour: Color) -> Actor:
	var enemy := Actor.new()
	enemy.data = EnemyBase.new()
	enemy.data.hit_color = colour
	enemy.id = ActorSeats.enemy(actors)
	root.add_child(enemy)
	Actor.set_place_of(enemy, at)
	return enemy


## A shot's hit on `target` as the manager and Combat send it: its row and impact, then its damage's
## row and events.
func _hit(caster: int, target: Actor, at: Vector2, way: Vector2, damage: float) -> void:
	var table: HitTable = mgr.hit_table
	table.told = table.write(caster, target, at, way, 0, -1, 1, &"", 0, Color.WHITE, 0)
	bus.projectile_impact.emit(caster, target, at, way)
	table.told = table.write_damage(caster, target, target.id, target.global_position, damage, &"shot", -1, &"", target.data.hit_color)
	bus.hit_landed.emit(caster, target, damage, target.global_position, &"shot", -1, &"")
	bus.damage_dealt.emit(caster, target, damage, target.global_position)
	table.told = -1


## Its death as Combat sends it: its row, then `enemy_died` while it is told.
func _death(killer: int, enemy: Actor) -> void:
	var table: HitTable = mgr.hit_table
	table.told = table.write_death(killer, enemy, enemy.global_position, -1, Color.WHITE, 0, enemy.data.hit_color)
	bus.enemy_died.emit(killer, enemy, enemy.global_position, -1)
	table.told = -1


## A drawn frame after the rows written above: the manager hands its views over as a tick's end
## does (`ProjectileManager.hand_views`: no Tick steps this manager), then Feel steps. Feel hands
## nothing over itself (perf plan T4-10f).
func _frame() -> void:
	mgr.hand_views()
	feel.step(FRAME)


func test_a_row_s_hit_shows_at_the_step_as_its_events_did() -> void:
	var enemy: Actor = _enemy(Vector2(100.0, 50.0), Color("3b9bd9"))
	_hit(0, enemy, Vector2(92.0, 50.0), Vector2.RIGHT, 5.0)
	check_equal(feel.flashes_of(&"spray"), 0, "nothing in the tick")
	_frame()
	check_equal(feel.flashes_of(&"spray"), 1, "one spray at the step")
	var spray: Dictionary = feel.flash_info(&"spray")
	check((spray["dir"] as Vector2).is_equal_approx(Vector2.RIGHT), "along the shot")
	check((spray["at"] as Vector2).is_equal_approx(Vector2(92.0, 50.0)), "from the point it struck")
	check_equal(spray["core"], Color("3b9bd9"), "in the body's own colour")
	check_equal(mgr.hit_view.rows, 0, "the rows forgotten once read")
	check_equal(mgr.hit_table.rows, 0, "and handed over: none left in the tick's table")
	check(mgr.hit_view.held, "and the view's table kept for Feel from tick to tick")
	check(not mgr.hit_table.held, "never the tick's")
	enemy.free()


func test_a_killed_body_s_look_shows_after_it_is_gone() -> void:
	var enemy: Actor = _enemy(Vector2(100.0, 50.0), Color("3b9bd9"))
	_hit(0, enemy, Vector2(92.0, 50.0), Vector2.RIGHT, 5.0)
	_death(0, enemy)
	# The tick frees the dead body before the frame is drawn.
	enemy.free()
	_frame()
	check_equal(feel.flashes_of(&"spray"), 1, "the killing hit's spray")
	check_equal(feel.flash_info(&"spray")["core"], Color("3b9bd9"), "in the body's own colour, though it is gone")
	check_equal(feel.flashes_of(&"puff"), 1, "the death cue's puff")
	check_equal(feel.flash_info(&"puff")["core"], Color("3b9bd9"), "in its colour too")
	check((feel.flash_info(&"puff")["at"] as Vector2).is_equal_approx(Vector2(100.0, 50.0)), "at the body")


func test_a_wall_row_lands_in_its_caster_s_ramp() -> void:
	for player in 4:
		var slot: int = mgr.spawn(player, Vector2(10.0 + 40.0 * float(player), 100.0), Vector2(0.0, -60.0), 5.0)
		mgr._emit_wall_impact(slot, Vector2(0.0, -60.0))
	for player in 4:
		check_equal(feel.flashes_of(&"burst", player), 0, "nothing in the tick")
	_frame()
	for player in 4:
		check_equal(feel.flashes_of(&"burst", player), 1, "player %d's burst at the step, in its hat ramp" % player)


func test_every_tick_s_rows_show_at_the_next_frame() -> void:
	var a: Actor = _enemy(Vector2(100.0, 50.0), Color.RED)
	var b: Actor = _enemy(Vector2(300.0, 50.0), Color.BLUE)
	_hit(0, a, Vector2(92.0, 50.0), Vector2.RIGHT, 5.0)
	# A frame that runs two ticks: the second tick begins before Feel reads.
	mgr.step(DT)
	_hit(1, b, Vector2(308.0, 50.0), Vector2.LEFT, 5.0)
	check_equal(mgr.hit_view.rows, 2, "the first tick's rows kept for the frame, in the view's table")
	check_equal(mgr.hit_table.rows, 2, "the second's in the tick's until they are handed over")
	_frame()
	check_equal(feel.flashes_of(&"spray"), 2, "both hits sprayed")
	a.free()
	b.free()


func test_a_hand_sent_hit_still_shows_at_once() -> void:
	var enemy: Actor = _enemy(Vector2(100.0, 50.0), Color.RED)
	bus.projectile_impact.emit(0, enemy, Vector2(92.0, 50.0), Vector2.RIGHT)
	bus.damage_dealt.emit(0, enemy, 5, enemy.global_position)
	check_equal(feel.flashes_of(&"spray"), 1, "no row stands for it: shown as it is heard")
	enemy.free()


## A reaction as Combat sends it (perf plan H3d): its row, then `reaction_triggered` while it is told.
func _reaction(caster: int, id: StringName, at: Vector2) -> void:
	var table: HitTable = mgr.hit_table
	table.told = table.write_reaction(caster, id, at, -1, 0, 0)
	bus.reaction_triggered.emit(caster, id, at, -1)
	table.told = -1


## A discharge's arc as Combat sends it: its row, then `discharge_arc` while it is told.
func _arc(caster: int, from: Vector2, to: Vector2) -> void:
	var table: HitTable = mgr.hit_table
	table.told = table.write_arc(caster, from, to)
	bus.discharge_arc.emit(caster, from, to)
	table.told = -1


func test_a_reaction_row_shows_at_the_step_as_its_event_did() -> void:
	_reaction(0, &"shatter", Vector2(10.0, 20.0))
	check_equal(feel.flashes_of(&"puff"), 0, "nothing in the tick")
	check_equal(feel.live_labels(), 0, "no name in the tick")
	_frame()
	check_equal(feel.flashes_of(&"puff"), 1, "a puff at the step")
	check_equal(feel.flashes_of(&"ring_out"), 1, "and a ring")
	check((feel.flash_info(&"puff")["at"] as Vector2).is_equal_approx(Vector2(10.0, 20.0)), "where it happened")
	check_equal(feel.live_labels(), 1, "and its name")


func test_a_reaction_row_shows_as_the_same_reaction_sent_by_hand() -> void:
	bus.reaction_triggered.emit(1, &"flare", Vector2(40.0, 30.0), -1)
	var by_hand: int = feel.live_flashes()
	var hand_puff: Dictionary = feel.flash_info(&"puff")
	_frame()
	var other := own(FeelScript.new()) as FeelScript
	var other_bus := own(EventsScript.new()) as EventsScript
	var other_mgr := own(ManagerScript.new()) as ManagerScript
	other_mgr.events = other_bus
	other.events = other_bus
	other.actors = actors
	other.drive_engine = false
	other.preset = feel.preset
	other.projectiles = other_mgr
	root.add_child(other)
	var table: HitTable = other_mgr.hit_table
	table.told = table.write_reaction(1, &"flare", Vector2(40.0, 30.0), -1, 0, 0)
	other_bus.reaction_triggered.emit(1, &"flare", Vector2(40.0, 30.0), -1)
	table.told = -1
	check_equal(other.live_flashes(), 0, "the row's waits for the step")
	other_mgr.hand_views()
	other.step(FRAME)
	check_equal(other.live_flashes(), by_hand, "the same flashes")
	check_equal(other.flash_info(&"puff")["core"], hand_puff["core"], "in the same colour")
	check_equal(other.live_labels(), 1, "and its name")


func test_an_arc_row_shows_at_the_step() -> void:
	_arc(0, Vector2(10.0, 20.0), Vector2(60.0, 20.0))
	check_equal(feel.live_flashes(), 0, "nothing in the tick")
	_frame()
	check(feel.live_flashes() > 0, "the arc at the step")


func test_a_hand_sent_reaction_and_arc_still_show_at_once() -> void:
	bus.reaction_triggered.emit(0, &"shatter", Vector2(10.0, 20.0), -1)
	check_equal(feel.flashes_of(&"puff"), 1, "no row stands for the reaction: shown as it is heard")
	var before: int = feel.live_flashes()
	bus.discharge_arc.emit(0, Vector2(10.0, 20.0), Vector2(60.0, 20.0))
	check(feel.live_flashes() > before, "nor for the arc")


## A reaction row's cue takes the spell tag its shot had when it was told (the row's), not the
## slot's at the frame: a later tick of the same frame may have ended the shot and spawned another
## spell's in its slot (its cards' motes and marks are the reacting spell's).
func test_a_reaction_row_s_cue_is_its_shot_s_spell_though_the_slot_is_another_s() -> void:
	var first: int = 0x1234
	var slot: int = mgr.spawn(0, Vector2(50.0, 50.0), Vector2(60.0, 0.0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, first)
	var table: HitTable = mgr.hit_table
	table.told = table.write_reaction(0, &"thaw", Vector2(50.0, 50.0), slot, mgr.get_tag_of(slot), mgr.get_look_of(slot))
	bus.reaction_triggered.emit(0, &"thaw", Vector2(50.0, 50.0), slot)
	table.told = -1
	mgr.clear()
	var again: int = mgr.spawn(1, Vector2(90.0, 50.0), Vector2(60.0, 0.0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, 0x5678)
	check_equal(again, slot, "the slot is another spell's shot's by the frame")
	_frame()
	check_equal(feel.flashes_of(&"puff"), 1, "the reaction shows at the step")
	check_equal(feel._cue_contexts[0].tag, first, "with the spell it was told with")
