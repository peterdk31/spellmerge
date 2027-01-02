class_name AIProfile
extends Resource
## How an AI plays its staffs (docs/milestones/M2-enemy-ai.md, "The profile"): numbers only, the
## same for an enemy, a boss phase or a bot. Shared presets are files in
## `content/enemies/profiles/`; an enemy names one or has its own. It has no `id`, so the registry
## does not list it as an enemy.

## A short name, for the tests.
@export var name: String = "default"
## 0-1: how far inside its reach it fights, and how readily it closes in.
@export_range(0.0, 1.0) var aggression: float = 0.5
## 0-1: when it evades or guards (its health, being crowded, shots coming).
@export_range(0.0, 1.0) var caution: float = 0.5
## 0-1: how far it aims ahead of a moving target (1: where a shot meets it).
@export_range(0.0, 1.0) var lead: float = 0.5
## Seconds between its decisions; also how late it notices a shot.
@export_range(0.05, 2.0) var reaction: float = 0.3
## 0-1: how well it dodges shots (0: never, and it never looks).
@export_range(0.0, 1.0) var dodge: float = 0.5
## Times the rest after each cast (0: none, it goes on at once).
@export_range(0.0, 4.0) var rest_scale: float = 1.0
## 0-1: how it presses on in a fight, as a person does: where an enemy stands (planning a cast,
## winding up, channelling, resting) it walks toward its target at this share of its speed, and it
## steps back only from a target nearer than its band's near edge × (1 - press_on), so at 1 it
## never does. An aimed cast is wanted beyond its band too, more the higher it is. 0: an enemy,
## which stands to cast and keeps its range.
@export_range(0.0, 1.0) var press_on: float = 0.0
## Seconds before a cast leaves that its aim stops following its target (boss plan OB14, decision
## 26): measured against the wind-up its cast has left (`Caster.wind_left`), so a chill or a freeze
## that stretches the wind-up moves the lock with it. 0: it follows until the cast leaves (every
## enemy before OB14); at least the cast's wind-up: it locks as the wind-up starts. Its lane shows
## the lock with a beat (`aim_locked`).
@export_range(0.0, 10.0) var aim_lock: float = 0.0
## 0-1: how often, after an attack, it turns to the foe it last aimed at longest ago (one never
## aimed at first; the nearest of those) and keeps that one its target until its next attack, in
## place of the nearest (boss plan OB14: the Sweep goes round the party). 0: never.
@export_range(0.0, 1.0) var turns: float = 0.0
## Degrees a second a held cast turns after its target (0: the aim stays locked).
@export_range(0.0, 720.0) var track_speed: float = 0.0
## The longest it holds a cast (seconds).
@export_range(0.0, 10.0) var channel_max: float = 2.0
## 0-1: the bonus for the behaviour it is running now (no flicker; high is decisive).
@export_range(0.0, 1.0) var commitment: float = 0.3
## 0-1: how often it takes the second-best choice or dodges late (seeded per enemy).
@export_range(0.0, 1.0) var randomness: float = 0.15
## 0-1: how much it staggers fire with its team, spreads round a target and calls attacks.
@export_range(0.0, 1.0) var teamwork: float = 0.5

## The kinds of item it takes off the ground (items I9; `ItemKinds`' kinds: `&"staff"`, `&"card"`):
## empty, it takes nothing and never looks. A staff goes on a free hand, or in place of its weakest
## when every hand is full and the staff is stronger; a card into a free slot where it does something
## (gameplay/ai/behaviours/pick_up.gd).
@export var takes: Array[StringName] = []
## 0-1: how keen it is to revive a downed teammate (gameplay/ai/behaviours/revive.gd): it walks to
## one and stands beside it while no foe is near it, firing what it can from there. 0: never, and it
## never looks (every enemy; the test bots' profile has 1).
@export_range(0.0, 1.0) var revives: float = 0.0

## Pixels it keeps within its ward (`AIBrain.ward`: a body its driver names, a soul's holder): it goes no
## farther from it on foot or by a move of its own, and walks back to its spot by it (`ward_spot`) when
## nothing calls it away (gameplay/ai/behaviours/keep_by.gd). 0: it keeps by nobody (every enemy).
@export_range(0.0, 1000.0) var leash: float = 0.0

## How it uses the active relics its body wears (`RelicPlan`; the owner, 2026-12-22), the first that may
## be used first. A relic with no plan is never used. A phase's profile gives its own, or none.
@export var relic_plans: Array[RelicPlan] = []

## Its attacks, made one after another (graveyard GY10, `AttackPlan`), each drawn as the last one ends
## (`AIAttackPlans.draw`): those not made for longest are likeliest, and none twice running. A staff an attack names is cast by its attacks only; its behaviours press the others as
## ever. Empty: its behaviours choose every cast (every enemy before this).
@export var attack_plans: Array[AttackPlan] = []
## Its attacks in a fixed order, by their places in `attack_plans` (one may come more than once), in place of the
## draw: what comes next is always the same. After the last it goes on from `attack_order_again`. Empty: they are drawn.
@export var attack_order: PackedInt32Array = PackedInt32Array()
@export_range(0, 64) var attack_order_again: int = 0
## How much of the pause after an attack (`AttackPlan.pause`) is left as its health runs out: 1 all of it,
## less for one that presses harder the worse it fares (a share of it all the way down).
@export_range(0.1, 1.0) var attack_pause_least: float = 1.0
## Seconds before the first of these attacks as this profile comes into force (0: at once): a boss that stands up
## into its fight leaves its name time to be read, and one that opens with a move of its own ends it first.
@export_range(0.0, 10.0, 0.1) var attack_first: float = 0.0
## How near its target it goes when only its attacks cast its staffs, px (0: into it): those give it no range band, so
## without this a big body stands on whom it fights. Keep it under its attacks' `within`.
@export_range(0.0, 400.0) var stands_off: float = 0.0

## Seconds it lets its partners go by after a big attack of its own (`AttackPlan.takes_turn`) before it takes the next turn
## too: one that presses while the others hold the floor waits less.
@export_range(0.0, 30.0) var turn_patience: float = 7.0
## It goes for another player than its body's partners do (`Actor.partners`), while there is one.
@export var parts_targets: bool = false

@export_group("Where in its room")
## It lies still till a foe comes this near (px; 0: it is up from the start), taken for a thing of the place:
## it neither walks, aims nor casts. A hit wakes it too, and having no teammate left that is up
## (`AIBrain.State.LIE`). Once up it stays up. Till then nothing aims at it (`Actors.set_passed_over`).
@export_range(0.0, 400.0) var wakes_within: float = 0.0
## The most seconds it goes on looking for a place from which its shot crosses a bed that lends its element
## (`FloorLends`) before it shoots from where it stands (gameplay/ai/behaviours/across_bed.gd). 0: it never looks.
@export_range(0.0, 20.0) var seeks_beds: float = 0.0
## The most seconds it goes on walking to a place beside a teammate, out of the line of fire of them all, before it
## casts from where it stands (gameplay/ai/behaviours/stand_among.gd). 0: it stands by nobody.
@export_range(0.0, 20.0) var stands_among: float = 0.0
## The most pixels a wizard may be below its feet (0: no limit; graveyard GY10): the picture is centred
## on the wizards, so a tall body far above one is hidden by its own health bar. It walks no higher than
## that over the lowest of them and comes down when one goes below it, and a relic takes it only to
## where it holds (`RelicPlan`). Below 0: it keeps that far below the lowest of them, for a body so tall that its
## face is under the bar when it stands level with them.
@export_range(-200.0, 1000.0) var most_below: float = 0.0
## The part of its room it walks in, as shares of it from the north-west corner, the walls counted (no area: all
## of it): a boss that never leaves its carpet, so nobody leads it into a corner. It comes back when thrown out.
@export var stays_in: Rect2 = Rect2()
## Between its attacks it goes round its target to the side away from the middle of its room, `stands_off` from it: its
## blows come from the wall, and drive whoever hides in a corner out onto the open floor (`AIDrive`).
@export var drives_in: bool = false
## Its resting place, as shares of its room from the north-west corner, the walls counted (below 0:
## none): where it goes to make its attacks that are made there (`AttackPlan.at_rest`), in time for each,
## and stays till each is over. The half of a body in two (`Actor.half_of`) has it across the room, from the east.
@export var rest_at: Vector2 = Vector2(-1.0, -1.0)
## It stays at its resting place whatever it casts.
@export var rests: bool = false
## It casts nothing (a ghost waiting to be freed). It still walks.
@export var holds_fire: bool = false

## The profile an actor with no profile of its own plays by.
static var _fallback: AIProfile = null
## `planned_staffs`, worked out once: a profile is content, made whole before play.
var _planned: int = -1
## `attack_reach`, worked out once (below 0: not yet).
var _attack_reach: float = -1.0
## `leads_circle`, worked out once: -1 not yet.
var _leads: int = -1


## The shared default (every number as declared above).
static func fallback() -> AIProfile:
	if _fallback == null:
		_fallback = AIProfile.new()
	return _fallback


## The staffs its attack plans name, bit `staff` for each.
func planned_staffs() -> int:
	if _planned < 0:
		_planned = 0
		for plan: AttackPlan in attack_plans:
			for at: int in plan.staffs if plan != null and not plan.by_circle else PackedInt32Array():
				_planned |= 1 << at
	return _planned


## The farthest its target may be for it to make any of its planned attacks (`AttackPlan.within`; 0: some
## may be made from anywhere, or it plans none).
func attack_reach() -> float:
	if _attack_reach < 0.0:
		_attack_reach = 0.0
		for plan: AttackPlan in attack_plans:
			if plan == null or plan.covers:
				continue
			if plan.within <= 0.0:
				_attack_reach = 0.0
				break
			_attack_reach = maxf(_attack_reach, plan.within)
	return _attack_reach


## Whether the adds that circle its body play its attacks (`AttackPlan.by_circle`), and nothing else.
func leads_circle() -> bool:
	if _leads < 0:
		_leads = int(attack_plans.any(func(plan: AttackPlan) -> bool: return plan != null and plan.by_circle))
	return _leads == 1


## Whether an attack of it lies in wait (`AttackPlan.lies`).
func lies_any() -> bool:
	return attack_plans.any(func(plan: AttackPlan) -> bool: return plan != null and plan.lies != null)


## Whether an attack of it puts out a light (`AttackPlan.snuffs`).
func snuffs_any() -> bool:
	return attack_plans.any(func(plan: AttackPlan) -> bool: return plan != null and plan.snuffs != null)


## Whether an attack of it hooks (`AttackPlan.hooks`).
func hooks_any() -> bool:
	return attack_plans.any(func(plan: AttackPlan) -> bool: return plan != null and plan.hooks != null)


## Whether an attack of it digs (`AttackPlan.digs`), and whether one goes under the ground (`AttackPlan.burrows`).
func digs_any() -> bool:
	return attack_plans.any(func(plan: AttackPlan) -> bool: return plan != null and plan.digs != null)


func burrows_any() -> bool:
	return attack_plans.any(func(plan: AttackPlan) -> bool: return plan != null and plan.burrows != null)


## True when it has a resting place.
func has_rest() -> bool:
	return rest_at.x >= 0.0 and rest_at.y >= 0.0


## What is wrong with its places in its room, one line each, for a body that walks at `speed`.
func place_problems(speed: float) -> PackedStringArray:
	var found := PackedStringArray()
	if not is_finite(most_below):
		found.append("most_below is %s; pixels, 0 for no limit." % most_below)
	if has_rest() and not Rect2(0.0, 0.0, 1.0, 1.0).has_point(rest_at):
		found.append("rest_at is %s; shares of its room, 0 to 1." % rest_at)
	if stays_in != Rect2() and not (stays_in.has_area() and Rect2(0.0, 0.0, 1.0, 1.0).encloses(stays_in)):
		found.append("stays_in is %s; shares of its room, 0 to 1." % stays_in)
	if drives_in and stands_off <= 0.0:
		found.append("it drives its target in, with no way to stand off it (stands_off).")
	if has_rest() and speed <= 0.0:
		found.append("rest_at is %s, but it does not walk (move_speed %s)." % [rest_at, speed])
	if rests and not has_rest():
		found.append("it rests, with no resting place (rest_at).")
	return found


## What is wrong with its attack plans, one line each, for a body whose list is `staffs`: the first `hands`
## are on its hands, and any past them only an attack takes up. The adds circling it have `circle` staffs each.
func attack_plan_problems(staffs: Array[StaffCards], hands: int, circle: int = 0) -> PackedStringArray:
	var found := PackedStringArray()
	if attack_plans.reduce(func(sum: int, plan: AttackPlan) -> int: return sum + int(plan != null and plan.opens), 0) > 1:
		found.append("more than one attack plan opens.")
	if not (attack_pause_least >= 0.1 and attack_pause_least <= 1.0):
		found.append("attack_pause_least is %s; 0.1 to 1." % attack_pause_least)
	if not (attack_first >= 0.0 and attack_first <= 10.0):
		found.append("attack_first is %s; 0 to 10." % attack_first)
	found.append_array(_order_problems())
	for count in range(1, 5 if not attack_plans.is_empty() else 1):
		if attack_plans.all(func(plan: AttackPlan) -> bool: return plan != null and not plan.is_for(count)):
			found.append("no attack plan is for %d in play (players_least, players_most)." % count)
	for at in range(hands, staffs.size() if not attack_plans.is_empty() else 0):
		if planned_staffs() & (1 << at) == 0:
			found.append("staff %d is past its %d hands and no attack plan has it." % [at, hands])
	var kept: int = 0
	for at in mini(hands, staffs.size()):
		kept += int(planned_staffs() & (1 << at) == 0)
	for at in staffs.size():
		for other in at:
			if staffs.size() > hands and staffs[at] != null and staffs[other] != null and staffs[at].staff == staffs[other].staff:
				found.append("staffs %d and %d are one staff; told apart by it, each needs its own." % [other, at])
	for at in attack_plans.size():
		if attack_plans[at] == null:
			found.append("attack plan %d is empty." % at)
			continue
		var stands_in: int = attack_plans[at].instead_of
		if stands_in >= attack_plans.size() or stands_in == at or (stands_in >= 0 and (attack_plans[stands_in] == null or attack_plans[stands_in].instead_of >= 0)):
			found.append("attack plan %d is made instead of %d, which is no other attack of its own." % [at, stands_in])
		if attack_plans[at].then >= attack_plans.size() or attack_plans[at].then == at or (attack_plans[at].then >= 0 and not attack_order.is_empty()):
			found.append("attack plan %d is followed by %d (then), which is no other attack of its own, or its attacks have a fixed order." % [at, attack_plans[at].then])
		if attack_plans[at].casts_once() and Array(attack_plans[at].staffs).any(func(n: int) -> bool: return n < staffs.size() and staffs[n] != null and staffs[n].staff != null and staffs[n].staff.wind_up <= 0.0):
			found.append("attack plan %d casts each staff once, told by its wind-up: each needs one." % at)
		if attack_plans[at].by_circle:
			for line: String in attack_plans[at].problems(circle, has_rest()):
				found.append("attack plan %d, its circle's: %s" % [at, line])
			continue
		if staffs.size() > hands and attack_plans[at].staffs.size() > hands - kept:
			found.append("attack plan %d: it needs %d hands; %d of the %d are kept by staffs no plan has." % [at, attack_plans[at].staffs.size(), kept, hands])
		for line: String in attack_plans[at].problems(staffs.size(), has_rest()):
			found.append("attack plan %d: %s" % [at, line])
	return found


## What is wrong with the fixed order of its attacks (`attack_order`), one line each.
func _order_problems() -> PackedStringArray:
	var found := PackedStringArray()
	if attack_order.is_empty():
		return found
	for at: int in attack_order:
		if at < 0 or at >= attack_plans.size():
			found.append("attack_order names attack plan %d; it has %d." % [at, attack_plans.size()])
	for at in attack_plans.size():
		if not attack_order.has(at):
			found.append("attack plan %d is not in attack_order, so it is never made." % at)
		elif attack_plans[at] != null and attack_plans[at].is_drawn_by_state():
			found.append("attack plan %d waits for something of its own (a wave, a partner, a door...), so it has no place in a fixed order." % at)
	if attack_order_again < 0 or attack_order_again >= attack_order.size():
		found.append("attack_order_again is %d; 0 to %d." % [attack_order_again, attack_order.size() - 1])
	return found


## What is wrong with its relic plans, one line each, for an enemy that wears `worn`.
func relic_plan_problems(worn: Array[StringName]) -> PackedStringArray:
	var found := PackedStringArray()
	for at in relic_plans.size():
		if relic_plans[at] == null:
			found.append("relic plan %d is empty." % at)
			continue
		for line: String in relic_plans[at].problems(worn):
			found.append("relic plan %d: %s" % [at, line])
	return found
