class_name Carrier
extends RefCounted
## A carrier: what a carrier card fires (`CarrierCard.carrier`), and the one place that says what it does
## with every other card (docs/CARRIERS.md). Each carrier is one subclass in this folder, found by
## its id (`Carriers.of(&"beam")`); the compiler asks it, the spell runtime runs it.
##
## A subclass says what kind of thing it is in `traits()` (its tags, `CarrierTraits`: a projectile?
## a hit? a duration? ...), and from those alone the compiler works out which cards do
## something on it (`works`, `fires`): each card says what it needs from a carrier
## (`ModifierBase.RULES` "needs", `TriggerBase.NEEDS`), once for every carrier. A new carrier writes no
## list of cards.
## tests/core/test_card_rules.gd plays every card on every carrier and fails where the answer is
## wrong (a card that does nothing but is not said to, or the other way round).

## What draws its look (`look_drawer`), and so which area a card's `look_shader` (and light) is
## for (docs/milestones/card-looks.md): the projectile manager's head batches (LOOK_SHOT: a shot
## that flies or orbits), its quad batches (LOOK_STILL: a still shot), Feel's beams (LOOK_BEAM),
## Feel's swing trails (LOOK_SWING), Feel's portal gates
## (LOOK_PORTAL), or nothing of its own (LOOK_NONE: cues only, or the caster's own look).
const LOOK_NONE: int = 0
const LOOK_SHOT: int = 1
const LOOK_STILL: int = 2
const LOOK_BEAM: int = 3
const LOOK_SWING: int = 4
const LOOK_PORTAL: int = 6


## Its id, the `carrier` a carrier card names (&"atom"); &"" for the carrier that runs nothing, which
## `Carriers.of` answers for a name no carrier has.
func id() -> StringName:
	return &""


## Its tags (`CarrierTraits`): what the cards ask of it.
func traits() -> int:
	return 0


## The number fields it uses (`CarrierNumbers`): where a number card's number counts.
func numbers() -> int:
	return 0


## The number fields that count on it only with one of some cards beside them, as a need's
## `"or_cards"` (`ModifierBase.RULES`): {a `CarrierNumbers` field: the behaviours, any of which, working
## on it, makes that field count}. None by default. A thunderbolt has no reach of its own, but a reach
## card stretches its homing and its chain (docs/milestones/thunderbolt.md): wasted
## alone, working with one of them (`StaffCompiler._modifiers_on`).
func numbers_with_cards() -> Dictionary:
	return {}


## The carrier a card of this one fires with `modifiers` on it (`StaffCompiler`, before it asks which of them work), cast by
## a foe when `foe`: itself, but where a card makes another kind of thing of it, with tags, numbers and rows of its own (a
## whip with Spiral).
func with_cards(_modifiers: Array[ModifierBase], _foe: bool) -> Carrier:
	return self


## Its last word on `spell` as it is compiled, once its cards' numbers and its plain `hit` are in and before anything is
## made from those (its heal, its echo's, its blast's hits). Nothing by default.
func settle(_spell: CompiledSpell) -> void:
	pass


## True when its shield stops only the shots that touch it (a bolt, a wall, a swing, a ring), so a
## deflect on it turns every such shot first and outruns the shield (`StaffCompiler._shield_outrun`),
## and with a shield or a deflect the AI reads it as blocking (`CastSense.blocks`).
func shield_on_touch() -> bool:
	return false


## True when a payload its shot fires goes outward from the shot's caster, not along the shot's way
## (a rune, a pool).
func payload_outward() -> bool:
	return false


## What one of its shots counts as in the trigger fire pacing, whose budget is `per_step` shots a step
## (`Spells.fire_shots_per_step`: SpellLimits.FIRE_SHOTS_PER_STEP at the run's tick rate;
## `SpellLaunches._shots_of`): one, unless a shot of it costs far more than a shot (a black hole).
func fire_weight(_per_step: int) -> int:
	return 1


## True when it is over, or where it will be, at once (a beam, a teleport, a leap), so a homing one
## looks at least as far as it goes (`homing_range`).
func homes_at_once() -> bool:
	return false


## True when the staff keeps working through its `lifetime` (a beam, a dash, a leap): its staff
## animation's strike lasts that long (`StaffPoses.strike_of`).
func holds_staff() -> bool:
	return false


## True when it goes on along its caster's aim as that turns while it strikes (a burst of cuts), so what it sends off at its
## end leaves along the aim of then (`StrikeEdges`).
func tracks_aim() -> bool:
	return false


## True when it strikes one point near its caster's hand (a slam's impact, `strike_point`): a staff
## animation's `land` keys put the staff's tip there; on any other carrier they are refused.
func strikes_point() -> bool:
	return false


## True when it is a blade swung across an arc: a staff that snips (`StaffBase.snips`) shuts it as two.
func can_snip() -> bool:
	return false


## True when it stands in the world and stops other actors' shots on its own (a wall): the AI reads
## it as blocking (`CastSense.blocks`).
func blocks_shots() -> bool:
	return false


## True when it starts its own staff animation, with its side and its strike (a swing, a slam); any
## other carrier's is started as it leaves (`SpellLaunches`).
func poses_itself() -> bool:
	return false


## Adds to `view` a stand-in for each of its live rows no staff holds (`StandInView`: one that
## `poses_itself`, cast by a point or a shot, which winds up on its own for `StaffPoses.stand_in_wind`),
## and an echo for each its staff holds but does not play (`echo_rank`, `add_echo`). The others keep none.
func add_stand_ins(_view: StandInView) -> void:
	pass


## Whether row `at` of a carrier's rows (`on`, `born`, `tags`, `actors`, `ages`, `dirs`: whether each
## is live, its birth, tag, actor, age and aim), cast by `caster`, is a strike its actor's own staff
## holds but does not play: one its cards made beside the one it plays (Plus Two's others, a Double's
## or a Triple's, of this carrier or another), which `add_echo` draws as an echo of the staff. -1 when
## it is not: no body of its own casts it, or its staff plays no animation for its cast (its actor,
## its age and its tag but for the node, `SpellTag.generation_key`: a Double's carriers are two spells
## of one cast), or it is the strike the staff plays (the first along the aim the animation plays of
## the spell it plays, `StaffPoses.played_tag`), or this carrier holds that spell and no row of it is
## along that aim. Else where its echo is set aside (`StandInView.aside`) so it is seen: how many rows
## of its own spell before it strike along its own aim, plus how many spells of the cast it is from
## the one the staff plays (a Double's second thrust or a Javelin + Whip's lash: 1; a Triple's third: 2),
## so the strikes of a Double or a Triple are drawn apart, whichever carriers they are (a Plus Two
## inside a Double of two carriers may still share a place), and an echo keeps its place while the
## others of its cast end. A strike older than the animation its staff plays is another cast's: none.
## Allocation-free.
static func echo_rank(poses: StaffPoses, at: int, caster: int, on: PackedByteArray, born: PackedInt64Array, tags: PackedInt64Array, actors: PackedInt32Array, ages: PackedFloat32Array, dirs: PackedVector2Array) -> int:
	var actor: int = actors[at]
	if actor < 0 or actor >= SpellRuntime.ACTORS or SpellRuntime.body_of(caster, actor) != actor:
		return -1
	var aim: Vector2 = poses.played_aim(actor, tags[at])
	if not aim.is_finite():
		return -1
	var playing: int = poses.played_tag(actor)
	var cast: int = SpellTag.generation_key(tags[at])
	var holds: bool = false
	var played: bool = false
	var rank: int = 0
	# One cast's strikes start in one step and age by the same steps, so their ages are equal to the
	# bit; a strike that started later is another cast's (it shows no echo: safe). A spell's strikes
	# share their lifetime and end together, so a rank does not change while its echo shows.
	for other in on.size():
		if on[other] == 0 or SpellTag.generation_key(tags[other]) != cast or actors[other] != actor or ages[other] != ages[at]:
			continue
		if tags[other] == playing:
			holds = true
			played = played or dirs[other].is_equal_approx(aim)
		if tags[other] == tags[at] and born[other] < born[at] and dirs[other].is_equal_approx(dirs[at]):
			rank += 1
	if holds and not played:
		return -1
	# A cast's strikes leave once its animation has begun (at its press or its release): an older one
	# is an earlier cast's, still out, which this carrier cannot tell by the rows it holds.
	if not holds and ages[at] > poses.played_for(actor) + AGE_SLACK:
		return -1
	if tags[at] == playing and rank == 0 and dirs[at].is_equal_approx(aim):
		return -1
	return rank + absi(SpellTag.node_of(tags[at]) - SpellTag.node_of(playing))


## How much older (seconds) than its staff's animation a strike of its cast may be read (`echo_rank`):
## a strike's row has aged a step by the time its staff's clock has (and a step at 30 fps is 0.033),
## far less than the time between two casts.
const AGE_SLACK: float = 0.05


## Adds to `view` an echo of `actor`'s staff (`StandInView.fill_echo`) for a strike of `spell` (its
## row `born`, `age` seconds old, of `wind` and `strike` seconds of wind-up and strike) along `aim`
## whose `echo_rank` is `rank` (0 or more): its animation along `dir` (`aim`, or where it has turned
## since), turning `side`, its hand at `hand` (set aside for its rank, `StandInView.aside`), striking
## `strikes` from it (INF for no point).
static func add_echo(view: StandInView, poses: StaffPoses, spell: CompiledSpell, actor: int, born: int, rank: int, age: float, wind: float, strike: float, aim: Vector2, dir: Vector2, side: int, hand: Vector2, strikes: Vector2) -> void:
	view.fill_echo(view.add(born), poses, spell, age, wind, strike, dir, side, actor, hand + StandInView.aside(aim, rank), strikes)


## True when no staff holds a launch by `actor` cast by `caster`: the caster is no body (a point or
## a shot: a Penta copy on its ring, a payload), or a body that is not the actor's own (a totem, whose
## look is a copy with no staff). A carrier that `poses_itself` then winds up on its own
## (`StaffPoses.stand_in_wind`) and a stand-in plays its animation (`add_stand_ins`; one held by a
## body stands in for that body, `StandInView.holder`), so it looks the same whatever cast it (the
## owner, 2026-12-17: "timer, decoy, spear": the decoy did not animate). Only the actor's own body
## has a staff that plays it.
static func stood_in(caster: int, actor: int) -> bool:
	var holder: int = SpellRuntime.body_of(caster, actor)
	return holder < 0 or holder != actor


## True for a carrier that moves the body that casts it: a move, or one that trades its place
## (`CasterMoves.moved_by`: cast by a point, it moves the actor's own body).
func moves_caster() -> bool:
	return has(CarrierTraits.MOVEMENT)


## Where it runs among the carriers each step (`step`) and when they are ended or cleared: lower
## first, then by id. A dash strikes before beams, swings and slams hit (the order the runtime had
## before carriers had their own scripts); the others keep no rows that meet.
func step_order() -> int:
	return 0



## The fields a carrier card of this carrier must set above 0, with the fix the validator gives
## (`SpellValidator`): {"speed": "A bolt needs a `speed` above 0."}.
func required_fields() -> Dictionary:
	return {}


## Which way the staff turns for a cast of it by `actor` along `dir` (`StaffPoses.start`'s
## `side`), asked when the cast starts winding up, before it leaves (`Spells._wind_pose`).
func pose_side(_actor: int, dir: Vector2) -> int:
	return StaffPoses.up_side(dir)


## The kind of its hits (`HitProfile.kind`), &"" for a shot's own.
func hit_kind() -> StringName:
	return &""


## Whether its hits in a wizard's hands go on through what they strike, its caster not stopped by each
## (`HitProfile.runs_through`): one that strikes one body after another on its way.
func runs_through() -> bool:
	return false


## What draws its look (LOOK_*): by default its shots, which fly (`spawn_row`).
func look_drawer() -> int:
	return LOOK_SHOT


## True when it has the tag `flag` (`CarrierTraits`; one of them, for several).
func has(flag: int) -> bool:
	return traits() & flag != 0


## True when it uses the number field `number` (`CarrierNumbers`).
func uses(number: int) -> bool:
	return numbers() & number != 0


## The number fields a cast of `card` (one of its carrier cards) uses: its `numbers`, but where a
## card of it has no use for one (a 360° swing has no aim to spread).
func numbers_of(_card: CarrierCard) -> int:
	return numbers()


## A reach card's `mult` on `spell`: it goes that much farther (a flight lives longer, the rest
## reach further along their `ray_length`).
func stretch_reach(spell: CompiledSpell, mult: float) -> void:
	if has(CarrierTraits.PROJECTILE):
		spell.lifetime *= mult
	else:
		spell.ray_length *= mult


## How far its caster steers it to where it strikes (a burrow), in pixels; 0 for one that goes its own way.
func steered_reach(_spell: CompiledSpell) -> float:
	return 0.0


## The push its blast throws with when its carrier hits with `hit`: that hit's own.
func blast_knockback(_spell: CompiledSpell, hit: HitProfile) -> float:
	return hit.knockback


## The way a payload of its row `row` (born `born`) leaves while it lasts (a timer's, `on near`'s,
## `on hurt`'s): ZERO for its usual way (`SpellLasting._lc_fire`).
func tip_way(_row: int, _born: int) -> Vector2:
	return Vector2.ZERO


## True when `behaviour` does something on it (with a blast on it, when `blasts`; with an infusion
## that counts on it, when `infused`; with a totem on it, when `totems`): its traits, or the blast or
## the totem, meet what the behaviour needs (`ModifierBase.needs`), and an infusion is there where it
## needs one ("infused"), and more than one shot in a fan where it needs that ("fanned", when
## `fanned`). The carrier that runs nothing (id &"") runs no card.
func works(behaviour: int, blasts: bool = false, infused: bool = true, totems: bool = false, fanned: bool = true) -> bool:
	if id() == &"":
		return false
	var need: Dictionary = ModifierBase.needs(behaviour)
	if bool(need.get("infused", false)) and not infused:
		return false
	if bool(need.get("fanned", false)) and not fanned:
		return false
	var instead: Array = need.get("or_cards", [])
	return _meets(need) or (blasts and instead.has(ModifierBase.Behaviour.BLAST)) or (totems and instead.has(ModifierBase.Behaviour.TOTEM))


## True when a trigger of `event` can ever go off on it, given the cards it needs: its traits meet
## what the trigger needs (`TriggerBase.NEEDS`), or a card can stand in for them.
func fires(event: int) -> bool:
	if id() == &"":
		return false
	var need: Dictionary = TriggerBase.NEEDS.get(event, {})
	return _meets(need) or not (need.get("or_cards", []) as Array).is_empty()


## True when a trigger of `event` goes off on it with the modifier behaviours in `has` (behaviour ->
## true) on it, and an infusion when `infused`: all that the trigger needs (`TriggerBase.NEEDS`).
func fires_with(event: int, has: Dictionary, infused: bool) -> bool:
	if id() == &"":
		return false
	var need: Dictionary = TriggerBase.NEEDS.get(event, {})
	if not _meets(need) and not _has_one(has, need.get("or_cards", [])):
		return false
	var cards: Array = need.get("cards", [])
	if not cards.is_empty() and not _has_one(has, cards):
		return false
	if bool(need.get("infused", false)) and not infused:
		return false
	for behaviour: int in need.get("not_cards", []):
		if has.has(behaviour) and works(behaviour):
			return false
	return true


## Who casts the payload a hit of this carrier with no shot fires (a strike, a ray: `on hit`,
## `on kill`, `on reaction`), while `caster` (a value as `CarrierKit.caster`) casts the hit for a card
## of `actor`: the point it hit, by default; a carrier whose strikes are the body or shot it moves
## (a dash, a teleport: `CarrierMove`) says that one.
func hit_caster(_caster: int, _actor: int) -> int:
	return SpellRuntime.CASTER_POINT


## True when its traits meet `need` (a needs row; empty: always).
func _meets(need: Dictionary) -> bool:
	var any: int = int(need.get("any", 0))
	return (any == 0 or traits() & any != 0) and traits() & int(need.get("not", 0)) == 0


## True when one of `behaviours` is in `has`.
static func _has_one(has: Dictionary, behaviours: Array) -> bool:
	for behaviour: int in behaviours:
		if has.has(behaviour):
			return true
	return false


## True when an infusion counts on it: it hits, or a blast on it carries the infusion.
func takes_infusion(blasts: bool) -> bool:
	return has(CarrierTraits.HIT) or blasts


## True when the infusion `element` counts on it: by default when any infusion does
## (`takes_infusion`); a carrier that passes only an infusion's status on (a portal) says which.
func takes_element(_element: ElementBase, blasts: bool) -> bool:
	return takes_infusion(blasts)


## How far a homing one looks for its target, from its `ray_length` and its homing cards' `reach`
## (`CompiledSpell.homing_range`); 0 where homing cannot steer it.
func homing_range(ray_length: float, reach: float) -> float:
	if not has(CarrierTraits.STEERABLE | CarrierTraits.GRANTS):
		return 0.0
	return maxf(reach, ray_length) if homes_at_once() else reach


# The runtime side. The compiler's carriers (`Carriers.of`) are never bound; the spell runtime
# makes its own (`Carriers.make_all`) and binds them, and each runs what it fires. A carrier asks
# the runtime for everything else only through `kit` (`CarrierKit`: the cast under way, the aim,
# the shot kit, the hit path, payloads, moves, entities), never through the runtime itself.

## What it may ask of the runtime that casts it (null for the compiler's, which only reads the tables).
var kit: CarrierKit = null


## Binds this carrier to the runtime that casts it, through `runtime_kit`, and the staff animations
## its casts play. A carrier with rows of its own makes them here.
func bind(runtime_kit: CarrierKit, _staff_poses: StaffPoses) -> void:
	kit = runtime_kit


## The slots of a launch made together (`launch`), kept between launches.
var _slots: PackedInt32Array = PackedInt32Array()


## One launch of `spell` from `origin` along `direction` (`Spells._launch`): how many shots, rows or
## moves it made (0 when none could start). `lifetime` is the carrier's (a held one's is longer),
## `chain` the jumps its hits carry and `prev` the target they jump from. By default `spell.shots`
## leave in a fan (or round a ring, or side by side: `CarrierKit.shot_origin`), each made by `shoot`. The carrier that runs nothing (id &"")
## makes none: the runtime falls back to it, unbound, for a carrier id no carrier has.
##
## A carrier whose shot is one pool row and nothing more (`rows_only`: the atom's flying shots, the
## rune's still ones) makes them together when the pool has a free slot
## for each: every row first, in order (`spawn_rows`, the spread drawn per shot as before), then all
## of them set up in one `land_shots`, which reads what the launch's shots share once. The same
## shots and records as one at a time (test_spells_land_shots). With no room for each, a spawn may
## drop a shot, maybe one of the launch not yet set up, so they go one at a time.
func launch(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, direction: Vector2, source: Node, lifetime: float, chain: int, prev: int) -> int:
	if id() == &"":
		return 0
	var count: int = kit.launch_count(spell, actor, origin, direction)
	if count >= 2 and rows_only() and kit.projectiles != null and kit.projectiles.has_room_for(count):
		if _slots.size() < count:
			_slots.resize(count)
		spawn_rows(spell, tag, actor, origin, direction, count, lifetime, _slots)
		return kit.land_shots(_slots, count, spell, tag, source, chain, prev)
	var made: int = 0
	for n in count:
		var angle: float = DMath.angle(direction) + kit.fan_angle(n, count, spell) + kit.staff_spread(tag, spell)
		made += shoot(spell, tag, actor, kit.shot_origin(n, count, spell, origin, direction), direction, DMath.from_angle(angle), n, count, source, lifetime, chain, prev)
	return made


## Shot `n` of `count` of one launch, along `heading` (`direction` is the launch's aim): 1 when it
## was made. By default its pool row (`spawn_row`), set up (`land_shot`).
func shoot(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, direction: Vector2, heading: Vector2, n: int, count: int, source: Node, lifetime: float, chain: int, prev: int) -> int:
	if id() == &"":
		return 0
	var slot: int = spawn_row(spell, tag, actor, origin, direction, heading, n, count, lifetime)
	return kit.land_shot(slot, spell, tag, source, chain, prev)


## The pool row of shot `n` of `count` (see `shoot`): its slot, or -1 when the manager refused it.
## By default a shot flying along `heading`.
func spawn_row(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, _direction: Vector2, heading: Vector2, _n: int, _count: int, lifetime: float) -> int:
	return kit.projectiles.spawn(actor, origin, heading * spell.speed, lifetime, spell.radius, SpellRuntime.HITS, spell.pierce, tag)


## The rows of a launch of `count` shots made together (`launch`), their slots written to `slots`
## (-1 for one refused): by default `spawn_row` for each, along its heading in the fan, in order
## (the spread drawn per shot, as one at a time). A carrier may make them faster, the same rows.
func spawn_rows(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, direction: Vector2, count: int, lifetime: float, slots: PackedInt32Array) -> void:
	for n in count:
		var angle: float = DMath.angle(direction) + kit.fan_angle(n, count, spell) + kit.staff_spread(tag, spell)
		slots[n] = spawn_row(spell, tag, actor, kit.shot_origin(n, count, spell, origin, direction), direction, DMath.from_angle(angle), n, count, lifetime)


## True when this carrier's `shoot` is its `spawn_row` set up by `land_shot` and nothing else, so a
## launch may make its rows together (`launch`). False for a carrier whose `shoot` does more (a
## beam, a swing, a slam, a body of its own): it goes one at a time.
func rows_only() -> bool:
	return false


# --- Its end: when it is going ------------------------------------------------------

## The share of its life (0 to 1), at its end, over which it dissolves: its looks fade out
## (`fade_left`) and it does nothing more of its own accord (`active_left`; owner, 2026-10-31: "a zap
## should not trigger if the carrier it triggers from is gone"). 0, the default, for a carrier that
## ends at once (a shot's core goes at its end). A beam's is SpellLimits.BEAM_FADE. A held one (its
## life SpellLimits.HOLD_LIFETIME) has no fade: switched off, it ends at once.
func fade() -> float:
	return 0.0


## Seconds a carrier of this kind with `life_left` of its `span` seconds to go may still act before it
## starts to dissolve (`fade`): what anything it times waits within (a won zap, ...). 0 or less: it
## is going, so a wait still running is dropped and nothing new starts.
func active_left(life_left: float, span: float) -> float:
	if span <= 0.0 or span >= SpellLimits.HOLD_LIFETIME:
		return life_left
	return life_left - fade() * span


## How whole a carrier of this kind with `life_left` of its `span` seconds to go looks, 1 to 0 over its
## `fade` (1 while it is not going): what its looks fade by.
func fade_left(life_left: float, span: float) -> float:
	return fade_of(fade(), life_left, span)


## `fade_left` for a carrier whose `fade` is `share`: what a view that holds the numbers works out
## itself (`BeamView.fade`).
static func fade_of(share: float, life_left: float, span: float) -> float:
	if share <= 0.0 or span <= 0.0 or span >= SpellLimits.HOLD_LIFETIME:
		return 1.0
	return clampf(life_left / (share * span), 0.0, 1.0)


## What a hit of this carrier does of its own, besides the shared hit path (`Spells._on_hit_effects`):
## a swap's trade. Not for a blast's hits, which move nothing (rules R4 F2).
func on_hit(_spell: CompiledSpell, _tag: int, _actor: int, _target: Node, _position: Vector2, _slot: int) -> void:
	pass


## How far round what moves it a body this carrier's hit (a card of `actor`) by the shot in `slot`
## (-1: a strike) struck reaches, for Plow to carry it (`Plow.carry`; boss plan OB11): a shot's hit radius. A dash says its
## pass's.
func carry_reach(_spell: CompiledSpell, _actor: int, slot: int) -> float:
	if slot >= 0 and kit != null and kit.projectiles != null:
		return kit.projectiles.get_radius_of(slot)
	return SpellLimits.PASS_REACH


## `spell` as the move of `tag` by `caster` (`CasterMoves.end`) ended at `at`: with the element of the
## flower bed it landed in (a leap, a teleport) or crossed (a dash). Any other carrier's stays itself.
func moved_spell(spell: CompiledSpell, _tag: int, _actor: int, _at: Vector2, _caster: int) -> CompiledSpell:
	return spell


## A move of this carrier ended at `at` (`CasterMoves.end`), before its blast and `on expire`.
func on_move_end(_spell: CompiledSpell, _tag: int, _actor: int, _at: Vector2, _heading: Vector2) -> void:
	pass


## Its rows of casters whose time stands still (`StoppedTime`), just before its step: named by `rows`, so
## the step passes over them (`StandingRows.park`) and what they keep of the clock is put off. A carrier
## that keeps no rows of its own, or keeps them by its shots (it asks `CarrierKit.shot_stands` in its
## step), has nothing to say. tests/core/test_stopped_time.gd plays every carrier through a stop.
func stand(_rows: StandingRows) -> void:
	pass


## Runs its rows on by `delta` (`Spells.step`).
func step(_delta: float) -> void:
	pass


## A prop of `health` most health fell into the well of its shot `shot` (`Events.prop_swallowed`; a
## black hole, docs/milestones/black-hole-carrier.md H8). Nothing for a carrier with no wells.
func swallowed(_shot: int, _health: float) -> void:
	pass


## Ends its rows of `tag` quietly (a revoked build, a hold switched off).
func end_of(_tag: int) -> void:
	pass


## Ends its rows of `actor` quietly (its caster closed).
func end_actor(_actor: int) -> void:
	pass


## Ends its rows of `actor`, who plays on (`Spells.clear_air`): as `end_actor`, and any body a row
## stands for is told to go.
func clear_actor(actor: int) -> void:
	end_actor(actor)


## The shots that were in `slots` were broken in this very tick (`Spells.break_shots`; `get_seq_of` is theirs still): a
## carrier whose row does something as its shot ends drops the row here, quietly.
func drop_shots(_slots: PackedInt32Array) -> void:
	pass


## True while a cast of `actor`'s of it works from the hand that made it (a beam, a swing), so its caster
## is still at it; false for what leaves the hand as it is cast.
func in_hand(_actor: int) -> bool:
	return false


## `actor` begins to go (it fades away, `Spells.let_go`): what it holds in its hand as long as it
## stands there (a beam) ends now, quietly. A blow under way is not held: it ends with its body.
func let_go(_actor: int) -> void:
	pass


## `actor`'s hands are emptied while it stands there (`Spells.empty_hand`: it is a sheep now): what it holds ends,
## and what it threw and waits for goes on without it.
func leave_hand(actor: int) -> void:
	let_go(actor)


## True when a live row of it can take on other infusions as it is (`change_tag`): a beam burns on in
## another element. What leaves the hand as it is cast keeps what it was cast with.
func changes_infusions() -> bool:
	return false


## Its live rows of the tag `from` go on, just as they are, under the tag `to` as `spell`: the same
## cards but for the infusions on it (`SpellGenerations.change_infusions`, which moves what else is kept
## by the tag). Returns how many there were.
func change_tag(_from: int, _to: int, _spell: CompiledSpell) -> int:
	return 0


## Every row of it gone at once, quietly (`Spells.clear`).
func clear() -> void:
	pass


## `actor`'s caster opened or closed under its id: what this carrier keeps per actor starts over.
func reset_actor(_actor: int) -> void:
	pass


## A held (`hold`) carrier of `tag` is switched off (its staff cast again or edited): what is still
## on ends. Its shots in the manager are removed by the runtime.
func switch_off(_tag: int) -> void:
	pass


## How many times one cast that lives `lifetime` seconds hits one target (a beam ticks): once.
func hits_per_target(_lifetime: float) -> int:
	return 1


## How many small hits one cast of it lands on a body as one blow (a storm of cuts): the first carries the
## cast's cards, the rest their damage alone (`CompiledSpell.bare_hit`), and what a card makes of the
## damage is all of theirs together. 1 for one whose every hit is a blow of its own.
func burst_hits() -> int:
	return 1


## What its cast's second, lesser blow does of its first's (a smash's haul after its slam): x its damage's share, y its push's
## (`CompiledSpell.later_hit`, with every card, element and status of the first). ZERO for one whose blows are all alike.
func later_share() -> Vector2:
	return Vector2.ZERO


## Whether a shot it stops or turns is a parry (a blade's: Combat's stop, Feel's cue).
func parries() -> bool:
	return false


## Make `spell`'s size `factor` times what its cards made it, for a body of that spell scale (boss
## plan OB7, `Stats.spell_scale`, at compile time): its hit radius, how big it is drawn
## (`radius_scale`), as a `bigger` card's radius does, its blast's radius, and the rest of what its
## size is (`scale_reach`).
func scale_size(spell: CompiledSpell, factor: float) -> void:
	spell.radius *= factor
	spell.radius_scale *= factor
	var blast: int = ModifierBase.Behaviour.BLAST
	if spell.behaviours.size() > blast and spell.behaviours[blast] > 0.0:
		spell.behaviours[blast] *= factor
	scale_reach(spell, factor)


## The rest of what `spell`'s size is, beside its hit radius, made `factor` times bigger: what a size
## card (`bigger`: `StaffCompiler`, with the cards' `CompiledSpell.card_scale`) and a bigger body
## (`scale_size`) grow with its radius, so what it hits grows exactly as it is drawn (the owner,
## 2026-12-18: "bigger ... does seem to increase the size of the carriers, but not the hit boxes";
## docs/CARRIERS.md, "Size"). A melee carrier's reach (a swing's arc, a lash, a thrust, a whirl, a
## rake, a throw, a slam's impact), a pulse's ring, a hole's pull, a swarm's mill. None by default: a
## flight's or a beam's reach stays its cards' (`reach`, decision 16), and a shot's size is its radius.
func scale_reach(_spell: CompiledSpell, _factor: float) -> void:
	pass


## The speed curve its flying shots take (`ProjectileManager.set_speed_curve`: start, end, ease, each a
## factor; start and end 1 are none): its cards' curve over every shot's (`CompiledSpell.speed_start`).
func speed_curve(spell: CompiledSpell) -> Vector3:
	return Vector3(spell.speed_start, spell.speed_end, spell.speed_ease)


## The blast it carries of its own (`ModifierBase.Behaviour.BLAST`'s strength: the pixels round where
## it ends that it strikes; a rocket's burst where it hits), before its cards' (a blast card adds to
## it, `StaffCompiler.stacked`), going off with its carrier card's `end_cue`, which wins over a blast
## card's cue (the burst is the carrier's look). 0 for none, the default.
func own_blast() -> float:
	return 0.0


## Its flying shot in `slot` went into a gate and comes out of the first way out (a portal's, P5) at
## `at` going `velocity`; true when it was moved (`ProjectileManager.pass_shot`).
func pass_gate(slot: int, at: Vector2, velocity: Vector2) -> bool:
	return kit.projectiles.pass_shot(slot, at, velocity)


## A full copy of its flying shot in `slot` of `spell` (cast as `tag` by `actor`), coming out of another
## way out of a gate at `at` going `velocity`, `radius` pixels round with `life` seconds left: its slot,
## or -1 when none was made. A plain flying shot of its cards, with its record (`land_shot`).
func copy_through_gate(slot: int, spell: CompiledSpell, tag: int, actor: int, at: Vector2, velocity: Vector2, radius: float, life: float) -> int:
	var copy: int = kit.projectiles.spawn(actor, at, velocity, life, radius, SpellRuntime.HITS, spell.pierce, tag)
	if copy >= 0 and kit.land_shot(copy, spell, tag, null, 0, 0) == 0:
		return -1
	kit.projectiles.take_way_of(copy, slot)
	return copy


## Whether an enemy's AI holds its button down for it (`CastSense.repeats_held`): a carrier cast
## anew when held (`CarrierTraits.REPEATING`: a swing, a spray) or a line that stays on (`CarrierTraits.RAY`: a beam).
func ai_holds() -> bool:
	return has(CarrierTraits.REPEATING | CarrierTraits.RAY)


## Whether, held on, it is poured rather than cast anew (a spray, a hose): a held cast of it right
## after the last skips its staff's wind-up (`Spells.cast_staff`), so an enemy's telegraph comes
## once, before it starts pouring. False by default: a held swing is a new blow each time and winds
## up each time.
func pours_held() -> bool:
	return false


## How wide a cast of `spell` strikes round a point it hits (pixels): its `radius` by default; a
## slam's its head's striking end (`CarrierHammer.face_reach`). What its strike tells the floor
## (`floor_struck`, `floor_shoved`), a telegraph and its lane (`lane_radius`) read.
func hit_radius(spell: CompiledSpell) -> float:
	return spell.radius


## How wide a cast of `spell` strikes either side of its aim (pixels), for an enemy's AI (its lane,
## `CastSense.radius`): its hit radius (`hit_radius`), by default; a cone's (a spray's) is wider out at its reach.
func lane_radius(spell: CompiledSpell) -> float:
	return hit_radius(spell)


## How wide one of its shots is either side of its way when they fly side by side (Broadside: the
## gap between two is clear of both).
func abreast_radius(spell: CompiledSpell) -> float:
	return spell.radius


## How wide a cast of `spell` by the body `body` strikes either side of its way, all along it and
## past its end, when that is its body's width and not its spell's (a dash's pass); 0 for a carrier
## whose width is its spell's (`lane_radius`). What a telegraph lane is drawn as wide as
## (`Spells.carrier_pass`).
func pass_radius(_spell: CompiledSpell, _body: int) -> float:
	return 0.0


## How far a cast of `spell` moves its caster along its way, for a carrier with a `pass_radius` (a
## dash's distance); 0 for the others. A telegraph lane of a pass is this long and its width more
## (`Spells.carrier_pass_length`); not `reach_of`, which is how far a cast reaches from where its
## caster stands (the AI's range), and a move goes nowhere but with its caster.
func pass_length(_spell: CompiledSpell) -> float:
	return 0.0


## How wide a cast of `spell` strikes round where it sets its caster down, for a move that strikes
## only there (a leap's landing); 0 for the others. A telegraph shows a ring that wide on the floor
## where the cast will land (`Spells.carrier_landing`, the owner 2026-11-30), `pass_length` along its way.
func landing_radius(_spell: CompiledSpell) -> float:
	return 0.0


## True when where a cast of `spell` sets its caster down is picked only as the cast leaves: a move
## that is where it will be at once (`homes_at_once`: a leap, a teleport) with homing, whose target
## is one within its homing reach then (`CarrierMove._aim_at_target`; the owner, 2026-11-06); not a beam, which bends
## at once too but moves nothing. Until
## then nothing knows its landing, so a telegraph marks none through its wind-up
## (`Spells.carrier_landing`; the owner, 2026-12-02).
func lands_on_target(spell: CompiledSpell) -> bool:
	return spell.homing_range > 0.0 and homes_at_once() and has(CarrierTraits.MOVEMENT)


## How far round where a cast of `spell` sets its caster down it strikes, for a move that jumps its
## whole way and strikes only there (a leap, a teleport); 0 for the others (a dash strikes along its
## pass). What an AI judges such a cast by (`CastSense.lands`): its landing must be within this of a
## target, not the target within its length. Not `landing_radius`, which is the ring a telegraph draws.
func landing_strike(_spell: CompiledSpell) -> float:
	return 0.0


## How far ahead of its caster along the aim a cast of `spell` places what it leaves on the floor
## (a rune, a wall: where its middle appears, before walls), for an AI that places it
## (`CastSense.places`); 0 for a carrier that places nothing there. It reads, never moves, a cast.
func place_reach(_spell: CompiledSpell) -> float:
	return 0.0


## What one blow of `spell` strikes on the floor once it is set off apart from its caster (at a shot's end, by a timer), for the mark
## that warns of it (`EndStrike`): how wide (px; 0: nothing a mark shows), how far ahead of there the middle of it is, and
## how much of the round to either side of its way (rad; `PI`: all of it).
func strike_round(spell: CompiledSpell) -> Vector3:
	return Vector3(spell.radius, 0.0, PI) if has(CarrierTraits.SKY) else Vector3.ZERO


## True when what stops feet stops it too, a pond and a low wall as a pillar (a saw disc on the floor, a
## wisp drifting over it: `ProjectileManager.circle_blocked`). Any other shot passes over what no hit lands
## on. An AI's line of fire asks (`CastSense.keeps_low`).
func keeps_low() -> bool:
	return false


## How far a cast of `spell` reaches along its aim, for an enemy's telegraph (`Spells.next_cast_reach`);
## 0 for one that is not aimed.
func reach_of(_spell: CompiledSpell) -> float:
	return 0.0


## How far from its caster along the aim a cast of `spell` begins to strike, up to its `reach_of`; 0 for a
## carrier that strikes all along its way. A blow that comes down on one spot (a slam) misses who stands
## nearer. What an AI judges such a cast by (`CastSense.strikes_at`).
func strikes_from(_spell: CompiledSpell) -> float:
	return 0.0


## How far off an AI that casts `spell` stands to land it, when that is further than it begins to strike: a cast with a
## heavy blow far out and a lesser one all along its way (a smash's slam and haul). `strikes_from` for any other.
func stands_from(spell: CompiledSpell) -> float:
	return strikes_from(spell)


## How far past where it strikes, all round, what a cast of `spell` bursts into there strikes before anyone
## can step out of its way; 0 for none (`CastSense.strikes_at`).
func burst_past(_spell: CompiledSpell) -> float:
	return 0.0


## Where a cast of `spell` aimed along `aim` (unit) strikes, as an offset from the caster's hand
## before walls (the runtime stops it at one): the point a staff animation's `land` keys put the
## staff's tip on (`StaffPoses`), and where the carrier's look should be drawn. `ray_length` along
## the aim for a carrier that `strikes_point` (a slam), INF for the others; a carrier that strikes
## off its aim gives its own.
func strike_point(spell: CompiledSpell, aim: Vector2) -> Vector2:
	return aim * spell.ray_length if strikes_point() else Vector2.INF


## Where the grip of the staff that strikes `point` (from the hand, as `strike_point`) with a cast of
## `spell` is drawn, from the hand: its caster's body stays there and its weapon is drawn out from it to
## the point (`StaffForms.weapon_tip`). INF for a carrier whose staff's body goes toward the point with
## its weapon. Drawing only.
func grip_at(_spell: CompiledSpell, _point: Vector2) -> Vector2:
	return Vector2.INF


## Where what it does from `from` to `to` comes to: there, or at the first wall. What it strikes, its staff's animation and
## its warning all ask this, so they are one.
func stops_at(grid: RoomGrid, from: Vector2, to: Vector2) -> Vector2:
	return grid.clip_to_walls(from, to)


## Where a cast held at `from` comes down, `to` its reach's end and `within` how far out at most (`lands_within`): as
## `stops_at`, no further than that. What strikes, its staff's animation and its stand-in all ask this, so they are one.
func lands_at(from: Vector2, to: Vector2, within: float) -> Vector2:
	var far: Vector2 = stops_at(kit.projectiles.grid(), from, to)
	return far if from.distance_to(far) <= within else from.move_toward(far, within)


## How far from the hand at most `actor`'s cast of `spell` held at `from` comes down, `to` its reach's end: INF, unless its
## carrier picks a nearer spot (a great hammer: who stands nearest). The simulation's alone, in its step: it asks the
## targets' grid, which a question may fill. A look reads what the last step found.
func lands_within(_spell: CompiledSpell, _actor: int, _from: Vector2, _to: Vector2) -> float:
	return INF


## Where its row `row` is now while it is the row born `born` (`CarrierKit.live_join` with
## `SpellRuntime.LC_ROW`: a live carrier's place, for its timer and `on hurt` payloads); INF once
## it has ended. Only a carrier with rows of its own (a beam, a swing) lists one.
func tip_of(_row: int, _born: int) -> Vector2:
	return Vector2.INF


## What is wrong with this state another machine sent, before it is taken (`StateReader`; core/sim/README.md, "The state on
## the wire"). A carrier's rows need nothing of their own: every table named as its `_xx_on` has a whole number of places
## for each of that one's rows, and `_xx_actor` names actors. One whose places for a row are a member of its own, or whose
## numbers are places in a table, adds to this (the Saw, the Portal).
static func state_problem(state: Dictionary[StringName, Variant], _now: Object) -> String:
	for on: StringName in state:
		var rows: String = String(on).trim_suffix("on")
		if not (rows.begins_with("_") and rows.length() > 2 and rows.ends_with("_") and typeof(state[on]) == TYPE_PACKED_BYTE_ARRAY):
			continue
		var count: int = state[on].size()
		if count > 0 and state[&"kit"] == null:
			return "it has rows and no kit"
		for name: StringName in state:
			var size: int = StateForm.size_of(state[name])
			if size >= 0 and String(name).begins_with(rows) and (size % count != 0 or size == 0 if count > 0 else size != 0):
				return "%s has %d places, %s has %d rows" % [name, size, on, count]
		for actor: int in state.get(StringName(rows + "actor"), PackedInt32Array()):
			if actor < -1 or actor >= SpellRuntime.ACTORS:
				return "%sactor is %d" % [rows, actor]
	return ""
