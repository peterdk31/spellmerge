extends RefCounted
## The scripted scenes the determinism tests play (online-ready N1): each is built fresh, stepped by
## hand one tick at a time, and hands its areas by name for `SimHash`, `Desync` and `StateWalk`.
##
## - `fight`: three staffed enemies with brains (fire bolts and frost novas, the enemy tests'
##   exact profile) against two wizards, on the enemy tests' world (tests/gameplay/ai/ai_fixture.gd).
## - `storm`: a frost nova split, a fire chain and a homing lightning bolt (aimed away, so it picks a
##   target and keeps it: by key since N5) cast on three imps, on the clip stage
##   (tests/clips/stage.gd): the spell runtime, the projectile manager, Combat and Feel.
## - `possessed`: the fight with the first enemy's controller possessing both wizards (actors G9):
##   it drives the first and a puppet added in play drives the second; every body steps.
## - `leap`: the fight's world with no enemy: the first wizard jumps a slowed Leap with a Timer on it
##   (1.6 s in the air), and up there its two other staffs are pressed (a bolt, another Leap). So in
##   the air a press of each waits for the landing and the timer's payloads with them (a body in the
##   air casts nothing until it lands; the owner, 2026-12-01), then they are made and it jumps again.
## - `burrow`: that world too: the wizard steers a Burrow with a Timer on it to the right, its button held, and lets go
##   (BURROW_HOLDS), a bolt's press below not heard and the timer's payload waiting till it is up; then it goes under again.
## - `uses`: three wizards in a hover for a while (the owner, 2026-12-22): the first's ends over a stone, which
##   it comes down off, the second's over a pit, into which it falls, and the third vanishes and steers its glow out over
##   the pit, where its hover ends too and it falls. Their walk is the scene's input,
##   `USES_WAYS`, in their seats' frames.
## - `sheep`: the fight, in which an enemy and then a wizard are turned into sheep (the Polymorph card),
##   and the enemy hurt as one; its time is cut short, so it trembles and is itself again inside the scene.
##
##     var scene := SimScenes.new(root, &"fight")
##     for i in 60:
##         scene.step()
##         desync.capture(scene.areas())
##     scene.free_all()

const AIFixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const StageScript := preload("res://tests/clips/stage.gd")

const NAMES: Array[StringName] = [&"fight", &"storm", &"possessed", &"leap", &"burrow"]
## The uses scene's walks, by wizard, the seconds each hovers and the tick both begin at.
const USES_WAYS: Array[Vector2] = [Vector2(1.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 0.1)]
const USES_SECONDS: Array[float] = [0.6, 0.7, 0.9]
const USES_AT: int = 2
## The sheep scene's: what they are turned into, and the ticks: the enemy turned, hurt, and its last half second
## begun; the wizard turned.
const SHEEP: PolymorphKind = preload("res://content/spells/carriers/polymorph/sheep.tres")
const SHEEP_FOR: float = 5.0
const SHEEP_AT: Dictionary = {"enemy": 6, "wizard": 12, "hurt": 20, "short": 30}
## The leap scene's staffs (card ids by slot, a row a staff) and its presses: tick -> the staff.
const LEAP_STAFFS: Array = [["slow", "timer", "leap", "bolt"], ["bolt"], ["leap"]]
const LEAP_PRESSES: Dictionary = {0: 0, 8: 1, 10: 2}
## The burrow scene's, and the ticks its first button is held for.
const BURROW_STAFFS: Array = [["timer", "burrow", "bolt"], ["bolt"], ["burrow"]]
const BURROW_PRESSES: Dictionary = {0: 0, 8: 1, 60: 2}
const BURROW_HOLDS: int = 18
## The fight's staffs (card ids by slot, one row a staff).
const FIGHT_STAFFS: Array = [["fire", "bolt"], ["frost", "nova", "bolt"]]
## How long the possessed scene's possessions last (past its ticks).
const POSSESSED_SECONDS: float = 60.0
const STORM: Dictionary = {
	"id": "sim_storm",
	"casts": [
		{"player": 0, "staff": 0, "cards": ["plus_two", "frost", "nova", "bolt"], "at": 0.0, "origin": Vector2(-80.0, 0.0), "aim": Vector2.RIGHT},
		{"player": 1, "staff": 0, "cards": ["chain", "fire", "bolt"], "at": 0.5, "origin": Vector2(-80.0, 40.0), "aim": Vector2.RIGHT},
		{"player": 2, "staff": 0, "cards": ["homing", "lightning", "bolt"], "at": 0.2, "origin": Vector2(-60.0, -60.0), "aim": Vector2.UP},
	],
	"imps": [Vector2(40.0, -20.0), Vector2(60.0, 20.0), Vector2(90.0, 0.0)],
}

var name: StringName
var _root: Node
var _fight: AIFixture = null
var _stage: StageScript = null
## The ticks stepped (the leap scene's clock: its presses are its input, `restore` takes it on).
var _ticks: int = 0


func _init(root: Node, scene: StringName) -> void:
	name = scene
	_root = root
	match scene:
		&"fight", &"possessed", &"sheep":
			_fight = AIFixture.new(root, 2)
			for i in 3:
				_fight.staffed_enemy(FIGHT_STAFFS, Vector2(160.0 + 40.0 * i, 60.0 * i))
			if scene == &"possessed":
				for wizard in _fight.players:
					if Possession.begin(_fight.enemies[0], wizard, POSSESSED_SECONDS) == null:
						push_error("SimScenes: the possession did not start")
		&"fading":
			# Enemies that hover and fade away to elsewhere (graveyard GY13), walls, a hole and a stone.
			_fight = AIFixture.new(root, 2)
			_fight.projectiles.set_bounds(Rect2(-100.0, -100.0, 640.0, 480.0))
			_fight.projectiles.set_walls([Rect2(300.0, -100.0, 32.0, 200.0)] as Array[Rect2])
			_fight.projectiles.set_holes([Rect2(-100.0, 260.0, 200.0, 120.0)] as Array[Rect2])
			_fight.projectiles.grid().set_footprint(200, Vector2(200.0, 150.0), Vector2(48.0, 32.0), 0.0)
			for i in _fight.players.size():
				_fight.players[i].set_local_place(Vector2(60.0 + 40.0 * i, 40.0))
			for i in 3:
				var data: EnemyBase = AIFixture.staffed(FIGHT_STAFFS)
				data.relics = [&"trailing_hem", &"glimmer_cape"] as Array[StringName]
				data.profile = AIFixture.exact().duplicate() as AIProfile
				var plan := RelicPlan.new()
				plan.relic = &"glimmer_cape"
				plan.every = 0.5 + 0.25 * i
				plan.quiet_seconds = 0.5
				data.profile.relic_plans = [plan] as Array[RelicPlan]
				var body: Actor = _fight.imp(Vector2(160.0 + 40.0 * i, 60.0 * i), data)
				AIFixture.ai(body).profile = data.profile
				AIFixture.ai(body).brain.profile = data.profile
		&"uses":
			_fight = AIFixture.new(root, USES_WAYS.size())
			_fight.projectiles.set_bounds(Rect2(-100.0, -100.0, 640.0, 480.0))
			_fight.projectiles.set_holes([Rect2(80.0, 100.0, 160.0, 240.0)] as Array[Rect2])
			_fight.projectiles.grid().set_footprint(200, Vector2(130.0, 40.0), Vector2(120.0, 48.0), 0.0)
			for i in _fight.players.size():
				_fight.players[i].set_local_place(Vector2(40.0, 40.0 + 120.0 * i))
		&"leap", &"burrow":
			_fight = AIFixture.new(root, 1)
			var wizard: Actor = _fight.players[0]
			wizard.set_local_place(Vector2.ZERO)
			wizard.aim = Vector2.RIGHT
			var staffs: Array = LEAP_STAFFS if scene == &"leap" else BURROW_STAFFS
			for at in staffs.size():
				var cards: Array[StringName] = []
				for id: String in staffs[at]:
					cards.append(StringName(id))
				wizard.caster.set_staff(at, cards)
		&"storm":
			_stage = StageScript.new(root, root.get_node_or_null("Registry"))
			if not _stage.start(STORM):
				push_error("SimScenes: the storm's staffs cast nothing")
		_:
			push_error("SimScenes: no scene %s" % scene)


## One tick of the scene.
func step() -> void:
	if _fight != null and (name == &"leap" or name == &"burrow"):
		var wizard: Actor = _fight.players[0] if not _fight.players.is_empty() else null
		if is_instance_valid(wizard) and wizard.is_inside_tree():
			var presses: Dictionary = LEAP_PRESSES if name == &"leap" else BURROW_PRESSES
			if presses.has(_ticks):
				wizard.caster.cast(presses[_ticks])
			if name == &"burrow":
				var frame := _root.get_node("Frames").call(&"frame_of", 0) as InputFrame
				frame.set_move(Vector2.RIGHT)
				frame.hold(0, _ticks < BURROW_HOLDS)
			wizard.step(AIFixture.STEP)
			wizard.move(AIFixture.STEP)
		_ticks += 1
		_fight.run_all(1)
	elif _fight != null and name == &"uses":
		if _ticks == USES_AT:
			for i in USES_SECONDS.size():
				_fight.players[i].mover.hover_for(USES_SECONDS[i])
			_fight.players[2].fade.start(FadeMove.new())
		for i in _fight.players.size():
			var frames: Node = _root.get_node("Frames")
			(frames.call(&"frame_of", i) as InputFrame).set_move(USES_WAYS[i])
			_fight.players[i].tick_step(AIFixture.STEP)
		_ticks += 1
		_fight.run_all(1)
	elif _fight != null and name == &"sheep":
		if _ticks == SHEEP_AT["enemy"]:
			Polymorph.turn(_fight.enemies[0], SHEEP, SHEEP_FOR)
		elif _ticks == SHEEP_AT["wizard"]:
			Polymorph.turn(_fight.players[0], SHEEP, SHEEP_FOR)
		elif _ticks == SHEEP_AT["hurt"]:
			_fight.combat.hit(1, _fight.enemies[0], 1)
		elif _ticks == SHEEP_AT["short"]:
			_fight.enemies[0].polymorph.left = 0.5
		for wizard in _fight.players:
			if is_instance_valid(wizard) and wizard.is_inside_tree():
				wizard.tick_step(AIFixture.STEP)
		_ticks += 1
		_fight.run_all(1)
	elif _fight != null and name == &"possessed":
		# The wizards step too: a possessed one is driven by the enemy's controller or its puppet.
		for wizard in _fight.players:
			if is_instance_valid(wizard) and wizard.is_inside_tree():
				wizard.step(AIFixture.STEP)
				wizard.set_local_place(wizard.position + wizard.velocity * AIFixture.STEP)
		_fight.run_all(1)
	elif _fight != null:
		_fight.run_all(1)
	elif _stage != null:
		_stage.tick()


## The scene's areas, by name: its services and every actor's body by actor id (from the actor
## table, as `Tick.state_areas` finds them).
func areas() -> Dictionary:
	if _fight != null:
		return _fight.areas({"board": _fight.board})
	if _stage != null:
		return {"actors": _stage.actors, "projectiles": _stage.projectiles, "spells": _stage.spells, "combat": _stage.combat}
	return {}


## Makes this scene as `snapshot` says (online-ready N10): its bodies made again with the scene's
## services, and the scene's own lists of them found again. Its input goes on as `input_from`'s
## (the scene the snapshot was taken from, at that tick: the stage's casts still to come), as a
## replay's frames go on after a snapshot in the game. Returns the snapshot's problems.
func restore(snapshot: Snapshot, input_from: Object = null) -> PackedStringArray:
	if _stage != null and input_from != null and input_from.get(&"_stage") != null:
		var played: StageScript = input_from.get(&"_stage")
		_stage.time = played.time
		_stage.set(&"_pending", (played.get(&"_pending") as Array).duplicate(true))
	if input_from != null and input_from.get(&"_ticks") != null:
		_ticks = input_from.get(&"_ticks")
	if _fight != null:
		var problems: PackedStringArray = snapshot.restore(areas(), _root, func(body: Node) -> void: _fight.wire(body as Actor))
		_fight.regather()
		return problems
	if _stage != null:
		return snapshot.restore(areas(), world())
	return PackedStringArray()


## A stand-in for this scene's input as it is now (the stage's clock and casts to come), for
## `restore`'s `input_from`; it holds no world.
func input_copy() -> Object:
	var copy := InputCopy.new()
	copy._ticks = _ticks
	if _stage != null:
		copy._stage = StageScript.new(_root, null)
		copy._stage.time = _stage.time
		copy._stage.set(&"_pending", (_stage.get(&"_pending") as Array).duplicate(true))
	return copy


class InputCopy:
	extends RefCounted
	var _stage: Object = null
	var _ticks: int = 0


## Changes the fight's world as no snapshot says (for a restore to undo): the first enemy still
## standing dies, and an imp joins.
func disturb() -> void:
	if _fight == null:
		return
	for body in _fight.enemies:
		if is_instance_valid(body) and not body.is_dying():
			body.die(-1)
			break
	_fight.imp(Vector2(400.0, 400.0))


## The world the scene's bodies are under.
func world() -> Node:
	if _stage != null:
		return _stage.world
	return _root


func free_all() -> void:
	if name == &"uses":
		for i in USES_WAYS.size():
			(_root.get_node("Frames").call(&"frame_of", i) as InputFrame).clear()
	if _fight != null:
		_fight.free_all()
	if _stage != null:
		_stage.free_all()
	_fight = null
	_stage = null
