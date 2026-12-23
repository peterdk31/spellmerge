extends "res://tests/support/suite.gd"
## The ways across a gap (docs/milestones/across-the-void.md; the owner, 2026-12-23): what carries a
## wizard over the gap round an island and what does not, each played by its real card, mover, combat and
## falls at a gap's lip (tests/support/card_rules_world.gd), at the gap a template has and at the most and
## the least its rough edge may leave (GAPS). The table in content/rooms/README.md ("Ways across a gap")
## is this file's results. A means that no longer reaches, or a shove that does, fails here.

const World := preload("res://tests/support/card_rules_world.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

## The gap as drawn, and the narrowest and the widest its cells come to (tests/content/rooms/test_isles_drawn.gd).
const GAP: float = 56.0
const GAPS: Array[float] = [48.0, 56.0, 64.0]
## A wizard stands at 0, its 6 px circle 2 px short of the lip (a cell of the grid starts there).
const LIP: float = 8.0

var _registry: Node = null


func before_each() -> void:
	_registry = own(RegistryScript.new()) as Node
	_registry.call("scan")


## A wizard at the lip of a gap `gap` wide across the world, holding `cards`.
func _at_lip(gap: float, cards: Array[StringName] = []) -> World:
	var shelf := own(World.Shelf.new()) as World.Shelf
	shelf.base = _registry
	var staff := StaffBase.new()
	staff.id = &"crosser"
	staff.slots = 16
	staff.cooldown = 0.0
	var world := World.new(root, shelf, staff)
	world.add_wizard(cards)
	# It came from the room: a fall brings it back there.
	world.wizard.ground = Vector2(-20.0, world.wizard.place().y)
	world.wizard.has_ground = true
	world.projectiles.set_holes([Rect2(LIP, -480.0, gap, 960.0)] as Array[Rect2])
	return world


## Whether `body` stands on the far ground, never having fallen.
func _is_across(body: Actor, gap: float) -> bool:
	return body.place().x >= LIP + gap and is_equal_approx(body.health.health, World.HEALTH)


## The same of one a foe has hit: across, and no fall (a fifth of its health) paid.
func _is_across_hurt(body: Actor, gap: float) -> bool:
	return body.place().x >= LIP + gap and body.health.health > World.HEALTH * 0.9


## Whether `cards`, cast once at the lip along the gap's way, carry the wizard over `gap`.
func _carried(cards: Array[StringName], gap: float) -> bool:
	var world: World = _at_lip(gap, cards)
	world.press()
	world.run(2.0, 2.0)
	var across: bool = _is_across(world.wizard, gap)
	world.free_all()
	return across


func test_a_dash_a_leap_and_a_teleport_cross() -> void:
	for gap: float in GAPS:
		for card: StringName in [&"dash", &"leap", &"teleport"]:
			check(_carried([card] as Array[StringName], gap), "%s carries a wizard over %s px" % [card, gap])


func test_walking_never_crosses() -> void:
	for gap: float in GAPS:
		var world: World = _at_lip(gap)
		world.walk_at(0, 120, Vector2.RIGHT)
		world.run(2.0, 2.0)
		check(world.wizard.place().x < LIP + 1.0 and is_equal_approx(world.wizard.health.health, World.HEALTH), "a walk stops at the lip of %s px: %s" % [gap, world.wizard.place()])
		world.free_all()


func test_a_swap_with_a_foe_across_trades_places() -> void:
	for gap: float in GAPS:
		var world: World = _at_lip(gap, [&"swap"] as Array[StringName])
		var foe: Actor = world.add_enemy(&"far", Vector2(LIP + gap + 24.0, 0.0)) as Actor
		world.press()
		world.run(2.0, 2.0)
		check(_is_across(world.wizard, gap), "a Swap's charm trades places with a foe over %s px: %s" % [gap, world.wizard.place()])
		check(foe.place().x < LIP, "who stands on the near side: %s" % foe.place())
		world.free_all()


func test_a_friend_s_swap_trades_two_so_the_bridge_is_what_brings_the_others() -> void:
	# Crossing to a friend with a Swap sends the friend back: one of the two is across, never both.
	var world: World = _at_lip(GAP, [&"swap"] as Array[StringName])
	var friend: Actor = world.add_ally(Vector2(LIP + GAP + 24.0, 0.0)) as Actor
	world.press()
	world.run(2.0, 2.0)
	check(_is_across(world.wizard, GAP), "it is across: %s" % world.wizard.place())
	check(friend.place().x < LIP, "and the friend back: %s" % friend.place())
	world.free_all()


func test_a_portal_opened_a_step_back_is_walked_through() -> void:
	# Its mouth opens a step ahead: from the very lip that is over the gap, so a step back first.
	for gap: float in GAPS:
		var world: World = _at_lip(gap, [&"portal"] as Array[StringName])
		world.walk_at(0, 30, Vector2.LEFT)
		world.press_at(40)
		world.walk_at(60, 160, Vector2.RIGHT)
		world.run(3.0, 3.0)
		check(_is_across(world.wizard, gap), "a Portal leads over %s px: %s" % [gap, world.wizard.place()])
		world.free_all()


func test_a_hover_walks_over_and_one_that_ends_over_it_falls() -> void:
	for gap: float in GAPS:
		# Thistledown's four seconds are plenty; half a second is not.
		for seconds: float in [4.0, 0.5]:
			var world: World = _at_lip(gap)
			world._later(1, world.wizard.mover.hover_for.bind(seconds))
			world.walk_at(2, 80 if seconds > 1.0 else 40, Vector2.RIGHT)
			world.run(3.0, 3.0)
			check_equal(_is_across(world.wizard, gap), seconds > 1.0, "a hover of %s s over %s px: %s" % [seconds, gap, world.wizard.place()])
			if seconds < 1.0:
				check(world.wizard.health.health < World.HEALTH, "one that ends over the gap costs a fall")
				check(world.wizard.place().x < LIP, "and is back where it came from: %s" % world.wizard.place())
			world.free_all()


func test_recoil_carries_one_built_for_it() -> void:
	# Kicked back over it: two fall short, three cross.
	for count in [1, 2, 3]:
		var cards: Array[StringName] = []
		for n in count:
			cards.append(&"recoil")
		cards.append(&"bolt")
		var world: World = _at_lip(GAP, cards)
		world.brain.aim = Vector2.LEFT
		world.press()
		world.run(2.0, 2.0)
		check_equal(_is_across(world.wizard, GAP), count >= 3, "%d Recoils: %s" % [count, world.wizard.place()])
		if count < 3:
			check(world.wizard.health.health < World.HEALTH, "%d drop it in" % count)
		world.free_all()


## Where a foe's `cards`, cast once from behind the wizard at the lip of the narrowest gap, leave it.
func _shoved(cards: Array[StringName], gap: float) -> bool:
	var world: World = _at_lip(gap)
	world.add_enemy(&"near", Vector2(-20.0, 0.0), World.HEALTH, cards, Vector2.RIGHT)
	world.run(2.0, 2.0)
	var over: bool = _is_across_hurt(world.wizard, gap)
	world.free_all()
	return over


func test_an_ordinary_hit_never_throws_a_wizard_over() -> void:
	# A shove at the lip leaves it there or drops it in. (A Heavy one carries: the test below. No foe is
	# left in the room when its island opens.)
	for card: StringName in [&"bolt", &"rocket", &"pulse", &"claws", &"flail", &"scythe", &"katana", &"thunderbolt", &"javelin", &"saw", &"lob", &"whip", &"hammer", &"wall", &"beam"]:
		check(not _shoved([card] as Array[StringName], GAPS[0]), "%s throws nobody over %s px" % [card, GAPS[0]])


func test_a_heavy_shove_does() -> void:
	check(_shoved([&"heavy", &"bolt"] as Array[StringName], GAPS[2]), "a Heavy bolt's shove is a way across too")


func test_a_lob_carries_its_shot_not_its_caster() -> void:
	check(not _carried([&"lob"] as Array[StringName], GAPS[0]), "a Lob leaves its caster where it stands")
