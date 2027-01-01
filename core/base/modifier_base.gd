class_name ModifierBase
extends SpellComponent
## A modifier (split, pierce, homing, chain, bigger, faster): changes the spell's numbers
## or adds a behaviour. A spell has up to three, and the same one may appear twice.
## Multipliers multiply the carrier card's numbers and adds are added, in slot order.

## A behaviour beyond the numbers, run by the projectile manager or the spell runtime.
enum Behaviour {
	## Numbers only.
	NONE,
	## Shots turn toward the nearest target by `behaviour_strength` radians per second;
	## a ray aims at the nearest target near its aim instead (`core/projectiles`).
	HOMING,
	## What hit flies on to the nearest other target itself, `behaviour_strength` times in all
	## (`core/spells`): a shot turns to it, a beam bends on to it. Only on a carrier whose hit flies.
	CHAIN,
	# Staffs (A3, docs/milestones/M2-staffs.md). `behaviour_strength` is what the comment says;
	# where it means nothing, set it to 1. Each is run by the kit named.
	## Blocks `behaviour_strength` hits (stacks); on the caster or a self carrier, a barrier (B1, B3).
	SHIELD,
	## Explodes at the carrier's end point, radius `behaviour_strength` pixels (B2, B3).
	BLAST,
	## Sustained: stays until switched off and reserves its mana (A5, B4).
	HOLD,
	## Pushes the caster back `behaviour_strength` pixels when cast (B2, B4).
	RECOIL,
	## Bounces off walls, `behaviour_strength` times (B1).
	BOUNCE,
	## Fires the carrier again `behaviour_strength` seconds later at half damage (B2).
	ECHO,
	## Stops mid-air for `behaviour_strength` seconds, then goes on (B1).
	LINGER,
	## Knockback times `behaviour_strength` (more cards multiply); a knock into a wall hurts (B3).
	HEAVY,
	## Hits refund `behaviour_strength` mana each (B2, B4).
	SIPHON,
	## Sticks to the target it hits for `behaviour_strength` seconds, then expires there (B1).
	STICKY,
	## Pulls enemies within `behaviour_strength` pixels toward its path (B1, B3).
	MAGNET,
	## Passes through walls (B1).
	GHOST,
	## Flies in a sine wave `behaviour_strength` pixels wide (B1); what is held out sends waves that high down itself
	## (`CarrierTraits.SWAYS`, a whip).
	SPIRAL,
	## Also fires the carrier backwards (B2).
	MIRROR,
	## Grows `behaviour_strength` times bigger per second of flight (more cards multiply), up to the room's size (B1): a
	## wider hit circle, the same damage (owner, 2026-10-27: size is the card; damage is overcharge's).
	GROWTH,
	## Flies out for half its life, then back to its caster (owner, 2026-10-27: a modifier, not
	## a boomerang carrier). Only on a carrier that flies (`ModifierBase.RULES`).
	RETURN,
	## Each enemy that comes within `behaviour_reach` pixels of the shot has a `behaviour_strength`
	## chance (0 to 1; 0.5 the card) to be zapped, rolled again `SpellLimits.ZAP_AGAIN` (1 s) after it
	## was zapped or lost its roll (owner, 2026-10-31), at a random moment while it is in
	## reach (SpellLimits.ZAP_WAIT_MOST), the one the shot is about to hit too, before it hits (zap cards combine as chances: two are 75%; with nothing near the shot
	## sparks into the air; SpellLimits.ZAP_*; owner, 2026-10-30), at `SpellLimits.ZAP_DAMAGE` of its damage with its infusions; a zap
	## is a hit, so it sets off `on hit` (owner, 2026-10-27); a beam's zap chains as the beam does, a
	## flying shot's does not (the shot flies on itself, the owner 2026-12-18). Only on a carrier that
	## stays in the air as a shot, or a line (a beam: the bodies near its line, zapped from it,
	## `CarrierBeam._step_zaps`).
	ZAP,
	## Every actor the carrier hits is possessed for `behaviour_strength` seconds (actors G9,
	## `possess_requested`; owner, 2026-10-29): the caster's controller drives the oldest of the
	## bodies it possesses and the others copy its intent; the caster's body stands. The rule is in
	## `gameplay/actor/possession.gd`.
	POSSESS,
	## Shots of another team that touch the carrier turn and become its caster's, each time
	## `SpellLimits.DEFLECT_SPEEDUP` times faster (melee I3; owner, 2026-10-29): on every carrier
	## that touches shots (a shot, a swing's sweep, a beam's line). It turns as many as touch it, goes
	## before a shield (which keeps its charge) and sets off `on block`. Strength unused (1).
	DEFLECT,
	## Whatever the carrier hits, its caster is pulled to, over `SpellLimits.PULL_SECONDS` (rules R4
	## F1; owner, 2026-10-30: the old Hook carrier is `pull · bolt`): the wizard, or the shot that
	## cast it. Several hits make several pulls, and they add. Strength unused (1).
	PULL,
	## The carrier is cast `behaviour_strength` times (5 the card; more cards add) instead of once,
	## each copy from a point on a ring round its caster (its body, or the point or shot casting a
	## payload), all aimed in at it (owner, 2026-11-05: it reads no other card; homing steers each
	## copy, as on any carrier). Each copy is cast by its point (`SpellRuntime._penta`): a swing or a
	## slam there winds up on its own and is played by a stand-in (`StandInView`). Not on a carrier
	## that moves its caster.
	PENTA,
	## The carrier is cast `behaviour_strength` times (8 the card; more cards add, with no cap) instead of once, from the same place by the same caster, each copy
	## aimed out along the aim turned by its share of a full turn and by the card's turn this cast
	## (`Spells._nova_share`: each cast turns on, owner 2026-11-16) (owner, 2026-11-09: "a Nova
	## modifier card, which would allow us to make novas of other carriers"; it replaced the nova
	## carrier card). Each copy is a whole cast, so a carrier keeps its own shots and reach. Works on every
	## carrier, as Mirror does: eight moves round a circle add up to none, and each still strikes.
	NOVA,
	## The carrier falls from the sky (owner, 2026-11-09; docs/milestones/carrier-modifiers.md Part
	## 2): a hole opens `SpellLimits.SKYFALL_HEIGHT` up the screen from where it is cast, and after
	## `SpellLimits.SKYFALL_SECONDS` the carrier is cast from it straight down, onto a floor line
	## through that spot. Its shots touch nothing in the air (`set_floor`); a placed
	## carrier lands on the line. All of it is `core/spells/skyfall.gd`. Not on a carrier held by or
	## carried with the body.
	SKYFALL,
	## The carrier circles its caster instead of going out (owner, 2026-11-09;
	## docs/milestones/carrier-modifiers.md Part 5): `behaviour_reach` pixels out (the largest of
	## its Orbit cards), turning `behaviour_strength` turns a second plus its own speed over that
	## radius (a beam, with no speed, starts at its caster's staff tip and turns round that, at the
	## drift times its speed cards, its caster's aim and staff left alone). It changes only how it moves: no count,
	## pierce or look of its own; homing and return do nothing on it, room walls end it as any shot
	## (ghost passes; bounce turns it back round its circle; a wall stops at one). How long it
	## circles is the card's `lifetime_base`. All of it is `core/spells/orbit.gd`. Only on a carrier
	## that flies, stays (a rune, a pool, a wall: they circle as they are) or is a line, and not one
	## that moves its caster, strikes from the hand, or makes a body or a gate.
	ORBIT,
	## Whatever the carrier hits, friend or foe, gets a barrier of `behaviour_strength` blocked hits
	## for `SpellLimits.BARRIER_SECONDS` (owner, 2026-11-12: the card for shielding a teammate;
	## Shield guards the carrier itself). It is part of the hit (`HitProfile.barrier`): Combat gives
	## it after the hit's heal or damage, and it never stops the spell that gave it
	## (`Combat.give_barrier`).
	BARRIER,
	## What the carrier hits rides along in front of it instead of being passed (boss plan OB11):
	## each body it strikes is carried by what moves it (a dash's body, or the shot), moved as far
	## as that moves each step, until the move ends, when it is let go with the hit's shove. Pinned
	## against what it slides on (a wall, a blocking prop's ground, the Wall card's stones), it takes
	## `SpellLimits.PIN_SHARE` of the hit (`HitProfile.pin`) and the move ends there; walking out
	## sideways past the pass lets it go. Never a downed body or one that cannot move (a prop); on
	## a flying shot it passes more (a battering ram, `SpellLimits.PLOW_MOST`) and never hits a body it carries again.
	## All of it is `core/spells/plow.gd`; the pin and the shove are Combat's. Strength unused (1).
	PLOW,
	## Every touch of the floor the carrier makes where it lands (a shot's or a ray's end, a blast, a
	## pulse's ring, a pool) is `behaviour_strength` pixels wider (more cards add); a carrier that only
	## passes over the floor (a dash, a swing, a beam) touches that wide where it lands
	## (`CarrierKit.land`). Its passing touches stay one cell each. It changes the floor only, never
	## what it hits (docs/milestones/oil-spill.md). Nothing with no infusion: nothing then touches.
	SPILL,
	## The carrier is not cast by what casts it: a totem is planted a step ahead (a body of its
	## caster's, made by `ai`: a carved post holding a copy of its staff), and the totem casts the
	## carrier with the rest of the spell's cards from where it stands, at the nearest foe, every
	## time its staff could cast it again (its wind-up and wind-down, `SpellLimits.TOTEM_LEAST_GAP`
	## at least), for `SpellLimits.TOTEM_SECONDS`; then it crumbles (the owner, 2026-12-17: the Totem
	## carrier made a modifier). The other teams may target it but prefer a wizard; it breaks after
	## `SpellLimits.TOTEM_HITS` of their hits whatever their damage, and its own side's spells pass
	## through it. A carrier that moves its caster moves the totem. Each shot a card adds (+2, +3)
	## is one more totem. All of it is `core/spells/totem.gd`. Strength unused (1).
	TOTEM,
	## What the carrier leaves behind draws the other teams' foes to it (the owner, 2026-12-17): a
	## body (a totem) is the target an enemy picks first within its look, and a thing with
	## no body (a rune, a pool, a wall, a field, a portal, a black hole) leaves a lure there, a body
	## no spell hits, for as long as it lasts (`ai`'s Entities). On what leaves nothing behind (a
	## shot, a swing, a dash) it does nothing. Strength unused (1).
	TAUNT,
	## Flies in a curve: its heading turns `behaviour_strength` degrees a second, always the same way
	## (`Projectiles.set_curl`); a mirror's copy turns the other way, and a beam is bent as far as a
	## bolt's way (SpellLimits.BEAM_CURL_SPEED).
	CURL,
	## Stops half way for `behaviour_strength` seconds, turns once to the nearest foe within
	## `SpellLimits.SECOND_LOOK_REACH` and flies a whole flight on (`Projectiles.set_second_look`).
	SECOND_LOOK,
	## The shots that would leave in a fan leave side by side, all along the aim, `behaviour_strength`
	## pixels clear between two neighbours whatever their size (more cards add). It adds no shot, so
	## it does nothing on one. All of it is `core/spells/broadside.gd`.
	BROADSIDE,
	## Whatever the carrier hits is drawn in all the way to its caster (`CombatReels`): a body of a mass up to
	## `behaviour_strength` (more cards add), a heavier one that share of the way; a boss and a prop stay.
	REEL,
	## Lightning joins each shot to its nearest others with the card within `behaviour_reach` pixels,
	## `behaviour_strength` of them (2 the card; more cards add), whoever cast them, and zaps whatever
	## crosses it, friend or foe (owner, 2026-11-25 and 2026-12-24; docs/milestones/new-cards.md). All of
	## it is `core/spells/spell_fences.gd`.
	FENCE,
	## A foe the carrier's own hit kills gets up again as a ghost on its caster's side for
	## `behaviour_strength` seconds (more cards add; `Events.ghost_requested`, gameplay/ai/README.md, "Ghosts").
	SECOND_CHANCE,
	## A hit of the carrier that leaves whom it hits with `behaviour_strength` of its most health or less takes the
	## rest too (0.1 the card; two are 19%, as chances combine). It is that hit's own damage
	## (`HitProfile.snips`, `Combat._snipped`), so an end is as any last hit's; a boss with a phase by its health
	## still to come is left alone until that has begun.
	SNIP,
	## A reaction a hit of the carrier sets off also strikes the caster's other foes within `behaviour_strength`
	## pixels of the struck body, each once, as if it had been set off on them (more cards add;
	## `HitProfile.outbreak`, `Combat._outbreak`).
	OUTBREAK,
}


## How more cards of one behaviour on a carrier combine (`StaffCompiler.stacked`): counts add
## (bounces, shields, seconds, pixels), factors multiply (two heavy cards are 4 x 4, rule 3,
## docs/milestones/M2-rules.md R1c), chances combine as chances (two 50% zaps are 75%).
enum Stack { ADD, MULTIPLY, CHANCE }

## Everything the spell rules know about each behaviour, one row each, so a behaviour is described
## in one place (the engine code that runs it aside: the projectile manager or the spell runtime):
## - "needs": what it needs from the carrier it rides on to do anything (`Carrier.works`), in the
##   carrier's tags (`CarrierTraits`): "any": at least one of these flags; "not": none of
##   these; "or_cards": a card with one of these behaviours on the carrier does instead (what a
##   blast strikes is the carrier's hit, rules R4 F2). None: it works on every carrier (numbers,
##   blast, echo, mirror, nova: a move and its mirror add up to none, rules R4 F1).
##   "infused": true: it does something only with an infusion on the carrier (a spill: an element is
##   what touches the floor).
##   "fanned": true: it does something only where the spell sends more than one shot out in a fan.
## - "stacks": a `Stack` (ADD when missing).
## - "once": true: a second card of it does no more than the first (`once`).
## A card names its behaviour by its name (`behaviour_id`), so a behaviour added or taken out never
## renumbers a card. `tests/core/test_behaviour_table.gd` checks every row.
const RULES: Dictionary = {
	Behaviour.NONE: {},
	Behaviour.HOMING: {"needs": {"any": CarrierTraits.STEERABLE | CarrierTraits.GRANTS}},
	# The thing that hit flies on to the next foe itself (the owner, 2026-12-18): only on a carrier
	# whose hit flies (`CarrierTraits.FLIES`), or a beam, which bends on to it. Nothing flies of a
	# swing, a pulse, a rune or a dash, nor of a blast: it does nothing there. A strike from the sky
	# (`CarrierTraits.SKY`, a thunderbolt) strikes again from the sky on the next foe (the owner,
	# 2026-12-20, docs/milestones/thunderbolt.md).
	Behaviour.CHAIN: {"needs": {"any": CarrierTraits.FLIES | CarrierTraits.RAY | CarrierTraits.SKY}},
	Behaviour.SHIELD: {"needs": {"any": CarrierTraits.GUARD | CarrierTraits.GRANTS}},
	Behaviour.BLAST: {},
	# Kept on: a carrier that lasts, or one cast anew while held (a spray pours on; the owner,
	# 2026-11-16: "Hold should work like for a beam").
	# With a totem, the totem is held: it stands until its staff is pressed again, whatever it casts
	# (the owner, 2026-12-17: "Yes, stays until pressed"; core/spells/totem.gd).
	Behaviour.HOLD: {"needs": {"any": CarrierTraits.DURATION | CarrierTraits.REPEATING, "not": CarrierTraits.MOVEMENT, "or_cards": [Behaviour.TOTEM]}, "once": true},
	# It pushes what casts the carrier back: a body or a shot (at runtime; a point has nothing to push).
	Behaviour.RECOIL: {},
	Behaviour.BOUNCE: {"needs": {"any": CarrierTraits.PROJECTILE | CarrierTraits.RAY | CarrierTraits.GRANTS | CarrierTraits.ARC}},
	Behaviour.ECHO: {},
	Behaviour.LINGER: {"needs": {"any": CarrierTraits.PROJECTILE | CarrierTraits.GRANTS}},
	Behaviour.HEAVY: {"needs": {"any": CarrierTraits.HIT, "or_cards": [Behaviour.BLAST]}, "stacks": Stack.MULTIPLY},
	Behaviour.SIPHON: {"needs": {"any": CarrierTraits.HIT, "or_cards": [Behaviour.BLAST]}},
	Behaviour.STICKY: {"needs": {"any": CarrierTraits.PROJECTILE | CarrierTraits.GRANTS}},
	Behaviour.MAGNET: {"needs": {"any": CarrierTraits.OBJECT | CarrierTraits.RAY}},
	Behaviour.GHOST: {"needs": {"any": CarrierTraits.PROJECTILE | CarrierTraits.RAY | CarrierTraits.WAVE | CarrierTraits.GRANTS}, "once": true},
	Behaviour.SPIRAL: {"needs": {"any": CarrierTraits.PROJECTILE | CarrierTraits.RAY | CarrierTraits.GRANTS | CarrierTraits.SWAYS}},
	# Another firing aimed the other way. On a ring (a Pulse) that is a second ring on the first
	# (the owner, 2026-11-30: cards are not limited, the rings stack).
	Behaviour.MIRROR: {"once": true},
	Behaviour.GROWTH: {"needs": {"any": CarrierTraits.OBJECT | CarrierTraits.RAY, "not": CarrierTraits.SHUTS}, "stacks": Stack.MULTIPLY},
	# A shot flies home; a ring that grows from its cast point (a Pulse) shrinks back to it; a thing
	# thrown in an arc (a Lob) is thrown back to its caster once it has landed.
	Behaviour.RETURN: {"needs": {"any": CarrierTraits.PROJECTILE | CarrierTraits.WAVE | CarrierTraits.GRANTS | CarrierTraits.ARC}},
	Behaviour.ZAP: {"needs": {"any": CarrierTraits.OBJECT | CarrierTraits.RAY}, "stacks": Stack.CHANCE},
	Behaviour.POSSESS: {"needs": {"any": CarrierTraits.HIT, "or_cards": [Behaviour.BLAST]}},
	Behaviour.DEFLECT: {"needs": {"any": CarrierTraits.GUARD | CarrierTraits.GRANTS}, "once": true},
	# A blast's hits move nothing (rules R4 F2: a pull at every arrival would never end).
	Behaviour.PULL: {"needs": {"any": CarrierTraits.HIT, "not": CarrierTraits.UNDER}, "once": true},
	# Pull's mirror: the hit body moves, not its caster.
	Behaviour.REEL: {"needs": {"any": CarrierTraits.HIT}},
	# A dash, teleport or leap moves its caster: nothing of it leaves from a point of a ring. A
	# swing or a slam strikes from each point (the owner, 2026-11-30). More cards add copies.
	Behaviour.PENTA: {"needs": {"not": CarrierTraits.MOVEMENT}},
	# Mirror's rule with N ways (owner, 2026-11-09: a dash's moves cancel, each still strikes).
	# Firings every way round; of a ring (a Pulse), that many rings on one another (the owner,
	# 2026-11-30: the rings stack).
	Behaviour.NOVA: {},
	# Nothing of a swing, slam, dash or teleport leaves the body to fall.
	Behaviour.SKYFALL: {"needs": {"not": CarrierTraits.ATTACHED}},
	# A row that flies or stays (a rune, a pool, a wall) or a beam goes round; nothing of a dash,
	# teleport, swing or slam leaves the body to circle and a totem makes a body (none is one of
	# the three), and a portal is an object that makes a gate, not a row (carrier-modifiers 5B). A
	# strike from the sky (`CarrierTraits.SKY`) is over at once and has nothing to circle: wasted
	# (the owner, 2026-12-21; docs/milestones/thunderbolt.md).
	Behaviour.ORBIT: {"needs": {"any": CarrierTraits.PROJECTILE | CarrierTraits.OBJECT | CarrierTraits.RAY, "not": CarrierTraits.GATE | CarrierTraits.SHUTS}},
	# Part of the hit, as a heal is: a blast strikes with it too.
	Behaviour.BARRIER: {"needs": {"any": CarrierTraits.HIT, "or_cards": [Behaviour.BLAST]}},
	# Something that moves along a way carries what it hits: a shot that flies, or a dash's body
	# (`CarrierTraits.TRAVEL`: not a teleport, over at once). A blast's hits move nothing (rules R4 F2).
	Behaviour.PLOW: {"needs": {"any": CarrierTraits.PROJECTILE | CarrierTraits.TRAVEL}, "once": true},
	# Its elements touch the floor wider where it lands: a carrier that makes a body or a gate lands
	# nothing of its own (a totem's, a portal's shots are their payloads' or others').
	Behaviour.SPILL: {"needs": {"not": CarrierTraits.MINION | CarrierTraits.GATE | CarrierTraits.GRANTS, "infused": true}},
	# Whatever the carrier, the totem casts it: a move moves the totem (the owner, 2026-12-17).
	Behaviour.TOTEM: {"once": true},
	# What stays in the world apart from its caster (`CarrierTraits.STAYS`: a rune, a pool, a wall, a
	# field, a portal, a black hole, a totem), or with a totem on the carrier, the totem.
	Behaviour.TAUNT: {"needs": {"any": CarrierTraits.STAYS, "or_cards": [Behaviour.TOTEM]}, "once": true},
	# A way that turns: a shot's as it flies, a beam's along its length.
	Behaviour.CURL: {"needs": {"any": CarrierTraits.PROJECTILE | CarrierTraits.RAY | CarrierTraits.GRANTS}},
	# It stops in the air, as linger does, and goes on another way: only a shot that flies.
	Behaviour.SECOND_LOOK: {"needs": {"any": CarrierTraits.PROJECTILE | CarrierTraits.GRANTS}},
	# What fans out into the world apart from its caster, more than one of it: what stays on the body
	# (a swing, a lash) turns round its hand. Holes cast together open as one pack that circles its
	# middle (H11), so a row of them would be no row.
	Behaviour.BROADSIDE: {"needs": {"not": CarrierTraits.ATTACHED | CarrierTraits.WELL, "fanned": true}},
	# Its posts are things in the world, and its arcs strike with their hits: a portal and a field have
	# none. One shot alone is no waste: it is a post for the next cast's, or a friend's.
	Behaviour.FENCE: {"needs": {"any": CarrierTraits.OBJECT, "not": CarrierTraits.GATE | CarrierTraits.GRANTS}},
	# It takes a kill, so a hit: the carrier's own, or its blast's.
	Behaviour.SECOND_CHANCE: {"needs": {"any": CarrierTraits.HIT, "or_cards": [Behaviour.BLAST]}},
	Behaviour.SNIP: {"needs": {"any": CarrierTraits.HIT, "or_cards": [Behaviour.BLAST]}, "stacks": Stack.CHANCE},
	# A reaction takes an infusion and a hit, as `on reaction` does (`TriggerBase.NEEDS`).
	Behaviour.OUTBREAK: {"needs": {"any": CarrierTraits.HIT, "or_cards": [Behaviour.BLAST], "infused": true}},
}

## The card's behaviour, by its name: a `Behaviour` key in lower case (`&"homing"`); empty for none.
## An unknown name counts as none, and the validator names it (`range_problems`).
@export var behaviour_id: StringName = &""

## `behaviour_id` as a `Behaviour`, for the compiler and the runtime.
var behaviour: Behaviour:
	get:
		return behaviour_of(behaviour_id)
	set(value):
		behaviour_id = name_of(value)


## The `Behaviour` named `id` (NONE for empty or unknown).
static func behaviour_of(id: StringName) -> Behaviour:
	if id == &"" or String(id) != String(id).to_lower():
		return Behaviour.NONE
	return Behaviour.get(String(id).to_upper(), Behaviour.NONE)


## The name a card gives `behaviour` (empty for NONE).
static func name_of(behaviour: int) -> StringName:
	if behaviour <= Behaviour.NONE or behaviour >= Behaviour.size():
		return &""
	return StringName(String(Behaviour.keys()[behaviour]).to_lower())


## What `behaviour` needs from its carrier (`RULES` "needs"; empty: nothing).
static func needs(behaviour: int) -> Dictionary:
	return (RULES.get(behaviour, {}) as Dictionary).get("needs", {})


## How cards of `behaviour` combine (`RULES` "stacks").
static func stacks(behaviour: int) -> Stack:
	return (RULES.get(behaviour, {}) as Dictionary).get("stacks", Stack.ADD)


## Whether it does something only on a carrier with an infusion (`RULES`, "needs").
func needs_infusion() -> bool:
	return bool(needs(behaviour).get("infused", false))


## Whether a second card of `behaviour` does no more than the first (`RULES` "once").
static func once(behaviour: int) -> bool:
	return (RULES.get(behaviour, {}) as Dictionary).get("once", false)


@export var damage_mult: float = 1.0
@export var speed_mult: float = 1.0
@export var radius_mult: float = 1.0
## Factor on the carrier's wind-down (`CarrierCard.wind_down`).
@export var wind_down_mult: float = 1.0
## Seconds added to the carrier's wind-down after every `wind_down_mult` (below 0 takes away: Quick
## Hand; docs/milestones/staff-language.md, L1). A carrier's wind-down may end below 0; the floor at
## 0 is its cast's (its carriers' and multicast cards' added up), and the staff's own cooldown after
## a cycle is out of any card's reach. Several add.
@export var wind_down_add: float = 0.0
## Seconds added to the carrier's wind-up (`CarrierCard.wind_up`): a charge; a cost, never an effect
## of its own (docs/milestones/cast-timing.md).
@export var wind_up_add: float = 0.0
## Factor on the carrier's whole wind-up, its carrier card's plus every `wind_up_add` on it, whatever
## the slot order (faster casting; docs/milestones/cast-timing.md, T9).
@export var wind_up_mult: float = 1.0
@export var mana_mult: float = 1.0
## Mana added to the spell's after every `mana_mult` (a totem's own cost: the owner, 2026-12-17).
## Several add.
@export var mana_add: float = 0.0
## Factor on how much of a hit's damage fills the stagger meter of what it hits (Jolt: the owner,
## 2026-12-07; gameplay/combat/README.md, "Stagger"): 4 puts four times the damage on the meter, the
## damage itself unchanged. Its push fills the meter as it would. Several multiply. Wasted where the
## carrier does not hit (as `damage_mult`).
@export var stagger_mult: float = 1.0
## Factor on the number of shots per cast, spread in a fan. The compiled spell is
## clamped to the shot limit.
@export var shot_mult: int = 1
## Shots added to each cast, in slot order with `shot_mult` (+2, +3: the owner's decision of
## 2026-11-27, #972), spread in a fan as one; each keeps the spell's whole damage and costs
## `SpellLimits.SHOT_ADD_MANA` of the spell's mana, added over the cards. On a beam each
## is a beam of its own.
@export var shot_add: int = 0
## Targets added to each shot's pierce.
@export var extra_pierce: int = 0
## For HOMING the radius in pixels of the tightest curve it turns on (at any speed: a fast shot
## turns faster, on the same curve); number of jumps for CHAIN; unused for NONE.
@export var behaviour_strength: float = 0.0
## Pixels the behaviour reaches. For HOMING, how far a shot looks for a target (one in flight
## looks again as it flies; a beam looks at least as far as it is long), on every carrier card homing
## steers (`Carrier.homing_range`). Unused by the others.
@export var behaviour_reach: float = 0.0

# --- Look (staffs B6a) ----------------------------------------------------------------

## The particles this card makes its shots give off, by name (`LookNames`: `embers`, `flecks`,
## `curl` ...; empty for none). A shot gives off the looks of all its infusions and modifiers,
## mixed at random from its tail; two cards with the same look add nothing more.
@export var look_id: StringName = &""
## `look_id` as its number, the LOOK_* kind of `core/projectiles` the engine reads (0 for none).
var look_layer: int:
	get:
		return LookNames.layer_of(look_id)
	set(value):
		look_id = LookNames.name_of(value)
## The cue (`content/cues`) Feel plays when this card's behaviour goes off: `blast`'s explosion,
## as big as its radius, `zap`'s arc wherever a zap shows itself (`carrier_shown` names the card;
## as long as the zap), or `siphon`'s mana streaming back from each hit to its caster's staff tip
## (as far). When several cards of one behaviour name a cue, the first in slot order
## is played (`CompiledSpell.cue_of`); none plays nothing.
@export var cue: StringName = &""

# --- Aim (staff spread) ---------------------------------------------------------------

## Factor on the staff's `spread` for the next carrier's shots: below 1 they leave truer
## (sniper), above 1 wilder. Several multiply. A staff with no spread aims true whatever it is.
@export var spread_mult: float = 1.0

# --- Life (slow) ----------------------------------------------------------------------

## Factor on the carrier's `lifetime`. With `speed_mult` it makes a slow shot that still goes as
## far (slow: speed x0.3, lifetime x3). Several multiply.
@export var lifetime_mult: float = 1.0
## Seconds the carrier lives before any factor (0: its carrier card's `lifetime`). The compiler sets
## it first and then applies every `lifetime_mult` and `reach_mult`, so slot order does not matter;
## with several cards that set one, the longest counts (Orbit: 3 s, whatever it carries).
@export var lifetime_base: float = 0.0
## The longest the carrier may live, in seconds, after every other life card (`lifetime_base`,
## `lifetime_mult`, `reach_mult`), so none lengthens it again (Point Blank; docs/milestones/
## staff-language.md, L1). 0 for none; with several cards that set one, the shortest counts.
@export var lifetime_most: float = 0.0

# --- Range (reach) ----------------------------------------------------------------------

## Factor on how far the carrier goes: a flying shot's `lifetime` (its range is speed x life),
## every other carrier's `ray_length` (a beam's, a dash's...). Several
## multiply. Wasted where the carrier has no range (`Carrier.reaches`).
@export var reach_mult: float = 1.0

# --- Speed over life -------------------------------------------------------------------

## Factors on a flying shot's speed when it leaves (`speed_start`) and as its life runs out
## (`speed_end`), and how it goes from one to the other (`speed_ease`: 1 evenly, above 1 most of
## the change early, below 1 late; `ProjectileManager.set_speed_curve`). Every shot already bursts
## out and slows (SpellLimits.SHOT_SPEED_*: 2.2, 0.2, 1.5); a card's numbers multiply that, and
## several cards multiply each other. All 1 changes nothing; wasted where the carrier does not fly.
@export var speed_start: float = 1.0
@export var speed_end: float = 1.0
@export var speed_ease: float = 1.0

# --- Speed over a move ------------------------------------------------------------------

## Factors on a move's full speed as it starts (`move_start`) and as it ends (`move_end`), at full speed
## between (full speed is above its even speed when the factors are below 1: the move still takes
## its time, so start 0.1 is about a fifth of its even speed on Lumber), and how quickly it gets there and back (`move_ease`: 1 evenly over the whole move, above 1
## at full speed longer), for a carrier that moves its caster along a way (`Carrier.moves_along`: a
## dash, boss plan OB10): start 0.1 and end 0 lurch off, pick up and drag to a stop. The move still
## goes its distance in its time (`MoveCurve`), so the curve shapes it and never makes it longer.
## Several cards multiply each other. All 1 changes nothing (every move's default: a move has no
## burst of its own, as a flying shot has); wasted where the carrier does not move along a way. Not
## `speed_start`'s numbers, which shape a flight and change how far it goes (a Lumber bolt would fly
## a twentieth as far).
@export var move_start: float = 1.0
@export var move_end: float = 1.0
@export var move_ease: float = 1.0


func kind() -> StringName:
	return &"modifier"


func ranges() -> Dictionary:
	var limits: Dictionary = super()
	limits.merge({
		"damage_mult": Vector2(0.1, 4.0),
		"speed_mult": Vector2(0.1, 4.0),
		"radius_mult": Vector2(0.25, 4.0),
		"wind_down_mult": Vector2(0.1, 4.0),
		"wind_down_add": Vector2(-1.0, 1.0),
		"wind_up_add": Vector2(0.0, 5.0),
		"wind_up_mult": Vector2(0.1, 4.0),
		"mana_mult": Vector2(0.1, 4.0),
		"mana_add": Vector2(0.0, 100.0),
		"stagger_mult": Vector2(1.0, 16.0),
		"shot_mult": Vector2(1, 8),
		"shot_add": Vector2(0, 16),
		"extra_pierce": Vector2(0, 8),
		"behaviour_strength": Vector2(0.0, 256.0),
		"behaviour_reach": Vector2(0.0, 360.0),
		"spread_mult": Vector2(0.0, 4.0),
		"lifetime_mult": Vector2(0.1, 4.0),
		"lifetime_base": Vector2(0.0, 30.0),
		"lifetime_most": Vector2(0.0, 30.0),
		"reach_mult": Vector2(0.1, 4.0),
		"speed_start": Vector2(0.1, 4.0),
		"speed_end": Vector2(0.0, 4.0),
		"speed_ease": Vector2(0.1, 8.0),
		"move_start": Vector2(0.05, 4.0),
		"move_end": Vector2(0.0, 4.0),
		"move_ease": Vector2(1.0, 8.0),
	})
	return limits


## The range problems, and a behaviour name that is not a `Behaviour`.
func range_problems() -> PackedStringArray:
	var problems: PackedStringArray = super()
	if behaviour_id != &"" and behaviour_of(behaviour_id) == Behaviour.NONE:
		problems.append("behaviour_id: %s is not a behaviour (%s)" % [behaviour_id, ", ".join(Behaviour.keys().slice(1)).to_lower()])
	if look_id != &"" and LookNames.layer_of(look_id) == 0:
		problems.append("look_id: %s is not a look (%s)" % [look_id, ", ".join(LookNames.NAMES.slice(1))])
	return problems
