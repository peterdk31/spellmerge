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
	# Its first looks: it sees the wall across its line (perceived at its reaction's pace).
	for i in 8:
		fx.run(imp, 1)
		if not brain.line_clear:
			break
	check(not brain.line_clear, "the wall stands across its line to the foe")
	check(not brain.places_on(imp.caster.next_cast_sense(0)), "no clear line, no rune")
	var from: Array[Vector2] = []
	var slot: int = _until_placed(imp, 120, from)
	if slot >= 0:
		var at: Vector2 = fx.projectiles.hazard_position(slot)
		check(at.distance_to(from[0]) >= fx.projectiles.hazard_radius(slot) + _body_radius(imp) - 0.5, "laid away from itself: %s from %s" % [at, from[0]])


func test_a_ready_creeping_rune_draws_the_band_in_and_a_plain_one_does_not() -> void:
	# A lobber's band comes from its far bolt; a ready homing rune brings its far edge in to where the
	# rune serves, so it steps in to lay it. A plain rune serves only near and leaves the band be.
	fx.players[0].set_local_place(Vector2(FAR, 0.0))
	var bolt_only: Actor = fx.staffed_enemy([["frost", "reach", "bolt"]], Vector2(0.0, 200.0))
	var with_plain: Actor = fx.staffed_enemy([["frost", "reach", "bolt"], ["frost", "rune"]], Vector2(0.0, -200.0))
	var with_homing: Actor = fx.staffed_enemy([["frost", "reach", "bolt"], ["frost", "homing", "rune"]], Vector2(0.0, 400.0))
	fx.run_all(1)
	var far_edge: float = Fixture.ai(bolt_only).brain.band_max
	var homing: CastSense = with_homing.caster.next_cast_sense(1)
	check(far_edge > AIBrain.place_far(homing), "the bolt's band reaches past the rune: %s" % far_edge)
	check_equal(Fixture.ai(with_plain).brain.band_max, far_edge, "a plain rune leaves it be")
	check(is_equal_approx(Fixture.ai(with_homing).brain.band_max, AIBrain.place_far(homing) * AIBrain.PLACE_STEP_IN), "a ready homing rune draws it in: %s" % Fixture.ai(with_homing).brain.band_max)


func test_a_bolt_that_also_places_is_judged_by_its_flight() -> void:
	var imp: Actor = fx.staffed_enemy([["double", "wall", "bolt"]], Vector2.ZERO)
	var sense: CastSense = imp.caster.next_cast_sense(0)
	check(sense != null and sense.reach > 100.0 and sense.places, "Double casts a wall and a bolt together")
	if sense == null or sense.reach <= 0.0:
		return
	fx.players[0].set_local_place(Vector2(sense.reach * 0.5, 0.0))
	fx.run(imp, 1)
	check(Fixture.ai(imp).brain.reaches(sense), "in its bolt's reach, though past where its wall serves")


## A shot of `cards` carries what it places to its end (`CastSense.drops`): with the foe a little
## past where that lands, it is cast, and lands short of the foe, on the line between the two.
## Returns the hazard's slot (-1 none); `from` gets where the caster's middle was as it cast.
func _drop_at_range(cards: Array, past: float, from: Array[Vector2]) -> int:
	var imp: Actor = fx.staffed_enemy([cards], Vector2.ZERO)
	var sense: CastSense = imp.caster.next_cast_sense(0)
	check(sense != null and sense.drops, "%s carries a placing to its end" % [cards])
	if sense == null or not sense.drops:
		return -1
	fx.players[0].set_local_place(Vector2(sense.drop_reach + past, 0.0))
	var cast_from: Array[Vector2] = []
	imp.caster.cast_done.connect(func(_staff: int, _o: Vector2, _d: Vector2) -> void:
		if cast_from.is_empty():
			cast_from.append(imp.place() + imp.body_offset))
	for i in 60 * 6:
		fx.run(imp, 1)
		# The foe holds still, past where the shot ends.
		fx.players[0].set_local_place(Vector2(sense.drop_reach + past, 0.0))
		if not cast_from.is_empty() and fx.projectiles.hazards_hurting(imp, found) > 0:
			from.append(cast_from[0])
			return found[0]
	return -1


func test_a_shot_carries_a_wall_to_range_and_it_rises_across_its_way() -> void:
	var from: Array[Vector2] = []
	var slot: int = _drop_at_range(["on_expire", "bolt", "frost", "wall"], 60.0, from)
	check(slot >= 0, "a bolt that carries a wall is cast at a foe past where the wall rises")
	if slot < 0:
		return
	var at: Vector2 = fx.projectiles.hazard_position(slot)
	var foe: Vector2 = _middle(fx.players[0])
	var line: Vector2 = foe - from[0]
	var along: float = (at - from[0]).dot(line.normalized())
	check(along > 200.0 and along < line.length() - _body_radius(fx.players[0]), "far off, short of the foe: %s along %s" % [along, line.length()])
	check(absf((at - from[0]).cross(line.normalized())) < 8.0, "on the line between them: %s" % at)
	check(absf(fx.projectiles.hazard_half(slot).normalized().dot(line.normalized())) < 0.2, "across the shot's way: its row %s" % fx.projectiles.hazard_half(slot))


func test_a_shot_carries_a_rune_to_range_short_of_the_foe() -> void:
	for cards: Array in [["on_expire", "bolt", "frost", "homing", "rune"], ["on_expire", "bolt", "skyfall", "frost", "homing", "rune"]]:
		fx.free_all()
		fx = Fixture.new(root, 1)
		fx.projectiles.set_bounds(Rect2(-640.0, -360.0, 1280.0, 720.0))
		var from: Array[Vector2] = []
		var slot: int = _drop_at_range(cards, 60.0, from)
		check(slot >= 0, "%s is cast at a foe past where its rune lands" % [cards])
		if slot < 0:
			continue
		var at: Vector2 = fx.projectiles.hazard_position(slot)
		var sense: CastSense = fx.enemies[0].caster.next_cast_sense(0)
		var foe: Vector2 = _middle(fx.players[0])
		check(absf(at.distance_to(from[0]) - sense.drop_reach) < 12.0, "%s lands where the AI sensed it would: %s from %s, sensed %s" % [cards, at, from[0], sense.drop_reach])
		check(at.distance_to(foe) < sense.drop_creep, "within its creep of the foe: %s" % at.distance_to(foe))


func test_a_ready_carried_placing_holds_the_band_where_it_lands() -> void:
	var imp: Actor = fx.staffed_enemy([["frost", "faster", "reach", "bolt"], ["on_expire", "bolt", "frost", "wall"]], Vector2.ZERO)
	fx.players[0].set_local_place(Vector2(600.0, 0.0))
	fx.run(imp, 1)
	var window: Vector2 = AIBrain.lay_window(imp.caster.next_cast_sense(1))
	var brain: AIBrain = Fixture.ai(imp).brain
	check(window.x > 200.0 and window.y > window.x, "a window past the wall: %s" % window)
	check(is_equal_approx(brain.band_max, window.y) and brain.band_min >= window.x - 0.01, "the band is that window while it is ready: %s..%s" % [brain.band_min, brain.band_max])


func test_a_lobber_steps_in_to_lay_its_rune() -> void:
	# Its far bolt keeps it well off; while its homing rune is ready it walks in keenly
	# (`AIBrain.laying`, `keep range`) and lays it, rather than standing off casting.
	fx.players[0].set_local_place(Vector2(300.0, 0.0))
	var imp: Actor = fx.staffed_enemy([["frost", "faster", "reach", "bolt"], ["frost", "homing", "rune"]], Vector2.ZERO)
	var from: Array[Vector2] = []
	var slot: int = _until_placed(imp, 60 * 8, from)
	check(Fixture.ai(imp).brain.fight_far > 300.0, "its bolt's band reaches past the foe: %s" % Fixture.ai(imp).brain.fight_far)
	check(slot >= 0, "it lays its rune within eight seconds")
	if slot >= 0:
		check(from[0].distance_to(_middle(fx.players[0])) < 200.0, "having stepped in: %s" % from[0].distance_to(_middle(fx.players[0])))
