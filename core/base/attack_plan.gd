class_name AttackPlan
extends Resource
## One attack of a body that makes its attacks one after another (`AIProfile.attack_plans`; graveyard
## GY10): the staffs it holds down, for how long, the pause after, and when it is drawn. One staff alone is
## one pattern, two together a mixed one. The staffs' own wind-ups warn of it (`StaffBase.wind_up`,
## `StaffBase.pours`).

## The staffs it casts, by their places in the body's list (`EnemyBase.staffs`, a phase's), which may be
## longer than its hands: those not on a hand are taken onto one as it starts.
@export var staffs: PackedInt32Array = PackedInt32Array()
## Seconds each staff after the first starts behind the one before it (0: together).
@export_range(0.0, 10.0) var gap: float = 0.0
## Seconds it holds them, from the first wind-up on; what has left them flies on.
@export_range(0.1, 60.0) var seconds: float = 5.0
## Seconds after it before the next attack starts (shorter as its health falls:
## `AIProfile.attack_pause_least`).
@export_range(0.0, 60.0) var pause: float = 1.0
## What it is open for once the attack is over (null: nothing). The pause lasts as long at least.
@export var opening: AttackOpening = null
## Made at its profile's resting place (`AIProfile.rest_at`), wherever its target is: a pattern for the
## whole room. It is there in time and stays till the attack is over.
@export var at_rest: bool = false
## Its aim goes with its target all through; else it holds the line it began with.
@export var follows: bool = false
## With `follows`: the most its aim turns after its target, degrees a second, from the line it began with (0: it is on
## them at once), and it never leads: a stream that is dragged after whoever walks round it, and that they outwalk.
@export_range(0.0, 360.0) var drags: float = 0.0
## Its body stands with its feet planted all through, a blow with its whole weight in it: its place in its room
## (`AIProfile.most_below`, `stays_in`) walks it on only once it is over. What would hurt it still moves it.
@export var rooted: bool = false
## How many broken props of its room rise again as it starts (`RoomBase.regrowth`), dealt round the
## standing players, the nearest to each first: cover from what is coming. They stand before it hits if
## its wind-up is longer than their rise.
@export_range(0, 16) var raises: int = 0

## It rides the next wave of its room's tide (`RoomTide`): it begins so many seconds before the wave's front is where
## the body stands, aimed the way the wave runs and not at its target (0: it knows no wave). Drawn only while one
## is near.
@export_range(0.0, 5.0) var on_wave: float = 0.0
## Its staffs' lashes hook what they strike first (`HookLine`; null: they do not).
@export var hooks: HookLine = null
## Each staff after the first aims, as it starts, at the next player it has not aimed at in this attack, the
## nearest first; with none left (one plays alone) at the same one again. Give the staffs a `gap` as long as a
## wind-up, so each is seen to aim.
@export var each_another: bool = false
## Each of its staffs casts one time, though its cooldown ends before the attack does (a daze in the middle of one
## holds the attack, not the cooldown). One of `each_another` always does.
@export var once: bool = false
## The prop it puts into its room as it starts (`PropDig`; null: none). It is drawn only while there may be another.
## With no staffs its body winds up for `digs_for` seconds, as the prop comes.
@export var digs: PropDig = null
@export_range(0.0, 5.0) var digs_for: float = 0.8
## It goes under the ground at one of the doors its body dug and comes up at another first (`BurrowMove`; null: it
## stays where it is); its staffs and `seconds` begin as it is up. It walks to the nearest door for it, and is drawn
## only while there is one.
@export var burrows: BurrowMove = null
## It lies flat first and waits to be trodden on (`LieInWait`; null: it does not): its first staff winds up as a foe's
## foot is on it, along the way it lies, and its `seconds` run from there. With nobody's it ends uncast. Any staffs after
## the first are cast as it lies, again and again from where its head lies, at one player after another: what it does to
## whoever stays away (`AIStands.lie`).
@export var lies: LieInWait = null
## It puts out a light of its room (`LightSnuff`; null: none). It walks to the nearest for it, is drawn only while one
## shines, and is over as its cap is back on. What was light comes back as something thrown: it may have two staffs at
## most, each casting from the light's foot. The first pours while the cap is down, wound up so that it begins as the
## light goes out; the second is cast once, as the cap is lifted off. With none it casts nothing meanwhile.
@export var snuffs: LightSnuff = null
## Its body goes on with its round meanwhile: it walks to the light its profile would put out next (`snuffs`), and with
## none to go to it comes after its target (as near as `AIProfile.stands_off`).
@export var walks: bool = false

## Once it is over the body turns to the next player, by seat, and stays on that one until an attack that says so again
## (a profile with a fixed order, `AIProfile.attack_order`): each has a set of its blows, always in the same turn.
@export var turns_on: bool = false
## Its body plants its staff on the floor for it, and every cast leaves from there along one line (`StaffPlant`; null:
## from its hand, at its target): a pattern that is the same each time it is made.
@export var plants: StaffPlant = null
## Its light goes on standing where the staff's foot stood for so many seconds after the attack, its staffs casting on
## from there while the body makes its next attacks (0: it ends with it). Give them `StaffBase.pours`, so each winds up
## once and the body has its hands free.
@export_range(0.0, 60.0) var stays: float = 0.0
## The most casts each of `staffs` makes there, by its place in the list (0 or not given: as many as the time allows):
## a pattern of a fixed number, whatever shifts its beats. `stays` is then only the longest it may take. Counted from
## the attack's start, but heeded only once the attack is over: keep its `seconds` shorter than they take.
@export var stays_casts: PackedInt32Array = PackedInt32Array()
## Drawn only while none of its staffs stands yet. With `stays` and `urgent` it is planted anew as soon as the last one is
## over: a pattern that is always there under the body's other attacks.
@export var stands_once: bool = false
## Drawn only while nothing its body planted still casts: a blow that what flies of a pattern would spoil (a bell, which
## rings at every shot that strikes it).
@export var after_stands: bool = false

@export_group("Cast by its circle")
## The adds that circle the body (`EnemyAdds.circle_radius`) cast it, not the body: `staffs` are places in
## the adds' own list (`EnemyAdds.staffs`). Each casts straight out from the body, or at a player who
## stands inside the circle. It waits until they are in their places, is never drawn while there are none, and
## is over as the last of them falls.
@export var by_circle: bool = false
## Seconds from one cast of an add to its next (0: held down, as fast as the staff goes).
@export_range(0.0, 20.0) var beat: float = 0.0
## In how many turns the circle casts within a beat, by the adds' places: 1 all at once, 2 every second one
## and then the others, as many as there are places one after another round the circle.
@export_range(1, 16) var turns: int = 1

@export_group("When it is drawn")
## The first attack of its profile, always; after that it is drawn like the others. One plan at most.
@export var opens: bool = false
## How likely it is drawn, beside the others.
@export_range(0.01, 100.0) var weight: float = 1.0
## How it leans by where the wizards stand: 1 is drawn more while they keep far, -1 while they stand
## close, 0 either way. A lean, no rule: every attack still comes round.
@export_range(-1.0, 1.0) var far_lean: float = 0.0
## Drawn, and begun, only with its target within so many px (0: from anywhere).
@export_range(0.0, 1000.0) var within: float = 0.0
## Drawn only with so many players or more in play: with `each_another`, one with something of its own for each of a party,
## who would else share one aim.
@export_range(1, 4) var players_least: int = 1
## Drawn only with so many players or fewer in play: at 1, a lone player's own, in place of one that asks more than one can dodge.
@export_range(1, 4) var players_most: int = 4
## Begun only with nothing in the way to its target; till then the body walks to where that is so. For a body that shares
## its room with pillars, whose shots or runs would end in them.
@export var sees: bool = false
## A big attack of a body with partners (`Actor.partners`): made only while none of them is in one, nor in
## the pause after one (its opening), and in turn with theirs (`AIAttackPlans.has_turn`). Alone it is as any.
@export var takes_turn: bool = false
## Made only in a partner's opening (the pause after one of its big attacks): it keeps the players off it.
@export var covers: bool = false
## With so many players or more it waits for no turn: they make it at once (0: always in turn).
@export_range(0, 4) var no_turns_from: int = 0
## Two partners make it together (`AIJoint`): the place in its partner's list of the part the partner makes, begun as this
## one is, or -1. The partner's own attack ends first.
@export_range(-1, 30) var calls: int = -1
## It is such a part: made only when a partner calls it to it, never drawn.
@export var called: bool = false
## With `calls`: the partner first comes this near it, px (0: each begins from where it stands).
@export_range(0.0, 400.0) var meets: float = 0.0
## The two halves of one body (`EnemyAdds.halves`) make it together: they walk to two sides of its target, so many
## pixels from it, and wind up at once, each aiming at the other. Both their profiles have such a plan, and the
## whole's calls the half's (0: it is no such attack).
@export_range(0.0, 400.0) var shuts: float = 0.0
## It is stuck in what it struck as the attack ends: dazed for so many seconds, each hit taking so much then
## (`Combat.daze`; 0: it is not).
@export_range(0.0, 10.0) var stuck: float = 0.0
@export_range(1.0, 4.0) var stuck_takes: float = 1.0
## Drawn, and begun, only with this many charges (gameplay/actor `SkyCall`), at least and at most (below 0: any
## number).
@export_range(0, 8) var charge_least: int = 0
@export_range(-1, 8) var charge_most: int = -1
## Drawn, and begun, only while so many lights shine in its room (`RoomLights`), at least and at most (below 0: any
## number): what it does in the dark, and what it does while there is a light left.
@export_range(0, 64) var lights_least: int = 0
@export_range(-1, 64) var lights_most: int = -1
## How many charges it takes off its body as it begins (what it plants holds them then); no more than `charge_least`.
@export_range(0, 8) var charge_costs: int = 0
## At least so many seconds from one start of it to the next, and half of them before the first (0: no clock).
@export_range(0.0, 120.0) var every: float = 0.0
## Next without a draw as soon as it can be made (its clock, its charges, its reach): what may not wait its turn.
@export var urgent: bool = false
## In place of the attack at this place of its profile's list, whose staff copies (`SigilBase.copies`), while that one
## holds no spell or passes over the closest wizard's last (`Caster.passes_over`): one clock (`every`) for both
## (below 0: in place of none).
@export_range(-1, 30) var instead_of: int = -1
## The attack made right after it, by its place in its profile's list, without a draw (below 0: one is drawn): two that
## belong together, as a pattern that goes on (`stays`) and the blow that comes through it. One that cannot be made then
## is drawn as ever.
@export_range(-1, 30) var then: int = -1
## What fills its body's stagger meter meanwhile counts so many times (`Combat.set_stagger_rate`; 0: nothing does, so
## nothing breaks it or dazes the body before it is seen). A hit hurts as ever. Not for a body with a `FrontGuard`, which
## has a rate of its own.
@export_range(0.0, 10.0) var takes_stagger: float = 1.0
## It is done with what its body carries before it (`FrontGuard`): drawn only while that is whole, and over at once as it
## breaks.
@export var needs_front: bool = false
## Drawn only while no adds circle the body: what it does itself until they come again.
@export var alone: bool = false


## What is wrong with it, one line each, for a body with `held` staffs in its list, or adds circling it with
## as many in theirs (`by_circle`); `has_rest`: and a resting place.
func problems(held: int, has_rest: bool) -> PackedStringArray:
	var found := PackedStringArray()
	if (staffs.is_empty() and digs == null and snuffs == null) or staffs.size() > EnemyBase.MAX_STAFFS:
		found.append("it names %d staffs; 1 to %d." % [staffs.size(), EnemyBase.MAX_STAFFS])
	for at in staffs.size():
		if staffs[at] < 0 or staffs[at] >= held:
			found.append("it names staff %d; the body has %d." % [staffs[at], held])
		if staffs.find(staffs[at]) != at:
			found.append("it names staff %d twice." % staffs[at])
	if not (seconds > 0.0) or not is_finite(seconds) or pause < 0.0 or not is_finite(pause) or gap < 0.0:
		found.append("seconds %s (above 0), pause %s, gap %s (0 or more)." % [seconds, pause, gap])
	elif gap * (staffs.size() - 1) >= seconds and not (stays > 0.0):
		# (Where they stand on, one not begun by then begins as the attack is over: `AIStands.step` holds them all.)
		found.append("its last staff would start after it is over (gap %s, seconds %s)." % [gap, seconds])
	if hooks != null:
		for line: String in hooks.problems():
			found.append("hooks: %s" % line)
	if opening != null:
		for line: String in opening.problems():
			found.append("opening: %s" % line)
	if drags > 0.0 and (not follows or staffs.is_empty() or by_circle or each_another or plants != null or shuts > 0.0 or on_wave > 0.0 or burrows != null):
		found.append("drags the aim of its staffs after one target, so it needs follows and staffs, and no aim of another kind (by_circle, each_another, plants, shuts, on_wave, burrows).")
	if by_circle and (hooks != null or each_another):
		found.append("its circle casts it (by_circle), so it hooks nothing and takes no other aim.")
	if each_another and (staffs.size() < 2 or not (gap > 0.0)):
		found.append("each_another needs two staffs or more, and a gap.")
	for part: Array in [["digs", digs], ["burrows", burrows]]:
		if part[1] != null:
			for line: String in part[1].problems():
				found.append("%s: %s" % [part[0], line])
	if by_circle and (digs != null or burrows != null):
		found.append("its circle casts it (by_circle), so it digs nothing and goes nowhere.")
	if burrows != null and (at_rest or takes_turn or covers):
		found.append("it goes under at a door, so it is not made at a resting place, nor in turn with a partner.")
	if lies != null:
		for line: String in lies.problems():
			found.append("lies: %s" % line)
		if staffs.is_empty() or not once:
			found.append("it lies in wait, so its first staff is its blow, cast once.")
		if by_circle or at_rest or follows or each_another or burrows != null or on_wave > 0.0:
			found.append("it lies in wait where it stands and strikes the way it lies: no circle, resting place, burrow, wave or other aim.")
	if snuffs != null:
		for line: String in snuffs.problems():
			found.append("snuffs: %s" % line)
		if staffs.size() > LightSnuff.STAFFS or gap > 0.0 or by_circle or at_rest or takes_turn or covers or shuts > 0.0 or on_wave > 0.0 or digs != null or burrows != null or lies != null or opening != null:
			found.append("it puts a light out (snuffs), with %d staffs at most, no gap between them (its cap says when each casts) and nothing else." % LightSnuff.STAFFS)
	if walks and (at_rest or rooted or by_circle or snuffs != null or burrows != null or lies != null or shuts > 0.0 or on_wave > 0.0):
		found.append("its body walks on meanwhile (walks), so nothing else says where it stands.")
	if plants != null:
		for line: String in plants.problems():
			found.append("plants: %s" % line)
		if follows or each_another or by_circle or hooks != null or lies != null or burrows != null or shuts > 0.0 or on_wave > 0.0:
			found.append("its staff is planted (plants), so it is aimed at nobody and stays where it is.")
	if not is_finite(stays) or stays < 0.0 or (stays > 0.0 and (plants == null or casts_once())):
		found.append("stays %s; 0 or more, and only for a staff that is planted (plants) and casts on (no once)." % stays)
	if not stays_casts.is_empty():
		if stays_casts.size() > staffs.size() or not (stays > 0.0):
			found.append("stays_casts has %d numbers; one a staff at most (%d), and only for a staff that stands on (stays)." % [stays_casts.size(), staffs.size()])
		for most in stays_casts:
			if most < 0:
				found.append("stays_casts %d; 0 or more." % most)
	if lights_most >= 0 and lights_least > lights_most:
		found.append("lights_least %d is over lights_most %d." % [lights_least, lights_most])
	if by_circle and alone:
		found.append("its circle casts it (by_circle), so it is not for a body alone.")
	if not is_finite(beat) or beat < 0.0 or turns < 1:
		found.append("beat %s (0 or more), turns %d (1 or more)." % [beat, turns])
	elif not by_circle and (beat > 0.0 or turns > 1):
		found.append("beat and turns are a circle's (by_circle).")
	elif turns > 1 and not (beat > 0.0):
		found.append("turns %d with no beat to share." % turns)
	if shuts > 0.0 and (at_rest or takes_turn or covers or by_circle or burrows != null or digs != null or on_wave > 0.0 or each_another):
		found.append("two halves make it together (shuts), so nothing else says where, when or at whom.")
	if called and (calls >= 0 or takes_turn or covers or opens or urgent or every > 0.0 or by_circle or shuts > 0.0 or burrows != null or snuffs != null):
		found.append("a partner calls it to this part (called), so nothing else says when or where.")
	if calls >= 0 and (by_circle or shuts > 0.0 or burrows != null or snuffs != null or covers):
		found.append("it calls a partner (calls), so its circle, its other half, a door or a light has no say in it.")
	if not is_finite(meets) or meets < 0.0 or (meets > 0.0 and calls < 0):
		found.append("meets %s; 0 or more, and only where it calls a partner (calls)." % meets)
	if no_turns_from > 0 and not takes_turn:
		found.append("no_turns_from %d, but it takes no turn." % no_turns_from)
	if not is_finite(stuck) or stuck < 0.0 or not (stuck_takes >= 1.0):
		found.append("stuck %s (0 or more), stuck_takes %s (1 or more)." % [stuck, stuck_takes])
	if takes_turn and covers:
		found.append("it both takes a turn and covers a partner's.")
	if not is_finite(within) or within < 0.0:
		found.append("within %s; 0 or more." % within)
	if charge_most >= 0 and charge_least > charge_most:
		found.append("charge_least %d is over charge_most %d." % [charge_least, charge_most])
	if charge_costs < 0 or charge_costs > charge_least:
		found.append("charge_costs %d; 0 to charge_least (%d)." % [charge_costs, charge_least])
	if not is_finite(every) or every < 0.0:
		found.append("every %s; 0 or more." % every)
	if not is_finite(on_wave) or on_wave < 0.0:
		found.append("on_wave %s; 0 or more." % on_wave)
	elif on_wave > 0.0 and (follows or by_circle):
		found.append("it rides a wave (on_wave), so it neither follows its target nor is its circle's.")
	if players_least < 1 or players_most > 4 or players_least > players_most:
		found.append("players_least %d, players_most %d; 1 to 4, the least no more than the most." % [players_least, players_most])
	if raises < 0:
		found.append("raises %d; 0 or more." % raises)
	if at_rest and not has_rest:
		found.append("it is made at its resting place, but it has none (rest_at).")
	if not (weight > 0.0) or not is_finite(weight) or not (absf(far_lean) <= 1.0):
		found.append("weight %s (above 0), far_lean %s (-1 to 1)." % [weight, far_lean])
	return found


## Whether it is one for `players` in play (`players_least`, `players_most`).
func is_for(players: int) -> bool:
	return players_least <= players and players <= players_most


## Whether it may be made only when something else than its body and its target allows it, so it cannot have a place in
## a fixed order (`AIProfile.attack_order`).
func is_drawn_by_state() -> bool:
	return by_circle or alone or called or calls >= 0 or takes_turn or covers or shuts > 0.0 or on_wave > 0.0 or burrows != null or lies != null or snuffs != null or digs != null or needs_front or stands_once or after_stands or instead_of >= 0 or urgent or every > 0.0 or charge_least > 0 or charge_most >= 0 or lights_least > 0 or lights_most >= 0 or players_least > 1 or players_most < 4


## Whether each of its staffs casts one time at most.
func casts_once() -> bool:
	return once or each_another
