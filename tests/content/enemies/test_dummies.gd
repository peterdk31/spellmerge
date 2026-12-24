extends "res://tests/support/suite.gd"
## The dummies (staffs B7; actors since G6; on the enemy AI like every enemy, enemy AI
## AI8). The training dummy (an actor with Health, a Hurtbox, its DummyLook and an AIController
## with the `post` profile, no staff and no Mover) never dies or moves and shows damage numbers (every
## actor's, props W5), damage
## per second over the last 5 s, its statuses and reactions; the shooting dummy (an actor driven by
## its AIController) stands still and fires slow, telegraphed shots at the nearest wizard (its
## staff: `slow · bolt`). Uses the real Combat, Events, Projectiles, Spells and Actors autoloads;
## time moves through the actor's step().

const ActorsScript := preload("res://core/actors/actors.gd")
const TrainingData := preload("res://content/enemies/training_dummy/training_dummy.tres")
const ShootingData := preload("res://content/enemies/shooting_dummy/shooting_dummy.tres")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
## What the tests write between ticks (hits, statuses) handed to the views as a close would (a
## detached suite run: the dummy is stepped by hand, so no tick closes).
const HandOver := preload("res://tests/support/hand_over.gd")

var combat: Node
var events: EventBus
var projectiles: Node


func before_each() -> void:
	combat = root.get_node("Combat")
	events = EventBus.of(root)
	projectiles = root.get_node("Projectiles")
	projectiles.call("clear")


func after_each() -> void:
	projectiles.call("clear")
	AIController.think_every = AIController.THINK_EVERY


func _training() -> Actor:
	var dummy := TrainingData.scene.instantiate() as Actor
	dummy.data = TrainingData
	dummy.position = Vector2(100.0, 100.0)
	root.add_child(own(dummy))
	dummy.ticking = false
	return dummy


## The seconds Feel's local stop still holds `dummy` for (a hit just landed on it).
func _held_seconds(dummy: Actor) -> float:
	return (root.get_node("Actors") as Node).call("held_left", dummy.id) as float


## What the training dummy shows.
func _look(dummy: Actor) -> DummyLook:
	return dummy.get_node("DummyLook") as DummyLook


## `dummy` stepped by hand `seconds` on, what was written since its last step handed to the views
## first (its look reads Combat's view).
func _step(dummy: Actor, seconds: float) -> void:
	HandOver.now(root)
	dummy.step(seconds)


## The hub's look: a hit jolts him through the strip's frames and back to rest, and left alone he peeks.
func test_a_hit_jolts_the_wizard_of_straw_and_left_alone_he_peeks() -> void:
	var dummy: Actor = _training()
	var look: DummyLook = _look(dummy)
	var body := dummy.get_node("Sprite") as Sprite2D
	look._alone = 0.0
	_step(dummy, 0.02)
	check_equal(body.frame, 0, "at rest")
	combat.call("hit", -1, dummy, 5.0)
	var seen: Array[int] = []
	for i in 60:
		_step(dummy, 0.02)
		if seen.is_empty() or body.frame != seen[-1]:
			seen.append(body.frame)
	check_equal(seen.filter(func(f: int) -> bool: return f > 0), [1, 2, 3, 4, 5, 6], "jolted, his hat off and on, swaying out")
	check_equal(body.frame, 0, "and at rest again")
	seen.clear()
	for i in roundi((DummyLook.PEEK_EVERY + DummyLook.PEEK_SECONDS) / 0.02) + 5:
		_step(dummy, 0.02)
		if seen.is_empty() or body.frame != seen[-1]:
			seen.append(body.frame)
	check_equal(seen, [0, DummyLook.PEEK_HALF, DummyLook.PEEK_OPEN, DummyLook.PEEK_HALF, 0] as Array[int], "an eye opens, looks and shuts")


func test_the_data_names_its_scene() -> void:
	check_equal(TrainingData.id, &"training_dummy", "training dummy id")
	check_equal(ShootingData.id, &"shooting_dummy", "shooting dummy id")
	check(ShootingData.move_speed == 0.0, "the shooting dummy does not walk")


func test_the_training_dummy_plays_by_the_ai_and_stands() -> void:
	var dummy := _training()
	var ai := dummy.get_node("AIController") as AIController
	check(ai != null and dummy.controller == ai, "an AI drives it, as every enemy")
	check_equal(ai.brain.profile.name, "post", "by the post profile")
	check_equal(dummy.team(), ActorsScript.TEAM_ENEMIES, "on the enemies' team, so enemies never target it")
	check(dummy.caster == null and dummy.mover == null, "no staff to cast and no legs to walk")
	for i in 20:
		_step(dummy, 0.1)
	check_equal(dummy.position, Vector2(100.0, 100.0), "so it stands where it was put")


func test_the_training_dummy_never_dies() -> void:
	var dummy := _training()
	for i in 50:
		combat.call("hit", 0, dummy, 100000)
	check(combat.call("is_registered", dummy) as bool, "still a target after 5 million damage")
	check(is_instance_valid(dummy) and not dummy.is_queued_for_deletion(), "still standing")


func test_it_never_moves() -> void:
	var dummy := _training()
	combat.call("hit", 0, dummy, 5, Vector2.RIGHT, 400.0)
	events.emit_signal("target_move_requested", 0, dummy, Vector2(300.0, 300.0))
	events.emit_signal("pull_requested", 0, Vector2(140.0, 100.0), 80.0, 300.0, 0, Vector2(140.0, 100.0))
	_step(dummy, 0.5)
	check_equal(dummy.position, Vector2(100.0, 100.0), "knockback, a swap and a pull leave it where it is")


## The dummy's numbers are every actor's (props W5): each hit's number in Feel's one drawer.
func test_damage_numbers_show_each_hit() -> void:
	var dummy := _training()
	var numbers: Node = (root.get_node("Feel") as Node).call("damage_numbers")
	numbers.call("set_shown", false)
	numbers.call("set_shown", true)
	check(dummy.damage_numbers != null, "the dummy wears its numbers")
	combat.call("hit", 0, dummy, 12)
	combat.call("hit", 1, dummy, 7)
	numbers.call("step", 0.0)
	var shown: PackedStringArray = numbers.call("shown_texts")
	check(shown.has("12") and shown.has("7"), "a number per hit: %s" % [shown])
	numbers.call("step", dummy.damage_numbers.seconds + 0.05)
	check_equal(numbers.call("live"), 0, "numbers fade out")


func test_dps_covers_the_last_five_seconds() -> void:
	var dummy := _training()
	# 10 damage every half second for 5 seconds: 20 per second.
	for i in 10:
		combat.call("hit", 0, dummy, 10)
		_step(dummy, 0.5)
	check(absf(_look(dummy).dps() - 20.0) < 2.5, "steady 20 a second reads about 20, got %s" % _look(dummy).dps())
	check_equal(_look(dummy).total_damage, 100, "the total")
	_step(dummy, DummyLook.DPS_WINDOW + 0.5)
	check_equal(_look(dummy).dps(), 0.0, "five quiet seconds bring it back to 0")


func test_a_short_burst_is_not_watered_down() -> void:
	var dummy := _training()
	combat.call("hit", 0, dummy, 30)
	# Feel holds a body in a hit for a few hundredths of a second (a local stop): it runs the rest.
	_step(dummy, 1.0 + _held_seconds(dummy))
	check(absf(_look(dummy).dps() - 30.0) < 0.5, "30 in the first second reads 30, not 6, got %s" % _look(dummy).dps())


func test_burn_ticks_count() -> void:
	var dummy := _training()
	combat.call("apply_status", 0, dummy, &"burn", 2.0, 10.0)
	for i in 20:
		combat.call("step", 0.1)
		_step(dummy, 0.1)
	check(_look(dummy).total_damage > 0, "burn damage, which sends no damage_dealt, reaches the total")


func test_statuses_and_reactions_show() -> void:
	var dummy := _training()
	combat.call("apply_status", 0, dummy, &"chill", 2.0, 30.0)
	HandOver.now(root)
	check(_look(dummy).status_text().contains("Chill"), "a status is named, got '%s'" % _look(dummy).status_text())
	events.emit_signal("reaction_triggered", 0, &"shatter", dummy.position + dummy.body_offset, -1)
	check(_look(dummy).status_text().contains("Shatter!"), "a reaction on it is named")
	events.emit_signal("reaction_triggered", 0, &"thaw", Vector2(400.0, 400.0), -1)
	check(not _look(dummy).status_text().contains("Thaw"), "a reaction elsewhere is not")
	# In a tick the label hears as a view (perf plan T4-9b): after the steps, and by where the
	# dummy stood as the reaction was sent.
	ViewLater.holding = true
	var kept: int = ViewLater.waiting()
	events.emit_signal("reaction_triggered", 0, &"rift", Vector2(400.0, 400.0), -1)
	# (Any other view's call for it, Feel's, is kept either way.)
	var elsewhere: int = ViewLater.waiting() - kept
	events.emit_signal("reaction_triggered", 0, &"flare", dummy.position + dummy.body_offset, -1)
	check_equal(ViewLater.waiting() - kept - elsewhere, elsewhere + 1, "the label keeps a call for a reaction on it, none for one elsewhere")
	check(not _look(dummy).status_text().contains("Flare"), "one on it waits for the steps' end")
	ViewLater.run()
	check(_look(dummy).status_text().contains("Flare!"), "and is named after them")
	_step(dummy, DummyLook.REACTION_TIME + 0.1 + _held_seconds(dummy))
	check(not _look(dummy).status_text().contains("Shatter"), "the reaction's name goes after a while")


func test_the_shooting_dummy_fires_slow_telegraphed_shots_at_the_nearest_wizard() -> void:
	var dummy := ShootingData.scene.instantiate() as Actor
	dummy.data = ShootingData
	dummy.position = Vector2(100.0, 100.0)
	# Two wizards as the projectile manager knows them: hurt circles on the wizards' layer.
	var near := own(Node2D.new()) as Node2D
	near.position = Vector2(100.0, 300.0)
	var far := own(Node2D.new()) as Node2D
	far.position = Vector2(350.0, 100.0)
	for wizard: Node2D in [near, far]:
		root.add_child(wizard)
		projectiles.call("add_target", wizard, 8.0, ProjectileManagerScript.LAYER_PLAYER)
	root.add_child(own(dummy))
	dummy.ticking = false
	var ai := dummy.get_node("AIController") as AIController
	# Stepped by hand, one decision a step (the AI's tests' rate; `after_each` puts the game's back).
	AIController.think_every = 1
	_step(dummy, 0.05)
	check(ai.is_telegraphing(), "a wizard 200 px away is in range: the telegraph shows")
	check(dummy.aim.is_equal_approx(Vector2.DOWN), "it aims at the nearest wizard")
	check(ai.windup_time >= 1.0, "the telegraph is long (%s s)" % ai.windup_time)
	_step(dummy, ai.windup_time)
	# The cast winds up in Spells (docs/milestones/cast-timing.md): it leaves as Spells steps on.
	(root.get_node("Spells") as Node).call("step", ai.windup_time)
	check_equal(projectiles.call("get_count") as int, 1, "the shot flies")
	# Every shot leaves SpellLimits.SHOT_SPEED_START times its speed and slows (the default motion).
	var speed: float = (projectiles.call("get_velocity_of", 0) as Vector2).length() / SpellLimits.SHOT_SPEED_START
	check(speed > 0.0 and speed <= 80.0, "its staff's shot (slow · bolt) is slow (%.1f px/s)" % speed)
	check_equal(dummy.velocity, Vector2.ZERO, "it never walks")
