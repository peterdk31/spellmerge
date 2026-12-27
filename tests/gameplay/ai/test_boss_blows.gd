extends "res://tests/support/suite.gd"
## A boss that hits with its own body is there as it hits (content/bosses/README.md, "A layered body"): every melee
## staff of every boss is cast by its real body, and what is drawn of it is measured, whatever moves it (its gesture, a
## limb, a line's load). As the cast leaves, what strikes has gone most of its way; and a body that is itself the swung
## weapon (`BodyGesture.swings`) goes round with the blow its cast draws.
const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const Told := preload("res://tests/support/told_controller.gd")
const STEP: float = 1.0 / 60.0
## The carriers that strike from the hand, and those of them that go on round it, with how far that is (degrees).
const MELEE: Array[StringName] = [&"katana", &"claws", &"scythe", &"hammer", &"flail", &"whip", &"javelin"]
const ROUND: Dictionary[StringName, float] = {&"scythe": 360.0, &"claws": 300.0, &"katana": 120.0}
const WAYS: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]
## A strike is measured from where it was so many ticks before its cast leaves to the farthest it is from there in so
## many after, and it has gone this share of that at the least as the cast leaves.
const BEFORE: int = 12
const AFTER: int = 8
const GONE: float = 0.5
## One that goes less far than this over the picture (px) shows its strike another way: x aimed to a side, y aimed up or
## down, where one that swings from side to side is pressed and thrown.
const SEEN: Vector2 = Vector2(45.0, 95.0)
## How far a body may be from the blow it goes round with (degrees), and the share of its way round it goes at the least.
const BESIDE: float = 45.0
const GOES_ROUND: float = 0.75
## A boss whose fight came before its body: a picture with no part that could strike, so nothing to measure. It leaves
## this list with its body (`test_a_plain_body_is_measured_once_it_has_parts`).
const PLAIN: Array[StringName] = []

var fx: Fixture
## Where the next body stands: nothing one of them leaves reaches another.
var _next: Vector2 = Vector2.ZERO


## One staff's cast, a tick at a time: where the ends of each part were drawn, the tick the cast left at, how far the
## body turned while it struck and the farthest it was from its blow (degrees).
class Film:
	extends RefCounted
	var ends: Array[PackedVector2Array] = []
	var left: int = -1
	var turned: float = 0.0
	var beside: float = 0.0
	## Where its blow pointed the tick before (radians; NAN: none was out).
	var blade: float = NAN


func before_each() -> void:
	fx = Fixture.new(root)
	_next = Vector2.ZERO
	fx.players[0].set_local_place(Vector2(5000.0, 5000.0))


func after_each() -> void:
	fx.free_all()


func test_what_strikes_is_there_as_the_cast_leaves() -> void:
	var measured: int = 0
	for data: EnemyBase in _bosses():
		for entry: StaffCards in _melee_of(data):
			var gesture: BodyGesture = _gesture_of(data, entry.staff.wind_cue)
			if gesture != null and gesture.swings:
				continue
			# (One with no gesture strikes its own way: a line's lash, or `LyingPose`, which has its own tests.)
			check(gesture == null or gesture.blow > 0.0 or gesture.lands > 0.0, "%s, %s: its body strikes as its cast leaves, not once it has" % [data.id, entry.staff.display_name])
			var seen: int = 0
			for way: Vector2 in WAYS:
				var film: Film = _film(data, entry, way)
				var name: String = "%s, %s, aimed %s" % [data.id, entry.staff.display_name, way]
				var cast: bool = film.left >= BEFORE and film.ends.size() > film.left + AFTER
				check(cast, "%s: it is cast" % name)
				if not cast:
					continue
				var most: int = _farthest(film)
				var goes: float = _goes(film, most, film.left + AFTER)
				if goes < (SEEN.x if way.x != 0.0 else SEEN.y):
					continue
				measured += 1
				seen += 1
				var gone: float = film.ends[film.left - BEFORE][most].distance_to(film.ends[film.left][most]) / goes
				check(gone > GONE, "%s: as its cast leaves its strike is there (%.0f %% of its %.0f px)" % [name, gone * 100.0, goes])
			check(seen > 0 or gesture == null, "%s, %s: its body is seen to strike" % [data.id, entry.staff.display_name])
	check(measured >= 40, "the bosses' melee strikes were found and seen (%d)" % measured)


func test_a_body_that_is_the_weapon_goes_round_with_its_blow() -> void:
	var measured: int = 0
	for data: EnemyBase in _bosses():
		for entry: StaffCards in _melee_of(data):
			var gesture: BodyGesture = _gesture_of(data, entry.staff.wind_cue)
			var arc: float = 0.0
			for card: StringName in entry.cards:
				arc = maxf(arc, ROUND.get(card, 0.0))
			if gesture == null or not gesture.swings:
				continue
			measured += 1
			for way: Vector2 in WAYS:
				var film: Film = _film(data, entry, way)
				var name: String = "%s, %s, aimed %s" % [data.id, entry.staff.display_name, way]
				check(not is_nan(film.blade), "%s: its blow is drawn" % name)
				check(film.beside < BESIDE, "%s: its body is where its blow is all the way (%.0f degrees off at the most)" % [name, film.beside])
				check(arc > 0.0, "%s: how far round its carrier goes is known (`ROUND`)" % name)
				check(film.turned > arc * GOES_ROUND, "%s: it goes the whole way with it (%.0f of %.0f degrees)" % [name, film.turned, arc])
	check(measured >= 3, "bodies that swing were found (%d)" % measured)


func test_a_plain_body_is_measured_once_it_has_parts() -> void:
	for data: EnemyBase in fx.registry.call("get_all", &"bosses"):
		if data.id in PLAIN:
			_next += Vector2(0.0, -3000.0)
			check(_ends(fx.enemy(data.scene, data, _next)).is_empty(), "%s has parts that strike now: take it out of PLAIN" % data.id)


func _bosses() -> Array:
	return fx.registry.call("get_all", &"bosses").filter(func(data: EnemyBase) -> bool: return data.id not in PLAIN)


func _melee_of(data: EnemyBase) -> Array[StaffCards]:
	var found: Array[StaffCards] = []
	var cues: Array[String] = []
	var entries: Array[StaffCards] = data.staffs.duplicate()
	for phase in data.phases:
		entries.append_array(phase.staffs)
	for entry in entries:
		# A phase's staff that is an earlier one again is measured once.
		var called: String = "%s %s" % [entry.staff.wind_cue, entry.staff.display_name]
		if called not in cues and entry.cards.any(func(card: StringName) -> bool: return card in MELEE):
			cues.append(called)
			found.append(entry)
	return found


func _gesture_of(data: EnemyBase, cue: StringName) -> BodyGesture:
	var body: Node = data.scene.instantiate()
	var found: BodyGesture = null
	var look := body.get_node_or_null(^"CreatureLook") as CreatureLook
	if look != null:
		for one: BodyGesture in look.gestures:
			if one.cue == cue:
				found = one
	body.free()
	return found


## `data`'s body casts `entry` along `way`, with nobody near.
func _film(data: EnemyBase, entry: StaffCards, way: Vector2) -> Film:
	var film := Film.new()
	_next += Vector2(0.0, -3000.0)
	var body: Actor = fx.enemy(data.scene, data, _next)
	var told := own(Told.new()) as Told
	body.drive(told)
	body.health.invincible = true
	for n in 30:
		_run(body)
	body.inventory.take_up(entry, 0)
	for n in 10:
		_run(body)
	told.press(body, 0, way)
	var pose: BodyPose = Fixture.look(body).body()
	var was: float = _points(body, pose)
	for n in 200:
		_run(body)
		film.ends.append(_ends(body))
		if film.left < 0 and n > 3 and not body.caster.is_winding(0):
			film.left = n
		if film.left >= 0:
			_beside(film, body, pose)
			if pose.is_striking():
				film.turned += absf(rad_to_deg(angle_difference(deg_to_rad(was), deg_to_rad(_points(body, pose)))))
			if n >= film.left + 24:
				break
		was = _points(body, pose)
	fx.enemies.erase(body)
	body.free()
	return film


## How far the body's head is from the blow of its own that is out. (A look is stepped before the spells are: it shows
## where the blow was the tick before.)
func _beside(film: Film, body: Actor, pose: BodyPose) -> void:
	for blows: SwingView in [fx.spells.view.swings(), fx.spells.view.rakes()]:
		for at in blows.rows:
			if blows.on[at] == 0 or blows.actor[at] != body.id:
				continue
			if not is_nan(film.blade):
				film.beside = maxf(film.beside, absf(rad_to_deg(angle_difference(film.blade, deg_to_rad(_points(body, pose)) - PI * 0.5))))
			film.blade = blows.dir[at].angle() + blows.turned[at] * float(blows.side[at])


## The way what it strikes with points (degrees from upright): the body's own, or its staff's head's from its feet, for one
## that bears a staff.
func _points(body: Actor, pose: BodyPose) -> float:
	for child in body.get_node(^"Sprite").get_children():
		if child is StaffBearer and child.has_node(^"Staff"):
			var staff := child.get_node(^"Staff") as Sprite2D
			var its: Rect2 = staff.get_rect()
			var head: Vector2 = body.global_transform.affine_inverse() * staff.global_transform * Vector2(its.get_center().x, its.position.y + its.size.x * 0.5)
			return rad_to_deg(Vector2.UP.angle_to(head))
	return pose.tipped


func _run(body: Actor) -> void:
	body.step(STEP)
	body.move(STEP)
	fx.combat.step(STEP)
	fx.projectiles.step(STEP)
	fx.spells.call("step", STEP)


## Where the ends of each part's art are drawn, from its body.
func _ends(body: Actor) -> PackedVector2Array:
	var found := PackedVector2Array()
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(body.get_node(^"Sprite") as Sprite2D, parts)
	var home: Transform2D = body.global_transform.affine_inverse()
	for part in parts:
		if part is StaffBearer:
			# What strikes is the staff in its hands.
			var staff := part.get_node(^"Staff") as Sprite2D if part.has_node(^"Staff") else null
			if staff != null:
				var held: Transform2D = home * staff.global_transform
				var its: Rect2 = staff.get_rect()
				found.append(held * Vector2(its.get_center().x, its.position.y))
				found.append(held * Vector2(its.get_center().x, its.end.y))
			continue
		var art: Rect2 = part.get_rect()
		var drawn: Transform2D = home * part.global_transform
		found.append(drawn * Vector2(art.get_center().x, art.position.y))
		found.append(drawn * Vector2(art.get_center().x, art.end.y))
	return found


## How far the end `at` gets from where it was before its strike, from the cast's leaving to the tick `last` (px).
func _goes(film: Film, at: int, last: int) -> float:
	var most: float = 0.0
	for tick in range(film.left, last + 1):
		most = maxf(most, film.ends[film.left - BEFORE][at].distance_to(film.ends[tick][at]))
	return most


## Which of its ends goes farthest as it strikes.
func _farthest(film: Film) -> int:
	var most: float = -1.0
	var found: int = 0
	for at in film.ends[film.left].size():
		var goes: float = _goes(film, at, film.left + AFTER)
		if goes > most:
			most = goes
			found = at
	return found
