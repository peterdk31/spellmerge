extends "res://tests/bots/wizard_fight.gd"
## Patterns tried on the wizard before they are his: each of a list planted by him in his own room as his attacks are,
## and written down shot by shot, for a picture and for the search of a way through. Not run in the build.
##
##     godot --headless --fixed-fps 60 --path . --script res://tests/bots/wizard_patterns.gd -- --lists=<file> --out=<folder>
##
## The file is a list of `{name, seconds, stays, turns, degrees, marks, staffs: [{cards, wind_up, cooldown, ring_turn, pours, spread}]}`;
## `--part=1/4`: the first quarter of it. `<folder>/<name>.shots` holds, every LOOK ticks, six numbers (how many shots
## and beams, his place, the player's) and then a row each (place, radius, slot; from, to, width).

const ReaderScript := preload("res://tests/support/pattern_reader.gd")
const LOOK: int = 3

var _lists: String = ""
var _out: String = "user://patterns"
var _part := Vector2i(1, 1)
var _patterns: Array = []


func read_arg(name: String, value: String) -> void:
	super.read_arg(name, value)
	match name:
		"--lists": _lists = value
		"--out": _out = value
		"--part": _part = Vector2i(value.get_slice("/", 0).to_int(), value.get_slice("/", 1).to_int())


func take() -> void:
	for arg: String in OS.get_cmdline_user_args():
		read_arg(arg.get_slice("=", 0), arg.get_slice("=", 1))
	var all: Array = JSON.parse_string(FileAccess.get_file_as_string(_lists))
	for at in all.size():
		if at % _part.y == _part.x - 1:
			_patterns.append(all[at])
	var data := root.get_node("Registry").call("get_resource", &"bosses", &"wizard") as EnemyBase
	var phases: Array[EnemyPhase] = []
	for pattern: Dictionary in _patterns:
		phases.append(_phase_of(pattern, data.phases[0]))
	data.phases = phases
	await super.take()


## A phase that makes `pattern` once.
func _phase_of(pattern: Dictionary, like: EnemyPhase) -> EnemyPhase:
	var phase := EnemyPhase.new()
	phase.health_below = 0.0001
	phase.transition = 0.0
	phase.clears_air = true
	phase.stats = like.stats
	phase.profile = like.profile.duplicate() as AIProfile
	var plan := like.profile.attack_plans[0].duplicate() as AttackPlan
	plan.plants = plan.plants.duplicate() as StaffPlant
	plan.seconds = maxf(pattern["seconds"], plan.staffs.size() * float(pattern.get("gap", 0.0)) + 0.1)
	plan.stays = pattern.get("stays", 0.0)
	plan.plants.turns = pattern.get("turns", 0.0)
	plan.plants.degrees = pattern.get("degrees", plan.plants.degrees)
	plan.plants.marks = PackedVector3Array()
	for mark: Array in pattern.get("marks", []):
		plan.plants.marks.append(Vector3(mark[0], mark[1], mark[2]))
	plan.pause = 60.0
	plan.gap = pattern.get("gap", 0.0)
	plan.staffs = PackedInt32Array(range((pattern["staffs"] as Array).size()))
	phase.profile.attack_plans = [plan] as Array[AttackPlan]
	for told: Dictionary in pattern["staffs"]:
		var row := StaffCards.new()
		var staff := StaffBase.new()
		staff.id = &"wizard"
		staff.slots = (told["cards"] as Array).size()
		staff.max_mana = 5000.0
		staff.mana_regen = 5000.0
		staff.wind_up = told.get("wind_up", 0.8)
		staff.cooldown = told.get("cooldown", 0.0)
		staff.ring_turn = told.get("ring_turn", 0.0)
		staff.pours = told.get("pours", true)
		staff.spread = told.get("spread", 0.0)
		staff.wind_cue = &"wizard_plants"
		staff.throws_orbs = true
		row.staff = staff
		row.cards.assign(told["cards"])
		phase.staffs.append(row)
	return phase


func play() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	var reader := ReaderScript.new()
	for at in _patterns.size():
		var pattern: Dictionary = _patterns[at]
		_boss.phases.begin(at)
		_boss.health.heal(_boss.health.max_health)
		var out := FileAccess.open("%s/%s.shots" % [_out, pattern["name"]], FileAccess.WRITE)
		var most: int = 0
		var brain: AIBrain = (_boss.controller as AIController).brain
		for i in 600:
			await _next_tick()
			if brain.state == AIBrain.State.ATTACK:
				break
		for i in roundi((float(pattern["seconds"]) + float(pattern.get("stays", 0.0)) + float(pattern.get("after", 1.0))) * 60.0):
			await _next_tick()
			_wizard.health.heal(1000.0)
			if i % LOOK != 0:
				continue
			reader.look(_boss.projectiles, _boss.spells)
			most = maxi(most, reader.shots.size())
			var middle: Vector2 = _wizard.place() + _wizard.body_offset
			var rows := PackedFloat32Array([reader.shots.size(), reader.beams.size(), _boss.place().x, _boss.place().y, middle.x, middle.y])
			for slot: int in reader.shots:
				var shot: Vector3 = reader.shots[slot]
				rows.append_array([shot.x, shot.y, shot.z, slot])
			for beam: PackedFloat32Array in reader.beams.values():
				rows.append_array(beam)
			out.store_buffer(rows.to_byte_array())
		out.close()
		print("PATTERN %s: %d shots at most" % [pattern["name"], most])
	var room: Rect2 = _boss.projectiles.grid().place_rect(_boss.projectiles.grid().place_at(_boss.place()))
	print("ROOM %s" % room)


func _on_hit(_by: int, _target: Node, _amount: float, _at: Vector2, _kind: StringName, _shot: int, _card: StringName) -> void:
	pass
