extends "res://tests/support/suite.gd"
## Determinism on one machine (online-ready N1, docs/milestones/online-ready.md): each scripted scene
## (tests/core/sim_scenes.gd: a staffed fight, a spell storm) played twice from the
## same start gives the same state hash in every area at every tick. When two runs part, the desync
## report names the first tick, the areas and each differing member with both values: a cache filled
## in another order or a timing stat goes into DERIVED, anything else is a bug to fix.
##
## Each scene takes seconds: the runner plays them in processes of their own (tests/support/suite.gd):
# unit-test-shards: 3

const SimScenes := preload("res://tests/core/sim_scenes.gd")
const SimSource := preload("res://tests/support/sim_source.gd")
const LaidWalk := preload("res://tests/support/laid_walk.gd")
const WorldWalk := preload("res://tests/support/world_walk.gd")

const TICKS: int = 150
## The ticks of the walk played with the developer's view's parts off.
const DEV_VIEW_TICKS: int = 160


func test_a_staffed_fight_plays_the_same_twice() -> void:
	_check_twice(&"fight")


func test_a_spell_storm_plays_the_same_twice() -> void:
	_check_twice(&"storm")


## A wizard's jump with casts waiting for its landing (a body in the air casts nothing until it
## lands; the owner, 2026-12-01), their making and the next jump.
func test_a_leap_with_casts_waiting_plays_the_same_twice() -> void:
	_check_twice(&"leap")


## A wizard steered under the ground (the owner, 2026-12-24), let go of, and under again.
func test_a_burrow_plays_the_same_twice() -> void:
	_check_twice(&"burrow")


## Hovers to their ends, over a prop and over a pit (the owner's first active relics, 2026-12-22).
func test_hovers_play_the_same_twice() -> void:
	_check_twice(&"uses")


## The view stepped thrice (online-ready N9): a simulation script's drawing (the functions it lists
## in VIEW: the projectile manager's `update_draw`) may read the game but never write it, so a run
## whose drawing runs three times between ticks, as at a high frame rate, plays the same as one
## whose drawing never runs. Run by hand, so it is the same on every machine.
func test_the_view_stepped_thrice_plays_the_same() -> void:
	for scene: StringName in [&"fight", &"storm"]:
		var a := Desync.new()
		var b := Desync.new()
		_record(scene, a)
		_record(scene, b, 3)
		var tick: int = Desync.first_parting(a, b)
		if tick < 0:
			continue
		var a2 := Desync.new(tick)
		var b2 := Desync.new(tick)
		_record(scene, a2)
		_record(scene, b2, 3)
		check(false, "%s: a view function writes state: %s" % [scene, Desync.compare(a2, b2)])


## The native module and its GDScript play the same game (native/README.md, "Same results"): each
## scene played with the simulation kernels it reaches on (the projectile manager's `ShotKernel`, the
## walls' `BodyKernel` slides and walks, `DMath`'s) and with all of them off agrees in every area at every tick, so a member a
## kernel leaves as it was where the GDScript writes it is found here, not only in the four biomes'
## run (the manager's `_one`, 2026-11-22). The storm's homing bolt waits for its turn in the hit pass,
## which the native pass takes itself. (The bodies' places, `BodyKernel.places`, are Flow's: played
## on and off by tests/gameplay/flow/test_room_life.gd.)
func test_the_native_module_and_its_gdscript_play_the_same() -> void:
	if not DMath.native_on() or not WallSlide.native_on():
		if OS.get_environment("SPELLMERGE_NATIVE") == "required":
			check(false, "SPELLMERGE_NATIVE=required, but the native module is not loaded")
		return
	for scene: StringName in [&"fight", &"storm"]:
		var a := Desync.new()
		var b := Desync.new()
		_record(scene, a)
		_record(scene, b, 0, false)
		var tick: int = Desync.first_parting(a, b)
		if tick < 0:
			continue
		var a2 := Desync.new(tick)
		var b2 := Desync.new(tick)
		_record(scene, a2)
		_record(scene, b2, 0, false)
		check(false, "%s: the native module and its GDScript part: %s" % [scene, Desync.compare(a2, b2)])


func test_the_hash_tells_two_different_runs_apart() -> void:
	var a := Desync.new()
	var b := Desync.new()
	_record(&"fight", a)
	var scene := SimScenes.new(root, &"fight")
	for i in TICKS:
		if i == 40:
			# One enemy takes one more point of damage than in the first run.
			var areas: Dictionary = scene.areas()
			var combat: Node = areas["combat"]
			var victim: Node2D = areas.values().back() as Node2D
			combat.call(&"hit", -1, victim, 1.0)
		scene.step()
		b.capture(scene.areas())
	scene.free_all()
	check_equal(Desync.first_parting(a, b), 40, "the runs part at the tick the extra damage was dealt")


## A world of two biomes played whole (open-world OW11b): a walk from the start room to the start
## biome's boss, across the main join it opens and into the second biome's rest room, played twice from
## the same start, lays the same pieces, opens the same joins and hashes the same at every tick.
func test_a_walk_across_two_biomes_plays_the_same_twice() -> void:
	var input: Node = root.get_node("PlayerInput")
	input.add_virtual_device(0)
	var runs: Array = []
	for run in 2:
		var walk := WorldWalk.new(root)
		check(walk.start(1), "the world starts")
		var hashes := PackedInt64Array()
		var laid: Array[PackedByteArray] = []
		for at in walk.places.size() + 4:
			walk.play(at)
			if at % 8 == 0:
				hashes.append(walk.state_hash())
			laid.append(walk.laid())
		var flow: Node = root.get_node("Flow")
		check_equal((flow.call(&"get_wizard", 0) as Actor).room, walk.map.first_room(1), "the walk ends in the second biome")
		runs.append([hashes, laid, (flow.get(&"world_joins") as WorldJoins).open.duplicate()])
		flow.call(&"stop_run")
	check_equal(runs[1][1], runs[0][1], "the same pieces laid at every tick")
	check_equal(runs[1][2], runs[0][2], "the same joins open")
	check_equal(runs[1][0], runs[0][0], "the same state every 8 ticks")
	input.leave(0)


## The developer's view's parts (core/display/dev_view.gd: the performance overlay's switches, the
## benchmark's `--off=`) are the view's alone: a walk on the real game played with every part
## switched off (again before each tick, as before each drawn frame) hashes the same at every tick as
## with every part drawn.
func test_every_part_of_the_developers_view_off_plays_the_same() -> void:
	var input: Node = root.get_node("PlayerInput")
	input.add_virtual_device(0)
	var view: DevView = DevView.main()
	var runs: Array[PackedInt64Array] = []
	for run in 2:
		var walk := WorldWalk.new(root)
		check(walk.start(1), "the world starts")
		if run == 1:
			for id in view.parts():
				view.set_on(id, false)
			check_equal(view.parts_off().size(), view.parts().size(), "every part off")
		var hashes := PackedInt64Array()
		for at in mini(walk.places.size(), DEV_VIEW_TICKS):
			view.reapply()
			walk.play(at)
			hashes.append(walk.state_hash())
		runs.append(hashes)
		view.all_on()
		root.get_node("Flow").call(&"stop_run")
	check_equal(runs[1], runs[0], "the same state at every tick, every part off")
	input.leave(0)


## What is laid is decided from the state alone (open-world OW10a, "Laid around the players"): a walk
## down a twelve-room row, pieces laid ahead and freed behind at the ticks' boundaries, played twice
## from the same start lays the same pieces and hashes the same at every tick.
func test_pieces_laid_and_freed_play_the_same_twice() -> void:
	var input: Node = root.get_node("PlayerInput")
	input.add_virtual_device(0)
	var runs: Array = []
	for run in 2:
		var walk := LaidWalk.new(root)
		check(walk.start(7), "the row starts")
		var hashes := PackedInt64Array()
		var laid: Array[PackedByteArray] = []
		var changes: int = 0
		for at in walk.places.size() + PieceLaying.UNLAY_TICKS + 4:
			walk.play(at)
			if at % 8 == 0:
				hashes.append(walk.state_hash())
			if laid.is_empty() or laid.back() != walk.laid():
				changes += 1
			laid.append(walk.laid())
		check(changes > 4, "pieces were laid and freed along the walk: %d changes" % changes)
		runs.append([hashes, laid])
		root.get_node("Flow").call(&"stop_run")
	check_equal(runs[1][1], runs[0][1], "the same pieces laid at every tick")
	check_equal(runs[1][0], runs[0][0], "the same state hash along the walk")
	input.leave(0)


## A meta of everything built plays as a meta of everything (meta progression MP3a, MP9,
## docs/milestones/meta-progression.md): a walk across a world of two biomes, its run started once with
## a meta of everything (tests' and bots' default, the game before meta progression) and once with a
## save's meta that has built every blueprint and done every deed (what the Unlocked save holds of the
## items), held for the run's start as a circle run's is (`Frames.hold_meta`), hashes the same in every
## area at every 8 ticks but the run's meta itself (`Sim.meta`). (Before MP9 locked the content, a meta
## of nothing played the same too; a new save's run now rolls from the core set alone and finds
## blueprints: tests/gameplay/rewards/test_meta_pool.gd and test_blueprint_drops.gd.)
func test_an_empty_meta_plays_as_today() -> void:
	var input: Node = root.get_node("PlayerInput")
	input.add_virtual_device(0)
	var frames: Node = root.get_node("Frames")
	var tick: Node = root.get_node("Tick")
	var runs: Array = []
	for meta: RunMeta in [RunMeta.everything(), _all_built()]:
		frames.call(&"hold_meta", meta)
		var walk := WorldWalk.new(root)
		check(walk.start(1), "the world starts")
		check((tick.get(&"sim") as Sim).meta.equals(meta), "the run plays by the held meta: %s" % meta)
		var hashes: Array[Dictionary] = []
		for at in walk.places.size() + 4:
			walk.play(at)
			if at % 8 == 0:
				var walker := StateWalk.new()
				walker.with_paths = false
				var areas: Dictionary[String, int] = SimHash.areas(tick.call(&"state_areas"), walker)
				areas.erase("Sim")
				hashes.append(areas)
		runs.append(hashes)
		root.get_node("Flow").call(&"stop_run")
	frames.call(&"hold_meta", null)
	check_equal(runs[1].size(), runs[0].size(), "the same walk")
	for at in mini(runs[0].size(), runs[1].size()):
		if runs[1][at] != runs[0][at]:
			check_equal(runs[1][at], runs[0][at], "the same state at tick %d" % (at * 8))
			break
	input.leave(0)


## A save's meta with every card's, relic's and sigil's blueprint built and every deed done (no
## `all_unlocked` flag).
func _all_built() -> RunMeta:
	var meta := RunMeta.new()
	var registry: Node = root.get_node("Registry")
	for kind: StringName in ContentPool.KINDS:
		for folder: StringName in ItemKinds.content_of(kind):
			for item: Resource in registry.call(&"get_all", folder):
				var rule := item.get(&"blueprint") as BlueprintRule if "blueprint" in item else null
				if rule != null:
					meta.set_rank(StringName(str(item.get(&"id"))), 1)
					if rule.deed != &"":
						meta.add(RunMeta.DEEDS, rule.deed)
	return meta


func _check_twice(scene: StringName) -> void:
	var a := Desync.new()
	var b := Desync.new()
	_record(scene, a)
	_record(scene, b)
	check(a.hashes.size() == TICKS, "%s: the run recorded its ticks" % scene)
	for problem in a.problems:
		check(false, "%s: %s" % [scene, problem])
	var tick: int = Desync.first_parting(a, b)
	if tick < 0:
		return
	# Again, keeping the parting tick's leaves, so the report names the members.
	var a2 := Desync.new(tick)
	var b2 := Desync.new(tick)
	_record(scene, a2)
	_record(scene, b2)
	check(false, "%s: %s" % [scene, Desync.compare(a2, b2)])


## Play `scene` for TICKS ticks into `into`; with `view_runs`, every simulation script's view
## functions run that many times after each tick; with `native` off, the simulation's kernels are
## (the scene's projectile manager, `WallSlide`, `DMath`), and back on after.
func _record(scene: StringName, into: Desync, view_runs: int = 0, native: bool = true) -> void:
	var walls_were: bool = WallSlide.native_on()
	var maths_were: bool = DMath.native_on()
	WallSlide.use_native(native and walls_were)
	DMath.use_native(native and maths_were)
	var played := SimScenes.new(root, scene)
	var projectiles: Object = played.areas().get("projectiles")
	if projectiles != null and not native:
		projectiles.set(&"native", false)
		check(projectiles.get(&"native") == false, "%s: the projectile manager runs its GDScript" % scene)
	for i in TICKS:
		played.step()
		for run in view_runs:
			_run_views(played.areas())
		into.capture(played.areas())
	played.free_all()
	WallSlide.use_native(walls_were)
	DMath.use_native(maths_were)


## Every view function (`VIEW`) of the areas and of everything under the area nodes, called with
## no arguments, or with a tick's length for one that takes a delta (`_process`).
static func _run_views(areas: Dictionary) -> void:
	var objects: Array[Object] = []
	for area: Variant in areas.values():
		if not area is Object:
			continue
		objects.append(area as Object)
		if area is Node:
			objects.append_array((area as Node).find_children("*", "", true, false))
	for object in objects:
		var script: Script = object.get_script() as Script
		if script == null:
			continue
		for name in SimSource.view_functions(script):
			for info: Dictionary in script.get_script_method_list():
				if info["name"] != name:
					continue
				var required: int = (info["args"] as Array).size() - (info["default_args"] as Array).size()
				if required == 0:
					object.call(name)
				elif required == 1:
					object.call(name, 1.0 / 60.0)
				break
