extends "res://tests/support/suite.gd"
## Nothing that is shot gets through the front of a body that holds one up (`FrontGuard` with `stops_beams`,
## `ShotFronts`; the owner, 2026-12-24: "one clear rule"): every carrier card there is, cast at it from before
## it, does it nothing, and what still does is named here with why. A new carrier is held to it by itself.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")

## What passes by its nature: a blade in the hand goes round the front, a body lands past it, a lob comes down
## from above and a pool or a rune lies on the floor.
const PASSES: Dictionary = {
	&"claws": "a blade", &"flail": "a blade", &"javelin": "a blade", &"katana": "a blade", &"scythe": "a blade", &"whip": "a blade",
	&"hammer": "a blow from above", &"lob": "from above", &"thunderbolt": "from above",
	&"dash": "a body", &"leap": "a body", &"teleport": "a body",
	&"pool": "on the floor", &"rune": "on the floor",
}
## What is shot and hurts: each of these must hurt the same body with its front shut, or the test sees nothing.
const SHOT: Array[StringName] = [&"atom", &"beam", &"black_hole", &"bolt", &"chakram", &"pulse", &"rocket", &"saw", &"spray", &"swap", &"wisps"]
const AWAY: Array[float] = [110.0, 60.0]
const STEPS: int = 60

var _registry: Node
## What the front of the last body asked lost of its own health (`FrontWear`).
var _spent: float = 0.0


func before_each() -> void:
	_registry = own(preload("res://core/registry/registry.gd").new()) as Node
	_registry.call("scan")


## What the cards `row` do a body that aims right, its front up or `shut`, cast at it from `at` off its middle.
func _harm(row: Array, at: Vector2, shut: bool = false) -> float:
	var fx := Fixture.new(root)
	fx.players[0].set_local_place(Vector2(3000.0, 0.0))
	var data: EnemyBase = Fixture.staffed([])
	data.move_speed = 0.0
	data.max_health = 5000.0
	var guard := FrontGuard.new()
	guard.reach = 30.0
	guard.stops_beams = true
	guard.lands_past = true
	guard.wears = FrontWear.new()
	guard.wears.health_share = 1.0
	var body: Actor = data.scene.instantiate() as Actor
	body.add_child(guard)
	body.data = data
	fx.wire(body)
	root.add_child(body)
	body.ticking = false
	fx.enemies.append(body)
	body.aim = Vector2.RIGHT
	fx.run(body, 1)
	guard.take_phase(EnemyPhase.Front.SHUT if shut else EnemyPhase.Front.OPEN)
	fx.run(body, 6)
	var caster: Actor = fx.wizard(1, body.place() + body.body_offset + at, null, Fixture.staff_entry(row, 1000.0, 1000.0, 0.0, 0.0).staff, [row, [], [], []])
	for n in STEPS:
		caster.aim = -at.normalized()
		body.aim = Vector2.RIGHT
		caster.step(Fixture.STEP)
		if n == 0:
			caster.aim = -at.normalized()
			caster.caster.cast(0)
		fx.run(body, 1)
	var harm: float = body.health.max_health - body.health.health
	_spent = (1.0 - guard.whole) * body.health.max_health
	caster.free()
	fx.free_all()
	return harm


func test_no_carrier_that_is_shot_gets_through_the_front() -> void:
	var seen: int = 0
	for card: Resource in _registry.call("get_all", &"spells"):
		if not card is CarrierCard:
			continue
		var id: StringName = (card as CarrierCard).id
		var shut_harm: float = 0.0
		for away in AWAY:
			if PASSES.has(id):
				continue
			check_equal(_harm([id], Vector2(away, 0.0)), 0.0, "%s from %d px before it is stopped" % [id, away])
			if SHOT.has(id):
				shut_harm += _harm([id], Vector2(away, 0.0), true)
		if SHOT.has(id):
			seen += 1
			check(shut_harm > 0.0, "%s hurts it with its front shut" % id)
	check_equal(seen, SHOT.size(), "every card named is there")


func test_from_behind_they_hit() -> void:
	for id: StringName in [&"saw", &"wisps", &"chakram", &"pulse", &"spray"]:
		check(_harm([id], Vector2(-60.0, 0.0)) > 0.0, "%s from behind it hits" % id)


func test_an_explosion_before_the_front_is_stopped_too() -> void:
	check(_harm([&"blast", &"chakram"], Vector2(60.0, 0.0), true) > 0.0, "shut, the ring and its blast hit")
	check_equal(_harm([&"blast", &"chakram"], Vector2(60.0, 0.0)), 0.0, "open, the ring turns back at it and goes off there for nothing")


## A front that wears (`FrontGuard.wears`) is worn by what each shot it stops would have done, whatever carrier it is.
func test_what_it_stops_wears_it_as_it_would_have_hurt() -> void:
	for id: StringName in SHOT:
		_harm([id], Vector2(60.0, 0.0))
		var worn: float = _spent
		var harm: float = _harm([id], Vector2(60.0, 0.0), true)
		# (A Beam works on it longer than on a body it staggers; a ring and a rocket's blast strike once more past it.)
		check(worn >= harm * 0.15 and worn <= harm * 3.5, "%s wears it: %.1f, and hurts for %.1f" % [id, worn, harm])
