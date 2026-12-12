extends "res://tests/support/suite.gd"
## The AI places runes and walls from range (gameplay/ai/README.md, "Placing"; the owner,
## 2026-12-12, "teach enemies to place runes and walls from range"): a cast that leaves a still thing
## on the floor a step ahead of its caster (`CastSense.places`) is pressed by where that thing serves
## (`AIBrain.places_on`), not as a cast within a body's length: a homing rune at a foe it creeps to,
## laid toward where the foe is heading; a wall across the line between the two, to stop the foe's
## shots. Never one on itself. Real cards, the imp's body, stepped by hand.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")

## How far off the foe stands: well past any body's length.
const FAR: float = 120.0

var fx: Fixture
var found: PackedInt32Array = PackedInt32Array()


func before_each() -> void:
	fx = Fixture.new(root, 1)
	fx.projectiles.set_bounds(Rect2(-640.0, -360.0, 1280.0, 720.0))


func after_each() -> void:
	fx.free_all()


## Steps `body` until a hazard of its own lies on the floor (at most `most` steps); its slot, or -1.
## `from` gets where the body's middle (its place and body offset: where it casts from) was as it was placed.
func _until_placed(body: Actor, most: int, from: Array[Vector2]) -> int:
	for i in most:
		var before: Vector2 = body.place()
		fx.run(body, 1)
		if fx.projectiles.hazards_hurting(body, found) > 0:
			from.append(before + body.body_offset)
			return found[0]
	return -1


func _middle(body: Actor) -> Vector2:
	return body.place() + body.body_offset


func _body_radius(body: Actor) -> float:
	return body.hurtbox.outer_radius() if body.hurtbox != null else 0.0


func test_a_homing_rune_is_laid_from_range() -> void:
	fx.players[0].set_local_place(Vector2(FAR, 0.0))
	var imp: Actor = fx.staffed_enemy([["frost", "homing", "rune"]], Vector2.ZERO)
	var from: Array[Vector2] = []
	var slot: int = _until_placed(imp, 160, from)
	check(slot >= 0, "an enemy with a homing rune lays it at a foe %d px off" % int(FAR))
	if slot < 0:
		return
	var at: Vector2 = fx.projectiles.hazard_position(slot)
	var caster: Vector2 = from[0]
	var to_foe: Vector2 = _middle(fx.players[0]) - caster
	check(to_foe.length() > 80.0, "from range: %s" % to_foe.length())
	check((at - caster).dot(to_foe.normalized()) > 0.0, "ahead of it, toward the foe: %s from %s" % [at, caster])
	check(at.distance_to(caster) >= fx.projectiles.hazard_radius(slot) + _body_radius(imp) - 0.5, "never on itself: %s from %s" % [at, caster])


func test_a_rune_is_laid_where_the_foe_is_heading() -> void:
	fx.players[0].set_local_place(Vector2(FAR, 0.0))
	var leading: AIProfile = Fixture.exact().duplicate() as AIProfile
	leading.lead = 1.0
	var imp: Actor = fx.staffed_enemy([["frost", "homing", "rune"]], Vector2.ZERO, leading)
	Fixture.ai(imp).brain.aim_tuning = null
	# The foe walks down the screen (its velocity is what the AI reads; nobody steps it).
	fx.players[0].velocity = Vector2(0.0, 80.0)
	var from: Array[Vector2] = []
	var slot: int = _until_placed(imp, 160, from)
	check(slot >= 0, "it lays the rune")
	if slot < 0:
		return
	var at: Vector2 = fx.projectiles.hazard_position(slot)
	check(at.y - from[0].y > 5.0, "led down the way the foe walks: %s from %s" % [at, from[0]])


func test_a_rune_that_stays_put_is_laid_only_near() -> void:
	fx.players[0].set_local_place(Vector2(FAR, 0.0))
	var imp: Actor = fx.staffed_enemy([["frost", "rune"]], Vector2.ZERO)
	var sense: CastSense = imp.caster.next_cast_sense(0)
	check(sense != null and sense.places and sense.creep_reach == 0.0, "a plain rune is placed and does not creep")
	var brain: AIBrain = Fixture.ai(imp).brain
	fx.run(imp, 1)
	check(not brain.places_on(sense), "a rune that stays where it appears does not serve %d px off" % int(FAR))


func test_a_wall_is_raised_between_from_range() -> void:
	fx.players[0].set_local_place(Vector2(FAR, 0.0))
	var imp: Actor = fx.staffed_enemy([["frost", "wall"]], Vector2.ZERO)
	var from: Array[Vector2] = []
	var slot: int = _until_placed(imp, 160, from)
	check(slot >= 0, "an enemy with a wall raises it at a foe %d px off" % int(FAR))
	if slot < 0:
		return
	var at: Vector2 = fx.projectiles.hazard_position(slot)
	var caster: Vector2 = from[0]
	var foe: Vector2 = _middle(fx.players[0])
	var line: Vector2 = foe - caster
	var along: float = (at - caster).dot(line.normalized())
	check(line.length() > 80.0, "from range: %s" % line.length())
	check(along > _body_radius(imp) and along < line.length() - _body_radius(fx.players[0]), "between the two: %s along %s" % [along, line.length()])
	check(absf((at - caster).cross(line.normalized())) < 8.0, "on the line between them: %s" % at)
	var half: Vector2 = fx.projectiles.hazard_half(slot)
	check(absf(half.normalized().dot(line.normalized())) < 0.2, "and across it: its row %s" % half)
	check(at.distance_to(caster) > _body_radius(imp) + fx.projectiles.hazard_radius(slot), "never on itself: %s from %s" % [at, caster])


func test_nothing_is_placed_at_its_own_feet_behind_a_wall() -> void:
	# A wall just ahead would put a rune at its own feet (`SpellLaunches._placed_at`): with no clear
	# line to the foe it lays none, and whatever it lays later is away from where it stood.
	fx.projectiles.set_walls([Rect2(16.0, -48.0, 16.0, 96.0)] as Array[Rect2])
	fx.players[0].set_local_place(Vector2(FAR, 0.0))
	var imp: Actor = fx.staffed_enemy([["frost", "homing", "rune"]], Vector2.ZERO)
	var brain: AIBrain = Fixture.ai(imp).brain
	fx.run(imp, 1)
	check(not brain.places_on(imp.caster.next_cast_sense(0)), "no clear line, no rune")
	var from: Array[Vector2] = []
	var slot: int = _until_placed(imp, 120, from)
	if slot >= 0:
		var at: Vector2 = fx.projectiles.hazard_position(slot)
		check(at.distance_to(from[0]) >= fx.projectiles.hazard_radius(slot) + _body_radius(imp) - 0.5, "laid away from itself: %s from %s" % [at, from[0]])
