extends "res://tests/support/suite.gd"
## The On Near card (content/spells/triggers/on_near/; props W9b, owner 2026-11-12): while its
## carrier lives, a foe of its caster that comes within its payload's reach sets the payload off
## from the carrier, toward that foe, and again after the payload's wind-up while one is still
## near. A proximity fuse on a bolt, a mine on a rune. Its combos are in its folder's combos/
## (test_combos.gd plays them).
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const ActorsScript := preload("res://core/actors/actors.gd")


func _card() -> TriggerBase:
	return load("res://content/spells/triggers/on_near/on_near.tres") as TriggerBase


func _staff(cards: Array) -> CompiledStaff:
	var arena := ArenaScript.new(root)
	var staff: CompiledStaff = arena.install_cards(0, 0, cards)
	arena.free_all()
	return staff


func test_the_card_is_a_valid_trigger() -> void:
	var card: TriggerBase = _card()
	check(card != null, "on_near.tres loads as a TriggerBase")
	if card == null:
		return
	check_equal(card.id, &"on_near", "its id is its folder")
	check_equal(card.event, TriggerBase.Event.NEAR, "its event is near")
	check(card.wind_up > 0.0, "it has a wind-up of its own, so it never fires every step")
	check(card.icon != null, "it has an icon")
	check(card.range_problems().is_empty(), "inside every range: %s" % [card.range_problems()])
	check(TriggerBase.LIVE.has(TriggerBase.Event.NEAR), "it is a live trigger: it fires while its carrier lasts")


func test_its_reach_is_its_payloads() -> void:
	var spell: CompiledSpell = _staff(["on_near", "bolt", "fire", "pulse"]).casts[0].group.spells[0]
	check_equal(spell.triggers.size(), 1, "the bolt carries one trigger")
	if spell.triggers.is_empty():
		return
	var trigger: CompiledSpell.Trigger = spell.triggers[0]
	check_equal(trigger.event, TriggerBase.Event.NEAR, "on near")
	var ring: CompiledSpell = trigger.payload.spells[0]
	check(is_equal_approx(trigger.reach, CastSense.reach_of(trigger.payload)), "its reach is the payload's (%s)" % trigger.reach)
	check(trigger.reach >= ring.speed * ring.lifetime * 0.9, "a fire ring's: as far as it grows (%s)" % trigger.reach)
	check(trigger.interval >= _card().wind_up, "it waits at least its own wind-up between fires (%s)" % trigger.interval)


## The fuse: the bolt passes an imp beside its path without touching it, and bursts near it.
func test_a_bolt_bursts_near_a_foe_it_passes() -> void:
	var arena := ArenaScript.new(root)
	var imp: Node2D = arena.add_imp(Vector2(110.0, 34.0))
	arena.install_cards(0, 0, ["on_near", "bolt", "fire", "pulse"])
	arena.cast(0, 0)
	arena.run(1.5)
	check(arena.was_given(imp, &"burn"), "the fire ring burned the imp")
	arena.free_all()
	arena = ArenaScript.new(root)
	imp = arena.add_imp(Vector2(110.0, 34.0))
	arena.install_cards(0, 0, ["on_hit", "bolt", "fire", "pulse"])
	arena.cast(0, 0)
	arena.run(1.5)
	check(not arena.was_given(imp, &"burn"), "on hit does not: the bolt never touches it")
	arena.free_all()


func test_it_stays_quiet_with_no_foe_near() -> void:
	var arena := ArenaScript.new(root)
	var far: Node2D = arena.add_imp(Vector2(110.0, 140.0))
	arena.install_cards(0, 0, ["on_near", "bolt", "fire", "pulse"])
	arena.cast(0, 0)
	arena.run(1.5)
	check(not arena.was_given(far, &"burn"), "an imp out of the payload's reach is never burned")
	check_equal(arena.lost(far), 0, "or touched")
	arena.free_all()


## Where a rune cast along +x from the origin lies (it stays there).
const RUNE_AT: Vector2 = Vector2(28.0, 0.0)
## Health of a body no test here kills, so what it lost is all counted.
const BIG: float = 500.0
## Where a caster stands once it has stepped well away from its rune.
const AWAY: Vector2 = Vector2(-300.0, 0.0)


## A rune lasts: with a foe beside it (inside its payload ring's reach, outside the rune's own
## strike), it fires again and again, one ring each interval.
func test_a_lasting_carrier_fires_again_once_each_interval() -> void:
	var arena := ArenaScript.new(root)
	var imp: Node2D = arena.add_imp(RUNE_AT + Vector2(0.0, 40.0), BIG)
	var staff: CompiledStaff = arena.install_cards(0, 0, ["on_near", "rune", "pulse"])
	var trigger: CompiledSpell.Trigger = staff.casts[0].group.spells[0].triggers[0]
	var ring: float = trigger.payload.spells[0].damage
	arena.cast(0, 0)
	# Its caster steps out of the ring's reach, so it is armed from the first look.
	arena.move_caster(0, AWAY)
	var seconds: float = 3.0
	arena.run(seconds)
	var fires: float = (BIG - arena.combat.health_of(imp)) / ring
	var expected: float = seconds / trigger.interval
	check(is_equal_approx(fires, roundf(fires)), "only rings hurt it, the rune never struck it (%s rings)" % fires)
	check(fires >= expected - 2.0 and fires <= expected + 1.0, "about one ring every %ss: %s in %ss (%s expected)" % [trigger.interval, fires, seconds, expected])
	arena.free_all()


## Only foes count: a teammate beside the rune sets nothing off.
func test_a_teammate_near_sets_nothing_off() -> void:
	var arena := ArenaScript.new(root)
	var mate: Node2D = arena.add_guard(1, RUNE_AT + Vector2(0.0, 30.0))
	var health: float = arena.combat.health_of(mate)
	arena.install_cards(0, 0, ["on_near", "rune", "pulse"])
	arena.cast(0, 0)
	arena.run(1.5)
	check_equal(arena.combat.health_of(mate), health, "no ring went off at the teammate")
	arena.free_all()


## Its foes are its caster's team's, and stay so after that caster is gone (review, 2026-11-12: a
## dead imp's mine turned on its pack).
func test_a_gone_casters_carrier_keeps_its_foes() -> void:
	var arena := ArenaScript.new(root)
	var mate: Node2D = arena.add_guard(1, RUNE_AT + Vector2(0.0, 30.0))
	var health: float = arena.combat.health_of(mate)
	arena.install_cards(0, 0, ["on_near", "rune", "pulse"])
	arena.cast(0, 0)
	arena.run(0.1)
	arena.projectiles.actors.close(0)
	# Its body is gone as in the game (no anchor), which arms the rune: it does look.
	arena.place_caster(0, Vector2.INF)
	arena.projectiles.clear_anchor(0)
	arena.run(1.5)
	check(arena.spells._lc_count == 1 and arena.spells._lc_armed[0] == 1, "the rune is armed, so it looked at the teammate")
	check_equal(arena.combat.health_of(mate), health, "its caster closed, the rune still spares the teammate")
	arena.free_all()


## The rune sentry: a foe below the rune while its caster stands beside it sets nothing off; after
## a short step away (its arming distance, far less than its bolt's reach) the bolt goes down at the
## imp, and stays armed when the caster walks back beside it (the combo on_near_rune_sentry, with
## the caster's own health read).
func test_a_rune_sentry_shoots_the_foe_and_spares_its_caster() -> void:
	var arena := ArenaScript.new(root)
	var wizard: Node2D = arena.add_guard(0, Vector2.ZERO)
	var health: float = arena.combat.health_of(wizard)
	var imp: Node2D = arena.add_imp(RUNE_AT + Vector2(0.0, 100.0))
	var trigger: CompiledSpell.Trigger = arena.install_cards(0, 0, ["on_near", "rune", "bolt"]).casts[0].group.spells[0].triggers[0]
	arena.cast(0, 0)
	arena.run(1.0)
	check_equal(arena.lost(imp), 0, "unarmed while its caster stands beside it")
	var step: Vector2 = RUNE_AT + Vector2(-(SpellLimits.NEAR_ARM_DISTANCE + 2.0), 0.0)
	check(step.distance_to(RUNE_AT) < trigger.reach * 0.5, "a short step: well inside the bolt's reach (%s)" % trigger.reach)
	arena.move_caster(0, step)
	arena.run(0.2)
	arena.move_caster(0, Vector2.ZERO)
	arena.run(1.3)
	check(arena.lost(imp) > 0, "armed once its caster stepped away, and armed for good: the bolt hit the imp below the rune")
	check_equal(arena.combat.health_of(wizard), health, "and not its caster")
	arena.free_all()


## The regression (the owner, 2026-12-14): a foe within the payload's reach of the caster as it
## casts does not set the bolt off at its hands; once the bolt is out of that reach of its caster it
## is armed, and bursts near the foe it passes.
func test_a_bolt_does_not_burst_at_its_casters_hands() -> void:
	var arena := ArenaScript.new(root)
	var trigger: CompiledSpell.Trigger = arena.install_cards(0, 0, ["on_near", "bolt", "fire", "pulse"]).casts[0].group.spells[0].triggers[0]
	# Beside the caster, inside the fire ring's reach of it, and well off the bolt's path.
	var near: Node2D = arena.add_imp(Vector2(0.0, trigger.reach * 0.6))
	# Beside the bolt's path, past that reach.
	var far: Node2D = arena.add_imp(Vector2(trigger.reach + 60.0, 34.0))
	arena.cast(0, 0)
	var most: int = 0
	for i in 12:
		arena.run(1.0 / 60.0)
		most = maxi(most, arena.projectiles.get_count())
	check_equal(most, 1, "no ring at the caster's hands: the bolt alone (%s shots at most)" % most)
	arena.run(1.3)
	check(not arena.was_given(near, &"burn"), "the imp beside the caster is never burned")
	check(arena.was_given(far, &"burn"), "the bolt, clear of its caster, burst near the imp it passed")
	arena.free_all()


## A rune laid at its caster's feet with a foe beside it arms only once its caster walks out of its
## arming distance (its reach, at most SpellLimits.NEAR_ARM_DISTANCE), and fires at once then.
func test_a_rune_at_its_casters_feet_arms_as_they_step_away() -> void:
	var arena := ArenaScript.new(root)
	var imp: Node2D = arena.add_imp(RUNE_AT + Vector2(0.0, 40.0), BIG)
	arena.add_guard(0, Vector2.ZERO)
	var trigger: CompiledSpell.Trigger = arena.install_cards(0, 0, ["on_near", "rune", "pulse"]).casts[0].group.spells[0].triggers[0]
	var arm: float = minf(trigger.reach, SpellLimits.NEAR_ARM_DISTANCE)
	check(RUNE_AT.length() < arm, "the rune lies within its arming distance of its caster (%s)" % arm)
	arena.cast(0, 0)
	arena.run(0.5)
	# A step that stays inside that distance does not arm it.
	arena.move_caster(0, RUNE_AT + Vector2(-(arm - 4.0), 0.0))
	arena.run(0.5)
	check_equal(arena.lost(imp), 0, "quiet while its caster stands within its arming distance")
	# Out of it, but only just: the distance is from the caster's centre.
	arena.move_caster(0, RUNE_AT + Vector2(-(arm + 2.0), 0.0))
	arena.run(1.0)
	check(arena.lost(imp) > 0, "it armed as its caster stepped out, and the imp beside it set it off")
	arena.free_all()


## Its caster is never its foe (task 2026-12-12, from the Bound Three's prototype): a rune laid
## beside its caster, with no foe anywhere, never fires, whether a wizard or an enemy cast it.
func test_its_caster_alone_sets_nothing_off() -> void:
	for enemy: bool in [false, true]:
		var arena := ArenaScript.new(root)
		var caster: int = 0
		if enemy:
			arena.projectiles.actors.set_driver(caster, ActorsScript.TEAM_ENEMIES, ActorsScript.NONE)
		# Beside the rune, inside its bolt's reach and outside the rune's own strike.
		var body: Node2D = arena.add_guard(caster, RUNE_AT + Vector2(0.0, 40.0))
		var health: float = arena.combat.health_of(body)
		arena.install_cards(caster, 0, ["on_near", "rune", "bolt"])
		check(arena.cast(caster, 0), "cast")
		var most: int = 0
		for i in 90:
			arena.run(1.0 / 60.0)
			most = maxi(most, arena.projectiles.get_count())
		var who: String = "an enemy" if enemy else "a wizard"
		check_equal(most, 1, "%s's rune alone, never a bolt from it (%s shots at most)" % [who, most])
		check_equal(arena.combat.health_of(body), health, "%s is not shot by its own rune" % who)
		arena.free_all()


## The enemy case above can see a fire: a wizard beside an enemy's rune sets it off.
func test_a_wizard_near_an_enemys_rune_sets_it_off() -> void:
	var arena := ArenaScript.new(root)
	arena.projectiles.actors.set_driver(0, ActorsScript.TEAM_ENEMIES, ActorsScript.NONE)
	arena.add_guard(0, RUNE_AT + Vector2(0.0, 40.0))
	arena.add_guard(1, RUNE_AT + Vector2(0.0, -40.0))
	arena.install_cards(0, 0, ["on_near", "rune", "bolt"])
	check(arena.cast(0, 0), "cast")
	# The enemy steps out of its rune's reach, which arms it.
	arena.move_caster(0, AWAY)
	var most: int = 0
	for i in 90:
		arena.run(1.0 / 60.0)
		most = maxi(most, arena.projectiles.get_count())
	check(most > 1, "a bolt left the rune at the wizard (%s shots at most)" % most)
	arena.free_all()


## A carrier that stays on its caster (`CarrierTraits.ATTACHED`: a swing) is armed from the start
## (the owner, 2026-12-14): its caster never leaves it. A swing with a foe past its own sweep but
## near its tip fires its bolt at it.
func test_on_a_swing_it_fires() -> void:
	var arena := ArenaScript.new(root)
	# Past the swing's own sweep (a swing alone never touches it here), within its bolt's reach.
	var imp: Node2D = arena.add_imp(Vector2(40.0, 70.0), BIG)
	arena.install_cards(0, 0, ["on_near", "katana", "bolt"])
	arena.cast(0, 0)
	var most: int = 0
	for i in 60:
		arena.run(1.0 / 60.0)
		most = maxi(most, arena.projectiles.get_count())
	check(most >= 1, "a bolt left the swing (%s shots at most)" % most)
	check(arena.lost(imp) > 0, "and hit the imp")
	arena.free_all()
	arena = ArenaScript.new(root)
	imp = arena.add_imp(Vector2(40.0, 70.0), BIG)
	arena.install_cards(0, 0, ["katana"])
	arena.cast(0, 0)
	arena.run(1.0)
	check_equal(arena.lost(imp), 0, "a swing alone never reaches it")
	arena.free_all()


## A ring round the point it is cast at (`CarrierTraits.WAVE`: a pulse) is armed from the start
## (`SpellLasting.NEAR_ARMED_AT_ONCE`; the owner, 2026-12-14: "Arm at once on a pulse"): cast by its
## caster it is round the caster's body, and over before they could step out of it. Its card is kept
## there, as on a rune.
func test_on_a_pulse_it_is_kept() -> void:
	check(not _staff(["on_near", "pulse", "bolt"]).wasted.has(0), "on near on a pulse is kept")
	check(not _staff(["on_near", "rune", "bolt"]).wasted.has(0), "on near on a rune is kept")
	check(not _staff(["on_near", "bolt", "pulse"]).wasted.has(0), "on near on a bolt, its payload a pulse, is kept")


## A pulse round its caster's body, a foe past its own ring: its bolt leaves at once, its caster
## standing inside its arming distance. The bolt is cast by the pulse's centre (docs/CARRIERS.md,
## the Pulse), so it may hit the caster standing there, as a timer's does (the owner, 2026-12-14).
## A pulse alone sends nothing and hurts no one.
func test_on_a_pulse_it_arms_at_once_and_its_bolt_may_hit_its_caster() -> void:
	for with_near: bool in [true, false]:
		var arena := ArenaScript.new(root)
		var body: Node2D = arena.add_guard(0, Vector2.ZERO)
		var health: float = arena.combat.health_of(body)
		# Past the pulse's own ring (a pulse alone never touches it here), within its bolt's reach.
		arena.add_imp(Vector2(0.0, 70.0), BIG)
		arena.install_cards(0, 0, ["on_near", "pulse", "bolt"] if with_near else ["pulse"])
		check(arena.cast(0, 0), "cast")
		var most: int = 0
		for i in 60:
			arena.run(1.0 / 60.0)
			most = maxi(most, arena.projectiles.get_count())
		if with_near:
			check(most >= 1, "a bolt left the pulse with its caster at its centre (%s shots at most)" % most)
			check(arena.combat.health_of(body) < health, "and hit its caster standing there")
		else:
			check_equal(most, 0, "a pulse alone sends no bolt")
			check_equal(arena.combat.health_of(body), health, "and hurts no one")
		arena.free_all()
