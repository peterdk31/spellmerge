extends "res://tests/support/relic_rig.gd"
## Kindred Braid (content/relics/kindred_braid/): its holder's spells pass through their allies, the
## other seats' wizards (a team ward, `RelicBase.passes` `team`; run loop RL7c, docs/milestones/
## run-loop.md, "Relics"), in the full sense: no damage, status, push or hit. It is the holder's spells
## that spare the team: the holder is still hit by their own, and a teammate's spells still hit the
## holder. The 4-player room is tests/gameplay/combat/test_pass_through.gd.
const ID: StringName = &"kindred_braid"
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")


func test_it_is_a_rare_team_ward() -> void:
	var relic: RelicBase = _check_relic(ID)
	check(relic != null and relic.passes == &"team" and relic.ward == &"" and relic.tier == LootTier.RARE, "a rare relic whose spells pass through its allies")


func test_a_bolt_passes_its_ally_and_still_comes_back_to_its_holder() -> void:
	var body: Actor = _wizard([&"fire", &"return", &"bolt"], ID)
	var ally: Actor = _wizard([&"bolt"], &"", 1, Vector2(0.0, 60.0))
	var mine: Dictionary = _watch(body)
	var theirs: Dictionary = _watch(ally)
	_cast_out(body)
	check_equal(_landed_on(theirs), [0, 0, 0.0], "it passes through the ally")
	check(not _untouched(mine), "and comes back to burn its holder: %s" % [_landed_on(mine)])


func test_without_it_the_ally_is_hit() -> void:
	var body: Actor = _wizard([&"fire", &"bolt"])
	var ally: Actor = _wizard([&"bolt"], &"", 1, Vector2(0.0, 60.0))
	var theirs: Dictionary = _watch(ally)
	_cast_out(body, 1.0)
	check(not _untouched(theirs), "friendly fire stays on: %s" % [_landed_on(theirs)])


func test_two_copies_pass_as_one() -> void:
	var body: Actor = _wizard([&"bolt"], ID)
	var others: int = ManagerScript.SEAT_LAYERS & ~ManagerScript.seat_layer(0)
	check_equal(_world.projectiles.passed_by(body.id), others, "its spells pass through every other seat's layer")
	body.inventory.add(ItemStack.of(ItemKinds.RELIC, ID, 1))
	check_equal(_world.projectiles.passed_by(body.id), others, "two copies: the same")
