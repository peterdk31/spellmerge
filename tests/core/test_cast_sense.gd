extends "res://tests/support/suite.gd"
## What a cast does, for an AI (`CastSense`, docs/milestones/M2-enemy-ai.md, AI2): the summary the
## compiler makes of every cast, read with `Spells.next_cast_sense`. Real cards from the registry.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")


func _spell(cards: Array) -> CompiledSpell:
	var arena := ArenaScript.new(root)
	var staff: CompiledStaff = arena.install_cards(0, 0, cards)
	arena.free_all()
	return staff.casts[0].group.spells[0]


func _sense(cards: Array, cast: int = 0) -> CastSense:
	var arena := ArenaScript.new(root)
	var staff: CompiledStaff = arena.install_cards(0, 0, cards)
	arena.free_all()
	check(staff != null and cast < staff.casts.size(), "%s compiles to cast %d" % [cards, cast])
	if staff == null or cast >= staff.casts.size():
		return CastSense.new()
	return staff.casts[cast].sense


func test_every_cast_has_a_summary() -> void:
	var arena := ArenaScript.new(root)
	var staff: CompiledStaff = arena.install_cards(0, 0, ["fire", "bolt", "dash"])
	arena.free_all()
	for cast: CompiledCast in staff.casts:
		check(cast.sense != null, "every cast is summed up")
		check_equal(cast.sense.mana, cast.mana, "with its mana")
		check_equal(cast.sense.delay, cast.delay, "and its delay")


func test_a_bolt_is_an_aimed_shot() -> void:
	var sense: CastSense = _sense(["fire", "bolt"])
	check(sense.reach > 100.0, "a bolt reaches far: %s" % sense.reach)
	check(sense.speed > 0.0, "it flies, so it can be led")
	check(sense.harms() and sense.damage > 0.0, "it hurts")
	check(sense.status, "fire burns")
	check(not sense.area and not sense.moves_caster and not sense.blocks and not sense.spawns and not sense.heals, "and does nothing else")
	check(not sense.empty, "it is not empty")


func test_a_nova_hits_round_its_caster() -> void:
	var sense: CastSense = _sense(["nova", "bolt"])
	check_equal(sense.reach, 0.0, "a nova is not aimed")
	check(sense.area, "it hits round its caster")
	check(sense.close_reach > 20.0, "within its ring: %s" % sense.close_reach)
	check(sense.damage > 0.0, "and hurts")
	var bolt: CastSense = _sense(["bolt"])
	check(is_equal_approx(sense.close_reach, bolt.reach), "each copy flies as far as a bolt: %s vs %s" % [sense.close_reach, bolt.reach])
	check(sense.damage > bolt.damage * 4.0, "eight copies count eight times: %s vs %s" % [sense.damage, bolt.damage])


func test_a_circling_cast_is_an_area_round_its_caster() -> void:
	# Orbit (docs/milestones/carrier-modifiers.md Part 5): it goes round its caster, not out along
	# the aim, so it is not aimed and reaches as far as its circle and its size.
	var sense: CastSense = _sense(["orbit", "bolt"])
	var spell: CompiledSpell = _spell(["orbit", "bolt"])
	check_equal(sense.reach, 0.0, "a circling bolt is not aimed")
	check(sense.area, "it hits round its caster")
	check(is_equal_approx(sense.close_reach, spell.orbit_radius + spell.radius), "within its circle: %s vs %s + %s" % [sense.close_reach, spell.orbit_radius, spell.radius])
	check(sense.close_reach < _sense(["bolt"]).reach, "much nearer than a bolt flies")
	check(sense.damage > 0.0, "and hurts")
	var beam: CastSense = _sense(["orbit", "beam"])
	check_equal(beam.reach, 0.0, "a sweeping beam is not aimed either")
	check(beam.area, "it sweeps round its caster")
	var ray: CompiledSpell = _spell(["orbit", "beam"])
	check(is_equal_approx(beam.close_reach, ray.ray_length), "it reaches its whole length: %s" % beam.close_reach)
	check(not beam.repeats_held and _sense(["beam"]).repeats_held, "and is not held on a target, as a plain beam is")
	# A rune, a pool or a wall circles too (5B): the same, an area as wide as its circle.
	for still: String in ["rune", "pool", "wall"]:
		var circling: CastSense = _sense(["orbit", still])
		var placed: CompiledSpell = _spell(["orbit", still])
		check(circling.reach == 0.0 and circling.area, "a circling %s is an area round its caster" % still)
		check(is_equal_approx(circling.close_reach, placed.orbit_radius + placed.radius), "as near as its circle: %s" % circling.close_reach)


func test_moves_blocks_spawns_heals() -> void:
	check(_sense(["dash"]).moves_caster, "a dash moves its caster")
	check(_sense(["dash"]).move_reach > 30.0, "its distance: %s" % _sense(["dash"]).move_reach)
	check(_sense(["teleport"]).move_reach > 30.0, "and a teleport's: %s" % _sense(["teleport"]).move_reach)
	check(_sense(["teleport"]).moves_caster, "a teleport too")
	check(_sense(["wall"]).blocks, "a wall blocks shots")
	check(_sense(["shield", "pulse"]).blocks, "a shield Pulse on the caster blocks")
	var totem: CastSense = _sense(["totem", "dash"])
	check(totem.spawns, "a totem is a body of its own")
	check(not totem.moves_caster, "and the dash it casts moves the totem, not its caster")
	check(totem.lasts >= SpellLimits.TOTEM_SECONDS, "it stands its time (%s)" % totem.lasts)
	var mend: CastSense = _sense(["mend", "bolt"])
	check(mend.heals, "a mend bolt heals")
	check_equal(mend.damage, 0.0, "and hurts nobody")
	check(not _sense(["frost", "mend", "bolt"]).status, "nor puts its frost on: a heal does nothing else (owner 2026-11-12)")
	check(_sense(["frost", "bolt"]).status, "a frost bolt does")
	var mend_blast: CastSense = _sense(["mend", "blast", "bolt"])
	check(mend_blast.heals and not mend_blast.harms(), "a mend blast bolt heals and harms nobody: its blast heals too")
	check(_sense(["blast", "bolt"]).harms(), "a plain blast bolt harms")
	var alone: CastSense = _sense(["mend"])
	check(not alone.heals and alone.empty, "a mend with no carrier casts nothing (props W9a)")
	check(_sense(["mend", "pulse"]).heals, "a mend Pulse heals those near its caster")


func test_held_and_sustained() -> void:
	check(_sense(["beam"]).repeats_held, "a beam goes on while held")
	check(_sense(["katana"]).repeats_held, "a swing sweeps again while held")
	var hold: CastSense = _sense(["hold", "rune"])
	check(hold.sustained, "a held rune stays until pressed again")
	check(not _sense(["bolt"]).sustained, "a bolt does not")


func test_a_blast_is_known() -> void:
	var sense: CastSense = _sense(["blast", "bolt"])
	check(sense.blast > 0.0, "a blast bolt explodes: %s" % sense.blast)
	check(sense.harms(), "and harms")


func test_a_fall_from_the_sky_is_an_area_that_hurts() -> void:
	var sense: CastSense = _sense(["skyfall", "bolt"])
	check(sense.area, "a bolt from the sky falls on a spot")
	check(sense.damage > 0.0, "and hurts with its own hit")


func test_multicast_adds_up() -> void:
	var one: CastSense = _sense(["bolt"])
	var three: CastSense = _sense(["triple", "bolt", "bolt", "bolt"])
	check(three.damage > one.damage * 2.5, "a triple bolt deals about three bolts: %s vs %s" % [three.damage, one.damage])


func test_spells_reads_the_next_cast() -> void:
	var arena := ArenaScript.new(root)
	arena.install_cards(0, 0, ["bolt", "dash"])
	var first: CastSense = arena.spells.next_cast_sense(0, 0)
	check(first != null and not first.moves_caster, "the first cast is the bolt")
	arena.spells.cast_staff(0, 0, Vector2.ZERO, Vector2.RIGHT, 1000.0)
	var second: CastSense = arena.spells.next_cast_sense(0, 0)
	check(second != null and second.moves_caster, "then the dash")
	check(arena.spells.next_cast_sense(0, 3) == null, "an empty staff has none")
	check(arena.spells.next_cast_sense(-1, 0) == null, "nor a caster out of range")
	arena.free_all()


func test_a_rings_blast_goes_off_on_its_caster() -> void:
	# A Pulse's blast is at its centre, where it was cast: the AI's fight never casts it at a target.
	check(_sense(["blast", "pulse"]).blast_on_caster, "a blast Pulse blasts on its caster")
	check(not _sense(["blast", "bolt"]).blast_on_caster, "a blast bolt where it ends")
	check(not _sense(["fire", "pulse"]).blast_on_caster, "a Pulse with no blast")



func test_a_jump_is_known_by_its_landing() -> void:
	# A leap and a teleport jump their whole way and strike only round where they land; a dash
	# strikes along its way (the owner, 2026-12-01: the AI judges a jump by its landing).
	var leap: CastSense = _sense(["leap"])
	check(leap.lands and leap.moves_caster and not leap.moves_along, "a leap lands")
	check(is_equal_approx(leap.land_reach, 96.0) and is_equal_approx(leap.land_radius, 32.0), "its length and its strike: %s, %s" % [leap.land_reach, leap.land_radius])
	check(is_equal_approx(leap.land_time, 0.48), "its time in the air: %s" % leap.land_time)
	check(leap.home_reach == 0.0 and is_equal_approx(leap.close_reach, 96.0), "with no homing its reach is its length: %s" % leap.close_reach)
	var blink: CastSense = _sense(["teleport"])
	check(blink.lands and blink.land_time == 0.0, "a teleport lands at once")
	check(is_equal_approx(blink.land_radius, SpellLimits.LAND_REACH) and blink.land_reach > 30.0, "and strikes what is where it lands: %s, %s" % [blink.land_radius, blink.land_reach])
	var dash: CastSense = _sense(["dash"])
	check(not dash.lands and dash.land_reach == 0.0 and dash.moves_along, "a dash strikes along its way, not where it lands")
	check(not _sense(["bolt"]).lands, "a bolt lands nobody")
	# Homing sets it down at a target anywhere in its homing reach: that is how near a target must be.
	for card: String in ["leap", "teleport"]:
		var homing: CastSense = _sense(["homing", card])
		check(homing.lands and homing.homing and homing.home_reach > 100.0, "a homing %s knows its homing reach: %s" % [card, homing.home_reach])
		check(is_equal_approx(homing.close_reach, homing.home_reach), "and reaches that far: %s" % homing.close_reach)
	check(_sense(["homing", "dash"]).home_reach == 0.0, "a homing dash is no jump")
	# A burrow is steered by its caster: how far, within its cap, digging in left out.
	var burrow: CastSense = _sense(["burrow"])
	check(burrow.lands and burrow.steers and burrow.homing and not leap.steers, "a burrow is steered to where it strikes")
	check(is_equal_approx(burrow.home_reach, 150.0 * (1.6 - SpellLimits.BURROW_DIG)), "as far as its time takes it: %s" % burrow.home_reach)
	check(_sense(["reach", "burrow"]).home_reach > burrow.home_reach * 1.3, "a reach card reaches: %s" % _sense(["reach", "burrow"]).home_reach)
	check(is_equal_approx(_sense(["reach", "burrow"]).land_time, burrow.land_time), "a reach card takes it farther, not longer")
	check(is_equal_approx(_sense(["slow", "burrow"]).land_time, SpellLimits.BURROW_MOST), "a slow one is up by its cap")


func test_a_rune_and_a_wall_are_placed_ahead() -> void:
	# Placing (gameplay/ai/README.md): what a cast leaves on the floor a step ahead of its caster,
	# how far ahead, and how far it creeps on with homing.
	var rune: CastSense = _sense(["rune"])
	check(rune.places, "a rune is placed")
	check(is_equal_approx(rune.place_reach, _spell(["rune"]).radius * 2.0), "twice its size ahead: %s" % rune.place_reach)
	check_equal(rune.creep_reach, 0.0, "and stays there")
	var homing: CastSense = _sense(["homing", "rune"])
	check(homing.creep_reach > 100.0, "a homing rune creeps toward a target within its reach: %s" % homing.creep_reach)
	var wall: CastSense = _sense(["wall"])
	check(wall.places and wall.blocks, "a wall is placed, and stops shots")
	check(is_equal_approx(wall.place_reach, _spell(["wall"]).ray_length), "its length ahead: %s" % wall.place_reach)
	var longer: CastSense = _sense(["reach", "wall"])
	check(longer.place_reach > wall.place_reach, "farther with Reach: %s" % longer.place_reach)
	check(not _sense(["bolt"]).places, "a bolt is not placed")


func test_a_shot_that_carries_a_placing_to_its_end() -> void:
	var bolt: CastSense = _sense(["bolt"])
	var wall: CastSense = _sense(["on_expire", "bolt", "frost", "wall"])
	check(wall.drops and wall.drop_walls, "a bolt that casts a wall where it ends carries it")
	check(is_equal_approx(wall.drop_reach, bolt.reach - SpellLimits.EXPIRE_BACKOFF + _sense(["wall"]).place_reach), "to its end and the wall's length on: %s" % wall.drop_reach)
	check(not wall.places, "the bolt itself places nothing")
	var rune: CastSense = _sense(["on_expire", "bolt", "frost", "homing", "rune"])
	check(rune.drops and not rune.drop_walls and rune.drop_creep > 100.0, "a carried homing rune creeps: %s" % rune.drop_creep)
	var falling: CastSense = _sense(["on_expire", "bolt", "skyfall", "frost", "homing", "rune"])
	check(is_equal_approx(falling.drop_reach, bolt.reach - SpellLimits.EXPIRE_BACKOFF), "one that falls lands where the bolt ends: %s" % falling.drop_reach)
	check(not _sense(["on_hit", "bolt", "frost", "wall"]).drops, "a wall cast on a hit is not carried to the shot's end")
	check(not _sense(["on_expire", "sticky", "bolt", "frost", "pool"]).drops, "nor one a sticky shot sets off on what it hit")


## What comes down from the sky does so on its caster, but for a homing one: a bell on itself is cover, no
## attack; a homing one traps a foe anywhere in Homing's reach.
func test_a_bell_is_cover_and_a_homing_one_a_trap() -> void:
	var sense: CastSense = _sense(["bell"])
	check(sense.blocks and not sense.harms() and not sense.places, "cover on itself")
	check_equal(sense.reach, 0.0, "not aimed")
	check(_sense(["blast", "bell"]).blast_on_caster, "its blast goes off on its caster")
	var homing: CastSense = _sense(["homing", "bell"])
	check(homing.harms() and homing.from_above, "a homing one is for a foe")
	check_equal(homing.close_reach, _spell(["homing", "bell"]).homing_range, "as far as homing reaches")
	check(not _sense(["nova", "homing", "bell"]).from_above, "a Nova's goes round its caster")
	check(_sense(["homing", "thunderbolt"]).close_reach > _sense(["thunderbolt"]).close_reach, "and so a thunderbolt's")


func test_a_slam_strikes_where_it_comes_down() -> void:
	var slam: CastSense = _sense(["hammer"])
	var spell: CompiledSpell = _spell(["hammer"])
	var half: float = CarrierHammer.face_reach(spell)
	check(is_equal_approx(slam.strikes_from, spell.ray_length - half), "its head's near edge: %s" % slam.strikes_from)
	check(is_equal_approx(slam.blow_at, spell.ray_length), "it comes down at %s" % slam.blow_at)
	check_equal(slam.strikes_to, slam.reach, "and bursts into nothing")
	check(slam.strikes_at(spell.ray_length, 0.0), "who stands where it lands")
	check(not slam.strikes_at(spell.ray_length - half - 10.0, 8.0), "not who stands nearer")
	check(slam.strikes_at(spell.ray_length - half - 7.0, 8.0), "but whose edge it still strikes")
	check(not slam.strikes_at(spell.ray_length + half + 10.0, 8.0), "nor who stands farther")
	var burst: CastSense = _sense(["on_expire", "hammer", "nova", "slow", "bolt"])
	check(burst.strikes_to > slam.strikes_to + 10.0 and burst.strikes_from < slam.strikes_from - 10.0, "a Nova where it ends strikes round there: %s to %s" % [burst.strikes_from, burst.strikes_to])
	check(burst.strikes_at(slam.strikes_from - 10.0, 0.0) and burst.strikes_at(slam.reach + 10.0, 0.0), "nearer and farther than its head does")
	for cards: Array in [["bolt"], ["nova", "hammer"]]:
		check_equal(_sense(cards).strikes_from, 0.0, "%s: it strikes all along its way, or is not aimed" % [cards])
	check_equal(_sense(["double", "hammer", "bolt"]).strikes_from, 0.0, "with a bolt beside it, all along the bolt's way")
	# Each carrier's burst is its own, never added to another's reach.
	var both: CastSense = _sense(["double", "bolt", "on_expire", "hammer", "nova", "slow", "bolt"])
	check(is_equal_approx(both.strikes_to, _sense(["bolt"]).reach), "no farther than the bolt: %s" % both.strikes_to)
