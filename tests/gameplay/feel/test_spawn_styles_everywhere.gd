extends "res://tests/support/suite.gd"
## Every spawn style on every enemy (spawn styles AS3, docs/milestones/spawn-styles.md, "Tests"), as
## tests/core/test_card_rules.gd plays every card on every carrier: it keeps no list. It asks the
## registry for every style and every enemy that spawns in (every non-boss enemy, and every enemy a
## boss's phase calls as an add: bosses themselves stand at once), makes each enemy's real body
## (`RoomContents.make_body`) and spawns it in each style, stepped as the tick steps it, with the look
## Feel draws it by. Each cell must: land on the tick its style's seconds run out; draw each of its
## motion's stages in at least `SpawnStyle.MIN_FRAMES` looks (docs/STYLE.md, "Smooth"); be cut
## while it spawns and drawn the same by a fresh look at any frame (from its state alone, as after a
## snapshot); and be put back once it stands. Each failing
## cell is named, and the test fails. A new style or enemy is checked the day it lands. No style
## of the game's has a mark strip yet (spawn styles AS4), so a fixture style with one (`STRIP_STYLE`,
## made in the test) is added to the registry for the test and taken out after.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const Motion := preload("res://gameplay/feel/spawn_motions/spawn_motion.gd")
const MarkStrips := preload("res://tests/support/mark_strips.gd")

const STEP: float = 1.0 / SpawnStyle.CHECK_FPS
## Every how many frames a fresh look is asked to draw the same.
const FRESH_EVERY: int = 7
## The fixture style with a mark strip, rise's numbers with six frames of 16.
const STRIP_STYLE: StringName = &"fixture_strip"

var _world: Fixture
var _look: SpawnLook
var _fresh: SpawnLook
var _registry: Node


func before_each() -> void:
	_world = Fixture.new(root)
	_registry = root.get_node("Registry")
	var registry: Node = _registry
	var lookup: Callable = func(id: StringName) -> SpawnStyle: return registry.call("get_resource", SpawnStyle.FOLDER, id) as SpawnStyle
	_look = SpawnLook.new()
	root.add_child(_look)
	_look.style_of = lookup
	_fresh = SpawnLook.new()
	root.add_child(_fresh)
	_fresh.style_of = lookup
	registry.call("add", SpawnStyle.FOLDER, MarkStrips.style(STRIP_STYLE, MarkStrips.strip(16, 6)))


func after_each() -> void:
	_registry.call("remove", SpawnStyle.FOLDER, STRIP_STYLE)
	_look.free()
	_fresh.free()
	_world.free_all()


## Every enemy that spawns in, by id: the enemies (none a boss), and the adds the bosses call.
func _spawners() -> Dictionary[StringName, EnemyBase]:
	var found: Dictionary[StringName, EnemyBase] = {}
	for item: Resource in _registry.call("get_all", EnemyBase.FOLDERS[0]):
		var enemy := item as EnemyBase
		if enemy != null and enemy.phases.is_empty():
			found[enemy.id] = enemy
	for item: Resource in _registry.call("get_all", EnemyBase.FOLDERS[1]):
		var boss := item as EnemyBase
		if boss == null:
			continue
		for phase: EnemyPhase in boss.phases:
			for adds: EnemyAdds in phase.adds:
				# A piece's data may live in its boss's folder (content/bosses/README.md, "Bursting").
				var add := _registry.call("get_resource", EnemyBase.FOLDERS[0], adds.enemy) as EnemyBase
				if add == null:
					add = _registry.call("get_resource", EnemyBase.FOLDERS[1], adds.enemy) as EnemyBase
				check(add != null, "%s's add %s is an enemy" % [boss.id, adds.enemy])
				if add != null:
					found[add.id] = add
	return found


func _styles() -> Array[SpawnStyle]:
	var found: Array[SpawnStyle] = []
	for item: Resource in _registry.call("get_all", SpawnStyle.FOLDER):
		if item is SpawnStyle:
			found.append(item as SpawnStyle)
	return found


func test_every_style_on_every_enemy() -> void:
	var styles: Array[SpawnStyle] = _styles()
	var enemies: Dictionary[StringName, EnemyBase] = _spawners()
	check(styles.size() >= 3, "rise, materialize and the strip's at least: %d" % styles.size())
	check(enemies.size() >= 5, "the enemies that spawn in: %s" % [enemies.keys()])
	var failed: PackedStringArray = PackedStringArray()
	var cells: int = 0
	for style in styles:
		for id: StringName in enemies:
			var problems: PackedStringArray = _play(enemies[id], style)
			cells += 1
			for problem in problems:
				failed.append("%s in %s: %s" % [id, style.id, problem])
	print("%d styles on %d enemies: %d cells, %d failed" % [styles.size(), enemies.size(), cells, failed.size()])
	for line in failed:
		print("  ✗ ", line)
	check_equal(failed, PackedStringArray(), "%d cells: every style draws every enemy smoothly and lands on time" % cells)


## What is wrong with `data`'s body spawning in `style`, one line each.
func _play(data: EnemyBase, style: SpawnStyle) -> PackedStringArray:
	var found := PackedStringArray()
	var body := RoomContents.make_body(data) as Actor
	if body == null:
		found.append("no body")
		return found
	body.spawn(style.seconds, style.id)
	_world.add(body, Vector2(160.0, 120.0))
	var motion: Motion = _look.motion_named(style.motion)
	var stages: PackedFloat32Array = motion.stages(style)
	var looks: Array = []
	looks.resize(stages.size() - 1)
	for s in looks.size():
		looks[s] = []
	var ticks: int = 0
	var due: int = ceili(style.seconds * SpawnStyle.CHECK_FPS - 0.001)
	while body.is_spawning() and ticks <= due + 2:
		var share: float = body.spawn_share()
		_look.step(_world.table, STEP)
		_look.cut()
		var mark: Vector2 = _mark_look(_look)
		# The earth broken round its foot is a look of a stage as a mark is.
		var earth: BrokenEarth = _look.earth_of(body)
		var seen: Array = [mark, earth.amount() if earth != null else 0.0, motion.look_of(body)]
		if motion.look_of(body).is_empty() or (not motion.continuous() and body.clip_children != CanvasItem.CLIP_CHILDREN_ONLY):
			found.append("not drawn or not cut at %.2f" % share)
			break
		for s in looks.size():
			if share >= stages[s] and share < stages[s + 1] and not looks[s].has(seen):
				looks[s].append(seen)
		if ticks % FRESH_EVERY == 3:
			_fresh.step(_world.table, 0.0)
			_fresh.cut()
			var fresh_motion: Motion = _fresh.motion_named(style.motion)
			if fresh_motion.look_of(body) != motion.look_of(body) or _mark_look(_fresh) != mark:
				found.append("a fresh look draws it otherwise at %.2f: %s, not %s" % [share, fresh_motion.look_of(body), motion.look_of(body)])
			_fresh_again()
		body.tick_step(STEP)
		ticks += 1
	if absi(ticks - due) > 1:
		found.append("it landed after %d ticks, not %d (%s s)" % [ticks, due, style.seconds])
	for s in looks.size():
		var least: int = 2 if motion.continuous() and s > 0 else SpawnStyle.MIN_FRAMES
		if looks[s].size() < least:
			found.append("stage %d (%.2f to %.2f) is drawn in %d looks, %d at least" % [s, stages[s], stages[s + 1], looks[s].size(), least])
	_look.step(_world.table, STEP)
	_look.cut()
	if body.clip_children != CanvasItem.CLIP_CHILDREN_DISABLED or not motion.look_of(body).is_empty():
		found.append("not put back once it stands")
	_world.actors.erase(body)
	body.free()
	_look.cut()
	return found


## The one mark `look` lays this frame: its width and its strip's frame (-1: the ring; none: 0, -2).
static func _mark_look(look: SpawnLook) -> Vector2:
	return Vector2(look.mark(0).z, look.mark_frame(0)) if look.marks() > 0 else Vector2(0.0, -2.0)


## A new fresh look (the old one, freed, puts back what it drew; the game's look draws it again
## before the next frame), so each check is a first sight.
func _fresh_again() -> void:
	_fresh.free()
	_fresh = SpawnLook.new()
	root.add_child(_fresh)
	_fresh.style_of = _look.style_of
