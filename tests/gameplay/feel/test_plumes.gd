extends "res://tests/support/suite.gd"
## Smoke plumes (gameplay/feel/plumes.gd, `PlumeKind`, content/plumes; the owner, 2026-12-17): one
## emitter whose looks are data, raised by a carrier's flying shots (the Rocket's trail, from a view
## of its card body's drawn shots), a status (a burning body), a cue's `plume` part (a burst's
## smoke, standing and thinning) and a `MoteSource` naming one (a lit fire pit). Drawing only: it
## thins with the "Effects" row and stops with particles off, and every puff is a row of one ring.
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const EventsScript := preload("res://core/events/events.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const PlumesScript := preload("res://gameplay/feel/plumes.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const EffectsQualityScript := preload("res://gameplay/feel/effects_quality.gd")
const ROCKET := preload("res://content/spells/carriers/rocket/rocket.tres")
const BOLT := preload("res://content/spells/carriers/bolt/bolt.tres")
const FIRE_PIT := preload("res://content/props/fire_pit/fire_pit.tres")

var registry: RegistryScript
var plumes: PlumesScript


func before_each() -> void:
	registry = own(RegistryScript.new()) as RegistryScript
	registry.scan()
	plumes = PlumesScript.new()
	root.add_child(plumes)
	plumes.use_kinds(_kinds())


func after_each() -> void:
	plumes.free()


func _kinds() -> Array[PlumeKind]:
	var kinds: Array[PlumeKind] = []
	for found: Resource in registry.get_all(&"plumes"):
		kinds.append(found as PlumeKind)
	return kinds


func test_every_kind_is_sound_and_raised_by_something_real() -> void:
	var kinds: Array[PlumeKind] = _kinds()
	check(kinds.size() >= 4, "the kinds are found under plumes")
	var cues: Array[StringName] = []
	for found: Resource in registry.get_all(&"cues"):
		for part: Dictionary in (found as CueBase).parts:
			if StringName(part.get("part", "")) == &"plume":
				cues.append(StringName(part.get("kind", "")))
	for kind in kinds:
		check_equal(kind.problems(), PackedStringArray(), "%s has no problems" % kind.id)
		check(plumes.kind_index(kind.id) >= 0, "%s is in the table" % kind.id)
		for carrier: StringName in kind.carriers:
			var card := registry.get_resource(&"spells", carrier) as CarrierCard
			check(card != null and card.look_shader != null, "%s's carrier %s draws with its own shader" % [kind.id, carrier])
	for named: StringName in cues:
		check(plumes.kind_index(named) >= 0, "a cue's plume part names the kind %s" % named)
	check(cues.has(&"burst_smoke"), "the bursts' cues raise burst smoke")


func test_a_bad_kind_says_why() -> void:
	var kind := PlumeKind.new()
	kind.id = &"bad"
	kind.colours = PackedColorArray([Color(0.5, 0.5, 0.5, 0.5)])
	check(kind.problems().size() > 0, "a last colour that is not see-through would pop")
	kind.colours = PackedColorArray([Color(0.5, 0.5, 0.5, 0.5), Color(0.5, 0.5, 0.5, 0.0)])
	check_equal(kind.problems(), PackedStringArray(), "")
	kind.life = Vector2(2.0, 1.0)
	check(kind.problems().size() > 0, "life runs from the least to the most")


func test_a_cue_plume_part_is_checked() -> void:
	var cue := CueBase.new()
	cue.id = &"test"
	cue.parts = [{"part": &"plume", "kind": &"burst_smoke", "reach": 0.5, "seconds": 1.0}]
	check_equal(cue.problems(), PackedStringArray(), "")
	cue.parts = [{"part": &"plume", "seconds": 99.0, "count": 3}]
	check_equal(cue.problems().size(), 3, "no kind, too long, an unknown key")


func test_the_rocket_trails_its_plume_behind_it_and_a_bolt_none() -> void:
	var mgr := own(ManagerScript.new()) as ManagerScript
	mgr.actors = own(ActorSeats.table()) as ActorsScript
	mgr.events = own(EventsScript.new()) as EventsScript
	mgr.set_bounds(Rect2(0.0, 0.0, 2000.0, 400.0))
	mgr.set_cap(64)
	root.add_child(mgr)
	var spells := own(SpellsScript.new()) as SpellRuntime
	spells.registry = registry
	spells.projectiles = mgr
	spells.register_bodies()
	mgr.still_shots_drawn.connect(plumes.see)
	var body: int = mgr.register_body(ROCKET.look_shader, ManagerScript.MESH_HEAD)
	plumes.attach(mgr.shot_view, spells)
	check(plumes.watches(body), "the rocket's body is watched")
	# A bolt first: no plume names it.
	var bolt: int = mgr.spawn(0, Vector2(100.0, 100.0), Vector2(200.0, 0.0), 5.0, BOLT.radius)
	mgr.set_carrier_card(bolt, BOLT.id)
	_run(mgr, 30)
	check_equal(plumes.given, 0, "a bolt raises no plume")
	# Fired right, left, up and down a diagonal: the plume is always behind it.
	for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2(1.0, 1.0).normalized()]:
		var start: Vector2 = Vector2(1000.0, 200.0)
		var before: int = plumes.given
		var slot: int = mgr.spawn(0, start, way * 150.0, 5.0, ROCKET.radius)
		mgr.set_carrier_card(slot, ROCKET.id, body)
		_run(mgr, 40)
		var at: Vector2 = mgr.shot_view.get_position_of(slot)
		check(plumes.given - before > 15, "its flight gives off its plume (%d), way %s" % [plumes.given - before, way])
		var behind: int = 0
		for r in range(before, plumes.given):
			var born: Vector2 = plumes.born_at(r)
			if (born - at).dot(way) < 0.0 and absf((born - start).cross(way)) < 8.0:
				behind += 1
		check_equal(behind, plumes.given - before, "every puff is born behind it along its way %s" % way)
		mgr.end_life(slot)
		_run(mgr, 2)
	check(plumes.drawn() > 0, "the ring is drawn")


func _run(mgr: ManagerScript, frames: int) -> void:
	for n in frames:
		mgr.step(1.0 / 60.0)
		plumes.step(mgr.sim_time)
		mgr.update_draw(1.0)


func test_a_burning_body_smokes_and_another_status_does_not() -> void:
	_steps(func() -> void: plumes.status(&"chill", Vector2(50.0, 50.0), 1.0 / 60.0), 120)
	check_equal(plumes.given, 0, "chill raises no smoke")
	_steps(func() -> void: plumes.status(&"burn", Vector2(50.0, 50.0), 1.0 / 60.0), 120)
	check(plumes.given > 5, "two seconds of burning raise smoke (%d)" % plumes.given)
	var puff: Vector3 = plumes.puff_at(0, plumes.clock())
	check(puff.y < 50.0, "it rises off the body")


func _steps(each: Callable, frames: int) -> void:
	for n in frames:
		each.call()
		plumes.step(plumes.clock() + 1.0 / 60.0)


func test_low_effects_thin_it_and_no_particles_stop_it() -> void:
	check(EffectsQualityScript.new(EffectsQualityScript.Level.LOW).plume_share < EffectsQualityScript.new(EffectsQualityScript.Level.HIGH).plume_share, "Low thins the plumes")
	check(EffectsQualityScript.new(EffectsQualityScript.Level.LOW).plume_share > 0.0, "but never drops them whole")
	var k: int = plumes.kind_index(&"burst_smoke")
	plumes.share = 1.0
	var full: int = 0
	for n in 600:
		full += plumes.give_off(k, Vector2.ZERO, Vector2.ZERO, 1.0 / 60.0)
	plumes.share = 0.4
	var thin: int = 0
	for n in 600:
		thin += plumes.give_off(k, Vector2.ZERO, Vector2.ZERO, 1.0 / 60.0)
	check(thin < full * 0.6 and thin > full * 0.2, "0.4 of the share gives off about 0.4 of the puffs (%d of %d)" % [thin, full])
	plumes.share = 0.0
	check_equal(plumes.give_off(k, Vector2.ZERO, Vector2.ZERO, 1.0), 0, "none with no share")


func test_a_cue_plume_stands_thins_and_ends() -> void:
	plumes.stand(plumes.kind_index(&"burst_smoke"), Vector2(10.0, 10.0), 8.0, 1.0)
	check_equal(plumes.standing(), 1, "")
	var first: int = 0
	_steps(func() -> void: pass, 30)
	first = plumes.given
	_steps(func() -> void: pass, 30)
	var second: int = plumes.given - first
	check(first > 0, "it gives off at once")
	check(second < first, "and thins as its seconds run (%d then %d)" % [first, second])
	_steps(func() -> void: pass, 5)
	check_equal(plumes.standing(), 0, "its seconds over, it ends")
	_steps(func() -> void: pass, 240)
	check_equal(plumes.drawn(), 0, "once every puff is gone nothing is drawn")


func test_a_puff_grows_rises_and_is_never_bigger_than_its_kind() -> void:
	var k: int = plumes.kind_index(&"fire_pit_smoke")
	var kind: PlumeKind = plumes.kind_of(k)
	while plumes.given == 0:
		plumes.give_off(k, Vector2(0.0, 0.0), Vector2.ZERO, 0.1)
	var young: Vector3 = plumes.puff_at(0, plumes.clock() + 0.05)
	var old: Vector3 = plumes.puff_at(0, plumes.clock() + kind.life.x * 0.9)
	check(old.z > young.z, "it grows")
	check(old.y < young.y, "it rises")
	check(old.z <= kind.size.y * 1.2 + 0.001, "never past its kind's size")


func test_the_ring_never_grows() -> void:
	var k: int = plumes.kind_index(&"rocket_trail")
	for n in 200:
		plumes.give_off(k, Vector2.ZERO, Vector2.RIGHT, 0.1)
	check(plumes.given > PlumesScript.CAP, "more were born than the ring holds")
	plumes.step(plumes.clock() + 0.01)
	check_equal(plumes.multimesh.instance_count, PlumesScript.CAP, "")
	check_equal(plumes.drawn(), PlumesScript.CAP, "")


func test_a_lit_fire_pit_names_its_smoke() -> void:
	var named: Array[StringName] = []
	for look: PropStateLook in FIRE_PIT.looks:
		for layer: PropLayer in look.layers:
			for source: MoteSource in layer.motes:
				if source.plume != &"":
					named.append(look.state_id)
					check(plumes.kind_index(source.plume) >= 0, "its plume %s is a kind" % source.plume)
	check_equal(named, [&"lit"] as Array[StringName], "only the lit pit smokes")
