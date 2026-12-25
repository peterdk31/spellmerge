extends "res://tests/support/suite.gd"
## The Wisp Swarm's first pass in C++ (`ShotKernel.wisps_move`, native/src/wisp_moves.cpp) against its
## GDScript (`CarrierWisps._move_all`), byte for byte (native/README.md: a kernel mirrors its GDScript
## to the bit): in a real fight (the card rules' world: real actors, Combat and the spell runtime),
## at each probed step the wisps' rows are taken as they are, moved once by the kernel and once by
## the GDScript from the same rows, and every row the pass writes is compared. The fights reach every
## branch: swarms milling (+3, so whole swarms) by a wall they slide along and into its corner, foes
## near and in the cloud, Homing wisps seeking, keeping and losing foes and hovering with none, and
## spent wisps fading. Skipped (with a note) where the module is not built; SPELLMERGE_NATIVE=required
## fails it then, as in ci/build/build.sh.

const World := preload("res://tests/support/card_rules_world.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const NativeScript := preload("res://core/native/native.gd")

const DT: float = 1.0 / 60.0
## The rows the first pass writes, and those it reads, compared after each pass.
const ROWS: Array[StringName] = [&"_wp_at", &"_wp_vel", &"_wp_age", &"_wp_faded", &"_wp_target", &"_wp_picks", &"_wp_near", &"_wp_on", &"_wp_seeks", &"_wp_home", &"_wp_ring"]


func _native_loaded() -> bool:
	if NativeScript.loaded():
		return true
	check(OS.get_environment("SPELLMERGE_NATIVE") != "required", "SPELLMERGE_NATIVE=required, but the native module is not loaded (ci/build/native.sh)")
	print("NOTE: the native module is not built; nothing to compare")
	return false


## A fight: the wizard's staff `cards`, cast every 40 steps, foes round and in the clouds' way, and a
## wall across the right with a corner below it. [world, the wisps].
func _fight(cards: Array[StringName]) -> Array:
	var registry: Node = own(RegistryScript.new()) as Node
	registry.call("scan")
	var shelf := own(World.Shelf.new()) as World.Shelf
	shelf.base = registry
	var staff := StaffBase.new()
	staff.id = &"swarmer"
	staff.slots = 16
	staff.cooldown = 0.0
	var world := World.new(root, shelf, staff)
	world.add_wizard(cards)
	world.add_wall(Rect2(96.0, -200.0, 24.0, 230.0))
	world.add_wall(Rect2(40.0, 30.0, 80.0, 24.0))
	for at: Vector2 in [Vector2(70.0, -30.0), Vector2(60.0, 12.0), Vector2(150.0, 0.0), Vector2(40.0, -110.0), Vector2(-60.0, 60.0)]:
		world.add_enemy(&"E", at, 3.0)
	for step in range(0, 400, 40):
		world.press_at(step)
	return [world, CarrierWisps.of(world.spells)]


## Every row `ROWS` names of `wisps`, as bytes.
func _rows_of(wisps: CarrierWisps) -> Array[PackedByteArray]:
	var out: Array[PackedByteArray] = []
	for name: StringName in ROWS:
		out.append(var_to_bytes(wisps.get(name)))
	return out


## Puts back every row `ROWS` names of `wisps` from `saved` (bytes): arrays of their own, as a
## packed array's copy shares its buffer until written, and the kernel writes through it.
func _put_back(wisps: CarrierWisps, saved: Array[PackedByteArray]) -> void:
	for n in ROWS.size():
		wisps.set(ROWS[n], bytes_to_var(saved[n]))


## Runs the fight of `cards` for `steps` steps, comparing the two passes at each; what they met.
func _compare(cards: Array[StringName], steps: int) -> Dictionary:
	var made: Array = _fight(cards)
	var world: World = made[0]
	var wisps: CarrierWisps = made[1]
	var met: Dictionary = {"compared": 0, "differ": 0, "near": 0, "sought": 0, "fading": 0, "kernel": false, "first": "", "missed": 0, "kept_pick": true}
	for step in steps:
		world._later(step, func() -> void:
			if wisps.wisp_count() + wisps.fading_count() == 0:
				return
			var saved: Array[PackedByteArray] = _rows_of(wisps)
			_put_back(wisps, saved)
			var first_new: int = wisps._wp_next_born
			var pick: int = world.projectiles.homing_target
			wisps.native = true
			wisps._move_all(DT, first_new)
			met["kept_pick"] = met["kept_pick"] and world.projectiles.homing_target == pick
			met["kernel"] = met["kernel"] or wisps._kernel != null
			var by_kernel: Array[PackedByteArray] = _rows_of(wisps)
			_put_back(wisps, saved)
			wisps.native = false
			wisps._move_all(DT, first_new)
			var by_script: Array[PackedByteArray] = _rows_of(wisps)
			for n in ROWS.size():
				if by_kernel[n] != by_script[n]:
					met["differ"] += 1
					if met["first"] == "":
						met["first"] = "step %d: %s" % [step, ROWS[n]]
			met["near"] += wisps._wp_near.count(1)
			# A wisp with no body near: its sweep finds none (what lets the sting skip it).
			for at in wisps.wisp_rows():
				if wisps.wisp_on(at) and wisps._wp_near[at] == 0 and world.projectiles.sweep(wisps.wisp_actor(at), wisps.wisp_at(at), Vector2.RIGHT, 1, -PI, PI, wisps._wp_spell[at].radius, SpellRuntime.HITS, null, false) > 0:
					met["missed"] += 1
			for at in wisps.wisp_rows():
				if wisps._wp_target[at] != 0:
					met["sought"] += 1
			met["fading"] += wisps.fading_count()
			met["compared"] += 1
			# The world's own step moves them from the rows as they were.
			_put_back(wisps, saved)
			wisps.native = true)
	world.run(float(steps) * DT, float(steps) * DT)
	world.free_all()
	return met


func test_milling_swarms_move_the_same_in_cpp_and_gdscript() -> void:
	if not _native_loaded():
		return
	var met: Dictionary = _compare([&"plus_three", &"wisps"], 300)
	check(met["kernel"], "the kernel ran the pass")
	check(met["compared"] > 200, "many steps compared (%d)" % met["compared"])
	check_equal(met["differ"], 0, "every row the same, byte for byte (first: %s)" % met["first"])
	check(met["near"] > 0 and met["fading"] > 0, "bodies near and spent wisps fading met (%d, %d)" % [met["near"], met["fading"]])
	check_equal(met["missed"], 0, "no wisp the pass found no body near has one in reach of its sweep")
	check(met["kept_pick"], "the projectile manager's last homing pick is left as it was")


func test_seeking_swarms_move_the_same_in_cpp_and_gdscript() -> void:
	if not _native_loaded():
		return
	var met: Dictionary = _compare([&"plus_two", &"homing", &"wisps"], 300)
	check(met["kernel"], "the kernel ran the pass")
	check(met["compared"] > 200, "many steps compared (%d)" % met["compared"])
	check_equal(met["differ"], 0, "every row the same, byte for byte (first: %s)" % met["first"])
	check(met["sought"] > 0 and met["near"] > 0 and met["fading"] > 0, "foes sought, bodies near and wisps fading met (%d, %d, %d)" % [met["sought"], met["near"], met["fading"]])
	check_equal(met["missed"], 0, "no wisp the pass found no body near has one in reach of its sweep")
	check(met["kept_pick"], "the projectile manager's last homing pick is left as it was")
